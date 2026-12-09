#!/usr/bin/env lua
-- tools/gen_bindings_js.lua — the browser presenter's least-privilege host bindings.
--
-- Runs titan-dts-gen over the authored declarations in src/web/ and keeps only
-- the generated JavaScript: gen/browser/<name>.bindings.mjs. The Titan wrappers
-- titan-dts-gen also writes go to a scratch directory and are never compiled
-- or shipped; the presenter reaches the DOM through `titan.browser` reflection
-- by member name, and these manifests are what authorizes it.
--
--   module        declarations               output                       grants
--   cui           src/web/cui.d.ts           cui.bindings.mjs             base: canvas, textarea, Canvas 2D
--   cui.webgl     src/web/cui-webgl.d.ts     cui-webgl.bindings.mjs       WebGL2 (only where WebGL2 exists)
--   cui.panel     src/web/cui-panel.d.ts     cui-panel.bindings.mjs       confined mount: host canvas + textarea roots
--   cui.page      src/web/cui-page.d.ts      cui-page.bindings.mjs        trusted mount: container root + document
--   cui.capture   src/web/cui-capture.d.ts   cui-capture.bindings.mjs     WebGL readPixels (screenshots)
--   cui.clipboard src/web/cui-clipboard.d.ts cui-clipboard.bindings.mjs   Clipboard.writeText
--   cui.hud       src/web/cui-hud.d.ts       cui-hud.bindings.mjs         a HUD's DOM hit target root
--
-- The presenter looks host roots up by the binding keys titan-dts-gen derives
-- from the module and root names; this tool fails when a key it expects is
-- missing from the output, so a generator change cannot silently unmount apps.
--
-- Usage (from the repository root):
--   lua tools/gen_bindings_js.lua [--check] [--dts-gen PATH] [--scratch DIR]
-- titan-dts-gen comes from --dts-gen, else $TITAN_DTS_GEN, else PATH.
-- --check regenerates into the scratch directory and exits 1 when a committed
-- file differs; it writes nothing under gen/.
-- --scratch DIR names a directory that must not exist yet: the tool creates
-- it, owns it for the run, and removes it at the end. An existing DIR is
-- refused and left untouched. Without --scratch the tool claims a fresh name
-- next to an os.tmpname() file.
--
-- Every module is generated and validated before any file under gen/browser/
-- is replaced; each replacement is written to a temporary sibling and renamed
-- over the target only after the write succeeded. Exit status: 0 success,
-- 1 stale (--check), 2 failure.

local MODULES = {
  { module = "cui", input = "src/web/cui.d.ts", output = "cui.bindings.mjs", keys = {} },
  { module = "cui.webgl", input = "src/web/cui-webgl.d.ts", output = "cui-webgl.bindings.mjs", keys = {} },
  { module = "cui.panel", input = "src/web/cui-panel.d.ts", output = "cui-panel.bindings.mjs",
    keys = { "__dts_cui_2epanel_root_canvas", "__dts_cui_2epanel_root_textarea" } },
  { module = "cui.page", input = "src/web/cui-page.d.ts", output = "cui-page.bindings.mjs",
    keys = { "__dts_cui_2epage_root_root" } },
  { module = "cui.capture", input = "src/web/cui-capture.d.ts", output = "cui-capture.bindings.mjs", keys = {} },
  { module = "cui.clipboard", input = "src/web/cui-clipboard.d.ts", output = "cui-clipboard.bindings.mjs",
    keys = { "__dts_cui_2eclipboard_root_clipboard" } },
  { module = "cui.hud", input = "src/web/cui-hud.d.ts", output = "cui-hud.bindings.mjs",
    keys = { "__dts_cui_2ehud_root_hudtarget" } },
}

local OUT_DIR = "gen/browser"
local WINDOWS = package.config:sub(1, 1) == "\\"
-- Written into the scratch directory right after creating it; recursive
-- removal only ever runs on a directory holding this file with this run's nonce.
local OWNER_FILE = ".gen-bindings-js-owner"

-- Library mode (tools/gen_bindings_js_selftest.lua): expose the module table only.
if rawget(_G, "GEN_BINDINGS_JS_LIBRARY") then return { MODULES = MODULES, OUT_DIR = OUT_DIR } end

local has_uv, uv = pcall(require, "luv")
local scratch_owned = nil -- the scratch directory this run created, once its owner file exists
local nonce = string.format("%d-%d", os.time(), math.floor(os.clock() * 1e6))
local function quote(s)
  if WINDOWS then return '"' .. s:gsub('"', '\\"') .. '"' end
  return "'" .. s:gsub("'", "'\\''") .. "'"
