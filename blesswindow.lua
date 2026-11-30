-- The Blessings window (0.4.2 layout, mock-up docs/mockups/mercy-blessings-2.html): the group's paladins across the top
-- (2 to 5 of them, so it stays narrow in a 40-man raid), rows below them:
--   Roles    Tanks, Healers: a blessing here goes to everyone in the role, whatever their class (empty: no rule)
--   Classes  one row each; open one (the arrow) and its members show under it, each with a cell per paladin. A member's
--            cell is faded while it follows the class or role row, and solid with a gold dot once it's their own.
--   Aura     each paladin's aura
-- A click opens a small strip of the blessings that paladin knows: one more click picks. Right-click empties a cell (a
-- member's goes back to following its row). Out of combat only: changes go to the group, and nothing changes mid-fight.

local Core = NorgannonCore
local M = Mercy
if M.disabled then return end
local UI = Core.UI
local C = UI.C
local Bless = M.Bless

local BW = { open = {} }
M.BlessWindow = BW

local CELL, COLW, ROW, LABEL_W, PAD = 28, 46, 30, 168, 12
local MAX_LIST = 520   -- taller than this, the rows scroll (mouse wheel)
local ROLE_ROWS = { { "TANK", "Tanks", 132341 }, { "HEALER", "Healers", 135915 } }   -- Defensive Stance, Holy Light
local ROLE_SHORT = { TANK = "Tank", HEALER = "Healer", DAMAGER = "Damage" }
local RED = { 1, 0.42, 0.34 }
local EDGE = { 0.21, 0.18, 0.14 }
local GOLD = UI.AccentText("mercy")

local win, palette

local function className(class)
  return rawget(_G, "LOCALIZED_CLASS_NAMES_MALE") and LOCALIZED_CLASS_NAMES_MALE[class] or class
end

local function classColor(class)
  local c = rawget(_G, "RAID_CLASS_COLORS") and RAID_CLASS_COLORS[class]
  if c then return c.r, c.g, c.b end
  return C.text[1], C.text[2], C.text[3]
end

---A class's icon on a texture: the game's atlas when it has one, else the class circles sheet. False if neither.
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
    t:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
    t:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
    return true
  end
  return false
end

local function tip(owner, lines)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  for i, l in ipairs(lines) do
    if l then
      if i == 1 then GameTooltip:AddLine(l, 1, 1, 1) else GameTooltip:AddLine(l, 0.85, 0.82, 0.72, true) end
    end
  end
  GameTooltip:Show()
end

local function lockedWhy(pal)
  local ok, why = Bless:CanControl(pal)
  if ok then return nil end
  if why == "combat" then return "Blessings wait for combat to end." end
  return pal .. " hasn't ticked Let anyone assign me, and you're not the leader or an assist."
end

-------------------------------------------------------------------------------------------
-- Cells and the pick strip
-------------------------------------------------------------------------------------------

local function cell(parent)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(CELL, CELL)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.edge = b:CreateTexture(nil, "BACKGROUND")
  b.edge:SetAllPoints()
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetPoint("TOPLEFT", 2, -2)
  b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
  b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  b.text = UI.Text(b, "body", 11, C.faint)
  b.text:SetPoint("CENTER")
  b.dot = b:CreateTexture(nil, "OVERLAY")
  b.dot:SetSize(7, 7)
  b.dot:SetPoint("TOPRIGHT", 2, 2)
  b.dot:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
  b.dot:Hide()
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return b
end

---state: { icon, ghost (inherited), own (a member's own choice), clash, locked, label (text instead of an icon) }
local function paint(b, s)
  b.icon:SetTexture(s.icon)
  b.icon:SetShown(s.icon ~= nil)
  b.icon:SetDesaturated(s.ghost and true or false)
  b.text:SetText(s.icon and "" or (s.label or "·"))
  local e = s.clash and RED or EDGE
  b.edge:SetColorTexture(e[1], e[2], e[3], s.ghost and 0.5 or 1)
  b.dot:SetShown(s.own and true or false)
  local alpha = s.ghost and 0.38 or 1
  if s.locked then alpha = alpha * 0.5 end
  b:SetAlpha(alpha)
end

local function buildPalette()
  palette = CreateFrame("Frame", "MercyBlessPick", UIParent)
  palette:SetFrameStrata("DIALOG")
  palette:SetClampedToScreen(true)
  palette:EnableMouse(true)
  palette.bg = palette:CreateTexture(nil, "BACKGROUND")
  palette.bg:SetAllPoints()
  palette.bg:SetColorTexture(0.06, 0.05, 0.04, 0.97)
  palette.line = palette:CreateTexture(nil, "BORDER")
  palette.line:SetPoint("TOPLEFT")
  palette.line:SetPoint("TOPRIGHT")
  palette.line:SetHeight(1)
  palette.line:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.5)
  palette.title = UI.Text(palette, "body", 10, C.muted)
  palette.title:SetPoint("TOPLEFT", 6, -4)
  palette.buttons = {}
  palette:Hide()
  local special = rawget(_G, "UISpecialFrames")
  if special then table.insert(special, "MercyBlessPick") end   -- Esc closes it
end

---Opens the strip by a cell: options = { { icon, label, value } }, current value marked; onPick(value).
local function pick(anchor, title, options, current, onPick)
  if not palette then buildPalette() end
  palette.title:SetText(title)
  for i, o in ipairs(options) do
    local b = palette.buttons[i]
    if not b then
      b = cell(palette)
      b:SetSize(26, 26)
      palette.buttons[i] = b
    end
    paint(b, { icon = o.icon, label = o.label, clash = false })
    if o.value == current then b.edge:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1) end
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", palette, "TOPLEFT", 6 + (i - 1) * 29, -18)
    b:SetScript("OnClick", function() palette:Hide() onPick(o.value) end)
    b:SetScript("OnEnter", function(self) tip(self, { o.name or o.label or "" }) end)
    b:Show()
  end
  for i = #options + 1, #palette.buttons do palette.buttons[i]:Hide() end
  palette:SetSize(math.max(12 + #options * 29 - 3, palette.title:GetStringWidth() + 12), 50)
  palette:ClearAllPoints()
  palette:SetPoint("LEFT", anchor, "RIGHT", 6, 0)
  palette:Show()
end

local function blessingOptions(pal)
  local out = {}
  for _, b in ipairs(Bless:Choices(pal)) do out[#out + 1] = { icon = Bless.Icon(b), name = Bless.Name(b), value = b } end
  out[#out + 1] = { label = "·", name = "None", value = 0 }
  return out
end

local function auraOptions()
  local out = {}
  for a = 1, #Bless.AURAS do
    local name = Bless.AuraName(a)
    if name then out[#out + 1] = { icon = Bless.AuraIcon(a), name = name, value = a } end
  end
  out[#out + 1] = { label = "·", name = "No aura", value = 0 }
  return out
end

-------------------------------------------------------------------------------------------
-- Rows
-------------------------------------------------------------------------------------------

local function newRow()
  local r = CreateFrame("Frame", nil, win.content)
  r:SetHeight(ROW)
  r.shade = r:CreateTexture(nil, "BACKGROUND")
  r.shade:SetAllPoints()
  r.shade:SetColorTexture(1, 1, 1, 0.025)
  r.chev = CreateFrame("Button", nil, r)
  r.chev:SetSize(14, ROW)
  r.chev:SetPoint("LEFT", 0, 0)
  r.chev.text = UI.Text(r.chev, "body", 11, C.faint)
  r.chev.text:SetPoint("CENTER")
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetSize(18, 18)
  r.icon:SetPoint("LEFT", 16, 0)
  r.name = UI.Text(r, "body", 12)
  r.name:SetJustifyH("LEFT")
  r.count = UI.Text(r, "body", 10, C.faint)
  r.badge = UI.Text(r, "bold", 10, GOLD)
  r.cells = {}
  return r
end

local function rowPool()
  win.rowsUsed = (win.rowsUsed or 0) + 1
  local r = win.rows[win.rowsUsed]
  if not r then r = newRow() win.rows[win.rowsUsed] = r end
  r:ClearAllPoints()
  r:SetPoint("TOPLEFT", win.content, "TOPLEFT", 0, -win.y)
  r:SetPoint("TOPRIGHT", win.content, "TOPRIGHT", 0, -win.y)
  win.y = win.y + ROW + 2
  r:Show()
  return r
end

local function sectionTitle(text, right)
  win.secUsed = (win.secUsed or 0) + 1
  local s = win.secs[win.secUsed]
  if not s then
    s = CreateFrame("Frame", nil, win.content)
    s:SetHeight(16)
    s.left = UI.Text(s, "body", 10, C.muted)
    s.left:SetPoint("LEFT", 0, 0)
    s.right = UI.Text(s, "body", 10, C.muted)
    s.right:SetPoint("RIGHT", 0, 0)
    win.secs[win.secUsed] = s
  end
  s.left:SetText(string.upper(text))
  s.right:SetText(right or "")
  s:ClearAllPoints()
  s:SetPoint("TOPLEFT", win.content, "TOPLEFT", 0, -(win.y + 4))
  s:SetPoint("TOPRIGHT", win.content, "TOPRIGHT", 0, -(win.y + 4))
  s:Show()
  win.y = win.y + 20
end

---Lays out a row's label: chevron (or none), icon, name, count, badge. indent for members.
local function label(r, o)
  r.chev:SetShown(o.chev ~= nil)
  r.chev.text:SetText(o.chev or "")
  r.chev:SetScript("OnClick", o.onChev)
  local x = o.indent and 18 or 16
  r.icon:ClearAllPoints()
  r.icon:SetPoint("LEFT", x, 0)
  r.icon:SetShown(o.iconSet ~= false and not o.noIcon)
  r.name:ClearAllPoints()
  r.name:SetPoint("LEFT", r, "LEFT", (o.noIcon and x or x + 23), 0)
  r.name:SetText(o.name)
  r.name:SetTextColor(o.r or C.text[1], o.g or C.text[2], o.b or C.text[3])
  r.count:ClearAllPoints()
  r.count:SetPoint("LEFT", r.name, "RIGHT", 5, 0)
  r.count:SetText(o.count or "")
  r.badge:ClearAllPoints()
  r.badge:SetPoint("LEFT", r.count, "RIGHT", 5, 0)
  r.badge:SetText(o.badge or "")
  r.shade:SetShown(o.indent and true or false)
end

local function cellAt(r, i)
  local b = r.cells[i]
  if not b then b = cell(r) r.cells[i] = b end
  b:ClearAllPoints()
  b:SetPoint("LEFT", r, "LEFT", LABEL_W + (i - 1) * COLW + (COLW - CELL) / 2, 0)
  b:Show()
  return b
end

local function hideCells(r, from)
  for i = from, #r.cells do r.cells[i]:Hide() end
end

-------------------------------------------------------------------------------------------
-- Building
-------------------------------------------------------------------------------------------

local function build()
  win = UI.Window({ name = "MercyBlessings", addon = "mercy", title = "Blessings", sub = "", width = 400, height = 400, footer = true })
  win:SetAccent("mercy")
  win:Hide()
  win.rows, win.secs, win.heads = {}, {}, {}
  -- the paladins' heads stay put; the rows under them scroll
  win.headBar = CreateFrame("Frame", nil, win.body)
  win.headBar:SetPoint("TOPLEFT", PAD, -6)
  win.headBar:SetPoint("TOPRIGHT", -PAD, -6)
  win.headBar:SetHeight(30)
  win.clip = CreateFrame("Frame", nil, win.body)
  win.clip:SetPoint("TOPLEFT", win.headBar, "BOTTOMLEFT", 0, -2)
  win.clip:SetPoint("BOTTOMRIGHT", -PAD, 4)
  win.clip:SetClipsChildren(true)
  win.clip:EnableMouseWheel(true)
  win.content = CreateFrame("Frame", nil, win.clip)
  win.content:SetPoint("TOPLEFT")
  win.content:SetPoint("TOPRIGHT")
  win.scroll = 0
  win.clip:SetScript("OnMouseWheel", function(_, delta)
    local most = math.max(0, (win.listH or 0) - win.clip:GetHeight())
    win.scroll = math.max(0, math.min(most, win.scroll - delta * ROW * 2))
    win.content:SetPoint("TOPLEFT", 0, win.scroll)
    win.content:SetPoint("TOPRIGHT", 0, win.scroll)
    if palette then palette:Hide() end
  end)
  -- footer: Auto-assign, Clear, Let anyone assign me
  local f = win.footer
  win.footerText:Hide()
  f:SetHeight(40)
  win.auto = UI.Button(f, "", "primary", function()
    if not Bless:AutoAssign() then M:Print(M.InCombat() and "Blessings wait for combat to end." or "No paladin here you may assign.") end
  end)
  win.auto:SetLabel("Auto-assign")
  win.auto:ApplyAccent(UI.Accent("mercy"))
  win.auto:SetPoint("LEFT", 12, 0)
  win.clear = UI.Button(f, "", "quiet", function() Bless:Clear() end)
  win.clear:SetLabel("Clear")
  win.clear:ApplyAccent(UI.Accent("mercy"))
  win.clear:SetPoint("LEFT", win.auto, "RIGHT", 8, 0)
  win.free = UI.Check(f, "Let anyone assign me", function(on) Bless:SetFree(on) end)
  win.free:SetPoint("LEFT", win.clear, "RIGHT", 14, 0)
  win:SetScript("OnShow", function() Bless:Roster() BW:Refresh() end)
  win:HookScript("OnHide", function() if palette then palette:Hide() end end)
  Bless.OnChange = function() if win and win:IsShown() then BW:Refresh() end end
end

---The classes with someone in them, in PallyPower's order; all nine when you're alone.
local function classRows()
  local members = {}
  for name, t in pairs(Bless.roster) do
    if t.class then
      members[t.class] = members[t.class] or {}
      table.insert(members[t.class], t)
    end
  end
  local out = {}
  for slot, class in ipairs(Bless.CLASSES) do
    if members[class] or not IsInGroup or not IsInGroup() then
      local list = members[class] or {}
      -- tanks, then healers, then the rest; by name within each
      local order = { TANK = 1, HEALER = 2 }
      table.sort(list, function(a, b)
        local ra, rb = order[a.role or ""] or 3, order[b.role or ""] or 3
        if ra ~= rb then return ra < rb end
        return a.name < b.name
      end)
      out[#out + 1] = { slot = slot, class = class, members = list }
    end
  end
  return out, members
end

local function ownCount(list, pals)
  local n = 0
  for _, t in ipairs(list) do
    for _, pal in ipairs(pals) do
      if (tonumber(Bless.pals[pal].players[t.name]) or 0) > 0 then n = n + 1 break end
    end
  end
  return n
end

local function head(i, pal)
  local h = win.heads[i]
  if not h then
    h = CreateFrame("Frame", nil, win.headBar)
    h:SetSize(COLW, 30)
    h.name = UI.Text(h, "bold", 11)
    h.name:SetPoint("TOP", 0, -2)
    h.name:SetWidth(COLW)
    if h.name.SetWordWrap then h.name:SetWordWrap(false) end
    h.tag = UI.Text(h, "body", 9, C.faint)
    h.tag:SetPoint("TOP", h.name, "BOTTOM", 0, -1)
    h.tag:SetWidth(COLW)
    if h.tag.SetWordWrap then h.tag:SetWordWrap(false) end
    h:EnableMouse(true)
    h:SetScript("OnLeave", function() GameTooltip:Hide() end)
    win.heads[i] = h
  end
  local p = Bless.pals[pal]
  h.name:SetText(pal)
  h.name:SetTextColor(classColor("PALADIN"))
  h.tag:SetText(p.mine and "you" or (p.addon or "no add-on"))
  h:SetAlpha(lockedWhy(pal) and 0.5 or 1)
  h:ClearAllPoints()
  h:SetPoint("TOPLEFT", win.headBar, "TOPLEFT", LABEL_W + (i - 1) * COLW, 0)
  h:SetScript("OnEnter", function(self)
    local known = {}
    for _, b in ipairs(Bless:Choices(pal)) do known[#known + 1] = ("|T%s:14|t %s"):format(tostring(Bless.Icon(b)), Bless.Name(b) or "?") end
    tip(self, { pal, p.mine and "You" or (p.addon and ("Uses " .. p.addon) or "No blessing add-on: assign by hand. Their own alerts won't follow the plan."),
      #known > 0 and table.concat(known, "\n") or nil, lockedWhy(pal) })
  end)
  h:Show()
end

-------------------------------------------------------------------------------------------
-- Drawing
-------------------------------------------------------------------------------------------

function BW:Refresh()
  if not win then return end
  Bless:Roster()
  local pals = Bless:Paladins()
  local n = #pals
  local rows, members = classRows()
  win.rowsUsed, win.secUsed, win.y = 0, 0, 0
  for i, pal in ipairs(pals) do head(i, pal) end
  for i = n + 1, #win.heads do win.heads[i]:Hide() end

  local totalOwn = 0
  for _, row in ipairs(rows) do totalOwn = totalOwn + ownCount(row.members, pals) end
  local count = 0
  for _ in pairs(Bless.roster) do count = count + 1 end
  local sub = (n == 0 and "no paladins here") or (n == 1 and "1 paladin" or (n .. " paladins"))
  if IsInGroup and IsInGroup() then sub = count .. " players  ·  " .. sub end
  win:SetSub(sub)

  if n > 0 then
    -- roles
    sectionTitle("Roles")
    for _, role in ipairs(ROLE_ROWS) do
      local r = rowPool()
      local inRole = 0
      for _, t in pairs(Bless.roster) do if t.role == role[1] then inRole = inRole + 1 end end
      r.icon:SetTexture(role[3])
      r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
      label(r, { name = role[2], count = tostring(inRole) })
      for i, pal in ipairs(pals) do
        local b = cellAt(r, i)
        local p = Bless.pals[pal]
        local v = tonumber(p.roles[role[1]]) or 0
        local why = lockedWhy(pal)
        paint(b, { icon = v > 0 and Bless.Icon(v) or nil, locked = why ~= nil })
        b:SetScript("OnClick", function(self, button)
          if lockedWhy(pal) then return end
          if button == "RightButton" then Bless:SetRole(pal, role[1], 0) return end
          pick(self, ("%s  >  every %s"):format(pal, string.lower(ROLE_SHORT[role[1]])), blessingOptions(pal), v,
            function(x) Bless:SetRole(pal, role[1], x) end)
        end)
        b:SetScript("OnEnter", function(self)
          tip(self, { ("%s: %s"):format(role[2], v > 0 and (Bless.Name(v) or "?") or "no rule"),
            ("Every %s gets this from %s, whatever their class. A choice for one person still wins."):format(string.lower(ROLE_SHORT[role[1]]), pal),
            why or "Click to pick. Right-click to remove the rule." })
        end)
      end
      hideCells(r, n + 1)
    end

    -- classes, each opening onto its members
    sectionTitle("Classes", totalOwn > 0 and (totalOwn .. (totalOwn == 1 and " exception" or " exceptions")) or nil)
    for _, row in ipairs(rows) do
      local r = rowPool()
      local open = BW.open[row.class]
      local cr, cg, cb = classColor(row.class)
      local iconed = classIcon(r.icon, row.class)
      local own = ownCount(row.members, pals)
      label(r, { chev = #row.members > 0 and (open and "v" or ">") or nil, onChev = function() BW.open[row.class] = not open BW:Refresh() end,
        noIcon = not iconed, name = className(row.class), r = cr, g = cg, b = cb,
        count = #row.members > 0 and tostring(#row.members) or nil, badge = own > 0 and tostring(own) or nil })
      for i, pal in ipairs(pals) do
        local b = cellAt(r, i)
        local p = Bless.pals[pal]
        local v = tonumber(p.classes[row.slot]) or 0
        local why = lockedWhy(pal)
        paint(b, { icon = v > 0 and Bless.Icon(v) or nil, clash = Bless:Clash(pal, row.slot), locked = why ~= nil })
        b:SetScript("OnClick", function(self, button)
          if lockedWhy(pal) then return end
          if button == "RightButton" then Bless:SetClass(pal, row.slot, 0) return end
          pick(self, ("%s  >  every %s"):format(pal, string.lower(className(row.class))), blessingOptions(pal), v,
            function(x) Bless:SetClass(pal, row.slot, x) end)
        end)
        b:SetScript("OnEnter", function(self)
          tip(self, { ("%s blesses every %s with %s"):format(pal, className(row.class), v > 0 and (Bless.Name(v) or "?") or "nothing"),
            Bless:Clash(pal, row.slot) and "|cffff9478Another paladin gives them the same one: one of the two is wasted.|r" or nil,
            why or ((#row.members > 0 and not open) and "Click to pick. Open the row (arrow) to change it for one person." or "Click to pick. Right-click to clear.") })
        end)
      end
      hideCells(r, n + 1)
      -- the members: what each gets from each paladin, and where it comes from
      if open then
        for _, t in ipairs(row.members) do
          local m = rowPool()
          label(m, { indent = true, noIcon = true, name = t.name, r = cr, g = cg, b = cb, count = t.role and ROLE_SHORT[t.role] or nil })
          for i, pal in ipairs(pals) do
            local b = cellAt(m, i)
            local v, from = Bless:For(pal, t.name)
            local why = lockedWhy(pal)
            local own = from == "player"
            paint(b, { icon = v > 0 and Bless.Icon(v) or nil, ghost = not own, own = own, locked = why ~= nil })
            b:SetScript("OnClick", function(self, button)
              if lockedWhy(pal) then return end
              if button == "RightButton" then Bless:SetPlayer(pal, t.name, 0) return end
              local options = blessingOptions(pal)
              options[#options].name = "Follow the row"   -- PallyPower has no "none for one person": 0 clears theirs
              pick(self, ("%s  >  %s"):format(pal, t.name), options, own and v or -1, function(x) Bless:SetPlayer(pal, t.name, x) end)
            end)
            b:SetScript("OnEnter", function(self)
              local src = from == "role" and ("their role (" .. string.lower(ROLE_SHORT[t.role] or "") .. ")") or ("the " .. string.lower(className(row.class)) .. " row")
              tip(self, { ("%s gets %s from %s"):format(t.name, v > 0 and (Bless.Name(v) or "?") or "nothing", pal),
                own and "Their own, not the row's. Right-click to follow the row again." or ("From " .. src .. ". Click to give them their own."),
                why })
            end)
          end
          hideCells(m, n + 1)
        end
      end
    end

    -- auras
    sectionTitle("Aura")
    local r = rowPool()
    label(r, { noIcon = true, name = "Aura" })
    for i, pal in ipairs(pals) do
      local b = cellAt(r, i)
      local p = Bless.pals[pal]
      local a = tonumber(p.aura) or 0
      local why = lockedWhy(pal)
      paint(b, { icon = a > 0 and Bless.AuraIcon(a) or nil, clash = Bless:AuraClash(pal), locked = why ~= nil })
      b:SetScript("OnClick", function(self, button)
        if lockedWhy(pal) then return end
        if button == "RightButton" then Bless:SetAura(pal, 0) return end
        pick(self, pal .. "  >  aura", auraOptions(), a, function(x) Bless:SetAura(pal, x) end)
      end)
      b:SetScript("OnEnter", function(self)
        tip(self, { ("%s: %s"):format(pal, a > 0 and (Bless.AuraName(a) or "?") or "no aura"),
          Bless:AuraClash(pal) and "|cffff9478Another paladin runs the same aura.|r" or nil, why or "Click to pick." })
      end)
    end
    hideCells(r, n + 1)
  else
    sectionTitle(IsInGroup and IsInGroup() and "No paladin in this group" or "Join a group with a paladin")
  end

  for i = win.rowsUsed + 1, #win.rows do win.rows[i]:Hide() end
  for i = win.secUsed + 1, #win.secs do win.secs[i]:Hide() end
  win.free:SetOn(M.db.blessFree, true)
  win.free:SetShown(Bless:IsPaladin())

  -- size: as wide as the paladins need, as tall as the rows (scrolling past MAX_LIST)
  win.listH = win.y
  win.content:SetHeight(math.max(win.y, 1))
  local listH = math.min(win.y, MAX_LIST)
  local most = math.max(0, win.y - listH)
  if win.scroll > most then
    win.scroll = most
    win.content:SetPoint("TOPLEFT", 0, win.scroll)
    win.content:SetPoint("TOPRIGHT", 0, win.scroll)
  end
  win:SetSize(math.max(380, PAD * 2 + LABEL_W + n * COLW), 44 + 6 + 30 + 2 + listH + 8 + 40)
end

function BW:Toggle()
  if not M.db then return end
  if not win then build() end
  if win:IsShown() then win:Hide() else win:Show() end
end

function BW:IsShown() return win and win:IsShown() or false end

---For the harness: the window's rows and the pick strip.
function BW:Parts() return win, palette end
