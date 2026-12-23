# Changelog

## 0.4.6 (2026-12-22)

- Ready check marks sit on top of everything else on a frame. Debuff icons and highlights could cover them.
- Group names (Party, Raid...) no longer show over open windows. If another window covers a name you want to drag, move
  that window, or use `/mercy reset` to put the groups back where they started.

## 0.4.5 (2026-12-21)

- **Ready checks:** each frame shows the answer in the middle of the bar: a tick when ready, a cross when not, and a
  question mark while they haven't answered. When the check ends, no answer counts as not ready. The marks stay up a
  few seconds, then go. `/mercy test ready` shows a pretend one on the test frames.
- **Resurrections:** a dead player being resurrected shows the rez icon, faded, with "Resurrecting". Once it lands, the
  icon turns solid and the line says "Resurrected" in green until they accept, so nobody casts a second one. It clears
  when they're back up or after a minute.
  - The game only says a resurrection is on its way, so "Resurrected" is worked out from the cast ending as someone in
    your group finishes a cast. A resurrection from someone outside your group shows only while it's being cast.

## 0.4.4 (2026-12-07)

- **The raid comes all the way down:** a raid frame could only be dragged part way down the screen. Mercy kept room on
  screen for all forty slots, empty ones too, so a small raid stopped well short of the bottom. Now only the rows you
  can see have to fit.
- **Raid order by group:** empty slots no longer pile into a group people are in. Before, someone in group 8 of a
  ten-person raid made that column ten rows tall.

## 0.4.3 (2026-12-01)

- **Pick a bind:** each box on the Click-casting tab has an arrow at its right end. It lists every action (Buff, Target,
  Menu, Role...), gear you wear that has a use, usable items in your bags, and your macros. Nothing to remember or type.
- **Slot binds:** `Slot: Chest`, `Slot: Hands`, `Slot: Main Hand`... use whatever you wear there, as `Trinket 1` does,
  so swapping gear doesn't break the bind. Picking worn gear from the arrow binds its slot.
- The list of what a bind can be is now a visible "What can a bind be?" link instead of a small "?".

## 0.4.2 (2026-11-30)

- The Blessings window is laid out again so it stays narrow in a 40-man raid, with no nested menus.
  - The paladins are the columns. Under them are rows for roles (Tanks, Healers), then each class, then the aura.
  - Clicking a cell opens a small strip of only the blessings that paladin knows. Right-click empties the cell.
  - Opening a class row lists its members under it, with a cell for each paladin. A faded cell is what they get
    from their class or role. A blessing of their own is solid, with a gold dot. Right-click sends them back to
    their row.
  - A count beside each class shows how many of its members have a blessing of their own, and the Classes heading
    gives the total.
  - The Overrides list and the "Add override" menus are gone.
  - The rows scroll with the mouse wheel when they don't fit.
- Fixed: blessing and aura icons didn't show anywhere.

## 0.4.1 (2026-11-30)

- The Blessings window shows icons instead of words:
  - class icons across the top, with the class name on hover
  - each paladin's known blessings under their name
  - each class's blessings in the row under the grid
  - a blessing icon on each override line
- Blessing and aura menus show their icons.
- The aura column has a heading.

## 0.4.0 (2026-11-30)

- **Blessings**, for paladins (`/mercy bless`, or the Kings icon on the party and raid strip).
  - Plan which paladin blesses which class with what, and each paladin's aura. Click or scroll a cell to change it.
    Right-click to set it for one person.
  - Rules for a role ("Tanks get Sanctuary from Aldwin") beat the class, and a choice for one person beats both.
  - Clashes are marked, and a row shows what each class ends up with.
  - **Auto-assign** fills the grid from what each paladin knows, with Kings first. **Let anyone assign me** works as in
    PallyPower.
  - It speaks PallyPower's messages, so Mercy and PallyPower paladins in one group share the plan.
- With a plan, a paladin's buff reminders follow it.
  - Each person's icon asks for the blessing you were given for them. Your other blessing on them doesn't count.
  - The rebuff button casts the Greater blessing when three or more of one class need it.
  - Without a plan, reminders work as before.

## 0.3.33 (2026-11-30)

- Groups can be dragged anywhere on any screen. On some screens (wide ones most of all) the raid group stopped about
  halfway down while you dragged it. Let go with part of a group off screen and it comes back on with its name.
