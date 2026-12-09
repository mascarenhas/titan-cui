-- State types (design §4.6): records that own C storage CUI keeps across calls or frames.
-- Each is declared in tools/overrides.lua `state_types[<struct>]` with
--   name      the Titan record name
--   new       "fields" (members set by the constructor) or the C init symbol
--   ops       { [C symbol] = method name }: C calls taking the state pointer first
--   setters   members the caller may set (audited against the header comments)
--   readonly  C-managed members exposed through accessors only
-- The record keeps its storage in `local const` owned fields (D26: built in `new`, never from a
-- temporary), so only `new` constructs it and the widget bindings pass `<value>.c`.
local util = require("gen.util")

local M = {}

local HEADER = "include/cui/cui.h"

local function ttype_of(ctx, ctype)
  if ctype == "float" or ctype == "double" then return "float" end
  if ctype == "bool" then return "boolean" end
  if ctype == "int" or ctype == "uint32_t" or ctype == "uint64_t" or ctype == "int64_t" or ctype == "size_t" then
    return "integer"
  end
  return nil
end

local function member(ctx, sname, name)
  for _, mem in ipairs(ctx.m.structs[sname].members) do
    if mem.name == name then return mem end
  end
  return nil
end

local function emit_accessors(ctx, sname, spec, out, errs)
  local rn = spec.name
  for _, list in ipairs({ { spec.readonly or {}, false }, { spec.setters or {}, true } }) do
    for _, name in ipairs(list[1]) do
      local mem = member(ctx, sname, name)
      local tt = mem and ttype_of(ctx, mem.type)
      if not tt then
        errs.add("state_types[%s]: member %s is not a scalar", sname, name)
      else
        local doc = mem.doc and mem.doc:gsub("%s+", " ") or name
        out[#out + 1] = ""
        out[#out + 1] = "--- " .. doc:sub(1, 1):upper() .. doc:sub(2) .. (list[2] and "" or " (read-only: CUI manages it).")
        out[#out + 1] = "function " .. rn .. ":" .. name .. "(): " .. tt
        out[#out + 1] = "  return self.c[0]." .. name
        out[#out + 1] = "end"
        if list[2] then
          out[#out + 1] = ""
          out[#out + 1] = "--- Sets `" .. name .. "`."
          out[#out + 1] = "function " .. rn .. ":set_" .. name .. "(value: " .. tt .. ")"
          out[#out + 1] = "  self.c[0]." .. name .. " = value"
          out[#out + 1] = "end"
        end
      end
    end
  end
end

-- Range check of a capacity, in Titan, before any allocation.
local function cap_check(out, op, name, max)
  out[#out + 1] = "  if " .. name .. " < 1 or " .. name .. " > " .. max .. " then"
  out[#out + 1] = "    cui.fail(" .. op .. ", \"" .. name .. " must be 1.." .. max .. " (got \" .. " .. name .. " .. \")\")"
  out[#out + 1] = "  end"
end

local TEMPLATES = {}

-- cui_node_view: x, y, zoom set by the caller; one struct.
TEMPLATES.fields = function(ctx, sname, spec, out, errs, op_prefix)
  local rn = spec.name
  local ps, sets = {}, {}
  for _, name in ipairs(spec.setters) do
    local mem = member(ctx, sname, name)
    local tt = mem and ttype_of(ctx, mem.type)
    if not tt then errs.add("state_types[%s]: setter %s is not a scalar", sname, name) else
      ps[#ps + 1] = name .. ": " .. tt .. "?"
      sets[#sets + 1] = "  if " .. name .. " ~= nil then v.c[0]." .. name .. " = " .. name .. " end"
    end
  end
  out[#out + 1] = ""
  out[#out + 1] = "--- A new " .. rn .. "; omitted members start at CUI's zero default."
  out[#out + 1] = "function " .. rn .. ".new(" .. table.concat(ps, ", ") .. "): " .. rn
  out[#out + 1] = "  const v: " .. rn .. " = { c = foreign " .. sname .. ".new_array(1) }"
  for _, l in ipairs(sets) do out[#out + 1] = l end
  out[#out + 1] = "  return v"
  out[#out + 1] = "end"
  return {}
end

-- A ring buffer initialised by `cui_<x>_init(buf, <array>, <cap>, <array>, <cap>)`.
TEMPLATES.ring = function(ctx, sname, spec, out, errs, op_prefix)
  local rn = spec.name
  local init = ctx.m.fns[spec.new]
  if not init then errs.add("state_types[%s]: init %s is not a C function", sname, spec.new); return {} end
  local storage, args, ctor = {}, { "b.c" }, {}
  local ps = init.params
  local i = 2
  while i <= #ps do
    local p, q = ps[i], ps[i + 1]
    local elem = p.type:match("^(.-) %*$")
    if not elem or not q then errs.add("state_types[%s]: init parameter %s is not array + capacity", sname, p.name); return {} end
    local cname = q.name:gsub("_cap$", "_capacity")
    storage[#storage + 1] = { field = p.name, elem = elem, cap = cname }
    ctor[#ctor + 1] = cname
    args[#args + 1] = "b." .. p.name
    args[#args + 1] = cname
    i = i + 2
  end
  out[#out + 1] = ""
  out[#out + 1] = "--- A new empty " .. rn .. " holding up to the given capacities (C `" .. spec.new .. "`)."
  local ctor_ps = {}
  for _, c in ipairs(ctor) do ctor_ps[#ctor_ps + 1] = c .. ": integer" end
  out[#out + 1] = "-- @cui_origin " .. HEADER .. "::" .. spec.new
  out[#out + 1] = "function " .. rn .. ".new(" .. table.concat(ctor_ps, ", ") .. "): " .. rn
  local op = "\"" .. op_prefix .. rn .. ".new\""
  for _, s in ipairs(storage) do cap_check(out, op, s.cap, spec.max or "16777216") end
  local fields = { "c = foreign " .. sname .. ".new_array(1)" }
  for _, s in ipairs(storage) do fields[#fields + 1] = s.field .. " = foreign " .. s.elem .. ".new_array(" .. s.cap .. ")" end
  out[#out + 1] = "  const b: " .. rn .. " = { " .. table.concat(fields, ", ") .. " }"
  out[#out + 1] = "  ffi." .. spec.new .. "(" .. table.concat(args, ", ") .. ")"
  out[#out + 1] = "  return b"
  out[#out + 1] = "end"
  return storage
end

-- Methods for ops: a byte-counted text append/write, a clear, and cui_log_get.
local function emit_op(ctx, sname, spec, sym, mname, out, errs, op_prefix)
  local rn = spec.name
  local f = ctx.m.fns[sym]
  if not f then errs.add("state_types[%s]: op %s is not a C function", sname, sym); return end
  local ps = f.params
  local doc = ctx.m.api.functions[sym] and ctx.m.api.functions[sym].doc
  out[#out + 1] = ""
  local d = doc and doc:gsub("%s+", " ") or (sym .. ".")
  local proto = {}
  util.doc_lines(d, proto)
  for k, l in ipairs(proto) do out[#out + 1] = (k == 1 and "--- " or "-- ") .. l end
  out[#out + 1] = "-- @cui_origin " .. HEADER .. "::" .. sym
  if #ps == 1 then
    out[#out + 1] = "function " .. rn .. ":" .. mname .. "()"
    out[#out + 1] = "  ffi." .. sym .. "(self.c)"
    out[#out + 1] = "end"
    return
  end
  -- (buf, data, len) or (buf, level, time, text, len)
  local last, prev = ps[#ps], ps[#ps - 1]
  if last.type == "int" and prev.type == "const char *" then
    local tparams, args = {}, { "self.c" }
    for k = 2, #ps - 2 do
      local p = ps[k]
      if p.type == "cui_log_level" then tparams[#tparams + 1] = p.name .. ": cui.LogLevel"; args[#args + 1] = p.name
      elseif p.type == "double" then tparams[#tparams + 1] = p.name .. ": float?"; args[#args + 1] = p.name .. "_v"
      else errs.add("state_types[%s]: op %s parameter %s (%s) is not supported", sname, sym, p.name, p.type); return end
    end
    -- the text first, optional parameters after it
    local opt_ps = {}
    for k = #tparams, 1, -1 do
      if tparams[k]:sub(-1) == "?" then table.insert(opt_ps, 1, table.remove(tparams, k)) end
    end
    tparams[#tparams + 1] = prev.name .. ": string"
    for _, o in ipairs(opt_ps) do tparams[#tparams + 1] = o end
    out[#out + 1] = "function " .. rn .. ":" .. mname .. "(" .. table.concat(tparams, ", ") .. ")"
    for k = 2, #ps - 2 do
      local p = ps[k]
      if p.type == "double" then
        out[#out + 1] = "  local " .. p.name .. "_v: float = self.c[0].now"
        out[#out + 1] = "  if " .. p.name .. " ~= nil then " .. p.name .. "_v = " .. p.name .. " end"
      end
    end
    args[#args + 1] = prev.name
    args[#args + 1] = "#" .. prev.name
    out[#out + 1] = "  ffi." .. sym .. "(" .. table.concat(args, ", ") .. ")"
    out[#out + 1] = "end"
    return
  end
  errs.add("state_types[%s]: op %s has no method template", sname, sym)
end

-- `cui_log_get(buf, i, &text)`: line i, 1-based, as a LogLine.
local function emit_log_get(ctx, sname, spec, sym, mname, out)
  local rn = spec.name
  out[#out + 1] = ""
  out[#out + 1] = "--- One line of the buffer: `{ level, time, text }`."
  out[#out + 1] = "-- @param i 1 for the oldest line through `count()` for the newest."
  out[#out + 1] = "-- @return The line, or nil when `i` is out of range."
  out[#out + 1] = "-- @cui_origin " .. HEADER .. "::" .. sym
  out[#out + 1] = "function " .. rn .. ":" .. mname .. "(i: integer): LogLine?"
  out[#out + 1] = "  if i < 1 or i > self.c[0].count then return nil end"
  out[#out + 1] = "  local text_p = foreign (const *char).new_array(1)"
  out[#out + 1] = "  const l = ffi." .. sym .. "(self.c, i - 1, text_p)"
  out[#out + 1] = "  if l == nil then return nil end"
  out[#out + 1] = "  return { level = l[0].level as integer, time = l[0].time, text = text_p[0] as string(l[0].len as integer) }"
  out[#out + 1] = "end"
end

--- Lines of the state record for `sname` (record, constructor, accessors, methods) and the C
-- symbols it binds.
function M.emit(ctx, sname, spec, here, errs)
  local out = {}
  local rn = spec.name
  local sdoc = ctx.m.api.data_structs and ctx.m.api.data_structs[sname]
  local op_prefix = here == "cui" and "" or (here .. ".")
  out[#out + 1] = "--- " .. (spec.doc or rn) .. ""
  out[#out + 1] = "-- @cui_origin " .. HEADER .. "::" .. sname
  out[#out + 1] = "record " .. rn
  out[#out + 1] = "  local const c: owned " .. sname .. "[]"
  local bound = {}
  local kind = spec.new == "fields" and "fields" or "ring"
  local body = {}
  local storage = TEMPLATES[kind](ctx, sname, spec, body, errs, op_prefix)
  for _, s in ipairs(storage) do out[#out + 1] = "  local const " .. s.field .. ": owned " .. s.elem .. "[]" end
  out[#out + 1] = "end"
  if kind == "ring" then bound[spec.new] = true end
  for _, l in ipairs(body) do out[#out + 1] = l end
  emit_accessors(ctx, sname, spec, out, errs)
  for _, sym in ipairs(util.sorted_keys(spec.ops or {})) do
    bound[sym] = true
    if sym == "cui_log_get" then emit_log_get(ctx, sname, spec, sym, spec.ops[sym], out)
    else emit_op(ctx, sname, spec, sym, spec.ops[sym], out, errs, op_prefix) end
  end
  return out, bound
end

M.LOG_LINE = {
  "--- One line of a LogBuffer.",
  "record LogLine",
  "  --- A `cui.LOG_*` level.",
  "  level: cui.LogLevel",
  "  --- The timestamp it was appended with, in seconds.",
  "  time: float",
  "  --- The line's text.",
  "  text: string",
  "end",
}

return M
