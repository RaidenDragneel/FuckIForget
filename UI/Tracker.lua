local ADDON, SW = ...
-- On-screen box (as in the mockup): only tracked activities, grouped by section.
-- Weekly and pre-raid items are small cards (orange = expires at reset, green = completed);
-- cooldowns are "name ... status" lines. Hidden when nothing is tracked, below 60 or when turned off.
local K, L, S, U = SW.Kit, SW.L, SW.State, SW.Util
local C = K.C
local T = {}
SW.Tracker = T

local box
local WIDTH = 300
local pools = { card = {}, line = {}, head = {}, div = {} }
local used = {}

local GROUP = { IN_DEMAND = "weekly", FIELD = "weekly", RAID = "weekly", ONYXIA = "preraid", T05CHAIN = "preraid",
  WRITS = "cd", CD = "cd", BLACK = "cd", DMF = "dmf" }
local ORDER = { "weekly", "cd", "preraid", "dmf" }
local LABEL = { weekly = "WEEKLY", cd = "COOLDOWNS", preraid = "PRE-RAID", dmf = "DARKMOON" }
local function groupOf(key)
  for prefix, g in pairs(GROUP) do if key:find("^" .. prefix) then return g end end
  return "weekly"
end

local function build()
  box = CreateFrame("Frame", "FuckIForgetBox", UIParent)
  box:SetSize(WIDTH, 60)
  box:SetFrameStrata("MEDIUM")
  box:SetClampedToScreen(true)
  box:EnableMouse(true)
  box:SetMovable(true)
  box:RegisterForDrag("LeftButton")
  box:SetScript("OnDragStart", function(self) self:StartMoving() end)
  box:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    FuckIForgetDB.boxPos = { p, rp, x, y }
  end)
  box:SetScript("OnMouseUp", function(_, btn) if btn == "RightButton" then SW.Window.Toggle() end end)
  local pos = FuckIForgetDB.boxPos
  if pos and type(pos[1]) == "string" then box:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
  else box:SetPoint("RIGHT", UIParent, "RIGHT", -60, 120) end
  box.shape = K.box(box, 16, { 0.071, 0.114, 0.22, 0.95 }, C.gold)
  box.title = K.title(box, 14)
  box.title:SetPoint("TOPLEFT", 14, -12)
  box.title:SetText("FUCK!I FORGET")
  box.count = K.text(box, 11, C.dim, "RIGHT")
  box.count:SetPoint("TOPRIGHT", -14, -14)
  box.foot = K.text(box, 10, { 0.50, 0.54, 0.64 }, "CENTER")
  box:Hide()
end

local function get(kind, make)
  used[kind] = (used[kind] or 0) + 1
  local o = pools[kind][used[kind]]
  if not o then o = make(); pools[kind][used[kind]] = o end
  o:Show()
  return o
end

local function makeCard()
  local f = CreateFrame("Frame", nil, box)
  f.box = K.box(f, 10, C.card, C.edge)
  f.check = K.check(f, 16); f.check:SetPoint("TOPLEFT", 9, -9)
  f.title = K.text(f, 13, C.text, "LEFT", false, true); f.title:SetPoint("TOPLEFT", 34, -9); f.title:SetWidth(WIDTH - 72)
  f.sub = K.text(f, 11, C.dim, "LEFT", true); f.sub:SetPoint("TOPLEFT", 34, -27); f.sub:SetWidth(WIDTH - 72)
  f.steps = {}
  for i = 1, 4 do
    local s = K.text(f, 11, C.dim); s:SetWidth(WIDTH - 72)
    f.steps[i] = s
  end
  return f
end

local function makeLine()
  local f = CreateFrame("Frame", nil, box)
  f:SetSize(WIDTH - 36, 18)
  f.name = K.text(f, 12, C.text); f.name:SetPoint("LEFT", 0, 0)
  f.state = K.text(f, 12, C.dim, "RIGHT", false, true); f.state:SetPoint("RIGHT", 0, 0)
  return f
end

local function makeHead()
  local f = CreateFrame("Frame", nil, box)
  f:SetSize(WIDTH - 28, 16)
  f.text = K.text(f, 10, C.dim, "LEFT", false, true); f.text:SetPoint("LEFT", 0, 0)
  f.right = K.text(f, 10, C.dim, "RIGHT"); f.right:SetPoint("RIGHT", 0, 0)
  return f
end

