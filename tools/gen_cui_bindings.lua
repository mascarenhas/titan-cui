#!/usr/bin/env lua
-- tools/gen_cui_bindings.lua: the deterministic titan-cui binding generator (design §2-§8).
--
-- Inputs: gen/cui-api.json (the catalog), gen/cui-abi.json (the C declaration model, clang),
-- tools/overrides.lua (curated data), tools/module_intros.lua, tools/browser_notes.lua and
-- gen/api-surface.phase2.json (the pinned Phase 1/2 API: parameter orders kept).
--
-- Outputs:
--   src/cui/enums.titan, src/cui/app/enums.titan, src/cui/icons/icons.titan
--   src/cui/records.titan    shared generated records (root contributor)
--   src/cui/adapters.titan   callback publication adapters (root contributor)
--   src/cui/<m>/<m>.titan    the generated Tier 2 modules
--   doc/reference/cui-<m>.md their reference pages
--   gen/coverage.json        the class of every unit, per-target provenance
--
-- Usage (from the repository root):
--   lua tools/gen_cui_bindings.lua [--root DIR] [--check] [--report KIND] [--fixture DIR]
-- --check regenerates in memory and exits 1 when a file differs. Generation errors exit 2.
-- --report index-candidates|extents|formats|retention|adjacency|arrays|coverage prints a worklist.
-- --fixture DIR generates from DIR/{cui-api.json,cui-abi.json,overrides.lua} into DIR/golden (self-test).

local script_dir = (arg and arg[0] or ""):match("^(.*)[/\\]") or "."
package.path = script_dir .. "/?.lua;" .. package.path

local json = require("json")
local util = require("gen.util")
local model = require("gen.model")
local classify = require("gen.classify")
local plan = require("gen.plan")
local types = require("gen.types")
local emit_compat = require("gen.emit_compat")
local emit = require("gen.emit_titan")
local emit_enums = require("gen.emit_enums")
local emit_docs = require("gen.emit_docs")
local coverage = require("gen.coverage")
local checks = require("gen.checks")

local KNOWN_OVERRIDE_KEYS = {
  -- enums (Phase 1)
  header_module = true, skip_enums = true, skip_constants = true, extra_constants = true,
  -- classification (§2)
  excluded = true, subsumed = true, tier1_sections = true, module_of = true, page_links = true,
  scope_policy = true, structs = true, typedefs = true, pending_modules = true,
  -- marshalling (§4)
  helper = true, callbacks = true, callback_ops = true, extent = true, index = true, format_kind = true,
  state_types = true, nullable = true, nonnull = true, suppress_opts = true, rename = true, nil_on_false = true,
  retention = true, names = true, docs = true, doc_names = true, scope_bounds = true, closure_results = true,
}

-- Per-unit keys whose every entry must change something (§3.2).
local TRACKED = { "retention", "nil_on_false", "helper", "callbacks", "callback_ops", "extent", "index", "format_kind", "state_types",
  "nullable", "nonnull", "suppress_opts", "rename", "structs", "typedefs", "names", "docs", "doc_names",
  "scope_bounds", "closure_results" }

local function parse_args(argv)
  local opts = { root = ".", check = false }
  local i = 1
  while i <= #argv do
    local a = argv[i]
    if a == "--check" then opts.check = true
    elseif a == "--root" then i = i + 1; opts.root = argv[i] or util.fail("--root needs a path")
    elseif a == "--report" then i = i + 1; opts.report = argv[i] or util.fail("--report needs a kind")
    elseif a == "--fixture" then i = i + 1; opts.fixture = argv[i] or util.fail("--fixture needs a directory")
    elseif a == "-h" or a == "--help" then
      io.write("usage: lua tools/gen_cui_bindings.lua [--root DIR] [--check] [--report KIND] [--fixture DIR]\n")
      os.exit(0)
    else util.fail("unknown argument " .. a) end
    i = i + 1
  end
  return opts
end

