-- guide.me: the best gear for a spec, for the Gear tab (GearPanel.lua). 20/11/2026, the user's
-- request: the player picks a spec (any class's) and sees the best items for it while leveling and
-- in dungeons, with where each one comes from.
--
-- Where each piece comes from: Data/Gear.lua: a quest's
-- reward, a 5-player dungeon's drop, a mob in the world that drops it often, a vendor. What each
-- is worth: the game's own stats (GetItemStats), scored with the spec's weights (ItemScore.lua,
-- yours where you changed them): the same score as the item tooltip.
--
-- A look is a class, a spec, a band of levels and whether dungeons count. Its items are scored a
-- few milliseconds a frame; the ones the client hasn't loaded yet are asked for quietly (no redraw
-- of the window when they come) and scored when they arrive. The rows follow the character sheet;
-- rings and trinkets get two.

local _, ns = ...
local L, Api = ns.L, ns.Api

local SLICE_MS = 3 -- scoring, per frame
local KEEP = 6 -- picks kept per row (the best and the next ones)
local NOW_BELOW = 9 -- "now": items that need up to 9 levels under yours...
local NOW_ABOVE = 2 -- ...and up to 2 above
local BAND_WIDTH = 9 -- "up to 40": items that need 31 to 40
local LAST_BAND = 55 -- "at 60": items that need 55 to 60
local MAX_LEVEL = 60
local WAIT_ITEMS = 20 -- seconds to wait for the items the server sends
local RETRY = 1 -- seconds between looks at what arrived
local WAND = 19
local WEAPON = 2
local POOR = 0 -- grey items never count
-- The level each class learns to wield a weapon in each hand.
local DUAL_WIELD = { WARRIOR = 20, ROGUE = 1, HUNTER = 20 }
local CLASS_BIT = { WARRIOR = 1, PALADIN = 2, HUNTER = 4, ROGUE = 8, PRIEST = 16, SHAMAN = 64, MAGE = 128,
  WARLOCK = 256, DRUID = 1024 }
ns.GEAR_CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local EMPTY = {}

-- The rows, in the character sheet's order: the equipment slots and the kinds of item that go
-- there. A one-hand weapon goes in the off hand only for a class that wields two.
local ROWS = {
  { key = "head", slots = { 1 }, locs = { INVTYPE_HEAD = true } },
  { key = "neck", slots = { 2 }, locs = { INVTYPE_NECK = true } },
  { key = "shoulder", slots = { 3 }, locs = { INVTYPE_SHOULDER = true } },
  { key = "back", slots = { 15 }, locs = { INVTYPE_CLOAK = true } },
  { key = "chest", slots = { 5 }, locs = { INVTYPE_CHEST = true, INVTYPE_ROBE = true } },
  { key = "wrist", slots = { 9 }, locs = { INVTYPE_WRIST = true } },
  { key = "hands", slots = { 10 }, locs = { INVTYPE_HAND = true } },
  { key = "waist", slots = { 6 }, locs = { INVTYPE_WAIST = true } },
  { key = "legs", slots = { 7 }, locs = { INVTYPE_LEGS = true } },
  { key = "feet", slots = { 8 }, locs = { INVTYPE_FEET = true } },
  { key = "finger", slots = { 11, 12 }, two = true, locs = { INVTYPE_FINGER = true } },
  { key = "trinket", slots = { 13, 14 }, two = true, locs = { INVTYPE_TRINKET = true } },
  { key = "mainhand", slots = { 16 }, locs = { INVTYPE_2HWEAPON = true, INVTYPE_WEAPON = true, INVTYPE_WEAPONMAINHAND = true } },
  { key = "offhand", slots = { 17 }, locs = { INVTYPE_WEAPONOFFHAND = true, INVTYPE_SHIELD = true, INVTYPE_HOLDABLE = true } },
  { key = "ranged", slots = { 18 }, locs = { INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true, INVTYPE_THROWN = true } },
}
ns.GEAR_ROWS = ROWS
local ROW_OF = {}
for _, row in ipairs(ROWS) do
  for loc in pairs(row.locs) do ROW_OF[loc] = row end
