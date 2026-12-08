-- The groups: party, raid, tanks, pets, target and focus. Each is a secure frame holding fixed unit buttons.
--
-- Which group shows is a state driver ([group:raid] show; hide), which the game runs securely, in combat too.
-- Which button sits where (sorting, raid groups, tanks) is decided out of combat. In combat, when the game's unit
-- watch shows or hides a button (someone joins or leaves), a secure snippet closes the gap: the buttons keep the
-- out-of-combat order, shown ones packed up in each column. The full sort runs again when combat ends.

local Core = NorgannonCore
local M = Mercy
if M.disabled then return end
local UI = Core.UI

local Groups = {}
M.Groups = Groups
Groups.frames = {}
Groups.buttons = {}

local GAP = 3
local MAX_TANKS = 4

local function range(prefix, from, to)
  local t = {}
  for i = from, to do t[#t + 1] = prefix .. i end
  return t
end

Groups.DEFS = {
  party = { label = "Party", units = { "player", "party1", "party2", "party3", "party4" } },
  raid = { label = "Raid", units = range("raid", 1, 40), raid = true },
  tanks = { label = "Tanks", units = {}, slots = MAX_TANKS, raid = true },
  pets = { label = "Pets", units = { "pet", "partypet1", "partypet2", "partypet3", "partypet4" } },
  target = { label = "Target", units = { "target" } },
  focus = { label = "Focus", units = { "focus" } },
}
Groups.ORDER = { "party", "raid", "tanks", "pets", "target", "focus" }

function Groups:Driver(key)
  if key == "raid" or key == "tanks" then return "[group:raid] show; hide" end
  if key == "party" then return M.db.soloParty and "[group:raid] hide; show" or "[group:raid] hide; [group:party] show; hide" end
  if key == "pets" then return "[group:raid] hide; [group:party] show; hide" end
  -- a healer's target and focus frames are for people you heal: shown only for friendly units (the game decides, in combat too)
  if M.db.friendlyOnly and (key == "target" or key == "focus") then return "[@" .. key .. ",help] show; hide" end
  return "show"
end

---Restricted code, run by the game on a button's OnShow and OnHide (in combat too). It reads the slot order and cell
---size Groups:Arrange left on the group and packs the shown buttons up, column by column.
Groups.RELAYOUT = [[
  local g = owner or self:GetParent()
  if not g then return end
  local n = g:GetAttribute("mercy-n") or 0
  local w = g:GetAttribute("mercy-w") or 0
  local h = g:GetAttribute("mercy-h") or 0
  local gap = g:GetAttribute("mercy-gap") or 0
  local rows = newtable()
  for i = 1, n do
    local b = g:GetFrameRef("mercy-slot" .. i)
    if b and b:IsShown() then
      local col = b:GetAttribute("mercy-col") or 0
      local r = rows[col] or 0
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", g, "TOPLEFT", col * (w + gap), -r * (h + gap))
      b:SetAttribute("mercy-row", r)
      rows[col] = r + 1
    end
  end
]]

function Groups:Buttons()
  return self.buttons
end

-------------------------------------------------------------------------------------------
-- Building (out of combat)
-------------------------------------------------------------------------------------------

local ACCENT = UI.Accent("mercy")
local WHITE = { 1, 1, 1 }
local PANEL_RADIUS = 10   -- the suite windows' corners
local PANEL_WASH = .08    -- how strongly the accent washes a panel's top: a window's .16 cost the names contrast over snow

---The panel behind a group, in the suite's materials. It can be see-through, so its stone isn't tinted, and its shadow
---is only what falls outside it.
local function dressPanel(panel)
  panel.shadow = UI.ShadowRing(panel, -8)
  panel.fill = UI.Round(panel, "BACKGROUND", -7, PANEL_RADIUS)
  panel.wash = UI.Wash(panel, "BACKGROUND", -6, PANEL_RADIUS, 30)   -- 40 px in all: shorter than any panel
  panel.sheen = UI.Sheen(panel, "BACKGROUND", -5)
end

---All of it at one opacity (the group's setting).
local function paintPanel(panel, alpha)
  if panel.painted == alpha then return end   -- FitPanel runs whenever someone shows or hides
  panel.painted = alpha
  panel.shadow:SetColor(WHITE, alpha)
  panel.fill:SetColor(UI.C.stone, alpha)
  panel.wash:SetColor(ACCENT, PANEL_WASH * alpha)
  panel.sheen:SetColor(WHITE, alpha)
end

local function makeLabel(g, key)
  local label = CreateFrame("Button", nil, g)
  label:SetHeight(16)
  label:SetPoint("BOTTOMLEFT", g, "TOPLEFT", 0, 3)
  label:SetPoint("BOTTOMRIGHT", g, "TOPRIGHT", 0, 3)
  label.text = label:CreateFontString(nil, "OVERLAY")
  label.text:SetFontObject(UI.Font("title", 13))
  label.text:SetPoint("LEFT", 2, 0)
  local c = UI.AccentText("mercy")
  label.text:SetTextColor(c[1], c[2], c[3])
  label.text:SetText(Groups.DEFS[key].label)
  label:RegisterForDrag("LeftButton")
  label:SetScript("OnDragStart", function()
    if M.InCombat() or not Groups:CanDrag() then return end
    g.moving = true
    g:StartMoving()
  end)
  -- A drag let go after combat began can't stop the secure frame now: it finishes when combat ends
  local function stopMoving()
    if not g.moving then return end
    if M.InCombat() then return Core:AfterCombat(stopMoving) end
    g.moving = nil
    g:StopMovingOrSizing()
    Groups:KeepOnScreen(g, true)
  end
  label:SetScript("OnDragStop", stopMoving)
  label:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(Groups.DEFS[key].label, 1, 1, 1)
    GameTooltip:AddLine("Drag to move. /mercy lock when you're done.", 0.66, 0.63, 0.54)
    GameTooltip:Show()
  end)
  label:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return label
end

function Groups:BuildGroup(key)
  if self.frames[key] then return self.frames[key] end
  local def = self.DEFS[key]
  local g = CreateFrame("Frame", "MercyGroup_" .. key, UIParent, "SecureHandlerStateTemplate")
  g.key = key
  g:SetMovable(true)
  -- not the game's clamp: on some screens it stopped the raid group halfway down while dragging. KeepOnScreen does it.
  g:SetClampedToScreen(false)
  g:SetSize(10, 10)
  -- a soft rounded panel behind the group, with its label inside the top, like HealersMate's
  g.panel = CreateFrame("Frame", nil, g)
  g.panel:SetPoint("TOPLEFT", g, "TOPLEFT", -6, 22)
  g.panel:SetSize(10, 10)   -- Groups:FitPanel sizes it to the frames showing
  g.panel:SetFrameLevel(math.max(g:GetFrameLevel() - 1, 0))
  dressPanel(g.panel)
  paintPanel(g.panel, 0.88)
  g.label = makeLabel(g, key)
  -- how many need a dispel (in combat too) and your buffs (out of combat), on the label's right
  -- in a strip along the panel's bottom, so the group's name has the top to itself
  g.summary = g.panel:CreateFontString(nil, "OVERLAY")
  g.summary:SetFontObject(UI.Font("body", 11))
  g.summary:SetPoint("BOTTOMLEFT", g.panel, "BOTTOMLEFT", 8, 6)
  g.summary:SetPoint("BOTTOMRIGHT", g.panel, "BOTTOMRIGHT", -26, 6)
  g.summary:SetJustifyH("LEFT")
  if g.summary.SetWordWrap then g.summary:SetWordWrap(false) end
  if key == "party" or key == "raid" then
    -- paladins (and leaders, to hand blessings out): the Blessings window, from the strip
    g.blessButton = CreateFrame("Button", nil, g.panel)
    g.blessButton:SetSize(16, 16)
    g.blessButton:SetPoint("BOTTOMRIGHT", g.panel, "BOTTOMRIGHT", -28, 5)
    g.blessButton.icon = g.blessButton:CreateTexture(nil, "ARTWORK")
    g.blessButton.icon:SetAllPoints()
    g.blessButton.icon:SetTexture(135995)   -- Blessing of Kings
    g.blessButton.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    g.blessButton:SetScript("OnClick", function() M.BlessWindow:Toggle() end)
    g.blessButton:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:AddLine("Blessings", 1, 1, 1)
      GameTooltip:AddLine("Which paladin blesses whom with what. /mercy bless", 0.66, 0.63, 0.54)
      GameTooltip:Show()
    end)
    g.blessButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
    g.blessButton:Hide()
  end
  g.buttons = {}
  local units = def.units
  if def.slots then units = {} for i = 1, def.slots do units[i] = "raid" .. i end end
  for i, unit in ipairs(units) do
    local b = M.UF:Create(g, unit, "MercyUnit_" .. key .. i)
    b.group = key
    -- someone joining or leaving in combat: the game runs RELAYOUT, so no gap opens and no frame lands on another
    if #units > 1 and SecureHandlerWrapScript then
      SecureHandlerWrapScript(b, "OnShow", g, self.RELAYOUT)
      SecureHandlerWrapScript(b, "OnHide", g, self.RELAYOUT)
    end
    -- the panel follows who's there: it isn't protected, so it can resize in combat when the game shows or hides a frame
    -- the game shows a frame when its unit appears, which can be after our last full redraw (at login most of all): draw it then
    b:HookScript("OnShow", function(self)
      Groups:FitPanelSoon(g)
      Core:NextFrame(function() if self:IsShown() then M.UF:Update(self) end end, "mercy-show-" .. (self:GetName() or tostring(i)))
    end)
    b:HookScript("OnHide", function() Groups:FitPanelSoon(g) end)
    g.buttons[i] = b
    self.buttons[#self.buttons + 1] = b
    if def.slots then
      -- a tank slot has no unit until AssignTanks gives it one
      b.slot = true
      local list = M.UF.byUnit[unit]
      for j = #list, 1, -1 do if list[j] == b then table.remove(list, j) end end
      b:SetAttribute("unit", nil)
      b.unit = "none"
      b:Hide()
    else
      RegisterUnitWatch(b)
    end
  end
  self.frames[key] = g
  return g
end

function Groups:Build()
  if self.built or M.InCombat() then return end
  M.UF:RegisterEvents()
  for _, key in ipairs(self.ORDER) do
    if M:Group(key).on then self:BuildGroup(key) end
  end
  self.built = true
  self:Attach()
  Core:On("GROUP_ROSTER_UPDATE", Groups, function() Groups:RosterChanged() end)
  -- you changed a key: the party keys follow it (after combat)
  Core:On("UPDATE_BINDINGS", Groups, function() Core:AfterCombat(function() Groups:BindPartyKeys() end, "mercy-party-keys") end)
  Core:On("PLAYER_ROLES_ASSIGNED", Groups, function() Groups:RosterChanged() end)
  Core:On("PLAYER_ENTERING_WORLD", Groups, function() Groups:RosterChanged() end)
  Core:On("PLAYER_REGEN_ENABLED", Groups, function() Groups:UpdateAll() end)
  if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(0.5, function() Groups:UpdateSummaries() end) end
end

---Blizzard's aura container for each button with a fixed unit (tank slots get theirs when they're assigned).
function Groups:Attach()
  for _, b in ipairs(self.buttons) do
    if not b.slot then M.Auras:Attach(b) end
  end
