#!/usr/bin/env lua
-- Self-test of the component generator (design §5): the emitter runs over a mini catalog/ABI pair
-- and its output must match the reviewed golden tree byte for byte.
--
--   lua tools/gen_cui_bindings_selftest.lua            compare tools/selftest/golden with the emitter
--   lua tools/gen_cui_bindings_selftest.lua --update   rewrite the golden (commit it with an explained diff)
--   lua tools/gen_cui_bindings_selftest.lua --refresh  rebuild the fixture from gen/*.json and tools/overrides.lua
--
-- The fixture (tools/selftest/{cui-api.json,cui-abi.json,overrides.lua}) is a slice of the real inputs:
-- the views in FIXTURE_VIEWS, every struct they reach, every enum and typedef, and the overrides
-- entries those units use (unused entries are pruned, so the fixture never carries dead curation).

package.path = "tools/?.lua;" .. package.path
local json = require("json")
local util = require("gen.util")
local coverage = require("gen.coverage")

local DIR = "tools/selftest"

-- One view per shape the golden must cover (design §5).
local FIXTURE_VIEWS = {
  "cui_dot_chart",        -- index `hovered` (+1) fresh and `into`; checked printf formats
  "cui_line_chart",       -- a second module sharing ChartAnnotation: the record lives in root `cui`
  "cui_event_track",      -- widget-state `selected`; times in/out with capacity clamping; label callback
  "cui_tree_table_begin", "cui_tree_table_end",   -- callback family through root adapters; label stored for end
  "cui_tree_table_row",
  "cui_curve_eval",       -- helper with owned temporaries (record array)
  "cui_diff_compute",     -- byte-counted inputs; output buffer with written ~= total; out record
  "cui_prop_vec3",        -- fixed {float} of 3
  "cui_checkbox",         -- a value or cell out-parameter (Phase 1 pinned parameter order)
  "cui_tree_sort",        -- a helper with a comparison callback (named by the tree table's docs)
  "cui_log_init", "cui_log_append_text", "cui_log_clear", "cui_log_get", "cui_log_view",  -- a state type
  "cui_kanban_card_begin", "cui_kanban_card_end",   -- an `always` family with a bool payload
  "cui_curve_editor",     -- a writable record span: {CurveKey} + capacity, C grows and shrinks it
}

local function sorted_set(t)
  local out = {}
  for k in pairs(t) do out[#out + 1] = k end
  table.sort(out)
  return out
end

-- JSON writer that keeps the catalog's nulls.
local function to_json(v)
  local function fix(x)
    if x == json.null then return nil end
    if type(x) ~= "table" then return x end
    local t = {}
    local n = #x
    if n > 0 then
      for i = 1, n do t[i] = x[i] == json.null and "\0NULL\0" or fix(x[i]) end
    else
      for k, y in pairs(x) do t[k] = y == json.null and "\0NULL\0" or fix(y) end
    end
    return t
  end
  return (coverage.encode(fix(v)):gsub('"\\u0000NULL\\u0000"', "null"))
end

-- Lua writer for the pruned overrides (deterministic, sorted keys).
local function to_lua(v, indent)
  indent = indent or ""
  local t = type(v)
  if t == "string" then return string.format("%q", v) end
  if t ~= "table" then return tostring(v) end
  local n = #v
  if n > 0 then
    local parts = {}
    for i = 1, n do parts[i] = indent .. "  " .. to_lua(v[i], indent .. "  ") end
    return "{\n" .. table.concat(parts, ",\n") .. ",\n" .. indent .. "}"
  end
  local keys = sorted_set(v)
  if #keys == 0 then return "{}" end
  local parts = {}
  for _, k in ipairs(keys) do
    local key = (type(k) == "string" and k:match("^[%a_][%w_]*$")) and k or ("[" .. to_lua(k) .. "]")
    parts[#parts + 1] = indent .. "  " .. key .. " = " .. to_lua(v[k], indent .. "  ")
  end
  return "{\n" .. table.concat(parts, ",\n") .. ",\n" .. indent .. "}"
end

local LUA = arg[-1] or "lua"
local function q(s) return "'" .. s:gsub("'", "'\\''") .. "'" end

local function run(args)
  local cmd = q(LUA) .. " tools/gen_cui_bindings.lua " .. args .. " 2>&1"
  local p = io.popen(cmd)
  local text = p:read("a")
  local ok = p:close()
  return ok, text
end

------------------------------------------------------------------------------------------ refresh

local function struct_names_of(t, out)
  for name in t:gmatch("cui_[%w_]+") do out[name] = true end
end

local function refresh()
  local api = json.decode(util.read_file("gen/cui-api.json"))
  local abi = json.decode(util.read_file("gen/cui-abi.json"))
  local views, syms = {}, {}
  for _, v in ipairs(FIXTURE_VIEWS) do
    local c = api.calls[v] or util.fail("fixture view " .. v .. " is not in gen/cui-api.json")
    views[v] = c
    for _, s in ipairs(c.symbols) do syms[s] = true end
  end
  -- structs reached from the symbols (parameters, returns, members), transitively
  local structs = {}
  local function reach(text)
    local found = {}
    struct_names_of(text, found)
    for name in pairs(found) do
      if abi.structs[name] and not structs[name] then
        structs[name] = true
        for _, m in ipairs(abi.structs[name].members) do reach(m.type) end
      end
    end
  end
  for s in pairs(syms) do
    local f = abi.functions[s] or util.fail("fixture symbol " .. s .. " has no C declaration")
    reach(f.returns)
    for _, p in ipairs(f.params) do reach(p.type) end
  end
  -- the mini catalog
  local mini = {}
  for k, v in pairs(api) do mini[k] = v end
  mini.calls, mini.functions, mini.opts_structs, mini.data_structs, mini.pages = {}, {}, {}, {}, {}
  for v, c in pairs(views) do
    mini.calls[v] = c
    if c.page ~= json.null and api.pages[c.page] then mini.pages[c.page] = api.pages[c.page] end
  end
  for s in pairs(syms) do mini.functions[s] = api.functions[s] end
  for s in pairs(structs) do
    if api.opts_structs[s] then mini.opts_structs[s] = api.opts_structs[s] end
    if api.data_structs[s] then mini.data_structs[s] = api.data_structs[s] end
  end
  local mabi = { schema = abi.schema, typedefs = abi.typedefs, opaque = abi.opaque, enums = abi.enums,
                 functions = {}, structs = {} }
  for k, v in pairs(abi) do if mabi[k] == nil and k ~= "functions" and k ~= "structs" then mabi[k] = v end end
  for s in pairs(syms) do mabi.functions[s] = abi.functions[s] end
  for s in pairs(structs) do mabi.structs[s] = abi.structs[s] end
  os.execute("mkdir -p " .. DIR)
  util.write_file(DIR .. "/cui-api.json", to_json(mini))
  util.write_file(DIR .. "/cui-abi.json", to_json(mabi))

  -- overrides: keep entries naming a fixture unit, then prune what the emitter reports unused
  local ov = dofile("tools/overrides.lua")
  local names = {}
  for v in pairs(views) do names[v] = true end
  for s in pairs(syms) do names[s] = true end
  for s in pairs(structs) do names[s] = true end
  for t in pairs(abi.typedefs) do names[t] = true end
  local function relevant(key)
    if type(key) ~= "string" then return true end
    local head = key:match("^([%w_]+)")
    if head and head:match("^cui_") then return names[head] == true end
    return true
  end
  local GLOBAL = { header_module = true, skip_enums = true, skip_constants = true, extra_constants = true,
                   pending_modules = false, structs = true, typedefs = true }
  local pruned = {}
  for key, tbl in pairs(ov) do
    if key == "pending_modules" then
      pruned[key] = {}
    elseif type(tbl) ~= "table" or (GLOBAL[key] and key ~= "structs" and key ~= "typedefs") then
      pruned[key] = tbl
    else
      local keep = {}
      for k, v in pairs(tbl) do
        if type(k) == "number" then
          if type(v) ~= "string" or relevant(v) then keep[#keep + 1] = v end
        elseif relevant(k) then
          keep[k] = v
        end
      end
      pruned[key] = keep
    end
  end
  local function write_ov()
    util.write_file(DIR .. "/overrides.lua", "-- GENERATED by tools/gen_cui_bindings_selftest.lua --refresh: the overrides the fixture uses.\n" ..
      "return " .. to_lua(pruned) .. "\n")
  end
  write_ov()
  -- iterate: drop entries reported as changing nothing or naming units outside the fixture
  for _ = 1, 8 do
    local _, text = run("--fixture " .. DIR .. " --check")
    local dropped = 0
    for key, unit in text:gmatch("overrides%.([%w_]+)%[([^%]]+)%] changes nothing") do
      if pruned[key] and pruned[key][unit] ~= nil then pruned[key][unit] = nil; dropped = dropped + 1 end
    end
    for key, unit in text:gmatch("overrides%.([%w_]+): ([%w_%-]+) is not a") do
      if pruned[key] and pruned[key][unit] ~= nil then pruned[key][unit] = nil; dropped = dropped + 1 end
    end
    if dropped == 0 then break end
    write_ov()
  end
  io.write("gen_cui_bindings_selftest: fixture refreshed (", #FIXTURE_VIEWS, " views, ",
    #sorted_set(structs), " structs)\n")
end

------------------------------------------------------------------------------------------ cases

-- A copy of the fixture, edited by `edit(api, abi, ov)`, generated with --check; `source` edits
-- the overrides source text instead (a key listed twice cannot be expressed as a Lua table).
local function fixture_case(edit, source)
  local api = json.decode(util.read_file(DIR .. "/cui-api.json"))
  local abi = json.decode(util.read_file(DIR .. "/cui-abi.json"))
  local ov = dofile(DIR .. "/overrides.lua")
  if edit then edit(api, abi, ov) end
  local tmp = os.tmpname()
  os.remove(tmp)
  os.execute("mkdir -p '" .. tmp .. "/golden' && cp -r '" .. DIR .. "/golden/.' '" .. tmp .. "/golden/'")
  util.write_file(tmp .. "/cui-api.json", to_json(api))
  util.write_file(tmp .. "/cui-abi.json", to_json(abi))
  local ovtext = "return " .. to_lua(ov) .. "\n"
  if source then ovtext = source(ovtext) end
  util.write_file(tmp .. "/overrides.lua", ovtext)
  local ok, text = run("--fixture '" .. tmp .. "' --check")
  os.execute("rm -rf '" .. tmp .. "'")
  return ok, text
end

-- Design §8.2 failure cases: each must fail with exactly this message (a substring of the output).
local CASES = {
  { "unclassified unit", "view cui_curve_eval (section \"Curve and gradient editors\") is unclassified",
    function(api) api.calls.cui_curve_eval.category = json.null end },
  { "missing extent", "cui_dot_series.values: unclassified extents candidate (overrides.extent)",
    function(_, _, ov) ov.extent["cui_dot_series.values"] = nil end },
  { "missing index", "cui_dot_chart_result.hovered: unclassified index candidate (overrides.index)",
    function(_, _, ov) ov.index["cui_dot_chart_result.hovered"] = nil end },
  { "missing format", "cui_dot_chart_opts.format: unclassified formats candidate (overrides.format_kind)",
    function(_, _, ov) ov.format_kind["cui_dot_chart_opts.format"] = nil end },
  { "missing retention", "cui_tree_table_begin_ex.cursor: unclassified retention candidate (overrides.retention)",
    function(_, _, ov) ov.retention.cui_tree_table_begin_ex.params.cursor = nil end },
  { "missing scope policy", "manual scope family kanban_card",
    function(_, _, ov) ov.scope_policy.kanban_card = nil end },
  { "unknown callback type", "callback type `cui_axis_label_fn` has no overrides.callbacks entry",
    function(_, _, ov) ov.callbacks.cui_axis_label_fn = nil end },
  { "dangling override", "overrides.index[cui_dot_chart_result.nowhere] changes nothing",
    function(_, _, ov) ov.index["cui_dot_chart_result.nowhere"] = { kind = "count" } end },
  { "duplicate override", "overrides.index: cui_dot_chart_result.hovered is listed twice", nil,
    function(text)
      return (text:gsub('(\n    %["cui_dot_chart_result%.hovered"%] = )', '\n    ["cui_dot_chart_result.hovered"] = { kind = "count" },%1', 1))
    end },
  { "wrongly scoped override", "overrides.module_of[cui_curve_eval]: `hand:nowhere` is not a hand module",
    function(_, _, ov) ov.module_of.cui_curve_eval = "hand:nowhere" end },
  { "retention without a cite", "overrides.retention[cui_tree_table_begin_ex].cursor: needs a verdict",
    function(_, _, ov) ov.retention.cui_tree_table_begin_ex.params.cursor.cite = nil end },
  { "collision", "cui.data: generated name diff_compute is declared twice",
    function(_, _, ov) ov.names = ov.names or {}; ov.names.cui_curve_eval = "diff_compute" end },
  { "unclassified int return", "cui_tree_sort.return: unclassified index candidate (overrides.index)",
    function(_, _, ov) ov.index["cui_tree_sort.return"] = nil end },
  { "C name left in prose", "cui_curve_eval(summary): prose names the C identifier cui_nowhere (add overrides.doc_names)",
    function(api) api.calls.cui_curve_eval.summary = "Like cui_nowhere." end },
  { "NULL in prose for a required slot", "cui_curve_eval(summary): prose says NULL but the Titan slot is not optional",
    function(api) api.calls.cui_curve_eval.summary = "NULL means none." end },
  { "C -1 left in a record summary", "cui_curve_key: the record's C doc states -1",
    function(api) api.data_structs.cui_curve_key.doc = "A key, or -1." end },
  { "writable record span left uncurated (F78)", "cui_curve_editor.keys: unclassified extents candidate (overrides.extent)",
    function(_, _, ov) ov.extent["cui_curve_editor.keys"] = nil end },
  { "writable scalar span left uncurated", "cui_event_track.times: unclassified extents candidate (overrides.extent)",
    function(_, _, ov) ov.extent["cui_event_track.times"] = nil end },
  { "struct pointer beside a count, no verdict", "cui_diff_compute.stats: unclassified extents candidate (overrides.extent)",
    function(_, _, ov) ov.extent["cui_diff_compute.stats"] = nil end },
  { "single-record verdict without a cite", "overrides.extent[cui_diff_compute.stats]: `single = true` needs a cite",
    function(_, _, ov) ov.extent["cui_diff_compute.stats"].cite = nil end },
  { "catalog enum entry deleted (P3C-7)", "enum constant CUI_ACCENT_VIOLET (cui_accent): in C but not in the catalog",
    function(api)
      local kept = {}
      for _, v in ipairs(api.enums.cui_accent.values) do if v.name ~= "CUI_ACCENT_VIOLET" then kept[#kept + 1] = v end end
      api.enums.cui_accent.values = kept
    end },
  { "catalog/ABI mismatch (F16 `unsigned flags`)",
    "cui_diff_compute parameter 5: catalog name s, C name flags",
    function(api) api.functions.cui_diff_compute.params[5] = { name = "s", type = "unsigned flag" } end },
  { "misspelled closure-results family", "overrides.closure_results[kanban_crad] changes nothing",
    function(_, _, ov)
      ov.closure_results = ov.closure_results or {}
      ov.closure_results.kanban_crad = { cite = "a typo", summary = "Nothing." }
    end },
  { "closure-results form without a cite", "overrides.closure_results[kanban_card]: needs a cite",
    function(_, _, ov)
      ov.closure_results = ov.closure_results or {}
      ov.closure_results.kanban_card = { summary = "A card as a managed scope." }
    end },
  { "closure-results form without a summary", "overrides.closure_results[kanban_card]: needs a summary",
    function(_, _, ov)
      ov.closure_results = ov.closure_results or {}
      ov.closure_results.kanban_card = { cite = "cui.h" }
    end },
}

-- §4 classes the golden must exercise, by a marker of their emitted shape.
local CLASSES = {
  { "string (cstr, NUL refused)", "cui.cstr(raw, op, " },
  { "byte-counted input", "#old_text" },
  { "fixed {float} of 3", "must have 3 entries" },
  { "output buffer, written ~= total", "hunks_n" },
  { "in/out array with capacity and clamping", "times_n > capacity" },
  { "writable record span", "keys_c[k - 1] = c_curve_key(raw, op, keys[k])" },
  { "value or cell out-parameter", "_cell ~= nil" },
  { "widget-state null default", "if selected ~= nil then" },
  { "index +1 / -1", " - 1" },
  { "printf format precheck", "cui.check_format(op, " },
  { "result into or fresh", "into ~= nil" },
  { "root record (shared)", "cui.ChartAnnotation" },
  { "callback adapter", "cui.call_cui_" },
  { "scope stack reserve/opened/finish", "cui.scope_reserve(ui, " },
  { "writable borrow", "cui.scope_borrow(ui, e, op, " },
  { "always family bool payload", "function begin_kanban_card(ui: cui.Context, card_id: integer): boolean" },
  { "helper owned temporaries", "h_alloc(keep, " },
  { "state type", "record LogBuffer" },
  { "C names in prose become Titan names", "`cui.FILL`, `cui.FIT`, `cui.px(n)` or `cui.pct(n)`" },
  { "helper comparison callback", "cui.compare_user(" },
  { "helper borrow across the comparator", "if cui.helper_borrowed(1) ~= nil then" },
  { "family unwinder", "local function unwind_" },
  { "managed closure end by serial", "cui.scope_end_managed(ui, serial, op)" },
}

local function golden_text()
  local all = {}
  local p = io.popen("find " .. DIR .. "/golden -type f | LC_ALL=C sort")
  for path in p:lines() do all[#all + 1] = util.read_file(path) end
  p:close()
  return table.concat(all, "\n")
end

local function check_cases()
  local failed = 0
  for _, c in ipairs(CASES) do
    local ok, text = fixture_case(c[3], c[4])
    if ok or not text:find(c[2], 1, true) then
      failed = failed + 1
      io.stderr:write("selftest case \"", c[1], "\": expected failure with \"", c[2], "\", got:\n", text, "\n")
    end
  end
  -- import DAG: a generated module naming a sibling's type, or importing it
  local errs = util.errors()
  local checks = require("gen.checks")
  checks.import_dag("planning", 'local data = import "cui.data.titan"\nlocal x: cui.data.GridColumn\n', errs,
    { planning = true, data = true })
  local msgs = {}
  errs.each(function(m) msgs[#msgs + 1] = m end)
  local want = { "cui.planning: imports cui.data.titan (import DAG",
                 "cui.planning: names a type of the generated sibling cui.data (import DAG" }
  for _, w in ipairs(want) do
    local hit = false
    for _, m in ipairs(msgs) do if m:find(w, 1, true) then hit = true end end
    if not hit then failed = failed + 1; io.stderr:write("selftest case \"import DAG\": missing \"", w, "\"\n") end
  end
  -- per-view public paths (P3C-7): a sibling's edge never stands in for a view's own function,
  -- and a symbol reached only through private helpers has no public path
  local function path_errors(texts, specs, reached)
    local blocks = {}
    for _, path in ipairs(util.sorted_keys(texts)) do
      for _, b in ipairs(coverage.function_blocks(texts[path])) do
        b.module, b.target = coverage.module_of_path(path), coverage.target_of(path)
        b.full = b.module .. "." .. b.name
        blocks[#blocks + 1] = b
      end
    end
    local perrs = util.errors()
    coverage.view_paths(specs, coverage.prove(blocks), reached, perrs)
    local list = {}
    perrs.each(function(m) list[#list + 1] = m end)
    return table.concat(list, "\n")
  end
  local vec = "function prop_vec2(ui: cui.Context): boolean\n  const raw = cui.raw_of(ui)\n  return %s\nend\n\n" ..
    "function prop_vec3(ui: cui.Context): boolean\n  const raw = cui.raw_of(ui)\n  return ffi.cui_prop_vec_ex(raw, 3)\nend\n"
  local vspecs = {
    { name = "cui_prop_vec2", kind = "gen", class = "fixed_view", module = "cui.data", syms = { "cui_prop_vec_ex" },
      fns = { "cui.data.prop_vec2" } },
    { name = "cui_prop_vec3", kind = "gen", class = "fixed_view", module = "cui.data", syms = { "cui_prop_vec_ex" },
      fns = { "cui.data.prop_vec3" } },
  }
  local app = "local function App:bounded_frame(): boolean\n  return ffi.cui_app_frame_wait(self.raw, 0) ~= 0\nend\n\n" ..
    "function App:frame(): boolean\n  return %s\nend\n"
  local aspecs = { { name = "cui_app_frame_wait", kind = "hand", class = "hand", module = "cui.app",
                     syms = { "cui_app_frame_wait" } } }
  local function native_only(_, target) return target == "native" end
  local path_cases = {
    { "sibling edge deleted", "view cui_prop_vec2: none of cui.data.prop_vec2 reaches cui_prop_vec_ex on native",
      path_errors({ ["src/cui/data/data.titan"] = vec:format("true") }, vspecs, native_only) },
    { "public-to-private path deleted", "hand view cui_app_frame_wait: cui_app_frame_wait is reached on native only through private functions",
      path_errors({ ["src/cui/app/app.native.titan"] = app:format("true") }, aspecs, native_only) },
  }
  for _, pc in ipairs(path_cases) do
    if not pc[3]:find(pc[2], 1, true) then
      failed = failed + 1
      io.stderr:write("selftest case \"", pc[1], "\": expected \"", pc[2], "\", got:\n", pc[3], "\n")
    end
  end
  -- and the intact sources prove both
  local intact = path_errors({ ["src/cui/data/data.titan"] = vec:format("ffi.cui_prop_vec_ex(raw, 2)"),
                               ["src/cui/app/app.native.titan"] = app:format("self:bounded_frame()") },
                             { vspecs[1], vspecs[2], aspecs[1] }, native_only)
  if intact ~= "" then failed = failed + 1; io.stderr:write("selftest: intact paths reported:\n", intact, "\n") end
  -- negative witnesses (P3C-7): strings/comments and plain calls never resolve to methods
  local fake = [[
local function state_error()
  -- frame() in a comment is not a call
  fail("frame.closed", "outside frame (call begin_frame first)")
end
function Context:begin_frame()
  ffi.cui_begin_frame(self.raw, 0.0)
end
function Context:frame()
  self:begin_frame()
end
function Context:dpi_scale(): float
  state_error()
  return ffi.cui_dpi_scale(self.raw)
end
]]
  local fblocks = {}
  for _, b in ipairs(coverage.function_blocks(fake)) do
    b.module, b.target = "cui", "shared"
    b.full = "cui." .. b.name
    fblocks[#fblocks + 1] = b
  end
  local fproof = coverage.prove(fblocks)
  if fproof.reaches("cui.Context:dpi_scale", "cui_begin_frame", "native") then
    failed = failed + 1
    io.stderr:write("selftest: false witness: Context:dpi_scale reached cui_begin_frame through prose/method aliasing\n")
  end
  if not fproof.reaches("cui.Context:begin_frame", "cui_begin_frame", "native")
    or not fproof.reaches("cui.Context:frame", "cui_begin_frame", "native") then
    failed = failed + 1
    io.stderr:write("selftest: real Context:begin_frame / Context:frame witness lost\n")
  end
  -- determinism: two generations of the fixture are byte-identical
  local outs = {}
  for k = 1, 2 do
    local tmp = os.tmpname()
    os.remove(tmp)
    os.execute("mkdir -p '" .. tmp .. "' && cp '" .. DIR .. "/cui-api.json' '" .. DIR .. "/cui-abi.json' '" .. DIR ..
      "/overrides.lua' '" .. tmp .. "/'")
    run("--fixture '" .. tmp .. "'")
    local p = io.popen("cd '" .. tmp .. "/golden' && find . -type f | LC_ALL=C sort | xargs cat | cksum")
    outs[k] = p:read("a")
    p:close()
    os.execute("rm -rf '" .. tmp .. "'")
  end
  if outs[1] ~= outs[2] then failed = failed + 1; io.stderr:write("selftest: two generations differ\n") end
  -- §4 classes present in the golden
  local g = golden_text()
  for _, c in ipairs(CLASSES) do
    if not g:find(c[2], 1, true) then
      failed = failed + 1
      io.stderr:write("selftest: the golden lacks the class \"", c[1], "\" (marker ", c[2], ")\n")
    end
  end
  -- coverage arithmetic over the real catalog: every unit is counted exactly once
  local cov = json.decode(util.read_file("gen/coverage.json"))
  local api = json.decode(util.read_file("gen/cui-api.json"))
  local abi = json.decode(util.read_file("gen/cui-abi.json"))
  local function sum(t) local n = 0; for _, v in pairs(t) do n = n + v end; return n end
  local function count(t) local n = 0; for _ in pairs(t) do n = n + 1 end; return n end
  local arith = {
    { "views", sum(cov.counts.views), count(api.calls) },
    { "symbols", sum(cov.counts.symbols), count(abi.functions) },
    { "opts_structs", sum(cov.counts.opts_structs), count(api.opts_structs) },
    { "data_structs", sum(cov.counts.data_structs), count(api.data_structs) },
    { "typedefs", sum(cov.counts.typedefs), count(api.typedefs) },
    { "pages", sum(cov.counts.pages), count(api.pages) },
    { "categories", cov.counts.categories, #api.categories },
    { "enum groups", sum(cov.counts.enums), count(abi.enums) },
    { "gaps", cov.counts.gaps, 0 },
  }
  for _, a in ipairs(arith) do
    if a[2] ~= a[3] then
      failed = failed + 1
      io.stderr:write(string.format("selftest: coverage counts %d %s, the inputs have %d\n", a[2], a[1], a[3]))
    end
  end
  -- real gen/coverage.json negative witness (P3C-7): dpi_scale/time never appear in cui_begin_frame.paths
  local bf = cov.views.cui_begin_frame and cov.views.cui_begin_frame.paths or {}
  for _, target in ipairs({ "native", "browser" }) do
    local set = util.set(bf[target] or {})
    if set["cui.Context:dpi_scale"] or set["cui.Context:time"] then
      failed = failed + 1
      io.stderr:write("selftest: real gen/coverage.json lists dpi_scale/time in cui_begin_frame.paths." .. target .. "\n")
    end
    if not set["cui.Context:begin_frame"] or not set["cui.Context:frame"] then
      failed = failed + 1
      io.stderr:write("selftest: real gen/coverage.json lacks Context:begin_frame/frame in cui_begin_frame.paths." .. target .. "\n")
    end
  end
  return failed, #CASES + #want + #path_cases + 4 + #CLASSES + #arith
end

------------------------------------------------------------------------------------------ main

local mode = arg[1]
if mode == "--refresh" then
  refresh()
  local ok, text = run("--fixture " .. DIR)
  io.write(text)
  if not ok then os.exit(1) end
elseif mode == "--update" then
  local ok, text = run("--fixture " .. DIR)
  io.write(text)
  if not ok then os.exit(1) end
elseif mode == nil then
  local ok, text = run("--fixture " .. DIR .. " --check")
  if not ok then
    io.stderr:write(text)
    io.stderr:write("gen_cui_bindings_selftest: the emitter output differs from tools/selftest/golden\n")
    os.exit(1)
  end
  local p = io.popen("find " .. DIR .. "/golden -type f | wc -l")
  local files = tonumber(p:read("a"):match("%d+")) or 0
  p:close()
  local failed, total = check_cases()
  if failed > 0 then
    io.stderr:write(string.format("gen_cui_bindings_selftest: %d of %d checks failed\n", failed, total))
    os.exit(1)
  end
  io.write(string.format("gen_cui_bindings_selftest: golden matches (%d files); %d checks, 0 failed\n", files, total))
else
  io.stderr:write("usage: lua tools/gen_cui_bindings_selftest.lua [--update|--refresh]\n")
  os.exit(2)
end
