-- Self-test for scripts/doc_snippets.lua (`make doc-check`) and tools/api_surface.lua:
-- the scratch tree belongs to the run alone, and every tool comes from the
-- SDK of the selected titanc. It runs the tools in a sandbox copy of the
-- repository (src/ and gen/ linked, a few Markdown files of its own) on
-- signature blocks only, so it needs no provider and no build.
--
--   lua scripts/doc_snippets_selftest.lua [--titanc TITANC] [--script FILE] [--api-surface FILE]
--
-- --script and --api-surface put another copy of a tool in the sandbox, to
-- show a check failing on an older version.

local ROOT = (arg[0]:match("^(.*)[/\\]scripts[/\\][^/\\]*$") or ".")
package.path = ROOT .. "/tools/?.lua;" .. package.path
local titan_sdk = require("titan_sdk")

local function q(s) return "'" .. tostring(s):gsub("'", "'\\''") .. "'" end

-- output (stdout+stderr) and exit status of a shell command
local function sh(cmd)
   local p = assert(io.popen("(" .. cmd .. ") 2>&1; printf '\\n%d' $?", "r"))
   local out = p:read("a")
   p:close()
   local text, code = out:match("^(.*)\n(%d+)$")
   return text, tonumber(code)
end

local function must(cmd)
   local out, code = sh(cmd)
   if code ~= 0 then error("selftest setup failed: " .. cmd .. "\n" .. out, 0) end
   return out
end

local function write_file(path, text)
   local f = assert(io.open(path, "wb"))
   f:write(text)
   f:close()
end

local function read_file(path)
   local f = io.open(path, "rb")
   if not f then return nil end
   local s = f:read("a")
   f:close()
   return s
end

local opts = { titanc = "titanc", script = ROOT .. "/scripts/doc_snippets.lua", api_surface = ROOT .. "/tools/api_surface.lua" }
do
   local i = 1
   while i <= #arg do
      local key = ({ ["--titanc"] = "titanc", ["--script"] = "script", ["--api-surface"] = "api_surface" })[arg[i]]
      if not key or not arg[i + 1] then
         io.stderr:write("usage: lua scripts/doc_snippets_selftest.lua [--titanc TITANC] [--script FILE] [--api-surface FILE]\n")
         os.exit(2)
      end
      opts[key] = arg[i + 1]
      i = i + 2
   end
end
local sdk = titan_sdk.select(opts.titanc, function(msg) io.stderr:write("doc_snippets_selftest: ", msg, "\n"); os.exit(2) end)

----------------------------------------------------------------------------- the sandbox

local tmp = must("mktemp -d \"${TMPDIR:-/tmp}/doc-snippets-selftest.XXXXXX\""):gsub("%s+$", "")
local repo, native, parent, decoys = tmp .. "/repo", tmp .. "/native", tmp .. "/parent", tmp .. "/bin"
must(("mkdir -p %s/scripts %s/tools %s/doc %s %s %s"):format(q(repo), q(repo), q(repo), q(native), q(parent), q(decoys)))
must(("cp %s %s/scripts/doc_snippets.lua"):format(q(opts.script), q(repo)))
must(("cp %s %s/tools/api_surface.lua"):format(q(opts.api_surface), q(repo)))
must(("cp %s %s %s %s/tools/"):format(q(ROOT .. "/tools/json.lua"), q(ROOT .. "/tools/titan_sdk.lua"), q(ROOT .. "/tools/parse_ast.titan"), q(repo)))
local root_abs = titan_sdk.absolute(ROOT)
must(("ln -s %s %s/src && ln -s %s %s/gen"):format(q(root_abs .. "/src"), q(repo), q(root_abs .. "/gen"), q(repo)))

