#!/usr/bin/env lua
-- tools/gen_bindings_js_selftest.lua — checks tools/gen_bindings_js.lua's
-- file ownership without titan-dts-gen or a browser (POSIX shell only).
--
--   lua tools/gen_bindings_js_selftest.lua
--
-- Each case runs the generator as a subprocess in a fresh temporary tree with
-- stand-in declarations and a stand-in titan-dts-gen, then checks what it left:
--   * --scratch naming an existing directory is refused; a sentinel file in it
--     survives (also with --check);
--   * a fresh --scratch directory is created and removed;
--   * a titan-dts-gen failure, or output missing a required root binding,
--     leaves every gen/browser target byte-identical and no temporary file;
--   * --check reports a stale target (exit 1) without writing, and passes
--     (exit 0) once generation has run.
-- Exits 0 when every check passes.

local here = arg[0]:match("^(.*)/[^/]*$") or "."
local function abs(path)
  local p = assert(io.popen("cd '" .. path:gsub("'", "'\\''") .. "' && pwd"))
  local out = p:read("l")
  p:close()
  return out
end
local TOOLS = abs(here)
local GENERATOR = TOOLS .. "/gen_bindings_js.lua"
local LUA = arg[-1] or "lua"

rawset(_G, "GEN_BINDINGS_JS_LIBRARY", true)
local lib = dofile(GENERATOR)
rawset(_G, "GEN_BINDINGS_JS_LIBRARY", nil)

local function q(s) return "'" .. s:gsub("'", "'\\''") .. "'" end

local function sh(cmd)
  local ok, how, code = os.execute(cmd)
  if ok == true then return 0 end
  if how == "exit" then return code end
  return 128 + (code or 0)
end

local function read(path)
  local f = io.open(path, "rb")
  if not f then return nil end
  local d = f:read("a")
  f:close()
  return d
end

local function write(path, data)
  local f = assert(io.open(path, "wb"))
  assert(f:write(data))
  assert(f:close())
end

local function listing(dir)
  local p = assert(io.popen("cd " .. q(dir) .. " && find . -print | LC_ALL=C sort"))
  local out = p:read("a")
  p:close()
  return out
end

local failures, checks = 0, 0
local function check(cond, message)
  checks = checks + 1
  if cond then
    io.write("ok   ", message, "\n")
  else
    failures = failures + 1
    io.write("FAIL ", message, "\n")
  end
end

-- The stand-in titan-dts-gen: `-q -o DIR -m MODULE INPUT` writes
-- DIR/<module path>.bindings.mjs (the input's text) and a wrapper beside it.
-- FAKE_DTS_FAIL=<module> makes it fail for that module.
local FAKE = [[#!/bin/sh
set -eu
out=; mod=; input=
while [ $# -gt 0 ]; do
  case "$1" in
    -q) shift ;;
    -o) out=$2; shift 2 ;;
    -m) mod=$2; shift 2 ;;
    *) input=$1; shift ;;
  esac
done
if [ "${FAKE_DTS_FAIL:-}" = "$mod" ]; then echo "fake titan-dts-gen: failing for $mod" >&2; exit 3; fi
path=$(printf '%s' "$mod" | tr . /)
mkdir -p "$out/$(dirname "$path")"
{ printf '// generated from %s\n' "$input"; cat "$input"; } > "$out/$path.bindings.mjs"
printf -- '-- wrapper\n' > "$out/$path.browser.titan"
]]

local TMP_ROOT
do
  local anchor = os.tmpname()
  os.remove(anchor)
  TMP_ROOT = anchor .. ".gen-selftest"
  assert(sh("mkdir -- " .. q(TMP_ROOT)) == 0, "cannot create " .. TMP_ROOT)
end

local case_no = 0
-- A fresh tree: src/web/<inputs> declaring each module's required roots,
-- gen/browser/ seeded with "old" outputs, and the stand-in generator.
local function new_tree()
  case_no = case_no + 1
  local root = TMP_ROOT .. "/case" .. case_no
  assert(sh("mkdir -p " .. q(root .. "/src/web") .. " " .. q(root .. "/" .. lib.OUT_DIR)) == 0)
  for _, m in ipairs(lib.MODULES) do
    local text = "// declarations of " .. m.module .. "\n"
    for _, key in ipairs(m.keys) do text = text .. 'bindings["' .. key .. '"] = root;\n' end
    write(root .. "/" .. m.input, text)
    write(root .. "/" .. lib.OUT_DIR .. "/" .. m.output, "old " .. m.output .. "\n")
  end
  write(root .. "/fake-dts-gen", FAKE)
  assert(sh("chmod +x " .. q(root .. "/fake-dts-gen")) == 0)
  return root
end

local function generate(root, args, env)
  return sh("cd " .. q(root) .. " && " .. (env or "") .. " " .. q(LUA) .. " " .. q(GENERATOR)
    .. " --dts-gen " .. q(root .. "/fake-dts-gen") .. " " .. (args or "") .. " >/dev/null 2>&1")
end

local function outputs(root)
  local t = {}
  for _, m in ipairs(lib.MODULES) do t[m.output] = read(root .. "/" .. lib.OUT_DIR .. "/" .. m.output) end
  return t
end

local function same(a, b)
  for k, v in pairs(a) do if b[k] ~= v then return false end end
  for k, v in pairs(b) do if a[k] ~= v then return false end end
  return true
end

local function no_temporaries(root)
  return not listing(root .. "/" .. lib.OUT_DIR):find("%.tmp%-")
end

