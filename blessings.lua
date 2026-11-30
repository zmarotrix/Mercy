-- Blessings: which paladin blesses whom with what, shared with the group, and the plan Mercy's buff alerts follow.
--
-- It speaks PallyPower's add-on messages (prefix PLPWR, plain text on PARTY, RAID or INSTANCE_CHAT), so Mercy paladins
-- and PallyPower paladins in one raid see and change the same plan. Written from a description of the messages; none of
-- PallyPower's code is used. What Mercy adds: role rules ("tanks get Kings from Aldwin"), sent to other Mercy users as
-- MROLE and to everyone as the per-player entries (NASSIGN) they come to, for the people who hold the role now.
--
-- The plan, most specific first: a player override, a role rule, the class assignment.
-- PallyPower's numbers: blessings 1 Wisdom, 2 Might, 3 Kings, 4 Salvation, 5 Light, 6 Sanctuary (0 none); on Forever the
-- nine class slots are Warrior, Rogue, Priest, Druid, Paladin, Hunter, Mage, Warlock, Shaman (no pet slot).

local Core = NorgannonCore
local M = Mercy
if M.disabled then return end
local Names = Core.Names

local Bless = { pals = {}, leaders = {}, roster = {} }
M.Bless = Bless

Bless.PREFIX = "PLPWR"
Bless.CLASSES = { "WARRIOR", "ROGUE", "PRIEST", "DRUID", "PALADIN", "HUNTER", "MAGE", "WARLOCK", "SHAMAN" }
Bless.CLASS_INDEX = {}
for i, c in ipairs(Bless.CLASSES) do Bless.CLASS_INDEX[c] = i end
-- rank 1 ids: names, icons and what you know come from the client
Bless.SPELLS = {
  { key = "wisdom", id = 19742, greater = 25894 },
  { key = "might", id = 19740, greater = 25782 },
  { key = "kings", id = 20217, greater = 25898 },
  { key = "salvation", id = 1038, greater = 25895 },
  { key = "light", id = 19977, greater = 25890 },
  { key = "sanctuary", id = 20911, greater = 25899 },
}
Bless.AURAS = { 465, 7294, 19746, 19876, 19888, 19891, 20218 }   -- Devotion ... Sanctity, PallyPower's 1-7
Bless.ROLES = { { "TANK", "Tanks" }, { "HEALER", "Healers" }, { "DAMAGER", "Damage" } }
local SALVATION = 4   -- gone on Forever: never offered, never auto-assigned

local function spellInfo(id)
  local info = M.Plain(M.Fn("C_Spell", "GetSpellInfo"), id)
  if type(info) == "table" then return info.name, info.iconID end
end

function Bless.Name(i) return Bless.SPELLS[i] and spellInfo(Bless.SPELLS[i].id) end
-- (not "x and spellInfo(...)": "and" keeps only the first value, the name)
function Bless.Icon(i)
  if not Bless.SPELLS[i] then return nil end
  local _, icon = spellInfo(Bless.SPELLS[i].id)
  return icon
end
function Bless.GreaterName(i) return Bless.SPELLS[i] and spellInfo(Bless.SPELLS[i].greater) end
function Bless.AuraName(a) return Bless.AURAS[a] and spellInfo(Bless.AURAS[a]) end
function Bless.AuraIcon(a)
  if not Bless.AURAS[a] then return nil end
  local _, icon = spellInfo(Bless.AURAS[a])
  return icon
end

-- a call made once things settle: a new call within the delay replaces the waiting one
local timers = {}
local function debounce(fn, delay, id)
  if timers[id] then timers[id]:Cancel() end
  local NewTimer = M.Fn("C_Timer", "NewTimer")
  if not NewTimer then return fn() end
  timers[id] = NewTimer(delay, function() timers[id] = nil fn() end)
end
Bless.debounce = debounce

local function key(name) return Names.First(name) end
local function me() return Names.First(Names.Me()) end
local function wire(name) return (name or ""):gsub(" ", "_") end
local function unwire(name) return (name or ""):gsub("_", " ") end

