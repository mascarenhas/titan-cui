-- Shared helpers of the titan-cui binding generator (tools/gen_cui_bindings.lua).

local util = {}

-- A generation error: every caller reports through here so the exit code is 2 and the
-- message names the offending unit.
function util.fail(message)
  io.stderr:write("gen_cui_bindings: ", message, "\n")
  os.exit(2)
end

-- Collects errors and fails once with all of them (sorted, so reports are stable).
function util.errors()
  local list = {}
  local self = {}
  function self.add(fmt, ...)
    list[#list + 1] = select("#", ...) > 0 and string.format(fmt, ...) or fmt
  end
  function self.count() return #list end
  function self.each(fn) for _, m in ipairs(list) do fn(m) end end
  function self.check(what)
    if #list == 0 then return end
    table.sort(list)
    local shown = {}
    for i = 1, math.min(#list, 60) do shown[i] = "  " .. list[i] end
    if #list > 60 then shown[#shown + 1] = string.format("  ... and %d more", #list - 60) end
    util.fail(string.format("%s: %d error(s)\n%s", what, #list, table.concat(shown, "\n")))
  end
  return self
end

function util.read_file(path)
  local f = io.open(path, "rb")
  if not f then return nil end
  local data = f:read("a")
  f:close()
  return data
end

function util.write_file(path, data)
  local f = assert(io.open(path, "wb"))
  f:write(data)
  f:close()
end

function util.sorted_keys(t)
  local keys = {}
  for k in pairs(t) do keys[#keys + 1] = k end
  table.sort(keys)
  return keys
end

function util.set(list)
  local s = {}
  for _, v in ipairs(list) do s[v] = true end
  return s
end

-- cui_button_variant -> ButtonVariant
function util.camel(cname)
  local base = cname:gsub("^cui_", "")
  return (base:gsub("(%a)(%w*)", function(first, rest) return first:upper() .. rest end):gsub("_", ""))
end

-- CUI_BUTTON_PRIMARY -> BUTTON_PRIMARY
function util.strip(cname)
  local name = cname:gsub("^CUI_", "")
  if not name:match("^[A-Za-z_]") then name = "_" .. name end
  return name
end

-- Lines of a doc text as an LDoc block (first line `---`, then `--`).
function util.doc_lines(text, out, indent)
  indent = indent or ""
  if type(text) ~= "string" or text == "" then return false end
  local first = true
  for raw in (text .. "\n"):gmatch("(.-)\n") do
    local line = raw:gsub("%s+$", "")
    if first then
      out[#out + 1] = indent .. "--- " .. line
      first = false
    elseif line == "" then
      out[#out + 1] = indent .. "--"
    else
      out[#out + 1] = indent .. "-- " .. line
    end
  end
  return true
end

return util
