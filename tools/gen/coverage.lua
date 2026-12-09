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
-- with the C symbols and root adapters each references and the functions it calls: plain
-- `name(` in its own module, `alias.name(` through the file's imports, `:name(` methods in its
-- own module and in root `cui` (Context).
local KEYWORDS = util.set({ "if", "elseif", "while", "until", "return", "and", "or", "not", "function", "in", "local",
  "then", "do", "else", "end", "for", "repeat", "case", "when" })

-- Blank comments and string literals (preserving newlines) so error text or doc comments
-- are never scanned as call sites (P3C-7).
local function strip_strings_and_comments(text)
  local out, i, n = {}, 1, #text
  local function push_spaces(s) out[#out + 1] = s:gsub("[^\n]", " ") end
  while i <= n do
    local b = text:sub(i, i)
    if b == "-" and text:sub(i + 1, i + 1) == "-" then
      local eq = text:match("^%-%-%[(=*)%[", i)
      if eq then
        local close = "]" .. eq .. "]"
        local e = text:find(close, i + 4 + #eq, true)
        local j = e and (e + #close - 1) or n
        push_spaces(text:sub(i, j))
        i = j + 1
      else
        local e = text:find("\n", i + 2, true)
        local j = e and (e - 1) or n
        push_spaces(text:sub(i, j))
        i = j + 1
      end
    elseif b == "[" and text:match("^%[(=*)%[", i) then
      local eq = text:match("^%[(=*)%[", i)
      local close = "]" .. eq .. "]"
      local e = text:find(close, i + 2 + #eq, true)
      local j = e and (e + #close - 1) or n
      push_spaces(text:sub(i, j))
      i = j + 1
    elseif b == '"' or b == "'" then
      local j = i + 1
      while j <= n do
        local c = text:sub(j, j)
        if c == "\\" then j = j + 2
        elseif c == b or c == "\n" then break
        else j = j + 1 end
      end
      if j > n then j = n end
      push_spaces(text:sub(i, j))
      i = j + 1
    else
      out[#out + 1] = b
      i = i + 1
    end
  end
  return table.concat(out)
end

local function function_blocks(text)
  local blocks, cur = {}, nil
  local imports = {}
  for line in (text .. "\n"):gmatch("(.-)\n") do
    local code = line:gsub("%-%-.*$", "")
    for alias, mod in code:gmatch('local%s+([%a_][%w_]*)%s*=%s*import%s+"([%w_.]+)"') do
      imports[alias] = (mod:gsub("%.titan$", ""))
    end
  end
  local clean = strip_strings_and_comments(text)
  for line in (clean .. "\n"):gmatch("(.-)\n") do
    local name = line:match("^function%s+([%w_.:]+)%s*%(")
    local lname = line:match("^local%s+function%s+([%w_.:]+)%s*%(")
    local header = name or lname
    if header then
      local is_method = header:find(":", 1, true) ~= nil
      local is_static = (not is_method) and (header:find(".", 1, true) ~= nil)
      local owner = header:match("^([%w_]+)[:.]")
      cur = { name = header, short = header:match("([%w_]+)$"), public = name ~= nil,
              is_method = is_method, is_static = is_static, owner = owner,
              ffi = {}, adapters = {}, calls = {}, imports = imports }
      blocks[#blocks + 1] = cur
    end
    if cur then
      for sym in line:gmatch("ffi%.(cui_[%w_]+)") do cur.ffi[sym] = true end
      for sym in line:gmatch("cui%.call_(cui_[%w_]+)") do cur.adapters[sym] = true end
      local body = header and line:gsub("^[^(]*%(", "(", 1) or line
      for pos, callee in body:gmatch("()([%a_][%w_]*)%s*%(") do
        if not KEYWORDS[callee] then
          local before = body:sub(1, pos - 1)
          local m_alias, s_owner = before:match("([%a_][%w_]*)%.([%a_][%w_]*)%.$")
          if m_alias and imports[m_alias] then
            cur.calls[#cur.calls + 1] = { kind = "static", module = imports[m_alias], owner = s_owner, name = callee }
          else
            local alias = before:match("([%a_][%w_]*)%.$")
            if alias then
              if alias ~= "ffi" then
                if imports[alias] then
                  cur.calls[#cur.calls + 1] = { kind = "module", module = imports[alias], name = callee }
                else
                  cur.calls[#cur.calls + 1] = { kind = "static", owner = alias, name = callee }
                end
              end
            elseif before:match(":$") then
              local recv = before:match("([%a_][%w_]*):$")
              cur.calls[#cur.calls + 1] = { kind = "method", recv = recv, name = callee }
            elseif not before:match("[%w_.]$") then
              cur.calls[#cur.calls + 1] = { kind = "plain", name = callee }
            end
          end
        end
      end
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

coverage.target_of = target_of
coverage.module_of_path = module_of_path

------------------------------------------------------------------------------------------ paths

-- The call graph of every scanned block, per target: `reaches(fn, sym, target)` holds when the
-- public function `fn` (full name, e.g. `cui.data.prop_vec2`) reaches `ffi.<sym>` (or its root
-- adapter) through functions compiled for that target; `entries(sym, target, module)` lists the
-- public functions (of `module` when it has any) that do.
function coverage.prove(blocks)
  local by_module = {}     -- module -> short name -> blocks
  local by_full = {}
  local module_targets = {}
  for _, b in ipairs(blocks) do
    by_module[b.module] = by_module[b.module] or {}
    local list = by_module[b.module][b.short] or {}
    list[#list + 1] = b
    by_module[b.module][b.short] = list
    by_full[b.full] = by_full[b.full] or {}
    table.insert(by_full[b.full], b)
    module_targets[b.module] = module_targets[b.module] or { native = false, browser = false }
    if b.target ~= "browser" then module_targets[b.module].native = true end
    if b.target ~= "native" then module_targets[b.module].browser = true end
  end
  local function applies(b, target) return b.target == "shared" or b.target == target end
  local function callees(b, call, target)
    local out = {}
    local mods
    if call.kind == "module" then
      mods = { call.module }
    elseif call.kind == "static" then
      mods = call.module and { call.module } or { b.module, "cui" }
    elseif call.kind == "method" then
      mods = { b.module, "cui" }
    else
      mods = { b.module }
    end
    for _, mod in ipairs(mods) do
      for _, c in ipairs((by_module[mod] or {})[call.name] or {}) do
        if applies(c, target) then
          local match = false
          if call.kind == "plain" or call.kind == "module" then
            match = (not c.is_method) and (not c.is_static)
          elseif call.kind == "static" then
            match = c.is_static and c.owner == call.owner
          elseif call.kind == "method" then
            match = c.is_method and (call.recv ~= "self" or b.owner == nil or c.owner == b.owner)
          end
          if match then out[#out + 1] = c end
        end
      end
    end
    return out
  end
  local memo = { native = {}, browser = {} }
  local function syms_of(b, target)
    local hit = memo[target][b]
    if hit then return hit end
    local seen, set, stack = { [b] = true }, {}, { b }
    while #stack > 0 do
      local x = table.remove(stack)
      for sym in pairs(x.ffi) do set[sym] = true end
      for sym in pairs(x.adapters) do set[sym] = true end
      for _, call in ipairs(x.calls) do
        for _, c in ipairs(callees(x, call, target)) do
          if not seen[c] then seen[c] = true; stack[#stack + 1] = c end
        end
      end
    end
    memo[target][b] = set
    return set
  end
  local P = { module_targets = module_targets }
  function P.public_block(full, target)
    for _, b in ipairs(by_full[full] or {}) do
      if b.public and applies(b, target) then return b end
    end
    return nil
  end
  function P.block_module(full)
    local list = by_full[full]
    return list and list[1].module or nil
  end
  function P.reaches(full, sym, target)
    for _, b in ipairs(by_full[full] or {}) do
      if b.public and applies(b, target) and syms_of(b, target)[sym] then return true end
    end
    return false
  end
  function P.entries(sym, target, module)
    local own, any = {}, {}
    for _, b in ipairs(blocks) do
      if b.public and applies(b, target) and syms_of(b, target)[sym] then
        any[b.full] = true
        if b.module == module then own[b.full] = true end
      end
    end
    local list = util.sorted_keys(next(own) and own or any)
    return list
  end
  return P
end

-- The public path of every required view, per target its module is built for:
-- * a generated view: one of its own functions (`fns`) reaches each of its C symbols, so a
--   sibling view on the same symbol (prop_vec2/3/4) cannot stand in for it;
-- * a hand view: where a symbol is compiled in, some public function reaches it, through
--   however many private helpers.
-- `reached(sym, target)` says whether any function on the target references the symbol.
function coverage.view_paths(specs, proof, reached, errs)
  local rows = {}
  for _, v in ipairs(specs) do
    if #v.syms > 0 and v.kind == "gen" and (v.class == "gen" or v.class == "scope" or v.class == "fixed_view") then
      local fns = v.fns or {}
      if #fns == 0 then errs.add("view %s: no generated function", v.name) end
      local row = {}
      for _, target in ipairs({ "native", "browser" }) do
        if (proof.module_targets[v.module] or {})[target] then
          local list = {}
          for _, sym in ipairs(v.syms) do
            local found = false
            for _, fname in ipairs(fns) do
              if proof.reaches(fname, sym, target) then found = true; list[#list + 1] = fname end
            end
            if not found then
              errs.add("view %s: none of %s reaches %s on %s", v.name, table.concat(fns, ", "), sym, target)
            end
          end
          row[target] = util.sorted_keys(util.set(list))
        end
      end
      rows[v.name] = row
    elseif #v.syms > 0 and v.kind == "hand" and (v.class == "hand" or v.class == "scope" or v.class == "scope_part") then
      local row = {}
      for _, target in ipairs({ "native", "browser" }) do
        local list = {}
        for _, sym in ipairs(v.syms) do
          if reached(sym, target) then
            local entries = proof.entries(sym, target, v.module)
            if #entries == 0 then
              errs.add("hand view %s: %s is reached on %s only through private functions", v.name, sym, target)
            end
            for _, f in ipairs(entries) do list[#list + 1] = f end
          end
        end
        if #list > 0 then row[target] = util.sorted_keys(util.set(list)) end
      end
      rows[v.name] = row
    end
  end
  return rows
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
  local all_blocks = {}
  local function scan(path, text, generated)
    local target = target_of(path)
    local mod = module_of_path(path)
    for _, b in ipairs(function_blocks(text)) do
      local fname = mod .. "." .. b.name
      b.full, b.module, b.target, b.path = fname, mod, target, path
      if not (generated and path:match("adapters%.titan$")) then all_blocks[#all_blocks + 1] = b end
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
                   modules = {}, enums = {} }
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

  -- per-view, per-target public paths (P3C-7)
  local proof = coverage.prove(all_blocks)
  local specs = {}
  for _, vname in ipairs(m.view_names) do
    local e = c.view[vname]
    local syms = {}
    for _, sym in ipairs(m.views[vname].symbols) do
      local sc = c.symbol[sym]
      if sc and sc.class == "bound" then syms[#syms + 1] = sym end
    end
    specs[#specs + 1] = { name = vname, kind = e.kind, class = e.class, module = cov.views[vname].module, syms = syms,
                          fns = ctx.view_names[vname] }
  end
  local paths = coverage.view_paths(specs, proof, function(sym, target)
    local p = prov[sym] or {}
    return p.shared ~= nil or p[target] ~= nil
  end, errs)
  for vname, row in pairs(paths) do cov.views[vname].paths = row end
  -- a native-only symbol: its public entries exist on the browser too (the neutral method), or
  -- their module is native-only (an explicit absence)
  for _, sym in ipairs(m.fn_names) do
    local row = cov.symbols[sym]
    if row.status == "native_only_c" then
      local entries = proof.entries(sym, "native", nil)
      local twins, absent = {}, {}
      for _, f in ipairs(entries) do
        local b = proof.public_block(f, "browser")
        if b then twins[#twins + 1] = f
        else
          local mod = f:match("^(cui[%w_.]-)%.[%w_]+[.:]?[%w_]*$") or f:match("^(cui[%w_.]*)%.")
          local bmod = proof.block_module(f)
          if bmod and not (proof.module_targets[bmod] or {}).browser then absent[#absent + 1] = bmod end
        end
      end
      if #twins > 0 then row.browser_entries = twins
      elseif #absent > 0 then row.browser_module_absent = util.sorted_keys(util.set(absent))
      else
        errs.add("native-only %s: none of its public entries (%s) exists on the browser, whose module does",
          sym, table.concat(entries, ", "))
      end
    end
  end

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

  -- enums (P3C-7): every C enum constant is emitted, or its enum or the constant is excluded
  cov.enums = {}
  local emitted = (outputs["src/cui/enums.titan"] or "") .. (outputs["src/cui/app/enums.titan"] or "")
  for _, group in ipairs(util.sorted_keys(m.abi.enums)) do
    local g = m.abi.enums[group]
    local row = { header = g.header, emitted = 0 }
    if ov.skip_enums[group] then
      row.class, row.reason = "excluded", ov.skip_enums[group]
    else
      row.class = "emitted"
      for _, k in ipairs(g.constants) do
        if emitted:find("ffi." .. k.name .. "\n", 1, true) then row.emitted = row.emitted + 1
        elseif ov.skip_constants[k.name] then
          row.excluded = row.excluded or {}
          row.excluded[k.name] = ov.skip_constants[k.name]
        else
          errs.add("enum constant %s (%s) is neither emitted nor excluded", k.name, group)
        end
      end
    end
    if row.class == "emitted" and row.emitted == 0 and row.excluded then row.class = "excluded" end
    cov.enums[group] = row
    bump(counts.enums, row.class)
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