end

local function run(cmd)
  local ok, how, code = os.execute(cmd)
  if ok == true or (how == "exit" and code == 0) then return true end
  return false
end

local function read_file(path)
  local f = io.open(path, "rb")
  if not f then return nil end
  local data = f:read("a")
  f:close()
  return data
end

-- Removes the scratch directory only if this run created it and it still
-- holds this run's owner file; anything else is left alone.
local function release_scratch()
  local dir = scratch_owned
  scratch_owned = nil
  if not dir then return end
  if read_file(dir .. "/" .. OWNER_FILE) ~= nonce then
    io.stderr:write("gen_bindings_js: not removing ", dir, ": its owner file changed\n")
    return
  end
  if WINDOWS then
    run("rmdir /s /q " .. quote(dir) .. " 2>nul")
  else
    run("rm -rf -- " .. quote(dir))
  end
end

local function fail(message)
  release_scratch()
  io.stderr:write("gen_bindings_js: ", message, "\n")
  os.exit(2)
end

-- Creates `path`, which must not exist (no parents are created).
local function mkdir_new(path)
  if WINDOWS then return run("mkdir " .. quote(path) .. " 2>nul") end
  return run("mkdir -- " .. quote(path) .. " 2>/dev/null")
end

local function is_dir(path)
  if WINDOWS then return run("if exist " .. quote(path .. "\\*") .. " (exit 0) else (exit 1)") end
  return run("test -d " .. quote(path))
end

local function exists(path)
  if read_file(path) ~= nil then return true end
  if WINDOWS then return run("if exist " .. quote(path) .. " (exit 0) else (exit 1)") end
  return run("test -e " .. quote(path) .. " -o -L " .. quote(path))
end

-- Claims a fresh scratch directory: `requested` (refused if it exists) or a new
-- name next to a unique os.tmpname() file. Marks it with the owner file.
local function claim_scratch(requested)
  local dir, anchor = requested, nil
  if dir == nil then
    anchor = os.tmpname() -- created exclusively by the C library
    dir = anchor .. ".d"
  elseif exists(dir) then
    fail("--scratch " .. dir .. " already exists; name a directory that does not exist yet")
  end
  local made = mkdir_new(dir)
  if anchor then os.remove(anchor) end
  if not made then fail("cannot create scratch directory " .. dir) end
  local f = io.open(dir .. "/" .. OWNER_FILE, "wb")
  if not f then fail("cannot write " .. dir .. "/" .. OWNER_FILE) end
  local ok = f:write(nonce)
  if not f:close() or not ok then fail("cannot write " .. dir .. "/" .. OWNER_FILE) end
  scratch_owned = dir
  return dir
end

local function unlink_temp(path)
  if has_uv and uv.fs_unlink then
    pcall(uv.fs_unlink, path)
  else
    os.remove(path)
  end
end

-- Writes `data` in full to an exclusively created temporary sibling of `path`;
-- returns its name, or nil and an error (nothing left behind). The target is
-- never touched.
local function stage_file(path, data)
  if has_uv and uv.fs_mkstemp then
    local fd, tmp, err = uv.fs_mkstemp(path .. ".tmp-XXXXXX")
    if not fd then return nil, err or tmp end
    local offset = 1
    local total = #data
    while offset <= total do
      local written, werr = uv.fs_write(fd, data:sub(offset))
      if not written or written <= 0 then
        pcall(uv.fs_close, fd)
        unlink_temp(tmp)
        return nil, werr or "short write"
      end
      offset = offset + written
    end
    local closed, cerr = uv.fs_close(fd)
    if not closed then
      unlink_temp(tmp)
      return nil, cerr or "close failed"
    end
    return tmp
  end
  local tmp = path .. ".tmp-" .. nonce
  if exists(tmp) then return nil, "temporary sibling already exists: " .. tmp end
  local f, err = io.open(tmp, "wb")
  if not f then return nil, err end
  local ok, werr = f:write(data)
  local closed, cerr = f:close()
  if not ok or not closed then
    unlink_temp(tmp)
    return nil, werr or cerr
  end
  return tmp
end

