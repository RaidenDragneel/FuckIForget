local ADDON, SW = ...
-- First setup (and options later): disclaimer, "I understand", language, box option, warning below level 60.
local K, L, S = SW.Kit, SW.L, SW.State
local C = K.C
local P = {}
SW.Setup = P

local f
local W = 520

local function langLabel()
  local code = FuckIForgetDB.lang or "auto"
  for _, l in ipairs(SW.LANGS) do
    if l.code == code then return l.name or L.lang_auto end
  end
  return L.lang_auto
end

local function build()
  f = K.panel("FuckIForgetSetup", W, 560, "DIALOG")
  local hd = K.header(f, 52)
  f.title = K.title(hd, 17); f.title:SetPoint("TOPLEFT", 18, -12)
  f.sub = K.text(hd, 10, C.dim); f.sub:SetPoint("TOPLEFT", 18, -33)

  f.warn = CreateFrame("Frame", nil, f)
  f.warn:SetPoint("TOPLEFT", 16, -66); f.warn:SetWidth(W - 32)
  f.warn.box = K.box(f.warn, 10, C.cardWarn, C.orange)
  f.warn.title = K.text(f.warn, 12, C.orange); f.warn.title:SetPoint("TOPLEFT", 12, -9)
  f.warn.text = K.text(f.warn, 11, C.text, "LEFT", true); f.warn.text:SetPoint("TOPLEFT", 12, -26); f.warn.text:SetWidth(W - 56)

  f.disc = CreateFrame("Frame", nil, f)
  f.disc:SetWidth(W - 32)
  f.disc.box = K.box(f.disc, 10, C.goldBg, C.goldDim)
  f.disc.head = K.text(f.disc, 11, C.goldText); f.disc.head:SetPoint("TOPLEFT", 12, -10)
  f.disc.p = {}
  for i = 1, 3 do
    local t = K.text(f.disc, 11, C.text, "LEFT", true)
    t:SetWidth(W - 56)
    f.disc.p[i] = t
  end
  f.ok = CreateFrame("Button", nil, f.disc)
  f.ok:SetSize(200, 20)
  f.ok.box = K.check(f.ok, 16); f.ok.box:SetPoint("LEFT", 0, 0)
  f.ok.label = K.text(f.ok, 12, C.text); f.ok.label:SetPoint("LEFT", 24, 0)
  f.ok:SetScript("OnClick", function() f.understood = not f.understood; P.Refresh() end)

  f.opts = K.text(f, 10, C.dim)
  f.langLabel = K.text(f, 12, C.text)
  f.lang = K.button(f, "", 190, 24, function()
    local code, idx = FuckIForgetDB.lang or "auto", 1
    for i, l in ipairs(SW.LANGS) do if l.code == code then idx = i end end
    local nextL = SW.LANGS[idx % #SW.LANGS + 1]
    FuckIForgetDB.lang = nextL.code
    SW.SetLanguage(nextL.code)
    P.Refresh()
  end)
  f.boxOpt = CreateFrame("Button", nil, f)
  f.boxOpt:SetSize(W - 32, 20)
  f.boxOpt.box = K.check(f.boxOpt, 16); f.boxOpt.box:SetPoint("LEFT", 0, 0)
  f.boxOpt.label = K.text(f.boxOpt, 12, C.text); f.boxOpt.label:SetPoint("LEFT", 24, 0)
  f.boxOpt:SetScript("OnClick", function() FuckIForgetDB.boxOn = not (FuckIForgetDB.boxOn ~= false); P.Refresh(); SW.Refresh() end)

  f.hint = K.text(f, 11, C.dim, "LEFT", true); f.hint:SetWidth(W - 32)
  f.start = K.button(f, "", 120, 28, function()
    if not f.understood then return end
    FuckIForgetDB.setupDone = true
    f:Hide()
    SW.Refresh()
  end, "gold")
  f.start:SetPoint("BOTTOMRIGHT", -16, 14)
  f.later = K.button(f, "", 110, 28, function() f:Hide() end)
  f.later:SetPoint("RIGHT", f.start, "LEFT", -8, 0)
end

function P.Refresh()
  if not f then return end
  local p = S.Player()
  f.title:SetText(L.setup_title)
  local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  local v = meta and select(2, pcall(meta, ADDON, "Version"))
  f.sub:SetText("Fuck!I forget " .. (type(v) == "string" and v or ""))
  local y = 66
  if not S.IsMaxLevel() then
    f.warn:Show()
    f.warn.title:SetText(string.format(L.under60_title, p.name, p.level))
    f.warn.text:SetText(L.under60_text)
    local h = 34 + K.height(f.warn.text, 30)
    f.warn:SetHeight(h)
    y = y + h + 12
  else
    f.warn:Hide()
  end
  f.disc:ClearAllPoints(); f.disc:SetPoint("TOPLEFT", 16, -y)
  f.disc.head:SetText(L.setup_before)
  local dy = 30
  for i, key in ipairs({ "disc1", "disc2", "disc3" }) do
    local t = f.disc.p[i]
    t:ClearAllPoints(); t:SetPoint("TOPLEFT", 12, -dy)
    t:SetText(L[key])
    dy = dy + K.height(t, 28) + 8
  end
  f.ok:ClearAllPoints(); f.ok:SetPoint("TOPLEFT", 12, -dy - 2)
  f.ok.label:SetText(L.understand)
  f.ok.box:Set(f.understood and "done" or "todo")
  f.disc:SetHeight(dy + 32)
  y = y + dy + 32 + 18
  f.opts:ClearAllPoints(); f.opts:SetPoint("TOPLEFT", 16, -y); f.opts:SetText(L.options)
  y = y + 20
  f.langLabel:ClearAllPoints(); f.langLabel:SetPoint("TOPLEFT", 16, -y - 4); f.langLabel:SetText(L.language)
  f.lang:ClearAllPoints(); f.lang:SetPoint("TOPRIGHT", -16, -y); f.lang:SetLabel(langLabel())
  y = y + 32
  f.boxOpt:ClearAllPoints(); f.boxOpt:SetPoint("TOPLEFT", 16, -y)
  f.boxOpt.label:SetText(L.opt_box)
  f.boxOpt.box:Set(FuckIForgetDB.boxOn ~= false and "done" or "todo")
  y = y + 32
  f.hint:ClearAllPoints(); f.hint:SetPoint("TOPLEFT", 16, -y); f.hint:SetText(L.setup_hint)
  y = y + K.height(f.hint, 28) + 60
  f:SetHeight(math.max(y, 380))
  f.start:SetLabel(L.start)
  f.start:SetAlpha(f.understood and 1 or 0.45)
  f.later:SetLabel(L.later)
end

function P.Show()
  if not f then build() end
  f.understood = FuckIForgetDB.setupDone and true or false
  f:Show()
  P.Refresh()
end

function P.IsShown() return f and f:IsShown() end
