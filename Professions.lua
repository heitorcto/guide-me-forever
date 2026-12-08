-- guide.me: professions. What guide.me knows of your professions, for their guides (ProfGuide.lua:
-- since 21/11/2026 a profession is a guide of its own, picked in Guides > Professions, and the
-- leveling guide shows nothing of it): your professions and their ranks, the trainers (by their
-- title in the data: Data/Travel.lua, professionTrainers, one rank above what they teach: "Expert
-- Alchemist" teaches up to 150; and by what their window showed in the game, ns.TrainerCap),
-- the recipe vendors and the gathering routes. Until then a trainer close to the stop came into the
-- leveling guide ("Train with X"), and this tab sent you on trips to trainers, vendors and routes.
--
-- Reputation: what a quest gives (quests[id].rep, from the data) is said next to its reward in
-- the window, with the faction's name from the game.
--
-- Gathering:  Mining and Herbalism: the vein or herb that still gives you points (orange or
--             yellow first) and the zones where it grows most, the ones of your level first
--             (Data/Professions.lua); Skinning: up to which
--             level you can skin. Rare nodes (Silver, Gold, Black Lotus...) never lead.
-- Crafting:   the plan (CraftPlan.lua) and the advisor beside the profession window (Crafting.lua).

local _, ns = ...
local L, Api = ns.L, ns.Api

local data = ns.travelData or {}

local function World(point)
  if point.worldNorth == nil then
    local north, west, continent = Api.MapToWorld(point.mapID, point.x / 100, point.y / 100)
    point.worldNorth, point.worldWest, point.worldContinent = north or false, west, continent
  end
  if not point.worldNorth then return nil end
  return point.worldNorth, point.worldWest, point.worldContinent
end

local function ForFaction(point, faction)
  -- (never in the other faction's home: Travel.lua)
  if point.mapID and ns.IsEnemyHome and ns.IsEnemyHome(point.mapID, faction) then return false end
  local wanted = faction == "Alliance" and "A" or "H"
  return point.faction == nil or point.faction == "AH" or point.faction == wanted
end

-- Your professions: { skill, name, rank, max }, the skill line found by its name.
local function Mine()
  -- (ns.MyProfessions below: the same, for the other files)
  local list = {}
  local bySkillName = {}
  for skill, names in pairs(data.professions or {}) do
    local name = ns.Localized(names)
    if name then bySkillName[name] = skill end
    local english = type(names) == "table" and names.enUS or names
    if english then bySkillName[english] = bySkillName[english] or skill end
  end
  for _, p in ipairs(Api.GetProfessionSkills()) do
    local skill = p.skillLine or bySkillName[p.name]
    if skill and data.professions and data.professions[skill] then
      list[#list + 1] = { skill = skill, name = p.name, rank = p.rank, max = p.max }
    end
  end
  return list
end

function ns.MyProfessions() return Mine() end

-- A profession's skill line by its name in the client's language or in English ("Alquimia",
-- "Alchemy" -> 171), or nil.
function ns.ProfessionSkillByName(name)
  if not name then return nil end
  for skill, names in pairs(data.professions or {}) do
    if ns.Localized(names) == name then return skill end
    local english = type(names) == "table" and names.enUS or names
    if english == name then return skill end
  end
  return nil
end

-- A profession's name by its skill line, in the client's language ("Esfolamento"), or nil.
function ns.ProfessionName(skill)
  local names = skill and data.professions and data.professions[skill]
  return names and ns.Localized(names) or nil
end

-- Gathering ----------------------------------------------------------------------------------

local GATHER_KIND = { [186] = "mining", [182] = "herbalism" }
local SKINNING = 393
local Trip, RouteOf, NodeByName -- (the trips you ask for, below)
local ORANGE, YELLOW, GREEN = 25, 50, 100 -- points above a node's skill: its color goes down
local ZONES_SHOWN = 3
local ZONE_ABOVE = 5 -- levels: a zone whose easiest part is this far above you comes last

-- "orange", "yellow" or "green" while a node of this skill gives points at your rank; nil when
-- you can't gather it yet or it gives none.
function ns.NodeColor(skill, rank)
  if rank < skill then return nil end
  local d = rank - skill
  if d < ORANGE then return "orange" end
  if d < YELLOW then return "yellow" end
  if d < GREEN then return "green" end
  return nil
end
local COLOR_RANK = { orange = 3, yellow = 2, green = 1 }

-- The levels of a zone: its first visit in the zone guides of your faction (later visits are
-- for higher levels), min and max; nil when no guide has it.
local zoneLevels
local function ZoneLevels(mapID)
  if not zoneLevels then
    zoneLevels = {}
    for _, guide in ipairs(ns.guides or {}) do
      if guide.kind == "zone" and guide.mapID and guide.minLevel then
        local z = zoneLevels[guide.mapID]
        if not z or guide.minLevel < z.min or (guide.minLevel == z.min and (guide.maxLevel or 0) < z.max) then
          zoneLevels[guide.mapID] = { min = guide.minLevel, max = guide.maxLevel or guide.minLevel }
        end
      end
    end
  end
  local z = zoneLevels[mapID]
  return z and z.min, z and z.max
end

-- For a gathering profession at a rank: { node, color, zones = { { mapID, spawns, min, max } },
-- others = { nodes that also give points } }, or nil. The node to farm is the one of the best
-- color with the most skill (the most worth on the auction house too); a rare one never leads.
function ns.GatherAdvice(skillLine, rank, level)
  local kind = GATHER_KIND[skillLine]
  local nodes = kind and ns.professionData and ns.professionData.gathering[kind]
  if not nodes then return nil end
  local best, bestScore
  local others = {}
  for _, node in ipairs(nodes) do
    local color = ns.NodeColor(node.skill, rank)
    if color and not node.rare then
      local score = COLOR_RANK[color] * 1000 + node.skill
      if not bestScore or score > bestScore then best, bestScore = node, score end
    end
  end
  if not best then return nil end
  for _, node in ipairs(nodes) do
    local color = ns.NodeColor(node.skill, rank)
    if node ~= best and color and color ~= "green" and not node.rare then others[#others + 1] = { node = node, color = color } end
  end
  local zones = {}
  local faction = Api.GetPlayerFaction()
  for i = 1, #best.zones - 1, 2 do
    local mapID, spawns = best.zones[i], best.zones[i + 1]
    -- (never the other faction's home: Durotar's copper is not for an Alliance character)
    if not (ns.IsEnemyHome and ns.IsEnemyHome(mapID, faction)) then
      local min, max = ZoneLevels(mapID)
      zones[#zones + 1] = { mapID = mapID, spawns = spawns, min = min, max = max,
        far = level and min and min > level + ZONE_ABOVE or false }
    end
  end
  table.sort(zones, function(a, b)
    if a.far ~= b.far then return not a.far end
    return a.spawns > b.spawns
  end)
  while #zones > ZONES_SHOWN do table.remove(zones) end
  return { node = best, color = ns.NodeColor(best.skill, rank), zones = zones, others = others,
    -- the next one to aim for: the lowest skill above your rank
    nextNode = (function()
      for _, node in ipairs(nodes) do
        if node.skill > rank and not node.rare then return node end
      end
    end)() }
end

-- Skinning: the highest level of beast you can skin at this rank.
function ns.SkinningLevel(rank)
  if rank >= 100 then return math.floor(rank / 5) end
  return math.floor(rank / 10) + 10
end

-- The nearest vendor of your faction that sells this item (a trade good), as
-- { name, mapID, x, y }, or nil (Data/Professions.lua). With a list of items: the nearest that
-- sells every one of them, or nil.
function ns.ReagentVendor(itemID)
  local data = ns.professionData
  local list
  if type(itemID) == "table" then
    -- the vendors that sell the first item, kept when they sell all the others too
    local first = data and data.sold[itemID[1]]
    if not first then return nil end
    list = {}
    for _, n in ipairs(first) do
      local all = true
      for i = 2, #itemID do
        local found = false
        for _, m in ipairs(data.sold[itemID[i]] or {}) do
          if m == n then
            found = true
            break
          end
        end
        if not found then
          all = false
          break
        end
      end
      if all then list[#list + 1] = n end
    end
  else
    list = data and data.sold[itemID]
  end
  if not list or #list == 0 then return nil end
  local faction = Api.GetPlayerFaction()
  local mapID = Api.GetPlayerMapID()
  local px, py = Api.GetPlayerPosition(mapID)
  local pNorth, pWest, pContinent
  if px then pNorth, pWest, pContinent = Api.MapToWorld(mapID, px, py) end
  local best, bestDistance
  for _, n in ipairs(list) do
    local vendor = data.vendors[n]
    if vendor and ForFaction(vendor, faction) then
      local north, west, continent = World(vendor)
      local d = math.huge
      if pNorth and north and continent == pContinent then d = math.sqrt((north - pNorth) ^ 2 + (west - pWest) ^ 2) end
      if not best or d < bestDistance then best, bestDistance = vendor, d end
    end
  end
  if not best then return nil end
  return { name = ns.Localized(best.name) or best.name, mapID = best.mapID, x = best.x, y = best.y }
end

-- The Professions view of the Guides tab: a card for each profession of yours, with what its guide
-- has you do now (ProfGuide.lua) and the link that follows it; and a card with the professions you
-- could start. { title, lines = { text, ... }, actions = { { text, guide | guideStop } } }.
-- (21/11/2026, the user: the profession help mixed with the quests; the trips of this tab to a
-- trainer, a recipe vendor or a gathering route are steps of the profession's guide now.)
local PRIMARY = { [164] = true, [165] = true, [171] = true, [182] = true, [186] = true, [197] = true,
  [202] = true, [333] = true, [393] = true }

function ns.ProfessionGuide()
  local out = {}
  local following = ns.ProfessionGuideSkill and ns.ProfessionGuideSkill()
  local mine, primaries = {}, 0
  for _, p in ipairs(Mine()) do
    mine[p.skill] = true
    if PRIMARY[p.skill] then primaries = primaries + 1 end
    local entry = { title = L.PROF_TITLE:format(p.name, p.rank, p.max), lines = {}, actions = {} }
    if ns.HasProfessionGuide and ns.HasProfessionGuide(p.skill) then
      local now = ns.ProfessionGuideNow(p.skill)
      if now then entry.lines[#entry.lines + 1] = L.PROF_NOW:format(now) end
      if following == p.skill then
        entry.lines[#entry.lines + 1] = L.PROF_GUIDE_ON
        entry.actions[1] = { text = L.PROF_ACT_GUIDE_STOP:format(p.name), guideStop = true }
      else
        entry.actions[1] = { text = L.PROF_ACT_GUIDE:format(p.name), guide = p.skill }
      end
    else
      entry.lines[#entry.lines + 1] = L.PROF_NO_GUIDE
    end
    -- What the profession window suggested the last time it was open (Crafting.lua).
    local seen = ns.charDB and ns.charDB.craftSeen and ns.charDB.craftSeen[p.name]
    if seen and seen.list and #seen.list > 0 then
      local names = {}
      for _, r in ipairs(seen.list) do names[#names + 1] = r.name end
      entry.lines[#entry.lines + 1] = L.PROF_CRAFT_SEEN:format(table.concat(names, ", "), seen.rank or 0, seen.max or 0)
    end
    out[#out + 1] = entry
  end
  -- The professions you could start (a main one only while you have fewer than two).
  local others = { title = L.PROF_START_TITLE, lines = { L.PROF_START_NOTE }, actions = {} }
  for _, skill in ipairs(ns.ProfessionGuideSkills and ns.ProfessionGuideSkills() or {}) do
    if not mine[skill] and not (PRIMARY[skill] and primaries >= 2) then
      local name = ns.ProfessionName(skill) or "?"
      if following == skill then
        others.actions[#others.actions + 1] = { text = L.PROF_ACT_GUIDE_STOP:format(name), guideStop = true }
      else
        others.actions[#others.actions + 1] = { text = L.PROF_ACT_START:format(name), guide = skill }
      end
    end
  end
  if #others.actions > 0 then out[#out + 1] = others end
  return out
end

-- What an action of the Professions tab does (SettingsPanel.lua).
function ns.DoProfessionAction(action)
  if action.guide then
    ns.StartProfessionGuide(action.guide)
  elseif action.guideStop then
    ns.StopProfessionGuide()
  end
end


-- Trips you ask for in the Professions tab ---------------------------------------------------
-- A trainer, a vendor of recipes or a gathering route, kept in GuideMeCharDB.profTrip:
--   { kind = "trainer" | "vendor", skill, npc, name, mapID, x, y } until you open that NPC's
--   window (or stop it); { kind = "gather", skill, node (its English name) or route (a drawn
--   one's id), mapID, index, onRoute }: the route's whole line on the maps (Markers.lua); away from
--   it, the arrow takes you to its nearest spot (UpdateOnRoute, below).
-- The guide shows it where the class trainer's trip goes (Guide.lua, Trainer.lua): first, with
-- the way there, and a line under the stop that stops it.

local REACH_SPOT = 30 -- yards: a cave's spot is reached

function Trip() return ns.charDB and ns.charDB.profTrip end

function NodeByName(kind, name)
  for _, node in ipairs(ns.professionData and ns.professionData.gathering[kind] or {}) do
    if node.name == name then return node end
  end
end

-- A node's route in a zone: { { x, y } } in percent, or nil.
function RouteOf(node, mapID)
  local text = node and node.routes and node.routes[mapID]
  if not text then return nil end
  local spots = {}
  for x, y in text:gmatch("([%d%.]+),([%d%.]+)") do spots[#spots + 1] = { tonumber(x), tonumber(y) } end
  return #spots > 0 and spots or nil
end

local function PlayerYards()
  local mapID = Api.GetPlayerMapID()
  local px, py = Api.GetPlayerPosition(mapID)
  if not px then return nil end
  return Api.MapToWorld(mapID, px, py)
end

local function DistanceTo(point, pn, pw, pc)
  local north, west, continent = World(point)
  if not (north and pn) or continent ~= pc then return math.huge end
  return math.sqrt((north - pn) ^ 2 + (west - pw) ^ 2)
end

-- Drawn routes (Data/GatherRoutes.lua, 28/11/2026): laps drawn on the zone's map for Herbalism and
-- Mining, each for a stretch of skill ("Loch Modan, 75 to 115"), or the caves to mine in. The
-- profession guide follows one (the one you chose, else the one you get to soonest, your faction's
-- first) and lists the others under the step, to switch (ProfGuide.lua, ns.GatherRouteCare).
local function DrawnRoute(skill, id)
  for _, r in ipairs(ns.gatherRoutes and ns.gatherRoutes[skill] or {}) do
    if r.id == id then return r end
  end
end

local drawnSpots = {}
local function DrawnSpots(route)
  if not route then return nil end
  local spots = drawnSpots[route]
  if not spots then
    spots = {}
    for x, y in route.path:gmatch("([%d%.]+),([%d%.]+)") do spots[#spots + 1] = { tonumber(x), tonumber(y) } end
    drawnSpots[route] = spots
  end
  return #spots > 0 and spots or nil
end

local function Fits(route, rank)
  return rank >= route.from and (rank < route.to or (route.to >= 300 and rank <= route.to))
end

function ns.DrawnRouteFits(skill, id, rank)
  local route = DrawnRoute(skill, id)
  return route ~= nil and rank ~= nil and Fits(route, rank)
end

-- "Loch Modan", "Teldrassil, the bigger loop to the north".
function ns.DrawnRouteName(route)
  local zone = ns.ZoneName(route.map) or "?"
  local note = route.note and L["GROUTE_NOTE_" .. route.note:upper()]
  return note and note:format(zone) or zone
end

-- The drawn routes for your skill now, outside the other faction's home: { route, mine (your
-- faction's or anyone's), distance (straight, yards; huge on another continent) }, yours first and
-- then the nearest.
function ns.DrawnRoutes(skill, rank)
  local list = {}
  if not rank then return list end
  local faction = Api.GetPlayerFaction()
  local pn, pw, pc = PlayerYards()
  for _, route in ipairs(ns.gatherRoutes and ns.gatherRoutes[skill] or {}) do
    if Fits(route, rank) and not (ns.IsEnemyHome and ns.IsEnemyHome(route.map, faction)) then
      local d = math.huge
      for _, s in ipairs(DrawnSpots(route) or {}) do
        d = math.min(d, DistanceTo({ mapID = route.map, x = s[1], y = s[2] }, pn, pw, pc))
      end
      list[#list + 1] = { route = route, mine = route.faction == nil or route.faction == faction, distance = d }
    end
  end
  table.sort(list, function(a, b)
    if a.mine ~= b.mine then return a.mine end
    return a.distance < b.distance
  end)
  return list
end

-- The spots of a gathering trip: its drawn route's, or its vein's or herb's in the zone.
local function TripSpots(trip)
  if trip.route then return DrawnSpots(DrawnRoute(trip.skill, trip.route)) end
  local kind = GATHER_KIND[trip.skill]
  return kind and RouteOf(NodeByName(kind, trip.node), trip.mapID)
end

local function MineBySkill(skill)
  for _, p in ipairs(Mine()) do
    if p.skill == skill then return p end
  end
end

-- The highest skill cap a profession trainer teaches (a trainer of the data, or its NPC ID): the
-- data's (by the title), corrected by what the rank on top of its window showed in the game
-- (GuideMeDB.trainerRanks[npc] = { max, min }, learned by ProfGuide.lua for every character).
local trainerOfNpc
function ns.TrainerCap(trainer)
  if type(trainer) ~= "table" then
    if not trainerOfNpc then
      trainerOfNpc = {}
      for _, t in ipairs(data.professionTrainers or {}) do trainerOfNpc[t.npc] = t end
    end
    trainer = trainerOfNpc[trainer]
  end
  if not trainer then return nil end
  local cap = trainer.upTo
  local seen = ns.db and ns.db.trainerRanks and ns.db.trainerRanks[trainer.npc]
  if seen then
    if seen.max and cap > seen.max then cap = seen.max end
    if seen.min and cap < seen.min then cap = seen.min end
  end
  return cap
end

-- The trainers of a profession of yours who teach up to `upTo` or more, nearest first (your
-- faction's, never in the other faction's home): { trainer, distance }.
function ns.ProfessionTrainers(skill, upTo)
  local faction = Api.GetPlayerFaction()
  local pn, pw, pc = PlayerYards()
  local list = {}
  for _, trainer in ipairs(data.professionTrainers or {}) do
    -- (lacks: the one rank this trainer does not teach)
    if trainer.skill == skill and ns.TrainerCap(trainer) >= upTo and trainer.lacks ~= upTo and ForFaction(trainer, faction) then
      list[#list + 1] = { trainer = trainer, distance = DistanceTo(trainer, pn, pw, pc) }
    end
  end
  table.sort(list, function(a, b) return a.distance < b.distance end)
  return list
end

-- The vendors of recipes of a profession, nearest first: { vendor, distance }.
function ns.RecipeVendors(skill)
  local faction = Api.GetPlayerFaction()
  local pn, pw, pc = PlayerYards()
  local list = {}
  for _, vendor in ipairs(ns.professionData and ns.professionData.recipes and ns.professionData.recipes[skill] or {}) do
    if ForFaction(vendor, faction) then
      list[#list + 1] = { vendor = vendor, distance = DistanceTo(vendor, pn, pw, pc) }
    end
  end
  table.sort(list, function(a, b) return a.distance < b.distance end)
  return list
end

-- The gathering route of the node to farm for a profession of yours, in a zone (when none is given,
-- of the advice's zones with a route, the one you get to soonest: 21/11/2026, from the Swamp of
-- Sorrows the guide sent you to Arathi, 17 min away, with Stranglethorn closer; a zone far above
-- your level only when no other has a route), from its spot nearest to you. Kept in
-- charDB.profTrip; true when there is one (ns.StartGatherRoute below also updates the guide; the
-- profession guide, ProfGuide.lua, makes it in the middle of an update).
-- With nodeName (its English name), that vein or herb instead of the advice's: a material a profession
-- guide's step needs (ProfGuide.lua), in its zones with a route outside the other faction's home.
function ns.MakeGatherRoute(skill, mapID, nodeName, routeID)
  local p = ns.charDB and MineBySkill(skill)
  -- A drawn route: the one asked for; else (no zone or vein asked for) the one you chose, while it
  -- fits your skill; else of the drawn routes for your skill, the one you get to soonest (your
  -- faction's first).
  if p and not nodeName and (routeID or not mapID) then
    local id = routeID
    if not id then
      local chosen = ns.charDB.gatherRouteChoice and ns.charDB.gatherRouteChoice[skill]
      if chosen and ns.DrawnRouteFits(skill, chosen, p.rank) then
        id = chosen
      else
        local here = Api.GetPlayerMapID()
        local px, py
        if here then px, py = Api.GetPlayerPosition(here) end
        local bestCost
        for _, entry in ipairs(ns.DrawnRoutes(skill, p.rank)) do
          local route = entry.route
          local spots = DrawnSpots(route)
          local pn, pw, pc = PlayerYards()
          local spot, straight = spots[1], math.huge
          for _, s in ipairs(spots) do
            local d = DistanceTo({ mapID = route.map, x = s[1], y = s[2] }, pn, pw, pc)
            if d < straight then spot, straight = s, d end
          end
          local cost = px and ns.SideTripCost and ns.SideTripCost(here, px, py, route.map, spot[1] / 100, spot[2] / 100)
          cost = cost or (straight < math.huge and straight) or 1e9
          if not entry.mine then cost = cost + 1e9 end
          -- (a lap first; a cave, with its monsters, is there to choose)
          if route.cave then cost = cost + 600 end
          if not bestCost or cost < bestCost then id, bestCost = route.id, cost end
        end
      end
    end
    local route = id and DrawnRoute(skill, id)
    local spots = DrawnSpots(route)
    if spots then
      local pn, pw, pc = PlayerYards()
      local index, best = 1, math.huge
      for i, s in ipairs(spots) do
        local d = DistanceTo({ mapID = route.map, x = s[1], y = s[2] }, pn, pw, pc)
        if d < best then index, best = i, d end
      end
      ns.charDB.profTrip = { kind = "gather", skill = skill, route = route.id, mapID = route.map, index = index }
      if ns.UpdateGatherOnRoute then ns.UpdateGatherOnRoute(ns.charDB.profTrip) end
      return true
    end
    if routeID then return false end
  end
  local advice
  if nodeName then
    local node = p and GATHER_KIND[skill] and NodeByName(GATHER_KIND[skill], nodeName)
    if not node then return false end
    local faction = Api.GetPlayerFaction()
    advice = { node = node, zones = {} }
    for i = 1, #(node.zones or {}) - 1, 2 do
      local zone = node.zones[i]
      if not (ns.IsEnemyHome and ns.IsEnemyHome(zone, faction)) then advice.zones[#advice.zones + 1] = { mapID = zone } end
    end
  else
    advice = p and ns.GatherAdvice(skill, p.rank, Api.GetPlayerLevel())
  end
  if not advice then return false end
  local node = advice.node
  if not mapID then
    local here = Api.GetPlayerMapID()
    local px, py
    if here then px, py = Api.GetPlayerPosition(here) end
    local pn, pw, pc = PlayerYards()
    local bestCost
    for _, z in ipairs(advice.zones) do
      local spots = RouteOf(node, z.mapID)
      if spots then
        local spot, straight = spots[1], math.huge
        for _, s in ipairs(spots) do
          local d = DistanceTo({ mapID = z.mapID, x = s[1], y = s[2] }, pn, pw, pc)
          if d < straight then spot, straight = s, d end
        end
        local cost = px and ns.SideTripCost and ns.SideTripCost(here, px, py, z.mapID, spot[1] / 100, spot[2] / 100)
        cost = cost or (straight < math.huge and straight) or 1e9
        if z.far then cost = cost + 1e9 end
        if not bestCost or cost < bestCost then mapID, bestCost = z.mapID, cost end
      end
    end
  end
  local spots = mapID and RouteOf(node, mapID)
  if not spots then return false end
  local pn, pw, pc = PlayerYards()
  local index, best = 1, math.huge
  for i, s in ipairs(spots) do
    local d = DistanceTo({ mapID = mapID, x = s[1], y = s[2] }, pn, pw, pc)
    if d < best then index, best = i, d end
  end
  ns.charDB.profTrip = { kind = "gather", skill = skill, node = node.name, mapID = mapID, index = index }
  if ns.UpdateGatherOnRoute then ns.UpdateGatherOnRoute(ns.charDB.profTrip) end
  return true
end

function ns.StartGatherRoute(skill, mapID)
  if not ns.MakeGatherRoute(skill, mapID) then return false end
  ns.charDB.trainerTrip = nil
  ns.Refresh()
  return true
end

function ns.StopProfessionTrip()
  if not ns.charDB then return end
  ns.charDB.profTrip = nil
  ns.Refresh()
end

-- The trip as a target where the class trainer's goes (Guide.lua): name, title (the stop's
-- line), detail, rowText (the line under the stop), mapID, x, y, step, and for a route the
-- spots ahead (places, for the maps). nil when there is none, or it no longer applies.
function ns.ProfessionTrip()
  local trip = Trip()
  if not trip then return nil end
  local p = MineBySkill(trip.skill)
  if not p then
    ns.charDB.profTrip = nil
    return nil
  end
  if trip.kind == "gather" and trip.route then
    local route = DrawnRoute(trip.skill, trip.route)
    local spots = DrawnSpots(route)
    if not spots then
      ns.charDB.profTrip = nil
      return nil
    end
    trip.index = math.min(math.max(trip.index or 1, 1), #spots)
    local spot = spots[trip.index]
    local label = ns.DrawnRouteName(route)
    local nodes = {}
    for _, n in ipairs(route.nodes) do nodes[#nodes + 1] = ns.Localized(n) or n end
    local detail = L.STOP_DRAWN_DETAIL:format(table.concat(nodes, ", "), p.name, p.rank, p.max)
    if route.cave then detail = detail .. "\n" .. L.STOP_DRAWN_CAVE end
    -- (on the route: just its line on the maps; away from it, the arrow takes you to its nearest
    -- spot: trip.onRoute, below)
    local title
    if route.cave then
      title = L.STOP_DRAWN_ROUTE:format(label, trip.index, #spots)
    elseif trip.onRoute then
      title = L.STOP_DRAWN_ON:format(label)
    else
      title = L.STOP_DRAWN_GOTO:format(label)
    end
    return {
      name = label, profTrip = true, gather = true, onRoute = trip.onRoute,
      title = title,
      detail = detail,
      rowText = L.ROW_ROUTE:format(nodes[1] or "?", ns.ZoneName(route.map) or "?"),
      arrowLabel = route.cave and L.ARROW_ROUTE:format(label, trip.index, #spots) or label,
      mapID = route.map, x = spot[1], y = spot[2],
      outline = { mapID = route.map, spots = spots, cave = route.cave },
      step = { action = "gather", map = route.map, x = spot[1], y = spot[2] },
    }
  end
  if trip.kind == "gather" then
    local kind = GATHER_KIND[trip.skill]
    local node = kind and NodeByName(kind, trip.node)
    local spots = node and RouteOf(node, trip.mapID)
    if not spots then
      ns.charDB.profTrip = nil
      return nil
    end
    trip.index = math.min(math.max(trip.index or 1, 1), #spots)
    local spot = spots[trip.index]
    local name = ns.Localized(node.name) or node.name
    local zone = ns.ZoneName(trip.mapID)
    local color = ns.NodeColor(node.skill, p.rank)
    return {
      name = name, profTrip = true, gather = true, onRoute = trip.onRoute,
      title = trip.onRoute and L.STOP_DRAWN_ON:format(name) or L.STOP_ROUTE:format(name, trip.index, #spots),
      detail = L.STOP_ROUTE_DETAIL:format(zone, p.name, p.rank, p.max) .. (color and "" or ("\n" .. L.STOP_ROUTE_GRAY)),
      rowText = L.ROW_ROUTE:format(name, zone),
      arrowLabel = L.ARROW_ROUTE:format(name, trip.index, #spots),
      mapID = trip.mapID, x = spot[1], y = spot[2],
      outline = { mapID = trip.mapID, spots = spots },
      step = { action = "gather", map = trip.mapID, x = spot[1], y = spot[2] },
    }
  end
  local name = ns.Localized(trip.name) or trip.name
  local title, detail
  if trip.kind == "trainer" then
    title = L.STOP_TRAINER:format(name)
    detail = L.STOP_PROF_TRAINER:format(p.name, p.rank, p.max, trip.upTo or p.max)
  else
    title = L.STOP_RECIPE_VENDOR:format(name)
    detail = L.STOP_RECIPE_DETAIL:format(trip.count or 0, p.name)
  end
  return {
    npc = trip.npc, name = name, profTrip = true, title = title, detail = detail,
    rowText = L.TRAINER_ROW_TRIP:format(name),
    mapID = trip.mapID, x = trip.x, y = trip.y,
    step = { action = "trainer", npc = trip.npc, map = trip.mapID, x = trip.x, y = trip.y },
  }
end

-- On the route or away from it (28/11/2026, the user: "nao precisa de seta nem de pontos, apenas a
-- linha, a menos que eu nao esteja na area, ai precisa da seta"): within ROUTE_IN yards of the
-- route's line you are on it (trip.onRoute: no arrow, just the line on the maps), until you are
-- ROUTE_OUT yards away; away from it, the arrow goes to its nearest spot. A cave keeps the arrow,
-- from cave to cave.
local ROUTE_IN, ROUTE_OUT = 150, 250 -- yards
local NEARER = 40 -- yards: the arrow moves to another spot when it is that much nearer

local routeYards = setmetatable({}, { __mode = "k" })
local function RouteYards(mapID, spots)
  local cached = routeYards[spots]
  if cached then return cached end
  local pts, continent = {}, nil
  for _, s in ipairs(spots) do
    local n, w, c = Api.MapToWorld(mapID, s[1] / 100, s[2] / 100)
    if not n then return nil end
    pts[#pts + 1] = { n, w }
    continent = c
  end
  cached = { pts = pts, continent = continent }
  routeYards[spots] = cached
  return cached
end

local function SegmentDistance(pn, pw, a, b)
  local dn, dw = b[1] - a[1], b[2] - a[2]
  local length = dn * dn + dw * dw
  local t = length > 0 and math.max(0, math.min(1, ((pn - a[1]) * dn + (pw - a[2]) * dw) / length)) or 0
  local n, w = a[1] + dn * t - pn, a[2] + dw * t - pw
  return math.sqrt(n * n + w * w)
end

-- Works trip.onRoute and trip.index out; true when either changed.
local function UpdateOnRoute(trip)
  local spots = TripSpots(trip)
  if not spots then return false end
  local yards = RouteYards(trip.mapID, spots)
  local pn, pw, pc = PlayerYards()
  if not (yards and pn) or (pc and yards.continent and pc ~= yards.continent) then
    local changed = trip.onRoute ~= nil
    trip.onRoute = nil
    return changed
  end
  local pts = yards.pts
  local route = trip.route and DrawnRoute(trip.skill, trip.route)
  local cave = route and route.cave
  local line, nearest, nearestD = math.huge, trip.index or 1, math.huge
  for i, a in ipairs(pts) do
    local d = math.sqrt((a[1] - pn) ^ 2 + (a[2] - pw) ^ 2)
    if d < nearestD then nearest, nearestD = i, d end
    if #pts > 1 then line = math.min(line, SegmentDistance(pn, pw, a, pts[i % #pts + 1])) end
  end
  local on = nil
  if #pts > 1 and not cave then on = line <= (trip.onRoute and ROUTE_OUT or ROUTE_IN) or nil end
  local changed = on ~= trip.onRoute
  trip.onRoute = on
  if on then return changed end
  local index = trip.index or 1
  local cur = pts[index]
  local curD = cur and math.sqrt((cur[1] - pn) ^ 2 + (cur[2] - pw) ^ 2) or math.huge
  if cave then
    -- (from cave to cave: the next one once you reach this one)
    if #pts > 1 and curD <= REACH_SPOT then
      trip.index = index % #pts + 1
      changed = true
    end
  elseif nearest ~= index and curD - nearestD > NEARER then
    trip.index = nearest
    changed = true
  end
  return changed
end
ns.UpdateGatherOnRoute = UpdateOnRoute

local routeTicker = CreateFrame("Frame")
local routeWait = 0
routeTicker:SetScript("OnUpdate", function(_, elapsed)
  routeWait = routeWait - elapsed
  if routeWait > 0 then return end
  routeWait = 0.5
  local trip = Trip()
  if not (trip and trip.kind == "gather") then return end
  if UpdateOnRoute(trip) then ns.Refresh() end
end)

-- At the trainer or vendor you were going to: the trip is done.
local tripEvents = CreateFrame("Frame")
for _, event in ipairs({ "TRAINER_SHOW", "MERCHANT_SHOW" }) do pcall(tripEvents.RegisterEvent, tripEvents, event) end
tripEvents:SetScript("OnEvent", function()
  local trip = Trip()
  if not (trip and trip.npc) then return end
  local kind, id = Api.GetDialogTarget()
  if kind == "npc" and id == trip.npc then ns.StopProfessionTrip() end
end)

-- The profession window's suggestions, kept for the Professions tab (Crafting.lua saves them).
function ns.SaveCraftAdvice(name, rank, max, advice)
  if not (ns.charDB and name) then return end
  ns.charDB.craftSeen = ns.charDB.craftSeen or {}
  local list = {}
  for i = 1, math.min(3, #advice) do
    list[i] = { name = advice[i].recipe.name, color = advice[i].recipe.color }
  end
  ns.charDB.craftSeen[name] = { rank = rank, max = max, list = list }
end

-- Reputation ---------------------------------------------------------------------------------

-- "+75 Timbermaw Hold, +25 Darnassus": what the quest gives, the factions the game can name.
function ns.RepText(guide, questID)
  local quest = questID and guide and guide.quests[questID]
  local rep = quest and quest.rep
  if not rep then return nil end
  local parts = {}
  for i = 1, #rep - 1, 2 do
    local name = Api.GetFactionName(rep[i])
    if name and rep[i + 1] > 0 then parts[#parts + 1] = L.REWARD_REP:format(rep[i + 1], name) end
    if #parts >= 2 then break end
  end
  if #parts == 0 then return nil end
  return table.concat(parts, ", ")
end

function ns.ProfessionDebugInfo()
  local out = {}
  for _, p in ipairs(Mine()) do out[#out + 1] = ("%d %s %d/%d"):format(p.skill, p.name, p.rank, p.max) end
  return { mine = table.concat(out, ", "),
    trip = ns.charDB and ns.charDB.profTrip, craftSeen = ns.charDB and ns.charDB.craftSeen,
    plan = ns.CraftPlanDebugInfo and ns.CraftPlanDebugInfo() or nil,
    guide = ns.ProfessionGuideDebugInfo and ns.ProfessionGuideDebugInfo() or nil }
end
