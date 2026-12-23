-- One unit frame: a secure unit button with a fixed unit token (party2, raid17, target), and everything drawn on it.
-- The token never changes, so neither do its click attributes or its Blizzard aura container. The game shows and
-- hides it by whether the unit exists (RegisterUnitWatch), securely, in combat too.
--
-- Health, power, incoming heals and absorbs are always secret on this client: they go straight into status bars.
-- Text goes through SetFormattedText, colours through curves, range through SetAlphaFromBoolean.

local Core = NorgannonCore
local M = Mercy
if M.disabled then return end
local UI = Core.UI

local UF = {}
M.UF = UF
UF.all = {}
UF.byUnit = {}

UF.LAYOUTS = {
  standard = { w = 132, h = 52, power = 4, font = 13, icon = 15 },
  compact = { w = 106, h = 44, power = 3, font = 12, icon = 13 },
  wide = { w = 184, h = 48, power = 4, font = 14, icon = 17 },
  tiny = { w = 80, h = 28, power = 0, font = 11, icon = 11 },
  classic = { w = 152, h = 46, power = 7, font = 13, icon = 15 },
}
UF.LAYOUT_NAMES = { { "standard", "Standard" }, { "compact", "Compact" }, { "wide", "Wide" }, { "tiny", "Tiny" }, { "classic", "Classic" } }

-- The client's own modern raid frame art (CompactUnitFrame.xml): soft gradient fills, a rounded background, and rounded
-- target and aggro frames. Plain textures stand in if a client lacks an atlas.
local FLAT = "Interface\\Buttons\\WHITE8X8"
local MEDIA = "Interface\\AddOns\\Mercy\\media\\"
local ART = {
  health = "RaidFrame-Hp-Fill", healthBg = "raidframe-hp-bg-white",
  power = "_RaidFrame-Resource-Fill", powerBg = "_RaidFrame-Resource-Background",
}
local function hasAtlas(name)
  local info = M.Plain(M.Fn("C_Texture", "GetAtlasInfo"), name)
  return type(info) == "table"
end
---Puts an atlas on a texture, or a flat colour if the client hasn't got it.
local function art(tex, name)
  if hasAtlas(name) and tex.SetAtlas then tex:SetAtlas(name, false) return true end
  tex:SetTexture(FLAT)
  return false
end
UF.POWER_COLORS = { MANA = { 0.3, 0.55, 1 }, RAGE = { 0.9, 0.25, 0.25 }, ENERGY = { 1, 0.85, 0.25 }, FOCUS = { 1, 0.6, 0.25 },
  RUNIC_POWER = { 0, 0.82, 1 } }
-- the client's own small role icons (the ones its raid frames use)
local ROLE_ATLAS = { TANK = "roleicon-tiny-tank", HEALER = "roleicon-tiny-healer", DAMAGER = "roleicon-tiny-dps" }
local HEALER_CLASSES = { PRIEST = true, DRUID = true, PALADIN = true, SHAMAN = true }

-------------------------------------------------------------------------------------------
-- Building
-------------------------------------------------------------------------------------------

