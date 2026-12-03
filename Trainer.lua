-- guide.me: your class trainer, when there is something new to learn.
--
-- What the game tells: only while a trainer's window is open does it list what it teaches
-- and the level each needs. guide.me learns there:
--   the levels at which your class gets something new (GuideMeDB.trainerLevels[class], for
--     all your characters of that class). The window lists what is still to come, so above
--     the level of the visit (`above`) the list is complete.
--   the level you last trained at (GuideMeCharDB.trainedLevel). A character guide.me sees for
--     the first time counts as trained at its level.
-- Before it has seen a trainer of your class, the Classic rule: something new at every even
-- level from 4 on.
--
-- Training is due once a level with something new has passed since you trained. Then:
--   on the way  a trainer of your class close to the stop the guide is on (TRAINER_NEAR
--               yards, TRAINER_NEAR_BEHIND, about a whole city, when you are BEHIND_FAR levels
--               behind; never through a city's gate) comes first: "Train with X", the arrow
--               and the maps go to the trainer, and the line goes once its window opens.
--   behind      nothing on the way and BEHIND_ROW levels or more since: a line under the stop
--               says so. A click takes you to the nearest trainer now (with flights and the
--               tram, like a stop in another zone); a right click waits for the next level.
-- The trainers come from Data/Travel.lua.

local _, ns = ...
local L, Api = ns.L, ns.Api

local TRAINER_NEAR = 400 -- yards from the stop: a short walk out of the way
local TRAINER_NEAR_BEHIND = 900 -- yards, when you are a few levels behind
local BEHIND_FAR = 2 -- levels since the first new thing: look farther
local BEHIND_ROW = 4 -- levels since the first new thing: say so under the stop
local FIRST_LEVEL = 4 -- the Classic rule: something new at every even level from here

local all = ns.travelData and ns.travelData.trainers or {}

-- Places -------------------------------------------------------------------------------

-- World position of a trainer, cached: north, west, continent.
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

-- The trainers of your class and faction.
local mine
local function Mine()
  if not mine then
    local class, faction = Api.GetPlayerClassToken(), Api.GetPlayerFaction()
    if not (class and faction) then return {} end
    mine = {}
    for _, trainer in ipairs(all) do
      if trainer.class == class and ForFaction(trainer, faction) then mine[#mine + 1] = trainer end
    end
  end
  return mine
end

local function ByNpc(npc)
  for _, trainer in ipairs(Mine()) do
    if trainer.npc == npc then return trainer end
  end
  return nil
end

-- What the guide needs of a trainer: where, its name and a step-like target (for the doors,
-- Passages.lua, and the way there, Travel.lua).
local function Target(trainer, due)
  return {
    npc = trainer.npc, onWay = "trainer",
    name = ns.Localized(trainer.name) or trainer.name,
    mapID = trainer.mapID, x = trainer.x, y = trainer.y,
    since = due.since,
    step = { action = "trainer", npc = trainer.npc, map = trainer.mapID, x = trainer.x, y = trainer.y },
  }
end

-- When ---------------------------------------------------------------------------------

local function Learned(class)
  local levels = ns.db and ns.db.trainerLevels
  return levels and levels[class]
end

-- Whether your class gets something new at this level.
local function NewAt(class, level)
  local learned = Learned(class)
  if learned then
    if learned.above and level > learned.above then return learned.levels[level] == true end
    if learned.levels[level] then return true end
  end
  return level >= FIRST_LEVEL and level % 2 == 0
end

-- { since (the first level with something new since you trained), behind (levels since) },
-- or nil when there is nothing new (or the option is off).
function ns.TrainingDue()
  if not ns.GetSetting("trainerAdvisor") then return nil end
  local char = ns.charDB
  local class, level = Api.GetPlayerClassToken(), Api.GetPlayerLevel()
  if not (char and class and level) then return nil end
  if not char.trainedLevel or char.trainedLevel > level then char.trainedLevel = level end
  for l = char.trainedLevel + 1, level do
    if NewAt(class, l) then return { since = l, behind = level - l } end
  end
  return nil
end

-- On the way ----------------------------------------------------------------------------

-- A trainer of your class close to a spot (a stop; x, y in percent), when training is due.
function ns.TrainerOnTheWay(mapID, x, y)
  local due = ns.TrainingDue()
  if not due then return nil end
  -- Skipped with the link under it (UI.lua): not until the next level. 01/12/2026, a player in the
  -- Wetlands: nothing there he wanted or could pay for, and the guide kept him at the trainer.
  if ns.charDB.trainerWait == Api.GetPlayerLevel() then return nil end
  local north, west, continent = Api.MapToWorld(mapID, x / 100, y / 100)
  if not (north and ns.ShortWalk) then return nil end
  local radius = due.behind >= BEHIND_FAR and TRAINER_NEAR_BEHIND or TRAINER_NEAR
  local best, bestDistance
  for _, trainer in ipairs(Mine()) do
    local tNorth, tWest, tContinent = World(trainer)
    -- On foot (ns.ShortWalk: the same side of a city's gate, no mountain on the way, into another
    -- zone only through a crossing); the straight line first, the way on foot is never shorter.
    if tNorth and tContinent == continent and (tNorth - north) ^ 2 + (tWest - west) ^ 2 <= radius * radius then
      local d = ns.ShortWalk(mapID, x, y, trainer.mapID, trainer.x, trainer.y, radius)
      if d and (not bestDistance or d < bestDistance) then best, bestDistance = trainer, d end
    end
  end
  return best and Target(best, due) or nil
end

-- The trip you asked for ------------------------------------------------------------------

-- The trainer of your class with the shortest way there (flights, tram, boats) and back to the
-- guide's step, from where you are (ns.SideTripCost: the hearthstone weighed with its keep):
-- the trip goes there. Kept in GuideMeCharDB.trainerTrip (the NPC) until you train.
function ns.StartTrainerTrip()
  local due = ns.TrainingDue()
  local mapID = Api.GetPlayerMapID()
  local px, py
  if mapID then px, py = Api.GetPlayerPosition(mapID) end
  if not (due and px and ns.SideTripCost) then return end
  local backMap, backX, backY = ns.SideTripBack()
  local best, bestCost
  for _, trainer in ipairs(Mine()) do
    -- (nil when there is no way there the guide knows of)
    local cost = ns.SideTripCost(mapID, px, py, trainer.mapID, trainer.x / 100, trainer.y / 100, backMap, backX, backY)
    if cost and (not bestCost or cost < bestCost) then best, bestCost = trainer, cost end
  end
  if not best then return end
  ns.charDB.trainerTrip = best.npc
  ns.Refresh()
end

-- Back to the guide without training; `wait`: and no reminder until the next level.
function ns.StopTrainerTrip(wait)
  if not ns.charDB then return end
  ns.charDB.trainerTrip = nil
  if wait then ns.charDB.trainerWait = Api.GetPlayerLevel() end
  ns.Refresh()
end

-- The trainer you are going to, as a target, while the trip is on and training is due.
function ns.TrainerTrip()
  local npc = ns.charDB and ns.charDB.trainerTrip
  if not npc then return nil end
  local due = ns.TrainingDue()
  local trainer = due and ByNpc(npc)
  if not trainer then
    ns.charDB.trainerTrip = nil
    return nil
  end
  return Target(trainer, due)
end

-- The line under the stop: { text, trip } while you are BEHIND_ROW levels behind with no
-- trainer on the way, or on the trip; nil otherwise.
-- Without one, the vendor's line (worn gear or full bags, Vendor.lua) takes its place.
function ns.TrainerReminder(state)
  if not (state and state.guide and state.step) then return nil end
  if state.trainerTrip then
    return { text = state.trainer.rowText or L.TRAINER_ROW_TRIP:format(state.trainer.name), trip = true,
      profTrip = state.trainer.profTrip, vendorTrip = state.trainer.vendorTrip, whereTrip = state.trainer.whereTrip,
      label = state.trainer.rowLabel }
  end
  if state.trainer or state.inInstance then return nil end
  local due = ns.TrainingDue()
  if due and due.behind >= BEHIND_ROW and ns.charDB.trainerWait ~= Api.GetPlayerLevel() and #Mine() > 0 then
    return { text = L.TRAINER_ROW:format(due.since) }
  end
  return ns.VendorReminder and ns.VendorReminder(state) or nil
end

-- Learning at the trainer -----------------------------------------------------------------

local lastVisit -- for /gm debug: { npc, services, available, unavailableShown }

-- The open trainer is one of your class: its NPC is a trainer of your class in the data.
local function AtClassTrainer()
  local kind, id = Api.GetDialogTarget()
  if kind ~= "npc" or Api.IsTradeskillTrainer() then return nil end
  return ByNpc(id) and id or nil
end

local function ReadServices(npc)
  local class, level = Api.GetPlayerClassToken(), Api.GetPlayerLevel()
  local services = Api.GetTrainerServices()
  local available = 0
  local levels = {}
  for _, service in ipairs(services) do
    if service.level then levels[service.level] = true end
    if service.category == "available" then available = available + 1 end
  end
  local unavailableShown = Api.IsTrainerFilterOn("unavailable")
  lastVisit = { npc = npc, services = #services, available = available, unavailableShown = unavailableShown }
  if #services == 0 or not (ns.db and class and level) then return end
  ns.db.trainerLevels = ns.db.trainerLevels or {}
  local learned = ns.db.trainerLevels[class] or { levels = {} }
  ns.db.trainerLevels[class] = learned
  for l in pairs(levels) do learned.levels[l] = true end
  -- What is still to come is listed only when the window shows the "not yet" ones.
  if unavailableShown ~= false and (not learned.above or level < learned.above) then learned.above = level end
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "TRAINER_SHOW", "TRAINER_UPDATE", "TRAINER_CLOSED" }) do
  pcall(events.RegisterEvent, events, event)
end
local atTrainer
events:SetScript("OnEvent", function(_, event)
  if event == "TRAINER_SHOW" then
    atTrainer = AtClassTrainer()
    if not atTrainer then return end
    ReadServices(atTrainer)
    -- You are at the trainer: what you learn now is up to you.
    ns.charDB.trainedLevel = Api.GetPlayerLevel()
    ns.charDB.trainerTrip, ns.charDB.trainerWait = nil, nil
    ns.Refresh()
  elseif event == "TRAINER_UPDATE" then
    if atTrainer then ReadServices(atTrainer) end
  elseif event == "TRAINER_CLOSED" then
    atTrainer = nil
  end
end)

ns.OnSettingChanged(function(key)
  if key == "trainerAdvisor" then ns.Refresh() end
end)

-- For /gm debug.
function ns.TrainerDebugInfo()
  local class = Api.GetPlayerClassToken()
  local learned = class and Learned(class)
  local levels = {}
  if learned then
    for l in pairs(learned.levels) do levels[#levels + 1] = l end
    table.sort(levels)
  end
  local state = ns.current or {}
  return {
    trainedLevel = ns.charDB and ns.charDB.trainedLevel,
    due = ns.TrainingDue(),
    trainers = #Mine(),
    learnedLevels = #levels > 0 and table.concat(levels, ",") or nil,
    learnedAbove = learned and learned.above,
    lastVisit = lastVisit,
    trip = ns.charDB and ns.charDB.trainerTrip,
    wait = ns.charDB and ns.charDB.trainerWait,
    onTheWay = state.trainer and state.trainer.npc,
  }
end
