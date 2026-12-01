-- Minimal simulation of the WoW API to run Main/UI without the client.
-- Catches Lua errors (nil, typos, wrong signatures); does NOT check the real semantics of the Blizzard API.
local OFA = {}
frames = {}
local printed = {}
print = function(...) local t = {} for i = 1, select("#", ...) do t[#t + 1] = tostring(select(i, ...)) end printed[#printed + 1] = table.concat(t, " ") end

local function newObj(kind)
  local o = { kind = kind, scripts = {}, events = {}, shown = true, text = "" }
  local mt = {}
  mt.__index = function(t, k)
    if k == "CreateFontString" or k == "CreateTexture" or k == "CreateMaskTexture" or k == "CreateLine" then return function() return newObj("sub") end end
    -- like in WoW: methods (CamelCase) exist, missing fields are nil
    if type(k) == "string" and k:match("^%u") then return function(self, ...) return self end end
    return nil
  end
  setmetatable(o, mt)
  o.SetScript = function(self, n, fn) self.scripts[n] = fn end
  o.GetScript = function(self, n) return self.scripts[n] end
  o.SetAlpha = function(self, a) self.alpha = a end
  o.RegisterEvent = function(self, e) self.events[e] = true end
  o.RegisterUnitEvent = function(self, e) self.events[e] = true end
  o.UnregisterEvent = function(self, e) self.events[e] = nil end
  o.Show = function(self) self.shown = true end
  o.Hide = function(self) self.shown = false end
  o.IsShown = function(self) return self.shown end
  o.SetText = function(self, t) self.text = t end
  o.GetText = function(self) return self.text end
  o.SetAttribute = function(self, k, v) self.attrs = self.attrs or {}; self.attrs[k] = v end
  o.GetAttribute = function(self, k) return self.attrs and self.attrs[k] end
  o.SetHeight = function(self, h) self.height = h end
  o.GetHeight = function(self) return self.height or 0 end
  o.GetPoint = function() return "CENTER", nil, "CENTER", 0, 0 end
  o.GetChecked = function() return true end
  frames[#frames + 1] = o
  return o
end

UIParent = newObj("UIParent")
function CreateFrame(kind, name) local o = newObj(kind); o.name = name; if name then _G[name] = o end return o end
SlashCmdList = {}
UISpecialFrames = {}
Minimap = newObj("Minimap")
Minimap.GetWidth = function() return 140 end
Minimap.GetCenter = function() return 500, 400 end
Minimap.GetEffectiveScale = function() return 1 end
GameTooltip = newObj("GameTooltip")
Minimap.GetZoom = function() return 3 end
Minimap.GetFrameLevel = function() return 2 end
local canvas = newObj("canvas")
canvas.GetWidth = function() return 1000 end
canvas.GetHeight = function() return 667 end
canvas.GetFrameLevel = function() return 3 end
WorldMapFrame = newObj("WorldMap")
WorldMapFrame.GetCanvas = function() return canvas end
WorldMapFrame.GetMapID = function() return 1429 end
WorldMapFrame.GetCanvasScale = function() return 0.8 end
WorldMapFrame.IsShown = function() return true end
WorldMapFrame.HookScript = function(self, n, fn) local h = rawget(self, 'hooks') or {}; rawset(self, 'hooks', h); h[n] = fn end
function hooksecurefunc(obj, name, fn) local h = rawget(obj, 'hooked') or {}; rawset(obj, 'hooked', h); h[name] = fn end
function GetCVar() return STATE and STATE.rotate and "1" or "0" end
SHIFT = false
function IsShiftKeyDown() return SHIFT end
function GetCursorPosition() return 600, 500 end
Settings = { RegisterCanvasLayoutCategory = function(p, n) STATE_CAT = p; return { GetID = function() return 42 end } end, RegisterAddOnCategory = function() end, OpenToCategory = function(id) STATE_OPENED = id end }
function CreateColor(r, g, b, a) return { r = r, g = g, b = b, a = a } end

STATE = { level = 5, xp = 100, xpMax = 2800, mapID = 1429, x = 0.48, y = 0.42, completed = {}, log = {}, facing = 0.5 }
function UnitName() return 'Tester' end
function UnitLevel() return STATE.level end
function UnitXP() return STATE.xp end
function UnitXPMax() return STATE.xpMax end
-- like the Forever client: localized name, english token, numeric id (Skyborne: "High Order Skyborne", "Skyborne", 95).
-- STATE.noRaceId simulates a client without the numeric id.
local RACE_TOKENS = { "Human", "Orc", "Dwarf", "NightElf", "Scourge", "Tauren", "Gnome", "Troll" }
function UnitRace()
  local tok = STATE.raceToken or RACE_TOKENS[STATE.race or 1] or "Human"
  local id = (tok == "Skyborne") and 95 or (STATE.race or 1)
  if STATE.noRaceId then return STATE.raceName or tok, tok end
  return STATE.raceName or tok, tok, id
end
function UnitClass() return "Warrior", "WARRIOR", 1 end
function GetBuildInfo() return "1.60.1", "70959", "Jan 1 2026", 16001 end
function GetPlayerFacing() return STATE.facing end
function debugprofilestop() return os.clock() * 1000 end
NOW = 1000
function GetTime() return NOW end
function CreateVector2D(x, y) return { x = x, y = y, GetXY = function(self) return self.x, self.y end } end
function UnitPosition() return 0, 0, 0, 0 end
function GetQuestLogRewardXP(id) return id == 7 and 250 or 0 end

C_Map = {
  GetBestMapForUnit = function() return STATE.mapID end,
  GetPlayerMapPosition = function() return { GetXY = function() return STATE.x, STATE.y end } end,
  GetMapWorldSize = function() return 3470, 2314 end,
  GetWorldPosFromMapPos = function(ui, v) return 0, CreateVector2D(-v.y * 3000 + ui, -v.x * 3000) end,
  CanSetUserWaypointOnMap = function() return true end,
  SetUserWaypoint = function(p) STATE.waypoint = p end,
}
UiMapPoint = { CreateFromCoordinates = function(ui, x, y) return { ui = ui, x = x, y = y } end }
C_SuperTrack = { SetSuperTrackedUserWaypoint = function(v) STATE.supertrack = v end }
C_QuestLog = {
  GetAllCompletedQuestIDs = function() local t = {} for id in pairs(STATE.completed) do t[#t + 1] = id end return t end,
  GetNumQuestLogEntries = function() return #STATE.log end,
  GetInfo = function(i) return STATE.log[i] end,
  GetQuestObjectives = function(id) return (STATE.objectives and STATE.objectives[id]) or {} end,
  IsComplete = function(id) for _, e in ipairs(STATE.log) do if e.questID == id then return e.done end end return false end,
}
C_Timer = { After = function(_, fn) fn() end }

-- bags, item "Use:" effects and combat, driven by STATE
function GetItemCount(id) return (STATE.items and STATE.items[id]) or 0 end
function GetItemSpell(id) return STATE.useSpell and STATE.useSpell[id] end
function GetItemIcon(id) return 134400 end
function InCombatLockdown() return STATE.combat and true or false end

function FIRE(event, ...)
  for _, f in ipairs(frames) do
    if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
  end
end
function TICK(dt)
  for _, f in ipairs(frames) do if f.scripts.OnUpdate then f.scripts.OnUpdate(f, dt) end end
end
function PRINTED() local p = printed; printed = {}; return p end

-------------------------------------------------------------------- Fuck!I forget additions
-- everything below is driven by STATE so the tests can change the "game"
time = function(t) if t then return os.time(t) end return STATE.now or os.time() end
date = os.date
function GetLocale() return STATE.locale or "enUS" end
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
function UnitFactionGroup() return STATE.faction or "Horde" end
function UnitClass() return STATE.className or "Paladin", STATE.class or "PALADIN", 2 end
function UnitName() return "Thraldir" end
C_DateAndTime = {
  GetSecondsUntilDailyReset = function() return STATE.daily or 46380 end,
  GetSecondsUntilWeeklyReset = function() return STATE.weekly or 132780 end,
}
C_QuestLog.IsQuestFlaggedCompleted = function(id) return STATE.completed[id] and true or false end
C_QuestLog.GetInfo = function(i) local e = STATE.log[i]; if not e then return nil end
  return { title = e.title, questID = e.questID, isHeader = e.isHeader } end
C_QuestLog.IsComplete = function(id) for _, e in ipairs(STATE.log) do if e.questID == id then return e.done end end return false end
function RequestRaidInfo() end
function GetInventoryItemLink(_, slot) return STATE.equip and STATE.equip[slot] end
C_Container = {
  GetContainerNumSlots = function(bag) return STATE.bags and STATE.bags[bag] and #STATE.bags[bag] or 0 end,
  GetContainerItemInfo = function(bag, slot)
    local it = STATE.bags and STATE.bags[bag] and STATE.bags[bag][slot]
    if not it then return nil end
    return { hyperlink = "|cff1eff00|Hitem:1::|h[" .. it.name .. "]|h|r", stackCount = it.count or 1 }
  end,
}
function GetItemInfo(link)
  local name = link and link:match("%[(.-)%]")
  local loc = STATE.itemLoc and STATE.itemLoc[name] or ""
  return name, link, 2, 60, 58, "Armor", "Plate", 1, loc
end
GetItemCount = function(id) return (STATE.itemCountByID and STATE.itemCountByID[id]) or 0 end
C_Reputation = {
  GetNumFactions = function() return #(STATE.factions or {}) end,
  GetFactionDataByIndex = function(i) return STATE.factions[i] end,
}
function GetFactionInfoByID() return nil end
function GetNumSavedInstances() return #(STATE.saved or {}) end
function GetSavedInstanceInfo(i) local s = STATE.saved[i]
  return s.name, 1, s.reset or 3600, 9, true, false, 0, true, 10, "Normal", s.total, s.killed end
function GetProfessions() return STATE.prof1, STATE.prof2 end
function GetProfessionInfo(i) local p = STATE.profInfo[i]; return p[1], 0, 300, 300, 0, 0, p[2] end
function IsPlayerSpell(id) return STATE.spells and STATE.spells[id] or false end
C_Spell = { GetSpellInfo = function(x)
  local known = STATE.spellNames or {}
  if type(x) == "number" then return known[x] and { name = known[x] } or nil end
  for _, n in pairs(known) do if n == x then return { name = n } end end
  return nil end }
function GetSpellCooldown() return { startTime = 0, duration = 0 } end
function GetNumTradeSkills() return #(STATE.trade or {}) end
function GetTradeSkillLine() return STATE.tradeLine end
function GetTradeSkillInfo(i) return STATE.trade[i].name, "optimal" end
function GetTradeSkillCooldown(i) return STATE.trade[i].cd end
function GetCVar(k) if k == "portal" then return "EU" end return "0" end