end

-------------------------------------------------------------------------------------------
-- Layout (out of combat)
-------------------------------------------------------------------------------------------

local ROLE_ORDER = { TANK = 1, HEALER = 2, DAMAGER = 3 }

local function sortKey(b)
  local mode = M.db.partySort
  if mode == "none" then return "" end
  if mode == "class" then return (M.UF:Class(b) or "~") .. (M.Plain(UnitName, b.unit) or "") end
  if mode == "name" then return M.Plain(UnitName, b.unit) or "~" end
  return tostring(ROLE_ORDER[M.UF:Role(b) or ""] or 4) .. (M.Plain(UnitName, b.unit) or "")
end

---The order buttons stand in: existing units first, sorted; the rest after (their unit watch hides them).
function Groups:Ordered(g)
  local list, keys, present, index = {}, {}, {}, {}
  for i, b in ipairs(g.buttons) do
    list[i] = b
    index[b] = i
    present[b] = b.fake ~= nil or (b.unit ~= "none" and M.Plain(UnitExists, b.unit) == true)
    keys[b] = present[b] and sortKey(b) or "~"
  end
  if g.key ~= "party" and g.key ~= "pets" then
    table.sort(list, function(a, c)
      if present[a] ~= present[c] then return present[a] end
      return index[a] < index[c]
    end)
    return list
  end
  table.sort(list, function(a, c)
    if present[a] ~= present[c] then return present[a] end
    -- ties (and "Party order", where every key is the same) keep the game's order: you, then party1 to party4, as F1 to F5
    -- target them. Lua's sort isn't stable, so without this the order came out scrambled.
    if keys[a] ~= keys[c] then return keys[a] < keys[c] end
    return index[a] < index[c]
  end)
  return list
