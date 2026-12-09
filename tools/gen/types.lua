-- §4 marshal plans: every C parameter, opts member, struct member and return value of the
-- generated surface gets an explicit marshal class. Unknown types, pointers without an
-- extent, unclassified index candidates and unclassified printf sinks are errors.

local util = require("gen.util")
local classify = require("gen.classify")

local types = {}

types.SCALAR = {
  bool = "boolean", int = "integer", ["unsigned int"] = "integer", float = "float", double = "float",
  int64_t = "integer", uint32_t = "integer", uint64_t = "integer", uint8_t = "integer", size_t = "integer",
  char = "integer", cui_id = "integer", cui_font = "integer",
}

-- Scalar out-pointer types and their cells (§4.5: cells only for bool/int/float/double).
types.CELL = { bool = "cui.Bool", int = "cui.Int", float = "cui.Float", double = "cui.Double" }

-- Hand value types (immutable records written in root `cui`, or draw.Image).
types.HAND = {
  cui_color = "cui.Color", cui_size = "cui.Size", cui_rect = "cui.Rect", cui_vec2 = "cui.Vec2",
  cui_texture = "draw.Image",
}

local RESERVED_WORDS = util.set({
  "and", "break", "defer", "do", "else", "elseif", "end", "for", "false", "function", "goto", "if", "in",
  "local", "nil", "not", "or", "repeat", "return", "then", "true", "until", "while", "import", "record",
  "type", "as", "is", "foreign", "catch", "finally", "raise", "const", "owned", "union", "case", "when",
  "interface", "boolean", "integer", "float", "string", "ffi", "L", "M", "self",
  -- names the emitter declares inside every generated function
  "op", "raw", "o", "r",
})
local SYNTHESIZED = util.set({ "ui", "body", "body_first", "body_second", "into" })

-- Index candidates (§4.9): integer slots whose name or doc suggests a position in a list.
local INDEX_NAMES = {
  "index", "selected", "active", "current", "hovered", "hover", "clicked", "cursor", "row", "col",
  "column", "node", "item", "page", "step", "tab", "first", "last", "choice", "segment", "target",
  "parent", "child", "sibling", "focus", "anchor", "chosen", "removed", "added", "root", "card", "lane",
  "slot", "tool", "pick", "track", "clip", "key", "span", "stop", "frame", "commit", "entry", "action",
  "group", "match", "pin", "link", "tour", "drop", "expanded", "collapsed", "activated", "moved",
}
local function name_suggests_index(name)
  local lname = name:lower()
  for _, w in ipairs(INDEX_NAMES) do
    if lname == w or lname:match("^" .. w .. "_") or lname:match("_" .. w .. "$") or lname:match("_" .. w .. "_")
        or lname:match("^" .. w .. "s$") then
      return true
    end
  end
  return false
end
local function doc_suggests_index(doc)
  if type(doc) ~= "string" then return false end
  local d = doc:lower()
  return d:find("%-1") or d:find("index") or d:find("%f[%a]row%f[%A]") or d:find("%f[%a]node%f[%A]")
    or d:find("selected") ~= nil
end
function types.index_candidate(name, doc, ctype)
  if ctype ~= "int" and ctype ~= "int *" and ctype ~= "const int *" then return false end
  return name_suggests_index(name) or doc_suggests_index(doc) or false
end

-- printf-sink candidates (§4.15)
function types.format_candidate(name, ctype)
  return ctype == "const char *" and (name:find("format") or name:find("fmt")) ~= nil
end

------------------------------------------------------------------------------------------ names

function types.param_name(name, where, ctx, field)
  local renamed = ctx.ov.rename[where]
  if renamed then ctx.used.rename[where] = true; return renamed end
  if RESERVED_WORDS[name] then return name .. "_" end
  if SYNTHESIZED[name] and not field then
    ctx.errs.add("%s: `%s` is a synthesized name; add overrides.rename", where, name)
  end
  return name
