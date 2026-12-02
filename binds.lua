-- Click-casting: what each mouse button and modifier does on a frame, as secure attributes.
--
-- Friendly binds use the plain suffix ("shift-type1"). Clicking an enemy remaps the button through "*harmbutton1" to
-- "hostile1", so hostile binds live under "-hostile1" (SecureTemplates.lua, GetConvertedButtonUnitAndActionType).
-- Attributes can only change out of combat, so ApplyAll waits for it to end.

local Core = NorgannonCore
local M = Mercy
if M.disabled then return end

local Binds = {}
M.Binds = Binds

Binds.MODS = {
  { key = "none", prefix = "", label = "No modifier" },
  { key = "shift", prefix = "shift-", label = "Shift" },
  { key = "ctrl", prefix = "ctrl-", label = "Ctrl" },
  { key = "alt", prefix = "alt-", label = "Alt" },
  { key = "ctrl-shift", prefix = "ctrl-shift-", label = "Ctrl+Shift" },
  { key = "alt-shift", prefix = "alt-shift-", label = "Alt+Shift" },
  { key = "alt-ctrl", prefix = "alt-ctrl-", label = "Alt+Ctrl" },
  { key = "alt-ctrl-shift", prefix = "alt-ctrl-shift-", label = "Alt+Ctrl+Shift" },
}
Binds.BUTTONS = {
  { key = "Left", suffix = "1", click = "LeftButton", label = "Left" },
  { key = "Middle", suffix = "3", click = "MiddleButton", label = "Middle" },
  { key = "Right", suffix = "2", click = "RightButton", label = "Right" },
  { key = "Button4", suffix = "4", click = "Button4", label = "Back" },        -- the side buttons, as most mice name them
  { key = "Button5", suffix = "5", click = "Button5", label = "Forward" },
}
Binds.SETS = { "friendly", "hostile" }
Binds.SPECIAL = { "Target", "Assist", "Focus", "Context", "Follow", "Buff", "Role", "Role: Tank", "Role: Healer", "Role: Damage", "Role: None" }

Binds.RES = { PRIEST = "Resurrection", PALADIN = "Redemption", SHAMAN = "Ancestral Spirit", DRUID = "Revive" }
Binds.BATTLE_RES = { DRUID = "Rebirth" }   -- cast on the dead in combat only: it has a long cooldown

local DEFAULTS = {
  PRIEST = { none = { Left = "Flash Heal", Right = "Renew", Middle = "Dispel Magic" },
    shift = { Left = "Greater Heal", Right = "Power Word: Shield", Middle = "Cure Disease" }, ctrl = { Left = "Target", Right = "Context" } },
  DRUID = { none = { Left = "Healing Touch", Right = "Rejuvenation", Middle = "Remove Curse" },
    shift = { Left = "Regrowth", Middle = "Abolish Poison" }, ctrl = { Left = "Target", Right = "Context" } },
  PALADIN = { none = { Left = "Flash of Light", Right = "Holy Light", Middle = "Cleanse" },
    shift = { Right = "Blessing of Protection" }, ctrl = { Left = "Target", Right = "Context" } },
  SHAMAN = { none = { Left = "Lesser Healing Wave", Right = "Healing Wave", Middle = "Cure Poison" },
    shift = { Left = "Chain Heal", Middle = "Cure Disease" }, ctrl = { Left = "Target", Right = "Context" } },
}

local function emptySet()
  local t = {}
  for _, mod in ipairs(Binds.MODS) do t[mod.key] = {} end
  return t
end

function Binds:Empty()
  return { friendly = emptySet(), hostile = emptySet() }
end

function Binds:Defaults(class)
  local b = self:Empty()
  local d = DEFAULTS[class]
  if d then
    for mod, buttons in pairs(d) do
      for btn, text in pairs(buttons) do b.friendly[mod][btn] = text end
    end
  else
    b.friendly.none.Left, b.friendly.none.Right = "Target", "Context"
  end
  b.hostile.none.Left, b.hostile.none.Right = "Target", "Context"
  -- stripping an enemy's magic buffs from the Target frame, on the same button as your dispel
  local strip = ({ PRIEST = "Dispel Magic", SHAMAN = "Purge" })[class]
  if strip then b.hostile.none.Middle = strip end
  return b
