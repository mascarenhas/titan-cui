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
-- PKG_CONFIG / PKG_CONFIG_PATH.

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

local function fail(msg)
   io.stderr:write("build_cui: ", msg, "\n")
   os.exit(1)
end

local function quote(s)
   s = tostring(s)
   if WINDOWS then
      if s:match('^[%w%-%._/\\:=,+@]+$') then return s end
      return '"' .. s:gsub('(\\*)"', '%1%1\\"'):gsub('(\\+)$', '%1%1') .. '"'
   end
   if s:match("^[%w%-%._/:=,+@]+$") then return s end
   return "'" .. s:gsub("'", "'\\''") .. "'"
end

local function cmdline(argv)
   local parts = {}
   for i = 1, #argv do parts[i] = quote(argv[i]) end
   return table.concat(parts, " ")
end

-- env: list of "NAME=value" prefixes (POSIX only; Windows uses `set` chains)
local function with_env(env, line)
   if not env or #env == 0 then return line end
   local pre = {}
   for _, kv in ipairs(env) do
      if WINDOWS then
         pre[#pre + 1] = "set " .. quote(kv) .. " &&"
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
   if opts.cwd then line = "cd " .. quote(opts.cwd) .. (WINDOWS and " && " or " && ") .. line end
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

local function host_os()
   if WINDOWS then return "windows" end
   local u = (capture({ "uname", "-s" }, { allow_fail = true }) or ""):gsub("%s+$", "")
   if u == "Darwin" then return "darwin" end
   if u:match("BSD$") or u == "DragonFly" then return "bsd" end
   return "linux"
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

-- Splits compiler/linker words into titanc options.
local function cflags_to_titanc(words)
   local t = {}
   local i = 1
   while i <= #words do
      local w = words[i]
      if w == "-I" or w == "-D" then
         t[#t + 1] = w; t[#t + 1] = words[i + 1]; i = i + 1
      elseif w:sub(1, 2) == "-I" then t[#t + 1] = "-I"; t[#t + 1] = w:sub(3)
      elseif w:sub(1, 2) == "-D" then t[#t + 1] = "-D"; t[#t + 1] = w:sub(3)
      else t[#t + 1] = "--cflag=" .. w
      end
      i = i + 1
   end
   return t
end

local function libs_to_titanc(words)
   local t = {}
   local i = 1
   while i <= #words do
      local w = words[i]
      if w == "-L" or w == "-l" then
         t[#t + 1] = w; t[#t + 1] = words[i + 1]; i = i + 1
      elseif w:sub(1, 2) == "-L" then t[#t + 1] = "-L"; t[#t + 1] = w:sub(3)
      elseif w:sub(1, 2) == "-l" then t[#t + 1] = "-l"; t[#t + 1] = w:sub(3)
      else t[#t + 1] = "--ldflag=" .. w
      end
      i = i + 1
   end
   return t
end

local function pkg_config(args)
   local pc = os.getenv("PKG_CONFIG") or "pkg-config"
   if not have(pc) then return nil end
   local argv = { pc }
   append(argv, args)
   return capture(argv, { allow_fail = true, quiet_stderr = true })
end

-- { cflags = {...titanc args}, libs = {...titanc args}, raw_libs = {...linker words} }
local system_flags_cache
local function system_flags(o)
   if system_flags_cache then return system_flags_cache end
   local p = SOURCES.platforms[o.platform]
   local r = { cflags = {}, libs = {}, raw_libs = {} }
   if not p then system_flags_cache = r return r end
   if p.pkg_config then
      local envc = os.getenv("CUI_" .. p.env .. "_CFLAGS")
      local envl = os.getenv("CUI_" .. p.env .. "_LIBS")
      local cf, lf
      if envc or envl then
         cf, lf = envc or "", envl or ""
      else
         cf = pkg_config({ "--cflags", table.unpack(split_words(p.pkg_config)) })
         lf = pkg_config({ "--libs", table.unpack(split_words(p.pkg_config)) })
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
      append(r.cflags, cflags_to_titanc(split_words(cf)))
      local lwords = split_words(lf)
      append(r.raw_libs, lwords)
   end
   -- every library the platform needs, after pkg-config's (which may carry -L)
   local seen = {}
   for _, w in ipairs(r.raw_libs) do if w:sub(1, 2) == "-l" then seen[w:sub(3)] = true end end
   for _, lib in ipairs(p.libs or {}) do
      if not seen[lib] then r.raw_libs[#r.raw_libs + 1] = "-l" .. lib end
   end
   for _, fw in ipairs(p.frameworks or {}) do
      r.raw_libs[#r.raw_libs + 1] = "-framework"
      r.raw_libs[#r.raw_libs + 1] = fw
   end
   -- titanc spelling: -framework X must travel as two --ldflag words
   local i = 1
   while i <= #r.raw_libs do
      local w = r.raw_libs[i]
      if w == "-framework" then
         r.libs[#r.libs + 1] = "--ldflag=-framework"
         r.libs[#r.libs + 1] = "--ldflag=" .. r.raw_libs[i + 1]
         i = i + 1
      else
         append(r.libs, libs_to_titanc({ w }))
      end
      i = i + 1
   end
   system_flags_cache = r
   return r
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

-- Builds a fresh archive next to `final` from exactly `objs` (in order) and
-- replaces `final` only when the bytes differ, so an unchanged rebuild keeps
-- the archive (and its timestamp) and any changed object, source or header
-- (titanc recompiles it) changes the bytes. ar's D mode (ZERO_AR_DATE on
-- macOS) makes identical inputs produce identical archives.
local function publish_archive(o, objs, final)
   local tmp = final .. ".tmp"
   os.remove(tmp)
   local ar, ranlib = archive_tools(o)
   local env = o.os == "darwin" and { "ZERO_AR_DATE=1" } or nil
   local flags = o.os == "darwin" and "qc" or "qDc"
   -- the object list can be long: feed it through an @file where the tool supports it
   local argv = { ar, flags, tmp }
   append(argv, objs)
   run(argv, { env = env })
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

local function cmd_libcui(o)
   local vend = ROOT .. "/vendor/cui"
   if not exists(vend .. "/include/cui/cui.h") then fail("vendor/cui is missing; run scripts/vendor_cui.lua") end
   mkdir_p(o.out)
   local objdir = o.out .. "/cui-c"
   mkdir_p(objdir)
   local sys = system_flags(o)
   local p = SOURCES.platforms[o.platform]
   local argv = { o.titanc, "-q", "-c", "-j", tostring(o.jobs), "-o", objdir }
   if o.target == "browser" then append(argv, { "-T", "browser" }) end
   append(argv, { "-I", vend .. "/include", "-I", vend .. "/src" })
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
   if p and p.objc then
      local cocoa_extra = {}
      for k = 1, #sys.cflags do
         local w = sys.cflags[k]
         if w:sub(1, 8) == "--cflag=" then cocoa_extra[#cocoa_extra + 1] = w:sub(9) end
      end
      append(objs, compile_cocoa(o, objdir, cocoa_extra))
   end
   local final = o.out .. "/libcui-" .. o.platform .. ".a"
   local changed = publish_archive(o, objs, final)
   io.write(("libcui: %s (%d objects, %s)\n"):format(final, #objs, changed and "updated" or "unchanged"))
   return final
end

---------------------------------------------------------------------------
-- The provider
---------------------------------------------------------------------------

local function provider_flags()
   return { "-I", ROOT .. "/vendor/cui/include", "-I", ROOT .. "/src" }
end

local function cmd_build(o)
   local archive = cmd_libcui(o)
   local argv = { o.titanc, "--incremental", "-j", tostring(o.jobs), "--tree", ROOT .. "/src", "-o", o.out }
   if o.target == "browser" then append(argv, { "-T", "browser" }) end
   append(argv, provider_flags(o))
   append(argv, { "-X", archive })
   if o.target ~= "browser" then append(argv, system_flags(o).libs) end
   append(argv, o.roots)
   run(argv)
   io.write("provider: ", o.out, WINDOWS and "/cui.dll\n" or "/cui.so, cui.a\n")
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
   if #exs > 0 and not exists(o.out .. (WINDOWS and "/cui.dll" or "/cui.a")) then
      fail("examples are linted against the built provider: run `build` first (" .. o.out .. ")")
   end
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
   local archive = o.out .. "/libcui-" .. o.platform .. ".a"
   if not exists(archive) then archive = cmd_libcui(o) end
   if is_dir(ROOT .. "/tests") then
      local argv = { o.titanc, "--incremental", "-j", tostring(o.jobs), "--test",
                     "--tree", ROOT .. "/src;" .. ROOT .. "/tests", "--test-dir", ROOT .. "/tests" }
      append(argv, provider_flags(o))
      append(argv, { "-X", archive })
      append(argv, system_flags(o).libs)
      append(argv, { "-o", o.out .. "/tests", "--exe", o.out .. "/cui-tests" })
      run(argv)
   end
   local exs = examples()
   if #exs > 0 and not exists(o.out .. (WINDOWS and "/cui.dll" or "/cui.a")) then cmd_build(o) end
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
   if not exists(o.out .. (WINDOWS and "/cui.dll" or "/cui.a")) then cmd_build(o) end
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
}

local o = parse_args(arg)
local fn = COMMANDS[o.command] or fail("unknown command " .. o.command)
fn(o)