- A group saved somewhere off this screen (another monitor, another UI scale) shows on screen where you can reach its
  name, and its saved spot is kept for the screen it came from.

## 0.3.32 (2026-11-29)

- A group stays on screen with its panel and name, not just its frames, so its name can't end up above the top of the
  screen where you can't drag it.
- While the frames are unlocked, group names sit above other windows, so a damage meter can't cover the handle you drag
  a group by. `/mercy reset` still puts every group back where it started.

## 0.3.31 (2026-11-28)

- **Enemies in Target and Focus** is its own setting (Frames tab), apart from "Only when needed". Turn it on and the Target
  frame shows enemies too, so your Hostile binds work there: target an enemy, middle-click the frame, Dispel Magic.
- New priests get Dispel Magic, and new shamans Purge, on Middle in their Hostile binds.

## 0.3.30 (2026-11-28)

- **Party order is the game's order again**: you, then party members 1 to 4, the same order F1 to F5 target them. The sort
  treated everyone as equal and shuffled them. Ties in the other sorts keep that order too.
- **Party keys can follow the frames** (Click-casting tab, off by default): with Role, Class or Name sorting, your Target
  Self and Target Party Member keys pick the frames top to bottom. Not in a raid.
- **Trinkets:** bind `Trinket 1` or `Trinket 2` to use whatever is in that slot on the person you click. `Item: name` and
  dragging an item still work too.

## 0.3.29 (2026-11-28)

- **Spell ranks in the bind editor.** A spell with more than one rank shows a picker at the right end of its box: Best, or
  the rank you want, with the level each comes at. A lower rank dragged from the spellbook (with all ranks shown) now
  keeps its rank instead of becoming the best one.
- Korean and Chinese names show on the frames instead of empty boxes, with Norgannon Core 1.40.1 or newer.

## 0.3.28 (2026-11-24)

- Druids: clicking a dead player casts Revive, and Rebirth only in combat, so Rebirth's cooldown isn't spent out of it.

## 0.3.27 (2026-11-23)

- Group panels no longer have a darker rim just inside their edge. 0.3.26's shadow reached 3 px under the panel, which
  showed over bright ground.
- Needs Norgannon Core 1.35 or newer.

## 0.3.26 (2026-11-23)

- **Group panels match the suite's new windows.** The brown outline is gone: a rounded panel with a soft shadow, light along
  the top and a faint wash of Mercy's colour, all fading with each group's opacity. Its stone is as dark as before, and the
  group's name is in Mercy's colour, easier to read over bright ground.
- Needs Norgannon Core 1.33 or newer.

## 0.3.25 (2026-11-23)

- **Your own role marks are back.** They were kept per realm, and since 20 November 2026 the game names no realm. There's
  one list now.

## 0.3.24 (2026-11-23)

- Click-casting is the first tab in settings, and the one the window opens on.

## 0.3.23 (2026-11-23)

- Mouse buttons are listed as Left, Middle, Right, Back, Forward, in the bind editor and the tooltip.

## 0.3.22 (2026-11-23)

- The overhealing tail has a rounded end and the same soft shading as the health bar.

## 0.3.21 (2026-11-23)

- Overhealing runs past the end of the health bar as an amber tail, instead of a thin edge. It's the same scale as the bar,
  so a longer tail is more overhealing on the way, up to a quarter of a bar.

## 0.3.20 (2026-11-23)

- Overhealing: a thin amber edge lights right of someone's health bar when the heals on the way (yours and others') are
  more than they're missing. The game hides health and heal numbers from add-ons, so it shows that there's overhealing
  on the way, not how much, and not heals that already landed. Settings, Overhealing turns it off.

## 0.3.19 (2026-11-23)

- Thorns and Fire Shield count for each other in buff reminders: they don't stack, so a tank wearing one isn't marked as
  missing the other.

## 0.3.18 (2026-11-23)

- Warlocks: your imp's Fire Shield is a tracked buff, for tanks by default, while an imp that knows it is out. The rebuff
  button and Buff binds cast it through the imp.
- Short buffs count as running out in their last quarter instead of the last 5 minutes, so Thorns and Fire Shield aren't
  flagged the moment they land.

## 0.3.17 (2026-11-23)

- Fixed buff reminders calling people buffed by someone else's Gift of the Wild (or Prayer of Fortitude, Arcane Brilliance)
  "missing": Mercy now reads each person's buff list instead of asking the game for one buff by name.
