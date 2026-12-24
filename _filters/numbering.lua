-- ═══════════════════════════════════════════════════════════════════════
--  numbering.lua — environments, translations and numbering
--
--  Shared by:
--    indexer.lua  (pre-render: label table of the whole book);
--    livrejs.lua  (HTML render: numbers shown on each page).
--  In the PDF, LaTeX numbers everything (latex/livrejs.cls): the rules
--  below mirror the counters of the class and must stay in sync with it.
-- ═══════════════════════════════════════════════════════════════════════

local M = {}

-- ── Environments ─────────────────────────────────────────────────────────
-- Canonical name -> counter. Theorem, proposition, lemma and corollary
-- share one counter, as in livrejs.cls.
M.counter = {
  theorem = "thm", proposition = "thm", lemma = "thm", corollary = "thm",
  definition = "definition", example = "example", remark = "remark",
  historical = "historical", classroom = "classroom", tool = "tool",
  algorithm = "algorithm", exercise = "exercise",
}

-- French class names accepted as aliases (::: {.exercice} = ::: {.exercise})
M.alias = {
  exercice = "exercise", algorithme = "algorithm", outil = "tool",
  secondaire = "classroom", remarque = "remark",
  exemple = "example", lemme = "lemma", corollaire = "corollary",
  theoreme = "theorem", historique = "historical",
  -- other blocks
  extrait = "excerpt", demonstration = "proof",
}

-- Canonical name of a class (alias resolved), or the class itself
function M.canonical(c)
  return M.alias[c] or c
end

-- Canonical environment of a Div, or nil. An exercise may also carry a
-- type class (.python, .classroom): "exercise" wins.
function M.env_of(div)
  for _, c in ipairs(div.classes) do
    if M.canonical(c) == "exercise" then return "exercise" end
  end
  for _, c in ipairs(div.classes) do
    local k = M.canonical(c)
    if M.counter[k] then return k end
  end
end

-- True if the Div has class c (canonical name or one of its aliases)
function M.has(div, c)
  for _, k in ipairs(div.classes or {}) do
    if M.canonical(k) == c then return true end
  end
  return false
end

-- ── Translations ─────────────────────────────────────────────────────────
-- Every word the filter writes into a page. The PDF has its own copy in
-- latex/livrejs.cls (same words): keep both in sync.
local STRINGS = {
  en = {
    theorem = "Theorem", proposition = "Proposition", lemma = "Lemma",
    corollary = "Corollary", definition = "Definition", example = "Example",
    remark = "Remark", historical = "Historical note",
    classroom = "In the classroom", tool = "Tool", algorithm = "Algorithm",
    exercise = "Exercise", proof = "Proof", figure = "Figure",
    table = "Table", listing = "Listing", solution = "Solution",
    chapter = "Chapter", appendix = "Appendix",
    credits = "About this book",
    solutions_intro = "In the web version, each solution sits right below "
      .. "its exercise: click “Solution” to reveal it. The exercises of "
      .. "each chapter:",
    colon = ":",            -- after a caption label
    unknown_label = "??",
  },
  fr = {
    theorem = "Théorème", proposition = "Proposition", lemma = "Lemme",
    corollary = "Corollaire", definition = "Définition", example = "Exemple",
    remark = "Remarque", historical = "Note historique",
    classroom = "Pour la classe", tool = "Outil", algorithm = "Algorithme",
    exercise = "Exercice", proof = "Démonstration", figure = "Figure",
    table = "Table", listing = "Programme", solution = "Solution",
    chapter = "Chapitre", appendix = "Annexe",
    credits = "À propos de ce livre",
    solutions_intro = "Dans la version web, chaque solution se trouve sous "
      .. "son exercice : il suffit de cliquer sur «\u{202F}Solution\u{202F}». "
      .. "Les exercices de chaque chapitre\u{A0}:",
    colon = "\u{A0}:",      -- French: no-break space before the colon
    unknown_label = "??",
  },
}

-- Language code ("fr", "fr-CA", "en-US"...) -> "fr" or "en"
function M.language(lang)
  lang = (lang or "en"):lower()
  if lang:match("^fr") then return "fr" end
  return "en"
end

-- Translation table for a language code
function M.strings(lang)
  return STRINGS[M.language(lang)]
end

-- ── Numbering ────────────────────────────────────────────────────────────
-- Math environments numbered by LaTeX
local NUMBERED = { equation = true, align = true, gather = true,
                   multline = true, flalign = true, alignat = true }