end

local function place(g, b, col, row, L)
  b.col, b.row = col, row
  b:SetAttribute("mercy-col", col)
  b:SetAttribute("mercy-row", row)
  b:ClearAllPoints()
  b:SetPoint("TOPLEFT", g, "TOPLEFT", col * (L.w + GAP), -row * (L.h + GAP))
end

---Leaves the order and cell size on the group for RELAYOUT: slots in column order, then row.
function Groups:Arrange(g, L)
  if not g.SetFrameRef then return end
  local list = {}
  for i, b in ipairs(g.buttons) do list[i] = b end
  table.sort(list, function(a, c)
    if a.col ~= c.col then return (a.col or 0) < (c.col or 0) end
    return (a.row or 0) < (c.row or 0)
  end)
  for i, b in ipairs(list) do g:SetFrameRef("mercy-slot" .. i, b) end
  g:SetAttribute("mercy-n", #list)
  g:SetAttribute("mercy-w", L.w)
  g:SetAttribute("mercy-h", L.h)
  g:SetAttribute("mercy-gap", GAP)
end

---Pulls a group back on screen with its panel and the name you drag it by (the name sits above the frames, the dispel
---strip below). Placed by its top left corner, so a group that grows (more people, a bigger layout) grows down and right.
---save: remember the spot (after a drag), not just show it there. Out of combat: the group is protected.
function Groups:KeepOnScreen(g, save)
  if M.InCombat() then return end
  local left, top, w, h = g:GetLeft(), g:GetTop(), g:GetWidth(), g:GetHeight()
  local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
  if not (left and top and w and h and sw and sh) then return end
  -- the rows showing, not every slot: a raid of ten kept room for forty and couldn't come down the screen
  h = math.min(h, g.shownH or h)
  local strip = (g.key == "party" or g.key == "raid") and 20 or 0
  local LEFT, RIGHT, TOP, BOTTOM = 6, 6, 22, 6 + strip
  -- too big for the screen: the left edge and the name win, they're what you need to reach
  local x = math.max(math.min(left, sw - w - RIGHT), LEFT)
  local y = math.min(math.max(top, h + BOTTOM), sh - TOP)
  if x ~= left or y ~= top or save then
    g:ClearAllPoints()
    g:SetPoint("TOPLEFT", UIParent, "TOPLEFT", x, y - sh)
  end
  if save then
    local saved = M:Group(g.key)
    saved.point, saved.x, saved.y = "TOPLEFT", x, y - sh
  end
end

function Groups:LayoutGroup(g)
  local key = g.key
  local layoutKey = (key == "raid" or key == "tanks") and M.db.raidLayout or M.db.layout
  for _, b in ipairs(g.buttons) do M.UF:ApplyLayout(b, layoutKey) end
  local L = M.UF.LAYOUTS[layoutKey] or M.UF.LAYOUTS.standard
  local cols, rows = 1, #g.buttons
  if key == "raid" then
    local columns, counts, spare = {}, {}, {}
    local byGroup = M.db.raidBy == "group"
    local function put(b, sub)
      counts[sub] = (counts[sub] or 0) + 1
      columns[b] = { sub - 1, counts[sub] - 1 }
    end
    for i, b in ipairs(g.buttons) do
      if b.fake then put(b, b.fake.subgroup or math.ceil(i / 5))
      elseif byGroup then
        local _, _, s = M.Plain(GetRaidRosterInfo, i)
        if s then put(b, s) else spare[#spare + 1] = i end
      else
        put(b, math.ceil(i / 5))
      end
    end
    -- by group, the empty slots after the people: each in a group with room, so no column runs past five
    for _, i in ipairs(spare) do
      local sub = math.ceil(i / 5)
      if (counts[sub] or 0) >= 5 then
        for s = 1, 8 do if (counts[s] or 0) < 5 then sub = s break end end
      end
      put(g.buttons[i], sub)
    end
    cols, rows = 1, 1
    for _, pos in pairs(columns) do
      cols = math.max(cols, pos[1] + 1)
      rows = math.max(rows, pos[2] + 1)
    end
    for b, pos in pairs(columns) do place(g, b, pos[1], pos[2], L) end
  else
    for i, b in ipairs(self:Ordered(g)) do place(g, b, 0, i - 1, L) end
    rows = (key == "target" or key == "focus") and 1 or #g.buttons
  end
  g:SetSize(math.max(cols * (L.w + GAP) - GAP, 10), math.max(rows * (L.h + GAP) - GAP, 10))
  g.cell = L
  self:Arrange(g, L)
  self:FitPanel(g)
end

---Who the tanks are: the game's tank role, your own role marks, then main tanks.
function Groups:TankUnits()
  local out = {}
  if not IsInRaid or not IsInRaid() then return out end
  for i = 1, 40 do
    local unit = "raid" .. i
    if M.Plain(UnitExists, unit) then
      local role = M.Plain(UnitGroupRolesAssigned, unit)
      local name = M.Plain(UnitName, unit)
      local _, _, _, _, _, _, _, _, _, raidRole = M.Plain(GetRaidRosterInfo, i)
      if role == "TANK" or (name and M.Binds:Roles()[name] == "TANK") or raidRole == "MAINTANK" then
        out[#out + 1] = unit
        if #out >= MAX_TANKS then break end
      end
    end
  end
  return out
end

function Groups:AssignTanks(g)
  local units = self:TankUnits()
  for i, b in ipairs(g.buttons) do
    if b.fake then break end
    local unit = units[i]
    if unit ~= (b.unit ~= "none" and b.unit or nil) then
      if b.anchorID then
        pcall(C_UnitAuras.RemovePrivateAuraAnchor, b.anchorID)
        b.anchorID, b.anchorTried = nil, nil
      end
      local old = M.UF.byUnit[b.unit]
      if old then for j = #old, 1, -1 do if old[j] == b then table.remove(old, j) end end end
      if unit then
        b.unit = unit
        b:SetAttribute("unit", unit)
        M.UF.byUnit[unit] = M.UF.byUnit[unit] or {}
        table.insert(M.UF.byUnit[unit], b)
        RegisterUnitWatch(b)
        M.Binds:Apply(b)
        M.Auras:Attach(b)
      else
        UnregisterUnitWatch(b)
        b.unit = "none"
        b:SetAttribute("unit", nil)
        b:Hide()
      end
    end
  end
end

function Groups:Layout()
  Core:AfterCombat(function()
    if not self.built then return end
    for _, key in ipairs(self.ORDER) do
      local on = M:Group(key).on
      if on and not self.frames[key] then
        self:BuildGroup(key)
        self:Attach()
        M.Binds:ApplyAll()
      end
      local g = self.frames[key]
      if g then
        if key == "tanks" and not (M.Test and M.Test.active) then self:AssignTanks(g) end
        self:LayoutGroup(g)
        local saved = M:Group(key)
        g:ClearAllPoints()
        g:SetPoint(saved.point or "CENTER", UIParent, saved.point or "CENTER", saved.x or 0, saved.y or 0)
        -- a spot saved on another screen or UI scale can be off this one: shown on it, the saved spot kept for that screen
        self:KeepOnScreen(g, false)
        UnregisterStateDriver(g, "visibility")
        if not on then
          g:Hide()
        elseif M.Test and M.Test.active then
          g:Show()
        else
          RegisterStateDriver(g, "visibility", self:Driver(key))
        end
      end
    end
    self:UpdateMovers()
    self:BindPartyKeys()
  end, "mercy-layout")
end

-- The game's Target Self and Target Party Member 1-4 keys (F1-F5 by default) go by the game's party order, which isn't the
-- order Mercy sorts the frames in. While the party frames show, those keys click the frames instead, top to bottom: the
-- frame's own "mercytarget" click is a /target macro. Overrides are set out of combat, after each layout, and are the game's
-- own again in a raid, in test mode, or with the setting off.
local KEY_ACTIONS = { "TARGETSELF", "TARGETPARTYMEMBER1", "TARGETPARTYMEMBER2", "TARGETPARTYMEMBER3", "TARGETPARTYMEMBER4" }
local keyOwner, keySig

function Groups:BindPartyKeys()
  if M.InCombat() or not (SetOverrideBindingClick and ClearOverrideBindings and GetBindingKey) then return end
  keyOwner = keyOwner or CreateFrame("Frame")
  local g = self.frames.party
  local order = {}
  local on = M.db.partyKeys and g and M:Group("party").on and not (M.Test and M.Test.active)
    and not (IsInRaid and IsInRaid())
  if on then
    for _, b in ipairs(g.buttons) do
      if b.unit ~= "none" and not b.fake and M.Plain(UnitExists, b.unit) == true and b:GetName() then order[#order + 1] = b end
    end
    table.sort(order, function(a, c) return (a.row or 0) < (c.row or 0) end)
  end
  local pairsList, parts = {}, {}
  for i, b in ipairs(order) do
    for _, key in ipairs({ GetBindingKey(KEY_ACTIONS[i]) }) do
      pairsList[#pairsList + 1] = { key, b:GetName() }
      parts[#parts + 1] = key .. "=" .. b:GetName()
    end
  end
  local sig = table.concat(parts, ";")
  if sig == keySig then return end   -- setting them fires UPDATE_BINDINGS, which calls this again: stop there
  keySig = sig
  ClearOverrideBindings(keyOwner)
  for _, p in ipairs(pairsList) do SetOverrideBindingClick(keyOwner, false, p[1], p[2], "mercytarget") end
end

function Groups:RosterChanged()
  if not self.built then return end
  M.Auras:RosterChanged()
  self:Layout()
  Core:NextFrame(function() self:UpdateAll() end, "mercy-update-all")
end

function Groups:UpdateAll()
  for _, b in ipairs(self.buttons) do
    if b.fake or b:IsShown() then M.UF:Update(b) end
  end
end

---Sizes a group's panel to the frames showing now: as many rows (and, in a raid, columns) as there are people.
function Groups:FitPanel(g)
  local L = g.cell
  if not (g.panel and L) then return end
  local cols, rows = 0, 0
  for _, b in ipairs(g.buttons) do
    if b.col and (b:IsShown() or b.fake) then
      -- the row RELAYOUT gave it in combat, if it moved it since the last layout
      local row = tonumber(b:GetAttribute("mercy-row")) or b.row
      cols = math.max(cols, b.col + 1)
      rows = math.max(rows, row + 1)
    end
  end
  local empty = rows == 0
  cols, rows = math.max(cols, 1), math.max(rows, 1)
  -- how tall the frames you can see stand: the group itself keeps room for every slot, empty ones too
  g.shownH = rows * (L.h + GAP) - GAP
  local strip = (g.key == "party" or g.key == "raid") and 20 or 0   -- the bottom strip: dispels, buffs, the rebuff button
  g.panel:SetSize(cols * (L.w + GAP) - GAP + 12, rows * (L.h + GAP) - GAP + 28 + strip)
  -- the panel and its name: only when someone's in it (unless you're moving the frames), at this group's opacity
  -- an empty group (no target, no focus) shows nothing, unless /mercy unlock asked to see every group to move it
  local showAll = M.showAll
  local showPanel = M.db.panels and (showAll or not empty or not M.db.hideEmpty)
  local alpha = M:Group(g.key).alpha or 0.88
  paintPanel(g.panel, alpha)
  g.panel:SetShown(showPanel and true or false)
  -- the name: on its panel, or as the handle to drag the group by while the frames are unlocked; never for an empty group
  local showLabel = showAll or showPanel or (not empty and Groups:CanDrag())
  g.label:SetShown(showLabel and true or false)
end

---"Dispel 2  ·  Power Word: Fortitude 3": who needs you, counted per group.
function Groups:UpdateSummaries()
  for key, g in pairs(self.frames) do
    if g.summary then
      local parts = {}
      local dispel = 0
      for _, b in ipairs(g.buttons) do
        if b.fake then
          local t = b.fake.dispel
          if t and (M.db.dispelScope == "any" or (M.Auras.cures and M.Auras.cures[t])) then dispel = dispel + 1 end
        elseif b:IsShown() and b.unit ~= "none" and not b.dead then
          local ids = M.Auras.Ids(b.unit, M.Auras:Filter(), 1)
          if ids and ids[1] then dispel = dispel + 1 end
        end
      end
      if dispel > 0 then parts[#parts + 1] = "|cffd9a8ffDispel " .. dispel .. "|r" end
      local counts = M.Buffs and M.Buffs.counts[key]
      if counts and not M.InCombat() then
        for _, e in ipairs(M.Buffs:Active()) do
          local c = counts[e.key] or 0
          if c > 0 then parts[#parts + 1] = "|cffffeea0" .. e.name .. " " .. c .. "|r" end
        end
      end
      g.summary:SetText(table.concat(parts, "  "))
      if g.blessButton then
        local show = M.Bless and (M.Bless:IsPaladin() or (#M.Bless:Paladins() > 0 and M.Bless:IsLeader(UnitName and M.Plain(UnitName, "player"))))
        g.blessButton:SetShown(show and true or false)
        g.summary:SetPoint("BOTTOMRIGHT", g.panel, "BOTTOMRIGHT", show and -48 or -26, 6)
      end
    end
  end
end

function Groups:FitPanelSoon(g)
  Core:NextFrame(function() self:FitPanel(g) end, "mercy-fit-" .. g.key)
end

---Can groups be dragged by their names now? When unlocked, and always in test mode, which is for placing the frames.
function Groups:CanDrag()
  return not M.db.locked or (M.Test and M.Test.active) or false
end

function Groups:UpdateMovers()
  for _, g in pairs(self.frames) do
    local drag = Groups:CanDrag()
    g.label:EnableMouse(drag)   -- drag a group by its name, unless the frames are locked
    -- while you can drag, the name sits above other windows (a damage meter, say), so one can't cover the only handle
    g.label:SetFrameStrata(drag and "HIGH" or g:GetFrameStrata())
    self:FitPanel(g)
  end
end

function Groups:ResetPositions()
  for key, d in pairs(M.GROUP_DEFAULTS) do
    local g = M:Group(key)
    g.point, g.x, g.y = d.point, d.x, d.y
  end
  self:Layout()
  M:Print(M.InCombat() and "Positions reset when combat ends." or "Positions reset.")
end

-------------------------------------------------------------------------------------------
-- Blizzard's party and raid frames
-------------------------------------------------------------------------------------------

local hidden
function Groups:HideBlizzard(on)
  if not on then return end
  Core:AfterCombat(function()
    hidden = hidden or CreateFrame("Frame")
    hidden:Hide()
    for _, name in ipairs({ "PartyFrame", "CompactPartyFrame", "CompactRaidFrameManager", "CompactRaidFrameContainer" }) do
      local f = rawget(_G, name)
      if type(f) == "table" and f.SetParent and not (f.IsForbidden and f:IsForbidden()) then
        pcall(f.SetParent, f, hidden)   -- reparented, not unregistered: their own code keeps running untouched
      end
    end
  end, "mercy-hide-blizzard")
end
