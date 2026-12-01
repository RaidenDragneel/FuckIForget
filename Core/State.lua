local ADDON, SW = ...
-- The engine: reads the game (quest log, completed quests, cooldowns, bags, saved instances, reputation)
-- and turns DB entries into rows for the window and the box. Nothing here draws anything.
local U, L = SW.Util, SW.L
local S = {}
SW.State = S

local function DB() return SW.DB end
local K_GREEN, K_ORANGE = { 0.435, 0.816, 0.541 }, { 0.941, 0.635, 0.29 }
local function char() return FuckIForgetCharDB end
local function acct() return FuckIForgetDB end
local now = function() return time() end

---------------------------------------------------------------- player
function S.Player()
  local _, class = UnitClass("player")
  local faction = UnitFactionGroup and UnitFactionGroup("player") or "Horde"
  return { name = UnitName("player") or "?", level = UnitLevel("player") or 1, class = class or "WARRIOR",
    faction = (faction == "Alliance") and "Alliance" or "Horde" }
end

function S.IsMaxLevel() return (UnitLevel("player") or 1) >= (DB().levelGate.minLevel or 60) end

---------------------------------------------------------------- resets
function S.SecondsToDaily()
  local s = U.try(C_DateAndTime and C_DateAndTime.GetSecondsUntilDailyReset)
  if not s then s = U.try(GetQuestResetTime) end
  if s and s > 0 then return s end
  return nil
end

function S.SecondsToWeekly()
  local s = U.try(C_DateAndTime and C_DateAndTime.GetSecondsUntilWeeklyReset)
  if s and s > 0 then return s end
  -- fallback from the DB (EU Wednesday 04:00 UTC / US Tuesday 15:00 UTC)
  local region = (GetCVar and GetCVar("portal")) == "US" and "US" or "EU"
  local f = DB().reset.fallback[region]
  local t = now()
  local utc = date("!*t", t)
  local days = (f.weekday - utc.wday) % 7
  local target = t - (utc.hour * 3600 + utc.min * 60 + utc.sec) + days * 86400 + f.hourUTC * 3600
  if target <= t then target = target + 7 * 86400 end
  return target - t
end

-- moment of the last weekly / daily reset (to tell "done this week" from older turn-ins)
function S.LastWeeklyReset() return now() - (7 * 86400 - (S.SecondsToWeekly() or 0)) end
function S.LastDailyReset() return now() - (86400 - (S.SecondsToDaily() or 86400)) end

---------------------------------------------------------------- quests
local log = { byID = {}, byTitle = {} }
S.log = log

function S.ScanLog()
  log.byID, log.byTitle = {}, {}
  local n = U.try(C_QuestLog and C_QuestLog.GetNumQuestLogEntries)
  if n then
    for i = 1, n do
      local info = U.try(C_QuestLog.GetInfo, i)
      if info and not info.isHeader and info.questID and info.title then
        local done = U.try(C_QuestLog.IsComplete, info.questID)
        log.byID[info.questID] = { title = info.title, complete = done and true or false }
        log.byTitle[info.title] = info.questID
      end
    end
  elseif GetNumQuestLogEntries then
    local num = GetNumQuestLogEntries()
    for i = 1, num do
      local title, _, _, isHeader, _, isComplete, _, questID = GetQuestLogTitle(i)
      if title and not isHeader and questID then
        log.byID[questID] = { title = title, complete = isComplete == 1 or isComplete == true }
        log.byTitle[title] = questID
      end
    end
  end
  -- remember the id of the quests we track by title only (In Demand variants, writs, T0.5 chain)
  local learned = acct().learned
  for title, id in pairs(log.byTitle) do
    if S.WatchedTitle(title) then learned[title] = id end
  end
end

local watched
function S.WatchedTitle(title)
  if not watched then
    watched = {}
    for _, st in ipairs(DB().dungeonSet2.chain) do
      for _, npc in ipairs({ "Deliana", "Mok'var" }) do watched[(st.name:gsub("{npc}", npc))] = true end
    end
  end
  return watched[title] or title:find("^In Demand %- ") or title:find(DB().writs.questTitlePattern)
    or title:find("^Field of Honor: Week") or false
end

function S.Flagged(id)
  if not id then return false end
  local r = U.try(C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted, id)
  if r == nil then r = U.try(IsQuestFlaggedCompleted, id) end
  return r and true or false
end

function S.IdFor(title) return log.byTitle[title] or acct().learned[title] end

-- turned in after a given moment (recorded by QUEST_TURNED_IN, by title)
function S.TurnedInSince(title, since)
  local t = char().turnins[title]
  return t and t >= since
end

