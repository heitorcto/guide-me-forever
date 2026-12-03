-- guide.me: learning where objectives happen when the data doesn't say.
-- Some steps have no place in the data: the item comes from something the data doesn't
-- have (Kurothel's Belongings, for Vengeful Trail in Ashenvale). When an objective of such
-- a quest moves on, where you stand is noted (GuideMeDB.learnedSpots, for all your
-- characters) and the step gets that place: the arrow and the map pin work from then on.
-- The notes also serve to fix the data later.

local _, ns = ...
local L, Api = ns.L, ns.Api

local spotless -- [questID] = { { guide, step }, ... }: objective steps with no place

local function Spotless()
  if spotless then return spotless end
  spotless = {}
  for _, guide in ipairs(ns.guides) do
    for _, step in ipairs(guide.steps) do
      if step.action == "complete" and not step.x and not step.dungeon then
        spotless[step.quest] = spotless[step.quest] or {}
        table.insert(spotless[step.quest], { guide = guide, step = step })
      end
    end
  end
  return spotless
end

local function Round1(n)
  return math.floor(n * 10 + 0.5) / 10
end

-- Gives the steps of questID the place learned for it.
local function Apply(questID, spot)
  local list = Spotless()[questID]
  if not (list and spot.map and spot.x and spot.y) then return end
  for _, entry in ipairs(list) do
    local guide, step = entry.guide, entry.step
    local mapID, x, y = spot.map, spot.x / 100, spot.y / 100
    -- On the guide's own map when the spot is inside it (a cave, a building).
    if mapID ~= guide.mapID and ns.IsMapInside(mapID, guide.mapID) then
      local gx, gy = Api.MapPositionOn(mapID, x, y, guide.mapID)
      if gx then mapID, x, y = guide.mapID, gx, gy end
    end
    step.x, step.y = Round1(x * 100), Round1(y * 100)
    if mapID ~= guide.mapID then step.map = mapID end
    -- The stops are worked out again, with the new place.
    rawset(guide, "stops", nil)
    rawset(guide, "stopOf", nil)
  end
  spotless[questID] = nil
end

local function Learn(questID)
  local mapID = Api.GetPlayerMapID()
  local x, y
  if mapID then x, y = Api.GetPlayerPosition(mapID) end
  if not x then return end
  local spot = { map = mapID, x = Round1(x * 100), y = Round1(y * 100), date = Api.Now() }
  ns.db.learnedSpots = ns.db.learnedSpots or {}
  ns.db.learnedSpots[questID] = spot
  Apply(questID, spot)
  ns.Refresh()
end

-- Progress of a quest's objectives (kills, items...), to tell when it moves on (also used
-- by Passages.lua, to learn whether an objective happens indoors).
local function Progress(questID)
  local objectives = Api.GetQuestObjectives(questID)
  if not objectives then return nil end
  local total = 0
  for _, objective in ipairs(objectives) do
    total = total + (objective.numFulfilled or (objective.finished and 1 or 0))
  end
  return total
end
ns.QuestProgress = Progress

local seen = {} -- [questID] = the progress last seen

local function Check()
  if not ns.db or Api.IsInInstance() then return end
  local inLog = {}
  for _, quest in ipairs((Api.GetQuestLogQuests())) do
    local questID = quest.questID
    inLog[questID] = true
    if Spotless()[questID] then
      local now = Progress(questID)
      if now and seen[questID] and now > seen[questID] then
        seen[questID] = nil
        Learn(questID)
      else
        seen[questID] = now
      end
    end
  end
  for questID in pairs(seen) do
    if not inLog[questID] then seen[questID] = nil end
  end
end

local pending = false
local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("QUEST_LOG_UPDATE")
frame:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_LOGIN" then
    for questID, spot in pairs(ns.db.learnedSpots or {}) do Apply(questID, spot) end
    return
  end
  if pending then return end
  pending = true
  Api.After(0.2, function()
    pending = false
    Check()
  end)
end)
