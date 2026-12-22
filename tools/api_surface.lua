-- The public Titan API of titan-cui, as a manifest, and the compatibility gate
-- against the pinned Phase 2 manifest.
--
--   lua tools/api_surface.lua extract --rev REV -o FILE   write the surface of commit REV (refuses an existing FILE)
--   lua tools/api_surface.lua dump [-o FILE]              the surface of the working tree
--   lua tools/api_surface.lua check                       the working tree keeps gen/api-surface.phase2.json
--   lua tools/api_surface.lua doc-coverage                every hand-written public declaration has its
--                                                         doc/reference heading, and no heading is stale
--
-- Every command also takes --titanc TITANC (default: `titanc` on PATH). Sources
-- are parsed with that compiler's own parser, under its SDK's Lua (the tool
-- re-runs itself there; tools/titan_sdk.lua); no type checking. The surface is every non-local top-level
-- declaration of every module under src/cui: functions, methods, statics
-- (with parameter names and order), records (non-local fields, constness,
-- constructor visibility), unions, interfaces, type aliases and constants,
-- each tagged with its targets (a `.native.titan`/`.browser.titan` file
-- counts for that target only). Type names are written module-qualified
-- (`cui.Color`), with a second spelling where type aliases are expanded.
--
-- `check` passes when every pinned entry still exists on the same targets,
-- with the same parameter names, order and (alias-expanded) types, the same
-- returns, and the same record fields; the only additions allowed are new
-- declarations, trailing parameters a caller may omit (`T?` or `boolean`) and
-- record fields a literal may omit (`T?` or `boolean`). The pinned file is
-- itself checked against PINNED_SHA256 and is never rewritten.

local PINNED = "gen/api-surface.phase2.json"   -- extracted from ef91afa2 (Phase 2 sign-off)
local PINNED_SHA256 = "86d0b2157b33dff2411c555531526c11fd3470d7214350d10779a91435246185"

local function script_root()
   local dir = (arg and arg[0] or ""):match("^(.*)[/\\]tools[/\\][^/\\]*$")
   return dir ~= nil and dir ~= "" and dir or "."
end
local ROOT = script_root()

local function q(s) return "'" .. tostring(s):gsub("'", "'\\''") .. "'" end

local function capture(cmd)
   local p = assert(io.popen(cmd, "r"))
   local out = p:read("a")
   local ok, _, code = p:close()
   if not ok then error(("command failed (%s): %s"):format(tostring(code), cmd), 0) end
   return out
end

local function die(msg)
   io.stderr:write("api_surface: ", msg, "\n")
   os.exit(1)
end

-- the compiler's parser, from the SDK of the selected titanc (main)
package.path = ROOT .. "/tools/?.lua;" .. package.path
local titan_sdk = require("titan_sdk")
local parser

----------------------------------------------------------------------------- sources

