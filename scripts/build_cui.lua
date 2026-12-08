-- titan-cui's portable build: compiles the vendored CUI with Titan's own C
-- flags, archives it, and builds the `cui` provider with titanc. No CMake.
--
--   lua scripts/build_cui.lua <command> [options] [-- test-args...]
--
-- Commands:
--   libcui             compile vendor/cui into <out>/libcui-<platform>.a
--   build              libcui + the provider <out>/cui.so and <out>/cui.a (Windows: cui.dll)
--   lint               strict lint: provider modules, provider tests, examples as outside consumers
--   lint-browser       strict lint of the shared modules for --target browser (needs the browser SDK)
--   tests              build <out>/cui-tests and each example's test executable
--   test               tests, then run them (arguments after -- go to every test executable)
--   examples           build each example as an outside consumer, dynamic and (Unix) --static
--   screenshot         run each example with CUI_SCREENSHOT into <out>/shots/<example>.png
--   check-sources      compare scripts/cui_sources.lua with vendor/cui/CMakeLists.txt
--   print-static-libs  the link flags a Unix --static consumer needs on Titan 0.6.4
--   print-out          the output directory these options select
--   self-test          check flag splitting and response-file quoting (and the archiver)
--
-- tests, test, examples, screenshot and lint first bring libcui and the
-- provider up to date with the current sources (titanc --incremental: a no-op
-- when nothing changed). Invocations sharing an output directory (`make -j`)
-- take turns through the lock <out>/.build_cui.lock.
--
-- Options:
--   --titanc PATH      compiler driver ($TITANC, else titanc)
--   --root DIR         output root (default build); output is <DIR>/<platform>-<profile>
--   --output DIR       exact output directory (overrides --root)
--   --roots a,b,...    only these provider modules (build, lint, tests)
--   --jobs N           parallel jobs ($TITAN_JOBS, else 4)
--   --platform P       x11 | wayland | headless | cocoa | win32 ($CUI_PLATFORM, else the host's)
--   --target browser   the Phase 2 WebAssembly build (C objects with Titan's Wasm EH/SJLJ flags)
--   -v                 echo every command
--
-- Environment: TITAN_BUILD_PROFILE (production|validation), CC, AR, RANLIB,
-- CUI_<P>_CFLAGS / CUI_<P>_LIBS (X11, WAYLAND) to bypass pkg-config,
-- PKG_CONFIG / PKG_CONFIG_PATH. Override and pkg-config flags are split into
-- words as a POSIX shell splits them (quotes, backslash escapes), and an
-- option keeps its operand whether joined or separate (-L/p or -L /p).

local function script_root()
   local dir = (arg and arg[0] or ""):match("^(.*)[/\\]scripts[/\\][^/\\]*$")
   return dir ~= nil and dir ~= "" and dir or "."
end

local ROOT = script_root()
local SOURCES = dofile(ROOT .. "/scripts/cui_sources.lua")
local WINDOWS = package.config:sub(1, 1) == "\\"
local VERBOSE = false

---------------------------------------------------------------------------
-- Process and file helpers
---------------------------------------------------------------------------

local release_lock   -- the output lock's release (below); fail() always releases it

local function fail(msg)
   io.stderr:write("build_cui: ", msg, "\n")
   if release_lock then release_lock() end
   os.exit(1)
end

-- One argument for cmd.exe / the Windows C runtime (CommandLineToArgvW rules).
local function quote_windows(s)
   s = tostring(s)
   if s:match('^[%w%-%._/\\:=,+@]+$') then return s end
   return '"' .. s:gsub('(\\*)"', '%1%1\\"'):gsub('(\\+)$', '%1%1') .. '"'
end

-- One argument for a POSIX shell.
local function quote_posix(s)
   s = tostring(s)
   if s:match("^[%w%-%._/:=,+@]+$") then return s end
   return "'" .. s:gsub("'", "'\\''") .. "'"
end

local quote = WINDOWS and quote_windows or quote_posix

-- One word of a GNU-style response file (GNU ar, llvm-ar outside Windows):
-- every character but a few safe ones backslash-escaped.
local function gnu_word(s)
   return (s:gsub("[^%w%-%._/:=,+]", "\\%0"))
end

-- One word of an archiver response file (@FILE) as the archiver on this host
-- reads it: Windows quoting for llvm-ar on Windows, GNU words elsewhere.
local function response_word(s)
   if WINDOWS then return quote_windows(s) end
   return gnu_word(s)
end

local function cmdline(argv)
   local parts = {}
   for i = 1, #argv do parts[i] = quote(argv[i]) end
   return table.concat(parts, " ")
end

-- env: list of "NAME=value" prefixes (`env` on POSIX, `set "NAME=value" &&`
-- chains under cmd.exe, whose unquoted form would keep the blank before &&)
local function with_env(env, line)
   if not env or #env == 0 then return line end
   local pre = {}
   for _, kv in ipairs(env) do
      if WINDOWS then
         pre[#pre + 1] = 'set "' .. kv .. '" &&'
      else
         pre[#pre + 1] = quote(kv)
      end
   end
   if WINDOWS then return table.concat(pre, " ") .. " " .. line end
   return "env " .. table.concat(pre, " ") .. " " .. line
end

local function run(argv, opts)
   opts = opts or {}
   local line = with_env(opts.env, cmdline(argv))
   if VERBOSE then io.stderr:write("+ ", line, "\n") end
   local ok, _, code = os.execute(line)
   if not ok and not opts.allow_fail then
      fail(("command failed (exit %s): %s"):format(tostring(code), line))
   end
   return ok, code
end

local function capture(argv, opts)
   opts = opts or {}
   local line = with_env(opts.env, cmdline(argv))
   if opts.quiet_stderr and not WINDOWS then line = line .. " 2>/dev/null" end
   if VERBOSE then io.stderr:write("+ ", line, "\n") end
   local p = io.popen(line, "r")
   if not p then
      if opts.allow_fail then return nil end
      fail("cannot run: " .. line)
   end
   local out = p:read("a")
   local ok, _, code = p:close()
   if not ok then
      if opts.allow_fail then return nil, code end
      fail(("command failed (exit %s): %s"):format(tostring(code), line))
   end
   return out
end

local function exists(path)
   local f = io.open(path, "rb")
   if f then f:close() return true end
   return false
end

local function is_dir(path)
   if WINDOWS then
      return os.execute('if exist "' .. path .. '\\*" (exit 0) else (exit 1)') == true
   end
   return os.execute("test -d " .. quote(path)) == true
end

local function mkdir_p(path)
   if WINDOWS then
      os.execute('if not exist "' .. path:gsub("/", "\\") .. '" mkdir "' .. path:gsub("/", "\\") .. '"')
   else
      run({ "mkdir", "-p", path })
   end
end

local function read_file(path)
   local f = io.open(path, "rb")
   if not f then return nil end
   local s = f:read("a")
   f:close()
   return s
end

local function write_file(path, s)
   local f = io.open(path, "wb") or fail("cannot write " .. path)
   f:write(s)
   f:close()
end

local function have(prog)
   if WINDOWS then
      return os.execute("where " .. quote(prog) .. " >NUL 2>NUL") == true
   end
   return os.execute("command -v " .. quote(prog) .. " >/dev/null 2>&1") == true
end

local function split_words(s)
   local t = {}
   for w in (s or ""):gmatch("%S+") do t[#t + 1] = w end
   return t
end

-- Splits a flag string into words the way a POSIX shell does, without
-- expansions: blanks separate words, '...' is literal, "..." keeps blanks and
-- unescapes only \" \\ \$ \`, and a backslash outside quotes escapes the next
-- character (pkg-config spells a blank in a path `\ `). nil, message for an
-- unterminated quote.
local function shell_words(s)
   local words, buf, open = {}, {}, false
   local i, n = 1, #s
   while i <= n do
      local c = s:sub(i, i)
      if c:match("%s") then
         if open then words[#words + 1] = table.concat(buf); buf = {}; open = false end
      elseif c == "'" then
         local j = s:find("'", i + 1, true)
         if not j then return nil, "unterminated ' in: " .. s end
         buf[#buf + 1] = s:sub(i + 1, j - 1)
         open = true
         i = j
      elseif c == '"' then
         i = i + 1
         while true do
            if i > n then return nil, 'unterminated " in: ' .. s end
            local d = s:sub(i, i)
            if d == '"' then break end
            if d == "\\" and s:sub(i + 1, i + 1):match('^["\\$`\n]$') then
               i = i + 1
               d = s:sub(i, i) == "\n" and "" or s:sub(i, i)
            end
            buf[#buf + 1] = d
            i = i + 1
         end
         open = true
      elseif c == "\\" and i < n then
         i = i + 1
         if s:sub(i, i) ~= "\n" then   -- backslash-newline joins lines
            buf[#buf + 1] = s:sub(i, i)
            open = true
         end
      else
         buf[#buf + 1] = c
         open = true
      end
      i = i + 1
   end
   if open then words[#words + 1] = table.concat(buf) end
   return words
end

local function append(dst, src)
   for i = 1, #src do dst[#dst + 1] = src[i] end
   return dst
end

local function list_dir(path, pattern)
   local out
   if WINDOWS then
      out = capture({ "cmd", "/c", "dir", "/b", path:gsub("/", "\\") }, { allow_fail = true, quiet_stderr = true })
   else
      out = capture({ "ls", "-1", path }, { allow_fail = true, quiet_stderr = true })
   end
   local t = {}
   for name in (out or ""):gmatch("[^\r\n]+") do
      if not pattern or name:match(pattern) then t[#t + 1] = name end
   end
   table.sort(t)
   return t
end

---------------------------------------------------------------------------
-- Host, platform, profile
---------------------------------------------------------------------------

-- The hosts titan-cui builds on, by `uname -s`; any other host is refused
-- rather than guessed.
local UNIX_HOSTS = {
   Linux = "linux", Darwin = "darwin",
   FreeBSD = "bsd", NetBSD = "bsd", OpenBSD = "bsd", DragonFly = "bsd",
}

local function host_os()
   if WINDOWS then return "windows" end
   local u = (capture({ "uname", "-s" }, { allow_fail = true }) or ""):gsub("%s+$", "")
   return UNIX_HOSTS[u] or fail(("unsupported host %q: titan-cui builds on Linux, FreeBSD, NetBSD, "
      .. "OpenBSD, DragonFly BSD, macOS and Windows (native Lua)"):format(u))
end

local function default_platform(os_name)
   if os_name == "windows" then return "win32" end
   if os_name == "darwin" then return "cocoa" end
   return "x11"
end

local function parse_args(argv)
   local o = {
      titanc = os.getenv("TITANC") or "titanc",
      root = "build",
      jobs = tonumber(os.getenv("TITAN_JOBS") or "") or 4,
      platform = os.getenv("CUI_PLATFORM"),
      passthrough = {},
   }
   if o.platform == "" then o.platform = nil end
   local i = 1
   while i <= #argv do
      local a = argv[i]
      local function value()
         i = i + 1
         if argv[i] == nil then fail("missing value for " .. a) end
         return argv[i]
      end
      if a == "--" then
         for k = i + 1, #argv do o.passthrough[#o.passthrough + 1] = argv[k] end
         break
      elseif a == "--titanc" then o.titanc = value()
      elseif a == "--root" then o.root = value()
      elseif a == "--output" then o.output = value()
      elseif a == "--roots" then
         o.roots = {}
         for r in value():gmatch("[^,%s]+") do o.roots[#o.roots + 1] = r end
      elseif a == "--jobs" or a == "-j" then o.jobs = tonumber(value()) or fail("bad --jobs")
      elseif a == "--platform" then o.platform = value()
      elseif a == "--target" then o.target = value()
      elseif a == "-v" then VERBOSE = true
      elseif a:sub(1, 1) == "-" then fail("unknown option " .. a)
      elseif not o.command then o.command = a
      else fail("unexpected argument " .. a)
      end
      i = i + 1
   end
   if not o.command then fail("usage: lua scripts/build_cui.lua <command> [options] (see the header of this file)") end
   o.os = host_os()
   o.profile = os.getenv("TITAN_BUILD_PROFILE")
   if not o.profile or o.profile == "" then o.profile = "production" end
   if o.profile ~= "production" and o.profile ~= "validation" then fail("TITAN_BUILD_PROFILE must be production or validation") end
   if o.target and o.target ~= "browser" then fail("--target only accepts browser") end
   if o.target == "browser" then
      o.platform = "browser"
   else
      o.platform = o.platform or default_platform(o.os)
      local p = SOURCES.platforms[o.platform]
      if not p then fail("unknown platform " .. o.platform .. " (x11, wayland, headless, cocoa, win32)") end
      if not p.os[o.os] then
         fail(("platform %s is not supported on %s"):format(o.platform, o.os)
            .. (o.platform == "headless" and " (the headless backend is for Linux and the BSDs)" or ""))
      end
   end
   o.out = o.output or (o.root .. "/" .. o.platform .. "-" .. o.profile)
   o.roots = o.roots or (o.target == "browser" and SOURCES.browser_roots or SOURCES.roots)
   return o
end

---------------------------------------------------------------------------
-- System flags (pkg-config or CUI_<P>_CFLAGS / CUI_<P>_LIBS)
---------------------------------------------------------------------------

-- Compiler options whose operand may be the next word; -I and -D become titanc's
-- own options, the rest stay together through --cflag.
local CFLAG_OPERAND = {
   ["-isystem"] = true, ["-idirafter"] = true, ["-iquote"] = true,
   ["-include"] = true, ["-imacros"] = true, ["-U"] = true,
}

-- Linker options whose operand is the next word (besides -L and -l).
local LDFLAG_OPERAND = { ["-framework"] = true, ["-weak_framework"] = true, ["-Xlinker"] = true }

local function operand(words, i, kind)
   return words[i + 1] or fail(kind .. " flag " .. words[i] .. " needs a value")
end

-- Compiler words (an argument sequence) -> titanc arguments. An option keeps
-- its operand, joined (-I/p, -DX) or separate (-I /p, -D X).
local function cflags_to_titanc(words)
   local t = {}
   local i = 1
   while i <= #words do
      local w = words[i]
      local flag, value = w:match("^(%-[ID])(.*)$")
      if flag then
         if value == "" then value = operand(words, i, "compiler"); i = i + 1 end
         append(t, { flag, value })
      elseif CFLAG_OPERAND[w] then
         append(t, { "--cflag=" .. w, "--cflag=" .. operand(words, i, "compiler") })
         i = i + 1
      else
         t[#t + 1] = "--cflag=" .. w
      end
      i = i + 1
   end
   return t
end

-- Linker words (an argument sequence) -> titanc arguments, and the set of
-- libraries they name with -l. An option keeps its operand, joined (-L/p,
-- -lX11) or separate (-L /p, -l X11, -framework Cocoa).
local function libs_to_titanc(words)
   local t, named = {}, {}
   local i = 1
   while i <= #words do
      local w = words[i]
      local flag, value = w:match("^(%-[Ll])(.*)$")
      if flag then
         if value == "" then value = operand(words, i, "linker"); i = i + 1 end
         append(t, { flag, value })
         if flag == "-l" then named[value] = true end
      elseif LDFLAG_OPERAND[w] then
         append(t, { "--ldflag=" .. w, "--ldflag=" .. operand(words, i, "linker") })
         i = i + 1
      else
         t[#t + 1] = "--ldflag=" .. w
      end
      i = i + 1
   end
   return t, named
end

-- A platform's flags from compiler and linker flag strings (pkg-config output
-- or the CUI_<P>_* overrides): { cflags = titanc args, raw_cflags = compiler
-- words, libs = titanc args }. The platform's own libraries follow, unless
-- already named; pkg-config's come first since they may carry -L.
local function platform_flags(p, cf, lf, origin)
   local cwords, cerr = shell_words(cf)
   local lwords, lerr = shell_words(lf)
   if not cwords or not lwords then fail("cannot split " .. origin .. ": " .. (cerr or lerr)) end
   local libs, named = libs_to_titanc(lwords)
   for _, lib in ipairs(p.libs or {}) do
      if not named[lib] then append(libs, { "-l", lib }) end
   end
   for _, fw in ipairs(p.frameworks or {}) do
      append(libs, { "--ldflag=-framework", "--ldflag=" .. fw })
   end
   return { cflags = cflags_to_titanc(cwords), raw_cflags = cwords, libs = libs }
end

local function pkg_config(args)
   local pc = os.getenv("PKG_CONFIG") or "pkg-config"
   if not have(pc) then return nil end
   local argv = { pc }
   append(argv, args)
   return capture(argv, { allow_fail = true, quiet_stderr = true })
end

local system_flags_cache
local function system_flags(o)
   if system_flags_cache then return system_flags_cache end
   local p = SOURCES.platforms[o.platform]
   if not p then
      system_flags_cache = { cflags = {}, raw_cflags = {}, libs = {} }
      return system_flags_cache
   end
   local cf, lf, origin = "", "", "the platform flags"
   if p.pkg_config then
      local envc = os.getenv("CUI_" .. p.env .. "_CFLAGS")
      local envl = os.getenv("CUI_" .. p.env .. "_LIBS")
      if envc or envl then
         cf, lf = envc or "", envl or ""
         origin = "CUI_" .. p.env .. "_CFLAGS / CUI_" .. p.env .. "_LIBS"
      else
         cf = pkg_config({ "--cflags", table.unpack(split_words(p.pkg_config)) })
         lf = pkg_config({ "--libs", table.unpack(split_words(p.pkg_config)) })
         origin = "the output of pkg-config " .. p.pkg_config
         if not cf or not lf then
            if o.platform == "wayland" then
               fail("Wayland windows need pkg-config with wayland-client, wayland-egl, wayland-cursor and xkbcommon "
                  .. "(Debian/Ubuntu: libwayland-dev libxkbcommon-dev wayland-protocols; Fedora: wayland-devel "
                  .. "libxkbcommon-devel wayland-protocols-devel), or set CUI_WAYLAND_CFLAGS and CUI_WAYLAND_LIBS")
            end
            io.stderr:write("build_cui: warning: `pkg-config ", p.pkg_config, "` failed; using the default include and library paths ",
               "(set PKG_CONFIG_PATH, or CUI_", p.env, "_CFLAGS and CUI_", p.env, "_LIBS)\n")
            cf, lf = "", ""   -- fall back to the bare library list (headers in the default paths)
         end
      end
   end
   system_flags_cache = platform_flags(p, cf, lf, origin)
   return system_flags_cache
end

---------------------------------------------------------------------------
-- Titan SDK
---------------------------------------------------------------------------

local sdk_root_cache
local function sdk_root(o)
   if not sdk_root_cache then
      sdk_root_cache = (capture({ o.titanc, "--print-root" }) or ""):gsub("%s+$", "")
   end
   return sdk_root_cache
end

local function provider_path(o)
   return o.out .. (WINDOWS and ";" or ";") .. sdk_root(o) .. "/lib/titan/0.6"
end

local function abspath(path)
   if WINDOWS then
      if path:match("^%a:[/\\]") then return path end
      return ((capture({ "cmd", "/c", "cd" }) or ""):gsub("%s+$", "") .. "\\" .. path)
   end
   if path:sub(1, 1) == "/" then return path end
   return (capture({ "pwd" }) or ""):gsub("%s+$", "") .. "/" .. path
end

---------------------------------------------------------------------------
-- One invocation at a time per output directory
---------------------------------------------------------------------------

-- This process's id (POSIX: the parent of the shell io.popen starts).
local function process_id()
   local p = io.popen("echo $PPID", "r")
   local pid = p and tonumber((p:read("a") or ""):match("%d+"))
   if p then p:close() end
   return pid or fail("cannot determine this process's id")
end

-- A name part no other invocation uses, for temporary files.
local token_cache
local function invocation_token()
   if not token_cache then
      local rand = ("%08x%08x"):format(math.random(0, 0x7fffffff), math.random(0, 0x7fffffff))
      token_cache = WINDOWS and rand or (process_id() .. "-" .. rand)
   end
   return token_cache
end

local function make_dir(path)   -- atomic; false when the directory already exists
   if WINDOWS then return os.execute('mkdir "' .. path:gsub("/", "\\") .. '" 2>NUL') == true end
   return os.execute("mkdir " .. quote(path) .. " 2>/dev/null") == true
end

local function remove_dir(path)   -- only when empty
   if WINDOWS then os.execute('rmdir "' .. path:gsub("/", "\\") .. '" 2>NUL')
   else os.execute("rmdir " .. quote(path) .. " 2>/dev/null") end
end

-- Invocations sharing an output directory (`make -j build test examples`)
-- update its archive and provider one at a time. The lock is the directory
-- <out>/.build_cui.lock, created atomically via mkdir; its `owner` file names
-- the holder for diagnostics. Waiters NEVER delete an existing lock (fail-closed:
-- avoids any reclamation/handoff race); if the timeout expires, we print the
-- recorded owner and ask the operator to verify no builder is running and remove
-- the lock directory manually.
local lock = { depth = 0 }

release_lock = function()
   if not lock.dir then return end
   local dir, tok = lock.dir, lock.token
   lock.dir, lock.token, lock.depth = nil, nil, 0
   if lock.file then lock.file:close(); lock.file = nil end
   local owner = read_file(dir .. "/owner")
   if owner == nil or (tok and owner:find(tok, 1, true)) then
      os.remove(dir .. "/owner")
      remove_dir(dir)
   end
end

local function lock_timeout_seconds()
   local raw = os.getenv("CUI_LOCK_TIMEOUT")
   if raw and raw ~= "" then
      local n = tonumber(raw)
      if n and n >= 0 then return n end
   end
   return 120
end

local function with_output_lock(o, fn)
   lock.depth = lock.depth + 1
   if lock.depth == 1 then
      mkdir_p(o.out)
      local dir = o.out .. "/.build_cui.lock"
      local timeout = lock_timeout_seconds()
      local waited, told = 0, false
      while not make_dir(dir) do
         if waited >= timeout then
            local owner = (read_file(dir .. "/owner") or "unknown"):gsub("%s+$", "")
            fail(("timed out after %.1fs waiting for output lock %s (owner: %s); "
               .. "verify no build_cui/titanc process is still running, then remove %s"):format(
               waited, dir, owner, dir))
         end
         if waited >= 2 and not told then
            io.stderr:write("build_cui: waiting for another build_cui using ", o.out,
               " (lock: ", dir, ")\n")
            told = true
         end
         if WINDOWS then os.execute("ping -n 2 127.0.0.1 >NUL") else os.execute("sleep 0.2") end
         waited = waited + (WINDOWS and 1 or 0.2)
      end
      lock.dir = dir
      lock.token = invocation_token()
      local stamp = ("pid=%s token=%s\n"):format(process_id(), lock.token)
      if WINDOWS then
         lock.file = io.open(dir .. "/owner", "w") or fail("cannot write " .. dir .. "/owner")
         lock.file:write(stamp)
         lock.file:flush()
      else
         write_file(dir .. "/owner", stamp)
      end
   end
   local result = fn()
   lock.depth = lock.depth - 1
   if lock.depth == 0 then release_lock() end
   return result
end

---------------------------------------------------------------------------
-- libcui: compile vendor/cui with titanc, archive atomically
---------------------------------------------------------------------------

local function c_sources(o)
   local list = {}
   append(list, SOURCES.core)
   append(list, SOURCES.fonts)
   if o.target ~= "browser" then
      append(list, SOURCES.app_common)
      append(list, SOURCES.platforms[o.platform].sources or {})
   end
   return list
end

local function wayland_protocols(o, p)
   local scanner = os.getenv("WAYLAND_SCANNER") or "wayland-scanner"
   if not have(scanner) then fail("Wayland windows need wayland-scanner (Debian/Ubuntu: libwayland-bin; Fedora: wayland-devel)") end
   local dir = (pkg_config({ "--variable=pkgdatadir", "wayland-protocols" }) or ""):gsub("%s+$", "")
   if dir == "" then fail("Wayland windows need wayland-protocols 1.31 or newer (pkg-config wayland-protocols)") end
   local gen = o.out .. "/wayland"
   mkdir_p(gen)
   local srcs = {}
   for _, proto in ipairs(p.wayland_protocols) do
      local name = proto:match("([^/]+)$")
      local xml = dir .. "/" .. proto .. ".xml"
      run({ scanner, "client-header", xml, gen .. "/" .. name .. "-client-protocol.h" })
      run({ scanner, "private-code", xml, gen .. "/" .. name .. "-protocol.c" })
      srcs[#srcs + 1] = gen .. "/" .. name .. "-protocol.c"
   end
   return gen, srcs
end

-- Titan's profile flags for the Objective-C file titanc cannot compile itself.
local function objc_profile_flags(o)
   if o.profile == "validation" then return { "-O0", "-gline-tables-only" } end
   return { "-O3", "-gline-tables-only" }
end

local function compile_cocoa(o, objdir, extra)
   local p = SOURCES.platforms.cocoa
   local objs = {}
   for _, src in ipairs(p.objc) do
      local obj = objdir .. "/" .. src:gsub("[/\\]", "_"):gsub("%.m$", ".o")
      local argv = { os.getenv("CC") or "cc", "-x", "objective-c", "-fobjc-arc", "-fPIC", "-fvisibility=hidden",
                     "-ffunction-sections", "-fdata-sections" }
      append(argv, objc_profile_flags(o))
      for _, d in ipairs(p.defines or {}) do argv[#argv + 1] = "-D" .. d end
      append(argv, { "-I", ROOT .. "/vendor/cui/include", "-I", ROOT .. "/vendor/cui/src" })
      append(argv, extra)
      append(argv, { "-c", ROOT .. "/vendor/cui/" .. src, "-o", obj })
      run(argv)   -- always rebuilt: one file, so header and flag changes can never leave it stale
      objs[#objs + 1] = obj
   end
   return objs
end

local function archive_tools(o)
   if o.target == "browser" then
      local wasi = os.getenv("WASI_SDK_PATH")
      local ar = os.getenv("AR") or (wasi and (wasi .. "/bin/llvm-ar")) or "llvm-ar"
      return ar, nil
   end
   if o.os == "windows" then return os.getenv("AR") or "llvm-ar", nil end
   return os.getenv("AR") or "ar", os.getenv("RANLIB") or "ranlib"
end

-- Whether the archiver reads @FILE response files: GNU ar and llvm-ar do.
-- Apple's and the BSDs' ar do not; they get the objects as arguments, which
-- only cmd.exe would limit (8191 characters).
local response_files = {}
local function reads_response_files(ar)
   if response_files[ar] == nil then
      local v = capture({ ar, "--version" }, { allow_fail = true, quiet_stderr = true }) or ""
      response_files[ar] = v:match("GNU ar") ~= nil or v:match("LLVM") ~= nil
   end
   return response_files[ar]
end

-- `ar <flags> <archive> <members...>`, the members through a response file
-- next to the archive when the archiver reads them (each path quoted for it).
local function run_archiver(ar, flags, archive, members, env)
   local argv = { ar, flags, archive }
   if not reads_response_files(ar) then
      append(argv, members)
      run(argv, { env = env })
      return
   end
   local rsp = archive .. ".rsp"
   local words = {}
   for i, m in ipairs(members) do words[i] = response_word(m) end
   write_file(rsp, table.concat(words, "\n") .. "\n")
   argv[#argv + 1] = "@" .. rsp
   local ok, code = run(argv, { env = env, allow_fail = true })
   os.remove(rsp)
   if not ok then fail(("%s failed (exit %s) archiving %d members into %s"):format(ar, tostring(code), #members, archive)) end
end

-- Builds a fresh archive next to `final` from exactly `objs` (in order) and
-- replaces `final` only when the bytes differ, so an unchanged rebuild keeps
-- the archive (and its timestamp) and any changed object, source or header
-- (titanc recompiles it) changes the bytes. ar's D mode (ZERO_AR_DATE on
-- macOS) makes identical inputs produce identical archives. Runs under the
-- output lock, with a temporary name of its own.
local function publish_archive(o, objs, final)
   local dir, base = final:match("^(.*)/([^/]+)$")
   -- leftovers of an interrupted invocation (none is running: the lock is held)
   for _, name in ipairs(list_dir(dir, "^" .. base:gsub("%p", "%%%0") .. "%..+%.tmp")) do
      os.remove(dir .. "/" .. name)
   end
   local tmp = final .. "." .. invocation_token() .. ".tmp"
   local ar, ranlib = archive_tools(o)
   local env = o.os == "darwin" and { "ZERO_AR_DATE=1" } or nil
   run_archiver(ar, o.os == "darwin" and "qc" or "qDc", tmp, objs, env)
   if ranlib then
      run(o.os == "darwin" and { ranlib, tmp } or { ranlib, "-D", tmp }, { env = env })
   end
   local new = read_file(tmp)
   local old = read_file(final)
   if old ~= nil and old == new then
      os.remove(tmp)
      return false
   end
   if WINDOWS then
      -- Windows: os.rename cannot replace an existing file, so this is a remove
      -- followed by a rename (not atomic; a concurrent reader may see no archive).
      os.remove(final)
   end
   local ok, err = os.rename(tmp, final)
   if not ok then fail("cannot publish " .. final .. ": " .. tostring(err)) end
   return true
end

-- Compiles vendor/cui (titanc --incremental recompiles only what changed) and
-- publishes <out>/libcui-<platform>.a; at most once per invocation.
local function cmd_libcui(o)
   if o.archive then return o.archive end
   local vend = ROOT .. "/vendor/cui"
   if not exists(vend .. "/include/cui/cui.h") then fail("vendor/cui is missing; run scripts/vendor_cui.lua") end
   return with_output_lock(o, function()
      local objdir = o.out .. "/cui-c"
      mkdir_p(objdir)
      local sys = system_flags(o)
      local p = SOURCES.platforms[o.platform]
      local argv = { o.titanc, "-q", "-c", "--incremental", "-j", tostring(o.jobs), "-o", objdir }
      if o.target == "browser" then append(argv, { "-T", "browser" }) end
      append(argv, { "-I", vend .. "/include", "-I", vend .. "/src", "-I", ROOT .. "/src" })
      local extra_c = {}
      if p and p.wayland_protocols then
         local gen, srcs = wayland_protocols(o, p)
         append(argv, { "-I", gen })
         extra_c = srcs
      end
      append(argv, sys.cflags)
      for _, d in ipairs(p and p.defines or {}) do append(argv, { "-D", d }) end
      append(argv, { "--cflag=-std=gnu99", "--cflag=-ffunction-sections", "--cflag=-fdata-sections" })
      if o.target ~= "browser" and o.os ~= "windows" then argv[#argv + 1] = "--cflag=-fvisibility=hidden" end
      append(argv, { "--cflag=-Wno-unused-parameter", "--cflag=-Wno-missing-field-initializers" })
      local srcs = {}
      for _, rel in ipairs(c_sources(o)) do srcs[#srcs + 1] = vend .. "/" .. rel end
      if o.target ~= "browser" then srcs[#srcs + 1] = ROOT .. "/src/cui/app/app_gate.c" end
      append(srcs, extra_c)
      for _, s in ipairs(srcs) do append(argv, { "--c-source", s }) end
      argv[#argv + 1] = "--print-c-objects"
      local out = capture(argv)
      local objs = {}
      for line in out:gmatch("[^\r\n]+") do
         local path = line:match("^%s*(.-)%s*$")
         if path ~= "" then objs[#objs + 1] = path end
      end
      if #objs ~= #srcs then
         fail(("titanc printed %d objects for %d C sources"):format(#objs, #srcs))
      end
      if p and p.objc then append(objs, compile_cocoa(o, objdir, sys.raw_cflags)) end
      local final = o.out .. "/libcui-" .. o.platform .. ".a"
      local changed = publish_archive(o, objs, final)
      io.write(("libcui: %s (%d objects, %s)\n"):format(final, #objs, changed and "updated" or "unchanged"))
      o.archive = final
      return final
   end)
end

---------------------------------------------------------------------------
-- The provider
---------------------------------------------------------------------------

local function provider_flags()
   return { "-I", ROOT .. "/vendor/cui/include", "-I", ROOT .. "/src" }
end

-- libcui, then the provider (titanc --incremental), brought up to date with
-- the current sources at most once per invocation. Every command that uses
-- the archive or the provider calls this first.
local function cmd_build(o)
   if o.provider_fresh then return end
   with_output_lock(o, function()
      local archive = cmd_libcui(o)
      local argv = { o.titanc, "--incremental", "-j", tostring(o.jobs), "--tree", ROOT .. "/src", "-o", o.out }
      if o.target == "browser" then append(argv, { "-T", "browser" }) end
      append(argv, provider_flags(o))
      append(argv, { "-X", archive })
      if o.target ~= "browser" then append(argv, system_flags(o).libs) end
      append(argv, o.roots)
      run(argv)
      io.write("provider: ", o.out, WINDOWS and "/cui.dll\n" or "/cui.so, cui.a\n")
      o.provider_fresh = true
   end)
end

---------------------------------------------------------------------------
-- Lint, tests, examples, screenshots
---------------------------------------------------------------------------

local LINT = { "--lint", "--lint-enable=all", "--lint-deny=warnings", "--lint-deny=hints" }

local function examples()
   local list = {}
   for _, name in ipairs(list_dir(ROOT .. "/examples")) do
      if exists(ROOT .. "/examples/" .. name .. "/main.titan") then list[#list + 1] = name end
   end
   return list
end

local function example_modules(name)
   local mods = {}
   for _, f in ipairs(list_dir(ROOT .. "/examples/" .. name, "%.titan$")) do
      mods[#mods + 1] = f:gsub("%.titan$", "")
   end
   return mods
end

local function consumer_env(o)
   return { "TITAN_PATH_0_6=" .. provider_path(o) }
end

local function cmd_lint(o)
   local argv = { o.titanc }
   append(argv, LINT)
   append(argv, { "--tree", ROOT .. "/src" })
   append(argv, provider_flags(o))
   append(argv, o.roots)
   run(argv)
   if is_dir(ROOT .. "/tests") then
      argv = { o.titanc }
      append(argv, LINT)
      append(argv, { "--tree", ROOT .. "/src;" .. ROOT .. "/tests" })
      append(argv, provider_flags(o))
      append(argv, { "--test", "--test-dir", ROOT .. "/tests" })
      run(argv)
   end
   local exs = examples()
   if #exs > 0 then cmd_build(o) end   -- examples are linted against the current provider
   for _, ex in ipairs(exs) do
      local dir = ROOT .. "/examples/" .. ex
      argv = { o.titanc }
      append(argv, LINT)
      append(argv, { "--tree", dir })
      append(argv, example_modules(ex))
      if is_dir(dir .. "/tests") then append(argv, { "--test", "--test-dir", dir .. "/tests" }) end
      run(argv, { env = consumer_env(o) })   -- outside consumer: no -I, provider from <out>
   end
   io.write("lint: clean\n")
end

-- Semantic check only: proves the shared modules compile for --target browser,
-- not that browser rendering or file IO work. Parsing the C headers for the
-- browser target needs wasi-sdk 34 (WASI_SDK_PATH) and the browser SDK.
local function cmd_lint_browser(o)
   if not is_dir(sdk_root(o) .. "/lib/titan-browser/0.6") then
      io.write("lint-browser: skipped (no browser SDK under ", sdk_root(o), "/lib/titan-browser/0.6)\n")
      return
   end
   local wasi = os.getenv("WASI_SDK_PATH")
   if not wasi or wasi == "" or not exists(wasi .. "/VERSION") then
      io.write("lint-browser: skipped (set WASI_SDK_PATH to a wasi-sdk 34 root)\n")
      return
   end
   local argv = { o.titanc }
   append(argv, LINT)
   append(argv, { "-T", "browser", "--tree", ROOT .. "/src" })
   append(argv, provider_flags(o))
   append(argv, SOURCES.browser_roots)
   run(argv)
   io.write("lint-browser: clean\n")
end

local function test_executables(o)
   local list = {}
   if is_dir(ROOT .. "/tests") then
      list[#list + 1] = { exe = o.out .. "/cui-tests", env = nil, window = true }
   end
   for _, ex in ipairs(examples()) do
      if is_dir(ROOT .. "/examples/" .. ex .. "/tests") then
         list[#list + 1] = { exe = o.out .. "/examples/" .. ex .. "-tests/run", env = consumer_env(o), window = true }
      end
   end
   return list
end

local function cmd_tests(o)
   cmd_build(o)   -- the archive for the provider tests, the provider for the examples'
   if is_dir(ROOT .. "/tests") then
      local argv = { o.titanc, "--incremental", "-j", tostring(o.jobs), "--test",
                     "--tree", ROOT .. "/src;" .. ROOT .. "/tests", "--test-dir", ROOT .. "/tests" }
      append(argv, provider_flags(o))
      append(argv, { "-X", o.archive })
      append(argv, system_flags(o).libs)
      append(argv, { "-o", o.out .. "/tests", "--exe", o.out .. "/cui-tests" })
      run(argv)
   end
   local exs = examples()
   for _, ex in ipairs(exs) do
      local dir = ROOT .. "/examples/" .. ex
      if is_dir(dir .. "/tests") then
         local out = o.out .. "/examples/" .. ex .. "-tests"
         run({ o.titanc, "--incremental", "-j", tostring(o.jobs), "--test", "--tree", dir, "--test-dir", dir .. "/tests",
               "-o", out, "--exe", out .. "/run" }, { env = consumer_env(o) })
      end
   end
end

-- Wraps a command that opens windows. On X11 it runs under its own Xvfb
-- server whenever xvfb-run exists, so tests and screenshots are reproducible
-- and never depend on (or pop up on) the developer's desktop; set
-- CUI_USE_DISPLAY=1 to use $DISPLAY instead. Without xvfb-run, $DISPLAY is used.
local function window_wrap(o, argv)
   if o.platform == "x11" and os.getenv("CUI_USE_DISPLAY") ~= "1" and have("xvfb-run") then
      -- -noreset: one test process opens and closes several X connections; without it
      -- the server resets when its last client leaves and the next XOpenDisplay fails
      local w = { "xvfb-run", "-a", "-s", "-screen 0 1280x800x24 -noreset" }
      return append(w, argv)
   end
   return argv
end

local function with_timeout(seconds, argv)
   if not WINDOWS and have("timeout") then
      local t = { "timeout", tostring(seconds) }
      return append(t, argv)
   end
   return argv
end

local function cmd_test(o)
   cmd_tests(o)
   local failed = 0
   for _, t in ipairs(test_executables(o)) do
      local argv = { t.exe }
      append(argv, o.passthrough)
      argv = with_timeout(300, argv)   -- external watchdog: a stalled window wait fails instead of hanging
      if t.window then argv = window_wrap(o, argv) end
      local ok = run(argv, { env = t.env, allow_fail = true })
      if not ok then failed = failed + 1 end
   end
   if failed > 0 then fail(failed .. " test executable(s) failed") end
   io.write("test: passed\n")
end

local function cmd_examples(o)
   cmd_build(o)
   local sys = system_flags(o)
   for _, ex in ipairs(examples()) do
      local dir = ROOT .. "/examples/" .. ex
      local exe = WINDOWS and (ex .. ".exe") or ex
      run({ o.titanc, "--incremental", "-j", tostring(o.jobs), "--tree", dir,
            "-o", o.out .. "/examples/" .. ex, "--exe", o.out .. "/examples/" .. ex .. "/" .. exe, "main" },
          { env = consumer_env(o) })
      if not WINDOWS then
         local argv = { o.titanc, "--incremental", "-j", tostring(o.jobs), "--static" }
         append(argv, sys.libs)
         append(argv, { "--tree", dir, "-o", o.out .. "/examples/" .. ex .. "-static",
                        "--exe", o.out .. "/examples/" .. ex .. "-static/" .. ex, "main" })
         run(argv, { env = consumer_env(o) })
      end
   end
end

local function png_size(path)
   local s = read_file(path)
   if not s or #s < 24 or s:sub(1, 8) ~= "\137PNG\r\n\26\n" or s:sub(13, 16) ~= "IHDR" then return nil end
   local w = string.unpack(">I4", s, 17)
   local h = string.unpack(">I4", s, 21)
   return w, h
end

local function cmd_screenshot(o)
   cmd_examples(o)
   local shots = o.out .. "/shots"
   mkdir_p(shots)
   for _, ex in ipairs(examples()) do
      local exe = o.out .. "/examples/" .. ex .. "/" .. (WINDOWS and (ex .. ".exe") or ex)
      local png = abspath(shots .. "/" .. ex .. ".png")
      os.remove(png)
      local argv = { exe }
      if ex == "todo-cui" then
         local db = abspath(o.out .. "/shots/todo-cui.sqlite3")
         os.remove(db)
         append(argv, { "--db", db })
      end
      argv = window_wrap(o, with_timeout(60, argv))
      local env = consumer_env(o)
      append(env, { "CUI_SCREENSHOT=" .. png, "CUI_SCREENSHOT_FRAMES=20", "CUI_RENDERER=software" })
      run(argv, { env = env })
      local w, h = png_size(png)
      if not w or w == 0 or h == 0 then fail("no screenshot written for " .. ex .. " (" .. png .. ")") end
      io.write(("screenshot: %s (%dx%d)\n"):format(png, w, h))
   end
end

---------------------------------------------------------------------------
-- Source list drift
---------------------------------------------------------------------------

local function cmake_sources()
   local cm = read_file(ROOT .. "/vendor/cui/CMakeLists.txt") or fail("vendor/cui/CMakeLists.txt is missing")
   local core_block = cm:match("set%(CUI_CORE_SOURCES(.-)%)") or fail("CUI_CORE_SOURCES not found")
   local core = {}
   for s in core_block:gmatch("(src/[%w_/]+%.c)") do core[#core + 1] = s end
   local fonts = {}
   local fb = cm:match("if%(CUI_DEFAULT_FONTS%)%s*list%(APPEND CUI_CORE_SOURCES([^%)]*)%)") or ""
   for s in fb:gmatch("(src/[%w_/]+%.c)") do fonts[#fonts + 1] = s end
   local common = {}
   local cb = cm:match("list%(APPEND CUI_CORE_SOURCES (src/platform/cui_app%.c[^%)]*)%)") or ""
   for s in cb:gmatch("(src/[%w_/]+%.c)") do common[#common + 1] = s end
   local backends = {}
   for name, body in cm:gmatch('CUI_BACKEND STREQUAL "(%w+)"%)%s*\n(.-)\n%s*else') do
      for list in body:gmatch("list%(APPEND CUI_CORE_SOURCES ([^%)]*)%)") do
         for s in list:gmatch("(src/platform/[%w_]+%.[cm])") do
            backends[name] = backends[name] or {}
            backends[name][#backends[name] + 1] = s
         end
      end
   end
   return core, fonts, common, backends
end

local function same_list(a, b)
   if #a ~= #b then return false end
   for i = 1, #a do if a[i] ~= b[i] then return false end end
   return true
end

local function cmd_check_sources()
   local core, fonts, common, backends = cmake_sources()
   local problems = {}
   if not same_list(core, SOURCES.core) then problems[#problems + 1] = "core sources differ from CUI_CORE_SOURCES" end
   if not same_list(fonts, SOURCES.fonts) then problems[#problems + 1] = "font sources differ from the CUI_DEFAULT_FONTS block" end
   if not same_list(common, SOURCES.app_common) then problems[#problems + 1] = "app sources differ from cui_app.c/cui_dialogs.c" end
   for name, p in pairs(SOURCES.platforms) do
      local mine = {}
      append(mine, p.sources or {})
      append(mine, p.objc or {})
      local theirs = backends[name] or {}
      if not same_list(mine, theirs) then
         problems[#problems + 1] = ("platform %s: %s here, %s in CMakeLists.txt"):format(
            name, table.concat(mine, " "), table.concat(theirs, " "))
      end
   end
   for _, rel in ipairs(c_sources({ target = "browser" })) do
      if not exists(ROOT .. "/vendor/cui/" .. rel) then problems[#problems + 1] = "missing " .. rel end
   end
   if #problems > 0 then fail("check-sources:\n  " .. table.concat(problems, "\n  ")) end
   io.write(("check-sources: %d core + %d font + %d app sources and %d platforms match vendor/cui/CMakeLists.txt\n")
      :format(#core, #fonts, #common, (function() local n = 0 for _ in pairs(SOURCES.platforms) do n = n + 1 end return n end)()))
end

local function cmd_print_static_libs(o)
   if o.target == "browser" or o.os == "windows" then
      io.write("\n")
      return
   end
   io.write(cmdline(system_flags(o).libs), "\n")
end

---------------------------------------------------------------------------
-- self-test: flag splitting, option operands, response-file quoting
---------------------------------------------------------------------------

-- How the Windows C runtime splits a command line (CommandLineToArgvW), which
-- is how llvm-ar reads a response file on Windows.
local function windows_words(s)
   local words, buf, open, quoted = {}, {}, false, false
   local i, n = 1, #s
   while i <= n do
      local c = s:sub(i, i)
      if c == "\\" then
         local j = i
         while s:sub(j, j) == "\\" do j = j + 1 end
         local count = j - i
         if s:sub(j, j) == '"' then
            buf[#buf + 1] = ("\\"):rep(count // 2)
            if count % 2 == 1 then buf[#buf + 1] = '"'; j = j + 1 end   -- an escaped quote
         else
            buf[#buf + 1] = ("\\"):rep(count)
         end
         open, i = true, j
      elseif c == '"' then
         quoted, open, i = not quoted, true, i + 1
      elseif c:match("%s") and not quoted then
         if open then words[#words + 1] = table.concat(buf); buf = {}; open = false end
         i = i + 1
      else
         buf[#buf + 1] = c
         open, i = true, i + 1
      end
   end
   if open then words[#words + 1] = table.concat(buf) end
   return words
end

local function cmd_self_test(o)
   local checks, failures = 0, 0
   local function same(got, want, what)
      checks = checks + 1
      local ok = #got == #want
      for i = 1, math.max(#got, #want) do if got[i] ~= want[i] then ok = false end end
      if not ok then
         failures = failures + 1
         io.stderr:write("self-test: ", what, "\n  got:  ", cmdline(got), "\n  want: ", cmdline(want), "\n")
      end
   end
   local function words(s) return assert(shell_words(s)) end
   local function map(t, f) local r = {} for i, v in ipairs(t) do r[i] = f(v) end return r end

   -- flag strings split like shell words
   same(words([[-I/opt/my\ x11/include  -DX=1]]), { "-I/opt/my x11/include", "-DX=1" }, "pkg-config's escaped blanks")
   same(words([[ -L "/opt/my x11/lib"	-l X11 ]]), { "-L", "/opt/my x11/lib", "-l", "X11" }, "double quotes, tabs")
   same(words([['-L/opt/a b'"/c d" e\\f "g\"h" '' x\$y]]), { "-L/opt/a b/c d", "e\\f", 'g"h', "", "x$y" },
      "adjacent quoting, escapes, an empty word")
   same({ shell_words("-I'/opt/open") == nil and "refused" or "split" }, { "refused" }, "an unterminated quote")

   -- an option keeps its operand, joined or separate, with blanks in the prefix
   local x11 = SOURCES.platforms.x11
   local want_c = { "-I", "/opt/my x11/include", "-D", "XTHREADS" }
   local want_l = { "-L", "/opt/my x11/lib", "-l", "X11", "-l", "m", "-l", "dl", "-l", "pthread" }
   local joined = platform_flags(x11, [[-I/opt/my\ x11/include -DXTHREADS]], [[-L/opt/my\ x11/lib -lX11]], "self-test")
   local separate = platform_flags(x11, [[-I '/opt/my x11/include' -D XTHREADS]], [[-L "/opt/my x11/lib" -l X11]], "self-test")
   same(joined.cflags, want_c, "joined -I/-D")
   same(separate.cflags, want_c, "separate -I/-D")
   same(joined.libs, want_l, "joined -L/-l (X11 named once)")
   same(separate.libs, want_l, "separate -L/-l (X11 named once)")
   same(separate.raw_cflags, { "-I", "/opt/my x11/include", "-D", "XTHREADS" }, "compiler words as written")
   local cocoa = platform_flags(SOURCES.platforms.cocoa, [[-isystem /opt/s\ p -pthread]],
      [[-framework Metal -Xlinker -rpath -Xlinker '/opt/r p' -Wl,-z,now -lm]], "self-test")
   same(cocoa.cflags, { "--cflag=-isystem", "--cflag=/opt/s p", "--cflag=-pthread" }, "other compiler operands")
   same(cocoa.libs, { "--ldflag=-framework", "--ldflag=Metal", "--ldflag=-Xlinker", "--ldflag=-rpath",
      "--ldflag=-Xlinker", "--ldflag=/opt/r p", "--ldflag=-Wl,-z,now", "-l", "m",
      "--ldflag=-framework", "--ldflag=Cocoa", "--ldflag=-framework", "--ldflag=QuartzCore",
      "--ldflag=-framework", "--ldflag=OpenGL" }, "other linker operands")

   -- quoted words read back as written: POSIX shell (print-static-libs),
   -- GNU response files, Windows response files and command lines
   local paths = { "/tmp/my dir/a.o", "/tmp/it's/b$c.o", [[/tmp/back\slash/"q".o]], "/plain/d.o", "@x" }
   local posix = append(map(paths, tostring), { "" })
   same(words(table.concat(map(posix, quote_posix), " ")), posix, "POSIX shell quoting")
   same(words(table.concat(map(paths, gnu_word), "\n")), paths, "GNU response-file words")
   local win = { [[C:\my dir\a.o]], [[C:\plain\b.o]], [[C:\trailing dir\]], [[C:\q"uote\c.o]], [[\\server\share\d.o]] }
   same(windows_words(table.concat(map(win, quote_windows), "\r\n")), win, "Windows response-file words")

   -- every archiver this build may use reads the response files this host writes
   local ars = { (archive_tools(o)) }
   local wasi = os.getenv("WASI_SDK_PATH")
   if wasi and wasi ~= "" and exists(wasi .. "/bin/llvm-ar") then ars[#ars + 1] = wasi .. "/bin/llvm-ar" end
   for _, ar in ipairs(ars) do
      if not have(ar) then
         io.write("self-test: ", ar, " not found; its response-file check is skipped\n")
      elseif reads_response_files(ar) then
         local dir = o.out .. "/self-test/a dir with spaces"
         mkdir_p(dir)
         local names = { "one member.o", "it's $two.o" }
         local members = map(names, function(name) return dir .. "/" .. name end)
         for _, m in ipairs(members) do write_file(m, "self-test\n") end
         local archive = dir .. "/both.a"
         os.remove(archive)
         run_archiver(ar, "qc", archive, members)
         local listed = {}
         for name in (capture({ ar, "t", archive }) or ""):gmatch("[^\r\n]+") do listed[#listed + 1] = name end
         same(listed, names, ar .. " reads the response file")
         for _, m in ipairs(members) do os.remove(m) end
         os.remove(archive)
      else
         io.write("self-test: ", ar, " takes no response files; it gets the objects as arguments\n")
      end
   end
   -- fail-closed output lock: a pre-existing lock times out cleanly and is NEVER deleted by a waiter
   do
      local lroot = o.out .. "/self-test/lock-check"
      local ldir = lroot .. "/.build_cui.lock"
      mkdir_p(ldir)
      local marker = "pid=999999 token=external-holder\n"
      write_file(ldir .. "/owner", marker)
      local prev_out = o.out
      local ok_l, err_l = xpcall(function()
         local ok_sub = run({ arg[-1] or "lua", ROOT .. "/scripts/build_cui.lua", "libcui",
            "--output", lroot, "--titanc", o.titanc }, {
            env = { "CUI_LOCK_TIMEOUT=0" },
            allow_fail = true,
            quiet = true,
         })
         same({ ok_sub and "acquired" or "timed-out" }, { "timed-out" }, "fail-closed lock refuses held dir")
         same({ read_file(ldir .. "/owner") or "" }, { marker }, "fail-closed lock never deletes holder owner")
      end, debug.traceback)
      o.out = prev_out
      os.remove(ldir .. "/owner")
      remove_dir(ldir)
      if not ok_l then fail(tostring(err_l)) end
   end
   if failures > 0 then fail(("self-test: %d of %d checks failed"):format(failures, checks)) end
   io.write(("self-test: %d checks passed\n"):format(checks))
end

---------------------------------------------------------------------------

local COMMANDS = {
   libcui = cmd_libcui,
   build = cmd_build,
   lint = cmd_lint,
   ["lint-browser"] = cmd_lint_browser,
   tests = cmd_tests,
   test = cmd_test,
   examples = cmd_examples,
   screenshot = cmd_screenshot,
   ["check-sources"] = cmd_check_sources,
   ["print-static-libs"] = cmd_print_static_libs,
   ["print-out"] = function(o) io.write(o.out, "\n") end,
   ["self-test"] = cmd_self_test,
}

local o = parse_args(arg)
local fn = COMMANDS[o.command] or fail("unknown command " .. o.command)
local ok, err = xpcall(fn, debug.traceback, o)
release_lock()
if not ok then
   io.stderr:write("build_cui: ", tostring(err), "\n")
   os.exit(1)
end
