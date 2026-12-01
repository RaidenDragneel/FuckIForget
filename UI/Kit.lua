local ADDON, SW = ...
-- Drawing kit: style A of SousouPath (night blue, rounded cards, gold accents).
-- Rounded shapes are the SousouPath technique: quarter-disc corners + flat sides (Media/disc.tga).
local K = {}
SW.Kit = K

local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
K.MEDIA = MEDIA

K.C = {
  bg = { 0.059, 0.094, 0.188, 0.97 }, head = { 0.043, 0.075, 0.149, 1 }, side = { 0.047, 0.078, 0.157, 1 },
  card = { 0.086, 0.133, 0.247, 1 }, cardDone = { 0.071, 0.110, 0.200, 1 }, cardWarn = { 0.20, 0.14, 0.06, 1 },
  edge = { 0.176, 0.247, 0.42, 1 }, gold = { 0.788, 0.635, 0.29, 1 }, goldText = { 0.90, 0.77, 0.416 },
  goldDim = { 0.42, 0.34, 0.15, 1 }, warnEdge = { 0.42, 0.29, 0.12, 1 },
  text = { 0.925, 0.902, 0.839 }, dim = { 0.663, 0.706, 0.788 }, dim2 = { 0.50, 0.54, 0.64 },
  green = { 0.435, 0.816, 0.541 }, blue = { 0.353, 0.627, 1 }, orange = { 0.941, 0.635, 0.29 },
  pill = { 0.094, 0.149, 0.29, 1 }, dark = { 0.043, 0.075, 0.149, 1 }, goldBg = { 0.165, 0.141, 0.071, 1 },
}
local C = K.C

-- badge: text color and tinted background by row kind
K.KIND = {
  done = { C.green, { 0.078, 0.188, 0.122, 1 } }, ready = { C.green, { 0.078, 0.188, 0.122, 1 } },
  progress = { C.blue, { 0.078, 0.149, 0.27, 1 } }, warn = { C.orange, { 0.33, 0.21, 0.07, 1 } },
  todo = { C.dim, { 0.102, 0.141, 0.251, 1 } }, cd = { C.dim, { 0.102, 0.141, 0.251, 1 } },
  info = { C.goldText, C.goldBg },
}

---------------------------------------------------------------- inline icons (for text)
local function rgb(c) return math.floor(c[1] * 255), math.floor(c[2] * 255), math.floor(c[3] * 255) end
function K.icon(name, size, c)
  local idx = ({ pin = 0, check = 6, chevron = 7 })[name] or 6
  local r, g, b = rgb(c or C.green)
  return string.format("|T%sicons:%d:%d:0:0:256:32:%d:%d:0:32:%d:%d:%d|t", MEDIA, size, size, idx * 32, idx * 32 + 32, r, g, b)
end
function K.dot(size, c)
  local r, g, b = rgb(c or C.dim2)
  return string.format("|T%sdisc:%d:%d:0:0:32:32:0:32:0:32:%d:%d:%d|t", MEDIA, size, size, r, g, b)
end

---------------------------------------------------------------- shapes
local Set = {}
Set.__index = Set
function Set:Show() for _, t in ipairs(self.t) do t:Show() end end
function Set:Hide() for _, t in ipairs(self.t) do t:Hide() end end
function Set:Color(c)
  for _, t in ipairs(self.img) do t:SetVertexColor(c[1], c[2], c[3], c[4] or 1) end
  for _, t in ipairs(self.flat) do t:SetColorTexture(c[1], c[2], c[3], c[4] or 1) end
end

