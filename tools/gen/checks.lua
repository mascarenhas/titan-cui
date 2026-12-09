-- Post-emission checks over generated module text (design §8.2): name collisions and the
-- import DAG. Both report through an errors() collector with exact messages the self-test pins.

local checks = {}

local KEYWORDS = {
  ["and"] = true, ["break"] = true, ["defer"] = true, ["do"] = true, ["else"] = true, ["elseif"] = true,
  ["end"] = true, ["for"] = true, ["false"] = true, ["function"] = true, ["goto"] = true, ["if"] = true,
  ["in"] = true, ["local"] = true, ["nil"] = true, ["not"] = true, ["or"] = true, ["repeat"] = true,
  ["return"] = true, ["then"] = true, ["true"] = true, ["until"] = true, ["while"] = true,
  ["import"] = true, ["record"] = true, ["type"] = true, ["as"] = true, ["is"] = true,
  ["foreign"] = true, ["catch"] = true, ["finally"] = true, ["raise"] = true, ["const"] = true,
  ["owned"] = true, ["union"] = true, ["case"] = true, ["when"] = true, ["interface"] = true,
}

--- Every top-level declaration of a module is declared once, and none is a keyword or a name
-- the hand-written part of the namespace owns (`reserved`: name -> owner description).
function checks.module_names(module, text, errs, reserved)
  local seen = {}
  local n = 0
  for line in text:gmatch("[^\n]+") do
    n = n + 1
    local name = line:match("^function ([%w_]+)%(") or line:match("^record ([%w_]+)")
      or line:match("^local record ([%w_]+)") or line:match("^local function ([%w_]+)%(")
      or line:match("^function ([%w_]+[.:][%w_]+)%(") or line:match("^const ([%w_]+)")
    if name then
      if seen[name] then
        errs.add("cui.%s: generated name %s is declared twice (lines %d and %d)", module, name, seen[name], n)
      else
        seen[name] = n
      end
      if KEYWORDS[name] then errs.add("cui.%s: generated name %s is a Titan keyword", module, name) end
      if reserved and reserved[name] then
        errs.add("cui.%s: generated name %s collides with %s", module, name, reserved[name])
      end
    end
  end
end

--- Generated modules depend only on root `cui` (privately) and `cui.draw` (texture_of), never on a
-- generated sibling: siblings share records through root `cui` (design §2.6, §3).
local ALLOWED_IMPORTS = { ["cui.titan"] = true, ["cui.draw.titan"] = true, ["string"] = true }

function checks.import_dag(module, text, errs, generated)
  for path in text:gmatch('import "([^"]+)"') do
    if not ALLOWED_IMPORTS[path] then
      errs.add("cui.%s: imports %s (import DAG: generated modules import only cui.titan, cui.draw.titan and string)",
        module, path)
    end
  end
  local named = {}
  for sub in text:gmatch("%f[%w_.]cui%.(%l[%w_]*)%.%u") do
    if generated[sub] and sub ~= module and not named[sub] then
      named[sub] = true
      errs.add("cui.%s: names a type of the generated sibling cui.%s (import DAG: share it through root cui)",
        module, sub)
    end
  end
end

return checks
