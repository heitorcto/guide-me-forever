-- guide.me: guide engine.
-- Guide blocks (Guides/*.lua, generated) register themselves here.
-- The current step is worked out from the game every time, never stored: a step is done
-- when the quest log or the completed quests say so. Skipped quests are the only state kept.
-- The window, the arrow and the chat all read ns.current, which ns.Refresh() fills in.

local _, ns = ...
local L, Api = ns.L, ns.Api

-- Format 1: zone guides, every step on the guide's map.
-- Format 2: steps may carry their own `map`, a `dungeon` (done inside it; the spot is its
-- entrance) and `objectives` (which objective numbers of the quest the step covers).
local GUIDE_FORMATS = { [1] = true, [2] = true }
local NEXT_STEPS_IN_CHAT = 2
local QUEST_COLOR = "|cffffd100"
local GRAY = "|cff999999"
local END = "|r"

-- Race bits used in the quest data. Forever's new races
-- (95 Alliance, 96 Horde) go above 2^32, so the bits are tested with arithmetic.
local RACE_MASK = {
  [1] = 1, [2] = 2, [3] = 4, [4] = 8, [5] = 16, [6] = 32, [7] = 64, [8] = 128,
  [9] = 256, [10] = 512, [11] = 1024, [22] = 2097152, [24] = 8388608,
  [25] = 16777216, [26] = 33554432, [95] = 4294967296, [96] = 8589934592,
}

local function HasFlag(mask, flag)
  return mask % (2 * flag) >= flag
end
ns.RACE_MASK, ns.HasFlag = RACE_MASK, HasFlag

-- XP from each level to the next (index = level): Classic's table, the same in Forever (the
-- client asks 54,500 at level 32).
local XP_TO_NEXT = {
  400, 900, 1400, 2100, 2800, 3600, 4500, 5400, 6500, 7600, -- 1-10
  8800, 10100, 11400, 12900, 14400, 16000, 17700, 19400, 21300, 23200, -- 11-20
  25200, 27300, 29400, 31700, 34000, 36400, 38900, 41400, 44300, 47400, -- 21-30
  50800, 54500, 58600, 62800, 67100, 71600, 76100, 80800, 85700, 90700, -- 31-40
  95800, 101000, 106300, 111800, 117500, 123200, 129100, 135100, 141200, 147500, -- 41-50
  153900, 160400, 167100, 173900, 180800, 187900, 195000, 202300, 209800, -- 51-59
}

-- The XP still missing to reach a level (0 when you are there).
function ns.XPToLevel(target)
  local level = Api.GetPlayerLevel() or 1
  if level >= target then return 0 end
  local xp, max = Api.GetPlayerXP()
  local need = (max and max > 0 and max or XP_TO_NEXT[level] or 0) - (xp or 0)
  for l = level + 1, target - 1 do need = need + (XP_TO_NEXT[l] or 0) end
  return need
end

-- The XP a quest gives you at your level: less once it is more than 5 levels below you.
local function QuestXP(quest, level)
  local xp = quest and quest.xp or 0
  local below = level - (quest and quest.level or level)
  if below <= 5 then return xp end
  return math.floor(xp * (({ 0.8, 0.6, 0.4, 0.2 })[below - 5] or 0.1) + 0.5)
end

-- Lua errors caught by the guide (ns.Refresh and the extras it calls), the last 20, in
-- GuideMeDB.errors: { when, where, message } (the message with its stack).
local MAX_ERRORS = 20
function ns.NoteError(where, message)
  if not ns.db then return end
  ns.db.errors = ns.db.errors or {}
  local list = ns.db.errors
  list[#list + 1] = { when = date and date("%Y-%m-%d %H:%M:%S") or "", where = where, message = tostring(message) }
  while #list > MAX_ERRORS do table.remove(list, 1) end
end

-- Minutes of killing mobs of your level for that much XP (with resting; as the optimizer
-- counts grinding: 90 mobs an hour).
local GRIND_KILLS_PER_HOUR = 90
function ns.GrindMinutes(xp, level)
  return math.max(1, math.floor(xp / ((level * 5 + 45) * GRIND_KILLS_PER_HOUR) * 60 + 0.5))
end

ns.guides = {}

function ns.RegisterGuide(guide)
  assert(GUIDE_FORMATS[guide.format],
    ("GuideMe: guide %s uses format %s, which this version can't read"):format(
      tostring(guide.id), tostring(guide.format)))
  guide.kind = guide.kind or "zone"
  ns.guides[#ns.guides + 1] = guide
end

-- Quests the game calls complete from the start though there is a deed to do (`untilTurnin` in a
-- guide's data: Dreadsteed of Xoroth, whose ritual has no objective line in the log): not "ready"
-- until handed in (Api.IsQuestReady).
do
  local deeds, seen = {}, 0
  function ns.QuestNeedsDeed(questID)
    if seen ~= #ns.guides then
      for i = seen + 1, #ns.guides do
        for id, quest in pairs(ns.guides[i].quests or {}) do
          if quest.untilTurnin then deeds[id] = true end
        end
      end
      seen = #ns.guides
    end
    return deeds[questID] == true
  end
end

-- The map a step happens on: its own, else the guide's.
function ns.StepMap(guide, step)
  return step.map or guide.mapID
end

-- "Stranglethorn Vale, part 3 of 6" for a zone guide (a visit of the zone, numbered along your way:
-- ZonePart; "Wetlands" when your way has one), "Blackfathom Deeps" for a dungeon, "Warlock quests"
-- for a class. From 14 to
-- 15/11/2026 the visits in a row at the same levels were one guide, "Leveling 35"; then a friend of
-- the user's couldn't find the Redridge guide any more, and the user went back to the zones, with
-- a search in the list (SettingsPanel.lua): "deixar os locais mesmo separadinhos, que nem tinha
-- antes, e uma barra de busca ali para o cara ficar livre".
local ZonePart -- (Your way, below)

function ns.GuideTitle(guide)
  -- (a profession guide, ProfGuide.lua: "Alchemy (1-300)")
  if guide.kind == "profession" then return L.PGUIDE_TITLE:format(ns.ProfessionName(guide.skill) or "?") end
  -- (a special guide, Guides/Extras.lua: the item it gets, "Cozy Sleeping Bag")
  if guide.kind == "dungeon" or guide.kind == "extra" then return ns.Localized(guide.title) or "?" end
  -- (a reputation guide, Guides/Reputations.lua: the faction's name as the game says it)
  if guide.kind == "reputation" then return ns.RepFactionName(guide, guide.repFaction) end
  -- (the level 60 mount's own guide: "Montaria do 60: Corcel Infernal de Xoroth")
  if guide.kind == "class" and guide.mount then
    return L.CLASS_MOUNT_GUIDE:format(L["CLASS_MOUNT_NAME_" .. tostring(guide.class)] or ns.QuestTitle(guide, guide.mount) or "?")
  end
  -- (the level 60 armor chain's own guide: "Tier 0.5 de Bruxo")
  if guide.kind == "class" and guide.armor then return L.CLASS_ARMOR_GUIDE:format(Api.GetClassName(guide.class)) end
  if guide.kind == "class" then return L.CLASS_GUIDE:format(Api.GetClassName(guide.class)) end
  -- (a missed chain's own guide: "Corrente de A bruxa má", ns.ChainGuide below)
  if guide.kind == "chain" then return L.CHAIN_GUIDE_TITLE:format(ns.QuestTitle(guide, guide.forQuest) or "?") end
  local zone = ns.ZoneName(guide.mapID)
  -- (a loremaster guide, Guides/Loremaster.lua: every quest of a zone)
  if guide.kind == "loremaster" then return L.LORE_TITLE:format(zone or "?") end
  local part, parts = ZonePart(guide)
  if part and parts > 1 then return L.SEGMENT_TITLE:format(zone, part, parts) end
  return zone
end

-- English names of the zones with leveling guides: the list's search
-- finds a zone by them too, whatever the client's language ("Redridge" in a Portuguese client,
-- where the game calls it "Montanhas Cristarrubra").
local ZONE_ENGLISH = {
  [1411] = "Durotar", [1412] = "Mulgore", [1413] = "The Barrens", [1416] = "Alterac Mountains",
  [1417] = "Arathi Highlands", [1418] = "Badlands", [1419] = "Blasted Lands", [1420] = "Tirisfal Glades",
  [1421] = "Silverpine Forest", [1422] = "Western Plaguelands", [1423] = "Eastern Plaguelands",
  [1424] = "Hillsbrad Foothills", [1425] = "The Hinterlands", [1426] = "Dun Morogh", [1427] = "Searing Gorge",
  [1428] = "Burning Steppes", [1429] = "Elwynn Forest", [1431] = "Duskwood", [1432] = "Loch Modan",
  [1433] = "Redridge Mountains", [1434] = "Stranglethorn Vale", [1435] = "Swamp of Sorrows", [1436] = "Westfall",
  [1437] = "Wetlands", [1438] = "Teldrassil", [1439] = "Darkshore", [1440] = "Ashenvale",
  [1441] = "Thousand Needles", [1442] = "Stonetalon Mountains", [1443] = "Desolace", [1444] = "Feralas",
  [1445] = "Dustwallow Marsh", [1446] = "Tanaris", [1447] = "Azshara", [1448] = "Felwood",
  [1449] = "Un'Goro Crater", [1451] = "Silithus", [1452] = "Winterspring", [2521] = "Zephras Isle",
  [2548] = "Riverglades", [2482] = "Mount Hyjal",
}

-- Lower case without accents, for the search: "Crepúsculo" and "crepusculo" are the same.
local FOLD = {
  ["á"] = "a", ["à"] = "a", ["â"] = "a", ["ã"] = "a", ["ä"] = "a", ["Á"] = "a", ["À"] = "a", ["Â"] = "a",
  ["Ã"] = "a", ["Ä"] = "a", ["é"] = "e", ["è"] = "e", ["ê"] = "e", ["ë"] = "e", ["É"] = "e", ["È"] = "e",
  ["Ê"] = "e", ["Ë"] = "e", ["í"] = "i", ["ì"] = "i", ["î"] = "i", ["ï"] = "i", ["Í"] = "i", ["Î"] = "i",
  ["Ï"] = "i", ["ó"] = "o", ["ò"] = "o", ["ô"] = "o", ["õ"] = "o", ["ö"] = "o", ["Ó"] = "o", ["Ô"] = "o",
  ["Õ"] = "o", ["Ö"] = "o", ["ú"] = "u", ["ù"] = "u", ["û"] = "u", ["ü"] = "u", ["Ú"] = "u", ["Û"] = "u",
  ["Ü"] = "u", ["ç"] = "c", ["Ç"] = "c", ["ñ"] = "n", ["Ñ"] = "n", ["ß"] = "ss", ["œ"] = "oe", ["Œ"] = "oe",
}
local function Fold(text)
  return (tostring(text or ""):gsub("[\195\197][\128-\191]", FOLD):lower())
end
ns.FoldForSearch = Fold

-- Does a guide of the leveling list match what was typed in its search? Every word of it must:
-- a number, the guide's levels ("35" finds the guides at level 35); else a part of its name, in
-- the client's language or in English ("cristarrubra", "redridge", "selva 35").
function ns.GuideMatches(guide, query)
  local names = Fold(ns.GuideTitle(guide))
  if guide.kind == "zone" or guide.kind == "loremaster" then
    names = names .. " " .. Fold(ZONE_ENGLISH[guide.mapID])
  elseif type(guide.title) == "string" then
    names = names .. " " .. Fold(guide.title)
  end
  local low, high = ns.ShownLevels(guide)
  for word in Fold(query):gmatch("[^%s,;]+") do
    local level = tonumber(word)
    if level then
      if not (low and high and level >= low and level <= high) then return false end
    elseif not names:find(word, 1, true) then
      return false
    end
  end
  return true
end

-- The levels a guide shows: the character's for a zone segment (from the optimizer), else the
-- quests'. A race whose own way joins the route ahead of the race that plays the route from
-- level 1 has its own on the first segments after it joins (`levelsFor`;
-- 14/11/2026, the user: a Skyborne went from "16-17" to "14-17" in the list). Only what is shown:
-- what the guide asks for stays the segment's.
function ns.ShownLevels(guide)
  local raceBit = RACE_MASK[Api.GetPlayerRaceID() or 0]
  if raceBit then
    for _, levels in ipairs(guide.levelsFor or {}) do
      if HasFlag(levels.races, raceBit) then return levels.entry, levels.exit end
    end
  end
  return guide.entryLevel or guide.minLevel, guide.exitLevel or guide.maxLevel
end

-- Level range to show: "21-22", or "29" when it starts and ends at the same level.
function ns.GuideLevels(guide)
  local low, high = ns.ShownLevels(guide)
  if low == high then return tostring(low) end
  return ("%d-%d"):format(low, high)
end

-- What to say when a guide has no steps left ("Duskwood, part 2 of 4 is done!"); the window adds
-- the next one of the route.
function ns.FinishedText(guide)
  return L.GUIDE_FINISHED:format(ns.GuideTitle(guide))
end

-- Your way ----------------------------------------------------------------------
-- The zone guides are visits of a zone, in the order to play them: the route (Guides/Route.lua)
-- and each race's own way from its starting zone until it joins the route (`next`).
-- { count, route, chains, byID }: the route as visits and dungeons ({ dungeon = id }) in order,
-- each race's way ({ items, join, startMap, side }) and every guide by its id. Made again when
-- guides are added (a faction's guides load at login).
local wayCache

local function Ways()
  local count = #ns.guides
  if wayCache and wayCache.count == count and wayCache.routeTable == ns.route then return wayCache end
  local cache = { count = count, routeTable = ns.route, route = {}, chains = {}, byID = {} }
  local zone, order = {}, {}
  for _, guide in ipairs(ns.guides) do
    cache.byID[guide.id] = guide
    -- (a dungeon split into the journal's wings: its old id goes to the first wing, 11/12/2026)
    if guide.alias and not cache.byID[guide.alias] then cache.byID[guide.alias] = guide end
    if guide.kind == "zone" then
      zone[guide.id] = guide
      order[#order + 1] = guide
    end
  end
  -- The route (a visit it has twice is listed once; the other faction's are left out).
  local placed = {}
  for _, entry in ipairs(ns.route or {}) do
    local guide = zone[entry.id]
    if guide and not placed[guide.id] then
      placed[guide.id] = true
      cache.route[#cache.route + 1] = guide
    elseif not guide and entry.dungeon then
      cache.route[#cache.route + 1] = { dungeon = entry.id }
    end
  end
  -- (what another way leads into)
  local into = {}
  for _, guide in ipairs(order) do
    if guide.next then into[guide.next] = true end
    for _, way in ipairs(guide.nextFor or {}) do into[way.id] = true end
  end
  -- Each race's way: from a visit nothing leads to (its starting zone), along `next`, until it
  -- reaches the route or another way (where it joins it). Then whatever is left (a visit only
  -- another race's nextFor leads to), as a way of its own.
  local function Way(head, side)
    local items, guide = {}, head
    for _ = 1, #order do
      if not guide or placed[guide.id] then break end
      placed[guide.id] = true
      items[#items + 1] = guide
      guide = guide.next and zone[guide.next]
    end
    if #items > 0 then
      cache.chains[#cache.chains + 1] = { items = items, join = guide, startMap = head.mapID, side = side }
    end
  end
  for _, guide in ipairs(order) do
    if not placed[guide.id] and not into[guide.id] then Way(guide, false) end
  end
  for _, guide in ipairs(order) do
    if not placed[guide.id] then Way(guide, true) end
  end
  wayCache = cache
  return cache
end

-- The guide of an id: a zone visit (the route, `next`), a dungeon or a class guide; "-1" for a zone
-- guide picked before the zones were split into visits; the first visit of a chapter's id saved
-- from 14 to 15/11/2026 ("alliance-stranglethorn-2+": ChapterIDs, below, moves it once).
function ns.GuideByID(id)
  if not id then return nil end
  -- (a missed chain's own guide, made in the game: ns.ChainGuide)
  if id:sub(1, 6) == "chain-" then return ns.ChainGuideByID and ns.ChainGuideByID(id) end
  local byID = Ways().byID
  local guide = byID[id] or byID[id .. "-1"] or byID[(id:gsub("%+$", ""))]
  -- (a loremaster guide is compiled the first time it is asked for: Locales.lua)
  if not guide and id:find("-lore-", 1, true) and ns.LoadLater then
    ns.LoadLater("loremaster")
    guide = Ways().byID[id]
  end
  return guide
end

-- The race's starting zone, to tell its own way from the others' (the list shows yours).
local RACE_START_MAP = {
  [1] = 1429, [3] = 1426, [7] = 1426, [4] = 1438, [95] = 2521, -- Elwynn, Dun Morogh, Teldrassil, Zephras
  [2] = 1411, [8] = 1411, [5] = 1420, [6] = 1412, [96] = 2521, -- Durotar, Tirisfal, Mulgore, Zephras
}

-- Your leveling in the order to play it: your race's way from its starting zone, then the route
-- from where that way joins it (all of the route for the race that starts on it). Zone visits, and
-- { dungeon = id } where the route has a dungeon run. A race the guide doesn't know: every way.
function ns.LevelingPath()
  local cache = Ways()
  local start = RACE_START_MAP[Api.GetPlayerRaceID() or 0]
  local items = {}
  local way
  for _, chain in ipairs(cache.chains) do
    if start and not chain.side and chain.startMap == start then
      way = chain
      break
    end
  end
  local from = 1
  if way then
    for _, item in ipairs(way.items) do items[#items + 1] = item end
    from = #cache.route + 1
    for i, item in ipairs(cache.route) do
      if item == way.join then
        from = i
        break
      end
    end
  elseif not start then
    local others = {}
    for _, chain in ipairs(cache.chains) do
      for _, item in ipairs(chain.items) do others[#others + 1] = item end
    end
    table.sort(others, function(a, b)
      local la, lb = a.entryLevel or a.minLevel, b.entryLevel or b.minLevel
      if la ~= lb then return la < lb end
      return a.id < b.id
    end)
    for _, item in ipairs(others) do items[#items + 1] = item end
  end
  for i = from, #cache.route do items[#items + 1] = cache.route[i] end
  return items
end

-- "part 2 of 4": a visit's place among your way's visits to its zone, in the order you play them.
-- The guides number them in the generator's order, the same for every race: a human's first
-- Elwynn visit was its "part 5 of 6". A visit off your way (found with the list's search, an Elwynn
-- visit for a dwarf) has none: its levels tell it apart.
local partCache
ZonePart = function(guide)
  local ways, race = Ways(), Api.GetPlayerRaceID()
  if not (partCache and partCache.ways == ways and partCache.race == race) then
    partCache = { ways = ways, race = race, of = {}, count = {} }
    for _, item in ipairs(ns.LevelingPath()) do
      if not item.dungeon and not partCache.of[item.id] then
        partCache.count[item.mapID] = (partCache.count[item.mapID] or 0) + 1
        partCache.of[item.id] = partCache.count[item.mapID]
      end
    end
  end
  local part = partCache.of[guide.id]
  return part, part and partCache.count[guide.mapID]
end

-- A guide holds the quests of every race and class of its faction. This returns a view of it
-- with only the steps this character can do (made once per guide and session).
local prepared = {}

-- Your professions (skill line -> rank), for the steps that are a profession's (22/11/2026, the user:
-- "Faça Pelagens de lobo ásperas (pede Esfolamento)" and "buy the herb pouch, the mining pick" at the
-- start, for someone without them: "these shouldn't even show"). The route takes them only with
-- the profession (step.prof); a quest for a profession
-- (quests[id].skill) goes with it. Left out of the view when you don't have the profession at all; a
-- rank too low still shows ("Needs Cooking", StepStatus). Read when a view is made; the views are made
-- again when your professions change (SKILL_LINES_CHANGED, below).
local profSkills, profKey
local function MyProfessionSkills()
  if not profSkills then
    profSkills = {}
    local keys = {}
    for _, p in ipairs(ns.MyProfessions and ns.MyProfessions() or {}) do
      profSkills[p.skill] = p.rank or 0
      keys[#keys + 1] = p.skill
    end
    table.sort(keys)
    profKey = table.concat(keys, ",")
  end
  return profSkills
end

-- (the views made again when you learn or drop a profession; not on every skill point)
local function ProfessionsChanged()
  local before = profKey
  profSkills = nil
  MyProfessionSkills()
  if before == nil or before == profKey then return false end
  for id in pairs(prepared) do prepared[id] = nil end
  return true
end

local function Prepare(guide)
  if prepared[guide.id] then return prepared[guide.id] end
  local raceBit = RACE_MASK[Api.GetPlayerRaceID() or 0]
  local classID = Api.GetPlayerClassID()
  local classBit = classID and 2 ^ (classID - 1)

  local skills = MyProfessionSkills()
  local function Allowed(quest, questID)
    if not quest then return true end
    if quest.races and raceBit and not HasFlag(quest.races, raceBit) then return false end
    if quest.classes and classBit and not HasFlag(quest.classes, classBit) then return false end
    -- (a profession's quest without the profession, unless it is in your log already)
    if quest.skill and not skills[quest.skill] and not (questID and Api.IsOnQuest(questID)) then return false end
    return true
  end
  -- A step that is a profession's: the route's "only with it" (or "only without it"), and a
  -- purchase for a profession's quest.
  local function ForProfession(step)
    if step.prof and not skills[step.prof] then return false end
    if step.noProf and skills[step.noProf] then return false end
    if step.forQuest and not Allowed(guide.quests[step.forQuest], step.forQuest) then return false end
    return true
  end

  local view = setmetatable({ steps = {} }, { __index = guide })
  local function Copy(step)
    local copy = {}
    for k, v in pairs(step) do copy[k] = v end
    return copy
  end
  -- The levels of the plan for your race (entryFor, exitFor): a human does
  -- Westfall from 12 to 18 and goes on to Redridge, a dwarf from 16 to 20 after Loch Modan. The
  -- segment's own levels are one character's; "reach level N" and the fat follow yours
  -- (13/11/2026: the human was kept killing mobs up to the dwarf's level).
  local function ForRace(list)
    for _, entry in ipairs(list or {}) do
      if raceBit and HasFlag(entry.races, raceBit) then return entry.level end
    end
    return nil
  end
  local entry, exit = ForRace(guide.entryFor), ForRace(guide.exitFor)
  if entry then rawset(view, "entryLevel", entry) end
  if exit then rawset(view, "exitLevel", exit) end
  for _, step in ipairs(guide.steps) do
    -- ("reach level N" at the end: your race's level; a copy, the guide is every race's)
    if step.action == "level" and exit and step.level ~= exit then
      local copy = Copy(step)
      copy.level = exit
      step = copy
    end
    -- (the plan's travel steps for some races only: a night elf flies, the others walk; and for
    -- some classes only: the druid's way to Moonglade, with its flight path and hearthstone)
    local forRace = not (step.races and raceBit) or HasFlag(step.races, raceBit)
    local forClass = not (step.classes and classBit) or HasFlag(step.classes, classBit)
    if forRace and forClass and Allowed(guide.quests[step.quest], step.quest) and ForProfession(step) then
      -- A boat the plan gave no spot for: its dock, from the travel data (a copy: the game
      -- places it, so this waits until the guide is first used).
      if step.action == "ride" and not step.x and ns.TravelStepSpot then
        local spot = ns.TravelStepSpot(step)
        if spot then
          local copy = Copy(step)
          copy.map, copy.x, copy.y = spot.map, spot.x, spot.y
          step = copy
        end
      end
      view.steps[#view.steps + 1] = step
    end
  end
  prepared[guide.id] = view
  return view
end

-- (for the tests: a fresh view, as another race would get it)
function ns.PrepareForTest(guide)
  prepared[guide.id] = nil
  profSkills = nil -- (the professions read again: a test may change them)
  return Prepare(guide)
end

-- Where to go after finishing a zone segment: a segment that fits your level now (same
-- continent first), else the next one up. Only zone segments with steps left for you count.
-- Among the segments that fit your level, the one with the shortest trip from where you are
-- to its first step (using flights, tram, boats and the hearthstone). A segment that starts
-- a level or two above you costs a little extra, so the ones you can do now come first.
local LEVEL_ABOVE_SECONDS = 600

-- The first step still to do in a guide that has a spot, and its map.
local function FirstSpot(view)
  for _, index in ipairs(ns.GetGuideState(view)) do
    local step = view.steps[index]
    if step.x then return step, ns.StepMap(view, step) end
  end
  return nil
end

-- What the route itself puts after this guide (ns.route, from Guides/Route.lua: zone segments
-- and dungeons in the order the optimizer planned them, with the levels it planned them at),
-- skipping the ones you already finished or outgrew, and dungeons when you turned them off.
-- nil when the route doesn't have this guide or the next one is still too high for you.
local CHAIN_LEVELS = 2
local CHAIN_HOPS = 20

local function FollowChain(current, level)
  -- (the guide itself, not the view of it the engine uses)
  local base = ns.GuideByID(current.id) or current
  local listed = {}
  for _, guide in ipairs(ns.GetGuideList()) do listed[guide] = true end
  local function Ready(id)
    local guide = ns.GuideByID(id)
    if guide and guide ~= base and listed[guide] and FirstSpot(Prepare(guide)) then return guide end
    return nil
  end
  -- Another way for your race after this guide (the route plan's nextFor, 13/11/2026: after the
  -- Horde's Stonetalon, orcs, tauren, trolls and Skyborne go to Hillsbrad first).
  local raceBit = RACE_MASK[Api.GetPlayerRaceID() or 0]
  for _, way in ipairs(current.nextFor or {}) do
    if raceBit and HasFlag(way.races, raceBit) then
      local guide = Ready(way.id)
      if guide then return guide end
    end
  end
  -- A guide that names the one after it (a race's own way from its starting zone, until it
  -- joins the route): that one, when it has something to do.
  if current.next then
    local guide = Ready(current.next)
    if guide then return guide end
  end
  local route = ns.route
  if not route then return nil end
  -- Where it is in the route: a visit's first time (the route has a few twice), a dungeon's
  -- last run.
  local position
  for i, entry in ipairs(route) do
    if ns.GuideByID(entry.id) == base then
      position = i
      if base.kind == "zone" then break end
    end
  end
  if not position then return nil end
  local withDungeons = ns.GetSetting("routeDungeons")
  local hops = 0
  for i = position + 1, #route do
    local entry = route[i]
    local guide = ns.GuideByID(entry.id)
    if guide ~= base then hops = hops + 1 end
    if hops > CHAIN_HOPS then break end
    if guide and guide ~= base and listed[guide] and (withDungeons or not entry.dungeon) then
      if level < entry.from - CHAIN_LEVELS then return nil end
      if level <= entry.to + CHAIN_LEVELS and FirstSpot(Prepare(guide)) then return guide end
    end
  end
  return nil
end

function ns.NextInRoute(current)
  local level = Api.GetPlayerLevel() or 1
  local chained = FollowChain(current, level)
  if chained then return chained end
  local mapID = Api.GetPlayerMapID()
  local px, py
  if mapID then px, py = Api.GetPlayerPosition(mapID) end

  local best, bestScore, ahead
  for _, guide in ipairs(ns.GetGuideList("zone")) do
    if guide.id ~= current.id then
      local low = guide.entryLevel or guide.minLevel
      local high = guide.exitLevel or guide.maxLevel
      local view = Prepare(guide)
      local step, stepMap = FirstSpot(view)
      if step and level >= low - 1 and level <= high + 2 then
        local seconds = px and ns.EstimateTravel and
          ns.EstimateTravel(mapID, px, py, stepMap, step.x / 100, step.y / 100, level)
        local score = (seconds or 36000) + math.max(0, low - level) * LEVEL_ABOVE_SECONDS
        if not best or score < bestScore then best, bestScore = guide, score end
      elseif step and low > level and (not ahead or low < (ahead.entryLevel or ahead.minLevel)) then
        ahead = guide
      end
    end
  end
  return best or ahead
end

function ns.DungeonName(guide, dungeonID)
  return ns.Localized(guide.dungeons and guide.dungeons[dungeonID]) or "?"
end


-- Guides for the player's faction (and class, for class guides) that have steps for this
-- character, lowest level first. `kind` ("zone", "dungeon", "class") narrows the list.
-- A loremaster guide: how many of its zone's quests you have handed in, and how many it has.
function ns.LoreProgress(guide)
  local done, own = 0, guide.own or {}
  for _, id in ipairs(own) do
    if Api.IsQuestCompleted(id) then done = done + 1 end
  end
  return done, #own
end

-- A guide of your faction and class, with something in it for you.
local function Fits(guide)
  return (not guide.faction or guide.faction == Api.GetPlayerFaction())
    and (guide.kind ~= "class" or guide.class == Api.GetPlayerClassToken())
    and #Prepare(guide).steps > 0
end

function ns.GetGuideList(kind)
  if kind == "loremaster" and ns.LoadLater then ns.LoadLater("loremaster") end
  local list = {}
  for _, guide in ipairs(ns.guides) do
    if (not kind or guide.kind == kind) and Fits(guide) then list[#list + 1] = guide end
  end
  table.sort(list, function(a, b)
    if a.minLevel ~= b.minLevel then return a.minLevel < b.minLevel end
    return a.id < b.id
  end)
  return list
end

-- Steps done and total for this character in a guide (any guide, not only the active one).
-- Counted in stops, what the window calls a step ("Passo 6 de 11"; 20/11/2026, the user: "parada
-- não faz muito sentido, seria passo"): a stop is done when every line of it is.
function ns.GetGuideProgress(guide)
  local view = Prepare(guide)
  local _, _, status, reason = ns.GetGuideState(view)
  local stops = ns.GetStops(view)
  local done, total = 0, 0
  for _, stop in ipairs(stops) do
    -- (a stop that only waits for a chain you missed doesn't count: 22/11/2026)
    local all, waiting = true, true
    for i = stop.first, stop.last do
      if status[i] ~= ns.DONE then all = false end
      if not (status[i] == ns.SKIPPED and reason and reason[i] == "blocked") then waiting = false end
    end
    if not waiting then
      total = total + 1
      if all then done = done + 1 end
    end
  end
  return done, total, #stops
end

-- nil = none yet (ns.SelectGuide takes the zone's once and keeps it). A guide picked starts at its first step still to
-- do, checked from the top (14/11/2026, the user: picked in the list, the Stranglethorn guide
-- opened on stop 10, a stop looked at before with ‹ ›; "quando eu selecionar um guia, ele tem que
-- ir do primeiro item... só para no passo que eu não fiz").
local DropCursor -- (Navigation, below)
function ns.ChooseGuide(id)
  ns.charDB.chosenGuide = id
  ns.charDB.chainReturn = nil -- (a guide you pick: no going back after a missed chain)
  ns.charDB.ridingReturn = nil -- (nor after learning to ride: Riding.lua)
  ns.charDB.mountReturn = nil -- (nor to the level 60 mount's guide: ns.MountCare)
  -- (a guide picked in the list leaves the profession guide: ProfGuide.lua)
  ns.charDB.craftGuide, ns.charDB.profTrip = nil, nil
  if ns.UpdateShoppingList then ns.UpdateShoppingList() end
  local guide = ns.GuideByID(id)
  if guide then DropCursor(guide.id) end
  ns.Refresh()
end

function ns.GetChosenGuide()
  return ns.charDB and ns.charDB.chosenGuide
end

-- Quest state -----------------------------------------------------------------

-- QUEST_TURNED_IN can arrive before the game flags the quest as completed.
local turnedInThisSession = {}
-- Counts the quests taken, handed in and dropped: what the suggestions under the guide depend
-- on (RefreshNow works them out again only then, not at every update).
local questsVersion = 0
local SUGGEST_EVERY = 20
local suggestionsKept = { at = -math.huge }
local nextKept = { at = -math.huge } -- (where to go after a finished guide: ns.Refresh)
local optionsKept = { at = -math.huge } -- (the ways to a level: ns.LevelOptions)
local classKept = { at = -math.huge } -- (the dungeon guide with your class's quests, after a finished class guide)

-- A repeatable quest (quests[id].repeatable) is never marked done by the game: once you hand it
-- in, the character keeps it (charDB.repeatablesDone), or the guide would send you back to it
-- after logging in (13/11/2026: the Applejack Still, Distracting Jarven, the Warsong updates).
-- A turn-in made in the quest dialog a moment ago (the automation's or your click on the reward,
-- the game's GetQuestReward): the next quest of the chain can be offered before QUEST_TURNED_IN
-- comes and before the game flags the quest as done, and the guide took it for one that "opens
-- later", went on to the next stop and the automation didn't take it (17/11/2026, In Memoriam
-- after Keeping the Light On, Riverglades). It counts as handed in once it has left your log
-- (a turn-in that failed, bags full, leaves it there), for HANDING_IN_SECONDS.
local HANDING_IN_SECONDS = 15
local handingIn = {} -- [questID] = when
function ns.NoteHandingIn(questID)
  if not questID or questID == 0 then return end
  handingIn[questID] = Api.GetTime()
end
local function JustHandedIn(questID)
  local at = handingIn[questID]
  if not at then return false end
  if Api.GetTime() - at > HANDING_IN_SECONDS then
    handingIn[questID] = nil
    return false
  end
  return not Api.IsOnQuest(questID)
end

local function IsCompleted(questID)
  if turnedInThisSession[questID] then return true end
  if JustHandedIn(questID) then return true end
  if ns.charDB and ns.charDB.repeatablesDone and ns.charDB.repeatablesDone[questID] then return true end
  return (Api.IsQuestCompleted(questID)) or false
end
ns.IsQuestDone = IsCompleted

local function IsRepeatable(questID)
  local current = ns.current and ns.current.guide
  local quest = current and current.quests[questID]
  if quest then return quest.repeatable == true end
  for _, guide in ipairs(ns.guides or {}) do
    quest = guide.quests and guide.quests[questID]
    if quest then return quest.repeatable == true end
  end
  return false
end

local function SkippedQuests()
  return ns.charDB and ns.charDB.skippedQuests or {}
end

-- A quest that starts from an item that drops by chance (an OOX distress beacon): it is only
-- in the guide once the item is in your bags (quests[id].luck, startItem).
local function LuckMissing(guide, questID)
  local quest = guide.quests[questID]
  return quest ~= nil and quest.luck and quest.startItem ~= nil and not Api.IsOnQuest(questID)
    and Api.GetItemCount(quest.startItem) == 0
end

-- A library book (quests[id].book, the book's item; bookTo, the librarian; bookMap, where;
-- the data generator). The data names the book in the world as the quest's starter,
-- but in the game it only gives the item ("Demons and You" in Thunder Axe Fortress, 13/11/2026):
-- the guide's "accept" at the book picks the book up, and the librarian offers the quest and
-- takes it back at once (the hand-in step). The quest record, or nil.
function ns.BookQuest(guide, step)
  local quest = step and step.quest and guide.quests[step.quest]
  return quest and quest.book and quest or nil
end

-- The step at the book itself (not at the librarian).
function ns.IsBookPickup(guide, step)
  return step.action == "accept" and not step.npc and ns.BookQuest(guide, step) ~= nil
end

-- An elite quest for a group (quests[id].group): only with the groupQuests option on, or once
-- you took it anyway.
local function GroupOff(guide, questID)
  local quest = guide.quests[questID]
  return quest ~= nil and quest.group and not ns.GetSetting("groupQuests") and not Api.IsOnQuest(questID)
end

-- A quest is blocked when one of its prerequisites is neither done nor still
-- coming up in this guide (not skipped and not blocked itself).
-- A quest for a profession you don't have (quests[id].skill, skillRank; 13/11/2026:
-- Rough Wolf Pelts asks for Skinning, Beer Basted Boar Ribs for Cooking). One you
-- already have in your log stays.
local function NoSkill(guide, questID, ctx)
  local quest = questID and guide.quests[questID]
  if not (quest and quest.skill) then return false end
  if not ctx.skills then
    ctx.skills = {}
    for _, p in ipairs(ns.MyProfessions and ns.MyProfessions() or {}) do ctx.skills[p.skill] = p.rank or 0 end
  end
  return (ctx.skills[quest.skill] or -1) < (quest.skillRank or 1) and not Api.IsOnQuest(questID)
end

-- A quest of one of two rival factions (quests[id].rivals, the other side's quests;
-- the Gelkis and Magram centaur clans in Desolace). Once you took
-- the other side (one of its quests done, or in your log while this one isn't), it can't be done:
-- you are Friendly with the clan it asks you to kill and can't attack them (14/11/2026, in the
-- game: Strange Alliance after Brutal Politics). With quests of both sides in your log (both
-- picked up at Nijel's Point), the guide keeps its own side.
local function RivalTaken(guide, questID)
  local quest = questID and guide.quests[questID]
  if not (quest and quest.rivals) then return false end
  local inLog
  for _, other in ipairs(quest.rivals) do
    if IsCompleted(other) then return true end
    if not inLog and Api.IsOnQuest(other) then inLog = other end
  end
  if not inLog then return false end
  -- (this side: the guide's quests that have that rival too, this one among them)
  for id, q in pairs(guide.quests) do
    for _, other in ipairs(q.rivals or {}) do
      if other == inLog then
        if Api.IsOnQuest(id) or IsCompleted(id) then return false end
        break
      end
    end
  end
  return true
end
ns.RivalTaken = RivalTaken

local function IsBlocked(guide, questID, ctx)
  if ctx.blocked[questID] ~= nil then return ctx.blocked[questID] end
  ctx.blocked[questID] = false -- guards against loops in the data

  local function available(pre)
    if IsCompleted(pre) then return true end
    return guide.quests[pre] ~= nil and not ctx.skipped[pre] and not ctx.notOffered[pre]
      and not LuckMissing(guide, pre) and not GroupOff(guide, pre) and not NoSkill(guide, pre, ctx)
      and not RivalTaken(guide, pre) and not IsBlocked(guide, pre, ctx)
  end

  local quest = guide.quests[questID] or {}
  local blocked = false
  for _, pre in ipairs(quest.pre or {}) do
    if not available(pre) then
      blocked = true
      break
    end
  end
  if not blocked and quest.preAny and #quest.preAny > 0 then
    blocked = true
    for _, pre in ipairs(quest.preAny) do
      if available(pre) then
        blocked = false
        break
      end
    end
  end

  ctx.blocked[questID] = blocked
  return blocked
end

local DONE, SKIPPED, PENDING = "done", "skipped", "pending"
ns.DONE, ns.SKIPPED, ns.PENDING = DONE, SKIPPED, PENDING

-- True while a quest's prerequisites (from the data, or learned in the game: Offers.lua)
-- are not turned in yet: the game doesn't offer it until then.
local function OpensLater(quest, questID, ctx)
  for _, pre in ipairs(quest and quest.pre or {}) do
    if not IsCompleted(pre) then return true end
  end
  if quest and quest.preAny and #quest.preAny > 0 then
    local any = false
    for _, pre in ipairs(quest.preAny) do
      if IsCompleted(pre) then
        any = true
        break
      end
    end
    if not any then return true end
  end
  local learned = ctx.learned[questID]
  return learned ~= nil and not IsCompleted(learned)
end

-- Returns the step's status and, when it is not pending, why.
local function StepStatus(guide, step, ctx, index)
  -- Skipped or marked done by hand, this step alone (the step's menu, a right click on its line:
  -- charDB.stepMarks, ns.SetStepMark).
  local mark = ctx.stepMarks and ctx.stepMarks[ns.StepMarkKey(guide, step)]
  if mark == "done" then return DONE, "markedDone" end
  if mark == "skip" then return SKIPPED, "skippedByYou" end
  -- "Reach level N" (the end of a segment that takes you up a level): done at that level.
  if step.action == "level" then
    if ctx.level >= step.level then return DONE, "reached" end
    if ctx.skipped["level:" .. guide.id] then return SKIPPED, "skippedByYou" end
    return PENDING
  end
  -- A reputation guide's "Reach Honored with ..." (Reputation.lua): done once the game says so.
  if step.action == "rep" then
    if ns.RepStepDone(step) then return DONE, "reached" end
    if ctx.skipped[ns.TravelSkipKey(guide, step)] then return SKIPPED, "skippedByYou" end
    return PENDING
  end
  -- The plan's travel (Travel.lua): its own state here; being past it is worked out after.
  if ns.IsTravelStep and ns.IsTravelStep(step) then
    if ctx.skipped[ns.TravelSkipKey(guide, step)] then return SKIPPED, "skippedByYou" end
    -- A purchase for a quest (step.forQuest): not for a profession you don't have, nor once that
    -- quest is done (Beer Basted Boar Ribs' Rhapsody Malt; the apples of the Applejack Still).
    if step.forQuest then
      if IsCompleted(step.forQuest) then return DONE, "passed" end
      if NoSkill(guide, step.forQuest, ctx) then return SKIPPED, "noSkill" end
    end
    local status, why = ns.TravelStepStatus(guide, step, index)
    return (status == "done" and DONE or status == "skipped" and SKIPPED or PENDING), why
  end
  local questID = step.quest
  if IsCompleted(questID) then return DONE, "completed" end
  if ctx.skipped[questID] then return SKIPPED, "skippedByYou" end
  if RivalTaken(guide, questID) then return SKIPPED, guide.quests[questID].exclusive and "exclusive" or "rival" end
  if NoSkill(guide, questID, ctx) then return SKIPPED, "noSkill" end
  if IsBlocked(guide, questID, ctx) then return SKIPPED, "blocked" end

  local onQuest = Api.IsOnQuest(questID)
  -- A library book: picked up once it is in your bags; the librarian waits for the book (the
  -- quest is only in your log after you take it from them, and then it is ready).
  local book = not onQuest and ns.BookQuest(guide, step)
  if book then
    local hasBook = Api.GetItemCount(book.book) > 0
    if ns.IsBookPickup(guide, step) then
      if hasBook then return DONE, "hasBook" end
      return PENDING
    end
    if not hasBook then return SKIPPED, "noBook" end
    if step.action == "turnin" then return PENDING end
  end
  if step.action == "accept" then
    if onQuest then return DONE, "accepted" end
    local quest = guide.quests[questID]
    if quest and quest.minLevel and ctx.level < quest.minLevel then return SKIPPED, "level" end
    -- Started by an item that drops by chance: only once it is in your bags.
    if LuckMissing(guide, questID) then return SKIPPED, "noItem" end
    -- Offered only with an item in your bags (An Apple Treat and the Thunder
    -- Applejack of the Applejack Still; a tester found Sergeant De Vries without it).
    -- (and a quest to bring items you may have, from the bank or the auction house: taken only with
    -- them, needCount of them, as the route does; 22/11/2026, Pearl Diving and the like were
    -- taken by everyone, and their hand-in waited)
    if quest and quest.needItem and Api.GetItemCount(quest.needItem) < (quest.needCount or 1) then return SKIPPED, "needItem" end
    -- For a group: only with the option on.
    if GroupOff(guide, questID) then return SKIPPED, "group" end
    -- You talked to the NPC and it didn't offer the quest (Offers.lua).
    if ctx.notOffered[questID] then return SKIPPED, "notOffered" end
    -- The NPC wants a better reputation first; the step comes back with it.
    if ns.QuestNeedsReputation and ns.QuestNeedsReputation(questID) then return SKIPPED, "reputation" end
    if OpensLater(quest, questID, ctx) then return SKIPPED, "opensLater" end
    -- (a class guide shows every class quest you haven't done, also the ones far below you: 10/12/2026,
    -- the user at 60 without the felhunter, whose Tome of the Cabal is a level 30 quest)
    return PENDING
  end

  -- "complete" and "turnin" only apply while the quest is in the log.
  if not onQuest then return SKIPPED, "notOnQuest" end
  local ready = Api.IsQuestReady(questID)
  if step.action == "complete" then
    if ready then return DONE, "objectivesDone" end
    -- A step for some of the objectives (one dungeon of two) is done when those are.
    if step.objectives then
      local objectives = Api.GetQuestObjectives(questID)
      if objectives then
        local allDone = true
        for _, index in ipairs(step.objectives) do
          if objectives[index] and not objectives[index].finished then allDone = false end
        end
        if allDone then return DONE, "objectivesDone" end
      end
    end
    return PENDING
  end
  -- A turn-in waits until the objectives are done; it comes back as soon as they are.
  if ready then return PENDING end
  return SKIPPED, "waiting"
end

-- The fat of a segment that takes you up a level (the guide's extra quests and its last "reach level N" step).
-- The segment was planned for someone who arrives with some XP into its first level; when you
-- arrive with less (you came from somewhere else), its quests don't get you to its last level.
-- So it carries extra quests and ends with "reach level N". What the rest of the guide still
-- gives you (the quests you have and the ones still to pick up here, with the XP of the mobs
-- their objectives ask for) is set against what you need: the extras make up the difference,
-- in the guide's order, the last one a little over (being ahead does no harm; being behind
-- does). The extras you don't need wait ("notNeeded"); one you picked up stays. "Reach level
-- N" waits until nothing else is left ("levelLater"). Returns what it worked out.
-- The XP the hand-ins after step `from` still give (the pending ones), at your level.
local function HandInsAfter(guide, status, from, level)
  local after = 0
  for i = from + 1, #guide.steps do
    local step = guide.steps[i]
    if step.action == "turnin" and status[i] == PENDING and step.quest then
      after = after + QuestXP(guide.quests[step.quest], level)
    end
  end
  return after
end

-- The XP of the quests in your log that are ready and that the route hands in a little further
-- on, in another guide (30/11/2026, the user at the end of Felwood 1 at 52 and 45%: "reach level
-- 53, 87.596 XP to go" with 4 Felwood quests ready in the log, 21.700 XP, handed in in Felwood 2,
-- two visits on: that XP is already yours). The next READY_AHEAD route entries; kept until the
-- quest log changes, the level changes or READY_KEEP seconds pass (a quest that gets ready
-- changes no version).
local READY_AHEAD = 6
local READY_KEEP = 5
local readyKept = {}

local function ReadyAhead(guide, level)
  local now = GetTime and GetTime() or 0
  local kept = readyKept[guide.id]
  if kept and kept.version == questsVersion and kept.level == level and now - kept.at < READY_KEEP then
    return kept.xp, kept.count
  end
  local xp, count = 0, 0
  local route = ns.route or {}
  local base = ns.GuideByID and ns.GuideByID(guide.id)
  local position
  for i, entry in ipairs(route) do
    if ns.GuideByID(entry.id) == base then position = i end
  end
  if position then
    local handIns = {} -- [questID] = the quest's record in the guide that hands it in
    for i = position + 1, math.min(#route, position + READY_AHEAD) do
      local later = ns.GuideByID(route[i].id)
      if later and later ~= base then
        for _, step in ipairs(later.steps or {}) do
          if step.action == "turnin" and step.quest and not handIns[step.quest] then
            handIns[step.quest] = later.quests[step.quest] or false
          end
        end
      end
    end
    local own = {}
    for _, step in ipairs(guide.steps) do
      if step.action == "turnin" and step.quest then own[step.quest] = true end
    end
    for _, entry in ipairs(Api.GetQuestLogQuests() or {}) do
      local questID = entry.questID
      local quest = questID and handIns[questID]
      if quest and not own[questID] and (entry.isComplete or Api.IsQuestReady(questID)) then
        xp, count = xp + QuestXP(quest, level), count + 1
      end
    end
  end
  readyKept[guide.id] = { version = questsVersion, level = level, at = now, xp = xp, count = count }
  return xp, count
end

local function Fat(guide, ctx, status, reason)
  local first, accept, objectives, turnin = {}, {}, {}, {}
  local levelStep, hasExtras
  for i, step in ipairs(guide.steps) do
    if step.action == "level" then
      levelStep = i
    elseif step.quest then
      local questID = step.quest
      first[questID] = first[questID] or i
      if step.action == "accept" then accept[questID] = i end
      if step.action == "complete" and status[i] ~= DONE then objectives[questID] = true end
      if step.action == "turnin" then turnin[questID] = true end
      if guide.quests[questID] and guide.quests[questID].extra then hasExtras = true end
    end
  end
  if not (levelStep or hasExtras) then return nil end

  local function Left(questID) -- the XP still to come from this quest, here
    local quest = guide.quests[questID]
    return (turnin[questID] and QuestXP(quest, ctx.level) or 0)
      + (objectives[questID] and quest and quest.killXp or 0)
  end
  local fat = { need = guide.exitLevel and ns.XPToLevel(guide.exitLevel) or 0, coming = 0, extras = 0 }
  local extras = {}
  for questID in pairs(first) do
    local quest = guide.quests[questID]
    local a = accept[questID]
    if not IsCompleted(questID) then
      if Api.IsOnQuest(questID) then
        fat.coming = fat.coming + Left(questID)
      elseif quest and quest.extra then
        if a and status[a] == PENDING then extras[#extras + 1] = questID end
      elseif a and (status[a] == PENDING or reason[a] == "opensLater") then
        fat.coming = fat.coming + Left(questID)
      end
    end
  end
  -- (and the ready quests of your log handed in a little further on in the route)
  fat.ready, fat.readyCount = ReadyAhead(guide, ctx.level)
  fat.coming = fat.coming + fat.ready
  table.sort(extras, function(a, b) return first[a] < first[b] end)
  local short = fat.need - fat.coming
  local wanted = {}
  for _, questID in ipairs(extras) do
    if short <= 0 then break end
    wanted[questID] = true
    fat.extras = fat.extras + 1
    short = short - Left(questID)
  end
  fat.short = math.max(0, fat.need - fat.coming)

  for i, step in ipairs(guide.steps) do
    local questID = step.quest
    local quest = questID and guide.quests[questID]
    -- (an extra already left out for its own reason keeps it: "Needs Skinning" says more)
    if quest and quest.extra and status[i] ~= DONE and not wanted[questID] and not Api.IsOnQuest(questID)
      and reason[i] ~= "noSkill" then
      status[i], reason[i] = SKIPPED, "notNeeded"
    end
  end
  -- "Reach level N" waits for the steps before it, the visit. The ones after it are the way out
  -- and what you hand in elsewhere (13/11/2026: in Westfall it waited for
  -- the hand-ins in Stormwind after the flight, then sent you back 900 yards to kill mobs).
  if levelStep and status[levelStep] == PENDING then
    for i = 1, levelStep - 1 do
      if status[i] == PENDING then
        status[levelStep], reason[levelStep] = SKIPPED, "levelLater"
        break
      end
    end
  end
  -- What the hand-ins after it still give: when that is enough there is nothing to kill here;
  -- else only what is missing (state.levelNeed).
  if levelStep and status[levelStep] == PENDING then
    local after = HandInsAfter(guide, status, levelStep, ctx.level) + fat.ready
    fat.afterLevel = after
    if after > 0 and after >= ns.XPToLevel(guide.steps[levelStep].level) then
      status[levelStep], reason[levelStep] = SKIPPED, "levelLater"
    end
  end
  return fat
end

-- The plan's travel steps you are already past (13/11/2026): a later quest of the guide done
-- (you got there some way), or you are already where the step and the ones after it take you
-- (the zone a flight or boat lands in, or the zone of a later step of the same trip, up to the
-- first quest after it) and that is not where the step itself starts. A flight path to learn
-- in the zone you are in stays until you have it.
local PASSING_REASONS = { completed = true, accepted = true, objectivesDone = true }

-- The zone you are in when each hearthstone step comes: the zone of the last step before it
-- with a place. [index] = zone, or false (worked out once per guide).
local function HearthFromZones(guide)
  local zones = rawget(guide, "hearthFrom")
  if zones == nil then
    zones = {}
    local last = false
    for i, step in ipairs(guide.steps) do
      if step.action == "hearth" then zones[i] = last end
      if step.x then last = ns.ZoneOfMap(ns.StepMap(guide, step)) or false end
    end
    rawset(guide, "hearthFrom", zones)
  end
  return zones
end

-- A home is not a place you pass (14/11/2026: "Make Booty Bay your home" ticked as done while the
-- stone was still set to Southshore, because quests further on were done): only a later home of the
-- guide made, or its stone used, says you are past it (HOME_REASONS).
local HOME_REASONS = { homeSet = true, arrived = true }

local function TravelPassed(guide, status, reason)
  if not ns.IsTravelStep then return end
  local zone = ns.ZoneOfMap(Api.GetPlayerMapID())
  local laterDone, laterHome = false, false
  local ahead = {} -- zones of the later steps of this trip, and of the first quest after it
  for i = #guide.steps, 1, -1 do
    local step = guide.steps[i]
    if step.action == "task" or (step.action == "buy" and step.keep) then
      -- (a task belongs to its quest, not to the trip: done with it, ns.TravelStepStatus; so does
      -- the purchase of what a task drinks)
    elseif ns.IsTravelStep(step) then
      if step.action == "sethearth" then
        if status[i] == PENDING and laterHome then status[i], reason[i] = DONE, "passed" end
        if status[i] == DONE then laterHome = true end
      elseif step.action == "hearth" and status[i] == DONE and HOME_REASONS[reason[i]] then
        laterHome = true
      end
      if status[i] == PENDING and step.action ~= "sethearth" then
        local start = ns.TravelStartZone(guide, step)
        -- The stone is used where you are: the zone of the steps before it. To the inn of that
        -- same zone (11 in the Alliance's guides: Feathermoon from Feralas, Auberdine from the
        -- south of Darkshore), being in its zone is not being past it: the inn tells (the watch).
        if step.action == "hearth" then start = HearthFromZones(guide)[i] or nil end
        local arrival = ns.TravelArrivalZone(step)
        if laterDone then
          status[i], reason[i] = DONE, "passed"
        elseif zone and zone ~= start and (ahead[zone] or arrival == zone) then
          status[i], reason[i] = DONE, "passed"
        end
      end
      if step.x then
        local own = ns.ZoneOfMap(ns.StepMap(guide, step))
        if own then ahead[own] = true end
      end
      local arrival = ns.TravelArrivalZone(step)
      if arrival then ahead[arrival] = true end
    elseif step.quest then
      if guide.quests[step.quest] and guide.quests[step.quest].repeatable then
        -- A repeatable quest: the game never marks it done, so being past it says so (one
        -- handed in before charDB.repeatablesDone existed, or done another way).
        if status[i] == PENDING and laterDone then status[i], reason[i] = DONE, "passed" end
      elseif status[i] == DONE and PASSING_REASONS[reason[i]] then
        laterDone = true
      end
      wipe(ahead)
      if step.x then
        local own = ns.ZoneOfMap(ns.StepMap(guide, step))
        if own then ahead[own] = true end
      end
    end
  end
end

-- A task step leads to the quest steps right after it (the ghost before you hand in to him and take
-- his quest, the torch before the statuette, the potion before Banehollow): it waits while none of
-- them can be done yet, with their reason. (12/12/2026, the user at Deliana in Ironforge, at stop 4
-- of the tier 0.5 guide: the guide jumped to stop 20, "use the Ghost Revealer here", Anthion's
-- task, with every step between waiting; a task only knew its own quest, never what came before.)
local function TasksWait(guide, status, reason)
  local steps = guide.steps
  for i, step in ipairs(steps) do
    if step.action == "task" and status[i] == PENDING then
      local j = i + 1
      while steps[j] and (steps[j].action == "task" or (steps[j].action == "buy" and steps[j].keep)) do j = j + 1 end
      -- (the steps after it at the same NPC or of its quest; else the next one and the first of its quest)
      local run = {}
      local k = j
      while steps[k] and steps[k].quest and ((step.npc and steps[k].npc == step.npc) or steps[k].quest == step.quest) do
        run[#run + 1] = k
        k = k + 1
      end
      if #run == 0 then
        if steps[j] and steps[j].quest then run[1] = j end
        for m = j + 1, #steps do
          if steps[m].quest == step.quest and steps[m].action ~= "task" then
            run[#run + 1] = m
            break
          end
        end
      end
      local waiting
      for _, m in ipairs(run) do
        if status[m] == PENDING then
          waiting = nil
          break
        end
        if status[m] == SKIPPED and not waiting then waiting = m end
      end
      if waiting then status[i], reason[i] = SKIPPED, reason[waiting] end
    end
  end
end

-- Returns the indexes of the steps still to do, the number of steps done,
-- every step's status and reason, and the segment's fat (Fat, nil when it has none).
function ns.GetGuideState(guide)
  local ctx = {
    blocked = {},
    skipped = SkippedQuests(),
    stepMarks = ns.charDB and ns.charDB.stepMarks, -- (nil without marks: no key made for each step)
    notOffered = ns.charDB and ns.charDB.notOffered or {},
    learned = ns.db and ns.db.learnedPre or {},
    level = Api.GetPlayerLevel() or 0,
  }
  local pending, done, status, reason = {}, 0, {}, {}
  for i, step in ipairs(guide.steps) do
    status[i], reason[i] = StepStatus(guide, step, ctx, i)
  end
  TravelPassed(guide, status, reason)
  TasksWait(guide, status, reason)
  local fat = Fat(guide, ctx, status, reason)
  for i in ipairs(guide.steps) do
    if status[i] == PENDING then
      pending[#pending + 1] = i
    elseif status[i] == DONE then
      done = done + 1
    end
  end
  return pending, done, status, reason, fat
end

local REASON_TEXTS = {
  skippedByYou = L.REASON_SKIPPED_BY_YOU,
  blocked = L.REASON_BLOCKED,
  notOffered = L.REASON_NOT_OFFERED,
  opensLater = L.REASON_OPENS_LATER,
  reputation = L.QMAP_REPUTATION,
  notOnQuest = L.REASON_NOT_ON_QUEST,
  waiting = L.REASON_WAITING,
  notNeeded = L.REASON_NOT_NEEDED,
  levelLater = L.REASON_LEVEL_LATER,
  noItem = L.REASON_NO_ITEM,
  noBook = L.REASON_NO_BOOK,
  group = L.REASON_GROUP,
  rival = L.REASON_RIVAL,
  exclusive = L.REASON_EXCLUSIVE,
  -- the plan's travel steps (Travel.lua)
  otherHome = L.REASON_OTHER_HOME,
  hearthCooldown = L.REASON_HEARTH_COOLDOWN,
  flightUnknown = L.REASON_FLIGHT_UNKNOWN,
}

-- Text and colour key for a step that is not pending ("Done", "Needs level 30"...).
function ns.StatusText(guide, step, status, reason)
  if status == DONE then return L.STATUS_DONE, "done" end
  if status ~= SKIPPED then return nil end
  if reason == "level" then
    local quest = guide.quests[step.quest]
    return L.REASON_LEVEL:format(quest and quest.minLevel or 0), "warning"
  end
  if reason == "noSkill" then
    local quest = guide.quests[step.quest or step.forQuest]
    return L.REASON_NO_SKILL:format(ns.ProfessionName and ns.ProfessionName(quest and quest.skill) or "?"), "muted"
  end
  if reason == "needItem" then
    local quest = guide.quests[step.quest]
    local name = ns.ItemName(guide, quest and quest.needItem)
    -- ("Only with 9 Blue Pearl in your bags")
    if quest and (quest.needCount or 1) > 1 then name = quest.needCount .. " " .. name end
    return L.REASON_NEED_ITEM:format(name), "muted"
  end
  -- A turn-in waiting for its objectives says which, from the quest log ("Missing: Large Brilliant
  -- Shard: 0/6"; 12/12/2026, the user at Gorzeeki with the Wheel of the Black March: "termine os
  -- objetivos antes... que objetivos?").
  if reason == "waiting" and step.quest and Api.IsOnQuest(step.quest) then
    local missing = {}
    for _, objective in ipairs(Api.GetQuestObjectives(step.quest) or {}) do
      if not objective.finished and objective.text and objective.text ~= "" then missing[#missing + 1] = objective.text end
    end
    if #missing > 0 then return L.REASON_WAITING_FOR:format(table.concat(missing, "; ")), "muted" end
  end
  -- A dungeon guide's quest that comes without its chain says what opens it (`warn`, from
  -- Agamaggan's Blood, after a chain with a step in Maraudon).
  if reason == "blocked" or reason == "opensLater" then
    local quest = step.quest and guide.quests[step.quest]
    local note = quest and quest.warn and L["QUEST_WARN_" .. quest.warn]
    -- (a chain through another dungeon first: its name, "Zul'Farrak and Sunken Temple")
    if note and quest.warnDungeons then
      local names = {}
      for _, id in ipairs(quest.warnDungeons) do names[#names + 1] = ns.DungeonName(guide, id) end
      local list = names[1] or "?"
      if #names > 1 then list = L.LIST_AND:format(table.concat(names, ", ", 1, #names - 1), names[#names]) end
      note = note:format(list)
    end
    if note then return note, "warning" end
  end
  return REASON_TEXTS[reason] or L.REASON_SKIPPED_BY_YOU, "muted"
end

-- Ways to the level ---------------------------------------------------------------
-- Short of the level at the end of a segment ("reach level N"), usually because you came from
-- somewhere else (you started following the guide halfway) or skipped quests. Killing mobs
-- for an hour is the last thing to suggest, so the guide looks for better ways first:
--   behind   the quests of your level now (not above you, not gray) in the visits of a zone
--            before this one in the route, left behind, a few of them at least; a zone's
--            visits together (Wetlands 4, 5 and 6 had 12 quests at level 32, 1 to 5 each);
--   ahead    the same in a zone visited after it in the route that already has quests of your
--            level;
--   dungeon  a dungeon with quests for your level (up to 3 above: in a group), plus its mobs
--            for a run, like the optimizer counts it (75 minutes, 25 more to get ready); only
--            the best one, so that quests you can do alone stay on the list.
-- Each with its XP and minutes, the trip there included; the most XP per hour first, those
-- that beat half of killing mobs, at most LEVEL_OPTIONS. A click opens the zone's visit
-- with the most of those quests. { kind, guide, quests, xp, minutes }.
local LOOKBACK = 25 -- route entries looked at, going back
local LOOKAHEAD = 15 -- and going on
local BEHIND_MIN_QUESTS = 3
local DUNGEON_MIN_QUESTS = 2
local DUNGEON_LEVELS_ABOVE = 3
-- The dungeon's strongest boss (its easiest wing's: bossLevel;
-- without it, its highest quest) at most this far above you (30/11/2026, the user at 52 offered
-- Blackrock Depths, last boss 59: "every hit misses"). At 52: up to Sunken Temple and Maraudon.
local DUNGEON_BOSS_ABOVE = 4
local DUNGEON_QUESTS_PER_RUN = 8
local DUNGEON_RUN_MINUTES, DUNGEON_MOBS_MINUTES = 100, 75
local OPTION_OVER_GRIND = 0.5
local LEVEL_OPTIONS = 3
local GRAY_LEVELS = 6

-- The quests of a guide still open for you at this level: how many and their XP (the most
-- XP first, at most `cap`).
local function OpenAtLevel(view, level, above, cap)
  local _, _, status = ns.GetGuideState(view)
  local gains = {}
  for i, step in ipairs(view.steps) do
    local quest = step.quest and view.quests[step.quest]
    if quest and step.action == "accept" and status[i] == PENDING and not quest.extra
      and (quest.level or 0) <= level + above and (quest.level or level) > level - GRAY_LEVELS then
      gains[#gains + 1] = QuestXP(quest, level) + (quest.killXp or 0)
    end
  end
  table.sort(gains, function(a, b) return a > b end)
  local xp = 0
  for i = 1, math.min(#gains, cap or #gains) do xp = xp + gains[i] end
  return math.min(#gains, cap or #gains), xp
end

function ns.LevelOptions(current)
  local level = Api.GetPlayerLevel() or 1
  local mapID = Api.GetPlayerMapID()
  local px, py
  if mapID then px, py = Api.GetPlayerPosition(mapID) end
  local function Trip(view) -- seconds to the guide's first step, or nil
    local step, stepMap = FirstSpot(view)
    if not (step and px and ns.EstimateTravel) then return nil end
    return ns.EstimateTravel(mapID, px, py, stepMap, step.x / 100, step.y / 100, level)
  end
  local grind = (level * 5 + 45) * GRIND_KILLS_PER_HOUR
  local options = {}
  local function Add(kind, guide, quests, xp, seconds)
    local rate = xp / math.max(seconds, 1) * 3600
    if rate >= grind * OPTION_OVER_GRIND then
      options[#options + 1] = { kind = kind, guide = guide, quests = quests, xp = math.floor(xp + 0.5),
        minutes = math.floor(seconds / 60 + 0.5), rate = rate }
    end
  end

  -- The visits before and after this one in the route, a zone's visits together.
  local route = ns.route or {}
  local base = ns.GuideByID(current.id)
  local position
  for i, entry in ipairs(route) do
    if ns.GuideByID(entry.id) == base then position = i end
  end
  if position then
    local listed = {}
    for _, guide in ipairs(ns.GetGuideList("zone")) do listed[guide] = true end
    local seen = { [current.id] = true }
    local zones, order = {}, {}
    for i = math.max(1, position - LOOKBACK), math.min(#route, position + LOOKAHEAD) do
      local guide = ns.GuideByID(route[i].id)
      guide = guide and listed[guide] and guide or nil
      if guide and not seen[guide.id] then
        seen[guide.id] = true
        local quests, xp = OpenAtLevel(Prepare(guide), level, 0)
        if quests > 0 then
          local zone = zones[guide.mapID]
          if not zone then
            zone = { quests = 0, xp = 0, seconds = 0, behind = false }
            zones[guide.mapID] = zone
            order[#order + 1] = guide.mapID
          end
          zone.quests, zone.xp = zone.quests + quests, zone.xp + xp
          zone.seconds = zone.seconds + xp / math.max(guide.xpPerHour or grind, 1) * 3600
          zone.behind = zone.behind or i < position
          if not zone.best or quests > zone.bestQuests then zone.best, zone.bestQuests = guide, quests end
        end
      end
    end
    for _, map in ipairs(order) do
      local zone = zones[map]
      if zone.quests >= BEHIND_MIN_QUESTS then
        local trip = Trip(Prepare(zone.best))
        if trip then Add(zone.behind and "behind" or "ahead", zone.best, zone.quests, zone.xp, trip + zone.seconds) end
      end
    end
  end

  -- The best dungeon.
  local dungeon
  for _, guide in ipairs(ns.GetGuideList("dungeon")) do
    local view = (guide.bossLevel or guide.maxLevel or 0) <= level + DUNGEON_BOSS_ABOVE and Prepare(guide)
    if view then
      local quests, xp = OpenAtLevel(view, level, DUNGEON_LEVELS_ABOVE, DUNGEON_QUESTS_PER_RUN)
      if quests >= DUNGEON_MIN_QUESTS then
        local seconds = (Trip(view) or 0) + DUNGEON_RUN_MINUTES * 60
        xp = xp + grind * DUNGEON_MOBS_MINUTES / 60
        if not dungeon or xp / seconds > dungeon.xp / dungeon.seconds then
          dungeon = { guide = guide, quests = quests, xp = xp, seconds = seconds }
        end
      end
    end
  end
  if dungeon then Add("dungeon", dungeon.guide, dungeon.quests, dungeon.xp, dungeon.seconds) end

  table.sort(options, function(a, b) return a.rate > b.rate end)
  while #options > LEVEL_OPTIONS do table.remove(options) end
  return options
end

local LEVEL_GRIND_MINUTES = 20 -- killing mobs for up to this long is fine: no choice then

-- "Kill mobs instead": "reach level N" goes back to its spot (the arrow, the way there).
function ns.ChooseLevelGrind()
  local guide = ns.current and ns.current.guide
  if not (guide and ns.charDB) then return end
  ns.charDB.levelGrind = guide.id
  ns.Refresh()
end

-- Navigation ------------------------------------------------------------------
-- By default the guide shows the first step still to do. Going back or forward
-- (or picking a step in the list) moves a per-character cursor. The cursor stays on
-- a step you went to look at, and moves on by itself once you do that step.
--
-- A stop picked by hand (‹ ›, the mouse wheel over the window, the list) lasts until you log
-- out or /reload: then the guide starts again at the first step still to do (13/11/2026, a
-- friend of the user's logged in on a stop he had done, "Vida ao ar livre", 30 of 98, and the
-- guide stayed there). The guide's own place (not manual) is kept.
local pickedDropped = false

local function Cursors()
  local cursors = ns.charDB.cursors or {}
  ns.charDB.cursors = cursors
  if not pickedDropped then
    pickedDropped = true
    for id, cursor in pairs(cursors) do
      if cursor.manual then cursors[id] = nil end
    end
  end
  return cursors
end

DropCursor = function(id)
  if ns.charDB then Cursors()[id] = nil end
end

-- A dungeon guide starts each round with a tour of the towns (picking up everything). A place of
-- that tour right by you comes first (you may be in Ironforge already, or in Dalaran after another
-- dungeon); then the guide goes on in its own order, from its first step still to do. The tour
-- ends where the work starts (an objective, the dungeon).
-- (23/11/2026, the user in Dalaran: Zul'Farrak opened on stop 16 of 26, The Witch Doctor's Head
-- beside him, which is good; but once he took it the guide went on to stop 18, the dungeon, with
-- the tour's stops 1 to 15 left behind. Before, the tour went to the nearest place however far,
-- and the guide's place only moved forward from there.)
local TOUR_HERE = 400 -- yards: "right by you", about a town
local function NearestInTour(guide, pending)
  if guide.kind ~= "dungeon" or #pending < 2 or Api.IsOnTaxi() then return pending[1] end
  local mapID = Api.GetPlayerMapID()
  local px, py
  if mapID then px, py = Api.GetPlayerPosition(mapID) end
  local pNorth, pWest, pContinent
  if px and py then pNorth, pWest, pContinent = Api.MapToWorld(mapID, px, py) end
  if not pNorth then return pending[1] end
  local best, bestDistance = pending[1], TOUR_HERE * TOUR_HERE
  for _, p in ipairs(pending) do
    local step = guide.steps[p]
    if step.action == "complete" or step.dungeon then break end
    if step.x then
      local north, west, continent = Api.MapToWorld(ns.StepMap(guide, step), step.x / 100, step.y / 100)
      if north and continent == pContinent then
        local d = (north - pNorth) ^ 2 + (west - pWest) ^ 2
        if d < bestDistance then best, bestDistance = p, d end
      end
    end
  end
  return best
end

-- A dungeon guide's tour still has a step to do before index: the guide's place must not go past
-- it (a cursor kept on a later step, or moving on from the place by you).
local function TourBefore(guide, pending, index)
  local first = pending[1]
  local step = first and guide.steps[first]
  return guide.kind == "dungeon" and step ~= nil and first < index and step.action ~= "complete"
    and not step.dungeon
end

-- What a step is, to find it again when the guide changes (an update of guide.me renumbers
-- the steps): "accept:92457", "level:33".
local function StepKey(step)
  if not step then return nil end
  -- (a profession guide's step, ProfGuide.lua: by what it is)
  if step.action == "prof" then return "prof:" .. tostring(step.key) end
  -- (a reputation step: by its faction and how far)
  if step.action == "rep" then return "rep:" .. tostring(step.faction) .. ":" .. tostring(step.goal or step.below) end
  -- (a travel step of the plan: by who, where to and where)
  if ns.IsTravelStep and ns.IsTravelStep(step) then
    return step.action .. ":" .. tostring(step.npc or step.inn or step.route or "") .. ":"
      .. tostring(step.to or step.place or "") .. ":" .. tostring(step.x or "")
  end
  return step.action .. ":" .. tostring(step.quest or step.level or "")
end

-- A step skipped or marked done by hand (the step's menu): charDB.stepMarks["<guide>:<step>"] =
-- "skip" or "done"; the objectives it covers are part of what it is (a quest done in two places).
function ns.StepMarkKey(guide, step)
  local key = guide.id .. ":" .. tostring(StepKey(step))
  if step.objectives then key = key .. ":" .. table.concat(step.objectives, ",") end
  return key
end

function ns.GetStepMark(guide, step)
  local marks = ns.charDB and ns.charDB.stepMarks
  return marks and marks[ns.StepMarkKey(guide, step)] or nil
end

-- mark: "skip", "done" or nil (back as the guide sees it).
function ns.SetStepMark(guide, step, mark)
  if not (ns.charDB and guide and step) then return end
  ns.charDB.stepMarks = ns.charDB.stepMarks or {}
  ns.charDB.stepMarks[ns.StepMarkKey(guide, step)] = mark
  if not next(ns.charDB.stepMarks) then ns.charDB.stepMarks = nil end
  ns.Refresh()
end

-- A whole quest skipped or brought back from the step's menu (as "Skip quest" does).
function ns.SetQuestSkipped(questID, skipped)
  if not (ns.charDB and questID) then return end
  ns.charDB.skippedQuests[questID] = skipped or nil
  if not skipped and ns.charDB.notOffered then ns.charDB.notOffered[questID] = nil end
  ns.Refresh()
end

-- A travel step you skipped ("Skip"): kept in skippedQuests as "travel:<guide>:<step>".
function ns.TravelSkipKey(guide, step)
  return "travel:" .. guide.id .. ":" .. StepKey(step)
end

-- How many steps of index's stop are done.
local function DoneInStop(guide, status, index)
  local stops, stopOf = ns.GetStops(guide)
  local stop = stops[stopOf[index]]
  local done = 0
  if stop and status then
    for i = stop.first, stop.last do
      if status[i] == DONE then done = done + 1 end
    end
  end
  return done
end

-- How many steps of the guide are done.
local function DoneCount(status)
  local done = 0
  for _, s in pairs(status) do
    if s == DONE then done = done + 1 end
  end
  return done
end

local function NewCursor(guide, index, manual, sawPending, status)
  return { index = index, manual = manual, sawPending = sawPending, key = StepKey(guide.steps[index]),
    doneHere = status and DoneInStop(guide, status, index) or nil,
    done = status and manual and DoneCount(status) or nil }
end

-- A failed quest (QuestCare.lua): seen failed in a stop, then gone from your log without being
-- handed in (you abandoned it, from the window's row or the game's log), the guide goes back to the
-- step that picks it up, to take it again. Without this it would go on from the stop it was at and
-- leave the quest behind (the step that picks it up is usually in an earlier stop).
local failedSeen = {} -- [questID] = the guide's id
local function RetakeFailed(guide, status)
  for questID, guideID in pairs(failedSeen) do
    if not Api.IsOnQuest(questID) then
      failedSeen[questID] = nil
      if guideID == guide.id and ns.charDB and not IsCompleted(questID) then
        for i, step in ipairs(guide.steps) do
          if step.action == "accept" and step.quest == questID and status[i] == PENDING then
            Cursors()[guide.id] = NewCursor(guide, i, false, true)
            break
          end
        end
      end
    end
  end
end

-- A line of the stop you clicked to follow (12/12/2026, the user at The Ectoplasmic Distiller, three
-- objectives: "queria ir atrás da essência eterna maior, não posso clicar no que eu quero seguir"):
-- charDB.pick = { guide, index, key, obj } (obj: one objective of a step). It is the line to do now,
-- the arrow goes to its places, until it is done, the guide moves to another stop or you click it again.
local function PickedLine(guide, state)
  state.picked, state.pickObj = nil, nil
  local pick = ns.charDB and ns.charDB.pick
  if not pick then return end
  local step = pick.guide == guide.id and guide.steps[pick.index]
  local ok = step and StepKey(step) == pick.key and state.status[pick.index] == PENDING
  if ok then
    local _, stopOf = ns.GetStops(guide)
    ok = stopOf[pick.index] == stopOf[state.index]
  end
  if ok and pick.obj then
    local objectives = step.quest and Api.GetQuestObjectives(step.quest)
    local objective = objectives and objectives[pick.obj]
    ok = not (objective and objective.finished)
  end
  if not ok then
    ns.charDB.pick = nil
    return
  end
  state.index, state.picked, state.pickObj = pick.index, true, pick.obj
end

-- index: the step's line; obj: one of its objectives (or nil). The same line again: back to the
-- guide's own choice.
function ns.PickLine(index, obj)
  local state = ns.current
  local guide = state and state.guide
  if not (guide and ns.charDB and guide.steps[index]) then return end
  local pick = ns.charDB.pick
  if pick and pick.guide == guide.id and pick.index == index and pick.obj == obj then
    ns.charDB.pick = nil
  else
    ns.charDB.pick = { guide = guide.id, index = index, key = StepKey(guide.steps[index]), obj = obj }
  end
  if ns.ForgetNavTarget then ns.ForgetNavTarget() end
  ns.Refresh()
end

local function ChooseIndex(guide, pending, status)
  local cursor = ns.charDB and Cursors()[guide.id]
  -- A cursor saved with another version of the guide points at its step again, found by what
  -- it is; one saved without that (older versions), or whose step is gone, is dropped: a step
  -- number from the old guide can point at a different step in the new one.
  if cursor and cursor.key ~= StepKey(guide.steps[cursor.index]) then
    local found
    for i, step in ipairs(guide.steps) do
      if cursor.key and StepKey(step) == cursor.key then found = i break end
    end
    if found then
      cursor.index = found
    else
      Cursors()[guide.id] = nil
      cursor = nil
    end
  end
  -- (a dungeon guide's own place kept past its tour while the tour has steps left: the tour)
  if cursor and not cursor.manual and TourBefore(guide, pending, cursor.index) then
    Cursors()[guide.id] = nil
    cursor = nil
  end
  if not (cursor and guide.steps[cursor.index]) then return NearestInTour(guide, pending), false end

  local index = cursor.index
  -- The guide's own place (not one you picked) never skips the route plan's travel steps still
  -- to do before it: a guide made with them after the cursor was saved (13/11/2026: the cursor
  -- on Kreldig Ungor skipped "get the Auberdine flight path", and the guide said to walk).
  if not cursor.manual and ns.IsTravelStep then
    for _, p in ipairs(pending) do
      if p >= index then break end
      if ns.IsTravelStep(guide.steps[p]) then
        Cursors()[guide.id] = NewCursor(guide, p, false, true)
        return p, false
      end
    end
  end
  if status[index] == PENDING then
    cursor.sawPending = true
    return index, cursor.manual
  end
  if cursor.manual and not cursor.sawPending then
    -- Looking at a step that is done or can't be done now. Once you do something at that
    -- stop (hand in, pick up), the guide moves on from there instead of staying put.
    if not (cursor.doneHere and DoneInStop(guide, status, index) > cursor.doneHere) then
      -- Something done elsewhere in the guide instead (you went on playing where you were):
      -- back to the guide's own place, not stuck on a stop with nothing to do.
      if cursor.done and DoneCount(status) > cursor.done then
        Cursors()[guide.id] = nil
        return NearestInTour(guide, pending), false
      end
      return index, true
    end
  end

  -- The step under the cursor was just done: go on to the next one still to do, starting
  -- with the stop you are at (a quest that opened just now comes back there).
  local stops, stopOf = ns.GetStops(guide)
  local here = stops[stopOf[index]]
  for _, p in ipairs(pending) do
    if p > index or (here and p >= here.first) then
      -- (in a dungeon's tour: back to the tour, not on past the steps it still has)
      if TourBefore(guide, pending, p) then break end
      Cursors()[guide.id] = NewCursor(guide, p, false, true)
      return p, false
    end
  end
  Cursors()[guide.id] = nil
  return NearestInTour(guide, pending), false
end

-- Leaving the zone can wait -------------------------------------------------------
-- The guide's order sometimes takes you to another zone (to pick up a quest there, or hand
-- one in) while steps you can do right now are still left in the zone you are in. Flying
-- off and coming back for them loses time and is hard to follow, so those come first, in
-- the guide's order; the trip comes back once nothing is left to do here. The trip still
-- goes first when it opens work here (the quest you fetch is done here, or opens one that
-- is), or when it is much the shorter way (the other zone's NPC is just across the border
-- and the steps left here are across the zone).
local TRIP_MUCH_SHORTER = 2 -- the trip wins when the way to the step here is this many times longer

local function IsHere(guide, step, mapID)
  return ns.IsMapInside(mapID, ns.StepMap(guide, step))
end

-- True when a later step in this zone needs the trip's quest: its objectives are here, or
-- it opens a quest that is done here.
local function TripOpensWorkHere(guide, index, mapID)
  local questID = guide.steps[index].quest
  for p = index + 1, #guide.steps do
    local later = guide.steps[p]
    if later.action ~= "turnin" and IsHere(guide, later, mapID) then
      if later.quest == questID then return true end
      local quest = guide.quests[later.quest] or {}
      for _, pre in ipairs(quest.pre or {}) do
        if pre == questID then return true end
      end
      for _, pre in ipairs(quest.preAny or {}) do
        if pre == questID then return true end
      end
    end
  end
  return false
end

local function TripSeconds(guide, step, mapID, px, py)
  if not (step.x and px and ns.EstimateTravel) then return nil end
  return (ns.EstimateTravel(mapID, px, py, ns.StepMap(guide, step), step.x / 100, step.y / 100))
end

-- The step to show instead of `index` (a step in another zone), or `index` itself.
-- (held: the steps that wait because they are too early for you, EarlyHold below)
-- Only in the guide's own zone (20/11/2026, the user's prints: the Badlands guide picked in
-- Thelsamar jumped to its stop 38 of 40, "make Thelsamar your home", the visit's way out at its
-- end in Loch Modan, and left the whole visit for later). Elsewhere the trip is the way to the
-- visit, and the guide's steps where you are come at their turn.
local function DeferTrip(guide, index, pending, mapID, held)
  if guide.kind ~= "zone" or not mapID or Api.IsInInstance() then return index end
  if not (guide.mapID and ns.IsMapInside(mapID, guide.mapID)) then return index end
  local step = guide.steps[index]
  -- (step.now: worked across the border on purpose, right after the pick-up)
  if not step or step.now or IsHere(guide, step, mapID) then return index end
  local here
  for _, p in ipairs(pending) do
    local later = guide.steps[p]
    if p > index and later.quest ~= step.quest and IsHere(guide, later, mapID) and not (held and held[p]) then
      here = p
      break
    end
  end
  if not here or TripOpensWorkHere(guide, index, mapID) then return index end
  local px, py = Api.GetPlayerPosition(mapID)
  local trip = TripSeconds(guide, step, mapID, px, py)
  local walk = TripSeconds(guide, guide.steps[here], mapID, px, py)
  if trip and walk and walk > trip * TRIP_MUCH_SHORTER then return index end
  return here
end

-- Too early for you now -----------------------------------------------------------
-- The route is made for someone at its levels. A worked step (an objective, where an
-- escort starts) carries the level it is safe from (step.safe: mobs 3 or
-- more levels above you or elites round its spot, measured when the guides are made, or the
-- quest 3 or more levels above you), never above the route's own level there: who follows the
-- route at its levels sees no change. Below it, the visit's other steps come first; it comes back
-- once you reach that level, or when nothing else is left in the visit (the way out doesn't
-- count). Then, when the visit's "reach level N" waits for it (Fat: levelLater) and the hand-ins
-- after it don't give that level, the level comes first and the quest after, nearer its level. The
-- quests that need it wait with it. A stop with something else to do there is done whole: you are
-- there anyway, and coming back later is a second time among the same mobs. Played out
-- (14/11/2026) with a character 2 levels behind at every visit of the route: steps worked
-- below their safe level 55 to 70% fewer and 4 to 20% fewer deaths, for about the same hours per
-- level; holding single lines of a stop, or coming back without the level first, brought more
-- deaths, not fewer. 14/11/2026, the user: the guide adjusts to the player as they are, on top of
-- the route, which stays as it is.
local function IsEarly(step, level)
  return step.safe ~= nil and level < step.safe
end

-- The steps of index's visit that wait now: { steps = { [i] = true }, next = the step to show
-- instead of index (index itself when it doesn't wait), levelFirst = true when that is the visit's
-- "reach level N" (its status is the guide's levelLater: made pending, with `after`, the XP the
-- hand-ins after it give) }, or nil when nothing waits (or nothing else is left to do in the
-- visit: the step is for now, then).
local function EarlyHold(guide, index, state, level)
  local pending = state.pending
  if guide.kind ~= "zone" or not ns.GetSetting("holdEarly") then return nil end
  local quests, any = {}, false
  for _, p in ipairs(pending) do
    local step = guide.steps[p]
    if step.quest and IsEarly(step, level) then
      quests[step.quest], any = true, true
    end
  end
  if not any then return nil end
  -- (a quest that needs a held one waits with it, if the data lets the game offer it before)
  local function Needs(questID, depth)
    local quest = guide.quests[questID]
    if not quest or depth > 6 then return false end
    for _, pre in ipairs(quest.pre or {}) do
      if quests[pre] or (not IsCompleted(pre) and Needs(pre, depth + 1)) then return true end
    end
    if quest.preAny and #quest.preAny > 0 then
      for _, pre in ipairs(quest.preAny) do
        if IsCompleted(pre) or not (quests[pre] or Needs(pre, depth + 1)) then return false end
      end
      return true
    end
    return false
  end
  local held, lastWork = {}, nil
  local _, stopOf = ns.GetStops(guide)
  local workedStop = {}
  for _, p in ipairs(pending) do
    local step = guide.steps[p]
    if step.quest and (IsEarly(step, level) or Needs(step.quest, 0)) then
      held[p] = true
    else
      workedStop[stopOf[p]] = true
      if step.quest and not (ns.IsTravelStep and ns.IsTravelStep(step)) then lastWork = p end
    end
  end
  for p in pairs(held) do
    if workedStop[stopOf[p]] then held[p] = nil end
  end
  if not next(held) then return nil end
  if not held[index] then return { steps = held, next = index } end
  -- The next step that doesn't wait, after index (a "reach level N" of the route on the way too:
  -- its "ding"), but not the way out (travel with no work of the visit after it).
  for _, p in ipairs(pending) do
    local step = guide.steps[p]
    if p > index and not held[p]
      and not (ns.IsTravelStep and ns.IsTravelStep(step) and not (lastWork and p < lastWork)) then
      return { steps = held, next = p }
    end
  end
  -- Nothing else: the visit's "reach level N" first, when it waits for these (and you need it).
  local last
  for i = #guide.steps, index + 1, -1 do
    if guide.steps[i].action == "level" then
      last = i
      break
    end
  end
  if last and state.status[last] == SKIPPED and state.reason[last] == "levelLater" and level < guide.steps[last].level then
    local after = HandInsAfter(guide, state.status, last, level) + (state.fat and state.fat.ready or 0)
    if after < ns.XPToLevel(guide.steps[last].level) then
      return { steps = held, next = last, levelFirst = true, after = after }
    end
  end
  return nil
end

function ns.GoToStep(index)
  local guide = ns.current.guide
  if not guide then return end
  index = math.max(1, math.min(#guide.steps, index))
  local status = ns.current.guide == guide and ns.current.status or nil
  Cursors()[guide.id] = NewCursor(guide, index, true, false, status)
  ns.Refresh()
end

-- Going back and forward moves a whole stop; it lands on the stop's first line still to do.
function ns.GoToStop(number)
  local state = ns.current
  local guide = state.guide
  if not guide then return end
  local stops = ns.GetStops(guide)
  local stop = stops[math.max(1, math.min(#stops, number))]
  if not stop then return end
  local index = stop.first
  for i = stop.first, stop.last do
    if state.status[i] == PENDING then
      index = i
      break
    end
  end
  ns.GoToStep(index)
end

-- (past the stops that only wait for a chain you missed: state.hidden)
function ns.StepForward()
  local state = ns.current
  if not state.guide then return end
  local stops = #ns.GetStops(state.guide)
  local n = (state.stopIndex or stops) + 1
  while n <= stops and state.hidden and state.hidden[n] do n = n + 1 end
  -- (only hidden stops after this one: stay, as on the last stop)
  if n > stops and state.stopIndex then return end
  ns.GoToStop(math.min(n, stops))
end

function ns.StepBack()
  local state = ns.current
  if not state.guide then return end
  local n = (state.stopIndex or (#ns.GetStops(state.guide) + 1)) - 1
  while n >= 1 and state.hidden and state.hidden[n] do n = n - 1 end
  -- (only hidden stops before this one: stay, as on the first stop)
  if n < 1 and state.stopIndex then return end
  ns.GoToStop(math.max(n, 1))
end

-- Back to the first step still to do.
function ns.ResetCursor()
  local guide = ns.current.guide
  if guide then Cursors()[guide.id] = nil end
  ns.Refresh()
end

local MAX_MAP_DEPTH = 6
local MAP_TYPE_CONTINENT = 2 -- Enum.UIMapType.Continent

-- True when mapID is zoneMapID or a map inside it (a cave, a building...).
function ns.IsMapInside(mapID, zoneMapID)
  for _ = 1, MAX_MAP_DEPTH do
    if not mapID then return false end
    if mapID == zoneMapID then return true end
    local info = Api.GetMapInfo(mapID)
    mapID = info and info.parentMapID
  end
  return false
end

-- The continent a map belongs to: its map ID and name.
function ns.ContinentOf(mapID)
  for _ = 1, MAX_MAP_DEPTH do
    if not mapID then return nil end
    local info = Api.GetMapInfo(mapID)
    if not info then return nil end
    if info.mapType == MAP_TYPE_CONTINENT then return mapID, info.name end
    mapID = info.parentMapID
  end
  return nil
end

-- The guide to show: the one you picked, else the one for the zone you are in.
-- Returns the guide (or nil) and the player's map ID.
function ns.SelectGuide()
  local mapID = Api.GetPlayerMapID()
  -- (a missed chain you went to do: its own guide, until it is done: ns.ChainGuide)
  local chain = ns.ChainGuide and ns.ChainGuide()
  if chain then return chain, mapID end
  -- (first the chosen one: a loremaster guide is compiled when asked for, and then it is listed)
  local chosen = ns.GuideByID(ns.GetChosenGuide())
  if chosen and Fits(chosen) then return Prepare(chosen), mapID end
  local list = ns.GetGuideList()
  -- Automatic: only zone guides; dungeon and class guides are picked by hand or suggested.
  -- A zone is in several guides: take the one that fits your level.
  local here = {}
  for _, guide in ipairs(list) do
    if guide.kind == "zone" and ns.IsMapInside(mapID, guide.mapID) then here[#here + 1] = guide end
  end
  local best = ns.PickSegment(here)
  -- No following the zone any more (05/12/2026, the user took the option and what it did away):
  -- the guide found here the first time stays the chosen one, until you pick another or it ends.
  if best then
    if ns.charDB then ns.charDB.lastGuide, ns.charDB.chosenGuide = best.id, best.id end
    return Prepare(best), mapID
  end
  -- No zone guide here (a city, an instance...): keep following the last one. It may have
  -- sent you here on purpose, to pick up or hand in a quest in Ironforge, say.
  local last = ns.charDB and ns.GuideByID(ns.charDB.lastGuide)
  if last then
    for _, guide in ipairs(list) do
      if guide == last and #ns.GetGuideState(Prepare(guide)) > 0 then return Prepare(guide), mapID end
    end
  end
  return nil, mapID
end

-- Of a zone's guides: the one your level is in (with steps left), else the earliest one you are
-- past but still has steps, else the one starting closest to your level.
function ns.PickSegment(segments)
  if #segments <= 1 then return segments[1] end
  table.sort(segments, function(a, b)
    local la, lb = a.entryLevel or a.minLevel, b.entryLevel or b.minLevel
    if la ~= lb then return la < lb end
    return (a.segment or 0) < (b.segment or 0)
  end)
  local level = Api.GetPlayerLevel() or 1
  local function HasSteps(guide)
    local pending = ns.GetGuideState(Prepare(guide))
    return #pending > 0
  end
  for _, guide in ipairs(segments) do
    local low, high = guide.entryLevel or guide.minLevel, guide.exitLevel or guide.maxLevel
    if level >= low - 1 and level <= high + 1 and HasSteps(guide) then return guide end
  end
  for _, guide in ipairs(segments) do
    if (guide.entryLevel or guide.minLevel) <= level and HasSteps(guide) then return guide end
  end
  local closest, gap
  for _, guide in ipairs(segments) do
    local d = math.abs((guide.entryLevel or guide.minLevel) - level)
    if not gap or d < gap then closest, gap = guide, d end
  end
  return closest
end

-- "Go to Dun Morogh" while the next step is in another zone.
function ns.TravelTitle(guide, step)
  -- (a step inside a dungeon: the dungeon, not the zone its door is in)
  if step and step.dungeon then return L.TRAVEL_TITLE:format(ns.DungeonName(guide, step.dungeon)) end
  return L.TRAVEL_TITLE:format(ns.ZoneName(step and ns.StepMap(guide, step) or guide.mapID))
end

-- Suggestions while following a zone guide: the dungeon that fits your level best (with
-- quests still open for you), and your class quests open at your level.
local SUGGEST_LEVELS_BELOW = 2
local SUGGEST_LEVELS_ABOVE = 1

local function OpenQuests(view, level)
  local pending = ns.GetGuideState(view)
  local quests, count = {}, 0
  for _, index in ipairs(pending) do
    local step = view.steps[index]
    local quest = view.quests[step.quest]
    local questLevel = quest and (quest.minLevel or quest.level) or 0
    if step.quest and questLevel <= level + SUGGEST_LEVELS_ABOVE and not quests[step.quest] then
      quests[step.quest] = true
      count = count + 1
    end
  end
  return count
end

function ns.GetSuggestions()
  local level = Api.GetPlayerLevel() or 0
  local suggestions = {}

  local best, bestCount, bestGap
  for _, guide in ipairs(ns.GetGuideList("dungeon")) do
    if level >= guide.minLevel - SUGGEST_LEVELS_BELOW and level <= guide.maxLevel + SUGGEST_LEVELS_ABOVE then
      local count = OpenQuests(Prepare(guide), level)
      local gap = math.abs(level - (guide.minLevel + guide.maxLevel) / 2)
      if count > 0 and (not best or count > bestCount or (count == bestCount and gap < bestGap)) then
        best, bestCount, bestGap = guide, count, gap
      end
    end
  end
  if best then suggestions[#suggestions + 1] = { guide = best, kind = "dungeon", open = bestCount } end

  for _, guide in ipairs(ns.GetGuideList("class")) do
    local count = OpenQuests(Prepare(guide), level)
    if count > 0 then suggestions[#suggestions + 1] = { guide = guide, kind = "class", open = count } end
  end
  return suggestions
end

-- Names and text ----------------------------------------------------------------

-- A name from the guide files in the client's language: the files keep the English text and
-- ns.AddNames (Locales.lua) loads the translations. A table { enUS = ..., ptBR = ... } (the
-- older format) still works.
function ns.Localized(names)
  if names == nil then return nil end
  if type(names) == "string" then return ns.names[names] or names end
  return names[ns.locale] or ns.names[names.enUS] or names.enUS
end

function ns.ZoneName(mapID)
  if not mapID then return "" end
  local info = Api.GetMapInfo(mapID)
  return info and info.name or tostring(mapID)
end

-- Names the game showed, for every character: GuideMeDB.npcNames[locale][id] (learned when you
-- target an NPC, put the mouse over it or talk to it: Buttons.lua) and GuideMeDB.questNames
-- (a quest's title whenever the game gives it). The game's name wins over our dictionary,
-- which lacks some of Forever's new NPCs and quests, and a name seen once no longer shows in
-- English until the game loads it again (16/11/2026, the user: names "translating by
-- themselves" as the steps went by).
-- Once a session each, the game's "Unknown" learned before the game had the unit goes (27/11/2026:
-- two NPCs were "Desconhecido"; Buttons.lua no longer learns it).
local swept = {}
function ns.LearnedNames(kind)
  if not ns.db then return nil end
  local all = ns.db[kind]
  if not all then
    all = {}
    ns.db[kind] = all
  end
  local locale = ns.locale or "enUS"
  local names = all[locale]
  if not names then
    names = {}
    all[locale] = names
  end
  if not swept[kind] then
    swept[kind] = true
    local unknown = _G.UNKNOWNOBJECT
    if unknown then
      for id, name in pairs(names) do
        if name == unknown then names[id] = nil end
      end
    end
  end
  return names
end

-- An NPC's name in the client's language: the game's, else the guide's dictionary.
function ns.NpcName(guide, id)
  if not id then return nil end
  local learned = ns.LearnedNames("npcNames")
  return (learned and learned[id]) or ns.Localized(guide and guide.npcs and guide.npcs[id])
end

-- A quest's title as the game gives it now, else as it gave it before (nil if never).
function ns.GameQuestName(questID)
  if not questID then return nil end
  local name = Api.GetQuestName(questID)
  local learned = ns.LearnedNames("questNames")
  if name then
    if learned and learned[questID] ~= name then learned[questID] = name end
    return name
  end
  return learned and learned[questID]
end

-- Quest title in the client's language: from the game when it has (or had) it, else from
-- the guide.
function ns.QuestTitle(guide, questID)
  if not questID then return "" end -- "reach level N" has no quest
  local name = ns.GameQuestName(questID)
  if name then return name end
  local quest = guide.quests[questID]
  return ns.Localized(quest and quest.name) or ("#" .. questID)
end

local function ColoredTitle(guide, questID)
  return QUEST_COLOR .. "[" .. ns.QuestTitle(guide, questID) .. "]" .. END
end
ns.ColoredTitle = ColoredTitle

local function TargetName(guide, step)
  if step.npc then
    return ns.NpcName(guide, step.npc) or ("NPC " .. step.npc)
  end
  if step.object then
    return ns.Localized(guide.objects and guide.objects[step.object]) or ("#" .. step.object)
  end
  if step.item then return ns.ItemName(guide, step.item) end
  return "?"
end
ns.StepTargetName = TargetName

-- Objective lines still to do: the game's own lines with progress ("Crude Flint: 3/9"),
-- or the guide's objective text when the quest is not in the log yet.
-- `only` limits it to some objective numbers (a step for one of two dungeons).
function ns.ObjectivesLeft(guide, questID, only)
  local objectives = Api.GetQuestObjectives(questID)
  if objectives and #objectives > 0 then
    local wanted
    if only then
      wanted = {}
      for _, index in ipairs(only) do wanted[index] = true end
    end
    local left = {}
    for index, objective in ipairs(objectives) do
      if (not wanted or wanted[index]) and not objective.finished and objective.text and objective.text ~= "" then
        left[#left + 1] = ns.ObjectiveLine(guide, questID, index, objective)
      end
    end
    return left
  end
  local quest = guide.quests[questID]
  local text = ns.Localized(quest and quest.objective)
  if not text then return {} end
  text = text:gsub("%$[Bb]", " "):gsub("%s+", " ")
  return { text }
end

-- Where objective number n of a quest happens (the guide's `where`): { kind, npcs,
-- objects, vendors, many, spots = { { x, y, r }, ... } }, or nil.
function ns.ObjectivePlace(guide, questID, n)
  local quest = guide.quests[questID]
  return quest and quest.where and quest.where[n]
end

local function Literal(s)
  return (s:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"))
end

-- "Torn Fin Tidehunter slain" -> "Torn Fin Tidehunter" (L.OBJECTIVE_SLAIN: how the client
-- writes a kill; only the English and German ones add a word to the name).
local function WithoutSlain(name)
  local before, after = L.OBJECTIVE_SLAIN:match("^(.-)%%s(.*)$")
  if not before then return name end
  before, after = before:match("^%s*(.-)%s*$"), after:match("^%s*(.-)%s*$")
  local bare = name:match("^" .. Literal(before) .. "%s*(.-)%s*" .. Literal(after) .. "$")
  return (bare and bare ~= "") and bare or name
end

-- The game's line for objective n of a quest, saying what to do when it is a creature to
-- kill: "Kill 0/10 Torn Fin Tidehunter" instead of the bare "0/10 Torn Fin Tidehunter".
-- Only when the data names the creature (`npcs` on a kill): a line in the quest's own
-- words ("Vylestem Vines healed") or a kill credit stays as the game writes it.
-- The creature's name in mobCode ... restCode when given (the window's red for what to kill).
function ns.ObjectiveLine(guide, questID, n, objective, mobCode, restCode)
  local text = objective.text
  local place = ns.ObjectivePlace(guide, questID, n)
  -- A tower to mark with the quest's item (All Along the Watchtowers): the game's line reads as
  -- something to kill ("0/1 Tower Two marked").
  if text and place and place.kind == "mark" then
    return L.OBJECTIVE_MARK_TOWER:format(n, text:match("%d+%s*/%s*%d+") or "0/1")
  end
  if not (text and place and place.kind == "kill" and place.npcs and #place.npcs > 0) then return text end
  if objective.type and objective.type ~= "monster" then return text end
  local count, name = text:match("^(%d+%s*/%s*%d+)%s+(.+)$")
  if not count then name, count = text:match("^(.-)%s*:%s*(%d+%s*/%s*%d+)$") end
  if not (count and name and name ~= "") then return text end
  name = WithoutSlain(name)
  if mobCode then name = mobCode .. name .. (restCode or "|r") end
  return L.OBJECTIVE_KILL:format(count .. " " .. name)
end

-- Where the game itself marks a quest of your log (the yellow "..." on the world map and
-- the minimap): { mapID, x, y } or nil. Looked for on firstMap (the step's), on the map you
-- are on and the ones above it, then on every zone of your continent (the objective can be
-- in the next zone).
local CONTINENT_MAP = 2 -- Enum.UIMapType: 0 cosmic, 1 world, 2 continent, 3 zone
function ns.FindGameMark(questID, firstMap)
  local tried = {}
  local function Try(mapID)
    if not mapID or tried[mapID] then return nil end
    tried[mapID] = true
    local x, y = Api.GetQuestMapMark(questID, mapID)
    if x then return { mapID = mapID, x = x, y = y } end
    return nil
  end
  local found = Try(firstMap)
  if found then return found end
  local mapID, continent = Api.GetPlayerMapID(), nil
  for _ = 1, 4 do
    if not mapID then break end
    local info = Api.GetMapInfo(mapID)
    if info and info.mapType and info.mapType <= CONTINENT_MAP then
      continent = mapID
      break
    end
    found = Try(mapID)
    if found then return found end
    mapID = info and info.parentMapID
  end
  for _, zone in ipairs(Api.GetZoneMaps(continent)) do
    found = Try(zone)
    if found then return found end
  end
  return nil
end

local GAME_MARK_WIDTH = 0.02 -- how wide the game's mark is taken to be (0..1 of the map)
local STEP_NEAR = 450 -- yards: an objective's places this close to the step's own spot are the ones it means
-- The route's hints for a place under ground: the step's spot is the way in.
local UNDERGROUND = { cave = true, mine = true, crypt = true, inoutcave = true, inoutmine = true, inoutcrypt = true }
function ns.Underground(step)
  return step.x ~= nil and UNDERGROUND[step.hint] == true
end

-- Where the target is, as the route says (`hint`: in a building, upstairs, in a cave, moves
-- around...): the step's own or, for the stop's step, the first one at the stop (the hint of a
-- "talk" line is on each of that NPC's quests). Nil when the door and floor line (state.passage)
-- says the same. `index`: a step of the stop other than the current one (the arrow's focus).
local HINT_SAME_AS_PASSAGE = { up = "upstairs", down = "downstairs", enter = "inside" }
-- Tips about a step's quest (the guides' `tips`; 22/11/2026, the user
-- the user's call): the ones for your class, in
-- your language (the English text when there is no translation). UI.lua shows them under the step.
function ns.StepTips(step)
  local tips = step and step.tips
  if not tips then return nil end
  local classID = Api.GetPlayerClassID()
  local classBit = classID and 2 ^ (classID - 1)
  local list
  for _, tip in ipairs(tips) do
    if not (tip.classes and classBit) or HasFlag(tip.classes, classBit) then
      list = list or {}
      -- (`how`: what the step itself asks, "Use X on Y", shown as part of the step, not as a tip)
      list[#list + 1] = { text = ns.Localized(tip[1]) or tip[1], how = tip.how, alert = tip.alert }
    end
  end
  return list
end

function ns.StopHint(guide, state, index)
  local step = index and guide.steps[index] or state.step
  local hint = step and step.hint
  local stop = state.stop
  if not hint and not index and stop then
    for i = stop.first, stop.last do
      hint = guide.steps[i] and guide.steps[i].hint
      if hint then break end
    end
  end
  local passage = state.passage
  if hint and passage and HINT_SAME_AS_PASSAGE[passage.kind] == hint then return nil end
  return hint
end

-- Hints that put the target in one building (a floor, the tower's top, a tent): yards from the
-- spot where the arrow says "you're here", the building's size instead of the objective area's
-- 35 (14/11/2026, the Sceptre of Light at Ethel Rethor's tower: at 35, "Chegou" two steps after
-- 41 m, still outside; at 10, not on the roof, which reaches 12 to 18 yards from the Burning Blade
-- Seer's room in the middle). The Forever doesn't give your height, so the foot of
-- the tower and its top look the same: "Chegou" at the walls, with the hint under it saying up.
local HINT_ON_A_SPOT = { tent = 10, inside = 20, upstairs = 20, downstairs = 20, ground = 20,
  middle = 20, top = 20, towertop = 20, balcony = 20 }
function ns.HintOnSpot(hint)
  return HINT_ON_A_SPOT[hint]
end

-- The places of the objectives still to do at a stop, for the map markers and the arrow:
-- array of { mapID, x, y, r } (0..1 on mapID; r: how wide the place is). When the data has
-- no place for what is left of a quest (no spot at all, or none for the objectives left
-- in a zone guide), the place the game marks for it, with `game` set; and marks[questID].
local function StopPlaces(guide, state)
  local places, marks = {}, {}
  local stop = state.stop
  if not stop then return places, marks end
  -- (several objectives to choose from: each one has a place, its step's own spot at least, so
  -- that the nearest can be the one to do now; OrderInStop)
  local several = 0
  for i = stop.first, stop.last do
    if guide.steps[i].action == "complete" and state.status[i] == PENDING then
      several = several + 1
    end
  end
  for i = stop.first, stop.last do
    local step = guide.steps[i]
    local quest = guide.quests[step.quest]
    if step.action == "complete" and state.status[i] == PENDING and (ns.PackToOpen(guide, step) or ns.MarketToBuy(guide, step)) then
      -- (done from the bags, or bought at the auction house: no place)
    elseif step.action == "complete" and state.status[i] == PENDING then
      local before = #places
      if ns.Underground(step) then
        -- In a cave, a mine or a crypt (the route's hint): where the creatures stand is under the
        -- mountain, and the map's middle of them, or the game's mark, took you up on it; the
        -- route's own spot is the way in (14/11/2026, the user: the yetis of Bartolo's cloak are
        -- in Growless Cave).
        places[#places + 1] = { mapID = ns.StepMap(guide, step), x = step.x / 100, y = step.y / 100,
          r = GAME_MARK_WIDTH, step = i, stepSpot = true }
      elseif quest and quest.where then
        local objectives = Api.GetQuestObjectives(step.quest)
        local only
        if step.objectives then
          only = {}
          for _, n in ipairs(step.objectives) do only[n] = true end
        end
        -- (the places are on the guide's zone, in its map numbers: never the step's `map`, a city
        -- or the next zone)
        local home = quest.whereMap or guide.mapID -- (a chain's guide: the map of the guide it came from)
        for n, place in pairs(quest.where) do
          local finished = objectives and objectives[n] and objectives[n].finished
          if not finished and (not only or only[n]) then
            for _, spot in ipairs(ns.PlaceSpots(place)) do
              places[#places + 1] = { mapID = home, x = spot[1] / 100, y = spot[2] / 100,
                r = (spot[3] or 2) / 100, step = i, obj = n }
            end
          end
        end
        -- The guide put this step somewhere (its x, y): of the places across the zone where the
        -- objective can be done, the ones near it, when there are any (13/11/2026, Desolace:
        -- the Scorpashi of the Kodo Graveyard's stop, not the ones by Sargeron, near you).
        if step.x and #places > before then
          local map = ns.StepMap(guide, step)
          local sn, sw, sc = Api.MapToWorld(map, step.x / 100, step.y / 100)
          if sn then
            local near = {}
            for k = before + 1, #places do
              local p = places[k]
              local pn, pw, pc = Api.MapToWorld(p.mapID, p.x, p.y)
              if pn and pc == sc and (pn - sn) ^ 2 + (pw - sw) ^ 2 <= STEP_NEAR * STEP_NEAR then near[#near + 1] = p end
            end
            if #near > 0 then
              for k = #places, before + 1, -1 do places[k] = nil end
              for _, p in ipairs(near) do places[#places + 1] = p end
            end
          end
        end
      end
      local spotless = not step.x or (guide.kind == "zone" and quest and quest.where)
      if #places == before and spotless and not step.dungeon and not marks[step.quest] then
        local mark = ns.FindGameMark(step.quest, ns.StepMap(guide, step))
        -- The game marks the quest as a whole; far from where the guide put this step (another
        -- objective of it, across the zone), the step's own spot is the place.
        if mark and step.x then
          local map = ns.StepMap(guide, step)
          local sn, sw, sc = Api.MapToWorld(map, step.x / 100, step.y / 100)
          local mn, mw, mc = Api.MapToWorld(mark.mapID, mark.x, mark.y)
          if sn and mn and (mc ~= sc or (mn - sn) ^ 2 + (mw - sw) ^ 2 > STEP_NEAR * STEP_NEAR) then
            mark = { mapID = map, x = step.x / 100, y = step.y / 100, r = GAME_MARK_WIDTH, stepSpot = true }
          end
        end
        if mark then
          mark.r, mark.step = GAME_MARK_WIDTH, i
          mark.game = not mark.stepSpot or nil
          places[#places + 1] = mark
          if mark.game then marks[step.quest] = mark end
        end
      end
      if #places == before and step.x and several > 1 then
        places[#places + 1] = { mapID = ns.StepMap(guide, step), x = step.x / 100, y = step.y / 100, r = GAME_MARK_WIDTH,
          step = i, stepSpot = true }
      end
    end
  end
  return places, marks
end

-- The order within a stop ----------------------------------------------------------
-- A stop holds the steps done at one place: the same NPC, or objectives within STOP_AREA_YARDS
-- of each other. Among its objectives, the line to do now (and where the arrow points) is the one
-- nearest to you, not the guide's order (14/11/2026): you do the one you are standing at. Never a
-- step that has to wait for an earlier one of the stop (the same quest picked up before it is done
-- and handed in, or a quest it needs); never another stop. Another line takes the turn only when it
-- is NEAR_MARGIN yards nearer than the one you have.
local NEAR_MARGIN = 15
local PHASE = { accept = 1, complete = 2, turnin = 3 }

local function WaitsInStop(guide, state, i)
  local step = guide.steps[i]
  local quest = step.quest and guide.quests[step.quest]
  for k = state.stop.first, i - 1 do
    local before = guide.steps[k]
    if state.status[k] == PENDING and before.quest then
      if before.quest == step.quest and (PHASE[before.action] or 0) < (PHASE[step.action] or 0) then return true end
      for _, pre in ipairs(quest and quest.pre or {}) do
        if pre == before.quest then return true end
      end
      for _, pre in ipairs(quest and quest.preAny or {}) do
        if pre == before.quest then return true end
      end
    end
  end
  return false
end

-- Sets state.stopFree (the stop's steps that can be the line to do now) and, at a stop of
-- objectives, moves state.index to the one nearest to you.
local function OrderInStop(guide, state)
  local stop = state.stop
  local free, count = {}, 0
  for i = stop.first, stop.last do
    if state.status[i] == PENDING and not WaitsInStop(guide, state, i) then
      free[i], count = true, count + 1
    end
  end
  state.stopFree = free
  if state.picked then return end -- (a line you picked: ns.PickLine)
  if count < 2 or not state.index or guide.steps[stop.first].action ~= "complete" or state.levelChoice then return end
  local mapID = Api.GetPlayerMapID()
  local px, py
  if mapID then px, py = Api.GetPlayerPosition(mapID) end
  local pNorth, pWest, pContinent
  if px and py then pNorth, pWest, pContinent = Api.MapToWorld(mapID, px, py) end
  if not pNorth then return end
  local yards = {}
  local function Near(i, map, x, y)
    local north, west, continent = Api.MapToWorld(map, x, y)
    if north and continent == pContinent then
      local d = math.sqrt((north - pNorth) ^ 2 + (west - pWest) ^ 2)
      if not yards[i] or d < yards[i] then yards[i] = d end
    end
  end
  for _, place in ipairs(state.places or {}) do
    if place.step and free[place.step] then Near(place.step, place.mapID, place.x, place.y) end
  end
  for i in pairs(free) do
    local step = guide.steps[i]
    if not yards[i] and step.x then Near(i, ns.StepMap(guide, step), step.x / 100, step.y / 100) end
  end
  -- (the one you had: the line the arrow was taking you to before this update, else the guide's)
  local before = ns.current
  local have = before and before.guide == guide and before.stopIndex == state.stopIndex
    and (ns.FocusStep and ns.FocusStep(before) or before.index) or state.index
  if not (free[have] and yards[have]) then have = free[state.index] and yards[state.index] and state.index or nil end
  local best = have
  for i = stop.first, stop.last do
    if yards[i] and (not best or yards[i] < yards[best] - (best == have and NEAR_MARGIN or 0)) then best = i end
  end
  if best and best ~= state.index then
    state.index, state.step = best, guide.steps[best]
    state.stepStatus, state.stepReason = state.status[best], state.reason[best]
  end
end

-- The place the game marks for a quest at the stop shown, when guide.me uses it because
-- the data has none (StopPlaces); nil otherwise.
function ns.GameMarkFor(questID)
  local marks = ns.current.gameMarks
  return marks and marks[questID]
end

-- "A, B or C" for the guide's NPCs or objects (kind "npcs" or "objects"), each name wrapped
-- in nameCode ... restCode when given (colours).
local function NameList(ids, guide, kind, nameCode, restCode)
  local names, seen = {}, {}
  local book = guide[kind]
  for _, id in ipairs(ids or {}) do
    local name
    if kind == "npcs" then name = ns.NpcName(guide, id) else name = ns.Localized(book and book[id]) end
    if name and not seen[name] then -- Forever has copies of some mobs under other IDs
      seen[name] = true
      names[#names + 1] = nameCode and (nameCode .. name .. restCode) or name
    end
  end
  if #names == 0 then return nil end
  if #names == 1 then return names[1] end
  return L.LIST_OR:format(table.concat(names, ", ", 1, #names - 1), names[#names])
end

-- An item to click on an object (where kind "use"): true while your bags hold fewer of it than the
-- clicks left (or the game's line has no count); the creatures it drops from still matter then.
function ns.UseNeedsItems(place, questID, n)
  if not (place and place.item) then return false end
  local objectives = questID and Api.GetQuestObjectives(questID)
  local objective = objectives and objectives[n]
  if objective and objective.finished then return false end
  local have, need = 0, nil
  if objective and objective.text then
    local a, b = objective.text:match("(%d+)%s*/%s*(%d+)")
    have, need = tonumber(a) or 0, tonumber(b)
  end
  return (Api.GetItemCount(place.item) or 0) < (need and need - have or 1)
end

-- What to know about objective n beyond the game's own line: where the item comes from
-- ("Drops from Xavian Rogue or Felsworn") and, when the data has no place for it, that
-- there is no fixed spot (unless quietSpot: the window already says so for the step).
-- Names in nameCode ... restCode, the creatures' in mobCode when given. nil when there is
-- nothing to add.
-- `placed`: the route names the spot (a cave's way in, ns.Underground), so not "no fixed spot".
function ns.ObjectiveSource(guide, questID, n, nameCode, restCode, quietSpot, mobCode, placed)
  local place = ns.ObjectivePlace(guide, questID, n)
  if not place then return nil end
  local parts = {}
  local packName
  if place.pack then
    packName = ns.ItemName(guide, place.pack)
    if nameCode then packName = nameCode .. packName .. restCode end
  end
  if place.kind == "item" and place.pack and Api.GetItemCount(place.pack) > 0 then
    -- Inside an item in your bags: open it there.
    parts[#parts + 1] = (place.join and L.FROM_JOIN or L.FROM_PACK):format(packName)
  elseif place.kind == "item" and place.pack then
    -- Inside an item that drops somewhere (the Gnarlpine Necklace from Ferocitas), or the
    -- quest's own item, gone from your bags.
    local mobs = NameList(place.npcs, guide, "npcs", mobCode or nameCode, restCode)
    local objects = NameList(place.objects, guide, "objects", nameCode, restCode)
    if mobs or objects then
      parts[#parts + 1] = L.USE_DROPS:format(packName, mobs or objects)
      parts[#parts + 1] = place.join and L.PACK_THEN_JOIN or L.PACK_THEN_OPEN
    elseif place.packOwn then
      parts[#parts + 1] = L.FROM_PACK_GONE:format(packName)
    else
      parts[#parts + 1] = L.FROM_PACK_IN:format(packName)
    end
  elseif place.kind == "item" and place.fill then
    -- Filled on the corpse with an empty item from your bags (where[n].fill;
    -- 30/11/2026, the Ooze Jars of A Little Slime Goes a Long Way: the window said "Drops from
    -- Cursed Ooze", and nothing drops).
    local mobs = NameList(place.npcs, guide, "npcs", mobCode or nameCode, restCode)
    local jar = ns.ItemName(guide, place.fill)
    if nameCode then jar = nameCode .. jar .. restCode end
    if mobs then parts[#parts + 1] = L.FILL_ON_CORPSE:format(mobs, jar) end
  elseif place.kind == "item" and place.parts then
    -- Made from parts gathered around, with an item used on an object (01/12/2026, The Stave of
    -- Equinex: the four Essences from the Flames, then Troyas' Stave at the Monolith).
    local all = true
    for _, part in ipairs(place.parts) do
      local item = ns.ItemName(guide, part.item)
      if nameCode then item = nameCode .. item .. restCode end
      if Api.GetItemCount(part.item) > 0 then
        parts[#parts + 1] = L.PART_HAVE:format(item)
      else
        all = false
        local mobs = NameList(part.npcs, guide, "npcs", mobCode or nameCode, restCode)
        local objects = NameList(part.objects, guide, "objects", nameCode, restCode)
        if objects == item then parts[#parts + 1] = L.FROM_OBJECTS:format(item) -- (the piece itself, on the ground)
        elseif objects then parts[#parts + 1] = L.PART_CLICK:format(item, objects)
        elseif mobs then parts[#parts + 1] = L.USE_DROPS:format(item, mobs) end
      end
    end
    local tool = ns.ItemName(guide, place.tool)
    if nameCode then tool = nameCode .. tool .. restCode end
    local objects = NameList(place.objects, guide, "objects", nameCode, restCode)
    if objects then parts[#parts + 1] = (all and L.PARTS_USE_NOW or L.PARTS_THEN_USE):format(tool, objects)
    elseif place.join then parts[#parts + 1] = (all and L.FROM_JOIN or L.PARTS_THEN_JOIN):format(tool) end
  elseif place.kind == "item" and place.market then
    -- Made by a profession, and next to nothing drops it (where[n].market, the skill line;
    -- 10/12/2026, the Gold Bar of the warlock's Bloodrobe: "Click Battered Chest or Solid Chest").
    -- (no profession, market = true: traded, or a dungeon's drop by chance; the tips say where it drops)
    if place.market == true then
      parts[#parts + 1] = L.FROM_AUCTION
      local mobs = NameList(place.npcs, guide, "npcs", mobCode or nameCode, restCode)
      if mobs then parts[#parts + 1] = L.FROM_DROPS:format(mobs) end
    else
      parts[#parts + 1] = L.FROM_MARKET:format(ns.ProfessionName and ns.ProfessionName(place.market) or "?")
    end
  elseif place.kind == "item" then
    local mobs = NameList(place.npcs, guide, "npcs", mobCode or nameCode, restCode)
    if mobs then parts[#parts + 1] = (place.many and not placed and L.FROM_MANY or L.FROM_DROPS):format(mobs) end
    local objects = NameList(place.objects, guide, "objects", nameCode, restCode)
    if objects then parts[#parts + 1] = L.FROM_OBJECTS:format(objects) end
    local vendors = NameList(place.vendors, guide, "npcs", nameCode, restCode)
    if vendors then parts[#parts + 1] = L.FROM_VENDORS:format(vendors) end
  elseif place.kind == "use" then
    -- An item to click on an object (19/11/2026, What We Lost: the
    -- Mementos drop from the Twilight Raiders and are buried in the Loose Soil): where the item
    -- drops while you still need some, then what to click with it.
    local objects = NameList(place.objects, guide, "objects", nameCode, restCode)
    local mobs = ns.UseNeedsItems(place, questID, n) and NameList(place.npcs, guide, "npcs", mobCode or nameCode, restCode)
    if mobs then
      local item = ns.ItemName(guide, place.item)
      if nameCode then item = nameCode .. item .. restCode end
      parts[#parts + 1] = L.USE_DROPS:format(item, mobs)
      if objects then parts[#parts + 1] = L.USE_THEN_CLICK:format(objects) end
    elseif objects then
      parts[#parts + 1] = L.USE_CLICK:format(objects)
    end
  elseif place.kind == "talk" then
    -- Talking to the quest's own NPC: who, and for a story that it starts in the conversation
    -- (07/12/2026, Royal Historian Archesonus: the window only said "no known spot"). The quest's
    -- words tell the talks from the fights, waits and escorts the data lists the same way.
    local quest = guide.quests and guide.quests[questID]
    local words = quest and quest.objective and quest.objective:lower() or ""
    local who = NameList(place.npcs or place.marks, guide, "npcs", nameCode, restCode)
    -- (who only shows up once you kill these)
    local slay = NameList(place.slay, guide, "npcs", mobCode or nameCode, restCode)
    if slay then parts[#parts + 1] = L.TALK_SLAY_FIRST:format(slay, who or "?") end
    if who and (words:find("^listen") or words:find("^hear ") or words:find("and listen to")) then
      parts[#parts + 1] = L.TALK_LISTEN:format(who)
    elseif who and place.gossip then
      parts[#parts + 1] = L.TALK_OPTION:format(who)
    elseif who and words:find("^speak") then
      parts[#parts + 1] = L.TALK_TO:format(who)
    end
  end
  -- Zone guides mark the places on the map; say so when there is none to mark.
  if guide.kind == "zone" and place.kind ~= "talk" and not quietSpot and not placed and not place.pack and not place.join
    and not (place.spots and #place.spots > 0) then
    parts[#parts + 1] = L.NO_FIXED_SPOT
  end
  if #parts == 0 then return nil end
  return table.concat(parts, "\n")
end

-- Where an objective is done: its spots, or, when it is made from parts (where[n].parts), the
-- spots of the parts still missing, and the object's once you carry them all.
function ns.PlaceSpots(place)
  if place and place.parts then
    local missing
    for _, part in ipairs(place.parts) do
      if Api.GetItemCount(part.item) == 0 then
        missing = missing or {}
        for _, spot in ipairs(part.spots or {}) do missing[#missing + 1] = spot end
      end
    end
    if missing then return missing end
  end
  return place and place.spots or {}
end

-- The item to use for the step's objective made from parts (where[n].parts and .tool), once
-- you carry them all and the tool, else nil.
function ns.PartsTool(guide, step)
  if not (step and step.action == "complete" and step.quest) then return nil end
  local quest = guide.quests and guide.quests[step.quest]
  if not (quest and quest.where) then return nil end
  local objectives = Api.GetQuestObjectives(step.quest)
  for n, place in pairs(quest.where) do
    local finished = objectives and objectives[n] and objectives[n].finished
    if place.parts and place.tool and not finished and Api.GetItemCount(place.tool) > 0 then
      local all = true
      for _, part in ipairs(place.parts) do
        if Api.GetItemCount(part.item) == 0 then all = false end
      end
      if all then return place.tool end
    end
  end
  return nil
end

-- Objectives that come out of an item in your bags (where[n].pack in the guide data; 28/11/2026,
-- It's a Secret to Everybody: the Large Compass, the Curled Map Parchment and the Lion-headed Key
-- are in A Small Pack): the item to open when every objective of the step that is left comes out
-- of one you have, else nil. Then the step has no place: it is done from the bags.
function ns.PackToOpen(guide, step)
  if not (step and step.action == "complete" and step.quest) then return nil end
  local quest = guide.quests and guide.quests[step.quest]
  if not (quest and quest.where) then return nil end
  local objectives = Api.GetQuestObjectives(step.quest)
  local only
  if step.objectives then
    only = {}
    for _, n in ipairs(step.objectives) do only[n] = true end
  end
  local pack
  for n, place in pairs(quest.where) do
    local finished = objectives and objectives[n] and objectives[n].finished
    if not finished and (not only or only[n]) then
      local item = place.pack or place.join and place.tool -- (pieces joined by using one)
      if not item or Api.GetItemCount(item) == 0 then return nil end
      for _, part in ipairs(place.parts or {}) do
        if Api.GetItemCount(part.item) == 0 then return nil end
      end
      pack = pack or item
    end
  end
  return pack
end

-- The item the step still needs that is bought at the auction house (where[n].market: every
-- objective left is one), or nil.
function ns.MarketToBuy(guide, step, pickObj)
  if not (step and step.action == "complete" and step.quest) then return nil end
  local quest = guide.quests and guide.quests[step.quest]
  if not (quest and quest.where) then return nil end
  -- (an objective you picked, ns.PickLine: that one alone)
  if pickObj then
    local place = quest.where[pickObj]
    return place and place.market and pickObj or nil
  end
  local objectives = Api.GetQuestObjectives(step.quest)
  local only
  if step.objectives then
    only = {}
    for _, n in ipairs(step.objectives) do only[n] = true end
  end
  local market
  for n, place in pairs(quest.where) do
    local finished = objectives and objectives[n] and objectives[n].finished
    if not finished and (not only or only[n]) then
      if not place.market then return nil end
      market = market or n
    end
  end
  return market
end

-- The auctioneer to go to, kept a while (ns.WhereChoose weighs the trips: not every update).
local marketKept = { at = -100 }
local MARKET_MOVED = 300 -- yards: somewhere else now (a flight, the stone), the auctioneer again
local function NearestAuctioneer()
  local now = Api.GetTime()
  local north, west, continent
  if ns.PlayerWorldNow then north, west, continent = ns.PlayerWorldNow() end
  local moved = north and (continent ~= marketKept.continent or not marketKept.north
    or (north - marketKept.north) ^ 2 + (west - marketKept.west) ^ 2 > MARKET_MOVED * MARKET_MOVED)
  if now - marketKept.at >= 20 or moved then
    marketKept.point, marketKept.at = ns.WhereChoose and ns.WhereChoose("auction"), now
    marketKept.north, marketKept.west, marketKept.continent = north, west, continent
  end
  return marketKept.point
end

-- The empty item to use on a corpse for the step (where[n].fill),
-- when you have one: the one for the creature you target first (alive or dead), else the first
-- objective left. nil otherwise.
function ns.FillToUse(guide, step)
  if not (step and step.action == "complete" and step.quest) then return nil end
  local quest = guide.quests and guide.quests[step.quest]
  if not (quest and quest.where) then return nil end
  local objectives = Api.GetQuestObjectives(step.quest)
  local target = Api.GetUnitNpcID and Api.GetUnitNpcID("target")
  local first
  for n, place in pairs(quest.where) do
    local finished = objectives and objectives[n] and objectives[n].finished
    if place.fill and not finished and Api.GetItemCount(place.fill) > 0 then
      if target then
        for _, id in ipairs(place.npcs or {}) do
          if id == target then return place.fill end
        end
      end
      if not first or n < first[1] then first = { n, place.fill } end
    end
  end
  return first and first[2]
end

-- An item's name: the game's (in your language) once it has loaded the item, else the
-- guide's (guide.items, translated by the dictionary).
function ns.ItemName(guide, itemID)
  local info = Api.GetItemInfo(itemID)
  if info and info.name then return info.name end
  return ns.Localized(guide.items and guide.items[itemID]) or ("#" .. tostring(itemID))
end

-- A quest that starts from an item (step.item): what to do about the item, under the step.
-- In your bags: use it (the button beside the window has it). Not yet: get it, and where
-- from ("Drops from Noboru the Cudgel"). nil for other steps. Names in nameCode ... restCode,
-- the creatures' in mobCode when given.
function ns.ItemStartText(guide, step, nameCode, restCode, mobCode)
  if not (step.action == "accept" and step.item) then return nil end
  local name = ns.ItemName(guide, step.item)
  if nameCode then name = nameCode .. name .. restCode end
  if Api.GetItemCount(step.item) > 0 then return L.ITEM_START_USE:format(name) end
  local text = L.ITEM_START_GET:format(name)
  local mobs = NameList(step.drops, guide, "npcs", mobCode or nameCode, restCode)
  if mobs then text = text .. "\n" .. L.FROM_DROPS:format(mobs) end
  local objects = NameList(step.dropObjects, guide, "objects", nameCode, restCode)
  if objects then text = text .. "\n" .. L.FROM_OBJECTS:format(objects) end
  -- (the reward of another quest: who hands it out; the dungeon guides)
  local giver = step.giver and NameList({ step.giver }, guide, "npcs", nameCode, restCode)
  if giver then text = text .. "\n" .. L.ITEM_FROM_GIVER:format(giver) end
  return text
end

-- A library book (ns.BookQuest): under the step at the book, what to click and who takes the
-- book; under the hand-in, that the librarian offers the quest first. nil for other steps.
function ns.BookText(guide, step, nameCode, restCode)
  local book = ns.BookQuest(guide, step)
  if not book then return nil end
  if step.action == "turnin" then return L.BOOK_TURNIN_DETAIL end
  if not ns.IsBookPickup(guide, step) then return nil end
  local function Named(name)
    return nameCode and (nameCode .. name .. restCode) or name
  end
  local at = Named(TargetName(guide, step))
  local to = Named(ns.NpcName(guide, book.bookTo) or "?")
  local map = book.bookMap and Api.GetMapInfo(book.bookMap)
  if map and map.name then return L.BOOK_GET_DETAIL:format(at, to, map.name) end
  return L.BOOK_GET_DETAIL_NPC:format(at, to)
end

-- The step split into what the window shows: action, quest title, and either
-- "from/to <NPC>" or the objectives left; `place` when it is inside a dungeon.
function ns.StepParts(guide, step)
  if step.action == "prof" then return { action = step.action, title = ns.ProfessionStepText(guide, step) } end
  if step.action == "level" then return { action = step.action, title = L.LEVEL_TITLE:format(step.level) } end
  if step.action == "rep" then return { action = step.action, title = ns.RepStepTitle(guide, step) } end
  if ns.IsTravelStep and ns.IsTravelStep(step) then return { action = step.action, title = ns.TravelStepText(guide, step) } end
  local parts = { action = step.action, title = ns.QuestTitle(guide, step.quest) }
  if step.action == "accept" and step.item then
    parts.detail = ns.ItemStartText(guide, step)
  elseif ns.IsBookPickup(guide, step) then
    parts.detail = ns.BookText(guide, step)
  elseif step.action == "accept" then
    parts.detail = (step.npc and L.DETAIL_FROM or L.DETAIL_AT):format(TargetName(guide, step))
  elseif step.action == "turnin" then
    parts.detail = (step.npc and L.DETAIL_TO or L.DETAIL_AT):format(TargetName(guide, step))
  else
    parts.objectives = ns.ObjectivesLeft(guide, step.quest, step.objectives)
  end
  if step.dungeon then
    parts.place = L.STEP_IN_DUNGEON:format(ns.DungeonName(guide, step.dungeon))
  end
  return parts
end

-- 19300 -> "19,300" ("19.300" in the languages that write a decimal comma).
function ns.Thousands(n)
  local s = tostring(math.floor(n + 0.5))
  local separator = L.DECIMAL_SEPARATOR == "," and "." or ","
  local count
  repeat
    s, count = s:gsub("^(%d+)(%d%d%d)", "%1" .. separator .. "%2")
  until count == 0
  return s
end

-- "Kill mobs around here, like Daggerspine Shorehunter" and, while you are short of the
-- level, "19,300 XP to go, about 55 min" under it (in `dimCode`, when given). `there`: on
-- the way to the spot ("Then kill mobs there..."). The creature's name in mobCode, when given.
function ns.LevelText(guide, step, dimCode, there, mobCode)
  local mob = step.mob and ns.NpcName(guide, step.mob)
  if mob and mobCode then mob = mobCode .. mob .. "|r" end
  local text
  if there then
    text = mob and L.LEVEL_KILL_THERE_LIKE:format(mob) or L.LEVEL_KILL_THERE
  else
    text = mob and L.LEVEL_KILL_LIKE:format(mob) or L.LEVEL_KILL
  end
  local need = ns.XPToLevel(step.level)
  if need > 0 then
    local level = Api.GetPlayerLevel() or step.level
    local left = L.LEVEL_TO_GO:format(ns.Thousands(need), ns.GrindMinutes(need, level))
    text = text .. "\n" .. (dimCode and (dimCode .. left .. "|r") or left)
  end
  return text
end

-- Short version for the "next steps" list: "Accept <quest>".
-- `questCode`: a color for the quest's name ("|cffffd100", the game's quest yellow).
function ns.ShortStep(guide, step, questCode)
  if step.action == "prof" then return ns.ProfessionStepText(guide, step) end
  if step.action == "level" then return L.LEVEL_TITLE:format(step.level) end
  if step.action == "rep" then return ns.RepStepTitle(guide, step) end
  if ns.IsTravelStep and ns.IsTravelStep(step) then return ns.TravelStepText(guide, step) end
  local book = ns.BookQuest(guide, step)
  local template = book and ns.IsBookPickup(guide, step) and L.SHORT_BOOK_GET
    or book and step.action == "turnin" and L.SHORT_BOOK_TURNIN
    or step.action == "accept" and L.SHORT_ACCEPT
    or step.action == "turnin" and L.SHORT_TURNIN
    or L.SHORT_COMPLETE
  local title = ns.QuestTitle(guide, step.quest)
  if questCode then title = questCode .. title .. "|r" end
  return template:format(title)
end

-- Full sentence for the chat.
function ns.DescribeStep(guide, step)
  if step.action == "prof" then return ns.ProfessionStepText(guide, step) end
  local quest = step.quest and ColoredTitle(guide, step.quest)
  local text
  if step.action == "level" then
    text = L.LEVEL_TITLE:format(step.level) .. ": " .. (ns.LevelText(guide, step):gsub("\n", " - "))
  elseif step.action == "rep" then
    text = ns.RepStepTitle(guide, step) .. ": " .. ns.RepStepDoes(guide, step)
  elseif ns.IsTravelStep and ns.IsTravelStep(step) then
    text = ns.TravelStepText(guide, step)
  elseif step.action == "accept" and step.item then
    text = L.STEP_ACCEPT_ITEM:format(quest, TargetName(guide, step))
  elseif ns.IsBookPickup(guide, step) then
    text = L.STEP_BOOK_GET:format(quest, TargetName(guide, step))
  elseif step.action == "accept" then
    text = (step.object and L.STEP_ACCEPT_OBJECT or L.STEP_ACCEPT_NPC):format(quest, TargetName(guide, step))
  elseif step.action == "turnin" then
    text = (step.object and L.STEP_TURNIN_OBJECT or L.STEP_TURNIN_NPC):format(quest, TargetName(guide, step))
  else
    local left = ns.ObjectivesLeft(guide, step.quest, step.objectives)
    text = #left > 0 and L.STEP_COMPLETE_DETAIL:format(quest, table.concat(left, ", ")) or L.STEP_COMPLETE:format(quest)
  end
  if step.dungeon then
    text = text .. " - " .. L.STEP_IN_DUNGEON:format(ns.DungeonName(guide, step.dungeon))
  end
  if step.x and step.y then
    text = text .. ("  %s(%.1f, %.1f)%s"):format(GRAY, step.x, step.y, END)
  end
  return text
end

-- Stops -------------------------------------------------------------------------
-- What you do in one place is one stop, shown as a checklist: turning in and picking up
-- quests from the same NPC, or the objectives of several quests in the same area (or
-- inside the same dungeon). A stop is a run of steps in a row, first..last.

local STOP_AREA_YARDS = 150
local STOP_AREA_PERCENT = 3 -- the same, when the game gives no world position
local STOP_MAX_LINES = 6

local function IsTalk(step)
  return step.action ~= "complete"
end

local function SameArea(guide, a, b)
  if not (a.x and b.x) then return false end
  if a.dungeon then return true end -- inside the same dungeon
  local map = ns.StepMap(guide, a)
  local aNorth, aWest = Api.MapToWorld(map, a.x / 100, a.y / 100)
  local bNorth, bWest = Api.MapToWorld(map, b.x / 100, b.y / 100)
  if aNorth and bNorth then
    return math.sqrt((aNorth - bNorth) ^ 2 + (aWest - bWest) ^ 2) <= STOP_AREA_YARDS
  end
  return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) <= STOP_AREA_PERCENT
end

local function Together(guide, first, step)
  -- (a reputation step is a stop of its own: Reputation.lua)
  if first.action == "rep" or step.action == "rep" then return false end
  if ns.StepMap(guide, first) ~= ns.StepMap(guide, step) or first.dungeon ~= step.dungeon then return false end
  -- (Lower and Upper Blackrock Spire share the dungeon: a group of ten's step is a stop of its own)
  if (first.ten or false) ~= (step.ten or false) then return false end
  -- (a dungeon's run: what you pick up inside goes with what you do there, in one stop)
  if first.dungeon and first.action == "accept" and (step.action == "accept" or step.action == "complete") then return true end
  if IsTalk(first) ~= IsTalk(step) then return false end
  if IsTalk(step) then
    return (step.npc ~= nil and step.npc == first.npc) or (step.object ~= nil and step.object == first.object)
  end
  return SameArea(guide, first, step)
end

-- A step of the guide has a new place (Spots.lua): its stops are worked out again.
function ns.ForgetStops(guide)
  for _, g in ipairs({ guide, prepared[guide.id] }) do
    rawset(g, "stops", nil)
    rawset(g, "stopOf", nil)
  end
end

-- The guide's stops and, for each step, the number of its stop (worked out once per guide).
function ns.GetStops(guide)
  local stops = rawget(guide, "stops")
  if stops then return stops, rawget(guide, "stopOf") end
  stops = {}
  local stopOf = {}
  for i, step in ipairs(guide.steps) do
    local stop = stops[#stops]
    if stop and stop.last - stop.first + 1 < STOP_MAX_LINES and Together(guide, guide.steps[stop.first], step) then
      stop.last = i
    else
      stops[#stops + 1] = { first = i, last = i }
    end
    stopOf[i] = #stops
  end
  rawset(guide, "stops", stops)
  rawset(guide, "stopOf", stopOf)
  return stops, stopOf
end

-- A stop inside a dungeon that is more than a talk with one NPC.
function ns.IsDungeonRun(guide, stop)
  local first = guide.steps[stop.first]
  if not first.dungeon then return false end
  for i = stop.first, stop.last do
    local step = guide.steps[i]
    if step.action == "complete" or step.npc ~= first.npc or step.object ~= first.object then return true end
  end
  return false
end

-- "Talk to Rhag Garmason", "Objectives around here", "Inside: Blackfathom Deeps".
function ns.StopTitle(guide, stop)
  local first = guide.steps[stop.first]
  -- (a dungeon's run that starts with a quest picked up inside)
  if ns.IsDungeonRun(guide, stop) and stop.last > stop.first then
    return L.STEP_IN_DUNGEON:format(ns.DungeonName(guide, first.dungeon))
  end
  if first.action == "prof" then return ns.ProfessionStepText(guide, first) end
  if first.action == "level" then return L.LEVEL_TITLE:format(first.level) end
  if first.action == "rep" then return ns.RepStepTitle(guide, first) end
  -- (a travel step without someone to talk to: where you go for it)
  if ns.IsTravelStep and ns.IsTravelStep(first) and not first.npc then return ns.TravelStepTitle(guide, first) end
  if IsTalk(first) then
    if first.npc then return L.STOP_TALK:format(TargetName(guide, first)) end
    if first.item then
      return (Api.GetItemCount(first.item) > 0 and L.STOP_USE_ITEM or L.STOP_GET_ITEM):format(TargetName(guide, first))
    end
    return L.STOP_GO_TO:format(TargetName(guide, first))
  end
  if first.dungeon then return L.STEP_IN_DUNGEON:format(ns.DungeonName(guide, first.dungeon)) end
  return L.STOP_AREA
end

-- One line for the "next" list.
function ns.StopSummary(guide, stop)
  local count = stop.last - stop.first + 1
  local first = guide.steps[stop.first]
  if count == 1 then return ns.ShortStep(guide, first) end
  if IsTalk(first) and ns.IsDungeonRun(guide, stop) then return ns.StopTitle(guide, stop) end
  if IsTalk(first) then
    local quests, unique = {}, 0
    for i = stop.first, stop.last do
      -- (a travel step has no quest: not counted, and a stop of travel only is its title)
      local questID = guide.steps[i].quest
      if questID and not quests[questID] then quests[questID], unique = true, unique + 1 end
    end
    if unique == 0 then return ns.StopTitle(guide, stop) end
    if unique == 1 then return ns.StopTitle(guide, stop) end
    return L.STOP_TALK_SUMMARY:format(ns.StopTitle(guide, stop), unique)
  end
  return L.STOP_WORK_SUMMARY:format(ns.QuestTitle(guide, first.quest), count - 1)
end

-- Current state -----------------------------------------------------------------

-- What the window and the arrow show:
--   guide      nil when there is no guide for this zone
--   index/step the step shown (nil when the guide is finished)
--   stepStatus/stepReason  that step's status
--   manual     true while you are looking at a step you picked
--   tripLater  the step in another zone that waits while there is something to do here
--   firstPending  the first step still to do
--   upcoming   steps still to do after the one shown
--   stops, stopOf  the guide's stops (ns.GetStops); stopIndex/stop  the stop shown
--   upcomingStops  stops after it with something still to do
--   flight     a flight path to pick up at this stop ({ place, ... }), when there is one
--   hearth     use the hearthstone to get to this step ({ place }), when that beats walking
--   home       make the inn at this stop your home ({ npc, place }), when you come back here
--   places     where the objectives left at this stop are ({ mapID, x, y, r }, 0..1)
--   gameMarks  [questID] = the game's own mark, for a quest the data has no place for
--   routeHint  a stop you picked by hand, in another zone: route is the way there
--   passage    walls in the way: { kind = "enter" | "leave", mapID, x, y } (Passages.lua)
--   trainer    your class trainer, first, when there is something new to learn ({ npc, name,
--              mapID, x, y, since, step }); trainerTrip: the trip to it you asked for (Trainer.lua)
--   detour     hearth, routeHint, passage or trainer: the stop's lines wait
--   pending, done, status, reason  the whole guide
ns.current = { pending = {}, upcoming = {}, upcomingStops = {}, stops = {}, stopOf = {}, done = 0, status = {}, reason = {} }
local HOME_LOOKAHEAD = 40 -- steps ahead looked at to tell whether you come back to an inn

local listeners = {}

-- fn(state) runs after every refresh.
function ns.OnGuideUpdate(fn)
  listeners[#listeners + 1] = fn
end

function ns.PrintStep(withNext)
  local state = ns.current
  if not state.guide then
    ns.Print(L.GUIDE_NONE_FOR_ZONE:format(ns.ZoneName(state.mapID)))
    return
  end
  if not state.step then
    ns.Print(ns.FinishedText(state.guide))
    return
  end
  if state.travel then
    ns.Print(("%s: %s"):format(L.NEXT_STEP, ns.TravelTitle(state.guide, state.step)))
    return
  end
  local guide, stop = state.guide, state.stop
  local where = ("%s[%d/%d]%s"):format(GRAY, state.stopIndex, #state.stops, END)
  if stop.first == stop.last then
    ns.Print(("%s %s: %s"):format(L.NEXT_STEP, where, ns.DescribeStep(guide, state.step)))
  else
    ns.Print(("%s %s: %s"):format(L.NEXT_STEP, where, ns.StopTitle(guide, stop)))
    for i = stop.first, stop.last do
      if state.status[i] ~= DONE then ns.Print("  - " .. ns.DescribeStep(guide, guide.steps[i])) end
    end
  end
  if state.hearth then ns.Print("  - " .. L.STOP_HEARTH:format(state.hearth.place)) end
  if state.trainer then ns.Print("  - " .. L.STOP_TRAINER:format(state.trainer.name)) end
  if state.flight then ns.Print("  - " .. L.STOP_FLIGHT:format(state.flight.place)) end
  if state.home then ns.Print("  - " .. L.STOP_HOME) end
  if withNext then
    for i = 1, math.min(#state.upcomingStops, NEXT_STEPS_IN_CHAT) do
      ns.Print(("  %s%s:%s %s"):format(GRAY, L.GUIDE_THEN, END, ns.StopSummary(guide, state.stops[state.upcomingStops[i]])))
    end
  end
end

-- Tells the window, the arrow and the others that ns.current changed.
function ns.NotifyGuideUpdate()
  -- (the arrow's target is worked out again: the way can change in place, like the route
  -- replanned after landing, and the arrow kept the target it had in flight, none)
  if ns.ForgetNavTarget then ns.ForgetNavTarget() end
  for _, fn in ipairs(listeners) do fn(ns.current) end
end

-- A step this close is not a trip, even when the game puts you on another map: at the City
-- of Dalaran's door (Alterac 8.5 59.2 in the data) the game puts you on Silverpine's map.
-- Walking there is all it takes: the stop as it is, like the stop you look at with ‹ ›.
local NEAR_STEP_YARDS = 400
-- A step farther than this in the same zone: the planner may beat the walk (a flight across
-- a big zone, the hearthstone, or dying near a graveyard by the target).
local FAR_STEP_YARDS = 500

-- How far the step is from you, in yards (nil when the game can't place one of you).
local function StepYards(guide, step, mapID)
  local px, py = Api.GetPlayerPosition(mapID)
  if not px then return nil end
  local pNorth, pWest, pContinent = Api.MapToWorld(mapID, px, py)
  local north, west, continent = Api.MapToWorld(ns.StepMap(guide, step), step.x / 100, step.y / 100)
  if not (pNorth and north) or pContinent ~= continent then return nil end
  return math.sqrt((north - pNorth) ^ 2 + (west - pWest) ^ 2)
end

local function NearStep(guide, step, mapID)
  local yards = StepYards(guide, step, mapID)
  return yards ~= nil and yards <= NEAR_STEP_YARDS
end

-- A hand-in on the way (14/11/2026, the user in Desolace: Bone Collector ready, Bibbly F'utzbuckle
-- a few steps away, and the guide sent them to Nijel's Point first, to come back to him later):
-- a later hand-in of a ready quest this close to you, nearer than the step the guide would show,
-- comes first; then the guide goes on where it was. So does what you pick up at a later stop whose
-- hand-in you already made out of turn (that one, or by yourself): On the Lam, offered by Bibbly
-- once you bring Highway Robbery, not on a trip back later. Not a step that waits because you are
-- below its level (held), nor on a flight.
local HANDIN_NEAR_YARDS = 80
-- Once chosen, the hand-in holds this far (09/12/2026, the user at Everlook: Nami 72 yards from
-- the flight master, and a few steps toward her building took the window back to the flight).
local HANDIN_KEEP_YARDS = 200
-- (a stone kept for later is said when it would save at least this now)
local HEARTH_SAVES_TO_SAY = 60
local handInKept -- { guide = id, step = index } chosen at the last update
local function HandInOnTheWay(guide, index, pending, status, mapID, held)
  if not mapID or Api.IsInInstance() or Api.IsOnTaxi() then handInKept = nil return index end
  local step = guide.steps[index]
  local current = step and step.x and StepYards(guide, step, mapID)
  if current and current <= HANDIN_NEAR_YARDS then handInKept = nil return index end
  local stops, stopOf = ns.GetStops(guide)
  local function HandedInThere(p)
    local stop = stops[stopOf[p]]
    for i = stop.first, stop.last do
      if guide.steps[i].action == "turnin" and status[i] == DONE then return true end
    end
    return false
  end
  -- A stop that gives a timed quest (quest.timed: a crate to bring "before it expires") waits
  -- for its turn: picked up now, before a trip elsewhere, it would expire on the way (Nami at
  -- Everlook gives Crate Expectations, for Mount Hyjal, and the route flies to Moonglade first).
  local function GivesTimed(p)
    local stop = stops[stopOf[p]]
    for i = stop.first, stop.last do
      local s = guide.steps[i]
      local quest = s.action == "accept" and s.quest and guide.quests and guide.quests[s.quest]
      if quest and quest.timed and status[i] ~= DONE then return s.quest end
    end
  end
  local kept = handInKept and handInKept.guide == guide.id and handInKept.step
  local best, bestYards, timedLater
  for _, p in ipairs(pending) do
    local later = guide.steps[p]
    -- (not one inside a dungeon: its point is the door, and it is for the run)
    if p ~= index and later.x and not later.dungeon and not (held and held[p])
      and (later.action == "turnin" or (later.action == "accept" and p > index and HandedInThere(p))) then
      local yards = StepYards(guide, later, mapID)
      local reach = p == kept and HANDIN_KEEP_YARDS or HANDIN_NEAR_YARDS
      if yards and yards <= reach and (not current or yards < current)
        and (not bestYards or yards < bestYards) then
        local timed = GivesTimed(p)
        if timed then
          timedLater = timedLater or { step = p, quest = timed }
        else
          best, bestYards = p, yards
        end
      end
    end
  end
  handInKept = best and { guide = guide.id, step = best } or nil
  return best or index, not best and timedLater or nil
end

-- Another objective of the same quest on the way (20/11/2026, the user in Alterac: Dark Council,
-- the guide sent them to Nagaz in the north-west, as the route does coming from Dalaran, and
-- the way there goes through Strahnbrad, where the Argus Shadow Mages of the next stop are; the
-- game marked Strahnbrad, and the guide would bring them back there afterwards). While you do a
-- quest's objectives, a later step of the same quest whose place (its point, or where its
-- objectives are done near it) is this close to you, nearer than the step the guide would show,
-- comes first; then the guide goes on where it was. Once chosen it holds a bit farther (you move
-- around while you kill). Not a step that waits for your level (held), not in an instance nor
-- on a flight.
local OBJECTIVE_NEAR_YARDS = 150
local OBJECTIVE_KEEP_YARDS = 300
local OBJECTIVE_SPOT_YARDS = 450 -- a place of the objective this close to the step's point counts
local onTheWay -- { guide = id, step = index } chosen at the last update
local function ObjectiveOnTheWay(guide, index, pending, mapID, held)
  local step = guide.steps[index]
  if not (mapID and step and step.action == "complete" and step.quest and step.x)
    or Api.IsInInstance() or Api.IsOnTaxi() or not Api.IsOnQuest(step.quest) then
    onTheWay = nil
    return index
  end
  local px, py = Api.GetPlayerPosition(mapID)
  local pNorth, pWest, pContinent
  if px then pNorth, pWest, pContinent = Api.MapToWorld(mapID, px, py) end
  if not pNorth then return index end
  local function World(map, x, y)
    local north, west, continent = Api.MapToWorld(map, x / 100, y / 100)
    if not north or continent ~= pContinent then return nil end
    return north, west
  end
  local function FromYou(north, west) return math.sqrt((north - pNorth) ^ 2 + (west - pWest) ^ 2) end
  local cNorth, cWest = World(ns.StepMap(guide, step), step.x, step.y)
  local current = cNorth and FromYou(cNorth, cWest)
  local quest = guide.quests and guide.quests[step.quest]
  local best, bestYards
  for _, p in ipairs(pending) do
    local later = guide.steps[p]
    if p > index and later.action == "complete" and later.quest == step.quest and later.x
      and not later.dungeon and not (held and held[p]) then
      local sNorth, sWest = World(ns.StepMap(guide, later), later.x, later.y)
      local yards = sNorth and FromYou(sNorth, sWest)
      -- (the places of its objectives near its point, in the visit's map)
      if sNorth and quest and quest.where then
        local function Spots(n)
          for _, spot in ipairs(ns.PlaceSpots(quest.where[n])) do
            local north, west = World(quest.whereMap or guide.mapID, spot[1], spot[2])
            if north and math.sqrt((north - sNorth) ^ 2 + (west - sWest) ^ 2) <= OBJECTIVE_SPOT_YARDS then
              local d = FromYou(north, west)
              if d < yards then yards = d end
            end
          end
        end
        if later.objectives then
          for _, n in ipairs(later.objectives) do Spots(n) end
        else
          for n in pairs(quest.where) do Spots(n) end
        end
      end
      local kept = onTheWay and onTheWay.guide == guide.id and onTheWay.step == p
      local limit = kept and OBJECTIVE_KEEP_YARDS or OBJECTIVE_NEAR_YARDS
      if yards and yards <= limit and (not current or yards < current) and (not bestYards or yards < bestYards) then
        best, bestYards = p, yards
      end
    end
  end
  onTheWay = best and { guide = guide.id, step = best } or nil
  return best or index

end

-- What the hearthstone is worth keeping now (Travel.lua's ns.HearthKeepAhead, which the route and
-- "use the stone to get back" go by): the guide's next hour after the step you go to now, by its
-- minutes for each step, then the route's next guide when this one ends sooner. The steps still
-- ahead: the ones to do now, and after the current one those that only wait for something you will
-- do on the way (a quest to take first, its objectives, a level); not the ones left out for good.
-- nil (as before: 5 minutes) when the guide can't tell. Worked out again when the step, the steps
-- left or your home change, or every 30 s.
local HEARTH_COOLDOWN = 3600
local WAITS_ON_THE_WAY = { waiting = true, opensLater = true, notOnQuest = true, level = true, levelLater = true }
local keepCache = {}
local function HearthKeep(guide, state)
  if not (guide and state.step and state.index and ns.HearthKeepAhead) then return nil end
  local key = table.concat({ guide.id, state.index, #state.pending, Api.GetBindLocation() or "" }, ":")
  local now = GetTime()
  if keepCache.key == key and now - keepCache.at < 30 then return keepCache.keep, keepCache.why end
  local ahead = {}
  local function Add(g, step, elapsed)
    if step.action == "hearth" then
      ahead[#ahead + 1] = { hearth = true, inn = step.inn }
    elseif step.x then
      local north, west, continent = Api.MapToWorld(ns.StepMap(g, step), step.x / 100, step.y / 100)
      if north then
        ahead[#ahead + 1] = { north = north, west = west, continent = continent,
          home = step.action == "sethearth" and step.npc or nil, step = step, elapsed = elapsed }
      end
    end
  end
  local function PerStep(g)
    return (g.minutes or 0) * 60 / math.max(#g.steps, 1)
  end
  local keep, why
  local per = PerStep(guide)
  if per > 0 then
    Add(guide, state.step, 0)
    local elapsed, over = 0, false
    local stop = state.stop
    for p = 1, #guide.steps do
      local ahead = state.status[p] == PENDING
        or (p > state.index and state.status[p] == SKIPPED and WAITS_ON_THE_WAY[state.reason[p]])
      if ahead and p ~= state.index and not (stop and p >= stop.first and p <= stop.last) then
        elapsed = elapsed + per
        if elapsed > HEARTH_COOLDOWN then over = true break end
        Add(guide, guide.steps[p], elapsed)
      end
    end
    local known = over
    if not over then
      -- (the guide ends within the hour: the route's next one)
      local nextGuide = FollowChain(guide, Api.GetPlayerLevel() or 1)
      local view = nextGuide and Prepare(nextGuide)
      if view and PerStep(view) > 0 then
        known = true
        local perNext = PerStep(view)
        for _, step in ipairs(view.steps) do
          elapsed = elapsed + perNext
          if elapsed > HEARTH_COOLDOWN then break end
          Add(view, step, elapsed)
        end
      end
    end
    if known then keep, why = ns.HearthKeepAhead(ahead) end
  end
  keepCache.key, keepCache.at, keepCache.keep, keepCache.why = key, now, keep, why
  return keep, why
end

-- The homes made at the guide's steps before the first one still to do are kept (Travel.lua's
-- sethearth): done while the stone is set there, and still done after another inn becomes your
-- home. Only those before where you are: a later step to the same inn waits for its own turn.
local function RememberHomes(guide, state)
  if not ns.charDB then return end
  local upTo = (state.pending[1] or #guide.steps + 1) - 1
  for i = 1, upTo do
    local step = guide.steps[i]
    if step.action == "sethearth" and state.status[i] == DONE and state.reason[i] == "homeSet" then
      ns.charDB.travelReached = ns.charDB.travelReached or {}
      ns.charDB.travelReached[ns.TravelReachedKey(guide, step)] = true
    end
  end
end

-- Chapter ids saved from 14 to 15/11/2026 -------------------------------------------------
-- The visits in a row at the same levels were one guide then, saved as "<its first visit>+". What
-- the character kept under it goes to the visit it belongs to, once per session (a character
-- that logs in later still has them): the homes made and places reached ("<guide>:<x>,<y>"), the
-- travel steps and "reach level" skipped, the guide's place, the guide picked and the last one.
-- The flight, hearthstone and purchase steps were kept by their number in the chapter, which a
-- visit doesn't have: they go, and the guide sees those steps passed by itself.
local chapterIDsMoved = false

-- The visits from firstID on along the route (or along `next`, on a race's own way): the chapter's,
-- while the levels stay the same; with `around`, the next 8 whatever their levels (the route was
-- made again since: a chapter may be cut another way now).
local function OldChapter(firstID, around)
  local byID = Ways().byID
  local first = byID[firstID]
  if not (first and first.kind == "zone") then return {} end
  local visits = { first }
  local function Same(a, b)
    local a1, a2 = ns.ShownLevels(a)
    local b1, b2 = ns.ShownLevels(b)
    return a1 == b1 and a2 == b2
  end
  local route, at = ns.route or {}, nil
  for i, entry in ipairs(route) do
    if entry.id == firstID then
      at = i
      break
    end
  end
  if at then
    for i = at + 1, #route do
      local guide = byID[route[i].id]
      if guide and guide.kind == "zone" then
        if around and #visits >= 8 or not around and not Same(visits[#visits], guide) then break end
        visits[#visits + 1] = guide
      elseif not route[i].dungeon then
        break
      end
    end
  else
    local guide = first.next and byID[first.next]
    while guide and #visits < (around and 8 or 20) and (around or Same(visits[#visits], guide)) do
      visits[#visits + 1] = guide
      guide = guide.next and byID[guide.next]
    end
  end
  return visits
end

local function ChapterIDs()
  local db = ns.charDB
  if chapterIDsMoved or not db or #ns.guides == 0 then return end
  chapterIDsMoved = true
  local chapters, nearby = {}, {}
  local function Visits(firstID)
    chapters[firstID] = chapters[firstID] or OldChapter(firstID)
    return chapters[firstID]
  end
  -- The first visit with such a step: of the chapter's, the last one with `fromEnd` (a chapter
  -- kept only its last visit's "reach level N"); of the next 8 along the route, with `near` (a
  -- step of its own: a home, a travel step, the guide's place).
  local function WithStep(firstID, Test, fromEnd, near)
    if near then nearby[firstID] = nearby[firstID] or OldChapter(firstID, true) end
    local visits = near and nearby[firstID] or Visits(firstID)
    for k = fromEnd and #visits or 1, fromEnd and 1 or #visits, fromEnd and -1 or 1 do
      for _, step in ipairs(visits[k].steps) do
        if Test(step) then return visits[k] end
      end
    end
  end
  -- (a chapter kept its last visit's "reach level N"; cut another way now, the next one along the route)
  local function IsLevel(step) return step.action == "level" end
  local function LevelVisit(firstID)
    return WithStep(firstID, IsLevel, true) or WithStep(firstID, IsLevel, false, true)
  end
  local function Each(map, Move)
    if type(map) ~= "table" then return end
    local old = {}
    for key, value in pairs(map) do
      if type(key) == "string" and key:find("+", 1, true) then old[key] = value end
    end
    for key, value in pairs(old) do
      map[key] = nil
      Move(key, value)
    end
  end
  Each(db.travelReached, function(key, value)
    local firstID, x, y = key:match("^(.-)%+:([^:,]*),([^:,]*)$")
    local visit = firstID and WithStep(firstID, function(step)
      return ns.IsTravelStep and ns.IsTravelStep(step) and tostring(step.x) == x and tostring(step.y) == y
    end, false, true)
    if visit then db.travelReached[visit.id .. ":" .. x .. "," .. y] = value end
  end)
  Each(db.skippedQuests, function(key, value)
    local firstID = key:match("^level:(.-)%+$")
    if firstID then
      local visit = LevelVisit(firstID)
      if visit then db.skippedQuests["level:" .. visit.id] = value end
      return
    end
    local stepKey
    firstID, stepKey = key:match("^travel:(.-)%+:(.*)$")
    local visit = firstID and WithStep(firstID, function(step) return StepKey(step) == stepKey end, false, true)
    if visit then db.skippedQuests["travel:" .. visit.id .. ":" .. stepKey] = value end
  end)
  -- (the guide's own place, by the step it was on; a stop picked by hand goes at login anyway)
  local placeOf = {}
  Each(db.cursors, function(key, cursor)
    local firstID = key:match("^(.-)%+$")
    if not (firstID and type(cursor) == "table" and cursor.key and not cursor.manual) then return end
    local visit = WithStep(firstID, function(step) return StepKey(step) == cursor.key end, false, true)
    if visit then
      db.cursors[visit.id] = cursor
      placeOf[firstID] = visit
    end
  end)
  -- The guide picked, the last one followed and the one whose "reach level" you chose to grind:
  -- the visit you were at, else the first one with something left to do, else the last one.
  local function Visit(id)
    local firstID = type(id) == "string" and id:match("^(.-)%+$")
    if not firstID then return id end
    if placeOf[firstID] then return placeOf[firstID].id end
    local visits = Visits(firstID)
    for _, visit in ipairs(visits) do
      if #ns.GetGuideState(Prepare(visit)) > 0 then return visit.id end
    end
    return visits[#visits] and visits[#visits].id or firstID
  end
  db.chosenGuide, db.lastGuide = Visit(db.chosenGuide), Visit(db.lastGuide)
  local grind = type(db.levelGrind) == "string" and db.levelGrind:match("^(.-)%+$")
  if grind then
    local visit = LevelVisit(grind)
    db.levelGrind = visit and visit.id or nil
  end
end

-- Quest titles the game hasn't loaded yet, asked for ahead (16/11/2026): those of the stop
-- shown and of the steps after it, so a title doesn't show in English and switch to your
-- language a moment later (QUEST_DATA_LOAD_RESULT, below, updates the window).
local PRELOAD_STEPS = 40
local function PreloadQuestNames(state)
  local guide, stop = state.guide, state.stop
  if not (guide and stop and guide.steps and stop.first) then return end
  for i = stop.first, math.min(#guide.steps, (stop.last or stop.first) + PRELOAD_STEPS) do
    local questID = guide.steps[i].quest
    if questID and not Api.IsQuestAsked(questID) and not Api.GetQuestName(questID) then
      if not Api.RequestQuestData(questID) then return end -- the client can't ask
    end
  end
end

-- A profession guide you follow (ProfGuide.lua) instead of the leveling one: its step, and the
-- way to where it is done (a trainer, a vendor, the gathering route's next spot) as a trip, like
-- the class trainer's; nothing of the quests (21/11/2026, the user: "deixa o leveling totalmente
-- de lado"). A step that waits (your skill, your level, your rank's cap) shows when nothing else
-- can be done yet, with what it waits for.
local function RefreshProfession(guide)
  local mapID = Api.GetPlayerMapID()
  local state = { guide = guide, mapID = mapID, pending = {}, upcoming = {}, upcomingStops = {}, stops = {}, stopOf = {},
    done = 0, status = {}, reason = {} }
  state.pending, state.done, state.status, state.reason = ns.ProfessionGuideState(guide)
  state.index, state.manual = ChooseIndex(guide, state.pending, state.status)
  -- (a trainer or vendor right next to you does a step of the guide you can do already: now, not on
  -- another trip; ProfGuide.lua, ns.ProfessionStepHere)
  if not state.manual and ns.ProfessionStepHere then
    local here = ns.ProfessionStepHere(guide, state.status, state.reason)
    if here and here ~= state.index then state.index, state.here = here, true end
  end
  -- (nothing to do now: the first step that waits; a recipe stopped at your rank's cap waits for the
  -- next rank, so the rank's step shows, with what it waits for: "Opens at level 35")
  for pass = 1, 2 do
    if state.index then break end
    for i, s in ipairs(state.status) do
      if s ~= DONE and (pass == 2 or state.reason[i] ~= "capped") then
        state.index = i
        break
      end
    end
  end
  state.step = state.index and guide.steps[state.index]
  state.stepStatus = state.index and state.status[state.index]
  state.stepReason = state.index and state.reason[state.index]
  -- (a step done now next door is where the guide is: no "back to where I was")
  state.firstPending = state.here and state.index or state.pending[1] or state.index
  state.stops, state.stopOf = ns.GetStops(guide)
  state.stopIndex = state.index and state.stopOf[state.index]
  state.stop = state.stopIndex and state.stops[state.stopIndex]
  state.firstPendingStop = state.firstPending and state.stopOf[state.firstPending]
  local seen = {}
  for _, p in ipairs(state.pending) do
    local number = state.stopOf[p]
    if not state.index or p > state.index then state.upcoming[#state.upcoming + 1] = p end
    if (not state.stopIndex or number > state.stopIndex) and not seen[number] then
      seen[number] = true
      state.upcomingStops[#state.upcomingStops + 1] = number
    end
  end
  if ns.SetHearthKeep then ns.SetHearthKeep(nil) end
  state.inInstance = Api.IsInInstance()
  local step = state.step
  if step and not state.inInstance then
    -- (a trip you asked for still goes first: the class trainer, a vendor, "Onde fica")
    local trip = (ns.TrainerTrip and ns.TrainerTrip()) or (ns.VendorTrip and ns.VendorTrip()) or (ns.WhereTrip and ns.WhereTrip())
    local target = trip
    if not target and state.stepStatus ~= DONE then
      local ok
      ok, target = pcall(ns.ProfessionStepTarget, guide, step)
      if not ok then
        ns.NoteError("ProfessionStepTarget", target)
        target = nil
      end
    end
    if target then
      state.trainer, state.trainerTrip = target, true
      -- (on a gathering route: nowhere to go, its line is the guide)
      state.route = not target.onRoute and ns.PlanRoute and ns.PlanRoute(state) or nil
      state.routeHint = state.route ~= nil or nil
      if target.places then state.places = target.places end
      if target.outline then state.outline = target.outline end
      if not state.routeHint and not target.onRoute and ns.PassageFor then
        state.passage = ns.PassageFor({ guide = guide, step = target.step })
      end
    end
  end
  state.detour = (state.routeHint or state.passage or state.trainer) and true or nil
  -- Rows under the step (ProfGuide.lua): a gathering route for a material the step needs, then
  -- Merchant's Favor (your crates and the trade camp's recipes).
  local care = {}
  if ns.GatherRouteCare then
    local ok, rows = pcall(ns.GatherRouteCare, guide, state)
    if not ok then
      ns.NoteError("GatherRouteCare", rows)
    else
      for _, row in ipairs(rows) do care[#care + 1] = row end
    end
  end
  if ns.MaterialCare then
    local ok, rows = pcall(ns.MaterialCare, guide, state)
    if not ok then
      ns.NoteError("MaterialCare", rows)
    else
      for _, row in ipairs(rows) do care[#care + 1] = row end
    end
  end
  if ns.FavorCare then
    local ok, row = pcall(ns.FavorCare, guide)
    if not ok then
      ns.NoteError("FavorCare", row)
    elseif row then
      care[#care + 1] = row
    end
  end
  state.care = #care > 0 and care or nil
  state.log = ns.QuestLogState(state)
  state.logSignature = ns.QuestLogSignature and ns.QuestLogSignature(state)
  if ns.PlayerWorldNow then state.atNorth, state.atWest, state.atContinent = ns.PlayerWorldNow() end
  ns.current = state
  ns.NotifyGuideUpdate()
end

-- A quest chain you missed (22/11/2026, the user's call): a quest of
-- the guide that waits for another one no step ahead gives you ("Precisa de outra missão antes":
-- the quest before it was in an earlier visit, or you skipped it) gets a row under the stop with
-- the first quest of the missing chain and where a guide picks it up. The click takes you there
-- (that step, in its guide; a quest you had skipped is back on), and once the chain is done, back
-- to the guide you were on (charDB.chainReturn). A chain the game won't give you now (a quest not
-- offered, one for a group with the option off, a drop you don't have) has no row.
local ChainReturned
do
  local function QuestData(questID)
    for _, g in ipairs(ns.guides or {}) do
      local q = g.quests and g.quests[questID]
      if q then return q end
    end
  end

  -- What to do next for a quest: pick it up, do it or hand it in.
  local function NextAction(questID)
    if not Api.IsOnQuest(questID) then return "accept" end
    return Api.IsQuestReady(questID) and "turnin" or "complete"
  end

  -- Where a guide does that for the quest, for you: the prepared guide and the step's index, the
  -- current guide first; nil when no guide does.
  local function StepFor(questID, first)
    local action = NextAction(questID)
    local function In(g)
      if not g or not g.steps then return nil end
      for _, step in ipairs(g.steps) do
        if step.quest == questID and (step.action == action or (action == "complete" and step.action == "turnin")) then
          local view = Prepare(g)
          for i, s in ipairs(view.steps) do
            if s.quest == questID and s.action == step.action then return view, i end
          end
        end
      end
    end
    local view, index = In(first)
    if view then return view, index end
    for _, g in ipairs(ns.guides or {}) do
      if g ~= first and g.kind ~= "profession" then
        view, index = In(g)
        if view then return view, index end
      end
    end
  end

  -- The first quest of the chain before questID still to do: the deepest prerequisite not done
  -- (nil: nothing missing).
  local function Root(questID, depth)
    if depth > 25 then return nil end
    local quest = QuestData(questID)
    if not quest then return nil end
    for _, pre in ipairs(quest.pre or {}) do
      if not IsCompleted(pre) then return Root(pre, depth + 1) or pre end
    end
    if quest.preAny and #quest.preAny > 0 then
      for _, pre in ipairs(quest.preAny) do
        if IsCompleted(pre) then return nil end
      end
      -- (the first one a guide has a step for)
      for _, pre in ipairs(quest.preAny) do
        if StepFor(pre) then return Root(pre, depth + 1) or pre end
      end
    end
    return nil
  end

  -- Whether the game can give you that quest now.
  local function Possible(questID)
    local quest = QuestData(questID)
    if ns.charDB.notOffered and ns.charDB.notOffered[questID] then return false end
    if quest and quest.group and not ns.GetSetting("groupQuests") then return false end
    if quest and quest.luck and quest.startItem and Api.GetItemCount(quest.startItem) == 0 then return false end
    return true
  end

  -- The missing chain of a waiting quest: { quest (its first one), guide, index, count (how many
  -- quests the chain has left) }, or nil.
  local Missing -- (below)
  local kept = {}
  local function Target(questID, guide)
    local cached = kept[questID]
    if cached and cached.version == questsVersion then return cached.target end
    local target
    local root = Root(questID, 0)
    if root and root ~= questID and Possible(root) then
      local view, index = StepFor(root, guide)
      if view then target = { quest = root, guide = view, index = index, count = #Missing(questID) } end
    end
    kept[questID] = { version = questsVersion, target = target }
    return target
  end

  -- The chain's own guide (09/12/2026, a guild member through the user: the click took you to the
  -- step that starts the chain inside an old visit, and that visit went on with all its other
  -- quests; "o guia deve montar os passos daquela corrente, como um guia só"). Every quest still
  -- missing before the one that waits, deepest first (a prerequisite before what needs it), each
  -- with its steps (pick up, do, hand in) taken from the guides that have them, the guide the
  -- chain starts in first. Made once per trip, kept while it lasts; the window shows it in place
  -- of the guide you were on (ns.SelectGuide), and once the last quest is handed in the guide
  -- goes back by itself (ChainReturned).
  local CHAIN_ACTIONS = { accept = true, complete = true, turnin = true }
  Missing = function(questID)
    local order, seen = {}, {}
    local function Visit(q, depth)
      if depth > 30 or seen[q] then return end
      seen[q] = true
      local data = QuestData(q)
      if data then
        for _, pre in ipairs(data.pre or {}) do
          if not IsCompleted(pre) then Visit(pre, depth + 1) end
        end
        if data.preAny and #data.preAny > 0 then
          local any = false
          for _, pre in ipairs(data.preAny) do
            if IsCompleted(pre) then any = true break end
          end
          if not any then
            for _, pre in ipairs(data.preAny) do
              if StepFor(pre) then Visit(pre, depth + 1) break end
            end
          end
        end
      end
      if q ~= questID then order[#order + 1] = q end
    end
    Visit(questID, 0)
    return order
  end

  local chainGuide -- { quest, guide }
  local function Build(trip)
    local first = ns.GuideByID(trip.from)
    local back = ns.GuideByID(trip.guide)
    -- (where to take the steps from: the chain's start, the guide you were on, then zone guides
    -- before dungeon and class ones)
    local sources = {}
    local function Add(g)
      if not g or g.kind == "profession" or g.kind == "chain" then return end
      for _, s in ipairs(sources) do
        if s == g then return end
      end
      sources[#sources + 1] = g
    end
    Add(first)
    Add(back)
    for _, g in ipairs(ns.guides or {}) do
      if g.kind == "zone" then Add(g) end
    end
    for _, g in ipairs(ns.guides or {}) do Add(g) end
    local guide = { id = "chain-" .. trip.quest, kind = "chain", format = 2, forQuest = trip.quest,
      steps = {}, quests = {}, npcs = {}, objects = {}, items = {}, dungeons = {} }
    -- (the names the lines, the target button and the name plates read: who drops, sells, marks or
    -- has to die for it as well as who the step is with)
    local function Take(view, kind, ...)
      local from, to = view[kind], guide[kind]
      for i = 1, select("#", ...) do
        local ids = select(i, ...)
        for _, id in ipairs(type(ids) == "table" and ids or { ids }) do to[id] = to[id] or from and from[id] end
      end
    end
    local function Names(view, step)
      Take(view, "npcs", step.npc, step.giver, step.drops)
      Take(view, "objects", step.object, step.dropObjects)
      Take(view, "items", step.item)
      Take(view, "dungeons", step.dungeon)
    end
    local function Quest(view, questID)
      if guide.quests[questID] or not (view.quests and view.quests[questID]) then return end
      local copy = {}
      for k, v in pairs(view.quests[questID]) do copy[k] = v end
      -- (the objectives' places are on the map of the guide they came from)
      copy.whereMap = copy.where and view.mapID or nil
      guide.quests[questID] = copy
      for _, place in pairs(copy.where or {}) do
        Take(view, "npcs", place.npcs, place.vendors, place.marks, place.slay)
        Take(view, "objects", place.objects)
        Take(view, "items", place.item, place.pack, place.tool, place.fill)
        for _, part in ipairs(place.parts or {}) do
          Take(view, "npcs", part.npcs)
          Take(view, "objects", part.objects)
          Take(view, "items", part.item)
        end
      end
      Take(view, "items", copy.startItem)
    end
    -- (the objectives a quest's steps already cover: a quest whose objectives are in two zones has
    -- a step in each zone's guide, and all of them come; 10/12/2026, A Noble Brew had only the
    -- Wetlands root, and with the root in your bags the chain's guide was empty and went back at once)
    local function Objectives(step)
      if not step.objectives then return "all" end
      local list = {}
      for _, n in ipairs(step.objectives) do list[#list + 1] = n end
      table.sort(list)
      return table.concat(list, ",")
    end
    for _, questID in ipairs(Missing(trip.quest)) do
      for _, action in ipairs({ "accept", "complete", "turnin" }) do
        local covered = {}
        for _, g in ipairs(sources) do
          local has = false
          for _, step in ipairs(g.steps or {}) do
            if step.quest == questID and step.action == action then has = true break end
          end
          if has then
            local view, found = Prepare(g), false
            for _, step in ipairs(view.steps) do
              if step.quest == questID and step.action == action and CHAIN_ACTIONS[action]
                and not (action == "complete" and (covered.all or covered[Objectives(step)])) then
                if action == "complete" then covered[Objectives(step)] = true end
                local copy = {}
                for k, v in pairs(step) do copy[k] = v end
                copy.map = ns.StepMap(view, step)
                guide.steps[#guide.steps + 1] = copy
                Names(view, step)
                Quest(view, questID)
                found = true
              end
            end
            -- (the objectives' steps of every guide; the rest, the first guide that has them)
            if found and action ~= "complete" then break end
          end
        end
      end
    end
    -- (the quest that waits: its name, for the title)
    for _, g in ipairs(sources) do
      if g.quests and g.quests[trip.quest] then
        local copy = {}
        for k, v in pairs(g.quests[trip.quest]) do copy[k] = v end
        guide.quests[trip.quest] = guide.quests[trip.quest] or copy
        break
      end
    end
    local firstStep = guide.steps[1]
    guide.mapID = firstStep and firstStep.map or (first and first.mapID)
    local level = 0
    for _, q in pairs(guide.quests) do
      if q.level and q.level > level then level = q.level end
    end
    guide.minLevel, guide.maxLevel = level, level
    return guide
  end

  -- The chain's guide while you are on one (nil: none, or nothing left to do in it).
  function ns.ChainGuide()
    local trip = ns.charDB and ns.charDB.chainReturn
    if not trip then
      chainGuide = nil
      return nil
    end
    if not (chainGuide and chainGuide.quest == trip.quest and chainGuide.root == trip.root) then
      local raw = Build(trip)
      prepared[raw.id] = nil
      chainGuide = { quest = trip.quest, root = trip.root, raw = raw }
    end
    if #chainGuide.raw.steps == 0 then return nil end
    local view = Prepare(chainGuide.raw)
    return view
  end
  function ns.ChainGuideByID(id)
    local view = ns.ChainGuide()
    if view and view.id == id then return view end
  end

  local function Go(state, questID, target)
    local db = ns.charDB
    db.chainReturn = { guide = state.guide.id, quest = questID, root = target.quest, from = target.guide.id }
    if db.skippedQuests then
      -- (one you had skipped: back on)
      for _, q in ipairs(Missing(questID)) do db.skippedQuests[q] = nil end
    end
    chainGuide = nil
    DropCursor("chain-" .. questID)
    ns.Refresh()
  end

  local function EndTrip(trip)
    ns.charDB.chainReturn = nil
    chainGuide = nil
    DropCursor("chain-" .. trip.quest)
    ns.charDB.chosenGuide = trip.guide
    DropCursor(trip.guide)
  end

  -- Back to the guide you were on (the row during the trip, or the chain done).
  function ns.ChainBack()
    local trip = ns.charDB and ns.charDB.chainReturn
    if not trip then return end
    EndTrip(trip)
    ns.Refresh()
  end

  -- At each update: the chain done (the quest that waited is open now), back by itself, with no
  -- click; also when its guide has nothing left you can do (a quest the game won't give).
  ChainReturned = function()
    local trip = ns.charDB and ns.charDB.chainReturn
    if not trip then return end
    local done = IsCompleted(trip.quest) or Api.IsOnQuest(trip.quest) or not Root(trip.quest, 0)
    if not done then
      local view = ns.ChainGuide()
      done = not view or #ns.GetGuideState(view) == 0
    end
    if done then EndTrip(trip) end
  end

  -- The chains this guide waits for, from this stop on and then the ones before it (a visit with nothing left to do because of
  -- them, from its start), in the order they come: { target, quest (the first quest that waits),
  -- count (how many of the guide's pick-ups wait for it) }, one per chain.
  local function Chains(state, guide)
    -- (from this stop to the end, then the stops before it: those wait too, and the guide went past
    -- them; 22/11/2026, the chain of Welcome to the Jungle opens the first stops of Stranglethorn 5)
    local first = state.stop and state.stop.first or state.index or 1
    local list, byRoot = {}, {}
    local n = #guide.steps
    for k = 0, n - 1 do
      local i = (first - 1 + k) % n + 1
      local step = guide.steps[i]
      if step.action == "accept" and step.quest and state.status[i] == SKIPPED and state.reason[i] == "blocked" then
        local target = Target(step.quest, guide)
        -- (not a chain this guide starts itself, at this stop or later: it takes you there; 12/12/2026,
        -- the Scholomance guide at Eva Sarkhoff said "faltam Doutor Theolen Krastinov" on her own stop)
        if target and target.guide.id == guide.id and target.index >= first then target = nil end
        -- (nor the level 60 mount's chain: its own guide has it, and the row of ns.MountCare goes back to it)
        local waiting = guide.quests and guide.quests[step.quest]
        if waiting and waiting.warn == "MOUNT" then target = nil end
        if target then
          local chain = byRoot[target.quest]
          if not chain then
            chain = { target = target, quest = step.quest, count = 0 }
            byRoot[target.quest] = chain
            list[#list + 1] = chain
          end
          chain.count = chain.count + 1
        end
      end
    end
    return list
  end

  -- A chain that starts right by you, by a word with an NPC (22/11/2026, the user in Stranglethorn
  -- part 5, after another session's diagnosis: Welcome to the Jungle, picked up from Barnil
  -- Stonepot and handed to Hemet Nesingwary beside him, opens five quests of the visit; the row
  -- below sent you to part 1 for it): it comes first in the stop, like a trainer on the way, with
  -- the arrow on the NPC: "Pegue Boas-vindas à selva com Barnil Stonepot" / "Começa uma corrente:
  -- abre 5 missões deste trecho". Only picking up or handing in (talking: a quest with things to
  -- do stays the row's choice), only CHAIN_NEAR yards from you, and only what the game gives now.
  local CHAIN_NEAR = 250
  local function NearYou(view, step)
    if not (step and step.x and step.y) then return false end
    local mapID = Api.GetPlayerMapID()
    if not mapID then return false end
    local px, py = Api.GetPlayerPosition(mapID)
    if not (px and py) then return false end
    local pNorth, pWest, pContinent = Api.MapToWorld(mapID, px, py)
    local north, west, continent = Api.MapToWorld(ns.StepMap(view, step), step.x / 100, step.y / 100)
    if not (pNorth and north) or pContinent ~= continent then return false end
    return (north - pNorth) ^ 2 + (west - pWest) ^ 2 <= CHAIN_NEAR * CHAIN_NEAR
  end
  local function HasObjectives(view, questID)
    for _, s in ipairs(view.steps) do
      if s.quest == questID and s.action == "complete" then return true end
    end
    return false
  end
  -- (for /gm debug and the tests: the chains this guide waits for, as text)
  function ns.ChainsDebug(state)
    local out = {}
    if not (state and state.guide and state.status) then return out end
    for _, chain in ipairs(Chains(state, state.guide)) do
      local t = chain.target
      local step = t.guide.steps[t.index]
      out[#out + 1] = ("%d<-%d x%d %s %s:%s %s"):format(chain.quest, t.quest, chain.count, t.guide.id,
        tostring(step and step.action), tostring(step and step.npc), tostring(step and NearYou(t.guide, step)))
    end
    return out
  end
  function ns.ChainOnTheWay(state)
    local guide = state.guide
    if not (guide and guide.steps and state.status and ns.charDB) or ns.charDB.chainReturn then return nil end
    if guide.kind ~= nil and guide.kind ~= "zone" then return nil end
    local level = Api.GetPlayerLevel() or 1
    for _, chain in ipairs(Chains(state, guide)) do
      local view, index = chain.target.guide, chain.target.index
      local step = view.steps[index]
      local quest = view.quests and view.quests[chain.target.quest]
      local talk = step and (step.action == "turnin" or (step.action == "accept" and not HasObjectives(view, chain.target.quest)))
      if talk and step.npc and not (quest and quest.minLevel and quest.minLevel > level) and NearYou(view, step) then
        local name = ns.NpcName(view, step.npc) or "?"
        local title = ns.QuestTitle(view, chain.target.quest) or "?"
        local text = step.action == "accept" and L.STOP_CHAIN_ACCEPT:format(title, name) or L.STOP_CHAIN_TURNIN:format(title, name)
        return {
          npc = step.npc, name = name, title = text, arrowLabel = text,
          detail = chain.count > 1 and L.STOP_CHAIN_OPENS:format(chain.count) or L.STOP_CHAIN_OPENS_ONE,
          mark = ns.ACTION_MARK and ns.ACTION_MARK[step.action], markColor = "quest",
          rowText = L.TRAINER_ROW_TRIP:format(name),
          mapID = ns.StepMap(view, step), x = step.x, y = step.y,
          step = { action = "trainer", npc = step.npc, map = ns.StepMap(view, step), x = step.x, y = step.y },
          chainQuest = chain.target.quest, chainAction = step.action,
        }
      end
    end
  end

  -- The row under the stop: during the trip, what you went for (the click goes back now); else the
  -- first chain the guide waits for from this stop on (not the one the stop already starts with).
  function ns.ChainCare(state)
    local guide, db = state.guide, ns.charDB
    if not (guide and db and guide.steps and state.status) then return nil end
    local trip = db.chainReturn
    if trip then
      local back = ns.GuideByID(trip.guide)
      return { kind = "chainTrip", mark = "list", label = L.CARE_CHAIN_LABEL, button = true,
        text = L.CARE_CHAIN_TRIP:format(back and ns.GuideTitle(back) or "?"),
        tip = { L.CARE_CHAIN_TRIP_TIP }, click = ns.ChainBack }
    end
    -- (none while you came from the mount's guide for one step: its row goes back, and another chain
    -- would only pull you away; 12/12/2026, the user in the Scholomance guide from the warlock's mount)
    if db.mountReturn then return nil end
    local here = state.trainer and state.trainer.chainQuest
    for _, chain in ipairs(Chains(state, guide)) do
      local target = chain.target
      if target.quest ~= here then
        local title = ns.QuestTitle(guide, chain.quest) or "?"
        local rootTitle = ns.QuestTitle(target.guide, target.quest) or "?"
        local opens = chain.count > 1 and L.CARE_CHAIN_OPENS:format(chain.count) or L.CARE_CHAIN_OPENS_ONE
        -- (a card with a chevron, UI.lua: 09/12/2026, nobody saw the row could be clicked)
        local more = (target.count or 1) - 1
        return { kind = "chain", mark = "bang", label = L.CARE_CHAIN_LABEL, button = true,
          text = more > 0 and L.CARE_CHAIN_GO_MORE:format(rootTitle, more, opens) or L.CARE_CHAIN_GO:format(rootTitle, opens),
          tip = { L.CARE_CHAIN_TIP_TITLE:format(title, rootTitle), L.CARE_CHAIN_TIP },
          click = function() Go(state, chain.quest, target) end }
      end
    end
  end
end

-- Stops whose every line waits for a chain you missed ("blocked": 22/11/2026, the user in
-- Stranglethorn part 5, 28 of 69 steps waiting for chains of parts 1 to 4): out of the stops
-- counted, and ‹ › goes past them (the row under the stop says which chain opens them). A stop
-- with something else keeps them as lines only when all its lines are such (UI.lua).
local function HiddenStops(stops, status, reason)
  local hidden, count = {}, 0
  for n, stop in ipairs(stops) do
    local all = true
    for i = stop.first, stop.last do
      if not (status[i] == SKIPPED and reason[i] == "blocked") then
        all = false
        break
      end
    end
    if all then
      hidden[n] = true
      count = count + 1
    end
  end
  -- (every stop waiting for a chain, as in a short visit whose quests open in an earlier one:
  -- none hidden, or the window would count "1 of 0" and "0 steps")
  if count == #stops then return {}, 0 end
  return hidden, count
end

-- A stop's number as the window shows it (the hidden ones not counted), and how many are shown.
function ns.StopNumber(state, number)
  local stops = state.stops or {}
  local hidden = state.hidden or {}
  local total, shown = 0, 0
  -- (the stop you are looking at counts even when hidden: a stop chosen by hand)
  for n = 1, #stops do
    if not hidden[n] or n == number then
      total = total + 1
      if number and n <= number then shown = total end
    end
  end
  return shown, total
end

-- The level 60 mount's guide and the dungeons on its way (10/12/2026, the user: "quando só falta
-- o Gládio Cruel, fala pro cara ir pro guia do Gládio Cruel, que aí ele já faz todas as missões de
-- lá"): at a step done inside a dungeon whose guide has that quest too, a row opens that guide, to
-- do its other quests on the same run; once the mount's quest is done there (its objectives, or
-- handed in), back to the mount's guide by itself (charDB.mountReturn). The row in the dungeon's
-- guide goes back now.
local MountReturned
do
  local function DungeonGuideFor(step)
    if not (step and step.dungeon and step.quest) then return nil end
    for _, g in ipairs(ns.GetGuideList("dungeon")) do
      if g.dungeon == step.dungeon and g.quests and g.quests[step.quest] then return g end
    end
  end
  local function Back()
    local trip = ns.charDB.mountReturn
    ns.ChooseGuide(trip.guide)
  end
  MountReturned = function()
    local trip = ns.charDB and ns.charDB.mountReturn
    if not trip then return end
    if IsCompleted(trip.quest) or (trip.action == "complete" and Api.IsQuestReady(trip.quest)) then
      ns.charDB.mountReturn = nil
      ns.charDB.chosenGuide = trip.guide
      DropCursor(trip.guide)
    end
  end
  function ns.MountCare(state)
    local guide, db = state.guide, ns.charDB
    if not (guide and db) then return nil end
    local trip = db.mountReturn
    if trip and guide.id ~= trip.guide then
      local back = ns.GuideByID(trip.guide)
      return { kind = "mountTrip", mark = "shield", label = L.CARE_MOUNT_LABEL, button = true,
        text = L.CARE_MOUNT_BACK:format(back and ns.GuideTitle(back) or "?"),
        tip = { L.CARE_MOUNT_BACK_TIP }, click = Back }
    end
    if not (guide.kind == "class" and guide.mount) then return nil end
    local step = state.step
    local dungeonGuide = DungeonGuideFor(step)
    if not dungeonGuide then return nil end
    local title = ns.GuideTitle(dungeonGuide)
    return { kind = "mountDungeon", mark = "dungeon", label = L.CARE_MOUNT_LABEL, button = true,
      text = L.CARE_MOUNT_DUNGEON:format(title), tip = { L.CARE_MOUNT_DUNGEON_TIP:format(title) },
      click = function()
        local from, quest, action = guide.id, step.quest, step.action
        ns.ChooseGuide(dungeonGuide.id)
        ns.charDB.mountReturn = { guide = from, quest = quest, action = action }
        ns.Refresh()
      end }
  end
end

local function RefreshNow()
  ChapterIDs()
  ChainReturned()
  MountReturned()
  if ns.RidingReturned then ns.RidingReturned() end
  local profession = ns.ActiveProfessionGuide and ns.ActiveProfessionGuide()
  if profession then return RefreshProfession(profession) end
  local guide, mapID = ns.SelectGuide()
  local state = { guide = guide, mapID = mapID, pending = {}, upcoming = {}, upcomingStops = {}, stops = {}, stopOf = {},
    done = 0, status = {}, reason = {} }
  if guide then
    state.pending, state.done, state.status, state.reason, state.fat = ns.GetGuideState(guide)
    RememberHomes(guide, state)
    RetakeFailed(guide, state.status)
    state.index, state.manual = ChooseIndex(guide, state.pending, state.status)
    -- (a dungeon's tour: a place right by you before the guide's first step still to do, which
    -- the window says it goes back to afterwards)
    if state.index and not state.manual and TourBefore(guide, state.pending, state.index) then
      state.tourBack = state.pending[1]
    end
    -- A step too early for you now waits while the visit has something else (earlyLater: that
    -- step; held: the visit's steps that wait).
    if state.index and not state.manual then
      local hold = EarlyHold(guide, state.index, state, Api.GetPlayerLevel() or 0)
      if hold then
        state.held = hold.steps
        if hold.next ~= state.index then state.earlyLater, state.index = state.index, hold.next end
        -- (the visit's "reach level N" before them: it is to do now, with what the hand-ins after
        -- it give, as Fat works it out when it is next)
        if hold.levelFirst then
          state.status[hold.next], state.reason[hold.next] = PENDING, nil
          local at = #state.pending + 1
          for k, p in ipairs(state.pending) do
            if p > hold.next then
              at = k
              break
            end
          end
          table.insert(state.pending, at, hold.next)
          if state.fat then state.fat.afterLevel = hold.after end
        end
      end
    end
    -- A trip to another zone waits while there is something to do here (tripLater: that step).
    if state.index and not state.manual then
      local here = DeferTrip(guide, state.index, state.pending, mapID, state.held)
      if here ~= state.index then state.tripLater, state.index = state.index, here end
    end
    -- Another objective of the same quest right by you, at a later stop: now, not on a trip back
    -- later (objectiveFirst: the step the guide would have shown).
    if state.index and not state.manual then
      local here = ObjectiveOnTheWay(guide, state.index, state.pending, mapID, state.held)
      if here ~= state.index then state.objectiveFirst, state.index = state.index, here end
    end
    -- A ready quest to hand in right by you: now, not on a trip back later (handInFirst: the step
    -- the guide would have shown).
    if state.index and not state.manual then
      local here, timedLater = HandInOnTheWay(guide, state.index, state.pending, state.status, mapID, state.held)
      if here ~= state.index then state.handInFirst, state.index = state.index, here end
      state.timedLater = timedLater
    end
    -- A line of this stop you picked (a click on it, ns.PickLine): the one to do now, with the arrow.
    if state.index then PickedLine(guide, state) end
    state.step = state.index and guide.steps[state.index]
    state.stepStatus = state.index and state.status[state.index]
    state.stepReason = state.index and state.reason[state.index]
    -- "Reach level N" with more than a few minutes of killing mobs to go: a choice between the
    -- better ways there (ns.LevelOptions: quests of your level in the route, a dungeon), unless
    -- you chose the mobs. Until you choose, the step has no place: no arrow, no trip, no
    -- hearthstone. (An extra: a failure here must not stop the guide.)
    local current = state.step
    if current and current.action == "level" and state.stepStatus == PENDING then
      -- (less what the hand-ins after it still give: Fat's afterLevel)
      state.levelNeed = math.max(0, ns.XPToLevel(current.level) - (state.fat and state.fat.afterLevel or 0))
      local mobs = ns.GrindMinutes(state.levelNeed, Api.GetPlayerLevel() or current.level)
      if mobs > LEVEL_GRIND_MINUTES and not (ns.charDB and ns.charDB.levelGrind == guide.id) then
        -- (kept like the suggestions below: 0.8 MB of garbage each update, while you kill mobs)
        local level, now, kept = Api.GetPlayerLevel() or 0, Api.GetTime(), optionsKept
        if kept.id ~= guide.id or kept.version ~= questsVersion or kept.level ~= level or kept.map ~= mapID
          or now - kept.at >= SUGGEST_EVERY then
          local ok, options = pcall(ns.LevelOptions, guide)
          if not ok then ns.NoteError("LevelOptions", options) end
          kept.list = ok and options or {}
          -- (none is asked again at the next update)
          -- (nor kept when you change zones: the ways count the trip from where you are)
          kept.id, kept.version, kept.level, kept.map = guide.id, questsVersion, level, mapID
          kept.at = #kept.list > 0 and now or -math.huge
        end
        if #kept.list > 0 then
          state.levelOptions, state.levelChoice = kept.list, true
          state.step = { action = "level", level = current.level, mob = current.mob, map = ns.StepMap(guide, current) }
        end
      end
    end
    -- A quest that starts from an item already in your bags: used anywhere, so the step has
    -- no place (no arrow, no trip); the button beside the window has the item.
    if current and current.action == "accept" and current.item and state.stepStatus == PENDING
      and Api.GetItemCount(current.item) > 0 then
      state.step = { action = "accept", quest = current.quest, item = current.item, map = ns.StepMap(guide, current) }
    end
    -- Objectives that come out of an item in your bags (ns.PackToOpen): done anywhere, so the
    -- step has no place either; the button beside the window opens the item.
    if current and current.action == "complete" and state.stepStatus == PENDING and ns.PackToOpen(guide, current) then
      state.step = { action = "complete", quest = current.quest, objectives = current.objectives,
        hint = current.hint, tips = current.tips, map = ns.StepMap(guide, current) }
    end
    -- Bought at the auction house (ns.MarketToBuy): the step is at the nearest auctioneer.
    if current and current.action == "complete" and state.stepStatus == PENDING and ns.MarketToBuy(guide, current, state.pickObj) then
      local auctioneer = NearestAuctioneer()
      state.step = { action = "complete", quest = current.quest, objectives = current.objectives,
        hint = current.hint, tips = current.tips, market = true,
        map = auctioneer and auctioneer.mapID or ns.StepMap(guide, current),
        x = auctioneer and auctioneer.x, y = auctioneer and auctioneer.y }
    end
    -- (the step the guide itself would show: in a dungeon tour, the nearest one)
    if state.manual then
      state.firstPending = NearestInTour(guide, state.pending)
    else
      state.firstPending = state.index or state.pending[1]
    end
    for _, p in ipairs(state.pending) do
      if not state.index or p > state.index then state.upcoming[#state.upcoming + 1] = p end
    end
    state.stops, state.stopOf = ns.GetStops(guide)
    state.stopIndex = state.index and state.stopOf[state.index]
    state.stop = state.stopIndex and state.stops[state.stopIndex]
    state.firstPendingStop = state.firstPending and state.stopOf[state.firstPending]
    -- (the stops that only wait for a chain you missed: not counted, ‹ › goes past them)
    state.hidden = HiddenStops(state.stops, state.status, state.reason)
    -- A quest of the stop that failed (an escort that died): abandon it and take it again
    -- (QuestCare.lua; the window says so first).
    state.failed = ns.FailedInStop and ns.FailedInStop(guide, state)
    if state.failed then failedSeen[state.failed.quest] = guide.id end
    local seen = {}
    for _, p in ipairs(state.pending) do
      local number = state.stopOf[p]
      if (not state.stopIndex or number > state.stopIndex) and not seen[number] then
        seen[number] = true
        state.upcomingStops[#state.upcomingStops + 1] = number
      end
    end
  end

  -- What the hearthstone is worth now: the guide's next hour (HearthKeep). The route and "use the
  -- stone to get back" below go by it.
  local keep, keepFor = HearthKeep(guide, state)
  if ns.SetHearthKeep then ns.SetHearthKeep(keep) end
  state.hearthKeep = keep

  -- The next step is in another zone (a guide picked by hand, or a dungeon/class guide that
  -- moves around): first get there. Not while inside an instance.
  local step = state.step
  state.inInstance = Api.IsInInstance()
  -- (inside a mountain with gates in two zones, near it: the way in, not a trip; Ways.lua)
  local byWay = guide and step and step.x and mapID and ns.NearWayTo
    and ns.NearWayTo(ns.StepMap(guide, step), step.x / 100, step.y / 100)
  if guide and step and step.x and mapID and not state.inInstance and not byWay
    and not ns.IsMapInside(mapID, ns.StepMap(guide, step)) then
    -- Flights, tram, boats, hearthstone, a capital's gate (Travel.lua); nil when walking is
    -- as good.
    local route = ns.PlanRoute and ns.PlanRoute(state)
    -- The step is one thing: the window always shows all of it, with the way there on top
    -- (13/12/2026, the user: after a /reload the window said only "Voe para Cratera Un'Goro",
    -- and the same stop with ‹ › and back showed its objectives, where the ghosts drop and the
    -- distiller's warning). Only another continent with no way the planner knows keeps the
    -- travel view (it says which continent).
    local otherContinent = ns.ContinentOf(mapID) ~= ns.ContinentOf(ns.StepMap(guide, step))
    if state.manual or route or (not otherContinent and not NearStep(guide, step, mapID)) then
      -- A stop you went to look at (‹ ›, the list): the window shows it as it is, with the
      -- way there (flights, tram, boat) on top, and the arrow follows that way. On a flight too:
      -- the stop it takes you to, with "Flying" on top (14/11/2026, the user: after a /reload in
      -- the air the window said only "Flying", and the same stop picked with ‹ › showed its quests).
      state.route = route
      state.routeHint = route ~= nil
    elseif not NearStep(guide, step, mapID) then
      state.travel = true
    end
  end

  -- A far step in this zone (or one you walk to from the next zone): a flight across, the
  -- hearthstone or dying by a graveyard near it may beat the long walk (Travel.lua; nil when
  -- it saves less than a fifth). The stop shows as it is, with the way on top, like a stop
  -- you picked in another zone. Not for the "reach level" choice, which has no place yet.
  -- On a flight: "In flight" on top and no arrow (the planner's way did that already; a guide's
  -- own "Fly to X" kept the arrow on the flight master you left).
  if guide and step and step.x and mapID and not state.inInstance and not state.travel and not state.routeHint
    and not state.levelChoice and ns.PlanRoute then
    local yards = StepYards(guide, step, mapID)
    -- (or on the other side of the water from an island, however close: by boat, Travel.lua)
    local px, py = Api.GetPlayerPosition(mapID)
    local apart = px and ns.IslandApart and ns.IslandApart(mapID, px, py, ns.StepMap(guide, step), step.x / 100, step.y / 100)
    if (yards and yards > FAR_STEP_YARDS and not byWay) or Api.IsOnTaxi() or apart then
      local route = ns.PlanRoute(state)
      if route then state.route, state.routeHint = route, true end
    end
  end

  -- The plan's own travel steps say these things themselves: the guide's hints would repeat
  -- them (a flight path to learn at this stop) or go against them (another inn for your home,
  -- the stone used before the plan's hearth step).
  local planFlight, planHome, planHearth = false, false, false
  if guide then
    for _, s in ipairs(guide.steps) do
      if s.action == "sethearth" or s.action == "hearth" then planHome = true end
    end
    for _, p in ipairs(state.pending) do
      if guide.steps[p].action == "hearth" then planHearth = true end
    end
    if state.stop then
      for i = state.stop.first, state.stop.last do
        if guide.steps[i].action == "fp" then planFlight = true end
      end
    end
  end

  -- A flight master near this stop whose flight path you don't have: pick it up while here.
  if step and step.x and not state.travel and not state.inInstance and ns.FlightToLearn and not planFlight then
    state.flight = ns.FlightToLearn(ns.StepMap(guide, step), step.x, step.y)
  end

  -- The hearthstone: use it to get back to this step when that beats walking; or, at an inn
  -- the guide brings you back to later, make it your home (Travel.lua).
  if step and step.x and not state.travel and not state.routeHint and not state.inInstance and ns.HearthBack then
    local map = ns.StepMap(guide, step)
    if not planHearth then
      local saves, place
      state.hearth, saves, place = ns.HearthBack(map, step.x, step.y)
      -- The stone would save some now, but a longer walk back to the same inn later in the guide,
      -- within its cooldown, saves more: kept for that one (the window says so).
      if not state.hearth and saves and saves >= HEARTH_SAVES_TO_SAY and keepFor then
        state.hearthLater = { place = place }
      end
    end
    if not state.hearth and not planHome then
      local after = state.stop and state.stop.last or state.index
      local ahead = {}
      for _, p in ipairs(state.pending) do
        local later = guide.steps[p]
        if p > after and later.x then
          ahead[#ahead + 1] = { mapID = ns.StepMap(guide, later), x = later.x, y = later.y }
          if #ahead >= HOME_LOOKAHEAD then break end
        end
      end
      state.home = ns.InnToBind(map, step.x, step.y, ahead)
    end
  end

  -- Where the objectives left at this stop are: marked on the maps, and the arrow takes
  -- you to the nearest one.
  if guide and state.stop and not state.travel and not state.inInstance then
    state.places, state.gameMarks = StopPlaces(guide, state)
  end
  -- In the stop, the line to do now is the one nearest to you (OrderInStop).
  if guide and state.stop then OrderInStop(guide, state) end

  -- Something new to learn at your class trainer (Trainer.lua): the trip you asked for, or a
  -- trainer close to this stop. It comes first; the doors are the trainer's then.
  if guide and step and not state.inInstance and ns.TrainerTrip then
    -- (or a vendor who repairs you asked to go to, Vendor.lua; or one of the "Onde fica" filter of
    -- the Guides tab, Where.lua: a mailbox, the bank... The professions are a guide of their own
    -- since 21/11/2026, ProfGuide.lua: nothing of them here.)
    local trip = ns.TrainerTrip() or (ns.VendorTrip and ns.VendorTrip()) or (ns.WhereTrip and ns.WhereTrip())
    if trip then
      -- The guide's own way and hints wait: the way to the trainer instead.
      state.trainer, state.trainerTrip = trip, true
      state.travel, state.flight, state.hearth, state.home = nil, nil, nil, nil
      state.route = ns.PlanRoute and ns.PlanRoute(state)
      state.routeHint = state.route ~= nil or nil
      if trip.places then state.places = trip.places end -- the route's next spots, on the maps
    elseif step.x and not state.travel and not state.routeHint then
      state.trainer = ns.TrainerOnTheWay(ns.StepMap(guide, step), step.x, step.y)
        -- (or a vendor who repairs, with your gear worn or your bags full: Vendor.lua)
        or (ns.VendorOnTheWay and ns.VendorOnTheWay(ns.StepMap(guide, step), step.x, step.y))
    end
  end

  -- A chain you missed that starts right by you, by a word with an NPC: first in the stop, with the
  -- arrow on the NPC (ns.ChainOnTheWay above); the way to a far stop waits for it.
  if guide and not state.trainer and not state.travel and not state.inInstance and ns.ChainOnTheWay then
    local ok, chain = pcall(ns.ChainOnTheWay, state)
    if not ok then
      ns.NoteError("ChainOnTheWay", chain)
    elseif chain then
      state.trainer = chain
      state.route, state.routeHint = nil, nil
    end
  end

  -- Walls in the way: the door into the target, or the way out of where you are (Passages.lua).
  if guide and step and not state.travel and not state.routeHint and not state.inInstance and ns.PassageFor then
    state.passage = ns.PassageFor(state.trainer and { guide = guide, step = state.trainer.step } or state)
  end
  -- Something to do before the stop's own lines (they are not the current line then).
  state.detour = (state.hearth or state.routeHint or state.passage or state.trainer or state.failed) and true or nil

  -- Dungeons and class quests worth doing now, shown under a zone guide. Worked out again when a
  -- quest is taken, handed in or dropped, your level changes or SUGGEST_EVERY seconds went by:
  -- they look at every step of the dungeon and class guides near your level (2 ms of each
  -- update, also of those that only follow you walking, 17/11/2026).
  if guide and guide.kind == "zone" and ns.GetSetting("showSuggestions") then
    local level, now = Api.GetPlayerLevel() or 0, Api.GetTime()
    local kept = suggestionsKept
    if kept.version ~= questsVersion or kept.level ~= level or now - kept.at >= SUGGEST_EVERY then
      kept.list, kept.version, kept.level, kept.at = ns.GetSuggestions(), questsVersion, level, now
    end
    state.suggestions = kept.list
  end

  -- A finished zone segment: where to go next. It looks at every zone guide and the travel to the
  -- ones of your level (4 MB of garbage and tens of ms each update, 23/11/2026, with a finished
  -- dungeon guide picked): kept like the suggestions, until a quest is taken, handed in or dropped,
  -- your level or the guide changes, or SUGGEST_EVERY seconds went by.
  if guide and (guide.kind == "zone" or guide.kind == "dungeon") and not state.step then
    local level, now = Api.GetPlayerLevel() or 0, Api.GetTime()
    local dungeons = ns.GetSetting("routeDungeons") and true or false
    local kept = nextKept
    if kept.id ~= guide.id or kept.version ~= questsVersion or kept.level ~= level
      or kept.dungeons ~= dungeons or now - kept.at >= SUGGEST_EVERY then
      kept.guide = ns.NextInRoute(guide)
      kept.id, kept.version, kept.level, kept.dungeons, kept.at = guide.id, questsVersion, level, dungeons, now
    end
    state.nextGuide = kept.guide
    -- The route doesn't send you to dungeons (05/12/2026, the user: "só como possibilidade de
    -- seleção"): a finished zone guide offers the dungeon of your level beside the next segment.
    if guide.kind == "zone" then
      for _, suggestion in ipairs(state.suggestions or {}) do
        if suggestion.kind == "dungeon" then state.nextDungeon = suggestion.guide break end
      end
    end
  end
  -- A finished class guide: the dungeon guide with the most of your class's quests still to do
  -- (10/12/2026, the user at 60 with "Missões de Bruxa concluído!": the dreadsteed's chain goes
  -- through four dungeons and is in the Dire Maul guide, and the class guide said nothing of it).
  if guide and guide.kind == "class" and not state.step then
    local level, now = Api.GetPlayerLevel() or 0, Api.GetTime()
    local kept = classKept
    if kept.id ~= guide.id or kept.version ~= questsVersion or kept.level ~= level or now - kept.at >= SUGGEST_EVERY then
      kept.guide, kept.count = nil, 0
      -- (the mount's own guide first, while its quest isn't done and you are near its level)
      for _, other in ipairs(ns.GetGuideList("class")) do
        local last = other.mount or other.armor
        if last and other.id ~= guide.id and not IsCompleted(last) and level >= (other.minLevel or 0) - SUGGEST_LEVELS_ABOVE then
          -- (counted in stops, as its window counts them)
          local done, total = ns.GetGuideProgress(other)
          kept.guide, kept.count = other, total - done
          break
        end
      end
      for _, dungeon in ipairs(kept.guide and {} or ns.GetGuideList("dungeon")) do
        -- (a guide with one of them to do now; counted, all the ones still to do there)
        local view = Prepare(dungeon)
        local pending, _, status, reason = ns.GetGuideState(view)
        local now, quests, count = false, {}, 0
        for _, index in ipairs(pending) do
          local quest = view.steps[index].quest and view.quests[view.steps[index].quest]
          if quest and quest.classes and (quest.minLevel or quest.level or 0) <= level + SUGGEST_LEVELS_ABOVE then now = true end
        end
        for index, step in ipairs(view.steps) do
          local quest = step.quest and view.quests[step.quest]
          if now and quest and quest.classes and not quests[step.quest] and status[index] ~= DONE
            and reason[index] ~= "exclusive" and reason[index] ~= "rival" then
            quests[step.quest] = true
            count = count + 1
          end
        end
        if count > kept.count then kept.guide, kept.count = dungeon, count end
      end
      kept.id, kept.version, kept.level, kept.at = guide.id, questsVersion, level, now
    end
    state.nextDungeon, state.classDungeonCount = kept.guide, kept.count
  end

  -- The quest log's care (QuestCare.lua): a failed quest to abandon, the log almost full, a quest
  -- to share with the party. Rows under the stop; an extra, so a failure here must not stop the guide.
  if ns.QuestCare then
    local ok, care = pcall(ns.QuestCare, state)
    if ok then state.care = care else ns.NoteError("QuestCare", care) end
  end
  -- A quest chain you missed: where it starts, and back after it (ns.ChainCare above).
  do
    local ok, row = pcall(ns.ChainCare, state)
    if not ok then
      ns.NoteError("ChainCare", row)
    elseif row then
      state.care = state.care or {}
      table.insert(state.care, 1, row)
    end
  end
  -- The level 60 mount's guide and its dungeons (ns.MountCare above).
  do
    local ok, row = pcall(ns.MountCare, state)
    if not ok then
      ns.NoteError("MountCare", row)
    elseif row then
      state.care = state.care or {}
      table.insert(state.care, 1, row)
    end
  end
  -- Learning to ride at 40, once you have the gold (Riding.lua): after the missed chain.
  if ns.RidingCare then
    local ok, row = pcall(ns.RidingCare, state)
    if not ok then
      ns.NoteError("RidingCare", row)
    elseif row then
      state.care = state.care or {}
      table.insert(state.care, (state.care[1] and state.care[1].kind and state.care[1].kind:find("^chain")) and 2 or 1, row)
    end
  end
  -- guide.me can't tell your spec for the item score: a line to pick it (Gear.lua), the last one.
  if ns.GearSpecCare then
    local ok, row = pcall(ns.GearSpecCare)
    if not ok then
      ns.NoteError("GearSpecCare", row)
    elseif row then
      state.care = state.care or {}
      state.care[#state.care + 1] = row
    end
  end

  state.log = ns.QuestLogState(state) -- what this update saw (the watch below compares)
  -- (and its cheap number: the quest log's noisy events update only when it moves, below)
  state.logSignature = ns.QuestLogSignature and ns.QuestLogSignature(state)
  -- Where you were (world yards): the watch below updates again once you are elsewhere.
  if ns.PlayerWorldNow then state.atNorth, state.atWest, state.atContinent = ns.PlayerWorldNow() end
  PreloadQuestNames(state)
  ns.current = state

  ns.NotifyGuideUpdate()
end

-- An error in an update leaves the window on the last state that worked (picking a guide
-- seems to do nothing): it is kept in GuideMeDB.errors, to be read outside the game, and
-- still goes to the game's error handler.
function ns.Refresh()
  local ok, err = xpcall(RefreshNow, function(message)
    return tostring(message) .. "\n" .. (debugstack and debugstack(2) or "")
  end)
  if not ok then
    ns.NoteError("Refresh", err)
    local handler = geterrorhandler and geterrorhandler()
    if handler then handler(err) end
  end
end

ns.OnSettingChanged(function(key)
  if ns.ARROW_SIZE_KEYS[key] then return end -- only the arrow's look
  ns.Refresh()
end)

-- Skips the quest of the current step (all of its steps) for this character.
function ns.SkipCurrentQuest()
  local state = ns.current
  if not (state.guide and state.step) then return end
  -- "Reach level N": go on without it (kept as "level:<guide>").
  if state.step.action == "level" then
    ns.charDB.skippedQuests["level:" .. state.guide.id] = true
    ns.Refresh()
    return
  end
  -- A travel step (you went another way), or a reputation step: kept as "travel:<guide>:<step>".
  if (ns.IsTravelStep and ns.IsTravelStep(state.step)) or state.step.action == "rep" then
    ns.charDB.skippedQuests[ns.TravelSkipKey(state.guide, state.step)] = true
    ns.Refresh()
    return
  end
  if not state.step.quest then return end
  ns.charDB.skippedQuests[state.step.quest] = true
  ns.Refresh()
end

-- Brings back the quest of the step shown, after skipping it (by accident, or you changed
-- your mind). The guide shows its steps again, from the first one still to do.
function ns.UnskipCurrentQuest()
  local state = ns.current
  if not (state.guide and state.step) then return end
  if state.step.action == "level" then
    ns.charDB.skippedQuests["level:" .. state.guide.id] = nil
    ns.ResetCursor()
    return
  end
  if (ns.IsTravelStep and ns.IsTravelStep(state.step)) or state.step.action == "rep" then
    ns.charDB.skippedQuests[ns.TravelSkipKey(state.guide, state.step)] = nil
    ns.ResetCursor()
    return
  end
  local questID = state.step.quest
  if not questID then return end
  -- (skipped by its own menu, a right click on its line: the button undoes that too)
  if ns.GetStepMark(state.guide, state.step) == "skip" then ns.SetStepMark(state.guide, state.step, nil) end
  ns.charDB.skippedQuests[questID] = nil
  -- Also when the guide skipped it because the NPC didn't offer it: try again.
  if ns.charDB.notOffered then ns.charDB.notOffered[questID] = nil end
  if ns.db.learnedPre then ns.db.learnedPre[questID] = nil end
  ns.ResetCursor()
end

function ns.ResetSkippedQuests()
  wipe(ns.charDB.skippedQuests)
  ns.charDB.stepMarks = nil
  ns.Print(L.GUIDE_RESET)
  ns.Refresh()
end

-- Events ----------------------------------------------------------------------

local updateScheduled = false
local updateToken = 0

local function ScheduleUpdate(delay)
  if updateScheduled then return end
  updateScheduled = true
  updateToken = updateToken + 1
  local token = updateToken
  Api.After(delay, function()
    if not updateScheduled or token ~= updateToken then return end -- already run by FlushUpdate
    updateScheduled = false
    ns.Refresh()
  end)
end

-- Runs a scheduled update now. A quest dialog that opens right after a turn-in (the next
-- quest of the chain, the NPC's list again) needs the guide as it is after that turn-in,
-- not as it was a moment before (AutoQuest.lua).
function ns.FlushUpdate()
  if not updateScheduled then return end
  updateScheduled = false
  ns.Refresh()
end

-- An update in a moment, for something the guide's own events don't hear (Vendor.lua: your
-- gear wearing out, your bags filling up).
function ns.RefreshSoon()
  ScheduleUpdate(0.3)
end

-- The quest log as an update saw it: [questID] = "r" when ready, then each objective's
-- count ("f" when finished), for the quests in the log and those of the stop shown (a
-- quest under a collapsed header isn't listed).
function ns.QuestLogState(state)
  local log = {}
  local function Add(questID)
    -- ("reach level N" has no quest)
    if not questID or log[questID] or not Api.IsOnQuest(questID) then return end
    local parts = { Api.IsQuestReady(questID) and "r" or nil }
    for _, objective in ipairs(Api.GetQuestObjectives(questID) or {}) do
      parts[#parts + 1] = tostring(objective.numFulfilled or 0) .. (objective.finished and "f" or "")
    end
    log[questID] = table.concat(parts, " ")
  end
  for _, quest in ipairs((Api.GetQuestLogQuests())) do Add(quest.questID) end
  local stop, guide = state and state.stop, state and state.guide
  if stop and guide then
    for i = stop.first, stop.last do Add(guide.steps[i].quest) end
  end
  return log
end

-- A number that changes when anything QuestLogState reads changes: the watch below compares it
-- first and builds the strings only then (they were most of the garbage while standing still).
local function LogSignature(state)
  local sum, count = 0, 0
  -- (the objectives only for the stop's quests: reading them for the whole log, every two
  -- seconds, was most of the garbage; the rest of the log counts by "ready" alone)
  local function Add(questID, withObjectives)
    if not questID or not Api.IsOnQuest(questID) then return end
    count = count + 1
    -- (ready, or failed: an escort that died changes the stop too)
    local mix = questID * (Api.IsQuestReady(questID) and 7 or (Api.IsQuestFailed and Api.IsQuestFailed(questID)) and 11 or 3)
    local objectives = withObjectives and Api.GetQuestObjectives(questID)
    if objectives then
      for i = 1, #objectives do
        local objective = objectives[i]
        mix = mix + (objective.numFulfilled or 0) * (i * 131 + 17) + (objective.finished and i * 977 or 0)
      end
    end
    sum = (sum + mix * (count % 97 + 1)) % 2147483647
  end
  local quests = Api.GetQuestLogQuests()
  for i = 1, #quests do Add(quests[i].questID, false) end
  local stop, guide = state and state.stop, state and state.guide
  if stop and guide then
    for i = stop.first, stop.last do Add(guide.steps[i].quest, true) end
  end
  return sum * 1000 + count
end
ns.QuestLogSignature = LogSignature

-- The quests whose state differs between two QuestLogState results, as "562: 9 10f -> r 9 10f".
local function LogChanges(before, now)
  local changes = {}
  for questID, text in pairs(now) do
    if before[questID] ~= text then
      changes[#changes + 1] = ("%d: %s -> %s"):format(questID, before[questID] or "-", text)
    end
  end
  for questID, text in pairs(before) do
    if now[questID] == nil then changes[#changes + 1] = ("%d: %s -> -"):format(questID, text) end
  end
  table.sort(changes)
  return changes
end

-- A change the game made without an event saying so (seen on Forever: the tracker said
-- "Ready for turn-in" while no quest event came).
-- Noted in GuideMeDB.missedUpdates with the last event seen, to find out which event the
-- game sends then.
local MISSED_LOG_SIZE = 30
local lastEvent, lastEventTime = nil, nil
local function NoteMissed(changes)
  if not ns.db then return end
  ns.db.missedUpdates = ns.db.missedUpdates or {}
  local log = ns.db.missedUpdates
  local ago = lastEventTime and ("%.1fs"):format(Api.GetTime() - lastEventTime) or "?"
  log[#log + 1] = ("%s %s (last event %s, %s ago)"):format(date("%Y-%m-%d %H:%M:%S"),
    table.concat(changes, ", "), tostring(lastEvent), ago)
  while #log > MISSED_LOG_SIZE do table.remove(log, 1) end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
frame:RegisterEvent("QUEST_ACCEPTED")
frame:RegisterEvent("QUEST_TURNED_IN")
frame:RegisterEvent("QUEST_LOG_UPDATE")
frame:RegisterEvent("PLAYER_LEVEL_UP")
pcall(frame.RegisterEvent, frame, "HEARTHSTONE_BOUND") -- a new home: the hint goes away
pcall(frame.RegisterEvent, frame, "QUEST_POI_UPDATE") -- the game's quest marks moved (StopPlaces)
-- Other ways the game says a quest moved on (a kill, ready to turn in, gone from the log).
pcall(frame.RegisterEvent, frame, "UNIT_QUEST_LOG_CHANGED")
pcall(frame.RegisterEvent, frame, "QUEST_WATCH_UPDATE")
pcall(frame.RegisterEvent, frame, "QUEST_REMOVED")
-- Bags: a quest that starts from an item shows once the item is there, and a library book is
-- picked up once it is (only for a guide that has such a step).
pcall(frame.RegisterEvent, frame, "BAG_UPDATE_DELAYED")
pcall(frame.RegisterEvent, frame, "SKILL_LINES_CHANGED") -- a profession learned or dropped (Prepare)

-- True when the guide has a step that starts a quest from an item, or a library book (worked
-- out once).
local function HasItemStarts(guide)
  if not guide then return false end
  local has = rawget(guide, "hasItemStarts")
  if has == nil then
    has = false
    for _, step in ipairs(guide.steps) do
      -- (a purchase is done when the items are in your bags; a quest offered only with an item;
      -- an item to click on an object: where it drops, until you have them all)
      local quest = step.quest and guide.quests[step.quest]
      if step.item or ns.BookQuest(guide, step) or (quest and quest.needItem) then
        has = true
        break
      end
      for _, place in pairs(quest and quest.where or {}) do
        if place.kind == "use" or place.parts or place.pack then has = true end
      end
      if has then break end
    end
    rawset(guide, "hasItemStarts", has)
  end
  return has
end

-- The events that come often without anything for the guide (ScheduleCheck).
local NOISY = { QUEST_LOG_UPDATE = true, UNIT_QUEST_LOG_CHANGED = true, QUEST_WATCH_UPDATE = true }
local checkScheduled = false
local function ScheduleCheck()
  if checkScheduled or updateScheduled then return end
  checkScheduled = true
  Api.After(0.3, function()
    checkScheduled = false
    if updateScheduled then return end
    local state = ns.current
    if state and state.logSignature and ns.QuestLogSignature(state) == state.logSignature then return end
    ns.Refresh()
  end)
end

frame:SetScript("OnEvent", function(_, event, arg1)
  if event == "UNIT_QUEST_LOG_CHANGED" and arg1 ~= "player" then return end
  -- (a profession learned or dropped: the views again, with or without its steps)
  if event == "SKILL_LINES_CHANGED" and not ProfessionsChanged() then return end
  if event == "BAG_UPDATE_DELAYED" and not HasItemStarts(ns.current and ns.current.guide) then return end
  lastEvent, lastEventTime = event, Api.GetTime()
  if event == "QUEST_ACCEPTED" or event == "QUEST_TURNED_IN" or event == "QUEST_REMOVED" then
    questsVersion = questsVersion + 1
  end
  if event == "QUEST_TURNED_IN" then
    turnedInThisSession[arg1] = true
    if arg1 and ns.charDB and IsRepeatable(arg1) then
      ns.charDB.repeatablesDone = ns.charDB.repeatablesDone or {}
      ns.charDB.repeatablesDone[arg1] = true
    end
  end
  -- The quest log's noisy events (several a second in a fight, looting, a party member's
  -- quests): only when the log moved. Each update makes a few hundred KB of garbage, and these
  -- events alone took the addon to 88 MB in the game (10/12/2026).
  if NOISY[event] then
    ScheduleCheck()
    return
  end
  -- After login the quest log takes a moment to fill in.
  ScheduleUpdate(event == "PLAYER_ENTERING_WORLD" and 3 or 0.3)
end)

-- A quest title asked for ahead (PreloadQuestNames) came: kept (ns.GameQuestName), and the
-- window updated when the quest is in the stop shown.
local questData = CreateFrame("Frame")
pcall(questData.RegisterEvent, questData, "QUEST_DATA_LOAD_RESULT")
questData:SetScript("OnEvent", function(_, _, questID, success)
  if not (success and Api.IsQuestAsked(questID)) then return end
  ns.GameQuestName(questID)
  local state = ns.current
  local stop, guide = state and state.stop, state and state.guide
  if not (stop and guide and stop.first) then return end
  for i = stop.first, stop.last or stop.first do
    if guide.steps[i].quest == questID then
      ScheduleUpdate(0.3)
      return
    end
  end
end)

-- Once a second, the quest log is compared with what the last update saw: a change no event
-- announced still reaches the window, the arrow and the maps.
local WATCH_EVERY = 2 -- (each look reads the quest log anew: some garbage)
-- What the guide shows depends on where you are: "use the stone" (and the way there), a ready
-- hand-in on the way, a far step's flight or walk, the nearest line of a stop. A jump (the stone,
-- a teleport, a portal, being revived or summoned) or a walk of this much updates it (14/11/2026,
-- the user: after the stone to Nijel's Point the window still said to use it; nothing the guide
-- hears comes when you hearth within the zone you are in). Not on a flight (the take-off and the
-- landing do: Travel.lua).
local MOVE_UPDATE_YARDS = 80
local GOTO_REACHED_YARDS = 30 -- the plan's "go to" step is done this close to its spot
local ARRIVED_YARDS = 80 -- a flight or the stone has brought you this close to where it goes

-- True when you are where the plan's flight or hearthstone step takes you.
local function ArrivedFor(step)
  if not ns.TravelArrival then return false end
  local north, west, continent = ns.TravelArrival(step)
  if not north then return false end
  local mapID = Api.GetPlayerMapID()
  if not mapID then return false end
  local px, py = Api.GetPlayerPosition(mapID)
  if not px then return false end
  local pNorth, pWest, pContinent = Api.MapToWorld(mapID, px, py)
  if not pNorth or pContinent ~= continent then return false end
  return (north - pNorth) ^ 2 + (west - pWest) ^ 2 <= ARRIVED_YARDS ^ 2
end

-- The plan's flight or hearthstone step: done once you are where it takes you (kept too: you
-- walk away from the flight master you landed at). Not on the taxi (passing over it). Checked
-- by the watch below and right after landing (Travel.lua). True when it was done now.
function ns.CheckTravelArrival()
  local state = ns.current
  local step = state and state.step
  if not (step and (step.action == "fly" or step.action == "hearth") and state.stepStatus == PENDING
    and state.index and ns.charDB) or Api.IsOnTaxi() or not ArrivedFor(step) then
    return false
  end
  ns.charDB.travelReached = ns.charDB.travelReached or {}
  ns.charDB.travelReached[ns.TravelReachedKey(state.guide, step, state.index)] = true
  ns.Refresh()
  return true
end

local watchElapsed = 0
frame:SetScript("OnUpdate", function(_, elapsed)
  watchElapsed = watchElapsed + elapsed
  if watchElapsed < WATCH_EVERY then return end
  watchElapsed = 0
  local state = ns.current
  if updateScheduled or not (state and state.log) then return end
  -- The plan's "go to" step: done once you get there (kept: charDB.travelReached).
  local step = state.step
  if step and step.action == "goto" and step.x and state.stepStatus == PENDING and ns.charDB then
    local mapID = Api.GetPlayerMapID()
    local yards = mapID and StepYards(state.guide, step, mapID)
    if yards and yards <= GOTO_REACHED_YARDS then
      ns.charDB.travelReached = ns.charDB.travelReached or {}
      ns.charDB.travelReached[ns.TravelReachedKey(state.guide, step)] = true
      ns.Refresh()
      return
    end
  end
  if ns.CheckTravelArrival() then return end
  if ns.PlayerWorldNow and not Api.IsOnTaxi() then
    local north, west, continent = ns.PlayerWorldNow()
    if north and (not state.atNorth or continent ~= state.atContinent
      or (north - state.atNorth) ^ 2 + (west - state.atWest) ^ 2 >= MOVE_UPDATE_YARDS ^ 2) then
      ns.Refresh()
      return
    end
  end
  local signature = LogSignature(state)
  if signature == state.logSignature then return end
  local now = ns.QuestLogState(state)
  local changes = LogChanges(state.log, now)
  state.logSignature = signature
  if #changes == 0 then return end
  state.log = now -- noted once, even if the update below fails
  NoteMissed(changes)
  ns.Refresh()
end)
