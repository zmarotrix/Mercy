-- The Blessings window: the group's paladins down the side, the classes across the top, each cell the blessing that
-- paladin gives that class. Click or wheel to step through, right-click for a menu with one-person overrides. Under the
-- grid, what each class ends up with; then role rules and player overrides; then Auto-assign, Clear, Let anyone assign me.
-- Out of combat only: changes are sent to the group, and nothing changes mid-fight.

local Core = NorgannonCore
local M = Mercy
if M.disabled then return end
local UI = Core.UI
local C = UI.C
local Bless = M.Bless

local BW = {}
M.BlessWindow = BW

local CELL, GAP, NAME_W, AURA_W = 34, 4, 150, 120
local CLASS_LABEL = { WARRIOR = "War", ROGUE = "Rog", PRIEST = "Pri", DRUID = "Dru", PALADIN = "Pal", HUNTER = "Hun",
  MAGE = "Mag", WARLOCK = "Lock", SHAMAN = "Sha" }
local ROLE_LABEL = { TANK = "Tanks", HEALER = "Healers", DAMAGER = "Damage" }
local ROLE_ICON = { TANK = 132341, HEALER = 135915, DAMAGER = 132349 }   -- Defensive Stance, Holy Light, Heroic Strike
local RED = { 1, 0.35, 0.3 }
local EDGE = { 0.23, 0.19, 0.15 }

local win

---An icon inside text (menus), trimmed of its border like the cells.
local function tag(icon, size)
  if not icon then return "" end
  size = size or 16
  return ("|T%s:%d:%d:0:0:64:64:5:59:5:59|t "):format(tostring(icon), size, size)
end

---A class's icon on a texture: the game's atlas when it has one, else the class circles sheet. False if neither.
local CIRCLES = "Interface\\TargetingFrame\\UI-Classes-Circles"
local function classIcon(t, class)
  local atlas = "classicon-" .. string.lower(class)
  local info = M.Fn("C_Texture", "GetAtlasInfo")
  if t.SetAtlas and info and M.Plain(info, atlas) then
    t:SetAtlas(atlas)
    t:SetTexCoord(0, 1, 0, 1)
    return true
  end
  local coords = rawget(_G, "CLASS_ICON_TCOORDS") and CLASS_ICON_TCOORDS[class]
  if coords then
    t:SetTexture(CIRCLES)
    t:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
    return true
  end
  return false
end

local function className(class)
  return rawget(_G, "LOCALIZED_CLASS_NAMES_MALE") and LOCALIZED_CLASS_NAMES_MALE[class] or class
end

local function classColor(class)
  local c = rawget(_G, "RAID_CLASS_COLORS") and RAID_CLASS_COLORS[class]
  if c then return c.r, c.g, c.b end
  return C.text[1], C.text[2], C.text[3]
end

local function tip(owner, lines)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  for i, l in ipairs(lines) do
    if i == 1 then GameTooltip:AddLine(l, 1, 1, 1) else GameTooltip:AddLine(l, 0.85, 0.82, 0.72, true) end
  end
  GameTooltip:Show()
end