-- For a LaTeX math environment, the list of its numbered lines:
-- { {label = "eq:x" or nil}, ... }
function M.equations(tex)
  local env = tex:match("^%s*\\begin{([%a%*]+)}")
  if not env or not NUMBERED[env] then return {} end
  local body = tex:gsub("^%s*\\begin{%a+%*?}", ""):gsub("\\end{%a+%*?}%s*$", "")
  if env == "equation" or env == "multline" then
    return { { label = body:match("\\label{([^}]*)}") } }
  end
  local res = {}
  body = body .. "\\\\"
  for line in body:gmatch("(.-)\\\\") do
    if line:match("%S") and not line:match("\\nonumber")
       and not line:match("\\notag") then
      table.insert(res, { label = line:match("\\label{([^}]*)}") })
    end
  end
  return res
end

local function is_tex(f)
  return f == "tex" or f == "latex"
end

-- Numbers one chapter. `chapter` is the displayed number ("3", "A") or nil
-- for an unnumbered chapter. Numbers are stored in the "num" attribute of
-- the elements; if `math_html` is true, numbered math environments are
-- replaced by MathJax formulas carrying \tag. Returns the document and the
-- label table { label = {num, type} }.
function M.number(doc, chapter, math_html)
  local c = {}
  local sec = { 0, 0 }
  local labels = {}
  local prefix = chapter and (chapter .. ".") or ""

  local function next_num(name)
    c[name] = (c[name] or 0) + 1
    return prefix .. c[name]
  end

  local function note(id, num, type)
    if id and id ~= "" then labels[id] = { num = num, type = type } end
  end

  local function math_env(text)
    local eqs = M.equations(text)
    if #eqs == 0 then return nil end
    local nums = {}
    for _, e in ipairs(eqs) do
      local n = next_num("equation")
      table.insert(nums, n)
      note(e.label, n, "equation")
    end
    if not math_html then return nil end
    -- MathJax: explicit \tag, anchors for cross-references
    local k = 0
    local anchors = {}
    local t = text:gsub("\\label{([^}]*)}", function(l)
      table.insert(anchors, pandoc.Span({}, { id = l }))
      return ""
    end)
    t = t:gsub("\\begin{(%a+)}", "\\begin{%1*}", 1)
         :gsub("\\end{(%a+)}%s*$", "\\end{%1*}")
    if #nums == 1 and (t:match("^%s*\\begin{equation") or
                       t:match("^%s*\\begin{multline")) then
      t = t:gsub("\\end{", "\\tag{" .. nums[1] .. "}\\end{", 1)
    else
      t = t .. "\\\\"
      t = t:gsub("(.-)\\\\", function(line)
        if line:match("\\end{") then return line end
        if line:match("%S") and not line:match("\\nonumber")
           and not line:match("\\notag") then
          k = k + 1
          return line .. "\\tag{" .. nums[k] .. "}\\\\"
        end
        return line .. "\\\\"
      end)
    end
    local res = anchors
    table.insert(res, pandoc.Math("DisplayMath", t))
    return res
  end

  local filter = {
    traverse = "topdown",
    Header = function(h)
      if h.level == 1 or h.classes:includes("unnumbered") then return nil end
      local n
      if h.level == 2 then
        sec[1] = sec[1] + 1; sec[2] = 0
        n = prefix .. sec[1]
      elseif h.level == 3 then
        sec[2] = sec[2] + 1
        n = prefix .. sec[1] .. "." .. sec[2]
      else
        return nil
      end
      h.attributes["num"] = n
      note(h.identifier, n, "section")
      return h
    end,
    Div = function(d)
      local env = M.env_of(d)
      local n, type
      if env then
        n = next_num(M.counter[env]); type = env
      elseif d.identifier:match("^fig:") then
        n = next_num("figure"); type = "figure"
      elseif d.identifier:match("^tab:") then
        n = next_num("table"); type = "table"
      else
        return nil
      end
      d.attributes["num"] = n
      note(d.identifier, n, type)
      return d
    end,
    CodeBlock = function(cb)
      if cb.attributes["caption"] then
        cb.attributes["num"] = next_num("listing")
        note(cb.identifier, cb.attributes["num"], "listing")
        return cb
      end
    end,
    RawInline = function(r)
      if is_tex(r.format) then return math_env(r.text) end
    end,
    RawBlock = function(r)
      if is_tex(r.format) then
        local res = math_env(r.text)
        if res then return pandoc.Para(res) end
      end
    end,
  }
  doc = doc:walk(filter)
  return doc, labels
end

return M
