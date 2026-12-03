-- guide.me: floors. The map has only x and y, so a target right above or below you looks like
-- "you're here", and the way in or out of a building (Passages.lua) can be the door on another
-- floor (13/11/2026, Booty Bay: inside the inn by Krazek, Fleet Master Seahorn on the balcony a
-- few steps up, and the guide sent you out by the inn's door below). So heights:
--   * of the targets: where the NPC or object stands (Data/Heights.lua, from the
--     game's buildings: only spawns on a building's floor), or, better, the
--     height you stood at when you talked to it (GuideMeDB.targetSpots, when the game gives it);
--   * yours: the game's (UnitPosition's third value, when the client gives it, Api.GetPlayerHeight:
--     the Forever client doesn't, its z is 0); else followed over the floors of the places where
--     NPCs stand on upper floors (Floors.lua, ns.TrackedHeight); else the height of the NPC or
--     object you last talked to, while you stay by it.
-- A target on another floor close by: "It's on the floor above: go up the stairs" (Passages.lua
-- turns it into the way to go), and the arrow doesn't call it "You're here" while you are on
-- another floor. With the game's height, the stairs are learned as you walk them (Passages.lua).

local _, ns = ...
local Api = ns.Api

local LEVEL = 2 -- yards: another floor (a few steps up or down, or more)
local NEAR = 35 -- yards on the map: closer than this, the floor tells the way
local LEAVE_NEAR = 45 -- yards: a remembered floor (below) is dropped farther than this
local MATCH = 25 -- yards: a spawn this close to the step's spot is the one in the guide
local ANCHOR_REACH = 12 -- yards from where you talked: farther, its height is no longer yours
local STEEP = 0.5 -- the game's height, a target not on a building: rising this much per yard is a floor

ns.FLOOR_LEVEL = LEVEL

-- Data -------------------------------------------------------------------------------------

local spawnCache = {} -- ["npc:2487"] = { { continent, north, west, z, flags }, ... } or false

local function Spawns(kind, id)
  local key = kind .. ":" .. id
  local hit = spawnCache[key]
  if hit ~= nil then return hit end
  local text = ns.HEIGHT_DATA and ns.HEIGHT_DATA[kind]
  local list = false
  local at = text and text:find("\n" .. id .. " ", 1, true)
  if at then
    local numbers = {}
    for n in text:match("[^\n]*", at + 1):gmatch("%S+") do numbers[#numbers + 1] = tonumber(n) end
    list = {}
    for i = 2, #numbers - 4, 5 do
      list[#list + 1] = { continent = numbers[i], north = numbers[i + 1], west = numbers[i + 2],
        z = numbers[i + 3], flags = numbers[i + 4] }
    end
  end
  spawnCache[key] = list
  return list
end

-- The spawn of an NPC or object nearest a place in yards (within MATCH), or nil.
local function SpawnNear(kind, id, continent, north, west)
  local list = id and Spawns(kind, id)
  if not list then return nil end
  local best, bestD = nil, MATCH * MATCH
  for _, spawn in ipairs(list) do
    if spawn.continent == continent then
      local d = (spawn.north - north) ^ 2 + (spawn.west - west) ^ 2
      if d <= bestD then best, bestD = spawn, d end
    end
  end
  return best
end

local function Upper(flags) return flags and flags % 2 == 1 or false end
local function Indoors(flags) return flags and math.floor(flags / 2) % 2 == 1 or false end

-- What a step's target is: "npc", id or "object", id (nil for an area).
local function TargetOf(step)
  if not step or step.action == "complete" or step.action == "level" then return nil end
  if step.npc then return "npc", step.npc end
  if step.object then return "object", step.object end
  return nil
end

-- Your height ------------------------------------------------------------------------------

local anchor -- { z, flags, continent, north, west, indoors, key }: the last thing you talked to

local function PlayerWorld()
  local mapID = Api.GetPlayerMapID()
  if not mapID then return nil end
  local x, y = Api.GetPlayerPosition(mapID)
  if not x then return nil end
  return Api.MapToWorld(mapID, x, y)
end

-- Your height in yards and where it comes from ("game"; "track": followed over the floors,
-- Floors.lua; "talk": the NPC or object you last talked to, while you are by it), or nil.
function ns.PlayerHeight()
  local z = Api.GetPlayerHeight()
  if z then
    -- (the first real height seen, for /gm debug: the client gives it)
    if ns.db and not ns.db.heightSeen then ns.db.heightSeen = date("%Y-%m-%d %H:%M") end
    return z, "game"
  end
  local tracked = ns.TrackedHeight and ns.TrackedHeight()
  if tracked then return tracked, "track" end
  if not anchor then return nil end
  local north, west, continent = PlayerWorld()
  if not north or continent ~= anchor.continent then return nil end
  if (north - anchor.north) ^ 2 + (west - anchor.west) ^ 2 > ANCHOR_REACH * ANCHOR_REACH then return nil end
  if Api.IsIndoors() ~= anchor.indoors then return nil end
  return anchor.z, "talk", anchor
end

-- You are talking to an NPC or an object (Passages.lua): its height is yours while you stay by
-- it. kind "npc" or "object".
function ns.NoteHeightAnchor(kind, id)
  local north, west, continent = PlayerWorld()
  if not north then return end
  local spawn = SpawnNear(kind, id, continent, north, west)
  local learned = ns.db and ns.db.targetSpots and ns.db.targetSpots[kind .. ":" .. id]
  local z = spawn and spawn.z or (learned and learned.z)
  if not z then
    anchor = nil
    return
  end
  -- (where the floors are followed, this settles yours: Floors.lua)
  if ns.FloorHint then ns.FloorHint(z) end
  anchor = { z = z, flags = spawn and spawn.flags or 0, continent = continent, north = north, west = west,
    indoors = Api.IsIndoors(), key = kind .. ":" .. id }
end

-- A step's target ----------------------------------------------------------------------------

-- Where a step's target stands in height: { z, upper, indoors, source = "game" | "data" }, or
-- nil. "game": the height you stood at talking to it (GuideMeDB.targetSpots); "data": its spawn
-- in Data/Heights.lua (on a building's floor, so upper and indoors are known).
local heightCache = {} -- the last step asked: { step, spotZ, result } (asked twice a second)

function ns.TargetHeight(guide, step)
  local kind, id = TargetOf(step)
  if not (kind and step.x and step.y) then return nil end
  local spot = ns.db and ns.db.targetSpots and ns.db.targetSpots[kind .. ":" .. id]
  local spotZ = spot and spot.z
  if heightCache.step == step and heightCache.guide == guide and heightCache.spotZ == spotZ then
    return heightCache.result
  end
  local result = ns.TargetHeightNow(guide, step, kind, id, spot)
  heightCache.step, heightCache.guide, heightCache.spotZ, heightCache.result = step, guide, spotZ, result
  return result
end

function ns.TargetHeightNow(guide, step, kind, id, spot)
  local north, west, continent = Api.MapToWorld(ns.StepMap(guide, step), step.x / 100, step.y / 100)
  if not north then return nil end
  local spawn = SpawnNear(kind, id, continent, north, west)
  if spot and spot.z and spot.mapID then
    local sn, sw, sc = Api.MapToWorld(spot.mapID, spot.x / 100, spot.y / 100)
    if sn and sc == continent and (sn - north) ^ 2 + (sw - west) ^ 2 <= MATCH * MATCH then
      return { z = spot.z, upper = spawn and Upper(spawn.flags) or false, indoors = spawn and Indoors(spawn.flags),
        building = spawn ~= nil, source = "game", north = north, west = west, continent = continent }
    end
  end
  if not spawn then return nil end
  return { z = spawn.z, upper = Upper(spawn.flags), indoors = Indoors(spawn.flags), building = true,
    source = "data", north = north, west = west, continent = continent }
end

-- The floor a step's target is on, seen from where you are: nil (not close, or not known), or
-- { dir = "up" | "down" | "same", dz (yards, + above you), flat (yards on the map), source,
-- tz (the target's height) }.
-- "same" only with the game's height (Passages.lua then looks at the doors' floors).
-- A floor seen by the NPC you talked to stays while you walk to the stairs (sticky), until you
-- step outside or in as the target is, get away, or the step changes.
local sticky -- { key, dir, dz, north, west, continent, indoors }

function ns.FloorFor(guide, step, indoors)
  local target = ns.TargetHeight(guide, step)
  if not target then
    sticky = nil
    return nil
  end
  local key = TargetOf(step) .. ":" .. (step.npc or step.object) .. "@" .. step.x .. "," .. step.y
  if sticky and sticky.key ~= key then sticky = nil end
  local north, west, continent = PlayerWorld()
  if not north or continent ~= target.continent then return nil end
  local flat = math.sqrt((north - target.north) ^ 2 + (west - target.west) ^ 2)
  if indoors == nil then indoors = Api.IsIndoors() end
  local z, source, from = ns.PlayerHeight()
  if not z then
    -- You walked off from where you talked: what it said holds, until you are out (or in) as
    -- the target is, or away.
    if sticky and flat <= LEAVE_NEAR and not (target.source == "data" and indoors == target.indoors) then
      return { dir = sticky.dir, dz = sticky.dz, flat = flat, source = "talk", tz = target.z }
    end
    sticky = nil
    return nil
  end
  if flat > NEAR then
    sticky = nil
    return nil
  end
  local dz = target.z - z
  if math.abs(dz) < LEVEL then
    sticky = nil
    return source ~= "talk" and { dir = "same", dz = dz, flat = flat, source = source, tz = target.z } or nil
  end
  -- A floor, or just a slope? From the NPC you talked to, only in a building with floors (one
  -- of the two on an upper floor). With the game's height or the followed one: on or in a
  -- building, or steep.
  local floor
  if source ~= "talk" then
    floor = target.building or indoors or math.abs(dz) >= STEEP * flat
  else
    floor = target.upper or (from and Upper(from.flags))
  end
  if not floor then return nil end
  local dir = dz > 0 and "up" or "down"
  if source == "talk" then sticky = { key = key, dir = dir, dz = dz } end
  return { dir = dir, dz = dz, flat = flat, source = source, tz = target.z }
end

-- Whether a floor can come up now (Passages.lua looks again twice a second only then, to make
-- no garbage elsewhere): you are near the NPC you last talked to, or a floor is remembered.
-- (With the game's height, Passages.lua always looks.) mapID, x, y: where you are, in percent.
function ns.FloorWatch(mapID, x, y)
  if sticky or (ns.InFloorArea and ns.InFloorArea()) then return true end
  if not anchor then return false end
  local north, west, continent = Api.MapToWorld(mapID, x / 100, y / 100)
  return (north and continent == anchor.continent
    and (north - anchor.north) ^ 2 + (west - anchor.west) ^ 2 <= LEAVE_NEAR * LEAVE_NEAR) or false
end

-- For /gm debug.
function ns.HeightDebugInfo()
  local info = {}
  local y, x, z, instance = Api.GetUnitPosition()
  info.unitPosition = { y = y, x = x, z = z, instance = instance }
  info.gameHeight = Api.GetPlayerHeight()
  info.seen = ns.db and ns.db.heightSeen
  local pz, source = ns.PlayerHeight()
  info.you = pz and { z = pz, source = source } or nil
  info.anchor = anchor
  info.indoors = Api.IsIndoors()
  local state = ns.current
  if state and state.guide and state.step then
    local target = ns.TargetHeight(state.guide, state.step)
    info.target = target and { z = target.z, upper = target.upper, indoors = target.indoors, source = target.source } or nil
    info.floor = ns.FloorFor(state.guide, state.step)
  end
  info.passage = state and state.passage and { kind = state.passage.kind, floor = state.passage.floor,
    stairs = state.passage.stairs } or nil
  info.stairs = ns.db and ns.db.passages and ns.db.passages.stairs and #ns.db.passages.stairs or 0
  info.data = ns.HEIGHT_DATA and true or false
  -- Followed over the floors (Floors.lua): the area, the cell's floors, yours and how.
  info.track = ns.FloorDebugInfo and ns.FloorDebugInfo() or nil
  -- The game's navigation (C_Navigation): its 3D distance to the super-tracked quest, beside the
  -- flat distance to the arrow's target (if they differ, the heights differ; the quest's point
  -- can be another place than the arrow's, so it is only a hint).
  local navDistance, navExists = Api.GetNavigationDistance()
  local target = ns.GetNavTarget and ns.GetNavTarget()
  local flat = target and ns.GetTargetInfo and ns.GetTargetInfo(target)
  info.navigation = { exists = navExists, distance = navDistance, flat = flat,
    superTracked = Api.GetSuperTrackedQuest and Api.GetSuperTrackedQuest() or nil }
  return info
end
