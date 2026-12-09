-- Titan prose from CUI's C documentation (design §6; fact-check F26–F32). The catalog's doc
-- strings describe the C API: they name C constants, macros, functions and structs, and use
-- `NULL` and `-1`. Every generated comment and reference line goes through `prose.fix`, which
-- spells those names as the public Titan names and refuses what it cannot translate:
-- - `CUI_FILL`, `CUI_PX(n)`, `CUI_RGB(hex)`, … become `cui.FILL`, `cui.px(n)`, `cui.rgb(hex)`;
-- - `CUI_<NAME>` becomes `cui.<NAME>` (`app.<NAME>` for cui_app.h), `CUI_ICON_<X>` `icons.<X>`;
-- - `cui_<fn>` becomes the Titan function, `cui_<struct>` the Titan record;
-- - `NULL` becomes `nil` where the Titan slot is optional.
-- Anything left is an error naming `overrides.doc_names` or `overrides.docs`.

local prose = {}
local json_null

local MACROS = {
  CUI_FILL = "cui.FILL", CUI_FIT = "cui.FIT",
}
local CALL_MACROS = { CUI_PX = "cui.px", CUI_PCT = "cui.pct", CUI_RGB = "cui.rgb", CUI_RGBA = "cui.rgba" }

local function add_enum_names(names, api, ov)
  local app_header = "cui_app.h"
  local function put(cname, header)
    local t = cname:gsub("^CUI_", "")
    names[cname] = (header == app_header and "app." or "cui.") .. t
  end
  for name, e in pairs(api.enums or {}) do
    if not (ov.skip_enums and ov.skip_enums[name]) then
      for _, v in ipairs(e.values) do put(v.name, e.header) end
    end
  end
  for _, e in ipairs(api.unnamed_enums or {}) do
    for _, v in ipairs(e.values) do
      if not (ov.skip_constants and ov.skip_constants[v.name]) then put(v.name, e.header) end
    end
  end
  for name, c in pairs(api.constants or {}) do put(name, c.header) end
  for _, c in ipairs(api.colors or {}) do
    if c.params == nil or c.params == json_null then names[c.name] = "cui." .. c.name:gsub("^CUI_", "") end
  end
  for _, c in ipairs(ov.extra_constants or {}) do names[c.name] = "cui." .. c.name:gsub("^CUI_", "") end
end

--- The resolver for one generation: C identifier -> Titan spelling.
function prose.setup(ctx, plans, json)
  json_null = json.null
  local m, ov = ctx.m, ctx.ov
  local names = {}
  add_enum_names(names, m.api, ov)
  local icons = {}
  for _, icon in ipairs(m.api.icons or {}) do icons[icon.name] = "icons." .. icon.name:gsub("^CUI_ICON_", "") end
  local fns = {}
  for _, p in pairs(plans) do
    if p.kind == "call" then
      local c = p.calls[1]
      fns[c.sym] = p.module .. "." .. c.tname
    elseif p.kind == "scope" then
      local fam = p.family
      fns[fam.begin] = p.module .. ".begin_" .. fam.name
      fns[fam.end_] = p.module .. ".end_" .. fam.name
    end
  end
  local structs = {}
  for sname, r in pairs(ctx.records or {}) do
    structs[sname] = (r.owner == "cui" and "cui." or (r.owner .. ".")) .. r.name
  end
  for k, v in pairs(ov.doc_names or {}) do
    ctx.used.doc_names = ctx.used.doc_names or {}
    if v == false then names[k] = false else names[k] = v end
  end
  ctx.prose = { names = names, icons = icons, fns = fns, structs = structs, doc_names = ov.doc_names or {} }
end

local function unresolved(ctx, where, id, problems)
  problems[#problems + 1] = string.format("%s: prose names the C identifier %s (add overrides.doc_names)", where, id)
end

--- Translate one doc string. `optional`: the Titan slot is optional, so C's NULL is nil.
-- Returns the text and a list of problems (empty when the text is clean Titan prose).
function prose.fix(ctx, text, where, optional)
  if not text then return nil, {} end
  local P = ctx.prose
  local problems = {}
  if not P then return text, problems end
  local function curated(id)
    local v = P.doc_names[id]
    if v ~= nil then
      ctx.used.doc_names = ctx.used.doc_names or {}
      ctx.used.doc_names[id] = true
    end
    return v
  end
  -- call-like macros first, keeping their argument text
  text = text:gsub("(CUI_[A-Z0-9_]+)%(([^()]*)%)", function(id, arg)
    local c = curated(id .. "()")
    if c then return c:gsub("%%s", arg) end
    if CALL_MACROS[id] then return CALL_MACROS[id] .. "(" .. arg .. ")" end
    return nil
  end)
  -- wildcards: `CUI_ICON_*`, `CUI_REGEX_*`, a bare trailing `CUI_TOUR_`
  text = text:gsub("CUI_ICON_%*?%f[^%w_*]", "icons.*")
  text = text:gsub("(CUI_[A-Z0-9]+_)%*?%f[^%w_*]", function(prefix)
    local c = curated(prefix)
    if c then return c end
    local t = prefix:gsub("^CUI_", "")
    for cname, tname in pairs(P.names) do
      if tname and cname:sub(1, #prefix) == prefix then return "cui." .. t .. "*" end
    end
    return nil
  end)
  text = text:gsub("%f[%w_]CUI_[A-Z0-9_]*[A-Z0-9]%f[^%w_]", function(id)
    local c = curated(id)
    if c then return c end
    if MACROS[id] then return MACROS[id] end
    if P.icons[id] then return P.icons[id] end
    if P.names[id] then return P.names[id] end
    return nil
  end)
  text = text:gsub("%f[%w_.]cui_[a-z0-9_]*[a-z0-9]%f[^%w_]", function(id)
    local c = curated(id)
    if c then return c end
    if P.fns[id] then return P.fns[id] end
    if P.structs[id] then return P.structs[id] end
    return nil
  end)
  -- C dereferences (`*index`, `(*x, *y)`) name the Titan parameter itself
  text = text:gsub("([%s(])%*([%a_][%w_]*)", "%1`%2`"):gsub("^%*([%a_][%w_]*)", "`%1`")
  for id in text:gmatch("%f[%w_]CUI_[A-Z0-9_]+") do unresolved(ctx, where, id, problems) end
  for id in text:gmatch("%f[%w_.]cui_[a-z0-9_]+") do unresolved(ctx, where, id, problems) end
  if text:find("NULL", 1, true) then
    if optional then
      text = text:gsub("`?NULL`? keeps", "omitting it keeps"):gsub("([.!?] )`?NULL`?: ", "%1Omitted: ")
        :gsub("^`?NULL`?: ", "Omitted: "):gsub("`?NULL`?: ", "omitted: ")
        :gsub("[Mm]ay be `?NULL`?", "may be omitted"):gsub("`NULL`", "`nil`"):gsub("%f[%w_]NULL%f[^%w_]", "`nil`")
    else
      problems[#problems + 1] = where .. ": prose says NULL but the Titan slot is not optional (add overrides.docs)"
    end
  end
  return text, problems
end

return prose
