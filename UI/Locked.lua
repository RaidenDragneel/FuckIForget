local ADDON, SW = ...
-- Shown instead of the window when the character is below level 60.
local K, L, S = SW.Kit, SW.L, SW.State
local C = K.C
local LK = {}
SW.Locked = LK

local f
local W, H = 420, 270

local function build()
  f = K.panel("FuckIForgetLocked", W, H, "DIALOG")
  f.title = K.title(f, 18); f.title:SetPoint("TOP", 0, -74)
  f.text = K.text(f, 12, C.text, "CENTER", true); f.text:SetPoint("TOP", 0, -102); f.text:SetWidth(W - 60)
  f.moon = CreateFrame("Frame", nil, f); f.moon:SetSize(44, 44); f.moon:SetPoint("TOP", 0, -20)
  f.moon.box = K.box(f.moon, 22, C.pill, C.gold)
  f.moon.t = K.title(f.moon, 20); f.moon.t:SetPoint("CENTER", 1, -1); f.moon.t:SetText("60")
  f.bar = K.bar(f, 8); f.bar:SetPoint("TOPLEFT", 30, -158); f.bar:SetPoint("TOPRIGHT", -30, -158)
  f.lvl = K.text(f, 10, C.dim); f.lvl:SetPoint("TOPLEFT", 30, -172)
  f.togo = K.text(f, 10, C.dim, "CENTER"); f.togo:SetPoint("TOP", 0, -172)
  f.max = K.text(f, 10, C.dim, "RIGHT"); f.max:SetPoint("TOPRIGHT", -30, -172)
  f.close = K.button(f, "", 110, 26, function() f:Hide() end)
  f.close:SetPoint("BOTTOM", 0, 22)
end

function LK.Show()
  if not f then build() end
  local p = S.Player()
  local max = SW.DB.levelGate.minLevel or 60
  f.title:SetText(L.locked_title)
  f.text:SetText(string.format(L.locked_text, p.name))
  f.bar:Set(p.level / max, C.gold, W - 60)
  f.lvl:SetText("Level " .. p.level)
  f.togo:SetText(string.format(L.levels_to_go, math.max(0, max - p.level)))
  f.max:SetText(tostring(max))
  f.close:SetLabel(L.close)
  f:Show()
end

function LK.Hide() if f then f:Hide() end end
