local ADDON, SW = ...
-- Main window: header with reset chips, sidebar (character + tabs), scrolling content of rounded cards.
local K, L, S, U = SW.Kit, SW.L, SW.State, SW.Util
local C = K.C
local W = {}
SW.Window = W

local WIN_W, WIN_H, HEAD_H, SIDE_W = 940, 620, 58, 196
local PAD = 16
local CW = WIN_W - SIDE_W - PAD * 2 - 8          -- content width
local TABS = { "weekly", "cooldowns", "raids", "preraid", "rep", "darkmoon" }
local TAB_LABEL = { weekly = "tab_weekly", cooldowns = "tab_cooldowns", raids = "tab_raids", preraid = "tab_preraid",
  rep = "tab_rep", darkmoon = "tab_darkmoon" }

local win, content, scroll, tabButtons, chips, charCard, heading = nil, nil, nil, {}, {}, nil, nil
local current = "weekly"
local view = { chain = "ony", tier = "t0" }

---------------------------------------------------------------- pools
local pools = {}
local function take(kind, make)
  local p = pools[kind]
  if not p then p = { list = {}, used = 0 }; pools[kind] = p end
  p.used = p.used + 1
  local o = p.list[p.used]
  if not o then o = make(); p.list[p.used] = o end
  o:Show()
  return o
end
local function releaseAll()
  for _, p in pairs(pools) do
    for _, o in ipairs(p.list) do o:Hide() end
    p.used = 0
  end
end

local y
local function place(f, x, w, h, gap)
  f:ClearAllPoints()
  f:SetPoint("TOPLEFT", content, "TOPLEFT", x or 0, -y)
  f:SetSize(w or CW, h)
  if gap ~= false then y = y + h + (gap or 10) end
end

local function trackButton(parent)
  return K.button(parent, L.track, 78, 22, function(self)
    local t = FuckIForgetCharDB.tracked
    t[self.key] = (not t[self.key]) or nil
    SW.Refresh()
  end)
end
local function paintTrack(b, key)
  b.key = key
  local on = FuckIForgetCharDB.tracked[key] and true or false
  b:SetLabel(on and L.tracked or L.track)
  b:Paint(on)
end

---------------------------------------------------------------- activity row
local function makeRow()
  local r = CreateFrame("Frame", nil, content)
  r.box = K.box(r, 10, C.card, C.edge)
  r.check = K.check(r, 18)
  r.check:SetPoint("TOPLEFT", 14, -14)
  r.title = K.text(r, 14, C.text, "LEFT", false, true)
  r.title:SetPoint("TOPLEFT", 42, -14)
  r.badge = K.pill(r, 10)
  r.badge:SetPoint("LEFT", r.title, "RIGHT", 8, 0)
  r.sub = K.text(r, 11, C.dim, "LEFT", true)
  r.sub:SetPoint("TOPLEFT", 42, -34)
  r.sub:SetWidth(CW - 42 - 200)
  r.steps = K.text(r, 11, C.text, "LEFT", true)
  r.steps:SetWidth(CW - 42 - 200)
  r.steps:SetSpacing(4)
  r.reward = K.text(r, 11, C.goldText, "RIGHT", true)
  r.reward:SetPoint("TOPRIGHT", -14, -14)
  r.reward:SetWidth(180)
  r.map = K.button(r, "", 64, 22, function(self) SW.SetWaypoint(self.target) end)
  r.map:SetPoint("BOTTOMRIGHT", -14, 12)
  r.track = trackButton(r)
  r.track:SetPoint("RIGHT", r.map, "LEFT", -6, 0)
  return r
end

