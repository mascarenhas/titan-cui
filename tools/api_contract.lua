-- The API contract of the high-level modules (design §7.2, G3), checked from outside:
--
--   lua tools/api_contract.lua --titanc TITANC --native DIR --browser DIR
--
-- 1. Purity (G3): every .titan file under src/cui/{views,kanban,forms,commands}/, found by a
--    recursive walk, is ordinary Titan: no `foreign`, no `ffi.`, no import of a `.titan`
--    source path, and no import of another of the four modules.
-- 2. Positive fixtures: every tests/contract/ok/*.titan spells the documented types
--    explicitly and must pass strict lint (--lint-enable=all, warnings and hints denied) as an
--    outside consumer of the built provider, on the native and on the browser target.
-- 3. Negative fixtures: every tests/contract/bad/*.titan starts with `-- expect: TEXT` and must
--    fail on both targets with an error diagnostic in that file whose message contains TEXT.
--
-- --native is the native provider directory (where cui.so and cui.a are; `make print-out`),
-- --browser the browser one (`<browser out>/provider`). Exit status: 0 when everything holds,
-- 1 when a fixture fails, 2 when the setup is wrong (an option, a missing provider, an empty or
-- unreadable fixture set), 3 when the purity check fails. Maintainer and CI tool (POSIX shell).

local function script_root()
   local dir = (arg and arg[0] or ""):match("^(.*)[/\\]tools[/\\][^/\\]*$")
   return dir ~= nil and dir ~= "" and dir or "."
end

local ROOT = script_root()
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
   local o = {}
   local i = 1
   while i <= #argv do
      local a = argv[i]
      if a == "--titanc" or a == "--native" or a == "--browser" then
         i = i + 1
         if not argv[i] then setup_error(a .. " needs a value") end
         o[a:sub(3)] = argv[i]
      elseif a == "-h" or a == "--help" then
         io.write("usage: lua tools/api_contract.lua --titanc TITANC --native DIR --browser DIR\n")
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

-- `src` with comments removed and every string literal replaced by `"S<n>"`; `strings[n]` is
-- the literal's text. Lines are kept, so positions still count lines.
local function lex(src)
   local code, strings = {}, {}
   local i, n = 1, #src
   local function long_bracket(at)
      local eq = src:match("^%[(=*)%[", at)
      return eq
   end
   while i <= n do
      local c = src:sub(i, i)
      if c == "-" and src:sub(i + 1, i + 1) == "-" then
         local eq = long_bracket(i + 2)
         local stop
         if eq then
            local _, e = src:find("]" .. eq .. "]", i + 4 + #eq, true)
            stop = e or n
         else
            stop = (src:find("\n", i, true) or (n + 1)) - 1
         end
         code[#code + 1] = (src:sub(i, stop):gsub("[^\n]", ""))
         i = stop + 1
      elseif c == "[" and long_bracket(i) then
         local eq = long_bracket(i)
         local _, e = src:find("]" .. eq .. "]", i + 2 + #eq, true)
         e = e or n
         strings[#strings + 1] = src:sub(i + 2 + #eq, e - 2 - #eq)
         code[#code + 1] = "\"S" .. #strings .. "\"" .. (src:sub(i, e):gsub("[^\n]", ""))
         i = e + 1
      elseif c == "\"" or c == "'" then
         local j, text = i + 1, {}
         while j <= n do
            local d = src:sub(j, j)
            if d == "\\" then
               text[#text + 1] = src:sub(j, j + 1)
               j = j + 2
            elseif d == c or d == "\n" then
               break
            else
               text[#text + 1] = d
               j = j + 1
            end
         end
         strings[#strings + 1] = table.concat(text)
         code[#code + 1] = "\"S" .. #strings .. "\""
         i = j + 1
      else
         local stop = (src:find("[%-%[\"']", i + 1)) or (n + 1)
         code[#code + 1] = src:sub(i, stop - 1)
         i = stop
      end
   end
   return table.concat(code), strings
end

local function line_of(text, pos)
   local _, count = text:sub(1, pos):gsub("\n", "")
   return count + 1
end

-- Violations of G3 in one module directory; setup problems are returned separately.
local function purity_of(module, problems, violations)
   local dir = ROOT .. "/src/cui/" .. module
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
         local code, strings = lex(src)
         local function report(pos, what) violations[#violations + 1] = ("%s:%d: %s"):format(path, line_of(code, pos), what) end
         for pos in code:gmatch("()%f[%w_]foreign%f[^%w_]") do report(pos, "uses `foreign`") end
         for pos in code:gmatch("()%f[%w_]ffi%s*%.") do report(pos, "uses `ffi.`") end
         for pos, k in code:gmatch("()%f[%w_]import%s*%(?%s*\"S(%d+)\"") do
            local name = strings[tonumber(k)]
            if name:match("%.titan$") or name:find("/", 1, true) or name:find("\\", 1, true) then
               report(pos, "imports the source path \"" .. name .. "\"")
            end
            for _, other in ipairs(MODULES) do
               if other ~= module and name == "cui." .. other then
                  report(pos, "imports cui." .. other .. " (the high-level modules never import each other)")
               end
            end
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
local function fixtures(kind, problems)
   local dir = ROOT .. "/tests/contract/" .. kind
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
   local problems = {}
   local root_out, code = capture(q(o.titanc) .. " --print-root")
   if code ~= 0 then setup_error("cannot run " .. o.titanc .. " --print-root: " .. root_out) end
   o.sdk = root_out:gsub("%s+$", "")
   if not (read_file(o.native .. "/cui.so") or read_file(o.native .. "/cui.a")) then
      problems[#problems + 1] = "no built native provider in " .. o.native .. " (make build)"
   end
   if not read_file(o.browser .. "/cui.a") then
      problems[#problems + 1] = "no built browser provider in " .. o.browser .. " (make browser)"
   end
   local ok_cases = fixtures("ok", problems)
   local bad_cases = fixtures("bad", problems)

   local violations, scanned = {}, 0
   for _, m in ipairs(MODULES) do scanned = scanned + purity_of(m, problems, violations) end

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