-------------------------------------------------------------------------------------------
-- Saved: your own part of the plan, per character (you're the paladin). Others' parts come from the group.
-------------------------------------------------------------------------------------------

function Bless:Saved()
  local c = M.char
  c.bless = type(c.bless) == "table" and c.bless or {}
  local s = c.bless
  s.classes = type(s.classes) == "table" and s.classes or {}
  s.players = type(s.players) == "table" and s.players or {}
  s.roles = type(s.roles) == "table" and s.roles or {}
  s.aura = s.aura or 0
  return s
end

---A paladin's record: { name, full, classes = {[slot] = b}, players = {[name] = b}, roles = {[ROLE] = b}, aura,
---ranks = {[b] = rank}, free, addon }. Yours is backed by your saved plan.
function Bless:Pal(name, create)
  local k = key(name)
  if not k then return nil end
  local p = self.pals[k]
  if not p and create then
    p = { name = k, classes = {}, players = {}, roles = {}, aura = 0, ranks = {} }
    self.pals[k] = p
  end
  if p and k == me() and not p.mine then
    local s = self:Saved()
    p.mine, p.classes, p.players, p.roles, p.addon = true, s.classes, s.players, s.roles, "Mercy"
    p.aura, p.free = s.aura, M.db.blessFree
  end
  return p
end

function Bless:IsPaladin()
  return M.class == "PALADIN"
end

-------------------------------------------------------------------------------------------
-- The group
-------------------------------------------------------------------------------------------