local function stepsText(steps)
  local parts = {}
  for _, s in ipairs(steps or {}) do
    local t = (s.text or ""):gsub(" ", "\194\160")       -- no line break inside one step
    if s.done then parts[#parts + 1] = K.icon("check", 12, C.green) .. "\194\160" .. U.hex(C.green) .. t .. "|r"
    else parts[#parts + 1] = K.dot(8, C.dim2) .. "\194\160" .. U.hex(C.dim) .. t .. "|r" end
  end
  return table.concat(parts, "      ")
end

local function rowBlock(row)
  local r = take("row", makeRow)
  local kind = row.kind or "todo"
  local done = row.done or kind == "done"
  local warn = row.warn and not done
  r.box:Colors(done and C.cardDone or (warn and C.cardWarn) or C.card, warn and C.warnEdge or C.edge)
  if row.noCheck then r.check:Hide() else r.check:Show(); r.check:Set(warn and "warn" or kind) end
  r.title:SetText(row.title or "")
  local tc = done and C.dim or C.text
  r.title:SetTextColor(tc[1], tc[2], tc[3])
  local k = K.KIND[kind] or K.KIND.todo
  r.badge:Set(row.badge, k[1], k[2])
  r.sub:SetText(row.sub or "")
  r.reward:SetText(row.reward or "")
  local h = 34 + ((row.sub and row.sub ~= "") and K.height(r.sub, 13) or 0)
  if row.steps and #row.steps > 0 then
    r.steps:ClearAllPoints()
    r.steps:SetPoint("TOPLEFT", 42, -(h + 6))
    r.steps:SetText(stepsText(row.steps))
    r.steps:Show()
    h = h + 6 + K.height(r.steps, 14)
  else
    r.steps:Hide()
  end
  if row.noTrack then r.track:Hide() else r.track:Show(); paintTrack(r.track, row.key) end
  r.map:SetLabel(K.icon("pin", 11, C.goldText) .. " " .. L.map)
  r.track:ClearAllPoints()
  if row.target and row.target.mapID then
    r.map:Show(); r.map.target = row.target
    r.track:SetPoint("RIGHT", r.map, "LEFT", -6, 0)
  else
    r.map:Hide()
    r.track:SetPoint("BOTTOMRIGHT", -14, 12)
  end
  place(r, 0, CW, math.max(h + 14, 72))
end

local function makeNote()
  local f = CreateFrame("Frame", nil, content)
  f.box = K.box(f, 8, C.side, C.edge)
  f.text = K.text(f, 11, C.dim, "LEFT", true)
  f.text:SetPoint("TOPLEFT", 12, -9)
  return f
end
local function note(text, x, w)
  local f = take("note", makeNote)
  f.text:SetWidth((w or CW) - 24)
  f.text:SetText(text)
  place(f, x or 0, w or CW, K.height(f.text, 14) + 18)
end

---------------------------------------------------------------- pre-raid: chain card + set card
local LCOL = math.floor(CW * 0.56)
local RCOL = CW - LCOL - 12

local function makeChain()
  local f = CreateFrame("Frame", nil, content)
  f.box = K.box(f, 10, C.card, C.edge)
  f.title = K.title(f, 15); f.title:SetPoint("TOPLEFT", 14, -12)
  f.count = K.text(f, 11, C.blue); f.count:SetPoint("TOPLEFT", 14, -32)
  f.seg = K.segment(f, "Onyxia", "T0.5", 64); f.seg:SetPoint("TOPRIGHT", -12, -12)
  f.bar = K.bar(f, 6); f.bar:SetPoint("TOPLEFT", 14, -52); f.bar:SetPoint("TOPRIGHT", -14, -52)
  f.legend = K.text(f, 10, C.dim); f.legend:SetPoint("TOPLEFT", 14, -64)
  f.req = K.text(f, 10, C.dim, "LEFT", true); f.req:SetPoint("TOPLEFT", 14, -82); f.req:SetWidth(LCOL - 28)
  f.lines = {}
  f.foot = K.text(f, 10, C.dim, "LEFT", true); f.foot:SetWidth(LCOL - 28)
  f.track = trackButton(f)
  return f
end

local function chainLine(f, i)
  local l = f.lines[i]
  if l then return l end
  l = CreateFrame("Frame", nil, f)
  l:SetSize(LCOL - 20, 19)
  l.hl = K.box(l, 6, C.goldBg, C.goldDim)
  l.num = K.text(l, 10, C.dim2, "RIGHT"); l.num:SetPoint("LEFT", 0, 0); l.num:SetWidth(18)
  l.name = K.text(l, 12, C.text); l.name:SetPoint("LEFT", 26, 0); l.name:SetWidth(LCOL - 170)
  l.where = K.text(l, 10, C.dim2, "RIGHT"); l.where:SetPoint("RIGHT", -6, 0); l.where:SetWidth(120)
  f.lines[i] = l
  return l
end

local function chainCard(c, isOny)
  local f = take("chain", makeChain)
  f.title:SetText(isOny and L.chain_ony or L.chain_t05)
  f.count:SetText(string.format("%d / %d", c.done, c.total) .. (isOny and "" or ("  ·  " .. L.unverified)))
  f.seg:Set(isOny, function() view.chain = "ony"; W.Refresh() end, function() view.chain = "t05"; W.Refresh() end)
  f.bar:Set(c.done / math.max(1, c.total), C.gold, LCOL - 28)
  f.req:SetText(isOny and "" or "Classic rules: level 58, full T0 set, Honored Argent Dawn, Friendly Cenarion Circle")
  f.legend:SetText(K.icon("check", 10, C.green) .. " done     " .. K.icon("chevron", 10, C.goldText) .. " " .. U.hex(C.goldText)
    .. "next step|r     " .. K.dot(7, C.dim2) .. " to do" .. (isOny and "" or ("     " .. U.hex(C.goldText) .. "Upgrade|r = T0.5 pieces you get there")))
  local ly = isOny and 86 or (90 + K.height(f.req, 12))
  for _, l in ipairs(f.lines) do l:Hide() end
  local n = 0
  for i, st in ipairs(c.steps) do
    n = n + 1
    local l = chainLine(f, n)
    l:ClearAllPoints(); l:SetPoint("TOPLEFT", 10, -ly); l:Show()
    l.num:SetText(tostring(i))
    local mark, col
    if st.state == "done" then mark, col = K.icon("check", 11, C.green), C.dim2
    elseif st.state == "now" then mark, col = K.icon("chevron", 11, C.goldText), C.goldText
    else mark, col = K.dot(7, C.dim2), C.text end
    l.name:SetText(mark .. "  " .. U.hex(col) .. st.name .. "|r" .. (st.random and "  |cff808aa3(1 of 4)|r" or ""))
    l.where:SetText(st.where or "")
    if st.state == "now" then l.hl:Show() else l.hl:Hide() end
    ly = ly + 20
    if st.upgrade then
      n = n + 1
      local u = chainLine(f, n)
      u:ClearAllPoints(); u:SetPoint("TOPLEFT", 10, -ly); u:Show()
      u.num:SetText("")
      u.name:SetText(U.hex(C.goldText) .. "     " .. string.format(L.upgrade, table.concat(st.upgrade, ", ")) .. "|r")
      u.where:SetText(st.state == "done" and (U.hex(C.green) .. L.done .. "|r") or "")
      u.hl:Hide()
      ly = ly + 20
    end
  end
  f.foot:ClearAllPoints(); f.foot:SetPoint("TOPLEFT", 14, -(ly + 8))
  f.foot:SetText(isOny and "Reward: Drakefire Amulet · keep it in your bags, no need to equip"
    or "Each upgrade uses up the matching T0 piece · keep a spare set in the bank if you want both")
  ly = ly + 8 + K.height(f.foot, 12) + 10
  f.track:ClearAllPoints(); f.track:SetPoint("TOPRIGHT", -14, -ly)
  paintTrack(f.track, isOny and "ONYXIA" or "T05CHAIN")
  return f, ly + 36
end

local function makeSet()
  local f = CreateFrame("Frame", nil, content)
  f.box = K.box(f, 10, C.card, C.edge)
  f.title = K.title(f, 15); f.title:SetPoint("TOPLEFT", 14, -12)
  f.count = K.text(f, 11, C.blue); f.count:SetPoint("TOPLEFT", 14, -32)
  f.seg = K.segment(f, "T0", "T0.5", 50); f.seg:SetPoint("TOPRIGHT", -12, -12)
  f.sub = K.text(f, 10, C.dim, "LEFT", true); f.sub:SetPoint("TOPLEFT", 14, -52); f.sub:SetWidth(RCOL - 28)
  f.slots = {}
  local sw = math.floor((RCOL - 34) / 2)
  for i = 1, 8 do
    local s = CreateFrame("Frame", nil, f)
    s:SetSize(sw, 34)
    s.box = K.box(s, 6, C.dark, C.dark)
    s.name = K.text(s, 11, C.text); s.name:SetPoint("TOPLEFT", 8, -5)
    s.src = K.text(s, 9, C.dim2); s.src:SetPoint("TOPLEFT", 8, -19); s.src:SetWidth(sw - 12)
    f.slots[i] = s
  end
  f.bonus = K.text(f, 10, C.dim, "LEFT", true); f.bonus:SetWidth(RCOL - 28)
  return f
end

local SLOT_NAME = { HEAD = "Head", SHOULDER = "Shoulders", CHEST = "Chest", WRIST = "Wrist", HANDS = "Hands",
  WAIST = "Waist", LEGS = "Legs", FEET = "Feet" }

local function setCard(isT0)
  local f = take("set", makeSet)
  local set = S.SetPieces(isT0 and "t0" or "t05")
  f.title:SetText(set.name)
  f.count:SetText(string.format(L.pieces, set.count) .. (isT0 and "" or ("  ·  " .. L.unverified)))
  f.seg:Set(isT0, function() view.tier = "t0"; W.Refresh() end, function() view.tier = "t05"; W.Refresh() end)
  local p = S.Player()
  f.sub:SetText(isT0 and (L.set_t0 .. " · " .. p.class:sub(1, 1) .. p.class:sub(2):lower() .. " · Blackrock Spire, Scholomance, Stratholme")
    or (L.set_t05 .. " · upgrade chain from level 58"))
  local top = 52 + K.height(f.sub, 12) + 10
  local known = SW.DB.dungeonSet1.knownSources
  local sw = math.floor((RCOL - 34) / 2)
  for i, slot in ipairs(S.SLOTS) do
    local s = f.slots[i]
    local have = set.have[slot]
    s.box:Colors(have and { 0.078, 0.188, 0.122, 1 } or C.dark, have and { 0.18, 0.42, 0.27, 1 } or C.dark)
    s.name:SetText((have and K.icon("check", 11, C.green) or K.dot(7, C.dim2)) .. " " .. SLOT_NAME[slot])
    local c = have and C.green or C.text
    s.name:SetTextColor(c[1], c[2], c[3])
    local src = isT0 and known[slot] and known[slot].boss or (isT0 and "source to verify" or "upgrade the T0 piece")
    s.src:SetText(src)
    s:ClearAllPoints()
    local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
    s:SetPoint("TOPLEFT", 14 + col * (sw + 6), -(top + row * 40))
  end
  local by = top + 4 * 40 + 4
  f.bonus:ClearAllPoints(); f.bonus:SetPoint("TOPLEFT", 14, -by)
  f.bonus:SetText(isT0 and "2 pcs: +8 all resistances  ·  6 pcs: small regeneration bonus"
    or "Needs the matching T0 piece for each upgrade · ends with Lord Valthalak in UBRS")
  return f, by + K.height(f.bonus, 12) + 14
end

---------------------------------------------------------------- reputation
local function makeRep()
  local f = CreateFrame("Button", nil, content)
  f.box = K.box(f, 10, C.card, C.edge)
  f:SetScript("OnEnter", function(self) self.box:Colors({ 0.11, 0.17, 0.31, 1 }, C.gold) end)
  f:SetScript("OnLeave", function(self) self.box:Colors(C.card, C.edge) end)
  f:SetScript("OnClick", function(self)
    view.rep = self.data
    if scroll then scroll.vs = 0; scroll:SetVerticalScroll(0) end
    W.Refresh()
  end)
  f.more = K.text(f, 10, C.goldText, "RIGHT")
  f.name = K.text(f, 12, C.text); f.name:SetPoint("TOPLEFT", 12, -10)
  f.standing = K.pill(f, 10); f.standing:SetPoint("TOPRIGHT", -10, -8)
  f.bar = K.bar(f, 6); f.bar:SetPoint("TOPLEFT", 12, -32); f.bar:SetPoint("TOPRIGHT", -12, -32)
  f.value = K.text(f, 10, C.dim); f.value:SetPoint("TOPLEFT", 12, -44)
  f.tip = K.text(f, 10, C.dim2, "RIGHT"); f.tip:SetPoint("TOPRIGHT", -12, -44)
  return f
end

---------------------------------------------------------------- tabs
local RENDER = {}

function RENDER.weekly()
  for _, r in ipairs(S.WeeklyRows()) do rowBlock(r) end
end

function RENDER.cooldowns()
  for _, r in ipairs(S.CooldownRows()) do
    if r.key == "CD_NONE" then note(r.title) else rowBlock(r) end
  end
end

---------------------------------------------------------------- raids: 3 cards with the journal art
local RAID_W = math.floor((CW - 24) / 3)
local function makeRaid()
  local f = CreateFrame("Frame", nil, content)
  f.box = K.box(f, 10, C.card, C.edge)
  f.art = f:CreateTexture(nil, "ARTWORK")
  f.frame = CreateFrame("Frame", nil, f)
  f.frame:SetPoint("TOPLEFT", 6, -6); f.frame:SetPoint("TOPRIGHT", -6, -6); f.frame:SetHeight(114)
  f.frame.box = K.box(f.frame, 8, C.dark, C.goldDim)
  f.art = f.frame:CreateTexture(nil, "ARTWORK")
  f.art:SetPoint("TOPLEFT", 3, -3); f.art:SetPoint("BOTTOMRIGHT", -3, 3)
  f.noart = K.title(f.frame, 18, { 0.42, 0.34, 0.15 })
  f.noart:SetJustifyH("CENTER"); f.noart:SetWordWrap(true)
  f.noart:SetPoint("CENTER", 0, 0); f.noart:SetWidth(RAID_W - 40)
  f.name = K.title(f, 15, C.text); f.name:SetPoint("TOPLEFT", 12, -132)
  f.size = K.text(f, 11, C.dim); f.size:SetPoint("TOPLEFT", 12, -154)
  f.where = K.text(f, 11, C.dim, "LEFT", true); f.where:SetPoint("TOPLEFT", 12, -172); f.where:SetWidth(RAID_W - 24)
  f.att = K.text(f, 11, C.green, "LEFT", true); f.att:SetWidth(RAID_W - 24)
  f.badge = K.pill(f, 10)
  f.lock = K.text(f, 10, C.dim, "RIGHT")
  f.track = trackButton(f)
  return f
end

function RENDER.raids()
  local rows = S.RaidRows()
  local open = S.RaidsOpen()
  local cards, maxH = {}, 0
  for i, r in ipairs(rows) do
    local def = SW.DB.raids.list[i]
    local f = take("raid", makeRaid)
    local art = S.RaidArt(r.title)
    local tex = art and (art.lore or art.button or art.bg)
    if tex then
      f.art:SetTexture(tex); f.art:SetTexCoord(0, 1, 0.08, 0.92); f.art:SetVertexColor(1, 1, 1, 1); f.noart:Hide()
    else
      f.art:SetColorTexture(C.dark[1], C.dark[2], C.dark[3], 0); f.noart:Show()
      f.noart:SetText(r.title)          -- no journal art in this client: the name as a placeholder
    end
    f.name:SetText(r.title)
    f.size:SetText(r.reward)
    f.where:SetText(def.where)
    f.att:ClearAllPoints(); f.att:SetPoint("TOPLEFT", 12, -(176 + K.height(f.where, 13)))
    local att = def.attunement and S.OnyxiaChain() or nil
    if not def.attunement then f.att:SetText(L.no_attunement); f.att:SetTextColor(C.green[1], C.green[2], C.green[3])
    elseif att.complete then f.att:SetText("Drakefire Amulet: attuned"); f.att:SetTextColor(C.green[1], C.green[2], C.green[3])
    else f.att:SetText(L.needs_amulet .. string.format(" (%d/%d)", att.done, att.total)); f.att:SetTextColor(C.orange[1], C.orange[2], C.orange[3]) end
    local h = 176 + K.height(f.where, 13) + 4 + K.height(f.att, 13) + 14
    local k = K.KIND[r.kind] or K.KIND.info
    f.badge:Set(r.badge, k[1], k[2])
    f.badge:ClearAllPoints(); f.badge:SetPoint("TOPLEFT", 12, -h)
    f.lock:SetText(open and "" or "Weekly lockout")
    f.lock:ClearAllPoints(); f.lock:SetPoint("TOPRIGHT", -12, -(h + 3))
    if open then f.track:Show(); f.track:ClearAllPoints(); f.track:SetPoint("TOPRIGHT", -12, -(h - 2)); paintTrack(f.track, r.key)
    else f.track:Hide() end
    h = h + 34
    cards[i] = f
    maxH = math.max(maxH, h)
  end
  for i, f in ipairs(cards) do place(f, (i - 1) * (RAID_W + 12), RAID_W, maxH, false) end
  y = y + maxH + 12
  note(open and "Bosses killed this lockout are read from the saved instances (raid info)."
    or "Raids open on Wednesday 9 December for level 60 characters. From then on each card shows the bosses killed this lockout and gets a Track button.")
end

function RENDER.preraid()
  local isOny = view.chain == "ony"
  local c = isOny and S.OnyxiaChain() or S.T05Chain()
  local top = y
  local chain, ch = chainCard(c, isOny)
  place(chain, 0, LCOL, ch, false)
  local set, sh = setCard(view.tier == "t0")
  place(set, LCOL + 12, RCOL, sh, false)
  y = y + sh + 10
  note("Barrow Deeps and Hyjal Summit need no attunement. Raid tier sets appear here once their drops are confirmed in game.",
    LCOL + 12, RCOL)
  y = math.max(y, top + ch + 10)
end

---------------------------------------------------------------- reputation detail: quests that raise it
local function makeQuest()
  local f = CreateFrame("Frame", nil, content)
  f.box = K.box(f, 8, C.card, C.edge)
  f.name = K.text(f, 12, C.text, "LEFT", false, true); f.name:SetPoint("TOPLEFT", 12, -8)
  f.lvl = K.text(f, 10, C.dim); f.lvl:SetPoint("LEFT", f.name, "RIGHT", 6, 0)
  f.badge = K.pill(f, 9); f.badge:SetPoint("LEFT", f.lvl, "RIGHT", 6, 0)
  f.where = K.text(f, 10, C.dim); f.where:SetPoint("TOPLEFT", 12, -26); f.where:SetWidth(CW - 220)
  f.rep = K.text(f, 12, C.goldText, "RIGHT", false, true); f.rep:SetPoint("RIGHT", -86, 0)
  f.map = K.button(f, "", 64, 22, function(self) SW.SetWaypoint(self.target) end)
  f.map:SetPoint("RIGHT", -12, 0)
  return f
end

local function makeBack()
  local f = CreateFrame("Frame", nil, content)
  f.back = K.button(f, "<  " .. L.tab_rep, 120, 24, function() view.rep = nil; W.Refresh() end)
  f.back:SetPoint("TOPLEFT", 0, 0)
  f.name = K.title(f, 16, C.text); f.name:SetPoint("TOPLEFT", 136, -3)
  f.standing = K.pill(f, 10); f.standing:SetPoint("LEFT", f.name, "RIGHT", 10, 0)
  f.bar = K.bar(f, 6); f.bar:SetPoint("TOPLEFT", 0, -36); f.bar:SetPoint("TOPRIGHT", 0, -36)
  f.value = K.text(f, 10, C.dim); f.value:SetPoint("TOPLEFT", 0, -48)
  return f
end

local function repDetail(r)
  local b = take("back", makeBack)
  b.back:SetLabel("<  " .. L.tab_rep)
  b.name:SetText(r.name)
  local k = r.standingID >= 6 and K.KIND.done or (r.standingID == 5 and K.KIND.progress or K.KIND.info)
  b.standing:Set(r.standing, k[1], k[2])
  b.bar:Set(r.pct, k[1], CW)
  b.value:SetText(r.value)
  place(b, 0, CW, 62)
  local f = SW.DB.factions[r.dbKey]
  local src = f and f.sources and f.sources[1]
  if src and (src.item or src.desc) then
    note(U.hex(C.goldText) .. "Repeatable: |r" .. (r.tip or ""))
  end
  local quests = S.RepQuests(r.factionID)
  note("Only quests this character can take now: level, race, class, profession, reputation, previous quests of the chain and exclusive quests are checked. Chain steps appear once the previous step is done.")
  if #quests == 0 then
    note("No quests left for this character with this faction.")
    return
  end
  local shown = math.min(#quests, 60)
  for i = 1, shown do
    local q = quests[i]
    local f2 = take("quest", makeQuest)
    f2.name:SetText(q.name)
    f2.lvl:SetText("[" .. q.level .. "]")
    if q.inLog then f2.badge:Set(L.in_progress, C.blue, K.KIND.progress[2])
    elseif #q.tags > 0 then f2.badge:Set(table.concat(q.tags, " · "), C.goldText, C.goldBg)
    else f2.badge:Set("") end
    local extra = q.chain and ("  ·  " .. U.hex(C.blue) .. q.chain .. "|r") or ""
    f2.where:SetText(q.zone .. (q.giver ~= "" and (" · " .. q.giver) or "") .. extra)
    f2.rep:SetText("+" .. q.rep)
    f2.map:SetLabel(K.icon("pin", 11, C.goldText) .. " " .. L.map)
    if q.target then f2.map:Show(); f2.map.target = q.target else f2.map:Hide() end
    place(f2, 0, CW, 46, 6)
  end
  if #quests > shown then note(string.format("+%d more quests", #quests - shown)) end
end

function RENDER.rep()
  if view.rep then
    for _, r in ipairs(S.RepRows()) do
      if r.name == view.rep.name then repDetail(r) return end
    end
    view.rep = nil
  end
  local rows = S.RepRows()
  if #rows == 0 then note(L.rep_none) return end
  local colW = math.floor((CW - 10) / 2)
  for i, r in ipairs(rows) do
    local f = take("rep", makeRep)
    f.name:SetText(r.name)
    local c = r.standingID >= 6 and C.green or (r.standingID == 5 and C.blue or C.goldText)
    local k = r.standingID >= 6 and K.KIND.done or (r.standingID == 5 and K.KIND.progress or K.KIND.info)
    f.standing:Set(r.standing, k[1], k[2])
    f.bar:Set(r.pct, c, colW - 24)
    f.value:SetText(r.value)
    f.tip:SetText(r.tip or "")
    f.tip:SetWidth(colW - 110)
    f.data = r
    local n = r.quests or 0
    f.more:ClearAllPoints(); f.more:SetPoint("RIGHT", f.standing, "LEFT", -8, 0)
    f.more:SetText(n > 0 and string.format("%d quests  >", n) or "")
    local col = (i - 1) % 2
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", content, "TOPLEFT", col * (colW + 10), -y)
    f:SetSize(colW, 60)
    if col == 1 or i == #rows then y = y + 70 end
  end
end

function RENDER.darkmoon()
  for _, r in ipairs(S.DarkmoonRows()) do rowBlock(r) end
end

local SUBHEAD = {
  weekly = function() return "Level 60 · " .. L.weekly_reset .. " " .. U.fmtDuration(S.SecondsToWeekly()) end,
  cooldowns = function() return "Only what this character knows" end,
  raids = function() return "Weekly lockout" end,
  preraid = function() return "Attunements and dungeon sets" end,
  rep = function() return L.rep_nocap end,
  darkmoon = function() return "Once a month, one week · Elwynn Forest / Mulgore" end,
}

---------------------------------------------------------------- build
local function build()
  win = K.panel("FuckIForgetWindow", WIN_W, WIN_H)
  local hd = K.header(win, HEAD_H)
  local logo = CreateFrame("Frame", nil, hd)
  logo:SetSize(32, 32); logo:SetPoint("LEFT", 16, 0)
  logo.box = K.box(logo, 8, C.pill, C.gold)
  logo.t = K.title(logo, 16); logo.t:SetPoint("CENTER", 1, -1); logo.t:SetText("F")
  local title = K.title(hd, 19)
  title:SetPoint("TOPLEFT", 58, -12)
  title:SetText("FUCK!I FORGET")
  local sub = K.text(hd, 10, C.dim)
  sub:SetPoint("TOPLEFT", 58, -35)
  sub:SetText("Daily · Weekly · Raids · Reputation — WoW Forever")
  local close = K.closeButton(hd, function() win:Hide() end)
  close:SetPoint("RIGHT", -14, 0)
  for i = 1, 3 do chips[i] = K.pill(hd, 11) end

  local side = CreateFrame("Frame", nil, win)
  side:SetPoint("TOPLEFT", 10, -HEAD_H - 10)
  side:SetPoint("BOTTOMLEFT", 10, 10)
  side:SetWidth(SIDE_W - 10)
  side.box = K.box(side, 10, C.side, { 0.12, 0.17, 0.32, 1 })
  charCard = CreateFrame("Frame", nil, side)
  charCard:SetPoint("TOPLEFT", 10, -10)
  charCard:SetSize(SIDE_W - 30, 74)
  charCard.box = K.box(charCard, 10, C.card, C.edge)
  charCard.name = K.text(charCard, 13, C.text, "LEFT", false, true); charCard.name:SetPoint("TOPLEFT", 12, -10)
  charCard.info = K.text(charCard, 11, C.dim); charCard.info:SetPoint("TOPLEFT", 12, -28)
  charCard.bar = K.bar(charCard, 5); charCard.bar:SetPoint("TOPLEFT", 12, -46); charCard.bar:SetPoint("TOPRIGHT", -12, -46)
  charCard.tracked = K.text(charCard, 10, C.goldText); charCard.tracked:SetPoint("TOPLEFT", 12, -56)
  for i, key in ipairs(TABS) do
    local b = K.button(side, "", SIDE_W - 30, 34, function() W.Show(key) end, "tab")
    b:SetPoint("TOPLEFT", 10, -96 - (i - 1) * 40)
    b.label:ClearAllPoints(); b.label:SetPoint("LEFT", 14, 0)
    K.setFont(b.label, K.FONT_BOLD, 12)
    b.count = K.text(b, 10, C.dim, "RIGHT"); b.count:SetPoint("RIGHT", -12, 0)
    tabButtons[key] = b
  end
  local foot = K.text(side, 10, C.dim2, "LEFT", true)
  foot:SetPoint("BOTTOMLEFT", 14, 14)
  foot:SetWidth(SIDE_W - 40)
  foot:SetText("Auto-check on quest turn-in, cooldowns and reputation.\n/fif · /fif box · /fif setup")

  heading = CreateFrame("Frame", nil, win)
  heading:SetPoint("TOPLEFT", SIDE_W + PAD, -HEAD_H - 12)
  heading:SetSize(CW, 30)
  heading.title = K.title(heading, 18, C.text); heading.title:SetPoint("LEFT", 0, 0)
  heading.sub = K.text(heading, 11, C.dim); heading.sub:SetPoint("LEFT", heading.title, "RIGHT", 12, -1)

  scroll = CreateFrame("ScrollFrame", nil, win)
  scroll:SetPoint("TOPLEFT", SIDE_W + PAD, -HEAD_H - 48)
  scroll:SetPoint("BOTTOMRIGHT", -PAD, 12)
  content = CreateFrame("Frame", nil, scroll)
  content:SetSize(CW, 10)
  scroll:SetScrollChild(content)
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel", function(self, delta)
    local maxS = math.max(0, (content.h or 0) - (WIN_H - HEAD_H - 60))
    local v = math.max(0, math.min(maxS, (self.vs or 0) - delta * 50))
    self.vs = v
    self:SetVerticalScroll(v)
  end)
  local tick = 0
  win:SetScript("OnUpdate", function(_, el)
    tick = tick + (el or 0)
    if tick > 30 then tick = 0; W.Refresh() end
  end)
end

local function refreshChrome()
  local p = S.Player()
  charCard.name:SetText(p.name)
  charCard.info:SetText(string.format("%s %d · %s", (UnitClass("player")) or p.class, p.level, p.faction))
  local tracked = S.TrackedRows()
  local done = 0
  for _, r in ipairs(tracked) do if r.done or r.kind == "done" then done = done + 1 end end
  charCard.bar:Set(#tracked > 0 and done / #tracked or 0, C.gold, SIDE_W - 54)
  charCard.tracked:SetText(#tracked > 0 and string.format("%d / %d tracked done", done, #tracked) or L.none_tracked:match("^[^·]+"))
  local counts = S.TabCounts()
  for key, b in pairs(tabButtons) do
    b:SetLabel(L[TAB_LABEL[key]]); b:Paint(key == current)
    b.count:SetText(counts[key] or "")
    local c = key == current and { 0.043, 0.075, 0.149 } or C.dim
    b.count:SetTextColor(c[1], c[2], c[3])
  end
  heading.title:SetText(L[TAB_LABEL[current]])
  heading.sub:SetText(SUBHEAD[current]())
  local d = S.SecondsToDaily()
  chips[1]:Set(L.daily_reset .. "   " .. (d and U.fmtDuration(d) or "?"), C.text, C.pill, C.edge)
  chips[2]:Set(L.weekly_reset .. "   " .. U.fmtDuration(S.SecondsToWeekly()), C.text, C.pill, C.edge)
  local dm = S.Darkmoon()
  if dm then
    chips[3]:Set("Darkmoon · " .. dm.location .. " · " .. (dm.isOpen and L.available or U.fmtDuration(dm.open - time())),
      C.goldText, C.goldBg, C.goldDim)
  end
  chips[3]:ClearAllPoints(); chips[3]:SetPoint("RIGHT", win, "TOPRIGHT", -52, -HEAD_H / 2 - 1)
  chips[2]:ClearAllPoints(); chips[2]:SetPoint("RIGHT", chips[3], "LEFT", -8, 0)
  chips[1]:ClearAllPoints(); chips[1]:SetPoint("RIGHT", chips[2], "LEFT", -8, 0)
end

function W.Refresh()
  if not win or not win:IsShown() then return end
  refreshChrome()
  releaseAll()
  y = 0
  RENDER[current]()
  if current ~= "rep" and current ~= "preraid" and current ~= "darkmoon" and current ~= "raids" then
    local n = U.count(FuckIForgetCharDB.tracked)
    note(n > 0 and string.format(L.tracked_count, n) or L.none_tracked)
  end
  content.h = y
  content:SetHeight(math.max(y, 10))
end

function W.Show(tab)
  if not S.IsMaxLevel() then SW.Locked.Show() return end
  if not win then build() end
  if tab and RENDER[tab] then
    if tab ~= current and scroll then scroll.vs = 0; scroll:SetVerticalScroll(0) end
    current = tab
  end
  win:Show()
  W.Refresh()
end

function W.Toggle()
  if win and win:IsShown() then win:Hide() else W.Show() end
end

function W.IsShown() return win and win:IsShown() end
