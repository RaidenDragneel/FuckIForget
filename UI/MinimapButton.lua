local ADDON, SW = ...
-- Minimap button (same look as SousouPath's, letter F). Left: window. Right: setup/options. Drag: move.
local K, L = SW.Kit, SW.L
local C = K.C
local M = {}
SW.Minimap = M

local btn

local function place()
  if not btn then return end
  local cfg = FuckIForgetDB.minimap
  local w = Minimap:GetWidth()
  if type(w) ~= "number" then w = 140 end
  local r = w / 2 + 5
  local rad = math.rad(cfg.angle or 200)
  btn:ClearAllPoints()
  btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(rad) * r, math.sin(rad) * r)
end

local function onDragUpdate()
  local mx, my = Minimap:GetCenter()
  local px, py = GetCursorPosition()
  local s = Minimap:GetEffectiveScale()
  if type(mx) ~= "number" or type(px) ~= "number" or type(s) ~= "number" or s == 0 then return end
  px, py = px / s, py / s
  FuckIForgetDB.minimap.angle = math.deg(math.atan2(py - my, px - mx))
  place()
end

function M.Create()
  if btn then return btn end
  btn = CreateFrame("Button", "FuckIForgetMinimapButton", Minimap)
  btn:SetSize(31, 31)
  btn:SetFrameStrata("MEDIUM")
  btn:SetFrameLevel(8)
  btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  btn:RegisterForDrag("LeftButton")
  local border = btn:CreateTexture(nil, "OVERLAY")
  border:SetSize(53, 53)
  border:SetPoint("TOPLEFT")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  local back = btn:CreateTexture(nil, "BACKGROUND")
  back:SetSize(20, 20)
  back:SetPoint("CENTER", 0, 1)
  back:SetColorTexture(C.bg[1], C.bg[2], C.bg[3], 1)
  local letter = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  letter:SetPoint("CENTER", 0, 1)
  letter:SetTextColor(C.goldText[1], C.goldText[2], C.goldText[3])
  letter:SetText("F")
  btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  btn:SetScript("OnClick", function(_, button)
    if button == "RightButton" then SW.Setup.Show() else SW.Window.Toggle() end
  end)
  btn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("Fuck!I forget", C.goldText[1], C.goldText[2], C.goldText[3])
    GameTooltip:AddLine(L.mm_left, 0.8, 0.8, 0.8)
    GameTooltip:AddLine(L.mm_right, 0.8, 0.8, 0.8)
    GameTooltip:AddLine(L.mm_drag, 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
  btn:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", onDragUpdate); GameTooltip:Hide() end)
  btn:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  place()
  if FuckIForgetDB.minimap.hide then btn:Hide() end
  return btn
end