function S.Objectives(id)
  local list = U.try(C_QuestLog and C_QuestLog.GetQuestObjectives, id) or {}
  local out = {}
  for _, o in ipairs(list) do out[#out + 1] = { text = o.text or "?", done = o.finished and true or false } end
  return out
end

function S.OnTurnIn(questID)
  local e = log.byID[questID]
  local title = e and e.title
  if not title then
    for t, id in pairs(acct().learned) do if id == questID then title = t break end end
  end
  if not title then return end
  char().turnins[title] = now()
  if title:find(DB().writs.questTitlePattern) then
    local w = char().writs
    if (w.since or 0) < S.LastDailyReset() then w.since, w.list = now(), {} end
    w.list[#w.list + 1] = title:gsub(DB().writs.questTitlePattern, "")
  end
end

---------------------------------------------------------------- bags, equipment, bank
local ITEMS = {}           -- [name] = count, rebuilt on BAG_UPDATE_DELAYED
local GEAR = {}            -- list of { name =, loc = } for equipped + bags + bank cache

local function addLink(link, count, intoGear)
  local name = U.linkName(link)
  if not name then return end
  ITEMS[name] = (ITEMS[name] or 0) + (count or 1)
  if intoGear then
    local loc = select(9, U.try(GetItemInfo, link))
    if loc and loc ~= "" then GEAR[#GEAR + 1] = { name = name, loc = loc } end
  end
end

function S.ScanBags()
  ITEMS, GEAR = {}, {}
  for slot = 1, 19 do
    local link = U.try(GetInventoryItemLink, "player", slot)
    if link then addLink(link, 1, true) end
  end
  local C = C_Container
  for bag = 0, 4 do
    local n = (C and U.try(C.GetContainerNumSlots, bag)) or U.try(GetContainerNumSlots, bag) or 0
    for s = 1, n do
      local link, count
      if C and C.GetContainerItemInfo then
        local info = U.try(C.GetContainerItemInfo, bag, s)
        if info then link, count = info.hyperlink, info.stackCount end
      else
        local _, c, _, _, _, _, l = U.try(GetContainerItemInfo, bag, s)
        link, count = l, c
      end
      if link then addLink(link, count, true) end
    end
  end
  for _, g in ipairs(char().bank or {}) do GEAR[#GEAR + 1] = g end
end

-- bank contents are only readable while it is open: keep the gear pieces we care about
function S.ScanBank()
  local C = C_Container
  local list = {}
  local bags = { -1, 5, 6, 7, 8, 9, 10, 11 }
  for _, bag in ipairs(bags) do
    local n = (C and U.try(C.GetContainerNumSlots, bag)) or U.try(GetContainerNumSlots, bag) or 0
    for s = 1, n do
      local link
      if C and C.GetContainerItemInfo then
        local info = U.try(C.GetContainerItemInfo, bag, s); link = info and info.hyperlink
      else
        link = select(7, U.try(GetContainerItemInfo, bag, s))
      end
      local name = U.linkName(link)
      local loc = link and select(9, U.try(GetItemInfo, link))
      if name and loc and loc ~= "" then list[#list + 1] = { name = name, loc = loc } end
    end
  end
  char().bank = list
end

function S.ItemCount(name) return ITEMS[name] or 0 end
function S.CountPrefix(pattern)
  local n = 0
  for name, c in pairs(ITEMS) do if name:find(pattern) then n = n + c end end
  return n
end

---------------------------------------------------------------- professions and cooldowns
local PROF_IDS = { Alchemy = 171, Tailoring = 197 }

local function professions()
  local have = {}
  local p1, p2 = U.try(GetProfessions)
  for _, idx in ipairs({ p1, p2 }) do
    if idx then
      local name, _, _, _, _, _, skillLine = U.try(GetProfessionInfo, idx)
      for prof, id in pairs(PROF_IDS) do
        if skillLine == id or name == prof then have[prof] = true end
      end
    end
  end
  local n = U.try(GetNumSkillLines) or 0
  for i = 1, n do
    local name = U.try(GetSkillLineInfo, i)
    if name and PROF_IDS[name] then have[name] = true end
  end
  for prof in pairs(char().profs or {}) do have[prof] = true end   -- seen in the trade skill window
  return have
end
S.Professions = professions

local function spellName(id)
  if not id then return nil end
  local info = U.try(C_Spell and C_Spell.GetSpellInfo, id)
  if type(info) == "table" then return info.name end
  return (U.try(GetSpellInfo, id))
end

local function knowsSpellNamed(name)
  local info = U.try(C_Spell and C_Spell.GetSpellInfo, name)
  if type(info) == "table" and info.name then return true end
  return U.try(GetSpellInfo, name) ~= nil
end

-- which cooldown entry a recipe / spell name belongs to
local function cdKeyFor(name)
  if not name then return nil end
  for _, c in ipairs(DB().cooldowns) do
    if c.spellName and name == c.spellName then return c.key end
    if c.namePattern and name:find(c.namePattern) then
      local skip = false
      for _, x in ipairs(c.excludes or {}) do if name:find(x) then skip = true end end
      if not skip then return c.key end
    end
  end
end

function S.OnTradeSkill()
  local n = U.try(GetNumTradeSkills) or 0
  local prof = U.try(GetTradeSkillLine)
  if prof and PROF_IDS[prof] then char().profs[prof] = true; char().scanned[prof] = true end
  for i = 1, n do
    local name, kind = U.try(GetTradeSkillInfo, i)
    if name and kind ~= "header" then
      local key = cdKeyFor(name)
      if key then
        local cd = U.try(GetTradeSkillCooldown, i)
        char().cds[key] = { known = true, ends = now() + (cd or 0) }
      end
    end
  end
end

function S.OnSpellCast(spellID)
  local name = spellName(spellID)
  local key = cdKeyFor(name)
  if not key then return end
  for _, c in ipairs(DB().cooldowns) do
    if c.key == key then char().cds[key] = { known = true, ends = now() + (c.hours or 24) * 3600 } end
  end
end

---------------------------------------------------------------- reputation
local STANDING = { "Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted" }
local REP = {}

function S.ScanReputation()
  REP = {}
  local R = C_Reputation
  local n = (R and U.try(R.GetNumFactions)) or U.try(GetNumFactions) or 0
  for i = 1, n do
    if R and R.GetFactionDataByIndex then
      local d = U.try(R.GetFactionDataByIndex, i)
      if d and d.name and not d.isHeader then
        REP[d.name] = { standing = d.reaction or 4, min = d.currentReactionThreshold or 0,
          max = d.nextReactionThreshold or 1, value = d.currentStanding or 0, id = d.factionID }
      end
    else
      local name, _, standing, bMin, bMax, value, _, _, isHeader, _, hasRep, _, _, fid = U.try(GetFactionInfo, i)
      if name and (not isHeader or hasRep) then
        REP[name] = { standing = standing or 4, min = bMin or 0, max = bMax or 1, value = value or 0, id = fid }
      end
    end
  end
  -- factions with a known id, even when their header is collapsed
  for _, f in pairs(DB().factions) do
    if f.factionID and not REP[f.name] then
      local name, _, standing, bMin, bMax, value = U.try(GetFactionInfoByID, f.factionID)
      if name then REP[f.name] = { standing = standing or 4, min = bMin or 0, max = bMax or 1, value = value or 0, id = f.factionID } end
    end
  end
end

function S.Standing(i)
  return (_G and _G["FACTION_STANDING_LABEL" .. i]) or STANDING[i] or "?"
end

---------------------------------------------------------------- rows
-- row = { key, title, badge, kind = done|progress|warn|todo|ready|cd|info, sub, steps = {{text, done}},
--         reward, done, target = {map, x, y, name}, box = short line for the on-screen box }

local function npcTarget(npcKey)
  local n = DB().npcs[npcKey]
  if not n then return nil end
  local m = DB().maps[n.map]
  return { mapID = m and m.mapID, x = n.x, y = n.y, name = n.name }
end

local function inDemandRow()
  local D = DB().inDemand
  local since = S.LastWeeklyReset()
  local active, id
  for _, v in ipairs(D.variants) do
    local vid = v.questID or S.IdFor(v.title)
    if (vid and log.byID[vid]) or log.byTitle[v.title] then active, id = v, vid or log.byTitle[v.title] break end
  end
  for _, v in ipairs(D.variants) do
    if S.TurnedInSince(v.title, since) then
      return { key = D.key, title = v.title, badge = L.done, kind = "done", done = true,
        sub = "Pix Xizzix · Booty Bay", reward = "Undermine Satchel · 10-100g", target = npcTarget(D.npc), box = v.title }
    end
  end
  if active then
    local steps, got = {}, 0
    local objs = S.Objectives(id)
    for i, o in ipairs(active.objectives) do
      local done = objs[i] and objs[i].done or false
      if done then got = got + 1 end
      steps[#steps + 1] = { text = o.item .. " · " .. o.dungeon, done = done }
    end
    local complete = log.byID[id] and log.byID[id].complete
    return { key = D.key, title = active.title, badge = complete and L.ready or (got .. " / " .. #active.objectives),
      kind = complete and "ready" or "warn", sub = L.no_catchup, steps = steps,
      boxTitle = "In Demand", boxSteps = (function()
        local t = {}
        for i, o in ipairs(active.objectives) do t[i] = { text = o.item, done = steps[i].done } end
        return t end)(),
      boxSub = (function()
        -- "Dire Maul · 2/3" when the three bosses share a dungeon, otherwise just the count
        local base, same = active.objectives[1].dungeon:gsub(" East$", ""):gsub(" West$", ""):gsub(" North$", ""), true
        for _, o in ipairs(active.objectives) do
          local b = o.dungeon:gsub(" East$", ""):gsub(" West$", ""):gsub(" North$", "")
          if b ~= base then same = false end
        end
        return (same and (base .. " · ") or "") .. string.format("%d/%d · expires at reset", got, #active.objectives)
      end)(),
      reward = "Undermine Satchel · 10-100g", target = npcTarget(D.npc),
      box = string.format("In Demand %d/%d", got, #active.objectives), warn = true }
  end
  return { key = D.key, title = "In Demand", badge = L.available, kind = "todo", sub = L.in_demand_pick,
    reward = "Undermine Satchel · 10-100g", target = npcTarget(D.npc), box = "In Demand: Pix Xizzix" }
end

local function fieldOfHonorRows()
  local F = DB().fieldOfHonor
  local rows, since = {}, S.LastWeeklyReset()
  local doneWeeks = {}
  for _, w in ipairs(F.weeks) do
    local title = string.format("Field of Honor: Week %d", w.week)
    local inLog = log.byID[w.questID]
    local done = S.Flagged(w.questID) or (char().turnins[title] ~= nil)
    local reward = string.format("%d Honor · %d RP%s", w.honor, w.rankPoints, w.legacyPoint and " · Legacy Point" or "")
    if done then
      doneWeeks[#doneWeeks + 1] = w.week
    else
      local steps = {}
      if inLog then
        for _, o in ipairs(S.Objectives(w.questID)) do steps[#steps + 1] = { text = o.text, done = o.done } end
      end
      local complete = inLog and inLog.complete
      rows[#rows + 1] = { key = F.key .. w.week, title = title,
        badge = complete and L.ready or (inLog and L.in_progress or L.available),
        kind = complete and "ready" or (inLog and "progress" or "todo"), sub = w.objective .. " · " .. L.catchup,
        steps = steps, reward = reward, target = npcTarget(F.npc), box = "FoH " .. w.week .. ": " .. w.objective,
        boxSub = complete and "Completed · turn in at Wizzik, Gadgetzan" or w.objective }
    end
  end
  if #doneWeeks > 0 then
    rows[#rows + 1] = { key = F.key .. "DONE", title = "Field of Honor: " .. table.concat(doneWeeks, ", "),
      badge = L.done, kind = "done", done = true, sub = "Wizzik Dustfizz · Gadgetzan", reward = "", noTrack = true }
  end
  return rows
end

function S.WeeklyRows()
  if not S.IsMaxLevel() then return {} end
  local rows = { inDemandRow() }
  for _, r in ipairs(fieldOfHonorRows()) do rows[#rows + 1] = r end
  return rows
end

function S.CooldownRows()
  local rows = {}
  local W = DB().writs
  local w = char().writs
  if (w.since or 0) < S.LastDailyReset() then w.since, w.list = now(), {} end
  local inBags = S.CountPrefix("^Sealed .*Writ$")
  local steps = {}
  for _, n in ipairs(w.list) do steps[#steps + 1] = { text = n, done = true } end
  if inBags > 0 then steps[#steps + 1] = { text = string.format(L.writs_bags, inBags), done = false } end
  rows[#rows + 1] = { key = W.key, title = L.writs_title, badge = string.format(L.writs_today, #w.list),
    kind = inBags > 0 and "progress" or (#w.list > 0 and "done" or "todo"), sub = L.writs_where, steps = steps,
    reward = "+75 / 125 / 200 rep", box = string.format("Writs: %d today%s", #w.list, inBags > 0 and (", " .. inBags .. " in bags") or ""),
    boxName = "Writs" .. (inBags > 0 and (" · " .. inBags .. " in bags") or ""), boxState = #w.list .. " today" }

  local have, any = professions(), false
  for _, c in ipairs(DB().cooldowns) do
    local show
    if c.legacyPerk then show = knowsSpellNamed(c.spellName)
    else
      show = have[c.profession]
      -- the profession window was read and this recipe was not in it: the character does not know it
      if show and char().scanned[c.profession] and not char().cds[c.key] then show = false end
    end
    if show then
      any = true
      local rec = char().cds[c.key]
      local known = rec and rec.known
      if not known and c.spellIDHint and U.try(IsPlayerSpell, c.spellIDHint) then known = true end
      if c.legacyPerk then known = true end
      local left = rec and rec.ends and (rec.ends - now()) or nil
      if c.legacyPerk then
        local st, dur = U.try(GetSpellCooldown, c.spellName)
        if type(st) == "table" then st, dur = st.startTime, st.duration end
        if st and dur and dur > 1.5 then left = st + dur - (U.try(GetTime) or 0) else left = 0 end
      end
      local title = c.spellName or (c.key == "TRANSMUTE_ELEMENTAL" and "Transmute (elemental)") or c.key
      local row = { key = "CD_" .. c.key, title = title, reward = string.format("%dh", c.hours),
        sub = (c.profession or "Legacy perk") .. (c.confidence ~= "verified" and (" · " .. L.unverified) or "") }
      if not known and not rec then
        row.badge, row.kind, row.sub = "?", "info", L.cd_unknown
      elseif left and left > 0 then
        row.badge, row.kind, row.box = U.fmtDuration(left), "cd", title .. ": " .. U.fmtDuration(left)
      else
        row.badge, row.kind, row.box = L.ready, "ready", title .. ": " .. L.ready
      end
      rows[#rows + 1] = row
    end
  end
  if not any then rows[#rows + 1] = { key = "CD_NONE", title = L.cd_none, badge = "", kind = "info", noTrack = true } end

  local bm = DB().blackMarket
  local checked = (char().bmChecked or 0) >= S.LastDailyReset()
  rows[#rows + 1] = { key = bm.key, title = L.bm_title, badge = checked and L.bm_checked or L.reminder,
    kind = checked and "done" or "todo", done = checked, sub = L.bm_reminder .. " · Madam Swyndle, Powderfuse Port",
    boxState = checked and L.bm_checked or "check lots",
    reward = "", target = npcTarget(bm.npc), box = L.bm_title .. (checked and (": " .. L.bm_checked) or "") }
  return rows
end

local function raidsOpen()
  local a = DB().raids.availableFrom
  return now() >= time({ year = a.year, month = a.month, day = a.day, hour = 6 })
end
S.RaidsOpen = raidsOpen

function S.RaidRows()
  local R = DB().raids
  local saved = {}
  local n = U.try(GetNumSavedInstances) or 0
  for i = 1, n do
    local name, _, reset, _, locked, _, _, isRaid, _, _, numEnc, progress = U.try(GetSavedInstanceInfo, i)
    if name and locked and reset and reset > 0 then saved[name:lower()] = { total = numEnc or 0, killed = progress or 0 } end
  end
  local rows = {}
  local a = R.availableFrom
  local opens = date("%a %d %b", time({ year = a.year, month = a.month, day = a.day, hour = 12 }))
  for _, r in ipairs(R.list) do
    local att = L.no_attunement
    if r.attunement then
      local c = S.OnyxiaChain()
      att = c.complete and (U.hex(K_GREEN) .. "Drakefire Amulet: attuned|r")
        or (U.hex(K_ORANGE) .. L.needs_amulet .. string.format(" (%d/%d)", c.done, c.total) .. "|r")
    end
    local row = { key = "RAID_" .. r.key, title = r.name,
      reward = string.format("%d players · %d %s", r.size, r.bosses, r.bosses == 1 and "boss" or "bosses"),
      sub = r.where .. " · " .. att }
    if not raidsOpen() then
      row.badge, row.kind, row.noTrack, row.noCheck = string.format(L.raids_opens, opens), "info", true, true
    else
      local s = saved[r.name:lower()]
      if s then
        row.badge = string.format(L.raids_progress, s.killed, s.total > 0 and s.total or r.bosses)
        row.kind = (s.total > 0 and s.killed >= s.total) and "done" or "progress"
        row.done = row.kind == "done"
        row.box = r.name .. " " .. s.killed .. "/" .. (s.total > 0 and s.total or r.bosses)
      else
        row.badge, row.kind, row.box = L.raids_free, "todo", r.name .. ": " .. L.raids_free
      end
    end
    rows[#rows + 1] = row
  end
  return rows
end

-- raid artwork from the game's Encounter Journal (the official instance art), found by name.
-- Returns { lore =, button =, bg = } texture ids/paths, or nil when the client has no journal entry.
local ART = {}
local function plain(n) return (n or ""):lower():gsub("^the ", ""):gsub("[^%a]", "") end
function S.RaidArt(name)
  local key = plain(name)
  if ART[key] ~= nil then return ART[key] or nil end
  ART[key] = false
  if not EJ_GetNumTiers or not EJ_GetInstanceByIndex then return nil end
  local before = U.try(EJ_GetCurrentTier)
  local tiers = U.try(EJ_GetNumTiers) or 0
  for t = 1, tiers do
    U.try(EJ_SelectTier, t)
    for _, isRaid in ipairs({ true, false }) do
      for i = 1, 80 do
        local id, iname, _, bg, button1, lore, button2 = U.try(EJ_GetInstanceByIndex, i, isRaid)
        if not id then break end
        if plain(iname) == key then
          ART[key] = { lore = lore, button = button2 or button1, bg = bg, instanceID = id }
        end
      end
    end
  end
  if before then U.try(EJ_SelectTier, before) end
  return ART[key] or nil
end

-- everything the journal knows, for /fif raidart (to check names in the Forever client)
function S.JournalList()
  local out = {}
  if not EJ_GetNumTiers then return out end
  local before = U.try(EJ_GetCurrentTier)
  for t = 1, (U.try(EJ_GetNumTiers) or 0) do
    U.try(EJ_SelectTier, t)
    for i = 1, 80 do
      local id, iname = U.try(EJ_GetInstanceByIndex, i, true)
      if not id then break end
      out[#out + 1] = string.format("%d %s", id, iname or "?")
    end
  end
  if before then U.try(EJ_SelectTier, before) end
  return out
end

-- short counters for the sidebar tabs
function S.TabCounts()
  local c = {}
  local wk, wd = 0, 0
  for _, r in ipairs(S.WeeklyRows()) do if not r.noTrack then wk = wk + 1; if r.done or r.kind == "done" then wd = wd + 1 end end end
  c.weekly = wk > 0 and string.format("%d / %d", wd, wk) or ""
  local ready = 0
  for _, r in ipairs(S.CooldownRows()) do if r.kind == "ready" then ready = ready + 1 end end
  c.cooldowns = ready > 0 and (ready .. " " .. L.ready:lower()) or ""
  if raidsOpen() then
    local saved = 0
    for _, r in ipairs(S.RaidRows()) do if r.kind ~= "todo" then saved = saved + 1 end end
    c.raids = saved .. " / " .. #DB().raids.list
  else
    local a = DB().raids.availableFrom
    c.raids = date("%d %b", time({ year = a.year, month = a.month, day = a.day, hour = 12 }))
  end
  local o = S.OnyxiaChain()
  c.preraid = o.complete and "Ony ok" or string.format("%d / %d", o.done, o.total)
  c.rep = tostring(#S.RepRows())
  local d = S.Darkmoon()
  c.darkmoon = d and (d.isOpen and L.available or U.fmtDuration(d.open - now()):match("^%S+")) or ""
  return c
end

---------------------------------------------------------------- pre-raid
local function fill(s, p)
  local city = p.faction == "Alliance" and "Ironforge" or "Orgrimmar"
  local npc = p.faction == "Alliance" and "Deliana" or "Mok'var"
  return (s:gsub("{city}", city):gsub("{npc}", npc))
end

-- steps = { {name, where, questID?, upgrade?} } -> list with done/now/todo and how many are done
local function chainState(steps, isDone, isActive)
  local last = 0
  for i, st in ipairs(steps) do
    if isDone(st, i) or isActive(st, i) then last = i end
  end
  local out, ndone = {}, 0
  for i, st in ipairs(steps) do
    local state
    if isDone(st, i) or i < last then state = "done" ndone = ndone + 1
    elseif i == last or (last == 0 and i == 1) then state = "now"
    else state = "todo" end
    out[i] = { name = st.name, where = st.where, state = state, upgrade = st.upgrade }
  end
  return out, ndone
end

function S.OnyxiaChain()
  local p = S.Player()
  local A = DB().attunements.ONYXIA
  local steps = A[p.faction]
  if S.ItemCount(A.reward.name) > 0 or (U.try(GetItemCount, A.reward.itemID, true) or 0) > 0 then
    local out = {}
    for i, st in ipairs(steps) do out[i] = { name = st.name, where = st.where, state = "done" } end
    return { steps = out, done = #steps, total = #steps, complete = true }
  end
  local out, n = chainState(steps,
    function(st) return st.questID and S.Flagged(st.questID) end,
    function(st) return (st.questID and log.byID[st.questID]) or (st.item and S.ItemCount(st.name) > 0) end)
  return { steps = out, done = n, total = #steps }
end

function S.T05Chain()
  local p = S.Player()
  local D = DB().dungeonSet2
  local steps = {}
  for i, st in ipairs(D.chain) do
    steps[i] = { name = fill(st.name, p), where = fill(st.where, p), upgrade = st.upgrade, random = st.random }
  end
  local out, n = chainState(steps,
    function(st) local id = S.IdFor(st.name) return (id and S.Flagged(id)) or char().turnins[st.name] ~= nil end,
    function(st) return log.byTitle[st.name] ~= nil end)
  return { steps = out, done = n, total = #steps }
end

-- piece names carry the set's word (English client): Lightforge Helm, Helm of Valor, Coif of Elements...
local SET_WORD = {
  t0 = { PALADIN = "Lightforge", WARRIOR = "of Valor", HUNTER = "Beaststalker", ROGUE = "Shadowcraft", PRIEST = "Devout",
    MAGE = "Magister's", WARLOCK = "Dreadmist", DRUID = "Wildheart", SHAMAN = "of Elements" },
  t05 = { PALADIN = "Soulforge", WARRIOR = "of Heroism", HUNTER = "Beastmaster", ROGUE = "Darkmantle", PRIEST = "Virtuous",
    MAGE = "Sorcerer's", WARLOCK = "Deathmist", DRUID = "Feralheart", SHAMAN = "Five Thunders" },
}
local SLOT_OF = { INVTYPE_HEAD = "HEAD", INVTYPE_SHOULDER = "SHOULDER", INVTYPE_CHEST = "CHEST", INVTYPE_ROBE = "CHEST",
  INVTYPE_WRIST = "WRIST", INVTYPE_HAND = "HANDS", INVTYPE_WAIST = "WAIST", INVTYPE_LEGS = "LEGS", INVTYPE_FEET = "FEET" }
S.SLOTS = { "HEAD", "SHOULDER", "CHEST", "WRIST", "HANDS", "WAIST", "LEGS", "FEET" }

function S.SetPieces(tier)
  local p = S.Player()
  local word = SET_WORD[tier][p.class]
  local have = {}
  if word then
    for _, g in ipairs(GEAR) do
      local slot = SLOT_OF[g.loc]
      if slot and g.name:find(word, 1, true) then have[slot] = true end
    end
  end
  local setName = (tier == "t0" and DB().dungeonSet1.sets or DB().dungeonSet2.sets)[p.class] or "?"
  return { name = setName, have = have, count = U.count(have) }
end

---------------------------------------------------------------- reputation rows
local context
local repCache, repCacheAt = nil, -100
function S.InvalidateRep() repCache = nil end
function S.RepRows()
  local t = U.try(GetTime) or 0
  if repCache and t - repCacheAt < 5 then return repCache end
  local rows = {}
  local ctx = context()
  local byName = {}
  for key, f in pairs(DB().factions) do byName[f.name] = { key = key, f = f } end
  for name, r in pairs(REP) do
    if r.id and not (r.standing >= 8 and (r.value or 0) >= (r.max or 0) - 1) then
      local quests = S.RepQuests(r.id, ctx)
      if #quests > 0 then
        local span = math.max(1, (r.max or 1) - (r.min or 0))
        local into = (r.value or 0) - (r.min or 0)
        local tip = ""
        local d = byName[name]
        local src = d and d.f.sources and d.f.sources[1]
        if src then
          if src.item and src.count and src.rep then tip = string.format("%d %s = %d rep", src.count, src.item, src.rep)
          elseif src.item then tip = "Turn in " .. src.item
          elseif src.desc then tip = src.desc end
          if src.capStanding then tip = tip .. " · up to " .. src.capStanding end
        end
        local best = 0
        for _, q in ipairs(quests) do best = math.max(best, q.rep) end
        if tip == "" then tip = string.format("best +%d", best) end
        rows[#rows + 1] = { key = "REP_" .. r.id, dbKey = d and d.key, factionID = r.id, name = name,
          standing = S.Standing(r.standing), standingID = r.standing, quests = #quests,
          pct = math.max(0, math.min(1, into / span)), value = string.format("%d / %d", into, span), tip = tip }
      end
    end
  end
  table.sort(rows, function(a, b)
    if a.quests ~= b.quests then return a.quests > b.quests end
    return a.name < b.name
  end)
  repCache, repCacheAt = rows, t
  return rows
end

-- quests this character can still take that give reputation with a faction (QuestieDB data).
-- Every check Questie knows: level (min/max), race, class, profession skill, reputation needed (min/max),
-- prerequisites (any of / all of), exclusive quests, chain already moved on, parent/starting/until quests,
-- required spell, already completed (repeatable ones stay), in the quest log.
local SKILL_IDS = { Alchemy = 171, Blacksmithing = 164, Cooking = 185, Enchanting = 333, Engineering = 202,
  ["First Aid"] = 129, Fishing = 356, Herbalism = 182, Leatherworking = 165, Mining = 186, Skinning = 393, Tailoring = 197 }

local function skillRanks()
  local r = {}
  local p1, p2, arch, fish, cook, aid = U.try(GetProfessions)
  for _, idx in ipairs({ p1, p2, arch, fish, cook, aid }) do
    if idx then
      local name, _, rank, _, _, _, line = U.try(GetProfessionInfo, idx)
      if line then r[line] = rank or 0 end
      if name and SKILL_IDS[name] then r[SKILL_IDS[name]] = rank or 0 end
    end
  end
  for i = 1, (U.try(GetNumSkillLines) or 0) do
    local name, isHeader, _, rank = U.try(GetSkillLineInfo, i)
    if name and not isHeader and SKILL_IDS[name] then r[SKILL_IDS[name]] = rank or 0 end
  end
  return r
end

local function repValue(fid)
  for _, r in pairs(REP) do if r.id == fid then return r.value or 0 end end
  return 0                                   -- never met: Neutral 0
end

local function bitSet(mask, bit) return math.floor(mask / bit) % 2 == 1 end

local function raceBit()
  local _, token, id = UnitRace("player")
  local map = { Human = 1, Orc = 2, Dwarf = 3, NightElf = 4, Scourge = 5, Undead = 5, Tauren = 6, Gnome = 7, Troll = 8 }
  local n = (token and map[token]) or (type(id) == "number" and id <= 8 and id) or nil
  if n then return 2 ^ (n - 1) end
  return (S.Player().faction == "Horde") and 2 ^ 33 or 2 ^ 32    -- Skyborne (Forever)
end

local function done(id) return id and S.Flagged(id) end
local function active(id) return id and log.byID[id] ~= nil end

-- returns ok, reason (reason is only for /fif why)
local function canTake(q, c, ctx)
  local id = q[1]
  local repeatable = c.special and bitSet(c.special, 1)
  if not repeatable and done(id) then return false, "completed" end
  if q[4] > ctx.level then return false, "level " .. q[4] end
  if c.maxl and ctx.level > c.maxl then return false, "max level " .. c.maxl end
  if c.races and c.races > 0 and not bitSet(c.races, ctx.race) then return false, "race" end
  if c.side and c.side ~= ctx.side then return false, "other faction" end
  if c.classes and c.classes > 0 and not bitSet(c.classes, ctx.class) then return false, "class" end
  if c.skill and c.skill[1] > 0 and (ctx.skills[c.skill[1]] or -1) < c.skill[2] then return false, "profession" end
  if c.minRep and repValue(c.minRep[1]) < c.minRep[2] then return false, "reputation too low" end
  if c.maxRep and repValue(c.maxRep[1]) >= c.maxRep[2] then return false, "reputation too high" end
  if c.preAll then for _, p in ipairs(c.preAll) do if not done(p) then return false, "needs quest " .. p end end end
  if c.pre then
    local any = false
    for _, p in ipairs(c.pre) do if done(p) then any = true break end end
    if not any then return false, "needs one of the previous quests" end
  end
  if c.excl then for _, x in ipairs(c.excl) do if done(x) or active(x) then return false, "exclusive with " .. x end end end
  if c.next and not repeatable and (done(c.next) or active(c.next)) then return false, "chain moved on" end
  if c.untilDone and done(c.untilDone) then return false, "no longer available" end
  if c.startWith and not (done(c.startWith) or active(c.startWith)) then return false, "not started yet" end
  if c.parent and not active(c.parent) then return false, "needs parent quest active" end
  if c.disabledBy and active(c.disabledBy) then return false, "disabled by an active quest" end
  if c.spell and c.spell > 0 and not U.try(IsPlayerSpell, c.spell) then return false, "needs a spell" end
  return true
end

context = function()
  local _, _, classID = UnitClass("player")
  return { level = UnitLevel("player") or 1, race = raceBit(), class = 2 ^ ((classID or 1) - 1), skills = skillRanks(),
    side = S.Player().faction == "Alliance" and "A" or "H" }
end

function S.RepQuests(factionID, ctx)
  local list = SW.RepQuests and SW.RepQuests[factionID]
  local out = {}
  if not list then return out end
  ctx = ctx or context()
  for _, q in ipairs(list) do
    local c = q[10] or {}
    if canTake(q, c, ctx) then
      local id, name, lvl, _, ui, rep, giver, x, y = q[1], q[2], q[3], q[4], q[5], q[6], q[7], q[8], q[9]
      local tags = {}
      if c.special and bitSet(c.special, 1) then tags[#tags + 1] = "Repeatable" end
      if c.qflags and bitSet(c.qflags, 4096) then tags[#tags + 1] = "Daily" end
      if c.qflags and bitSet(c.qflags, 32768) then tags[#tags + 1] = "Weekly" end
      if c.qflags and bitSet(c.qflags, 64) then tags[#tags + 1] = "Raid" end
      local chain
      if c.pre or c.preAll then chain = "Chain step" elseif c.children or c.next then chain = "Starts a chain" end
      local zone = "?"
      if ui and ui > 0 then
        local info = U.try(C_Map and C_Map.GetMapInfo, ui)
        zone = (type(info) == "table" and info.name) or zone
      end
      out[#out + 1] = { id = id, name = name, level = lvl, rep = rep, zone = zone, giver = giver, tags = tags, chain = chain,
        inLog = active(id), target = (ui > 0 and x > 0) and { mapID = ui, x = x, y = y, name = giver } or nil }
    end
  end
  table.sort(out, function(a, b)
    if a.inLog ~= b.inLog then return a.inLog end
    if a.rep ~= b.rep then return a.rep > b.rep end
    return a.level < b.level
  end)
  return out
end

-- why a quest is not offered (for /fif why <questID>)
function S.WhyNot(questID)
  local ctx = context()
  for fid, list in pairs(SW.RepQuests or {}) do
    for _, q in ipairs(list) do
      if q[1] == questID then
        local ok, why = canTake(q, q[10] or {}, ctx)
        return ok and "available" or why, q[2]
      end
    end
  end
  return "not a reputation quest in the database"
end

---------------------------------------------------------------- darkmoon
-- opens the Monday after the first Saturday of the month, for 7 days, alternating Elwynn / Mulgore
function S.DarkmoonFor(year, month)
  local D = DB().darkmoonFaire
  local first = time({ year = year, month = month, day = 1, hour = 12 })
  local wday = tonumber(date("%w", first))          -- 0 = Sunday ... 6 = Saturday
  local firstSat = 1 + (6 - wday) % 7
  local open = time({ year = year, month = month, day = firstSat + 2, hour = D.openHourRealm or 4 })
  local months = (year - D.anchor.year) * 12 + (month - D.anchor.month)
  local loc = D.locations[(months % 2) + 1]
  if D.anchor.location ~= D.locations[1] then loc = D.locations[((months + 1) % 2) + 1] end
  return open, open + D.durationDays * 86400, loc
end

function S.Darkmoon()
  local t = now()
  local y, m = tonumber(date("%Y", t)), tonumber(date("%m", t))
  for _ = 1, 3 do
    local open, close, loc = S.DarkmoonFor(y, m)
    if t < close then
      local m2 = DB().maps[loc]
      return { open = open, close = close, isOpen = t >= open, location = m2 and m2.name or loc }
    end
    m = m + 1
    if m > 12 then m, y = 1, y + 1 end
  end
end

function S.DarkmoonRows()
  local d = S.Darkmoon()
  if not d then return {} end
  local rows = {}
  local when = date("%a %d %b", d.open) .. " - " .. date("%a %d %b", d.open + 6 * 86400)
  if d.isOpen then
    rows[#rows + 1] = { key = "DMF", title = "Darkmoon Faire · " .. d.location, badge = L.available, kind = "ready",
      sub = string.format(L.dmf_open, d.location, U.fmtDuration(d.close - now())), reward = when,
      box = "Darkmoon: " .. d.location }
    rows[#rows + 1] = { key = "DMF_SAYGE", title = "Sayge's Fortune", badge = "2h", kind = "todo", sub = L.dmf_sayge, noTrack = true, noCheck = true }
  else
    rows[#rows + 1] = { key = "DMF", title = "Darkmoon Faire · " .. d.location, badge = U.fmtDuration(d.open - now()),
      kind = "info", sub = string.format(L.dmf_next, d.location, U.fmtDuration(d.open - now())), reward = when,
      box = "Darkmoon " .. d.location .. ": " .. U.fmtDuration(d.open - now()) }
  end
  local tickets = S.ItemCount("Darkmoon Faire Prize Ticket")
  rows[#rows + 1] = { key = "DMF_TICKETS", title = string.format(L.dmf_tickets, tickets),
    kind = tickets > 0 and "progress" or "info", sub = "Beast drops and crafted goods turned in at the Faire", noTrack = true, noCheck = true }
  return rows
end

---------------------------------------------------------------- tracked list for the box
function S.TrackedRows()
  local out = {}
  local tracked = char().tracked
  if not next(tracked) then return out end
  local all = {}
  for _, r in ipairs(S.WeeklyRows()) do all[#all + 1] = r end
  for _, r in ipairs(S.CooldownRows()) do all[#all + 1] = r end
  for _, r in ipairs(S.RaidRows()) do all[#all + 1] = r end
  for _, r in ipairs(S.DarkmoonRows()) do all[#all + 1] = r end
  if tracked.ONYXIA then
    local c = S.OnyxiaChain()
    local nextStep
    for _, st in ipairs(c.steps) do if st.state == "now" then nextStep = st end end
    all[#all + 1] = { key = "ONYXIA", title = L.chain_ony, done = c.complete, kind = c.complete and "done" or "progress",
      box = string.format("%s %d/%d", L.chain_ony, c.done, c.total),
      boxSub = string.format("%d/%d%s", c.done, c.total, nextStep and (" · next: " .. nextStep.name .. " (" .. nextStep.where .. ")") or "") }
  end
  if tracked.T05CHAIN then
    local c = S.T05Chain()
    local nextStep
    for _, st in ipairs(c.steps) do if st.state == "now" then nextStep = st end end
    all[#all + 1] = { key = "T05CHAIN", title = L.chain_t05, kind = "progress", box = string.format("%s %d/%d", L.chain_t05, c.done, c.total),
      boxSub = string.format("%d/%d%s", c.done, c.total, nextStep and (" · next: " .. nextStep.name) or "") }
  end
  for _, r in ipairs(all) do
    if tracked[r.key] then out[#out + 1] = r end
  end
  return out
end

---------------------------------------------------------------- completion messages
local lastDone = {}
function S.CheckCompletions()
  for _, r in ipairs(S.TrackedRows()) do
    local d = r.done or r.kind == "done" or r.kind == "ready"
    if d and lastDone[r.key] == false then
      if r.key:find("^CD_") then U.printf("%s: %s", r.title, L.ready) else U.printf(L.completed_msg, r.title) end
    end
    lastDone[r.key] = d and true or false
  end
end
