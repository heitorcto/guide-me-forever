-- guide.me: travel. When the guide's next spot is in another zone, finds the fastest way
-- there with what this character can use: walking, the flight paths it knows, the Deeprun
-- Tram, boats and the hearthstone. The route is shown one leg at a time and is worked out
-- again every few seconds from where you are, so it moves on by itself as you travel.
--
-- Flight paths: learned from the flight master's map when it opens (TAXIMAP_OPENED) and from
-- the world map at login and on each new zone (where the client offers it), saved per character.

local _, ns = ...
local L, Api = ns.L, ns.Api

local data = ns.travelData or { flights = {}, inns = {}, links = {} }

local WALK_SPEED = 7 -- yards per second on foot
-- Walking is longer than a straight line: roads and hills inside a zone, and between zones
-- the borders are mostly mountains with a few passes, so the detour is much bigger.
local WALK_FACTOR_SAME_ZONE = 1.4
local WALK_FACTOR_OTHER_ZONE = 2.6
local FLIGHT_SPEED = 30 -- yards per second on a taxi
local FLIGHT_FACTOR = 1.25 -- flight paths curve
local FLIGHT_OVERHEAD = 20 -- seconds: talking to the flight master, take-off, landing
local HEARTH_SECONDS = 25 -- cast and loading screen
-- The stone then waits an hour (its cooldown), so a use now is one less later, when you may
-- be far from everything. It is only worth it when it saves at least this much: a ride
-- across a zone, not the few hundred yards to the flight master in the same town.
local HEARTH_KEEP = 300 -- seconds
-- What it is worth now: Guide.lua's HearthKeep looks at the guide's next hour (ns.SetHearthKeep,
-- ns.HearthKeepAhead below); HEARTH_KEEP while it can't tell (no guide, the route's next guide
-- unknown). At least HEARTH_MIN_KEEP: the trouble, and the uses the guide can't see.
local HEARTH_MIN_KEEP = 60
local hearthKeep = HEARTH_KEEP
-- Death as a shortcut (DeathAllowed, below): getting killed or falling, releasing and talking
-- to the spirit healer; what it must save over the other ways (the gear, the trouble); and how
-- much a minute of resurrection sickness counts (you can still travel and talk meanwhile).
local DEATH_SECONDS = 40
local DEATH_KEEP = 60
local SICKNESS_FACTOR = 0.5
-- Class teleports (TELEPORTS, below): the cast and the loading screen, and what a cast is
-- worth (a rune for a mage's teleport). The shaman's Astral Recall is a second hearthstone,
-- worth the stone's keep for the share of an hour its cooldown takes.
local TELEPORT_SECONDS = 20
local TELEPORT_KEEP = 30
-- A flight master on a continent whose flight map you haven't opened yet: maybe you have its
-- flight path ("maybe", between known and unknown). The route may fly there,
-- a little dearer than a known one; the flight map, once open, says for sure.
local FLIGHT_MAYBE = 45 -- seconds
-- Walking from one zone into another only through a crossing (Data/Travel.lua's borders, from
-- the route data): a tunnel, a pass, a bridge, a road. Straight across only between zones
-- with an open border, a zone with no crossing in the data, or two points this close to each
-- other (the Dalaran dungeon's door is in Alterac, on Silverpine's map).
local BORDER_SECONDS = 3
local NEAR_BORDER = 300 -- yards
-- Yards of a straight line over the terrain's walls (Data/Paths.lua: cliffs of 50° or more) that
-- make it no walk: a mountain, not the steep edge of a ramp or the ground under a few houses.
local WALL_BLOCK = 25
-- A crossing's two ends can be far apart (Duskwood's end of the road to Stranglethorn is ~700
-- yards from Stranglethorn's). Along the straight line between them, this wide, you are in the
-- crossing already: you walk on to its other end, not back to the one you passed.
local CROSSING_WIDTH = 150 -- yards
local NEAR = 30 -- yards: you are at the flight master / dock already
local WORTH_IT = 0.8 -- use a route only when it saves at least 20% over walking
local MATCH_YARDS = 150 -- a flight-map node this close to a flight master is that one
local REPLAN_SECONDS = 2
-- The arrow's "You're here" on the way: by a flight master or an innkeeper, about where you can
-- talk to them (14/11/2026: 15 yards was "chegou" too soon, some 15 m from the flight master in
-- Astranaar); at a dock, a gate or a crossing, a little farther.
local ARRIVE_AT_NPC = 6
local ARRIVE_AT = 10

-- Before the character's flight map has been read, assume it knows the flight path of
-- its race's capital (UnitRace id -> flight master NPC).
local CAPITAL_FLIGHT = {
  [1] = 352, -- Human: Stormwind
  [3] = 1573, -- Dwarf: Ironforge
  [4] = 3838, -- Night Elf: Teldrassil (Rut'theran Village)
  [7] = 1573, -- Gnome: Ironforge
  [2] = 3310, -- Orc: Orgrimmar
  [5] = 4551, -- Undead: Undercity
  [6] = 2995, -- Tauren: Thunder Bluff
  [8] = 3310, -- Troll: Orgrimmar
}

-- Places ----------------------------------------------------------------------------

-- World position of a travel point (x, y in percent), cached: north, west, continent.
local function World(point)
  -- Docks are given in world yards (from the game's tables), not as a map spot.
  if point.north then return point.north, point.west, point.continent end
  -- (only an answer is kept: a flight path you learned is a table of the saved data, and a "don't
  -- know" kept in it lost that flight for good)
  if not point.worldNorth then
    point.worldNorth, point.worldWest, point.worldContinent = Api.MapToWorld(point.mapID, point.x / 100, point.y / 100)
  end
  return point.worldNorth, point.worldWest, point.worldContinent
end
ns.PointWorld = World

local function PlaceName(point)
  return point.name or ns.Localized(point.place) or ns.ZoneName(point.mapID)
end

-- The other faction's home: its starting zones and capitals, guarded by elites. Nothing there is
-- a way for you, even marked for both factions (13/11/2026: the Alliance was sent on the airship
-- to Mulgore, a Horde dock, and killed by its guards). Where you already are, or where the step
-- is, still counts (they are the start and the goal, not travel points).
local ENEMY_HOME = {
  Alliance = { [1411] = true, [1412] = true, [1420] = true, [1454] = true, [1456] = true, [1458] = true },
  Horde = { [1426] = true, [1429] = true, [1438] = true, [1453] = true, [1455] = true, [1457] = true },
}

function ns.IsEnemyHome(mapID, faction)
  local home = ENEMY_HOME[faction]
  return home ~= nil and mapID ~= nil and home[mapID] == true
end

-- The flight masters by Lake Elune'ara, in Moonglade, fly druids only (09/12/2026, the user, a
-- warlock: the guide sent them to Silva Fil'naveth to fly to Everlook; Sindrayl, in Nighthaven,
-- flies everyone). For anyone else they are not there.
local DRUID_ONLY = { [11798] = true, [11800] = true } -- Bunthen Plainswind, Silva Fil'naveth
local function ForFaction(point, faction)
  if point.npc and DRUID_ONLY[point.npc] and Api.GetPlayerClassToken() ~= "DRUID" then return false end
  if point.mapID and ns.IsEnemyHome(point.mapID, faction) then return false end
  -- (a link: none of its stops may be in the other faction's home)
  for _, stop in ipairs(point.stops or {}) do
    if ns.IsEnemyHome(stop.mapID, faction) then return false end
  end
  local wanted = faction == "Alliance" and "A" or "H"
  return point.faction == nil or point.faction == "AH" or point.faction == wanted
end
ns.ForFaction = ForFaction

local function Distance(a, b)
  local dn, dw = a.north - b.north, a.west - b.west
  return math.sqrt(dn * dn + dw * dw)
end

-- Learning flight paths -----------------------------------------------------------------

local function KnownFlights()
  ns.charDB.knownFlights = ns.charDB.knownFlights or {} -- [flight master NPC] = true
  ns.charDB.extraFlights = ns.charDB.extraFlights or {} -- [node name] = { name, mapID, x, y }
  return ns.charDB.knownFlights, ns.charDB.extraFlights
end

local function StartsWith(text, prefix)
  return prefix and text:lower():sub(1, #prefix) == prefix:lower()
end

-- A place name from the data in the client's language and in English: the game gives place
-- names (flight map nodes, the hearthstone's home) in the client's language.
local function PlaceNames(place)
  local english = type(place) == "table" and place.enUS or place
  return ns.Localized(place) or english, english
end

-- The flight master behind a node of the flight map: by position when the game gives one,
-- else by name ("Menethil Harbor, Wetlands" starts with the place name).
local function MatchNode(node, faction)
  if node.x then
    local north, west, continent = Api.MapToWorld(node.mapID, node.x, node.y)
    if north then
      local here = { north = north, west = west }
      local best, bestDistance
      for _, flight in ipairs(data.flights) do
        local fNorth, fWest, fContinent = World(flight)
        if fNorth and fContinent == continent and ForFaction(flight, faction) then
          local d = Distance(here, { north = fNorth, west = fWest })
          if d < MATCH_YARDS and (not bestDistance or d < bestDistance) then best, bestDistance = flight, d end
        end
      end
      if best then return best end
    end
  end
  if node.name then
    for _, flight in ipairs(data.flights) do
      if ForFaction(flight, faction) and flight.place then
        local here, english = PlaceNames(flight.place)
        if StartsWith(node.name, here) or StartsWith(node.name, english) then return flight end
      end
    end
  end
  return nil
end

-- Continents whose flight map this character has opened: only there does the guide know
-- which flight paths are still missing.
local function ReadContinents()
  ns.charDB.flightContinents = ns.charDB.flightContinents or {}
  return ns.charDB.flightContinents
end

-- Learns from a list of nodes ({ name, known, mapID, x, y }). markContinent: the list says
-- for every node whether you know it, so the guide can also tell which ones are missing there.
local function LearnNodes(nodes, markContinent)
  if #nodes == 0 then return end
  local known, extra = KnownFlights()
  local faction = Api.GetPlayerFaction()
  for _, node in ipairs(nodes) do
    if markContinent and node.x then
      local _, _, continent = Api.MapToWorld(node.mapID, node.x, node.y)
      if continent then ReadContinents()[continent] = true end
    end
    if node.known then
      local flight = MatchNode(node, faction)
      if flight then
        known[flight.npc] = true
      elseif node.x and node.name then
        -- A flight path the data doesn't have yet (Forever's new ones): keep the game's.
        extra[node.name] = { name = node.name, mapID = node.mapID, x = node.x * 100, y = node.y * 100 }
      end
    end
  end
end

-- The flight master's map, while it is open: it shows every node of the continent. The node
-- you are at is kept, for the flight's time (below).
local takeOffFrom
local function LearnFlights()
  local nodes = Api.GetTaxiNodes()
  LearnNodes(nodes, true)
  takeOffFrom = nil
  for _, node in ipairs(nodes) do
    if node.current then takeOffFrom = MatchNode(node, Api.GetPlayerFaction()) end
  end
end

-- Talking to a flight master learns its flight path, as the game does (14/11/2026, in game: the
-- guide's "Get the Theramore Isle flight path" waited for "Show me where I can fly", though the
-- game had already learned it). By the NPC you talk to; a flight master the data has under
-- another ID, by the nearest one of your faction when the gossip offers a flight.
local function LearnFlightMaster()
  if not ns.charDB then return false end
  local kind, id = Api.GetDialogTarget()
  if kind ~= "npc" then return false end
  local master
  for _, flight in ipairs(data.flights) do
    if flight.npc == id then
      master = flight
      break
    end
  end
  if not master and Api.GetGossipTaxiOption() and ns.PlayerWorldNow then
    local north, west, continent = ns.PlayerWorldNow()
    local faction = Api.GetPlayerFaction()
    local best
    for _, flight in ipairs(data.flights) do
      local fNorth, fWest, fContinent = World(flight)
      if north and fNorth and fContinent == continent and ForFaction(flight, faction) then
        local d = Distance({ north = north, west = west }, { north = fNorth, west = fWest })
        if d < MATCH_YARDS and (not best or d < best) then master, best = flight, d end
      end
    end
  end
  if not master or not ForFaction(master, Api.GetPlayerFaction()) then return false end
  local known = KnownFlights()
  if known[master.npc] then return false end
  known[master.npc] = true
  return true
end

-- Real flight times ----------------------------------------------------------------------
-- How long a flight between two flight masters really took, from take-off to landing,
-- learned as you fly (GuideMeDB.flightTimes["<npc>><npc>"] = { seconds, count, estimate },
-- for every character) and used by the planner instead of the estimate from the distance.
-- With a few flights known, the estimate of the others is scaled by how far off it was on
-- those (FlightPace).
local FLIGHT_MIN_SECONDS, FLIGHT_MAX_SECONDS = 10, 1800 -- anything else is not a normal flight
local PACE_MIN_FLIGHTS = 3
local PACE_MIN, PACE_MAX = 0.6, 1.6

local function FlightTimes()
  if not ns.db then return nil end
  ns.db.flightTimes = ns.db.flightTimes or {}
  return ns.db.flightTimes
end

-- The estimate from the distance, in seconds (without talking and taking off).
local function EstimatedFlight(fromNorth, fromWest, toNorth, toWest)
  local dn, dw = fromNorth - toNorth, fromWest - toWest
  return math.sqrt(dn * dn + dw * dw) * FLIGHT_FACTOR / FLIGHT_SPEED
end

-- Flight times measured in WoW Forever (Data/Travel.lua flightTimes[from npc][to npc] = seconds,
-- 872 flights between the 61 flight masters of the Classic map):
-- 22/11/2026, against the 33 flights the user had timed, 2.6% off on average (30 within 2 s);
-- the estimate from the distance was 19% off. Your own time of a flight still comes first.
local function MeasuredFlight(fromNpc, toNpc)
  local base = ns.travelData and ns.travelData.flightTimes
  local list = base and fromNpc and base[fromNpc]
  return list and toNpc and list[toNpc] or nil
end

-- The measured flights' time over the estimate from the distance, summed once (when every flight
-- master's spot is known on the map; before that, nothing).
local baseReal, baseEstimated
local function MeasuredPaceSums()
  if baseReal then return baseReal, baseEstimated end
  local base, flights = ns.travelData and ns.travelData.flightTimes, ns.travelData and ns.travelData.flights
  if not (base and flights) then return 0, 0 end
  local byNpc = {}
  for _, flight in ipairs(flights) do byNpc[flight.npc] = flight end
  local real, estimated = 0, 0
  for from, list in pairs(base) do
    local u = byNpc[from]
    local un, uw, uc
    if u then un, uw, uc = World(u) end
    if u and not un then return 0, 0 end -- (the map isn't ready: try again later)
    for to, seconds in pairs(list) do
      local v = byNpc[to]
      local vn, vw, vc
      if v then vn, vw, vc = World(v) end
      if v and not vn then return 0, 0 end
      if un and vn and uc == vc then
        real, estimated = real + seconds, estimated + EstimatedFlight(un, uw, vn, vw)
      end
    end
  end
  baseReal, baseEstimated = real, estimated
  return real, estimated
end

-- Real time over the estimate, for a flight nobody measured (Forever's new flight masters):
-- the flights you took and the measured ones together (1 when there are too few).
local function FlightPace()
  local real, estimated = MeasuredPaceSums()
  local count = real > 0 and PACE_MIN_FLIGHTS or 0
  local times = FlightTimes()
  for _, entry in pairs(times or {}) do
    if entry.estimate and entry.estimate > 0 then
      real, estimated, count = real + entry.seconds, estimated + entry.estimate, count + 1
    end
  end
  if count < PACE_MIN_FLIGHTS or estimated <= 0 then return 1 end
  return math.max(PACE_MIN, math.min(PACE_MAX, real / estimated))
end

-- Seconds in the air from one flight master's node to another: what you flew, else the measured
-- time, else the estimate.
local function FlightSeconds(u, v)
  local from, to = u.point.npc, v.point.npc
  local times = FlightTimes()
  local known = times and from and to and times[from .. ">" .. to]
  if known then return known.seconds end
  local measured = MeasuredFlight(from, to)
  if measured then return measured end
  return EstimatedFlight(u.north, u.west, v.north, v.west) * FlightPace()
end

-- The flight picked on the map (TakeTaxiNode), then the take-off and the landing.
local picked, flyingSince
Api.HookTakeTaxi(function(nodeName)
  local to = nodeName and MatchNode({ name = nodeName }, Api.GetPlayerFaction())
  picked = (takeOffFrom and to and takeOffFrom ~= to) and { from = takeOffFrom, to = to } or nil
  -- (one kept from before is over: you may have logged out in the air and landed)
  if ns.charDB then ns.charDB.flightNow = nil end
end)

-- How long the flight you are on still takes, in seconds (0 or less: landing any moment), and the
-- place it lands at (22/11/2026, the user's call): the flight picked on
-- the map, timed as the planner times it (what you flew, else the measured time, else the
-- estimate). Nil without a picked flight (a /reload in the air, a flight path the data lacks).
function ns.FlightTimeLeft()
  if not (picked and flyingSince and Api.IsOnTaxi()) then return nil end
  local from, to = picked.from, picked.to
  local times = FlightTimes()
  local mine = times and times[from.npc .. ">" .. to.npc]
  local total = mine and mine.seconds or MeasuredFlight(from.npc, to.npc)
  if not total then
    local fNorth, fWest = World(from)
    local tNorth, tWest = World(to)
    if not (fNorth and tNorth) then return nil end
    total = EstimatedFlight(fNorth, fWest, tNorth, tWest) * FlightPace()
  end
  return total - (Api.GetTime() - flyingSince), PlaceName(to)
end

-- "1:23" (minutes and seconds) for a time left.
function ns.Clock(seconds)
  seconds = math.max(0, math.floor(seconds + 0.5))
  return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end

local function Landed(seconds)
  local times = FlightTimes()
  if not (times and picked and seconds >= FLIGHT_MIN_SECONDS and seconds <= FLIGHT_MAX_SECONDS) then return end
  local fromNorth, fromWest = World(picked.from)
  local toNorth, toWest = World(picked.to)
  local key = picked.from.npc .. ">" .. picked.to.npc
  local entry = times[key]
  if entry then
    entry.seconds = math.floor((entry.seconds * entry.count + seconds) / (entry.count + 1) + 0.5)
    entry.count = entry.count + 1
  else
    times[key] = { seconds = math.floor(seconds + 0.5), count = 1,
      estimate = fromNorth and toNorth and math.floor(EstimatedFlight(fromNorth, fromWest, toNorth, toWest) + 0.5) or nil }
  end
end

local onTaxi = false
local taxiWatch = CreateFrame("Frame")
local taxiElapsed = 0
taxiWatch:SetScript("OnUpdate", function(_, delta)
  taxiElapsed = taxiElapsed + delta
  if taxiElapsed < 0.5 then return end
  taxiElapsed = 0
  local now = Api.IsOnTaxi()
  if now and not onTaxi then
    flyingSince = Api.GetTime()
    -- The flight picked is kept for the character, so a /reload in the air still counts down
    -- (05/12/2026, the user: "às vezes ele conta o tempo de voo e outras vezes não").
    local db = ns.charDB
    if picked and db then
      db.flightNow = { from = picked.from, to = picked.to, at = time() }
    elseif db and db.flightNow and time() - (db.flightNow.at or 0) < 1800 then
      picked = { from = db.flightNow.from, to = db.flightNow.to }
      flyingSince = flyingSince - (time() - db.flightNow.at)
    end
  elseif onTaxi and not now then
    -- (a flight picked back after a /reload measured from its real take-off: still a good time)
    if flyingSince then Landed(Api.GetTime() - flyingSince) end
    flyingSince, picked = nil, nil
    if ns.charDB then ns.charDB.flightNow = nil end
  end
  local changed = now ~= onTaxi
  onTaxi = now
  -- Taking off and landing: the window and the arrow change ("In flight", no arrow; then the
  -- place you landed at). No event says so: a guide's "Fly to X" kept pointing back at the
  -- flight master you left until a zone changed.
  if changed and ns.Refresh then
    ns.Refresh()
    -- (landed by the flight master the guide's "Fly to X" goes to: that step is done)
    if not now and ns.CheckTravelArrival then ns.CheckTravelArrival() end
  end
end)

-- The world map's flight paths (C_TaxiMap.GetTaxiNodesForMap) can't be trusted on Forever: it
-- gives every node of both factions as discovered (110 of 110, Orgrimmar included), and an
-- older version that learned from it filled the character's flight paths with ones it doesn't
-- have. Now it is only read for
-- /gm debug (what the game says about each node), and nothing is learned from it.
local CONTINENT_MAPS = { 1414, 1415 } -- Kalimdor, Eastern Kingdoms
local worldMapRead -- for /gm debug: what the last reading found
local function ReadWorldMapFlights()
  local maps = {}
  local here = Api.GetPlayerMapID() -- (it also returns the API's name: only the first value)
  if here then maps[1] = here end
  for _, mapID in ipairs(CONTINENT_MAPS) do
    if mapID ~= here then maps[#maps + 1] = mapID end
  end
  worldMapRead = { nodes = 0, known = 0, explicit = {}, sample = {} }
  for _, mapID in ipairs(maps) do
    local nodes, explicit = Api.GetWorldMapTaxiNodes(mapID)
    worldMapRead.nodes = worldMapRead.nodes + #nodes
    for _, node in ipairs(nodes) do
      if node.known then worldMapRead.known = worldMapRead.known + 1 end
      if #worldMapRead.sample < 4 then worldMapRead.sample[#worldMapRead.sample + 1] = node.fields end
    end
    worldMapRead.explicit[#worldMapRead.explicit + 1] = mapID .. "=" .. tostring(explicit)
  end
end

-- One time per character: undo what that build learned. A character with another faction's
-- flight path among the ones kept by name had its list filled from the world map: the list
-- is emptied, and the flight master's map teaches it again (one look per continent).
local function RepairWorldMapFlights()
  if not ns.charDB or ns.charDB.flightsRepaired then return end
  ns.charDB.flightsRepaired = 1
  local _, extra = KnownFlights()
  local other = Api.GetPlayerFaction() == "Horde" and "Alliance" or "Horde"
  for _, node in pairs(extra) do
    if node.name and MatchNode({ name = node.name }, other) then
      ns.charDB.knownFlights, ns.charDB.extraFlights, ns.charDB.flightContinents = {}, {}, {}
      ns.charDB.flightsRepaired = 2 -- (emptied)
      return
    end
  end
end

function ns.HasLearnedFlights()
  local known, extra = KnownFlights()
  return next(known) ~= nil or next(extra) ~= nil
end

-- A flight master close to a spot whose flight path this character doesn't have yet, so the
-- guide can say "get the flight path" while you are there anyway. Only on a continent whose
-- flight map you have opened (before that, every flight path would look new).
local FLIGHT_NEAR_STOP = 200 -- yards

function ns.FlightToLearn(mapID, x, y)
  local north, west, continent = Api.MapToWorld(mapID, x / 100, y / 100)
  if not (north and ReadContinents()[continent]) then return nil end
  local known, extra = KnownFlights()
  local faction = Api.GetPlayerFaction()
  local here = { north = north, west = west }
  for _, flight in ipairs(data.flights) do
    local fNorth, fWest, fContinent = World(flight)
    if not known[flight.npc] and ForFaction(flight, faction) and fNorth and fContinent == continent
      and Distance(here, { north = fNorth, west = fWest }) <= FLIGHT_NEAR_STOP then
      -- A node kept by name only (not matched to the data) may be this same flight master.
      local spot = { north = fNorth, west = fWest }
      local isExtra = false
      for _, node in pairs(extra) do
        local eNorth, eWest = Api.MapToWorld(node.mapID, node.x / 100, node.y / 100)
        if eNorth and Distance(spot, { north = eNorth, west = eWest }) < MATCH_YARDS then isExtra = true end
      end
      if not isExtra then
        return { npc = flight.npc, mapID = flight.mapID, x = flight.x, y = flight.y, place = PlaceName(flight) }
      end
    end
  end
  return nil
end

-- The hearthstone -------------------------------------------------------------------------

-- The homes learned in the game (GuideMeDB.innBinds[locale][name] = innkeeper): the name the game
-- gave your home when you made it at an inn known neither by its town nor by its building's
-- subzone (LearnHome, below).
local function LearnedBinds()
  local all = ns.db and ns.db.innBinds
  return all and all[GetLocale and GetLocale() or "enUS"]
end

-- True when the game's bind location (the place name your hearthstone takes you to) is this inn:
-- its town ("Thelsamar"), the subzone of its building (Data/Inns.lua: the game calls your home in
-- Thelsamar "Stoutlager Inn", and "Make Thelsamar your home" never ticked, 21/11/2026) or the name
-- learned when you made it your home there.
local function IsBoundTo(inn, bind)
  if not (bind and inn.place) then return false end
  bind = bind:lower()
  local here, english = PlaceNames(inn.place)
  if bind == (here or ""):lower() or bind == (english or ""):lower() then return true end
  local area = ns.INN_AREAS and ns.INN_AREAS[inn.npc]
  local name = area and Api.GetAreaName(area)
  if name and bind == name:lower() then return true end
  local learned = LearnedBinds()
  return learned ~= nil and learned[bind] == inn.npc
end

-- The inn your hearthstone takes you to, if the stone is ready.
-- The inn your hearthstone takes you to (your home), or nil.
local function BoundInn(faction)
  local bind = Api.GetBindLocation()
  if not bind then return nil end
  for _, inn in ipairs(data.inns) do
    if ForFaction(inn, faction) and IsBoundTo(inn, bind) then return inn end
  end
  return nil
end

local function HearthInn(faction)
  if not Api.HasHearthstone() or Api.GetHearthstoneCooldown() > 0 then return nil end
  return BoundInn(faction)
end

-- Learning a home the data doesn't name (an inn new in Forever whose building has its own
-- subzone): when your home changes to a name no inn has, the inn whose innkeeper is closest to you
-- (you just talked to them) gets that name; and the same when you stand in the place your home is
-- called after. Watched every few seconds as well as on HEARTHSTONE_BOUND, which not every client
-- may send; a change of home updates the guide ("Make X your home" ticks).
local LEARN_HOME_YARDS = 40
local HOME_WATCH = 3 -- seconds
local lastBind, bindUnknown

local function InnNearYou(maxYards)
  if not ns.PlayerWorldNow then return nil end
  local north, west, continent = ns.PlayerWorldNow()
  if not north then return nil end
  local faction = Api.GetPlayerFaction()
  local here = { north = north, west = west }
  local best, bestDistance
  for _, inn in ipairs(data.inns) do
    local n, w, c = World(inn)
    if n and c == continent and ForFaction(inn, faction) then
      local d = Distance(here, { north = n, west = w })
      if d <= maxYards and (not bestDistance or d < bestDistance) then best, bestDistance = inn, d end
    end
  end
  return best
end

local function LearnHome(bind)
  local inn = ns.db and InnNearYou(LEARN_HOME_YARDS)
  if not inn then return false end
  local locale = GetLocale and GetLocale() or "enUS"
  ns.db.innBinds = ns.db.innBinds or {}
  ns.db.innBinds[locale] = ns.db.innBinds[locale] or {}
  ns.db.innBinds[locale][bind:lower()] = inn.npc
  return true
end

-- True when the guide should update (your home changed, or a name was learned).
local function WatchHome()
  local bind = Api.GetBindLocation()
  if not bind then return false end
  if bind ~= lastBind then
    local changed = lastBind ~= nil -- (not the home you logged in with)
    lastBind = bind
    bindUnknown = BoundInn(Api.GetPlayerFaction()) == nil
    if bindUnknown and changed and LearnHome(bind) then bindUnknown = false end
    return changed
  end
  if bindUnknown then
    local _, subzone = Api.GetZoneText()
    if subzone and subzone:lower() == bind:lower() and LearnHome(bind) then
      bindUnknown = false
      return true
    end
  end
  return false
end

local homeWatch = CreateFrame("Frame")
local homeElapsed = 0
pcall(homeWatch.RegisterEvent, homeWatch, "HEARTHSTONE_BOUND")
homeWatch:SetScript("OnEvent", function()
  homeElapsed = 0
  if WatchHome() then ns.Refresh() end
end)
homeWatch:SetScript("OnUpdate", function(_, delta)
  homeElapsed = homeElapsed + delta
  if homeElapsed < HOME_WATCH then return end
  homeElapsed = 0
  if WatchHome() and ns.Refresh then ns.Refresh() end
end)

-- The inn the game says your home is (for /gm debug and the tests): its innkeeper, or nil.
function ns.HomeInn()
  local inn = BoundInn(Api.GetPlayerFaction())
  return inn and inn.npc
end

-- Class teleports --------------------------------------------------------------------------
-- A mage's teleports to the capitals (with a Rune of Teleportation in the bags), the druid's to
-- Moonglade and the shaman's Astral Recall (to your home, like the stone). Where each one
-- lands is learned the first time you use it (GuideMeDB.teleports[spell]); until then, the
-- city's flight master (or inn) stands in, a short walk from the real spot.
local RUNE_OF_TELEPORTATION = 17031
local TELEPORTS = {
  { spell = 3561, class = 8, faction = "A", rune = true, flight = 352 }, -- Stormwind
  { spell = 3562, class = 8, faction = "A", rune = true, flight = 1573 }, -- Ironforge
  { spell = 3565, class = 8, faction = "A", rune = true, inn = 6735 }, -- Darnassus
  { spell = 3567, class = 8, faction = "H", rune = true, flight = 3310 }, -- Orgrimmar
  { spell = 3563, class = 8, faction = "H", rune = true, flight = 4551 }, -- Undercity
  { spell = 3566, class = 8, faction = "H", rune = true, flight = 2995 }, -- Thunder Bluff
  { spell = 18960, class = 11, flightA = 11800, flightH = 11798 }, -- Moonglade
  { spell = 556, class = 7, recall = true }, -- Astral Recall
}
ns.TELEPORTS = TELEPORTS

local function NpcPoint(list, npc)
  for _, point in ipairs(list) do
    if point.npc == npc then return point end
  end
  return nil
end

-- Where a teleport lands: learned, or the stand-in.
local function TeleportPoint(teleport, faction)
  local learned = ns.db and ns.db.teleports and ns.db.teleports[teleport.spell]
  if learned and learned.mapID then return learned end
  if teleport.recall then return BoundInn(faction) end
  if teleport.inn then return NpcPoint(data.inns, teleport.inn) end
  local npc = teleport.flight or (faction == "Horde" and teleport.flightH or teleport.flightA)
  return npc and NpcPoint(data.flights, npc)
end

-- The class teleports you can cast now: { teleport, point } each.
local function ReadyTeleports(faction)
  local list = {}
  if not ns.GetSetting("classTeleports") then return list end
  local class = Api.GetPlayerClassID()
  local wanted = faction == "Horde" and "H" or "A"
  for _, teleport in ipairs(TELEPORTS) do
    if teleport.class == class and (not teleport.faction or teleport.faction == wanted)
      and Api.IsSpellKnown(teleport.spell) and Api.GetSpellCooldown(teleport.spell) == 0
      and (not teleport.rune or Api.GetItemCount(RUNE_OF_TELEPORTATION) > 0) then
      local point = TeleportPoint(teleport, faction)
      if point then list[#list + 1] = { teleport = teleport, point = point } end
    end
  end
  return list
end

-- What a cast is worth keeping: the Astral Recall's share of the stone's keep (its cooldown,
-- 15 minutes when the game can't tell), a rune for the others.
local function TeleportKeep(teleport)
  if not teleport.recall then return TELEPORT_KEEP end
  local cooldown = Api.GetSpellBaseCooldown(teleport.spell) or 900
  return math.max(TELEPORT_KEEP, HEARTH_KEEP * math.min(cooldown, 3600) / 3600)
end

-- Inside a guide, two hints for the stop you are on (shown like the flight path one):
--   ns.InnToBind  you are at an inn the guide brings you back to later, and it isn't your
--                 home yet: make it your home.
--   ns.HearthBack the step is next to the inn your stone takes you to, the walk back is
--                 long (it saves what the stone is worth now, hearthKeep, or more), and the
--                 stone is ready: use it.
local INN_AT_STOP = 60 -- yards: the stop is at the inn
local INN_RETURN = 300 -- yards: a step this close to the inn is "back here"
local INN_RETURN_STEPS = 2 -- steps back here, after going away, that make it worth it
local HEARTH_NEAR_STEP = 200 -- yards from the inn to the step

-- World position of a spot given in map percent.
local function Spot(mapID, x, y)
  local north, west, continent = Api.MapToWorld(mapID, x / 100, y / 100)
  if not north then return nil end
  return { north = north, west = west, continent = continent }
end

local function NearestInn(spot, faction, radius)
  local best, bestDistance
  for _, inn in ipairs(data.inns) do
    local iNorth, iWest, iContinent = World(inn)
    if ForFaction(inn, faction) and iNorth and iContinent == spot.continent then
      local d = Distance(spot, { north = iNorth, west = iWest })
      if d <= radius and (not bestDistance or d < bestDistance) then best, bestDistance = inn, d end
    end
  end
  return best
end

-- `ahead`: the guide's next steps still to do, in order ({ mapID, x, y } in map percent).
function ns.InnToBind(mapID, x, y, ahead)
  if not Api.HasHearthstone() then return nil end
  local spot = Spot(mapID, x, y)
  if not spot then return nil end
  local inn = NearestInn(spot, Api.GetPlayerFaction(), INN_AT_STOP)
  if not inn or IsBoundTo(inn, Api.GetBindLocation()) then return nil end
  local iNorth, iWest = World(inn)
  local innSpot = { north = iNorth, west = iWest }
  -- Coming back: steps near the inn after the route has taken you away from it.
  local away, back = false, 0
  for _, step in ipairs(ahead) do
    local s = Spot(step.mapID, step.x, step.y)
    local near = s and s.continent == spot.continent and Distance(innSpot, s) <= INN_RETURN
    if not near then
      away = true
    elseif away then
      back = back + 1
    end
  end
  if back < INN_RETURN_STEPS then return nil end
  return { npc = inn.npc, place = PlaceName(inn) }
end

function ns.HearthBack(mapID, x, y)
  local inn = HearthInn(Api.GetPlayerFaction())
  if not inn then return nil end
  local iNorth, iWest, iContinent = World(inn)
  local step = Spot(mapID, x, y)
  if not (iNorth and step and step.continent == iContinent) then return nil end
  local fromInn = Distance(step, { north = iNorth, west = iWest })
  if fromInn > HEARTH_NEAR_STEP then return nil end
  local playerMap = Api.GetPlayerMapID()
  local px, py
  if playerMap then px, py = Api.GetPlayerPosition(playerMap) end
  if not px then return nil end
  local here = Spot(playerMap, px * 100, py * 100)
  if not (here and here.continent == step.continent) then return nil end
  -- Walking back against the stone and the few steps from the inn.
  local speed = math.max(WALK_SPEED, Api.GetRunSpeed() or 0)
  local walk = Distance(here, step) * WALK_FACTOR_SAME_ZONE / speed
  local hearth = HEARTH_SECONDS + fromInn * WALK_FACTOR_SAME_ZONE / speed
  -- (when it saves less: nil, what it would save, and where it takes you)
  if walk - hearth < hearthKeep then return nil, walk - hearth, PlaceName(inn) end
  return { place = PlaceName(inn) }
end

-- What the stone is worth keeping now (14/11/2026, the user in Desolace: the walk back to Nijel's
-- Point, the stone's home, took 2 or 3 minutes, under the flat 5 it had to save, and the guide
-- said nothing). It then waits an hour, so a use now is one less within that hour: the most one
-- of the guide's next steps within the hour (Guide.lua's HearthKeep, `ahead`: { north, west,
-- continent, home = the innkeeper of a sethearth step, hearth = the plan's own hearthstone step,
-- inn } in order, the first one the step you go to now) saves with it, a walk back to your home's
-- inn from far; HEARTH_KEEP for the plan's own hearthstone step to your home then (one to another
-- inn is skipped: "your home is somewhere else"); at least HEARTH_MIN_KEEP. Also the step that
-- saves that much (nil: none does). With the stone not ready, HEARTH_KEEP (nothing to decide).
function ns.HearthKeepAhead(ahead)
  local inn = HearthInn(Api.GetPlayerFaction())
  local iNorth, iWest, iContinent
  if inn then iNorth, iWest, iContinent = World(inn) end
  if not iNorth then return HEARTH_KEEP end
  local home = { north = iNorth, west = iWest, continent = iContinent, npc = inn.npc }
  local speed = math.max(WALK_SPEED, Api.GetRunSpeed() or 0)
  local keep, why = HEARTH_MIN_KEEP, nil
  local prev
  for _, point in ipairs(ahead) do
    if point.hearth and point.inn == home.npc then return math.max(keep, HEARTH_KEEP), why end
    if point.north then
      if prev and prev.continent == point.continent and point.continent == home.continent then
        local fromInn = Distance(point, home)
        if fromInn <= HEARTH_NEAR_STEP then
          local saves = Distance(prev, point) * WALK_FACTOR_SAME_ZONE / speed
            - (HEARTH_SECONDS + fromInn * WALK_FACTOR_SAME_ZONE / speed)
          if saves > keep then keep, why = saves, point end
        end
      end
      -- (a new home from there on: the walks back after it are to that inn)
      if point.home then home = { north = point.north, west = point.west, continent = point.continent, npc = point.home } end
      prev = point
    end
  end
  return keep, why
end

-- Set by the guide at each update (nil: HEARTH_KEEP).
function ns.SetHearthKeep(seconds)
  hearthKeep = seconds or HEARTH_KEEP
end

-- Route search --------------------------------------------------------------------------

-- The zone a map belongs to (a cave or a town map counts as its zone), cached.
local MAP_TYPE_ZONE = 3 -- Enum.UIMapType.Zone
local zoneOfMap = {}

local function ZoneOf(mapID)
  if not mapID then return nil end
  if zoneOfMap[mapID] == nil then
    local zone, current = mapID, mapID
    for _ = 1, 6 do
      local info = Api.GetMapInfo(current)
      if not info then break end
      if info.mapType == MAP_TYPE_ZONE then
        zone = current
        break
      end
      current = info.parentMapID
      if not current or current == 0 then break end
    end
    zoneOfMap[mapID] = zone
  end
  return zoneOfMap[mapID]
end

-- Islands in a zone you reach by boat: a place apart for walking (the planner never walks you
-- over the water, WalkAllowed). x, y, rx, ry: an ellipse in percent of the zone's map, measured on
-- the map art. `swim`: close enough to swim; the window says so.
-- 01/12/2026, Trello: the line to Feathermoon Stronghold went straight over the sea; the boat at
-- the Forgotten Coast is the way.
local ISLANDS = {
  { map = 1444, key = "1444:feathermoon", x = 29.3, y = 48.3, rx = 5.6, ry = 9.8, swim = true },
}
local islandOf = {}
for _, island in ipairs(ISLANDS) do islandOf[island.key] = island end

-- The zone of a point (north, west in world yards), or its island.
local Borders, crossingZones, openZones -- (below)
-- A map that is no zone (10/12/2026, the user inside Blackrock Mountain, its own map: the planner
-- didn't know the zone and walked him straight over the mountains to Stormwind's gate): the zone
-- with crossings or open borders whose map has the spot, the one it is nearest the middle of.
local zoneByPlace, zoneContinent = {}, {}
local function ZoneByPosition(mapID, north, west, continent)
  local key = mapID .. ":" .. math.floor(north / 50) .. ":" .. math.floor(west / 50)
  if zoneByPlace[key] ~= nil then return zoneByPlace[key] or nil end
  Borders()
  local best, bestOff
  local function Try(zone)
    if zoneContinent[zone] == nil then
      local _, _, c = Api.MapToWorld(zone, 0.5, 0.5)
      zoneContinent[zone] = c or false
    end
    if zoneContinent[zone] ~= continent then return end -- (the same numbers on another continent)
    local x, y = Api.WorldToMap(continent, north, west, zone)
    if x and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
      local off = (x - 0.5) ^ 2 + (y - 0.5) ^ 2
      if not bestOff or off < bestOff then best, bestOff = zone, off end
    end
  end
  for zone in pairs(crossingZones) do Try(zone) end
  for zone in pairs(openZones) do if not crossingZones[zone] then Try(zone) end end
  zoneByPlace[key] = best or false
  return best
end

local function ZoneAt(mapID, north, west, continent)
  local zone = ZoneOf(mapID)
  if zone and north then
    local info = Api.GetMapInfo(zone)
    if not (info and info.mapType == MAP_TYPE_ZONE) then zone = ZoneByPosition(zone, north, west, continent) or zone end
  end
  if not (zone and north) then return zone end
  for _, island in ipairs(ISLANDS) do
    if island.map == zone then
      local x, y = Api.WorldToMap(continent, north, west, island.map)
      if x and ((x * 100 - island.x) / island.rx) ^ 2 + ((y * 100 - island.y) / island.ry) ^ 2 <= 1 then
        return island.key
      end
    end
  end
  return zone
end

-- Whether two spots (x, y in 0..1) are on either side of the water around an island.
ns.TravelZoneAt = ZoneAt -- (read by checks outside the addon)
function ns.IslandApart(mapA, xa, ya, mapB, xb, yb)
  local aNorth, aWest, aContinent = Api.MapToWorld(mapA, xa, ya)
  local bNorth, bWest, bContinent = Api.MapToWorld(mapB, xb, yb)
  if not (aNorth and bNorth) or aContinent ~= bContinent then return false end
  local a, b = ZoneAt(mapA, aNorth, aWest, aContinent), ZoneAt(mapB, bNorth, bWest, bContinent)
  return a ~= b and (islandOf[a] ~= nil or islandOf[b] ~= nil)
end

local function Node(kind, point, fields)
  local north, west, continent = World(point)
  if not north then return nil end
  local node = fields or {}
  node.kind, node.point = kind, point
  node.north, node.west, node.continent = north, west, continent
  node.zone = ZoneAt(point.mapID, north, west, continent)
  node.capital = ns.CapitalOf and ns.CapitalOf(point.mapID) -- inside a walled city (Passages.lua)
  return node
end

-- Flight paths the route may use: the ones learned from the flight map (or, before that,
-- the race's capital), plus the one in the zone you are in, since talking to its flight
-- master is enough to learn it.
-- Where you can fly to: the flight paths you know (and, before any flight map was read, your
-- capital's). Taking off is from any flight master (talking to it teaches its flight path, Hop).
-- A flight master of the zone you are in is not a place to fly to unless you know it
-- (13/12/2026, print of the user next to Marshal's Refuge, Un'Goro: "Voe para Cratera Un'Goro",
-- from Gryfe to Shaethis Darkoak, a flight master of the database at Valor's Rest that is not on
-- Forever's flight map; the zone's rule made it a destination).
local function UsableFlight(flight, known, learned, playerZone, capital)
  if known[flight.npc] then return true end
  if not learned and flight.npc == capital then return true end
  return false
end

-- For planning ahead (which segment comes next, /gm audit): the flight paths a character
-- following the route would have by `level`, i.e. those in zones whose first segment starts
-- at or below that level, plus every capital.
local CAPITALS = { [352] = true, [1573] = true, [3838] = true, [3310] = true, [2995] = true, [4551] = true }
local zoneEntry -- [zone map] = lowest segment entry level

local function RouteZoneEntry(zone)
  if not zoneEntry then
    zoneEntry = {}
    for _, guide in ipairs(ns.GetGuideList("zone")) do
      local entry = guide.entryLevel or guide.minLevel
      if not zoneEntry[guide.mapID] or entry < zoneEntry[guide.mapID] then zoneEntry[guide.mapID] = entry end
    end
  end
  return zoneEntry[zone]
end

local function FlightOnRoute(flight, level)
  if CAPITALS[flight.npc] then return true end
  local entry = RouteZoneEntry(ZoneOf(flight.mapID))
  return entry ~= nil and entry <= level
end

local function TravelNodes(faction, playerMapID, assumeLevel)
  local nodes = {}
  local known, extra = KnownFlights()
  local learned = ns.HasLearnedFlights()
  local playerZone = ZoneOf(playerMapID)
  local capital = CAPITAL_FLIGHT[Api.GetPlayerRaceID() or 0]
  -- Every flight master of your faction can be a take-off (talking to it teaches its flight
  -- path), but you can only fly to the ones you know.
  for _, flight in ipairs(data.flights) do
    if ForFaction(flight, faction) then
      local usable = UsableFlight(flight, known, learned, playerZone, capital)
        or (assumeLevel and FlightOnRoute(flight, assumeLevel))
      -- (on a continent whose flight map you haven't opened: maybe you have it, when the route
      -- takes you to its zone by your level; the first flight master you talk to says for sure)
      local maybe
      if not usable then
        local _, _, continent = World(flight)
        if continent and not ReadContinents()[continent] and FlightOnRoute(flight, Api.GetPlayerLevel() or 1) then
          usable, maybe = true, true
        end
      end
      nodes[#nodes + 1] = Node("flight", flight, { known = usable and true or false, maybe = maybe })
    end
  end
  for _, flight in pairs(extra) do
    nodes[#nodes + 1] = Node("flight", flight, { known = true })
  end
  for _, link in ipairs(data.links) do
    if ForFaction(link, faction) then
      for i, stop in ipairs(link.stops) do
        -- (a portal's ends as learned when you went through it, ns.LearnedPortalStop; a copy,
        -- as Node caches world positions on the point and the learned one is saved data)
        local learned = ns.LearnedPortalStop(link, i)
        if learned then learned = { mapID = learned.mapID, x = learned.x, y = learned.y, place = stop.place } end
        nodes[#nodes + 1] = Node("link", learned or stop, { link = link, stop = i })
      end
    end
  end
  -- The gates of the capitals: the only way to walk in or out (Passages.lua).
  for _, capital in ipairs(ns.CAPITAL_MAPS or { 1453, 1455, 1457 }) do
    for _, gate in ipairs(ns.GatesOf and ns.GatesOf(capital) or {}) do
      -- (copies: Node caches world positions on the point, and learned gates are saved data)
      local inside = { mapID = gate.inside.mapID, x = gate.inside.x, y = gate.inside.y, seconds = 2 }
      local outside = { mapID = gate.outside.mapID, x = gate.outside.x, y = gate.outside.y }
      local link = { kind = "gate", capital = capital, stops = { inside, outside } }
      nodes[#nodes + 1] = Node("link", inside, { link = link, stop = 1 })
      nodes[#nodes + 1] = Node("link", outside, { link = link, stop = 2 })
    end
  end
  local inn = HearthInn(faction)
  if inn then nodes[#nodes + 1] = Node("inn", inn) end

  local list = {}
  for _, node in pairs(nodes) do
    if node then list[#list + 1] = node end
  end
  return list
end

-- Seconds on a tram, boat, zeppelin or gate from one of its stops to another, with the
-- average wait. A loop ship only goes forward round its stops.
local function RideSeconds(link, from, to)
  local stops, seconds = link.stops, 0
  if link.loop then
    local i = from
    while i ~= to do
      seconds = seconds + (stops[i].seconds or 0)
      i = i % #stops + 1
    end
  else
    for i = math.min(from, to), math.max(from, to) - 1 do seconds = seconds + (stops[i].seconds or 0) end
  end
  return seconds + (link.wait or 0)
end

-- Zone crossings (Data/Travel.lua's borders): each one a link of two
-- stops, like a capital's gate; and the zones that have any (made once).
local borderLinks, crossingsBetween -- (crossingZones and openZones: above, by ZoneByPosition)
local NONE = {} -- (an empty list, made once)
function Borders()
  if borderLinks then return borderLinks end
  borderLinks, crossingZones, openZones, crossingsBetween = {}, {}, {}, {}
  for _, b in ipairs(data.borders or {}) do
    local link = { kind = "border", wait = 0, stops = {
      { mapID = b[1], x = b[2], y = b[3], seconds = BORDER_SECONDS },
      { mapID = b[4], x = b[5], y = b[6] },
    } }
    borderLinks[#borderLinks + 1] = link
    for _, stop in ipairs(link.stops) do
      local zone = ZoneOf(stop.mapID)
      if zone then crossingZones[zone] = true end
    end
    -- (the crossings between each two zones, both ways: for the walk along one)
    local a, b2 = ZoneOf(link.stops[1].mapID), ZoneOf(link.stops[2].mapID)
    if a and b2 then
      -- (by the two zones, [a][b]: a key made of the names made a string at every hop of the
      -- planner, a third of its garbage, 10/12/2026)
      for _, pair in ipairs({ { a, b2 }, { b2, a } }) do
        local row = crossingsBetween[pair[1]] or {}
        crossingsBetween[pair[1]] = row
        row[pair[2]] = row[pair[2]] or {}
        table.insert(row[pair[2]], link)
      end
    end
  end
  for _, pair in ipairs(data.openBorders or {}) do
    local a, b = ZoneOf(pair[1]), ZoneOf(pair[2])
    if a and b then
      openZones[a] = openZones[a] or {}
      openZones[b] = openZones[b] or {}
      openZones[a][b], openZones[b][a] = true, true
    end
  end
  return borderLinks
end

-- Whether you can walk straight from u to v: the same zone, an open border between them, a
-- zone the crossings don't cover, or right at the border. Elsewhere it is through a crossing:
-- from Ashenvale into the Stonetalon Mountains only by the Talondeep tunnel, never over the
-- mountains (13/11/2026: the arrow pointed straight from Stonetalon Peak at Nijel's Point).
-- True when p (north, west) is on the crossing: along the straight line between its ends, no
-- farther than CROSSING_WIDTH from it (an end itself is on it).
local function OnCrossing(p, link)
  local aNorth, aWest, aContinent = World(link.stops[1])
  local bNorth, bWest, bContinent = World(link.stops[2])
  if not (aNorth and bNorth) or aContinent ~= bContinent or p.continent ~= aContinent then return false end
  local dn, dw = bNorth - aNorth, bWest - aWest
  local length2 = dn * dn + dw * dw
  if length2 == 0 then return false end
  local t = ((p.north - aNorth) * dn + (p.west - aWest) * dw) / length2
  if t < 0 or t > 1 then return false end
  local cn, cw = aNorth + t * dn, aWest + t * dw
  return (p.north - cn) ^ 2 + (p.west - cw) ^ 2 <= CROSSING_WIDTH ^ 2
end

-- Yards of the straight line between two points over the terrain's walls (Paths.lua).
local function OverWalls(u, v)
  if u.continent ~= v.continent or not ns.StraightWallYards then return 0 end
  return ns.StraightWallYards(u.continent, u.north, u.west, v.north, v.west)
end

local function WalkAllowed(u, v)
  if u.zone == v.zone or not (u.zone and v.zone) then return true end
  -- (over the water to or from an island: by boat; ISLANDS)
  if islandOf[u.zone] or islandOf[v.zone] then return false end
  Borders()
  if openZones[u.zone] and openZones[u.zone][v.zone] then return true end
  if not crossingZones[u.zone] or not crossingZones[v.zone] then return true end
  -- Right at the border, unless a mountain is in the way (21/11/2026: the south edge of the
  -- Badlands is 300 yards from the north of the Burning Steppes, over the mountains).
  if Distance(u, v) <= NEAR_BORDER and OverWalls(u, v) < WALL_BLOCK then return true end
  -- You (or the place you go to) inside a crossing, and the other on it too: walking along it
  -- (13/11/2026, Duskwood: past its end of the road to Stranglethorn, the arrow sent you back to
  -- it). Only for you and the goal: between its two ends the crossing itself is the way.
  -- (the second value says so: the walk is along a road, not across country)
  local mine = u.kind == "start" or u.kind == "goal" or v.kind == "start" or v.kind == "goal"
  for _, link in ipairs(mine and crossingsBetween[u.zone] and crossingsBetween[u.zone][v.zone] or NONE) do
    if OnCrossing(u, link) and OnCrossing(v, link) then return true, true end
  end
  return false
end
ns.TravelWalkAllowed = WalkAllowed

-- Whether a place is a short walk from a spot (a stop): on foot, no farther than `radius` yards,
-- on the same side of a city's gate, and into another zone only through a crossing, or straight
-- where the planner walks straight (an open border, right at the border) with no mountain in
-- between. The yards (straight, or through the crossing), or nil.
-- For what the guide puts in a stop on its own: the vendor (Vendor.lua), the class and profession
-- trainers. 21/11/2026, print of the user in the Badlands (the rock elementals, full bags): the
-- stop began with "Venda com Yuka Parafuseta", 291 yards away in a straight line but in the
-- Burning Steppes, 150 of them over the mountains; on foot it is through Riverglades, thousands
-- of yards. In the same zone the line stays straight: the terrain's walls are also the ground
-- under the houses of a town (Booty Bay: 27 of the 34 yards to Jutak), and the arrow walks round
-- a cliff by the relief (Paths.lua).
-- x, y in percent.
local walkFrom, walkTo, walkEnd = { kind = "start" }, { kind = "goal" }, {}
function ns.ShortWalk(fromMap, fromX, fromY, toMap, toX, toY, radius)
  if not (fromMap and toMap and fromX and toX) then return nil end
  local aNorth, aWest, aContinent = Api.MapToWorld(fromMap, fromX / 100, fromY / 100)
  local bNorth, bWest, bContinent = Api.MapToWorld(toMap, toX / 100, toY / 100)
  if not (aNorth and bNorth) or aContinent ~= bContinent then return nil end
  -- (in and out of a walled city is a long way round: same side of the gate only)
  if (ns.CapitalOf and ns.CapitalOf(fromMap)) ~= (ns.CapitalOf and ns.CapitalOf(toMap)) then return nil end
  walkFrom.north, walkFrom.west, walkFrom.continent, walkFrom.zone = aNorth, aWest, aContinent, ZoneAt(fromMap, aNorth, aWest, aContinent)
  walkTo.north, walkTo.west, walkTo.continent, walkTo.zone = bNorth, bWest, bContinent, ZoneAt(toMap, bNorth, bWest, bContinent)
  local straight = Distance(walkFrom, walkTo)
  if straight > radius then return nil end
  if walkFrom.zone == walkTo.zone or not (walkFrom.zone and walkTo.zone) then return straight end
  local best
  if WalkAllowed(walkFrom, walkTo) and OverWalls(walkFrom, walkTo) < WALL_BLOCK then best = straight end
  -- Through one of the crossings between the two zones: to its end on this side, along it, on.
  Borders()
  for _, link in ipairs(crossingsBetween[walkFrom.zone] and crossingsBetween[walkFrom.zone][walkTo.zone] or NONE) do
    local first, second = link.stops[1], link.stops[2]
    if ZoneOf(first.mapID) ~= walkFrom.zone then first, second = second, first end
    local fNorth, fWest, fContinent = World(first)
    local sNorth, sWest = World(second)
    if fNorth and sNorth and fContinent == aContinent then
      walkEnd.north, walkEnd.west = fNorth, fWest
      local yards = Distance(walkFrom, walkEnd)
      walkEnd.north, walkEnd.west = sNorth, sWest
      yards = yards + math.sqrt((sNorth - fNorth) ^ 2 + (sWest - fWest) ^ 2) + Distance(walkEnd, walkTo)
      if yards <= radius and (not best or yards < best) then best = yards end
    end
  end
  return best
end

-- Cheapest way from node u to node v in one hop, in seconds, and how.
local function Hop(u, v, speed)
  local best, how
  if u.continent == v.continent then
    -- Walking in or out of a walled city only through its gate (a link), and into another
    -- zone only through a crossing.
    local allowed, along = WalkAllowed(u, v)
    if u.capital == v.capital and allowed then
      local factor = (u.zone == v.zone or along) and WALK_FACTOR_SAME_ZONE or WALK_FACTOR_OTHER_ZONE
      best, how = Distance(u, v) * factor / speed, "walk"
    end
    if u.kind == "flight" and v.kind == "flight" and v.known then
      local fly = FlightSeconds(u, v) + FLIGHT_OVERHEAD + (v.maybe and FLIGHT_MAYBE or 0)
      if not best or fly < best then best, how = fly, "flight" end
    end
  end
  if u.kind == "link" and v.kind == "link" and u.link == v.link and u.stop ~= v.stop then
    local ride = RideSeconds(u.link, u.stop, v.stop)
    -- A crossing is walked end to end: some are a few steps, some a long road (13/11/2026: at
    -- 3 s for any, going back to the end you had passed beat walking on to the other one).
    if u.link.kind == "border" then ride = ride + Distance(u, v) * WALK_FACTOR_SAME_ZONE / speed end
    if not best or ride < best then best, how = ride, u.link.kind end
  end
  -- The stone costs its trip plus what it is worth while ready, so the route only takes it
  -- when it saves a lot (the time shown leaves that part out: RealSeconds).
  if u.kind == "start" and v.kind == "inn" then
    local hearth = HEARTH_SECONDS + hearthKeep
    if not best or hearth < best then best, how = hearth, "hearth" end
  end
  -- A class teleport from where you are (FindRoute adds the ones ready, with their cost).
  if u.kind == "start" and v.kind == "teleport" and v.castCost then
    if not best or v.castCost < best then best, how = v.castCost, "teleport" end
  end
  -- Dying where you are takes you to that graveyard (FindRoute adds it, with its cost).
  if u.kind == "start" and v.kind == "grave" and v.deathCost then
    if not best or v.deathCost < best then best, how = v.deathCost, "death" end
  end
  return best, how
end

-- A route's time without the stone's keep (the seconds the trip really takes).
local function RealSeconds(legs, seconds)
  for _, leg in ipairs(legs or {}) do
    if leg.kind == "hearth" then seconds = seconds - hearthKeep end
    if leg.kind == "death" then seconds = seconds - DEATH_KEEP end
    if leg.kind == "teleport" then seconds = seconds - (leg.to.keep or 0) end
  end
  return seconds
end

-- Death as a shortcut ----------------------------------------------------------------------
-- Dying where you are and coming back at a spirit healer: you appear as a ghost at the
-- graveyard closest to where you died, and the healer brings you back at once. Faster than
-- walking when that graveyard is near where you are going (a town past a long way round).
-- From level 11 it costs resurrection sickness (a minute for each level above 10, at most 10,
-- with weak stats meanwhile) and a quarter of your gear's durability, so the route only takes
-- it when it saves a good deal (DEATH_KEEP). Never in Hardcore, in an instance, as a ghost,
-- or with the setting off (deathSkip).
local function DeathAllowed()
  return ns.GetSetting("deathSkip") and not Api.IsHardcore() and not Api.IsInInstance() and not Api.IsDeadOrGhost()
end

-- The graveyard you would come back at: the closest to where you are, on your continent. None
-- when that one is in the other faction's home (the game would put you there, among its guards).
local function NearestGraveyard(start, faction)
  local best, bestDistance
  for _, g in ipairs(data.graveyards or {}) do
    local node = Node("grave", g)
    -- (in your zone only: the game usually sends you to one of the zone you die in; the
    -- Kodo Graveyard over the mountains in Desolace was "nearest" to an Alliance character
    -- dead in Mulgore, whose own graveyards are the Horde's)
    if node and node.continent == start.continent and node.zone == start.zone then
      local d = Distance(start, node)
      if not bestDistance or d < bestDistance then best, bestDistance = node, d end
    end
  end
  if best and ns.IsEnemyHome(best.point.mapID, faction) then return nil end
  return best
end

-- Dijkstra over start, goal and the travel nodes. Returns the legs and the total seconds.
local function FindRoute(start, goal, speed, faction, playerMapID, assumeLevel)
  local nodes = TravelNodes(faction, playerMapID, assumeLevel)
  table.insert(nodes, 1, start)
  -- The zone crossings on the continents of the start and the goal (one in the other
  -- faction's home only when you are there, or the step is: the way out of Mulgore).
  for _, link in ipairs(Borders()) do
    local a = Node("link", link.stops[1], { link = link, stop = 1 })
    local b = Node("link", link.stops[2], { link = link, stop = 2 })
    local here = a and b and (a.continent == start.continent or a.continent == goal.continent)
    local hostile = false
    for _, node in ipairs({ a, b }) do
      if node and ns.IsEnemyHome(node.point.mapID, faction) and node.zone ~= start.zone and node.zone ~= goal.zone then
        hostile = true
      end
    end
    if here and not hostile then
      nodes[#nodes + 1] = a
      nodes[#nodes + 1] = b
    end
  end
  -- Class teleports: where each one you can cast now lands.
  for _, ready in ipairs(ReadyTeleports(faction)) do
    local keep = TeleportKeep(ready.teleport)
    local node = Node("teleport", ready.point, { spell = ready.teleport.spell, keep = keep,
      recall = ready.teleport.recall, castCost = TELEPORT_SECONDS + keep })
    if node then nodes[#nodes + 1] = node end
  end
  -- Death as a shortcut: the graveyard you would come back at, reached by dying.
  if DeathAllowed() then
    local grave = NearestGraveyard(start, faction)
    if grave then
      local level = assumeLevel or Api.GetPlayerLevel() or 1
      local sick = level > 10 and math.min(10, level - 10) * 60 or 0
      grave.deathCost = DEATH_SECONDS + sick * SICKNESS_FACTOR + DEATH_KEEP
      nodes[#nodes + 1] = grave
    end
  end
  nodes[#nodes + 1] = goal
  local goalIndex = #nodes

  local cost, previous, how, done = {}, {}, {}, {}
  for i = 1, #nodes do cost[i] = math.huge end
  cost[1] = 0
  for _ = 1, #nodes do
    local u, lowest = nil, math.huge
    for i = 1, #nodes do
      if not done[i] and cost[i] < lowest then u, lowest = i, cost[i] end
    end
    if not u or u == goalIndex then break end
    done[u] = true
    for v = 1, #nodes do
      if not done[v] then
        local seconds, kind = Hop(nodes[u], nodes[v], speed)
        if seconds and cost[u] + seconds < cost[v] then
          cost[v], previous[v], how[v] = cost[u] + seconds, u, kind
        end
      end
    end
  end
  if cost[goalIndex] == math.huge then return nil end

  local legs = {}
  local v = goalIndex
  while v ~= 1 do
    local u = previous[v]
    local leg = { kind = how[v], from = nodes[u], to = nodes[v] }
    -- Skip walking a few steps to a flight master you are already standing at.
    if not (leg.kind == "walk" and Distance(leg.from, leg.to) < NEAR) then
      table.insert(legs, 1, leg)
    end
    v = u
  end
  -- Two walks in a row are one walk: the point between them (a flight master you don't fly
  -- from, a gate you don't go through) is only there because walking within a zone counts as
  -- shorter than across zones, and "go to the flight master at Southshore" followed by "go to the
  -- dock at Southshore", or "go into Undercity by the gate" on the way to a zeppelin, mislead.
  -- Two flights in a row are one flight: the game flies to any flight path you know, through the
  -- flight masters on the way by itself (14/11/2026, the user, for the tenth time: "Voe para Vila
  -- Sombria" and then "Voe para Costa Sul", from Booty Bay with Southshore known). The way through
  -- Darkshire came out 19 s cheaper only because the Booty Bay-Darkshire flight you had taken was
  -- measured shorter than the estimate of the direct one.
  -- The merged flight takes the direct flight's time, not the two hops' (22/11/2026: with the
  -- measured times, Ironforge > Menethil > Southshore summed 128 + 107 s and two take-offs, 275 s,
  -- and the flight you take, straight to Southshore, is 265 s in the air plus one take-off).
  local merged, extra = {}, 0
  for _, leg in ipairs(legs) do
    local last = merged[#merged]
    -- (a crossing's end is a real point of the way: "walk on to the end of the pass", then on)
    local atCrossing = last and last.to.kind == "link" and last.to.link.kind == "border"
    if last and last.kind == "walk" and leg.kind == "walk" and not atCrossing then
      merged[#merged] = { kind = "walk", from = last.from, to = leg.to }
    elseif last and last.kind == "flight" and leg.kind == "flight" then
      local direct = FlightSeconds(last.from, leg.to)
      extra = extra + direct - (last.air or FlightSeconds(last.from, last.to)) - FlightSeconds(leg.from, leg.to)
        - FLIGHT_OVERHEAD
      merged[#merged] = { kind = "flight", from = last.from, to = leg.to, air = direct }
    else
      merged[#merged + 1] = leg
    end
  end
  return merged, cost[goalIndex] + extra
end

-- What to tell the player ------------------------------------------------------------

-- Where the ride from a link stop goes: the stop of the next leg when it rides that link,
-- else the other end of a two-stop link.
local function RideDestination(stopNode, nextLeg)
  if nextLeg and nextLeg.from == stopNode and nextLeg.to.kind == "link" and nextLeg.to.link == stopNode.link then
    return PlaceName(nextLeg.to.point)
  end
  local stops = stopNode.link.stops
  if #stops == 2 then return PlaceName(stops[stopNode.stop == 1 and 2 or 1]) end
  return nil
end

-- (zeppelins and airships: by where they go, since one tower or island has several, like
-- Orgrimmar's two towers or the two airships of Zephras Isle)
local WALK_TO_RIDE = { airship = "ROUTE_WALK_TO_AIRSHIP", zeppelin = "ROUTE_WALK_TO_ZEPPELIN" }
local RIDE = { tram = "ROUTE_TRAM", portal = "ROUTE_PORTAL", boat = "ROUTE_BOAT",
  airship = "ROUTE_AIRSHIP", zeppelin = "ROUTE_ZEPPELIN" }

local function LegTitle(leg, goalName, nextLeg)
  if leg.kind == "walk" then
    if leg.to.kind == "goal" then return L.ROUTE_WALK:format(goalName) end
    local place = PlaceName(leg.to.point)
    if leg.to.kind == "flight" then return L.ROUTE_WALK_TO_FLIGHT:format(place) end
    if leg.to.kind == "link" then
      local kind = leg.to.link.kind
      if kind == "gate" then
        local city = ns.ZoneName(leg.to.link.capital)
        return (leg.to.stop == 1 and L.ROUTE_LEAVE_CITY or L.ROUTE_ENTER_CITY):format(city)
      end
      if kind == "portal" then return L.ROUTE_WALK_TO_PORTAL:format(place) end
      -- (a zone crossing: the way into the zone on its other side)
      if kind == "border" then
        local other = leg.to.link.stops[leg.to.stop == 1 and 2 or 1]
        -- (from inside the crossing you walk on to its far end, in the zone you are going to)
        if leg.from.zone and leg.to.zone and leg.from.zone ~= leg.to.zone then other = leg.to.point end
        return L.ROUTE_WALK_TO_BORDER:format(ns.ZoneName(other.mapID))
      end
      if kind == "tram" then return L.ROUTE_WALK_TO_TRAM:format(place) end
      local destination = WALK_TO_RIDE[kind] and RideDestination(leg.to, nextLeg)
      if destination then return L[WALK_TO_RIDE[kind]]:format(destination) end
      return L.ROUTE_WALK_TO_BOAT:format(place)
    end
    return L.ROUTE_WALK:format(place)
  end
  if leg.kind == "flight" then return L.ROUTE_FLY:format(PlaceName(leg.to.point)) end
  if RIDE[leg.kind] then return L[RIDE[leg.kind]]:format(PlaceName(leg.to.point)) end
  if leg.kind == "hearth" then return L.ROUTE_HEARTH:format(PlaceName(leg.to.point)) end
  if leg.kind == "death" then return L.ROUTE_DEATH:format(PlaceName(leg.to.point)) end
  if leg.kind == "teleport" then
    -- (the name of a mage's or druid's teleport already says where; the Astral Recall's not)
    local name = Api.GetSpellName(leg.to.spell) or "?"
    if leg.to.recall then return L.ROUTE_CAST_TO:format(name, PlaceName(leg.to.point)) end
    return L.ROUTE_CAST:format(name)
  end
  -- (a kind of ride without its own words: at least where it goes, never a bare "?")
  if leg.to and leg.to.point then return L.ROUTE_WALK:format(PlaceName(leg.to.point)) end
  return L.ROUTE_WALK:format(goalName)
end

-- Where the arrow points for this leg: where you walk to, or the flight master / dock.
local function LegTarget(leg, title)
  local point
  if leg.kind == "walk" then
    point = leg.to.kind ~= "goal" and leg.to.point
  elseif leg.kind ~= "hearth" then
    point = leg.from.point
  end
  if not point then return nil end
  local node = leg.kind == "walk" and leg.to or leg.from
  local arriveAt = (node.kind == "flight" or node.kind == "inn") and ARRIVE_AT_NPC or ARRIVE_AT
  if point.x then
    return { mapID = point.mapID, x = point.x / 100, y = point.y / 100, label = title, arriveAt = arriveAt }
  end
  -- A dock in world yards: the game puts it on the port's map (or the continent's).
  local mapID = point.mapID
  local x, y = Api.WorldToMap(point.continent, point.north, point.west, mapID)
  if not x or x < 0 or x > 1 or y < 0 or y > 1 then
    mapID = ({ [0] = 1415, [1] = 1414 })[point.continent]
    x, y = Api.WorldToMap(point.continent, point.north, point.west, mapID)
  end
  if not x then return nil end
  return { mapID = mapID, x = x, y = y, label = title, arriveAt = arriveAt }
end

-- The route to the current step, or nil when walking straight there is about as good.
function ns.PlanRoute(state)
  -- On the trip to your class trainer you asked for (Trainer.lua): the way to the trainer.
  if state.trainerTrip and state.trainer then state = { guide = state.guide, step = state.trainer.step } end
  if not (state.guide and state.step and state.step.x) then return nil end
  if Api.IsOnTaxi() then
    return { onTaxi = true, title = L.ROUTE_ON_TAXI, detail = L.ROUTE_ON_TAXI_DETAIL, key = "taxi" }
  end

  local mapID = Api.GetPlayerMapID()
  if not mapID then return nil end
  local px, py = Api.GetPlayerPosition(mapID)
  if not px then return nil end
  local sNorth, sWest, sContinent = Api.MapToWorld(mapID, px, py)
  local gNorth, gWest, gContinent = Api.MapToWorld(ns.StepMap(state.guide, state.step), state.step.x / 100, state.step.y / 100)
  if not (sNorth and gNorth) then return nil end

  local goalMap = ns.StepMap(state.guide, state.step)
  local start = { kind = "start", north = sNorth, west = sWest, continent = sContinent, zone = ZoneAt(mapID, sNorth, sWest, sContinent),
    capital = ns.CapitalOf and ns.CapitalOf(mapID) }
  local goal = { kind = "goal", north = gNorth, west = gWest, continent = gContinent, zone = ZoneAt(goalMap, gNorth, gWest, gContinent),
    capital = ns.CapitalOf and ns.CapitalOf(goalMap) }
  local speed = math.max(WALK_SPEED, Api.GetRunSpeed() or 0)
  local faction = Api.GetPlayerFaction()

  local legs, seconds = FindRoute(start, goal, speed, faction, mapID)
  if not legs or #legs == 0 then return nil end
  local walkFactor = start.zone == goal.zone and WALK_FACTOR_SAME_ZONE or WALK_FACTOR_OTHER_ZONE
  local walkOnly = sContinent == gContinent and Distance(start, goal) * walkFactor / speed or math.huge
  -- Out of a walled city (or into one): the gate is the way, however short the walk looks.
  if start.capital ~= goal.capital then walkOnly = math.huge end
  -- Into another zone without an open border: through a crossing, not straight on.
  if not WalkAllowed(start, goal) then walkOnly = math.huge end
  -- The gate itself is not a step to tell: walking up to it already says where you go.
  local shown = {}
  for _, leg in ipairs(legs) do
    if leg.kind ~= "gate" and leg.kind ~= "border" then shown[#shown + 1] = leg end
  end
  legs = shown
  if #legs == 0 then return nil end
  local onlyWalking = #legs == 1 and legs[1].kind == "walk"
  if onlyWalking or seconds >= WORTH_IT * walkOnly then return nil end
  seconds = RealSeconds(legs, seconds)

  -- Where you are going: the dungeon's entrance, or the zone.
  local goalName = ns.ZoneName(goalMap)
  if state.step.dungeon then
    goalName = L.ROUTE_DUNGEON_DOOR:format(ns.DungeonName(state.guide, state.step.dungeon))
  end
  local titles = {}
  for i, leg in ipairs(legs) do titles[i] = LegTitle(leg, goalName, legs[i + 1]) end

  local rest = {}
  for i = 2, #titles do rest[#rest + 1] = titles[i] end
  local detail = L.ROUTE_TIME:format(math.max(1, math.ceil(seconds / 60)))
  if #rest > 0 then detail = L.ROUTE_THEN:format(table.concat(rest, ", ")) .. "\n" .. detail end
  -- A boat to or from an island close enough to swim: say so (ISLANDS).
  for _, leg in ipairs(legs) do
    if leg.kind == "boat" and ((islandOf[leg.from.zone] or {}).swim or (islandOf[leg.to.zone] or {}).swim) then
      detail = detail .. "\n" .. L.ROUTE_OR_SWIM
      break
    end
  end

  return {
    legs = legs,
    seconds = seconds,
    title = titles[1],
    detail = detail,
    target = LegTarget(legs[1], titles[1]),
    -- The hearthstone (or a class teleport) first: where it takes you (the arrow becomes a
    -- button that uses it; `cast`: the teleport's spell).
    hearth = (legs[1].kind == "hearth" or legs[1].kind == "teleport") and PlaceName(legs[1].to.point) or nil,
    cast = legs[1].kind == "teleport" and legs[1].to.spell or nil,
    key = table.concat(titles, "|"),
    -- A flight to a flight master the guide only thinks you have (a continent whose flight
    -- map you haven't opened): the window says to open one.
    maybeFlight = (function()
      for _, leg in ipairs(legs) do
        if leg.kind == "flight" and leg.to.maybe then return true end
      end
      return nil
    end)(),
  }
end

-- How long the trip between two points would take (x, y in 0..1), with the same choices as
-- the route: seconds and the legs, or nil when the client can't place the points; third, what
-- the planner weighs it at (with the stone's, a death's or a teleport's keep: to compare places
-- to go to, ns.SideTripCost).
-- Used to pick the closest next segment and by /gm audit. `assumeLevel`: also use the flight
-- paths a character following the route would have by that level.
function ns.EstimateTravel(fromMap, fromX, fromY, toMap, toX, toY, assumeLevel)
  local sNorth, sWest, sContinent = Api.MapToWorld(fromMap, fromX, fromY)
  local gNorth, gWest, gContinent = Api.MapToWorld(toMap, toX, toY)
  if not (sNorth and gNorth) then return nil end
  local start = { kind = "start", north = sNorth, west = sWest, continent = sContinent, zone = ZoneAt(fromMap, sNorth, sWest, sContinent),
    capital = ns.CapitalOf and ns.CapitalOf(fromMap) }
  local goal = { kind = "goal", north = gNorth, west = gWest, continent = gContinent, zone = ZoneAt(toMap, gNorth, gWest, gContinent),
    capital = ns.CapitalOf and ns.CapitalOf(toMap) }
  local speed = math.max(WALK_SPEED, Api.GetRunSpeed() or 0)
  local legs, seconds = FindRoute(start, goal, speed, Api.GetPlayerFaction(), fromMap, assumeLevel)
  local walkFactor = start.zone == goal.zone and WALK_FACTOR_SAME_ZONE or WALK_FACTOR_OTHER_ZONE
  local walkOnly = sContinent == gContinent and start.capital == goal.capital and WalkAllowed(start, goal)
    and Distance(start, goal) * walkFactor / speed or nil
  if not seconds or (walkOnly and walkOnly < seconds) then return walkOnly, nil, walkOnly end
  return RealSeconds(legs, seconds), legs, seconds
end

-- What a side trip costs, to choose where to go (the vendor, the class trainer, "Onde fica"):
-- the planner's weight of the way there (the stone's keep counted) and, with `backMap`, of the
-- way from there back to the guide's step; nil when the client can't place the points.
-- 19/11/2026, print of the user in Riverglades with full bags: the trip took the stone to a
-- vendor in Booty Bay. Without the keep (EstimateTravel's first value) the stone looked like
-- 1 min, less than walking to a vendor of the zone, and the quests stayed in Riverglades.
function ns.SideTripCost(fromMap, fromX, fromY, toMap, toX, toY, backMap, backX, backY)
  local _, _, there = ns.EstimateTravel(fromMap, fromX, fromY, toMap, toX, toY)
  if not there then return nil end
  if not (backMap and backX and backY) then return there end
  local _, _, back = ns.EstimateTravel(toMap, toX, toY, backMap, backX, backY)
  return there + (back or 0)
end

-- The guide's step a side trip comes back to: its map and spot (0..1), or nil.
function ns.SideTripBack()
  local state = ns.current
  local guide, step = state and state.guide, state and state.step
  if not (guide and step and step.x and step.y and ns.StepMap) then return nil end
  return ns.StepMap(guide, step), step.x / 100, step.y / 100
end

-- After dying as the route said: the spirit healer at that graveyard is the next move, not the
-- corpse (Arrow.lua, the window). Kept across a reload while you are a ghost (charDB.deathSkip);
-- gone once you are alive, or after a while.
local DEATH_SKIP_SECONDS = 900
function ns.DeathSkipTarget()
  local skip = ns.charDB and ns.charDB.deathSkip
  if not skip then return nil end
  if not Api.IsDeadOrGhost() or Api.Now() - (skip.at or 0) > DEATH_SKIP_SECONDS then
    ns.charDB.deathSkip = nil
    return nil
  end
  return skip
end

-- Portals (data.links of kind "portal"): their ends are estimates until you go through one.
-- Your position is noted every second; a jump of more than PORTAL_JUMP yards between the two
-- maps of a portal, on foot (no taxi, no loading screen, alive), is that portal: where you
-- stood and where you came out are kept (GuideMeDB.portals["<map>><map>"]) and used from then.
local PORTAL_JUMP = 300
local PORTAL_WINDOW = 3 -- seconds between the two positions
local lastSpot

local function PortalKey(fromMap, toMap) return fromMap .. ">" .. toMap end

function ns.LearnedPortalStop(link, i)
  if link.kind ~= "portal" or not (ns.db and ns.db.portals) then return nil end
  local a, b = link.stops[1], link.stops[2]
  local there = ns.db.portals[PortalKey(a.mapID, b.mapID)]
  local back = ns.db.portals[PortalKey(b.mapID, a.mapID)]
  -- stop 1: where you go in going up (or where you came out coming down), and the other way
  if i == 1 then return (there and there.from) or (back and back.to) end
  return (there and there.to) or (back and back.from)
end

local function PortalBetween(mapA, mapB)
  for _, link in ipairs(data.links) do
    if link.kind == "portal" then
      local a, b = link.stops[1].mapID, link.stops[2].mapID
      if (a == mapA and b == mapB) or (a == mapB and b == mapA) then return link end
    end
  end
  return nil
end

local function WatchPortals()
  local mapID = Api.GetPlayerMapID()
  local x, y = Api.GetPlayerPosition(mapID)
  if not x or Api.IsOnTaxi() or Api.IsDeadOrGhost() then
    lastSpot = nil
    return
  end
  local north, west, continent = Api.MapToWorld(mapID, x, y)
  if not north then return end
  local now = Api.GetTime()
  local spot = { mapID = mapID, x = math.floor(x * 1000 + 0.5) / 10, y = math.floor(y * 1000 + 0.5) / 10,
    north = north, west = west, continent = continent, at = now }
  local last = lastSpot
  lastSpot = spot
  if not (last and ns.db) or last.mapID == mapID or last.continent ~= continent or now - last.at > PORTAL_WINDOW then return end
  if math.sqrt((north - last.north) ^ 2 + (west - last.west) ^ 2) < PORTAL_JUMP then return end
  if not PortalBetween(last.mapID, mapID) then return end
  ns.db.portals = ns.db.portals or {}
  ns.db.portals[PortalKey(last.mapID, mapID)] = {
    from = { mapID = last.mapID, x = last.x, y = last.y },
    to = { mapID = mapID, x = spot.x, y = spot.y },
  }
end

local portalWatch = CreateFrame("Frame")
local portalElapsed = 0
portalWatch:SetScript("OnUpdate", function(_, delta)
  portalElapsed = portalElapsed + delta
  if portalElapsed < 1 then return end
  portalElapsed = 0
  WatchPortals()
end)

-- Where a class teleport lands, learned the first time (GuideMeDB.teleports[spell]): the cast
-- is noted with where you were, and a few seconds later (or after the loading screen) the
-- place you are at, when it is far from there. Not the Astral Recall (your home moves).
local LEARN_TELEPORT_YARDS = 200
local castTeleport
local function NoteTeleportCast(spell)
  for _, teleport in ipairs(TELEPORTS) do
    if teleport.spell == spell and not teleport.recall then
      local mapID = Api.GetPlayerMapID()
      local x, y = Api.GetPlayerPosition(mapID)
      local north, west, continent
      if x then north, west, continent = Api.MapToWorld(mapID, x, y) end
      castTeleport = { spell = spell, at = Api.GetTime(), north = north, west = west, continent = continent }
      return true
    end
  end
  return false
end

local function LearnTeleport()
  local cast = castTeleport
  if not (cast and ns.db) or Api.GetTime() - cast.at > 60 then return end
  local mapID = Api.GetPlayerMapID()
  local x, y = Api.GetPlayerPosition(mapID)
  if not x then return end
  local north, west, continent = Api.MapToWorld(mapID, x, y)
  local moved = not cast.north or continent ~= cast.continent
    or (north and math.sqrt((north - cast.north) ^ 2 + (west - cast.west) ^ 2) > LEARN_TELEPORT_YARDS)
  if not moved then return end
  ns.db.teleports = ns.db.teleports or {}
  ns.db.teleports[cast.spell] = { mapID = mapID, x = math.floor(x * 1000 + 0.5) / 10, y = math.floor(y * 1000 + 0.5) / 10 }
  castTeleport = nil
end

local function NoteDeath()
  local state = ns.current
  local leg = state and state.route and state.route.legs and state.route.legs[1]
  if not (ns.charDB and leg and leg.kind == "death") then return end
  local point = leg.to.point
  ns.charDB.deathSkip = { mapID = point.mapID, x = point.x, y = point.y, place = PlaceName(point), at = Api.Now() }
end

-- Short description of a route's legs, for the audit: "walk > flight > tram > walk".
function ns.DescribeLegs(legs)
  if not legs then return "walk" end
  local kinds = {}
  for _, leg in ipairs(legs) do kinds[#kinds + 1] = leg.kind end
  return table.concat(kinds, " > ")
end

-- On the flight map: the node to fly to for the guide's way there, or nil. Planned again
-- from where you stand (at the flight master), so the flight is the next leg.
function ns.FlightDestination()
  local state = ns.current
  if not (state and ns.charDB) then return nil end
  -- The guide's own "Fly to Auberdine" (a travel step of the route plan):
  -- its flight master. Before 13/11/2026 only the planner's way had the ring, and at Nijel's
  -- Point the map showed nothing for "Fly to Auberdine".
  local destination = ns.PlanFlightTarget and ns.PlanFlightTarget(state)
  if not destination then
    if not (state.travel or state.routeHint) then return nil end
    local route = ns.PlanRoute(state)
    if not (route and route.legs) then return nil end
    for _, leg in ipairs(route.legs) do
      if leg.kind == "flight" then
        destination = leg.to.point
        break
      end
    end
  end
  if not destination then return nil end
  local faction = Api.GetPlayerFaction()
  for _, node in ipairs(Api.GetTaxiNodes()) do
    if node.index then
      if destination.npc and MatchNode(node, faction) == destination then return node end
      if not destination.npc and node.name == destination.name then return node end
    end
  end
  return nil
end

-- Keeping it current -----------------------------------------------------------------

-- Planned again every REPLAN_SECONDS only when you moved REPLAN_YARDS since the last plan, or
-- REPLAN_IDLE seconds went by (a cooldown ends: the stone, a teleport), or the guide changed:
-- standing or walking a few yards the way stays the same, and each plan took a few ms and made
-- about 140 KB of garbage (17/11/2026). An event below plans at once.
local REPLAN_YARDS = 40
local REPLAN_IDLE = 10
local elapsed = 0
local planned = {} -- the last plan: the guide state, where you were (north, west, continent) and when
local ticker = CreateFrame("Frame")
ticker:SetScript("OnUpdate", function(_, delta)
  elapsed = elapsed + delta
  if elapsed < REPLAN_SECONDS then return end
  elapsed = 0
  local state = ns.current
  if not (state and (state.travel or state.routeHint) and ns.charDB) then return end
  local north, west, continent
  if ns.PlayerWorldNow then north, west, continent = ns.PlayerWorldNow() end
  local now = Api.GetTime()
  -- (the stone ready or not changes the way at once: used, or its cooldown over)
  local stoneReady = Api.GetHearthstoneCooldown() == 0
  if planned.state == state and north and planned.north and planned.continent == continent
    and (north - planned.north) ^ 2 + (west - planned.west) ^ 2 < REPLAN_YARDS * REPLAN_YARDS
    and now - planned.at < REPLAN_IDLE and planned.stoneReady == stoneReady then
    return
  end
  planned.state, planned.north, planned.west, planned.continent, planned.at = state, north, west, continent, now
  planned.stoneReady = stoneReady
  local route = ns.PlanRoute(state)
  local oldKey = state.route and state.route.key
  local newKey = route and route.key
  state.route = route
  if state.routeHint then state.routeHint = route ~= nil end
  if oldKey ~= newKey then ns.NotifyGuideUpdate() end
end)

local events = CreateFrame("Frame")
events:RegisterEvent("TAXIMAP_OPENED")
events:RegisterEvent("GOSSIP_SHOW")
events:RegisterEvent("QUEST_GREETING")
events:RegisterEvent("QUEST_DETAIL")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
pcall(events.RegisterEvent, events, "UNIT_SPELLCAST_SUCCEEDED")
events:RegisterEvent("PLAYER_DEAD")
events:RegisterEvent("PLAYER_ALIVE")
events:RegisterEvent("PLAYER_UNGHOST")
events:SetScript("OnEvent", function(_, event, unit, _, spell)
  if event == "UNIT_SPELLCAST_SUCCEEDED" then
    if unit == "player" and NoteTeleportCast(spell) then
      Api.After(5, LearnTeleport)
      Api.After(12, LearnTeleport)
    end
    return
  end
  if event == "GOSSIP_SHOW" or event == "QUEST_GREETING" or event == "QUEST_DETAIL" then
    -- (a task's "talk to" step: kept, ns.TravelStepStatus)
    local kind, id = Api.GetDialogTarget()
    if kind == "npc" and id and ns.charDB then
      ns.charDB.tasks = ns.charDB.tasks or {}
      ns.charDB.tasks.talked = ns.charDB.tasks.talked or {}
      if not ns.charDB.tasks.talked[id] and ns.current and ns.current.step and ns.current.step.talk == id then
        ns.charDB.tasks.talked[id] = true
        ns.Refresh()
      end
    end
    if event ~= "GOSSIP_SHOW" or not LearnFlightMaster() then return end
    ns.Refresh() -- (the plan's "get the flight path" step is done now)
  elseif event == "TAXIMAP_OPENED" then
    LearnFlights()
    ns.Refresh() -- (the plan's "get the flight path" step is done now)
  elseif event == "PLAYER_ENTERING_WORLD" then
    RepairWorldMapFlights()
    if castTeleport then Api.After(1, LearnTeleport) end
  elseif event == "PLAYER_DEAD" then
    NoteDeath()
    ns.Refresh()
  elseif event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" then
    -- (PLAYER_ALIVE also fires when you release and become a ghost)
    ns.DeathSkipTarget()
    ns.Refresh()
  end
  elapsed = REPLAN_SECONDS -- plan again on the next frame
  planned.state = nil -- (wherever you are)
end)

-- The route plan's travel steps in the guides (13/11/2026) -----------
-- The way the plan takes for the faction, written into the guides instead of
-- being worked out here (the planner sent an Alliance character to the Horde's Mulgore):
--   fly        { npc, to }          fly from that flight master to the one `to`
--   fp         { npc }              get the flight path of that flight master
--   sethearth  { npc }              make that innkeeper's inn your home
--   hearth     { inn }              use the hearthstone (home at that innkeeper's inn)
--   ride       { ride, route, from, to }   a boat, zeppelin, tram, portal or airship: the link
--                                  of that route in Data/Travel.lua, from and to its stops
--   goto       { place }            walk to the step's spot
-- (buy: a purchase of the plan, "Buy 10 Shiny Red Apples from Tharynn Bouden", 13/11/2026: not
-- travel, but a step of the plan like these, done when you have the items)
-- (task: something done on the way to a quest's objective, as its own step, 10/12/2026: What Is
-- Love?'s figurine is only yours after talking to the archaeologist, taking a torch, lighting it at a
-- fire and setting the cart on fire. `task` names the text, L.TASK_<task>; done when you talked to
-- `talk`, when `item` is in your bags, or when `used`, which you had, is gone; and once the quest's
-- objectives are done)
local TRAVEL_STEP = { fly = true, fp = true, sethearth = true, hearth = true, ride = true, ["goto"] = true, buy = true, task = true }
local HEARTH_WAIT = 120 -- seconds: a stone ready in this much is worth waiting for

function ns.IsTravelStep(step)
  return step ~= nil and TRAVEL_STEP[step.action] == true
end

local function FlightByNpc(npc)
  for _, f in ipairs(data.flights) do
    if f.npc == npc then return f end
  end
  return nil
end

-- The flight master the guide's "Fly to X" step (still to do, shown now) flies to (FlightMap.lua).
function ns.PlanFlightTarget(state)
  local step = state and state.step
  if not (step and step.action == "fly" and step.to and state.stepStatus == ns.PENDING) then return nil end
  return FlightByNpc(step.to)
end

local function InnByNpc(npc)
  for _, inn in ipairs(data.inns) do
    if inn.npc == npc then return inn end
  end
  return nil
end

local function LinkOf(step)
  for _, link in ipairs(data.links) do
    if (link.route or link.kind) == step.route then return link end
  end
  return nil
end

-- The zone a travel step takes you to (fly, ride, hearth), and the one it starts in.
local function TravelArrivalZone(step)
  local point
  if step.action == "fly" then
    point = FlightByNpc(step.to)
  elseif step.action == "ride" then
    local link = LinkOf(step)
    point = link and link.stops[step.to]
  elseif step.action == "hearth" then
    point = InnByNpc(step.inn)
  end
  return point and point.mapID and ZoneOf(point.mapID) or nil
end

local function TravelStartZone(guide, step)
  if step.action == "hearth" then return nil end
  if step.action == "ride" then
    local link = LinkOf(step)
    local stop = link and link.stops[step.from]
    if stop and stop.mapID then return ZoneOf(stop.mapID) end
  end
  return ZoneOf(ns.StepMap(guide, step))
end
ns.TravelArrivalZone, ns.TravelStartZone, ns.ZoneOfMap = TravelArrivalZone, TravelStartZone, ZoneOf

-- The step's own state: "done", "skipped" or "pending", and why. Whether you are already past
-- it (a later quest done, or you are where it takes you) is the guide's (GetGuideState).
-- A "go to" step you have walked to: kept by guide and spot (charDB.travelReached). A flight or
-- hearthstone step you have arrived from (by the flight master flown to, by the inn): by guide,
-- step number and where to (the hearthstone steps have no spot, and Loch Modan has three).
function ns.TravelReachedKey(guide, step, index)
  if step.action == "fly" or step.action == "hearth" or step.action == "buy" then
    return guide.id .. ":" .. tostring(index) .. ":" .. step.action .. ":" .. tostring(step.to or step.inn or step.item)
  end
  return guide.id .. ":" .. tostring(step.x) .. "," .. tostring(step.y)
end

-- Where a flight or hearthstone step takes you, in world yards (north, west, continent): the
-- flight master flown to, the inn. Nil for the others.
function ns.TravelArrival(step)
  local point
  if step.action == "fly" then
    point = FlightByNpc(step.to)
  elseif step.action == "hearth" then
    point = InnByNpc(step.inn)
  end
  if not point then return nil end
  return World(point)
end

-- A task step done by itself (ns.TravelStepStatus): the NPC talked to, the item in your bags, the
-- item used up.
local function TaskDone(step)
  local tasks = ns.charDB and ns.charDB.tasks or {}
  if step.aura and Api.HasPlayerAura(step.aura) then return "aura" end
  if step.talk and tasks.talked and tasks.talked[step.talk] then return "talked" end
  if step.item and Api.GetItemCount(step.item) > 0 then return "hasItem" end
  if step.used then
    if Api.GetItemCount(step.used) > 0 then
      if ns.charDB then
        ns.charDB.tasks = ns.charDB.tasks or {}
        ns.charDB.tasks.had = ns.charDB.tasks.had or {}
        ns.charDB.tasks.had[step.used] = true
      end
    elseif tasks.had and tasks.had[step.used] then
      return "used"
    end
  end
  return nil
end

function ns.TravelStepStatus(guide, step, index)
  -- Arrived where a flight or the stone takes you (Guide.lua's watch): the zone can't always
  -- tell (Crossroads to Ratchet is the Barrens both ways; the stone to the inn of the zone you
  -- are in).
  if step.action == "fly" or step.action == "hearth" then
    local reached = ns.charDB and ns.charDB.travelReached
    if reached and reached[ns.TravelReachedKey(guide, step, index)] then return "done", "arrived" end
  end
  if step.action == "fp" then
    if KnownFlights()[step.npc] then return "done", "flightKnown" end
    return "pending"
  end
  if step.action == "sethearth" then
    -- Done while the stone is set there, and kept once the guide is past it (charDB.travelReached,
    -- Guide.lua's RememberHomes): making another inn your home later on, as the guide or you do,
    -- doesn't send you back to this one. Being further on in the guide doesn't make it done
    -- (Guide.lua, TravelPassed).
    local reached = ns.charDB and ns.charDB.travelReached
    if reached and reached[ns.TravelReachedKey(guide, step)] then return "done", "homeSet" end
    local inn = InnByNpc(step.npc)
    if inn and IsBoundTo(inn, Api.GetBindLocation()) then return "done", "homeSet" end
    return "pending"
  end
  if step.action == "hearth" then
    -- (your home somewhere else, or the stone not ready soon: the guide takes you there
    -- another way, and the plan said so: "or follow the road back if it is on cooldown")
    local inn = InnByNpc(step.inn)
    if not (inn and IsBoundTo(inn, Api.GetBindLocation())) then return "skipped", "otherHome" end
    if not Api.HasHearthstone() or Api.GetHearthstoneCooldown() > HEARTH_WAIT then return "skipped", "hearthCooldown" end
    return "pending"
  end
  if step.action == "fly" then
    -- A flight path you don't have, on a continent whose flight map you have opened (before
    -- that the guide can't tell): the guide takes you on another way.
    local to = FlightByNpc(step.to)
    if to and not KnownFlights()[step.to] then
      local _, _, continent = World(to)
      if continent and ReadContinents()[continent] then return "skipped", "flightUnknown" end
    end
    return "pending"
  end
  if step.action == "goto" then
    local reached = ns.charDB and ns.charDB.travelReached
    if reached and reached[ns.TravelReachedKey(guide, step)] then return "done", "reached" end
  end
  if step.action == "task" and step.drink then
    -- Drink the item before the step it guards (`before`, "turnin" or "accept" of the quest): done
    -- while its effect is on you, or once that step is done. The effect gone (it doesn't last),
    -- the step is back. (10/12/2026, the user beside Lord Banehollow in Jaedenar, hostile without
    -- the Shadowy Potion: "isso não é dica, isso é passo")
    if step.before == "turnin" and ns.IsQuestDone(step.quest) then return "done", "passed" end
    if step.before == "accept" and (ns.IsQuestDone(step.quest) or Api.IsOnQuest(step.quest)) then return "done", "passed" end
    if step.before == "complete" and (ns.IsQuestDone(step.quest) or (Api.IsOnQuest(step.quest) and Api.IsQuestReady(step.quest))) then
      return "done", "passed"
    end
    if Api.HasItemBuff(step.drink) then return "done", "drunk" end
    return "pending"
  end
  if step.action == "task" then
    if step.quest and (ns.IsQuestDone(step.quest) or (Api.IsOnQuest(step.quest) and Api.IsQuestReady(step.quest))) then
      return "done", "passed"
    end
    local why = TaskDone(step)
    if why then return "done", why end
    -- (a later task of the same quest done: this one too; the lit torch is no longer unlit)
    for i = (index or 0) + 1, #guide.steps do
      local later = guide.steps[i]
      if later.action == "task" and later.quest == step.quest and TaskDone(later) then return "done", "passed" end
    end
    return "pending"
  end
  if step.action == "buy" and step.keep then
    -- A potion the next steps need (a `drink` task): done while you carry one or its effect is on
    -- you; none left before the run is over, buy again. Done for good with its quest (Guide.lua).
    if Api.GetItemCount(step.item) >= (step.need or 1) or Api.HasItemBuff(step.item) then return "done", "bought" end
    return "pending"
  end
  if step.action == "buy" then
    -- Done once you have them, and kept: the quest uses them up (the Applejack Still takes the
    -- apples), and the guide must not send you back to buy more.
    local reached = ns.charDB and ns.charDB.travelReached
    local key = ns.TravelReachedKey(guide, step, index)
    if reached and reached[key] then return "done", "bought" end
    if Api.GetItemCount(step.item) >= (step.count or 1) then
      if ns.charDB then
        ns.charDB.travelReached = reached or {}
        ns.charDB.travelReached[key] = true
      end
      return "done", "bought"
    end
  end
  return "pending"
end


-- What the step says: "Fly to Menethil Harbor", "Get the Auberdine flight path", "Boat to
-- Auberdine", "Go to Forest Song".
function ns.TravelStepText(guide, step)
  if step.action == "fly" then
    local to = FlightByNpc(step.to)
    return L.ROUTE_FLY:format(to and PlaceName(to) or "?")
  end
  if step.action == "fp" then
    local master = FlightByNpc(step.npc)
    return L.STEP_LEARN_FLIGHT:format(master and PlaceName(master) or "?")
  end
  if step.action == "sethearth" then
    local inn = InnByNpc(step.npc)
    return L.STEP_SET_HOME:format(inn and PlaceName(inn) or "?")
  end
  if step.action == "hearth" then
    local inn = InnByNpc(step.inn)
    return L.ROUTE_HEARTH:format(inn and PlaceName(inn) or "?")
  end
  if step.action == "ride" then
    local link = LinkOf(step)
    local to = link and link.stops[step.to]
    return L[RIDE[step.ride] or "ROUTE_BOAT"]:format(to and PlaceName(to) or "?")
  end
  if step.action == "goto" then
    return L.ROUTE_WALK:format(ns.Localized(step.place) or ns.ZoneName(ns.StepMap(guide, step)))
  end
  if step.action == "task" then
    -- (who, or the item: the game names them in every language; an object of the Forever's often not)
    local name = (step.drink and ns.ItemName(guide, step.drink)) or (step.npc and ns.NpcName(guide, step.npc)) or (step.item and ns.ItemName(guide, step.item))
      or (step.used and ns.ItemName(guide, step.used)) or (step.object and ns.Localized(guide.objects and guide.objects[step.object])) or "?"
    return (L["TASK_" .. tostring(step.task)] or "%s"):format(name)
  end
  if step.action == "buy" then
    local vendor = ns.NpcName(guide, step.npc) or "?"
    local count = step.count or 1
    if count > 1 then return L.STEP_BUY:format(count, ns.ItemName(guide, step.item), vendor) end
    return L.STEP_BUY_ONE:format(ns.ItemName(guide, step.item), vendor)
  end
  return "?"
end

-- A stop's title for a travel step without an NPC: where you go for it ("Go to the dock at
-- Menethil Harbor", "Go to the airship for Mulgore").
function ns.TravelStepTitle(guide, step)
  if step.action == "ride" then
    local link = LinkOf(step)
    local from, to = link and link.stops[step.from], link and link.stops[step.to]
    if WALK_TO_RIDE[step.ride] and to then return L[WALK_TO_RIDE[step.ride]]:format(PlaceName(to)) end
    local place = from and PlaceName(from) or ns.ZoneName(ns.StepMap(guide, step))
    if step.ride == "tram" then return L.ROUTE_WALK_TO_TRAM:format(place) end
    if step.ride == "portal" then return L.ROUTE_WALK_TO_PORTAL:format(place) end
    return L.ROUTE_WALK_TO_BOAT:format(place)
  end
  return ns.TravelStepText(guide, step)
end

-- Where a hearth step's stone takes you (the arrow's button), or nil.
function ns.TravelHearthPlace(step)
  local inn = step and step.action == "hearth" and InnByNpc(step.inn)
  return inn and PlaceName(inn) or nil
end

-- The dock of a ride step the plan gave no spot for: { map, x, y } (percent), from the link.
function ns.TravelStepSpot(step)
  local link = step.action == "ride" and LinkOf(step)
  local stop = link and link.stops[step.from]
  if not stop then return nil end
  if stop.x then return { map = stop.mapID, x = stop.x, y = stop.y } end
  local mapID = stop.mapID
  local x, y = Api.WorldToMap(stop.continent, stop.north, stop.west, mapID)
  if not x or x < 0 or x > 1 or y < 0 or y > 1 then
    mapID = ({ [0] = 1415, [1] = 1414 })[stop.continent]
    x, y = Api.WorldToMap(stop.continent, stop.north, stop.west, mapID)
  end
  if not x then return nil end
  return { map = mapID, x = math.floor(x * 1000 + 0.5) / 10, y = math.floor(y * 1000 + 0.5) / 10 }
end

-- For /gm debug.
function ns.TravelDebugInfo()
  local known, extra = KnownFlights()
  local count, extraCount = 0, 0
  for _ in pairs(known) do count = count + 1 end
  for _ in pairs(extra) do extraCount = extraCount + 1 end
  return {
    knownFlights = count,
    extraFlights = extraCount,
    bind = Api.GetBindLocation(),
    -- the inn that name is (its innkeeper; nil when no inn is called so), and the homes learned
    homeInn = ns.HomeInn(),
    innBinds = ns.db and ns.db.innBinds,
    hearthCooldown = Api.GetHearthstoneCooldown(),
    -- A step in another zone waiting while there is something to do here (Guide.lua).
    tripLater = ns.current and ns.current.tripLater,
    -- A ready hand-in right by you shown before the step the guide would show (Guide.lua's
    -- HandInOnTheWay: that step); what the stone is worth keeping now (HearthKeep, seconds) and
    -- whether it is kept for a longer walk back later.
    handInFirst = ns.current and ns.current.handInFirst,
    objectiveFirst = ns.current and ns.current.objectiveFirst,
    hearthKeep = hearthKeep,
    hearthLater = ns.current and ns.current.hearthLater and ns.current.hearthLater.place,
    dataFlights = #data.flights,
    dataLinks = #data.links,
    -- What the world map says about the flight paths (ReadWorldMapFlights, nothing learned):
    -- how many nodes, how many it calls discovered, per map whether it said so for every node,
    -- and the fields of a few nodes. Whether the list was emptied (RepairWorldMapFlights).
    worldMapFlights = (function()
      ReadWorldMapFlights()
      return worldMapRead.known .. "/" .. worldMapRead.nodes .. " " .. table.concat(worldMapRead.explicit, " ")
    end)(),
    worldMapSample = worldMapRead and worldMapRead.sample,
    -- Flights timed (GuideMeDB.flightTimes) and how far the estimate is off on them.
    flightTimes = (function()
      local n = 0
      for _ in pairs(FlightTimes() or {}) do n = n + 1 end
      return n
    end)(),
    flightPace = math.floor(FlightPace() * 100 + 0.5) / 100,
    -- The measured flight times in the data (Data/Travel.lua flightTimes) and how many of your
    -- own timed flights differ from them by more than 10% (a changed flight, or a different path).
    flightTimesData = (function()
      local n, off = 0, {}
      for _, list in pairs(ns.travelData and ns.travelData.flightTimes or {}) do
        for _ in pairs(list) do n = n + 1 end
      end
      for key, entry in pairs(FlightTimes() or {}) do
        local a, b = key:match("^(%d+)>(%d+)$")
        local measured = a and MeasuredFlight(tonumber(a), tonumber(b))
        if measured and math.abs(entry.seconds - measured) > measured * 0.1 then
          off[#off + 1] = key .. " " .. entry.seconds .. "/" .. measured
        end
      end
      return n .. " flights; yours off: " .. (#off > 0 and table.concat(off, ", ") or "none")
    end)(),
    flightsRepaired = ns.charDB and ns.charDB.flightsRepaired,
    -- Death as a shortcut: allowed now, the graveyards in the data, the route's legs, and the
    -- spirit healer you were sent to (charDB.deathSkip).
    deathAllowed = DeathAllowed() and true or false,
    graveyards = #(data.graveyards or {}),
    routeLegs = ns.current and ns.current.route and ns.DescribeLegs(ns.current.route.legs),
    deathSkip = ns.charDB and ns.charDB.deathSkip,
    -- Class teleports: the ones you can cast now and where the ones used landed.
    teleportsReady = (function()
      local names = {}
      for _, ready in ipairs(ReadyTeleports(Api.GetPlayerFaction())) do names[#names + 1] = ready.teleport.spell end
      return table.concat(names, " ")
    end)(),
    teleports = ns.db and ns.db.teleports,
    portals = ns.db and ns.db.portals,
  }
end
