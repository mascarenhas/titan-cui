-- The Titan SDK a repository tool runs against, chosen once from the caller's
-- options: one `titanc` (the --titanc value; default `titanc` on PATH,
-- resolved to an absolute path), the SDK root it reports, and the Lua
-- interpreter beside it, the only one that can load the compiler's parser and
-- its C modules. Used by tools/api_surface.lua and scripts/doc_snippets.lua,
-- which re-run themselves under that interpreter and pass the same titanc to
-- every subprocess, so parsing, the standard library paths, the browser
-- profile and linting all come from one SDK. Plain Lua 5.4/5.5; POSIX shell.

local sdk = {}

-- set to the SDK's Lua in a process already running under it
local ENV = "TITAN_CUI_SDK_LUA"

local function q(s) return "'" .. tostring(s):gsub("'", "'\\''") .. "'" end

local function sh(cmd)
   local p = assert(io.popen(cmd .. " 2>/dev/null", "r"))
   local out = p:read("a")
   local ok = p:close()
   return out, ok == true
end

-- `path` made absolute against the current directory
function sdk.absolute(path)
   if path:sub(1, 1) == "/" then return path end
   return (sh("pwd"):gsub("%s+$", "")) .. "/" .. path
end

-- { titanc = absolute path, root = SDK root, lua = its interpreter }; fail(message) on any error
function sdk.select(titanc, fail)
   local path, ok = sh("p=" .. q(titanc) .. "; case $p in */*) ;; *) p=$(command -v \"$p\") || exit 1 ;; esac; " ..
      "case $p in /*) ;; *) p=$(pwd)/$p ;; esac; test -f \"$p\" && test -x \"$p\" && printf '%s' \"$p\"")
   if not ok or path == "" then return fail("cannot find the Titan compiler " .. titanc) end
   local root
   root, ok = sh(q(path) .. " --print-root")
   root = root:gsub("%s+$", "")
   if not ok or root == "" then return fail(path .. " --print-root failed") end
   for _, name in ipairs({ "lua", "lua.exe" }) do
      local lua = root .. "/bin/" .. name
      if select(2, sh("test -f " .. q(lua) .. " && test -x " .. q(lua))) then
         return { titanc = path, root = root, lua = lua }
      end
   end
   return fail("the SDK " .. root .. " (from " .. path .. ") has no bin/lua")
end

-- Runs `script` again under the SDK's Lua with `argv` plus `--titanc <titanc>`,
-- and exits with its status; returns when this process already runs under it.
function sdk.reexec(s, script, argv)
   if os.getenv(ENV) == s.lua then return end
   local words = { "env", q(ENV .. "=" .. s.lua), q(s.lua), q(sdk.absolute(script)) }
   for _, a in ipairs(argv) do words[#words + 1] = q(a) end
   words[#words + 1] = "--titanc"
   words[#words + 1] = q(s.titanc)
   local _, how, code = os.execute(table.concat(words, " "))
   os.exit(how == "exit" and code or 128 + (code or 0))
end

-- the compiler's parser module, from the SDK
function sdk.parser(s)
   package.path = s.root .. "/share/lua/5.5/?.lua;" .. s.root .. "/share/lua/5.5/?/init.lua;" .. package.path
   package.cpath = s.root .. "/lib/lua/5.5/?.so;" .. s.root .. "/lib/lua/5.5/?.dll;" .. package.cpath
   return require("titan-compiler.parser")
end

return sdk
