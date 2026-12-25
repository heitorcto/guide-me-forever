-- guide.me: ways in and out. A straight line to the target is wrong when it is behind a
-- wall: out of Ironforge you go through its gate, into a cave or a building through its
-- door. The data has none of this, so:
--   * Gates of the capitals come built in (placed by the guards at the gates in the data:
--     Ironforge's at 53,35 in Dun Morogh, Stormwind's at 32,50 in Elwynn), and every time
--     you walk out of or into a capital the real spot is learned (GuideMeDB.passages.gates).
--     The travel planner (Travel.lua) goes through them.
--   * Doors are learned as you play: when you walk from outdoors to indoors, that spot is a
--     door (GuideMeDB.passages.doors). Whether a target is inside is learned where it
--     happens: talking to an NPC or an object, or an objective moving on. Indoors, the door
--     you came in by is kept for it (GuideMeDB.passages.targets); outdoors, it is marked as
--     outside, which also undoes a wrong door. From then on (all your characters), the
--     guide sends you to that door first, and says the place is inside; from inside, back
--     out the same way when the next target is outdoors.
--   * Floors (Heights.lua): a target close by on another floor gets "It's on the floor above: go
--     up the stairs" instead of a door, when the door you came in by isn't the way up (13/11/2026,
--     Booty Bay: the inn's door below, Fleet Master Seahorn on the balcony up the steps). With the
--     game's height (UnitPosition), doors and the targets you talk to keep their height, and the
--     stairs are learned as you walk them (GuideMeDB.passages.stairs).

local _, ns = ...
local L, Api = ns.L, ns.Api

local TICK = 0.5
local WALK_STEP = 40 -- yards between two looks: more than that is a flight, a hearth, a portal
local SAME_PASSAGE = 30 -- yards: a passage this close to a known one is the same one
local DOOR_REACH = 300 -- yards: farther than this from the door you came in by, it isn't the way
local FAR_FROM_DOOR = 150 -- yards: a target this far from the door you came in by is not in there
local VIA_DOOR = 60 -- yards: a door this near the step's way in (its `via`) is that way in
local AT_TARGET = 35 -- yards: indoors this near the target, you are where it is (never "go out")
-- yards: "go out" only this near the door you came in by. Farther in, you are deep in a big place
-- (a cave like the Shadow Hold in Jaedenar runs hundreds of yards), and a target away from the door
-- may well be in there too: better the arrow straight to it than out of a cave you need to be in.
-- It also drops a door learned somewhere else (an "Exit" 1,229 yards away, 10/12/2026).
local LEAVE_REACH = 100
-- yards: walking out this near the door you came in by is going out by it. Farther from it, the game
-- took you as outdoors inside the same place (big caves have parts flagged as outdoors): you are
-- still in, and the next "indoors" is no door.
local EXIT_NEAR = 40
local OUTSIDE = 0 -- targets[key] for a target reached outdoors
local RULES = 2 -- how targets are learned (Store drops the ones learned by an older rule)
local MAX_DOORS = 3000
local MAX_STAIRS = 2000
local CLIMB_STEP = 6 -- yards per look at most while on stairs (walking is about 3.5)
local STAIRS_NEAR = 50 -- yards: stairs this close to you and to the target can be the way

