-- Checks every fenced `titan` block of the manual, the README and the agent
-- skill. Each block names its class in the fence's info string:
--
--   ```titan signature [target=T] [module=M]  declarations only, compared with the public API
--   ```titan module [target=T] [name=ID]      a complete outside-consumer module: strict lint
--   ```titan fragment [target=T] [name=ID]    statements, wrapped in a function: strict lint
--   ```titan browser [name=ID]                a browser-only module (module target=browser)
--   ```titan nocheck reason="..."             never checked; the reason is required
--
-- A bare ```titan block is an error. T is `shared` (the default), `native` or
-- `browser`; shared blocks are checked on both targets. Module and fragment
-- blocks with the same name in one file are joined, in order, into one unit.
--
-- Strict lint means `titanc --lint --lint-enable=all --lint-deny=warnings
-- --lint-deny=hints`, run as an outside consumer of the built provider (no -I),
-- per target. A fragment gets a harness that imports only the modules the
-- fragment names, by their conventional local names (`cui`, `app`, `layout`,
-- ..., `string`, `math`, ...), and takes `ui: cui.Context` when the fragment
-- uses `ui`:
--
--   local cui = import "cui"
--   local controls = import "cui.controls"
--
--   function fragment(ui: cui.Context)
--   <the fragment>
--   end
--
-- so the harness itself never adds an unused import or a module that does not
-- exist on the target: a shared fragment that names a native-only module
-- (`files`) or a browser-only one (`web`) is an error until it says which
-- target it is for.
--
-- Signature blocks belong to the module of their reference page
-- (doc/reference/cui-x-y.md documents cui.x.y) unless module= names another,
-- and are checked on the targets that module exists on. Each declaration is
-- read by tools/api_surface.lua, as if it were source, and compared with the
-- same declaration in `api_surface.lua dump` of the working tree: kind,
-- parameter names and types, results, record fields, union variants. A
-- function header needs no body in a signature block.
--
--   lua scripts/doc_snippets.lua --native DIR [--browser DIR] [--titanc TITANC] [--work PARENT] [--keep] [FILE...]
--   lua scripts/doc_snippets.lua --suggest [FILE...]    print a class for every bare block
--   lua scripts/doc_snippets.lua --annotate FILE...     write those classes into FILE's bare fences
--
-- DIR is the build output holding the provider (`cui.so`/`cui.a`, or the
-- browser `cui.a`). Everything else comes from the one SDK of TITANC (default:
-- `titanc` on PATH, resolved once): the compiler that lints, its standard
-- library and browser build profile, and the Lua that parses (the script
-- re-runs itself under that Lua; tools/titan_sdk.lua). Without --browser,
-- blocks that need the browser are an error. FILE defaults to README.md,
-- skills/titan-cui/SKILL.md and every doc/**/*.md. A fence left open runs to
-- the end of its file and is an error.
--
-- The scratch tree is a fresh directory the run creates for itself inside
-- PARENT (default: DIR), named doc-check.XXXXXXXXXXXX and marked with the
-- run's nonce. The run removes only that directory, on success and on
-- failure (--keep leaves it and prints its path); PARENT and anything else in
-- it are never touched, so concurrent runs can share a PARENT.

local function script_root()
   local dir = (arg and arg[0] or ""):match("^(.*)[/\\]scripts[/\\][^/\\]*$")
   return dir ~= nil and dir ~= "" and dir or "."
end
local ROOT = script_root()

local function q(s) return "'" .. tostring(s):gsub("'", "'\\''") .. "'" end

-- the run's own scratch directory, its nonce, and whether to leave it (--keep)
local WORK_MARKER = ".doc-check-owner"
local work_dir, work_nonce, keep_work

local function remove_work()
   if not work_dir or keep_work then return end
   local f = io.open(work_dir .. "/" .. WORK_MARKER, "rb")
   local owner = f and f:read("a")
   if f then f:close() end
   if owner == work_nonce then os.execute("rm -rf " .. q(work_dir)) end
   work_dir = nil
end

local function die(msg)
   remove_work()
   io.stderr:write("doc_snippets: ", msg, "\n")
   os.exit(2)
end

-- stdout+stderr of a shell command, and whether it succeeded
local function run(cmd)
   local p = assert(io.popen(cmd .. " 2>&1", "r"))
   local out = p:read("a")
   local ok = p:close()
   return out, ok == true
end

local function capture(cmd)
   local out, ok = run(cmd)
   if not ok then die("command failed: " .. cmd .. "\n" .. out) end
   return out
end

