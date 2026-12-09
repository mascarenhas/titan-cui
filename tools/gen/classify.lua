-- §2.2 classes for every unit of the joined model: call views, C symbols, scope families,
-- opts structs, data structs, typedefs, categories and pages. Every unit gets exactly one
-- class; an unclassified or contradictory unit fails generation (exit 2).

local util = require("gen.util")

local classify = {}

-- §2.3 category -> generated module (normative).
classify.CATEGORY_MODULE = {
  basics = "controls", actions = "controls", selection = "controls", feedback = "controls",
  inputs = "inputs", pickers = "inputs",
  overlays = "overlay",
  navigation = "navigation",
  data = "data",
  charts = "charts",
  planning = "planning",
  social = "social", motion = "social",
  ai = "ai",
  devtools = "devtools",
  instruments = "instruments", canvas = "instruments",
}

-- The generated Tier 2 modules (§0.1) and the hand Tier 1 modules (Titan module names).
classify.GENERATED = util.set({ "controls", "inputs", "navigation", "overlay", "data", "charts", "planning",
  "devtools", "ai", "instruments", "social" })
classify.HAND = util.set({ "cui", "app", "layout", "theme", "draw", "files", "web", "icons" })

function classify.titan_module(m)
  if m == "cui" then return "cui" end
  return "cui." .. m
end

-- "hand:<m>" / "private:<m>" / "<m>" -> kind, module
local function placement(text, where, errs)
  local kind, mod = text:match("^(%a+):([%a_]+)$")
  if kind == nil then kind, mod = "gen", text end
  if kind == "gen" and not classify.GENERATED[mod] then
    errs.add("%s: `%s` is not a generated module", where, text); return nil
  end
  if (kind == "hand" or kind == "private") and not classify.HAND[mod] then
    errs.add("%s: `%s` is not a hand module", where, text); return nil
  end
  if kind ~= "gen" and kind ~= "hand" and kind ~= "private" then
    errs.add("%s: unknown placement `%s`", where, text); return nil
  end
  return kind, mod
end

-- Block-family macros of cui.h: name -> { open = "always"|"if_true", begin = sym, end_ = sym }.
local function scope_macros(root)
  local text = util.read_file(root .. "/vendor/cui/include/cui/cui.h") or util.fail("cannot read cui.h")
  local macros = {}
  for line in text:gmatch("[^\n]+") do
    local name, kind, body = line:match("^#define%s+(cui_[%w_]+)%(.-%)%s+CUI__SCOPE(_?I?F?)%((.*)%)%s*$")
    if name then
      local b = body:match("^(cui_[%w_]+)%s*%(")
      local e = body:match(",%s*(cui_[%w_]+)%s*%([^,]*%)%s*$")
      macros[name] = { open = kind == "_IF" and "if_true" or "always", begin = b, end_ = e }
    end
  end
  return macros
end

-- Strips qualifiers and one level of pointer: "const cui_series *" -> "cui_series", "*"
local function base_of(t)
  local b = t:gsub("^const ", ""):gsub(" const$", "")
  local stars = select(2, b:gsub("%*", ""))
  b = b:gsub("%s*%*", ""):gsub("const ", ""):gsub("%s+$", "")
  return b, stars
end
classify.base_of = base_of

