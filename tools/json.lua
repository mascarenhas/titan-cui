-- Minimal strict JSON decoder (RFC 8259) for the titan-cui generator.
-- Objects become Lua tables keyed by string, arrays become sequences, and
-- JSON null becomes the `json.null` sentinel so array positions survive.
-- Plain Lua 5.4/5.5; no dependencies. SPDX-License-Identifier: MIT

local json = {}

json.null = setmetatable({}, { __tostring = function() return "null" end })

local function decode_error(text, pos, message)
  local line, col = 1, 1
  for i = 1, pos - 1 do
    if text:sub(i, i) == "\n" then line, col = line + 1, 1 else col = col + 1 end
  end
  error(string.format("json: %s at line %d column %d", message, line, col), 0)
end

local function skip_ws(text, pos)
  local _, last = text:find("^[ \t\r\n]*", pos)
  return last + 1
end

local escapes = { ['"'] = '"', ["\\"] = "\\", ["/"] = "/", b = "\b", f = "\f", n = "\n", r = "\r", t = "\t" }

local function utf8_encode(code)
  return utf8.char(code)
end

local decode_value

local function decode_string(text, pos)
  -- pos is at the opening quote
  local parts, i = {}, pos + 1
  while true do
    local c = text:sub(i, i)
    if c == "" then decode_error(text, i, "unterminated string") end
    if c == '"' then return table.concat(parts), i + 1 end
    if c == "\\" then
      local e = text:sub(i + 1, i + 1)
      if escapes[e] then
        parts[#parts + 1] = escapes[e]
        i = i + 2
      elseif e == "u" then
        local hex = text:sub(i + 2, i + 5)
        if not hex:match("^%x%x%x%x$") then decode_error(text, i, "bad \\u escape") end
        local code = tonumber(hex, 16)
        i = i + 6
        if code >= 0xD800 and code <= 0xDBFF then
          local low = text:match("^\\u(%x%x%x%x)", i)
          if not low then decode_error(text, i, "unpaired surrogate") end
          local lo = tonumber(low, 16)
          if lo < 0xDC00 or lo > 0xDFFF then decode_error(text, i, "bad low surrogate") end
          code = 0x10000 + (code - 0xD800) * 0x400 + (lo - 0xDC00)
          i = i + 6
        elseif code >= 0xDC00 and code <= 0xDFFF then
          decode_error(text, i, "unpaired surrogate")
        end
        parts[#parts + 1] = utf8_encode(code)
      else
        decode_error(text, i, "bad escape")
      end
    else
      if c:byte() < 0x20 then decode_error(text, i, "control character in string") end
      local run_end = text:find('["\\%c]', i) or (#text + 1)
      parts[#parts + 1] = text:sub(i, run_end - 1)
      i = run_end
    end
  end
end

local function decode_number(text, pos)
  local num = text:match("^-?%d+%.?%d*[eE]?[-+]?%d*", pos)
  if not num or num == "" or num == "-" then decode_error(text, pos, "bad number") end
  local value = math.tointeger(tonumber(num)) or tonumber(num)
  if value == nil then decode_error(text, pos, "bad number") end
  return value, pos + #num
end

local function decode_array(text, pos)
  local result, n = {}, 0
  pos = skip_ws(text, pos + 1)
  if text:sub(pos, pos) == "]" then return result, pos + 1 end
  while true do
    local value
    value, pos = decode_value(text, pos)
    n = n + 1
    result[n] = value
    pos = skip_ws(text, pos)
    local c = text:sub(pos, pos)
    if c == "]" then return result, pos + 1 end
    if c ~= "," then decode_error(text, pos, "expected ',' or ']'") end
    pos = skip_ws(text, pos + 1)
  end
end

local function decode_object(text, pos)
  local result = {}
  pos = skip_ws(text, pos + 1)
  if text:sub(pos, pos) == "}" then return result, pos + 1 end
  while true do
    if text:sub(pos, pos) ~= '"' then decode_error(text, pos, "expected string key") end
    local key
    key, pos = decode_string(text, pos)
    pos = skip_ws(text, pos)
    if text:sub(pos, pos) ~= ":" then decode_error(text, pos, "expected ':'") end
    local value
    value, pos = decode_value(text, skip_ws(text, pos + 1))
    result[key] = value
    pos = skip_ws(text, pos)
    local c = text:sub(pos, pos)
    if c == "}" then return result, pos + 1 end
    if c ~= "," then decode_error(text, pos, "expected ',' or '}'") end
    pos = skip_ws(text, pos + 1)
  end
end

decode_value = function(text, pos)
  local c = text:sub(pos, pos)
  if c == "{" then return decode_object(text, pos) end
  if c == "[" then return decode_array(text, pos) end
  if c == '"' then return decode_string(text, pos) end
  if c == "-" or c:match("%d") then return decode_number(text, pos) end
  if text:sub(pos, pos + 3) == "true" then return true, pos + 4 end
  if text:sub(pos, pos + 4) == "false" then return false, pos + 5 end
  if text:sub(pos, pos + 3) == "null" then return json.null, pos + 4 end
  decode_error(text, pos, "unexpected character")
end

--- Decode a complete JSON document.
function json.decode(text)
  local value, pos = decode_value(text, skip_ws(text, 1))
  pos = skip_ws(text, pos)
  if pos <= #text then decode_error(text, pos, "trailing data") end
  return value
end

return json