---The next blessing after this one for this paladin, then none, then round again.
local function step(pal, current, dir)
  local list = Bless:Choices(pal)
  list[#list + 1] = 0
  local at = #list
  for i, b in ipairs(list) do if b == current then at = i end end
  return list[(at - 1 + dir) % #list + 1]
end

local function cell(parent)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(CELL, CELL)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.edge = b:CreateTexture(nil, "BACKGROUND")
  b.edge:SetAllPoints()
  b.edge:SetColorTexture(EDGE[1], EDGE[2], EDGE[3], 1)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetPoint("TOPLEFT", 2, -2)
  b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
  b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  b.text = UI.Text(b, "body", 11, C.faint)
  b.text:SetPoint("CENTER")
  b:EnableMouseWheel(true)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return b
end

local function paintCell(b, icon, clash, locked, empty)
  b.icon:SetTexture(icon)
  b.icon:SetShown(icon ~= nil)
  b.text:SetText(empty and "·" or "")
  b.edge:SetColorTexture(clash and RED[1] or EDGE[1], clash and RED[2] or EDGE[2], clash and RED[3] or EDGE[3], 1)
  b:SetAlpha(locked and 0.45 or 1)
end

-------------------------------------------------------------------------------------------
-- Menus
-------------------------------------------------------------------------------------------

local function blessingMenu(root, pal, current, set)
  for _, b in ipairs(Bless:Choices(pal)) do
    root:CreateRadio(tag(Bless.Icon(b)) .. (Bless.Name(b) or ("Blessing " .. b)), function() return current == b end, function() set(b) end)
  end
  root:CreateRadio("None", function() return current == 0 end, function() set(0) end)
end

local function cellMenu(owner, pal, slot)
  if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
  local class = Bless.CLASSES[slot]
  local p = Bless:Pal(pal, true)
  MenuUtil.CreateContextMenu(owner, function(_, root)
    root:CreateTitle(("%s: every %s"):format(pal, className(class)))
    blessingMenu(root, pal, tonumber(p.classes[slot]) or 0, function(b) Bless:SetClass(pal, slot, b) end)
    local people = {}
    for name, t in pairs(Bless.roster) do if t.class == class then people[#people + 1] = name end end
    table.sort(people)
    if #people > 0 then
      root:CreateDivider()
      local sub = root:CreateButton("Just for one…")
      for _, name in ipairs(people) do
        local who = sub:CreateButton(name)
        blessingMenu(who, pal, tonumber(p.players[name]) or 0, function(b) Bless:SetPlayer(pal, name, b) end)
      end
    end
  end)
end

local function auraMenu(owner, pal)
  if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
  local p = Bless:Pal(pal, true)
  MenuUtil.CreateContextMenu(owner, function(_, root)
    root:CreateTitle(pal .. ": aura")
    for a = 1, #Bless.AURAS do
      local name = Bless.AuraName(a)
      if name then root:CreateRadio(tag(Bless.AuraIcon(a)) .. name, function() return tonumber(p.aura) == a end, function() Bless:SetAura(pal, a) end) end
    end
    root:CreateRadio("None", function() return (tonumber(p.aura) or 0) == 0 end, function() Bless:SetAura(pal, 0) end)
  end)
end

---Add override: a role rule (role > paladin > blessing) or one person (person > paladin > blessing).
local function addMenu(owner)
  if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
  MenuUtil.CreateContextMenu(owner, function(_, root)
    root:CreateTitle("Add override")
    local roles = root:CreateButton("A role")
    for _, r in ipairs(Bless.ROLES) do
      local byRole = roles:CreateButton(tag(ROLE_ICON[r[1]]) .. r[2])
      for _, pal in ipairs(Bless:Paladins()) do
        if Bless:CanControl(pal) then
          local p = Bless:Pal(pal, true)
          blessingMenu(byRole:CreateButton("from " .. pal), pal, tonumber(p.roles[r[1]]) or 0, function(b) Bless:SetRole(pal, r[1], b) end)
        end
      end
    end
    local people = root:CreateButton("One person")
    local names = {}
    for name in pairs(Bless.roster) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
      local t = Bless.roster[name]
      local cr, cg, cb = classColor(t and t.class or "")
      local who = people:CreateButton(("|cff%02x%02x%02x%s|r"):format(cr * 255, cg * 255, cb * 255, name))
      for _, pal in ipairs(Bless:Paladins()) do
        if Bless:CanControl(pal) then
          local p = Bless:Pal(pal, true)
          blessingMenu(who:CreateButton("from " .. pal), pal, tonumber(p.players[name]) or 0, function(b) Bless:SetPlayer(pal, name, b) end)
        end
      end
    end
  end)
end

-------------------------------------------------------------------------------------------
-- Building and drawing
-------------------------------------------------------------------------------------------

local function build()
  win = UI.Window({ name = "MercyBlessings", addon = "mercy", title = "Blessings", sub = "", width = 640, height = 360, footer = true })
  win:SetAccent("mercy")
  win:Hide()
  local body = win.body
  win.grid = CreateFrame("Frame", nil, body)
  win.grid:SetPoint("TOPLEFT", 14, -12)
  win.grid:SetPoint("TOPRIGHT", -14, -12)
  win.heads, win.rows, win.cover, win.lines = {}, {}, {}, {}
  win.coverLabel = UI.Text(win.grid, "body", 11, C.muted)
  win.coverLabel:SetText("Each class gets")
  win.auraHead = UI.Text(win.grid, "body", 11, C.muted)
  win.auraHead:SetText("Aura")
  win.ovTitle = UI.Text(body, "title", 13, UI.AccentText("mercy"))
  win.ovTitle:SetText("Overrides")
  win.ovNone = UI.Text(body, "body", 12, C.faint)
  win.ovNone:SetText("None. Right-click a cell for one person, or add a rule for a role.")
  win.add = UI.Button(body, "", "quiet", function(self) addMenu(self) end)
  win.add:SetLabel("Add override")
  win.add:ApplyAccent(UI.Accent("mercy"))
  -- the footer: Auto-assign, Clear, Let anyone assign me, and who uses what
  local f = win.footer
  win.footerText:Hide()
  f:SetHeight(64)
  win.auto = UI.Button(f, "", "primary", function()
    if not Bless:AutoAssign() then M:Print(M.InCombat() and "Blessings wait for combat to end." or "No paladin here you may assign.") end
  end)
  win.auto:SetLabel("Auto-assign")
  win.auto:ApplyAccent(UI.Accent("mercy"))
  win.auto:SetPoint("TOPLEFT", 12, -8)
  win.clear = UI.Button(f, "", "quiet", function() Bless:Clear() end)
  win.clear:SetLabel("Clear")
  win.clear:ApplyAccent(UI.Accent("mercy"))
  win.clear:SetPoint("LEFT", win.auto, "RIGHT", 8, 0)
  win.free = UI.Check(f, "Let anyone assign me", function(on) Bless:SetFree(on) end)
  win.free:SetPoint("LEFT", win.clear, "RIGHT", 16, 0)
  win.who = UI.Text(f, "body", 11, C.muted)
  win.who:SetPoint("BOTTOMLEFT", 12, 8)
  win.who:SetPoint("BOTTOMRIGHT", -12, 8)
  win.who:SetJustifyH("LEFT")
  win:SetScript("OnShow", function() Bless:Roster() BW:Refresh() end)
  Bless.OnChange = function() if win and win:IsShown() then BW:Refresh() end end
end

---The classes to show: the ones in the group, in PallyPower's order; all nine when nobody's there yet.
local function columns()
  local present = {}
  for _, t in pairs(Bless.roster) do if t.class then present[t.class] = true end end
  local out = {}
  for slot, class in ipairs(Bless.CLASSES) do
    if present[class] then out[#out + 1] = slot end
  end
  if #out < 2 then out = {} for slot = 1, #Bless.CLASSES do out[slot] = slot end end
  return out
end

local function head(i)
  local h = win.heads[i]
  if not h then
    h = CreateFrame("Frame", nil, win.grid)
    h:SetSize(CELL, 22)
    h.icon = h:CreateTexture(nil, "ARTWORK")
    h.icon:SetSize(20, 20)
    h.icon:SetPoint("CENTER")
    h.text = UI.Text(h, "body", 11)
    h.text:SetPoint("CENTER")
    h:EnableMouse(true)
    h:SetScript("OnEnter", function(self) tip(self, { className(self.class or "") }) end)
    h:SetScript("OnLeave", function() GameTooltip:Hide() end)
    win.heads[i] = h
  end
  return h
end

local function row(i)
  local r = win.rows[i]
  if r then return r end
  r = { cells = {} }
  r.name = UI.Text(win.grid, "title", 13)
  r.name:SetJustifyH("LEFT")
  r.name:SetWidth(NAME_W - 6)
  r.known = {}
  r.sub = UI.Text(win.grid, "body", 10, C.muted)
  r.sub:SetJustifyH("LEFT")
  r.sub:SetWidth(NAME_W - 6)
  if r.sub.SetWordWrap then r.sub:SetWordWrap(false) end
  r.aura = CreateFrame("Button", nil, win.grid)
  r.aura:SetSize(AURA_W, CELL)
  r.aura:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r.aura.edge = r.aura:CreateTexture(nil, "BACKGROUND")
  r.aura.edge:SetAllPoints()
  r.aura.icon = r.aura:CreateTexture(nil, "ARTWORK")
  r.aura.icon:SetSize(CELL - 4, CELL - 4)
  r.aura.icon:SetPoint("LEFT", 2, 0)
  r.aura.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  r.aura.text = UI.Text(r.aura, "body", 11)
  r.aura.text:SetPoint("LEFT", r.aura.icon, "RIGHT", 6, 0)
  r.aura.text:SetPoint("RIGHT", -4, 0)
  r.aura.text:SetJustifyH("LEFT")
  r.aura:SetScript("OnLeave", function() GameTooltip:Hide() end)
  win.rows[i] = r
  return r
end

local function overrideLine(i)
  local l = win.lines[i]
  if l then return l end
  l = CreateFrame("Frame", nil, win.body)
  l:SetHeight(22)
  l.why = UI.Text(l, "body", 10, C.muted)
  l.why:SetPoint("LEFT", 0, 0)
  l.why:SetWidth(48)
  l.why:SetJustifyH("LEFT")
  l.icon = l:CreateTexture(nil, "ARTWORK")
  l.icon:SetSize(18, 18)
  l.icon:SetPoint("LEFT", l.why, "RIGHT", 4, 0)
  l.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  l.text = UI.Text(l, "body", 12)
  l.text:SetPoint("LEFT", l.icon, "RIGHT", 6, 0)
  l.text:SetJustifyH("LEFT")
  l.remove = UI.CloseButton(l, function() if l.onRemove then l.onRemove() end end)
  l.remove:SetScale(0.8)
  l.remove:SetPoint("RIGHT", 0, 0)
  win.lines[i] = l
  return l
end

local function lockedWhy(pal)
  local ok, why = Bless:CanControl(pal)
  if ok then return nil end
  if why == "combat" then return "Blessings wait for combat to end." end
  return pal .. " hasn't ticked Let anyone assign me, and you're not the leader or an assist."
end

function BW:Refresh()
  if not win then return end
  Bless:Roster()
  local pals = Bless:Paladins()
  local cols = columns()
  local inGroup = next(Bless.roster) ~= nil
  win:SetSub(#pals == 0 and "No paladins here" or (#pals == 1 and "1 paladin" or (#pals .. " paladins")))
  -- class heads
  for i, slot in ipairs(cols) do
    local h = head(i)
    local class = Bless.CLASSES[slot]
    h.class = class
    local iconed = classIcon(h.icon, class)
    h.icon:SetShown(iconed)
    h.text:SetText(iconed and "" or (CLASS_LABEL[class] or class))
    h.text:SetTextColor(classColor(class))
    h:ClearAllPoints()
    h:SetPoint("BOTTOM", win.grid, "TOPLEFT", NAME_W + (i - 1) * (CELL + GAP) + CELL / 2, -20)
    h:Show()
  end
  for i = #cols + 1, #win.heads do win.heads[i]:Hide() end
  win.auraHead:ClearAllPoints()
  win.auraHead:SetPoint("BOTTOMLEFT", win.grid, "TOPLEFT", NAME_W + #cols * (CELL + GAP) + 10, -18)
  win.auraHead:SetShown(#pals > 0)
  -- one row per paladin
  local top = -24
  for i, pal in ipairs(pals) do
    local r = row(i)
    local p = Bless:Pal(pal, true)
    local why = lockedWhy(pal)
    local y = top - (i - 1) * (CELL + GAP)
    r.name:ClearAllPoints()
    r.name:SetPoint("TOPLEFT", win.grid, "TOPLEFT", 0, y - 2)
    r.name:SetText(pal)
    r.name:SetTextColor(classColor("PALADIN"))
    r.sub:ClearAllPoints()
    r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
    -- what they know, as icons; a paladin with no add-on hasn't told us
    local choices = p.addon and Bless:Choices(pal) or {}
    for k, b in ipairs(choices) do
      local t = r.known[k]
      if not t then
        t = win.grid:CreateTexture(nil, "ARTWORK")
        t:SetSize(14, 14)
        t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.known[k] = t
      end
      t:SetTexture(Bless.Icon(b))
      t:ClearAllPoints()
      t:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", (k - 1) * 16, -3)
      t:Show()
    end
    for k = #choices + 1, #r.known do r.known[k]:Hide() end
    r.sub:SetText(p.addon and "" or "no add-on: assign by hand")
    r.name:Show() r.sub:Show()
    for c, slot in ipairs(cols) do
      local b = r.cells[c]
      if not b then b = cell(win.grid) r.cells[c] = b end
      local current = tonumber(p.classes[slot]) or 0
      paintCell(b, current > 0 and Bless.Icon(current) or nil, Bless:Clash(pal, slot), why ~= nil, current == 0)
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", win.grid, "TOPLEFT", NAME_W + (c - 1) * (CELL + GAP), y)
      b:SetScript("OnClick", function(self, button)
        if lockedWhy(pal) then return end
        if button == "RightButton" then cellMenu(self, pal, slot) return end
        Bless:SetClass(pal, slot, step(pal, current, 1))
      end)
      b:SetScript("OnMouseWheel", function(_, delta)
        if lockedWhy(pal) then return end
        Bless:SetClass(pal, slot, step(pal, current, delta > 0 and -1 or 1))
      end)
      b:SetScript("OnEnter", function(self)
        local class = Bless.CLASSES[slot]
        local lines = { ("%s blesses every %s with %s"):format(pal, className(class),
          current > 0 and (Bless.Name(current) or "?") or "nothing") }
        if Bless:Clash(pal, slot) then lines[#lines + 1] = "|cffff9478Another paladin gives them the same one: one of the two is wasted.|r" end
        lines[#lines + 1] = why or "Click or wheel to change. Right-click for a menu, and for one person."
        tip(self, lines)
      end)
      b:Show()
    end
    for c = #cols + 1, #r.cells do r.cells[c]:Hide() end
    local a = tonumber(p.aura) or 0
    r.aura:ClearAllPoints()
    r.aura:SetPoint("TOPLEFT", win.grid, "TOPLEFT", NAME_W + #cols * (CELL + GAP) + 10, y)
    local clash = Bless:AuraClash(pal)
    r.aura.edge:SetColorTexture(clash and RED[1] or EDGE[1], clash and RED[2] or EDGE[2], clash and RED[3] or EDGE[3], 1)
    r.aura.icon:SetTexture(a > 0 and Bless.AuraIcon(a) or nil)
    r.aura.text:SetText(a > 0 and (Bless.AuraName(a) or "?") or "No aura")
    r.aura:SetAlpha(why and 0.45 or 1)
    r.aura:SetScript("OnClick", function(self) if not lockedWhy(pal) then auraMenu(self, pal) end end)
    r.aura:SetScript("OnEnter", function(self)
      tip(self, { pal .. "'s aura", clash and "|cffff9478Another paladin runs the same aura.|r" or "Click to choose.", why })
    end)
    r.aura:Show()
  end
  for i = #pals + 1, #win.rows do
    local r = win.rows[i]
    r.name:Hide() r.sub:Hide() r.aura:Hide()
    for _, t in ipairs(r.known) do t:Hide() end
    for _, b in ipairs(r.cells) do b:Hide() end
  end
  -- what each class ends up with
  local coverY = top - #pals * (CELL + GAP) - 6
  win.coverLabel:ClearAllPoints()
  win.coverLabel:SetPoint("TOPLEFT", win.grid, "TOPLEFT", 0, coverY - 2)
  win.coverLabel:SetShown(#pals > 0)
  -- each class's blessings as icons stacked under its column; "none" in red
  local tallest = 1
  for c, slot in ipairs(cols) do
    local col = win.cover[c]
    if not col then
      col = CreateFrame("Frame", nil, win.grid)
      col:SetSize(CELL, 18)
      col.icons = {}
      col.none = UI.Text(col, "body", 10, C.bad)
      col.none:SetPoint("TOP", 0, 0)
      col.none:SetText("none")
      win.cover[c] = col
    end
    local got, seen = {}, {}
    for _, pal in ipairs(pals) do
      local b = tonumber(Bless.pals[pal].classes[slot]) or 0
      if b > 0 and not seen[b] then seen[b] = true got[#got + 1] = b end
    end
    for k, b in ipairs(got) do
      local t = col.icons[k]
      if not t then
        t = col:CreateTexture(nil, "ARTWORK")
        t:SetSize(16, 16)
        t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        col.icons[k] = t
      end
      t:SetTexture(Bless.Icon(b))
      t:ClearAllPoints()
      t:SetPoint("TOP", col, "TOP", 0, -(k - 1) * 18)
      t:Show()
    end
    for k = #got + 1, #col.icons do col.icons[k]:Hide() end
    col.none:SetShown(#got == 0)
    tallest = math.max(tallest, #got)
    col:ClearAllPoints()
    col:SetPoint("TOP", win.grid, "TOPLEFT", NAME_W + (c - 1) * (CELL + GAP) + CELL / 2, coverY)
    col:SetShown(#pals > 0)
  end
  for c = #cols + 1, #win.cover do win.cover[c]:Hide() end
  local gridH = -coverY + (#pals > 0 and (tallest * 18 + 8) or 0)
  win.grid:SetHeight(gridH)
  -- overrides: role rules first, then one-person ones
  win.ovTitle:ClearAllPoints()
  win.ovTitle:SetPoint("TOPLEFT", win.grid, "BOTTOMLEFT", 0, -6)
  local list = {}
  for _, pal in ipairs(pals) do
    local p = Bless.pals[pal]
    for role, b in pairs(p.roles) do
      list[#list + 1] = { why = "Role", icon = Bless.Icon(b), sort = "1" .. role .. pal, text = ("%s get %s from %s"):format(ROLE_LABEL[role] or role, Bless.Name(b) or "?", pal),
        remove = function() Bless:SetRole(pal, role, 0) end, pal = pal }
    end
    for name, b in pairs(p.players) do
      list[#list + 1] = { why = "Player", icon = Bless.Icon(b), sort = "2" .. name .. pal, text = ("%s gets %s from %s"):format(name, Bless.Name(b) or "?", pal),
        remove = function() Bless:SetPlayer(pal, name, 0) end, pal = pal }
    end
  end
  table.sort(list, function(a, b) return a.sort < b.sort end)
  local prev = win.ovTitle
  for i, o in ipairs(list) do
    local l = overrideLine(i)
    l:ClearAllPoints()
    l:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, i == 1 and -6 or -2)
    l:SetPoint("RIGHT", win.body, "RIGHT", -14, 0)
    l.why:SetText(o.why)
    l.icon:SetTexture(o.icon)
    l.text:SetText(o.text)
    l.onRemove = o.remove
    l.remove:SetShown(Bless:CanControl(o.pal) and true or false)
    l:Show()
    prev = l
  end
  for i = #list + 1, #win.lines do win.lines[i]:Hide() end
  win.ovNone:ClearAllPoints()
  win.ovNone:SetPoint("TOPLEFT", win.ovTitle, "BOTTOMLEFT", 0, -6)
  win.ovNone:SetShown(#list == 0)
  if #list == 0 then prev = win.ovNone end
  win.add:ClearAllPoints()
  win.add:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -8)
  win.add:SetShown(#pals > 0)
  -- footer
  win.free:SetOn(M.db.blessFree, true)
  win.free:SetShown(Bless:IsPaladin())
  local who = {}
  for _, pal in ipairs(pals) do
    local p = Bless.pals[pal]
    who[#who + 1] = pal .. " " .. (p.addon and ("|cfff0ead8" .. p.addon .. "|r") or "|cffff9478no add-on|r")
  end
  win.who:SetText(#pals == 0 and (inGroup and "No paladin in this group." or "")
    or (table.concat(who, "  ·  ") .. ((function()
      for _, pal in ipairs(pals) do if not Bless.pals[pal].addon then return "  ·  without one, a paladin's own alerts don't follow the plan" end end
      return ""
    end)())))
  -- the window grows with the rows and overrides
  local width = math.max(560, 28 + NAME_W + #cols * (CELL + GAP) + 10 + AURA_W)
  local height = 44 + 12 + gridH + 6 + 20 + math.max(#list, 1) * 24 + 40 + 64
  win:SetSize(width, height)
end

function BW:Toggle()
  if not M.db then return end
  if M.InCombat() and not win then M:Print("The Blessings window opens after combat.") return end
  if not win then build() end
  if win:IsShown() then win:Hide() else win:Show() end
end

function BW:IsShown() return win and win:IsShown() or false end
