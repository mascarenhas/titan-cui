-- The API contract of the high-level modules (design §7.2, G3), checked from outside:
--
--   lua tools/api_contract.lua --titanc TITANC --native DIR --browser DIR [--root DIR]
--
-- 1. Purity (G3): every .titan file under src/cui/{views,kanban,forms,commands}/, found by a
--    recursive walk, is parsed with the compiler's own parser (from the SDK of TITANC; the tool
--    re-runs itself under that SDK's Lua, tools/titan_sdk.lua) and must be ordinary Titan: no
--    foreign declaration, type, expression or state scope, no use of `ffi`, no import of a
--    `.titan` source or a path, and no import of another of the four modules. A file that does
--    not parse fails the check.
-- 2. Positive fixtures: every tests/contract/ok/*.titan spells the documented types
--    explicitly and must pass strict lint (--lint-enable=all, warnings and hints denied) as an
--    outside consumer of the built provider, on the native and on the browser target.
-- 3. Negative fixtures: every tests/contract/bad/*.titan starts with `-- expect: TEXT` and must
--    fail on both targets with an error diagnostic in that file whose message contains TEXT.
--
-- --native is the native provider directory (where cui.so and cui.a are; `make print-out`),
-- --browser the browser one (`<browser out>/provider`); --root the checkout (default: the one
-- holding this script). Exit status: 0 when everything holds, 1 when a fixture fails, 2 when the
-- setup is wrong (an option, a missing provider, an empty or unreadable fixture set or module
-- directory), 3 when the purity check fails. tools/api_contract_selftest.lua checks the failure
-- modes. Maintainer and CI tool (POSIX shell).

local function script_root()
   local dir = (arg and arg[0] or ""):match("^(.*)[/\\]tools[/\\][^/\\]*$")
   return dir ~= nil and dir ~= "" and dir or "."
end

package.path = script_root() .. "/tools/?.lua;" .. package.path
local titan_sdk = require("titan_sdk")

local MODULES = { "views", "kanban", "forms", "commands" }
local LINT = "--lint --lint-enable=all --lint-deny=warnings --lint-deny=hints"

local function q(s)
   return "'" .. tostring(s):gsub("'", "'\\''") .. "'"
end

local function setup_error(message)
   io.stderr:write("api-contract: ", message, "\n")
   os.exit(2)
end

-- Output and exit code of a shell command (stderr included).
local function capture(cmd)
   local p = io.popen(cmd .. " 2>&1; echo \"<exit $?>\"", "r")
   if not p then return "cannot run: " .. cmd, -1 end
   local out = p:read("a") or ""
   p:close()
   local code = tonumber(out:match("<exit (%d+)>%s*$")) or -1
   return out:gsub("<exit %d+>%s*$", ""), code
end

local function read_file(path)
   local f = io.open(path, "rb")
   if not f then return nil end
   local s = f:read("a")
   f:close()
   return s
end

local function file_exists(path)
   local f = io.open(path, "rb")
   if f then
      f:close()
      return true
   end
   return false
end

-- Every regular file under `dir` (recursively) whose name ends in `.titan`, sorted; nil and a
-- message when the directory cannot be walked.
local function titan_files(dir)
   local out, code = capture("find " .. q(dir) .. " -type f -name '*.titan'")
   if code ~= 0 then return nil, (out:gsub("%s+$", "")) end
   local list = {}
   for line in out:gmatch("[^\n]+") do list[#list + 1] = line end
   table.sort(list)
   return list
end

local function parse_args(argv)
   local o = { root = script_root() }
   local i = 1
   while i <= #argv do
      local a = argv[i]
      if a == "--titanc" or a == "--native" or a == "--browser" or a == "--root" then
         i = i + 1
         if not argv[i] then setup_error(a .. " needs a value") end
         o[a:sub(3)] = argv[i]
      elseif a == "-h" or a == "--help" then
         io.write("usage: lua tools/api_contract.lua --titanc TITANC --native DIR --browser DIR [--root DIR]\n")
         os.exit(0)
      else
         setup_error("unknown argument " .. a)
      end
      i = i + 1
   end
   for _, k in ipairs({ "titanc", "native", "browser" }) do
      if not o[k] then setup_error("--" .. k .. " is required (both targets are checked)") end
   end
   return o
end

------------------------------------------------------------------------------------------ purity

-- AST nodes a high-level module never contains (titan-compiler/ast.lua).
local FORBIDDEN = {
   ["Ast.TopLevelForeignImport"] = "a foreign import",
   ["Ast.TopLevelForeignFunc"] = "a foreign function",
   ["Ast.TopLevelForeignTypeAlias"] = "a foreign type alias",
   ["Ast.TypeForeignName"] = "a foreign type",
   ["Ast.TypeForeignFunction"] = "a foreign function type",
   ["Ast.TypeCPointer"] = "a C pointer type",
   ["Ast.TypeCArray"] = "a C array type",
   ["Ast.TypeOwned"] = "an owned C type",
   ["Ast.ExpForeignType"] = "a foreign type expression",
   ["Ast.ExpForeignLiteral"] = "a foreign literal",
   ["Ast.StatPublish"] = "a state scope (`in ... do`)",
   ["Ast.StatAdopt"] = "a state adoption",
}

-- Violations of G3 in the parsed `prog` of `path` (a file of `module`), appended to `violations`.
local function check_tree(prog, path, module, violations)
   local seen = {}
   local function report(node, what)
      local line = type(node.loc) == "table" and node.loc.line or 0
      violations[#violations + 1] = ("%s:%d: %s"):format(path, line, what)
   end
   local function visit(node)
      if type(node) ~= "table" or seen[node] then return end
      seen[node] = true
      local tag = node._tag
      if tag ~= nil then
         if FORBIDDEN[tag] then
            report(node, "contains " .. FORBIDDEN[tag])
         elseif tag == "Ast.VarName" and node.name == "ffi" then
            report(node, "uses `ffi`")
         elseif tag == "Ast.TopLevelImport" then
            local name = node.modname
            if node.source_required then
               report(node, "imports the source " .. name .. ".titan")
            elseif name:find("/", 1, true) or name:find("\\", 1, true) then
               report(node, "imports the path " .. name)
            end
            for _, other in ipairs(MODULES) do
               if other ~= module and name == "cui." .. other then
                  report(node, "imports cui." .. other .. " (the high-level modules never import each other)")
               end
            end
         end
      end
      for k, v in pairs(node) do
         if k ~= "loc" then visit(v) end
      end
   end
   visit(prog)
end

-- Checks one module directory; setup problems and violations are appended. Returns the file count.
local function purity_of(o, parser, module, problems, violations)
   local dir = o.root .. "/src/cui/" .. module
   local files, err = titan_files(dir)
   if not files then
      problems[#problems + 1] = "cannot walk " .. dir .. ": " .. err
      return 0
   end
   if #files == 0 then
      problems[#problems + 1] = dir .. " holds no .titan file"
      return 0
   end
   for _, path in ipairs(files) do
      local src = read_file(path)
      if not src then
         problems[#problems + 1] = "cannot read " .. path
      else
         local prog, perr = parser.parse(path, src)
         if not prog then
            violations[#violations + 1] = path .. ": does not parse: " .. parser.error_to_string(perr)
         else
            check_tree(prog, path, module, violations)
         end
      end
   end
   return #files
end

------------------------------------------------------------------------------------------ fixtures

local function lint(o, target, tree, module)
   local path = target == "browser" and (o.browser .. ";" .. o.sdk .. "/lib/titan-browser/0.6")
      or (o.native .. ";" .. o.sdk .. "/lib/titan/0.6;;")
   local cmd = "env -u TITAN_PATH -u TITAN_ROOT -u TITAN_TARGET TITAN_PATH_0_6=" .. q(path) .. " " .. q(o.titanc) .. " "
      .. LINT .. (target == "browser" and " -T browser" or "") .. " --tree " .. q(tree) .. " " .. q(module)
   return capture(cmd)
end

-- The fixtures of tests/contract/<kind>, as { path, module, want? }; setup problems recorded.
local function fixtures(o, kind, problems)
   local dir = o.root .. "/tests/contract/" .. kind
   local files, err = titan_files(dir)
   if not files then
      problems[#problems + 1] = "cannot walk " .. dir .. ": " .. err
      return {}
   end
   local list = {}
   for _, path in ipairs(files) do
      local rel = path:sub(#dir + 2)
      if rel:find("/", 1, true) then
         problems[#problems + 1] = path .. ": fixtures sit directly in " .. dir
      else
         local src = read_file(path)
         if not src then
            problems[#problems + 1] = "cannot read " .. path
         else
            local f = { path = path, module = rel:gsub("%.titan$", ""), dir = dir }
            if kind == "bad" then
               f.want = src:match("^%-%- expect: ([^\n]-)%s*\n")
               if not f.want or f.want == "" then problems[#problems + 1] = path .. ": the first line must be `-- expect: TEXT`" end
            end
            list[#list + 1] = f
         end
      end
   end
   if #files == 0 then problems[#problems + 1] = "no fixture in " .. dir end
   return list
end

-- The error diagnostic of `f`'s own file whose message contains `f.want`, or nil.
local function matching_error(f, out)
   local name = f.module .. ".titan"
   for line in out:gmatch("[^\n]+") do
      local file, msg = line:match("^(.-):%d+:%d+: (.*)$")
      if file and (file == name or file:sub(-#name - 1) == "/" .. name) and msg:find("error", 1, true)
         and msg:find(f.want, 1, true) then
         return line
      end
   end
   return nil
end

------------------------------------------------------------------------------------------ main

local function main(argv)
   local o = parse_args(argv)
   local sdk = titan_sdk.select(o.titanc, setup_error)
   titan_sdk.reexec(sdk, arg[0], argv)
   local parser = titan_sdk.parser(sdk)
   o.titanc, o.sdk = sdk.titanc, sdk.root
   local problems = {}
   if not (file_exists(o.native .. "/cui.so") or file_exists(o.native .. "/cui.a")) then
      problems[#problems + 1] = "no built native provider in " .. o.native .. " (make build)"
   end
   if not file_exists(o.browser .. "/cui.a") then
      problems[#problems + 1] = "no built browser provider in " .. o.browser .. " (make browser)"
   end
   local ok_cases = fixtures(o, "ok", problems)
   local bad_cases = fixtures(o, "bad", problems)

   local violations, scanned = {}, 0
   for _, m in ipairs(MODULES) do scanned = scanned + purity_of(o, parser, m, problems, violations) end

   if #problems > 0 then
      for _, p in ipairs(problems) do io.stderr:write("api-contract: ", p, "\n") end
      os.exit(2)
   end
   if #violations > 0 then
      for _, v in ipairs(violations) do io.stderr:write("api-contract: purity: ", v, "\n") end
      io.stderr:write(("api-contract: purity: %d violation(s) in %d files\n"):format(#violations, scanned))
      os.exit(3)
   end
   io.write(("api-contract: purity: %d files under src/cui/{%s} are plain Titan\n"):format(scanned, table.concat(MODULES, ",")))

   local failed, checked = 0, 0
   for _, target in ipairs({ "native", "browser" }) do
      for _, f in ipairs(ok_cases) do
         local out, status = lint(o, target, f.dir, f.module)
         checked = checked + 1
         if status ~= 0 or out:match("%S") then
            failed = failed + 1
            io.write(("FAIL %s [%s]: must pass strict lint, exit %d:\n%s\n"):format(f.path, target, status, out))
         else
            io.write(("ok   %s [%s]\n"):format(f.path, target))
         end
      end
      for _, f in ipairs(bad_cases) do
         local out, status = lint(o, target, f.dir, f.module)
         checked = checked + 1
         local hit = matching_error(f, out)
         if status == 0 then
            failed = failed + 1
            io.write(("FAIL %s [%s]: compiled, but must be refused with `%s`\n"):format(f.path, target, f.want))
         elseif not hit then
            failed = failed + 1
            io.write(("FAIL %s [%s]: refused, but not by an error in it containing `%s`:\n%s\n"):format(f.path, target, f.want, out))
         else
            io.write(("ok   %s [%s] refused: %s\n"):format(f.path, target, hit))
         end
      end
   end
   if failed > 0 then
      io.write(("api-contract: %d of %d checks failed\n"):format(failed, checked))
      os.exit(1)
   end
   io.write(("api-contract: %d positive and %d negative fixtures hold on native and browser (%d checks)\n")
      :format(#ok_cases, #bad_cases, checked))
end

main(arg)