- `/mercy buffs` reports what Mercy reads on your target (or you) and what it decides about each buff, for bug reports.

## 0.3.16 (2026-11-23)

- Mana bars show for everyone by default (Settings, Mana bar: Everyone). A setting you've already chosen is kept.
- Buff reminders treat a buff and its group version as the same buff even before you've learned the group one: someone
  wearing another druid's Gift of the Wild no longer shows as missing Mark of the Wild.

## 0.3.15 (2026-11-12)

- Test mode shows debuffs fully in either dispel style: the invented players with a dispellable debuff get the coloured
  border too (Blizzard's overlay can't draw on them), whatever your class can remove.

## 0.3.14 (2026-11-09)

- Asks for Norgannon Core 1.26 or newer, the first Core with everything it uses. An older Core now gets a clear "update Norgannon Core" message instead of errors.

## 0.3.13, 2026-11-09

- Fixed frames leaving a gap or sitting on top of each other when someone joins or leaves the group in combat. The game
  now closes the gap itself as frames show and hide, keeping the order they had, and the panel grows or shrinks to
  match. The full sort (by role, class or name) runs again when combat ends.

## 0.3.12, 2026-11-08

- Fixed Target (and Assist and Focus) binds doing nothing: on Forever the game's own targeting action does nothing from
  a frame, so these, like spells, Buff and item binds, now go out as one-line macros naming the person (`/target party1`).

## 0.3.11, 2026-11-08

- `/mercy clicks` reports what each click on a frame did: the keys held, the action, the unit, and your target after.

## 0.3.10, 2026-11-08

- Letting go of a group you started dragging just before combat no longer trips "blocked action": the drop finishes
  when combat ends.

## 0.3.9, 2026-11-08

- The minimap list shows Mercy's role, "Healing frames", instead of whether the frames are locked.

## 0.3.8, 2026-11-08

- The role icon moved to the middle of the frame's left edge, between the dispel-type and debuff icons.

## 0.3.7, 2026-11-08

- Role icons sit on a small dark disc, so they read on the bright green bar.

## 0.3.6, 2026-11-08

- Fixed an error placing the role icon when the game hides a name from add-ons (the Target frame): the icons now
  hang off the name's edges without measuring it.

## 0.3.5, 2026-11-08

- Incoming heals stand apart from the green health bar: your own heals are a pale near-white, everyone else's a muted teal.

## 0.3.4, 2026-11-08

- The role icon sits just left of the name and the raid mark just right of it, so the top-left corner is free.
- The game's dispel-type icons are back there: one per type someone has that you can remove, so two types show two.

## 0.3.3, 2026-11-08

- The game's extra row of dispel-type icons is off: it sat under the role icon, top left. A dispellable debuff still
  lights the frame's border, and the debuff icons (bottom left) show each debuff with its type's colour.

## 0.3.2, 2026-11-07

- The HealersMate tab only shows when HealersMate is installed (on or off). Without it, `/mercy import HM2|...`
  still takes an export string.

## 0.3.1, 2026-11-07

- The text boxes in Mercy's settings (click-casting, Add a buff, the HealersMate import) are the suite's own, not
  Blizzard's, so they match the rest of the window.

## 0.3.0, 2026-11-07

- Built on NorgannonDB Core 1.20's `Core:NewAddon` and its client calls. Same commands; `/mercy help` lists them.
- The minimap row and the add-on menu now work like every suite add-on's: a click or a right-click opens Mercy's
  settings. Locking and unlocking the frames moved to **Shift-click**, so a habit from another add-on can't unlock them.
  The tooltip says whether the frames are locked.
- The "Show the minimap button" setting is gone: NorgannonDB > Minimap pins any add-on.

## 0.2.18, 2026-11-07

- "Same opacity for every group" (Frames tab, Panel opacity): one slider sets every group's panel opacity; turning it on gives them all the
  Party's. Off, each group keeps its own.

## 0.2.17, 2026-11-07

- Setting descriptions wrap onto several lines instead of being cut off with "…": each is allowed several lines, and a tab's list is laid
  out again once it has its real width.

## 0.2.16, 2026-11-07

- Test mode is for placing frames: while it's on, every group with people in it shows its name and can be dragged, even with the frames
  locked and panels off. Stopping it with the frames locked says how to unlock (/mercy unlock, or right-click the minimap button).

