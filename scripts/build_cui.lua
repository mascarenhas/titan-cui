-- titan-cui's portable build: compiles the vendored CUI with Titan's own C
-- flags, archives it, and builds the `cui` provider with titanc. No CMake.
--
--   lua scripts/build_cui.lua <command> [options] [-- test-args...]
--
-- Commands:
--   libcui             compile vendor/cui into <out>/libcui-<platform>.a
--   build              libcui + the provider <out>/cui.so and <out>/cui.a (Windows: cui.dll;
--                      --target browser: <out>/cui.a, checked like stage-browser checks it)
--   lint               strict lint: provider modules, provider tests, examples as outside consumers
--   lint-browser       --target browser: strict lint of the browser modules, then of each
--                      example against the browser provider (needs the browser SDK, wasi-sdk 34)
--   tests              build <out>/cui-tests and each example's test executable
--   test               tests, then run them (arguments after -- go to every test executable)
--   examples           build each example's programs (main as <example>, each <p>_main as
--                      <example>-<p>) as an outside consumer, dynamic (--static, Unix: the
--                      --static programs too); variant files (name.native.titan,
--                      name.browser.titan) count for their target
--   screenshot         run each example --snapshot with CUI_SCREENSHOT into <out>/shots/<example>.png
--   site-shots         screenshot, then site/public/shots/<example>.webp (lossless, at most 2 MB)
--   browser-examples   --target browser: each example as a deployed page in <out>/www/<example>/
--                      (images, examples/web/<example>/*, cui/*.bindings.mjs)
--   size-report        provider and example sizes against tools/size_budget.lua (missing
--                      baselines fail; an example program 10% over its baseline fails;
--                      --target browser, production: cui.a gzip -9 within the release's
--                      budget and at most 12 MiB); --record writes them as the baselines of
--                      this profile and platform
--   c-test             the C tests of tests/c against libcui (CUI_ASAN=1: with ASan and UBSan);
--                      on linux, also choosing the backend in each environment (design §6.5)
--   vendor-test        CUI's own test suite on the patched sources (maintainers: needs CMake)
--   audit-linux        linux: nothing built on the archive needs a window system's library
--                      (archive, dlopen tables, the linked provider and hello-cui dynamic and
--                      --static, that --static program on every backend)
--   check-sources      compare scripts/cui_sources.lua with vendor/cui/CMakeLists.txt
--   stage              copy a built provider and the license texts into a rock (--from, --to)
--   stage-browser      copy a browser cui.a, the bindings modules and the license texts into
--                      <to>/ (dist/browser), checking the archive and the assets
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
--   --platform P       linux | x11 | wayland | headless | cocoa | win32 ($CUI_PLATFORM, else
--                      the host's: linux on Linux and the BSDs, cocoa, win32)
--   --target browser   the WebAssembly provider (C objects with the browser SDK's EH/SJLJ flags)
--   --from DIR         stage, stage-browser: the build output to take
--   --to DIR           stage: the rock's prefix; stage-browser: its dist/browser directory
--   --record           size-report: record the sizes as this profile's and platform's baselines
--   --static           examples: also the --static programs; screenshot: the --static
--                      programs, into <out>/shots/static/ (Unix)
--   --example NAME     examples, screenshot: only that example
--   -v                 echo every command
--
-- Environment: TITAN_BUILD_PROFILE (production|validation; for --target browser the
-- browser SDK's own profile when unset), CC, AR, RANLIB, CUI_<P>_CFLAGS / CUI_<P>_LIBS
-- (X11, WAYLAND) to bypass pkg-config, PKG_CONFIG / PKG_CONFIG_PATH, WASI_SDK_PATH
-- (--target browser), CUI_ASAN (c-test). Override and pkg-config flags are split into
-- words as a POSIX shell splits them (quotes, backslash escapes), and an option keeps
-- its operand whether joined or separate (-L/p or -L /p).
--
-- linux builds the backends whose headers pkg-config finds (CUI_LINUX_CFLAGS, with
-- CUI_LINUX_BACKENDS=wayland,x11, instead); CUI_REQUIRE_BACKENDS=wayland,x11 fails the
-- build when one is left out. Tests and screenshots run on CUI_TEST_BACKEND (x11 under
-- Xvfb by default; wayland under cage; headless), never the desktop's display unless
-- CUI_USE_DISPLAY=1.
--
-- Unix providers record the system libraries they link with titanc --export-lib
-- (--export-framework on macOS), so static consumers need no -l flags of their own.

local function script_root()
   local dir = (arg and arg[0] or ""):match("^(.*)[/\\]scripts[/\\][^/\\]*$")
   return dir ~= nil and dir ~= "" and dir or "."
end

local ROOT = script_root()
local SOURCES = dofile(ROOT .. "/scripts/cui_sources.lua")
local WINDOWS = package.config:sub(1, 1) == "\\"
local VERBOSE = false
local LUA_INTERPRETER = arg and arg[-1] or "lua"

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
   for i = 1, #argv do
      local a = argv[i]
      if i == 1 and WINDOWS then a = tostring(a):gsub("/", "\\") end
      parts[i] = quote(a)
   end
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
   if opts.quiet_stderr then line = line .. (WINDOWS and " 2>NUL" or " 2>/dev/null") end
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
      return os.execute('if exist "' .. path:gsub("/", "\\") .. '\\*" (exit 0) else (exit 1)') == true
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

-- Splits a C compiler specification (e.g. LuaRocks' macOS
-- `env MACOSX_DEPLOYMENT_TARGET=11.0 gcc`) into argv words.
local function compiler_argv(raw, default_cc)
   if not raw or raw == "" then return { default_cc or "cc" } end
   local words, err = shell_words(raw)
   if not words or #words == 0 then fail(err or "empty CC") end
   return words
end

local function append(dst, src)
   for i = 1, #src do dst[#dst + 1] = src[i] end
   return dst
end

local function list_dir(path, pattern)
   local out
   if WINDOWS then
      out = capture({ "cmd", "/c", "dir", "/b", (path:gsub("/", "\\")) }, { allow_fail = true, quiet_stderr = true })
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
   return "linux"   -- Wayland, X11 and headless, chosen when the app is created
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
      elseif a == "--from" then o.from = value()
      elseif a == "--to" then o.to = value()
      elseif a == "--record" then o.record = true
      elseif a == "--static" then o.static = true
      elseif a == "--example" then o.example = value()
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
   if (not o.profile or o.profile == "") and o.target == "browser" and o.command ~= "stage-browser" then
      -- the browser SDK is built in one profile, and titanc -T browser insists on it
      local root = (capture({ o.titanc, "--print-root" }, { allow_fail = true }) or ""):gsub("%s+$", "")
      o.profile = ((read_file(root .. "/lib/titan-browser/0.7/build-profile") or ""):gsub("%s+", ""))
      if o.profile == "" then fail("no browser SDK under " .. root .. "/lib/titan-browser/0.7 (titanc --print-root)") end
   end
   if not o.profile or o.profile == "" then o.profile = "production" end
   if o.profile ~= "production" and o.profile ~= "validation" then fail("TITAN_BUILD_PROFILE must be production or validation") end
   -- every titanc run gets the profile chosen here
   o.titanc_env = { "TITAN_BUILD_PROFILE=" .. o.profile }
   if o.target and o.target ~= "browser" then fail("--target only accepts browser") end
   if o.target == "browser" then
      o.platform = "browser"
   else
      o.platform = o.platform or default_platform(o.os)
      local p = SOURCES.platforms[o.platform]
      if not p then fail("unknown platform " .. o.platform .. " (linux, x11, wayland, headless, cocoa, win32)") end
      if not p.os[o.os] then
         fail(("platform %s is not supported on %s"):format(o.platform, o.os)
            .. (o.platform == "headless" and " (the headless backend is for Linux and the BSDs)" or ""))
      end
   end
   o.out = o.output or (o.root .. "/" .. o.platform .. "-" .. o.profile)
   -- the provider's directory: a browser output root must hold nothing but titanc's
   -- own output, so the browser provider goes below the libcui objects' directory
   o.provider = o.target == "browser" and (o.out .. "/provider") or o.out
   o.roots = o.roots or (o.target == "browser" and SOURCES.browser_roots or SOURCES.roots)
   return o
end

---------------------------------------------------------------------------
-- System flags (pkg-config or CUI_<P>_CFLAGS / CUI_<P>_LIBS)
---------------------------------------------------------------------------

-- Linker options whose operand is the next word (besides -L and -l).
local LDFLAG_OPERAND = { ["-framework"] = true, ["-weak_framework"] = true, ["-Xlinker"] = true }

local function operand(words, i, kind)
   return words[i + 1] or fail(kind .. " flag " .. words[i] .. " needs a value")
end

-- Linker words (an argument sequence) -> titanc arguments; the libraries they
-- name with -l, in order; and the arguments other than -l (-L, --ldflag). An
-- option keeps its operand, joined (-L/p, -lX11) or separate (-L /p, -l X11,
-- -framework Cocoa).
local function libs_to_titanc(words)
   local t, names, link = {}, {}, {}
   local i = 1
   while i <= #words do
      local w = words[i]
      local flag, value = w:match("^(%-[Ll])(.*)$")
      if flag then
         if value == "" then value = operand(words, i, "linker"); i = i + 1 end
         append(t, { flag, value })
         if flag == "-l" then names[#names + 1] = value else append(link, { flag, value }) end
      elseif LDFLAG_OPERAND[w] then
         local pair = { "--ldflag=" .. w, "--ldflag=" .. operand(words, i, "linker") }
         append(t, pair)
         append(link, pair)
         i = i + 1
      else
         t[#t + 1] = "--ldflag=" .. w
         link[#link + 1] = "--ldflag=" .. w
      end
      i = i + 1
   end
   return t, names, link
end

-- A platform's flags from compiler and linker flag strings (pkg-config output
-- or the CUI_<P>_* overrides). The platform's own libraries follow pkg-config's
-- (which may carry -L), each library once:
--   raw_cflags the compiler words as written
--   libs       titanc arguments linking an executable (-L, -l, frameworks)
--   link       the same without -l (search paths, other linker flags)
--   exports    titanc arguments for a Unix provider: link, then --export-lib for each
--              library and --export-framework for each framework, which titanc links
--              and records for static consumers
local function platform_flags(p, cf, lf, origin)
   local cwords, cerr = shell_words(cf)
   local lwords, lerr = shell_words(lf)
   if not cwords or not lwords then fail("cannot split " .. origin .. ": " .. (cerr or lerr)) end
   local libs, names, link = libs_to_titanc(lwords)
   local seen, all = {}, {}
   for _, lib in ipairs(names) do
      if not seen[lib] then seen[lib] = true; all[#all + 1] = lib end
   end
   for _, lib in ipairs(p.libs or {}) do
      if not seen[lib] then seen[lib] = true; all[#all + 1] = lib; append(libs, { "-l", lib }) end
   end
   local exports = append({}, link)
   for _, lib in ipairs(all) do append(exports, { "--export-lib", lib }) end
   for _, fw in ipairs(p.frameworks or {}) do
      append(libs, { "--ldflag=-framework", "--ldflag=" .. fw })
      append(exports, { "--export-framework", fw })
   end
   return { raw_cflags = cwords, libs = libs, link = link, exports = exports }
end

local function pkg_config(args)
   local pc = os.getenv("PKG_CONFIG") or "pkg-config"
   if not have(pc) then return nil end
   local argv = { pc }
   append(argv, args)
   return capture(argv, { allow_fail = true, quiet_stderr = true })
end

-- What a Wayland backend's sources need besides pkg-config's modules: the scanner, the
-- protocol XML (wayland-protocols 1.31+) and, with wayland_core, the wayland.xml beside the
-- scanner. Returns the paths, or nil and what is missing.
local function wayland_tools(b)
   local scanner = os.getenv("WAYLAND_SCANNER") or "wayland-scanner"
   if not have(scanner) then return nil, "wayland-scanner" end
   local dir = (pkg_config({ "--variable=pkgdatadir", "wayland-protocols" }) or ""):gsub("%s+$", "")
   if dir == "" or not pkg_config({ "--atleast-version=1.31", "wayland-protocols" }) then return nil, "wayland-protocols 1.31 or newer" end
   local core
   if b.wayland_core then
      core = (pkg_config({ "--variable=pkgdatadir", "wayland-scanner" }) or ""):gsub("%s+$", "") .. "/wayland.xml"
      if not exists(core) then return nil, "wayland.xml (pkg-config --variable=pkgdatadir wayland-scanner)" end
   end
   return { scanner = scanner, protocols = dir, core = core }
end

-- CUI_PLATFORM=linux: the backends to build, the ones whose headers pkg-config finds
-- (CUI_LINUX_CFLAGS instead: all, or those CUI_LINUX_BACKENDS names), with their compiler
-- flags; the libraries are opened at run time, so none are linked. CUI_REQUIRE_BACKENDS
-- (comma list) fails the build when one of those is left out.
local function linux_flags(o, p)
   local cf, built, left = {}, {}, {}
   local override = os.getenv("CUI_LINUX_CFLAGS")
   local only = os.getenv("CUI_LINUX_BACKENDS")
   for _, b in ipairs(p.backends) do
      local ok, why = true, nil
      if override then
         ok = not only or (("," .. only .. ","):find("," .. b.name .. ",", 1, true) ~= nil)
         why = "not in CUI_LINUX_BACKENDS"
      else
         local mods = split_words(b.pkg_config)
         local flags = pkg_config({ "--cflags", table.unpack(mods) })
         ok, why = flags ~= nil, "pkg-config " .. b.pkg_config
         if ok then cf[#cf + 1] = flags end
      end
      local tools
      if ok and b.wayland_protocols then
         tools, why = wayland_tools(b)
         ok = tools ~= nil
      end
      if ok then
         built[#built + 1] = { backend = b, tools = tools }
      else
         left[#left + 1] = b.name .. " (" .. why .. ")"
      end
   end
   for name in (os.getenv("CUI_REQUIRE_BACKENDS") or ""):gmatch("[^,%s]+") do
      local found = name == "headless"
      for _, e in ipairs(built) do found = found or e.backend.name == name end
      if not found then fail("CUI_REQUIRE_BACKENDS names " .. name .. ", which cannot be built here: " .. table.concat(left, ", ")) end
   end
   local names = {}
   for _, e in ipairs(built) do names[#names + 1] = e.backend.name end
   names[#names + 1] = "headless"
   local flags = platform_flags(p, override or table.concat(cf, " "), "", override and "CUI_LINUX_CFLAGS" or "pkg-config --cflags")
   flags.backends = built
   flags.backend_names = names
   flags.left_out = left
   return flags
end

local system_flags_cache
local function system_flags(o)
   if system_flags_cache then return system_flags_cache end
   local p = SOURCES.platforms[o.platform]
   if not p then
      system_flags_cache = { raw_cflags = {}, libs = {}, link = {}, exports = {} }
      return system_flags_cache
   end
   if p.backends then
      system_flags_cache = linux_flags(o, p)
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
   if o.target == "browser" then
      return o.provider .. ";" .. sdk_root(o) .. "/lib/titan-browser/0.7"
   end
   -- Keep ;; so native launchers (especially Windows .exe launchers whose module
   -- DLLs are referenced relative to !/../lib/titan/0.7) retain the runtime default.
   return o.provider .. ";" .. sdk_root(o) .. "/lib/titan/0.7;;"
end

-- The environment of a titanc run: the build profile chosen for this build
-- (parse_args), then `extra` ("NAME=value" entries).
local function titanc_env(o, extra)
   local env = append({}, o.titanc_env)
   if extra then append(env, extra) end
   return env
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

-- This process's id (luv when available, else POSIX $PPID or a Windows marker).
local function process_id()
   local ok, luv = pcall(require, "luv")
   if ok and type(luv) == "table" and type(luv.os_getpid) == "function" then
      local pid = luv.os_getpid()
      if pid then return pid end
   end
   if WINDOWS then return "win" end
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

local function remove_tree(path)   -- a directory this script made, with its contents
   if WINDOWS then os.execute('rmdir /s /q "' .. path:gsub("/", "\\") .. '" 2>NUL')
   else os.execute("rm -rf " .. quote(path)) end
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
      local p = SOURCES.platforms[o.platform]
      append(list, SOURCES.app_common)
      append(list, p.sources or {})
      if p.backends then
         for _, e in ipairs(system_flags(o).backends) do append(list, e.backend.sources) end
      end
   end
   return list
end

-- The protocols' client headers and code from wayland-scanner, into <out>/wayland; with
-- tools.core (CUI_PLATFORM=linux), also the code of wayland.xml's own interfaces and
-- cui_wl_rename.h, which gives each of them a private name (every Wayland file is compiled
-- with -include it). Returns the directory and the C files.
local function write_if_changed(path, s)
   if read_file(path) == s then return end
   write_file(path, s)
end

local function scan_if_changed(scanner, mode, xml, out)
   local tmp = out .. ".tmp"
   run({ scanner, mode, xml, tmp })
   local new = read_file(tmp) or fail("missing scanner output: " .. tmp)
   if read_file(out) == new then
      os.remove(tmp)
      return
   end
   local ok, err = os.rename(tmp, out)
   if not ok then
      os.remove(tmp)
      fail("cannot publish " .. out .. ": " .. tostring(err))
   end
end

local function wayland_protocols(o, protocols, tools)
   if not tools then
      tools = wayland_tools({}) or fail("Wayland windows need wayland-scanner and wayland-protocols 1.31 or newer "
         .. "(Debian/Ubuntu: libwayland-bin wayland-protocols; Fedora: wayland-devel wayland-protocols-devel)")
   end
   local gen = o.out .. "/wayland"
   mkdir_p(gen)
   local srcs = {}
   for _, proto in ipairs(protocols) do
      local name = proto:match("([^/]+)$")
      local xml = tools.protocols .. "/" .. proto .. ".xml"
      scan_if_changed(tools.scanner, "client-header", xml, gen .. "/" .. name .. "-client-protocol.h")
      scan_if_changed(tools.scanner, "private-code", xml, gen .. "/" .. name .. "-protocol.c")
      srcs[#srcs + 1] = gen .. "/" .. name .. "-protocol.c"
   end
   if tools.core then
      scan_if_changed(tools.scanner, "private-code", tools.core, gen .. "/wayland-protocol.c")
      srcs[#srcs + 1] = gen .. "/wayland-protocol.c"
      local h = { "/* Generated by scripts/build_cui.lua from " .. tools.core .. ": the core protocol",
                  " * objects under private names (patches/0004-linux-runtime-backends.patch) */",
                  "#ifndef CUI_WL_RENAME_H", "#define CUI_WL_RENAME_H" }
      for iface in (read_file(tools.core) or fail("cannot read " .. tools.core)):gmatch('<interface name="(wl_[%w_]+)"') do
         h[#h + 1] = ("#define %s_interface cui__wlcore_%s_interface"):format(iface, iface)
      end
      h[#h + 1] = "#endif"
      write_if_changed(gen .. "/cui_wl_rename.h", table.concat(h, "\n") .. "\n")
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
      local argv = append(compiler_argv(os.getenv("CC"), "cc"),
                     { "-x", "objective-c", "-fobjc-arc", "-fPIC", "-fvisibility=hidden",
                       "-ffunction-sections", "-fdata-sections" })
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

-- Reads the browser target pack's Wasm feature list from lib/titan-browser/0.7/target.tpk
-- so vendor/cui objects always match the installed browser SDK.
local function read_browser_pack_features(pack_path)
   local data = read_file(pack_path) or fail("missing browser target pack: " .. pack_path)
   if #data < 76 or data:sub(1, 4) ~= "TPK\1" then fail("invalid browser target pack: " .. pack_path) end
   local facts_len = string.unpack("<I4", data, 69)
   local pos, facts_end = 73, 72 + facts_len
   if facts_end > #data then fail("truncated browser target pack: " .. pack_path) end
   local function word()
      if pos + 3 > facts_end then fail("truncated browser target pack facts: " .. pack_path) end
      local v = string.unpack("<I4", data, pos)
      pos = pos + 4
      return v
   end
   local function text()
      local n = word()
      if pos + n - 1 > facts_end then fail("truncated browser target pack string: " .. pack_path) end
      local s = data:sub(pos, pos + n - 1)
      pos = pos + n
      return s
   end
   if word() ~= 3 then fail("expected ABI 3 browser target pack: " .. pack_path) end
   if text() ~= "browser" then fail("expected browser label in target pack: " .. pack_path) end
   text() -- cpu
   local count = word()
   local features = {}
   for i = 1, count do features[i] = text() end
   return features
end

local function c_compiler(o)
   if o.target == "browser" then
      local wasi = os.getenv("WASI_SDK_PATH")
      if not wasi or wasi == "" then fail("WASI_SDK_PATH is required for --target browser") end
      return { wasi .. "/bin/clang" }
   end
   return compiler_argv(os.getenv("CC") or os.getenv("TITAN_CLANG"), "clang")
end

-- Parses the prerequisites of the first Make rule in a clang -MMD -MP depfile.
local function parse_depfile(text)
   local joined = text:gsub("\\\r?\n", " ")
   local first = joined:match("^([^\r\n]+)")
   if not first then return nil end
   local _, after_colon = first:find(":%s")
   if not after_colon then return nil end
   local deps, i, n = {}, after_colon + 1, #first
   while i <= n do
      while i <= n and first:sub(i, i):match("%s") do i = i + 1 end
      if i > n then break end
      local buf = {}
      while i <= n do
         local c = first:sub(i, i)
         if c == "\\" and i < n then
            local nxt = first:sub(i + 1, i + 1)
            if nxt == " " or nxt == "#" or nxt == "\\" then
               buf[#buf + 1] = nxt
               i = i + 2
            else
               buf[#buf + 1] = c
               i = i + 1
            end
         elseif c == "$" and i < n and first:sub(i + 1, i + 1) == "$" then
            buf[#buf + 1] = "$"
            i = i + 2
         elseif c:match("%s") then
            break
         else
            buf[#buf + 1] = c
            i = i + 1
         end
      end
      if #buf > 0 then deps[#deps + 1] = table.concat(buf) end
   end
   return #deps > 0 and deps or nil
end

local function c_object_fresh(lfs, obj, dep, src, flags_ok)
   if not lfs or not flags_ok then return false end
   local obj_m = lfs.attributes(obj, "modification")
   local src_m = lfs.attributes(src, "modification")
   if not obj_m or not src_m or src_m > obj_m then return false end
   local text = read_file(dep)
   if not text then return false end
   local deps = parse_depfile(text)
   if not deps then return false end
   for _, path in ipairs(deps) do
      local pm = lfs.attributes(path, "modification")
      if not pm or pm > obj_m then return false end
   end
   return true
end

-- Compiles vendor/cui directly with clang (Titan 0.7 retired --cflag), caching
-- objects by compiler version, flags, and -MMD header depfiles when lfs is
-- available, and publishes <out>/libcui-<platform>.a; at most once per invocation.
local function cmd_libcui(o)
   if o.archive then return o.archive end
   local vend = ROOT .. "/vendor/cui"
   if not exists(vend .. "/include/cui/cui.h") then fail("vendor/cui is missing; run scripts/vendor_cui.lua") end
   return with_output_lock(o, function()
      local objdir = o.out .. "/cui-c"
      mkdir_p(objdir)
      local sys = system_flags(o)
      local p = SOURCES.platforms[o.platform]
      local cc = c_compiler(o)
      local cflags = {}
      if o.target == "browser" then
         local bdir = sdk_root(o) .. "/lib/titan-browser/0.7"
         append(cflags, { "-target", "wasm32-unknown-wasip1", "--sysroot=" .. bdir .. "/sysroot" })
         for _, feat in ipairs(read_browser_pack_features(bdir .. "/target.tpk")) do
            append(cflags, { "-Xclang", "-target-feature", "-Xclang", feat })
         end
         append(cflags, { "-mexception-handling", "-mllvm", "-wasm-enable-sjlj", "-mllvm", "-wasm-use-legacy-eh=false" })
      elseif o.os ~= "windows" then
         cflags[#cflags + 1] = "-fPIC"
      end
      if o.profile == "validation" then
         append(cflags, { "-O0", "-g", "-fdebug-compilation-dir=." })
      else
         cflags[#cflags + 1] = "-O2"
      end
      append(cflags, { "-I", vend .. "/include", "-I", vend .. "/src", "-I", ROOT .. "/src" })
      local extra_c = {}
      if p and p.wayland_protocols then
         local gen, srcs = wayland_protocols(o, p.wayland_protocols)
         append(cflags, { "-I", gen })
         extra_c = srcs
      end
      for _, e in ipairs(sys.backends or {}) do   -- CUI_PLATFORM=linux
         cflags[#cflags + 1] = "-D" .. e.backend.define
         if e.backend.wayland_protocols then
            local gen, srcs = wayland_protocols(o, e.backend.wayland_protocols, e.tools)
            append(cflags, { "-I", gen, "-include", gen .. "/cui_wl_rename.h" })
            extra_c = srcs
         end
      end
      if sys.backend_names then io.write("libcui: window backends ", table.concat(sys.backend_names, ", "), "\n") end
      append(cflags, sys.raw_cflags)
      for _, d in ipairs(p and p.defines or {}) do cflags[#cflags + 1] = "-D" .. d end
      append(cflags, { "-std=gnu99", "-ffunction-sections", "-fdata-sections" })
      if o.target ~= "browser" and o.os ~= "windows" then cflags[#cflags + 1] = "-fvisibility=hidden" end
      append(cflags, { "-Wno-unused-parameter", "-Wno-missing-field-initializers" })
      for _, f in ipairs(o.extra_cflags or {}) do cflags[#cflags + 1] = f end
      local srcs = {}
      for _, rel in ipairs(c_sources(o)) do srcs[#srcs + 1] = vend .. "/" .. rel end
      if o.target ~= "browser" then srcs[#srcs + 1] = ROOT .. "/src/cui/app/app_gate.c" end
      append(srcs, extra_c)
      local ok_lfs, lfs = pcall(require, "lfs")
      if not ok_lfs then lfs = nil end
      local cc_ver = capture(append(append({}, cc), { "--version" }), { allow_fail = true, quiet_stderr = true }) or ""
      local flags_file = objdir .. "/.flags"
      local flags_key = table.concat(cc, "\0") .. "\n" .. cc_ver .. "\n" .. table.concat(cflags, "\0") .. "\n"
      local flags_ok = lfs ~= nil and read_file(flags_file) == flags_key
      if lfs and not flags_ok then os.remove(flags_file) end
      local objs = {}
      for i, src in ipairs(srcs) do
         local key = src:gsub("^" .. ROOT:gsub("%p", "%%%0") .. "/", ""):gsub("[^%w_.-]", "_")
         local obj = objdir .. "/" .. i .. "_" .. key .. ".o"
         local dep = obj .. ".d"
         if not c_object_fresh(lfs, obj, dep, src, flags_ok) then
            local argv = append({}, cc)
            append(argv, cflags)
            append(argv, { "-MMD", "-MP", "-MF", dep, "-c", src, "-o", obj })
            run(argv)
         end
         objs[#objs + 1] = obj
      end
      if lfs and not flags_ok then write_file(flags_file, flags_key) end
      if p and p.objc then append(objs, compile_cocoa(o, objdir, sys.raw_cflags)) end
      local final = o.out .. "/libcui-" .. o.platform .. ".a"
      local changed = publish_archive(o, objs, final)
      io.write(("libcui: %s (%d objects, %s)\n"):format(final, #objs, changed and "updated" or "unchanged"))
      o.objects = objs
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
local check_browser_archive   -- (below, with stage-browser)

local function cmd_build(o)
   if o.provider_fresh then return end
   with_output_lock(o, function()
      cmd_libcui(o)
      local argv = { o.titanc, "--incremental", "-j", tostring(o.jobs), "--tree", ROOT .. "/src", "-o", o.provider }
      if o.target == "browser" then append(argv, { "-T", "browser" }) end
      append(argv, provider_flags(o))
      if o.target ~= "browser" then
         -- Unix: titanc links the libraries and records them for static consumers;
         -- a Windows DLL links them itself
         append(argv, WINDOWS and system_flags(o).libs or system_flags(o).exports)
      end
      append(argv, o.roots)
      -- Library builds accept only .o files for -X in Titan 0.7; keep last.
      argv[#argv + 1] = "-X"
      append(argv, o.objects)
      run(argv, { env = titanc_env(o) })
      if o.target == "browser" then
         check_browser_archive(o.provider .. "/cui.a")
         io.write("provider: ", o.provider, "/cui.a (browser)\n")
      else
         io.write("provider: ", o.provider, WINDOWS and "/cui.dll\n" or "/cui.so, cui.a\n")
      end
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

-- Target variant labels (name.<label>.titan, Titan's target source selection).
local VARIANT_LABELS = { linux = true, darwin = true, windows = true, browser = true, native = true }

-- The labels whose variant files o's target reads.
local function target_labels(o)
   if o.target == "browser" then return { browser = true } end
   local t = { native = true }
   if o.os == "linux" or o.os == "darwin" or o.os == "windows" then t[o.os] = true end
   return t
end

-- The example's modules that exist for o's target, as logical names: variant labels
-- stripped, files for other targets left out (hud_main.browser.titan is hud_main on
-- browser and absent natively).
local function example_modules(name, o)
   local labels, seen, mods = target_labels(o), {}, {}
   for _, f in ipairs(list_dir(ROOT .. "/examples/" .. name, "%.titan$")) do
      local base, label = f:match("^(.+)%.(%l+)%.titan$")
      if not (base and VARIANT_LABELS[label]) then base, label = f:sub(1, -7), nil end
      if (label == nil or labels[label]) and not seen[base] then
         seen[base] = true
         mods[#mods + 1] = base
      end
   end
   return mods
end

-- The example's programs for o's target: module main as <example>, and every module
-- <p>_main as <example>-<p> (orbital-hud's browser-only HUD entry).
local function example_entries(name, o)
   local list = {}
   for _, m in ipairs(example_modules(name, o)) do
      if m == "main" then
         table.insert(list, 1, { module = m, exe = name })
      else
         local p = m:match("^(.+)_main$")
         if p then list[#list + 1] = { module = m, exe = name .. "-" .. p } end
      end
   end
   return list
end

-- Where an example program is built natively: <out>/examples/<example>[-static]/<program>,
-- with main's objects in that directory and a <p>_main entry's beside it.
local function example_build(o, ex, e, static)
   local dir = o.out .. "/examples/" .. ex .. (static and "-static" or "")
   local objs = e.module == "main" and dir or (dir .. "-entry-" .. e.module)
   return objs, dir .. "/" .. (WINDOWS and (e.exe .. ".exe") or e.exe)
end

local function consumer_env(o)
   return titanc_env(o, { "TITAN_PATH_0_7=" .. provider_path(o) })
end

local function cmd_lint(o)
   local argv = { o.titanc }
   append(argv, LINT)
   append(argv, { "--tree", ROOT .. "/src" })
   append(argv, provider_flags(o))
   append(argv, o.roots)
   run(argv, { env = titanc_env(o) })
   if is_dir(ROOT .. "/tests") then
      argv = { o.titanc }
      append(argv, LINT)
      append(argv, { "--tree", ROOT .. "/src;" .. ROOT .. "/tests" })
      append(argv, provider_flags(o))
      append(argv, { "--test", "--test-dir", ROOT .. "/tests" })
      run(argv, { env = titanc_env(o) })
   end
   local exs = examples()
   if #exs > 0 then cmd_build(o) end   -- examples are linted against the current provider
   for _, ex in ipairs(exs) do
      local dir = ROOT .. "/examples/" .. ex
      argv = { o.titanc }
      append(argv, LINT)
      append(argv, { "--tree", dir })
      append(argv, example_modules(ex, o))
      if is_dir(dir .. "/tests") then append(argv, { "--test", "--test-dir", dir .. "/tests" }) end
      run(argv, { env = consumer_env(o) })   -- outside consumer: no -I, provider from <out>
   end
   io.write("lint: clean\n")
end

-- Strict lint for --target browser: the browser modules (a semantic check: they compile
-- for the browser, which proves nothing about rendering or file IO), then each example
-- as an outside consumer of the browser provider, with the modules that exist on the
-- browser. Parsing the C headers for the browser needs wasi-sdk 34 (WASI_SDK_PATH).
local function cmd_lint_browser(o)
   if o.target ~= "browser" then fail("lint-browser needs --target browser") end
   local wasi = os.getenv("WASI_SDK_PATH")
   if not wasi or wasi == "" or not exists(wasi .. "/VERSION") then
      fail("lint-browser needs WASI_SDK_PATH, a wasi-sdk 34 root")
   end
   local argv = { o.titanc }
   append(argv, LINT)
   append(argv, { "-T", "browser", "--tree", ROOT .. "/src" })
   append(argv, provider_flags(o))
   append(argv, o.roots)
   run(argv, { env = titanc_env(o) })
   local exs = examples()
   if #exs > 0 then cmd_build(o) end   -- examples are linted against the current provider
   for _, ex in ipairs(exs) do
      argv = { o.titanc }
      append(argv, LINT)
      append(argv, { "-T", "browser", "--tree", ROOT .. "/examples/" .. ex })
      append(argv, example_modules(ex, o))
      run(argv, { env = consumer_env(o) })
   end
   io.write("lint-browser: clean\n")
end

local function test_executables(o)
   local list = {}
   if is_dir(ROOT .. "/tests") then
      list[#list + 1] = { exe = o.out .. "/cui-tests", env = nil, provider = true }
   end
   for _, ex in ipairs(examples()) do
      if is_dir(ROOT .. "/examples/" .. ex .. "/tests") then
         list[#list + 1] = { exe = o.out .. "/examples/" .. ex .. "-tests/run", env = consumer_env(o) }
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
      run(argv, { env = titanc_env(o) })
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

-- The window system tests and screenshots run on: the platform's own; for linux (all
-- three backends in one archive) $CUI_TEST_BACKEND, else x11 when xvfb-run is there,
-- else headless. nil: as they are (cocoa, win32: the desktop).
local function test_display(o)
   if o.platform == "linux" then
      local b = os.getenv("CUI_TEST_BACKEND")
      if b and b ~= "" then return b end
      return have("xvfb-run") and "x11" or "headless"
   end
   if o.platform == "x11" or o.platform == "wayland" or o.platform == "headless" then return o.platform end
   return nil
end

-- Runs argv where windows open on display d: "x11" under an Xvfb server of its own
-- (-noreset: one process opens and closes several X connections, and the server must
-- not reset when the last one leaves), "wayland" under a headless cage compositor of
-- its own (wlroots, software rendering), "headless" with no display at all. Each gets
-- an empty private XDG_RUNTIME_DIR and the other display variables unset, so the
-- result never depends on (or pops up on) the developer's desktop, whose
-- $XDG_RUNTIME_DIR/wayland-0 the linux archive would otherwise find.
-- CUI_USE_DISPLAY=1 runs on the desktop's display instead; d == nil runs argv as is.
-- env: extra NAME=value. Returns true when argv exited 0.
local function run_on_display(o, d, argv, env)
   if not d or WINDOWS or os.getenv("CUI_USE_DISPLAY") == "1" then
      return run(argv, { env = env, allow_fail = true })
   end
   if d == "x11" and not have("xvfb-run") then fail("X11 tests need xvfb-run (or CUI_USE_DISPLAY=1)") end
   if d == "wayland" and not have("cage") then
      fail("Wayland tests need cage, a headless wlroots compositor (or CUI_USE_DISPLAY=1)")
   end
   local xdg = (capture({ "mktemp", "-d", "/tmp/cui-xdg.XXXXXX" }) or ""):gsub("%s+$", "")
   if xdg == "" then fail("cannot make a runtime directory") end
   run({ "chmod", "700", xdg })
   local cmd = { "env", "-u", "DISPLAY", "-u", "WAYLAND_DISPLAY", "XDG_RUNTIME_DIR=" .. xdg }
   append(cmd, env or {})
   local ok
   if d == "wayland" then
      local status = xdg .. "/status"
      -- cage exports its own lazy XWayland DISPLAY into the child; unset it inside
      -- the child so Wayland tests never connect to XWayland (which crashes older
      -- wlroots/cage under pixman).
      append(cmd, { "WLR_BACKENDS=headless", "WLR_LIBINPUT_NO_DEVICES=1", "WLR_RENDERER=pixman",
                    "cage", "--", "sh", "-c", "unset DISPLAY; " .. cmdline(argv) .. "; echo $? > " .. quote(status) })
      run(cmd, { allow_fail = true })
      ok = (read_file(status) or ""):match("^%s*(%d+)") == "0"
   else
      if d == "x11" then append(cmd, { "xvfb-run", "-a", "-s", "-screen 0 1280x800x24 -noreset" }) end
      append(cmd, argv)
      ok = run(cmd, { allow_fail = true })
   end
   os.execute("rm -rf " .. quote(xdg))
   return ok
end

local function with_timeout(seconds, argv)
   if not WINDOWS and have("timeout") then
      local t = { "timeout", tostring(seconds) }
      return append(t, argv)
   end
   return argv
end

-- BN-1: the provider's offscreen suites on the browser target. Every tests/*_test.titan
-- except SOURCES.native_only_tests is copied (with tests/support) into a scratch tree
-- under the output, linked as one browser test image against the browser cui archive
-- and run in Node through the SDK's titan-browser-run.
local function cmd_browser_offscreen_test(o)
   if o.target ~= "browser" then fail("browser-offscreen-test needs --target browser") end
   cmd_build(o)
   local skip = {}
   for _, t in ipairs(SOURCES.native_only_tests) do skip[t .. ".titan"] = true end
   local base = o.out .. "/offscreen-tests"
   local tree = base .. "/tree"
   local copies = {}
   -- shared suites and browser variants (x_test.browser.titan); never native variants
   local function is_suite(f) return f:match("_test%.titan$") or f:match("_test%.browser%.titan$") end
   for _, f in ipairs(list_dir(ROOT .. "/tests", "%.titan$")) do
      if is_suite(f) and not skip[f] then copies["tests/" .. f] = true end
   end
   for _, f in ipairs(list_dir(ROOT .. "/tests/support", "%.titan$")) do copies["tests/support/" .. f] = true end
   mkdir_p(tree .. "/tests/support")
   for _, dir in ipairs({ "tests", "tests/support" }) do   -- a suite removed from tests/ goes too
      for _, f in ipairs(list_dir(tree .. "/" .. dir, "%.titan$")) do
         if not copies[dir .. "/" .. f] then os.remove(tree .. "/" .. dir .. "/" .. f) end
      end
   end
   local suites = 0
   for rel in pairs(copies) do
      local src = read_file(ROOT .. "/" .. rel) or fail("cannot read " .. rel)
      if read_file(tree .. "/" .. rel) ~= src then write_file(tree .. "/" .. rel, src) end
      if is_suite(rel) then suites = suites + 1 end
   end
   local image = base .. "/cui-tests.mjs"
   local argv = { o.titanc, "--incremental", "-j", tostring(o.jobs), "-T", "browser", "--test",
                  "--tree", ROOT .. "/src;" .. tree .. "/tests", "--test-dir", tree .. "/tests" }
   append(argv, provider_flags(o))
   append(argv, { "-X", o.archive, "-o", base .. "/out", "--exe", image })
   run(argv, { env = titanc_env(o) })
   local runner = sdk_root(o) .. "/lib/titan-browser/0.7/titan-browser-run"
   local run_argv = with_timeout(900, { runner, "--engine", "node", image })
   if #o.passthrough > 0 then append(run_argv, { "--" }); append(run_argv, o.passthrough) end
   run(run_argv)
   io.write(("browser-offscreen-test: %d suites passed in Node\n"):format(suites))
end

-- The window and waking tests once more on the bounded poll (N1, the macOS and Windows
-- loop), where the platform waits in the host's event loop by default.
local N1_PASS = { "-f", "^app_window_test%.", "-f", "^wake_test%.", "-f", "^backend_test%." }

local function cmd_test(o)
   cmd_tests(o)
   local display = test_display(o)
   local failed = 0
   for _, t in ipairs(test_executables(o)) do
      local argv = { t.exe }
      append(argv, o.passthrough)
      -- external watchdog: a stalled window wait fails instead of hanging
      if not run_on_display(o, display, with_timeout(300, argv), t.env) then failed = failed + 1 end
      if t.provider and #o.passthrough == 0 and o.platform ~= "cocoa" and o.platform ~= "win32" then
         io.write("test: the window and waking tests on the bounded poll (CUI_TEST_FORCE_N1=1)\n")
         if not run_on_display(o, display, with_timeout(300, append({ t.exe }, N1_PASS)), { "CUI_TEST_FORCE_N1=1" }) then
            failed = failed + 1
         end
      end
   end
   if failed > 0 then fail(failed .. " test run(s) failed") end
   io.write("test: passed\n")
end

-- The examples cmd_examples builds: --example NAME picks one.
local function selected_examples(o)
   if not o.example then return examples() end
   if not exists(ROOT .. "/examples/" .. o.example .. "/main.titan") then
      fail("--example " .. o.example .. ": no examples/" .. o.example .. "/main.titan")
   end
   return { o.example }
end

-- Each example's programs, dynamic; with --static (Unix) the --static programs too.
-- Titan's own tests cover --static linking, so the full static matrix is opt-in.
local function cmd_examples(o)
   if o.static and WINDOWS then fail("--static: Windows builds no --static programs") end
   cmd_build(o)
   local sys = system_flags(o)
   for _, ex in ipairs(selected_examples(o)) do
      local dir = ROOT .. "/examples/" .. ex
      for _, e in ipairs(example_entries(ex, o)) do
         local objs, exe = example_build(o, ex, e, false)
         run({ o.titanc, "--incremental", "-j", tostring(o.jobs), "--tree", dir, "-o", objs, "--exe", exe, e.module },
             { env = consumer_env(o) })
         if o.static then
            -- a static consumer: the provider's recorded --export-lib libraries are linked
            -- for it, so only search paths (pkg-config's -L) are passed, never -l
            objs, exe = example_build(o, ex, e, true)
            local argv = { o.titanc, "--incremental", "-j", tostring(o.jobs), "--static" }
            append(argv, sys.link)
            append(argv, { "--tree", dir, "-o", objs, "--exe", exe, e.module })
            run(argv, { env = consumer_env(o) })
         end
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

-- Every example's main program in its deterministic --snapshot mode (no live Tasks or
-- timers; examples that take no options ignore it), CUI_SCREENSHOT after 20 frames.
-- --static: the --static programs instead, into <out>/shots/static (not on Windows);
-- --example NAME: only that example.
local function cmd_screenshot(o)
   cmd_examples(o)
   local shots = o.out .. (o.static and "/shots/static" or "/shots")
   mkdir_p(shots)
   for _, ex in ipairs(selected_examples(o)) do
      local exe = o.out .. "/examples/" .. ex .. (o.static and "-static/" or "/") .. (WINDOWS and (ex .. ".exe") or ex)
      local png = abspath(shots .. "/" .. ex .. ".png")
      os.remove(png)
      local argv = { exe, "--snapshot" }
      if ex == "todo-cui" then
         local db = abspath(shots .. "/todo-cui.sqlite3")
         os.remove(db)
         append(argv, { "--db", db })
      end
      local env = consumer_env(o)
      append(env, { "CUI_SCREENSHOT=" .. png, "CUI_SCREENSHOT_FRAMES=20", "CUI_RENDERER=software" })
      if not run_on_display(o, test_display(o), with_timeout(60, argv), env) then fail("screenshot: " .. ex .. " failed") end
      local w, h = png_size(png)
      if not w or w == 0 or h == 0 then fail("no screenshot written for " .. ex .. " (" .. png .. ")") end
      io.write(("screenshot: %s (%dx%d)\n"):format(png, w, h))
   end
end

-- The documentation site's gallery, site/public/shots/<example>.webp: the screenshots
-- above as lossless WebP (cwebp from libwebp, else ImageMagick), at most 2 MB together.
local SITE_SHOTS_LIMIT = 2 * 1024 * 1024

local function cmd_site_shots(o)
   local encoder = have("cwebp") and "cwebp" or have("magick") and "magick"
      or fail("site-shots needs cwebp (libwebp) or ImageMagick's magick")
   cmd_screenshot(o)
   local dir = ROOT .. "/site/public/shots"
   mkdir_p(dir)
   local keep, total = {}, 0
   for _, ex in ipairs(examples()) do
      local png, webp = o.out .. "/shots/" .. ex .. ".png", dir .. "/" .. ex .. ".webp"
      os.remove(webp)
      if encoder == "cwebp" then
         run({ "cwebp", "-quiet", "-lossless", "-z", "9", "-metadata", "none", png, "-o", webp })
      else
         run({ "magick", png, "-strip", "-define", "webp:lossless=true", "-define", "webp:method=6", webp })
      end
      local bytes = #(read_file(webp) or fail("no " .. webp .. " written"))
      keep[ex .. ".webp"] = true
      total = total + bytes
      io.write(("site-shots: %s (%d bytes)\n"):format(webp, bytes))
   end
   for _, f in ipairs(list_dir(dir, "%.webp$")) do   -- an example removed takes its shot along
      if not keep[f] then os.remove(dir .. "/" .. f) end
   end
   if total > SITE_SHOTS_LIMIT then
      fail(("site-shots: %d bytes in %s, over the %d-byte budget"):format(total, dir, SITE_SHOTS_LIMIT))
   end
   io.write(("site-shots: %d bytes in %s\n"):format(total, dir))
end

---------------------------------------------------------------------------
-- C tests (tests/c) and CUI's own suite
---------------------------------------------------------------------------

-- titanc linker arguments as a C compiler takes them.
local function cc_link_words(args)
   local t, i = {}, 1
   while i <= #args do
      local a = args[i]
      if a == "-l" or a == "-L" then t[#t + 1] = a .. args[i + 1]; i = i + 1
      else t[#t + 1] = (a:gsub("^%-%-ldflag=", "")) end
      i = i + 1
   end
   return t
end

local SANITIZE = { "-fsanitize=address,undefined", "-fno-sanitize-recover=undefined", "-fno-omit-frame-pointer" }

-- libwayland's read calls, which the Wayland test counts through the linker's --wrap
local WAYLAND_WRAPS = { "wl_display_prepare_read", "wl_display_read_events", "wl_display_cancel_read", "wl_display_flush" }

-- tests/c on CUI_PLATFORM=linux: the waking tests on each backend, and design §6.5's
-- B cases of choosing one (backend_test.c says what each mode checks). display: where
-- it runs (run_on_display); env: on top of that; needs: the backend the case needs in
-- the archive; x11: the test opens a second X connection itself (-lX11); hide_wayland:
-- libwayland-client, -cursor and libxkbcommon are made unloadable for the test.
local LINUX_C_CASES = {
   { id = "W/headless", test = "wake_test", display = "headless" },
   { id = "W/x11", test = "wake_test", display = "x11", needs = "x11", x11 = true },
   { id = "W/wayland", test = "wake_test", display = "wayland", needs = "wayland" },
   { id = "B1", test = "backend_test", args = { "expect", "x11" }, display = "x11", needs = "x11" },
   { id = "B2", test = "backend_test", args = { "expect", "wayland" }, display = "wayland", needs = "wayland" },
   { id = "B3", test = "backend_test", args = { "expect", "x11", "50" }, display = "x11", needs = "x11",
     env = { "WAYLAND_DISPLAY=missing" } },
   { id = "B4", test = "backend_test", args = { "refuse", "wayland", "wayland" }, display = "headless" },
   { id = "B4/x11", test = "backend_test", args = { "refuse", "x11", "x11" }, display = "headless" },
   { id = "B5", test = "backend_test", args = { "expect", "headless" }, display = "headless" },
   { id = "B6", test = "backend_test", args = { "theme" }, display = "x11", needs = "x11",
     env = { "WAYLAND_DISPLAY=missing", "GTK_THEME=Adwaita:dark" } },
   { id = "B7", test = "backend_test", args = { "expect", "x11", "0", "cannot load libwayland-client.so.0" },
     display = "x11", needs = "wayland", env = { "WAYLAND_DISPLAY=wayland-0" }, hide_wayland = true },
}
local HIDDEN_WAYLAND = { "libwayland-client.so.0", "libwayland-cursor.so.0", "libxkbcommon.so.0" }

-- B7's host without Wayland's libraries: a user and mount namespace (unshare -r -m)
-- with /dev/null bound over each, where the loader would find them. Where namespaces
-- are not allowed, the test's own dlopen refuses them (CUI_TEST_DLOPEN_DENY; the test
-- is linked with --wrap=dlopen). Returns argv and env.
local function hide_wayland(argv, env)
   if have("unshare") and os.execute("unshare -r -m true >/dev/null 2>&1") == true then
      local binds = {}
      local dirs = {}
      for d in (os.getenv("LD_LIBRARY_PATH") or ""):gmatch("[^:]+") do dirs[#dirs + 1] = d end
      append(dirs, { "/usr/lib64", "/lib64", "/usr/lib", "/lib", "/usr/local/lib",
                     "/usr/lib/x86_64-linux-gnu", "/lib/x86_64-linux-gnu", "/usr/lib/aarch64-linux-gnu" })
      local seen = {}
      for _, lib in ipairs(HIDDEN_WAYLAND) do
         for _, d in ipairs(dirs) do
            local real = exists(d .. "/" .. lib) and (capture({ "readlink", "-f", d .. "/" .. lib }) or ""):gsub("%s+$", "")
            if real and real ~= "" and not seen[real] then
               seen[real] = true
               binds[#binds + 1] = "mount --bind /dev/null " .. quote(real) .. " &&"
            end
         end
      end
      io.write("c-test: B7 hides ", #binds, " library file(s) in a mount namespace\n")
      return { "unshare", "-r", "-m", "sh", "-c", table.concat(binds, " ") .. " exec " .. cmdline(argv) }, env
   end
   io.write("c-test: B7 without namespaces: the test's dlopen refuses the libraries (CUI_TEST_DLOPEN_DENY)\n")
   return argv, append(append({}, env or {}), { "CUI_TEST_DLOPEN_DENY=" .. table.concat(HIDDEN_WAYLAND, ",") })
end

-- tests/c/*_test.c against libcui-<platform>: on a single-backend platform each test
-- once, on its display; on linux, LINUX_C_CASES. With CUI_ASAN=1, CUI and the tests are
-- built with AddressSanitizer and UBSan (CC, default clang, for the archive too), in
-- <out>/c-test-asan.
local function cmd_c_test(o)
   if not SOURCES.platforms[o.platform] or not (o.os == "linux" or o.os == "bsd") then
      io.write("c-test: no C tests for ", o.platform, " on ", o.os, "\n")
      return
   end
   local asan = os.getenv("CUI_ASAN") == "1"
   local cc_raw = os.getenv("CC") or (asan and have("clang") and "clang") or "cc"
   local cc = compiler_argv(cc_raw, "cc")
   if asan then
      o.out = o.out .. "/c-test-asan"
      o.extra_cflags = SANITIZE
      o.titanc_env = append(append({}, o.titanc_env or {}), { "CC=" .. cc_raw })
   end
   local archive = cmd_libcui(o)
   local sys = system_flags(o)
   local bin = o.out .. "/c-tests"
   mkdir_p(bin)
   local multi = SOURCES.platforms[o.platform].backends ~= nil
   local built = {}
   local function build(test, x11)
      local key = test .. (x11 and "-x11" or "")
      if built[key] then return built[key] end
      local exe = bin .. "/" .. key
      local argv = append(append({}, cc), { "-std=gnu99", "-g", "-O1", "-Wall", "-Wextra", "-o", exe, "-I", ROOT .. "/vendor/cui/include" })
      if not multi then argv[#argv + 1] = "-DCUI_TEST_" .. o.platform:upper() end
      if x11 then argv[#argv + 1] = "-DCUI_TEST_X11" end
      if asan then append(argv, SANITIZE) end
      append(argv, sys.raw_cflags)
      append(argv, { ROOT .. "/tests/c/" .. test .. ".c", archive })
      if o.platform == "wayland" then
         for _, f in ipairs(WAYLAND_WRAPS) do argv[#argv + 1] = "-Wl,--wrap=" .. f end
      end
      if test == "backend_test" then argv[#argv + 1] = "-Wl,--wrap=dlopen" end
      append(argv, cc_link_words(sys.libs))
      if x11 and multi then append(argv, split_words(pkg_config({ "--libs", "x11" }) or "-lX11")) end
      run(argv)
      built[key] = exe
      return exe
   end
   local cases = {}
   if multi then
      local have_backend = { headless = true }
      for _, name in ipairs(sys.backend_names) do have_backend[name] = true end
      for _, c in ipairs(LINUX_C_CASES) do
         if not c.needs or have_backend[c.needs] then cases[#cases + 1] = c
         else io.write("c-test: ", c.id, " skipped: no ", c.needs, " backend in this build\n") end
      end
   else
      for _, src in ipairs(list_dir(ROOT .. "/tests/c", "_test%.c$")) do
         local test = src:gsub("%.c$", "")
         if test ~= "backend_test" then   -- (choosing a backend: linux only)
            cases[#cases + 1] = { id = test, test = test, display = test_display(o) }
         end
      end
   end
   local failed = 0
   local sanitizer_env = asan and {
      "ASAN_OPTIONS=detect_leaks=1:abort_on_error=0",
      "LSAN_OPTIONS=suppressions=" .. ROOT .. "/tests/c/lsan.supp",
      "UBSAN_OPTIONS=print_stacktrace=1",
   } or {}
   for _, c in ipairs(cases) do
      local argv = { build(c.test, c.x11) }
      append(argv, c.args or {})
      local env = append(append({}, sanitizer_env), c.env or {})
      if c.hide_wayland then argv, env = hide_wayland(argv, env) end
      io.write("c-test: ", c.id, " (", c.test, " ", table.concat(c.args or {}, " "), ") on ", c.display or "the desktop", "\n")
      if not run_on_display(o, c.display, with_timeout(180, argv), env) then
         io.stderr:write("c-test: ", c.id, " failed\n")
         failed = failed + 1
      end
   end
   if failed > 0 then fail(("c-test: %d of %d failed"):format(failed, #cases)) end
   io.write(("c-test: %d passed (%s%s)\n"):format(#cases, o.platform, asan and ", ASan+UBSan" or ""))
end

-- CUI's own suite (vendor/cui/tests) on the patched sources, built with CMake for
-- this platform: a maintainer gate, as building titan-cui needs no CMake.
-- cui_test_maximize is left out: it needs a window manager, and fails the same way
-- on the unpatched sources under Xvfb or headless. Under cage, cui_test_window_state is
-- left out too: cage keeps every window maximized, and the unpatched Wayland build
-- fails it the same way.
local function cmd_vendor_test(o)
   if not have("cmake") or not have("ctest") then fail("vendor-test needs cmake and ctest") end
   local dir = o.out .. "/vendor-test"
   local cfg = { "cmake", "-S", ROOT .. "/vendor/cui", "-B", dir, "-DCUI_PLATFORM=" .. o.platform,
                 "-DCUI_BUILD_EXAMPLES=OFF", "-DCMAKE_BUILD_TYPE=Release" }
   if have("ninja") then append(cfg, { "-G", "Ninja" }) end
   local extra = assert(shell_words(os.getenv("CUI_CMAKE_ARGS") or ""))   -- e.g. -DCMAKE_PREFIX_PATH=...
   append(cfg, extra)
   run(cfg)
   run({ "cmake", "--build", dir, "--parallel", tostring(o.jobs) })
   local display = test_display(o)
   local skip = display == "wayland" and "^(cui_test_maximize|cui_test_window_state)$" or "^cui_test_maximize$"
   local ok = run_on_display(o, display, with_timeout(900, { "ctest", "--test-dir", dir, "-j", tostring(o.jobs),
      "--output-on-failure", "-E", skip }))
   if not ok then fail("vendor-test: CUI's suite failed") end
   io.write("vendor-test: passed (", o.platform, display and (" on " .. display) or "", ")\n")
end

---------------------------------------------------------------------------
-- audit-linux: nothing built on the linux archive refers to a window system's library
---------------------------------------------------------------------------

local WINDOW_SYMBOL = { "^X", "^_X", "^wl_", "^xkb_", "^egl", "^glX" }
local function window_symbol(name)
   for _, p in ipairs(WINDOW_SYMBOL) do if name:match(p) then return true end end
   return false
end

-- Where the loader finds soname (ldconfig's cache, then the usual directories), or nil.
local function system_library(soname)
   local cache = capture({ "/sbin/ldconfig", "-p" }, { allow_fail = true, quiet_stderr = true }) or ""
   for line in cache:gmatch("[^\n]+") do
      local name, path = line:match("^%s*(%S+)%s.*=>%s*(%S+)%s*$")
      if name == soname and (line:find("x86%-64", 1) or line:find("AArch64", 1) or not line:find("%(libc6%)")) then
         return path
      end
   end
   for _, d in ipairs({ "/usr/lib64", "/lib64", "/usr/lib/x86_64-linux-gnu", "/usr/lib/aarch64-linux-gnu", "/usr/lib", "/lib" }) do
      if exists(d .. "/" .. soname) then return d .. "/" .. soname end
   end
   return nil
end

-- The global symbols `path` defines (nm -D for a shared library, nm for an archive),
-- added to `into`; symbol versions dropped.
local function defined_symbols(path, into, dynamic)
   local argv = { "nm", "--defined-only", "-P" }
   if dynamic then argv[#argv + 1] = "-D" end
   argv[#argv + 1] = path
   for line in (capture(argv, { quiet_stderr = true }) or ""):gmatch("[^\n]+") do
      local name, kind = line:match("^(%S+)%s+(%a)%s")
      if name and kind ~= "U" then into[(name:gsub("@.*$", ""))] = true end
   end
   return into
end

local function needed(path)
   local set = {}
   for lib in (capture({ "readelf", "-d", path }) or ""):gmatch("%(NEEDED%)[^%[]*%[([^%]]+)%]") do set[lib] = true end
   return set
end

local function sorted_keys(t)
   local list = {}
   for k in pairs(t) do list[#list + 1] = k end
   table.sort(list)
   return list
end

-- The dlopen tables of cui_dynsym_<lib>.h: { soname, functions } per X-macro list,
-- the soname from the comment above it.
local function dynsym_tables(header)
   local text = read_file(header) or fail("cannot read " .. header)
   local tables, current, prev = {}, nil, ""
   for line in text:gmatch("[^\n]*") do
      if current then
         for name in line:gmatch("X%(([%w_]+)%)") do current.functions[#current.functions + 1] = name end
         if not line:match("\\%s*$") then current = nil end
      elseif line:match("^#define CUI__DYN_[%w_]+%(X%)") then
         current = { soname = prev:match("/%*%s*(lib[%w%-%._]+%.so%.%d+)") or fail("no soname above " .. line), functions = {} }
         tables[#tables + 1] = current
         if not line:match("\\%s*$") then current = nil end
      end
      prev = line
   end
   return tables
end

-- design §6.4 and the binding addendum §7:
--  1. Every undefined symbol of every object in libcui-linux.a is defined by another
--     of its objects (CUI, the generated protocol code, the renamed core interfaces) or
--     by the C library, libm, libdl, libpthread or the compiler runtime. A window
--     system's function there was called around the dlopen tables; a core protocol
--     object (wl_*_interface) is OS data, of which there must be none.
--  2. Each dlopen table lists exactly the window-system functions its backend calls
--     (the undefined ones of the backend compiled alone, as a single-backend build has
--     it), and the system's copy of the library defines every one.
--  3. The provider and one representative example (hello-cui), dynamic and --static,
--     linked: no window-system symbol is undefined, and each needs no library the same
--     artifact built for the headless platform does not (the same Titan code and SDK:
--     the matching dependency class), except libdl, libm and libpthread. Other examples
--     already built dynamically get the undefined-symbol check only (nothing is rebuilt
--     for them).
--  4. B8: the --static hello-cui, linked with no -l, opens its window on X11 (Xvfb),
--     Wayland (cage) and headless, each asked for by name.
local function cmd_audit_linux(o)
   if o.platform ~= "linux" then fail("audit-linux audits the linux platform (CUI_PLATFORM=linux)") end
   for _, tool in ipairs({ "nm", "readelf" }) do
      if not have(tool) then fail("audit-linux needs " .. tool .. " (binutils)") end
   end
   local AUDITED = "hello-cui"
   o.example, o.static = AUDITED, true
   cmd_examples(o)   -- (the archive and the provider first)
   local sys = system_flags(o)
   local problems = {}
   local function problem(fmt, ...) problems[#problems + 1] = fmt:format(...) end

   -- 1. the archive's objects
   local cc = compiler_argv(os.getenv("CC"), "cc")
   local allowed = {}
   for _, lib in ipairs({ "libc.so.6", "libm.so.6", "libdl.so.2", "libpthread.so.0", "libgcc_s.so.1",
                          "ld-linux-x86-64.so.2", "ld-linux-aarch64.so.1" }) do
      local path = system_library(lib)
      if path then defined_symbols(path, allowed, true) end
   end
   local libgcc = (capture(append(append({}, cc), { "-print-libgcc-file-name" }), { allow_fail = true }) or ""):gsub("%s+$", "")
   if libgcc ~= "" and exists(libgcc) then defined_symbols(libgcc, allowed, false) end
   local inside = defined_symbols(o.archive, {}, false)
   local undefined, objects = {}, 0
   for line in (capture({ "nm", "-A", "-P", "-u", o.archive }, { quiet_stderr = true }) or ""):gmatch("[^\n]+") do
      local member, name, kind = line:match("%[([^%]]+)%]:%s+(%S+)%s+(%a)")
      if member then
         undefined[name] = undefined[name] or {}
         undefined[name][member] = kind
      end
   end
   for line in (capture({ "ar", "t", o.archive }) or ""):gmatch("[^\n]+") do objects = objects + 1 end
   -- (the static linker defines these for position-independent code)
   local LINKER_DEFINED = { _GLOBAL_OFFSET_TABLE_ = true, _DYNAMIC = true, __dso_handle = true, __ehdr_start = true }
   local counts = { inside = 0, system = 0 }
   for _, name in ipairs(sorted_keys(undefined)) do
      local where = table.concat(sorted_keys(undefined[name]), " ")
      if inside[name] then counts.inside = counts.inside + 1
      elseif name:match("^wl_[%w_]+_interface$") then problem("OS data %s, used by %s (must be zero)", name, where)
      elseif window_symbol(name) then problem("window-system function %s, called around the dlopen tables by %s", name, where)
      elseif allowed[name] then counts.system = counts.system + 1
      elseif LINKER_DEFINED[name] then counts.system = counts.system + 1
      else
         local weak = true
         for _, kind in pairs(undefined[name]) do weak = weak and (kind == "w" or kind == "v") end
         if not weak then problem("%s, used by %s, is defined nowhere allowed", name, where) end
      end
   end
   io.write(("audit-linux: %s: %d objects; %d symbols resolved inside, %d by libc/libm/libdl/libpthread/libgcc\n")
      :format(o.archive, objects, counts.inside, counts.system))

   -- 2. the dlopen tables against the calls and the libraries
   local vend = ROOT .. "/vendor/cui"
   local tmp = o.out .. "/audit"
   mkdir_p(tmp)
   for _, e in ipairs(sys.backends or {}) do
      local b = e.backend
      local obj = tmp .. "/" .. b.name .. "-alone.o"
      local argv = append(append({}, cc), { "-c", "-std=gnu99", "-w", "-I", vend .. "/include", "-I", vend .. "/src", "-I", vend .. "/src/platform" })
      if b.wayland_protocols then append(argv, { "-I", o.out .. "/wayland" }) end
      append(argv, split_words(pkg_config({ "--cflags", table.unpack(split_words(b.pkg_config)) }) or os.getenv("CUI_LINUX_CFLAGS") or ""))
      append(argv, { "-o", obj, vend .. "/" .. b.sources[1] })
      run(argv)
      local calls = {}
      for line in (capture({ "nm", "-P", "-u", obj }) or ""):gmatch("[^\n]+") do
         local name = line:match("^(%S+)")
         if name and window_symbol(name) and not name:match("_interface$") then calls[name] = true end
      end
      local header = vend .. "/src/platform/cui_dynsym_" .. b.name .. ".h"
      local listed = {}
      for _, t in ipairs(dynsym_tables(header)) do
         local path = system_library(t.soname)
         local defs = path and defined_symbols(path, {}, true)
         if not path then io.write("audit-linux: ", t.soname, " is not installed here: its functions are not checked against it\n") end
         for _, f in ipairs(t.functions) do
            listed[f] = true
            if defs and not defs[f] then problem("%s lists %s, which %s (%s) does not define", header:match("[^/]+$"), f, t.soname, path) end
         end
         io.write(("audit-linux: %s: %d functions%s\n"):format(t.soname, #t.functions, path and (" in " .. path) or ""))
      end
      for _, f in ipairs(sorted_keys(calls)) do
         if not listed[f] then problem("the %s backend calls %s, which no table in %s lists", b.name, f, header:match("[^/]+$")) end
      end
      for _, f in ipairs(sorted_keys(listed)) do
         if not calls[f] then problem("%s lists %s, which the %s backend never calls", header:match("[^/]+$"), f, b.name) end
      end
   end

   -- 3. the linked artifacts against the same ones built for headless
   local base = o.output and (o.out .. "-headless") or (o.root .. "/headless-" .. o.profile)
   io.write("audit-linux: the headless baseline in ", base, "\n")
   run({ LUA_INTERPRETER, ROOT .. "/scripts/build_cui.lua", "examples", "--platform", "headless", "--titanc", o.titanc,
         "--jobs", tostring(o.jobs), "--example", AUDITED, "--static", "--output", base }, { env = titanc_env(o) })
   local system_extra = { ["libdl.so.2"] = true, ["libm.so.6"] = true, ["libpthread.so.0"] = true }
   local function window_symbols(label, path)
      for line in (capture({ "nm", "-D", "-P", "--undefined-only", path }, { quiet_stderr = true }) or ""):gmatch("[^\n]+") do
         local name = line:match("^(%S+)")
         if name and window_symbol((name:gsub("@.*$", ""))) then problem("%s needs the window-system symbol %s", label, name) end
      end
   end
   local artifacts = {
      { "cui.so", o.out .. "/cui.so", base .. "/cui.so" },
      { AUDITED, o.out .. "/examples/" .. AUDITED .. "/" .. AUDITED, base .. "/examples/" .. AUDITED .. "/" .. AUDITED },
      { AUDITED .. " --static", o.out .. "/examples/" .. AUDITED .. "-static/" .. AUDITED,
        base .. "/examples/" .. AUDITED .. "-static/" .. AUDITED },
   }
   for _, a in ipairs(artifacts) do
      local label, path, baseline = a[1], a[2], a[3]
      window_symbols(label, path)
      local mine, theirs = needed(path), needed(baseline)
      local extra = {}
      for lib in pairs(mine) do
         if not theirs[lib] and not system_extra[lib] then extra[#extra + 1] = lib end
      end
      table.sort(extra)
      if #extra > 0 then problem("%s needs %s, which the headless build does not", label, table.concat(extra, ", ")) end
      io.write(("audit-linux: %s: NEEDED %s\n"):format(label, table.concat(sorted_keys(mine), " ")))
   end
   for _, ex in ipairs(examples()) do
      local path = o.out .. "/examples/" .. ex .. "/" .. ex
      if ex ~= AUDITED and exists(path) then
         window_symbols(ex, path)
         io.write("audit-linux: ", ex, " (already built): checked for undefined window-system symbols\n")
      end
   end

   -- 4. B8: one --static program on each backend
   local static = o.out .. "/examples/hello-cui-static/hello-cui"
   for _, d in ipairs(sys.backend_names) do
      local runner = (d == "x11" and "xvfb-run") or (d == "wayland" and "cage") or nil
      if runner and not have(runner) and os.getenv("CUI_USE_DISPLAY") ~= "1" then
         io.write("audit-linux: B8 on ", d, " skipped: ", runner, " is not installed\n")
      else
         local png = abspath(tmp .. "/b8-" .. d .. ".png")
         os.remove(png)
         local ok = run_on_display(o, d, with_timeout(60, { static }),
            { "CUI_BACKEND=" .. d, "CUI_SCREENSHOT=" .. png, "CUI_SCREENSHOT_FRAMES=5", "CUI_RENDERER=software" })
         local w, h = png_size(png)
         if not ok or not w then problem("B8: the --static hello-cui did not draw on %s", d)
         else io.write(("audit-linux: B8 the --static hello-cui on %s: %dx%d screenshot\n"):format(d, w, h)) end
      end
   end

   if #problems > 0 then fail("audit-linux:\n  " .. table.concat(problems, "\n  ")) end
   io.write("audit-linux: passed (", table.concat(sys.backend_names, ", "), ")\n")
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
   -- The backend branches of the source selection (from the shared app sources to the
   -- unknown-platform error): each `if`/`elseif(CUI_BACKEND STREQUAL "<name>")` at the
   -- branch level collects every source appended below it, nested ifs included.
   local backends = {}
   local block = cm:match("list%(APPEND CUI_CORE_SOURCES src/platform/cui_app%.c[^\n]*\n(.-)\n[^\n]*message%(FATAL_ERROR \"Unknown CUI_PLATFORM")
      or fail("the backend source selection was not found in vendor/cui/CMakeLists.txt")
   local level, current
   for line in block:gmatch("[^\n]+") do
      local indent, name = line:match('^(%s*)e?l?s?e?if%(CUI_BACKEND STREQUAL "(%w+)"%)')
      level = level or (indent and #indent)
      if name and #indent == level then
         current = name
         backends[name] = {}
      elseif line:match("^%s*else%(%)") and #line:match("^%s*") == level then
         current = nil
      elseif current then
         for list in line:gmatch("list%(APPEND CUI_CORE_SOURCES ([^%)]*)%)") do
            for s in list:gmatch("(src/platform/[%w_]+%.[cm])") do append(backends[current], { s }) end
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
      for _, b in ipairs(p.backends or {}) do append(mine, b.sources) end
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

---------------------------------------------------------------------------
-- Staging: what the rocks install
---------------------------------------------------------------------------

local function copy_file(src, dst)
   write_file(dst, read_file(src) or fail("cannot read " .. src))
end

-- The license texts of what every payload embeds: CUI, its fonts and icons, the
-- Unicode data and the stb libraries.
local LICENSES = {
   { "CUI-LICENSE.txt", "LICENSE" },
   { "LICENSE-Inter.txt", "assets/fonts/LICENSE-Inter.txt" },
   { "LICENSE-Geist.txt", "assets/fonts/LICENSE-Geist.txt" },
   { "LICENSE-Lucide.txt", "assets/fonts/LICENSE-Lucide.txt" },
   { "LICENSE-Unicode.txt", "third_party/LICENSE-Unicode.txt" },
}

-- The four stb headers end with the same license text; stb_truetype.h's copy.
local function stb_license()
   local h = read_file(ROOT .. "/vendor/cui/third_party/stb_truetype.h") or fail("vendor/cui/third_party/stb_truetype.h is missing")
   local text = h:match("\n(This software is available under 2 licenses.-)\n%-+\n%*/")
      or fail("no license text at the end of vendor/cui/third_party/stb_truetype.h")
   return "stb_truetype, stb_image, stb_image_write and stb_rect_pack (Sean Barrett), which CUI\n"
      .. "embeds, each end with this license text:\n\n" .. text .. "\n"
end

-- THIRD_PARTY_NOTICES.md for an installed payload: the license paths name the
-- copies under licenses/ next to it.
local function payload_notices()
   local s = read_file(ROOT .. "/THIRD_PARTY_NOTICES.md") or fail("THIRD_PARTY_NOTICES.md is missing")
   for _, l in ipairs(LICENSES) do
      local to = "`licenses/" .. l[1] .. "`"
      s = s:gsub("`vendor/cui/" .. l[2]:gsub("%p", "%%%0") .. "`", to)
      if l[2] ~= "LICENSE" then s = s:gsub("`" .. l[2]:gsub("%p", "%%%0") .. "`", to) end   -- (paths relative to vendor/cui/)
   end
   local note = "> This copy is installed with the `cui` provider. The license texts it names are in\n"
      .. "> `licenses/` next to it, the stb license in `licenses/LICENSE-stb.txt`; other paths are\n"
      .. "> in the titan-cui source tree.\n\n"
   return (s:gsub("\n\n", "\n\n" .. note, 1))
end

-- licenses/, LICENSE (titan-cui's) and THIRD_PARTY_NOTICES.md into dir; the
-- relative paths written.
local function stage_licenses(dir)
   mkdir_p(dir .. "/licenses")
   local written = { "LICENSE", "THIRD_PARTY_NOTICES.md", "licenses/LICENSE-stb.txt" }
   for _, l in ipairs(LICENSES) do
      copy_file(ROOT .. "/vendor/cui/" .. l[2], dir .. "/licenses/" .. l[1])
      written[#written + 1] = "licenses/" .. l[1]
   end
   write_file(dir .. "/licenses/LICENSE-stb.txt", stb_license())
   copy_file(ROOT .. "/LICENSE", dir .. "/LICENSE")
   write_file(dir .. "/THIRD_PARTY_NOTICES.md", payload_notices())
   return written
end

-- The native rock: the provider into <to>/dist/modules (titan-install publishes
-- it), the license texts into the rock's own directory.
local function cmd_stage(o)
   local from, to = o.from or fail("stage needs --from DIR"), o.to or fail("stage needs --to DIR")
   mkdir_p(to .. "/dist/modules")
   for _, f in ipairs(WINDOWS and { "cui.dll" } or { "cui.so", "cui.a" }) do
      copy_file(from .. "/" .. f, to .. "/dist/modules/" .. f)
   end
   stage_licenses(to)
   io.write("stage: ", to, "/dist/modules (", WINDOWS and "cui.dll" or "cui.so, cui.a", ") and ", to, "/licenses\n")
end

-- The members of an ar archive (GNU, BSD or SysV layout), in order: { name, size,
-- offset, bytes }, offset being where the member's data starts in bytes (the whole
-- archive), after a BSD #1/ name. Symbol tables and the GNU long-name table are left out.
local function ar_members(path)
   local s = read_file(path) or fail("cannot read " .. path)
   if s:sub(1, 8) ~= "!<arch>\n" then fail(path .. " is not an ar archive") end
   local pos, list, longnames = 9, {}, ""
   while pos + 59 <= #s do
      local header = s:sub(pos, pos + 59)
      local size = tonumber((header:sub(49, 58):gsub("%s+$", "")))
      if not size or header:sub(59, 60) ~= "`\n" then fail(("%s: bad member header at byte %d"):format(path, pos - 1)) end
      local name, data = header:sub(1, 16):gsub("%s+$", ""), pos + 60
      local skip = 0
      if name == "//" then
         longnames = s:sub(data, data + size - 1)
         name = nil
      elseif name == "/" or name == "/SYM64/" or name:match("^__%.SYMDEF") then
         name = nil
      elseif name:match("^#1/%d+$") then   -- BSD: the name is the start of the data
         skip = tonumber(name:sub(4))
         name = s:sub(data, data + skip - 1):gsub("%z+$", "")
      elseif name:match("^/%d+$") then     -- GNU: an offset into the long-name table
         name = (longnames:sub(tonumber(name:sub(2)) + 1):match("^([^\n]*)"):gsub("/$", ""))
      else
         name = name:gsub("/$", "")
      end
      if name then list[#list + 1] = { name = name, size = size - skip, offset = data + skip, bytes = s } end
      pos = data + size + size % 2
   end
   return list
end

-- Structural check of a browser provider archive: an ar archive whose every
-- member is WebAssembly version 1, and at least one. (The protocol check is a
-- consumer linking and running it.) Returns the number of members.
check_browser_archive = function(path)
   if not exists(path) then fail("no browser provider " .. path) end
   local members = ar_members(path)
   for _, m in ipairs(members) do
      if m.bytes:sub(m.offset, m.offset + 7) ~= "\0asm\1\0\0\0" then
         fail(("%s: member %s is not WebAssembly version 1"):format(path, m.name))
      end
   end
   if #members == 0 then fail(path .. " has no members") end
   return #members
end

-- titan-install's rules for a module rock's browser files (scripts/titan_install.lua):
-- below dist/browser/, an archive named for its module, every other file inside a
-- package directory with an asset extension or a license/notice name, and no
-- top-level name the SDK reserves.
local BROWSER_ASSET_SUFFIXES = { ".mjs", ".js", ".json", ".d.ts", ".map", ".txt", ".md", ".wasm" }

local function check_browser_asset(rel)
   local low = rel:lower()
   local first, base = low:match("^[^/]+"), low:match("[^/]+$")
   if first:match("^titan") or first:match("^libtitan") or first:match("^_titan") then fail("reserved browser SDK path: " .. rel) end
   if base:match("%.a$") then return end
   if base == low then fail("browser asset outside a package directory: " .. rel) end
   local ok = base == "license" or base == "notice" or base:match("^license%.[%w_-]+$") or base:match("^notice%.[%w_-]+$")
   for _, suffix in ipairs(BROWSER_ASSET_SUFFIXES) do ok = ok or (#base > #suffix and base:sub(-#suffix) == suffix) end
   if not ok then fail("browser asset type titan-install refuses: " .. rel) end
end

-- The browser rock: cui.a (from <from>/provider, where build --target browser
-- puts it) into <to> (dist/browser), the bindings modules and the license texts
-- into <to>/cui/.
local function cmd_stage_browser(o)
   local from, to = o.from or fail("stage-browser needs --from DIR"), o.to or fail("stage-browser needs --to DIR")
   local archive = from .. "/provider/cui.a"
   local members = check_browser_archive(archive)
   mkdir_p(to .. "/cui")
   copy_file(archive, to .. "/cui.a")
   local staged = { "cui.a" }
   for _, name in ipairs(SOURCES.browser_bindings) do
      local src = ROOT .. "/gen/browser/" .. name
      if not exists(src) then fail("gen/browser/" .. name .. " is missing (tools/gen_bindings_js.lua)") end
      copy_file(src, to .. "/cui/" .. name)
      staged[#staged + 1] = "cui/" .. name
   end
   for _, rel in ipairs(stage_licenses(to .. "/cui")) do staged[#staged + 1] = "cui/" .. rel end
   for _, rel in ipairs(staged) do check_browser_asset(rel) end
   io.write(("stage-browser: %s/cui.a (%d WebAssembly members) and %d files in %s/cui\n"):format(to, members, #staged - 1, to))
end

-- The examples as browser pages, laid out as a host deploys them: <out>/www/<example>/
-- holds each program's image (<program>.mjs, .wasm and the companions titanc writes
-- beside it), every file of examples/web/<example>/ and cui/*.bindings.mjs, the
-- generated modules a page composes. Images link against the browser provider exactly
-- as an outside consumer of the titan-cui-browser rock does.
local PAGES_MANIFEST = ".browser-examples-pages"   -- the page files copied last time

local function cmd_browser_examples(o)
   if o.target ~= "browser" then fail("browser-examples needs --target browser") end
   cmd_build(o)
   local www = o.out .. "/www"
   local exs, wanted = examples(), {}
   for _, ex in ipairs(exs) do wanted[ex] = true end
   for _, name in ipairs(list_dir(www)) do   -- an example removed takes its directory along
      if not wanted[name] and is_dir(www .. "/" .. name) then remove_tree(www .. "/" .. name) end
   end
   local pages_total = 0
   for _, ex in ipairs(exs) do
      local dir, site = ROOT .. "/examples/" .. ex, www .. "/" .. ex
      mkdir_p(site .. "/cui")
      for _, e in ipairs(example_entries(ex, o)) do
         local objs = o.out .. "/examples/" .. ex .. (e.module == "main" and "" or ("-entry-" .. e.module))
         run({ o.titanc, "--incremental", "-j", tostring(o.jobs), "-T", "browser", "--tree", dir,
               "-o", objs, "--exe", site .. "/" .. e.exe .. ".mjs", e.module }, { env = consumer_env(o) })
      end
      local bindings = {}
      for _, name in ipairs(SOURCES.browser_bindings) do
         copy_file(ROOT .. "/gen/browser/" .. name, site .. "/cui/" .. name)
         bindings[name] = true
      end
      for _, f in ipairs(list_dir(site .. "/cui")) do
         if not bindings[f] then os.remove(site .. "/cui/" .. f) end
      end
      for f in (read_file(site .. "/" .. PAGES_MANIFEST) or ""):gmatch("[^\n]+") do os.remove(site .. "/" .. f) end
      local pages, web = {}, ROOT .. "/examples/web/" .. ex
      for _, f in ipairs(list_dir(web)) do
         if is_dir(web .. "/" .. f) then fail("examples/web/" .. ex .. "/" .. f .. ": pages are files, not directories") end
         copy_file(web .. "/" .. f, site .. "/" .. f)
         pages[#pages + 1] = f
      end
      write_file(site .. "/" .. PAGES_MANIFEST, #pages > 0 and (table.concat(pages, "\n") .. "\n") or "")
      if #pages == 0 then io.write("browser-examples: ", ex, " has no page (examples/web/", ex, "/)\n") end
      pages_total = pages_total + #pages
   end
   io.write(("browser-examples: %d examples, %d page files in %s\n"):format(#exs, pages_total, www))
end

---------------------------------------------------------------------------
-- size-report: the sizes titan-cui tracks, against tools/size_budget.lua
---------------------------------------------------------------------------

local SIZE_BUDGET = ROOT .. "/tools/size_budget.lua"
local BROWSER_GZIP_CEILING = 12 * 1024 * 1024   -- the browser provider's cui.a, gzip -9
-- This release's budget under that ceiling, for the same file: 0.3.1's 12,062,233 bytes plus
-- 187,767 for 0.4.0 (rebase onto CUI 084e6f3 +13 KiB, core touch-scroll + inertia, touch
-- density, missing-glyph tofu + has_glyph, 32 Lucide 1.91.0 icons, and viewport metadata).
-- Raise it only with the release that needs it, saying what for.
local BROWSER_GZIP_BUDGET, BUDGET_RELEASE = 12250000, "0.4.0"
local EXAMPLE_GROWTH = 1.10                      -- an example image may grow 10% over its baseline

local function file_size(path)
   local f = io.open(path, "rb")
   if not f then return nil end
   local n = f:seek("end")
   f:close()
   return n
end

local function gzip_size(path)
   local p = io.popen("gzip -9 -c " .. quote(path), "r") or fail("cannot run gzip")
   local n = #(p:read("a") or "")
   if not p:close() then fail("gzip -9 failed on " .. path) end
   return n
end

-- A Lua value as Lua source with sorted keys (size-report --record rewrites the budget).
local function lua_source(v, indent)
   if type(v) ~= "table" then return type(v) == "string" and ("%q"):format(v) or tostring(v) end
   local keys, inner, lines = {}, indent .. "   ", {}
   for k in pairs(v) do keys[#keys + 1] = k end
   table.sort(keys)
   for _, k in ipairs(keys) do
      local key = k:match("^[%a_][%w_]*$") and k or ("[%q]"):format(k)
      lines[#lines + 1] = inner .. key .. " = " .. lua_source(v[k], inner) .. ","
   end
   return "{\n" .. table.concat(lines, "\n") .. "\n" .. indent .. "}"
end

local BUDGET_HEADER = [[
-- Size baselines for `scripts/build_cui.lua size-report` (bytes), per build profile and
-- per platform ("browser" for --target browser), written by `size-report --record` from
-- a clean build and committed. Sizes are never compared across profiles or platforms.
-- Every example program (each entry: orbital-hud-hud too) needs a baseline and fails the
-- report more than 10% over it; a --static program is checked when it has one. The
-- provider's files are reported against theirs, and the production browser cui.a must
-- stay within the release's gzip -9 budget (0.4.0: 12,250,000 bytes, BROWSER_GZIP_BUDGET in
-- scripts/build_cui.lua) and under 12 MiB gzip -9 (CI checks the validation profile it
-- builds against its own baselines).
]]

-- --target browser: the provider's cui.a (raw, gzip -9, its largest members) and each
-- example program's .wasm (from browser-examples); natively: the provider files, each
-- example program (dynamic, from examples) and each --static program that was built
-- (examples --static). Without baselines for this profile and platform, or for one of
-- its example programs, the report fails; --record makes these sizes the baselines.
local function cmd_size_report(o)
   local budget = exists(SIZE_BUDGET) and dofile(SIZE_BUDGET) or {}
   local platform = o.target == "browser" and "browser" or o.platform
   local sizes, problems = { files = {}, examples = {} }, {}
   if o.target == "browser" then
      local archive = o.provider .. "/cui.a"
      if not exists(archive) then fail("no " .. archive .. " (make browser first)") end
      local members = ar_members(archive)
      sizes.files["cui.a"] = file_size(archive)
      sizes.files["cui.a gzip -9"] = gzip_size(archive)
      table.sort(members, function(a, b) return a.size > b.size or (a.size == b.size and a.name < b.name) end)
      io.write(("size-report: %s/cui.a, %d members; the largest:\n"):format(o.provider, #members))
      for i = 1, math.min(12, #members) do io.write(("  %-40s %12d\n"):format(members[i].name, members[i].size)) end
      local gz = sizes.files["cui.a gzip -9"]
      if o.profile == "production" then
         io.write(("size-report: cui.a gzip -9 is %d bytes; the %s budget is %d, the ceiling %d\n")
            :format(gz, BUDGET_RELEASE, BROWSER_GZIP_BUDGET, BROWSER_GZIP_CEILING))
         if gz > BROWSER_GZIP_CEILING then
            problems[#problems + 1] = ("cui.a is %d bytes gzip -9, over the %d-byte ceiling"):format(gz, BROWSER_GZIP_CEILING)
         elseif gz > BROWSER_GZIP_BUDGET then
            problems[#problems + 1] = ("cui.a is %d bytes gzip -9, over the %s budget of %d bytes (0.2.0 plus 100,000)")
               :format(gz, BUDGET_RELEASE, BROWSER_GZIP_BUDGET)
         end
      end
      for _, ex in ipairs(examples()) do
         for _, e in ipairs(example_entries(ex, o)) do
            local wasm = o.out .. "/www/" .. ex .. "/" .. e.exe .. ".wasm"
            sizes.examples[e.exe] = file_size(wasm) or fail("no " .. wasm .. " (make browser-examples first)")
         end
      end
   else
      for _, f in ipairs(WINDOWS and { "cui.dll" } or { "cui.so", "cui.a" }) do
         sizes.files[f] = file_size(o.out .. "/" .. f) or fail("no " .. o.out .. "/" .. f .. " (make build first)")
      end
      for _, ex in ipairs(examples()) do
         for _, e in ipairs(example_entries(ex, o)) do
            local _, exe = example_build(o, ex, e, false)
            sizes.examples[e.exe] = file_size(exe) or fail("no " .. exe .. " (make examples first)")
            local _, static_exe = example_build(o, ex, e, true)
            sizes.examples[e.exe .. " --static"] = file_size(static_exe)
         end
      end
   end
   local base = (budget[o.profile] or {})[platform]
   if not base and not o.record then
      problems[#problems + 1] = ("tools/size_budget.lua has no %s-%s baselines (record them with --record)"):format(platform, o.profile)
   end
   base = base or {}
   for _, group in ipairs({ "files", "examples" }) do
      local names = {}
      for name in pairs(sizes[group]) do names[#names + 1] = name end
      table.sort(names)
      for _, name in ipairs(names) do
         local n, old = sizes[group][name], (base[group] or {})[name]
         local delta = old and ("%+.1f%% against %d"):format((n - old) * 100 / old, old) or "no baseline"
         io.write(("size-report: %s-%s %-28s %12d bytes  %s\n"):format(platform, o.profile, name, n, delta))
         if group == "examples" and not old and not o.record and not name:match(" %-%-static$") then
            problems[#problems + 1] = ("%s has no baseline (record it with --record)"):format(name)
         end
         if group == "examples" and old and n > old * EXAMPLE_GROWTH then
            problems[#problems + 1] = ("%s grew %.1f%% over its baseline (%d to %d bytes)"):format(name, (n - old) * 100 / old, old, n)
         end
      end
   end
   if o.record then
      budget[o.profile] = budget[o.profile] or {}
      budget[o.profile][platform] = sizes
      write_file(SIZE_BUDGET, BUDGET_HEADER .. "return " .. lua_source(budget, "") .. "\n")
      io.write("size-report: recorded the ", platform, "-", o.profile, " baselines in tools/size_budget.lua\n")
   end
   if #problems > 0 then fail("size-report: " .. table.concat(problems, "; ")) end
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
   same(compiler_argv("env MACOSX_DEPLOYMENT_TARGET=11.0 gcc", "cc"),
      { "env", "MACOSX_DEPLOYMENT_TARGET=11.0", "gcc" }, "multi-word CC from LuaRocks")

   -- an option keeps its operand, joined or separate, with blanks in the prefix
   local x11 = SOURCES.platforms.x11
   local want_c = { "-I", "/opt/my x11/include", "-D", "XTHREADS" }
   local want_l = { "-L", "/opt/my x11/lib", "-l", "X11", "-l", "m", "-l", "dl", "-l", "pthread" }
   local joined = platform_flags(x11, [[-I/opt/my\ x11/include -DXTHREADS]], [[-L/opt/my\ x11/lib -lX11]], "self-test")
   local separate = platform_flags(x11, [[-I '/opt/my x11/include' -D XTHREADS]], [[-L "/opt/my x11/lib" -l X11]], "self-test")
   same(joined.raw_cflags, { "-I/opt/my x11/include", "-DXTHREADS" }, "joined -I/-D")
   same(separate.raw_cflags, want_c, "separate -I/-D")
   same(joined.libs, want_l, "joined -L/-l (X11 named once)")
   same(separate.libs, want_l, "separate -L/-l (X11 named once)")
   local cocoa = platform_flags(SOURCES.platforms.cocoa, [[-isystem /opt/s\ p -pthread]],
      [[-framework Metal -Xlinker -rpath -Xlinker '/opt/r p' -Wl,-z,now -lm]], "self-test")
   same(cocoa.raw_cflags, { "-isystem", "/opt/s p", "-pthread" }, "other compiler operands")
   same(cocoa.libs, { "--ldflag=-framework", "--ldflag=Metal", "--ldflag=-Xlinker", "--ldflag=-rpath",
      "--ldflag=-Xlinker", "--ldflag=/opt/r p", "--ldflag=-Wl,-z,now", "-l", "m",
      "--ldflag=-framework", "--ldflag=Cocoa", "--ldflag=-framework", "--ldflag=QuartzCore",
      "--ldflag=-framework", "--ldflag=OpenGL" }, "other linker operands")

   -- a Unix provider records its libraries and frameworks (--export-lib/--export-framework,
   -- each once, pkg-config's first); a static consumer gets only the search paths
   same(joined.exports, { "-L", "/opt/my x11/lib", "--export-lib", "X11", "--export-lib", "m",
      "--export-lib", "dl", "--export-lib", "pthread" }, "provider exports (X11 named once)")
   same(joined.link, { "-L", "/opt/my x11/lib" }, "static consumer link arguments")
   same(cocoa.exports, { "--ldflag=-framework", "--ldflag=Metal", "--ldflag=-Xlinker", "--ldflag=-rpath",
      "--ldflag=-Xlinker", "--ldflag=/opt/r p", "--ldflag=-Wl,-z,now", "--export-lib", "m",
      "--export-framework", "Cocoa", "--export-framework", "QuartzCore", "--export-framework", "OpenGL" },
      "macOS provider exports")

   -- quoted words read back as written: POSIX shell, GNU response files, Windows
   -- response files and command lines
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
   ["browser-offscreen-test"] = cmd_browser_offscreen_test,
   tests = cmd_tests,
   test = cmd_test,
   examples = cmd_examples,
   screenshot = cmd_screenshot,
   ["site-shots"] = cmd_site_shots,
   ["browser-examples"] = cmd_browser_examples,
   ["size-report"] = cmd_size_report,
   ["check-sources"] = cmd_check_sources,
   ["c-test"] = cmd_c_test,
   ["vendor-test"] = cmd_vendor_test,
   ["audit-linux"] = cmd_audit_linux,
   stage = cmd_stage,
   ["stage-browser"] = cmd_stage_browser,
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
