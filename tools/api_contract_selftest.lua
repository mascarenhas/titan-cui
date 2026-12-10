-- Self-test of tools/api_contract.lua's failure modes, on scratch checkouts (no provider is built
-- or linted: every case stops before the fixtures are compiled):
--
--   lua tools/api_contract_selftest.lua --titanc TITANC
--
-- Each case writes a small tree (src/cui/{views,kanban,forms,commands}, tests/contract/{ok,bad},
-- empty provider files), runs the tool with --root on it and checks the exit status and that every
-- expected line, and no unexpected purity line, is reported. Needs the SDK (the purity check parses
-- with the compiler's parser), so it runs from `make api-contract`, not `make self-test`.

local function script_root()
   local dir = (arg and arg[0] or ""):match("^(.*)[/\\]tools[/\\][^/\\]*$")
   return dir ~= nil and dir ~= "" and dir or "."
end

local ROOT = script_root()
local TOOL = ROOT .. "/tools/api_contract.lua"

local function q(s)
   return "'" .. tostring(s):gsub("'", "'\\''") .. "'"
end

local function fail(message)
   io.stderr:write("api_contract_selftest: ", message, "\n")
   os.exit(1)
end

local titanc
do
   local i = 1
   while i <= #arg do
      if arg[i] == "--titanc" and arg[i + 1] then
         titanc = arg[i + 1]
         i = i + 2
      else
         fail("usage: lua tools/api_contract_selftest.lua --titanc TITANC")
      end
   end
   if not titanc then fail("--titanc is required") end
end

-- the interpreter running this script (the tool re-runs itself under the SDK's Lua anyway)
local LUA = (function()
   local i = -1
   while arg[i - 1] do i = i - 1 end
   return arg[i] or "lua"
end)()

local function run(cmd)
   local p = assert(io.popen(cmd .. " 2>&1; echo \"<exit $?>\"", "r"))
   local out = p:read("a")
   p:close()
   local code = tonumber(out:match("<exit (%d+)>%s*$"))
   return out:gsub("<exit %d+>%s*$", ""), code
end

local function write(path, text)
   assert(os.execute("mkdir -p " .. q(path:match("^(.*)/[^/]*$"))))
   local f = assert(io.open(path, "wb"))
   f:write(text)
   f:close()
end

local CLEAN = "--- A clean module.\n-- @module cui.%s\n\nlocal cui = import \"cui\"\n\n" ..
   "--- A function.\nfunction f(): string return cui.VERSION end\n"

-- A scratch checkout whose modules are clean, with one fixture of each kind and both providers;
-- `edit(dir)` changes it for the case.
local function scratch(edit)
   local dir = os.tmpname()
   os.remove(dir)
   for _, m in ipairs({ "views", "kanban", "forms", "commands" }) do
      write(dir .. "/src/cui/" .. m .. "/" .. m .. ".titan", CLEAN:format(m))
   end
   write(dir .. "/tests/contract/ok/a_ok.titan", "local cui = import \"cui\"\n")
   write(dir .. "/tests/contract/bad/b_bad.titan", "-- expect: something\nlocal cui = import \"cui\"\n")
   write(dir .. "/native/cui.so", "")
   write(dir .. "/browser/cui.a", "")
   if edit then edit(dir) end
   return dir
end

local function contract(dir, extra)
   return run(q(LUA) .. " " .. q(TOOL) .. " --titanc " .. q(titanc) .. " --root " .. q(dir)
      .. " --native " .. q(dir .. "/native") .. " --browser " .. q(dir .. "/browser") .. (extra or ""))
end

local checks, failed = 0, 0

local function case(name, status, wants, edit, opts)
   opts = opts or {}
   local dir = scratch(edit)
   local out, code = contract(dir, opts.extra)
   os.execute("rm -rf " .. q(dir))
   checks = checks + 1
   local problems = {}
   if code ~= status then problems[#problems + 1] = ("exit %s, expected %d"):format(tostring(code), status) end
   for _, want in ipairs(wants) do
      if not out:find(want, 1, true) then problems[#problems + 1] = "missing `" .. want .. "`" end
   end
   if opts.purity_lines then
      local n = 0
      for line in out:gmatch("[^\n]+") do
         if line:find("^api%-contract: purity: [^%d]") then n = n + 1 end
      end
      if n ~= opts.purity_lines then problems[#problems + 1] = ("%d purity lines, expected %d"):format(n, opts.purity_lines) end
   end
   if #problems > 0 then
      failed = failed + 1
      io.write("FAIL ", name, ": ", table.concat(problems, "; "), "\n", out, "\n")
   else
      io.write("ok   ", name, "\n")
   end
end

local function put(rel, text)
   return function(dir) write(dir .. "/" .. rel, text) end
end

-- a long comment is a separator, never glue: each of these is the forbidden construct to the parser
case("comment between `local` and `foreign`", 3, { "kanban.titan:8: contains a foreign function" },
   put("src/cui/kanban/kanban.titan", CLEAN:format("kanban") .. "local--[[x]]foreign function g() end\n"),
   { purity_lines = 2 })
case("comment between `import` and a source path", 3, { "forms.titan:8: imports the source x.titan" },
   put("src/cui/forms/forms.titan", CLEAN:format("forms") .. "local x = import--[[x]]\"x.titan\"\n"),
   { purity_lines = 1 })
case("comment between `ffi` and the member", 3, { "commands.titan:8: uses `ffi`" },
   put("src/cui/commands/commands.titan", CLEAN:format("commands") .. "local v = ffi--[[x]].x\n"),
   { purity_lines = 1 })
case("a foreign import", 3, { "views.titan:8: contains a foreign import" },
   put("src/cui/views/views.titan", CLEAN:format("views") .. "foreign--[[x]]import \"stdio.h\"\n"),
   { purity_lines = 1 })
case("a path import and a sibling import in a contributor", 3,
   { "deep/part.titan:1: imports the path cui/x", "deep/part.titan:2: imports cui.kanban" },
   put("src/cui/views/deep/part.titan", "local x = import \"cui/x\"\nlocal k = import \"cui.kanban\"\n"),
   { purity_lines = 2 })
case("comments and strings that mention forbidden words", 3, { "kanban.titan: does not parse" },
   function(dir)
      write(dir .. "/src/cui/forms/forms.titan", CLEAN:format("forms") ..
         "-- foreign function, ffi.x and import \"x.titan\" in a comment\n" ..
         "--[[ foreign import \"y.h\" ]]\nlocal s = \"foreign ffi.x import 'z.titan'\"\n" ..
         "local t = [[ffi.y foreign]]\n")
      -- one real violation elsewhere, so the run reaches the purity verdict
      write(dir .. "/src/cui/kanban/kanban.titan", "local = \n")
   end, { purity_lines = 1 })
case("an empty fixture directory", 2, { "no fixture in" },
   function(dir) os.remove(dir .. "/tests/contract/ok/a_ok.titan") end)
case("a negative fixture without its expectation", 2, { "the first line must be `-- expect: TEXT`" },
   put("tests/contract/bad/b_bad.titan", "local cui = import \"cui\"\n"))
case("a missing native provider", 2, { "no built native provider in" },
   function(dir) os.remove(dir .. "/native/cui.so") end)
case("a missing browser provider", 2, { "no built browser provider in" },
   function(dir) os.remove(dir .. "/browser/cui.a") end)
case("a missing module directory", 2, { "cannot walk" },
   function(dir) os.execute("rm -rf " .. q(dir .. "/src/cui/commands")) end)
case("a module directory without sources", 2, { "holds no .titan file" },
   function(dir) os.remove(dir .. "/src/cui/forms/forms.titan") end)
case("an unknown option", 2, { "unknown argument --nope" }, nil, { extra = " --nope" })

io.write(("api_contract_selftest: %d checks, %d failed\n"):format(checks, failed))
os.exit(failed == 0 and 0 or 1)