## 0.2.15, 2026-11-07

- **Fixed:** empty Target and Focus groups showed their names in test mode (and with panels off). An empty group now shows nothing unless
  /mercy unlock asks to see every group. A group with people in it shows its name as the handle to drag it by while the frames are
  unlocked, with or without panels.

## 0.2.14, 2026-11-07

- **The game's own raid frame dispel display is the default, in and out of combat:** the gradient, border and type icon the default
  raid frames show, drawn by the game on Mercy's frames. It looks the same before and during a fight. Saves move to it once.
- Mercy's own border is still a setting (Highlight: Mercy's border), now steady rather than pulsing, and out of combat only. If the game
  ever refuses to draw on Mercy's frames, Mercy's border stands in.

## 0.2.13, 2026-11-07

- **Fixed:** a pale bar could stay after the health fill when nobody was healing. Incoming heals and absorbs only redrew when the game
  reported a change, and this client hides their amounts even out of combat, so a missed update stuck. They're read again twice a second.
- Clear colours past the health fill: other people's incoming heals deep green, yours bright green, absorbs light blue. Grey is never one of them.

## 0.2.12, 2026-11-07

- **In combat, the game's own dispel overlay takes over.** Tested in game (ApiProbe): in combat this client errors on every aura read
  from an add-on, including the instance-id list Mercy's own highlight used. So Mercy's border is now out of combat only, and on entering
  combat Blizzard's overlay, drawn by the game's own code on our frames, switches on at once; it switches back when combat ends.
- Mercy no longer asks for auras in combat at all (it only produced errors). "Dispel N" by the group's name counts out of combat only.

## 0.2.11, 2026-11-07

- **Downranking buffs:** a buff rank can't go on anyone more than 10 levels below it ("Target is too low level"). The rebuff button, Buff
  binds and buffs bound by name now use the best rank that lands on each person (the party version goes by the lowest level in the
  party), read from your spellbook and their level, and update when they level. A rank you typed yourself is kept. Setting: Buffs tab,
  "Downrank buffs for low levels", on by default.
- **Fixed:** at login some party members' frames stayed blank (no name, no health) until something about them changed. A frame is now
  drawn the moment the game shows it, and the group is sorted and redrawn again 2 and 6 seconds after login.

## 0.2.10, 2026-11-07

- Blizzard's party and raid frames are left alone by default; "Hide Blizzard's party and raid frames" (Frames tab) hides them. Saves that
  had the old default show them again after a /reload.

## 0.2.9, 2026-11-07

- **A "Buff" bind:** put `Buff` on any button, and a click casts the buff that person is missing from you (whatever the Buffs tab tracks;
  Wisdom or Might for a paladin). Nothing happens if they need none. The spells tooltip shows what it will cast on each person. It's
  worked out out of combat; in combat it keeps the last answer.
- **What a bind can be:** a ? beside the modifier menu on the Click-casting tab lists every kind (spells, ranks, Buff, Target, Assist,
  Focus, Menu, Follow, Role, Item:, Macro:), and the README has the same table.

## 0.2.8, 2026-11-07

- Aggro is a thin rounded red line just outside the frame, instead of the game's thick aggro art that covered the mana bar. Your
  target's white border matches it.

## 0.2.7, 2026-11-07

- **Dragging works again:** grab a group by its name, out of combat. 0.2.3 locked every save so empty panels could hide, which also
  stopped dragging; the two are separate now and your save is unlocked once. "Lock the frames" (or /mercy lock) still stops dragging.
- /mercy unlock also shows every group's name, empty ones like Focus too, so they can be found and moved, until /mercy lock.

## 0.2.6, 2026-11-07

- The rebuff button stays put: when nobody needs a buff it's greyed with "0" and a click does nothing; in combat it greys the same way
  (the game freezes it then) and comes back live after. It shows the count of people who need a buff. "Rebuff button" on the Buffs tab
  still turns it off altogether.

## 0.2.5, 2026-11-07

- **A Buffs tab:** each tracked buff can be for Everyone, Mana users, Tanks or Off; add any other buff by typing its name or dragging it
  from your spellbook (Fear Ward, Power Infusion, Amplify Magic), and remove it again. One you can't cast is tracked but never offered on
  the rebuff button. Your class's buffs are still set up by default.