end

function Binds:InitChar()
  local c = M.char
  if type(c.binds) ~= "table" then
    c.binds = self:Defaults(M.PlayerClass())
    c.freshBinds = true
  end
  for _, set in ipairs(self.SETS) do
    c.binds[set] = c.binds[set] or {}
    for _, mod in ipairs(self.MODS) do c.binds[set][mod.key] = c.binds[set][mod.key] or {} end
  end
end

function Binds:Get(set, mod, btn)
  local b = M.char.binds[set]
  return b and b[mod] and b[mod][btn]
end

function Binds:Set(set, mod, btn, text)
  text = text and strtrim(text) or nil
  if text == "" then text = nil end
  M.char.binds[set][mod][btn] = text
  M.char.freshBinds = nil
  self:ApplyAll()
end

-------------------------------------------------------------------------------------------
-- What a bind means
-------------------------------------------------------------------------------------------

local ROLE = { tank = "TANK", healer = "HEALER", damage = "DAMAGER", dps = "DAMAGER", none = "NONE" }

-- the equipment slots, by the game's numbers: "Slot: Chest" uses whatever you wear there, so a swap doesn't break the bind
Binds.SLOTS = { { 1, "Head" }, { 2, "Neck" }, { 3, "Shoulder" }, { 4, "Shirt" }, { 5, "Chest" }, { 6, "Waist" }, { 7, "Legs" },
  { 8, "Feet" }, { 9, "Wrist" }, { 10, "Hands" }, { 11, "Finger 1" }, { 12, "Finger 2" }, { 13, "Trinket 1" }, { 14, "Trinket 2" },
  { 15, "Back" }, { 16, "Main Hand" }, { 17, "Off Hand" }, { 18, "Ranged" }, { 19, "Tabard" } }
local SLOT_LABEL, SLOT_BY_NAME = {}, { shoulders = 3, belt = 6, boots = 8, bracers = 9, wrists = 9, gloves = 10, ["ring 1"] = 11,
  ["ring 2"] = 12, cloak = 15, weapon = 16, mainhand = 16, offhand = 17, shield = 17, wand = 18 }
for _, s in ipairs(Binds.SLOTS) do
  SLOT_LABEL[s[1]] = s[2]
  SLOT_BY_NAME[string.lower(s[2])] = s[1]
end

---A bind's text as an action: { type, spell | item | macro | macrotext } for secure actions, or { role = ... } for
---the role binds, which run as ordinary code after the click.
function Binds.Parse(text)
  if type(text) ~= "string" then return nil end
  text = strtrim(text)
  if text == "" then return nil end
  local lower = string.lower(text)
  if lower == "target" then return { type = "target", label = "Target" } end
  if lower == "assist" then return { type = "assist", label = "Assist" } end
  if lower == "focus" then return { type = "focus", label = "Focus" } end
  if lower == "context" or lower == "menu" then return { type = "togglemenu", label = "Menu" } end
  if lower == "follow" then return { type = "macro", follow = true, label = "Follow" } end
  if lower == "buff" then return { type = "spell", buff = true, label = "Buff" } end
  if lower == "role" or lower == "set role" then return { role = "menu", label = "Role" } end
  local role = lower:match("^role:%s*(%a+)$")
  if role and ROLE[role] then return { role = ROLE[role], label = text } end
  -- your trinkets by slot, so a swap doesn't break the bind
  local trinket = lower:match("^trinket%s*([12])$")
  if trinket then return { type = "item", item = tostring(12 + tonumber(trinket)), slot = 12 + tonumber(trinket), label = "Trinket " .. trinket } end
  local slotText = lower:match("^slot:%s*(.-)%s*$")
  if slotText then
    local n = SLOT_BY_NAME[slotText] or tonumber(slotText)
    if n and SLOT_LABEL[n] then return { type = "item", item = tostring(n), slot = n, label = "Slot: " .. SLOT_LABEL[n] } end
  end
  local item = text:match("^[Ii][Tt][Ee][Mm]:%s*(.+)$")
  if item then return { type = "item", item = item, label = item } end
  local macro = text:match("^[Mm][Aa][Cc][Rr][Oo]:%s*(.+)$")
  if macro then return { type = "macro", macro = macro, label = macro } end
  return { type = "spell", spell = text, label = text, isSpell = true }
