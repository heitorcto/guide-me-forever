-- guide.me: learning where objectives happen when the data doesn't say.
-- Some steps have no place in the data: the item comes from something the data doesn't
-- have (Kurothel's Belongings, for Vengeful Trail in Ashenvale). When an objective of such
-- a quest moves on, where you stand is noted (GuideMeDB.learnedSpots, for all your
-- characters) and the step gets that place: the arrow and the map pin work from then on.
-- The notes also serve to fix the data later.

local _, ns = ...
local Api = ns.Api

local spotless -- [questID] = { { guide, step }, ... }: objective steps with no place
local watched -- [questID] = { [n] = true }: the objectives of those steps that are done somewhere
local lookedAt = 0 -- how many of ns.guides are in them
local Apply -- (below)

-- An objective done in the world: not one bought or crafted (a vendor, the auction house, nothing
-- in the world gives it), whose place is wherever you were when you got it.
local function InWorld(guide, questID, n)
  local where = guide.quests and guide.quests[questID] and guide.quests[questID].where
  local place = where and where[n]
  if not place then return true end
  if place.market or (place.vendors and #place.vendors > 0) or place.pack then return false end
  -- (nothing in the world gives it: made or bought, as the Greater Eternal Essence)
  local function Any(list) return list and #list > 0 end
  return Any(place.npcs) or Any(place.objects) or Any(place.spots) or place.many or false
end

local function Spotless()
  if spotless and lookedAt == #ns.guides then return spotless end
  -- (the guides that came since: the loremaster ones load only when asked for, ns.LoadLater)
  spotless, watched = spotless or {}, watched or {}
  local first = lookedAt + 1
  lookedAt = #ns.guides
  for g = first, lookedAt do
    local guide = ns.guides[g]
    for _, step in ipairs(guide.steps) do
      if step.action == "complete" and not step.x and not step.dungeon then
        spotless[step.quest] = spotless[step.quest] or {}
        table.insert(spotless[step.quest], { guide = guide, step = step })
        -- (the step's own objectives only: another one of the quest moving on, with its place,
        -- is no news about this one's; 11/12/2026, Final Preparations: the Blackrock Bracers,
        -- looted in the Spire, gave the Flask of Supreme Power the spot outside)
        local set = watched[step.quest] or {}
        watched[step.quest] = set
        if step.objectives then
          for _, n in ipairs(step.objectives) do
            if InWorld(guide, step.quest, n) then set[n] = true end
          end
        else
          set.all = guide -- (every objective done in the world: InWorld by this guide)
        end
      end
    end
  end
  for questID, spot in pairs(ns.db and ns.db.learnedSpots or {}) do Apply(questID, spot) end
  if first > 1 and ns.RefreshSoon then ns.RefreshSoon() end -- (their stops may have changed)
  return spotless
end

local function Round1(n)
  return math.floor(n * 10 + 0.5) / 10
end

-- A place that is no place for an objective: a capital (the auction house, the bank, the mail)
-- or the other faction's home (a spot learned by a character of the other side: 11/12/2026, a
-- Dark Rune bought in Orgrimmar sent an Alliance warlock there).
local function Unfit(mapID)
  return mapID == nil or ns.CapitalOf(mapID) ~= nil or ns.IsEnemyHome(mapID, Api.GetPlayerFaction())
end

-- Gives the steps of questID the place learned for it.
function Apply(questID, spot)
  local list = Spotless()[questID]
  if not (list and spot.map and spot.x and spot.y) or Unfit(spot.map) then return end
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
    ns.ForgetStops(guide) -- (worked out again, with the new place)
  end
  spotless[questID] = nil
  if watched then watched[questID] = nil end
end

local function Learn(questID)
  local mapID = Api.GetPlayerMapID()
  local x, y
  if mapID then x, y = Api.GetPlayerPosition(mapID) end
  if not x or Unfit(mapID) then return end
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

local seen = {} -- [questID] = the progress last seen of the objectives that are watched
local wasInside = false
-- A window where items come without a place (the auction house, the mail, the bank, a vendor, a
-- trade): what moves on while it is open, or just after, was not done where you stand.
local shopping, shopUntil = 0, 0
local SHOP_AFTER = 30
local function Shopping()
  local now = Api.GetTime()
  if shopping > 0 and now - shopUntil > 600 then shopping = 0 end -- (a close the game didn't say)
  return shopping > 0 or now < shopUntil
end

-- The progress of the objectives of questID that a place-less step covers (nil: none to watch).
local function Watched(questID)
  local set = watched and watched[questID]
  if not set or not next(set) then return nil end
  local objectives = Api.GetQuestObjectives(questID)
  if not objectives then return nil end
  local total = 0
  for n, objective in ipairs(objectives) do
    if set[n] or (set.all and InWorld(set.all, questID, n)) then
      total = total + (objective.numFulfilled or (objective.finished and 1 or 0))
    end
  end
  return total
end

local function Check()
  if not ns.db then return end
  -- (what moved on inside a dungeon was not done where you come out)
  if Api.IsInInstance() then
    wasInside = true
    return
  end
  local fresh = wasInside or Shopping()
  wasInside = false
  local inLog = {}
  for _, quest in ipairs((Api.GetQuestLogQuests())) do
    local questID = quest.questID
    inLog[questID] = true
    if Spotless()[questID] then
      local now = Watched(questID)
      if now and seen[questID] and now > seen[questID] and not fresh then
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
local SHOP_EVENTS = {
  AUCTION_HOUSE_SHOW = 1, AUCTION_HOUSE_CLOSED = -1, MAIL_SHOW = 1, MAIL_CLOSED = -1,
  BANKFRAME_OPENED = 1, BANKFRAME_CLOSED = -1, MERCHANT_SHOW = 1, MERCHANT_CLOSED = -1,
  TRADE_SHOW = 1, TRADE_CLOSED = -1,
}
for event in pairs(SHOP_EVENTS) do pcall(frame.RegisterEvent, frame, event) end
frame:SetScript("OnEvent", function(_, event)
  local shop = SHOP_EVENTS[event]
  if shop then
    shopping = math.max(0, math.min(5, shopping + shop))
    shopUntil = Api.GetTime() + SHOP_AFTER
    return
  end
  if event == "PLAYER_LOGIN" then
    Spotless()
    return
  end
  if pending then return end
  pending = true
  Api.After(0.2, function()
    pending = false
    Check()
  end)
end)