-- rounded filled rectangle covering the parent, inset px inside it
function K.round(parent, layer, sub, r, inset)
  local s = setmetatable({ t = {}, img = {}, flat = {} }, Set)
  local function tex()
    local t = parent:CreateTexture(nil, layer or "BACKGROUND")
    if sub and t.SetDrawLayer then t:SetDrawLayer(layer or "BACKGROUND", sub) end
    s.t[#s.t + 1] = t
    return t
  end
  local function corner(u1, u2, v1, v2)
    local t = tex(); t:SetTexture(MEDIA .. "disc"); t:SetTexCoord(u1, u2, v1, v2); s.img[#s.img + 1] = t; return t
  end
  local function flat() local t = tex(); t:SetColorTexture(1, 1, 1, 1); s.flat[#s.flat + 1] = t; return t end
  r, inset = r or 8, inset or 0
  local tl, tr, bl, br = corner(0, 0.5, 0, 0.5), corner(0.5, 1, 0, 0.5), corner(0, 0.5, 0.5, 1), corner(0.5, 1, 0.5, 1)
  local top, mid, bot = flat(), flat(), flat()
  tl:SetSize(r, r); tl:SetPoint("TOPLEFT", inset, -inset)
  tr:SetSize(r, r); tr:SetPoint("TOPRIGHT", -inset, -inset)
  bl:SetSize(r, r); bl:SetPoint("BOTTOMLEFT", inset, inset)
  br:SetSize(r, r); br:SetPoint("BOTTOMRIGHT", -inset, inset)
  top:SetPoint("TOPLEFT", inset + r, -inset); top:SetPoint("TOPRIGHT", -inset - r, -inset); top:SetHeight(r)
  bot:SetPoint("BOTTOMLEFT", inset + r, inset); bot:SetPoint("BOTTOMRIGHT", -inset - r, inset); bot:SetHeight(r)
  mid:SetPoint("TOPLEFT", inset, -inset - r); mid:SetPoint("BOTTOMRIGHT", -inset, inset + r)
  return s
end

-- rounded box with a 1 px edge: outer shape = edge color, inner shape = fill
function K.box(parent, r, fill, edge, layer)
  local b = { outer = K.round(parent, layer or "BACKGROUND", 1, r, 0), inner = K.round(parent, layer or "BACKGROUND", 2, math.max(r - 1, 1), 1) }
  function b:Colors(f, e)
    self.outer:Color(e or f)
    self.inner:Color(f)
  end
  function b:Show() self.outer:Show(); self.inner:Show() end
  function b:Hide() self.outer:Hide(); self.inner:Hide() end
  b:Colors(fill, edge)
  return b
end

function K.solid(parent, layer, c)
  local t = parent:CreateTexture(nil, layer or "BACKGROUND")
  t:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
  return t
end

---------------------------------------------------------------- text
K.FONT = MEDIA .. "fonts\\Inter-Regular.ttf"
K.FONT_BOLD = MEDIA .. "fonts\\Inter-SemiBold.ttf"
K.FONT_TITLE = MEDIA .. "fonts\\Cinzel-Bold.ttf"

-- addon font first, game font if the file cannot be used
function K.setFont(fs, file, size)
  local ok = fs.SetFont and fs:SetFont(file, size, "")
  if ok == false and STANDARD_TEXT_FONT then fs:SetFont(STANDARD_TEXT_FONT, size, "") end
end

function K.text(parent, size, color, justify, wrap, bold)
  local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  K.setFont(fs, bold and K.FONT_BOLD or K.FONT, size or 12)
  fs:SetJustifyH(justify or "LEFT")
  fs:SetJustifyV("TOP")
  fs:SetWordWrap(wrap and true or false)
  local c = color or C.text
  fs:SetTextColor(c[1], c[2], c[3])
  return fs
end

function K.title(parent, size, color)
  local fs = K.text(parent, size or 15, color or C.goldText)
  K.setFont(fs, K.FONT_TITLE, size or 15)
  return fs
end

function K.height(fs, fallback)
  local h = fs.GetStringHeight and fs:GetStringHeight()
  if type(h) ~= "number" or h <= 0 then return fallback or 14 end
  return h
end

function K.width(fs, fallback)
  local w = fs.GetStringWidth and fs:GetStringWidth()
  if type(w) ~= "number" or w <= 0 then return fallback or 60 end
  return w
end

---------------------------------------------------------------- widgets
-- rounded button. style: "ghost" (outline), "gold" (filled), "tab" (no outline until active)
function K.button(parent, label, w, h, onClick, style)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w, h or 22)
  b.shape = K.box(b, math.min(8, math.floor((h or 22) / 2)), C.pill, C.edge)
  b.label = K.text(b, 11, C.text, "CENTER", false, true)
  b.label:SetPoint("CENTER")
  b.label:SetText(label)
  b.style = style or "ghost"
  function b:Paint(on, hover)
    self.on = on
    if self.style == "gold" or on then
      self.shape:Colors(C.gold, C.gold)
      self.label:SetTextColor(0.043, 0.075, 0.149)
    elseif self.style == "tab" then
      local f = hover and { 0.11, 0.17, 0.31, 1 } or { 0, 0, 0, 0 }
      self.shape:Colors(f, hover and C.edge or { 0, 0, 0, 0 })
      self.label:SetTextColor(C.text[1], C.text[2], C.text[3])
    else
      self.shape:Colors(hover and { 0.13, 0.19, 0.34, 1 } or { 0.094, 0.149, 0.29, 0.6 }, hover and C.gold or C.edge)
      self.label:SetTextColor(C.text[1], C.text[2], C.text[3])
    end
  end
  function b:SetLabel(t) self.label:SetText(t) end
  b:SetScript("OnEnter", function(self) self:Paint(self.on, true) end)
  b:SetScript("OnLeave", function(self) self:Paint(self.on, false) end)
  b:SetScript("OnClick", onClick)
  b:Paint(false)
  return b
end

-- two-button segmented control (T0 / T0.5, Onyxia / T0.5)
function K.segment(parent, a, b, w)
  local f = CreateFrame("Frame", nil, parent)
  w = w or 60
  f:SetSize(w * 2 + 6, 24)
  f.shape = K.box(f, 8, C.dark, C.edge)
  f.a = K.button(f, a, w, 20, nil, "tab"); f.a:SetPoint("LEFT", 2, 0)
  f.b = K.button(f, b, w, 20, nil, "tab"); f.b:SetPoint("LEFT", f.a, "RIGHT", 2, 0)
  function f:Set(first, onA, onB)
    self.a:Paint(first); self.b:Paint(not first)
    self.a:SetScript("OnClick", onA); self.b:SetScript("OnClick", onB)
  end
  return f
end

-- rounded square checkbox: empty with gold edge, or filled green with a check
function K.check(parent, size)
  local f = CreateFrame("Frame", nil, parent)
  size = size or 16
  f:SetSize(size, size)
  f.shape = K.box(f, 4, C.dark, C.gold)
  f.tick = f:CreateTexture(nil, "OVERLAY")
  f.tick:SetTexture(MEDIA .. "icons")
  f.tick:SetTexCoord(6 / 8, 7 / 8, 0, 1)
  f.tick:SetPoint("TOPLEFT", 2, -2)
  f.tick:SetPoint("BOTTOMRIGHT", -2, 2)
  f.tick:SetVertexColor(C.dark[1], C.dark[2], C.dark[3], 1)
  function f:Set(kind)
    if kind == "done" then
      self.shape:Colors(C.green, C.green)
      self.tick:Show()
    elseif kind == "ready" then
      self.shape:Colors(C.dark, C.green)
      self.tick:Hide()
    else
      self.shape:Colors(C.dark, kind == "warn" and C.orange or C.gold)
      self.tick:Hide()
    end
  end
  return f
end

-- tinted pill with text (badges, header chips)
function K.pill(parent, size)
  local f = CreateFrame("Frame", nil, parent)
  f:SetHeight(size and size + 8 or 18)
  f.shape = K.box(f, math.floor((size and size + 8 or 18) / 2), C.pill, C.pill)
  f.text = K.text(f, size or 10, C.text, "CENTER")
  f.text:SetPoint("CENTER", 0, 0)
  function f:Set(t, fg, bg, edge)
    self.text:SetText(t or "")
    if fg then self.text:SetTextColor(fg[1], fg[2], fg[3]) end
    if bg then self.shape:Colors(bg, edge or bg) end
    self:SetWidth(K.width(self.text, 40) + 16)
    if not t or t == "" then self:Hide() else self:Show() end
  end
  return f
end

-- thin progress bar
function K.bar(parent, h)
  local f = CreateFrame("Frame", nil, parent)
  f:SetHeight(h or 6)
  f.bg = K.round(f, "ARTWORK", 1, math.floor((h or 6) / 2), 0)
  f.bg:Color(C.dark)
  f.fill = f:CreateTexture(nil, "ARTWORK", nil, 2)
  f.fill:SetColorTexture(1, 1, 1, 1)
  f.fill:SetPoint("TOPLEFT"); f.fill:SetPoint("BOTTOMLEFT")
  function f:Set(pct, c, width)
    c = c or C.gold
    self.fill:SetColorTexture(c[1], c[2], c[3], 1)
    self.fill:SetWidth(math.max(1, (width or 100) * math.max(0, math.min(1, pct or 0))))
  end
  return f
end

-- movable rounded panel with gold edge; closes with Escape when named
function K.panel(name, w, h, strata)
  local f = CreateFrame("Frame", name, UIParent)
  f:SetSize(w, h)
  f:SetPoint("CENTER")
  f:SetFrameStrata(strata or "HIGH")
  f:SetClampedToScreen(true)
  f:EnableMouse(true)
  f:SetMovable(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f.shadow = f:CreateTexture(nil, "BACKGROUND", nil, -8)
  f.shadow:SetTexture(MEDIA .. "shadow")
  f.shadow:SetPoint("TOPLEFT", -14, 14); f.shadow:SetPoint("BOTTOMRIGHT", 14, -14)
  f.shadow:SetVertexColor(0, 0, 0, 0.6)
  f.shape = K.box(f, 14, C.bg, C.gold)
  if name and UISpecialFrames then table.insert(UISpecialFrames, name) end
  f:Hide()
  return f
end

-- header: darker strip with the gold line under it (inside the rounded panel)
function K.header(f, h)
  local hd = CreateFrame("Frame", nil, f)
  hd:SetPoint("TOPLEFT", 1, -1)
  hd:SetPoint("TOPRIGHT", -1, -1)
  hd:SetHeight(h or 44)
  hd.shape = K.round(hd, "BACKGROUND", 3, 13, 0)
  hd.shape:Color(C.head)
  local fix = K.solid(hd, "BACKGROUND", C.head)       -- square bottom corners
  if fix.SetDrawLayer then fix:SetDrawLayer("BACKGROUND", 3) end
  fix:SetPoint("BOTTOMLEFT"); fix:SetPoint("BOTTOMRIGHT"); fix:SetHeight(14)
  local line = K.solid(hd, "ARTWORK", C.goldDim)
  line:SetPoint("BOTTOMLEFT"); line:SetPoint("BOTTOMRIGHT"); line:SetHeight(1)
  return hd
end

function K.closeButton(parent, onClick)
  local b = K.button(parent, "", 26, 26, onClick or function() parent:Hide() end)
  b.x = K.text(b, 13, C.dim, "CENTER"); b.x:SetPoint("CENTER", 0, 0); b.x:SetText("x")
  return b
end