function classify.run(m, ov, root)
  local errs = util.errors()
  local c = {
    view = {}, symbol = {}, family = {}, family_names = {}, opts = {}, data = {}, typedef = {},
    category = {}, page = {}, by_module = {}, macros = scope_macros(root),
  }

  -- Excluded and subsumed symbols.
  local excluded = {}
  for sym, reason in pairs(ov.excluded) do
    if not m.fns[sym] then errs.add("overrides.excluded: %s is not a C function", sym) end
    if not reason:match("^[%w%-]+: .+") then errs.add("overrides.excluded[%s]: reason must be `slug: sentence`", sym) end
    excluded[sym] = reason
  end
  local subsumed_sym, subsumed_view = {}, {}
  local in_view = {}
  for _, name in ipairs(m.view_names) do for _, sym in ipairs(m.views[name].symbols) do in_view[sym] = true end end
  for unit, by in pairs(ov.subsumed) do
    if m.fns[unit] and not in_view[unit] then subsumed_sym[unit] = by   -- a C-only twin
    elseif m.views[unit] then subsumed_view[unit] = by
    else errs.add("overrides.subsumed: %s is neither a view nor a C function", unit) end
    if not (m.views[by] or m.fns[by]) then errs.add("overrides.subsumed[%s]: %s does not exist", unit, by) end
  end

  -- Scope families: block views, then name-paired manual begin/end.
  local family_of_sym = {}
  for _, name in ipairs(m.view_names) do
    local v = m.views[name]
    if v.block then
      local fam = name:gsub("^cui_", "")
      local mac = c.macros[name]
      if not mac then
        errs.add("block view %s has no CUI__SCOPE macro in cui.h", name)
      elseif mac.begin ~= v.symbols[1] or mac.end_ ~= v.symbols[2] then
        errs.add("block view %s: macro pairs %s/%s, catalog %s/%s", name, tostring(mac.begin), tostring(mac.end_),
          v.symbols[1], tostring(v.symbols[2]))
      end
      local f = { name = fam, kind = "block", view = name, begin = v.symbols[1], end_ = v.symbols[2],
                  open = mac and mac.open or "always" }
      c.family[fam] = f
      family_of_sym[v.symbols[1]] = family_of_sym[v.symbols[1]] or {}
      family_of_sym[v.symbols[2]] = family_of_sym[v.symbols[2]] or {}
      table.insert(family_of_sym[v.symbols[1]], fam)
      table.insert(family_of_sym[v.symbols[2]], fam)
    end
  end
  for _, sym in ipairs(m.fn_names) do
    local stem = sym:match("^(cui_.-)_begin_ex$") or sym:match("^(cui_.-)_begin$")
    if stem and not family_of_sym[sym] and m.fns[stem .. "_end"] and not excluded[sym] then
      local fam = stem:gsub("^cui_", "")
      if c.family[fam] then errs.add("manual family %s collides with a block family", fam) end
      local pol = ov.scope_policy[fam]
      if not pol then errs.add("manual scope family %s (%s/%s_end) needs overrides.scope_policy", fam, sym, stem) end
      c.family[fam] = { name = fam, kind = "manual", begin = sym, end_ = stem .. "_end",
                        open = pol and pol.open or "always", policy = pol }
      family_of_sym[sym] = { fam }
      family_of_sym[stem .. "_end"] = family_of_sym[stem .. "_end"] or {}
      table.insert(family_of_sym[stem .. "_end"], fam)
    end
  end
  for fam, pol in pairs(ov.scope_policy) do
    local f = c.family[fam]
    if not f then errs.add("overrides.scope_policy: %s is not a scope family", fam)
    else
      if f.kind == "block" and pol.open ~= f.open then
        errs.add("overrides.scope_policy[%s]: open = %s disagrees with the macro (%s)", fam, tostring(pol.open), f.open)
      end
      if pol.open ~= "always" and pol.open ~= "if_true" then errs.add("overrides.scope_policy[%s]: bad open", fam) end
      if not pol.cite then errs.add("overrides.scope_policy[%s]: needs a citation", fam) end
      f.policy = pol
    end
  end
  c.family_names = util.sorted_keys(c.family)

  -- View placement.
  local function view_place(v)
    local o = ov.module_of[v.name]
    if o then return placement(o, "overrides.module_of[" .. v.name .. "]", errs) end
    if v.category then return "gen", classify.CATEGORY_MODULE[v.category] end
    local s = v.section and ov.tier1_sections[v.section]
    if s then return placement(s, "overrides.tier1_sections[" .. v.section .. "]", errs) end
    return nil
  end

  for _, name in ipairs(m.view_names) do
    local v = m.views[name]
    local entry = { name = name }
    local all_excluded = #v.symbols > 0
    for _, sym in ipairs(v.symbols) do if not excluded[sym] then all_excluded = false end end
    if v.deprecated and not all_excluded then errs.add("view %s is deprecated upstream: exclude its symbol", name) end
    local fam
    for _, sym in ipairs(v.symbols) do
      for _, f in ipairs(family_of_sym[sym] or {}) do
        if v.block and c.family[f].view == name then fam = f end
      end
    end
    if all_excluded then
      entry.class, entry.reason = "excluded", excluded[v.symbols[1]]
    elseif subsumed_view[name] then
      entry.class, entry.by = "subsumed", subsumed_view[name]
    else
      -- a begin/end view of a family is a scope part (a manual family's begin view represents it)
      local part
      if not v.block then
        for _, sym in ipairs(v.symbols) do
          for _, f in ipairs(family_of_sym[sym] or {}) do part = part or f end
        end
      end
      local kind, mod = view_place(v)
      if part and not (c.family[part].kind == "manual" and c.family[part].begin == v.symbols[1]) then
        entry.class, entry.family, entry.kind, entry.module = "scope_part", part, kind, mod
      elseif not kind then
        errs.add("view %s (section %q) is unclassified: add overrides.module_of or tier1_sections", name,
          tostring(v.section))
      else
        entry.kind, entry.module = kind, mod
        if v.block then
          entry.class, entry.family = "scope", fam
        elseif part then
          entry.class, entry.family = "scope", part
          c.family[part].view = name
        elseif next(v.fixed) then
          entry.class = "fixed_view"
        else
          entry.class = kind
        end
      end
    end
    c.view[name] = entry
  end

  -- Families take their placement from their representative view; parts must agree.
  for _, fam in ipairs(c.family_names) do
    local f = c.family[fam]
    local rep = f.view and c.view[f.view]
    if not rep then errs.add("scope family %s has no view", fam)
    elseif rep.class ~= "excluded" then
      f.kind_place, f.module = rep.kind, rep.module
    end
  end
  for _, name in ipairs(m.view_names) do
    local e = c.view[name]
    if e.class == "scope_part" then
      local f = c.family[e.family]
      -- parts follow their family (an `_end` view is often uncategorized)
      if f.module then e.kind, e.module = f.kind_place, f.module
      else errs.add("scope part %s: family %s is not placed", name, e.family) end
    end
  end

  -- Symbols: excluded / subsumed / derived from their views.
  for _, sym in ipairs(m.fn_names) do
    local s = { name = sym, views = {} }
    if excluded[sym] then
      s.class, s.reason = "excluded", excluded[sym]
    elseif subsumed_sym[sym] then
      s.class, s.by = "subsumed", subsumed_sym[sym]
    else
      local places = {}
      for _, vname in ipairs(m.view_names) do
        local v = m.views[vname]
        for _, vs in ipairs(v.symbols) do
          if vs == sym then
            s.views[#s.views + 1] = vname
            local e = c.view[vname]
            if e.kind then places[e.kind .. ":" .. e.module] = true end
          end
        end
      end
      local list = util.sorted_keys(places)
      if #list == 0 then
        errs.add("C symbol %s has no placed view (views: %s)", sym, table.concat(s.views, ","))
      elseif #list > 1 then
        errs.add("C symbol %s is placed in several modules: %s", sym, table.concat(list, ", "))
      else
        local kind, mod = list[1]:match("^(%a+):(.+)$")
        s.class = kind == "private" and "private" or "bound"
        s.kind, s.module = kind, mod
      end
    end
    c.symbol[sym] = s
  end

  -- Categories and modules.
  for _, cat in ipairs(m.api.categories) do
    local mod = classify.CATEGORY_MODULE[cat.id]
    if not mod then errs.add("category %s has no module", cat.id) end
    c.category[cat.id] = mod
  end

  -- Pages: documented by a placed call, or a concept page (overrides.page_links), or excluded.
  local page_views = {}
  for _, name in ipairs(m.view_names) do
    local v = m.views[name]
    if v.page then page_views[v.page] = page_views[v.page] or {}; table.insert(page_views[v.page], name) end
  end
  for _, pg in ipairs(util.sorted_keys(m.api.pages)) do
    local live = {}
    for _, vname in ipairs(page_views[pg] or {}) do
      local e = c.view[vname]
      if e.class ~= "excluded" and e.class ~= "subsumed" then live[#live + 1] = vname end
    end
    local link = ov.page_links[pg]
    if link and #live > 0 then errs.add("overrides.page_links[%s]: the page already links calls", pg) end
    if #live > 0 then
      c.page[pg] = { class = "documented", views = live }
    elseif link then
      for _, vname in ipairs(link) do
        if not m.views[vname] then errs.add("overrides.page_links[%s]: %s is not a view", pg, vname) end
      end
      c.page[pg] = { class = "concept", views = link, note = link.note }
    else
      c.page[pg] = { class = "excluded", reason = "no-bound-call: every linked call is excluded" }
    end
  end
  for pg in pairs(ov.page_links) do
    if not m.api.pages[pg] then errs.add("overrides.page_links: %s is not a page", pg) end
  end

  errs.check("classification")
  return c
end

return classify