local function units()
  local out = {}
  if IsInRaid and IsInRaid() then
    for i = 1, 40 do out[#out + 1] = "raid" .. i end
  else
    out[1] = "player"
    for i = 1, 4 do out[#out + 1] = "party" .. i end
  end
  return out
end

---Who is in the group now: { [name] = { name, unit, class, role, leader } }, and the paladins among them, in roster order.
function Bless:Roster()
  local roster, paladins, leaders = {}, {}, {}
  for index, unit in ipairs(units()) do
    if M.Plain(UnitExists, unit) == true and M.Plain(UnitIsPlayer, unit) ~= false then
      local name = key(M.Plain(UnitName, unit))
      if name then
        local _, class = M.Plain(UnitClass, unit)
        local role = M.Plain(UnitGroupRolesAssigned, unit)
        if not role or role == "NONE" then role = M.Binds:Roles()[name] end
        local leader = M.Plain(UnitIsGroupLeader, unit) == true
        if unit:find("^raid") then
          local _, rank, _, _, _, _, _, _, _, raidRole = M.Plain(GetRaidRosterInfo, index)
          if type(rank) == "number" and rank > 0 then leader = true end
          if (not role or role == "NONE") and raidRole == "MAINTANK" then role = "TANK" end
        end
        Names:Address(unit)   -- learns the full name, for messages that name them
        roster[name] = { name = name, unit = unit, class = class, role = role ~= "NONE" and role or nil, leader = leader }
        if leader then leaders[name] = true end
        if class == "PALADIN" then paladins[#paladins + 1] = name end
      end
    end
  end
  if not next(roster) then   -- alone: just you
    local name = me()
    roster[name] = { name = name, unit = "player", class = M.class, leader = true }
    leaders[name] = true
    if M.class == "PALADIN" then paladins[1] = name end
  end
  self.roster, self.paladinList, self.leaders = roster, paladins, leaders
  for _, p in ipairs(paladins) do self:Pal(p, true) end
  return roster
end

function Bless:Paladins()
  if not self.paladinList then self:Roster() end
  return self.paladinList
end

function Bless:IsLeader(name)
  return self.leaders[key(name) or ""] == true
end

---May you change this paladin's part of the plan? Your own, anyone's as leader or assist, or theirs if they let anyone.
function Bless:CanControl(pal)
  if M.InCombat() then return false, "combat" end
  local k = key(pal)
  if k == me() then return true end
  if self:IsLeader(me()) then return true end
  local p = self.pals[k]
  if p and p.free then return true end
  return false, "leader"
end

---May this sender change this paladin's part? PallyPower's rules: themself, a leader or assist, or one who lets anyone.
function Bless:Accepts(sender, pal)
  local s, k = key(sender), key(pal)
  if s == k or self:IsLeader(s) then return true end
  local p = self.pals[k]
  return p and p.free and true or false
end

-------------------------------------------------------------------------------------------
-- Resolving the plan
-------------------------------------------------------------------------------------------

---Which blessing this paladin gives this person (0: none), and why: "player", "role" or "class".
function Bless:For(pal, target)
  local p = self.pals[key(pal) or ""]
  local t = self.roster[key(target) or ""]
  if not (p and t) then return 0 end
  local b = tonumber(p.players[t.name]) or 0
  if b > 0 then return b, "player" end
  b = t.role and tonumber(p.roles[t.role]) or 0
  if b > 0 then return b, "role" end
  local slot = self.CLASS_INDEX[t.class or ""]
  b = slot and tonumber(p.classes[slot]) or 0
  if b > 0 then return b, "class" end
  return 0
end

---Has your part any assignment at all? Then buff alerts follow it.
function Bless:HasPlan()
  local p = self:Pal(me())
  if not p then return false end
  for _, b in pairs(p.classes) do if tonumber(b) and tonumber(b) > 0 then return true end end
  for _, b in pairs(p.players) do if tonumber(b) and tonumber(b) > 0 then return true end end
  for _, b in pairs(p.roles) do if tonumber(b) and tonumber(b) > 0 then return true end end
  return false
end

---The blessings your part names, as a set.
function Bless:MyBlessings()
  local out = {}
  local p = self:Pal(me())
  if not p then return out end
  for _, t in ipairs({ p.classes, p.players, p.roles }) do
    for _, b in pairs(t) do b = tonumber(b) if b and b > 0 then out[b] = true end end
  end
  return out
end

---What you're to give this person (0: nothing).
function Bless:Mine(target)
  return (self:For(me(), target))
end

---The blessings each paladin knows: yours from your spellbook, others' from their SELF message.
function Bless:Knows(pal, b)
  local p = self.pals[key(pal) or ""]
  if not p then return false end
  if p.mine then
    local name = self.Name(b)
    return name ~= nil and M.Knows(name)
  end
  if not p.addon then return b ~= SALVATION end   -- someone with no add-on: assume what any paladin may have
  return (p.ranks[b] or 0) > 0
end

---The blessings a paladin can be given, in PallyPower's order, Salvation left out (gone on Forever).
function Bless:Choices(pal)
  local out = {}
  for b = 1, #self.SPELLS do
    if b ~= SALVATION and self:Knows(pal, b) then out[#out + 1] = b end
  end
  return out
end

---Two paladins giving one class the same blessing: the second is wasted.
function Bless:Clash(pal, slot)
  local p = self.pals[key(pal) or ""]
  local b = p and tonumber(p.classes[slot]) or 0
  if b == 0 then return false end
  for _, other in ipairs(self:Paladins()) do
    if other ~= p.name and tonumber((self.pals[other] or {}).classes and self.pals[other].classes[slot]) == b then return true end
  end
  return false
end

function Bless:AuraClash(pal)
  local p = self.pals[key(pal) or ""]
  local a = p and tonumber(p.aura) or 0
  if a == 0 then return false end
  for _, other in ipairs(self:Paladins()) do
    if other ~= p.name and tonumber((self.pals[other] or {}).aura) == a then return true end
  end
  return false
end

-------------------------------------------------------------------------------------------
-- Changing the plan (local first, then the group hears it)
-------------------------------------------------------------------------------------------

local function changed(pal)
  if key(pal) == me() then
    local s = Bless:Saved()
    local p = Bless:Pal(me())
    s.aura = p.aura
    if M.Buffs then M.Buffs:Reset() end
  end
  if Bless.OnChange then Bless.OnChange() end
end

function Bless:SetClass(pal, slot, b)
  if not self:CanControl(pal) then return false end
  local p = self:Pal(pal, true)
  p.classes[slot] = b > 0 and b or nil
  changed(pal)
  self:SendLater("ASSIGN:" .. p.name .. ":" .. slot, ("ASSIGN %s %d %d"):format(self:Full(p.name), slot, b))
  return true
end

function Bless:SetAura(pal, a)
  if not self:CanControl(pal) then return false end
  local p = self:Pal(pal, true)
  p.aura = a
  changed(pal)
  self:SendLater("AASSIGN:" .. p.name, ("AASSIGN %s %d"):format(self:Full(p.name), a))
  return true
end

function Bless:SetPlayer(pal, target, b)
  if not self:CanControl(pal) then return false end
  local p = self:Pal(pal, true)
  local t = key(target)
  p.players[t] = b > 0 and b or nil
  changed(pal)
  local slot = self.CLASS_INDEX[(self.roster[t] or {}).class or ""] or 0
  self:SendLater("NASSIGN:" .. p.name .. ":" .. t, ("NASSIGN %s %d %s %d"):format(wire(self:Full(p.name)), slot, wire(self:Full(t)), b))
  return true
end

---A role rule: everyone holding the role gets this blessing from this paladin (0 removes it). Mercy users hear the rule;
---everyone hears what it comes to, person by person.
function Bless:SetRole(pal, role, b)
  if not self:CanControl(pal) then return false end
  local p = self:Pal(pal, true)
  local before = self:RoleEntries(p)
  p.roles[role] = b > 0 and b or nil
  changed(pal)
  self:SendLater("MROLE:" .. p.name .. ":" .. role, ("MROLE %s %s %d"):format(self:Full(p.name), role, b))
  self:SendRoleEntries(p, before)
  return true
end

---What a paladin's role rules come to now, person by person: { [name] = b }. Player overrides win, so they're left out.
function Bless:RoleEntries(p)
  local out = {}
  for name, t in pairs(self.roster) do
    local b = t.role and tonumber(p.roles[t.role]) or 0
    if b > 0 and not ((tonumber(p.players[name]) or 0) > 0) then out[name] = b end
  end
  return out
end

---Tells PallyPower users what changed in a paladin's role rules: each person now covered, and 0 for each one no longer.
function Bless:SendRoleEntries(p, before)
  local now = self:RoleEntries(p)
  local parts = {}
  local function add(name, b)
    local slot = self.CLASS_INDEX[(self.roster[name] or {}).class or ""] or 0
    parts[#parts + 1] = ("%s %d %s %d"):format(wire(self:Full(p.name)), slot, wire(self:Full(name)), b)
  end
  for name, b in pairs(now) do if (before or {})[name] ~= b then add(name, b) end end
  for name in pairs(before or {}) do if not now[name] then add(name, 0) end end
  table.sort(parts)
  for i = 1, #parts, 5 do   -- up to 5 per message, as PallyPower sends them
    self:Send("NASSIGN " .. table.concat(parts, "@", i, math.min(i + 4, #parts)))
  end
  p.sentRoles = now
end

function Bless:SetFree(on)
  M.db.blessFree = on and true or false
  local p = self:Pal(me(), true)
  p.free = M.db.blessFree
  self:Send("FREEASSIGN " .. (on and "YES" or "NO"))
  if self.OnChange then self.OnChange() end
end

---Clear: your own part, or (leader) everyone's.
function Bless:Clear()
  if M.InCombat() then return end
  local all = self:IsLeader(me())
  for name, p in pairs(self.pals) do
    if all or name == me() then
      local before = p.sentRoles
      wipe(p.classes) wipe(p.players) wipe(p.roles)
      p.aura = 0
      if before and next(before) then self:SendRoleEntries(p, before) end
    end
  end
  changed(me())
  self:Send("CLEAR")
end

-------------------------------------------------------------------------------------------
-- Auto-assign: an empty grid filled from what each paladin knows
-------------------------------------------------------------------------------------------

-- what each class wants most, in order (Kings first: it's a talent, so whoever has it gives it to everyone)
local WANTS = {
  WARRIOR = { 3, 2, 5, 6 }, ROGUE = { 3, 2, 5, 6 }, HUNTER = { 3, 2, 1, 5, 6 },
  PRIEST = { 3, 1, 5, 6 }, MAGE = { 3, 1, 5, 6 }, WARLOCK = { 3, 1, 5, 6 },
  DRUID = { 3, 1, 2, 5, 6 }, PALADIN = { 3, 1, 2, 5, 6 }, SHAMAN = { 3, 1, 2, 5, 6 },
}
Bless.WANTS = WANTS

---Fills the class grid for the paladins you may assign. The ones knowing fewest blessings pick first, so a paladin who knows
---many is left for the gaps. Each paladin tends to give one blessing to every class, so a Greater blessing covers it.
function Bless:AutoAssign()
  if M.InCombat() then return false end
  local pals = {}
  for _, name in ipairs(self:Paladins()) do
    if self:CanControl(name) then pals[#pals + 1] = name end
  end
  if #pals == 0 then return false end
  local choices = {}
  for _, name in ipairs(self:Paladins()) do choices[name] = self:Choices(name) end
  table.sort(pals, function(a, c)
    if #choices[a] ~= #choices[c] then return #choices[a] < #choices[c] end
    return a < c
  end)
  -- the paladins you can't assign keep what they have; plan round them
  local fixed = {}
  for _, name in ipairs(self:Paladins()) do
    if not self:CanControl(name) then fixed[name] = true end
  end
  local known = {}
  for name, list in pairs(choices) do
    known[name] = {}
    for _, b in ipairs(list) do known[name][b] = true end
  end
  for slot, class in ipairs(self.CLASSES) do
    local taken = {}
    for name in pairs(fixed) do
      local b = tonumber(self.pals[name].classes[slot]) or 0
      if b > 0 then taken[b] = true end
    end
    local free = {}
    for _, name in ipairs(pals) do free[name] = true end
    for _, b in ipairs(WANTS[class]) do
      if not taken[b] then
        for _, name in ipairs(pals) do
          if free[name] and known[name][b] then
            free[name], taken[b] = nil, true
            self.pals[name].classes[slot] = b
            break
          end
        end
      end
    end
    for name in pairs(free) do self.pals[name].classes[slot] = nil end
  end
  for _, name in ipairs(pals) do
    local p = self.pals[name]
    local chars = {}
    for slot = 1, #self.CLASSES do chars[slot] = p.classes[slot] and tostring(p.classes[slot]) or "n" end
    self:Send(("PASSIGN %s@%s"):format(self:Full(name), table.concat(chars)))
  end
  changed(me())
  return true
end

-------------------------------------------------------------------------------------------
-- Messages
-------------------------------------------------------------------------------------------

---The name to put in a message: the full name when it's known ("Tyrant Kuma"), as the game gives senders.
function Bless:Full(name)
  if key(name) == me() then return Names.Me() end
  local t = self.roster[key(name) or ""]
  return (t and Names:Address(t.unit)) or name
end

local function channel()
  local instance = rawget(_G, "LE_PARTY_CATEGORY_INSTANCE")
  if IsInGroup and instance and IsInGroup(instance) then return "INSTANCE_CHAT" end
  if IsInRaid and IsInRaid() then return "RAID" end
  if IsInGroup and IsInGroup() then return "PARTY" end
end

function Bless:Send(text, target)
  local dist = target and "WHISPER" or channel()
  if not dist then return end
  self.sent = self.sent or {}
  table.insert(self.sent, text)   -- what went out, for the harness and /mercy bless debug
  if #self.sent > 50 then table.remove(self.sent, 1) end
  local CTL = rawget(_G, "ChatThrottleLib")
  if CTL and CTL.SendAddonMessage then
    CTL:SendAddonMessage("NORMAL", self.PREFIX, text, dist, target)
  else
    local send = M.Fn("C_ChatInfo", "SendAddonMessage")
    if send then pcall(send, self.PREFIX, text, dist, target) end
  end
end

---A change sent once the clicking stops (2 seconds), as PallyPower does: stepping through five blessings sends one message.
function Bless:SendLater(id, text)
  self.later = self.later or {}
  self.later[id] = text
  debounce(function()
    local later = Bless.later
    Bless.later = {}
    for _, t in pairs(later or {}) do Bless:Send(t) end
  end, 2, "mercy-bless-send")
end

---Who you are and what you've planned: your ranks, your class assignments, overrides, role rules, aura, Let anyone assign me.
function Bless:SendSelf(target)
  if not self:IsPaladin() then return end
  self:Roster()
  local p = self:Pal(me(), true)
  local pairsOut, auras, chars = {}, {}, {}
  for b = 1, #self.SPELLS do
    local name = self.Name(b)
    local ranks = name and M.Knows(name) and b ~= SALVATION and M.Binds:Ranks(name) or nil
    local rank = ranks and math.max(#ranks, 1) or 0
    p.ranks[b] = rank
    pairsOut[b] = rank > 0 and (("%x"):format(math.min(rank, 15)) .. "0") or "nn"
  end
  for a = 1, #self.AURAS do
    local name = self.AuraName(a)
    local ranks = name and M.Knows(name) and M.Binds:Ranks(name) or nil
    auras[a] = ranks and (("%x"):format(math.min(math.max(#ranks, 1), 15)) .. "0") or "nn"
  end
  for slot = 1, #self.CLASSES do chars[slot] = p.classes[slot] and tostring(p.classes[slot]) or "n" end
  self:Send("SELF " .. table.concat(pairsOut) .. "@" .. table.concat(chars), target)
  self:Send("ASELF " .. table.concat(auras) .. "@" .. tostring(p.aura or 0), target)
  local entries = {}
  for name, b in pairs(p.players) do
    local slot = self.CLASS_INDEX[(self.roster[name] or {}).class or ""] or 0
    entries[#entries + 1] = ("%s %d %s %d"):format(wire(self:Full(p.name)), slot, wire(self:Full(name)), b)
  end
  table.sort(entries)
  for i = 1, #entries, 5 do self:Send("NASSIGN " .. table.concat(entries, "@", i, math.min(i + 4, #entries)), target) end
  for role, b in pairs(p.roles) do self:Send(("MROLE %s %s %d"):format(self:Full(p.name), role, b), target) end
  self:SendRoleEntries(p, {})
  self:Send("FREEASSIGN " .. (M.db.blessFree and "YES" or "NO"), target)
  if self:IsLeader(me()) then self:Send("PPLEADER " .. Names.Me(), target) end
end

local function parseRanks(s, count)
  local out = {}
  for i = 1, count do
    local pair = s:sub(i * 2 - 1, i * 2)
    out[i] = (pair ~= "nn" and tonumber(pair:sub(1, 1), 16)) or 0
  end
  return out
end

---One message from the group. Unknown ones are ignored, so a newer PallyPower can't break this.
function Bless:Receive(text, sender)
  if type(text) ~= "string" or type(sender) ~= "string" then return end
  Names:Learn(sender)
  local from = key(sender)
  if not from or from == me() then return end
  local touched = {}
  local function pal(name)
    local p = self:Pal(name, true)
    if p and not p.mine then touched[p.name] = true end
    return p
  end
  local cmd = text:match("^(%S+)")
  if cmd == "REQ" then
    if self:IsPaladin() then self:SendSelf((IsInRaid and IsInRaid()) and nil or Names.Full(sender)) end
    return
  elseif cmd == "SELF" then
    local ranks, chars = text:match("^SELF ([0-9a-fn]*)@([0-9n]*)")
    local p = pal(sender)
    if not (p and ranks) then return end
    p.ranks = parseRanks(ranks, #self.SPELLS)
    p.addon = p.addon or "PallyPower"
    wipe(p.classes) wipe(p.players)
    for slot = 1, #self.CLASSES do
      local b = tonumber(chars:sub(slot, slot))
      if b and b > 0 then p.classes[slot] = b end
    end
  elseif cmd == "ASELF" then
    local a = text:match("@(%d+)$")
    local p = pal(sender)
    if p and a then p.aura = tonumber(a) end
  elseif cmd == "ASSIGN" then
    local name, slot, b = text:match("^ASSIGN (.+) (%d+) (%d+)$")
    slot, b = tonumber(slot), tonumber(b)
    if name and slot and b and self:Accepts(sender, name) then
      local p = self:Pal(name, true)
      p.classes[slot] = b > 0 and b or nil
      touched[p.name] = true
    end
  elseif cmd == "MASSIGN" then
    local name, b = text:match("^MASSIGN (.+) (%d+)$")
    b = tonumber(b)
    if name and b and self:Accepts(sender, name) then
      local p = self:Pal(name, true)
      for slot = 1, #self.CLASSES do p.classes[slot] = b > 0 and b or nil end
      touched[p.name] = true
    end
  elseif cmd == "PASSIGN" then
    local name, chars = text:match("^PASSIGN (.+)@([0-9n]+)$")
    if name and self:Accepts(sender, name) then
      local p = self:Pal(name, true)
      for slot = 1, #self.CLASSES do
        local b = tonumber(chars:sub(slot, slot))
        p.classes[slot] = (b and b > 0) and b or nil
      end
      touched[p.name] = true
    end
  elseif cmd == "NASSIGN" then
    for entry in text:sub(9):gmatch("[^@]+") do
      local name, _, target, b = entry:match("^(%S+) (%d+) (%S+) (%d+)$")
      b = tonumber(b)
      if name and b and self:Accepts(sender, unwire(name)) then
        local p = self:Pal(unwire(name), true)
        local t = key(unwire(target))
        -- an entry a Mercy user's role rule came to is already in its rule here: not a player override
        local fromRole = p.addon == "Mercy" and self.roster[t] and self.roster[t].role and tonumber(p.roles[self.roster[t].role]) == b
        if t and not fromRole then p.players[t] = b > 0 and b or nil end
        touched[p.name] = true
      end
    end
  elseif cmd == "MROLE" then
    local name, role, b = text:match("^MROLE (.+) (%u+) (%d+)$")
    b = tonumber(b)
    if name and b and self:Accepts(sender, name) then
      local p = self:Pal(name, true)
      p.roles[role] = b > 0 and b or nil
      touched[p.name] = true
    end
    local p = self:Pal(sender, true)
    if p and not p.mine then p.addon = "Mercy" end
  elseif cmd == "AASSIGN" then
    local name, a = text:match("^AASSIGN (.+) (%d+)$")
    if name and self:Accepts(sender, name) then
      local p = self:Pal(name, true)
      p.aura = tonumber(a) or 0
      touched[p.name] = true
    end
  elseif cmd == "CLEAR" then
    for name, p in pairs(self.pals) do
      if self:IsLeader(from) or name == from or (p.mine and M.db.blessFree) then
        wipe(p.classes) wipe(p.players) wipe(p.roles)
        if not text:find("SKIP", 1, true) then p.aura = 0 end
        touched[name] = true
      end
    end
  elseif cmd == "FREEASSIGN" then
    local p = pal(sender)
    if p then p.free = text:find("YES", 1, true) ~= nil end
  elseif cmd == "PPLEADER" then
    self.leaders[from] = true
  elseif cmd == "MERCY" then
    local p = pal(sender)
    if p then p.addon = "Mercy" end
  else
    return
  end
  if touched[me()] then
    changed(me())
  elseif next(touched) and self.OnChange then
    self.OnChange()
  end
end

-------------------------------------------------------------------------------------------
-- Events
-------------------------------------------------------------------------------------------

---The roster changed: who is who, and role rules come to different people. Out of combat (it can send).
function Bless:RosterChanged()
  self:Roster()
  -- your role rules (and those of a paladin with no Mercy you assigned) follow the roles
  for name, p in pairs(self.pals) do
    if next(p.roles) and (p.mine or (p.addon ~= "Mercy" and self:CanControl(name))) then
      self:SendRoleEntries(p, p.sentRoles or {})
    end
  end
  for name in pairs(self.pals) do
    if not self.roster[name] then self.pals[name] = nil end   -- left the group
  end
  if M.Buffs then M.Buffs:Reset() end
  if self.OnChange then self.OnChange() end
end

function Bless:Joined()
  self:Roster()
  if self:IsPaladin() then
    self:Send("MERCY 1")
    self:SendSelf()
  end
  self:Send("REQ")
end

Core:OnLogin(function()
  if not M.db then return end
  if M.db.blessFree == nil then M.db.blessFree = false end
  local register = M.Fn("C_ChatInfo", "RegisterAddonMessagePrefix")
  if register then pcall(register, Bless.PREFIX) end
  Core:On("CHAT_MSG_ADDON", Bless, function(_, prefix, text, _, sender)
    if prefix == Bless.PREFIX then Bless:Receive(text, sender) end
  end)
  local wasGrouped
  Core:On("GROUP_ROSTER_UPDATE", Bless, function()
    local grouped = channel() ~= nil
    if grouped and not wasGrouped then
      debounce(function() Bless:Joined() end, 2, "mercy-bless-join")
    end
    wasGrouped = grouped
    Core:AfterCombat(function() Bless:RosterChanged() end, "mercy-bless-roster")
  end)
  Core:On("PLAYER_ROLES_ASSIGNED", Bless, function() Core:AfterCombat(function() Bless:RosterChanged() end, "mercy-bless-roster") end)
  Core:On("SPELLS_CHANGED", Bless, function()
    if Bless:IsPaladin() and channel() then debounce(function() Bless:SendSelf() end, 1, "mercy-bless-self") end
  end)
  Bless:Roster()
  wasGrouped = channel() ~= nil
  if wasGrouped then debounce(function() Bless:Joined() end, 2, "mercy-bless-join") end
end)