write_file(repo .. "/doc/ok.md", [[
# A page that checks

```titan signature module=cui.app
function App:close()
function App:is_closed(): boolean
```
]])
write_file(repo .. "/doc/bad.md", [[
# A page with a wrong signature

```titan signature module=cui.app
function App:close(force: boolean)
```
]])
-- the four-backtick fence is never closed, so the wrong signature below would be swallowed by it
write_file(repo .. "/doc/open.md", [[
# A page with a fence left open

````titan nocheck reason="an example"
x
```

```titan signature module=cui.app
function App:close(force: boolean)
```
]])

-- another run's scratch directory and the caller's own file, which every run must leave alone
write_file(parent .. "/sentinel.txt", "the caller's file\n")
must(("mkdir %s"):format(q(parent .. "/doc-check.000000000000")))
write_file(parent .. "/doc-check.000000000000/.doc-check-owner", "another run\n")
write_file(parent .. "/doc-check.000000000000/busy.txt", "in use\n")
local PARENT_LISTING = "doc-check.000000000000\nsentinel.txt"

-- a titanc and a lua on PATH that must never run
for _, name in ipairs({ "titanc", "lua" }) do
   write_file(decoys .. "/" .. name, "#!/bin/sh\necho \"decoy " .. name .. " ran\" >&2\nexit 97\n")
end
must("chmod +x " .. q(decoys .. "/titanc") .. " " .. q(decoys .. "/lua"))

local function listing(dir)
   local out, code = sh("cd " .. q(dir) .. " && ls -A | LC_ALL=C sort")
   return code == 0 and (out:gsub("%s+$", "")) or ("<" .. dir .. " is gone>")
end

local function parent_intact()
   return listing(parent) == PARENT_LISTING and read_file(parent .. "/sentinel.txt") == "the caller's file\n"
      and read_file(parent .. "/doc-check.000000000000/busy.txt") == "in use\n"
      and read_file(parent .. "/doc-check.000000000000/.doc-check-owner") == "another run\n"
end

-- a doc_snippets command line in the sandbox
local function doc_check(args)
   return ("cd %s && %s scripts/doc_snippets.lua --titanc %s --native %s %s"):format(q(repo), q(sdk.lua), q(sdk.titanc), q(native), args)
end

----------------------------------------------------------------------------- checks

local checks, failed = 0, 0
local function check(name, ok, detail)
   checks = checks + 1
   if ok then
      io.write("ok - ", name, "\n")
   else
      failed = failed + 1
      io.write("FAIL - ", name, "\n", detail and ("   " .. tostring(detail):gsub("\n", "\n   ") .. "\n") or "")
   end
end

do -- a clean run removes only its own directory
   local out, code = sh(doc_check("--work " .. q(parent) .. " doc/ok.md"))
   check("clean run passes", code == 0 and out:find("doc-check: clean", 1, true), out)
   check("clean run leaves the parent, its file and another run's directory alone", parent_intact(), listing(parent))
end

do -- so does a failing one
   local out, code = sh(doc_check("--work " .. q(parent) .. " doc/bad.md"))
   check("wrong signature fails", code == 1 and out:find("App:close", 1, true), out)
   check("failing run leaves the parent alone", parent_intact(), listing(parent))
end

do -- concurrent runs in one parent
   local runs = {}
   for k = 1, 3 do
      runs[k] = ("( %s > %s 2>&1; echo $? > %s ) &"):format(doc_check("--work " .. q(parent) .. " doc/ok.md"),
         q(tmp .. "/run" .. k .. ".out"), q(tmp .. "/run" .. k .. ".rc"))
   end
   must(table.concat(runs, " ") .. " wait")
   local all = true
   local detail = {}
   for k = 1, 3 do
      local rc = (read_file(tmp .. "/run" .. k .. ".rc") or ""):gsub("%s+$", "")
      all = all and rc == "0"
      detail[#detail + 1] = ("run %d: rc %s\n%s"):format(k, rc, read_file(tmp .. "/run" .. k .. ".out") or "")
   end
   check("three concurrent runs in one parent all pass", all, table.concat(detail, "\n"))
   check("concurrent runs leave the parent alone", parent_intact(), listing(parent))
end

do -- the default parent is the provider directory, which keeps its contents
   write_file(native .. "/cui.a", "provider\n")
   local out, code = sh(doc_check("doc/ok.md"))
   check("run with the default parent passes", code == 0, out)
   check("the provider directory is left as it was", listing(native) == "cui.a" and read_file(native .. "/cui.a") == "provider\n",
      listing(native))
end

do -- --keep leaves the run's directory, marked; two runs at once get two directories (even under a spaced path)
   -- Use dedicated child parents under `tmp` so cleanup deletes only `tmp` at the end, never paths parsed from stdout.
   local keep_parent = tmp .. "/keep parent"
   local spaced_tmp = tmp .. "/spaced tmp"
   must(("mkdir -p %s %s %s"):format(q(keep_parent), q(keep_parent .. "/doc-check.000000000000"), q(spaced_tmp)))
   write_file(keep_parent .. "/sentinel.txt", "keep sentinel\n")
   write_file(keep_parent .. "/doc-check.000000000000/.doc-check-owner", "another run\n")
   write_file(spaced_tmp .. "/sentinel.txt", "tmpdir sentinel\n")
   local runs = {}
   for k = 1, 2 do
      runs[k] = ("( TMPDIR=%s %s > %s 2>&1 ) &"):format(
         q(spaced_tmp), doc_check("--work " .. q(keep_parent) .. " --keep doc/ok.md"), q(tmp .. "/keep" .. k .. ".out"))
   end
   must(table.concat(runs, " ") .. " wait")
   local kept = {}
   for k = 1, 2 do
      local out = read_file(tmp .. "/keep" .. k .. ".out") or ""
      kept[k] = out:match("kept the scratch tree ([^\r\n]+)")
      check("--keep names the full directory path it kept (run " .. k .. ")", kept[k] ~= nil, out)
   end
   if kept[1] and kept[2] then
      local fresh = true
      for k = 1, 2 do
         fresh = fresh and kept[k]:match("^(.*)/doc%-check%.%x+$") == keep_parent
            and kept[k] ~= keep_parent .. "/doc-check.000000000000"
            and read_file(kept[k] .. "/.doc-check-owner") ~= nil
      end
      check("each kept directory is a fresh child of the spaced parent with its run's marker", fresh, kept[1] .. "\n" .. kept[2])
      check("concurrent runs never share a directory", kept[1] ~= kept[2], kept[1])
   end
   check("spaced parent and TMPDIR sentinels stay intact after --keep",
      read_file(keep_parent .. "/sentinel.txt") == "keep sentinel\n"
         and read_file(keep_parent .. "/doc-check.000000000000/.doc-check-owner") == "another run\n"
         and read_file(spaced_tmp .. "/sentinel.txt") == "tmpdir sentinel\n",
      listing(keep_parent))
   check("default test parent stays untouched after --keep in separate parent", parent_intact(), listing(parent))
end

do -- a missing provider directory is an error, and is not created
   local out, code = sh(("cd %s && %s scripts/doc_snippets.lua --titanc %s --native %s doc/ok.md"):format(
      q(repo), q(sdk.lua), q(sdk.titanc), q(tmp .. "/no-such-build")))
   check("a missing --native directory is refused", code == 2 and select(2, sh("test -e " .. q(tmp .. "/no-such-build"))) ~= 0, out)
end

do -- the selected titanc, its SDK and its Lua; never titanc or lua from PATH
   -- a shell whose PATH starts with the decoys runs each command
   local function with_decoys(cmd) return "PATH=" .. q(decoys .. ":/usr/bin:/bin") .. " /bin/sh -c " .. q(cmd) end
   local out, code = sh(with_decoys(doc_check("--work " .. q(parent) .. " doc/ok.md")))
   check("doc-check with titanc and lua decoys on PATH uses the selected SDK",
      code == 0 and out:find("(SDK " .. sdk.root .. ")", 1, true) and not out:find("decoy", 1, true), out)
   out, code = sh(with_decoys(("cd %s && %s tools/api_surface.lua --titanc %s dump -o %s"):format(
      q(repo), q(sdk.lua), q(sdk.titanc), q(tmp .. "/surface.json"))))
   check("api_surface with titanc and lua decoys on PATH uses the selected SDK",
      code == 0 and (read_file(tmp .. "/surface.json") or ""):find('"surface"', 1, true) ~= nil, out)
   check("runs with decoys leave the parent alone", parent_intact(), listing(parent))
end

do -- a fence left open is an error, in a check and in --suggest
   local out, code = sh(doc_check("--work " .. q(parent) .. " doc/open.md"))
   check("an unclosed fence fails the check", code == 1 and out:find("doc/open.md:3: unclosed ```` fence", 1, true), out)
   out, code = sh(doc_check("--suggest doc/open.md"))
   check("an unclosed fence fails --suggest", code == 1 and out:find("unclosed", 1, true), out)
end

must("rm -rf " .. q(tmp))
io.write(("doc_snippets_selftest: %d checks, %d failed\n"):format(checks, failed))
os.exit(failed == 0 and 0 or 1)