end

------------------------------------------------------------------------------------------ helpers

local function ovget(ctx, key, unit)
  local t = ctx.ov[key]
  local v = t and t[unit]
  if v ~= nil then ctx.used[key][unit] = true end
  return v
end
types.ovget = ovget

local function is_enum(ctx, t) return ctx.m.enums[t] ~= nil and not ctx.ov.skip_enums[t] end

function types.enum_alias(ctx, t)
  local e = ctx.m.enums[t]
  local mod = ctx.ov.header_module[e.header] or "cui"
  return mod .. "." .. util.camel(t)
end

-- Titan type for a scalar-ish C value type (no pointers), or nil.
local function value_ttype(ctx, t)
  if types.SCALAR[t] then return types.SCALAR[t] end
  if is_enum(ctx, t) then return types.enum_alias(ctx, t) end
  if types.HAND[t] then return types.HAND[t] end
  return nil
end
types.value_ttype = value_ttype

local function struct_of(ctx, t)
  local s = ctx.m.structs[t]
  if s then return s end
  return nil
end

-- "const T *" -> T, true(const); "T *" -> T, false; else nil
local function pointee(t)
  local base = t:match("^const (.-) %*$")
  if base and not base:find("%*") then return base, true end
  base = t:match("^(.-) %*$")
  if base and not base:find("%*") and not base:find("^const ") then return base, false end
  return nil
end
types.pointee = pointee

local COUNT_NAMES = util.set({ "count", "n", "cap" })
local function is_int(t) return t == "int" or t == "size_t" end