-- The capitals (UiMap) and their built-in gates: the spot inside the city map and the spot
-- outside, on the zone map (x, y in percent). The Horde's: Orgrimmar's gate by the
-- grunt inside it and the camp outside it in Durotar; Thunder Bluff's south lift by the Mesa
-- Elevator, top and bottom; the Undercity's way out by the Ruins of Lordaeron in Tirisfal,
-- where the inside spot is a guess. Walking through them puts the real spots in their place.
local CAPITALS = {
  [1454] = { -- Orgrimmar: the main gate, to Durotar
    { inside = { mapID = 1454, x = 49.9, y = 94.5 }, outside = { mapID = 1411, x = 45.6, y = 12.1 } },
  },
  [1456] = { -- Thunder Bluff: the south lift, to Mulgore
    { inside = { mapID = 1456, x = 31.5, y = 64.3 }, outside = { mapID = 1412, x = 37.3, y = 38.6 } },
  },
  [1458] = { -- Undercity: up through the Ruins of Lordaeron, to Tirisfal Glades
    { inside = { mapID = 1458, x = 66.0, y = 4.0 }, outside = { mapID = 1420, x = 61.8, y = 66.0 } },
  },
  [1455] = { -- Ironforge: the Gates of Ironforge, to Dun Morogh
    { inside = { mapID = 1455, x = 17.0, y = 84.0 }, outside = { mapID = 1426, x = 53.2, y = 35.3 } },
  },
  [1453] = { -- Stormwind: the main gate, to Elwynn Forest
    { inside = { mapID = 1453, x = 73.5, y = 91.0 }, outside = { mapID = 1429, x = 32.1, y = 49.9 } },
  },
  [1457] = { -- Darnassus: the road to Teldrassil
    { inside = { mapID = 1457, x = 62.5, y = 41.0 }, outside = { mapID = 1438, x = 36.3, y = 54.5 } },
  },
}
ns.CAPITAL_MAPS = {}
for capital in pairs(CAPITALS) do ns.CAPITAL_MAPS[#ns.CAPITAL_MAPS + 1] = capital end
table.sort(ns.CAPITAL_MAPS)

local function Store()
  ns.db.passages = ns.db.passages or {}
  local store = ns.db.passages
  store.gates = store.gates or {} -- [capital] = { { inside, outside }, ... }
  store.doors = store.doors or {} -- { { mapID, ox, oy, ix, iy }, ... } (outside and inside spots)
  -- Rule 1 (older versions) put a target indoors when you were indoors up to 100 yards from
  -- it: an NPC standing outside a house you had just left was sent behind its door, and the
  -- arrow kept you going back to that door. Nothing learned that way can be trusted.
  if store.rules ~= RULES then
    store.targets = {}
    store.rules = RULES
  end
  store.targets = store.targets or {} -- [target key] = door index, or OUTSIDE
  store.stairs = store.stairs or {} -- { { mapID, lx, ly, lz, hx, hy, hz }, ... } (low and high ends)
  return store
end

local function World(mapID, x, y)
  return Api.MapToWorld(mapID, x / 100, y / 100)
end

local function Yards(a, b)
  local an, aw, ac = World(a.mapID, a.x, a.y)
  local bn, bw, bc = World(b.mapID, b.x, b.y)
  if not (an and bn) or ac ~= bc then return math.huge end
  return math.sqrt((an - bn) ^ 2 + (aw - bw) ^ 2)
end

-- The capital a map belongs to (the city map, or a map inside it), or nil. Kept once worked out:
-- the maps never change, and the travel planner asks for every stop of every way.
local capitalOf = {}
function ns.CapitalOf(mapID)
  if not mapID then return nil end
  if capitalOf[mapID] == nil then
    capitalOf[mapID] = false
    for capital in pairs(CAPITALS) do
      if ns.IsMapInside(mapID, capital) then capitalOf[mapID] = capital end
    end
  end
  return capitalOf[mapID] or nil
end

-- The gates of a capital: the ones learned walking through them, else the built-in ones.
-- A gate's outside on a zone's map: the Deeprun Tram's tunnel is on the continent's map, and it
-- was learned as a gate of Stormwind and Ironforge (10/12/2026: from inside Blackrock Mountain the
-- way walked straight to that "gate", over the mountains).
local function OnZone(point)
  local info = point and point.mapID and Api.GetMapInfo(point.mapID)
  return info ~= nil and info.mapType == 3
end

function ns.GatesOf(capital)
  local learned = ns.db and ns.db.passages and ns.db.passages.gates[capital]
  if learned and #learned > 0 then
    local good = {}
    for _, gate in ipairs(learned) do if OnZone(gate.outside) then good[#good + 1] = gate end end
    if #good > 0 then return good end
  end
  return CAPITALS[capital] or {}
end

local function TargetKey(guide, step)
  if not step then return nil end
  if step.action == "complete" then return "quest:" .. step.quest end
  if step.npc then return "npc:" .. step.npc end
  if step.object then return "object:" .. step.object end
  return nil
end

-- What is known of where a step's target is: a door index (indoors), OUTSIDE, or nil.
local function Known(guide, step)
  local key = TargetKey(guide, step)
  return key and ns.db and Store().targets[key]
end

-- The door to a step's target, when the target is known to be indoors: { mapID, outside =
-- { x, y }, inside = { x, y } } in percent, or nil.
function ns.DoorFor(guide, step)
  local index = Known(guide, step)
  local door = index and index ~= OUTSIDE and Store().doors[index]
  if not door then return nil end
  return { mapID = door.mapID, outside = { x = door.ox, y = door.oy }, inside = { x = door.ix, y = door.iy }, z = door.z }
end

-- Learning --------------------------------------------------------------------------

local last -- the previous look: { mapID, x, y, indoors, time }
local lastDoor -- index of the door you last walked in by (nil when you got here otherwise)
-- true while the game takes you as outdoors in a part of the place you walked into (you went
-- "out" far from the door you came in by): you are still inside it.
local pocket = false

-- Whether you are inside: the game says so, or you are in an outdoors-flagged part of a place.
local function Inside(here)
  return here.indoors or pocket
end

local function Here()
  local mapID = Api.GetPlayerMapID()
  if not mapID or Api.IsOnTaxi() or Api.IsInInstance() then return nil end
  local x, y = Api.GetPlayerPosition(mapID)
  if not (x and y) then return nil end
  return { mapID = mapID, x = x * 100, y = y * 100, indoors = Api.IsIndoors(), time = Api.GetTime(),
    -- (your height: the game's, or the one followed over the floors, Floors.lua)
    z = Api.GetPlayerHeight() or (ns.TrackedHeight and ns.TrackedHeight()) }
end

local function LearnGate(from, to)
  local fromCapital, toCapital = ns.CapitalOf(from.mapID), ns.CapitalOf(to.mapID)
  if fromCapital == toCapital then return end
  local capital = fromCapital or toCapital
  local inside = fromCapital and from or to
  local outside = fromCapital and to or from
  if not OnZone(outside) then return end
  local gates = Store().gates
  gates[capital] = gates[capital] or {}
  for _, gate in ipairs(gates[capital]) do
    if Yards(gate.outside, outside) < SAME_PASSAGE then return end
  end
  table.insert(gates[capital], {
    inside = { mapID = inside.mapID, x = inside.x, y = inside.y },
    outside = { mapID = outside.mapID, x = outside.x, y = outside.y },
  })
end

local function LearnDoor(outside, inside)
  local doors = Store().doors
  for index, door in ipairs(doors) do
    if door.mapID == outside.mapID and Yards({ mapID = door.mapID, x = door.ox, y = door.oy }, outside) < SAME_PASSAGE / 2 then
      -- (a door learned before the game gave heights gets its floor now)
      if not door.z and inside.z then door.z = math.floor(inside.z * 10 + 0.5) / 10 end
      return index
    end
  end
  if #doors >= MAX_DOORS then return nil end
  -- (z: the door's floor, when the game gives your height)
  table.insert(doors, { mapID = outside.mapID, ox = outside.x, oy = outside.y, ix = inside.x, iy = inside.y,
    z = inside.z and math.floor(inside.z * 10 + 0.5) / 10 })
  return #doors
end

-- Stairs, learned walking them (only with the game's height): the low end and the high end.
local function LearnStairs(a, b)
  local low, high = a, b
  if a.z > b.z then low, high = b, a end
  local stairs = Store().stairs
  for _, s in ipairs(stairs) do
    if s.mapID == low.mapID and math.abs(s.lz - low.z) < 1.5 and math.abs(s.hz - high.z) < 1.5
      and Yards({ mapID = s.mapID, x = s.lx, y = s.ly }, low) < 6 and Yards({ mapID = s.mapID, x = s.hx, y = s.hy }, high) < 6 then
      return
    end
  end
  if #stairs >= MAX_STAIRS then return end
  local function Round(v) return math.floor(v * 100 + 0.5) / 100 end
  table.insert(stairs, { mapID = low.mapID, lx = Round(low.x), ly = Round(low.y), lz = Round(low.z),
    hx = Round(high.x), hy = Round(high.y), hz = Round(high.z) })
end

-- A climb going on: where it started and where it is (with the game's height).
local climb
local function WatchClimb(previous, here)
  if not (here.z and previous and previous.z and previous.mapID == here.mapID) or Api.IsFallingOrSwimming() then
    climb = nil
    return
  end
  local dz = here.z - previous.z
  local step = Yards(previous, here)
  local sign = (dz > 0.25 and 1) or (dz < -0.25 and -1) or 0
  if sign ~= 0 and step <= CLIMB_STEP and climb and climb.sign == sign then
    climb.to = here
    return
  end
  -- The climb is over: stairs if it rose a floor, steeply or indoors (a slope outside is no stairs).
  if climb then
    local rise, run = math.abs(climb.to.z - climb.from.z), Yards(climb.from, climb.to)
    if rise >= ns.FLOOR_LEVEL and run <= 3 * rise + 4 and (climb.from.indoors or climb.to.indoors or rise >= 0.7 * run) then
      LearnStairs(climb.from, climb.to)
    end
  end
  climb = sign ~= 0 and step <= CLIMB_STEP and { from = previous, to = here, sign = sign } or nil
end

-- You are at a target (talking to it, or one of its objectives just moved on): where you
-- stand says where it is. Indoors, behind the door you walked in by; outdoors, outside,
-- which also undoes a door learned by mistake. key: "npc:<id>", "object:<id>", "quest:<id>".
local function Note(key)
  if not (key and ns.db) then return end
  local here = Here()
  if not here then return end
  local targets = Store().targets
  local was = targets[key]
  -- (in an outdoors-flagged part of a cave: neither in by a known door nor outside, learn nothing;
  -- an "outside" learned there sent you out of the cave from then on)
  if pocket then return end
  if here.indoors then
    -- Inside without having walked in (you logged in or used the hearthstone here): the way
    -- in is not known, and what was learned before stays.
    local door = lastDoor and Store().doors[lastDoor]
    if not door or Yards(here, { mapID = door.mapID, x = door.ix, y = door.iy }) > DOOR_REACH then return end
    targets[key] = lastDoor
  else
    targets[key] = OUTSIDE
  end
  if targets[key] ~= was and ns.current and ns.current.step then ns.Refresh() end
end

local function PassageKey(p)
  return p and (p.kind .. ":" .. tostring(p.x) .. ":" .. tostring(p.y) .. ":" .. tostring(p.inside)) or ""
end

local function Look()
  if not ns.db then return end
  local here = Here()
  if not here then
    last = nil
    return
  end
  if not (last and Yards(last, here) < WALK_STEP) then
    -- Got here without walking (login, flight, hearthstone, portal): no door behind you.
    lastDoor = nil
    pocket = false
    climb = nil
  else
    WatchClimb(last, here)
    if last.mapID ~= here.mapID then LearnGate(last, here) end
    local door = lastDoor and Store().doors[lastDoor]
    if not last.indoors and here.indoors then
      if pocket and door then
        -- Back into the indoors part of the same place: you never left it, and this spot (deep in
        -- the cave) is no door. Learning it made a "door" inside, and the targets behind it sent
        -- you in from outside and out from inside.
        pocket = false
      else
        pocket = false
        lastDoor = last.mapID == here.mapID and LearnDoor(last, here) or nil
      end
    elseif last.indoors and not here.indoors then
      -- Out far from the door you came in by: an outdoors-flagged part of the same place. Out by it
      -- (or a door close to it): out for real, and that door is behind you no more.
      if door and door.mapID == here.mapID
        and Yards(here, { mapID = door.mapID, x = door.ox, y = door.oy }) > EXIT_NEAR
        and Yards(here, { mapID = door.mapID, x = door.ix, y = door.iy }) > EXIT_NEAR then
        pocket = true
      else
        pocket = false
        lastDoor = nil
      end
    end
    -- (a pocket is in the place: far from its door, you went out by another way)
    if pocket and not (door and door.mapID == here.mapID
      and Yards(here, { mapID = door.mapID, x = door.ox, y = door.oy }) <= DOOR_REACH) then
      pocket = false
      lastDoor = nil
    end
  end
  local changed = last and last.indoors ~= here.indoors
  last = here
  -- In or out: the window and the arrow switch between the door and the target.
  if changed and ns.current and ns.current.step then
    ns.Refresh()
    return
  end
  ns.CheckPassage()
end

-- Up or down (or away from the NPC you talked to): the floor's line and the stairs. Twice a
-- second, and at once when the floor you are on is settled or changes (Floors.lua).
function ns.CheckPassage()
  local here, state = last, ns.current
  if not (here and state and state.step) or state.travel or state.routeHint or state.inInstance then return end
  -- (on a gathering route's line the guide gives no passage: one worked out here never matched it,
  -- and the guide was made again twice a second)
  if state.trainer and state.trainer.onRoute then return end
  if here.z == nil then here.z = Api.GetPlayerHeight() or (ns.TrackedHeight and ns.TrackedHeight()) end
  local floors = here.z or (state.passage and state.passage.floor)
    or (ns.FloorWatch and ns.FloorWatch(here.mapID, here.x, here.y))
  if not floors then return end
  local now = ns.PassageFor(state.trainer and { guide = state.guide, step = state.trainer.step } or state)
  if PassageKey(now) ~= PassageKey(state.passage) then ns.Refresh() end
end

-- Objectives: when one moves on, you are where it happens.
local progress = {} -- [questID] = the progress last seen

local function CheckProgress()
  if not ns.QuestProgress then return end
  local inLog = {}
  for _, quest in ipairs((Api.GetQuestLogQuests())) do
    local questID = quest.questID
    inLog[questID] = true
    local now = ns.QuestProgress(questID)
    if now and progress[questID] and now > progress[questID] then Note("quest:" .. questID) end
    progress[questID] = now
  end
  for questID in pairs(progress) do
    if not inLog[questID] then progress[questID] = nil end
  end
end

local checking = false
local events = CreateFrame("Frame")
for _, event in ipairs({ "GOSSIP_SHOW", "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE", "QUEST_LOG_UPDATE" }) do
  events:RegisterEvent(event)
end
events:SetScript("OnEvent", function(_, event)
  if event == "QUEST_LOG_UPDATE" then
    if checking then return end
    checking = true
    Api.After(0.2, function()
      checking = false
      CheckProgress()
    end)
    return
  end
  -- A conversation: you are next to the NPC or the object.
  local kind, id = Api.GetDialogTarget()
  if id then
    -- (your height is its height while you stay by it, Heights.lua)
    if ns.NoteHeightAnchor then ns.NoteHeightAnchor(kind, id) end
    Note(kind .. ":" .. id)
    ns.NoteTargetSpot(kind .. ":" .. id)
  end
end)

-- Where you stood when you talked to an NPC or clicked an object, for all characters
-- (GuideMeDB.targetSpots["npc:269127"] = { mapID, x, y, z, indoors, date }): the data's spot can
-- be off (it was for the Image of Archmage Modera), and this is what it gets checked against.
-- z (your height, when the game gives it) is the floor it is on (Heights.lua).
function ns.NoteTargetSpot(key)
  if not (key and ns.db) then return end
  local here = Here()
  if not here then return end
  ns.db.targetSpots = ns.db.targetSpots or {}
  ns.db.targetSpots[key] = { mapID = here.mapID, x = math.floor(here.x * 10 + 0.5) / 10,
    y = math.floor(here.y * 10 + 0.5) / 10, z = here.z and math.floor(here.z * 10 + 0.5) / 10,
    indoors = here.indoors, date = date("%Y-%m-%d %H:%M") }
end

local elapsed = 0
local ticker = CreateFrame("Frame")
ticker:SetScript("OnUpdate", function(_, delta)
  elapsed = elapsed + delta
  if elapsed < TICK then return end
  elapsed = 0
  Look()
end)

-- The stairs you learned that take you from your floor toward the target's: the end to walk
-- to, { mapID, x, y } in percent on your map, or nil. floor: Heights.lua's (dir, dz).
local function StairsFor(here, floor, target)
  if not here.z then return nil end
  local up = floor.dir == "up"
  local best, bestCost
  for _, s in ipairs(Store().stairs) do
    if s.mapID == here.mapID then
      local entry = up and { mapID = s.mapID, x = s.lx, y = s.ly, z = s.lz } or { mapID = s.mapID, x = s.hx, y = s.hy, z = s.hz }
      local exit = up and { mapID = s.mapID, x = s.hx, y = s.hy } or { mapID = s.mapID, x = s.lx, y = s.ly }
      local toEntry, fromExit = Yards(here, entry), Yards(exit, target)
      if math.abs(entry.z - here.z) <= 1.5 and toEntry <= STAIRS_NEAR and fromExit <= STAIRS_NEAR then
        local cost = toEntry + fromExit
        if not bestCost or cost < bestCost then best, bestCost = entry, cost end
      end
    end
  end
  return best
end

-- Whether a door is on the target's floor (true, false, or nil when not known): by the height you
-- had walking through it, else by the floors where it is (Floors.lua: none at the target's height,
-- it is on another floor; Booty Bay's inn door, 13/11/2026).
local function DoorOnTargetFloor(doorZ, mapID, x, y, floor, level)
  if not (floor and floor.tz) then return nil end
  if doorZ then return math.abs(doorZ - floor.tz) < level end
  if ns.FloorNear then return ns.FloorNear(mapID, x, y, floor.tz, level) end
  return nil
end

-- Up or down to the target: the stairs you learned, else straight on to it.
local function FloorPassage(here, floor, target)
  local stairs = StairsFor(here, floor, target)
  if stairs then return { kind = floor.dir, floor = floor.dir, stairs = true, mapID = stairs.mapID, x = stairs.x, y = stairs.y } end
  return { kind = floor.dir, floor = floor.dir, mapID = target.mapID, x = target.x, y = target.y }
end

-- Where to go first for a step, when walls or floors are in the way (Arrow.lua and the window):
--   enter     the door into its target when you are outdoors;
--   leave     the door you came in by when you are indoors and the target is not;
--   up, down  the target is close by on another floor (Heights.lua): the stairs you learned,
--             else straight on to it (floor = "up" | "down");
--   here      the door is on another floor and the target is on yours (heights): no door
--             (inside = true: it's inside, else outside), the arrow goes to the target.
-- nil when the target itself is the way.
function ns.PassageFor(state)
  local guide, step = state.guide, state.step
  if not (guide and step and step.x) or state.travel then return nil end
  -- (a dungeon's door, often deep in a cave, and the inside of a mountain with a way of its own,
  -- Ways.lua: the door you came in by is not the way)
  if step.dungeon or (ns.NearWayTo and ns.NearWayTo(ns.StepMap(guide, step), step.x / 100, step.y / 100)) then return nil end
  local here = last
  if not here then return nil end
  local mapID = ns.StepMap(guide, step)
  local target = { mapID = mapID, x = step.x, y = step.y }
  local inside = Inside(here)
  local floor = ns.FloorFor and ns.FloorFor(guide, step, inside)
  local level = ns.FLOOR_LEVEL or 2
  local updown = floor and (floor.dir == "up" or floor.dir == "down")
  local door = ns.DoorFor(guide, step)
  if door and not inside and door.mapID == here.mapID then
    -- (a door always leads in: the stairs, if any, come after it)
    if floor and floor.dir == "same"
      and DoorOnTargetFloor(door.z, door.mapID, door.outside.x, door.outside.y, floor, level) == false then
      return { kind = "here", inside = true }
    end
    return { kind = "enter", mapID = door.mapID, x = door.outside.x, y = door.outside.y }
  end
  -- (a door known for the target, the one the guide sends you in by: inside, never "go out" for it,
  -- or the window says "it's inside" from outside and "it's outside" from inside)
  if inside and not door and lastDoor then
    local out = Store().doors[lastDoor]
    if out and out.mapID == here.mapID
      and Yards(here, { mapID = out.mapID, x = out.ox, y = out.oy }) <= LEAVE_REACH then
      -- When the target is known to be outside (even just past the wall), or is well away
      -- from the door you came in by (not in the same cave).
      -- (the door is the way in the route gives for this step, a cave's mouth: you are in the right
      -- place, however deep the target. 10/12/2026, the user in the cave of Tome of the Cabal, 138
      -- yards from its mouth: "Fica lá fora" with the chest inside)
      local rightDoor = false
      for _, p in ipairs(step.via or {}) do
        if Yards({ mapID = mapID, x = p[1], y = p[2] }, { mapID = out.mapID, x = out.ox, y = out.oy }) <= VIA_DOOR then
          rightDoor = true
        end
      end
      -- (right by the target, you are in its place, whatever door you came in by. 10/12/2026, the
      -- user beside Lord Banehollow in the Shadow Hold, Jaedenar: "Fica lá fora" to hand in)
      if Yards(here, target) <= AT_TARGET then rightDoor = true end
      if not rightDoor and (Known(guide, step) == OUTSIDE or Yards(target, { mapID = out.mapID, x = out.ox, y = out.oy }) > FAR_FROM_DOOR) then
        local onFloor = DoorOnTargetFloor(out.z, out.mapID, out.ox, out.oy, floor, level)
        if floor and floor.dir == "same" and onFloor == false then return { kind = "here", inside = false } end
        -- On another floor than the target: the door you came in by is the way only when it is
        -- on the target's floor (then the stairs you learned up or down to it first). Not known:
        -- a target above you, outside, is up the stairs inside (Booty Bay's balcony; the door you
        -- came in by is below or on your floor); one below you is down and out by that door.
        if updown then
          if onFloor == false or (onFloor and StairsFor(here, floor, target)) or (onFloor == nil and floor.dir == "up") then
            return FloorPassage(here, floor, target)
          end
        end
        return { kind = "leave", mapID = out.mapID, x = out.ox, y = out.oy }
      end
    end
  end
  if updown then return FloorPassage(here, floor, target) end
  return nil
end