end
local OFF_HAND_ROW
for _, row in ipairs(ROWS) do if row.key == "offhand" then OFF_HAND_ROW = row end end

local function Data()
  if not ns.gearData and ns.LoadLater then ns.LoadLater("gear") end
  return ns.gearData
end

-- Specs and bands ------------------------------------------------------------------------

-- A class's specs the score knows (ItemScore.lua's weights), with the talent tree's name:
-- { key = "affliction/dps", tab, role, name }, tree by tree. A tree with two roles (Feral, cat
-- and bear) names the role.
function ns.GearSpecs(class)
  local data = ns.talentBuilds and ns.talentBuilds[class]
  local weights = ns.ITEM_WEIGHTS and ns.ITEM_WEIGHTS[class]
  local list = {}
  if not (data and weights) then return list end
  local seen, perTab = {}, {}
  for _, build in ipairs(data.builds or EMPTY) do
    local key = build.spec .. "/" .. build.role
    if weights[key] and not seen[key] then
      seen[key] = true
      list[#list + 1] = { key = key, tab = build.tab, role = build.role }
      perTab[build.tab] = (perTab[build.tab] or 0) + 1
    end
  end
  for _, spec in ipairs(list) do
    local tree = data.trees and data.trees[spec.tab]
    spec.name = ns.Localized(tree and tree.name) or spec.key
    if perTab[spec.tab] > 1 then
      spec.name = L.GEAR_SPEC_ROLE:format(spec.name, L["TALENT_ROLE_" .. spec.role:upper()])
    end
  end
  table.sort(list, function(a, b)
    if a.tab ~= b.tab then return a.tab < b.tab end
    return a.role < b.role
  end)
  return list
end

-- The bands of levels to look at from yours: "now" (what needs up to 9 levels under yours and 2
-- above), the next two tens ("up to 40": 31 to 40) and "at 60" (55 to 60). { key, label, min,
-- max, level (the level the weights and the armor you can wear are taken at) }.
function ns.GearBands(level)
  level = math.max(1, math.min(MAX_LEVEL, level or 1))
  local bands = { { key = "now", label = L.GEAR_BAND_NOW:format(level), min = math.max(1, level - NOW_BELOW),
    max = math.min(MAX_LEVEL, level + NOW_ABOVE), level = level } }
  local cap = (math.floor((level + NOW_ABOVE) / 10) + 1) * 10
  for _ = 1, 2 do
    if cap >= MAX_LEVEL then break end
    bands[#bands + 1] = { key = "to" .. cap, label = L.GEAR_BAND_TO:format(cap), min = cap - BAND_WIDTH, max = cap, level = cap }
    cap = cap + 10
  end
  if level + NOW_ABOVE < MAX_LEVEL then
    bands[#bands + 1] = { key = "at60", label = L.GEAR_BAND_60, min = LAST_BAND, max = MAX_LEVEL, level = MAX_LEVEL }
  end
  return bands
end

-- Where an item comes from ---------------------------------------------------------------

-- The leveling guide of your way that has a quest (its first visit), made once per look.
local function QuestGuides()
  local byQuest = {}
  for _, item in ipairs(ns.LevelingPath and ns.LevelingPath() or EMPTY) do
    for quest in pairs(item.quests or EMPTY) do
      if not byQuest[quest] then byQuest[quest] = item end
    end
  end
  return byQuest
end

-- Your faction's dungeon guide of a dungeon (by its area), or nil.
local function DungeonGuide(area)
  if not area then return nil end
  for _, guide in ipairs(ns.GetGuideList and ns.GetGuideList("dungeon") or EMPTY) do
    if guide.dungeon == area or guide.parent == area then return guide end
  end
  return nil
end

-- A dungeon's name, with its wing ("Scarlet Monastery: Armory").
local function DungeonName(dungeon)
  local name = ns.Localized(dungeon[1]) or "?"
  if dungeon.wing then name = L.GEAR_WING:format(name, L["GEAR_WING_" .. dungeon.wing:upper()]) end
  return name
end

local function NpcName(id)
  local npc = Data().npcs[id]
  local learned = ns.LearnedNames and ns.LearnedNames("npcNames")
  return (learned and learned[id]) or ns.Localized(npc and npc[1]) or ("#" .. id)
end

-- Where a quest's giver stands: { npc, mapID, x, y, name }, or nil.
local function QuestGiver(quest)
  local data = ns.questMapData
  local q = data and data.quests[quest]
  for _, npc in ipairs(q and q.g or EMPTY) do
    local entry = data.npcs[npc]
    for mapID, places in pairs(entry and entry[2] or EMPTY) do
      local learned = ns.LearnedNames and ns.LearnedNames("npcNames")
      return { npc = npc, mapID = mapID, x = places[1], y = places[2],
        name = (learned and learned[npc]) or ns.Localized(entry[1]) }
    end
  end
  return nil
end

-- The sources of an item this look can use: a list of { kind = "quest" | "dungeon" | "world" |
-- "vendor", ... }, the ones you can do alone first; empty when none.
local function Sources(entry, look)
  local list = {}
  local quests = ns.questMapData and ns.questMapData.quests or EMPTY
  for _, quest in ipairs(entry.q or EMPTY) do
    local q = quests[quest]
    if q and (q.g or q.go)
      and not (q.r and look.raceBit and not ns.HasFlag(q.r, look.raceBit))
      and not (q.c and not ns.HasFlag(q.c, look.classBit)) then
      local state = look.own and look.QuestState and look.QuestState(quest) or "available"
      if state and state ~= "done" then
        list[#list + 1] = { kind = "quest", quest = quest, state = state, level = q.l }
      end
    end
  end
  for _, npc in ipairs(entry.v or EMPTY) do list[#list + 1] = { kind = "vendor", npc = npc } end
  if entry.n then list[#list + 1] = { kind = "world", npc = entry.n[1], chance = entry.n[2] } end
  if look.dungeons then
    for _, d in ipairs(entry.d or EMPTY) do
      local dungeon = Data().dungeons[d[1]]
      if dungeon then
        list[#list + 1] = { kind = "dungeon", key = d[1], boss = d[2] ~= 0 and d[2] or nil, chance = d[3] }
      end
    end
  end
  return list
end

-- What a source says, and what a click on it does: text, tip (lines), action ({ trip = point } to
-- take the arrow there, or { guide = id } to open a dungeon's guide), for an item `name`.
function ns.GearSourceText(source, name)
  if source.kind == "quest" then
    local QuestName = select(2, ns.QuestMapLookup())
    local title = QuestName and QuestName(source.quest) or ("#" .. source.quest)
    local giver = QuestGiver(source.quest)
    local zone = giver and ns.ZoneName(giver.mapID) or "?"
    local text = source.level and L.GEAR_FROM_QUEST_LEVEL:format(title, zone, source.level) or L.GEAR_FROM_QUEST:format(title, zone)
    local guide = source.guide
    if guide then text = L.GEAR_IN_YOUR_GUIDE:format(text, ns.GuideTitle(guide)) end
    local tip = { giver and L.GEAR_TIP_GIVER:format(giver.name or "?", zone) or text }
    if source.state == "level" then tip[#tip + 1] = L.GEAR_TIP_QUEST_LEVEL end
    if source.state == "locked" then tip[#tip + 1] = L.GEAR_TIP_QUEST_LOCKED end
    if source.state == "active" or source.state == "ready" then tip[#tip + 1] = L.GEAR_TIP_QUEST_ACTIVE end
    if giver then
      tip[#tip + 1] = L.GEAR_TIP_GO
      return text, tip, { trip = giver }
    end
    return text, tip, nil
  end
  if source.kind == "vendor" or source.kind == "world" then
    local npc = Data().npcs[source.npc]
    local at = npc and npc.at
    local zone = at and ns.ZoneName(at[1]) or "?"
    local who = NpcName(source.npc)
    local text
    if source.kind == "vendor" then
      text = L.GEAR_FROM_VENDOR:format(who, zone)
    else
      text = L.GEAR_FROM_MOB:format(who, zone, math.floor(source.chance + 0.5))
    end
    if not at then return text, { text }, nil end
    return text, { text, L.GEAR_TIP_GO }, { trip = { npc = source.npc, mapID = at[1], x = at[2], y = at[3], name = who } }
  end
  -- A dungeon: its guide when your faction has one, else its entrance.
  local dungeon = Data().dungeons[source.key]
  local where = DungeonName(dungeon)
  local text
  if source.boss then
    text = source.chance and L.GEAR_FROM_BOSS_CHANCE:format(NpcName(source.boss), where, math.floor(source.chance + 0.5))
      or L.GEAR_FROM_BOSS:format(NpcName(source.boss), where)
  else
    text = L.GEAR_FROM_DUNGEON:format(where)
  end
  local tip = { text, L.GEAR_TIP_DUNGEON:format(dungeon.min or 1, dungeon.max or MAX_LEVEL) }
  local guide = DungeonGuide(dungeon.area)
  if guide then
    tip[#tip + 1] = L.GEAR_TIP_GUIDE:format(ns.GuideTitle(guide))
    return text, tip, { guide = guide.id }
  end
  if dungeon.at then
    tip[#tip + 1] = L.GEAR_TIP_GO
    return text, tip, { trip = { mapID = dungeon.at[1], x = dungeon.at[2], y = dungeon.at[3], name = where } }
  end
  return text, tip, nil
end

-- Does what a source's click says (GearPanel.lua): the arrow to the place, or the dungeon's guide.
function ns.GearGo(action, itemName)
  if not action then return false end
  if action.guide then
    ns.ChooseGuide(action.guide)
    return true
  end
  return ns.StartPlaceTrip and ns.StartPlaceTrip("gear", L.GEAR_GO:format(itemName or "?"), action.trip) or false
end

-- Scoring a look ---------------------------------------------------------------------------

-- How an item's weapon damage counts in a row.
local function Kind(row, info)
  if row.key == "ranged" then return info.subclassID == WAND and "wand" or "ranged" end
  if row.key == "offhand" and info.classID == WEAPON then return "offhand" end
  return "melee"
end

local look -- the look being worked on or shown: see ns.GearLook
local driver = CreateFrame("Frame")
driver:Hide()

-- One item: skipped (false), waiting for the server (nil), or scored into its row (true).
local function Consider(id, entry, item)
  local l = look
  local instant = Api.GetItemInfoInstant(id)
  if not instant then return false end
  local row = ROW_OF[instant.equipLoc]
  local alsoOff = instant.equipLoc == "INVTYPE_WEAPON" and l.dualWield
  if not row then return false end
  if not ns.ItemUsableByClass(instant, l.class, l.band.level) then return false end
  local sources = Sources(entry, l)
  if #sources == 0 then return false end
  local info = Api.GetItemInfo(id, true)
  if not info then
    if Api.IsItemMissing(id) then return false end
    return nil
  end
  if (info.quality or 1) <= POOR then return false end
  -- (the game's required level; for an item that needs none, a ring of a dungeon, the base's
  -- guess: 5 under its item level)
  local required = info.requiredLevel and info.requiredLevel > 0 and info.requiredLevel or entry[1]
  if required > l.band.max or required < l.band.min then return false end
  -- Your own class: what the game's tooltip says you can't use (another class's, a reputation). Not
  -- for armor you only learn at a later level (plate at 40): its tooltip is red because of today's
  -- level, and it went missing from the bands to come.
  if l.own and ns.ItemUsableByClass(instant, l.class, Api.GetPlayerLevel() or 1)
    and ns.ItemUsableByGame and ns.ItemUsableByGame(info.link, l.band.level) == false then return false end
  for _, source in ipairs(sources) do
    if source.kind == "quest" then source.guide = l.questGuides[source.quest] end
  end
  local function Add(target)
    local kind = Kind(target, info)
    local score = ns.ItemScoreWith(info.link, l.weights, kind)
    if score <= 0 then return end
    local list = l.rows[target.key]
    list[#list + 1] = { id = id, link = info.link, name = info.name, quality = info.quality, icon = instant.icon,
      score = score, required = required, sources = sources, loc = info.equipLoc, kind = kind,
      twoHand = info.equipLoc == "INVTYPE_2HWEAPON" }
    l.added = true
  end
  Add(row)
  if alsoOff then Add(OFF_HAND_ROW) end
  return true
end

-- The picks of each row in order, best first; a main-hand one-hand weapon counts with the best
-- off-hand beside it, against a two-hand weapon.
local function Sort(l)
  local bestOff = 0
  for _, pick in ipairs(l.rows.offhand) do bestOff = math.max(bestOff, pick.score) end
  for key, list in pairs(l.rows) do
    for _, pick in ipairs(list) do
      pick.rank = pick.score
      if key == "mainhand" and not pick.twoHand then pick.rank = pick.score + bestOff end
    end
    table.sort(list, function(a, b)
      if a.rank ~= b.rank then return a.rank > b.rank end
      return a.id < b.id
    end)
    -- the same item once (a ring found as a quest's and a vendor's). KEEP of each kind: this runs
    -- after every slice, and a one-hand weapon may only win once a later slice brings an off-hand.
    local seen, kept, count = {}, {}, { [true] = 0, [false] = 0 }
    for _, pick in ipairs(list) do
      if not seen[pick.id] and count[pick.twoHand] < KEEP then
        seen[pick.id], count[pick.twoHand] = true, count[pick.twoHand] + 1
        kept[#kept + 1] = pick
      end
    end
    l.rows[key] = kept
  end
  local main = l.rows.mainhand[1]
  l.twoHand = main and main.twoHand or false
end

-- What you wear in a row's slots, scored like the picks (your own class only): { link, id,
-- score } each, best first.
local function Worn(l)
  local worn = {}
  for _, row in ipairs(ROWS) do
    local list = {}
    for _, slot in ipairs(row.slots) do
      local link = Api.GetEquippedItemLink(slot)
      if link then
        local info = Api.GetItemInfo(link, true)
        local kind = info and Kind(row, info) or "melee"
        list[#list + 1] = { link = link, id = tonumber(link:match("item:(%d+)")), score = ns.ItemScoreWith(link, l.weights, kind) }
      end
    end
    table.sort(list, function(a, b) return a.score > b.score end)
    worn[row.key] = list
  end
  return worn
end

local function Finish(l)
  Sort(l)
  if l.own then l.worn = Worn(l) end
  l.version = l.version + 1
end

-- A frame's work: the items still to look at, then the ones that were on their way.
driver:SetScript("OnUpdate", function(self)
  local l = look
  if not l or l.done then
    self:Hide()
    return
  end
  local now = Api.GetTime()
  if l.i > #l.ids then
    -- Waiting for items the server sends: a look at them every RETRY seconds, up to WAIT_ITEMS.
    if #l.waiting == 0 or now - l.started > WAIT_ITEMS then
      l.done = true
      l.missing = #l.waiting
      Finish(l)
      self:Hide()
      return
    end
    if not l.arrived and now - (l.waitedAt or now) < RETRY then return end
    l.arrived = false
    l.waitedAt = now
    l.ids, l.waiting, l.i = l.waiting, {}, 1
    l.waitSet = {}
  end
  local data = Data()
  local start = Api.ProfileMs()
  local count = 0
  while l.i <= #l.ids do
    local id = l.ids[l.i]
    l.i = l.i + 1
    local result = Consider(id, data.items[id])
    if result == nil then
      l.waiting[#l.waiting + 1] = id
      l.waitSet[id] = true
    end
    count = count + 1
    if start then
      if Api.ProfileMs() - start >= SLICE_MS then break end
    elseif count >= 40 then
      break
    end
  end
  if l.i > #l.ids then
    l.waitedAt = now
    l.added = false
    Finish(l)
  elseif l.added then
    -- (the rows in order while the pass goes on: the tab draws them as they come)
    l.added = false
    Sort(l)
    l.version = l.version + 1
  end
end)

local events = CreateFrame("Frame")
events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
events:SetScript("OnEvent", function(_, _, itemID)
  if look and not look.done and look.waitSet and look.waitSet[itemID] then look.arrived = true end
end)

-- Starts a look (class, spec key, band from ns.GearBands, dungeons on or off) and returns it:
-- { rows = { [row key] = picks }, worn (your class), twoHand, done, version (counts the times
-- it changed), total (items in the band), waiting (on their way) }. The same look again returns
-- the one there is (not worked out again until something changes: ns.GearForget).
function ns.GearLook(class, key, band, dungeons)
  local id = table.concat({ class, key, band.key, band.min, band.max, dungeons and "d" or "-" }, "|")
  if look and look.id == id then return look end
  local data = Data()
  local weights = ns.SpecWeights and ns.SpecWeights(class, key, band.level)
  local own = class == Api.GetPlayerClassToken()
  local l = {
    id = id, class = class, key = key, band = band, dungeons = dungeons, own = own, weights = weights,
    classBit = CLASS_BIT[class], raceBit = ns.RACE_MASK and ns.RACE_MASK[Api.GetPlayerRaceID() or 0],
    dualWield = (DUAL_WIELD[class] or 99) <= band.level,
    rows = {}, ids = {}, i = 1, waiting = {}, waitSet = {}, version = 0, started = Api.GetTime(),
    questGuides = QuestGuides(),
  }
  if own and ns.QuestMapLookup then l.QuestState = ns.QuestMapLookup() end
  for _, row in ipairs(ROWS) do l.rows[row.key] = {} end
  if data and weights then
    for itemID, entry in pairs(data.items) do
      local required = entry[1]
      -- (the base's required level is a guess for some items: a little room under the band)
      if required <= band.max and required >= band.min - BAND_WIDTH then l.ids[#l.ids + 1] = itemID end
    end
    table.sort(l.ids)
  end
  l.total = #l.ids
  if not (data and weights) then
    l.done = true
    l.version = 1
  end
  look = l
  driver:Show()
  return l
end

-- Forgets the look, to work it out again (your gear or level changed, a quest was done).
function ns.GearForget()
  look = nil
  driver:Hide()
end

-- Your pick-spec line under the stop (QuestCare.lua's rows, Guide.lua): from level 10 (before it
-- there are no talents to tell by), while guide.me can't tell your spec. A click opens the Gear
-- tab to pick it; a right click keeps the recommended one (it counts as picked then).
function ns.GearSpecCare()
  if (Api.GetPlayerLevel() or 1) < 10 or not (ns.ItemSpecUnknown and ns.ItemSpecUnknown()) then return nil end
  local spec = ns.ItemSpec()
  return {
    kind = "spec", mark = "plus", label = L.GEAR_SPEC_CARE_LABEL, text = L.GEAR_SPEC_CARE,
    tip = { L.GEAR_SPEC_CARE_TIP:format(spec and spec.name or "?"), L.GEAR_SPEC_CARE_CLICK, L.GEAR_SPEC_CARE_RIGHT },
    click = function() ns.OpenSettings("gear") end,
    rightClick = function()
      local now = ns.ItemSpec()
      if now then ns.SetItemSpec(now.key) end
    end,
  }
end

-- Your gear or level changed, a quest was taken or done: the look is worked out again.
do
  local watch = CreateFrame("Frame")
  for _, event in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "QUEST_TURNED_IN", "QUEST_ACCEPTED" }) do
    pcall(watch.RegisterEvent, watch, event)
  end
  watch:SetScript("OnEvent", function()
    if look and look.own then
      look.stale = true
    end
  end)
end

-- For /gm debug and the tests.
function ns.GearDebugInfo()
  local l = look
  if not l then return { data = Data() ~= nil } end
  local rows = {}
  for key, list in pairs(l.rows) do
    rows[key] = {}
    for i, pick in ipairs(list) do rows[key][i] = { id = pick.id, score = math.floor(pick.score * 10 + 0.5) / 10 } end
  end
  return { data = true, id = l.id, done = l.done, total = l.total, waiting = #l.waiting, missing = l.missing,
    passed = l.i > #l.ids, twoHand = l.twoHand, rows = rows }
end
