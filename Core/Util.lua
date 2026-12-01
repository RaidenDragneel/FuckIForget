local ADDON, SW = ...
-- Small helpers. Every Blizzard call that may not exist in the Forever client goes through U.try().
local U = {}
SW.Util = U

-- returns every value of the call (GetItemInfo, GetSavedInstanceInfo give more than 10)
local function pass(ok, ...)
  if ok then return ... end
  return nil
end
function U.try(fn, ...)
  if type(fn) ~= "function" then return nil end
  return pass(pcall(fn, ...))
end

function U.count(t)
  local n = 0
  for _ in pairs(t or {}) do n = n + 1 end
  return n
end

-- "1d 12h", "12h 53m", "4m"
function U.fmtDuration(sec)
  if not sec or sec < 0 then return "?" end
  sec = math.floor(sec)
  local d, h, m = math.floor(sec / 86400), math.floor(sec % 86400 / 3600), math.floor(sec % 3600 / 60)
  if d > 0 then return string.format("%dd %dh", d, h) end
  if h > 0 then return string.format("%dh %02dm", h, m) end
  return string.format("%dm", math.max(m, 1))
end

function U.hex(c) return string.format("|cff%02x%02x%02x", c[1] * 255, c[2] * 255, c[3] * 255) end

-- name inside an item link: "|cff...|Hitem:..|h[Name]|h|r" -> "Name"
function U.linkName(link)
  return link and link:match("%[(.-)%]") or nil
end

-- today's / this week's key, so per-day data can be thrown away after the reset
function U.dayKey(now, secsToDailyReset)
  if secsToDailyReset then return math.floor((now + secsToDailyReset) / 3600) end
  return date("%Y%m%d", now)
end

function U.weekKey(now, secsToWeeklyReset)
  if secsToWeeklyReset then return math.floor((now + secsToWeeklyReset) / 3600) end
  return date("%Y%W", now)
end

function U.printf(fmt, ...)
  print("|cffe6b966Fuck!I forget|r: " .. string.format(fmt, ...))
end