-- Atomically renames a staged file over its target without ever unlinking the
-- target first. On failure only `tmp` is removed and the target keeps its old
-- contents intact.
local function commit_file(tmp, path)
  local fail_target = os.getenv("GEN_BINDINGS_JS_FAIL_REPLACE")
  if fail_target and fail_target ~= "" then
    local base = path:match("([^/\\]+)$") or path
    if fail_target == path or fail_target == base then
      unlink_temp(tmp)
      return nil, "injected replace failure (" .. fail_target .. ")"
    end
  end
  local renamed, err
  if has_uv and uv.fs_rename then
    -- libuv uses rename(2) on POSIX and MoveFileExW(MOVEFILE_REPLACE_EXISTING) on Windows.
    renamed, err = uv.fs_rename(tmp, path)
  elseif WINDOWS and exists(path) then
    renamed, err = nil, "luv is required for atomic overwrite on Windows (old file kept intact)"
  else
    renamed, err = os.rename(tmp, path)
  end
  if not renamed then unlink_temp(tmp) end
  return renamed, err
end

local function parse_args()
  local opts = { check = false, dts_gen = os.getenv("TITAN_DTS_GEN") or "titan-dts-gen", scratch = nil }
  local i = 1
  while i <= #arg do
    local a = arg[i]
    if a == "--check" then
      opts.check = true
    elseif a == "--dts-gen" then
      i = i + 1
      opts.dts_gen = arg[i] or fail("--dts-gen needs a path")
    elseif a == "--scratch" then
      i = i + 1
      opts.scratch = arg[i] or fail("--scratch needs a directory")
    elseif a == "-h" or a == "--help" then
      io.write("usage: lua tools/gen_bindings_js.lua [--check] [--dts-gen PATH] [--scratch DIR]\n")
      os.exit(0)
    else
      fail("unknown argument " .. a)
    end
    i = i + 1
  end
  return opts
end

-- titan-dts-gen writes module `a.b` to <dir>/a/b.bindings.mjs.
local function generated_path(scratch, module)
  return scratch .. "/" .. module:gsub("%.", "/") .. ".bindings.mjs"
end

local function main()
  local opts = parse_args()
  if not read_file("src/web/cui.d.ts") then fail("run from the repository root (src/web/cui.d.ts not found)") end
  local scratch = claim_scratch(opts.scratch)
  -- Generate and validate everything first.
  local produced = {}
  for i, m in ipairs(MODULES) do
    local cmd = quote(opts.dts_gen) .. " -q -o " .. quote(scratch) .. " -m " .. m.module .. " " .. quote(m.input)
    if not run(cmd) then fail("titan-dts-gen failed for " .. m.input) end
    local text = read_file(generated_path(scratch, m.module))
    if not text then fail("titan-dts-gen wrote no " .. generated_path(scratch, m.module)) end
    for _, key in ipairs(m.keys) do
      if not text:find('bindings["' .. key .. '"]', 1, true) then
        fail(m.output .. ": expected host root binding " .. key .. " (src/cui/app/app.browser.titan names it)")
      end
    end
    produced[i] = text
  end
  release_scratch()
  -- Then compare, or stage every changed file before replacing any.
  local stale, staged = {}, {}
  for i, m in ipairs(MODULES) do
    local target = OUT_DIR .. "/" .. m.output
    if read_file(target) ~= produced[i] then stale[#stale + 1] = { target = target, data = produced[i] } end
  end
  if not opts.check and #stale > 0 then
    if not is_dir(OUT_DIR) and not mkdir_new(OUT_DIR) then fail("cannot create " .. OUT_DIR) end
    for _, s in ipairs(stale) do
      local tmp, err = stage_file(s.target, s.data)
      if not tmp then
        for _, t in ipairs(staged) do unlink_temp(t.tmp) end
        fail("cannot write " .. s.target .. ": " .. tostring(err))
      end
      staged[#staged + 1] = { tmp = tmp, target = s.target }
    end
    for k, t in ipairs(staged) do
      local ok, err = commit_file(t.tmp, t.target)
      if not ok then
        for j = k + 1, #staged do unlink_temp(staged[j].tmp) end
        fail("cannot replace " .. t.target .. ": " .. tostring(err))
      end
      io.write("wrote ", t.target, "\n")
    end
    return
  end
  if #stale > 0 then
    io.stderr:write("gen_bindings_js: out of date (run lua tools/gen_bindings_js.lua):\n")
    for _, s in ipairs(stale) do io.stderr:write("  ", s.target, "\n") end
    os.exit(1)
  end
  if opts.check then io.write("gen_bindings_js: up to date\n") end
end

main()
