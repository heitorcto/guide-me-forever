-- guide.me: /gm audit. Checks every guide with the game's own world coordinates, which only
-- the client has: how long each move between two steps takes (with flights, tram and boats
-- when the next step is on another map), the worst moves, steps without a spot, and for
-- each zone segment the trip to the segment that would come next in the route.
-- One guide per frame so the game doesn't freeze. Results go to GuideMeDB.audit
-- (written to disk on /reload), to be read outside the game.

local _, ns = ...
local L, Api = ns.L, ns.Api

local WALK_SPEED = 7 -- yards per second, same as the travel planner
local WALK_FACTOR = 1.4
local LONG_MOVE_SECONDS = 8 * 60 -- a move between two steps longer than this is reported
local LONG_TRIP_SECONDS = 20 * 60 -- a trip to the next segment longer than this is reported
local WORST_SHOWN = 5

local function Minutes(seconds)
  return math.floor(seconds / 60 + 0.5)
end

-- Seconds to go from one step to the next, and how ("walk", "flight > tram > walk").
local function MoveSeconds(fromMap, from, toMap, to, level)
  if fromMap == toMap then
    local aNorth, aWest = Api.MapToWorld(fromMap, from.x / 100, from.y / 100)
    local bNorth, bWest = Api.MapToWorld(toMap, to.x / 100, to.y / 100)
    if not (aNorth and bNorth) then return nil end
    local yards = math.sqrt((aNorth - bNorth) ^ 2 + (aWest - bWest) ^ 2)
    return yards * WALK_FACTOR / WALK_SPEED, "walk"
  end
  local seconds, legs = ns.EstimateTravel(fromMap, from.x / 100, from.y / 100, toMap, to.x / 100, to.y / 100, level)
  return seconds, ns.DescribeLegs(legs)
end

local function StepLabel(guide, index)
  local step = guide.steps[index]
  return ("%d %s"):format(index, ns.ShortStep(guide, step))
end

local function AuditGuide(guide)
  local result = {
    id = guide.id,
    title = ns.GuideTitle(guide),
    steps = #guide.steps,
    noSpot = 0,
    unplaced = 0,
    moveMinutes = 0,
    estimatedMinutes = guide.minutes,
    longMoves = {},
  }
  local previous, previousMap, previousIndex
  for index, step in ipairs(guide.steps) do
    if not step.x then
      result.noSpot = result.noSpot + 1
    else
      local map = ns.StepMap(guide, step)
      if previous then
        -- Flights a character on the route would have at this quest's level.
        local quest = guide.quests[step.quest]
        local level = quest and quest.level and quest.level > 0 and quest.level or guide.entryLevel or guide.minLevel
        local seconds, how = MoveSeconds(previousMap, previous, map, step, level)
        if not seconds then
          result.unplaced = result.unplaced + 1
        else
          result.moveMinutes = result.moveMinutes + seconds / 60
          if seconds >= LONG_MOVE_SECONDS then
            result.longMoves[#result.longMoves + 1] = {
              minutes = Minutes(seconds), how = how,
              from = StepLabel(guide, previousIndex), to = StepLabel(guide, index),
            }
          end
        end
      end
      previous, previousMap, previousIndex = step, map, index
    end
  end
  result.moveMinutes = Minutes(result.moveMinutes * 60)
  result.last = previous and { map = previousMap, x = previous.x, y = previous.y }
  return result
end

-- The trip from the end of a zone segment to the segment that fits the level you leave it at.
local function NextTrip(guide, result, zoneGuides)
  if not result.last then return nil end
  local level = guide.exitLevel or guide.maxLevel
  local best, bestSeconds, bestHow
  for _, other in ipairs(zoneGuides) do
    local low, high = other.entryLevel or other.minLevel, other.exitLevel or other.maxLevel
    local first = other.steps[1]
    if other.id ~= guide.id and first and first.x and level >= low - 1 and level <= high + 2 then
      local seconds, legs = ns.EstimateTravel(result.last.map, result.last.x / 100, result.last.y / 100,
        ns.StepMap(other, first), first.x / 100, first.y / 100, level)
      if seconds and (not best or seconds < bestSeconds) then
        best, bestSeconds, bestHow = other, seconds, ns.DescribeLegs(legs)
      end
    end
  end
  if not best then return { none = true } end
  return { to = ns.GuideTitle(best), minutes = Minutes(bestSeconds), how = bestHow }
end

local running = false

function ns.RunAudit()
  if running then return end
  running = true
  local guides = ns.GetGuideList()
  local zoneGuides = ns.GetGuideList("zone")
  local report = { time = date("%Y-%m-%d %H:%M:%S"), level = Api.GetPlayerLevel(), guides = {}, longMoves = {}, longTrips = {} }
  ns.db.audit = report
  ns.Print(L.AUDIT_START:format(#guides))

  local index = 0
  local frame = CreateFrame("Frame")
  frame:SetScript("OnUpdate", function(self)
    index = index + 1
    local guide = guides[index]
    if guide then
      local result = AuditGuide(guide)
      if guide.kind == "zone" then
        result.next = NextTrip(guide, result, zoneGuides)
        if result.next and result.next.minutes and result.next.minutes * 60 >= LONG_TRIP_SECONDS then
          report.longTrips[#report.longTrips + 1] = { from = result.title, to = result.next.to, minutes = result.next.minutes, how = result.next.how }
        end
      end
      for _, move in ipairs(result.longMoves) do
        report.longMoves[#report.longMoves + 1] = { guide = result.title, minutes = move.minutes, how = move.how, from = move.from, to = move.to }
      end
      report.guides[#report.guides + 1] = result
      return
    end

    -- Done: print the worst moves and trips.
    self:SetScript("OnUpdate", nil)
    running = false
    table.sort(report.longMoves, function(a, b) return a.minutes > b.minutes end)
    table.sort(report.longTrips, function(a, b) return a.minutes > b.minutes end)
    ns.Print(L.AUDIT_DONE:format(#report.guides, #report.longMoves, #report.longTrips))
    for i = 1, math.min(WORST_SHOWN, #report.longMoves) do
      local move = report.longMoves[i]
      ns.Print(("  |cffff9f40%d min|r  %s: %s -> %s (%s)"):format(move.minutes, move.guide, move.from, move.to, move.how))
    end
    for i = 1, math.min(WORST_SHOWN, #report.longTrips) do
      local trip = report.longTrips[i]
      ns.Print(("  |cffff9f40%d min|r  %s -> %s (%s)"):format(trip.minutes, trip.from, trip.to, trip.how or "?"))
    end
    ns.Print(L.AUDIT_SAVED)
  end)
end
