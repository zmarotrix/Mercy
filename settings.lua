-- Mercy's settings window (design/suite/mercy.html): Frames, Click-casting, Indicators, Buffs, and HealersMate when it's installed. /mercy
-- A small page under NorgannonDB in the game's Settings opens it too.

local Core = NorgannonCore
local M = Mercy
if M.disabled then return end
local UI = Core.UI
local C = UI.C

local Settings = { panes = {} }
M.Settings = Settings

local W, H = 640, 580
local TABS = { { key = "binds", label = "Click-casting" }, { key = "frames", label = "Frames" },
  { key = "indicators", label = "Indicators" }, { key = "buffs", label = "Buffs" } }

---The window's tabs: HealersMate's (bringing its binds over) only when HealersMate is installed.
function Settings.Tabs()
  local tabs = {}
  for i, t in ipairs(TABS) do tabs[i] = t end
  if M.Import and M.Import:Installed() then tabs[#tabs + 1] = { key = "healersmate", label = "HealersMate" } end
  return tabs
end

local win

local function changed(what) M:Changed(what) end
local function opt(key, what) return function() return M.db[key] end, function(v) M.db[key] = v changed(what) end end

-------------------------------------------------------------------------------------------
-- Frames
-------------------------------------------------------------------------------------------

Settings.panes.frames = function(parent)
  local list = UI.SettingsList(parent)
  list:Header("Layout")
  list:Dropdown("Party frames", "A starting point for size and text.", M.UF.LAYOUT_NAMES, opt("layout", "layout"))
  list:Dropdown("Raid frames", nil, M.UF.LAYOUT_NAMES, opt("raidLayout", "layout"))
  list:Dropdown("Raid arrangement", nil, { { "group", "By raid group" }, { "block", "One block" } }, opt("raidBy", "layout"))
  list:Dropdown("Sort the party by", "Applied when combat ends.", { { "role", "Role" }, { "class", "Class" }, { "name", "Name" }, { "none", "Party order" } },
    opt("partySort", "layout"))
  list:Header("Groups")
  local labels = { party = { "Party", "You and your party." }, raid = { "Raid", nil }, tanks = { "Tanks", "Tanks in a raid, in their own frames." },
    pets = { "Pets", "Your pet and your party's." }, target = { "Target", nil }, focus = { "Focus", nil } }
  for _, key in ipairs(M.GROUPS) do
    list:Toggle(labels[key][1], labels[key][2], function() return M:Group(key).on end,
      function(on) M:Group(key).on = on changed("layout") end)
  end
  list:Toggle("Panels behind the groups", "A rounded panel with the group's name.", opt("panels", "layout"))
  list:Toggle("Only when needed", "A group's panel shows only when someone's in it.", opt("hideEmpty", "layout"))
  list:Toggle("Enemies in Target and Focus", "Target and Focus show enemies too, for your Hostile binds (Dispel Magic or Purge on their buffs, say). Off: friendly units only.",
    function() return not M.db.friendlyOnly end, function(on) M.db.friendlyOnly = not on changed("layout") end)
  list:Header("Panel opacity")
  list:Toggle("Same opacity for every group", "Moving any slider below moves them all. Turning this on gives every group the Party's.",
    function() return M.db.syncAlpha end,
    function(on) M.db.syncAlpha = on if on then M:SetPanelAlpha("party", M:Group("party").alpha or 0.88) end list:Refresh() end)
  for _, key in ipairs(M.GROUPS) do
    list:Slider(labels[key][1], nil, 0, 1, 0.05, function() return M:Group(key).alpha or 0.88 end,
      function(v) M:SetPanelAlpha(key, v) if M.db.syncAlpha then list:Refresh() end end, "%.0f%%", 100)
  end
  list:Toggle("Party frames when you're alone", nil, opt("soloParty", "layout"))
  list:Toggle("Hide Blizzard's party and raid frames", "Turning this off takes a /reload.", function() return M.db.hideBlizzard end,
    function(on) M.db.hideBlizzard = on if on then M.Groups:HideBlizzard(true) else M:Print("Blizzard's frames come back after a /reload.") end end)
  list:Toggle("Lock the frames", "Unlocked, drag a group by its name (out of combat). /mercy unlock also shows empty groups, to move them.",
    function() return M.db.locked end, function(on) M:SetLocked(on) end)
  list:Buttons("Test", "Invented players, to place and style the frames.", {
    { "Party", function() M.Test:Toggle(5) end }, { "Raid of 25", function() M.Test:Toggle(25) end }, { "Stop", function() if M.Test.active then M.Test:Stop() end end } })
  list:Buttons("Positions", nil, { { "Reset", function() M.Groups:ResetPositions() end } })
  return list
end

-------------------------------------------------------------------------------------------
-- Click-casting
-------------------------------------------------------------------------------------------

local function spellFromCursor()
  local kind, a, b, c = GetCursorInfo()
  local id
  if kind == "spell" then id = c or b
  elseif kind == "item" then
    local name = M.Plain(M.Fn("C_Item", "GetItemNameByID"), a)
    return name and ("Item: " .. name) or nil
  elseif kind == "macro" then
    local name = M.Plain(GetMacroInfo, a)
    return name and ("Macro: " .. name) or nil
  end
  if not id then return nil end
  local info = M.Plain(M.Fn("C_Spell", "GetSpellInfo"), id)
  local name = type(info) == "table" and info.name or nil
  -- a lower rank dragged from the spellbook (with All Ranks shown) keeps its rank; the best one stays just the name
  local ranks = name and M.Binds:Ranks(name) or {}
  for i, r in ipairs(ranks) do
    if r.id == id and i < #ranks then return ("%s(Rank %d)"):format(name, r.rank) end
  end
  return name
end

-- every kind of bind, for the ? on the Click-casting tab (the README has the same table)
Settings.BIND_HELP = {
  { "Renew", "casts the spell on them (its best rank)" },
  { "Heal(Rank 2)", "a particular rank" },
  { "Buff", "the buff they're missing from you (Buffs tab)" },
  { "Target", "makes them your target" },
  { "Assist", "targets their target" },
  { "Focus", "makes them your focus" },
  { "Menu", "their right-click menu (or Context)" },
  { "Follow", "follows them" },
  { "Role", "a menu to mark their role" },
  { "Role: Tank", "marks them Tank (also Healer, Damage, None)" },
  { "Trinket 1, Trinket 2", "uses the trinket in that slot on them" },
  { "Slot: Chest", "uses what you wear there (any slot: Head, Hands, Main Hand...)" },
  { "Item: name", "uses that item on them, worn or in your bags" },
  { "Macro: name", "runs one of your macros" },
}

-------------------------------------------------------------------------------------------
-- The bind picker (the arrow at a box's right end)
-------------------------------------------------------------------------------------------

local function itemSpell(id)
  local f = M.Fn("C_Item", "GetItemSpell")
  return f and id and M.Plain(f, id) or nil
end

local function itemName(id, link)
  local name = M.Plain(M.Fn("C_Item", "GetItemNameByID"), id)
  return name or (type(link) == "string" and link:match("%[(.-)%]")) or nil
end

local function iconTag(icon)
  return icon and ("|T%s:16:16:0:0:64:64:5:59:5:59|t "):format(tostring(icon)) or ""
end

---Gear you wear that does something when used: { slot, label, name, icon }.
function Settings.UsableGear()
  local out = {}
  local linkOf = M.Fn(nil, "GetInventoryItemLink")
  for _, s in ipairs(M.Binds.SLOTS) do
    local link = linkOf and M.Plain(linkOf, "player", s[1])
    local id = type(link) == "string" and tonumber(link:match("item:(%d+)"))
    if id and itemSpell(id) then
      out[#out + 1] = { slot = s[1], label = s[2], name = itemName(id, link),
        icon = M.Plain(M.Fn(nil, "GetInventoryItemTexture"), "player", s[1]) }
    end
  end
  return out
end

---Items in your bags that do something when used, once each, by name: { name, icon }.
function Settings.UsableBagItems()
  local out, seen = {}, {}
  local slots, info = M.Fn("C_Container", "GetContainerNumSlots"), M.Fn("C_Container", "GetContainerItemInfo")
  if not (slots and info) then return out end
  for bag = 0, 4 do
    for slot = 1, M.Plain(slots, bag) or 0 do
      local i = M.Plain(info, bag, slot)
      local id = type(i) == "table" and i.itemID
      if id and not seen[id] and itemSpell(id) then
        seen[id] = true
        local name = itemName(id, i.hyperlink)
        if name then out[#out + 1] = { name = name, icon = i.iconFileID } end
      end
    end
  end
  table.sort(out, function(a, b) return a.name < b.name end)
  return out
end

---Your macros, account-wide then this character's: { name, icon }.
function Settings.Macros()
  local out = {}
  local count, info = M.Fn(nil, "GetNumMacros"), M.Fn(nil, "GetMacroInfo")
  if not (count and info) then return out end
  local global, char = M.Plain(count)
  local first = rawget(_G, "MAX_ACCOUNT_MACROS") or 120
  local function add(i)
    local name, icon = M.Plain(info, i)
    if name then out[#out + 1] = { name = name, icon = icon } end
  end
  for i = 1, global or 0 do add(i) end
  for i = first + 1, first + (char or 0) do add(i) end
  return out
end

---The picker: onPick(text) gets the bind's text.
function Settings.PickBind(owner, onPick)
  if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
  MenuUtil.CreateContextMenu(owner, function(_, root)
    root:CreateTitle("Bind this button to")
    local actions = root:CreateButton("An action")
    for _, a in ipairs({ { "Buff", "the buff they're missing from you" }, { "Target" }, { "Assist" }, { "Focus" }, { "Menu", "their right-click menu" },
      { "Follow" }, { "Role", "a menu to mark their role" }, { "Role: Tank" }, { "Role: Healer" }, { "Role: Damage" } }) do
      local icon = M.Binds.Icon(a[1])
      local b = actions:CreateButton(iconTag(icon) .. a[1], function() onPick(a[1]) end)
      if a[2] and b.SetTooltip then b:SetTooltip(function(t) GameTooltip_SetTitle(t, a[1]) GameTooltip_AddNormalLine(t, a[2]) end) end
    end
    local gear = root:CreateButton("Gear you wear")
    local worn = Settings.UsableGear()
    for _, g in ipairs(worn) do
      -- by slot, so the bind follows a swap; the item's name shows which it is now
      local text = (g.slot == 13 or g.slot == 14) and g.label or ("Slot: " .. g.label)
      gear:CreateButton(("%s%s  |cff8a8370%s|r"):format(iconTag(g.icon), g.label, g.name or ""), function() onPick(text) end)
    end
    if #worn == 0 then gear:CreateTitle("Nothing you wear has a use") end
    local bags = root:CreateButton("Items in your bags")
    local items = Settings.UsableBagItems()
    for _, it in ipairs(items) do
      bags:CreateButton(iconTag(it.icon) .. it.name, function() onPick("Item: " .. it.name) end)
    end
    if #items == 0 then bags:CreateTitle("No usable items in your bags") end
    local macros = Settings.Macros()
    if #macros > 0 then
      local m = root:CreateButton("A macro")
      for _, mac in ipairs(macros) do m:CreateButton(iconTag(mac.icon) .. mac.name, function() onPick("Macro: " .. mac.name) end) end
    end
    root:CreateDivider()
    root:CreateButton("Nothing", function() onPick("") end)
  end)
end

Settings.panes.binds = function(parent)
  local pane = { set = "friendly", mod = "none", rows = {} }
  local top = CreateFrame("Frame", nil, parent)
  top:SetPoint("TOPLEFT")
  top:SetPoint("TOPRIGHT")
  top:SetHeight(250)
  local lead = UI.Text(top, "body", 13, C.muted)
  lead:SetPoint("TOPLEFT", 0, 0)
  lead:SetPoint("TOPRIGHT", 0, 0)
  lead:SetWordWrap(true)
  lead:SetText("Each mouse button casts on the frame you click. Type or drag a spell, or click the arrow at a box's end to pick an action, " ..
    "gear you wear, an item from your bags or a macro. Changes in combat apply when it ends.")
  local sets = UI.Segmented(top, { { key = "friendly", label = "Friendly" }, { key = "hostile", label = "Hostile" } }, function(key)
    pane.set = key pane:Fill()
  end, 22)
  sets:SetPoint("TOPLEFT", lead, "BOTTOMLEFT", 0, -12)
  local mods = {}
  for _, m in ipairs(M.Binds.MODS) do mods[#mods + 1] = { m.key, m.label } end
  local modDrop = UI.Dropdown(top, mods, function(v) pane.mod = v pane:Fill() end)
  modDrop:SetPoint("LEFT", sets, "RIGHT", 14, 0)
  modDrop:SetWidth(170)
  modDrop:SetValue("none", true)
  -- what you can type in a box, beyond a spell's name
  -- a link you can read, not a bare "?": players asked how to bind trinkets with this in front of them
  local help = CreateFrame("Button", nil, top)
  help:SetHeight(22)
  help:SetPoint("LEFT", modDrop, "RIGHT", 12, 0)
  help.ring = UI.Icon(help, "circle", 18, C.lineStrong)
  help.ring:SetPoint("LEFT", 0, 0)
  help.mark = UI.Text(help, "title", 12, C.goldSoft)
  help.mark:SetPoint("CENTER", help.ring, "CENTER", 0, 1)
  help.mark:SetText("?")
  help.text = UI.Text(help, "body", 13, C.goldSoft)
  help.text:SetPoint("LEFT", help.ring, "RIGHT", 6, 0)
  help.text:SetText("What can a bind be?")
  help:SetWidth(24 + math.max(help.text:GetStringWidth() or 0, 120))
  help:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("What a bind can be", 1, 1, 1)
    for _, row in ipairs(Settings.BIND_HELP) do GameTooltip:AddDoubleLine(row[1], row[2], 1, 0.82, 0, 0.9, 0.9, 0.9) end
    GameTooltip:AddLine("Capitals don't matter. Hover a frame to see what each button does on it.", 0.66, 0.63, 0.54, true)
    GameTooltip:Show()
  end)
  help:SetScript("OnLeave", function() GameTooltip:Hide() end)
  for i, b in ipairs(M.Binds.BUTTONS) do
    local label = UI.Text(top, "body", 14, C.text)
    label:SetPoint("TOPLEFT", sets, "BOTTOMLEFT", 0, -16 - (i - 1) * 30)
    label:SetWidth(90)
    label:SetText(b.label)
    -- the suite's text box (Core's UI.Input), not Blizzard's template: same look as every other window
    local field = UI.Input(top)
    field:SetSize(290, 22)
    field:SetPoint("LEFT", label, "RIGHT", 10, 0)
    local box = field.edit
    box:SetFontObject(UI.Font("body", 13))
    -- the spell's icon inside the box, as HealersMate shows it, and a soft red for a name that matches nothing you have
    box:SetTextInsets(22, 26, 0, 0)
    -- a spell with ranks gets a rank picker at the box's right end: Best, or the one rank you want
    box.rank = CreateFrame("Button", nil, field)
    box.rank:SetSize(54, 18)
    -- the picker at the box's right end: every kind of bind, your on-use gear, usable bag items and macros
    box.pick = CreateFrame("Button", nil, field)
    box.pick:SetSize(20, 18)
    box.pick:SetPoint("RIGHT", field, "RIGHT", -3, 0)
    box.pick:SetFrameLevel(box:GetFrameLevel() + 2)
    box.pick.hover = box.pick:CreateTexture(nil, "HIGHLIGHT")
    box.pick.hover:SetAllPoints()
    box.pick.hover:SetColorTexture(1, 1, 1, 0.08)
    box.pick.icon = UI.Icon(box.pick, "chevron", 12, C.goldSoft)
    box.pick.icon:SetPoint("CENTER")
    box.pick:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine("Pick a bind", 1, 1, 1)
      GameTooltip:AddLine("Target, Buff, Menu and the other actions; gear you wear with a use; usable items in your bags; your macros.", 0.9, 0.9, 0.9, true)
      GameTooltip:Show()
    end)
    box.pick:SetScript("OnLeave", function() GameTooltip:Hide() end)
    box.rank:SetPoint("RIGHT", box.pick, "LEFT", -2, 0)
    box.rank:SetFrameLevel(box:GetFrameLevel() + 2)
    box.rank.bg = box.rank:CreateTexture(nil, "BACKGROUND")
    box.rank.bg:SetAllPoints()
    box.rank.bg:SetColorTexture(1, 1, 1, 0.06)
    box.rank.hover = box.rank:CreateTexture(nil, "HIGHLIGHT")
    box.rank.hover:SetAllPoints()
    box.rank.hover:SetColorTexture(1, 1, 1, 0.08)
    box.rank.text = UI.Text(box.rank, "body", 12, C.goldSoft)
    box.rank.text:SetPoint("CENTER", 0, 0)
    box.rank:Hide()
    local function setRank(rank)
      local name = M.Binds.SplitRank(box:GetText())
      if not name then return end
      box:SetText(rank and ("%s(Rank %d)"):format(name, rank) or name)
      box:GetScript("OnEnterPressed")(box)
    end
    box.rank:SetScript("OnClick", function(self)
      local name, current = M.Binds.SplitRank(box:GetText())
      local ranks = M.Binds:Ranks(name)
      if MenuUtil and MenuUtil.CreateContextMenu then
        MenuUtil.CreateContextMenu(self, function(_, root)
          root:CreateTitle(name)
          root:CreateRadio("Best rank", function() return current == nil end, function() setRank(nil) end)
          for _, r in ipairs(ranks) do
            local label = ("Rank %d"):format(r.rank) .. (r.level > 1 and ("  (level %d)"):format(r.level) or "")
            root:CreateRadio(label, function() return current == r.rank end, function() setRank(r.rank) end)
          end
        end)
      else   -- no menus on this client: each click steps to the next rank, then back to Best
        local nextRank = (current or 0) + 1
        setRank(ranks[#ranks] and nextRank <= ranks[#ranks].rank and nextRank or nil)
      end
    end)
    box.rank:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine("Rank", 1, 1, 1)
      GameTooltip:AddLine("Best casts your highest rank. Pick a lower one for a cheaper, smaller heal.", 0.9, 0.9, 0.9, true)
      GameTooltip:Show()
    end)
    box.rank:SetScript("OnLeave", function() GameTooltip:Hide() end)
    box.icon = box:CreateTexture(nil, "OVERLAY")
    box.icon:SetSize(18, 18)
    box.icon:SetPoint("LEFT", box, "LEFT", 0, 0)
    box.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    box:SetScript("OnTextChanged", function(self)
      local icon, ok, own = M.Binds.Icon(self:GetText())
      if icon then
        self.icon:SetTexture(icon)
        if own then
          self.icon:SetTexCoord(0, 1, 0, 1)
          self.icon:SetVertexColor(C.goldSoft[1], C.goldSoft[2], C.goldSoft[3])
        else
          self.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
          self.icon:SetVertexColor(1, 1, 1)
        end
        self.icon:Show()
      else
        self.icon:Hide()
      end
      if ok then self:SetTextColor(1, 1, 1) else self:SetTextColor(1, 0.55, 0.5) end
      local a = M.Binds.Parse(self:GetText())
      local name, rank = M.Binds.SplitRank(a and a.isSpell and a.spell or nil)
      local ranks = name and M.Binds:Ranks(name) or {}
      if #ranks >= 2 then
        self.rank.text:SetText(rank and ("Rank %d"):format(rank) or "Best")
        self.rank:Show()
        self:SetTextInsets(22, 82, 0, 0)
      else
        self.rank:Hide()
        self:SetTextInsets(22, 26, 0, 0)
      end
    end)
    local function save(self)
      local text = self:GetText()
      if text ~= (M.Binds:Get(pane.set, pane.mod, b.key) or "") then
        M.Binds:Set(pane.set, pane.mod, b.key, text)
        if pane.FillShelf then pane:FillShelf() end
        if M.InCombat() then M:Print("Saved. It works once combat ends.") end
      end
    end
    box:SetScript("OnEnterPressed", function(self) save(self) self:ClearFocus() end)
    box:SetScript("OnEditFocusLost", save)
    box:SetScript("OnEscapePressed", function(self) self:SetText(M.Binds:Get(pane.set, pane.mod, b.key) or "") self:ClearFocus() end)
    box:SetScript("OnReceiveDrag", function(self)
      local text = spellFromCursor()
      if text then self:SetText(text) save(self) ClearCursor() end
    end)
    box:HookScript("OnMouseUp", function(self) if GetCursorInfo() then self:GetScript("OnReceiveDrag")(self) end end)
    box.pick:SetScript("OnClick", function(self)
      Settings.PickBind(self, function(text)
        box:SetText(text)
        save(box)
        box:ClearFocus()
      end)
    end)
    pane.rows[i] = box
  end
  -- beside the boxes: your spells that aren't bound yet. Drag one onto a box, or click it to fill the first empty box.
  local SHELF_COLS, SHELF_SIZE, SHELF_GAP, SHELF_MAX = 6, 28, 4, 18
  local shelf = CreateFrame("Frame", nil, top)
  shelf:SetPoint("TOPLEFT", pane.rows[1], "TOPRIGHT", 18, 0)
  shelf:SetSize(SHELF_COLS * (SHELF_SIZE + SHELF_GAP), 140)
  shelf.title = UI.Text(shelf, "title", 13, C.goldSoft)
  shelf.title:SetPoint("BOTTOMLEFT", shelf, "TOPLEFT", 0, 4)
  shelf.title:SetText("Not bound yet")
  shelf.empty = UI.Text(shelf, "body", 12, C.muted)
  shelf.empty:SetPoint("TOPLEFT", 0, -2)
  shelf.empty:SetWidth(SHELF_COLS * (SHELF_SIZE + SHELF_GAP) - SHELF_GAP)
  shelf.empty:SetWordWrap(true)
  shelf.more = UI.Text(shelf, "body", 11, C.faint)
  shelf.buttons = {}
  local function firstEmpty()
    for _, b in ipairs(M.Binds.BUTTONS) do
      if not M.Binds:Get(pane.set, pane.mod, b.key) then return b.key end
    end
  end
  local function shelfButton(i)
    local s = CreateFrame("Button", nil, shelf)
    s:SetSize(SHELF_SIZE, SHELF_SIZE)
    s:SetPoint("TOPLEFT", ((i - 1) % SHELF_COLS) * (SHELF_SIZE + SHELF_GAP), -math.floor((i - 1) / SHELF_COLS) * (SHELF_SIZE + SHELF_GAP))
    s.edge = s:CreateTexture(nil, "BACKGROUND")
    s.edge:SetAllPoints()
    s.edge:SetColorTexture(0, 0, 0, 1)
    s.icon = s:CreateTexture(nil, "ARTWORK")
    s.icon:SetPoint("TOPLEFT", 1, -1)
    s.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    s.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    s.glow = s:CreateTexture(nil, "HIGHLIGHT")
    s.glow:SetAllPoints(s.icon)
    s.glow:SetColorTexture(1, 1, 1, 0.18)
    s:RegisterForDrag("LeftButton")
    s:SetScript("OnDragStart", function(self)
      local pick = M.Fn("C_Spell", "PickupSpell") or M.Fn(nil, "PickupSpell")
      if pick and self.spell then pcall(pick, self.spell.id) end
    end)
    s:SetScript("OnClick", function(self)
      local key = firstEmpty()
      if not (key and self.spell) then M:Print("Every button is bound for this modifier: drag the spell onto the one to replace.") return end
      M.Binds:Set(pane.set, pane.mod, key, self.spell.name)
      pane:Fill()
    end)
    s:SetScript("OnEnter", function(self)
      if not self.spell then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      if not M.Set(GameTooltip, "SetSpellByID", self.spell.id) then GameTooltip:AddLine(self.spell.name, 1, 1, 1) end
      GameTooltip:AddLine("Drag onto a box, or click to put it in the first empty one.", M.ACCENT[1], M.ACCENT[2], M.ACCENT[3], true)
      GameTooltip:Show()
    end)
    s:SetScript("OnLeave", function() GameTooltip:Hide() end)
    shelf.buttons[i] = s
    return s
  end
  function pane:FillShelf()
    local list = M.Binds:Unbound(self.set)
    for i = 1, math.max(#shelf.buttons, math.min(#list, SHELF_MAX)) do
      local spell = list[i]
      local s = shelf.buttons[i] or (spell and i <= SHELF_MAX and shelfButton(i))
      if s then
        s.spell = i <= SHELF_MAX and spell or nil
        if s.spell then s.icon:SetTexture(spell.icon) s:Show() else s:Hide() end
      end
    end
    shelf.empty:SetText(#list == 0 and (self.set == "hostile" and "Every harmful spell you know is bound." or "Every healing and helpful spell you know is bound.") or "")
    local extra = #list - SHELF_MAX
    shelf.more:ClearAllPoints()
    shelf.more:SetPoint("TOPLEFT", 0, -math.ceil(SHELF_MAX / SHELF_COLS) * (SHELF_SIZE + SHELF_GAP))
    shelf.more:SetText(extra > 0 and ("and " .. extra .. " more") or "")
  end

  function pane:Fill()
    sets:Select(self.set, true)
    for i, b in ipairs(M.Binds.BUTTONS) do self.rows[i]:SetText(M.Binds:Get(self.set, self.mod, b.key) or "") end
    self:FillShelf()
  end

  local holder = CreateFrame("Frame", nil, parent)
  holder:SetPoint("TOPLEFT", top, "BOTTOMLEFT", -12, 0)
  holder:SetPoint("BOTTOMRIGHT", 12, 0)
  local list = UI.SettingsList(holder)
  list:Header("Casting")
  list:Dropdown("Cast on", nil, { { "up", "Mouse up" }, { "down", "Mouse down" } }, opt("castOn", "binds"))
  list:Toggle("Resurrect the dead", "A spell click on a dead player casts your resurrection instead. Druids use Rebirth in combat only, Revive otherwise.", opt("autoRes", "binds"))
  list:Toggle("Party keys follow the frames", "Your Target Self and Target Party Member keys (F1 to F5) pick the party frames top to bottom, in the order Mercy shows them.",
    function() return M.db.partyKeys end, function(on) M.db.partyKeys = on M.Groups:BindPartyKeys() end)
  list:Toggle("Also target them", "Every spell click also makes them your target.", opt("autoTarget", "binds"))
  list:Toggle("Spells tooltip", "Your binds, and casts left on your mana, when you hover a frame.", opt("spellsTooltip"))
  list:Toggle("The game's unit tooltip", "Also makes [@mouseover] in your macros work on our frames.", opt("unitTooltip"))
  function pane:Refresh() self:Fill() list:Refresh() end
  pane.list = list
  return pane
end

-------------------------------------------------------------------------------------------
-- Indicators
-------------------------------------------------------------------------------------------

Settings.panes.indicators = function(parent)
  local list = UI.SettingsList(parent)
  list:Header("Debuffs you can remove")
  list:Dropdown("Highlight", "How a frame lights up when it has a debuff you can remove. Blizzard style is the game's own raid frame display, "
    .. "drawn by the game on Mercy's frames, and works in combat. Mercy's border is out of combat only (add-ons can't read auras in combat), "
    .. "so in combat Blizzard's takes over either way.",
    { { "blizzard", "Blizzard style" }, { "mercy", "Mercy's border" } }, opt("highlight"))
  list:Dropdown("Show", "\"Anything\" also lights debuffs someone else in your group can remove: for raid leaders.",
    { { "mine", "Only mine" }, { "any", "Anything dispellable" } }, opt("dispelScope"))
  list:Toggle("Debuff icons", "In combat Blizzard's own code draws them on our frames, with boss mechanics add-ons can't see.", opt("debuffIcons"))
  list:Slider("Most debuff icons", nil, 1, 5, 1, function() return M.db.maxDebuffs end, function(v) M.db.maxDebuffs = v changed() end, "%.0f", 1)
  list:Toggle("Your buffs", "Your HoTs and buffs on each person, with their time, bottom right. In combat Blizzard's own code draws them.", opt("myBuffs"))
  list:Slider("Most buff icons", nil, 1, 5, 1, function() return M.db.maxBuffs end, function(v) M.db.maxBuffs = v changed() end, "%.0f", 1)
  list:Header("Health")
  list:Dropdown("Bar colour", nil, { { "class", "Class" }, { "green", "Green" }, { "gradient", "Green to red" } }, opt("color"))
  list:Dropdown("Name colour", nil, { { "class", "Class" }, { "white", "White" } }, opt("nameColor", "layout"))
  list:Dropdown("Text", nil, { { "current", "Current health" }, { "missing", "Missing health" }, { "percent", "Percent" }, { "none", "None" } }, opt("text"))
  list:Toggle("Short numbers", "1.3K instead of 1339. Handy in big raids with big health pools.", opt("shortNumbers"))
  list:Dropdown("Mana bar", nil, { { "healers", "Healers only" }, { "all", "Everyone" }, { "none", "None" } }, opt("power", "layout"))
  list:Toggle("Fade out of range", "Beyond 40 yards. The game hides range in combat but lets a frame fade by it.", opt("range"))
  list:Slider("Faded to", nil, 0.1, 0.9, 0.05, function() return M.db.rangeAlpha end, function(v) M.db.rangeAlpha = v changed() end, "%.0f%%", 100)
  list:Toggle("Overhealing", "Heals on the way that are more than they're missing run past the end of the health bar in amber, up to a quarter of a bar.", opt("overheal", "layout"))
  list:Toggle("Low health", "A red pulse below a quarter of their health.", opt("lowHealth"))
  list:Toggle("Aggro", "A red border on anyone a monster is attacking.", opt("aggro"))
  list:Header("What the client allows here")
  list:Buttons("Check", "Says in chat whether Mercy's highlight and Blizzard's aura drawing are working on this client.",
    { { "Status", function() M:PrintStatus() end } })
  return list
end

-------------------------------------------------------------------------------------------
-- Buffs: who needs yours, and which ones Mercy tracks
-------------------------------------------------------------------------------------------

Settings.panes.buffs = function(parent)
  local list = UI.SettingsList(parent)
  list:Header("Who needs your buffs")
  list:Toggle("Buff reminders", "Out of combat (the game hides buff names in combat), small icons on each frame's top right.",
    opt("buffReminders"))
  list:Dropdown("Show icons for", "What's missing: the buffs someone needs from you. What they have: the ones they've got.",
    { { "missing", "What's missing" }, { "buffed", "What they have" } }, opt("buffShow"))
  list:Toggle("Rebuff button", "Under the group: each click casts the buff on the next person who needs it, or the party version when three need it.",
    opt("rebuffButton"))
  list:Slider("Rebuff when less than", nil, 1, 15, 1, function() return M.db.rebuffMinutes end,
    function(v) M.db.rebuffMinutes = v changed() end, "%.0f min", 1)
  list:Toggle("Downrank buffs for low levels", "A buff rank can't go on anyone more than 10 levels below it (\"Target is too low level\"). "
    .. "The rebuff button, Buff binds and buffs you've bound by name use the best rank that lands. A rank you typed is kept.",
    opt("downrank", "binds"))

  list:Header("Tracked buffs")
  for _, e in ipairs(M.Buffs:All()) do
    local choices = {}
    for _, w in ipairs(M.Buffs.WHO) do choices[#choices + 1] = w end
    if e.custom then choices[#choices + 1] = { "remove", "Remove" } end
    local desc = e.custom and (e.known and "Added by you." or "Added by you. You can't cast it, so it's tracked but not on the rebuff button.") or nil
    list:Dropdown(e.name, desc, choices, function() return e.who end, function(who)
      M.Buffs:SetWho(e, who)
      e.who = who
      if who == "remove" then Settings:Rebuild("buffs") end
    end)
  end

  -- adding one: type its name or drag it from your spellbook
  local row = list:Buttons("Add a buff", "Type its name or drag it here from your spellbook, then Add. Any buff works: Fear Ward, Power Infusion, Amplify Magic.",
    { { "Add", function() end } })
  local holder = row.control
  local field = UI.Input(holder)
  field:SetSize(110, 22)
  field:SetPoint("RIGHT", holder.button1, "LEFT", -8, 0)
  local box = field.edit
  box:SetFontObject(UI.Font("body", 12))
  local function add()
    local name = box:GetText()
    if M.Buffs:Add(name) then
      box:SetText("")
      Settings:Rebuild("buffs")
    elseif strtrim(name or "") ~= "" then
      M:Print(name .. " is already tracked.")
    end
  end
  holder.button1:SetScript("OnClick", add)
  box:SetScript("OnEnterPressed", function(self) add() self:ClearFocus() end)
  box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  box:SetScript("OnReceiveDrag", function(self)
    local text = spellFromCursor()
    if text then self:SetText(text) ClearCursor() add() end
  end)
  return list
end

-------------------------------------------------------------------------------------------
-- HealersMate
-------------------------------------------------------------------------------------------

Settings.panes.healersmate = function(parent)
  local pane = {}
  local text = UI.Text(parent, "body", 14, C.text)
  text:SetPoint("TOPLEFT", 0, 0)
  text:SetPoint("TOPRIGHT", 0, 0)
  text:SetWordWrap(true)
  text:SetJustifyV("TOP")
  local use = UI.Button(parent, "Use them", "primary", function()
    M.Import:FromHealersMate(true)
    pane:Refresh()
  end)
  use:SetSize(110, 24)
  use:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -12)
  local note = UI.Text(parent, "body", 12, C.muted)
  note:SetPoint("TOPLEFT", use, "BOTTOMLEFT", 0, -16)
  note:SetWidth(W - 60)
  note:SetWordWrap(true)
  note:SetText("Or paste a HealersMate export string (from its Share tab, or /hm export):")
  local field = UI.Input(parent)
  field:SetSize(440, 24)
  field:SetPoint("TOPLEFT", note, "BOTTOMLEFT", 0, -8)
  local box = field.edit
  box:SetFontObject(UI.Font("body", 13))
  local go = UI.Button(parent, "Import", "quiet", function()
    if M.Import:FromString(box:GetText()) then box:SetText("") end
  end)
  go:SetSize(80, 22)
  go:SetPoint("LEFT", field, "RIGHT", 10, 0)
  box:SetScript("OnEnterPressed", function() go:Click() end)
  box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  function pane:Refresh()
    local s = M.Import:Summary()
    if s then
      local lines = { "HealersMate is installed. For this character it has:",
        ("  •  %d binds (friendly and hostile)%s"):format(s.binds, s.ranks > 0 and (", " .. s.ranks .. " with ranks") or ""),
        s.party and ("  •  Party layout \"%s\", which becomes %s"):format(s.party, M.Import.LAYOUTS[s.party] or "standard") or nil,
        s.raid and ("  •  Raid layout \"%s\", which becomes %s"):format(s.raid, M.Import.LAYOUTS[s.raid] or "compact") or nil,
        s.extraDebuffs > 0 and ("  •  %d extra tracked debuffs (Mercy can't use names in combat, so these aren't brought over)"):format(s.extraDebuffs) or nil,
        "", "\"Use them\" copies these to Mercy and turns HealersMate off for this character from your next /reload. HealersMate's own files aren't changed. Frame positions aren't brought over." }
      local out = {}
      for i = 1, 9 do if lines[i] then out[#out + 1] = lines[i] end end
      text:SetText(table.concat(out, "\n"))
      use:Show()
    else
      text:SetText(M.char.importedFrom and ("Your binds came from " .. M.char.importedFrom .. ".") or
        "HealersMate isn't loaded, so Mercy can't read its saved settings. Turn it on and /reload to bring them over, or paste an export string below.")
      use:Hide()
    end
  end
  return pane
end

-------------------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------------------

---Descriptions wrap onto as many lines as they need. The Core's settings rows ask for wrapping, but in game they came out as one
---truncated line: so allow several lines explicitly, and lay the list out again once the pane has its real width.
local function wrapDescriptions(list)
  if not (list and list.rows) then return end
  for _, r in ipairs(list.rows) do
    if r.desc then
      r.desc:SetWordWrap(true)
      if r.desc.SetMaxLines then r.desc:SetMaxLines(6) end
    end
  end
  if list.Layout then list:Layout() end
end

local function show(key)
  for k, pane in pairs(Settings.built or {}) do pane.frame:SetShown(k == key) end
  local p = Settings.built[key]
  if not p then
    local frame = CreateFrame("Frame", nil, win.paneArea)
    frame:SetAllPoints()
    p = Settings.panes[key](frame)
    p.frame = frame
    Settings.built[key] = p
  end
  p.frame:Show()
  if p.Refresh then p:Refresh() end
  local list = p.rows and p or p.list
  wrapDescriptions(list)
  if C_Timer and C_Timer.After then C_Timer.After(0.05, function() wrapDescriptions(list) end) end
end

local function build()
  win = UI.Window({ name = "MercySettings", addon = "mercy", title = "Mercy", sub = "Settings", width = W, height = H, footer = true })
  win:SetAccent("mercy")
  win:Hide()
  Settings.built = {}
  Settings.hasHealersMate = M.Import and M.Import:Installed()
  win.tabs = UI.Tabs(win.body, Settings.Tabs(), function(key) Settings.tab = key show(key) end)
  win.tabs:SetPoint("TOPLEFT")
  win.tabs:SetPoint("TOPRIGHT")
  win.tabs:ApplyAccent(UI.Accent("mercy"))
  win.paneArea = CreateFrame("Frame", nil, win.body)
  win.paneArea:SetPoint("TOPLEFT", win.tabs, "BOTTOMLEFT", 14, -10)
  win.paneArea:SetPoint("BOTTOMRIGHT", -14, 10)
  win.footerText:SetText("/mercy test shows invented players  ·  /mercy unlock to move the frames")
end

function Settings:Open(tab)
  if not M.db then return end
  if not win then build() end
  if tab == "healersmate" and not self.hasHealersMate then
    M:Print("HealersMate isn't installed, so there's nothing to bring over. A HealersMate export string still works: /mercy import HM2|...")
    tab = nil
  end
  if tab and self.panes[tab] then self.tab = tab end
  self.tab = self.tab or TABS[1].key
  win.tabs:Select(self.tab, true)
  win:Show()
  show(self.tab)
end

---A pane whose rows depend on data (the buff list): drop it and build it again.
function Settings:Rebuild(key)
  local p = self.built and self.built[key]
  if p then
    p.frame:Hide()
    self.built[key] = nil
  end
  if win and win:IsShown() and self.tab == key then show(key) end
end

function Settings:Refresh()
  if not (win and win:IsShown() and self.built) then return end
  local p = self.built[self.tab]
  if p and p.Refresh then p:Refresh() end
end

Core:OnLogin(function()
  if not M.db then return end
  local page = CreateFrame("Frame")
  page:Hide()
  local list = UI.SettingsList(page)
  list:Header("Mercy")
  list:Buttons("Settings", "Mercy's own window: frames, click-casting, indicators and buffs.", { { "Open", function() M:OpenSettings() end } })
  page:SetScript("OnShow", function() list:Refresh() end)
  M:AddSettingsPage(page)

  local function perf(label, tbl, method) Core:RegisterPerf("Mercy: " .. label, tbl, method, "mercy") end
  perf("frame update", M.UF, "Update")
  perf("health", M.UF, "UpdateHealth")
  perf("debuffs", M.Auras, "UpdateUnit")
  perf("range", M.UF, "UpdateRange")
end)
