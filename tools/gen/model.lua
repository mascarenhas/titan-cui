-- The joined model (design §2.1): gen/cui-api.json (docs, categories, pages, call views,
-- opts defaults) cross-validated against gen/cui-abi.json (clang's declarations). Types the
-- emitter uses come from the ABI model; docs come from the catalog. Any disagreement fails
-- generation with the offending declaration named.

local json = require("json")
local util = require("gen.util")

local model = {}

local null = json.null

local function nn(v)
  if v == null then return nil end
  return v
end

-- Type words that never name a parameter inside a function-pointer argument list.
local TYPE_WORDS = util.set({ "int", "char", "float", "double", "void", "bool", "unsigned", "signed", "long",
  "short", "const", "struct", "size_t", "uintptr_t", "intptr_t" })

local function strip_arg_name(a)
  local base = a:match("^(.*%*)%s*[%a_][%w_]*$")
  if base then return base end
  local head, last = a:match("^(.+)%s+([%a_][%w_]*)$")
  if head and not TYPE_WORDS[last] and not last:match("^cui_") and not last:match("_t$") then return head end
  return a
end

-- Canonical spelling (see util.ctype) plus parameter-name stripping in function types.
local function canon(t)
  t = t:gsub("%f[%w_]_Bool%f[^%w_]", "bool")
  local ret, args = t:match("^(.-)%s*%(%s*%*%s*%)%s*%((.*)%)$")
  if ret then
    local parts = {}
    for a in (args .. ","):gmatch("%s*(.-)%s*,") do
      if a ~= "" then parts[#parts + 1] = canon(strip_arg_name(a)) end
    end
    return canon(ret) .. " (*)(" .. table.concat(parts, ", ") .. ")"
  end
  t = t:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
  -- implicit int: `unsigned` alone names `unsigned int` (clang's spelling)
  t = t:gsub("%f[%w_]unsigned%f[^%w_]( ?)([%w_]*)", function(sp, nxt)
    if nxt == "int" or nxt == "char" or nxt == "short" or nxt == "long" then return "unsigned" .. sp .. nxt end
    return "unsigned int" .. sp .. nxt
  end)
  t = t:gsub("%s+", " "):gsub(" $", "")
  t = t:gsub("%s*%*%s*", "*")
  t = t:gsub("([%w_%]])%*", "%1 *")
  return t
end
model.canon = canon

-- `int[CUI_REGEX_GROUPS][24]` -> "int", { "CUI_REGEX_GROUPS", "24" }
local function split_array(t)
  local base = t:match("^([^%[]*)")
  local dims = {}
  for d in t:gmatch("%[([^%]]*)%]") do dims[#dims + 1] = d end
  return canon(base), dims
end

-- Definition sites `file:line` of every cui_* function in vendor/cui/src (citations for reports).
local function index_sources(root)
  local sites = {}
  local p = io.popen("cd '" .. root .. "/vendor/cui' && find src -name '*.c' -o -name '*.m' | LC_ALL=C sort")
  local files = {}
  for line in p:lines() do files[#files + 1] = line end
  p:close()
  for _, file in ipairs(files) do
    local text = util.read_file(root .. "/vendor/cui/" .. file) or ""
    local n = 0
    local pending
    for line in (text .. "\n"):gmatch("(.-)\n") do
      n = n + 1
      if pending then
        if line:match("^{") or line:match("%)%s*{%s*$") then sites[pending.name] = sites[pending.name] or pending.site end
        if not line:match("^%s") or line:match("^{") then pending = nil end
      end
      local name = line:match("^[%a_][%w_ %*]-%f[%w_](cui_[%w_]+)%s*%(")
      if name and not line:match("^%s") and not line:match(";%s*$") and not line:match("^static%s") then
        if line:match("{%s*$") or line:match("%)%s*{") then
          sites[name] = sites[name] or (file .. ":" .. n)
        else
          pending = { name = name, site = file .. ":" .. n }
        end
      end
    end
  end
  return sites
end

function model.load(opts)
  local api_text = util.read_file(opts.api) or util.fail("cannot read " .. opts.api)
  local abi_text = util.read_file(opts.abi) or util.fail("cannot read " .. opts.abi)
  local api = json.decode(api_text)
  local abi = json.decode(abi_text)
  if api.schema_version ~= 1 then util.fail("unsupported cui-api.json schema_version " .. tostring(api.schema_version)) end
  if abi.schema ~= 1 then util.fail("unsupported cui-abi.json schema " .. tostring(abi.schema)) end

  local m = {
    api = api, abi = abi, null = null, version = api.cui_version or "?",
    views = {}, view_names = {}, fns = {}, fn_names = {}, structs = {}, struct_names = {},
    typedefs = {}, opaque = {}, enums = api.enums, sources = {},
  }
  local errs = util.errors()

  -- C functions: the ABI declaration, the catalog's docs.
  for _, sym in ipairs(util.sorted_keys(abi.functions)) do
    local d = abi.functions[sym]
    local c = api.functions[sym]
    local fn = { name = sym, header = d.header, returns = canon(d.returns), variadic = d.variadic, params = {} }
    for i, p in ipairs(d.params) do fn.params[i] = { name = p.name, type = canon(p.type) } end
    if c then
      fn.doc, fn.summary, fn.section, fn.deprecated = nn(c.doc), nn(c.summary), nn(c.section), c.deprecated
      if #c.params ~= #d.params then
        errs.add("%s: catalog has %d parameters, C has %d", sym, #c.params, #d.params)
      else
        for i, p in ipairs(c.params) do
          local cp = d.params[i]
          if p.name ~= cp.name then errs.add("%s parameter %d: catalog name %s, C name %s", sym, i, p.name, cp.name) end
          if canon(p.type) ~= canon(cp.type) then
            errs.add("%s parameter %s: catalog type `%s`, C type `%s`", sym, cp.name, canon(p.type), canon(cp.type))
          end
        end
      end
      if canon(c.returns) ~= canon(d.returns) then
        errs.add("%s: catalog returns `%s`, C returns `%s`", sym, canon(c.returns), canon(d.returns))
      end
      if (c.variadic or false) ~= d.variadic then errs.add("%s: catalog and C disagree on variadic", sym) end
    end
    m.fns[sym] = fn
    m.fn_names[#m.fn_names + 1] = sym
  end
  for sym in pairs(api.functions) do
    if not abi.functions[sym] then errs.add("%s: in the catalog but not declared in C", sym) end
  end

  -- Structs: ABI members (the `_` designated-initializer padding is an excluded field), catalog docs.
  for _, name in ipairs(util.sorted_keys(abi.structs)) do
    local d = abi.structs[name]
    local c = api.data_structs[name] or api.opts_structs[name]
    local kind = api.opts_structs[name] and "opts" or (api.data_structs[name] and "data" or nil)
    local s = { name = name, header = d.header, tag = d.tag, kind = kind, members = {}, padding = {} }
    if c then s.doc = nn(c.doc) end
    local cat_fields = {}
    if c then for _, f in ipairs(c.fields) do cat_fields[#cat_fields + 1] = f end end
    local ci = 1
    for _, mem in ipairs(d.members) do
      if mem.name == "_" then
        s.padding[#s.padding + 1] = mem
      else
        local member = { name = mem.name, type = canon(mem.type), owner = name }
        if mem.array then
          member.dims = {}
          for i, a in ipairs(mem.array) do member.dims[i] = { value = a.value, spelling = a.spelling } end
        end
        if mem.members then member.nested = true end
        local f = cat_fields[ci]
        if not f then
          errs.add("%s.%s: C member missing from the catalog", name, mem.name)
        else
          ci = ci + 1
          if f.name ~= mem.name then
            errs.add("%s member: catalog %s, C %s", name, f.name, mem.name)
          else
            local cbase, cdims = split_array(f.type)
            if cbase ~= member.type then
              errs.add("%s.%s: catalog type `%s`, C type `%s`", name, mem.name, cbase, member.type)
            end
            local adims = member.dims or {}
            if #cdims ~= #adims then
              errs.add("%s.%s: catalog has %d array dimension(s), C has %d", name, mem.name, #cdims, #adims)
            else
              for i, sp in ipairs(cdims) do
                if sp ~= adims[i].spelling and tonumber(sp) ~= adims[i].value then
                  errs.add("%s.%s: catalog bound %s, C bound %s", name, mem.name, sp, adims[i].spelling)
                end
              end
            end
            member.doc = nn(f.doc)
            member.default = nn(f.default)
          end
        end
        s.members[#s.members + 1] = member
      end
    end
    for i = ci, #cat_fields do errs.add("%s.%s: catalog member not declared in C", name, cat_fields[i].name) end
    if not c then errs.add("%s: C struct missing from the catalog", name) end
    m.structs[name] = s
    m.struct_names[#m.struct_names + 1] = name
  end
  for name in pairs(api.data_structs) do
    if not abi.structs[name] then errs.add("%s: catalog struct not declared in C", name) end
  end
  for name in pairs(api.opts_structs) do
    if not abi.structs[name] then errs.add("%s: catalog struct not declared in C", name) end
  end

  -- Enum constants (P3C-7): every C enum constant is in the catalog, in the same named or
  -- unnamed group and with the same value, and the catalog lists no constant C lacks. The
  -- emitters are driven by the catalog lists, so a catalog omission would silently drop one.
  local cat_enum = {}
  for name, e in pairs(api.enums) do
    for _, v in ipairs(e.values) do cat_enum[v.name] = { group = name, value = v.value } end
  end
  for _, e in ipairs(api.unnamed_enums or {}) do
    local group = "<unnamed " .. ((e.values[1] or {}).name or "?") .. ">"
    for _, v in ipairs(e.values) do cat_enum[v.name] = { group = group, value = v.value } end
  end
  local c_enum = {}
  for group, g in pairs(abi.enums) do
    for _, k in ipairs(g.constants) do
      c_enum[k.name] = true
      local ce = cat_enum[k.name]
      if not ce then errs.add("enum constant %s (%s): in C but not in the catalog", k.name, group)
      elseif ce.value ~= k.value then
        errs.add("enum constant %s: catalog value %s, C value %s", k.name, tostring(ce.value), tostring(k.value))
      elseif ce.group ~= group then errs.add("enum constant %s: catalog group %s, C group %s", k.name, ce.group, group) end
    end
  end
  for name, ce in pairs(cat_enum) do
    if not c_enum[name] then errs.add("enum constant %s (%s): in the catalog but not in C", name, ce.group) end
  end

  -- Typedefs and opaque handles.
  for name, t in pairs(abi.typedefs) do m.typedefs[name] = { name = name, type = canon(t.type), header = t.header } end
  for _, name in ipairs(abi.opaque) do m.opaque[name] = true end
  for name, t in pairs(api.typedefs) do
    if not abi.typedefs[name] and not m.opaque[name] then errs.add("typedef %s: in the catalog but not in C", name) end
    if abi.typedefs[name] and t.kind ~= "opaque" then
      local ct = t.declaration and t.declaration:match("^typedef%s+(.-)%s*[%a_][%w_]*%s*;$")
      if ct and canon(ct) ~= m.typedefs[name].type and not t.declaration:find("%(") then
        errs.add("typedef %s: catalog `%s`, C `%s`", name, canon(ct), m.typedefs[name].type)
      end
    end
  end

  -- Call views: catalog keys; every symbol must be a C function.
  for _, name in ipairs(util.sorted_keys(api.calls)) do
    local c = api.calls[name]
    local v = {
      name = name, category = nn(c.category), section = nn(c.section), page = nn(c.page), doc = nn(c.doc),
      summary = nn(c.summary), header = c.header, block = c.block, end_sym = nn(c["end"]), symbols = c.symbols,
      opts_struct = nn(c.opts_struct), returns = canon(c.returns), variadic = c.variadic,
      deprecated = c.deprecated, fixed = {}, params = {},
    }
    for i, p in ipairs(c.params) do v.params[i] = { name = p.name, type = canon(p.type) } end
    for _, f in ipairs(c.fixed) do v.fixed[f.name] = f.value end
    for _, sym in ipairs(c.symbols) do
      if not m.fns[sym] then errs.add("view %s: symbol %s is not a C function", name, sym) end
    end
    if v.opts_struct and not m.structs[v.opts_struct] then
      errs.add("view %s: opts struct %s is not declared in C", name, v.opts_struct)
    end
    m.views[name] = v
    m.view_names[#m.view_names + 1] = name
  end

  errs.check("catalog and C declarations disagree")
  m.sources = index_sources(opts.root)
  return m
end

return model
