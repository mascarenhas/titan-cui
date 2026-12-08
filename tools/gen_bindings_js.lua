#!/usr/bin/env lua
-- tools/gen_bindings_js.lua — the browser presenter's least-privilege host bindings.
--
-- Runs titan-dts-gen over the authored declarations in src/web/ and keeps only
-- the generated JavaScript: gen/browser/<name>.bindings.mjs. The Titan wrappers
-- titan-dts-gen also writes go to a scratch directory and are never compiled
-- or shipped; the presenter reaches the DOM through `titan.browser` reflection
-- by member name, and these manifests are what authorizes it.
--
--   module       declarations             output                       grants
--   cui          src/web/cui.d.ts         cui.bindings.mjs             base: canvas, textarea, WebGL2, Canvas 2D
--   cui.panel    src/web/cui-panel.d.ts   cui-panel.bindings.mjs       confined mount: host canvas + textarea roots
--   cui.page     src/web/cui-page.d.ts    cui-page.bindings.mjs        trusted mount: container root + document
--   cui.capture  src/web/cui-capture.d.ts cui-capture.bindings.mjs     WebGL readPixels (screenshots)
--   cui.clipboard src/web/cui-clipboard.d.ts cui-clipboard.bindings.mjs Clipboard.writeText
--
-- The presenter looks host roots up by the binding keys titan-dts-gen derives
-- from the module and root names; this tool fails when a key it expects is
-- missing from the output, so a generator change cannot silently unmount apps.
--
-- Usage (from the repository root):
--   lua tools/gen_bindings_js.lua [--check] [--dts-gen PATH] [--scratch DIR]
-- titan-dts-gen comes from --dts-gen, else $TITAN_DTS_GEN, else PATH.
-- --check regenerates into the scratch directory and exits 1 when a committed
-- file differs.

local MODULES = {
  { module = "cui", input = "src/web/cui.d.ts", output = "cui.bindings.mjs", keys = {} },
  { module = "cui.panel", input = "src/web/cui-panel.d.ts", output = "cui-panel.bindings.mjs",
    keys = { "__dts_cui_2epanel_root_canvas", "__dts_cui_2epanel_root_textarea" } },
  { module = "cui.page", input = "src/web/cui-page.d.ts", output = "cui-page.bindings.mjs",
    keys = { "__dts_cui_2epage_root_root" } },
  { module = "cui.capture", input = "src/web/cui-capture.d.ts", output = "cui-capture.bindings.mjs", keys = {} },
  { module = "cui.clipboard", input = "src/web/cui-clipboard.d.ts", output = "cui-clipboard.bindings.mjs",
    keys = { "__dts_cui_2eclipboard_root_clipboard" } },
}

local OUT_DIR = "gen/browser"
local WINDOWS = package.config:sub(1, 1) == "\\"

local function fail(message)
  io.stderr:write("gen_bindings_js: ", message, "\n")
  os.exit(2)
end

local function quote(s)
  if WINDOWS then return '"' .. s:gsub('"', '\\"') .. '"' end
  return "'" .. s:gsub("'", "'\\''") .. "'"
end

local function read_file(path)
  local f = io.open(path, "rb")
  if not f then return nil end
  local data = f:read("a")
  f:close()
  return data
end

local function write_file(path, data)
  local tmp = path .. ".tmp"
  local f = assert(io.open(tmp, "wb"))
  f:write(data)
  f:close()
  os.remove(path)
  assert(os.rename(tmp, path))
end

local function run(cmd)
  local ok, how, code = os.execute(cmd)
  if ok == true or (how == "exit" and code == 0) then return true end
  return false
end

local function mkdir(path)
  if WINDOWS then
    run("if not exist " .. quote(path) .. " mkdir " .. quote(path))
  else
    run("mkdir -p " .. quote(path))
  end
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
  if opts.scratch == nil then
    -- A fresh private directory next to a unique temporary name (never inside build/).
    local base = os.tmpname()
    os.remove(base)
    opts.scratch = base .. ".gen-bindings-js"
  end
  return opts
end

-- titan-dts-gen writes module `a.b` to <dir>/a/b.bindings.mjs.
local function generated_path(scratch, module)
  return scratch .. "/" .. module:gsub("%.", "/") .. ".bindings.mjs"
end

local function remove_tree(path)
  if WINDOWS then
    run("rmdir /s /q " .. quote(path) .. " 2>nul")
  else
    run("rm -rf " .. quote(path))
  end
end

local function main()
  local opts = parse_args()
  if not read_file("src/web/cui.d.ts") then fail("run from the repository root (src/web/cui.d.ts not found)") end
  mkdir(opts.scratch)
  local stale = {}
  for _, m in ipairs(MODULES) do
    local cmd = quote(opts.dts_gen) .. " -q -o " .. quote(opts.scratch) .. " -m " .. m.module .. " " .. quote(m.input)
    if not run(cmd) then
      remove_tree(opts.scratch)
      fail("titan-dts-gen failed for " .. m.input)
    end
    local produced = read_file(generated_path(opts.scratch, m.module))
    if not produced then
      remove_tree(opts.scratch)
      fail("titan-dts-gen wrote no " .. generated_path(opts.scratch, m.module))
    end
    for _, key in ipairs(m.keys) do
      if not produced:find('bindings["' .. key .. '"]', 1, true) then
        remove_tree(opts.scratch)
        fail(m.output .. ": expected host root binding " .. key .. " (src/cui/app/app.browser.titan names it)")
      end
    end
    local target = OUT_DIR .. "/" .. m.output
    if opts.check then
      if read_file(target) ~= produced then stale[#stale + 1] = target end
    else
      mkdir(OUT_DIR)
      if read_file(target) ~= produced then
        write_file(target, produced)
        io.write("wrote ", target, "\n")
      end
    end
  end
  remove_tree(opts.scratch)
  if #stale > 0 then
    io.stderr:write("gen_bindings_js: out of date (run lua tools/gen_bindings_js.lua):\n")
    for _, path in ipairs(stale) do io.stderr:write("  ", path, "\n") end
    os.exit(1)
  end
  if opts.check then io.write("gen_bindings_js: up to date\n") end
end

main()
