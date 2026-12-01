-- Layout-recording WoW API for tests/render.py: frames, textures and font strings remember their
-- anchors, sizes, colors and text so Python can draw an approximate screenshot. Unknown methods are no-ops.
OBJS = {}
local measure = MEASURE        -- python: measure(text, size, serif, width) -> w, h

local Obj = {}
local function new(kind, parent, extra)
  local o = { kind = kind, parent = parent, points = {}, shown = true, children = {}, layer = "ARTWORK", sub = 0,
    alpha = 1, scripts = {}, events = {}, id = #OBJS + 1 }
  for k, v in pairs(extra or {}) do o[k] = v end
  if parent then table.insert(parent.children, o) end
  OBJS[#OBJS + 1] = o
  return setmetatable(o, Obj)
end
Obj.__index = function(t, k)
  local m = rawget(Obj, k)
  if m then return m end
  if type(k) == "string" and k:match("^%u") then return function() return nil end end
  return nil
end

function Obj:SetPoint(p, a, b, c, d)
  local rel, rp, x, y
  if type(a) == "table" then rel, rp, x, y = a, b or p, c or 0, d or 0
  elseif type(a) == "string" then rel, rp, x, y = self.parent, a, b or 0, c or 0
  else rel, rp, x, y = self.parent, p, a or 0, b or 0 end
  for i, pt in ipairs(self.points) do if pt.p == p then table.remove(self.points, i) break end end
  table.insert(self.points, { p = p, rel = rel, rp = rp, x = x, y = y })
end
function Obj:ClearAllPoints() self.points = {} end
function Obj:SetAllPoints(rel) rel = rel or self.parent
  self.points = { { p = "TOPLEFT", rel = rel, rp = "TOPLEFT", x = 0, y = 0 }, { p = "BOTTOMRIGHT", rel = rel, rp = "BOTTOMRIGHT", x = 0, y = 0 } } end
function Obj:SetSize(w, h) self.w, self.h = w, h end
function Obj:SetWidth(w) self.w = w end
function Obj:SetHeight(h) self.h = h end
function Obj:GetWidth() return self.w or 0 end
function Obj:GetHeight() return self.h or 0 end
function Obj:Show() self.shown = true end
function Obj:Hide() self.shown = false end
function Obj:SetShown(v) self.shown = v and true or false end
function Obj:IsShown() return self.shown end
function Obj:SetAlpha(a) self.alpha = a end
function Obj:GetPoint() local p = self.points[1] if p then return p.p, p.rel, p.rp, p.x, p.y end return "CENTER", nil, "CENTER", 0, 0 end
function Obj:SetScript(n, f) self.scripts[n] = f end
function Obj:GetScript(n) return self.scripts[n] end
function Obj:HookScript() end
function Obj:RegisterEvent(e) self.events[e] = true end
function Obj:RegisterUnitEvent(e) self.events[e] = true end
function Obj:UnregisterEvent(e) self.events[e] = nil end
function Obj:SetScrollChild(c) self.scrollChild = c; c.parent = self end
function Obj:SetVerticalScroll(v) self.vscroll = v end
function Obj:GetFrameLevel() return 1 end
function Obj:GetCenter() return 500, 400 end
function Obj:GetEffectiveScale() return 1 end
function Obj:CreateTexture(_, layer, _, sub)
  return new("tex", self, { layer = layer or "ARTWORK", sub = sub or 0 })
end
function Obj:CreateMaskTexture() return new("mask", self) end
function Obj:CreateFontString(_, layer)
  return new("font", self, { layer = layer or "OVERLAY", size = 12, color = { 1, 1, 1 }, justify = "LEFT", text = "" })
end
function Obj:SetDrawLayer(l, s) self.layer = l; self.sub = s or 0 end
function Obj:SetColorTexture(r, g, b, a) self.color = { r, g, b, a or 1 }; self.file = nil end
function Obj:SetTexture(f) if type(f) == "string" then self.file = f; self.color = nil end end
function Obj:SetTexCoord(a, b, c, d) self.tc = { a, b, c, d } end
function Obj:SetVertexColor(r, g, b, a) self.vc = { r, g, b, a or 1 } end
function Obj:SetFont(file, size) self.size = size; self.fontfile = file; self.serif = (file and file:match("([%w%-]+)%.ttf$")) or false; return true end
function Obj:SetTextColor(r, g, b) self.color = { r, g, b, 1 } end
function Obj:SetJustifyH(j) self.justify = j end
function Obj:SetWordWrap(w) self.wrap = w end
function Obj:SetSpacing(s) self.spacing = s end
function Obj:SetText(t) self.text = t or "" end
function Obj:GetText() return self.text end
function Obj:GetStringWidth() local w = measure(self.text or "", self.size or 12, self.serif or false, 0) return w end
function Obj:GetStringHeight()
  local _, h = measure(self.text or "", self.size or 12, self.serif or false, (self.wrap and self.w) or 0, self.spacing or 0)
  return h
end

UIParent = new("frame", nil, { w = 1600, h = 1000, points = {} })
function CreateFrame(kind, name, parent)
  local o = new(kind == "ScrollFrame" and "scroll" or "frame", parent or UIParent)
  o.name = name
  if name then _G[name] = o end
  return o
end
Minimap = CreateFrame("Frame", nil, UIParent); Minimap.w, Minimap.h = 140, 140
Minimap:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -20, -20)
GameTooltip = CreateFrame("Frame")
UISpecialFrames = {}
SlashCmdList = {}
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
print = function() end