---A soft dark halo behind a FontString: four faint copies a pixel out on the diagonals. Every write to the text (SetText,
---SetFormattedText, secret values included), its font, width, alpha and visibility goes to the copies too, so it can't drift.
---Readable on any bar colour without the hard look of an outline font.
local HALO_METHODS = { "SetText", "SetFormattedText", "SetFontObject", "SetWidth", "SetShown", "Show", "Hide", "SetAlpha" }
local function halo(fs)
  local parent = fs:GetParent()
  local copies = {}
  -- straight up, down, left and right: an even 1 px edge (diagonals stacked with the shadow and read as doubled text)
  for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
    local c = parent:CreateFontString(nil, "ARTWORK")
    c:SetShadowOffset(0, 0)
    c:SetJustifyH("CENTER")
    if c.SetWordWrap then c:SetWordWrap(false) end
    c:SetPoint("CENTER", fs, "CENTER", d[1], d[2])
    c:SetTextColor(0, 0, 0, 0.7)
    copies[#copies + 1] = c
  end
  fs.halo = copies
  for _, method in ipairs(HALO_METHODS) do
    local original = fs[method]
    fs[method] = function(self, ...)
      original(self, ...)
      for _, c in ipairs(copies) do
        local fn = c[method]
        if fn then pcall(fn, c, ...) end
      end
    end
  end
end

---A soft vertical gradient over a bar's filled part, as in the mockup: lighter on the top half, darker on the bottom half,
---the bar's own colour untouched in the middle. Two textures that follow the fill as it moves, rounded by the bar's mask.
local function shade(bar, mask, strength)
  local fill = bar:GetStatusBarTexture() or bar
  local light = bar:CreateTexture(nil, "OVERLAY")
  light:SetTexture(FLAT)
  light:SetPoint("TOPLEFT", fill, "TOPLEFT")
  light:SetPoint("BOTTOMRIGHT", fill, "RIGHT")
  local dark = bar:CreateTexture(nil, "OVERLAY")
  dark:SetTexture(FLAT)
  dark:SetPoint("TOPLEFT", fill, "LEFT")
  dark:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")
  if light.SetGradient and CreateColor then
    light:SetGradient("VERTICAL", CreateColor(1, 1, 1, 0), CreateColor(1, 1, 1, strength))
    dark:SetGradient("VERTICAL", CreateColor(0, 0, 0, strength), CreateColor(0, 0, 0, 0))
  else
    light:SetAlpha(0) dark:SetAlpha(0)
  end
  if mask and light.AddMaskTexture then light:AddMaskTexture(mask) dark:AddMaskTexture(mask) end
  bar.shade = { light, dark }
end

local function statusbar(parent, r, g, b, a, atlas)
  local s = CreateFrame("StatusBar", nil, parent)
  if atlas and hasAtlas(atlas) then s:SetStatusBarTexture(atlas) else s:SetStatusBarTexture(FLAT) end
  s:SetStatusBarColor(r, g, b, a or 1)
  s:SetMinMaxValues(0, 1)
  s:SetValue(0)
  return s
end

---The highlight (Mercy's): a 2 px border and an inner glow in the debuff's colour, pulsing gently.
local function makeHighlight(parent)
  local hl = CreateFrame("Frame", nil, parent)
  hl:SetAllPoints()
  hl:SetFrameLevel(parent:GetFrameLevel() + 8)
  local parts = {}
  local function edge(p1, p2, w, h)
    local t = hl:CreateTexture(nil, "OVERLAY")
    t:SetColorTexture(1, 1, 1, 1)
    t:SetPoint(p1)
    t:SetPoint(p2)
    if w then t:SetWidth(w) end
    if h then t:SetHeight(h) end
    parts[#parts + 1] = t
  end
  edge("TOPLEFT", "TOPRIGHT", nil, 2)
  edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, 2)
  edge("TOPLEFT", "BOTTOMLEFT", 2, nil)
  edge("TOPRIGHT", "BOTTOMRIGHT", 2, nil)
  local glow = hl:CreateTexture(nil, "ARTWORK")
  glow:SetAllPoints()
  glow:SetTexture("Interface\\Buttons\\WHITE8X8")
  if glow.SetGradient and CreateColor then
    glow:SetGradient("VERTICAL", CreateColor(1, 1, 1, 0), CreateColor(1, 1, 1, 0.35))
  else
    glow:SetAlpha(0.2)
  end
  parts[#parts + 1] = glow
  hl.parts = parts
  -- steady, not pulsing: the game's own raid frames don't flash a dispel either
  function hl:SetColor(r, g, b)
    for _, t in ipairs(parts) do t:SetVertexColor(r, g, b, 1) end
  end
  function hl:SetSecretColor(color)
    for _, t in ipairs(parts) do
      if not M.Set(t, "SetVertexColor", color:GetRGBA()) then t:SetVertexColor(1, 1, 1, 1) end
    end
  end
  hl:Hide()
  return hl
end

local function makeDebuffIcon(b, i, buff)
  local f = CreateFrame("Frame", nil, b.content)
  f:SetFrameLevel(b.content:GetFrameLevel() + 6)
  if f.SetMouseClickEnabled then f:SetMouseClickEnabled(false) end   -- clicks fall through to the unit button
  f:EnableMouse(true)
  f.border = f:CreateTexture(nil, "BACKGROUND")
  f.border:SetAllPoints()
  f.border:SetColorTexture(1, 1, 1, 1)
  f.texture = f:CreateTexture(nil, "ARTWORK")
  f.texture:SetPoint("TOPLEFT", 1, -1)
  f.texture:SetPoint("BOTTOMRIGHT", -1, 1)
  f.texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  f.cooldown = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
  f.cooldown:SetAllPoints(f.texture)
  if f.cooldown.SetHideCountdownNumbers then f.cooldown:SetHideCountdownNumbers(true) end
  if f.cooldown.SetDrawEdge then f.cooldown:SetDrawEdge(false) end
  f.count = f:CreateFontString(nil, "OVERLAY")
  f.count:SetFontObject(UI.Font("bold", 9, "OUTLINE"))
  f.count:SetPoint("BOTTOMRIGHT", 2, -1)
  f:SetScript("OnEnter", function(self)
    if not self.auraID then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
    local method = buff and "SetUnitBuffByAuraInstanceID" or "SetUnitDebuffByAuraInstanceID"
    if not M.Set(GameTooltip, method, b.unit, self.auraID) then GameTooltip:Hide() return end
    GameTooltip:Show()
  end)
  f:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f:Hide()
  return f
end

---Creates the button for one unit token. Out of combat only (it's a protected frame).
function UF:Create(parent, unit, name)
  local b = CreateFrame("Button", name, parent, "SecureUnitButtonTemplate")
  b.unit = unit
  b:SetAttribute("unit", unit)
  b:RegisterForClicks("AnyUp", "AnyDown")
  b:SetSize(120, 44)

  b.content = CreateFrame("Frame", nil, b)
  b.content:SetAllPoints()
  -- the game's soft raid frame background, dark: it's what shows where health is missing
  -- a rounded dark card (the Core's 9-slice rounded box, so corners stay round at any size)
  b.card = UI.Round(b.content, "BACKGROUND", -7, 5)
  b.card:SetColor({ 0.07, 0.07, 0.08 }, 0.92)

  -- health, with incoming heals and absorbs drawn after its fill; the clip keeps them inside the bar
  b.clip = CreateFrame("Frame", nil, b.content)
  if b.clip.SetClipsChildren then b.clip:SetClipsChildren(true) end
  b.health = statusbar(b.clip, M.GREEN[1], M.GREEN[2], M.GREEN[3], 1, ART.health)
  b.health:SetAllPoints(b.clip)
  -- after the health: everyone's incoming heals (deep green), yours on top (bright green), then absorbs (light blue)
  -- incoming heals in their own colours, not the health bar's green: everyone's a muted teal, yours a pale near-white
  b.incAll = statusbar(b.clip, 0.2, 0.6, 0.58, 0.8, ART.health)
  b.incMine = statusbar(b.clip, 0.8, 1, 0.9, 0.8, ART.health)
  b.absorb = statusbar(b.clip, 0.45, 0.75, 1, 0.75, ART.health)
  -- the well behind the bar (what shows where health is missing), on the bar so the same mask rounds it
  b.bg = b.health:CreateTexture(nil, "BACKGROUND")
  b.bg:SetAllPoints(b.clip)
  art(b.bg, ART.healthBg)
  b.bg:SetVertexColor(0.16, 0.16, 0.18, 1)
  -- rounded corners: one mask per bar, the shape of the bar (media/mask-*.tga, made by tools/mercy_masks.py)
  b.masks = {}
  for _, s in ipairs({ b.health, b.incAll, b.incMine, b.absorb }) do
    local m = s:CreateMaskTexture()
    m:SetAllPoints(b.clip)
    local fillTex = s:GetStatusBarTexture()
    if fillTex and fillTex.AddMaskTexture then fillTex:AddMaskTexture(m) end
    b.masks[#b.masks + 1] = m
  end
  if b.bg.AddMaskTexture then b.bg:AddMaskTexture(b.masks[1]) end
  shade(b.health, b.masks[1], 0.32)
  local fill = b.health:GetStatusBarTexture() or b.health
  for _, s in ipairs({ b.incAll, b.incMine }) do
    s:SetPoint("TOPLEFT", fill, "TOPRIGHT")
    s:SetPoint("BOTTOMLEFT", fill, "BOTTOMRIGHT")
  end
  local after = b.incAll:GetStatusBarTexture() or b.incAll
  b.absorb:SetPoint("TOPLEFT", after, "TOPRIGHT")
  b.absorb:SetPoint("BOTTOMLEFT", after, "BOTTOMRIGHT")
  -- overhealing on the way: the incoming heals again, unclipped by the bar, seen only through a window right of it, so
  -- what spills past full health runs on as an amber tail at the bar's own scale. The game keeps health and heals secret, so
  -- it's drawn, not counted: no number, and heals being cast (yours and others'), not what landed. The tail lies over the
  -- next column: above its bars, under its text and icons.
  b.overClip = CreateFrame("Frame", nil, b.content)
  if b.overClip.SetClipsChildren then b.overClip:SetClipsChildren(true) end
  b.overClip:SetFrameLevel(b.content:GetFrameLevel() + 3)
  b.over = statusbar(b.overClip, 1, 0.68, 0.2, 1, ART.health)
  b.over:SetPoint("LEFT", fill, "RIGHT")
  -- rounded ends: one mask rides the tail's own end, the other rounds it where the window cuts a long one off. Both are as
  -- wide as the bar, so only their right ends ever show; the left end stays flush with the bar.
  b.overMasks = {}
  local overFill = b.over:GetStatusBarTexture() or b.over
  for i, to in ipairs({ overFill, b.overClip }) do
    local m = b.over:CreateMaskTexture()
    m:SetPoint("RIGHT", to, "RIGHT")
    if overFill.AddMaskTexture then overFill:AddMaskTexture(m) end
    b.overMasks[i] = m
  end
  shade(b.over, b.overMasks[1], 0.3)
  for _, t in ipairs(b.over.shade) do
    if t.AddMaskTexture then t:AddMaskTexture(b.overMasks[2]) end
  end

  b.power = statusbar(b.content, 0.3, 0.55, 1, 1, ART.power)
  b.powerBg = b.power:CreateTexture(nil, "BACKGROUND")
  b.powerBg:SetAllPoints(b.power)
  art(b.powerBg, ART.powerBg)
  b.powerMask = b.power:CreateMaskTexture()
  b.powerMask:SetAllPoints(b.power)
  local powerFill = b.power:GetStatusBarTexture()
  if powerFill and powerFill.AddMaskTexture then powerFill:AddMaskTexture(b.powerMask) end
  if b.powerBg.AddMaskTexture then b.powerBg:AddMaskTexture(b.powerMask) end
  shade(b.power, b.powerMask, 0.3)

  -- text in the middle, as HealersMate has it: the name, and missing health under it. A plain soft shadow, no outline.
  local text = CreateFrame("Frame", nil, b.content)
  text:SetAllPoints()
  text:SetFrameLevel(b.content:GetFrameLevel() + 5)
  b.name = text:CreateFontString(nil, "OVERLAY")
  b.name:SetJustifyH("CENTER")
  if b.name.SetWordWrap then b.name:SetWordWrap(false) end
  b.value = text:CreateFontString(nil, "OVERLAY")
  b.value:SetJustifyH("CENTER")
  b.value:SetTextColor(1, 1, 1, 1)
  b.status = text:CreateFontString(nil, "OVERLAY")
  b.status:SetJustifyH("CENTER")
  b.status:SetTextColor(0.72, 0.72, 0.74)
  for _, fs in ipairs({ b.name, b.value, b.status }) do
    if fs.SetShadowOffset then fs:SetShadowOffset(0, 0) end   -- the halo is the edge; a shadow on top doubled it
    halo(fs)
  end
  b.role = text:CreateTexture(nil, "OVERLAY")
  b.role:SetSize(11, 11)
  -- the middle of the left edge, between the game's dispel-type icons (top left) and debuff icons (bottom left)
  b.role:SetPoint("LEFT", b.health, "LEFT", 4, 0)
  -- a dark disc behind it, so the pale role art reads on a bright bar
  b.roleBg = text:CreateTexture(nil, "ARTWORK")
  b.roleBg:SetSize(16, 16)
  b.roleBg:SetPoint("CENTER", b.role, "CENTER", 0, 0)
  b.roleBg:SetColorTexture(0.04, 0.04, 0.05, 0.7)
  local disc = text.CreateMaskTexture and text:CreateMaskTexture()
  if disc then
    disc:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    disc:SetAllPoints(b.roleBg)
    if b.roleBg.AddMaskTexture then b.roleBg:AddMaskTexture(disc) end
  end
  b.roleBg:Hide()
  b.raidIcon = text:CreateTexture(nil, "OVERLAY")
  b.raidIcon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
  b.raidIcon:SetSize(12, 12)
  b.raidIcon:SetPoint("TOPLEFT", b.clip, "TOPLEFT", 16, -3)
  -- a ready check's answer, in the middle of the bar where the game's raid frames show it (UpdateReady)
  -- on a layer over everything else on the frame: icons, highlights and borders (the highest of those is 8)
  b.readyLayer = CreateFrame("Frame", nil, b.content)
  b.readyLayer:SetAllPoints()
  b.readyLayer:SetFrameLevel(b.content:GetFrameLevel() + 20)
  b.readyIcon = b.readyLayer:CreateTexture(nil, "OVERLAY")
  b.readyIcon:SetSize(20, 20)
  b.readyIcon:SetPoint("CENTER", b.clip, "CENTER", 0, 0)
  b.readyIcon:Hide()
  -- a resurrection on its way, or landed and waiting to be accepted: just left of the status line
  b.rezIcon = text:CreateTexture(nil, "OVERLAY")
  b.rezIcon:SetSize(14, 14)
  b.rezIcon:SetPoint("RIGHT", b.status, "LEFT", -2, 0)
  b.rezIcon:Hide()
  -- the buff this person needs from you (buffs.lua), out of combat
  b.buffMarks = {}
  for i = 1, 3 do
    local t = text:CreateTexture(nil, "OVERLAY")
    t:SetSize(14, 14)
    t:SetPoint("TOPRIGHT", b.clip, "TOPRIGHT", -3 - (i - 1) * 15, -3)
    t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    t:Hide()
    b.buffMarks[i] = t
  end
  b.needBuff = b.buffMarks[1]
  -- no UI.Glow here: its copies centre on the FontString and ghosted on these

  -- low health: a red wash whose strength comes from a curve, pulsing
  b.flashFrame = CreateFrame("Frame", nil, b.content)
  b.flashFrame:SetAllPoints(b.clip)
  b.flashFrame:SetFrameLevel(b.content:GetFrameLevel() + 3)
  b.flash = b.flashFrame:CreateTexture(nil, "ARTWORK")
  b.flash:SetAllPoints()
  b.flash:SetColorTexture(1, 0.15, 0.1, 0.28)
  b.flash:SetAlpha(0)

  -- borders: aggro (red) and your target (white). A thin rounded line just outside the card, so it outlines the frame without
  -- covering the bars (the game's aggro art was thick and sat on the mana bar). Alpha only, so it can change in combat.
  local function border(r, g, bl, level, out)
    local f = CreateFrame("Frame", nil, b.content)
    f:SetPoint("TOPLEFT", b.content, "TOPLEFT", -out, out)
    f:SetPoint("BOTTOMRIGHT", b.content, "BOTTOMRIGHT", out, -out)
    f:SetFrameLevel(b.content:GetFrameLevel() + level)
    f.line = UI.Round(f, "OVERLAY", 0, 6, "line")
    f.line:SetColor({ r, g, bl }, 1)
    f:SetAlpha(0)
    return f
  end
  b.aggro = border(0.95, 0.2, 0.15, 6, 2)
  b.targetBorder = border(1, 1, 1, 7, 1)

  b.highlight = makeHighlight(b.content)
  b.container = CreateFrame("Frame", nil, b.content)       -- Blizzard's aura container draws here (A)
  b.container:SetAllPoints(b.clip)
  b.container:SetFrameLevel(b.content:GetFrameLevel() + 4)
  b.debuffs = {}
  for i = 1, 5 do b.debuffs[i] = makeDebuffIcon(b, i) end
  b.buffs = {}
  for i = 1, 5 do b.buffs[i] = makeDebuffIcon(b, i, true) end

  b:SetScript("OnEnter", function(self) if M.Tooltip then M.Tooltip:Show(self) end end)
  b:SetScript("OnLeave", function(self) if M.Tooltip then M.Tooltip:Hide(self) end end)
  b:SetScript("PostClick", function(self, mouse, down) M.Binds:PostClick(self, mouse, down) end)

  local clique = rawget(_G, "ClickCastFrames")
  if type(clique) == "table" then clique[b] = true end

  self.all[#self.all + 1] = b
  self.byUnit[unit] = self.byUnit[unit] or {}
  table.insert(self.byUnit[unit], b)
  return b
end

---Sizes and places the parts for a layout. Children aren't protected, but this runs with the group layout, out of combat.
function UF:ApplyLayout(b, key)
  local L = self.LAYOUTS[key] or self.LAYOUTS.standard
  b.layout = L
  b:SetSize(L.w, L.h)
  b.iconSize = L.icon
  local PAD = 2   -- the bars sit inside the soft background, which shows round them
  local showPower = L.power > 0 and self:WantsPower(b)
  b.clip:ClearAllPoints()
  b.clip:SetPoint("TOPLEFT", b.content, "TOPLEFT", PAD, -PAD)
  b.clip:SetPoint("BOTTOMRIGHT", b.content, "BOTTOMRIGHT", -PAD, showPower and (L.power + PAD + 1) or PAD)
  b.power:ClearAllPoints()
  b.power:SetPoint("BOTTOMLEFT", b.content, "BOTTOMLEFT", PAD, PAD)
  b.power:SetPoint("BOTTOMRIGHT", b.content, "BOTTOMRIGHT", -PAD, PAD)
  b.power:SetHeight(math.max(L.power, 1))
  b.power:SetShown(showPower)
  b.powerBg:SetShown(showPower)
  local mask = MEDIA .. "mask-" .. key .. (showPower and "-p" or "-n")
  for _, m in ipairs(b.masks) do m:SetTexture(mask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE") end
  if showPower then b.powerMask:SetTexture(MEDIA .. "pmask-" .. key, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE") end
  local barWidth = L.w - PAD * 2
  for _, s in ipairs({ b.incAll, b.incMine, b.absorb, b.over }) do s:SetWidth(barWidth) end
  b.overClip:ClearAllPoints()
  -- at most a quarter of a bar long, and a band a third of its height: the neighbour's health must still read round it
  b.overClip:SetPoint("LEFT", b.clip, "RIGHT", 0, 0)
  b.overClip:SetWidth(math.floor(barWidth / 4))
  local barHeight = L.h - PAD * 2 - (showPower and (L.power + 1) or 0)
  local band = math.max(5, math.floor(barHeight / 3))
  if (barHeight - band) % 2 == 1 then band = band + 1 end   -- centred on whole pixels
  b.overClip:SetHeight(band)
  b.over:SetHeight(band)
  for _, m in ipairs(b.overMasks) do
    m:SetSize(barWidth, band)
    m:SetTexture(MEDIA .. "omask-" .. key .. (showPower and "-p" or "-n"), "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
  end
  b.overClip:SetShown(M.db.overheal ~= false)
  -- the name and, under it, missing health or the status, centred on the bar
  local twoLines = key ~= "tiny"
  b.name:SetFontObject(UI.Font("bold", L.font))
  -- room either side of the name for the role icon and raid mark (PlaceIcons); the corners are the game's, for aura icons
  b.nameBox = L.w - 10 - (key ~= "tiny" and 28 or 0)
  b.name:SetWidth(b.nameBox)
  b.value:SetFontObject(UI.Font("bold", L.font - 1))
  b.status:SetFontObject(UI.Font("body", L.font - 1))
  b.name:ClearAllPoints()
  b.value:ClearAllPoints()
  b.status:ClearAllPoints()
  if twoLines then
    -- whole pixels from the bar's top: the middle of an odd-height bar is half a pixel, which blurs text
    local mid = math.floor((L.h - PAD * 2 - (showPower and (L.power + 1) or 0)) / 2)
    b.name:SetPoint("BOTTOM", b.clip, "TOP", 0, -mid)
    b.value:SetPoint("TOP", b.clip, "TOP", 0, -mid - 1)
    b.status:SetPoint("TOP", b.clip, "TOP", 0, -mid - 1)
  else
    b.name:SetPoint("CENTER", b.clip, "CENTER", 0, 0)
    b.value:SetPoint("RIGHT", b.clip, "RIGHT", -3, 0)
    b.status:SetPoint("RIGHT", b.clip, "RIGHT", -3, 0)
  end
  b.value:SetShown(twoLines)
  local mark = math.min(L.h - 12, 22)
  b.readyIcon:SetSize(mark, mark)
  b.rezIcon:SetSize(L.font + 1, L.font + 1)
  -- debuffs bottom left, your buffs bottom right: where Blizzard's container puts them too (BuffsRightDebuffsLeft)
  for i, icon in ipairs(b.debuffs) do
    icon:SetSize(L.icon, L.icon)
    icon:ClearAllPoints()
    icon:SetPoint("BOTTOMLEFT", b.clip, "BOTTOMLEFT", 2 + (i - 1) * (L.icon + 2), 2)
  end
  for i, icon in ipairs(b.buffs) do
    icon:SetSize(L.icon - 2, L.icon - 2)
    icon:ClearAllPoints()
    icon:SetPoint("BOTTOMRIGHT", b.clip, "BOTTOMRIGHT", -2 - (i - 1) * (L.icon), 2)
  end
end

-------------------------------------------------------------------------------------------
-- Updating
-------------------------------------------------------------------------------------------

function UF:Role(b)
  if b.fake then return b.fake.role end
  local role = M.Plain(UnitGroupRolesAssigned, b.unit)
  if role and role ~= "NONE" then return role end
  local name = M.Plain(UnitName, b.unit)
  return name and M.Binds:Roles()[name] or nil
end

function UF:Class(b)
  if b.fake then return b.fake.class end
  local _, class = M.Plain(UnitClass, b.unit)
  if class then b.lastClass = class end
  return class or b.lastClass
end

function UF:WantsPower(b)
  local mode = M.db.power
  if mode == "none" then return false end
  if mode == "all" then return true end
  if b.fake then return b.fake.role == "HEALER" end
  local ptype = M.Plain(UnitPowerType, b.unit)
  if ptype ~= nil and ptype ~= 0 then return false end
  local role = self:Role(b)
  if role then return role == "HEALER" end
  return HEALER_CLASSES[self:Class(b) or ""] == true
end

function UF:UpdateName(b)
  local c = M.db.nameColor == "class" and (rawget(_G, "RAID_CLASS_COLORS") or {})[self:Class(b) or ""]
  if c then b.name:SetTextColor(c.r, c.g, c.b) else b.name:SetTextColor(1, 1, 1) end
  if b.fake then b.name:SetText(b.fake.name) return end
  local ok, name = pcall(UnitName, b.unit)
  if ok then M.Set(b.name, "SetText", name) end
  self:PlaceIcons(b)
end

---The raid mark just right of the name (the role icon has its own spot, the middle of the left edge).
---A plain name is measured and cut to its box. A secret one (the game hides some units' names from add-ons, and then its
---width too) can't be measured, so it sizes itself to its text and the icons hang off its edges: no number is read.
function UF:PlaceIcons(b)
  local box = b.nameBox or 0
  local ok, w = pcall(b.name.GetStringWidth, b.name)
  local plain = ok and type(w) == "number" and not (issecretvalue and issecretvalue(w))
  b.raidIcon:ClearAllPoints()
  if plain then
    b.name:SetWidth(box)
    local half = math.floor(math.min(w, box) / 2 + 0.5)
    b.raidIcon:SetPoint("LEFT", b.name, "CENTER", half + 2, 0)
  else
    b.name:SetWidth(0)
    b.raidIcon:SetPoint("LEFT", b.name, "RIGHT", 2, 0)
  end
end

function UF:UpdateColor(b)
  local mode = M.db.color
  if mode == "gradient" and not b.fake and M.Curves.gradient then
    local ok, color = pcall(UnitHealthPercent, b.unit, true, M.Curves.gradient)
    if ok and color and not M.IsSecret(color) and color.GetRGB and M.Set(b.health, "SetStatusBarColor", color:GetRGB()) then return end
  end
  if mode == "class" or (mode == "gradient" and b.fake) then
    local c = (rawget(_G, "RAID_CLASS_COLORS") or {})[self:Class(b) or ""]
    if c then b.health:SetStatusBarColor(c.r * 0.8, c.g * 0.8, c.b * 0.8) return end
  end
  b.health:SetStatusBarColor(M.GREEN[1], M.GREEN[2], M.GREEN[3])
end

function UF:UpdateHealth(b)
  local unit = b.unit
  if b.fake then
    local f = b.fake
    b.health:SetMinMaxValues(0, 100) b.health:SetValue(f.dead and 0 or f.hp)
    for _, s in ipairs({ b.incAll, b.incMine, b.absorb, b.over }) do s:SetMinMaxValues(0, 100) end
    b.incAll:SetValue(f.inc or 0) b.incMine:SetValue(f.incMine or 0) b.absorb:SetValue(f.absorb or 0)
    b.over:SetValue(f.dead and 0 or (f.inc or 0))
    b.flash:SetAlpha(M.db.lowHealth and not f.dead and f.hp < 25 and 1 or 0)
    if M.db.text == "none" or f.dead then b.value:SetText("")
    elseif M.db.text == "current" then b.value:SetFormattedText("%d", f.hp * 45)
    elseif f.hp >= 100 then b.value:SetText("")
    elseif M.db.text == "percent" then b.value:SetFormattedText("%d%%", f.hp)
    else b.value:SetFormattedText("-%d", (100 - f.hp) * 45) end
    b.value:SetAlpha(1)
    self:UpdateColor(b)
    return
  end
  local okH, hp = pcall(UnitHealth, unit)
  local okM, mx = pcall(UnitHealthMax, unit)
  if okH and okM then
    for _, s in ipairs({ b.health, b.incAll, b.incMine, b.absorb, b.over }) do M.Set(s, "SetMinMaxValues", 0, mx) end
    M.Set(b.health, "SetValue", hp)
  end
  if b.dead or b.offline then
    b.health:SetValue(0)
    b.value:SetText("")
    b.flash:SetAlpha(0)
  else
    self:UpdateText(b)
    if M.db.lowHealth and M.Curves.lowHealth then
      local ok, a = pcall(UnitHealthPercent, unit, true, M.Curves.lowHealth)
      if not (ok and M.Set(b.flash, "SetAlpha", a)) then b.flash:SetAlpha(0) end
    else
      b.flash:SetAlpha(0)
    end
  end
  self:UpdateColor(b)
end

---A health number on a FontString: in full (1339) unless "Short numbers" is on (1.3K). The value may be secret; the client
---formats it without our reading it. If full formatting is refused, the short form stands in.
local function writeNumber(fs, prefix, v)
  if not M.db.shortNumbers and M.Set(fs, "SetFormattedText", prefix .. "%d", v) then return end
  local ok, short = pcall(AbbreviateNumbers, v)
  M.Set(fs, "SetFormattedText", prefix .. "%s", ok and short or v)
end

function UF:UpdateText(b)
  local unit, mode = b.unit, M.db.text
  if mode == "none" then b.value:SetText("") return end
  if mode == "current" then
    local ok, hp = pcall(UnitHealth, unit)
    if not ok then b.value:SetText("") return end
    writeNumber(b.value, "", hp)
    b.value:SetAlpha(1)
    return
  end
  if mode == "percent" and M.Curves.percent then
    local ok, p = pcall(UnitHealthPercent, unit, true, M.Curves.percent)
    if ok then M.Set(b.value, "SetFormattedText", "%.0f%%", p) end
    b.value:SetAlpha(1)
    return
  end
  local ok, missing = pcall(UnitHealthMissing, unit, true)
  if not ok then b.value:SetText("") return end
  writeNumber(b.value, "-", missing)
  if not M.IsSecret(missing) then
    b.value:SetAlpha((missing or 0) > 0 and 1 or 0)
  elseif M.Curves.missingAlpha then
    local okP, a = pcall(UnitHealthPercent, unit, true, M.Curves.missingAlpha)
    if not (okP and M.Set(b.value, "SetAlpha", a)) then b.value:SetAlpha(1) end
  end
end

function UF:UpdatePrediction(b)
  if b.fake then return end
  local unit = b.unit
  local function value(bar, fn, ...)
    local ok, v = pcall(fn, ...)
    if not ok or v == nil then bar:SetValue(0) return end
    if not M.Set(bar, "SetValue", v) then bar:SetValue(0) end
  end
  if b.dead or b.offline then
    b.incAll:SetValue(0) b.incMine:SetValue(0) b.absorb:SetValue(0) b.over:SetValue(0)
    return
  end
  value(b.incAll, UnitGetIncomingHeals, unit)
  value(b.over, UnitGetIncomingHeals, unit)
  value(b.incMine, UnitGetIncomingHeals, unit, "player")
  value(b.absorb, UnitGetTotalAbsorbs, unit)
end

function UF:UpdatePower(b)
  if not b.power:IsShown() then return end
  if b.fake then b.power:SetMinMaxValues(0, 100) b.power:SetValue(b.fake.mana or 70) return end
  local unit = b.unit
  local okM, mx = pcall(UnitPowerMax, unit)
  local okP, p = pcall(UnitPower, unit)
  if okM and okP then
    M.Set(b.power, "SetMinMaxValues", 0, mx)
    M.Set(b.power, "SetValue", p)
  end
  local _, token = M.Plain(UnitPowerType, unit)
  local c = UF.POWER_COLORS[token or "MANA"] or UF.POWER_COLORS.MANA
  b.power:SetStatusBarColor(c[1], c[2], c[3])
end

-------------------------------------------------------------------------------------------
-- Resurrections: on the way, and landed but not yet accepted
-------------------------------------------------------------------------------------------

-- The game says only that a resurrection is being cast on someone (UnitHasIncomingResurrection), not that one landed and
-- waits for them to accept it. It's read from what happens when the cast ends: the "on the way" flag drops just as someone
-- in the group finishes a cast, and the person is still dead. An interrupted cast ends without a finished cast, so it
-- doesn't count. Other people's spell ids are secret here, so the timing is all there is to go on.
UF.REZ_WAIT = 60     -- seconds an offer stays open
UF.rez = { casting = {}, waiting = {}, lastCast = -100 }

local function rezKey(unit)
  return M.Plain(UnitGUID, unit) or unit
end

---"incoming" (being cast), "waiting" (landed, not accepted yet) or nil.
function UF:RezState(b)
  if b.fake then return b.fake.dead and b.fake.rez or nil end
  if not b.dead or b.offline then return nil end
  if M.Plain(UnitHasIncomingResurrection, b.unit) then return "incoming" end
  local t = self.rez.waiting[rezKey(b.unit)]
  if t and GetTime() < t then return "waiting" end
  return nil
end

function UF:RezChanged(unit)
  local r, key = self.rez, rezKey(unit)
  if M.Plain(UnitHasIncomingResurrection, unit) then r.casting[key] = true return end
  if not r.casting[key] then return end
  r.casting[key] = nil
  local dropped = GetTime()
  -- which comes first, the flag or the finished cast, isn't promised: look a moment later, at both sides of the drop
  C_Timer.After(0.3, function()
    if r.lastCast >= dropped - 0.5 and M.Plain(UnitIsDeadOrGhost, unit) == true then
      r.waiting[key] = GetTime() + self.REZ_WAIT
      C_Timer.After(self.REZ_WAIT + 0.1, function() self:UpdateUnitAll(unit) end)
    end
    self:UpdateUnitAll(unit)
  end)
end

---Someone in the group finished a cast (any spell: the id is secret for others).
function UF:CastFinished(unit)
  if type(unit) ~= "string" or M.IsSecret(unit) then return end
  if unit == "player" or unit:find("^party%d") or unit:find("^raid%d") then self.rez.lastCast = GetTime() end
end

function UF:UpdateStatus(b)
  local text, rez
  if b.fake then
    b.dead, b.offline = b.fake.dead, false
    rez = self:RezState(b)
    text = b.fake.dead and "Dead" or nil
  else
    local unit = b.unit
    b.offline = M.Plain(UnitIsConnected, unit) == false
    b.dead = M.Plain(UnitIsDeadOrGhost, unit) == true and M.Plain(UnitIsFeignDeath, unit) ~= true
    if b.offline then text = "Offline"
    elseif b.dead then
      rez = self:RezState(b)
      text = M.Plain(UnitIsGhost, unit) and "Ghost" or "Dead"
    else
      self.rez.waiting[rezKey(unit)] = nil   -- back on their feet: the offer is spent
    end
  end
  if rez == "incoming" then text = "Resurrecting" elseif rez == "waiting" then text = "Resurrected" end
  b.status:SetText(text or "")
  -- landed and waiting is the one to notice (don't rez them again): green, the icon solid; on the way, faded
  if rez == "waiting" then b.status:SetTextColor(0.55, 0.92, 0.55) else b.status:SetTextColor(0.72, 0.72, 0.74) end
  if rez and b.rezIcon:SetAtlas("RaidFrame-Icon-Rez") ~= false then
    b.rezIcon:SetAlpha(rez == "waiting" and 1 or 0.55)
    b.rezIcon:Show()
  else
    b.rezIcon:Hide()
  end
  b.health:SetAlpha(b.offline and 0.4 or 1)
end

-------------------------------------------------------------------------------------------
-- Ready checks
-------------------------------------------------------------------------------------------

local READY_ATLAS = { ready = "UI-LFG-ReadyMark-Raid", notready = "UI-LFG-DeclineMark-Raid", waiting = "UI-LFG-PendingMark-Raid" }
UF.READY_HOLD = 11   -- seconds the answers stay up after the check ends, as on the game's raid frames
UF.ready = { active = false, holdUntil = nil }

function UF:UpdateReady(b)
  local r, status = self.ready, nil
  if b.fake then status = b.fake.ready
  elseif r.active then status = M.Plain(GetReadyCheckStatus, b.unit)
  elseif r.holdUntil and GetTime() < r.holdUntil then status = b.readyStatus
  end
  b.readyStatus = status
  local atlas = status and READY_ATLAS[status]
  if atlas and b.readyIcon:SetAtlas(atlas) ~= false then b.readyIcon:Show() else b.readyIcon:Hide() end
end

function UF:UpdateReadyAll()
  for _, b in ipairs(self.all) do if b:IsShown() or b.fake then self:UpdateReady(b) end end
end

function UF:ReadyCheckStarted()
  self.ready.active, self.ready.holdUntil = true, nil
  self:UpdateReadyAll()
end

---The check is over: no answer counts as not ready, and the answers stay up a few seconds, then go.
function UF:ReadyCheckFinished()
  local r = self.ready
  r.active, r.holdUntil = false, GetTime() + self.READY_HOLD
  for _, b in ipairs(self.all) do
    if b.readyStatus == "waiting" then b.readyStatus = "notready" end
  end
  self:UpdateReadyAll()
  C_Timer.After(self.READY_HOLD + 0.05, function()
    if not r.active and r.holdUntil and GetTime() >= r.holdUntil then r.holdUntil = nil self:UpdateReadyAll() end
  end)
end

function UF:UpdateRole(b)
  local role = self:Role(b)
  local atlas = role and ROLE_ATLAS[role]
  local tiny = b.layout and b.layout.h < 30
  if atlas and not tiny and b.role:SetAtlas(atlas) ~= false then b.role:Show() else b.role:Hide() end
  b.roleBg:SetShown(b.role:IsShown())
end

function UF:UpdateRaidIcon(b)
  local index = not b.fake and M.Plain(GetRaidTargetIndex, b.unit) or nil
  if index and SetRaidTargetIconTexture then SetRaidTargetIconTexture(b.raidIcon, index) b.raidIcon:Show()
  else b.raidIcon:Hide() end
end

function UF:UpdateTarget(b)
  if b.fake or b.unit == "target" then b.targetBorder:SetAlpha(0) return end
  local ok, same = pcall(UnitIsUnit, b.unit, "target")
  if not ok then b.targetBorder:SetAlpha(0)
  elseif M.IsSecret(same) then
    if not M.Set(b.targetBorder, "SetAlphaFromBoolean", same, 1, 0) then b.targetBorder:SetAlpha(0) end
  else b.targetBorder:SetAlpha(same and 1 or 0) end
end

function UF:UpdateAggro(b)
  if not M.db.aggro or b.fake then b.aggro:SetAlpha(b.fake and b.fake.aggro and M.db.aggro and 1 or 0) return end
  local status = M.Plain(UnitThreatSituation, b.unit)
  b.aggro:SetAlpha(status and status >= 2 and 1 or 0)
end

---A friendly spell you've bound and know, to measure range with (the first of Left, Right, Middle without modifiers).
function UF:RangeSpell()
  if self.rangeSpell ~= nil then return self.rangeSpell or nil end
  self.rangeSpell = false
  for _, mod in ipairs({ "none", "shift", "ctrl" }) do
    for _, btn in ipairs({ "Left", "Right", "Middle" }) do
      local a = M.Binds.Parse(M.Binds:Get("friendly", mod, btn))
      if a and a.isSpell and M.Knows(a.spell) then self.rangeSpell = (a.spell:gsub("%s*%(.-%)%s*$", "")) return self.rangeSpell end
    end
  end
  return nil
end

function UF:UpdateRange(b)
  if not M.db.range or b.fake or b.unit == "player" or b.unit == "target" or b.unit == "focus" then
    b.content:SetAlpha(b.fake and b.fake.far and M.db.range and M.db.rangeAlpha or 1)
    return
  end
  -- first: can one of your bound heals reach them? (IsSpellInRange isn't marked secret, and answers true, false or nil)
  local spell = self:RangeSpell()
  if spell then
    local near = M.Plain(M.Fn("C_Spell", "IsSpellInRange"), spell, b.unit)
    if near == true or near == false then b.content:SetAlpha(near and 1 or M.db.rangeAlpha) return end
  end
  -- then the group range check; "not checked" means the client couldn't tell, which isn't "out of range"
  local ok, inRange, checked = pcall(UnitInRange, b.unit)
  if not ok then b.content:SetAlpha(1) return end
  if M.IsSecret(inRange) then
    if not M.Set(b.content, "SetAlphaFromBoolean", inRange, 1, M.db.rangeAlpha) then b.content:SetAlpha(1) end
  elseif checked == false then
    b.content:SetAlpha(1)
  else
    b.content:SetAlpha(inRange and 1 or M.db.rangeAlpha)
  end
end

function UF:UpdateAuras(b)
  if b.dead or b.offline then b.highlight:Hide() end
  M.Auras:UpdateUnit(b)
end

---Everything about one frame.
function UF:Update(b)
  if not b:IsShown() and not b.fake then return end
  if not b.fake and not UnitExists(b.unit) then return end
  self:UpdateStatus(b)
  self:UpdateName(b)
  self:UpdateHealth(b)
  self:UpdatePrediction(b)
  self:UpdatePower(b)
  self:UpdateRole(b)
  self:UpdateRaidIcon(b)
  self:UpdateReady(b)
  self:UpdateTarget(b)
  self:UpdateAggro(b)
  self:UpdateRange(b)
  self:UpdateAuras(b)
end

-------------------------------------------------------------------------------------------
-- Events: one shared handler, routed by unit token
-------------------------------------------------------------------------------------------

local function each(unit, fn)
  local list = UF.byUnit[unit]
  if not list then return end
  for _, b in ipairs(list) do
    if (b:IsShown() or b.fake) and not b.fake then fn(b) end
  end
end

local UNIT_EVENTS = {
  -- status first: a health change is often someone dying or coming back, and a stale "dead" would keep the bar empty
  UNIT_HEALTH = function(b) UF:UpdateStatus(b) UF:UpdateHealth(b) UF:UpdatePrediction(b) end,
  UNIT_MAXHEALTH = function(b) UF:UpdateHealth(b) UF:UpdatePrediction(b) end,
  UNIT_HEAL_PREDICTION = function(b) UF:UpdatePrediction(b) end,
  UNIT_ABSORB_AMOUNT_CHANGED = function(b) UF:UpdatePrediction(b) end,
  UNIT_POWER_UPDATE = function(b) UF:UpdatePower(b) end,
  UNIT_MAXPOWER = function(b) UF:UpdatePower(b) end,
  UNIT_DISPLAYPOWER = function(b) UF:UpdatePower(b) end,
  UNIT_AURA = function(b) UF:UpdateAuras(b) end,
  UNIT_THREAT_SITUATION_UPDATE = function(b) UF:UpdateAggro(b) end,
  UNIT_NAME_UPDATE = function(b) UF:Update(b) end,
  UNIT_CONNECTION = function(b) UF:Update(b) end,
  UNIT_FLAGS = function(b) UF:UpdateStatus(b) UF:UpdateHealth(b) end,
  UNIT_PHASE = function(b) UF:Update(b) end,
  INCOMING_RESURRECT_CHANGED = function(b) UF:UpdateStatus(b) end,
}

function UF:RegisterEvents()
  for event, fn in pairs(UNIT_EVENTS) do
    Core:On(event, UF, function(_, unit)
      if not unit then return end
      if event == "INCOMING_RESURRECT_CHANGED" then UF:RezChanged(unit) end
      each(unit, fn)
    end)
  end
  Core:On("UNIT_SPELLCAST_SUCCEEDED", UF, function(_, unit) UF:CastFinished(unit) end)
  Core:On("READY_CHECK", UF, function() UF:ReadyCheckStarted() end)
  -- the answering unit can be a raid token while your frame for them is "player": cheap enough to look at every frame
  Core:On("READY_CHECK_CONFIRM", UF, function() UF:UpdateReadyAll() end)
  Core:On("READY_CHECK_FINISHED", UF, function() UF:ReadyCheckFinished() end)
  -- your own death and return: dying, releasing, being resurrected, reaching your body as a ghost
  for _, event in ipairs({ "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST" }) do
    Core:On(event, UF, function() UF:UpdateUnitAll("player") end)
  end
  Core:On("UNIT_PET", UF, function() UF:UpdateUnitAll("pet") for i = 1, 4 do UF:UpdateUnitAll("partypet" .. i) end end)
  Core:On("PLAYER_TARGET_CHANGED", UF, function()
    UF:UpdateUnitAll("target")
    for _, b in ipairs(UF.all) do if b:IsShown() then UF:UpdateTarget(b) end end
  end)
  Core:On("PLAYER_FOCUS_CHANGED", UF, function() UF:UpdateUnitAll("focus") end)
  Core:On("RAID_TARGET_UPDATE", UF, function() for _, b in ipairs(UF.all) do UF:UpdateRaidIcon(b) end end)
  if C_Timer and C_Timer.NewTicker then
    C_Timer.NewTicker(0.25, function() for _, b in ipairs(UF.all) do if b:IsShown() then UF:UpdateRange(b) end end end)
    -- heal predictions and absorbs are secret even out of combat, so Mercy can't check them: read them again twice a second, so
    -- a missed "heal landed" update can't leave a stale bar behind
    C_Timer.NewTicker(0.5, function() for _, b in ipairs(UF.all) do if b:IsShown() and not b.fake then UF:UpdatePrediction(b) end end end)
  end
end

function UF:UpdateUnitAll(unit)
  local list = self.byUnit[unit]
  if not list then return end
  for _, b in ipairs(list) do self:Update(b) end
end