- **Show icons for:** What's missing (as before) or What they have. Up to three icons per frame either way, faded when a buff is running out.
- The dispel and buff counts and the rebuff button moved to a strip along the bottom of the group's panel, so the name has the top to itself.

## 0.2.4, 2026-11-07

- **Not bound yet:** beside the click-casting boxes, your spells that aren't bound to anything. On Friendly, every healing and helpful
  spell in your spellbook; on Hostile, your harmful ones. Drag one onto a box, or click it to fill the first empty box. They come from
  your own spellbook (the client says which are helpful), so every class, rank and language works without a list to keep up.
- Special binds have icons: a crosshair for Target, the suite's gear for Menu, and game icons for Assist, Focus, Follow and Role.

## 0.2.3, 2026-11-07

- **Panel opacity** for each group (Frames tab): Party, Raid, Tanks, Pets, Target and Focus each have their own, down to none.
- **Only when needed** (on by default): a group's panel shows only when someone's in it, and Target and Focus show only for friendly units
  (the game decides, in combat too). No more empty Target and Focus boxes.
- Frames start locked, so empty panels can hide; `/mercy unlock` or test mode still shows every label to drag. Older saves lock once.

## 0.2.2, 2026-11-07

- Cleaner text on the bars. It sat on a half pixel (the middle of an odd-height bar), which blurred it, and its dark edge was drawn on
  the diagonals on top of a shadow, which read as doubled. The text now sits on whole pixels with an even 1 px edge and no shadow.

## 0.2.1, 2026-11-07

- Health shows in full (1339, not 1.3K), current and missing alike, in combat too. "Short numbers" (Indicators) brings the short form back.

## 0.2.0, 2026-11-07

Helping you buff, and seeing who needs you:
- **Who needs your buffs:** out of combat, anyone missing one of your class's buffs, or with less than 5 minutes of it left, has its icon
  in their frame's top right (faded when it's only running out). Priest: Fortitude, Divine Spirit (mana users), Shadow Protection (off by
  default). Druid: Mark of the Wild, Thorns (tanks). Mage: Arcane Intellect (mana users). Paladin: any blessing of yours. Names come from
  the client, so every rank and language matches.
- **Rebuff button** by the group's name: each click casts on the next person who needs it, in range, or the party version (Prayer of
  Fortitude, Gift of the Wild) when three in one party do; a paladin's is Wisdom on mana users, Might on the rest. It hides in combat.
- **The group's summary**, by its name: "Dispel 2" (in combat too) and how many need each buff.
- The raid mark moved next to the role icon, to make room for the buff marker.
- Settings: Who needs your buffs, Rebuff button, Rebuff when less than N minutes, and each of your class's buffs on or off.

## 0.1.12, 2026-11-07

- Health and mana bars have the mockup's gradient: lighter on the top half, darker on the bottom half, the bar's own colour in the
  middle. It follows the fill as health changes and keeps the rounded corners.

## 0.1.11, 2026-11-07

- **Your buffs on people:** your HoTs and buffs on each person show bottom right, with their time, in combat too. Blizzard's own raid
  frame code draws them (its rule: buffs you cast that you can put on others, not self-only ones); Mercy draws its own if the game
  refuses. Debuff icons moved to bottom left. Settings: Your buffs, Most buff icons.
- **Fixed:** after dying and coming back, your frame kept saying Ghost with an empty bar. A health change now checks whether someone is
  dead first, and your own death, release and return redraw your frame.

## 0.1.10, 2026-11-07

Easier to read:
- Frames are about 10% larger in every layout (Standard is 132 x 52), with text a size up.
- Health under the name is in the bold font and full white.
- Names, health and status have a soft dark halo (four faint copies a pixel out) on top of the shadow, so they read on any bar
  colour without an outline's hard edge. The halo follows every write, secret values included.

## 0.1.9, 2026-11-07

