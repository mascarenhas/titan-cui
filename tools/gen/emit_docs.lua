-- doc/reference/cui-<module>.md for the generated Tier 2 modules (design §6): generated from the
-- catalog and ABI with the same signatures as the emitted source, never edited by hand.

local docs = {}

local function para(text)
  if not text then return nil end
  return (text:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end

-- entries: { { kind = "function"|"record", name, head = {lines}, summary, sym, header, allocates, browser,
--   params = {{name, doc}}, rets = {{type, doc}}, fields = {lines} } } in source order.
function docs.page(module, intro, version, entries)
  local out = {}
  local function add(s) out[#out + 1] = s end
  add("# `cui." .. module .. "`")
  add("")
  add(intro.summary)
  add("")
  add(intro.text)
  add("")
  add("```titan signature")
  add("local " .. module .. " = import \"cui." .. module .. "\"")
  add("```")
  add("")
  add("This page is generated from CUI " .. version .. " (`gen/cui-api.json`, `gen/cui-abi.json`) by " ..
    "`tools/gen_cui_bindings.lua`. Every option is an optional named parameter; out-parameters come back as " ..
    "extra results after the C return value. Indexes are 1-based (0 = none) unless a parameter says otherwise.")
  add("")
  add("Each function lists its *wrapper result allocations*: the Titan heap objects the binding creates for " ..
    "its results (returned arrays, strings and result records) and, for the functions without a `ui`, " ..
    "its temporary owned C arrays. They do not include CUI's own frame-arena " ..
    "and widget-state memory, the native storage of open scopes and callbacks, or what your callbacks allocate.")
  local records, functions = {}, {}
  for _, e in ipairs(entries) do
    if e.kind == "record" then records[#records + 1] = e else functions[#functions + 1] = e end
  end
  if #records > 0 then
    add("")
    add("## Records")
    for _, e in ipairs(records) do
      add("")
      add("### `" .. e.name .. "`")
      add("")
      add(para(e.summary))
      add("")
      add("```titan signature")
      for _, l in ipairs(e.head) do add(l) end
      add("```")
      add("")
      add("C: `" .. e.sym .. "` (`" .. e.header .. "`)")
    end
  end
  add("")
  add("## Functions")
  for _, e in ipairs(functions) do
    add("")
    add("### `" .. e.name .. "`")
    add("")
    add(para(e.summary) or "CUI component.")
    add("")
    add("```titan signature")
    for _, l in ipairs(e.head) do add(l) end
    add("```")
    local params = {}
    for _, p in ipairs(e.params or {}) do
      if p.doc then params[#params + 1] = "- `" .. p.name .. "`: " .. para(p.doc) end
    end
    if #params > 0 then
      add("")
      for _, l in ipairs(params) do add(l) end
    end
    local rets = {}
    for _, r in ipairs(e.rets or {}) do
      if r.doc then rets[#rets + 1] = para(r.doc) end
    end
    if #rets > 0 then
      add("")
      add("Returns: " .. table.concat(rets, "; ") .. ".")
    end
    add("")
    add("C: " .. e.sym .. ". Wrapper result allocations: " .. e.allocates .. ".")
    if e.browser then
      add("")
      add("Browser: " .. e.browser)
    end
  end
  return table.concat(out, "\n") .. "\n"
end

return docs