-- { {path, module, target} } for every .titan file under src/cui at `rev` (nil = working tree)
local function source_files(rev)
   local list
   if rev then
      list = capture("git -C " .. q(ROOT) .. " ls-tree -r --name-only " .. q(rev) .. " -- src/cui")
   else
      list = capture("cd " .. q(ROOT) .. " && find src/cui -name '*.titan' -type f | LC_ALL=C sort")
   end
   local files = {}
   for path in list:gmatch("[^\n]+") do
      if path:match("%.titan$") then
         local dir, file = path:match("^src/(.-)/([^/]+)$")
         local module = dir:gsub("/", ".")
         local target = file:match("%.native%.titan$") and "native" or file:match("%.browser%.titan$") and "browser" or "all"
         files[#files + 1] = { path = path, module = module, target = target }
      end
   end
   table.sort(files, function(a, b) return a.path < b.path end)
   return files
end

local function read_source(rev, path)
   if rev then return capture("git -C " .. q(ROOT) .. " show " .. q(rev .. ":" .. path)) end
   local f = assert(io.open(ROOT .. "/" .. path, "rb"))
   local s = f:read("a")
   f:close()
   return s
end

----------------------------------------------------------------------------- types

local function type_text(t, ctx)
   local tag = t._tag
   if tag == "Ast.TypeNil" then return "nil"
   elseif tag == "Ast.TypeBoolean" then return "boolean"
   elseif tag == "Ast.TypeInteger" then return "integer"
   elseif tag == "Ast.TypeFloat" then return "float"
   elseif tag == "Ast.TypeString" then return "string"
   elseif tag == "Ast.TypeValue" then return "value"
   elseif tag == "Ast.TypeOption" then return type_text(t.basetype, ctx) .. "?"
   elseif tag == "Ast.TypeArray" then return (t.isconst and "const " or "") .. "{" .. type_text(t.subtype, ctx) .. "}"
   elseif tag == "Ast.TypeMap" then return "{" .. type_text(t.keystype, ctx) .. ": " .. type_text(t.valuestype, ctx) .. "}"
   elseif tag == "Ast.TypeFunction" or tag == "Ast.TypeForeignFunction" then
      local args = {}
      for i, a in ipairs(t.argtypes) do args[i] = type_text(a, ctx) end
      if t.varargtype then args[#args + 1] = "..." .. type_text(t.varargtype, ctx) end
      local rets = {}
      for i, r in ipairs(t.rettypes or {}) do rets[i] = type_text(r, ctx) end
      if t.flexrettype then rets[#rets + 1] = type_text(t.flexrettype, ctx) .. "..." end
      return (tag == "Ast.TypeForeignFunction" and "foreign " or "") .. "function(" .. table.concat(args, ", ") .. "): (" .. table.concat(rets, ", ") .. ")"
   end
   local args = ""
   if t.typeargs and #t.typeargs > 0 then
      local parts = {}
      for i, a in ipairs(t.typeargs) do parts[i] = type_text(a, ctx) end
      args = "<|" .. table.concat(parts, ", ") .. "|>"
   end
   if tag == "Ast.TypeQualName" then
      return (ctx.imports[t.module] or t.module) .. "." .. t.name .. args
   elseif tag == "Ast.TypeName" then
      if ctx.typeparams[t.name] then return t.name .. args end
      return ctx.module .. "." .. t.name .. args
   elseif tag == "Ast.TypeForeignName" then return "foreign " .. t.name
   elseif tag == "Ast.TypeCPointer" then return "foreign " .. (t.const and "const " or "") .. "*" .. type_text(t.subtype, ctx):gsub("^foreign ", "")
   elseif tag == "Ast.TypeCArray" then return type_text(t.base, ctx) .. "[]"
   elseif tag == "Ast.TypeOwned" then return "owned " .. type_text(t.subtype, ctx):gsub("^foreign ", "")
   end
   die("unknown type node " .. tostring(tag))
end

----------------------------------------------------------------------------- declarations

local function typeparams_of(node)
   local set, list = {}, {}
   for _, p in ipairs(node.typeparams or {}) do
      set[p.name] = true
      list[#list + 1] = p.name
   end
   return set, list
end

local function params_of(node, ctx)
   local out = {}
   for _, p in ipairs(node.params or {}) do
      out[#out + 1] = { name = p.name, type = p.type and type_text(p.type, ctx) or "..." }
   end
   return out
end

local function returns_of(node, ctx)
   local out = {}
   for _, r in ipairs(node.rettypes or {}) do out[#out + 1] = type_text(r, ctx) end
   if node.flexrettype then out[#out + 1] = type_text(node.flexrettype, ctx) .. "..." end
   return out
end

-- surface[target][key] = entry, target "native" or "browser"; key is "module.name",
-- "module.Class:method" or "module.Class.static". The second result maps each key to
-- its origin: { module = name, generated = whether tools/gen_cui_bindings.lua wrote it }.
local GENERATED = "^%-%- GENERATED by tools/gen_cui_bindings%.lua"
local TARGETS = { "native", "browser" }
local function collect(rev)
   local surface, aliases, owners = { native = {}, browser = {} }, {}, {}
   local origin
   local function add(key, entry, target)
      owners[key] = origin
      for _, t in ipairs(target == "all" and TARGETS or { target }) do
         local old = surface[t][key]
         if old and old.synthesized and not entry.synthesized then
            surface[t][key] = entry          -- an explicit `new` replaces the record's own constructor
         elseif old and entry.synthesized and not old.synthesized then
            -- keep the explicit `new` declared earlier
         elseif old then
            die(("%s is declared twice for target %s"):format(key, t))
         else
            surface[t][key] = entry
         end
      end
   end
   for _, file in ipairs(source_files(rev)) do
      local text = read_source(rev, file.path)
      origin = { module = file.module, generated = text:find(GENERATED) ~= nil }
      local prog, err = parser.parse(file.path, text)
      if not prog then die(file.path .. ": " .. parser.error_to_string(err)) end
      local ctx = { module = file.module, imports = {}, typeparams = {} }
      for _, node in ipairs(prog) do
         if node._tag == "Ast.TopLevelImport" then ctx.imports[node.localname] = node.modname end
      end
      for _, node in ipairs(prog) do
         local tag = node._tag
         ctx.typeparams = typeparams_of(node)
         local _, tps = typeparams_of(node)
         if tag == "Ast.TopLevelTypeAlias" then
            aliases[file.module .. "." .. node.name] = { type = node.type, ctx = { module = ctx.module, imports = ctx.imports, typeparams = {} } }
            if not node.islocal then add(file.module .. "." .. node.name, { kind = "alias", type = type_text(node.type, ctx) }, file.target) end
         elseif node.islocal then
            -- not public
         elseif tag == "Ast.TopLevelFunc" then
            add(file.module .. "." .. node.name, { kind = "function", typeparams = tps, params = params_of(node, ctx), returns = returns_of(node, ctx) }, file.target)
         elseif tag == "Ast.TopLevelMethod" or tag == "Ast.TopLevelStatic" then
            local sep = tag == "Ast.TopLevelMethod" and ":" or "."
            add(file.module .. "." .. node.class .. sep .. node.name,
               { kind = tag == "Ast.TopLevelMethod" and "method" or "static", typeparams = tps, params = params_of(node, ctx),
                 returns = returns_of(node, ctx), synthesized = node._record_constructor or nil }, file.target)
         elseif tag == "Ast.TopLevelRecord" then
            local fields, has_local = {}, false
            for _, f in ipairs(node.fields) do
               if f.islocal then
                  has_local = true
               else
                  fields[#fields + 1] = { name = f.name, type = type_text(f.type, ctx), const = f.isconst and true or false }
               end
            end
            add(file.module .. "." .. node.name, { kind = "record", typeparams = tps, fields = fields, public_new = not has_local }, file.target)
         elseif tag == "Ast.TopLevelUnion" then
            local variants = {}
            for _, v in ipairs(node.variants) do
               local parts = {}
               for _, p in ipairs(v.parts or {}) do parts[#parts + 1] = { name = p.name, type = type_text(p.type, ctx) } end
               variants[#variants + 1] = { name = v.name, parts = parts, ["local"] = v.islocal and true or false }
            end
            add(file.module .. "." .. node.name, { kind = "union", typeparams = tps, variants = variants }, file.target)
         elseif tag == "Ast.TopLevelInterface" then
            local fields, methods = {}, {}
            for _, f in ipairs(node.fields or {}) do fields[#fields + 1] = { name = f.name, type = type_text(f.type, ctx) } end
            for _, m in ipairs(node.methods or {}) do
               methods[#methods + 1] = { name = m.name, params = params_of(m, ctx), returns = returns_of(m, ctx) }
            end
            add(file.module .. "." .. node.name, { kind = "interface", typeparams = tps, fields = fields, methods = methods }, file.target)
         elseif tag == "Ast.TopLevelVar" then
            add(file.module .. "." .. node.decl.name, { kind = node.isconst and "const" or "var", type = node.decl.type and type_text(node.decl.type, ctx) or "?" }, file.target)
         end
      end
   end
   -- alias-expanded spellings: repeatedly replace "module.Name" occurrences that are aliases
   local expanded = {}
   for name, a in pairs(aliases) do expanded[name] = type_text(a.type, a.ctx) end
   local function expand(text, depth)
      depth = depth or 0
      if depth > 16 then die("type alias cycle near " .. text) end
      local changed = false
      local out = text:gsub("([%a_][%w_]*%.[%w_.]*[%w_])", function(name)
         if expanded[name] then changed = true; return "(" .. expanded[name] .. ")" end
      end)
      return changed and expand(out, depth + 1) or out
   end
   local function resolve_list(list)
      for _, p in ipairs(list or {}) do p.resolved = expand(p.type) end
   end
   local done = {}
   for _, t in ipairs(TARGETS) do
      for _, e in pairs(surface[t]) do
         if not done[e] then
            done[e] = true
            if e.kind == "alias" or e.kind == "const" or e.kind == "var" then e.resolved = expand(e.type) end
            resolve_list(e.params)
            resolve_list(e.fields)
            if e.returns then
               e.returns_resolved = {}
               for i, r in ipairs(e.returns) do e.returns_resolved[i] = expand(r) end
            end
            for _, m in ipairs(e.methods or {}) do
               resolve_list(m.params)
               m.returns_resolved = {}
               for i, r in ipairs(m.returns) do m.returns_resolved[i] = expand(r) end
            end
            for _, v in ipairs(e.variants or {}) do resolve_list(v.parts) end
         end
      end
   end
   return surface, owners
end

----------------------------------------------------------------------------- JSON (deterministic)

local function encode(v, indent)
   indent = indent or ""
   local t = type(v)
   if t == "string" then
      return '"' .. v:gsub('[%c"\\]', function(c)
         return ({ ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\t"] = "\\t" })[c] or ("\\u%04x"):format(c:byte())
      end) .. '"'
   elseif t == "boolean" or t == "number" then return tostring(v)
   elseif t == "table" then
      local inner = indent .. "  "
      if #v > 0 or next(v) == nil then
         if next(v) == nil then return "[]" end
         local parts = {}
         for i, x in ipairs(v) do parts[i] = inner .. encode(x, inner) end
         return "[\n" .. table.concat(parts, ",\n") .. "\n" .. indent .. "]"
      end
      local keys = {}
      for k in pairs(v) do keys[#keys + 1] = k end
      table.sort(keys)
      local parts = {}
      for i, k in ipairs(keys) do parts[i] = inner .. encode(k) .. ": " .. encode(v[k], inner) end
      return "{\n" .. table.concat(parts, ",\n") .. "\n" .. indent .. "}"
   end
   die("cannot encode " .. t)
end

local function decode(text)
   package.path = ROOT .. "/tools/?.lua;" .. package.path
   return require("json").decode(text)
end

----------------------------------------------------------------------------- check

local function omittable(t) return t:match("%?$") ~= nil or t == "boolean" end

local function same_list(a, b, field)
   if #a ~= #b then return false end
   for i = 1, #a do if a[i][field] ~= b[i][field] then return false end end
   return true
end

local function check_entry(key, old, new, problems)
   local function bad(msg) problems[#problems + 1] = key .. ": " .. msg end
   if not new then return bad("removed") end
   if new.kind ~= old.kind then return bad(("was a %s, now a %s"):format(old.kind, new.kind)) end
   if old.params then
      for i, p in ipairs(old.params) do
         local n = new.params[i]
         if not n then
            bad(("parameter %d (%s) removed"):format(i, p.name))
         elseif n.name ~= p.name or n.resolved ~= p.resolved then
            bad(("parameter %d was %s: %s, now %s: %s"):format(i, p.name, p.resolved, n.name, n.resolved))
         end
      end
      for i = #old.params + 1, #new.params do
         if not omittable(new.params[i].resolved) then
            bad(("new parameter %s: %s cannot be omitted by existing callers"):format(new.params[i].name, new.params[i].resolved))
         end
      end
      local a, b = table.concat(old.returns_resolved, ", "), table.concat(new.returns_resolved, ", ")
      if a ~= b then bad(("returns were (%s), now (%s)"):format(a, b)) end
   end
   if old.kind == "record" then
      local pos = {}
      for i, f in ipairs(new.fields) do pos[f.name] = { i = i, f = f } end
      local last = 0
      for _, f in ipairs(old.fields) do
         local n = pos[f.name]
         if not n then
            bad("field " .. f.name .. " removed")
         else
            if n.f.resolved ~= f.resolved or n.f.const ~= f.const then
               bad(("field %s was %s%s, now %s%s"):format(f.name, f.const and "const " or "", f.resolved, n.f.const and "const " or "", n.f.resolved))
            end
            if n.i < last then bad("field " .. f.name .. " moved before an earlier field") end
            last = n.i
         end
      end
      for _, f in ipairs(new.fields) do
         local known = false
         for _, o in ipairs(old.fields) do known = known or o.name == f.name end
         if not known and not omittable(f.resolved) then bad("new field " .. f.name .. " cannot be omitted by existing literals") end
      end
      if old.public_new and not new.public_new then bad("constructor is no longer public") end
   elseif old.kind == "union" then
      if not same_list(old.variants, new.variants, "name") then bad("variants changed") end
   elseif old.kind == "alias" or old.kind == "const" or old.kind == "var" then
      if old.resolved ~= new.resolved then bad(("type was %s, now %s"):format(old.resolved, new.resolved)) end
   elseif old.kind == "interface" then
      if encode(old.methods) ~= encode(new.methods) or encode(old.fields) ~= encode(new.fields) then bad("interface changed") end
   end
end

local function sha256(path)
   return (capture("sha256sum " .. q(path) .. " 2>/dev/null || shasum -a 256 " .. q(path)):match("^(%x+)"))
end

----------------------------------------------------------------------------- main

local function write_file(path, text)
   local tmp = path .. ".tmp"
   local f = assert(io.open(tmp, "wb"))
   f:write(text)
   f:close()
   assert(os.rename(tmp, path))
end

-- Every module with hand-written public declarations has doc/reference/<module, dots
-- as dashes>.md with a heading "### `name`" (name as in the surface key after the
-- module: f, Class, Class:m, Class.s) for each of them on either target, and no heading
-- for a name that is not a public declaration. Generated declarations are the
-- generator's to document (its pages and constant tables are drift-checked by
-- tools/gen_cui_bindings.lua --check); a record's implicit constructor and a union's
-- variant constructors (documented with the union) need no heading.
local function doc_coverage()
   local surface, owners = collect(nil)
   local modules, hand, variants = {}, {}, {}
   for _, t in ipairs(TARGETS) do
      for key, e in pairs(surface[t]) do
         for _, v in ipairs(e.kind == "union" and e.variants or {}) do variants[key .. "." .. v.name] = true end
      end
   end
   for _, t in ipairs(TARGETS) do
      for key, e in pairs(surface[t]) do
         local o = owners[key]
         local m = o.module
         local names = modules[m] or {}
         modules[m] = names
         local name = key:sub(#m + 2)
         local needed = not e.synthesized and not o.generated and not variants[key]
         names[name] = names[name] or needed   -- true: needs a heading
         if needed then hand[m] = true end
      end
   end
   local order, problems, documented = {}, {}, 0
   for m in pairs(hand) do order[#order + 1] = m end
   table.sort(order)
   for _, m in ipairs(order) do
      local rel = "doc/reference/" .. m:gsub("%.", "-") .. ".md"
      local f = io.open(ROOT .. "/" .. rel, "rb")
      if not f then
         problems[#problems + 1] = m .. ": no reference page " .. rel
      else
         local headings = {}
         for line in f:lines() do
            local name = line:match("^###%s+`([^`]+)`%s*$")
            if name then
               if modules[m][name] == nil then problems[#problems + 1] = rel .. ": `" .. name .. "` is not a public declaration of " .. m end
               headings[name] = true
            end
         end
         f:close()
         local names = {}
         for name, needed in pairs(modules[m]) do
            if needed then names[#names + 1] = name end
         end
         table.sort(names)
         for _, name in ipairs(names) do
            if headings[name] then documented = documented + 1
            else problems[#problems + 1] = rel .. ": no heading for " .. m .. "." .. name end
         end
      end
   end
   if #problems > 0 then
      io.stderr:write("api_surface: the reference pages do not match the public API:\n")
      for _, p in ipairs(problems) do io.stderr:write("  ", p, "\n") end
      os.exit(1)
   end
   io.write("api_surface: ", documented, " public declarations documented in ", #order, " reference pages\n")
end

local function main(argv)
   local cmd, opts = nil, { titanc = "titanc" }
   local i = 1
   while i <= #argv do
      local a = argv[i]
      if a == "--rev" or a == "-o" or a == "--titanc" then
         if not argv[i + 1] then die(a .. " needs a value") end
         opts[a == "--rev" and "rev" or a == "-o" and "out" or "titanc"] = argv[i + 1]
         i = i + 2
      elseif a:sub(1, 1) ~= "-" and not cmd then cmd = a; i = i + 1
      else die("unknown option " .. a) end
   end
   local sdk = titan_sdk.select(opts.titanc, die)
   titan_sdk.reexec(sdk, arg[0], argv)
   parser = titan_sdk.parser(sdk)
   if cmd == "extract" then
      if not opts.rev or not opts.out then die("extract needs --rev REV and -o FILE") end
      local f = io.open(opts.out, "rb")
      if f then f:close(); die(opts.out .. " exists; a pinned manifest is never rewritten") end
      local rev = capture("git -C " .. q(ROOT) .. " rev-parse " .. q(opts.rev .. "^{commit}")):gsub("%s+$", "")
      write_file(opts.out, encode({ schema = 1, commit = rev, surface = collect(rev) }) .. "\n")
      io.write("api_surface: wrote ", opts.out, " from ", rev, " (sha256 ", sha256(opts.out), ")\n")
   elseif cmd == "dump" then
      local text = encode({ schema = 1, commit = "working tree", surface = collect(nil) }) .. "\n"
      if opts.out then write_file(opts.out, text) else io.write(text) end
   elseif cmd == "doc-coverage" then
      doc_coverage()
   elseif cmd == "check" then
      local path = ROOT .. "/" .. PINNED
      local digest = sha256(path)
      if digest ~= PINNED_SHA256 then die(PINNED .. " has sha256 " .. tostring(digest) .. ", expected " .. PINNED_SHA256) end
      local f = assert(io.open(path, "rb"))
      local pinned = decode(f:read("a"))
      f:close()
      local now = collect(nil)
      -- Titan 0.6 parser.lua:338 stored { tag = "no" } (truthy in Lua) in
      -- Ast.TypeArray.isconst, so gen/api-surface.phase2.json recorded plain
      -- array parameters as `const {...}`. Normalize those pinned spellings
      -- back to plain `{...}` without touching the frozen Phase 2 manifest.
      for _, t in ipairs(TARGETS) do
         for _, entry in pairs(pinned.surface[t]) do
            for _, p in ipairs(entry.params or {}) do
               if type(p.type) == "string" then p.type = p.type:gsub("^const %{(.*)%}(%??)$", "{%1}%2") end
               if type(p.resolved) == "string" then p.resolved = p.resolved:gsub("^const %{(.*)%}(%??)$", "{%1}%2") end
            end
         end
      end
      local count, problems = 0, {}
      for _, t in ipairs(TARGETS) do
         local keys = {}
         for k in pairs(pinned.surface[t]) do keys[#keys + 1] = k end
         table.sort(keys)
         for _, k in ipairs(keys) do check_entry(t .. " " .. k, pinned.surface[t][k], now[t][k], problems) end
         count = count + #keys
      end
      if #problems > 0 then
         io.stderr:write("api_surface: the public API no longer matches ", PINNED, " (", pinned.commit, "):\n")
         for _, p in ipairs(problems) do io.stderr:write("  ", p, "\n") end
         os.exit(1)
      end
      io.write("api_surface: ", count, " pinned declarations kept on native and browser (", PINNED, ")\n")
   else
      die("usage: lua tools/api_surface.lua [--titanc TITANC] extract --rev REV -o FILE | dump [-o FILE] | check | doc-coverage")
   end
end

main(arg)
