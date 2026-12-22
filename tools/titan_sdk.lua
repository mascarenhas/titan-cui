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

local function read_all(path)
   local f = io.open(path, "rb")
   if not f then return nil end
   local s = f:read("a")
   f:close()
   return s
end

local function file_exists(path)
   local f = io.open(path, "rb")
   if not f then return false end
   f:close()
   return true
end

local function hash_hex(s)
   local h1, h2 = 0x811c9dc5, 0x01000193
   for i = 1, #s do
      local b = s:byte(i)
      h1 = ((h1 ~ b) * 0x01000193) & 0xffffffff
      h2 = ((h2 ~ (b + (i & 0xff))) * 0x85ebca6b) & 0xffffffff
   end
   return ("%08x%08x"):format(h1, h2)
end

-- the compiler's parser, via compiled parse_ast.titan against the selected SDK
function sdk.parser(s)
   local windows = package.config:sub(1, 1) == "\\"
   local ext = windows and ".dll" or ".so"
   local dir = (debug.getinfo(1, "S").source:match("^@?(.*)[/\\][^/\\]+$") or ".")
   local helper_src = dir .. "/parse_ast.titan"
   local src_bytes = read_all(helper_src) or error("missing parser helper: " .. helper_src, 0)
   local tpk_bytes = read_all(s.root .. "/lib/titan/0.7/target.tpk") or error("missing target pack in " .. s.root, 0)
   local cache_root = windows and (dir .. "\\..\\build\\.parse-ast-cache")
      or (sdk.absolute(dir) .. "/../build/.parse-ast-cache")
   local cache = cache_root .. (windows and "\\" or "/") .. hash_hex(s.root .. "\0" .. src_bytes .. "\0" .. tpk_bytes)
   local lib = cache .. (windows and "\\parse_ast" or "/parse_ast") .. ext
   if not file_exists(lib) then
      math.randomseed(os.time() + math.floor(os.clock() * 1000000))
      local stage = ("%s.%06x%06x"):format(cache, math.random(0, 0xffffff), math.random(0, 0xffffff))
      local cmd
      if windows then
         cmd = 'mkdir "' .. stage .. '" && "' .. s.titanc .. '" -o "' .. stage .. '" --tree "' .. dir .. '" parse_ast'
      else
         cmd = "mkdir -p " .. q(cache_root) .. " && mkdir -p " .. q(stage) .. " && env -u TITAN_PATH -u TITAN_ROOT -u TITAN_TARGET " ..
            q("TITAN_PATH_0_7=" .. s.root .. "/lib/titan/0.7") .. " " ..
            q(s.titanc) .. " -o " .. q(stage) .. " --tree " .. q(dir) .. " parse_ast"
      end
      local p = assert(io.popen(cmd .. " 2>&1", "r"))
      local out = p:read("a") or ""
      local ok = p:close() == true
      if not ok then
         if not windows then os.execute("rm -rf " .. q(stage)) end
         error("failed to compile " .. helper_src .. " with " .. s.titanc .. ":\n" .. out, 0)
      end
      local rok = os.rename(stage, cache)
      if not rok then
         if not windows then os.execute("rm -rf " .. q(stage)) end
         if not file_exists(lib) then error("failed to publish parser helper at " .. cache, 0) end
      end
   end
   package.cpath = cache .. "/?" .. ext .. ";" .. s.root .. "/lib/lua/5.5/?" .. ext .. ";" .. package.cpath
   require("titan")
   require("titan-compiler.parser")
   local mod = require("parse_ast")
   local json = dofile(dir .. "/json.lua")
   return {
      parse = function(name, text)
         local res = json.decode(mod.parse_json(name, text))
         if not res.ok then return nil, res.error end
         return res.nodes, nil
      end,
      error_to_string = function(err) return tostring(err) end,
   }
end

return sdk
