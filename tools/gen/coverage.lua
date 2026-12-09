-- gen/coverage.json (design §2.2, addendum §1): the class of every unit of the joined model,
-- per-target public reachability, and C-symbol provenance proven from the emitted and hand
-- sources: `public fn -> ffi.<sym>` or `public fn -> cui.call_<sym> -> ffi.<sym>` (root adapter).

local util = require("gen.util")
local types = require("gen.types")

local coverage = {}

------------------------------------------------------------------------------------------ JSON

local function encode(v, indent, out)
  indent = indent or ""
  local t = type(v)
  if t == "table" then
    if v[1] ~= nil or next(v) == nil and getmetatable(v) == "array" then
      if #v == 0 then out[#out + 1] = "[]"; return end
      local simple = true
      for _, x in ipairs(v) do if type(x) == "table" then simple = false end end
      if simple then
        local parts = {}
        for _, x in ipairs(v) do local o = {}; encode(x, "", o); parts[#parts + 1] = table.concat(o) end
        local line = "[" .. table.concat(parts, ", ") .. "]"
        if #line + #indent < 110 then out[#out + 1] = line; return end
      end
      out[#out + 1] = "[\n"
      for i, x in ipairs(v) do
        out[#out + 1] = indent .. "  "
        encode(x, indent .. "  ", out)
        out[#out + 1] = (i < #v) and ",\n" or "\n"
      end
      out[#out + 1] = indent .. "]"
      return
    end
    local keys = util.sorted_keys(v)
    if #keys == 0 then out[#out + 1] = "{}"; return end
    out[#out + 1] = "{\n"
    for i, k in ipairs(keys) do
      out[#out + 1] = indent .. "  " .. string.format("%q", tostring(k)):gsub("\\\n", "\\n") .. ": "
      encode(v[k], indent .. "  ", out)
      out[#out + 1] = (i < #keys) and ",\n" or "\n"
    end
    out[#out + 1] = indent .. "}"
  elseif t == "string" then
    out[#out + 1] = (string.format("%q", v):gsub("\\\n", "\\n"):gsub("\\(%d+)", function(d)
      return string.format("\\u%04x", tonumber(d)) end))
  elseif t == "number" then
    out[#out + 1] = (math.type(v) == "integer") and tostring(v) or string.format("%.17g", v)
  elseif t == "boolean" then
    out[#out + 1] = tostring(v)
  else
    out[#out + 1] = "null"
  end
end

function coverage.encode(v)
  local out = {}
  encode(v, "", out)
  return table.concat(out) .. "\n"
end

------------------------------------------------------------------------------------------ sources

-- Public and local function blocks of a Titan source text (column-0 `function`/`end` style),
-- with the C symbols and root adapters each references.
local function function_blocks(text)
  local blocks, cur = {}, nil
  for line in (text .. "\n"):gmatch("(.-)\n") do
    local name = line:match("^function%s+([%w_.:]+)%s*%(") 
    local lname = line:match("^local%s+function%s+([%w_.:]+)%s*%(")
    if name or lname then
      cur = { name = name or lname, public = name ~= nil, ffi = {}, adapters = {} }
      blocks[#blocks + 1] = cur
    end
    if cur then
      for sym in line:gmatch("ffi%.(cui_[%w_]+)") do cur.ffi[sym] = true end
      for sym in line:gmatch("cui%.call_(cui_[%w_]+)") do cur.adapters[sym] = true end
      if line:match("^end%s*$") then cur = nil end
    end
  end
  return blocks
end
coverage.function_blocks = function_blocks

-- Target of a source file name: "shared", "native" or "browser".
local function target_of(path)
  if path:match("%.native%.titan$") or path:match("%.linux%.titan$") then return "native" end
  if path:match("%.browser%.titan$") then return "browser" end
  return "shared"
end

-- Module name of a src/cui path: src/cui/app/app.native.titan -> cui.app
local function module_of_path(path)
  local rel = path:match("src/cui/(.*)$")
  local dir = rel:match("^([%w_]+)/")
  if dir then return "cui." .. dir end
  return "cui"
end

------------------------------------------------------------------------------------------ build

-- ctx: the generator context; outputs: { path = text } of everything generated this run;
-- hand_sources: { path = text } of the hand-written src/cui files.
function coverage.build(ctx, outputs, hand_sources)
  local m, c, ov = ctx.m, ctx.c, ctx.ov
  local errs = ctx.errs
  local cov = { schema = 1, cui_version = m.version, views = {}, symbols = {}, families = {}, opts_structs = {},
                data_structs = {}, typedefs = {}, categories = {}, pages = {}, adjacency = {}, adapters = {},
                pending_modules = {}, counts = {} }

  -- root adapters: call_<sym> -> ffi refs
  local adapter_ffi = {}
  local atext = outputs["src/cui/adapters.titan"]
  if atext then
    for _, b in ipairs(function_blocks(atext)) do
      local sym = b.name:match("^call_(cui_[%w_]+)$")
      if sym then adapter_ffi[sym] = b.ffi end
    end
  end
  for _, sym in ipairs(util.sorted_keys(ctx.adapters)) do
    cov.adapters[sym] = { kinds = ctx.adapters[sym].kinds, helper = ctx.adapters[sym].helper or false,
                          proven = adapter_ffi[sym] ~= nil and adapter_ffi[sym][sym] == true }
    if not cov.adapters[sym].proven then errs.add("adapter call_%s does not call ffi.%s", sym, sym) end
  end

  -- provenance: per symbol, per target, the edges that reach it
  local prov = {}   -- sym -> target -> list of edges
  local function edge(sym, target, e)
    prov[sym] = prov[sym] or {}
    prov[sym][target] = prov[sym][target] or {}
    table.insert(prov[sym][target], e)
  end
  local function scan(path, text, generated)
    local target = target_of(path)
    local mod = module_of_path(path)
    for _, b in ipairs(function_blocks(text)) do
      local fname = mod .. "." .. b.name
      for sym in pairs(b.ffi) do
        if not (generated and path:match("adapters%.titan$")) then
          edge(sym, target, { fn = fname, public = b.public, via = "ffi" })
        end
      end
      for sym in pairs(b.adapters) do
        edge(sym, target, { fn = fname, public = b.public, via = "cui.call_" .. sym })
      end
    end
  end
  for _, path in ipairs(util.sorted_keys(outputs)) do
    if path:match("^src/cui/.*%.titan$") then scan(path, outputs[path], true) end
  end
  for _, path in ipairs(util.sorted_keys(hand_sources)) do scan(path, hand_sources[path], false) end

  local function targets_of(sym)
    local p = prov[sym] or {}
    local t = { native = false, browser = false }
    if p.shared then t.native, t.browser = true, true end
    if p.native then t.native = true end
    if p.browser then t.browser = true end
    return t, p
  end
  local function edges_list(p)
    local list = {}
    for _, target in ipairs({ "shared", "native", "browser" }) do
      for _, e in ipairs(p[target] or {}) do
        list[#list + 1] = target .. ": " .. e.fn .. (e.via == "ffi" and "" or (" -> " .. e.via)) .. " -> ffi"
      end
    end
    table.sort(list)
    return list
  end

  -- views
  local counts = { views = {}, symbols = {}, opts_structs = {}, data_structs = {}, typedefs = {}, pages = {},
                   modules = {} }
  local function bump(t, k) t[k] = (t[k] or 0) + 1 end
  for _, vname in ipairs(m.view_names) do
    local e = c.view[vname]
    local row = { class = e.class, kind = e.kind, module = e.module and (e.module == "cui" and "cui" or ("cui." .. e.module)),
                  family = e.family, reason = e.reason, by = e.by, category = m.views[vname].category }
    local names = ctx.view_names[vname]
    if names then row.titan = names end
    cov.views[vname] = row
    bump(counts.views, e.class)
    if e.module and e.class ~= "excluded" then bump(counts.modules, (e.kind or "?") .. ":" .. e.module) end
  end

  -- symbols with provenance
  local browser_notes = ctx.browser_notes
  local gaps, neutral_rows = 0, 0
  for _, sym in ipairs(m.fn_names) do
    local s = c.symbol[sym]
    local row = { class = s.class, kind = s.kind, module = s.module, reason = s.reason, by = s.by }
    if s.class == "bound" or s.class == "private" then
      local t, p = targets_of(sym)
      row.native, row.browser = t.native, t.browser
      row.edges = edges_list(p)
      local pending = s.kind == "gen" and ctx.pending[s.module]
      if pending then
        row.status = "pending:" .. ctx.pending[s.module]
      elseif not t.native and not t.browser then
        if s.kind == "gen" then errs.add("bound symbol %s (module %s) is not reached by generated code", sym, s.module)
        else row.status = "gap"; gaps = gaps + 1 end
      elseif t.native and not t.browser then
        local note = browser_notes.neutral[sym]
        if note then
          row.status = "native_only_c"
          row.browser_neutral = note
          neutral_rows = neutral_rows + 1
          ctx.used_notes[sym] = true
        else
          row.status = "native_only_c"
          row.browser_neutral = nil
          ctx.missing_neutral[#ctx.missing_neutral + 1] = sym
        end
      elseif t.browser and not t.native then
        row.status = "browser_only_c"
      else
        row.status = "both"
      end
      -- a generated symbol's public functions must reach it, directly or through an adapter
      if s.kind == "gen" and not pending then
        local ok = false
        for _, list in pairs(p) do for _, ed in ipairs(list) do if ed.public then ok = true end end end
        if not ok then errs.add("generated symbol %s has no public function edge", sym) end
      end
    end
    cov.symbols[sym] = row
    bump(counts.symbols, s.class .. (row.status and (":" .. row.status:gsub(":.*", "")) or ""))
  end
  counts.gaps = gaps
  counts.native_only_c = neutral_rows

  -- families
  for _, fam in ipairs(c.family_names) do
    local f = c.family[fam]
    cov.families[fam] = { kind = f.kind, begin = f.begin, ["end"] = f.end_, open = f.open, view = f.view,
                          module = f.module, cite = f.policy and f.policy.cite or nil }
  end

  -- opts structs: the views that take them
  local opts_views = {}
  for _, vname in ipairs(m.view_names) do
    local v = m.views[vname]
    for _, sym in ipairs(v.symbols) do
      local f = m.fns[sym]
      for _, prm in ipairs(f.params) do
        local base = prm.type:match("^const (cui_[%w_]+) %*$")
        if base and m.structs[base] and m.structs[base].kind == "opts" then
          opts_views[base] = opts_views[base] or {}
          opts_views[base][vname] = c.view[vname].class
        end
      end
    end
  end
  for _, sname in ipairs(m.struct_names) do
    local st = m.structs[sname]
    if st.kind == "opts" then
      local vs = opts_views[sname]
      local row
      if not vs then
        local o = ov.structs[sname]
        if not o then errs.add("opts struct %s is taken by no view: add overrides.structs", sname)
        else row = { class = o:match("^([%w_]+):") or "excluded", reason = o }; ctx.used.structs[sname] = true end
      else
        local classes = {}
        for vname, cls in pairs(vs) do classes[#classes + 1] = cls end
        table.sort(classes)
        local gen = false
        for _, cls in ipairs(classes) do if cls == "gen" or cls == "scope" or cls == "scope_part" or cls == "fixed_view" then gen = true end end
        local only_excluded = true
        for _, cls in ipairs(classes) do if cls ~= "excluded" and cls ~= "subsumed" then only_excluded = false end end
        row = { class = gen and "generated" or (only_excluded and "excluded" or "hand"), views = util.sorted_keys(vs) }
      end
      if row then cov.opts_structs[sname] = row; bump(counts.opts_structs, row.class) end
    end
  end

  -- data structs: generated records, hand types, or an explicit overrides.structs entry
  for _, sname in ipairs(m.struct_names) do
    local st = m.structs[sname]
    if st.kind == "data" then
      local r = ctx.records[sname]
      local row
      if r then
        row = { class = r.state and "state" or "record", owner = r.owner == "cui" and "cui" or ("cui." .. r.owner),
                name = r.name, roles = util.sorted_keys(r.roles), modules = util.sorted_keys(r.modules) }
      elseif types.HAND[sname] then
        row = { class = "hand", titan = types.HAND[sname] }
      else
        local o = ov.structs[sname]
        if o then
          row = { class = o:match("^([%w_]+):") or "?", reason = o }
          ctx.used.structs[sname] = true
        else
          errs.add("data struct %s is not reached by generated code: add overrides.structs", sname)
        end
      end
      if row then cov.data_structs[sname] = row; bump(counts.data_structs, row.class) end
    end
  end

  -- typedefs
  for _, name in ipairs(util.sorted_keys(m.api.typedefs)) do
    local row
    if types.SCALAR[name] then row = { class = "scalar", titan = types.SCALAR[name] }
    elseif types.HAND[name] then row = { class = "hand", titan = types.HAND[name] }
    elseif ov.callbacks[name] then row = { class = "callback", titan = ov.callbacks[name].titan }
    elseif m.opaque[name] then
      local o = ov.typedefs[name]
      row = { class = "handle", reason = o or "opaque handle owned by the hand modules" }
      if o then ctx.used.typedefs[name] = true end
    else
      local o = ov.typedefs[name]
      if o then row = { class = o:match("^([%w_]+):") or "?", reason = o }; ctx.used.typedefs[name] = true
      else errs.add("typedef %s is unclassified: add overrides.typedefs", name) end
    end
    if row then cov.typedefs[name] = row; bump(counts.typedefs, row.class) end
  end

  -- categories and pages
  for _, cat in ipairs(m.api.categories) do cov.categories[cat.id] = { module = "cui." .. c.category[cat.id] } end
  for _, pg in ipairs(util.sorted_keys(c.page)) do
    cov.pages[pg] = c.page[pg]
    bump(counts.pages, c.page[pg].class)
  end
  counts.categories = #m.api.categories

  for k, v in pairs(ctx.adjacency) do cov.adjacency[k] = v end
  for mod, why in pairs(ctx.pending) do cov.pending_modules["cui." .. mod] = why end
  cov.counts = counts
  return cov
end

return coverage