end

-- icons for the binds that aren't spells: the gear is the suite's own (drawn uncropped and tinted), the rest are game icons
local SPECIAL_ICONS = {
  target = "Interface\\Icons\\Ability_Hunter_SniperShot",
  assist = "Interface\\Icons\\Ability_Hunter_MarkedForDeath",
  focus = "Interface\\Icons\\Ability_TownWatch",
  togglemenu = "Interface\\AddOns\\NorgannonDB_Core\\media\\ui\\gear",
  follow = "Interface\\Icons\\Ability_Rogue_Sprint",
  role = "Interface\\Icons\\INV_Misc_GroupLooking",
}

---What a bind's text looks like: its icon (nil if none), whether it matches something you have, and whether the icon is one of
---the suite's own (drawn whole and tinted, not cropped like a spell icon). Spells come from your spellbook, items by name, macros
---from your macro list.
function Binds.Icon(text)
  local special = Binds.Parse(text)
  if special and not special.isSpell and not special.item and not special.macro then
    if special.buff then
      local first = M.Buffs and M.Buffs:Active()[1]
      return first and first.icon or 136078, true, false
    end
    local key = special.role and "role" or (special.follow and "follow") or special.type
    return SPECIAL_ICONS[key], true, key == "togglemenu"
  end
  local a = Binds.Parse(text)
  if not a then return nil, true end
  if a.isSpell then
    local info = M.Plain(M.Fn("C_Spell", "GetSpellInfo"), (a.spell:gsub("%s*%(.-%)%s*$", "")))
    if type(info) == "table" then return info.iconID or info.originalIconID, true end
    return nil, false
  end
  if a.slot then
    local icon = M.Plain(M.Fn(nil, "GetInventoryItemTexture"), "player", a.slot)
    return icon or 136243, icon ~= nil
  end
  if a.item then
    local id, _, _, _, icon = M.Plain(M.Fn("C_Item", "GetItemInfoInstant"), a.item)
    return icon, id ~= nil
  end
  if a.macro then
    local name, icon = M.Plain(M.Fn(nil, "GetMacroInfo"), a.macro)
    return icon, name ~= nil
  end
  return nil, true
end