- A group's panel fits the people in it: alone it wraps just your frame, and it grows and shrinks as people join and leave, in combat
  too (the panel isn't protected, so it can follow the game showing and hiding frames). Someone leaving mid-fight leaves a gap until
  combat ends, when the frames close up.

## 0.1.8, 2026-11-07

- The click-casting boxes show the spell's icon (or the item's or macro's) as soon as the text matches something you have, as
  HealersMate does. A name that matches nothing in your spellbook turns soft red, so a typo shows before you need it.

## 0.1.7, 2026-11-07

- **Rounded bars:** each layout ships masks the shape of its bars (`media/`, made by `tools/mercy_masks.py`), so health, incoming heals,
  absorbs and the power strip have round corners at their real size. The frame sits on a rounded card.
- **Current health** under the name, the new default (Text: Current, Missing, Percent or None). Saves that had the old default move to it once.
- The group's name sits top left on its panel.
- **Range:** frames next to you showed faded. Mercy now asks whether one of your bound heals can reach them first, and when the client
  can't check range at all, treats them as in range instead of fading them.

## 0.1.6, 2026-11-07

- The spells tooltip follows the keys you hold, as HealersMate's does: it shows the binds for Shift, Ctrl, Alt or none, every button
  with "Unbound" where there's nothing, and redraws the moment you press or let go of a modifier.
- Mouse buttons 4 and 5 are called Back and Forward.

## 0.1.5, 2026-11-07

Softer and rounded, closer to HealersMate (0.1.4's flat look went the wrong way, and its outlined text read as a border):
- The game's own modern raid frame art: soft gradient health and power fills, a rounded dark background, and rounded target and aggro
  frames (`RaidFrame-Hp-Fill`, `raidframe-hp-bg-white`, `_RaidFrame-Resource-*`, `RaidFrame-TargetFrame`, `RaidFrame-AgroFrame`).
  Plain textures stand in if a client lacks one.
- Bars sit 2 px inside the background, so it shows round them.
- The name is centred with missing health (or Dead, Offline) under it, with a soft shadow and no outline.
- A rounded panel behind each group, with its name centred at the top (setting: Panels behind the groups).

## 0.1.4, 2026-11-07

A modern look (it read like classic HealBot):
- Flat bars with a faint sheen from the top, instead of the glossy old bar texture.
- A crisp 1 px black edge around a dark slate well; the slate is what shows where health is missing.
- A thin 3 px power strip with a 1 px gap (6 px in the Classic layout), in softer power colours.
- The name sits in the middle on the left, missing health on the right, both outlined; the role icon is small, in the top corner.
- 3 px between frames.

## 0.1.3, 2026-11-07

- **Name colour** setting (Indicators): class or white. Class-coloured names, with a dark outline so they read on any bar, are the default.
- **Green bars are the default**, and a brighter, purer green (the old one leaned blue). Saves from 0.1.0 to 0.1.2 move to green bars once,
  since class bars were only ever the default there; choosing class bars again sticks.

## 0.1.2, 2026-11-07

- A new look: a pale holy yellow (`#ffeea0`) and a new mark, a halo over a falling drop of light. The red cross went: it's a protected
  emblem. Needs NorgannonDB Core 1.17.2, which carries the mark and the colour.

## 0.1.1, 2026-11-07

First look in game (a screenshot):
- Names showed twice, the second copy shifted right: the suite's text glow centres its copies, and these names are left-aligned. Unit frames
  use the font's shadow instead.
- Role icons were a wrong cut of an old texture. They're the client's own small role icons now (`roleicon-tiny-*` atlases).

## 0.1.0, 2026-11-07

First build: Stage 1 of `docs/mercy-v1.md`. Not yet run in game.

- **Frames:** Party, Raid, Tanks, Pets, Target and Focus on fixed unit buttons, shown by the game's own state drivers so they work in combat.
  Five layouts. Health, missing health or percent, incoming heals and absorbs, mana for healers, dead, offline, role, raid mark, aggro,
  low health and range fade, all drawn from secret values without reading them.
- **Dispel highlight:** a pulsing border in the debuff's colour for debuffs you can remove (`HARMFUL|RAID`), in combat too. "Blizzard style"
  uses the game's own overlay instead, through the same private aura container the game's raid frames use. If the count turns out secret in
  game, Mercy switches to Blizzard's overlay by itself.
- **Debuff icons:** drawn by Blizzard's container in combat; Mercy's own icons stand in if the client refuses it.
- **Click-casting:** five mouse buttons, eight modifier combinations, friendly and hostile; spells with ranks, items, macros, target,
  assist, focus, menu, follow and roles. Resurrect on click, target on cast, spells tooltip with casts left, Clique support.
- **HealersMate:** its saved binds and settings, or an export string, come over with `/mercy import`.
- **Test mode:** `/mercy test 5 | 25 | 40`.
- Needs NorgannonDB Core 1.17.1 (Mercy's registry entry and mark).