local function makeDiv()
  local t = K.solid(box, "ARTWORK", C.edge)
  t:SetHeight(1)
  return t
end

local function cardFor(r, y)
  local f = get("card", makeCard)
  local done = r.done or r.kind == "done"
  local warn = r.warn and not done
  local ready = r.kind == "ready"
  local bg, edge, subc
  if warn then bg, edge, subc = C.cardWarn, C.warnEdge, { 0.94, 0.77, 0.54 }
  elseif done or ready then bg, edge, subc = { 0.078, 0.188, 0.122, 1 }, { 0.18, 0.42, 0.27, 1 }, C.green
  else bg, edge, subc = C.card, C.edge, C.dim end
  f.box:Colors(bg, edge)
  f.check:Set(done and "done" or (warn and "warn" or (ready and "ready" or "todo")))
  f.title:SetText(r.boxTitle or r.title or "")
  f.sub:SetText(r.boxSub or r.sub or "")
  f.sub:SetTextColor(subc[1], subc[2], subc[3])
  local h = 27 + K.height(f.sub, 13) + 4
  for i, s in ipairs(f.steps) do
    local list = r.boxSteps or r.steps
    local st = list and list[i]
    if st and not done then
      s:ClearAllPoints(); s:SetPoint("TOPLEFT", 34, -h); s:Show()
      if st.done then s:SetText(K.icon("check", 11, C.green) .. " " .. U.hex(C.green) .. st.text .. "|r")
      else s:SetText(K.dot(7, C.dim2) .. " " .. U.hex(C.dim) .. st.text .. "|r") end
      h = h + 16
    else s:Hide() end
  end
  h = h + 6
  f:ClearAllPoints(); f:SetPoint("TOPLEFT", 12, -y); f:SetSize(WIDTH - 24, h)
  return h
end

function T.Refresh()
  if not box then build() end
  for kind, list in pairs(pools) do for _, o in ipairs(list) do o:Hide() end used[kind] = 0 end
  local rows = (S.IsMaxLevel() and FuckIForgetDB.boxOn ~= false and not FuckIForgetCharDB.boxHidden) and S.TrackedRows() or {}
  if #rows == 0 then box:Hide() return end
  local groups, done = {}, 0
  for _, r in ipairs(rows) do
    local g = groupOf(r.key)
    groups[g] = groups[g] or {}
    table.insert(groups[g], r)
    if r.done or r.kind == "done" then done = done + 1 end
  end
  local y, first = 40, true
  for _, g in ipairs(ORDER) do
    local list = groups[g]
    if list then
      if not first then
        local d = get("div", makeDiv)
        d:ClearAllPoints(); d:SetPoint("TOPLEFT", 12, -y); d:SetPoint("TOPRIGHT", -12, -y)
        y = y + 10
      end
      first = false
      local h = get("head", makeHead)
      h:ClearAllPoints(); h:SetPoint("TOPLEFT", 14, -y)
      h.text:SetText(LABEL[g])
      local right = ""
      if g == "weekly" then right = "reset " .. U.fmtDuration(S.SecondsToWeekly())
      elseif g == "cd" then local s = S.SecondsToDaily(); right = s and ("reset " .. U.fmtDuration(s)) or "" end
      h.right:SetText(right)
      y = y + 20
      for _, r in ipairs(list) do
        if g == "cd" then
          local l = get("line", makeLine)
          l:ClearAllPoints(); l:SetPoint("TOPLEFT", 18, -y)
          l.name:SetText(r.boxName or r.title or "")
          local stc = (r.kind == "ready") and C.green or ((r.key == "BLACK_MARKET" and r.kind ~= "done") and C.goldText or C.dim)
          l.state:SetText(r.boxState or r.badge or "")
          l.state:SetTextColor(stc[1], stc[2], stc[3])
          y = y + 20
        else
          y = y + cardFor(r, y) + 6
        end
      end
      y = y + 4
    end
  end
  box.foot:ClearAllPoints(); box.foot:SetPoint("TOPLEFT", 12, -y); box.foot:SetWidth(WIDTH - 24)
  box.foot:SetText("Only tracked activities · right-click: open the window")
  y = y + 22
  box.count:SetText(string.format("%d / %d %s", done, #rows, L.tracked:lower()))
  box:SetHeight(y)
  box:Show()
end

function T.Toggle()
  FuckIForgetCharDB.boxHidden = not FuckIForgetCharDB.boxHidden or nil
  T.Refresh()
end
