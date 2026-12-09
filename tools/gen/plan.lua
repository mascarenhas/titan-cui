-- Call plans: for every generated call view, the marshal items of its C function(s) (§4),
-- in C order, plus the opts members, the return item and the Titan signature order.

local util = require("gen.util")
local types = require("gen.types")

local plan = {}

-- The opts parameter of a C function, if any: the last `const <opts struct> *` parameter.
local function opts_index(ctx, f)
  local last = f.params[#f.params]
  if not last then return nil end
  local base = last.type:match("^const (cui_[%w_]+_opts) %*$")
  if base and ctx.m.structs[base] and ctx.m.structs[base].kind == "opts" then return #f.params, base end
  return nil
end
plan.opts_index = opts_index

local function copy_slots(list, from, to)
  local out = {}
  for i = from, to do
    local p = list[i]
    out[#out + 1] = { name = p.name, type = p.type, doc = p.doc, dims = p.dims }
  end
  return out
end

-- Doc text of a struct member, by name.
local function member_doc(ctx, sname, mname)
  for _, mem in ipairs(ctx.m.structs[sname].members) do if mem.name == mname then return mem.doc end end
  return nil
end
plan.member_doc = member_doc

-- name of the Titan function for a view (and its scope role)
function plan.titan_name(vname, role, family)
  local base = (family or vname:gsub("^cui_", ""))
  if role == "begin" then return "begin_" .. base end
  if role == "end" then return "end_" .. base end
  if role == "closure" then return base end
  local r = vname:gsub("^cui_", "")
  return r
end

-- A call plan for symbol `sym` of view `vname`.
function plan.call(ctx, vname, sym, role, family)
  local m = ctx.m
  local v = m.views[vname]
  local e = ctx.c.view[vname]
  local f = m.fns[sym]
  local key = vname
  if role == "end" then key = sym end
  local p = { view = vname, sym = sym, fn = f, module = e.module, role = role, family = family, key = key,
              doc = v.doc, summary = v.summary }
  local first = 1
  if f.params[1] and f.params[1].type == "cui_ctx *" then
    p.ui = true
    first = 2
  else
    p.helper = types.ovget(ctx, "helper", vname) and true or false
    if not p.helper then ctx.errs.add("%s: no `cui_ctx *` parameter; add overrides.helper", vname) end
  end
  local oi, ostruct = opts_index(ctx, f)
  local last = oi and oi - 1 or #f.params
  local slots = copy_slots(f.params, first, last)
  -- fixed values (`cui_prop_vec2/3/4`)
  local fixed = {}
  for name, value in pairs(v.fixed) do fixed[name] = value end
  for _, s in ipairs(slots) do
    if fixed[s.name] then s.fixed = fixed[s.name] end
  end
  local scope = { key = key, view = vname, module = e.module, sym = sym, role = role }
  ctx.scope = scope
  local items = types.items(ctx, scope, slots, false)
  for i, s in ipairs(slots) do
    if s.fixed then items[i] = { class = "hidden", role = "fixed", value = s.fixed, cname = s.name, ctype = s.type } end
  end
  -- array lengths fixed by a view (`fixed:<n>` extents reference the hidden fixed value)
  p.items = items
  if ostruct then
    local st = m.structs[ostruct]
    local mslots = {}
    local suppressed = types.ovget(ctx, "suppress_opts", vname) or {}
    local sup = util.set(suppressed)
    for _, mem in ipairs(st.members) do
      mslots[#mslots + 1] = { name = mem.name, type = mem.type, doc = mem.doc, dims = mem.dims, suppressed = sup[mem.name] }
    end
    local oscope = { key = ostruct, view = vname, module = e.module, sym = sym, opts = true, role = role }
    ctx.scope = oscope
    local oitems = types.items(ctx, oscope, mslots, true)
    for i, s in ipairs(mslots) do
      if s.suppressed then oitems[i] = { class = "suppressed", cname = s.name, ctype = s.type } end
    end
    p.opts = { struct = ostruct, items = oitems }
  end
  ctx.scope = scope
  p.ret = types.ret_item(ctx, scope, f.returns, v.doc)
  return p
end

-- Walks every generated view; returns the plans by view and fills ctx.records.
function plan.run(ctx)
  local m, c = ctx.m, ctx.c
  local plans = {}
  for _, vname in ipairs(m.view_names) do
    local e = c.view[vname]
    if e.kind == "gen" then
      local v = m.views[vname]
      if e.class == "gen" or e.class == "fixed_view" then
        plans[vname] = { kind = "call", calls = { plan.call(ctx, vname, v.symbols[1], "call") } }
      elseif e.class == "scope" then
        local fam = c.family[e.family]
        plans[vname] = { kind = "scope", family = fam,
                         calls = { plan.call(ctx, vname, fam.begin, "begin", fam.name),
                                   plan.call(ctx, vname, fam.end_, "end", fam.name) } }
      end
    end
  end
  return plans
end



------------------------------------------------------------------------------------------ records

local classify = require("gen.classify")

-- Item classes that reference a struct, and the role they give it.
local ROLE = {
  record = "in", record_ptr = "in", array = "in", strings = "in",
  inout_record = "inout", inout_array = "inout", cap_array = "inout",
  outbuf = "out", state = "state", out_record = "out",
}

-- §2.7 owners from the raw C types of every generated view (independent of curation): a data
-- struct reached from one generated module lives there, from several in root `cui`.
function plan.owners(ctx)
  local m, c = ctx.m, ctx.c
  local function visit(t, mod)
    if t:find("%(") then return end
    local base = classify.base_of(t)
    local st = m.structs[base]
    if not st or st.kind ~= "data" or types.HAND[base] then return end
    local r = ctx.records[base]
    if r and r.modules[mod] then return end
    if not r then
      r = { struct = base, name = util.camel(base), modules = {}, roles = {} }
      ctx.records[base] = r
    end
    r.modules[mod] = true
    if types.ovget(ctx, "state_types", base) then return end   -- members stay behind the state type
    for _, mem in ipairs(st.members) do visit(mem.type, mod) end
  end
  for _, vname in ipairs(m.view_names) do
    local e = c.view[vname]
    local state_op = ctx.state_syms and ctx.state_syms[m.views[vname].symbols[1]]
    if state_op then
      -- the state type's own record is reached from its widgets; its storage structs are private
      local r = ctx.records[state_op]
      if not r then
        r = { struct = state_op, name = util.camel(state_op), modules = {}, roles = {} }
        ctx.records[state_op] = r
      end
      r.modules[e.module] = true
    elseif e.kind == "gen" and e.class ~= "excluded" and e.class ~= "subsumed" then
      for _, sym in ipairs(m.views[vname].symbols) do
        if c.symbol[sym].class == "bound" then
          local f = m.fns[sym]
          for _, p in ipairs(f.params) do
            visit(p.type, e.module)
            local ob = p.type:match("^const (cui_[%w_]+_opts) %*$")
            if ob and m.structs[ob] then
              for _, mem in ipairs(m.structs[ob].members) do visit(mem.type, e.module) end
            end
          end
          visit(f.returns, e.module)
        end
      end
    end
  end
  for _, sname in ipairs(util.sorted_keys(ctx.records)) do
    local r = ctx.records[sname]
    local mods = util.sorted_keys(r.modules)
    r.owner = (#mods == 1) and mods[1] or "cui"
    local st = types.ovget(ctx, "state_types", sname)
    if st then r.roles.state = true; r.state = st end
  end
end

local function all_pending(ctx, r)
  for mod in pairs(r.modules) do if not ctx.pending[mod] then return false end end
  return true
end

-- Plans the member items of every record and collects the roles items give them.
function plan.records(ctx, plans)
  local m = ctx.m
  local real_errs, real_wl = ctx.errs, ctx.worklist
  -- members
  for _, sname in ipairs(util.sorted_keys(ctx.records)) do
    local r = ctx.records[sname]
    if r.state then goto continue end
    if all_pending(ctx, r) then ctx.errs, ctx.worklist = ctx.errs_deferred, ctx.worklist_deferred end
    local st = m.structs[sname]
    local slots = {}
    for _, mem in ipairs(st.members) do
      slots[#slots + 1] = { name = mem.name, type = mem.type, doc = mem.doc, dims = mem.dims }
    end
    ctx.scope = { key = sname, record = sname }
    r.items = types.items(ctx, ctx.scope, slots, true)
    for _, it in ipairs(r.items) do
      if it.class ~= "hidden" then it.tname = types.param_name(it.cname, sname .. "." .. it.cname, ctx, true) end
      local lp = it.len and it.len:match("^param:(.+)$")
      if lp then
        local own = false
        for _, h in ipairs(r.items) do if h.cname == lp then own = true end end
        if not own then it.call_param = lp; r.extra = r.extra or {}; r.extra[lp] = true end
      end
    end
    ctx.errs, ctx.worklist = real_errs, real_wl
    ::continue::
  end
  -- roles from call plans, then propagated to nested records until stable
  local function give(sname, role)
    local r = ctx.records[sname]
    if r then r.roles[role] = true end
  end
  for _, vname in ipairs(m.view_names) do
    local pl = plans[vname]
    if pl then
      for _, p in ipairs(pl.calls) do
        local function one(it)
          local s = it.struct or it.estruct
          if s and ROLE[it.class] then give(s, ROLE[it.class]) end
        end
        for _, it in ipairs(p.items) do one(it) end
        if p.opts then for _, it in ipairs(p.opts.items) do one(it) end end
        if p.ret.class == "result" or p.ret.class == "result_ptr" then give(p.ret.struct, "result") end
      end
    end
  end
  local changed = true
  while changed do
    changed = false
    for _, sname in ipairs(util.sorted_keys(ctx.records)) do
      local r = ctx.records[sname]
      for _, it in ipairs(r.items or {}) do
        local s = it.struct or it.estruct
        local n = s and ctx.records[s]
        if n and ROLE[it.class] then
          for role in pairs(r.roles) do
            local rr = ROLE[it.class] == "in" and role or ROLE[it.class]
            if role == "state" then rr = "in" end
            if not n.roles[rr] then n.roles[rr] = true; changed = true end
          end
        end
      end
    end
  end
end

return plan
