-- ═══════════════════════════════════════════════════════════════════════
--  livrejs.lua — the book filter (runs before Quarto: `at: pre-ast`)
--
--  PDF  : turns the Markdown into LaTeX for latex/livrejs.cls (theorem,
--         exercise, solution, historical... environments, TikZ figures,
--         booktabs tables, listings). LaTeX numbers and cross-references.
--  HTML : builds the same structure in HTML (styles/livrejs.scss), with
--         the numbering of the class (numbering.lua) and cross-references
--         between chapters (_index-<profile>.json, see pre-render.py).
--
--  Language: every generated word comes from numbering.lua, selected by
--  the book's `lang` (fr or en).
-- ═══════════════════════════════════════════════════════════════════════
local dir = PANDOC_SCRIPT_FILE:match("(.*[/\\])") or "./"
package.path = dir .. "?.lua;" .. package.path
local numbering = require("numbering")

local LATEX = FORMAT:match("latex") ~= nil
local HTML = FORMAT:match("html") ~= nil

local root = "."
if quarto and quarto.project and quarto.project.directory then
  root = quarto.project.directory
end

local function warn(msg)
  io.stderr:write("[livrejs] " .. msg .. "\n")
end

-- Language: set from the document metadata by the first pass (Meta)
local LANG = "en"
local S = numbering.strings(LANG)
local FR = false

-- Index written by pre-render.py: one file per profile
local PROFILE = os.getenv("QUARTO_PROFILE") or ""
PROFILE = PROFILE:match("^([^,]+)") or "default"
local index = { files = {}, labels = {}, figures = {} }
do
  local f = io.open(root .. "/_index-" .. PROFILE .. ".json", "r")
  if f then
    index = pandoc.json.decode(f:read("a"), false)
    f:close()
  else
    warn("_index-" .. PROFILE .. ".json missing: run _scripts/pre-render.py")
  end
end