local function read_file(path)
   local f = assert(io.open(path, "rb"))
   local s = f:read("a")
   f:close()
   return s
end

local function write_file(path, text)
   local f = assert(io.open(path, "wb"))
   f:write(text)
   f:close()
end

local function lines_of(text)
   local out = {}
   for line in (text .. "\n"):gmatch("(.-)\r?\n") do out[#out + 1] = line end
   if out[#out] == "" then out[#out] = nil end
   return out
end

----------------------------------------------------------------------------- the selected SDK

package.path = ROOT .. "/tools/?.lua;" .. package.path
local titan_sdk = require("titan_sdk")
local json = require("json")
local SDK, parser   -- set once in main, from --titanc

-- Creates the run's scratch directory inside `parent`: `mkdir` of a fresh
-- random name fails when the name exists, so the directory is this run's alone.
local function make_work(parent)
   capture("mkdir -p " .. q(parent))
   for _ = 1, 64 do
      local name = ("%s/doc-check.%06x%06x"):format(parent, math.random(0, 0xffffff), math.random(0, 0xffffff))
      if select(2, run("mkdir " .. q(name))) then
         work_dir = name
         work_nonce = ("%s %d %.6f %x"):format(name, os.time(), os.clock(), math.random(0, 0x7fffffff))
         write_file(name .. "/" .. WORK_MARKER, work_nonce)
         return name
      end
   end
   die("cannot create a scratch directory in " .. parent)
end

----------------------------------------------------------------------------- fenced blocks

local CLASSES = {
   signature = { target = true, module = true },
   module = { target = true, name = true },
   fragment = { target = true, name = true },
   browser = { name = true },
   nocheck = { reason = true },
}
local TARGET_SETS = { shared = { "native", "browser" }, native = { "native" }, browser = { "browser" } }

-- "titan fragment target=native name=x reason=\"a b\"" -> words, attrs (nil, message on a malformed string)
local function parse_info(info)
   local words, attrs, pos = {}, {}, 1
   while true do
      local s = info:match("^%s*()", pos)
      if s > #info then break end
      local key, value, e
      key, e = info:match('^([%w_%-]+)="()', s)
      if key then
         local close = info:find('"', e, true)
         if not close then return nil, "unterminated quoted value in info string" end
         value, pos = info:sub(e, close - 1), close + 1
      else
         local word
         word, pos = info:match("^(%S+)()", s)
         key, value = word:match("^([%w_%-]+)=(.*)$")
         if not key then words[#words + 1] = word end
      end
      if key then
         if attrs[key] then return nil, "attribute " .. key .. " given twice" end
         attrs[key] = value
      end
   end
   return words, attrs
end

-- every fenced block of a Markdown file: { file, line (fence), body_line, indent, fence, info, body }
local function fenced_blocks(path, text)
   local lines, out, i = lines_of(text), {}, 1
   while i <= #lines do
      local indent, fence, info = lines[i]:match("^( *)(```+)%s*(.-)%s*$")
      if not fence then indent, fence, info = lines[i]:match("^( *)(~~~+)%s*(.-)%s*$") end
      if fence and #indent < 4 then
         local body, j = {}, i + 1
         local close = "^ *" .. fence:sub(1, 1):rep(#fence):gsub("%p", "%%%0") .. "+%s*$"
         while j <= #lines and not lines[j]:match(close) do
            local line = lines[j]
            body[#body + 1] = line:sub(1, #indent):match("^ *$") and line:sub(#indent + 1) or line:gsub("^ +", "")
            j = j + 1
         end
         out[#out + 1] = { file = path, line = i, body_line = i + 1, indent = indent, fence = fence, info = info, body = body,
            unclosed = j > #lines }
         i = j + 1
      else
         i = i + 1
      end
   end
   return out
end

local function default_files()
   local files = { "README.md", "skills/titan-cui/SKILL.md" }
   for path in capture("cd " .. q(ROOT) .. " && find doc -name '*.md' -type f | LC_ALL=C sort"):gmatch("[^\n]+") do
      files[#files + 1] = path
   end
   return files
end

-- doc/reference/cui-x-y.md documents cui.x.y
local function page_module(path)
   local name = path:match("^doc/reference/(cui[%w%-]*)%.md$")
   return name and (name:gsub("%-", "."))
end

----------------------------------------------------------------------------- code scanning

-- `text` with comments and string contents blanked, so names inside them do not count
local function strip_code(text)
   local out, i, n = {}, 1, #text
   while i <= n do
      local c = text:sub(i, i)
      local long = text:match("^%-%-%[(=*)%[", i) or text:match("^%[(=*)%[", i)
      if long then
         local open = text:match("^%-%-", i) and 4 + #long or 2 + #long
         local _, e = text:find("]" .. long .. "]", i + open, true)
         e = e or n
         out[#out + 1] = text:sub(i, e):gsub("[^\n]", " ")
         i = e + 1
      elseif text:match("^%-%-", i) then
         local e = (text:find("\n", i, true) or (n + 1)) - 1
         out[#out + 1] = (" "):rep(e - i + 1)
         i = e + 1
      elseif c == '"' or c == "'" then
         local j = i + 1
         while j <= n do
            local d = text:sub(j, j)
            if d == "\\" then j = j + 2
            elseif d == c or d == "\n" then break
            else j = j + 1 end
         end
         out[#out + 1] = c .. (" "):rep(math.max(0, j - i - 1)) .. c
         i = j + 1
      else
         out[#out + 1] = c
         i = i + 1
      end
   end
   return table.concat(out)
end

-- names in `aliases` used as `name.` or `name:` (not as a field of something else), and whether `ui` is used
local function names_used(text, aliases)
   local code, used = strip_code(text), {}
   for s, name in code:gmatch("()([%a_][%w_]*)%s*[%.:][%a_]") do
      local before = s > 1 and code:sub(s - 1, s - 1) or ""
      if aliases[name] and not before:match("[%w_%.:]") then used[name] = true end
   end
   local uses_ui = false
   for s in code:gmatch("()%f[%w_]ui%f[^%w_]") do
      local before = s > 1 and code:sub(s - 1, s - 1) or ""
      if not before:match("[%.:]") then uses_ui = true end
   end
   -- a fragment that declares its own `ui` needs none from the harness
   if code:match("%f[%w_]local%s+ui%f[^%w_]") or code:match("%f[%w_]const%s+ui%f[^%w_]") then uses_ui = false end
   return used, uses_ui
end

----------------------------------------------------------------------------- the public API

-- standard-library modules by their short import names (the parser normalizes them)
local STDLIB = { "async", "browser", "fs", "gc", "http", "io", "json", "lua", "math", "os", "path", "peg",
   "protobuf", "reflect", "sqlite3", "string", "test", "thread", "timer", "transfer", "url", "websocket" }

local function src_modules()
   local mods = {}
   for path in capture("cd " .. q(ROOT) .. " && find src/cui -name '*.titan' -type f"):gmatch("[^\n]+") do
      mods[path:match("^src/(.-)/[^/]+$"):gsub("/", ".")] = true
   end
   return mods
end

local function decode_surface(text)
   local ok, doc = pcall(json.decode, text)
   if not ok then die("cannot read the API surface: " .. tostring(doc)) end
   return doc.surface
end

-- the module of a surface key: the longest module name that prefixes it
local function key_module(key, modules)
   local best
   for m in pairs(modules) do
      if key:sub(1, #m + 1) == m .. "." and (not best or #m > #best) then best = m end
   end
   return best
end

-- api: { surface = {native=..., browser=...}, modules = set, targets = {module = {native=true,...}},
--        aliases = {alias = module}, resolved_alias = {target = {"m.T" = resolved}} }
local function load_api()
   local modules = src_modules()
   local surface = decode_surface(capture("cd " .. q(ROOT) .. " && " .. q(SDK.lua) .. " tools/api_surface.lua --titanc " ..
      q(SDK.titanc) .. " dump"))
   local targets, resolved_alias = {}, { native = {}, browser = {} }
   for _, t in ipairs({ "native", "browser" }) do
      for key, e in pairs(surface[t]) do
         local m = key_module(key, modules)
         if m then
            targets[m] = targets[m] or {}
            targets[m][t] = true
         end
         if e.kind == "alias" then resolved_alias[t][key] = e.resolved end
      end
   end
   local aliases = {}
   for m in pairs(modules) do aliases[m:match("([^.]+)$")] = m end
   for _, m in ipairs(STDLIB) do aliases[m] = aliases[m] or m end
   return { surface = surface, modules = modules, targets = targets, aliases = aliases, resolved_alias = resolved_alias }
end

----------------------------------------------------------------------------- problems

local problems = {}
local function problem(file, line, msg)
   problems[#problems + 1] = ("%s:%d: %s"):format(file, line, msg)
end

----------------------------------------------------------------------------- signature blocks

-- Body-less function headers get an `end`: a header runs until the next line
-- that starts in column 1 (other than a `)` or `:` continuation).
local function close_headers(lines)
   local out, map, open = {}, {}, false
   for i, line in ipairs(lines) do
      local starts = line:match("^[%a_]")
      if open and starts then
         out[#out + 1] = "end"
         open = false
      end
      out[#out + 1] = line
      map[#out] = i
      if line:match("^function%s") or line:match("^local%s+function%s") then open = true end
   end
   if open then out[#out + 1] = "end" end
   return out, map
end

-- imports of every module under its conventional local name, so documented
-- types such as `cui.Color` or `browser.BrowserHandle` qualify as in source
local function alias_header(api)
   local names = {}
   for alias, m in pairs(api.aliases) do names[#names + 1] = ('local %s = import "%s"'):format(alias, m) end
   table.sort(names)
   return names
end

-- the surface key a top-level declaration documents (nil when it documents none)
local function decl_key(module, node)
   local tag = node._tag
   if tag == "Ast.TopLevelFunc" or tag == "Ast.TopLevelRecord" or tag == "Ast.TopLevelUnion"
      or tag == "Ast.TopLevelInterface" or tag == "Ast.TopLevelTypeAlias" then
      return module .. "." .. node.name
   elseif tag == "Ast.TopLevelMethod" then
      return module .. "." .. node.class .. ":" .. node.name
   elseif tag == "Ast.TopLevelStatic" and not node._record_constructor then
      return module .. "." .. node.class .. "." .. node.name
   elseif tag == "Ast.TopLevelVar" then
      return module .. "." .. node.decl.name
   end
end

local function expand(text, aliases, depth)
   depth = depth or 0
   if depth > 16 then return text end
   local changed = false
   local out = text:gsub("([%a_][%w_]*%.[%w_.]*[%w_])", function(name)
      if aliases[name] then changed = true; return "(" .. aliases[name] .. ")" end
   end)
   return changed and expand(out, aliases, depth + 1) or out
end

local function same_type(doc_type, real_type, real_resolved, aliases)
   return doc_type == real_type or expand(doc_type, aliases) == real_resolved
end

local function list_text(list, field)
   local parts = {}
   for i, x in ipairs(list or {}) do parts[i] = x.name and (x.name .. ": " .. x[field]) or x[field] end
   return table.concat(parts, ", ")
end

local function compare_decl(where, key, target, doc, real, aliases)
   local function bad(msg) problem(where.file, where.line, ("%s (%s): %s"):format(key, target, msg)) end
   if not real then return bad("documented, but not in the public API") end
   if doc.kind ~= real.kind then return bad(("documented as a %s, declared as a %s"):format(doc.kind, real.kind)) end
   if table.concat(doc.typeparams or {}, ",") ~= table.concat(real.typeparams or {}, ",") then
      bad("type parameters differ")
   end
   if doc.params then
      local same = #doc.params == #real.params
      for i = 1, math.min(#doc.params, #real.params) do
         local d, r = doc.params[i], real.params[i]
         same = same and d.name == r.name and same_type(d.type, r.type, r.resolved, aliases)
      end
      if not same then
         bad(("parameters are documented as (%s), declared as (%s)"):format(list_text(doc.params, "type"), list_text(real.params, "type")))
      end
      local dr, rr = doc.returns or {}, real.returns or {}
      local rsame = #dr == #rr
      for i = 1, math.min(#dr, #rr) do
         rsame = rsame and same_type(dr[i], rr[i], real.returns_resolved[i], aliases)
      end
      if not rsame then
         bad(("results are documented as (%s), declared as (%s)"):format(table.concat(dr, ", "), table.concat(rr, ", ")))
      end
   end
   if doc.kind == "record" then
      local same = #doc.fields == #real.fields
      for i = 1, math.min(#doc.fields, #real.fields) do
         local d, r = doc.fields[i], real.fields[i]
         same = same and d.name == r.name and d.const == r.const and same_type(d.type, r.type, r.resolved, aliases)
      end
      if not same then
         bad(("public fields are documented as {%s}, declared as {%s}"):format(list_text(doc.fields, "type"), list_text(real.fields, "type")))
      end
   elseif doc.kind == "union" then
      local d, r = {}, {}
      for i, v in ipairs(doc.variants) do d[i] = v.name end
      for i, v in ipairs(real.variants) do r[i] = v.name end
      if table.concat(d, ",") ~= table.concat(r, ",") then bad("variants differ") end
   elseif doc.kind == "alias" or doc.kind == "const" or doc.kind == "var" then
      if not same_type(doc.type, real.type, real.resolved, aliases) then
         bad(("type is documented as %s, declared as %s"):format(doc.type, real.type))
      end
   elseif doc.kind == "interface" then
      if list_text(doc.fields, "type") ~= list_text(real.fields, "type") or #doc.methods ~= #real.methods then
         bad("interface members differ")
      end
   end
end

local function check_signatures(blocks, api, work)
   local header = alias_header(api)
   -- files[relpath] = { lines = {...} }, where[key][target] = { file, line }
   local files, where, count = {}, {}, 0
   for _, b in ipairs(blocks) do
      local module = b.attrs.module or page_module(b.file)
      if not module then
         problem(b.file, b.line, "a signature block outside doc/reference/ needs module=")
      elseif not api.modules[module] then
         problem(b.file, b.line, "module " .. module .. " does not exist")
      else
         local targets = b.attrs.target and TARGET_SETS[b.attrs.target] or {}
         if not b.attrs.target then
            for _, t in ipairs({ "native", "browser" }) do
               if (api.targets[module] or {})[t] then targets[#targets + 1] = t end
            end
         end
         local closed, map = close_headers(b.body)
         local text = table.concat(header, "\n") .. "\n" .. table.concat(closed, "\n") .. "\n"
         local prog, err = parser.parse("block.titan", text)
         if not prog then
            local line = tonumber(parser.error_to_string(err):match("^block%.titan:(%d+):")) or 0
            local doc_line = map[line - #header] and (b.body_line + map[line - #header] - 1) or b.line
            problem(b.file, doc_line, parser.error_to_string(err):gsub("^block%.titan:%d+:%d+: ", ""))
         else
            local suffix = #targets == 2 and "" or ("." .. targets[1])
            local rel = "src/" .. module:gsub("%.", "/") .. "/doc" .. suffix .. ".titan"
            files[rel] = files[rel] or table.move(header, 1, #header, 1, {})
            local block_lines = files[rel]
            for i, node in ipairs(prog) do
               if i > #header then
                  if node._tag == "Ast.TopLevelImport" then
                     if not api.modules[node.modname] then
                        local found = false
                        local bare = node.modname:gsub("^titan%.", "")
                        for _, m in ipairs(STDLIB) do found = found or m == bare end
                        if not found then
                           problem(b.file, b.body_line + map[node.loc.line - #header] - 1, "imports " .. node.modname .. ", which does not exist")
                        end
                     else
                        for _, t in ipairs(targets) do
                           if not (api.targets[node.modname] or {})[t] then
                              problem(b.file, b.body_line + map[node.loc.line - #header] - 1, ("imports %s, which does not exist on %s"):format(node.modname, t))
                           end
                        end
                     end
                  end
                  local key = decl_key(module, node)
                  if key then
                     where[key] = where[key] or {}
                     for _, t in ipairs(targets) do
                        where[key][t] = { file = b.file, line = b.body_line + (map[node.loc.line - #header] or 1) - 1 }
                     end
                     count = count + 1
                  end
               end
            end
            for _, l in ipairs(closed) do block_lines[#block_lines + 1] = l end
         end
      end
   end
   if next(files) == nil then return 0 end
   -- read the documented declarations exactly as tools/api_surface.lua reads source
   local dir = work .. "/signatures"
   capture("mkdir -p " .. q(dir .. "/tools"))
   capture("cp " .. q(ROOT .. "/tools/api_surface.lua") .. " " .. q(ROOT .. "/tools/json.lua") .. " " ..
      q(ROOT .. "/tools/titan_sdk.lua") .. " " .. q(ROOT .. "/tools/parse_ast.titan") .. " " .. q(dir .. "/tools/"))
   -- Reuse the already-compiled parse_ast helper from ROOT/build/.parse-ast-cache
   -- (keeps signatures in its private scratch tree without invoking titanc again).
   if select(2, run("test -d " .. q(ROOT .. "/build/.parse-ast-cache"))) then
      capture("mkdir -p " .. q(dir .. "/build") .. " && cp -r " .. q(ROOT .. "/build/.parse-ast-cache") .. " " .. q(dir .. "/build/"))
   end
   for rel, lines in pairs(files) do
      capture("mkdir -p " .. q(dir .. "/" .. rel:match("^(.*)/")))
      write_file(dir .. "/" .. rel, table.concat(lines, "\n") .. "\n")
   end
   local out, ok = run("cd " .. q(dir) .. " && " .. q(SDK.lua) .. " tools/api_surface.lua --titanc " .. q(SDK.titanc) .. " dump")
   if not ok then
      problem("doc", 0, "signature blocks could not be read as declarations: " .. out:gsub("%s+$", ""))
      return count
   end
   local documented = decode_surface(out)
   for _, t in ipairs({ "native", "browser" }) do
      local keys = {}
      for key, e in pairs(documented[t]) do
         if not e.synthesized and where[key] and where[key][t] then keys[#keys + 1] = key end
      end
      table.sort(keys)
      for _, key in ipairs(keys) do
         compare_decl(where[key][t], key, t, documented[t][key], api.surface[t][key], api.resolved_alias[t])
      end
   end
   return count
end

----------------------------------------------------------------------------- lint units

local LINT = "--lint --lint-enable=all --lint-deny=warnings --lint-deny=hints"

-- the module text of a unit and its line map (generated line -> { file, line })
local function unit_source(unit, api)
   local lines, map = {}, {}
   local function add(text, file, line)
      lines[#lines + 1] = text
      if file then map[#lines] = { file = file, line = line } end
   end
   if unit.class == "fragment" then
      local body = {}
      for _, b in ipairs(unit.blocks) do
         for _, l in ipairs(b.body) do body[#body + 1] = l end
      end
      local used, uses_ui = names_used(table.concat(body, "\n"), api.aliases)
      if uses_ui then used.cui = true end
      local imports = {}
      for alias in pairs(used) do imports[#imports + 1] = alias end
      table.sort(imports)
      for _, alias in ipairs(imports) do add(('local %s = import "%s"'):format(alias, api.aliases[alias])) end
      add("")
      add(uses_ui and "function fragment(ui: cui.Context)" or "function fragment()")
      for _, b in ipairs(unit.blocks) do
         for i, l in ipairs(b.body) do add(l, b.file, b.body_line + i - 1) end
      end
      add("end")
      return lines, map, used
   end
   for _, b in ipairs(unit.blocks) do
      for i, l in ipairs(b.body) do add(l, b.file, b.body_line + i - 1) end
   end
   return lines, map, {}
end

local function lint_env(target, opts)
   if target == "native" then
      return "TITAN_PATH_0_7=" .. q(opts.native .. ";" .. SDK.root .. "/lib/titan/0.7"), ""
   end
   local profile = read_file(SDK.root .. "/lib/titan-browser/0.7/build-profile"):gsub("%s+", "")
   return "TITAN_PATH_0_7=" .. q(opts.browser .. ";" .. SDK.root .. "/lib/titan-browser/0.7") ..
      " TITAN_BUILD_PROFILE=" .. q(profile), "-T browser"
end

-- diagnostics with generated paths turned into documentation locations
local function relocate(out, dir, maps)
   return (out:gsub(dir:gsub("%p", "%%%0") .. "/(doc_%d+)%.titan:(%d+):?(%d*)", function(mod, line, col)
      local at = maps[mod] and maps[mod][tonumber(line)]
      if not at then return mod .. " (harness) line " .. line end
      return at.file .. ":" .. at.line .. (col ~= "" and (":" .. col) or "")
   end))
end

-- lints `units` on `target`, skipping those in `skip`; returns the set of failed unit ids
local function lint_target(target, units, opts, work, skip)
   local failed, todo = {}, {}
   for _, u in ipairs(units) do
      if not skip[u.id] then todo[#todo + 1] = u end
   end
   units = todo
   if #units == 0 then return failed end
   local dir = work .. "/" .. target
   capture("mkdir " .. q(dir))
   local names, maps = {}, {}
   for _, u in ipairs(units) do
      local lines, map = unit_source(u, opts.api)
      write_file(dir .. "/" .. u.id .. ".titan", table.concat(lines, "\n") .. "\n")
      names[#names + 1] = u.id
      maps[u.id] = map
   end
   local env, flags = lint_env(target, opts)
   local function lint(mods)
      return run("cd " .. q(dir) .. " && env " .. env .. " " .. q(SDK.titanc) .. " " .. flags .. " " .. LINT ..
         " --tree " .. q(dir) .. " " .. table.concat(mods, " "))
   end
   local _, ok = lint(names)
   if ok then return failed end
   -- type errors stop the run at the first failing module: lint each unit alone
   for _, u in ipairs(units) do
      local out, unit_ok = lint({ u.id })
      if not unit_ok then
         failed[u.id] = true
         problem(u.blocks[1].file, u.blocks[1].line, ("%s %s failed on %s:\n%s"):format(u.class,
            u.name and ("'" .. u.name .. "'") or "block", target, relocate(out, dir, maps):gsub("%s+$", "")))
      end
   end
   return failed
end

----------------------------------------------------------------------------- suggestions

-- a class for a bare block, from its shape: declarations without bodies on a
-- reference page are signatures; whatever parses as a module is a module;
-- the rest is a fragment
local function suggest(block, api)
   local text = table.concat(block.body, "\n") .. "\n"
   local in_reference = page_module(block.file) ~= nil
   local closed = close_headers(block.body)
   local prog = parser.parse("s.titan", table.concat(closed, "\n") .. "\n")
   if prog and in_reference then
      local bodies = false
      for _, node in ipairs(prog) do
         if node.block and node.block.stats and #node.block.stats > 0 and not node._record_constructor then bodies = true end
      end
      if not bodies then return "signature" end
   end
   if parser.parse("s.titan", text) then return "module" end
   local used = names_used(text, api.aliases)
   for alias in pairs(used) do
      local t = api.targets[api.aliases[alias]]
      if t and not t.browser then return "fragment target=native" end
      if t and not t.native then return "fragment target=browser" end
   end
   return "fragment"
end

----------------------------------------------------------------------------- main

local function parse_args(argv)
   local opts = { titanc = "titanc", files = {} }
   local i = 1
   while i <= #argv do
      local a = argv[i]
      local function value()
         i = i + 1
         if not argv[i] then die(a .. " needs a value") end
         return argv[i]
      end
      if a == "--native" then opts.native = value()
      elseif a == "--browser" then opts.browser = value()
      elseif a == "--titanc" then opts.titanc = value()
      elseif a == "--work" then opts.work = value()
      elseif a == "--keep" then opts.keep = true
      elseif a == "--suggest" then opts.mode = "suggest"
      elseif a == "--annotate" then opts.mode = "annotate"
      elseif a:sub(1, 2) == "--" then die("unknown option " .. a)
      else opts.files[#opts.files + 1] = a end
      i = i + 1
   end
   return opts
end

local abs = titan_sdk.absolute

-- prints the problems; the exit status
local function report_problems()
   if #problems == 0 then return 0 end
   for _, p in ipairs(problems) do io.stderr:write(p, "\n") end
   io.stderr:write(("doc-check: %d problem(s)\n"):format(#problems))
   return 1
end

local UNCLOSED = "unclosed %s fence: it runs to the end of the file, so nothing after line %d is checked"

local function main(argv)
   local opts = parse_args(argv)
   if opts.mode == "annotate" and #opts.files == 0 then die("--annotate needs the files to rewrite") end
   SDK = titan_sdk.select(opts.titanc, die)
   titan_sdk.reexec(SDK, arg[0], argv)
   parser = titan_sdk.parser(SDK)
   local files = #opts.files > 0 and opts.files or default_files()
   local api = load_api()
   opts.api = api

   if opts.mode then
      for _, file in ipairs(files) do
         local text = read_file(ROOT .. "/" .. file)
         local lines, changed = lines_of(text), 0
         local found = {}
         for _, b in ipairs(fenced_blocks(file, text)) do
            local words = parse_info(b.info)
            if b.unclosed then
               problem(file, b.line, UNCLOSED:format(b.fence, b.line))
            elseif words and words[1] == "titan" and not words[2] then
               found[#found + 1] = { block = b, class = suggest(b, api) }
            end
         end
         -- the module blocks of a tutorial or guide usually build one program together
         if not page_module(file) then
            local modules, mains = {}, 0
            for _, f in ipairs(found) do
               if f.class == "module" then
                  modules[#modules + 1] = f
                  if table.concat(f.block.body, "\n"):match("%f[%w_]function%s+main%s*%(") then mains = mains + 1 end
               end
            end
            if #modules > 1 and mains <= 1 then
               local stem = file:match("([^/]+)%.md$")
               for _, f in ipairs(modules) do f.class = "module name=" .. stem end
            end
         end
         for _, f in ipairs(found) do
            if opts.mode == "suggest" then
               io.write(("%s:%d: titan %s\n"):format(file, f.block.line, f.class))
            else
               lines[f.block.line] = f.block.indent .. f.block.fence .. "titan " .. f.class
               changed = changed + 1
            end
         end
         if opts.mode == "annotate" and changed > 0 then
            write_file(ROOT .. "/" .. file, table.concat(lines, "\n") .. "\n")
            io.write(("%s: classified %d block(s)\n"):format(file, changed))
         end
      end
      return report_problems()
   end

   if not opts.native then die("--native DIR is required (the build output holding cui.so/cui.a)") end
   opts.native = abs(opts.native)
   if opts.browser then opts.browser = abs(opts.browser) end
   for _, dir in ipairs({ opts.native, opts.browser }) do
      if not select(2, run("test -d " .. q(dir))) then die(dir .. " does not exist; build the provider first") end
   end
   keep_work = opts.keep
   local work = make_work(abs(opts.work or opts.native))

   local signatures, units, counts = {}, {}, { signature = 0, module = 0, fragment = 0, browser = 0, nocheck = 0 }
   local units_by_target = { native = {}, browser = {} }
   for _, file in ipairs(files) do
      local groups, order = {}, {}
      for _, b in ipairs(fenced_blocks(file, read_file(ROOT .. "/" .. file))) do
         local words, attrs = parse_info(b.info)
         if b.unclosed then
            problem(file, b.line, UNCLOSED:format(b.fence, b.line))
         elseif not words then
            problem(file, b.line, attrs)
         elseif words[1] == "titan" then
            local class = words[2]
            local spec = class and CLASSES[class]
            if not class then
               problem(file, b.line, "unclassified ```titan block (suggested: titan " .. suggest(b, api) .. ")")
            elseif not spec then
               problem(file, b.line, "unknown block class '" .. class .. "'")
            elseif words[3] then
               problem(file, b.line, "unexpected word '" .. words[3] .. "' in the info string")
            else
               local fine = true
               for key in pairs(attrs) do
                  if not spec[key] then
                     problem(file, b.line, ("%s blocks take no %s="):format(class, key))
                     fine = false
                  end
               end
               if attrs.target and not TARGET_SETS[attrs.target] then
                  problem(file, b.line, "target must be shared, native or browser")
                  fine = false
               end
               if class == "nocheck" and not (attrs.reason and attrs.reason:match("%S")) then
                  problem(file, b.line, 'nocheck blocks need reason="..."')
                  fine = false
               end
               if fine then
                  b.class, b.attrs = class, attrs
                  counts[class] = counts[class] + 1
                  if class == "signature" then
                     signatures[#signatures + 1] = b
                  elseif class ~= "nocheck" then
                     local target = class == "browser" and "browser" or (attrs.target or "shared")
                     local key = attrs.name or ("#" .. b.line)
                     local g = groups[key]
                     if not g then
                        g = { class = class == "browser" and "module" or class, target = target, name = attrs.name, blocks = {} }
                        groups[key] = g
                        order[#order + 1] = key
                     elseif g.class ~= (class == "browser" and "module" or class) or g.target ~= target then
                        problem(file, b.line, "blocks named " .. attrs.name .. " differ in class or target")
                     end
                     g.blocks[#g.blocks + 1] = b
                  end
               end
            end
         end
      end
      for _, key in ipairs(order) do units[#units + 1] = groups[key] end
   end

   for i, u in ipairs(units) do
      u.id = ("doc_%03d"):format(i)
      local _, _, used = unit_source(u, api)
      local where = u.blocks[1]
      for alias in pairs(used) do
         local m = api.aliases[alias]
         for _, t in ipairs(TARGET_SETS[u.target]) do
            if api.modules[m] and not (api.targets[m] or {})[t] then
               problem(where.file, where.line, ("the fragment names %s, which does not exist on %s; say target=%s"):format(
                  m, t, t == "native" and "browser" or "native"))
            end
         end
      end
      for _, t in ipairs(TARGET_SETS[u.target]) do
         if t == "browser" and not opts.browser then
            problem(where.file, where.line, "needs the browser provider (--browser DIR)")
         else
            local list = units_by_target[t]
            list[#list + 1] = u
         end
      end
   end

   local declarations = check_signatures(signatures, api, work)
   local native_failed = lint_target("native", units_by_target.native, opts, work, {})
   -- a unit that fails natively is reported once
   lint_target("browser", units_by_target.browser, opts, work, native_failed)

   io.write(("doc-check: titanc %s (SDK %s)\n"):format(SDK.titanc, SDK.root))
   io.write(("doc-check: %d file(s); %d signature block(s) (%d declarations), %d module, %d fragment, %d browser, %d nocheck block(s); %d native and %d browser lint unit(s)\n"):format(
      #files, counts.signature, declarations, counts.module, counts.fragment, counts.browser, counts.nocheck,
      #units_by_target.native, #units_by_target.browser))
   if keep_work then io.write("doc-check: kept the scratch tree ", work, "\n") end
   local status = report_problems()
   if status == 0 then io.write("doc-check: clean\n") end
   return status
end

local ok, status = xpcall(main, debug.traceback, arg)
remove_work()
if not ok then
   io.stderr:write("doc_snippets: ", tostring(status), "\n")
   os.exit(2)
end
os.exit(status)