-- 1. An existing --scratch directory is refused, its contents untouched.
for _, mode in ipairs({ "", "--check" }) do
  local root = new_tree()
  local scratch = root .. "/existing"
  assert(sh("mkdir " .. q(scratch)) == 0)
  write(scratch .. "/sentinel", "keep me")
  local before = outputs(root)
  local rc = generate(root, mode .. " --scratch " .. q(scratch))
  check(rc == 2, "existing --scratch refused " .. (mode ~= "" and "(--check) " or "") .. "(exit " .. rc .. ")")
  check(read(scratch .. "/sentinel") == "keep me" and listing(scratch) == ".\n./sentinel\n",
        "existing --scratch keeps its sentinel and gains nothing" .. (mode ~= "" and " (--check)" or ""))
  check(same(before, outputs(root)), "refused run leaves gen/browser untouched" .. (mode ~= "" and " (--check)" or ""))
end

-- 2. A fresh --scratch directory is created for the run and removed after it.
do
  local root = new_tree()
  local scratch = root .. "/fresh-scratch"
  local rc = generate(root, "--scratch " .. q(scratch))
  check(rc == 0, "generation with a fresh --scratch succeeds (exit " .. rc .. ")")
  check(read(scratch .. "/.gen-bindings-js-owner") == nil and sh("test -e " .. q(scratch)) ~= 0,
        "fresh --scratch removed after the run")
  local ok = true
  for _, m in ipairs(lib.MODULES) do
    local got = read(root .. "/" .. lib.OUT_DIR .. "/" .. m.output)
    if not got or not got:find("declarations of " .. m.module, 1, true) then ok = false end
  end
  check(ok, "every target replaced with the generated text")
  check(no_temporaries(root), "no temporary files left after success")
end

-- 3. A titan-dts-gen failure (last module, after the others succeeded) changes nothing.
do
  local root = new_tree()
  local before = outputs(root)
  local last = lib.MODULES[#lib.MODULES].module
  local scratch = root .. "/scratch-fail"
  local rc = generate(root, "--scratch " .. q(scratch), "FAKE_DTS_FAIL=" .. last)
  check(rc == 2, "titan-dts-gen failure reported (exit " .. rc .. ")")
  check(same(before, outputs(root)), "titan-dts-gen failure leaves every target byte-identical")
  check(no_temporaries(root), "titan-dts-gen failure leaves no temporary file")
  check(sh("test -e " .. q(scratch)) ~= 0, "titan-dts-gen failure removes the run's own scratch")
end

-- 4. Output missing a required root binding changes nothing.
do
  local root = new_tree()
  local keyed
  for _, m in ipairs(lib.MODULES) do if #m.keys > 0 then keyed = m end end
  write(root .. "/" .. keyed.input, "// declarations of " .. keyed.module .. " without its roots\n")
  local before = outputs(root)
  local rc = generate(root)
  check(rc == 2, "missing root binding reported (exit " .. rc .. ")")
  check(same(before, outputs(root)), "missing root binding leaves every target byte-identical")
  check(no_temporaries(root), "missing root binding leaves no temporary file")
end

-- 5. --check: stale reported without writing; up to date after generation.
do
  local root = new_tree()
  local before = outputs(root)
  local rc = generate(root, "--check")
  check(rc == 1, "--check reports stale targets (exit " .. rc .. ")")
  check(same(before, outputs(root)), "--check writes nothing")
  check(generate(root) == 0, "generation after --check succeeds")
  local rc2 = generate(root, "--check")
  check(rc2 == 0, "--check passes once generated (exit " .. rc2 .. ")")
end

-- 6. A replace failure retains the target's old bytes and removes only this run's temp.
do
  local root = new_tree()
  local target = lib.MODULES[4].output -- cui-page.bindings.mjs
  local old_target = read(root .. "/" .. lib.OUT_DIR .. "/" .. target)
  local foreign_tmp = root .. "/" .. lib.OUT_DIR .. "/cui.bindings.mjs.tmp-other"
  write(foreign_tmp, "unrelated temp\n")
  local rc = generate(root, "", "GEN_BINDINGS_JS_FAIL_REPLACE=" .. target)
  check(rc == 2, "replace failure reported (exit " .. rc .. ")")
  check(read(root .. "/" .. lib.OUT_DIR .. "/" .. target) == old_target,
        "replace failure preserves the failed target's existing bytes")
  check(read(foreign_tmp) == "unrelated temp\n",
        "replace failure leaves unrelated .tmp-* files untouched")
  local leftover = false
  for line in listing(root .. "/" .. lib.OUT_DIR):gmatch("[^\n]+") do
    if line:find("%.tmp%-") and not line:find("cui%.bindings%.mjs%.tmp%-other$", 1) then
      leftover = true
    end
  end
  check(not leftover, "replace failure removes every temporary file created by this run")
end

-- 6. The default scratch (next to an os.tmpname() file) is removed too.
do
  local root = new_tree()
  local tmpdir = root .. "/tmpdir"
  assert(sh("mkdir " .. q(tmpdir)) == 0)
  local rc = generate(root, "", "TMPDIR=" .. q(tmpdir))
  check(rc == 0, "generation with the default scratch succeeds (exit " .. rc .. ")")
  check(listing(tmpdir) == ".\n", "default scratch and its anchor removed")
end

sh("rm -rf -- " .. q(TMP_ROOT))
io.write(string.format("gen_bindings_js self-test: %d checks, %d failed\n", checks, failures))
os.exit(failures == 0 and 0 or 1)