-- Current file (HTML render of one chapter)
local current_html, current_chapter
if quarto and quarto.doc and quarto.doc.input_file then
  local rel = quarto.doc.input_file:sub(#root + 2)
  local info = index.files[rel]
  if info then
    current_html = info.html
    current_chapter = info.chapter
    if current_chapter == pandoc.json.null then current_chapter = nil end
  end
end

-- ── Utilities ───────────────────────────────────────────────────────────
local function trim(s)
  return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function latex(blocks)
  return trim(pandoc.write(pandoc.Pandoc(blocks), "latex"))
end

local function latex_inlines(inl)
  return latex({ pandoc.Plain(inl) })
end

local INLINE_FILTER -- defined below: also applied to attribute texts

local function md(text)
  if not text or text == "" then return pandoc.Inlines({}) end
  local d = pandoc.read(text, "markdown")
  local inl = pandoc.utils.blocks_to_inlines(d.blocks)
  if INLINE_FILTER then inl = pandoc.Inlines(inl):walk(INLINE_FILTER) end
  return inl
end

local has = numbering.has

-- Attribute with an English name and a French alias
local function attr(el, en, fr)
  return el.attributes[en] or (fr and el.attributes[fr]) or nil
end

local function first_para(blocks)
  local b = blocks[1]
  if b and (b.t == "Para" or b.t == "Plain") then return b end
end

-- Inserts raw LaTeX at the start of the first paragraph (same line as the
-- text), otherwise as a separate block.
local function prefix(blocks, tex)
  local p = first_para(blocks)
  if p then
    p.content:insert(1, pandoc.RawInline("latex", tex))
  else
    blocks:insert(1, pandoc.RawBlock("latex", tex))
  end
  return blocks
end

-- Appends \end{...} to the last paragraph, without a blank line (keeps,
-- for instance, the end-of-proof square on the last line).
local function suffix(blocks, tex)
  local d = blocks[#blocks]
  if d and (d.t == "Para" or d.t == "Plain") then
    d.content:insert(pandoc.RawInline("latex", "\n" .. tex))
  else
    blocks:insert(pandoc.RawBlock("latex", tex))
  end
  return blocks
end

-- ── Numbers (siunitx \num, \SI, \ang) for the web ───────────────────────
-- French: decimal comma; English: decimal point. Both group digits by
-- three with a thin space, as siunitx does.
local function group(ch, from_right, sep)
  if #ch < 5 then return ch end
  local res = {}
  if from_right then
    local d = #ch % 3
    if d > 0 then table.insert(res, ch:sub(1, d)) end
    for i = d + 1, #ch, 3 do table.insert(res, ch:sub(i, i + 2)) end
  else
    for i = 1, #ch, 3 do table.insert(res, ch:sub(i, i + 2)) end
  end
  return table.concat(res, sep)
end

-- mode "math" (inside a formula) or "text"
local function format_num(x, mode)
  x = x:gsub("%s", "")
  local sign, mant, exp = x:match("^([%+%-]?)([%d%.]+)[eE]([%+%-]?%d+)$")
  if not mant then sign, mant = x:match("^([%+%-]?)([%d%.]+)$") end
  if not mant then return nil end
  local int, dec = mant:match("^(%d*)%.?(%d*)$")
  local sep = mode == "math" and "\\," or "\u{202F}"
  local s = group(int, true, sep)
  if dec ~= "" then
    local point = FR and (mode == "math" and "{,}" or ",") or "."
    s = s .. point .. group(dec, false, sep)
  end
  if sign == "-" then s = (mode == "math" and "-" or "−") .. s end
  if exp then
    exp = exp:gsub("^%+", ""):gsub("^(%-?)0+(%d)", "%1%2")
    s = s .. " \\times 10^{" .. exp .. "}"
  end
  return s, exp ~= nil
end

local function math_web(t)
  t = t:gsub("\\num(%b{})", function(a)
    return format_num(a:sub(2, -2), "math") or a
  end)
  -- \SI{85}{\percent}: MathJax only knows the number
  t = t:gsub("\\SI(%b{})(%b{})", function(a, u)
    local n = format_num(a:sub(2, -2), "math") or a:sub(2, -2)
    if u == "{\\percent}" then return n .. "\\,\\%" end
    return n .. "\\," .. u:sub(2, -2)
  end)
  -- \ang{109.47}: degrees; \ang{48;51;30}: degrees, minutes, seconds
  t = t:gsub("\\ang(%b{})", function(a)
    local x = a:sub(2, -2)
    local function f(v) return format_num(v, "math") or v end
    if not x:find(";") then return f(x) .. "^{\\circ}" end
    local d, m, s = x:match("^([^;]*);([^;]*);?([^;]*)$")
    local res = {}
    if d and d ~= "" then table.insert(res, f(d) .. "^{\\circ}") end
    if m and m ~= "" then table.insert(res, f(m) .. "'") end
    if s and s ~= "" then table.insert(res, f(s) .. "''") end
    return table.concat(res, "\\,")
  end)
  t = t:gsub("\\qedhere", "")
  return t
end

local function roman(n)
  local v = { { 1000, "m" }, { 900, "cm" }, { 500, "d" }, { 400, "cd" },
              { 100, "c" }, { 90, "xc" }, { 50, "l" }, { 40, "xl" },
              { 10, "x" }, { 9, "ix" }, { 5, "v" }, { 4, "iv" }, { 1, "i" } }
  local s = ""
  for _, p in ipairs(v) do
    while n >= p[1] do s = s .. p[2]; n = n - p[1] end
  end
  return s
end

-- ── Cross-references (web) ──────────────────────────────────────────────
local function xref(label, eq)
  local e = index.labels[label]
  if not e then
    warn("unknown label: " .. label)
    return pandoc.Strong(pandoc.Str(S.unknown_label))
  end
  local text = eq and ("(" .. e.num .. ")") or e.num
  local target = "#" .. label
  if e.file ~= current_html then
    -- relative link from the current page to the target page
    local depth = select(2, (current_html or ""):gsub("/", ""))
    target = string.rep("../", depth) .. e.file .. target
  end
  return pandoc.Link(pandoc.Str(text), target, "", { class = "xref" })
end

-- ═══════════════════════════════════════════════════════════════════════
--  Pass 1: inline elements
-- ═══════════════════════════════════════════════════════════════════════
local function is_xref(el)
  return el and el.t == "RawInline" and el.format:match("tex")
    and el.text:match("^\\e?q?ref{")
end

local inlines_latex = {
  Inlines = function(inl)
    local res = pandoc.Inlines({})
    for i, el in ipairs(inl) do
      local nxt = inl[i + 1]
      if el.t == "Space" and is_xref(nxt) then
        res:insert(pandoc.RawInline("latex", "~"))   -- no-break space
      elseif el.t == "Space" and nxt and nxt.t == "Cite" then
        -- the citation below adds its own ~
      elseif el.t == "Cite" then
        local keys = {}
        local pre, post = "", ""
        for _, c in ipairs(el.citations) do
          table.insert(keys, c.id)
          if #c.prefix > 0 then pre = latex_inlines(c.prefix) end
          if #c.suffix > 0 then post = trim(latex_inlines(c.suffix):gsub("^,", "")) end
        end
        local opt = ""
        if pre ~= "" then opt = "[" .. pre .. "][" .. post .. "]"
        elseif post ~= "" then opt = "[" .. post .. "]" end
        local tilde = (inl[i - 1] and inl[i - 1].t == "Space") and "~" or ""
        res:insert(pandoc.RawInline("latex",
          tilde .. "\\cite" .. opt .. "{" .. table.concat(keys, ",") .. "}"))
      else
        res:insert(el)
      end
    end
    return res
  end,
  Span = function(s)
    if has(s, "defi") or has(s, "term") then
      local c = pandoc.Inlines({ pandoc.RawInline("latex", "\\defi{") })
      c:extend(s.content)
      c:insert(pandoc.RawInline("latex", "}"))
      return c
    end
  end,
}

-- French typography (web): narrow no-break space inside guillemets and
-- before ; ! ?, no-break space before the colon.
local FR_SPACE_BEFORE = { ["»"] = "\u{202F}", [":"] = "\u{A0}",
                          [";"] = "\u{202F}", ["!"] = "\u{202F}",
                          ["?"] = "\u{202F}" }

local function raw_web(el)
  local t = el.text
  local lab = t:match("^\\ref{([^}]*)}$")
  if lab then return xref(lab, false) end
  lab = t:match("^\\eqref{([^}]*)}$")
  if lab then return xref(lab, true) end
  local n = t:match("^\\num{([^}]*)}$")
  if n then
    local s, exp = format_num(n, "text")
    if not s then return pandoc.Str(n) end
    if exp then return pandoc.Math("InlineMath", format_num(n, "math")) end
    return pandoc.Str(s)
  end
  if t:match("^\\SI%b{}%b{}$") or t:match("^\\ang%b{}$") then
    return pandoc.Math("InlineMath", math_web(t))
  end
  if t:match("^\\LaTeX") then return pandoc.Str("LaTeX") end
  if t:match("^\\TeX") then return pandoc.Str("TeX") end
  if t:match("^\\hfill") then return pandoc.Space() end
  if t:match("^\\begin{") then
    return pandoc.Math("DisplayMath", math_web(t))
  end
  warn("LaTeX ignored in the web version: " .. t)
  return pandoc.Inlines({})
end

local inlines_html = {
  Inlines = function(inl)
    local res = pandoc.Inlines({})
    for i, el in ipairs(inl) do
      local nxt, prev = inl[i + 1], inl[i - 1]
      if el.t == "Space" and (is_xref(nxt) or (nxt and nxt.t == "Cite")) then
        res:insert(pandoc.Str("\u{A0}"))
      elseif FR and el.t == "Space" and nxt and nxt.t == "Str"
             and FR_SPACE_BEFORE[pandoc.text.sub(nxt.text, 1, 1)] then
        res:insert(pandoc.Str(FR_SPACE_BEFORE[pandoc.text.sub(nxt.text, 1, 1)]))
      elseif FR and el.t == "Space" and prev and prev.t == "Str"
             and prev.text:match("«$") then
        res:insert(pandoc.Str("\u{202F}"))
      elseif el.t == "RawInline" and el.format:match("tex") then
        local r = raw_web(el)
        if r.t then res:insert(r) else res:extend(r) end
      else
        res:insert(el)
      end
    end
    -- Inline formula and the punctuation glued to it ("$x$,") cannot be
    -- separated: a comma never starts a line.
    local res2 = pandoc.Inlines({})
    local i = 1
    while i <= #res do
      local el = res[i]
      if el.t == "Math" and el.mathtype == "InlineMath" then
        local grp = pandoc.Inlines({})
        local prev = res2[#res2]
        if prev and prev.t == "Str" and not prev.text:match("%s$") then
          grp:insert(table.remove(res2))
        end
        grp:insert(el)
        local nxt = res[i + 1]
        if nxt and nxt.t == "Str" then grp:insert(nxt); i = i + 1 end
        res2:insert(#grp > 1 and pandoc.Span(grp, { class = "nowrap" }) or el)
      else
        res2:insert(el)
      end
      i = i + 1
    end
    return res2
  end,
  Math = function(m)
    m.text = math_web(m.text)
    return m
  end,
  Span = function(s)
    if has(s, "term") then s.classes:insert("defi") return s end
  end,
  Link = function(l)
    -- [text](#label) pointing to another chapter
    local lab = l.target:match("^#(.+)$")
    if lab and index.labels[lab] and index.labels[lab].file ~= current_html then
      local depth = select(2, (current_html or ""):gsub("/", ""))
      l.target = string.rep("../", depth) .. index.labels[lab].file .. "#" .. lab
    end
    return l
  end,
}

INLINE_FILTER = LATEX and inlines_latex or inlines_html

-- ═══════════════════════════════════════════════════════════════════════
--  Figures
-- ═══════════════════════════════════════════════════════════════════════
local function tikz_name(src)
  return src:match("([^/]+)%.tikz$")
end

local function image_latex(img)
  local src = img.src:gsub("^%.%./", "")
  if src:match("%.tikz$") then return "\\input{" .. src .. "}" end
  local w = img.attributes["width"]
  if w and w:match("%%$") then
    return "\\includegraphics[width=" .. tonumber(w:sub(1, -2)) / 100
      .. "\\textwidth]{" .. src .. "}"
  end
  return "\\includegraphics{" .. src .. "}"
end

-- TikZ image -> web image (SVG or PNG), at the same scale as in the PDF
local function image_web(img)
  local name = tikz_name(img.src)
  if not name then return img end
  local fig = index.figures[name]
  if not fig then
    warn("figure not compiled: " .. img.src)
    return img
  end
  local depth = select(2, (current_html or ""):gsub("/", ""))
  img.src = string.rep("../", depth) .. fig.web
  local w = math.min(100, math.floor(fig.width * 1000 + 0.5) / 10)
  img.attributes["style"] = "width:" .. w .. "%"
  img.classes:insert("figure-tikz")
  return img
end

local function split_figure(div)
  local img, cap = nil, pandoc.Inlines({})
  for _, b in ipairs(div.content) do
    if (b.t == "Para" or b.t == "Plain") and not img and b.content[1]
       and b.content[1].t == "Image" then
      img = b.content[1]
    elseif b.t == "Para" or b.t == "Plain" then
      if #cap > 0 then cap:insert(pandoc.Space()) end
      cap:extend(b.content)
    end
  end
  return img, cap
end

local figures_latex = {
  Div = function(d)
    if not d.identifier:match("^fig:") then return nil end
    local img, cap = split_figure(d)
    if not img then return nil end
    return pandoc.RawBlock("latex",
      "\\begin{figure}[htbp]\n  \\centering\n  " .. image_latex(img) ..
      "\n  \\caption{" .. latex_inlines(cap) .. "}\n  \\label{" ..
      d.identifier .. "}\n\\end{figure}")
  end,
}

local figures_html = {
  Div = function(d)
    if not d.identifier:match("^fig:") then return nil end
    local img, cap = split_figure(d)
    if not img then return nil end
    local label = pandoc.Span(pandoc.Str(S.figure .. " " .. (d.attributes.num or "")
      .. S.colon), { class = "figure-label" })
    local caption = pandoc.Inlines({ label, pandoc.Space() })
    caption:extend(cap)
    return pandoc.Div({
      pandoc.Para({ image_web(img) }),
      pandoc.Div({ pandoc.Plain(caption) }, { class = "figure-caption" }),
    }, { id = d.identifier, class = "figure-book" })
  end,
}

-- ═══════════════════════════════════════════════════════════════════════
--  Lists (PDF): enumerate / itemize / subquestions of the class
-- ═══════════════════════════════════════════════════════════════════════
local function list_label(style, delim, k)
  local v
  if style == "LowerAlpha" then v = string.char(96 + k)
  elseif style == "UpperAlpha" then v = string.char(64 + k)
  elseif style == "LowerRoman" then v = roman(k)
  elseif style == "UpperRoman" then v = roman(k):upper()
  else v = tostring(k) end
  if delim == "TwoParens" then return "(" .. v .. ")"
  elseif delim == "OneParen" then return v .. ")"
  else return v .. "." end
end

local function list_latex(el, depth)
  local open, close, explicit = "\\begin{itemize}", "\\end{itemize}", nil
  if el.t == "OrderedList" then
    local st = el.listAttributes.style
    local de = el.listAttributes.delimiter
    open, close = "\\begin{enumerate}", "\\end{enumerate}"
    local decimal = (st == "Decimal" or st == "DefaultStyle")
      and (de == "Period" or de == "DefaultDelim")
    if st == "LowerAlpha" and de == "OneParen" and depth == 1 then
      -- a), b), c): sub-questions of an exercise
      open, close = "\\begin{subquestions}", "\\end{subquestions}"
      if el.listAttributes.start > 1 then
        open = open .. "\\setcounter{enumi}{" .. (el.listAttributes.start - 1) .. "}"
      end
    elseif (depth == 1 and decimal)
        or (depth == 2 and st == "LowerAlpha" and de == "TwoParens") then
      explicit = nil
    else
      explicit = function(k)
        return list_label(st, de, k + el.listAttributes.start - 1)
      end
    end
  end
  local res = pandoc.Blocks({ pandoc.RawBlock("latex", open) })
  for k, item in ipairs(el.content) do
    local blocks = pandoc.Blocks({})
    for _, b in ipairs(item) do
      if b.t == "BulletList" or b.t == "OrderedList" then
        blocks:extend(list_latex(b, depth + 1))
      else
        blocks:insert(b)
      end
    end
    prefix(blocks, "\\item" .. (explicit and ("[" .. explicit(k) .. "]") or "") .. " ")
    res:extend(blocks)
  end
  res:insert(pandoc.RawBlock("latex", close))
  return res
end

local lists_latex = {
  traverse = "topdown",
  BulletList = function(l) return list_latex(l, 1), false end,
  OrderedList = function(l) return list_latex(l, 1), false end,
}

-- A list is glued to the text before and after it (no \par around
-- \begin{itemize}): LaTeX then sets them as one paragraph. To separate
-- them, put a line containing only \par between the two.
local LIST_START = { "^\\begin{itemize}", "^\\begin{enumerate}", "^\\begin{subquestions}" }
local LIST_END = { "\\end{itemize}$", "\\end{enumerate}$", "\\end{subquestions}$" }

local function matches(b, patterns)
  if not b or b.t ~= "RawBlock" then return false end
  for _, m in ipairs(patterns) do
    if b.text:match(m) then return true end
  end
  return false
end

local function is_text(b)
  return b and (b.t == "Para" or b.t == "Plain")
    and not (#b.content == 1 and b.content[1].t == "Image")
end

local glue_lists = {
  Blocks = function(blocks)
    local res = pandoc.Blocks({})
    local i = 1
    while i <= #blocks do
      local b, s = blocks[i], blocks[i + 1]
      if is_text(b) and matches(s, LIST_START) then
        b.content:insert(pandoc.RawInline("latex", "\n" .. s.text))
        res:insert(b)
        i = i + 2
      elseif matches(b, LIST_END) and is_text(s) then
        s.content:insert(1, pandoc.RawInline("latex", b.text .. "\n"))
        blocks[i + 1] = s
        i = i + 1
      else
        res:insert(b)
        i = i + 1
      end
    end
    return res
  end,
}

local lists_html = {
  OrderedList = function(l)
    local de = l.listAttributes.delimiter
    if de == "OneParen" or de == "TwoParens" then
      local c = de == "OneParen" and "list-paren" or "list-parens"
      if l.listAttributes.start > 1 then
        return pandoc.Div({ l }, pandoc.Attr("", { c, "list-start" },
          { style = "--start: " .. (l.listAttributes.start - 1) }))
      end
      return pandoc.Div({ l }, { class = c })
    end
  end,
}

-- ═══════════════════════════════════════════════════════════════════════
--  Environments, tables, code (PDF)
-- ═══════════════════════════════════════════════════════════════════════
local ALIGN = { AlignLeft = "l", AlignCenter = "c", AlignRight = "r", AlignDefault = "l" }

local function cells(row)
  local t = {}
  for _, c in ipairs(row.cells) do table.insert(t, latex(c.contents)) end
  return table.concat(t, " & ") .. " \\\\"
end

-- `columns` (attribute of the enclosing div) gives the LaTeX column spec
-- when Markdown is not enough (p{..} columns); `spacing` is added after
-- each body row (\\[10pt]), e.g. for tables of matrices.
local function tabular_latex(tab, columns, spacing)
  local spec = columns
  if not spec then
    spec = ""
    for _, cs in ipairs(tab.colspecs) do spec = spec .. ALIGN[cs[1]] end
  end
  local l = { "\\begin{tabular}{@{}" .. spec .. "@{}}", "\\toprule" }
  for _, r in ipairs(tab.head.rows) do table.insert(l, cells(r)) end
  table.insert(l, "\\midrule")
  local rows = {}
  for _, body in ipairs(tab.bodies) do
    for _, r in ipairs(body.body) do table.insert(rows, cells(r)) end
  end
  for k, r in ipairs(rows) do
    if spacing and k < #rows then r = r .. "[" .. spacing .. "]" end
    table.insert(l, r)
  end
  table.insert(l, "\\bottomrule")
  table.insert(l, "\\end{tabular}")
  return table.concat(l, "\n")
end

-- Div #tab:x (numbered table, caption above) or .table-settings: the
-- caption is the text before the table.
local function split_table(div)
  local tab, cap = nil, pandoc.Inlines({})
  for _, b in ipairs(div.content) do
    if b.t == "Table" and not tab then
      tab = b
    elseif (b.t == "Para" or b.t == "Plain") and not tab then
      if #cap > 0 then cap:insert(pandoc.Space()) end
      cap:extend(b.content)
    end
  end
  return tab, cap
end

local function is_table_div(d)
  return d.identifier:match("^tab:") or has(d, "table-settings") or has(d, "tableau")
end

local tables_latex = {
  Div = function(d)
    if not is_table_div(d) then return nil end
    local tab, cap = split_table(d)
    if not tab then return nil end
    local t = tabular_latex(tab, attr(d, "columns", "colonnes"),
                            attr(d, "spacing", "espacement"))
    if d.identifier:match("^tab:") then
      -- three blocks: Quarto warns ("Raw LaTeX table found with non-tbl
      -- label") when \label and \begin{table} share one block
      return {
        pandoc.RawBlock("latex", "\\begin{table}[htbp]\n  \\centering\n  \\caption{"
          .. latex_inlines(cap) .. "}"),
        pandoc.RawBlock("latex", "  \\label{" .. d.identifier .. "}"),
        pandoc.RawBlock("latex", "  \\small\n" .. t .. "\n\\end{table}"),
      }
    end
    return pandoc.RawBlock("latex", "\\begin{center}\n" .. t .. "\n\\end{center}")
  end,
}

local tables_html = {
  Div = function(d)
    if not is_table_div(d) then return nil end
    local tab, cap = split_table(d)
    if not tab then return nil end
    if not d.identifier:match("^tab:") then return tab end
    local label = pandoc.Span(pandoc.Str(S.table .. " " .. (d.attributes.num or "")
      .. S.colon), { class = "figure-label" })
    local caption = pandoc.Inlines({ label, pandoc.Space() })
    caption:extend(cap)
    return pandoc.Div({
      pandoc.Div({ pandoc.Plain(caption) }, { class = "figure-caption table-caption" }),
      tab,
    }, { id = d.identifier, class = "table-book" })
  end,
}

local CODE_STYLES = { python = "stylePy", r = "styleR" }

local function code_latex(cb)
  for _, c in ipairs(cb.classes) do
    if c:match("ojs") then return {} end   -- interactive: web only
  end
  local opts = { "style=" .. (CODE_STYLES[cb.classes[1]] or "styleBase") }
  local cap = cb.attributes["caption"]
  if cap then table.insert(opts, "caption={" .. latex_inlines(md(cap)) .. "}") end
  if cb.identifier ~= "" then table.insert(opts, "label={" .. cb.identifier .. "}") end
  return pandoc.RawBlock("latex", "\\begin{lstlisting}[" ..
    table.concat(opts, ", ") .. "]\n" .. cb.text .. "\n\\end{lstlisting}")
end

-- Portrait (or TikZ figure) beside text. position="right": text on the
-- left, image on the right; width: fraction of the line taken by the image.
local function portrait_latex(d)
  local cap = latex_inlines(md(attr(d, "caption", "legende")))
  local credit = latex_inlines(md(d.attributes.credit))
  local src = d.attributes.src:gsub("^%.%./", "")
  local w = tonumber(attr(d, "width", "largeur") or "0.24")
  local image
  if src:match("%.tikz$") then
    image = "\\input{" .. src .. "}"
  else
    image = "\\includegraphics[width=\\linewidth]{" .. src .. "}"
  end
  if cap ~= "" or credit ~= "" then
    image = image .. "\\\\[3pt]\n{\\scriptsize " .. cap ..
      (credit ~= "" and ("\\\\\n " .. credit) or "") .. "\\par}"
  end
  local cell_image = "\\vspace{0pt}\n\\centering\n" .. image
  local cell_text = "\\vspace{0pt}\n" .. latex(d.content)
  local col_image = "p{" .. w .. "\\linewidth}"
  local col_text = "p{" .. (0.97 - w) .. "\\linewidth}"
  local sep = "@{\\hspace{0.03\\linewidth}}"
  local pos = d.attributes.position
  if pos == "right" or pos == "droite" then
    return pandoc.RawBlock("latex",
      "\\noindent\\begin{tabular}{@{}" .. col_text .. sep .. col_image .. "@{}}\n" ..
      cell_text .. "\n&\n" .. cell_image .. "\n\\end{tabular}")
  end
  return pandoc.RawBlock("latex",
    "\\noindent\\begin{tabular}{@{}" .. col_image .. sep .. col_text .. "@{}}\n" ..
    cell_image .. "\n&\n" .. cell_text .. "\n\\end{tabular}")
end

local function exercise_type(d)
  if has(d, "python") then return "python" end
  if has(d, "classroom") or has(d, "classe") then return "classroom" end
end

local blocks_latex = {
  Para = function(p)
    -- TikZ image alone, outside a figure: centred
    if #p.content == 1 and p.content[1].t == "Image" then
      return pandoc.RawBlock("latex", "\\begin{center}\n" ..
        image_latex(p.content[1]) .. "\n\\end{center}")
    end
  end,
  Table = function(tab)
    return pandoc.RawBlock("latex", "\\begin{center}\n" .. tabular_latex(tab)
      .. "\n\\end{center}")
  end,
  CodeBlock = code_latex,
  Div = function(d)
    local env = numbering.env_of(d)
    local id = d.identifier
    local lab = id ~= "" and ("\\label{" .. id .. "}") or ""
    local blocks = d.content
    if env == "exercise" then
      local t = exercise_type(d)
      prefix(blocks, "\\begin{exercise}" .. (t and ("[" .. t .. "]") or "") .. lab)
      suffix(blocks, "\\end{exercise}")
      return blocks
    elseif env then
      local title = latex_inlines(md(d.attributes.title or d.attributes.titre))
      prefix(blocks, "\\begin{" .. env .. "}{" .. title .. "}" .. lab)
      suffix(blocks, "\\end{" .. env .. "}")
      if d.attributes.needspace then
        blocks:insert(1, pandoc.RawBlock("latex",
          "\\Needspace{" .. d.attributes.needspace .. "\\baselineskip}"))
      end
      return blocks
    elseif has(d, "solution") then
      -- written verbatim to sol-chN.tex by the answers package: no blank
      -- line right after \begin{solution}
      return pandoc.RawBlock("latex", "\\begin{solution}\n" ..
        latex(blocks) .. "\n\\end{solution}")
    elseif has(d, "proof") or has(d, "excerpt") then
      local name = has(d, "proof") and "proof" or "excerpt"
      prefix(blocks, "\\begin{" .. name .. "}")
      suffix(blocks, "\\end{" .. name .. "}")
      return blocks
    elseif has(d, "portrait") then
      return portrait_latex(d)
    elseif has(d, "center") then
      blocks:insert(1, pandoc.RawBlock("latex", "\\begin{center}"))
      blocks:insert(pandoc.RawBlock("latex", "\\end{center}"))
      return blocks
    end
  end,
}

-- ═══════════════════════════════════════════════════════════════════════
--  Environments, tables, code (HTML)
-- ═══════════════════════════════════════════════════════════════════════
local ICONS = {
  python = '<i class="bi bi-laptop" aria-hidden="true"></i>',
  classroom = '<i class="bi bi-easel" aria-hidden="true"></i>',
}

local function icon(name)
  return pandoc.RawInline("html", ICONS[name] .. " ")
end

local function env_html(d, env)
  local label = pandoc.Inlines({})
  if env == "classroom" then label:insert(icon("classroom")) end
  if env == "tool" then label:insert(icon("python")) end
  label:insert(pandoc.Str(S[env] .. "\u{A0}" .. (d.attributes.num or "")))
  local head = pandoc.Inlines({
    pandoc.Span(label, { class = "env-label" }),
    pandoc.Span(md(d.attributes.title or d.attributes.titre), { class = "env-title" }) })
  return pandoc.Div({
    pandoc.Div({ pandoc.Plain(head) }, { class = "env-head" }),
    pandoc.Div(d.content, { class = "env-body" }),
  }, { id = d.identifier, class = "env env-" .. env })
end

local function exercise_html(d)
  local t = exercise_type(d)
  local label = pandoc.Inlines({})
  if t then label:insert(icon(t)) end
  label:insert(pandoc.Str(S.exercise .. "\u{A0}" .. (d.attributes.num or "") .. "."))
  local span = pandoc.Span(label, { class = "exercise-label" })
  local blocks = d.content
  local p = first_para(blocks)
  if p then
    p.content:insert(1, pandoc.Space())
    p.content:insert(1, span)
  else
    blocks:insert(1, pandoc.Plain({ span }))
  end
  return pandoc.Div(blocks, { id = d.identifier,
    class = "exercise" .. (t and (" exercise-" .. t) or "") })
end

local function proof_html(d)
  local blocks = d.content
  local p = first_para(blocks)
  local start = pandoc.Emph(pandoc.Str(S.proof .. "."))
  if p then
    p.content:insert(1, pandoc.Space())
    p.content:insert(1, start)
  else
    blocks:insert(1, pandoc.Plain({ start }))
  end
  local last = blocks[#blocks]
  local qed = pandoc.Span(pandoc.Str("∎"), { class = "qed" })
  if last and (last.t == "Para" or last.t == "Plain") then
    last.content:insert(qed)
  else
    blocks:insert(pandoc.Plain({ qed }))
  end
  -- "proof-book", not "proof": Quarto would add its own "Proof." label
  return pandoc.Div(blocks, { class = "proof-book" })
end

local function portrait_html(d)
  local cap = md(attr(d, "caption", "legende"))
  local credit = md(d.attributes.credit)
  if #credit > 0 then
    cap:insert(pandoc.LineBreak())
    cap:extend(credit)
  end
  local img = pandoc.Image({}, d.attributes.src, "", { class = "portrait-photo" })
  if tikz_name(d.attributes.src) then
    img = image_web(img)
    img.attributes["style"] = nil
  end
  local cell = { pandoc.Para({ img }) }
  if #cap > 0 then
    table.insert(cell, pandoc.Div({ pandoc.Plain(cap) }, { class = "portrait-caption" }))
  end
  local image = pandoc.Div(cell, { class = "portrait-image" })
  local text = pandoc.Div(d.content, { class = "portrait-text" })
  -- width (fraction of the line taken by the image), as in the PDF
  local w = tonumber(attr(d, "width", "largeur") or "")
  local style = w and { style = "--portrait-width:" .. (w * 100) .. "%" } or {}
  local pos = d.attributes.position
  if pos == "right" or pos == "droite" then
    return pandoc.Div({ text, image }, pandoc.Attr("", { "portrait", "portrait-right" }, style))
  end
  return pandoc.Div({ image, text }, pandoc.Attr("", { "portrait" }, style))
end

local function code_html(cb)
  local cap = cb.attributes["caption"]
  if not cap then return nil end
  local num = cb.attributes["num"] or ""
  cb.attributes["caption"] = nil
  cb.attributes["num"] = nil
  local caption = pandoc.Inlines({ pandoc.Span(pandoc.Str(S.listing .. "\u{A0}" .. num
    .. S.colon), { class = "listing-label" }), pandoc.Space() })
  caption:extend(md(cap))
  local classes = "listing" .. (cb.classes[1] == "python" and " listing-python" or "")
  local id = cb.identifier
  cb.identifier = ""
  return pandoc.Div({ pandoc.Div({ pandoc.Plain(caption) }, { class = "listing-caption" }), cb },
                    { id = id, class = classes })
end

local blocks_html = {
  Para = function(p)
    if #p.content == 1 and p.content[1].t == "Image" and tikz_name(p.content[1].src) then
      return pandoc.Div({ pandoc.Para({ image_web(p.content[1]) }) },
                        { class = "figure-book figure-no-caption" })
    end
  end,
  RawBlock = function(r)
    if r.format:match("tex") then
      if r.text:match("^\\begin{") then
        return pandoc.Para({ pandoc.Math("DisplayMath", math_web(r.text)) })
      end
      if not r.text:match("^\\[a-z]*skip$") and not r.text:match("^\\vspace")
         and r.text ~= "\\par" then
        warn("LaTeX block ignored in the web version: " .. r.text:sub(1, 60))
      end
      return {}
    end
  end,
  Table = function(t)
    t.classes:insert("table-booktabs")
    local cs = pandoc.List()
    for _, c in ipairs(t.colspecs) do cs:insert({ c[1] }) end
    t.colspecs = cs
    return t
  end,
  CodeBlock = code_html,
  Header = function(h)
    h.attributes["num"] = nil
    return h
  end,
  Div = function(d)
    local env = numbering.env_of(d)
    if env == "exercise" then return exercise_html(d)
    elseif env then return env_html(d, env)
    elseif has(d, "solution") then
      local blocks = pandoc.Blocks({ pandoc.RawBlock("html",
        '<details class="solution-details"><summary>' .. S.solution .. '</summary>') })
      blocks:extend(d.content)
      blocks:insert(pandoc.RawBlock("html", "</details>"))
      return pandoc.Div(blocks, { class = "solution-block" })
    elseif has(d, "proof") then
      return proof_html(d)
    elseif has(d, "excerpt") then
      return pandoc.Div(d.content, { class = "excerpt" })
    elseif has(d, "portrait") then
      return portrait_html(d)
    end
  end,
}

-- ═══════════════════════════════════════════════════════════════════════
--  Book structure (last pass, over the whole block list)
-- ═══════════════════════════════════════════════════════════════════════
local function numbered_chapters()
  local l = {}
  for _, info in pairs(index.files) do
    if info.chapter and info.chapter ~= pandoc.json.null then
      local title = ""
      for _, e in pairs(index.labels) do
        if e.type == "chapter" and e.file == info.html then title = e.title end
      end
      local appendix = info.appendix == true
      table.insert(l, { num = info.chapter, title = title, html = info.html,
        appendix = appendix, name = appendix and S.appendix or S.chapter })
    end
  end
  -- chapters (1, 2...) then appendices (A, B...)
  table.sort(l, function(a, b)
    if a.appendix ~= b.appendix then return b.appendix end
    if a.appendix then return a.num < b.num end
    return tonumber(a.num) < tonumber(b.num)
  end)
  return l
end

local function structure_latex(doc)
  local res = pandoc.Blocks({})
  local exercises_open = false
  local credits_title = S.credits
  local bib_title
  local blocks = doc.blocks
  local function close()
    if exercises_open then
      res:insert(pandoc.RawBlock("latex", "\\closeExercises"))
      exercises_open = false
    end
  end
  for i, b in ipairs(blocks) do
    local nxt = blocks[i + 1]
    if b.t == "Header" and b.level == 1 then
      close()
      if has(b, "preface") then
        credits_title = latex_inlines(b.content)
      elseif nxt and nxt.t == "Div" and nxt.identifier == "refs" then
        -- the bibliography prints its own heading, with this title
        bib_title = latex_inlines(b.content)
      elseif b.classes:includes("unnumbered") then
        local t = latex_inlines(b.content)
        res:insert(pandoc.RawBlock("latex", "\\chapter*{" .. t ..
          "}\n\\addcontentsline{toc}{chapter}{" .. t .. "}\n\\markboth{" .. t .. "}{}"))
      else
        res:insert(b)
      end
    elseif b.t == "Header" and (has(b, "exercises") or has(b, "exercices")) then
      close()
      res:insert(pandoc.RawBlock("latex", "\\openExercises"))
      exercises_open = true
    elseif b.t == "Div" and has(b, "credits") then
      -- cover (drawn by the class), credits page, table of contents
      res:insert(pandoc.RawBlock("latex",
        "\\makecover\n\n\\creditspage[" .. credits_title .. "]{%\n" ..
        latex(b.content) .. "}\n\n\\tableofcontents"))
    elseif b.t == "Div" and has(b, "book-solutions") then
      local l = {}
      for _, c in ipairs(numbered_chapters()) do
        table.insert(l, "\\chapterSolutions[" .. c.name .. "]{" .. c.num .. "}{"
          .. c.title .. "}")
      end
      res:insert(pandoc.RawBlock("latex", table.concat(l, "\n\n")))
    elseif b.t == "Div" and b.identifier == "refs" then
      res:insert(pandoc.RawBlock("latex", "\\printbibliography[heading=bibintoc" ..
        (bib_title and (", title={" .. bib_title .. "}") or "") .. "]"))
    else
      res:insert(b)
    end
  end
  close()
  doc.blocks = res
  return doc
end

local function mathjax_macros()
  local f = io.open(root .. "/latex/macros-mathjax.tex", "r")
  if not f then return nil end
  local l = {}
  for line in f:lines() do
    line = line:gsub("%%.*$", "")
    if line:match("%S") then table.insert(l, line) end
  end
  f:close()
  local tex = table.concat(l, "\n"):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
  return pandoc.RawBlock("html", '<div class="hidden mathjax-macros">\\[' .. tex .. '\\]</div>')
end

-- No-break spaces (web): each one is wrapped in a <span> whose style
-- (livrejs.scss) fixes font and width, so it looks the same in body
-- text, sans-serif headings, bold and italics.
local spaces_html = {
  Str = function(s)
    if not s.text:find("[\u{A0}\u{202F}]") then return nil end
    local res = pandoc.Inlines({})
    local start = 1
    for pos, c in utf8.codes(s.text) do
      if c == 0xA0 or c == 0x202F then
        if pos > start then res:insert(pandoc.Str(s.text:sub(start, pos - 1))) end
        res:insert(pandoc.Span(pandoc.Str("\u{A0}"),
          { class = c == 0xA0 and "nbsp" or "nnbsp" }))
        start = pos + #utf8.char(c)
      end
    end
    if start <= #s.text then res:insert(pandoc.Str(s.text:sub(start))) end
    return res
  end,
}

local function structure_html(doc)
  local res = pandoc.Blocks({})
  -- Macros at the top of <body>: MathJax processes the page in order, and
  -- the sidebar comes before the content.
  local m = mathjax_macros()
  if m then
    local before = doc.meta["include-before"] or pandoc.List({})
    if before.t ~= "MetaList" and pandoc.utils.type(before) ~= "List" then
      before = pandoc.List({ before })
    end
    table.insert(before, 1, pandoc.MetaBlocks({ m }))
    doc.meta["include-before"] = before
  end
  local blocks = doc.blocks
  local i = 1
  while i <= #blocks do
    local b, nxt = blocks[i], blocks[i + 1]
    -- ##### heading (\paragraph): run-in title at the start of the paragraph
    if b.t == "Header" and b.level >= 5 and nxt and nxt.t == "Para" then
      nxt.content:insert(1, pandoc.Space())
      nxt.content:insert(1, pandoc.Span(b.content,
        { id = b.identifier, class = "run-in-title" }))
      res:insert(nxt)
      i = i + 2
    elseif b.t == "Div" and has(b, "credits") then
      res:extend(b.content)
      i = i + 1
    elseif b.t == "Div" and has(b, "book-solutions") then
      res:insert(pandoc.Para({ pandoc.Str(S.solutions_intro) }))
      local depth = select(2, (current_html or ""):gsub("/", ""))
      local up = string.rep("../", depth)
      local items = {}
      for _, c in ipairs(numbered_chapters()) do
        local exos = {}
        for lab, e in pairs(index.labels) do
          if e.type == "exercise" and e.file == c.html then
            table.insert(exos, { lab = lab, num = e.num })
          end
        end
        table.sort(exos, function(a, b)
          return tonumber(a.num:match("%.(%d+)$")) < tonumber(b.num:match("%.(%d+)$"))
        end)
        if #exos > 0 then
          local t = pandoc.Inlines({ pandoc.Str(c.name .. " " .. c.num .. " — "
            .. c.title .. S.colon .. " ") })
          for k, e in ipairs(exos) do
            if k > 1 then t:insert(pandoc.Str(", ")) end
            t:insert(pandoc.Link(pandoc.Str(e.num), up .. c.html .. "#" .. e.lab))
          end
          table.insert(items, { pandoc.Plain(t) })
        end
      end
      if #items > 0 then res:insert(pandoc.BulletList(items)) end
      i = i + 1
    else
      res:insert(b)
      i = i + 1
    end
  end
  doc.blocks = res
  return doc
end

-- ═══════════════════════════════════════════════════════════════════════
--  Passes
-- ═══════════════════════════════════════════════════════════════════════
local set_language = {
  Meta = function(meta)
    if meta.lang then LANG = pandoc.utils.stringify(meta.lang) end
    S = numbering.strings(LANG)
    FR = numbering.language(LANG) == "fr"
  end,
}

-- .content-visible / .content-hidden blocks are resolved here, before the
-- other passes (Quarto would do it later): a block shown only for one
-- language or one format is unwrapped or removed, so that chapter
-- headings and .credits are found at the top level of the document.
local ACTIVE = {}
for p in (os.getenv("QUARTO_PROFILE") or ""):gmatch("[^,%s]+") do ACTIVE[p] = true end

local function format_matches(list)
  for f in list:gmatch("[^,%s]+") do
    if (HTML and f == "html") or (LATEX and (f == "pdf" or f == "latex")) then
      return true
    end
  end
  return false
end

local function profile_matches(list)
  for p in list:gmatch("[^,%s]+") do
    if ACTIVE[p] then return true end
  end
  return false
end

local resolve_visibility = {
  Div = function(d)
    local visible = d.classes:includes("content-visible")
    local hidden = d.classes:includes("content-hidden")
    if not (visible or hidden) then return nil end
    local a = d.attributes
    local keys = { "when-format", "unless-format", "when-profile", "unless-profile" }
    for k in pairs(a) do
      local known = false
      for _, x in ipairs(keys) do if k == x then known = true end end
      if not known then return nil end    -- other conditions: left to Quarto
    end
    local show = true
    if a["when-format"] then show = show and format_matches(a["when-format"]) end
    if a["unless-format"] then show = show and not format_matches(a["unless-format"]) end
    if a["when-profile"] then show = show and profile_matches(a["when-profile"]) end
    if a["unless-profile"] then show = show and not profile_matches(a["unless-profile"]) end
    if hidden then show = not show end
    return show and d.content or {}
  end,
}

if LATEX then
  return {
    set_language,
    resolve_visibility,
    inlines_latex,
    figures_latex,
    tables_latex,
    lists_latex,
    glue_lists,
    blocks_latex,
    { Pandoc = structure_latex },
  }
elseif HTML then
  return {
    set_language,
    resolve_visibility,
    { Pandoc = function(doc)
        return numbering.number(doc, current_chapter, true)
      end },
    inlines_html,
    figures_html,
    tables_html,
    lists_html,
    blocks_html,
    { Pandoc = structure_html },
    spaces_html,
  }
end
return {}