---Your spells from the spellbook that can go on a friend ("helpful") or an enemy ("harmful"): { { id, name, icon } }, one per name
---(ranks share a name), in spellbook order. Passive and future spells are left out.
function Binds:Spellbook(kind)
  local SB = rawget(_G, "C_SpellBook")
  if not (SB and SB.GetNumSpellBookSkillLines and SB.GetSpellBookSkillLineInfo and SB.GetSpellBookItemInfo) then return {} end
  local test = M.Fn("C_Spell", kind == "harmful" and "IsSpellHarmful" or "IsSpellHelpful")
  if not test then return {} end
  local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
  local spellType = Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.Spell or 1
  local out, seen = {}, {}
  for line = 1, M.Plain(SB.GetNumSpellBookSkillLines) or 0 do
    local info = M.Plain(SB.GetSpellBookSkillLineInfo, line)
    if type(info) == "table" and not info.shouldHide and not info.offSpecID then
      for slot = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
        local item = M.Plain(SB.GetSpellBookItemInfo, slot, bank)
        if type(item) == "table" and item.itemType == spellType and not item.isPassive and item.spellID and item.name
          and not seen[item.name] and M.Plain(test, item.spellID) == true then
          seen[item.name] = true
          out[#out + 1] = { id = item.spellID, name = item.name, icon = item.iconID }
        end
      end
    end
  end
  return out
end

-------------------------------------------------------------------------------------------
-- Ranks: a buff's rank must be at most 10 levels above its target ("Target is too low level"), so buffs on low levels go down a rank
-------------------------------------------------------------------------------------------

---Every rank of a spell in your spellbook: { { id, rank, level } } from lowest to highest, cached until your spells change.
function Binds:Ranks(name)
  self.rankCache = self.rankCache or {}
  if self.rankCache[name] then return self.rankCache[name] end
  local out = {}
  local SB = rawget(_G, "C_SpellBook")
  if SB and SB.GetNumSpellBookSkillLines and SB.GetSpellBookSkillLineInfo and SB.GetSpellBookItemInfo then
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
    for line = 1, M.Plain(SB.GetNumSpellBookSkillLines) or 0 do
      local info = M.Plain(SB.GetSpellBookSkillLineInfo, line)
      if type(info) == "table" then
        for slot = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
          local item = M.Plain(SB.GetSpellBookItemInfo, slot, bank)
          if type(item) == "table" and item.name == name and item.spellID then
            local sub = item.subName ~= "" and item.subName or M.Plain(M.Fn("C_Spell", "GetSpellSubtext"), item.spellID)
            local rank = tonumber(type(sub) == "string" and sub:match("(%d+)") or "")
            local level = M.Plain(M.Fn("C_Spell", "GetSpellLevelLearned"), item.spellID)
            if rank then out[#out + 1] = { id = item.spellID, rank = rank, level = type(level) == "number" and level or 0 } end
          end
        end
      end
    end
  end
  table.sort(out, function(a, b) return a.rank < b.rank end)
  self.rankCache[name] = out
  return out
end

function Binds:ForgetRanks() self.rankCache = nil end

---A spell bind split into its name and the rank you picked (nil: the best you know).
function Binds.SplitRank(text)
  if type(text) ~= "string" then return nil end
  local name, rank = text:match("^%s*(.-)%s*%(%s*[Rr]ank%s*(%d+)%s*%)%s*$")
  if name then return name, tonumber(rank) end
  return strtrim(text), nil
end

---The spell to cast on someone of this level: "Name" when your best rank lands, else "Name(Rank N)" for the best that does.
---A rank you typed yourself, an unknown level, or a spell with no ranks in the book is left as it is.
function Binds:BestRank(spell, level)
  if not (M.db.downrank and type(spell) == "string") or spell:find("%(") then return spell end
  if type(level) ~= "number" or level <= 0 then return spell end
  local ranks = self:Ranks(spell)
  if #ranks < 2 then return spell end
  local pick
  for _, r in ipairs(ranks) do
    if r.level <= level + 10 then pick = r end
  end
  pick = pick or ranks[1]
  if pick == ranks[#ranks] then return spell end
  return ("%s(Rank %d)"):format(spell, pick.rank)
end

---The spells from Spellbook(kind) not bound to any button and modifier in that set, by name (any rank counts as bound).
function Binds:Unbound(set)
  local bound = {}
  for _, mod in ipairs(self.MODS) do
    for _, b in ipairs(self.BUTTONS) do
      local a = self.Parse(self:Get(set, mod.key, b.key))
      if a and a.isSpell then bound[(a.spell:gsub("%s*%(.-%)%s*$", ""))] = true end
    end
  end
  local out = {}
  for _, s in ipairs(self:Spellbook(set == "hostile" and "harmful" or "helpful")) do
    if not bound[s.name] then out[#out + 1] = s end
  end
  return out
end

---The resurrection you know, and the one for combat: either may be nil.
function Binds:ResSpells()
  local class = M.class or M.PlayerClass() or ""
  local res, battle = self.RES[class], self.BATTLE_RES[class]
  return res and M.Knows(res) and res or nil, battle and M.Knows(battle) and battle or nil
end

---A spell turned into a macro when it should also resurrect the dead or target the unit.
local function spellMacro(spell, unit, res, battleRes, target)
  local lines = {}
  local parts = {}
  if battleRes then parts[#parts + 1] = ("[@%s,dead,combat] %s"):format(unit, battleRes) end
  if res then parts[#parts + 1] = ("[@%s,dead] %s"):format(unit, res) end
  parts[#parts + 1] = ("[@%s] %s"):format(unit, spell)
  lines[#lines + 1] = "/cast " .. table.concat(parts, "; ")
  if target then lines[#lines + 1] = "/target " .. unit end
  return table.concat(lines, "\n")
end

-- On WoW Forever the game's own secure "target", "assist" and "focus" actions do nothing from a unit frame (seen with
-- /mercy clicks: the click picked "target" on party1 and the target stayed empty), while macros work. So those, and
-- spells and items, go out as one-line macros naming the unit.
local UNIT_MACRO = { target = "/target %s", assist = "/assist %s", focus = "/focus %s" }

---The attributes for one button, as a table (also what the harness checks).
function Binds:Attributes(unit, button)
  local targetText = UNIT_MACRO.target:format(unit)
  local attrs = {
    -- an unbound click still does something sensible
    ["*type1"] = "macro", ["*macrotext1"] = targetText, ["*type2"] = "togglemenu",
    ["*type-hostile1"] = "macro", ["*macrotext-hostile1"] = targetText, ["*type-hostile2"] = "togglemenu",
    useOnKeyDown = M.db.castOn == "down",
  }
  for _, b in ipairs(self.BUTTONS) do attrs["*harmbutton" .. b.suffix] = "hostile" .. b.suffix end
  -- the click the party keys send (Groups:BindPartyKeys): targets them, whatever your mouse binds are
  attrs["*type-mercytarget"] = "macro"
  attrs["*macrotext-mercytarget"] = targetText
  local res, battleRes
  if M.db.autoRes then res, battleRes = self:ResSpells() end
  for _, set in ipairs(self.SETS) do
    for _, mod in ipairs(self.MODS) do
      for _, b in ipairs(self.BUTTONS) do
        local a = self.Parse(self:Get(set, mod.key, b.key))
        if a and a.type then
          local suffix = set == "friendly" and b.suffix or ("-hostile" .. b.suffix)
          -- a buff bound by name goes down a rank for someone too low for your best (worked out per frame, out of combat)
          if a.isSpell and set == "friendly" and M.Buffs and M.Buffs:IsBuff(a.spell) then
            a.spell = self:BestRank(a.spell, M.Plain(UnitLevel, unit))
          end
          local p = mod.prefix
          if a.buff then
            -- the buff this person is missing from you, worked out out of combat (Buffs:Scan); nothing to do if they need none
            local spell = button and button.buffSpell
            attrs[p .. "type" .. suffix] = spell and "macro" or "noop"
            attrs[p .. "macrotext" .. suffix] = spell and spellMacro(spell, unit) or nil
          elseif a.isSpell then
            local friendly = set == "friendly"
            attrs[p .. "type" .. suffix] = "macro"
            attrs[p .. "macrotext" .. suffix] = spellMacro(a.spell, unit, friendly and res or nil, friendly and battleRes or nil, friendly and M.db.autoTarget)
          elseif UNIT_MACRO[a.type] then
            attrs[p .. "type" .. suffix] = "macro"
            attrs[p .. "macrotext" .. suffix] = UNIT_MACRO[a.type]:format(unit)
          elseif a.item then
            attrs[p .. "type" .. suffix] = "macro"
            attrs[p .. "macrotext" .. suffix] = ("/use [@%s] %s"):format(unit, a.item)
          elseif a.follow then
            attrs[p .. "type" .. suffix] = "macro"
            attrs[p .. "macrotext" .. suffix] = "/follow " .. unit
          else
            attrs[p .. "type" .. suffix] = a.type
            if a.spell then attrs[p .. "spell" .. suffix] = a.spell end
            if a.item then attrs[p .. "item" .. suffix] = a.item end
            if a.macro then attrs[p .. "macro" .. suffix] = a.macro end
          end
        elseif a and a.role then
          -- role binds run in PostClick; the click itself does nothing secure
          attrs[mod.prefix .. "type" .. (set == "friendly" and b.suffix or ("-hostile" .. b.suffix))] = "noop"
        end
      end
    end
  end
  return attrs
end

---Writes a button's attributes. Out of combat only.
function Binds:Apply(button)
  if M.InCombat() then return false end
  local unit = button:GetAttribute("unit") or button.unit
  if not unit then return false end
  local attrs = self:Attributes(unit, button)
  if button.mercyKeys then
    for key in pairs(button.mercyKeys) do
      if attrs[key] == nil then button:SetAttribute(key, nil) end
    end
  end
  button.mercyKeys = {}
  for key, value in pairs(attrs) do
    button:SetAttribute(key, value)
    button.mercyKeys[key] = true
  end
  if button.RegisterForClicks then button:RegisterForClicks("AnyUp", "AnyDown") end
  return true
end

---Is "Buff" bound anywhere (so a frame's attributes need refreshing when its missing buff changes)?
function Binds:HasBuffBind()
  for _, mod in ipairs(self.MODS) do
    for _, b in ipairs(self.BUTTONS) do
      local a = self.Parse(self:Get("friendly", mod.key, b.key))
      if a and a.buff then return true end
    end
  end
  return false
end

function Binds:ApplyAll()
  if M.UF then M.UF.rangeSpell = nil end   -- binds changed: measure range with the new heal
  Core:AfterCombat(function()
    if not M.Groups then return end
    for _, button in ipairs(M.Groups:Buttons()) do self:Apply(button) end
  end, "mercy-binds")
end

-------------------------------------------------------------------------------------------
-- Role binds, after the secure click
-------------------------------------------------------------------------------------------

local function modKey()
  local alt, ctrl, shift = IsAltKeyDown(), IsControlKeyDown(), IsShiftKeyDown()
  local parts = {}
  if alt then parts[#parts + 1] = "alt" end
  if ctrl then parts[#parts + 1] = "ctrl" end
  if shift then parts[#parts + 1] = "shift" end
  return #parts > 0 and table.concat(parts, "-") or "none"
end
Binds.ModKey = modKey

---/mercy clicks: what the game made of a click, read after the secure click ran.
local function reportClick(button, mouse, down)
  local get = rawget(_G, "SecureButton_GetModifiedAttribute")
  local prefix = rawget(_G, "SecureButton_GetModifierPrefix")
  local eff = rawget(_G, "SecureButton_GetEffectiveButton")
  local b = eff and eff(button, mouse) or mouse
  local kind = get and get(button, "type", b)
  local target = M.Plain(UnitName, "target")
  M:Print(("click %s %s, keys %q, button %s, does %s on %s; your target now: %s"):format(tostring(mouse), down and "down" or "up",
    prefix and prefix(button) or "?", tostring(b), tostring(kind), tostring(button:GetAttribute("unit")), tostring(target)))
end

function Binds:PostClick(button, mouse, down)
  if M.debugClicks then reportClick(button, mouse, down) end
  if down then return end
  local suffix
  for _, b in ipairs(self.BUTTONS) do if b.click == mouse then suffix = b.key end end
  if not suffix then return end
  local a = self.Parse(self:Get("friendly", modKey(), suffix))
  if not (a and a.role) then return end
  local unit = button:GetAttribute("unit") or button.unit
  if a.role == "menu" then
    self:RoleMenu(button, unit)
  else
    self:SetRole(unit, a.role)
  end
end

---Your own role marks, by name: for people the game has no role for. They only sort and label.
function Binds:Roles()
  M.db.roles = M.db.roles or {}
  return M.db.roles
end

function Binds:SetRole(unit, role)
  local name = M.Plain(UnitName, unit)
  if not name then return end
  self:Roles()[name] = role ~= "NONE" and role or nil
  if M.Groups then M.Groups:UpdateAll() M.Groups:Layout() end
end

function Binds:RoleMenu(owner, unit)
  if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
  MenuUtil.CreateContextMenu(owner, function(_, root)
    root:CreateTitle("Role")
    for _, r in ipairs({ { "TANK", "Tank" }, { "HEALER", "Healer" }, { "DAMAGER", "Damage" }, { "NONE", "No role" } }) do
      root:CreateButton(r[2], function() self:SetRole(unit, r[1]) end)
    end
  end)
end

-------------------------------------------------------------------------------------------
-- For the spells tooltip
-------------------------------------------------------------------------------------------

---Every bind in a set as { key = "Shift-Left", text, action }, in modifier then button order.
function Binds:List(set)
  local out = {}
  for _, mod in ipairs(self.MODS) do
    for _, b in ipairs(self.BUTTONS) do
      local text = self:Get(set, mod.key, b.key)
      local a = self.Parse(text)
      if a then
        out[#out + 1] = { key = (mod.key == "none" and "" or (mod.label .. "-")) .. b.label, text = text, action = a, mod = mod.key }
      end
    end
  end
  return out
end
