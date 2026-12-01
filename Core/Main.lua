local ADDON, SW = ...
-- Startup, saved variables, events, slash commands, waypoints.
local L, S, U = SW.L, SW.State, SW.Util
_G.FuckIForget = SW

local function defaults(t, d)
  for k, v in pairs(d) do
    if t[k] == nil then t[k] = type(v) == "table" and {} or v end
    if type(v) == "table" and type(t[k]) == "table" then defaults(t[k], v) end
  end
  return t
end

local function initDB()
  FuckIForgetDB = defaults(FuckIForgetDB or {}, { learned = {}, minimap = { angle = 200 }, boxOn = true, lang = "auto" })
  FuckIForgetCharDB = defaults(FuckIForgetCharDB or {},
    { tracked = {}, turnins = {}, writs = { list = {} }, cds = {}, profs = {}, scanned = {}, bank = {} })
  SW.SetLanguage(FuckIForgetDB.lang)
end

---------------------------------------------------------------- waypoint
function SW.SetWaypoint(target)
  if not target or not target.mapID then return end
  local ok = false
  if C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates then
    ok = pcall(function()
      local pt = UiMapPoint.CreateFromCoordinates(target.mapID, target.x / 100, target.y / 100)
      C_Map.SetUserWaypoint(pt)
      if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
    end)
  end
  if ok then U.printf(L.waypoint_set, string.format("%s (%.1f, %.1f)", target.name or "?", target.x, target.y))
  else U.printf(L.waypoint_fail, target.name or "?") end
end

---------------------------------------------------------------- refresh (coalesced)
local pending = false
local function doRefresh()
  pending = false
  if not FuckIForgetCharDB then return end
  S.ScanLog()
  S.ScanBags()
  S.ScanReputation()
  SW.Window.Refresh()
  SW.Tracker.Refresh()
  if S.IsMaxLevel() then S.CheckCompletions() end
end

function SW.Refresh(now)
  if now then doRefresh() return end
  if pending then return end
  pending = true
  if C_Timer and C_Timer.After then C_Timer.After(0.4, doRefresh) else doRefresh() end
end

---------------------------------------------------------------- events
local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:SetScript("OnEvent", function(self, event, a1, a2, a3)
  if event == "ADDON_LOADED" then
    if a1 ~= ADDON then return end
    initDB()
    self:UnregisterEvent("ADDON_LOADED")
    self:RegisterEvent("PLAYER_LOGIN")
  elseif event == "PLAYER_LOGIN" then
    SW.Minimap.Create()
    for _, e in ipairs({ "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_TURNED_IN", "UPDATE_FACTION", "BAG_UPDATE_DELAYED",
      "PLAYER_LEVEL_UP", "PLAYER_EQUIPMENT_CHANGED", "UPDATE_INSTANCE_INFO", "SKILL_LINES_CHANGED", "TRADE_SKILL_SHOW",
      "TRADE_SKILL_UPDATE", "BANKFRAME_OPENED", "BLACK_MARKET_OPEN", "SPELL_UPDATE_COOLDOWN" }) do
      pcall(self.RegisterEvent, self, e)
    end
    pcall(self.RegisterUnitEvent, self, "UNIT_SPELLCAST_SUCCEEDED", "player")
    if RequestRaidInfo then pcall(RequestRaidInfo) end
    SW.Refresh(true)
    if not FuckIForgetDB.setupDone then SW.Setup.Show() end
  elseif event == "QUEST_TURNED_IN" then
    S.OnTurnIn(a1)
    S.InvalidateRep()
    SW.Refresh()
  elseif event == "PLAYER_LEVEL_UP" then
    local lvl = a1 or UnitLevel("player")
    if lvl and lvl >= (SW.DB.levelGate.minLevel or 60) then
      SW.Locked.Hide()
      U.printf(L.awake)
    end
    SW.Refresh()
  elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
    if a1 == "player" then S.OnSpellCast(a3) SW.Refresh() end
  elseif event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_UPDATE" then
    S.OnTradeSkill()
    SW.Refresh()
  elseif event == "BANKFRAME_OPENED" then
    S.ScanBank()
    SW.Refresh()
  elseif event == "BLACK_MARKET_OPEN" then
    FuckIForgetCharDB.bmChecked = time()
    SW.Refresh()
  elseif event == "SPELL_UPDATE_COOLDOWN" then
    if SW.Window.IsShown() then SW.Refresh() end
  else
    if event == "UPDATE_FACTION" or event == "QUEST_ACCEPTED" or event == "PLAYER_LEVEL_UP" then S.InvalidateRep() end
    SW.Refresh()
  end
end)

---------------------------------------------------------------- slash
SLASH_FUCKIFORGET1 = "/fif"
SLASH_FUCKIFORGET2 = "/forget"
SlashCmdList.FUCKIFORGET = function(msg)
  msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if msg == "" then SW.Window.Toggle()
  elseif msg == "box" then SW.Tracker.Toggle()
  elseif msg == "setup" or msg == "config" or msg == "options" then SW.Setup.Show()
  elseif msg == "minimap" then
    FuckIForgetDB.minimap.hide = not FuckIForgetDB.minimap.hide or nil
    local b = SW.Minimap.Create()
    if FuckIForgetDB.minimap.hide then b:Hide() else b:Show() end
  elseif msg == "raidart" then
    for _, line in ipairs(S.JournalList()) do U.printf("%s", line) end
    for _, r in ipairs(SW.DB.raids.list) do U.printf("%s: %s", r.name, S.RaidArt(r.name) and "art found" or "no art") end
  elseif msg:match("^why %d+") then
    local id = tonumber(msg:match("%d+"))
    local why, name = S.WhyNot(id)
    U.printf("%d %s: %s", id, name or "", why)
  elseif msg == "learned" then
    for title, id in pairs(FuckIForgetDB.learned) do U.printf("%d  %s", id, title) end
  else
    U.printf(L.help)
  end
end
