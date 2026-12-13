-- guide.me: the arrow. A separate frame, draggable anywhere on the screen, that points
-- to the current step, turns from green (ahead) to red (behind) and shows the distance.
-- While you are a ghost it points to your corpse instead, then goes back to the step.
-- When the next move is the hearthstone, a button that uses it takes the arrow's place.
-- The pointer, the distance and the text under it each have their own size (Navigation tab).

local _, ns = ...
local L, Api = ns.L, ns.Api
local C, MEDIA = ns.COLORS, ns.MEDIA

-- Sizes at 100%. The options scale the pointer, the distance and the text under it each on
-- its own (arrowSize, arrowDistanceSize and arrowTextSize, in percent: ApplySizes).
local SIZE = 72
local DISTANCE_FONT_SIZE = 15
local LABEL_FONT_SIZE = 12
local LABEL_WIDTH = 210 -- the text under the distance wraps to a second line past this
local LABEL_LINES = 2
local FRAME_WIDTH = 110 -- what you grab to drag the arrow: the pointer and the distance
local DISTANCE_ROOM = 40
local PREVIEW_SECONDS = 2 -- the arrow stays in front of the options this long after a change
local SAMPLE_YARDS = 55 -- the distance shown in the preview when there is nowhere to go
local UNIT_CODE = "|cffbbbbc2" -- C.dim, for "m" / "jardas" after the number
local QUEST_CODE = "|cffffd100" -- C.quest, for the quest's name in the text under the arrow
local TICK = 0.03 -- seconds between updates, smooth enough for turning
-- Yards from a quest giver: about where you can talk to them (14/11/2026, the user: at 12 the
-- arrow said "you're here" some 15 m from the hippogryph master in Astranaar, "muito rápido").
local ARRIVE_NPC = 6
local ARRIVE_AREA = 35 -- yards from the middle of an objective area (less in a building: ns.HintOnSpot)
local ARRIVE_CORPSE = 30 -- yards: close enough to resurrect
local MAX_PARENT_MAPS = 4
local TWO_PI = 2 * math.pi

