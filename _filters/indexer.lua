-- indexer.lua — records the labels of one chapter and their numbers.
-- Called by _scripts/pre-render.py:
--   quarto pandoc chap.qmd -L _filters/indexer.lua -M chapter=3 \
--          -M output=file.json -t json -o /dev/null
local dir = PANDOC_SCRIPT_FILE:match("(.*[/\\])") or "./"
package.path = dir .. "?.lua;" .. package.path
local numbering = require("numbering")

function Pandoc(doc)
  local chap = doc.meta.chapter and pandoc.utils.stringify(doc.meta.chapter)
  if chap == "" then chap = nil end
  local _, labels = numbering.number(doc, chap, false)
  -- the chapter itself
  for _, b in ipairs(doc.blocks) do
    if b.t == "Header" and b.level == 1 and b.identifier ~= "" then
      labels[b.identifier] = { num = chap or "", type = "chapter",
                               title = pandoc.utils.stringify(b.content) }
    end
  end
  local out = pandoc.utils.stringify(doc.meta.output)
  local f = assert(io.open(out, "w"))
  f:write(pandoc.json.encode(labels))
  f:close()
  return doc
end