-- A key listed twice in one overrides table silently keeps the last value in Lua: refuse it.
local function check_duplicate_keys(path)
  local text = util.read_file(path) or ""
  local section, seen, dups = nil, {}, {}
  for line in text:gmatch("[^\n]*") do
    local top = line:match("^  ([%w_]+) = {")
    if top then section, seen = top, {} end
    local key = line:match('^    %["([^"]+)"%] =') or line:match("^    ([%w_]+) =")
    if section and key then
      if seen[key] then dups[#dups + 1] = string.format("overrides.%s: %s is listed twice", section, key) end
      seen[key] = true
    end
  end
  if #dups > 0 then util.fail(table.concat(dups, "\n")) end
end

local function load_overrides(path)
  check_duplicate_keys(path)
  local chunk, err = loadfile(path)
  if not chunk then util.fail("cannot load " .. path .. ": " .. err) end
  local ov = chunk()
  for key in pairs(ov) do
    if not KNOWN_OVERRIDE_KEYS[key] then util.fail("unknown overrides key: " .. key) end
  end
  for key in pairs(KNOWN_OVERRIDE_KEYS) do ov[key] = ov[key] or {} end
  return ov
end

------------------------------------------------------------------------------------------ pinned API

-- Parameter orders of the pinned Phase 1/2 surface (§7): "cui.controls.slider" -> {names}.
local function load_pinned(path)
  local text = util.read_file(path)
  if not text then return {} end
  local d = json.decode(text)
  local pinned = {}
  for _, target in ipairs({ "native", "browser" }) do
    local surf = d.surface and d.surface[target] or {}
    for key, e in pairs(surf) do
      if e.params ~= nil and e.params ~= json.null then
        local names = {}
        for _, p in ipairs(e.params) do names[#names + 1] = p.name end
        pinned[key] = names
      end
    end
  end
  return pinned
end

------------------------------------------------------------------------------------------ generation

-- Top-level names the hand-written files of root `cui` declare (generated root records must not
-- reuse them): name -> "hand-written src/cui/<file>".
local function hand_root_names(root)
  local names = {}
  local list = io.popen("cd '" .. root .. "' && find src/cui -maxdepth 1 -name '*.titan' | LC_ALL=C sort")
  for path in list:lines() do
    local text = util.read_file(root .. "/" .. path) or ""
    if not text:match("^%-%-%-? ?GENERATED") then
      for line in text:gmatch("[^\n]+") do
        local name = line:match("^function ([%w_]+)%(") or line:match("^record ([%w_]+)")
          or line:match("^const ([%w_]+)") or line:match("^type ([%w_]+)") or line:match("^union ([%w_]+)")
        if name then names[name] = "hand-written " .. path end
      end
    end
  end
  list:close()
  for name in pairs(emit_enums.RESERVED.cui) do names[name] = names[name] or "a reserved root name" end
  return names
end

local function generate(opts)
  local root = opts.root
  local fixture = opts.fixture
  local base = fixture or root
  local api_path = base .. (fixture and "/cui-api.json" or "/gen/cui-api.json")
  local abi_path = base .. (fixture and "/cui-abi.json" or "/gen/cui-abi.json")
  local ov = load_overrides(fixture and (fixture .. "/overrides.lua") or (root .. "/tools/overrides.lua"))
  emit_enums.setup(ov, json)

  local m = model.load({ api = api_path, abi = abi_path, root = root })
  local c = classify.run(m, ov, root)

  local used = setmetatable({}, { __index = function(t, k) local v = {}; rawset(t, k, v); return v end })
  local intros = fixture and {} or dofile(root .. "/tools/module_intros.lua")
  local notes = fixture and { neutral = {}, views = {} } or dofile(root .. "/tools/browser_notes.lua")
  local ctx = {
    m = m, c = c, ov = ov, errs = util.errors(), used = used, records = {}, adjacency = {},
    worklist = { index = {}, extents = {}, formats = {}, retention = {} }, adapters = {}, pending = {},
    pinned = fixture and {} or load_pinned(root .. "/gen/api-surface.phase2.json"),
    view_names = {}, browser_notes = notes, used_notes = {}, missing_neutral = {}, used_pins = {},
  }
  for mod, why in pairs(ov.pending_modules) do
    if not classify.GENERATED[mod] then util.fail("overrides.pending_modules: " .. mod .. " is not generated") end
    ctx.pending[mod] = why
  end

  -- plans: every generated view; errors of pending modules are deferred
  local real_errs, real_wl = ctx.errs, ctx.worklist
  local deferred = util.errors()
  ctx.worklist_deferred = { index = {}, extents = {}, formats = {}, retention = {} }
  local plans = {}
  -- C calls bound as constructors or methods of state types (§4.6)
  ctx.state_syms = {}
  for sname, spec in pairs(ov.state_types) do
    if spec.new ~= "fields" then ctx.state_syms[spec.new] = sname end
    for sym in pairs(spec.ops or {}) do ctx.state_syms[sym] = sname end
  end
  for _, vname in ipairs(m.view_names) do
    local e = c.view[vname]
    local s1 = m.views[vname].symbols[1]
    if e.kind == "gen" and e.class == "gen" and ctx.state_syms[s1] then
      plans[vname] = { kind = "state_op", module = e.module, state = ctx.state_syms[s1], calls = {} }
      used.helper[vname] = ov.helper[vname] and true or nil
      -- the state type's constructor or method is the view's public function (coverage paths)
      local spec = ov.state_types[ctx.state_syms[s1]]
      local tname = spec.name .. (spec.new == s1 and ".new" or (":" .. (spec.ops or {})[s1]))
      ctx.view_names[vname] = { "cui." .. e.module .. "." .. tname }
    elseif e.kind == "gen" and (e.class == "gen" or e.class == "fixed_view" or e.class == "scope") then
      ctx.errs = ctx.pending[e.module] and deferred or real_errs
      ctx.worklist = ctx.pending[e.module] and ctx.worklist_deferred or real_wl
      local v = m.views[vname]
      if e.class == "scope" then
        local fam = c.family[e.family]
        plans[vname] = { kind = "scope", family = fam, module = e.module,
          calls = { plan.call(ctx, vname, fam.begin, "begin", fam.name), plan.call(ctx, vname, fam.end_, "end", fam.name) } }
      else
        local p = plan.call(ctx, vname, v.symbols[1], "call")
        p.tname = types.ovget(ctx, "names", vname) or vname:gsub("^cui_", "")
        plans[vname] = { kind = "call", module = e.module, calls = { p } }
      end
    end
  end
  ctx.errs, ctx.worklist = real_errs, real_wl

  -- records (owners over the full model) and adapters
  ctx.errs_deferred = deferred
  plan.owners(ctx)
  plan.records(ctx, plans)
  require("gen.prose").setup(ctx, plans, json)
  for _, vname in ipairs(m.view_names) do
    local pl = plans[vname]
    if pl then
      for _, p in ipairs(pl.calls) do
        local kinds, tramp_param = {}, nil
        local function scan(items)
          for _, it in ipairs(items) do
            if it.class == "callback" then
              kinds[#kinds + 1] = it.cname
              if not it.opt then tramp_param = it.cname end
            end
          end
        end
        scan(p.items)
        if p.opts then scan(p.opts.items) end
        if #kinds > 0 then
          ctx.adapters[p.sym] = { kinds = kinds, helper = p.helper, tramp_param = tramp_param,
            tramp = tramp_param and (function()
              for _, it in ipairs(p.items) do if it.cname == tramp_param then return "compare_tramp" == it.cb.tramp
                and "compare_tramp" or it.cb.tramp end end
            end)() }
        end
      end
    end
  end
  for sym, why in pairs(ov.callback_ops) do
    if not m.fns[sym] then real_errs.add("overrides.callback_ops: %s is not a C function", sym)
    elseif ctx.adapters[sym] then real_errs.add("overrides.callback_ops[%s]: already callback-capable", sym)
    else
      ctx.adapters[sym] = { kinds = { why.kind }, cite = why.cite }
      used.callback_ops[sym] = true
    end
  end

  if opts.report then return ctx, {}, plans, deferred end
  local OV_KEY = { index = "index", extents = "extent", formats = "format_kind", retention = "retention" }
  for _, kind in ipairs({ "index", "extents", "formats", "retention" }) do
    for where in pairs(ctx.worklist[kind]) do
      real_errs.add("%s: unclassified %s candidate (overrides.%s)", where, kind,
        OV_KEY[kind])
    end
  end
  real_errs.check("planning")

  -- emit
  local outputs = {}
  local function out(path, data) outputs[path] = data end
  local ver = m.version
  if not fixture then
    out("src/cui/enums.titan", emit_enums.enums(m.api, "include/cui/cui.h", "cui", ver))
    out("src/cui/app/enums.titan", emit_enums.enums(m.api, "include/cui/cui_app.h", "cui.app", ver))
    out("src/cui/icons/icons.titan", emit_enums.icons(m.api, ver))
  end
  local by_module = {}
  for _, vname in ipairs(m.view_names) do
    local pl = plans[vname]
    if pl then
      by_module[pl.module] = by_module[pl.module] or {}
      table.insert(by_module[pl.module], vname)
    end
  end
  local doc_entries = {}
  for _, mod in ipairs(util.sorted_keys(classify.GENERATED)) do
    if not ctx.pending[mod] and by_module[mod] then
      local intro = intros[mod] or { summary = "Generated module cui." .. mod .. ".", text = "" }
      local intro_lines = {}
      util.doc_lines(intro.summary .. "\n\n" .. intro.text, intro_lines)
      local text = emit.module(ctx, mod, by_module[mod], plans, intro_lines)
      checks.module_names(mod, text, ctx.errs)
      checks.import_dag(mod, text, ctx.errs, classify.GENERATED)
      out("src/cui/" .. mod .. "/" .. mod .. ".titan", text)
      doc_entries[mod] = ctx.mod.doc_entries
      for _, d in ipairs(ctx.mod.doc_entries) do
        if d.kind == "function" and d.view then
          ctx.view_names[d.view] = ctx.view_names[d.view] or {}
          table.insert(ctx.view_names[d.view], "cui." .. mod .. "." .. d.name)
        end
      end
      if not fixture then
        out("doc/reference/cui-" .. mod .. ".md", emit_docs.page(mod, intro, ver, ctx.mod.doc_entries))
      end
    end
  end
  if not fixture then
    local pinned = json.decode(util.read_file(root .. "/gen/api-surface.phase2.json"))
    for path, text in pairs(emit_compat.outputs(pinned)) do out(path, text) end
  end
  local root_records = emit.root_records(ctx)
  checks.module_names("cui", root_records, ctx.errs, hand_root_names(root))
  out("src/cui/records.titan", root_records)
  out("src/cui/adapters.titan", emit.adapters_file(ctx))

  -- coverage
  if not fixture then
    local hand = {}
    local list = io.popen("cd '" .. root .. "' && find src/cui -name '*.titan' | LC_ALL=C sort")
    for path in list:lines() do
      if not outputs[path] then
        local generated = false
        local text = util.read_file(root .. "/" .. path) or ""
        if text:match("^%-%- GENERATED by tools/gen_cui_bindings%.lua") then generated = true end
        local mod = path:match("^src/cui/([%w_]+)/")
        if mod and classify.GENERATED[mod] and not ctx.pending[mod] then generated = true end
        if not generated then hand[path] = text end
      end
    end
    list:close()
    local cov = coverage.build(ctx, outputs, hand)
    if #ctx.missing_neutral > 0 then
      table.sort(ctx.missing_neutral)
      real_errs.add("native-only C symbols need tools/browser_notes.lua `neutral` semantics: %s",
        table.concat(ctx.missing_neutral, ", "))
    end
    for sym in pairs(notes.neutral) do
      if not ctx.used_notes[sym] then real_errs.add("browser_notes.neutral[%s] describes no native-only symbol", sym) end
    end
    out("gen/coverage.json", coverage.encode(cov))
  end

  -- the provider root lists name exactly the emitted generated modules
  if not fixture then
    local src = dofile(root .. "/scripts/cui_sources.lua")
    for _, list_name in ipairs({ "roots", "browser_roots" }) do
      local listed = {}
      for _, r in ipairs(src[list_name]) do listed[r] = true end
      for _, mod in ipairs(util.sorted_keys(classify.GENERATED)) do
        local want = not ctx.pending[mod]
        if want and not listed["cui." .. mod] then
          real_errs.add("scripts/cui_sources.lua %s lacks the generated module cui.%s", list_name, mod)
        elseif not want and listed["cui." .. mod] then
          real_errs.add("scripts/cui_sources.lua %s lists cui.%s, which is pending (not emitted)", list_name, mod)
        end
      end
    end
  end

  -- every curated entry must change something (full runs only)
  if next(ctx.pending) == nil then
    for _, key in ipairs(TRACKED) do
      for unit in pairs(ov[key]) do
        if not used[key][unit] then real_errs.add("overrides.%s[%s] changes nothing", key, tostring(unit)) end
      end
    end
  end
  return ctx, outputs, plans, deferred
end

------------------------------------------------------------------------------------------ main

local function first_difference(current, data)
  local cur_lines, new_lines = {}, {}
  for l in (current .. "\n"):gmatch("(.-)\n") do cur_lines[#cur_lines + 1] = l end
  for l in (data .. "\n"):gmatch("(.-)\n") do new_lines[#new_lines + 1] = l end
  local n = 1
  while cur_lines[n] == new_lines[n] and n <= math.max(#cur_lines, #new_lines) do n = n + 1 end
  return n, cur_lines[n], new_lines[n]
end

local function main()
  local opts = parse_args(arg)
  local ctx, outputs, _, deferred = generate(opts)

  if opts.report then
    local kind = opts.report
    local list
    local function both(k)
      local u = {}
      for w in pairs(ctx.worklist[k]) do u[w] = true end
      for w in pairs(ctx.worklist_deferred[k]) do u[w] = true end
      return util.sorted_keys(u)
    end
    if kind == "index-candidates" then list = both("index")
    elseif kind == "extents" then list = both("extents")
    elseif kind == "formats" then list = both("formats")
    elseif kind == "retention" then list = both("retention")
    elseif kind == "adjacency" then
      list = {}
      for _, k in ipairs(util.sorted_keys(ctx.adjacency)) do list[#list + 1] = k .. " " .. ctx.adjacency[k] end
    elseif kind == "deferred" then
      deferred.check("deferred (pending modules)")
      list = {}
    else util.fail("unknown report " .. kind) end
    for _, l in ipairs(list) do io.write(l, "\n") end
    os.exit(0)
  end

  ctx.errs.check("generation")

  local root = opts.fixture and (opts.fixture .. "/golden") or opts.root
  local drift = 0
  for _, path in ipairs(util.sorted_keys(outputs)) do
    local data = outputs[path]
    local full = root .. "/" .. path
    if opts.check then
      local current = util.read_file(full)
      if current ~= data then
        drift = drift + 1
        if current then
          local n, a, b = first_difference(current, data)
          io.stderr:write(string.format("gen_cui_bindings: %s is out of date (first difference at line %d:\n- %s\n+ %s)\n",
            path, n, tostring(a), tostring(b)))
        else
          io.stderr:write("gen_cui_bindings: ", path, " is out of date (missing)\n")
        end
      end
    else
      local dir = full:match("^(.*)/[^/]+$")
      os.execute("mkdir -p '" .. dir .. "'")
      if util.read_file(full) ~= data then util.write_file(full, data); io.write("wrote ", path, "\n") end
    end
  end
  if opts.check then
    if drift > 0 then
      io.stderr:write("gen_cui_bindings: run `make gen` and commit the result\n")
      os.exit(1)
    end
    io.write("gen_cui_bindings: generated files are up to date\n")
  end
  if deferred.count() > 0 then
    local pend = util.sorted_keys(ctx.pending)
    io.write(string.format("gen_cui_bindings: %d marshalling issue(s) deferred in pending modules (%s)\n",
      deferred.count(), table.concat(pend, ", ")))
  end
end

main()