-- Inside the guide window ("arrowDocked", 24/11/2026, the user: the arrow "anexada a essa
-- janelinha... dentro, de uma forma que fique uma coisa única"): a band under the window's title
-- bar, the pointer in a dark round well on the left (the hearthstone's disc takes its place, the
-- same size) and the distance and where to go beside it, in the window's colours. It moves,
-- fades and hides with the window; dragging it drags the window.
local DOCK_SIZE = 40 -- the pointer at 100% (the size option scales it, as outside)
local DOCK_PAD = 6 -- round the pointer, inside its well
local DOCK_GAP = 10 -- between the well and the texts
local docked = false

-- Targets ---------------------------------------------------------------------------
-- A target is { mapID, x, y (0..1), label, arriveAt (yards), corpse }.

local FOCUS_MARGIN = 15 -- yards: another objective of the stop takes the arrow when this much nearer
local lastFocus -- the step of the stop the arrow last took you to

local PASSAGE_LABEL = { enter = L.ARROW_ENTER, leave = L.ARROW_LEAVE, up = L.ARROW_UP, down = L.ARROW_DOWN }

-- A thing found in more than one place (the route's "multiple locations": step.alts holds the
-- other places after the step's own x, y; 14/11/2026, the Syndicate Documents in Alterac: the
-- user found nothing at the first place, and the documents were at the second). The arrow takes
-- you to the nearest place not looked at yet; a place reached while its quest is still to take
-- has been looked at, and the arrow goes on. When all of them have been, they count again (the
-- thing may have come back). A step of the place done (the thing was where you stood): that place
-- stays the target for the step's other quests.
local ALT_REACH = 15 -- yards: a place this close has been looked at
local altSeen = {} -- [k] = true for the places looked at (0: the step's own); key, index, at, found
local altProbe = {}

local function AltPlace(state, step, mapID)
  local key = ("%s:%.1f:%.1f"):format(tostring(mapID), step.x, step.y)
  if altSeen.key ~= key then
    for k in pairs(altSeen) do altSeen[k] = nil end
    altSeen.key = key
  end
  local alts = step.alts
  local function Place(k)
    if k == 0 then return step.x / 100, step.y / 100 end
    return alts[2 * k - 1] / 100, alts[2 * k] / 100
  end
  if altSeen.index and altSeen.index ~= state.index and altSeen.at then altSeen.found = altSeen.at end
  altSeen.index = state.index
  if altSeen.found then return Place(altSeen.found) end
  local count = 1 + math.floor(#alts / 2)
  local seen, best, bestD = 0, nil, math.huge
  for k = 0, count - 1 do
    altProbe.mapID, altProbe.x, altProbe.y = mapID, Place(k)
    local dNorth, dWest, inYards = ns.GetTargetOffset(altProbe)
    local d = dNorth and inYards and math.sqrt(dNorth * dNorth + dWest * dWest)
    if d and d <= ALT_REACH then
      altSeen[k], altSeen.at = true, k
    end
    if altSeen[k] then seen = seen + 1 end
  end
  if seen >= count then
    -- all looked at: all of them again, but the one you are at
    for k = 0, count - 1 do altSeen[k] = nil end
    if altSeen.at then altSeen[altSeen.at] = true end
  end
  for k = 0, count - 1 do
    if not altSeen[k] then
      altProbe.mapID, altProbe.x, altProbe.y = mapID, Place(k)
      local dNorth, dWest = ns.GetTargetOffset(altProbe)
      local d = dNorth and math.sqrt(dNorth * dNorth + dWest * dWest) or math.huge
      if not best or d < bestD then best, bestD = k, d end
    end
  end
  return Place(best or 0)
end

-- The route's ways in and out (step.via: "Run down the stairs", "Jump
-- down the hole inside the cave"...; 19/11/2026, the user at Apprentice Claire, downstairs in the
-- cave under Sunnyglade: "it's confusing when the guide doesn't say where the way in is"): points
-- to go through before the step's own spot, in order, each { x, y, kind, when, yards }. A point is
-- passed once you come within its yards (kept in GuideMeCharDB.via for the stop: a /reload in the
-- cave doesn't send you back). `when` 1 (the route: "only if not indoors") doesn't count while you
-- are indoors, 2 ("only if indoors", leaving) while you are outdoors. None once you are indoors
-- close to the step's spot: you got there some other way. The point to go to now, { mapID, x, y,
-- kind, index }, or nil.
local VIA_NEAR_TARGET = 15 -- yards
local VIA_MIN_REACH, VIA_MAX_REACH = 6, 25 -- yards: the route's own "< N", within these
local viaProbe, viaGoal = {}, {}
function ns.ViaPoint(state)
  state = state or ns.current
  local guide, step = state and state.guide, state and state.step
  local via = step and step.via
  if not (guide and via and via[1]) or state.stepStatus ~= ns.PENDING then return nil end
  if state.travel or state.route or state.trainer or state.inInstance then return nil end
  local mapID = ns.StepMap(guide, step)
  local indoors = Api.IsIndoors()
  local key = ("%s:%s:%s,%s"):format(guide.id, tostring(state.stopIndex), via[1][1], via[1][2])
  local saved = ns.charDB and ns.charDB.via
  if not (saved and saved.key == key) then
    saved = { key = key, n = 1 }
    if ns.charDB then ns.charDB.via = saved end
  end
  if indoors and step.x then
    viaProbe.mapID, viaProbe.x, viaProbe.y = mapID, step.x / 100, step.y / 100
    local dNorth, dWest, inYards = ns.GetTargetOffset(viaProbe)
    if dNorth and inYards and dNorth * dNorth + dWest * dWest <= VIA_NEAR_TARGET * VIA_NEAR_TARGET then return nil end
  end
  for k = saved.n, #via do
    local p = via[k]
    if not ((p[4] == 1 and indoors) or (p[4] == 2 and not indoors)) then
      viaProbe.mapID, viaProbe.x, viaProbe.y = mapID, p[1] / 100, p[2] / 100
      local dNorth, dWest, inYards = ns.GetTargetOffset(viaProbe)
      local reach = math.min(VIA_MAX_REACH, math.max(VIA_MIN_REACH, p[5] or 10))
      -- (a swim to a dock: already closer to the target than the dock is, you are past it;
      -- 11/12/2026, on Alcaz Island the arrow sent you back to the dock)
      local beyond = false
      if p[3] == "swimto" and dNorth and inYards and step.x then
        local pn, pw = Api.MapToWorld(mapID, p[1] / 100, p[2] / 100)
        local tn, tw = Api.MapToWorld(mapID, step.x / 100, step.y / 100)
        viaGoal.mapID, viaGoal.x, viaGoal.y = mapID, step.x / 100, step.y / 100
        local yNorth, yWest = ns.GetTargetOffset(viaGoal)
        if pn and tn and yNorth then
          beyond = yNorth * yNorth + yWest * yWest < (pn - tn) ^ 2 + (pw - tw) ^ 2
        end
      end
      if beyond or (dNorth and inYards and dNorth * dNorth + dWest * dWest <= reach * reach) then
        saved.n = k + 1 -- passed
      else
        return { mapID = mapID, x = p[1] / 100, y = p[2] / 100, kind = p[3], index = k }
      end
    end
  end
  return nil
end

-- What to do at a way in or out ("Go down the stairs"), in the player's language.
function ns.ViaText(kind)
  return L["VIA_" .. tostring(kind):upper()] or L.VIA_PATH
end

-- The window shows the way in or out you are at: drawn again when it moves on to the next point.
local lastVia = 0
local function NoteVia(via)
  local index = via and via.index or 0
  if index ~= lastVia then
    lastVia = index
    Api.After(0, ns.NotifyGuideUpdate)
  end
end

-- A place of the stop's line you picked (ns.PickLine), its objective's when one; any without a pick.
local function Picked(state, place)
  if not state.picked then return true end
  return place.step == state.index and (not state.pickObj or not place.obj or place.obj == state.pickObj)
end

function ns.StepTarget(state)
  state = state or ns.current
  -- On the way to another zone, the arrow follows the route's current leg
  -- (nil on a taxi or when the hearthstone is the next move).
  if state.route then return state.route.target end
  local step = state.step
  if not (state.guide and step) then return nil end
  local hasPlaces = step.action == "complete" and not state.travel and state.places and #state.places > 0
  -- Something new to learn: your class trainer first (Trainer.lua), through its door if
  -- there is one (the door below is the trainer's then).
  local trainer = state.trainer
  local passage = state.passage
  if passage and not passage.x then passage = nil end -- ("here": no door, the target is the way)
  -- (on a gathering route, its line on the maps is the guide: no arrow, Professions.lua)
  if trainer and trainer.onRoute then return nil end
  if trainer and not passage then
    return {
      mapID = trainer.mapID,
      x = trainer.x / 100,
      y = trainer.y / 100,
      label = trainer.arrowLabel or trainer.title or L.STOP_TRAINER:format(trainer.name),
      arriveAt = ARRIVE_NPC,
      action = "accept",
    }
  end
  -- No place in the data and none marked by the game: nothing to point at.
  if not (step.x and step.y) and not hasPlaces and not trainer then return nil end
  -- The route's way in or out first ("Go down the stairs": ns.ViaPoint); never "You're here" at
  -- it (arriveAt -1): it is passed by coming close, and the arrow goes on to the next.
  local via = ns.ViaPoint(state)
  NoteVia(via)
  if via then
    return { mapID = via.mapID, x = via.x, y = via.y, label = ns.ViaText(via.kind), arriveAt = -1, action = step.action }
  end
  -- A wall in the way: first the door in (or the way out you came in by). Another floor: the
  -- stairs, or the target itself, never "You're here" from the floor above or below it
  -- (Heights.lua; arriveAt -1).
  if passage then
    return {
      mapID = passage.mapID,
      x = passage.x / 100,
      y = passage.y / 100,
      label = PASSAGE_LABEL[passage.kind] or L.ARROW_LEAVE,
      arriveAt = passage.floor and -1 or 6,
      floor = passage.floor,
      action = step.action,
    }
  end
  local stop = state.stop
  local label
  if state.travel then
    label = ns.TravelTitle(state.guide, step)
  elseif stop and stop.last > stop.first and step.action ~= "complete" then
    label = ns.StopTitle(state.guide, stop) -- "Talk to Rhag Garmason"
  else
    label = ns.ShortStep(state.guide, step, QUEST_CODE)
  end
  local target = {
    mapID = ns.StepMap(state.guide, step),
    x = step.x and step.x / 100,
    y = step.y and step.y / 100,
    label = label,
    arriveAt = (step.action == "complete" or step.action == "level") and ARRIVE_AREA or ARRIVE_NPC,
    action = step.action,
  }
  -- A reputation step (Reputation.lua): the place to farm, or whom to hand in to once you have
  -- enough for a hand-in.
  if step.action == "rep" then
    local map, x, y, talk = ns.RepStepSpot(state.guide, step)
    target.mapID, target.x, target.y = map, x and x / 100, y and y / 100
    target.arriveAt = talk and ARRIVE_NPC or ARRIVE_AREA
  end
  -- In more than one place: the nearest one not looked at yet (AltPlace).
  if step.alts and step.x and not state.travel and state.stepStatus == ns.PENDING then
    target.x, target.y = AltPlace(state, step, target.mapID)
  end
  -- Objectives: the nearest place where something is still left to do (as you finish one,
  -- the arrow moves on to the next). Without a place in the data, the one the game marks.
  -- Only the stop's lines that can be done now (state.stopFree, Guide.lua's OrderInStop); the
  -- line it was taking you to keeps the turn until another is FOCUS_MARGIN yards nearer.
  if hasPlaces then
    local nearest, best, kept, keptBest, margin = nil, math.huge, nil, math.huge, 0
    for _, place in ipairs(state.places) do
      if not (state.stopFree and place.step and not state.stopFree[place.step]) and Picked(state, place) then
        local dNorth, dWest, inYards = ns.GetTargetOffset(place)
        if inYards then margin = FOCUS_MARGIN end
        if dNorth then
          local d = math.sqrt(dNorth * dNorth + dWest * dWest)
          if d < best then nearest, best = place, d end
          if lastFocus and place.step == lastFocus and d < keptBest then kept, keptBest = place, d end
        end
      end
    end
    if kept and keptBest <= best + margin then nearest = kept end
    nearest = nearest or (not target.x and not state.picked and state.places[1])
    if nearest then
      target.mapID, target.x, target.y = nearest.mapID, nearest.x, nearest.y
      target.focusStep = nearest.step -- the quest of the stop the arrow is taking you to
      lastFocus = nearest.step
      -- (the text under the arrow names that quest, not the stop's first line)
      local focused = nearest.step and nearest.step ~= state.index and state.guide.steps[nearest.step]
      if focused and not state.travel then target.label = ns.ShortStep(state.guide, focused, QUEST_CODE) end
    end
  end
  if not target.x then return nil end
  -- Where it is, as the route says ("At the top of the tower"), under the text; and on one spot
  -- of a building, "you're here" only there, not at the edge of the objective area.
  if not state.travel and state.stepStatus == ns.PENDING then
    local focus = target.focusStep and target.focusStep ~= state.index and target.focusStep or nil
    target.hint = ns.StopHint(state.guide, state, focus)
    local spot = ns.HintOnSpot(target.hint)
    if spot and target.arriveAt > spot then target.arriveAt = spot end
  end
  return target
end

-- Where the hearthstone takes you when it is the next move, instead of a place to walk to:
-- the first leg of the way to another zone (Travel.lua), or back to a stop next to your inn
-- (ns.HearthBack). Nil otherwise, and while you are a ghost (the corpse first) or flying.
function ns.HearthPlace(state)
  state = state or ns.current
  if not state or Api.IsGhost() or Api.IsOnTaxi() then return nil end
  -- (the route plan's "hearth to X" step: the stone is the next move)
  if state.step and state.step.action == "hearth" and state.stepStatus == ns.PENDING and ns.TravelHearthPlace then
    return ns.TravelHearthPlace(state.step)
  end
  if state.route then return state.route.hearth end
  return state.hearth and state.hearth.place
end

-- The class teleport the next move casts instead of the stone (Travel.lua), or nil.
function ns.CastSpell(state)
  state = state or ns.current
  return state and state.route and state.route.cast or nil
end

-- The corpse, looked up on the player's map and then on its parent maps
-- (the graveyard can be in another zone).
local function CorpseTarget()
  local mapID = Api.GetPlayerMapID()
  for _ = 1, MAX_PARENT_MAPS do
    if not mapID then return nil end
    local x, y = Api.GetCorpsePosition(mapID)
    if x then
      return { mapID = mapID, x = x, y = y, label = L.UI_CORPSE, arriveAt = ARRIVE_CORPSE, corpse = true }
    end
    local info = Api.GetMapInfo(mapID)
    mapID = info and info.parentMapID
  end
  return nil
end

-- Where the arrow points right now: the place, or the next point of the trail or road there
-- when going straight would cross mountains (Paths.lua; then target.final is the place).
-- Worked out at most every NAV_EVERY seconds, or at once after the guide changes: the arrow and
-- the maps ask 30 times a second each, and each answer made new tables (about 400 KB of garbage
-- a second, 13/11/2026). The arrow still turns every frame, from the target it has.
local NavTarget
local NAV_EVERY = 0.2
local navTarget, navTime, navState, navFocus = nil, -math.huge, nil, nil
function ns.GetNavTarget()
  local now = Api.GetTime()
  if navState == ns.current and now - navTime < NAV_EVERY then return navTarget end
  local target = NavTarget()
  if target and ns.FollowPath then target = ns.FollowPath(target) end
  navTarget, navTime, navState = target, now, ns.current
  -- A stop with several quests: the window marks as the one to do now the quest whose place
  -- the arrow points at (the nearest; 13/11/2026, Desolace: the arrow went to the scorpids
  -- while the window had Kodo Roundup, far away, as the line to do).
  local focus = target and (target.final or target).focusStep
  if focus ~= navFocus then
    navFocus = focus
    if ns.UpdateWindow then ns.UpdateWindow() end
  end
  return target
end

-- The step of the stop the arrow is taking you to (see above), or nil.
function ns.FocusStep(state)
  if navState ~= state or not navTarget then return nil end
  return (navTarget.final or navTarget).focusStep
end

-- The next answer is worked out again (a death, a corpse, a hearthstone: things that change the
-- target without a guide update).
function ns.ForgetNavTarget() navTime = -math.huge end

-- Who only a ghost can see (Franclorn Forgewright, in Blackrock Mountain): dead near them with a
-- step of theirs to do, the arrow goes to them before the corpse.
local GHOST_NPCS = { [8888] = true }
local GHOST_YARDS = 1000

local function TalksToGhosts(corpse)
  local state = ns.current
  local guide, step = state and state.guide, state and state.step
  if not (guide and step and step.x and GHOST_NPCS[step.npc or 0] and state.stepStatus == ns.PENDING) then return false end
  local north, west, continent = Api.MapToWorld(ns.StepMap(guide, step), step.x / 100, step.y / 100)
  local cNorth, cWest, cContinent = Api.MapToWorld(corpse.mapID, corpse.x, corpse.y)
  return north ~= nil and cNorth ~= nil and continent == cContinent
    and (north - cNorth) ^ 2 + (west - cWest) ^ 2 <= GHOST_YARDS * GHOST_YARDS
end

NavTarget = function()
  if Api.IsGhost() then
    -- You died as the route said (a shortcut): the spirit healer, not the corpse.
    local skip = ns.DeathSkipTarget and ns.DeathSkipTarget()
    if skip and skip.x then
      return { mapID = skip.mapID, x = skip.x / 100, y = skip.y / 100, label = L.ARROW_SPIRIT_HEALER,
        arriveAt = ARRIVE_CORPSE }
    end
    local corpse = CorpseTarget()
    if corpse and not TalksToGhosts(corpse) then return corpse end
  end
  return ns.StepTarget()
end

-- Where you are, worked out once a frame (the arrow and the maps both ask, every frame).
local here = {}
local function Here()
  local now = Api.GetTime()
  if here.time ~= now then
    here.time = now
    here.map = Api.GetPlayerMapID()
    here.x, here.y = nil, nil
    here.north, here.west, here.continent = nil, nil, nil
    if here.map then
      here.x, here.y = Api.GetPlayerPosition(here.map)
      if here.x then here.north, here.west, here.continent = Api.MapToWorld(here.map, here.x, here.y) end
    end
  end
  return here
end

-- Your place in yards (north, west, continent) this frame, or nil (Markers.lua).
function ns.PlayerWorldNow()
  local h = Here()
  if not h.north then return nil end
  return h.north, h.west, h.continent
end

-- How far the target is from the player, in yards to the north and to the west.
-- The third value is false when only the direction is known (no world coordinates).

-- A target's place in yards, kept on it while it stays put.
local function TargetWorld(target)
  if target.arrowMap ~= target.mapID or target.arrowX ~= target.x or target.arrowY ~= target.y then
    target.arrowMap, target.arrowX, target.arrowY = target.mapID, target.x, target.y
    target.arrowNorth, target.arrowWest, target.arrowContinent = Api.MapToWorld(target.mapID, target.x, target.y)
  end
  return target.arrowNorth, target.arrowWest, target.arrowContinent
end

function ns.GetTargetOffset(target)
  if not target then return nil end
  local h = Here()
  local mapID = h.map
  if not mapID then return nil end
  local px, py = h.x, h.y
  if not px then return nil end

  local pNorth, pWest, pContinent = h.north, h.west, h.continent
  local tNorth, tWest, tContinent = TargetWorld(target)
  if pNorth and tNorth and pContinent == tContinent then
    return tNorth - pNorth, tWest - pWest, true
  end
  if mapID == target.mapID then
    return py - target.y, px - target.x, false
  end
  return nil
end

-- Distance in yards (nil when unknown) and the angle to the target relative to where
-- the player is facing (radians, counter-clockwise; nil when unknown).
function ns.GetTargetInfo(target)
  local dNorth, dWest, inYards = ns.GetTargetOffset(target)
  if not dNorth then return nil, nil end
  local distance = inYards and math.sqrt(dNorth * dNorth + dWest * dWest) or nil

  local facing = Api.GetPlayerFacing()
  local angle = facing and (math.atan2(dWest, dNorth) - facing) or nil
  return distance, angle
end

local function Mix(a, b, t)
  return a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t
end

-- Silver (the guide's accent) when the target is ahead, yellow to the side, red behind.
-- Green is kept for "you are there" (the landing). With a theme (Themes.lua): its accent, its
-- warning and its error colour.
local function DirectionColor(angle)
  local palette = ns.ThemePalette()
  -- (in the window, the colours made to read on its background)
  local side = docked and palette.warning or palette.side
  local behind = docked and palette.danger or palette.behind
  local off = math.abs((angle + math.pi) % TWO_PI - math.pi) / math.pi
  if off < 0.5 then return Mix(palette.ahead or palette.accent, side, off * 2) end
  return Mix(side, behind, (off - 0.5) * 2)
end

-- Frame -------------------------------------------------------------------------

local pointerSize, arrowScale, labelWidth = SIZE, 1, LABEL_WIDTH -- as the options set them
local hearthScale = 1 -- the hearthstone's disc: the pointer's size outside, the well's inside

local arrow = CreateFrame("Frame", "GuideMeArrow", UIParent)
arrow:SetSize(FRAME_WIDTH, SIZE + DISTANCE_ROOM) -- the arrow and the distance (the label can run past it)
arrow:SetFrameStrata("MEDIUM")
arrow:Hide()
ns.MakeDraggable(arrow, "arrow")

-- In the window: the dark disc the pointer turns on.
local well = arrow:CreateTexture(nil, "BACKGROUND")
well:SetTexture(MEDIA .. "circle")
well:Hide()

local pointer = arrow:CreateTexture(nil, "ARTWORK")
pointer:SetTexture(MEDIA .. "arrow")
pointer:SetSize(SIZE, SIZE)
pointer:SetPoint("TOP", 0, 0)

-- A soft shadow a little below the arrow, turning with it.
local pointerShadow = arrow:CreateTexture(nil, "BORDER")
pointerShadow:SetTexture(MEDIA .. "arrowshadow")
pointerShadow:SetSize(SIZE, SIZE)
pointerShadow:SetPoint("CENTER", pointer, "CENTER", 1, -2)
pointerShadow:SetAlpha(0.45)

-- "You're here": the arrow turns to point down, in green, and bobs gently over a flat green
-- ring on the ground, with a ripple spreading out from the ring every two seconds (the one
-- the map's dot has). Sizes are shares of the pointer's size, measured where its centre is.
local LAND = {
  arrow = 44 / 72, -- the landed arrow
  lift = 21.6 / 72, -- its centre above the ground
  bob = 4 / 72, -- how high it bobs (with animations on)
  ground = 16 / 72, -- the ground below the pointer's centre
  ringWidth = 50 / 72,
  ringHeight = 18 / 72, -- the ring is flat: seen from the side
  rippleGrow = 50 / 72, -- how much wider the ripple gets
  rippleFlat = 0.36, -- the ripple's height for its width
}
local BOB_SECONDS = 1.2

local landRipple = arrow:CreateTexture(nil, "BORDER", nil, -1)
landRipple:SetTexture(MEDIA .. "ripple")
local landRing = arrow:CreateTexture(nil, "BORDER")
landRing:SetTexture(MEDIA .. "ring")
landRing:SetVertexColor(C.done[1], C.done[2], C.done[3], 0.9)
local landShadow = arrow:CreateTexture(nil, "BORDER", nil, 1)
landShadow:SetTexture(MEDIA .. "arrowshadow")
landShadow:SetRotation(math.pi)
landShadow:SetAlpha(0.4)
local landArrow = arrow:CreateTexture(nil, "ARTWORK")
landArrow:SetTexture(MEDIA .. "arrow")
landArrow:SetRotation(math.pi) -- pointing down
landArrow:SetVertexColor(unpack(C.done))
local landing = { landRipple, landRing, landShadow, landArrow }
-- The bob is a few pixels: off the pixel grid it glides instead of stepping a pixel at a time.
for _, texture in ipairs(landing) do
  if texture.SetSnapToPixelGrid then texture:SetSnapToPixelGrid(false) end
  if texture.SetTexelSnappingBias then texture:SetTexelSnappingBias(0) end
end
local landed = false -- the landed arrow is showing (it then moves on every frame)

local function HideLanding()
  landed = false
  for _, texture in ipairs(landing) do texture:Hide() end
end
HideLanding()

-- The arrow's style (Navigation tab; ns.ARROW_STYLE in Themes.lua): a flat picture the game
-- turns, with its shadow, or a 3D sheet with a picture for each angle (its shadow drawn in).
-- Landed, a 3D arrow shows the picture that faces you, pointing down.
local style = ns.ARROW_STYLE.triangle

local function ApplyStyle()
  style = ns.ArrowStyle()
  pointer:SetTexture(MEDIA .. style.texture)
  landArrow:SetTexture(MEDIA .. style.texture)
  if style.frames then
    pointer:SetRotation(0)
    landArrow:SetRotation(0)
    ns.ShowArrowPicture(pointer, 0)
    ns.ShowArrowPicture(landArrow, style.frames / 2)
    pointerShadow:Hide()
    landShadow:Hide()
  else
    pointer:SetTexCoord(0, 1, 0, 1)
    landArrow:SetTexCoord(0, 1, 0, 1)
    landArrow:SetRotation(math.pi)
    pointerShadow:SetTexture(MEDIA .. style.shadow)
    landShadow:SetTexture(MEDIA .. style.shadow)
  end
end

-- The texts under the arrow: the distance in bold ("69 m", the unit in grey) and where to
-- go, on up to two lines instead of being cut, the quest's name in the game's quest yellow.
-- No dark patch behind them: just the text's own shadow, like the game's.
local caption = CreateFrame("Frame", nil, arrow)
caption:SetPoint("TOP", pointer, "BOTTOM", 0, 0)
caption:SetSize(1, 1)

local function CaptionText(size, font)
  local text = ns.Text(caption, size, C.text, nil, font)
  text:SetJustifyH("CENTER")
  text:SetShadowColor(0, 0, 0, 1)
  return text
end

local distanceText = CaptionText(DISTANCE_FONT_SIZE, ns.DISPLAY_FONT)
distanceText:SetPoint("TOP", caption, "TOP", 0, 0)

local label = CaptionText(LABEL_FONT_SIZE)
label:SetWidth(LABEL_WIDTH)
if label.SetMaxLines then label:SetMaxLines(LABEL_LINES) end

-- Under it, where the target is as the route says ("At the top of the tower"), in the warning
-- colour of the window's pin (14/11/2026, the user: the hint needed to stand out, "ou até
-- abaixo da seta"; the text alone, without the pin: "não tem necessidade" here). The short
-- form: the long hints keep only what comes before the colon.
local HINT_GAP = 2
local hintText = CaptionText(LABEL_FONT_SIZE)
hintText:SetTextColor(unpack(C.warning))
hintText:SetWidth(LABEL_WIDTH)
if hintText.SetMaxLines then hintText:SetMaxLines(1) end

local function HintCaption(hint)
  if not hint then return "" end
  local text = L["HINT_" .. hint:upper()]
  if not text then return "" end
  return text:match("^(.-)%s*:") or text
end

-- Fits the caption around the texts that are showing: under the pointer, centred, or in the
-- window, beside its well, on the left. Returns its height.
local placing = false -- the window is laying the band out (no need to ask it again)
local dockBand -- the band's height the window last laid out
local function LayoutCaption()
  local hasDistance = (distanceText:GetText() or "") ~= ""
  local hasLabel = (label:GetText() or "") ~= ""
  local hasHint = (hintText:GetText() or "") ~= ""
  local top, below = docked and "TOPLEFT" or "TOP", docked and "BOTTOMLEFT" or "BOTTOM"
  distanceText:ClearAllPoints()
  distanceText:SetPoint(top, caption, top, 0, 0)
  label:ClearAllPoints()
  if hasDistance then
    label:SetPoint(top, distanceText, below, 0, -1)
  else
    label:SetPoint(top, caption, top, 0, 0)
  end
  hintText:ClearAllPoints()
  if hasLabel then
    hintText:SetPoint(top, label, below, 0, -HINT_GAP)
  elseif hasDistance then
    hintText:SetPoint(top, distanceText, below, 0, -1)
  else
    hintText:SetPoint(top, caption, top, 0, 0)
  end
  local width, height = 0, 0
  if hasDistance then
    width = distanceText:GetStringWidth()
    height = distanceText:GetStringHeight()
  end
  if hasLabel then
    local wrappedWidth = label.GetWrappedWidth and label:GetWrappedWidth()
      or math.min(label:GetStringWidth(), labelWidth)
    width = math.max(width, wrappedWidth)
    height = height + (hasDistance and 1 or 0) + label:GetStringHeight()
  end
  if hasHint then
    width = math.max(width, math.min(hintText:GetStringWidth(), labelWidth))
    height = height + ((hasLabel or hasDistance) and HINT_GAP or 0) + hintText:GetStringHeight()
  end
  caption:SetSize(math.max(width, 1), math.max(height, 1))
  -- In the window, a band that grows or shrinks (a second line of text) lays the window out again.
  if docked and not placing and dockBand
    and math.max(pointerSize + 2 * DOCK_PAD, math.ceil(height)) ~= dockBand then
    ns.RelayoutWindow()
  end
  return height
end

-- About how long it takes at the speed you move now ("1 min"), or nil: not for the last
-- few seconds, and in round numbers so it doesn't flicker.
local TIME_FROM_SECONDS = 20
local function TimeTo(yards)
  if not ns.GetSetting("arrowTime") then return nil end
  local speed = Api.GetMoveSpeed()
  if not (yards and speed and speed > 0) then return nil end
  local seconds = yards / speed
  if seconds < TIME_FROM_SECONDS then return nil end
  if seconds < 60 then return L.UI_SECONDS:format(math.floor(seconds / 10 + 0.5) * 10) end
  return L.UI_MINUTES:format(math.floor(seconds / 60 + 0.5))
end

-- "69 m  1 min": the number in white, the unit and the time in grey.
local function Distance(yards)
  local text = ns.FormatDistance(yards)
  if not text then return "" end
  local number, unit = text:match("^(%d+)%s+(.+)$")
  local out = number and (number .. " " .. UNIT_CODE .. unit .. "|r") or text
  local time = TimeTo(yards)
  if time then out = out .. "  " .. UNIT_CODE .. time .. "|r" end
  return out
end

-- The hearthstone button -----------------------------------------------------------
-- When the next move is the hearthstone (ns.HearthPlace), a button that uses it takes the
-- arrow's place: one click and the stone is cast. Only the game's secure buttons can use an
-- item, and those can't be shown, hidden or moved during a fight. So the button lives on its
-- own, anchored to the screen (anchored to the arrow, it would lock the arrow in combat too),
-- follows the arrow out of combat and steps aside when a fight starts; meanwhile the arrow
-- shows the stone greyed out, "Use it after the fight".

local HEARTH_SIZE = 50
local PULSE_SECONDS = 1.6

-- A thin silver ring: the ring texture's band (r 23 to 30 of 64) is too thick, so a dark
-- disc covers its inner part and the icon fills that disc, right up to the ring. A share of
-- the size: about 1.4 px of silver at 36 px and 1.9 at 50.
local RING_COVER = 0.86

-- The look of guide.me's action buttons (the stone here, the quest item and the target in
-- Buttons.lua): a dark disc, the game's icon cut round and a silver ring. size: the disc.
function ns.RoundButtonLook(frame, size)
  local cover = math.floor(size * RING_COVER + 0.5)
  local iconSize = cover
  local look = {}
  look.size, look.iconSize = size, iconSize
  look.base = frame:CreateTexture(nil, "BORDER", nil, 0)
  look.base:SetTexture(MEDIA .. "circle")
  look.base:SetSize(size, size)
  look.base:SetPoint("CENTER")
  look.base:SetVertexColor(unpack(C.window))
  -- The ring under the icon, its inner part under a dark disc.
  look.ring = frame:CreateTexture(nil, "BORDER", nil, 1)
  look.ring:SetTexture(MEDIA .. "ring")
  look.ring:SetSize(size, size)
  look.ring:SetPoint("CENTER")
  look.ring:SetVertexColor(unpack(C.accent))
  look.cover = frame:CreateTexture(nil, "BORDER", nil, 2)
  look.cover:SetTexture(MEDIA .. "circle")
  look.cover:SetSize(cover, cover)
  look.cover:SetPoint("CENTER")
  look.cover:SetVertexColor(unpack(C.window))
  look.icon = frame:CreateTexture(nil, "ARTWORK")
  look.icon:SetSize(iconSize, iconSize)
  look.icon:SetPoint("CENTER")
  look.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) -- without the icon's own frame
  if frame.CreateMaskTexture and look.icon.AddMaskTexture then
    local mask = frame:CreateMaskTexture()
    mask:SetTexture(MEDIA .. "circle", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(look.icon)
    look.icon:AddMaskTexture(mask)
  end
  return look
end
local function HearthLook(frame)
  return ns.RoundButtonLook(frame, HEARTH_SIZE)
end

-- On the arrow, where the pointer is: the stone greyed out, while a fight keeps the button away.
local hearthIdle = CreateFrame("Frame", nil, arrow)
hearthIdle:SetSize(HEARTH_SIZE, HEARTH_SIZE)
hearthIdle:SetPoint("CENTER", pointer, "CENTER", 0, 0)
hearthIdle:Hide()
local idleLook = HearthLook(hearthIdle)
idleLook.icon:SetDesaturated(true)
idleLook.icon:SetAlpha(0.6)
idleLook.ring:SetVertexColor(unpack(C.muted))

local hearthButton = CreateFrame("Button", "GuideMeHearthButton", UIParent, "SecureActionButtonTemplate")
hearthButton:SetSize(HEARTH_SIZE, HEARTH_SIZE)
hearthButton:SetFrameStrata("MEDIUM")
hearthButton:SetFrameLevel(arrow:GetFrameLevel() + 10)
hearthButton:SetAttribute("type", "item")
hearthButton:SetAttribute("item", Api.HEARTHSTONE_ITEM)
-- Down and up: the game's secure buttons act on one of the two, as its "cast on key down"
-- option says, and ignore the other.
hearthButton:RegisterForClicks("LeftButtonUp", "LeftButtonDown")
hearthButton:Hide()
local buttonLook = HearthLook(hearthButton)

local hovered = false
-- What the button casts: the stone, or a class teleport (a spell ID; Travel.lua).
local buttonSpell
hearthButton:SetScript("OnEnter", function(self)
  hovered = true
  buttonLook.ring:SetVertexColor(unpack(C.text))
  buttonLook.ring:SetAlpha(1)
  -- The game's own tooltip of the stone ("Use: Returns you to <your inn>") or the spell.
  if GameTooltip then
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if buttonSpell and GameTooltip.SetSpellByID then
      GameTooltip:SetSpellByID(buttonSpell)
    else
      GameTooltip:SetHyperlink(Api.HEARTHSTONE_ITEM)
    end
    GameTooltip:Show()
  end
end)
hearthButton:SetScript("OnLeave", function(self)
  hovered = false
  buttonLook.ring:SetVertexColor(unpack(C.accent))
  if GameTooltip and GameTooltip:GetOwner() == self then GameTooltip:Hide() end
end)
hearthButton:HookScript("OnMouseDown", function()
  buttonLook.icon:SetSize(buttonLook.iconSize - 4, buttonLook.iconSize - 4)
end)
hearthButton:HookScript("OnMouseUp", function()
  buttonLook.icon:SetSize(buttonLook.iconSize, buttonLook.iconSize)
end)

-- Over the pointer's spot (worked out from the arrow's rectangle: the pointer is at its top).
-- With the arrow's scale, so its offsets are the arrow's own coordinates.
local placedX, placedY, placedScale
local function PlaceHearthButton()
  local x, y
  if docked then
    x, y = well:GetCenter() -- (in the arrow's coordinates, like its rectangle)
  else
    local left, bottom, width, height = arrow:GetRect()
    if left then x, y = left + width / 2, bottom + height - pointerSize / 2 end
  end
  if not x then return end
  -- (and as big as the arrow's size option makes the pointer; the offsets are in the
  -- button's own scale, hence divided by it)
  local scale = arrow:GetEffectiveScale() / UIParent:GetEffectiveScale() * hearthScale
  -- (in the window, above it: the window's level is higher than the arrow's own was)
  local level = arrow:GetFrameLevel() + 10
  if hearthButton:GetFrameLevel() ~= level then hearthButton:SetFrameLevel(level) end
  if x == placedX and y == placedY and scale == placedScale then return end
  placedX, placedY, placedScale = x, y, scale
  hearthButton:SetScale(scale)
  hearthButton:ClearAllPoints()
  hearthButton:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / hearthScale, y / hearthScale)
end

-- The stone and the arrow taking turns (15/11/2026, the user at Darnassus's auction house: "fica
-- piscando entre usar a pedra de regresso e a seta"; it didn't show again with the same
-- guide and home). Each change is kept with what decided it (GuideMeDB.hearthFlips, the last 30), to find
-- the cause in the game.
local FLIPS_KEPT = 30
local lastHearth = false
local function NoteHearthFlip(place)
  local now = place ~= nil
  if now == lastHearth then return end
  lastHearth = now
  if not ns.db then return end
  local state = ns.current or {}
  local route = state.route
  local mapID = Api.GetPlayerMapID()
  local x, y
  if mapID then x, y = Api.GetPlayerPosition(mapID) end
  local start, duration = Api.GetHearthstoneCooldownRaw()
  local odd, oddLast = Api.GetHearthstoneOddReads()
  ns.db.hearthFlips = ns.db.hearthFlips or {}
  local list = ns.db.hearthFlips
  list[#list + 1] = {
    at = date("%Y-%m-%d %H:%M:%S"), t = math.floor(Api.GetTime() * 10) / 10, place = place,
    travel = state.travel, routeHint = state.routeHint, route = route and route.title, routeHearth = route and route.hearth,
    routeSeconds = route and route.seconds and math.floor(route.seconds), stopHearth = state.hearth and state.hearth.place,
    guide = state.guide and state.guide.id, step = state.index, action = state.step and state.step.action,
    stepStatus = state.stepStatus, guideMap = state.mapID, map = mapID,
    x = x and math.floor(x * 1000) / 10, y = y and math.floor(y * 1000) / 10,
    cooldown = Api.GetHearthstoneCooldown(), cooldownStart = start, cooldownDuration = duration,
    stone = Api.HasHearthstone(), bind = Api.GetBindLocation(), keep = state.hearthKeep and math.floor(state.hearthKeep),
    ghost = Api.IsGhost(), taxi = Api.IsOnTaxi(), auction = ns.Auction and ns.Auction.state.open or nil,
    oddReads = odd, oddLast = oddLast,
  }
  while #list > FLIPS_KEPT do table.remove(list, 1) end
end

-- Shows the button while the stone is the next move and the arrow is up; follows the arrow
-- when it is dragged. Not during a fight (the fight's end calls it again).
local function SyncHearthButton(place)
  if Api.InCombatLockdown() then return end
  -- (IsVisible: in the window, the arrow is hidden with it)
  if place and arrow:IsVisible() then
    PlaceHearthButton()
    -- The stone or a class teleport: the button's action follows the route's first leg.
    local spell = ns.CastSpell()
    if spell ~= buttonSpell or not hearthButton:IsShown() then
      buttonSpell = spell
      local icon
      if spell then
        hearthButton:SetAttribute("type", "spell")
        hearthButton:SetAttribute("spell", Api.GetSpellName(spell) or spell)
        icon = Api.GetSpellIcon(spell) or Api.GetHearthstoneIcon()
      else
        hearthButton:SetAttribute("type", "item")
        hearthButton:SetAttribute("item", Api.HEARTHSTONE_ITEM)
        icon = Api.GetHearthstoneIcon()
      end
      buttonLook.icon:SetTexture(icon)
      idleLook.icon:SetTexture(icon)
    end
    if not hearthButton:IsShown() then
      hearthButton:Show()
    end
  elseif hearthButton:IsShown() then
    hearthButton:Hide()
  end
end

-- The colours of the texts: the arrow's own over the world; in the window, its theme's (the
-- colour codes in the texts too: the unit in grey, the quest's name in yellow).
local CODE_ROLES = { bbbbc2 = "dim", ffd100 = "quest", f2f2f2 = "text", ff6b6b = "mob", ["5eb8ff"] = "repeatable" }
local function Colour(role)
  if docked then return ns.ThemePalette()[role] or C[role] end
  return C[role]
end
local function Themed(text)
  if not docked or ns.CurrentTheme() == "grafite" then return text end
  local palette = ns.ThemePalette()
  return (text:gsub("|c(%x%x)(%x%x%x%x%x%x)", function(alpha, hex)
    local color = palette[CODE_ROLES[hex:lower()]]
    if not color then return nil end
    return ("|c%s%02x%02x%02x"):format(alpha, math.floor(color[1] * 255 + 0.5),
      math.floor(color[2] * 255 + 0.5), math.floor(color[3] * 255 + 0.5))
  end))
end

local shownLabel, shownDistance, shownHint
local function SetLabel(target)
  local text = target and target.label or ""
  -- (in the window the stop says where it is, with its pin)
  local hint = not docked and HintCaption(target and (target.final or target).hint) or ""
  if text == shownLabel and hint == shownHint then return end
  shownLabel, shownHint = text, hint
  label:SetText(Themed(text))
  -- (in the window, one quiet line: the stop under it says it in full)
  label:SetTextColor(unpack(Colour(target and target.corpse and "warning" or docked and "dim" or "text")))
  hintText:SetText(hint)
  LayoutCaption()
end

-- `arrived`: "You're here" in the landed arrow's green.
local function SetDistance(text, arrived)
  local key = (arrived and "+" or "-") .. text
  if key == shownDistance then return end
  shownDistance = key
  distanceText:SetText(Themed(text))
  distanceText:SetTextColor(unpack(Colour(arrived and "done" or "text")))
  LayoutCaption()
end

-- Sizes ---------------------------------------------------------------------------------
-- The pointer (with its shadow, the landed arrow and the hearthstone), the distance and
-- the text under it, each as big as its option says. Fonts get a new size instead of being
-- stretched, so the letters stay crisp.

local function Round(n)
  return math.floor(n + 0.5)
end

local function Scale(key)
  local percent = tonumber(ns.GetSetting(key)) or 100
  return math.max(ns.ARROW_SIZE_MIN, math.min(ns.ARROW_SIZE_MAX, percent)) / 100
end

-- The frame grows or shrinks around the pointer's top centre, which stays put on screen
-- (after a drag the frame can be anchored by any of its points).
local function ResizeFrame(width, height)
  if docked then return end -- (the window gives it its place and size: ns.PlaceDockedArrow)
  local left, bottom, oldWidth, oldHeight = arrow:GetRect()
  arrow:SetSize(width, height)
  if not left or (oldWidth == width and oldHeight == height) then return end
  arrow:ClearAllPoints()
  arrow:SetPoint("TOP", UIParent, "BOTTOMLEFT", left + oldWidth / 2, bottom + oldHeight)
  ns.SavePosition(arrow, "arrow")
end

local dockTextWidth -- in the window: the room beside the well (ns.PlaceDockedArrow)

local function ApplySizes()
  arrowScale = Scale("arrowSize")
  local distanceScale, textScale = Scale("arrowDistanceSize"), Scale("arrowTextSize")

  pointerSize = Round((docked and DOCK_SIZE or SIZE) * arrowScale)
  pointer:SetSize(pointerSize, pointerSize)
  pointerShadow:SetSize(pointerSize, pointerSize)
  landArrow:SetSize(Round(pointerSize * LAND.arrow), Round(pointerSize * LAND.arrow))
  landShadow:SetSize(Round(pointerSize * LAND.arrow), Round(pointerSize * LAND.arrow))
  landRing:SetSize(Round(pointerSize * LAND.ringWidth), Round(pointerSize * LAND.ringHeight))
  well:SetSize(pointerSize + 2 * DOCK_PAD, pointerSize + 2 * DOCK_PAD)
  hearthScale = docked and (pointerSize + 2 * DOCK_PAD) / HEARTH_SIZE or arrowScale
  hearthIdle:SetScale(hearthScale)
  placedScale = nil -- the hearthstone button follows on its next update

  ns.SetFont(distanceText, ns.DISPLAY_FONT, Round(DISTANCE_FONT_SIZE * distanceScale), "")
  ns.SetFont(label, ns.FONT, Round(LABEL_FONT_SIZE * textScale), "")
  labelWidth = docked and dockTextWidth or Round(LABEL_WIDTH * textScale)
  label:SetWidth(labelWidth)
  ns.SetFont(hintText, ns.FONT, Round(LABEL_FONT_SIZE * textScale), "")
  hintText:SetWidth(labelWidth)

  ResizeFrame(math.max(FRAME_WIDTH, pointerSize), pointerSize + Round(DISTANCE_ROOM * distanceScale))
  -- The texts again, so they are measured in their new size.
  distanceText:SetText(distanceText:GetText() or "")
  label:SetText(label:GetText() or "")
  hintText:SetText(hintText:GetText() or "")
  LayoutCaption()
  if docked then ns.RelayoutWindow() end -- (a bigger well, a taller band)
end

-- In the window -----------------------------------------------------------------------------
-- (what the band looks like: DOCK_SIZE above)

local UpdateArrow

-- The well and the texts' shadow in the window's theme (light themes have no text shadow).
local function DockColours()
  local palette = ns.ThemePalette()
  well:SetVertexColor(palette.header[1], palette.header[2], palette.header[3], 1)
  local shadow = docked and (palette.light and 0 or 0.8) or 1
  for _, text in ipairs({ distanceText, label, hintText }) do text:SetShadowColor(0, 0, 0, shadow) end
  shownLabel, shownDistance, shownHint = nil, nil, nil -- the texts again, in their colours
end

-- Called by the window as it lays itself out (UI.lua, Layout): puts the arrow at (x, y) of the
-- window, `width` wide, and returns the band's height; nil when the arrow isn't in the window or
-- has nowhere to point.
function ns.PlaceDockedArrow(window, x, y, width)
  if not docked or not arrow:IsShown() then
    dockBand = nil
    return nil
  end
  local wellSize = pointerSize + 2 * DOCK_PAD
  local textWidth = math.max(60, math.floor(width - wellSize - DOCK_GAP))
  if textWidth ~= dockTextWidth then
    dockTextWidth, labelWidth = textWidth, textWidth
    label:SetWidth(textWidth)
    hintText:SetWidth(textWidth)
  end
  placing = true
  local height = LayoutCaption()
  placing = false
  dockBand = math.max(wellSize, math.ceil(height))
  arrow:ClearAllPoints()
  arrow:SetPoint("TOPLEFT", window, "TOPLEFT", x, y)
  arrow:SetSize(width, dockBand)
  return dockBand
end

-- Into the window or back out on its own, as the option says.
local function ApplyDock()
  local window = ns.GuideWindow
  local want = ns.GetSetting("arrowDocked") and window ~= nil or false
  if want == docked then return end
  docked = want
  arrow:ClearAllPoints()
  pointer:ClearAllPoints()
  caption:ClearAllPoints()
  if docked then
    arrow:SetParent(window)
    arrow:SetFrameStrata(window:GetFrameStrata())
    arrow:SetFrameLevel(window:GetFrameLevel() + 6)
    arrow:SetPoint("TOPLEFT", window, "TOPLEFT", 0, 0) -- (ns.PlaceDockedArrow puts it in its place)
    arrow:EnableMouse(false) -- a drag on the band drags the window
    well:ClearAllPoints()
    well:SetPoint("LEFT", arrow, "LEFT", 0, 0)
    pointer:SetPoint("CENTER", well, "CENTER", 0, 0)
    caption:SetPoint("LEFT", well, "RIGHT", DOCK_GAP, 0)
  else
    arrow:SetParent(UIParent)
    arrow:SetFrameStrata("MEDIUM")
    arrow:SetAlpha(1)
    arrow:EnableMouse(true)
    ns.RestorePosition(arrow, "arrow", "TOP", "TOP", 0, -120)
    pointer:SetPoint("TOP", 0, 0)
    caption:SetPoint("TOP", pointer, "BOTTOM", 0, 0)
    if not Api.InCombatLockdown() then hearthButton:SetAlpha(1) end
  end
  -- (the frames on it, above the window's own when it is in it)
  caption:SetFrameLevel(arrow:GetFrameLevel() + 1)
  hearthIdle:SetFrameLevel(arrow:GetFrameLevel() + 2)
  well:SetShown(docked)
  if docked and not window.dockHooked then
    -- (the stone's button is on the screen: it goes when the window does)
    window.dockHooked = true
    window:HookScript("OnHide", function() if docked then SyncHearthButton(nil) end end)
  end
  for _, text in ipairs({ distanceText, label, hintText }) do text:SetJustifyH(docked and "LEFT" or "CENTER") end
  -- In the window, where to go on one line ending in "..." (the stop under it has it whole).
  label:SetWordWrap(not docked)
  if label.SetMaxLines then label:SetMaxLines(docked and 1 or LABEL_LINES) end
  dockBand = nil
  if not docked then arrow:SetSize(FRAME_WIDTH, SIZE + DISTANCE_ROOM) end
  DockColours()
  ApplySizes()
  ns.RelayoutWindow()
  if UpdateArrow then UpdateArrow() end
end

ns.OnSettingChanged(function(key)
  if ns.ARROW_SIZE_KEYS[key] then ApplySizes() end
  if key == "arrowStyle" then ApplyStyle() end
  if key == "arrowDocked" then ApplyDock() end
end)
ns.OnThemeChanged(function()
  if docked then DockColours() end
end)

-- Preview -------------------------------------------------------------------------------
-- The options panel can cover the arrow. While you change its sizes there (and for a moment
-- after), the arrow comes in front of the panel, with a sample when there is nowhere to go.
-- Clicks go through it to the panel meanwhile.

local previewing, previewHeld, previewUntil = false, false, 0
local SAMPLE = { sample = true, arriveAt = 0 }

-- `hold`: keep it in front until ns.ReleaseArrowPreview (while a slider is being dragged).
function ns.PreviewArrow(hold)
  previewHeld = hold and true or false
  previewUntil = Api.GetTime() + PREVIEW_SECONDS
  if not previewing then
    previewing = true
    arrow:SetFrameStrata("FULLSCREEN_DIALOG")
    arrow:EnableMouse(false)
  end
  if not arrow:IsShown() then
    arrow:Show()
    if docked then ns.RelayoutWindow() end -- (its band, with the sample, in the window)
  end
end

function ns.ReleaseArrowPreview()
  if previewHeld then
    previewHeld = false
    previewUntil = Api.GetTime() + PREVIEW_SECONDS
  end
end

local function EndPreviewWhenDue()
  if not previewing or previewHeld or Api.GetTime() < previewUntil then return end
  previewing = false
  if docked then
    arrow:SetFrameStrata(ns.GuideWindow:GetFrameStrata())
    arrow:SetFrameLevel(ns.GuideWindow:GetFrameLevel() + 6)
  else
    arrow:SetFrameStrata("MEDIUM")
    arrow:EnableMouse(true)
  end
  UpdateArrow()
end

-- The stone instead of the pointer: where it takes you in bold and, under it, what to do. The
-- button's ring breathes so it gets noticed (still when animations are off).
local hearthCaption = {}
local pulse = 0
local function ShowHearth(place, step)
  HideLanding()
  pointer:Hide()
  pointerShadow:Hide()
  local ready = hearthButton:IsShown()
  hearthIdle:SetShown(not ready)
  local spell = ns.CastSpell()
  if spell then
    hearthCaption.label = ready and L.ARROW_CAST:format(Api.GetSpellName(spell) or "?") or L.ARROW_HEARTH_COMBAT
  else
    hearthCaption.label = ready and L.ARROW_HEARTH or L.ARROW_HEARTH_COMBAT
  end
  SetLabel(hearthCaption)
  SetDistance(place)
  if ready and not hovered then
    local alpha = 1
    if ns.GetSetting("animations") then
      pulse = (pulse + step) % PULSE_SECONDS
      alpha = 0.7 + 0.3 * math.cos(pulse / PULSE_SECONDS * TWO_PI)
    end
    buttonLook.ring:SetAlpha(alpha)
  end
end

-- The landed arrow's bob and ripple, on every frame and by the clock (not every TICK), so the
-- small motion stays smooth at any frame rate.
local function MoveLanding()
  local groundY = -pointerSize * LAND.ground
  local lift = pointerSize * LAND.lift
  if ns.GetSetting("animations") then
    local phase = (Api.GetTime() % BOB_SECONDS) / BOB_SECONDS
    lift = lift + pointerSize * LAND.bob * (0.5 + 0.5 * math.cos(phase * TWO_PI))
  end
  landRing:SetPoint("CENTER", pointer, "CENTER", 0, groundY)
  landArrow:SetPoint("CENTER", pointer, "CENTER", 0, groundY + lift)
  landShadow:SetPoint("CENTER", pointer, "CENTER", 1, groundY + lift - 2)

  local spread, strength
  if ns.RippleNow then spread, strength = ns.RippleNow() end -- (in Markers.lua, loaded later)
  if spread then
    local width = pointerSize * (LAND.ringWidth + LAND.rippleGrow * spread)
    landRipple:SetSize(width, width * LAND.rippleFlat)
    landRipple:SetPoint("CENTER", pointer, "CENTER", 0, groundY)
    local green = ns.ThemePalette().landed
    landRipple:SetVertexColor(green[1], green[2], green[3], 0.8 * strength)
    landRipple:Show()
  else
    landRipple:Hide()
  end
end

local function ShowLanding()
  if not landed then
    landed = true
    for _, texture in ipairs(landing) do texture:ClearAllPoints() end
    local green = ns.ThemePalette().landed
    landRing:SetVertexColor(green[1], green[2], green[3], 0.9)
    landArrow:SetVertexColor(green[1], green[2], green[3], 1)
    landRing:Show()
    landArrow:Show()
    landShadow:SetShown(not style.frames)
  end
  MoveLanding()
end

local elapsed = 0
arrow:SetScript("OnUpdate", function(_, delta)
  if landed then MoveLanding() end
  elapsed = elapsed + delta
  if elapsed < TICK then return end
  local step = elapsed
  elapsed = 0

  EndPreviewWhenDue()
  if not arrow:IsShown() then return end

  local place = ns.HearthPlace()
  NoteHearthFlip(place)
  SyncHearthButton(place)
  -- In the window, the stone's button (on the screen, not in the window) fades with it.
  if docked and hearthButton:IsShown() then
    local alpha = arrow:GetEffectiveAlpha()
    if hearthButton:GetAlpha() ~= alpha then hearthButton:SetAlpha(alpha) end
  end
  if place then
    ShowHearth(place, step)
    return
  end
  hearthIdle:Hide()

  local target = ns.GetNavTarget()
  local distance, angle
  if not target and previewing then
    SAMPLE.label = L.ARROW_SAMPLE
    target, distance, angle = SAMPLE, SAMPLE_YARDS, 0
  else
    distance, angle = ns.GetTargetInfo(target)
  end
  SetLabel(target)
  -- (in the preview the pointer shows even where the way is unknown, pointing ahead)
  if previewing and not angle then angle = 0 end

  if target and distance and distance <= target.arriveAt then
    pointer:Hide()
    pointerShadow:Hide()
    ShowLanding()
    SetDistance(L.UI_ARRIVED, true)
  elseif angle then
    HideLanding()
    pointer:Show()
    if style.frames then
      ns.ShowArrowPicture(pointer, ns.ArrowPictureFor(angle))
    else
      pointerShadow:Show()
      pointer:SetRotation(angle)
      pointerShadow:SetRotation(angle)
    end
    pointer:SetVertexColor(DirectionColor(angle))
    -- (on a trail: what is left of the way, not the straight line)
    SetDistance(Distance(distance and distance + (target.pathRest or 0)))
  else
    -- Facing or position unknown (for example inside an instance).
    HideLanding()
    pointer:Hide()
    pointerShadow:Hide()
    SetDistance(Distance(distance))
  end
end)

-- Showing and hiding ----------------------------------------------------------------

UpdateArrow = function()
  local place = ns.HearthPlace()
  local was = arrow:IsShown()
  arrow:SetShown(previewing or (ns.GetSetting("showArrow") and not ns.IsAllHidden()
    and (place ~= nil or ns.GetNavTarget() ~= nil)))
  -- (in the window, its band comes or goes)
  if docked and was ~= arrow:IsShown() then ns.RelayoutWindow() end
  SyncHearthButton(place)
end

ns.OnGuideUpdate(UpdateArrow)

-- A hidden arrow doesn't run its own update: it looks twice a second whether it has somewhere
-- to point again (13/11/2026, Auberdine: after the flight the minimap had the line to the dock
-- and the arrow stayed hidden until the guide changed).
local HIDDEN_LOOK_EVERY = 0.5
local hiddenElapsed = 0
local hiddenWatch = CreateFrame("Frame")
hiddenWatch:SetScript("OnUpdate", function(_, delta)
  if arrow:IsShown() then return end
  hiddenElapsed = hiddenElapsed + delta
  if hiddenElapsed < HIDDEN_LOOK_EVERY then return end
  hiddenElapsed = 0
  if not ns.current or not ns.GetSetting("showArrow") or ns.IsAllHidden() then return end
  if ns.HearthPlace() ~= nil or ns.GetNavTarget() ~= nil then UpdateArrow() end
end)

-- For /gm debug: the stone as the next move, and whether its button is up.
function ns.HearthButtonDebugInfo()
  return {
    place = ns.HearthPlace(),
    shown = hearthButton:IsShown(),
    combat = Api.InCombatLockdown(),
    item = hearthButton:GetAttribute("item"),
    spell = hearthButton:GetAttribute("spell"),
  }
end

function ns.ToggleArrow()
  ns.SetSetting("showArrow", not ns.GetSetting("showArrow"))
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_DEAD")
events:RegisterEvent("PLAYER_ALIVE")
events:RegisterEvent("PLAYER_UNGHOST")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_LOGIN" then
    ApplyStyle()
    ApplySizes() -- (not anchored yet, so nothing moves)
    ns.RestorePosition(arrow, "arrow", "TOP", "TOP", 0, -120)
    ApplyDock() -- (in the window, when the option says so)
    return
  end
  -- A fight starts: the hearthstone button steps aside while the game still allows it (the
  -- lock comes right after this event), and comes back when the fight is over.
  if event == "PLAYER_REGEN_DISABLED" then
    if hearthButton:IsShown() and not Api.InCombatLockdown() then hearthButton:Hide() end
    return
  end
  if event == "PLAYER_REGEN_ENABLED" then
    UpdateArrow()
    return
  end
  -- PLAYER_ALIVE also fires when you release your spirit and become a ghost.
  -- The corpse position can take a moment to show up, so look again a bit later.
  UpdateArrow()
  Api.After(1, UpdateArrow)
end)