-- the adjacency rule (§4.3): `T *p` followed by an integer named count/n/cap/<p>_count/<singular>_count
-- A writable extent (fact-check F78): a mutable pointer followed by a mutable count pointer
-- (`int *count`, C updates the length) and a capacity. Such a pointer is a span C may grow and
-- shrink, never one record or one scalar. Returns the count pointer's name. A neighbouring size or
-- count alone (`flame_graph.view` + `count`, `hex_view.sel` + `size`) is not an extent.
local function writable_extent(slots, i)
  local countp, cap
  for j = i + 1, math.min(i + 3, #slots) do
    local q = slots[j]
    local t = q.type:gsub("%s+", " ")
    if (t == "int *" or t == "size_t *") and (q.name == "count" or q.name:match("_count$") or q.name == "n") then
      countp = countp or q.name
    elseif (t == "int" or t == "size_t") and (q.name == "capacity" or q.name == "cap" or q.name:match("_cap$")
        or q.name:match("_capacity$")) then
      cap = cap or q.name
    end
  end
  return countp and cap and countp or nil
end

-- A mutable struct pointer with a count, size or capacity within two slots on either side may be a
-- span even without a count pointer: it needs a cited `single = true` verdict before it is
-- marshalled as one value (fact-check F78).
local function countish(q)
  local t = q.type:gsub("%s+", " ")
  if t ~= "int" and t ~= "size_t" and t ~= "int *" and t ~= "size_t *" then return false end
  local nm = q.name
  return nm == "count" or nm == "n" or nm == "cap" or nm == "capacity" or nm == "len" or nm == "length"
    or nm == "size" or nm:match("_count$") or nm:match("_cap$") or nm:match("_capacity$") or nm:match("_len$")
    or nm:match("_size$")
end
local function near_count(slots, i)
  for j = math.max(1, i - 2), math.min(#slots, i + 2) do
    if j ~= i and countish(slots[j]) then return slots[j].name end
  end
  return nil
end

local function adjacent_count(p, nxt)
  if not nxt or not is_int(nxt.type) then return false end
  local nm = nxt.name
  if COUNT_NAMES[nm] then return true end
  local singular = p.name:gsub("s$", "")
  return nm == p.name .. "_count" or nm == singular .. "_count" or nm == "n" .. p.name or nm == "num_" .. p.name
end

------------------------------------------------------------------------------------------ records

-- Registers a data struct as a generated record (owners resolved later, §2.7).
local function want_record(ctx, sname, module, role)
  local r = ctx.records[sname]
  if not r then
    r = { struct = sname, name = util.camel(sname), modules = {}, roles = {} }
    ctx.records[sname] = r
  end
  r.modules[module] = true
  r.roles[role] = true
  return r
end
types.want_record = want_record

------------------------------------------------------------------------------------------ items

-- One C value slot (parameter or member) -> item. `where` = "<view|struct>.<name>", `slots` the
-- full slot list (for adjacency), `i` its position, `opt` true for opts/record members.
local function where_of(scope, s) return scope.key .. "." .. s.name end

--- C prose about an index value, restated for the Titan value: C's `-1` sentinel is Titan's `0`
-- and a "0 based" position is 1-based (origin 0 indexes are shifted by one, §4.9).
function types.index_prose(index, doc)
  if not doc or index.kind ~= "index" or index.origin ~= 0 then return doc end
  return (doc:gsub("%f[%w%-]%-1%f[^%w]", "0"):gsub("0[ %-]based", "1-based"))
end

local RETENTION_VERDICTS = { call = true, frame = true, copied = true, state = true }

local function classify_slot(ctx, scope, slots, i, opt, consumed)
  local s = slots[i]
  local where = scope.key .. "." .. s.name
  local t = s.type
  local item = { cname = s.name, ctype = t, where = where, doc = s.doc, opt = opt }
  item = types.classify_slot_inner(ctx, scope, slots, i, opt, consumed, s, where, t, item)
  -- retention (§4.10): a pointer C keeps for the frame (until the scope's end) or longer
  if item then
    local cur = ovget(ctx, "docs", where_of(scope, s))
    if cur then item.doc = cur
    elseif item.index then item.doc = types.index_prose(item.index, item.doc) end
  end
  local rsym = scope.sym and ctx.ov.retention and ctx.ov.retention[scope.sym]
  local rp = rsym and rsym.params and rsym.params[s.name]
  if item and rp then
    ctx.used.retention[scope.sym] = true
    if not RETENTION_VERDICTS[rp.verdict] or not rp.cite then
      ctx.errs.add("overrides.retention[%s].%s: needs a verdict (call, frame, copied, state) and a cite", scope.sym, s.name)
    end
    if rp.verdict == "frame" or rp.verdict == "state" then item.keep = true end
  elseif item and scope.role == "begin" and item.class ~= "hidden" and item.class ~= "callback"
      and t:match("%*%s*$") and not t:match("^const ") and t ~= "void *" then
    -- a writable pointer handed to a scope begin: C may keep writing it until the end (§4.10)
    ctx.worklist.retention[scope.sym .. "." .. s.name] = true
  end
  return item
end

function types.classify_slot_inner(ctx, scope, slots, i, opt, consumed, s, where, t, item)

  -- explicit extent first: it overrides every default rule
  local ext = ovget(ctx, "extent", where)

  -- callbacks: a function pointer (named type or inline) paired with a `user` pointer
  local cbkey = t
  if ctx.ov.callbacks[cbkey] or (ctx.m.typedefs[t] and ctx.m.typedefs[t].type:find("%(%*%)")) or t:find("%(%*%)") then
    local cb = ctx.ov.callbacks[cbkey]
    if not cb then ctx.errs.add("%s: callback type `%s` has no overrides.callbacks entry", where, t); return nil end
    ctx.used.callbacks[cbkey] = true
    item.class, item.cb = "callback", cb
    -- its user pointer: `<name>_user`, `user`, or the next `void *`
    for j = 1, #slots do
      local u = slots[j]
      if u.type == "void *" and (u.name == s.name .. "_user" or (u.name == "user" and (j > i or cb.shared_user))) then
        if cb.shared_user then
          item.user = u.name
          consumed[j] = consumed[j] or { class = "hidden", cname = u.name, role = "user", shared = cb.shared_user }
        else
          item.user = u.name
          consumed[j] = { class = "hidden", cname = u.name, role = "user" }
        end
        break
      end
    end
    if not item.user then ctx.errs.add("%s: callback without a user pointer", where) end
    return item
  end

  -- value types
  local vt = value_ttype(ctx, t)
  if vt and not s.dims then
    if t == "cui_color" then item.class = "color"
    elseif t == "cui_size" then item.class = "size"
    elseif t == "cui_rect" then item.class = "rect"
    elseif t == "cui_vec2" then item.class = "vec2"
    elseif t == "cui_texture" then item.class = "texture"
    else item.class = "scalar" end
    item.ttype = vt
    if (t == "int" or t == "int64_t") then
      local ix = ovget(ctx, "index", where)
      if not ix then ctx.worklist.index[where] = true else item.index = ix end
    end
    if t == "char" then item.char = true end
    return item
  end

  -- fixed arrays (members)
  if s.dims then
    local base = t
    -- `first`: the C slot that Titan's element 1 reads (a C array indexed from 1 by convention)
    local first = ext and ext.first or 0
    if #s.dims == 2 and base == "char" then
      item.class, item.rows, item.cols, item.first = "char_matrix", s.dims[1].value - first, s.dims[2].value, first
      return item
    end
    if #s.dims ~= 1 then ctx.errs.add("%s: %d-dimensional array", where, #s.dims); return nil end
    if base == "char" then
      item.class, item.cap = "char_array", s.dims[1].value
      return item
    end
    local et = value_ttype(ctx, base)
    if not et then ctx.errs.add("%s: fixed array of `%s`", where, base); return nil end
    item.class, item.n, item.elem, item.etype, item.first = "fixed_array", s.dims[1].value - first, base, et, first
    if base == "int" then
      local ix = ovget(ctx, "index", where)
      if not ix then ctx.worklist.index[where] = true else item.index = ix end
    end
    return item
  end

  -- structs by value
  local st = struct_of(ctx, t)
  if st then
    item.class, item.struct = "record", t
    return item
  end

  -- strings
  if t == "const uint8_t *" and ext and ext.len and ext.len:match("^bytes:") then
    item.class, item.len, item.u8 = "bytes", ext.len:match("^bytes:(.+)$"), true
  end
  if item.class == "bytes" or (t == "const char *" and ext and ext.len and ext.len:match("^bytes:")) then
    item.class, item.len = "bytes", ext.len:match("^bytes:(.+)$")
    for j = 1, #slots do
      if slots[j].name == item.len then consumed[j] = { class = "hidden", cname = item.len, role = "bytes_len", of = s.name } end
    end
    return item
  end
  if t == "const char *" then
    if ext and ext.len and ext.len:match("^bytes:") then
      item.class, item.len = "bytes", ext.len:match("^bytes:(.+)$")
    else
      item.class = "string"
      local nul = ovget(ctx, "nullable", where)
      local nonnull = ovget(ctx, "nonnull", where)
      if opt then item.nullable = not nonnull else item.nullable = nul and true or false end
      if types.format_candidate(s.name, t) then
        local fk = ovget(ctx, "format_kind", where)
        if fk == nil then ctx.worklist.formats[where] = true
        elseif fk.printf ~= false then item.format = fk.args end
      end
    end
    return item
  end
  if t == "const char **" then
    item.class = "str_out"
    return item
  end
  -- borrowed C arrays returned through `const T **` (copied at once, §4.3)
  local bbase = t:match("^const (.-) %*%*$")
  if bbase and ext and ext.dir == "borrowed" then
    local et = value_ttype(ctx, bbase)
    if not et then ctx.errs.add("%s: borrowed array of `%s`", where, bbase); return nil end
    item.class, item.elem, item.etype, item.len = "borrowed", bbase, et, ext.len
    local op = ext.len and ext.len:match("^out:(.+)$")
    if op then
      for j = 1, #slots do
        if slots[j].name == op then consumed[j] = { class = "hidden", cname = op, role = "count_out", of = s.name } end
      end
    elseif ext.len ~= "return" then
      ctx.errs.add("%s: borrowed arrays take `len = \"return\"` or `out:<p>`", where)
    end
    return item
  end
  if t == "char *" then
    -- a text buffer: `char *buf, size_t cap`
    local nxt = slots[i + 1]
    local need = ext and ext.cap and ext.cap:match("^min:(.+)$")
    if need then
      item.class, item.need, item.when = "textbuffer", need, ext.when
      return item
    end
    local capn = ext and ext.cap and ext.cap:match("^param:(.+)$") or (nxt and nxt.type == "size_t" and nxt.name)
    if not capn then ctx.errs.add("%s: `char *` without a capacity", where); return nil end
    for j = 1, #slots do
      if slots[j].name == capn then consumed[j] = { class = "hidden", cname = capn, role = "cap" } end
    end
    item.class, item.cap = "textbuffer", capn
    return item
  end

  -- pointers
  local base, isconst = pointee(t)
  local strings = t == "const char *const *"
  if strings or base then
    local elem = strings and "const char *" or base
    -- length source
    local len
    if ext and ext.len then len = ext.len
    elseif ext and ext.scalar then len = nil
    elseif adjacent_count(s, slots[i + 1]) then
      len = "param:" .. slots[i + 1].name
      ctx.adjacency[where] = len
    end
    if not len and not strings and not isconst and writable_extent(slots, i) and not (ext and ext.single) then
      -- a writable extent without a curated extent: refuse to marshal it as one value
      ctx.worklist.extents[where] = true
      item.class = "unknown"
      return item
    end
    if not len and base and struct_of(ctx, base) and not isconst and not ovget(ctx, "state_types", base)
        and near_count(slots, i) then
      if not (ext and ext.single) then
        ctx.worklist.extents[where] = true
        item.class = "unknown"
        return item
      elseif not ext.cite then
        ctx.errs.add("overrides.extent[%s]: `single = true` needs a cite", where)
      end
    end
    local is_scalar = value_ttype(ctx, elem) ~= nil and (types.HAND[elem] ~= nil or not struct_of(ctx, elem))
    if not len and not strings and is_scalar and not isconst then
      -- a scalar out-pointer
      local cell = types.CELL[elem]
      item.class, item.elem, item.ttype = "out", elem, value_ttype(ctx, elem)
      item.cell = cell
      item.null_default = ext and ext.null_default or (opt and "widget_state" or "zero")
      if elem == "int" then
        local ix = ovget(ctx, "index", where)
        if not ix then ctx.worklist.index[where] = true else item.index = ix end
      end
      if item.index and item.index.kind == "index" then item.cell = nil end
      if ext and ext.dir == "out" then item.out_only = true end
      local ret = ext and ext.retention
      if ret == "state" then item.cell_only = true end
      if item.cell_only and not item.cell then
        ctx.errs.add("%s: written after return, but `%s` has no cell type", where, elem)
      end
      return item
    end
    if not len and base and struct_of(ctx, base) and not types.HAND[base] then
      -- a single struct: state type, in/out record, or const input record
      if ovget(ctx, "state_types", base) then item.class, item.struct = "state", base
      elseif ext and ext.dir == "out" then item.class, item.struct = "out_record", base
      elseif isconst then item.class, item.struct = "record_ptr", base
      else item.class, item.struct = "inout_record", base end
      return item
    end
    if not len then
      ctx.worklist.extents[where] = true
      item.class = "unknown"
      return item
    end
    -- arrays
    item.elem, item.len, item.dir = elem, len, (ext and ext.dir) or (isconst and "in" or "inout")
    item.etype = strings and "string" or value_ttype(ctx, elem)
    if struct_of(ctx, elem) and not types.HAND[elem] then item.estruct = elem end
    if not item.etype and not item.estruct then
      ctx.errs.add("%s: array of `%s`", where, elem); return nil
    end
    if ext then
      item.cap, item.written, item.total, item.empty = ext.cap, ext.written, ext.total, ext.empty
      item.nul = ext.nul
      item.at_least = ext.at_least
      item.zero = ext.zero
    end
    local lp = len:match("^param:(.+)$")
    if lp then
      for j = 1, #slots do
        if slots[j].name == lp and j ~= i then
          consumed[j] = consumed[j] or { class = "hidden", cname = lp, role = "count", of = s.name }
        end
      end
    end
    local cp = item.cap and item.cap:match("^param:(.+)$")
    local countp = len:match("^count_ptr:(.+)$")
    if countp then
      for j = 1, #slots do
        if slots[j].name == countp then consumed[j] = { class = "hidden", cname = countp, role = "count_ptr", of = s.name } end
      end
    end
    local wout = item.written and item.written:match("^out:(.+)$")
    if wout then
      for j = 1, #slots do
        if slots[j].name == wout then consumed[j] = { class = "hidden", cname = wout, role = "count_out", of = s.name } end
      end
    end
    if item.dir == "out" then item.class = "outbuf"
    elseif countp then item.class = "cap_array"; item.capacity = cp
    elseif strings then item.class = "strings"
    elseif item.dir == "inout" then item.class = "inout_array"
    else item.class = "array" end
    if elem == "int" then
      -- every int list is curated: node or row lists must be 1-based, counts and values stay raw
      local ix = ovget(ctx, "index", where)
      if ix then item.index = ix else ctx.worklist.index[where] = true end
    end
    return item
  end
  ctx.errs.add("%s: unsupported C type `%s`", where, t)
  return nil
end
types.classify_slot = classify_slot

-- Items for a slot list (parameters or members); consumed slots become hidden items.
function types.items(ctx, scope, slots, opt)
  local consumed, out = {}, {}
  for i = 1, #slots do
    if not consumed[i] then
      local it = classify_slot(ctx, scope, slots, i, opt, consumed)
      if it then out[i] = it end
    end
  end
  for i, h in pairs(consumed) do
    h.where = scope.key .. "." .. slots[i].name
    h.ctype = slots[i].type
    out[i] = h
  end
  local list = {}
  for i = 1, #slots do list[i] = out[i] or { class = "unknown", cname = slots[i].name, ctype = slots[i].type } end
  return list
end

------------------------------------------------------------------------------------------ return

local ret_item_of

function types.ret_item(ctx, scope, t, doc)
  local it = ret_item_of(ctx, scope, t, doc)
  local cur = ovget(ctx, "docs", scope.key .. ".return")
  if cur then it.doc = cur end
  it.where = it.where or (scope.key .. ".return")
  return it
end

function ret_item_of(ctx, scope, t, doc)
  local where = scope.key .. ".return"
  if t == "void" then return { class = "void" } end
  local vt = value_ttype(ctx, t)
  if vt then
    local it = { class = "scalar", ctype = t, ttype = vt, where = where }
    if t == "cui_color" then it.class = "color"
    elseif t == "cui_rect" then it.class = "rect"
    elseif t == "cui_vec2" then it.class = "vec2" end
    if t == "int" then
      local ix = ovget(ctx, "index", where)
      if not ix then ctx.worklist.index[where] = true else it.index = ix end
    end
    return it
  end
  if t == "const char *" then
    return { class = "string_ret", nonnull = ovget(ctx, "nonnull", where) and true or false, where = where }
  end
  if struct_of(ctx, t) then return { class = "result", struct = t, where = where } end
  local base = pointee(t)
  if base and struct_of(ctx, base) then return { class = "result_ptr", struct = base, where = where } end
  ctx.errs.add("%s: unsupported return type `%s`", where, t)
  return { class = "void" }
end

return types
