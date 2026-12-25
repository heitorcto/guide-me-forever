-- guide.me: every call to the game API goes through this file.
-- The Forever client is based on Classic but may differ, so each function checks
-- that the API exists before calling it and falls back to the older Classic API.
-- Functions that have a fallback also return the name of the API they used.

local _, ns = ...

local Api = {}
ns.Api = Api

-- Resolves a name like "C_Map.GetBestMapForUnit" to the function, or nil if it does not exist.
-- Looked up again at each call (an API can show up later, with a Blizzard addon loaded on
-- demand), but the name is split only once: string.gmatch made a closure and a string per part
-- at every call, and the arrow and the maps call the API many times a frame (230 KB of garbage a
-- second walking, 17/11/2026).
local split = {}
local function lookup(path)
  local parts = split[path]
  if not parts then
    parts = {}
    for part in string.gmatch(path, "[^%.]+") do parts[#parts + 1] = part end
    split[path] = parts
  end
  local value = _G
  for i = 1, #parts do
    if type(value) ~= "table" then return nil end
    value = value[parts[i]]
  end
  if type(value) == "function" then return value end
  return nil
end
Api.Lookup = lookup

-- The same, kept after the first time it is found: for what is asked many times a second
-- (Floors.lua looks ten times a second; string.gmatch makes a little garbage each time).
local found = {}
local function lookupKept(path)
  local f = found[path]
  if f then return f end
  f = lookup(path)
  found[path] = f
  return f
end

-- Whether the addon may look at a value. In combat and inside instances the game hides some
-- values from addons as "secret" values (XP, speed, facing, cooldowns, positions...): comparing
-- them, doing sums with them or testing them is an error, so they count as unknown.
local issecret = _G.issecretvalue
local function readable(value)
  if value == nil then return false end
  if issecret and issecret(value) then return false end
  return true
end
Api.Readable = readable

-- Every API guide.me relies on. /gm debug checks each one.
Api.FUNCTIONS = {
  "GetBuildInfo",
  "GetLocale",
  "GetRealmName",
  "UnitName",
  "UnitLevel",
  "UnitClass",
  "UnitRace",
  "UnitFactionGroup",
  "GetRealZoneText",
  "GetSubZoneText",
  "C_Map.GetBestMapForUnit",
  "C_Map.GetMapInfo",
  "C_Map.GetPlayerMapPosition",
  "GetPlayerMapPosition",
  "C_QuestLog.GetNumQuestLogEntries",
  "C_QuestLog.GetInfo",
  "C_QuestLog.IsComplete",
  "C_QuestLog.ReadyForTurnIn",
  "GetNumQuestLogEntries",
  "GetQuestLogTitle",
  "C_QuestLog.IsQuestFlaggedCompleted",
  "IsQuestFlaggedCompleted",
  "C_QuestLog.GetAllCompletedQuestIDs",
  "GetQuestsCompleted",
  "C_QuestLog.GetTitleForQuestID",
  "C_QuestLog.RequestLoadQuestByID",
  "C_QuestLog.GetQuestInfo",
  "C_QuestLog.IsOnQuest",
  "C_QuestLog.GetLogIndexForQuestID",
  "C_QuestLog.GetQuestObjectives",
  "C_Map.GetMapPosFromWorldPos",
  "C_Map.ClearUserWaypoint",
  "C_Minimap.GetViewRadius",
  "IsIndoors",
  "UnitPosition",
  "IsFalling",
  "IsSwimming",
  "C_Navigation.GetDistance",
  "C_CVar.GetCVar",
  "GetCVar",
  "C_Timer.After",
  "C_Map.GetWorldPosFromMapPos",
  "CreateVector2D",
  "GetPlayerFacing",
  "UnitXP",
  "UnitXPMax",
  "GetTime",
  "C_AddOns.GetAddOnMetadata",
  "GetAddOnMetadata",
  "IsShiftKeyDown",
  "UnitIsGhost",
  "C_DeathInfo.GetCorpseMapPosition",
  "IsInInstance",
  "C_Item.GetItemInfo",
  "GetItemInfo",
  "C_Item.GetItemStats",
  "GetItemStats",
  "C_Item.RequestLoadItemDataByID",
  "GetInventoryItemLink",
  "UnitOnTaxi",
  "GetUnitSpeed",
  "GetBindLocation",
  "C_Item.GetItemCount",
  "GetItemCount",
  "C_Container.GetItemCooldown",
  "GetItemCooldown",
  "C_Item.GetItemIconByID",
  "GetItemIcon",
  "InCombatLockdown",
  "GetTaxiMapID",
  "C_TaxiMap.GetAllTaxiNodes",
  "C_TaxiMap.GetTaxiNodesForMap",
  "GetQuestLogSpecialItemInfo",
  "GetBindingKey",
  "C_Container.GetContainerItemInfo",
  "C_Container.GetContainerNumFreeSlots",
  "RepairAllItems",
  "NumTaxiNodes",
  "TaxiNodeName",
  "TaxiNodeGetType",
  "GetQuestID",
  "AcceptQuest",
  "QuestGetAutoAccept",
  "AcknowledgeAutoAcceptQuest",
  "IsQuestCompletable",
  "GetQuestMoneyToGet",
  "CompleteQuest",
  "GetNumQuestChoices",
  "GetQuestReward",
  "C_GossipInfo.GetActiveQuests",
  "C_GossipInfo.GetAvailableQuests",
  "C_GossipInfo.SelectActiveQuest",
  "C_GossipInfo.SelectAvailableQuest",
  "GetNumActiveQuests",
  "GetNumAvailableQuests",
  "GetActiveTitle",
  "GetActiveQuestID",
  "GetAvailableTitle",
  "GetAvailableQuestInfo",
  "SelectActiveQuest",
  "SelectAvailableQuest",
  "GetNumTalentTabs",
  "GetNumTalents",
  "GetTalentInfo",
  "GetUnspentTalentPoints",
  "UnitCharacterPoints",
  "TalentFrame_LoadUI",
  "C_Traits.GetNodeInfo",
  "C_Traits.GetTreeNodes",
  "C_Traits.GetConfigInfo",
  "C_Traits.GetEntryInfo",
  "C_Traits.GetDefinitionInfo",
  "C_Traits.GetTreeCurrencyInfo",
  "C_ClassTalents.GetActiveConfigID",
  "PlayerSpellsUtil.OpenToClassTalentsTab",
  "ToggleTalentFrame",
  "C_AddOns.LoadAddOn",
  "LoadAddOn",
  "C_Map.GetAreaInfo",
  "UnitGUID",
  "hooksecurefunc",
  "TakeTaxiNode",
  "CanDualWield",
  "C_TooltipInfo.GetHyperlink",
  "TooltipDataProcessor.AddTooltipPostCall",
  "GetMerchantItemLink",
  "GetMerchantItemInfo",
  "C_MerchantFrame.GetItemInfo",
  "MerchantFrame_UpdateMerchantInfo",
  "GetQuestItemLink",
  "GetQuestItemInfo",
  "QuestInfo_Display",
  "C_QuestLog.GetQuestsOnMap",
  "C_Map.GetMapChildrenInfo",
  "GetQuestGreenRange",
  "GetQuestDifficultyColor",
  "GetFactionInfoByID",
  "IsSpellKnown",
  "C_Spell.GetSpellCooldown",
  "GetSpellCooldown",
  "C_Spell.GetSpellName",
  "GetSpellInfo",
  "C_Spell.GetSpellTexture",
  "GetSpellTexture",
  "GetSpellBaseCooldown",
  "GetProfessions",
  "GetProfessionInfo",
  "GetNumSkillLines",
  "GetSkillLineInfo",
  "C_TradeSkillUI.GetAllRecipeIDs",
  "C_TradeSkillUI.GetRecipeInfo",
  "GetTradeSkillInfo",
  "GetCraftInfo",
  -- the quest log's care (QuestCare.lua): failed quests, a full log, sharing; and flying by itself
  "C_QuestLog.IsFailed",
  "C_QuestLog.GetMaxNumQuestsCanAccept",
  "C_QuestLog.SetAbandonQuest",
  "C_QuestLog.GetAbandonQuest",
  "C_QuestLog.GetAbandonQuestItems",
  "SetAbandonQuest",
  "GetAbandonQuestName",
  "GetAbandonQuestItems",
  "QuestMapQuestOptions_AbandonQuest",
  "StaticPopup_Show",
  "C_QuestLog.IsPushableQuest",
  "GetQuestLogPushable",
  "QuestLogPushQuest",
  "SelectQuestLogEntry",
  "C_GossipInfo.GetOptions",
  "C_GossipInfo.SelectOption",
  "SelectGossipOption",
}

-- Runs fn after a delay, or right away if the client has no timers.
function Api.After(seconds, fn)
  local after = lookup("C_Timer.After")
  if after then
    after(seconds, fn)
  else
    fn()
  end
end

-- Client --------------------------------------------------------------------

function Api.GetClientInfo()
  local version, build, buildDate, interface = GetBuildInfo()
  return {
    version = version,
    build = build,
    buildDate = buildDate,
    interface = interface,
    locale = GetLocale(),
  }
end

-- A field of an add-on's .toc file, e.g. Api.GetAddOnField("GuideMe", "Version").
function Api.GetAddOnField(addon, field)
  local f = lookup("C_AddOns.GetAddOnMetadata") or lookup("GetAddOnMetadata")
  return f and f(addon, field) or nil
end

-- Player --------------------------------------------------------------------

function Api.GetPlayerInfo()
  local className, classToken = UnitClass("player")
  local raceName, raceToken = UnitRace("player")
  return {
    name = UnitName("player"),
    realm = GetRealmName(),
    level = UnitLevel("player"),
    class = classToken,        -- "WARLOCK", same in every language
    className = className,     -- localized
    race = raceToken,          -- "Gnome", same in every language
    raceName = raceName,       -- localized
    faction = UnitFactionGroup("player"), -- "Alliance" / "Horde"
  }
end

function Api.GetPlayerLevel()
  return UnitLevel("player")
end

function Api.GetPlayerFaction()
  return (UnitFactionGroup("player"))
end

-- Race and class IDs (UnitRace / UnitClass third return), e.g. 7 = Gnome, 9 = Warlock.
function Api.GetPlayerRaceID()
  return (select(3, UnitRace("player")))
end

function Api.GetPlayerClassID()
  return (select(3, UnitClass("player")))
end

-- True while the player is a ghost (released, running back to the corpse).
function Api.IsGhost()
  local f = lookup("UnitIsGhost")
  return f and f("player") and true or false
end

-- Corpse position (0..1) on the given map, or nil if it isn't on that map.
function Api.GetCorpsePosition(mapID)
  local f = lookup("C_DeathInfo.GetCorpseMapPosition")
  if not (f and mapID) then return nil end
  local pos = f(mapID)
  if not pos then return nil end
  local x, y = pos:GetXY()
  if not x or (x == 0 and y == 0) then return nil end
  return x, y
end

-- Current and needed XP for this level. While the game hides them (a fight), the last ones
-- it showed; nil, nil if never known.
local lastXP, lastXPMax
function Api.GetPlayerXP()
  local xp, max = UnitXP("player"), UnitXPMax("player")
  if readable(xp) and readable(max) then lastXP, lastXPMax = xp, max end
  return lastXP, lastXPMax
end

-- Rested XP still to use (0 when none), or nil while the game hides it.
function Api.GetRestedXP()
  local f = lookup("GetXPExhaustion")
  if not f then return 0 end
  local rested = f()
  if rested == nil then return 0 end
  if not readable(rested) then return nil end
  return rested
end

-- Radians, 0 = north, counter-clockwise. nil where the game hides it.
function Api.GetPlayerFacing()
  local f = lookup("GetPlayerFacing")
  if not f then return nil end
  local facing = f()
  if not readable(facing) then return nil end
  return facing
end

-- "Name - Realm", used as the per-character key in SavedVariables.
function Api.GetCharacterKey()
  return (UnitName("player") or "?") .. " - " .. (GetRealmName() or "?")
end

-- Map and position ----------------------------------------------------------

function Api.GetPlayerMapID()
  local f = lookup("C_Map.GetBestMapForUnit")
  if f then return f("player"), "C_Map.GetBestMapForUnit" end
  return nil, nil
end

-- Returns { mapID, name, mapType, parentMapID } or nil. Kept once asked: the maps never change,
-- and the game makes a new table on every call (the travel planner asks thousands of times an
-- update: 6 MB of garbage each, 13/11/2026). Read it, never change it.
local mapInfo = {}
function Api.GetMapInfo(mapID)
  if not mapID then return nil end
  local known = mapInfo[mapID]
  if known ~= nil then return known or nil end
  local f = lookup("C_Map.GetMapInfo")
  if not f then return nil end
  local info = f(mapID)
  if not info then
    mapInfo[mapID] = false
    return nil
  end
  known = {
    mapID = info.mapID or mapID,
    name = info.name,
    mapType = info.mapType,
    parentMapID = info.parentMapID,
  }
  mapInfo[mapID] = known
  return known
end

-- Zone and subzone names as the client shows them (localized).
function Api.GetZoneText()
  return GetRealZoneText(), GetSubZoneText()
end

-- An area's name (AreaTable ID: a zone, subzone or dungeon) in the client's language, or nil.
function Api.GetAreaName(areaID)
  local f = lookup("C_Map.GetAreaInfo")
  if not (f and areaID) then return nil end
  local ok, name = pcall(f, areaID)
  if ok and type(name) == "string" and name ~= "" then return name end
  return nil
end

-- Returns x, y in 0..1 (nil inside instances), plus the API used.
function Api.GetPlayerPosition(mapID)
  local f = lookup("C_Map.GetPlayerMapPosition")
  if f then
    if not mapID then return nil, nil, "C_Map.GetPlayerMapPosition" end
    local pos = f(mapID, "player")
    if not pos then return nil, nil, "C_Map.GetPlayerMapPosition" end
    local x, y
    if pos.GetXY then
      x, y = pos:GetXY()
    else
      x, y = pos.x, pos.y
    end
    if not (readable(x) and readable(y)) then return nil, nil, "C_Map.GetPlayerMapPosition" end
    return x, y, "C_Map.GetPlayerMapPosition"
  end
  f = lookup("GetPlayerMapPosition")
  if f then
    local x, y = f("player")
    if not (readable(x) and readable(y)) then return nil, nil, "GetPlayerMapPosition" end
    return x, y, "GetPlayerMapPosition"
  end
  return nil, nil, nil
end

-- Map position (0..1) to world position in yards: north, west, continent ID.
-- Positions on different maps of the same continent can be compared this way.
-- One vector, filled again for each call: CreateVector2D makes a new table with the mixin's
-- methods copied in, and the arrow and the maps convert positions many times a frame.
local scratchVector
local function Vector(x, y)
  if not scratchVector then
    local vector = lookup("CreateVector2D")
    if not vector then return nil end
    scratchVector = vector(x, y)
  end
  scratchVector.x, scratchVector.y = x, y
  return scratchVector
end

function Api.MapToWorld(mapID, x, y)
  local toWorld = lookup("C_Map.GetWorldPosFromMapPos")
  if not (toWorld and mapID and x and y) then return nil end
  local v = Vector(x, y)
  if not v then return nil end
  local continent, pos = toWorld(mapID, v)
  if not pos then return nil end
  local north, west = pos:GetXY()
  return north, west, continent
end

-- World position in yards (north, west on a continent) to a position (0..1) on a map, or nil.
function Api.WorldToMap(continent, north, west, mapID)
  local toMap = lookup("C_Map.GetMapPosFromWorldPos")
  if not (toMap and continent and north and mapID) then return nil end
  local v = Vector(north, west)
  if not v then return nil end
  local ok, _, pos = pcall(toMap, continent, v, mapID)
  if not (ok and pos) then return nil end
  return pos:GetXY()
end

-- A position (0..1) on one map, as a position on another map of the same continent.
-- nil when the other map doesn't cover that spot or the client can't convert.
function Api.MapPositionOn(fromMapID, x, y, toMapID)
  if fromMapID == toMapID then return x, y end
  local north, west, continent = Api.MapToWorld(fromMapID, x, y)
  local toMap = lookup("C_Map.GetMapPosFromWorldPos")
  local vector = lookup("CreateVector2D")
  if not (north and toMap and vector and toMapID) then return nil end
  local _, pos = toMap(continent, vector(north, west), toMapID)
  if not pos then return nil end
  return pos:GetXY()
end

-- Where a map sits on another (0..1: left, right, top, bottom), or nil.
function Api.GetMapRectOnMap(mapID, onMapID)
  local f = lookup("C_Map.GetMapRectOnMap")
  if not (f and mapID and onMapID) then return nil end
  local ok, l, r, t, b = pcall(f, mapID, onMapID)
  if not (ok and l and r and t and b) then return nil end
  return l, r, t, b
end

-- The size of a map's art (its canvas units), or nil.
function Api.GetMapArtSize(mapID)
  local f = lookup("C_Map.GetMapArtLayers")
  if not (f and mapID) then return nil end
  local ok, layers = pcall(f, mapID)
  local layer = ok and layers and layers[1]
  if not layer then return nil end
  return layer.layerWidth, layer.layerHeight
end

-- The zones under a map (a continent's), at any depth: array of map IDs.
function Api.GetZoneMaps(mapID)
  local f = lookup("C_Map.GetMapChildrenInfo")
  if not (f and mapID) then return {} end
  local zone = Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3
  local ok, list = pcall(f, mapID, zone, true)
  local maps = {}
  if not (ok and type(list) == "table") then return maps end
  for _, info in ipairs(list) do
    if info.mapID then maps[#maps + 1] = info.mapID end
  end
  return maps
end

-- Where the game itself marks a quest of your log on a map, as the world map and the
-- minimap show it (the yellow "..." while in progress, the "?" when ready): x, y (0..1)
-- on mapID, plus the API used; nil when that map has no mark for the quest.
function Api.GetQuestMapMark(questID, mapID)
  local f = lookup("C_QuestLog.GetQuestsOnMap")
  if not (f and questID and mapID) then return nil end
  local ok, list = pcall(f, mapID)
  if not (ok and type(list) == "table") then return nil end
  for _, quest in ipairs(list) do
    if quest.questID == questID and quest.x and quest.y and not quest.isMapIndicatorQuest then
      return quest.x, quest.y, "C_QuestLog.GetQuestsOnMap"
    end
  end
  return nil
end

-- Earlier versions put the game's own waypoint on the map; guide.me now draws its own.
function Api.ClearGameWaypoint()
  local f = lookup("C_Map.ClearUserWaypoint")
  if f then f() end
end

-- Minimap -------------------------------------------------------------------

-- Diameter in yards that the minimap shows at each zoom level (Classic values).
local MINIMAP_YARDS = {
  indoor = { [0] = 300, [1] = 240, [2] = 180, [3] = 120, [4] = 80, [5] = 50 },
  outdoor = { [0] = 466 + 2 / 3, [1] = 400, [2] = 333 + 1 / 3, [3] = 266 + 2 / 3, [4] = 200, [5] = 133 + 1 / 3 },
}

-- How many yards from the centre to the edge of the minimap.
function Api.GetMinimapRadiusYards()
  local viewRadius = lookup("C_Minimap.GetViewRadius")
  if viewRadius then
    local radius = viewRadius()
    if radius and radius > 0 then return radius end
  end
  local indoors = lookup("IsIndoors")
  local sizes = (indoors and indoors()) and MINIMAP_YARDS.indoor or MINIMAP_YARDS.outdoor
  return (sizes[Minimap:GetZoom()] or sizes[0]) / 2
end

-- True when the minimap turns with the player ("Rotate Minimap" option).
function Api.IsMinimapRotating()
  local getCVar = lookup("C_CVar.GetCVar") or lookup("GetCVar")
  return getCVar ~= nil and getCVar("rotateMinimap") == "1"
end

-- World map -----------------------------------------------------------------

-- The world map's drawing area while it is open: canvas frame, map shown, zoom scale.
function Api.GetWorldMapCanvas()
  local map = _G.WorldMapFrame
  if not (map and map:IsShown() and map.ScrollContainer and map.ScrollContainer.Child) then return nil end
  local scale = map.ScrollContainer.GetCanvasScale and map.ScrollContainer:GetCanvasScale() or 1
  return map.ScrollContainer.Child, map:GetMapID(), scale
end

-- Frame level of the player's own arrow on the world map, or nil when it can't be found.
-- guide.me draws its line just under it, so the line runs under the arrow.
function Api.GetWorldMapPlayerLevel()
  local map = _G.WorldMapFrame
  if not (map and map.EnumeratePinsByTemplate) then return nil end
  local ok, iterate, state, start = pcall(map.EnumeratePinsByTemplate, map, "GroupMembersPinTemplate")
  if not (ok and type(iterate) == "function") then return nil end
  for pin in iterate, state, start do
    if type(pin) == "table" and pin.GetFrameLevel then return pin:GetFrameLevel() end
  end
  return nil
end

-- Quests --------------------------------------------------------------------

-- True when the quest is in the log, even under a collapsed header.
-- (The game's quest functions raise an error for a nil quest ID, and a guide step may have
-- none, like "reach level N": these say no instead.)
-- Selects a quest in the game's own quest log and tracker (the one the guide's stop is on):
-- followed (super-tracked) where the client has it, selected in the log and watched. Each part
-- only when the client has it; false when it has none of them.
function Api.SelectQuest(questID)
  if not questID then return false end
  local done = false
  for _, path in ipairs({ "C_SuperTrack.SetSuperTrackedQuestID", "C_QuestLog.SetSelectedQuest" }) do
    local f = lookup(path)
    if f and pcall(f, questID) then done = true end
  end
  local watch = lookup("C_QuestLog.AddQuestWatch") or lookup("AddQuestWatch")
  if watch then pcall(watch, questID) end
  return done
end

-- The quest the game follows (super-tracked), or nil.
function Api.GetSuperTrackedQuest()
  local f = lookup("C_SuperTrack.GetSuperTrackedQuestID")
  local ok, questID = f and pcall(f)
  if ok and readable(questID) and questID ~= 0 then return questID end
  return nil
end

function Api.IsOnQuest(questID)
  if not questID then return false end
  local f = lookup("C_QuestLog.IsOnQuest")
  if f then return f(questID) and true or false end
  f = lookup("C_QuestLog.GetLogIndexForQuestID")
  if f then return f(questID) ~= nil end
  for _, quest in ipairs((Api.GetQuestLogQuests())) do
    if quest.questID == questID then return true end
  end
  return false
end

-- True when the quest's objectives are done and it can be turned in. Any of the game's ways
-- of saying so counts: on Forever the quest tracker can say "Ready for turn-in" while the
-- objective count still shows 9/10.
local hasObjectives = {} -- [questID] = true: seen with something to do, so it isn't asked again
function Api.IsQuestReady(questID)
  if not questID then return false end
  -- A quest marked in the guides (`untilTurnin`): the game calls it complete from the start (Dreadsteed of Xoroth: the ritual, then the hand-in to the spirit that
  -- only shows up after it; 12/12/2026). It stays undone until it is handed in.
  if ns.QuestNeedsDeed and ns.QuestNeedsDeed(questID) then return false end
  local isComplete = lookup("C_QuestLog.IsComplete")
  if isComplete and isComplete(questID) then return true end
  local readyForTurnIn = lookup("C_QuestLog.ReadyForTurnIn")
  if readyForTurnIn and readyForTurnIn(questID) then return true end
  local getIndex, getInfo = lookup("C_QuestLog.GetLogIndexForQuestID"), lookup("C_QuestLog.GetInfo")
  if getIndex and getInfo then
    local index = getIndex(questID)
    local info = index and getInfo(index)
    -- (true, or 1 as in the old GetQuestLogTitle; -1 there means failed)
    if info and (info.isComplete == true or info.isComplete == 1) then return true end
  end
  -- A quest with nothing to do but talk to someone ("Report to the Image of Archmage Modera")
  -- is ready as soon as it is in your log. The game may not say so, and
  -- the turn-in would be skipped.
  if not hasObjectives[questID] and Api.IsOnQuest(questID) then
    local objectives = Api.GetQuestObjectives(questID)
    if objectives and #objectives == 0 then return not Api.IsQuestFailed(questID) end
    hasObjectives[questID] = objectives ~= nil or nil
  end
  if isComplete then return false end
  for _, quest in ipairs((Api.GetQuestLogQuests())) do
    if quest.questID == questID then return quest.isComplete end
  end
  return false
end

-- Each of the game's answers to "is this quest ready?", as they come (/gm debug).
function Api.QuestReadySignals(questID)
  local signals = {}
  local isComplete = lookup("C_QuestLog.IsComplete")
  if isComplete then signals.isComplete = isComplete(questID) end
  local readyForTurnIn = lookup("C_QuestLog.ReadyForTurnIn")
  if readyForTurnIn then signals.readyForTurnIn = readyForTurnIn(questID) end
  local getIndex, getInfo = lookup("C_QuestLog.GetLogIndexForQuestID"), lookup("C_QuestLog.GetInfo")
  local index = getIndex and getIndex(questID)
  local info = index and getInfo and getInfo(index)
  if info then signals.infoIsComplete = info.isComplete end
  signals.objectives = {}
  for _, objective in ipairs(Api.GetQuestObjectives(questID) or {}) do
    signals.objectives[#signals.objectives + 1] = ("%s (%s)"):format(tostring(objective.text),
      objective.finished and "finished" or tostring(objective.numFulfilled))
  end
  return signals
end

-- Objectives as the quest log shows them, localized and with progress
-- ("Crude Flint: 3/9"): array of { text, finished, numFulfilled, type }, or nil.
-- type: "monster", "item", "object", "event"... (nil when the client doesn't say).
function Api.GetQuestObjectives(questID)
  local f = lookup("C_QuestLog.GetQuestObjectives")
  if not (f and questID) then return nil end
  local list = f(questID)
  if type(list) ~= "table" then return nil end
  local objectives = {}
  for _, objective in ipairs(list) do
    objectives[#objectives + 1] = {
      text = objective.text,
      finished = objective.finished and true or false,
      numFulfilled = tonumber(objective.numFulfilled),
      type = type(objective.type) == "string" and objective.type or nil,
    }
  end
  return objectives
end

-- The quest's summary from the quest log ("Maseara Autumnmoon wants you to search west of
-- Forest Song..."), in the client's language; nil when it isn't in your log. Read by
-- selecting the quest in the log for a moment (the selection is put back).
local questLogTexts = {}
function Api.GetQuestLogText(questID)
  if questLogTexts[questID] then return questLogTexts[questID] end
  local getIndex = lookup("C_QuestLog.GetLogIndexForQuestID")
  local getText, select, selected = lookup("GetQuestLogQuestText"), lookup("SelectQuestLogEntry"),
    lookup("GetQuestLogSelection")
  if not (getIndex and getText and select and selected) then return nil end
  local index = getIndex(questID)
  if not index then return nil end
  local before = selected()
  select(index)
  local _, objectives = getText()
  select(before or 0)
  if type(objectives) ~= "string" or objectives == "" then return nil end
  questLogTexts[questID] = objectives
  return objectives
end

-- Quests currently in the log, headers skipped:
-- array of { questID, title, level, isComplete }, plus the API used.
-- Both APIs only list quests under expanded headers.
function Api.GetQuestLogQuests()
  local quests = {}

  local getNum = lookup("C_QuestLog.GetNumQuestLogEntries")
  local getInfo = lookup("C_QuestLog.GetInfo")
  if getNum and getInfo then
    local isComplete = lookup("C_QuestLog.IsComplete")
    local numEntries = getNum()
    for i = 1, numEntries or 0 do
      local q = getInfo(i)
      if q and not q.isHeader and q.questID then
        local complete = q.isComplete
        if complete == nil and isComplete then complete = isComplete(q.questID) end
        -- (-1, as in the old GetQuestLogTitle, is a failed quest: not ready, whatever its count says)
        quests[#quests + 1] = {
          questID = q.questID,
          title = q.title,
          level = q.level,
          isComplete = complete == true or complete == 1,
          failed = complete == -1 or q.isFailed == true,
        }
      end
    end
    return quests, "C_QuestLog.GetInfo"
  end

  getNum = lookup("GetNumQuestLogEntries")
  getInfo = lookup("GetQuestLogTitle")
  if getNum and getInfo then
    local numEntries = getNum()
    for i = 1, numEntries or 0 do
      -- isComplete: 1 done, -1 failed, nil in progress
      local title, level, _, isHeader, _, isComplete, _, questID = getInfo(i)
      if title and not isHeader and questID then
        quests[#quests + 1] = {
          questID = questID,
          title = title,
          level = level,
          isComplete = isComplete == 1,
          failed = isComplete == -1,
        }
      end
    end
    return quests, "GetQuestLogTitle"
  end

  return quests, nil
end

function Api.IsQuestCompleted(questID)
  if not questID then return false, nil end
  local f = lookup("C_QuestLog.IsQuestFlaggedCompleted")
  if f then return f(questID) and true or false, "C_QuestLog.IsQuestFlaggedCompleted" end
  f = lookup("IsQuestFlaggedCompleted")
  if f then return f(questID) and true or false, "IsQuestFlaggedCompleted" end
  return nil, nil
end

-- Sorted array of every quest ID this character has turned in, plus the API used.
function Api.GetCompletedQuestIDs()
  local f = lookup("C_QuestLog.GetAllCompletedQuestIDs")
  if f then
    local ids = f()
    if type(ids) == "table" then
      table.sort(ids)
      return ids, "C_QuestLog.GetAllCompletedQuestIDs"
    end
  end

  f = lookup("GetQuestsCompleted")
  if f then
    -- Classic returns { [questID] = true }; older clients fill the table passed in.
    local filled = {}
    local result = f(filled)
    local map = type(result) == "table" and result or filled
    local ids = {}
    for questID in pairs(map) do ids[#ids + 1] = questID end
    table.sort(ids)
    return ids, "GetQuestsCompleted"
  end

  return {}, nil
end

-- How many levels below you a quest is still green (worth XP); further down it is gray.
-- The game's own number, else Classic's rule for gray mobs and quests.
function Api.GetQuestGreenRange(level)
  local f = lookup("GetQuestGreenRange")
  if f then
    local ok, range = pcall(f, "player")
    if ok and type(range) == "number" then return range end
  end
  level = level or UnitLevel("player") or 1
  if level <= 5 then return level end
  if level < 40 then return math.floor(level / 10) + 4 end
  return math.floor(level / 5)
end

-- The game's colour for a quest of this level (red, orange, yellow, green, gray): r, g, b.
function Api.GetQuestDifficultyColor(level)
  local f = lookup("GetQuestDifficultyColor")
  if not (f and level) then return nil end
  local ok, color = pcall(f, level)
  if ok and type(color) == "table" and color.r then return color.r, color.g, color.b end
  return nil
end

-- Your standing with a faction, in reputation points from the start of Neutral (Friendly
-- starts at 3000, Hated at -42000), or nil when the client can't tell.
function Api.GetReputation(factionID)
  local f = lookup("GetFactionInfoByID")
  if f then
    local ok, name, _, _, _, _, barValue = pcall(f, factionID)
    if not ok then return nil end
    if not name then return 0 end -- a faction you haven't met yet: Neutral
    return barValue
  end
  f = lookup("C_Reputation.GetFactionDataByID")
  if f then
    local ok, data = pcall(f, factionID)
    if not ok then return nil end
    if type(data) ~= "table" then return 0 end
    return data.currentStanding
  end
  return nil
end

-- True when the character knows the spell, nil when the client can't tell.
function Api.IsSpellKnown(spellID)
  local f = lookup("IsPlayerSpell") or lookup("IsSpellKnown")
  if not f then return nil end
  local ok, known = pcall(f, spellID)
  if not ok then return nil end
  return known and true or false
end

-- Seconds until a spell can be cast again (0 = ready). While the game hides the cooldown, an
-- hour: not ready, as far as the guide can tell.
function Api.GetSpellCooldown(spellID)
  local modern = lookup("C_Spell.GetSpellCooldown")
  local start, duration
  if modern then
    local info = modern(spellID)
    if type(info) == "table" then start, duration = info.startTime, info.duration end
  else
    local f = lookup("GetSpellCooldown")
    if not f then return 0 end
    start, duration = f(spellID)
  end
  if start == nil then return 0 end
  if not (readable(start) and readable(duration)) then return 3600 end
  if start == 0 or duration == 0 then return 0 end
  -- (the global cooldown, a second or so, is not a cooldown here)
  if duration <= 2 then return 0 end
  return math.max(0, start + duration - GetTime())
end

-- A spell's name and icon in the client's language, or nil.
function Api.GetSpellName(spellID)
  local f = lookup("C_Spell.GetSpellName")
  if f then return f(spellID) end
  f = lookup("GetSpellInfo")
  return f and (f(spellID)) or nil
end

function Api.GetSpellIcon(spellID)
  local f = lookup("C_Spell.GetSpellTexture") or lookup("GetSpellTexture")
  return f and f(spellID) or nil
end

-- A spell's own cooldown in seconds (without the player's current one), or nil.
function Api.GetSpellBaseCooldown(spellID)
  local f = lookup("GetSpellBaseCooldown")
  local ms = f and f(spellID)
  return type(ms) == "number" and ms / 1000 or nil
end

-- A frame that shows its tooltip under the mouse but lets clicks through (to the map below).
function Api.SetHoverOnly(frame)
  frame:EnableMouse(true)
  if frame.SetMouseClickEnabled then frame:SetMouseClickEnabled(false) end
end

-- Quest title in the client's language, or nil if the client has not cached it yet.
function Api.GetQuestName(questID)
  if not questID then return nil end
  local f = lookup("C_QuestLog.GetTitleForQuestID")
  if f then
    local title = f(questID)
    if title then return title, "C_QuestLog.GetTitleForQuestID" end
  end
  f = lookup("C_QuestLog.GetQuestInfo")
  if f then
    local title = f(questID)
    if title then return title, "C_QuestLog.GetQuestInfo" end
  end
  return nil, nil
end

-- Asks the server for a quest's data (its title in your language), once a session per quest:
-- QUEST_DATA_LOAD_RESULT says when it came. False when the client has no way to ask.
local questsAsked = {}
function Api.RequestQuestData(questID)
  if not questID then return false end
  local request = lookupKept("C_QuestLog.RequestLoadQuestByID")
  if not request then return false end
  if questsAsked[questID] then return true end
  questsAsked[questID] = true
  pcall(request, questID)
  return true
end

-- True when guide.me asked for this quest's data (the argument of QUEST_DATA_LOAD_RESULT).
function Api.IsQuestAsked(questID)
  return questID ~= nil and questsAsked[questID] == true
end

-- Quest dialogs (used by the optional auto-accept / auto-turn-in) ------------

function Api.GetTime()
  return GetTime()
end

-- Seconds since 1970 (real clock time), to tell how long ago something was across reloads.
function Api.Now()
  return time()
end

-- Milliseconds of a precise clock, to keep a long job within a few of each frame; nil without one.
function Api.ProfileMs()
  local f = lookupKept("debugprofilestop")
  return f and f() or nil
end

function Api.GetCursorPosition()
  return GetCursorPosition()
end

function Api.IsShiftKeyDown()
  local f = lookup("IsShiftKeyDown")
  return f and f() and true or false
end

function Api.IsAltKeyDown()
  local f = lookup("IsAltKeyDown")
  return f and f() and true or false
end

-- The game's own screenshot (as the Print Screen key): saved in the Screenshots folder. False
-- when the client has no such function.
function Api.TakeScreenshot()
  local f = lookup("Screenshot")
  if not f then return false end
  f()
  return true
end

function Api.GetCVar(name)
  local f = lookup("C_CVar.GetCVar") or lookup("GetCVar")
  return f and f(name) or nil
end

function Api.SetCVar(name, value)
  local f = lookup("C_CVar.SetCVar") or lookup("SetCVar")
  if f then pcall(f, name, value) end
end

-- The screen in pixels (as a screenshot comes out) and in the units frames are placed in at an
-- effective scale of 1: physicalWidth, physicalHeight, unitsWidth, unitsHeight.
function Api.GetScreenSizes()
  local physical = lookup("GetPhysicalScreenSize")
  local scale = UIParent:GetEffectiveScale()
  local uw, uh = UIParent:GetWidth() * scale, UIParent:GetHeight() * scale
  local pw, ph
  if physical then pw, ph = physical() end
  return pw or uw, ph or uh, uw, uh
end

-- Reloads the interface, as /reload does (the saved data is written to disk then).
function Api.ReloadUI()
  local f = lookup("C_UI.Reload") or lookup("ReloadUI")
  if f then pcall(f) end
  return f ~= nil
end

-- Opens the world map (out of combat), as the M key does.
function Api.OpenWorldMap()
  local map = _G.WorldMapFrame
  if not map or map:IsShown() then return map ~= nil end
  local toggle = lookup("ToggleWorldMap")
  if toggle then
    pcall(toggle)
  elseif _G.ShowUIPanel then
    pcall(_G.ShowUIPanel, map)
  end
  return map:IsShown()
end

-- Where a region is on the screen, in units at an effective scale of 1: left, right, top, bottom.
function Api.ScreenRect(region)
  local s = region:GetEffectiveScale()
  local l, r, t, b = region:GetLeft(), region:GetRight(), region:GetTop(), region:GetBottom()
  if not (l and r and t and b) then return nil end
  return l * s, r * s, t * s, b * s
end

-- Quest shown in the open quest dialog.
function Api.GetDialogQuestID()
  local f = lookup("GetQuestID")
  return f and f() or nil
end

function Api.AcceptDialogQuest()
  local isAuto = lookup("QuestGetAutoAccept")
  local acknowledge = lookup("AcknowledgeAutoAcceptQuest")
  if isAuto and acknowledge and isAuto() then
    acknowledge()
    return
  end
  local accept = lookup("AcceptQuest")
  if accept then accept() end
end

-- Says no to the quest in the dialog (the "Decline" button).
function Api.DeclineDialogQuest()
  local f = lookup("DeclineQuest")
  if f then f() end
end

-- True when the quest in the "progress" dialog can be turned in, and it costs no money.
-- When it can't: false and why ("incomplete" or "money").
function Api.CanTurnInDialogQuest()
  local completable = lookup("IsQuestCompletable")
  if not (completable and completable()) then return false, "incomplete" end
  local money = lookup("GetQuestMoneyToGet")
  if money and (money() or 0) > 0 then return false, "money" end
  return true
end

function Api.ContinueDialogTurnIn()
  local f = lookup("CompleteQuest")
  if f then f() end
end

function Api.GetDialogRewardChoices()
  local f = lookup("GetNumQuestChoices")
  return f and f() or 0
end

function Api.TakeDialogReward(choice)
  local f = lookup("GetQuestReward")
  if f then f(choice) end
end

-- Quests offered by the NPC in the gossip window:
-- active and available arrays of { questID, isComplete, isTrivial, repeatable }.
function Api.GetGossipQuests()
  local getActive = lookup("C_GossipInfo.GetActiveQuests")
  local getAvailable = lookup("C_GossipInfo.GetAvailableQuests")
  if not (getActive and getAvailable) then return nil, nil end
  local function normalize(list)
    local out = {}
    for _, q in ipairs(list or {}) do
      out[#out + 1] = {
        questID = q.questID,
        isComplete = q.isComplete and true or false,
        isTrivial = q.isTrivial and true or false,
        repeatable = (q.repeatable or (q.frequency and q.frequency > 0)) and true or false,
      }
    end
    return out
  end
  return normalize(getActive()), normalize(getAvailable())
end

function Api.SelectGossipActiveQuest(questID)
  local f = lookup("C_GossipInfo.SelectActiveQuest")
  if f then f(questID) end
end

function Api.SelectGossipAvailableQuest(questID)
  local f = lookup("C_GossipInfo.SelectAvailableQuest")
  if f then f(questID) end
end

-- Quests in the older "quest greeting" window (NPCs with only quests):
-- active { index, title, questID, isComplete } and available { index, title, questID, isTrivial,
-- repeatable }. questID is nil when the client doesn't tell it (the title is there to match),
-- and isComplete is false when the client doesn't say.
local function ValidQuestID(questID)
  return type(questID) == "number" and questID > 0 and questID or nil
end

function Api.GetGreetingQuests()
  local active, available = {}, {}
  local numActive = lookup("GetNumActiveQuests")
  local activeTitle = lookup("GetActiveTitle")
  local activeID = lookup("GetActiveQuestID")
  if numActive and activeTitle then
    for i = 1, numActive() or 0 do
      local title, isComplete = activeTitle(i)
      active[#active + 1] = {
        index = i,
        title = title,
        questID = ValidQuestID(activeID and activeID(i)),
        isComplete = isComplete and true or false,
      }
    end
  end
  local numAvailable = lookup("GetNumAvailableQuests")
  local availableInfo = lookup("GetAvailableQuestInfo")
  local availableTitle = lookup("GetAvailableTitle")
  if numAvailable then
    for i = 1, numAvailable() or 0 do
      local isTrivial, isRepeatable, questID, _
      if availableInfo then
        isTrivial, _, isRepeatable, _, questID = availableInfo(i) -- frequency, isLegendary unused
      end
      available[#available + 1] = {
        index = i,
        title = availableTitle and availableTitle(i) or nil,
        questID = ValidQuestID(questID),
        isTrivial = isTrivial and true or false,
        repeatable = isRepeatable and true or false,
      }
    end
  end
  return active, available
end

-- Who you are talking to: "npc" or "object" and its ID, or nil. In a dungeon the game may give
-- the GUID as a secret value (15/11/2026, in the game: "attempt to index local 'guid' (a secret
-- string value)"): then it isn't known, like Api.GetUnitNpcID.
function Api.GetDialogTarget()
  local f = lookup("UnitGUID")
  local guid = f and f("npc")
  if not readable(guid) or type(guid) ~= "string" then return nil end
  local unitType, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
  if not id then return nil end
  if unitType == "Creature" or unitType == "Vehicle" then return "npc", tonumber(id) end
  if unitType == "GameObject" then return "object", tonumber(id) end
  return nil
end

function Api.SelectGreetingActiveQuest(index)
  local f = lookup("SelectActiveQuest")
  if f then f(index) end
end

function Api.SelectGreetingAvailableQuest(index)
  local f = lookup("SelectAvailableQuest")
  if f then f(index) end
end

-- The quest log's care (QuestCare.lua) ---------------------------------------------------

-- True when a quest in your log has failed (an escort that died, a timer that ran out): it can't
-- be finished any more; abandoned, it can be taken again.
function Api.IsQuestFailed(questID)
  if not (questID and Api.IsOnQuest(questID)) then return false end
  local isFailed = lookup("C_QuestLog.IsFailed")
  if isFailed then
    local ok, failed = pcall(isFailed, questID)
    if ok and readable(failed) and failed then return true end
  end
  local getIndex, getInfo = lookup("C_QuestLog.GetLogIndexForQuestID"), lookup("C_QuestLog.GetInfo")
  if getIndex and getInfo then
    local index = getIndex(questID)
    local info = index and getInfo(index)
    -- (-1: failed, as the old GetQuestLogTitle says it)
    if info then return info.isComplete == -1 or info.isFailed == true end
  end
  for _, quest in ipairs((Api.GetQuestLogQuests())) do
    if quest.questID == questID then return quest.failed == true end
  end
  return false
end

-- How many quests your log has and how many it holds, as the client says: count, max (nil when it
-- doesn't). Headers don't count; where the client tells, quests under a collapsed header do.
function Api.GetQuestLogCount()
  local count
  local getNum = lookup("C_QuestLog.GetNumQuestLogEntries") or lookup("GetNumQuestLogEntries")
  if getNum then
    local _, numQuests = getNum()
    if type(numQuests) == "number" then count = numQuests end
  end
  if not count then count = #(Api.GetQuestLogQuests()) end
  local getMax = lookup("C_QuestLog.GetMaxNumQuestsCanAccept")
  local max = getMax and getMax()
  return count, type(max) == "number" and max > 0 and max or nil
end

-- Selects a quest in the log the way both clients read it (the modern by ID, the Classic one by
-- the line): what the game's "Abandon" and "Share" act on.
local function SelectInLog(questID)
  local setSelected = lookup("C_QuestLog.SetSelectedQuest")
  if setSelected then pcall(setSelected, questID) end
  local selectEntry, getIndex = lookup("SelectQuestLogEntry"), lookup("C_QuestLog.GetLogIndexForQuestID")
  local index = getIndex and getIndex(questID)
  if selectEntry and index then pcall(selectEntry, index) end
  return index
end

-- Asks to abandon a quest of your log: the game's own "Abandon X?" box comes up, and nothing is
-- abandoned until you say yes there. False when the client has no way to ask (then nothing happens).
function Api.AskAbandonQuest(questID)
  if not (questID and Api.IsOnQuest(questID)) then return false end
  -- (the modern client's quest map has the whole thing: select, set, the box)
  local modern = lookup("QuestMapQuestOptions_AbandonQuest")
  if modern then return pcall(modern, questID) and true or false end
  local show = lookup("StaticPopup_Show")
  local setAbandon = lookup("C_QuestLog.SetAbandonQuest") or lookup("SetAbandonQuest")
  if not (show and setAbandon) then return false end
  SelectInLog(questID)
  if not pcall(setAbandon) then return false end
  local name
  local getAbandon = lookup("C_QuestLog.GetAbandonQuest")
  if getAbandon then
    local ok, id = pcall(getAbandon)
    if ok and id and id ~= 0 then name = Api.GetQuestName(id) end
  end
  if not name then
    local getName = lookup("GetAbandonQuestName")
    name = getName and getName()
  end
  name = name or Api.GetQuestName(questID) or ""
  -- (the items the quest gave you go with it: the box says which, as the game's own button does)
  local getItems = lookup("GetAbandonQuestItems")
  local items = getItems and getItems()
  local ok, dialog
  if type(items) == "string" and items ~= "" then
    ok, dialog = pcall(show, "ABANDON_QUEST_WITH_ITEMS", name, items)
  else
    ok, dialog = pcall(show, "ABANDON_QUEST", name)
  end
  return ok and dialog ~= nil
end

-- True when the game lets you share that quest of your log with the party (not every quest can be).
function Api.CanShareQuest(questID)
  if not (questID and Api.IsOnQuest(questID)) then return false end
  local pushable = lookup("C_QuestLog.IsPushableQuest")
  if pushable then
    local ok, can = pcall(pushable, questID)
    return ok and can and true or false
  end
  local old, getSelection = lookup("GetQuestLogPushable"), lookup("GetQuestLogSelection")
  if old then
    local before = getSelection and getSelection()
    if not SelectInLog(questID) then return false end
    local can = old()
    local selectEntry = lookup("SelectQuestLogEntry")
    if before and selectEntry then pcall(selectEntry, before) end
    return can and true or false
  end
  return lookup("QuestLogPushQuest") ~= nil
end

-- Shares a quest of your log with the party (the game's "Share" button). The game says in the chat
-- who got it, as when you click its button.
function Api.ShareQuest(questID)
  local push = lookup("QuestLogPushQuest")
  if not (push and questID and Api.IsOnQuest(questID)) then return false end
  -- (the Classic client shares the selected quest; the modern one takes the line)
  local index = SelectInLog(questID)
  return pcall(push, index) and true or false
end

-- The gossip's "Show me where I can fly" (a flight master's), or nil: for Api.SelectGossipOption.
local TAXI_ICON = 132057 -- Interface\GossipFrame\TaxiGossipIcon
function Api.GetGossipTaxiOption()
  local get = lookup("C_GossipInfo.GetOptions")
  if get then
    local ok, options = pcall(get)
    if not (ok and type(options) == "table") then return nil end
    for i, option in ipairs(options) do
      if option.type == "taxi" or option.icon == TAXI_ICON then
        return { id = option.gossipOptionID, index = i }
      end
    end
    return nil
  end
  -- (older: name, type, name, type...)
  local old = lookup("GetGossipOptions")
  if not old then return nil end
  local list = { old() }
  for i = 2, #list, 2 do
    if list[i] == "taxi" then return { index = i / 2 } end
  end
  return nil
end

function Api.SelectGossipOption(option)
  local select = lookup("C_GossipInfo.SelectOption")
  if select and option.id then return pcall(select, option.id) and true or false end
  local old = lookup("SelectGossipOption")
  if old and option.index then return pcall(old, option.index) and true or false end
  return false
end

-- The world map's quest list (QuestLogNotes.lua): its scroll frame (QuestScrollFrame, with the
-- search box and Contents) and the pool of its quest buttons (titleFramePool: each with questID
-- and info), or nil when the client has no such list.
function Api.GetQuestLogList()
  local scroll = _G.QuestScrollFrame
  if type(scroll) ~= "table" then return nil end
  local pool = scroll.titleFramePool
  if type(pool) ~= "table" or type(pool.EnumerateActive) ~= "function" then return scroll, nil end
  return scroll, pool
end

-- fn() runs after the game builds that list again (QuestLogQuests_Update). False when it can't.
function Api.HookQuestLogUpdate(fn)
  if type(lookup("QuestLogQuests_Update")) ~= "function" or not hooksecurefunc then return false end
  return pcall(hooksecurefunc, "QuestLogQuests_Update", fn) and true or false
end

-- Opens (or closes) the game's quest log.
function Api.OpenQuestLog()
  local f = lookup("ToggleQuestLog")
  return f ~= nil and pcall(f) and true or false
end

-- Takes the flight to that node of the open flight master's map (as clicking it does).
function Api.TakeTaxiNode(index)
  local f = lookup("TakeTaxiNode")
  if not (f and index) then return false end
  return pcall(f, index) and true or false
end

-- Travel --------------------------------------------------------------------

local HEARTHSTONE = 6948
local GLOBAL_COOLDOWN = 1.5 -- seconds

-- True inside a building or a cave (the game's own "indoors").
function Api.IsIndoors()
  local f = lookupKept("IsIndoors")
  if not f then return false end
  local indoors = f()
  if not readable(indoors) then return false end
  return indoors and true or false
end

-- UnitPosition("player") as the game gives it: y (north), x (west), z, instance; nil where the
-- game hides it (inside instances, or a secret value in combat).
function Api.GetUnitPosition()
  local f = lookup("UnitPosition")
  if not f then return nil end
  local ok, y, x, z, instance = pcall(f, "player")
  if not ok then return nil end
  if not (readable(y) and readable(x)) then return nil end
  if not readable(z) then z = nil end
  if not readable(instance) then instance = nil end
  return y, x, z, instance
end

-- Your height in yards (UnitPosition's third value), or nil when the client doesn't give it:
-- the retail and Classic clients answer 0 there, so 0 counts as unknown (Heights.lua).
function Api.GetPlayerHeight()
  local y, _, z = Api.GetUnitPosition()
  if not y or type(z) ~= "number" or z == 0 then return nil end
  return z
end

-- In the air (a jump, a fall) or swimming: height changes there are no stairs.
function Api.IsFalling()
  local f = lookupKept("IsFalling")
  local falling = f and f()
  return readable(falling) and falling and true or false
end

function Api.IsSwimming()
  local f = lookupKept("IsSwimming")
  local swimming = f and f()
  return readable(swimming) and swimming and true or false
end

function Api.IsFallingOrSwimming()
  return Api.IsFalling() or Api.IsSwimming()
end

-- The 3D distance to what the game's navigation tracks (the in-world waypoint of the super-tracked
-- quest), when the client has it (C_Navigation, retail): a check on heights for /gm debug.
-- Returns the distance (or nil) and whether the function exists.
function Api.GetNavigationDistance()
  local f = lookup("C_Navigation.GetDistance")
  if not f then return nil, false end
  local ok, distance = pcall(f)
  if not ok or not readable(distance) or type(distance) ~= "number" then return nil, true end
  return distance, true
end

function Api.IsOnTaxi()
  local f = lookupKept("UnitOnTaxi")
  return f and f("player") and true or false
end

-- Running speed in yards per second (higher when mounted), or nil. In combat the game hides
-- speeds, so the last one it showed is kept.
local lastRunSpeed, lastSpeed
function Api.GetRunSpeed()
  local f = lookup("GetUnitSpeed")
  if not f then return nil end
  local _, run = f("player")
  if readable(run) then lastRunSpeed = run end
  return lastRunSpeed
end

-- How fast you are moving now (yards per second), or your running speed when standing
-- still; the last known one while the game hides it. nil if never known.
function Api.GetMoveSpeed()
  local f = lookup("GetUnitSpeed")
  if not f then return nil end
  local current, run = f("player")
  if readable(current) and readable(run) then
    lastSpeed = (current > 0) and current or run
    lastRunSpeed = run
  end
  return lastSpeed
end

-- Name of the place your hearthstone takes you (localized), or nil.
function Api.GetBindLocation()
  local f = lookup("GetBindLocation")
  return f and f() or nil
end

function Api.HasHearthstone()
  local f = lookup("C_Item.GetItemCount") or lookup("GetItemCount")
  return f ~= nil and (f(HEARTHSTONE) or 0) > 0
end

-- Seconds until the hearthstone can be used (0 = ready). While the game hides the cooldown,
-- an hour: not ready, as far as the guide can tell.
-- The end of the stone's hour is kept once read: a reading that says "ready" before it is not
-- believed (15/11/2026, at Darnassus's auction house, the stone with 6 minutes to go: every 10 s
-- the way was planned with the stone for a moment, and the arrow and the window took turns; the
-- game's numbers were right just after). Only "ready" said for READY_CONFIRM seconds in a row is
-- believed then (something may really end the cooldown early). Those readings are counted for
-- /gm debug.
local READY_CONFIRM = 3
local hearthEnds, readySince = 0, nil
local hearthOdd = { n = 0 }
function Api.GetHearthstoneCooldown()
  local f = lookupKept("C_Container.GetItemCooldown") or lookupKept("GetItemCooldown")
  if not f then return 0 end
  local start, duration = f(HEARTHSTONE)
  if start ~= nil and not (readable(start) and readable(duration)) then return 3600 end
  local now = GetTime()
  -- (the global cooldown of a spell you cast shows on the stone too: a second and a half, not
  -- the stone's own hour)
  if start and start ~= 0 and duration and duration > GLOBAL_COOLDOWN then
    hearthEnds, readySince = start + duration, nil
    return math.max(0, hearthEnds - now)
  end
  if hearthEnds - now > 1 then
    readySince = readySince or now
    if now - readySince < READY_CONFIRM then
      hearthOdd.n = hearthOdd.n + 1
      hearthOdd.last = ("%s/%s at %.1f"):format(tostring(start), tostring(duration), now)
      return hearthEnds - now
    end
    hearthEnds = 0
  end
  readySince = nil
  return 0
end

-- How often the game said "ready" while the stone's hour wasn't over, and the last such reading.
function Api.GetHearthstoneOddReads()
  return hearthOdd.n, hearthOdd.last
end

-- The game's own numbers for the stone's cooldown (start, duration), for the diagnostics.
function Api.GetHearthstoneCooldownRaw()
  local f = lookup("C_Container.GetItemCooldown") or lookup("GetItemCooldown")
  if not f then return nil end
  local start, duration = f(HEARTHSTONE)
  if not (readable(start) and readable(duration)) then return "secret", "secret" end
  return start and math.floor(start * 10) / 10, duration
end

-- What the hearthstone button uses (Arrow.lua): "item:6948", as /use takes it.
Api.HEARTHSTONE_ITEM = "item:" .. HEARTHSTONE

-- The hearthstone's icon (the game's own), for the button.
function Api.GetHearthstoneIcon()
  local f = lookup("C_Item.GetItemIconByID") or lookup("GetItemIcon")
  return f and f(HEARTHSTONE) or "Interface\\Icons\\INV_Misc_Rune_01"
end

-- How many of an item you carry (0 when the game can't tell).
function Api.GetItemCount(itemID)
  local f = lookup("C_Item.GetItemCount") or lookup("GetItemCount")
  if not (f and itemID) then return 0 end
  local count = f(itemID)
  return readable(count) and tonumber(count) or 0
end

-- Whether the effect an item gives when used is on you now (a potion's disguise: the Shadowy
-- Potion, Jaedenar). By the item's spell id, else by its name; nil when the game can't tell.
function Api.HasItemBuff(itemID)
  local spellOf = lookup("C_Item.GetItemSpell") or lookup("GetItemSpell")
  if not (spellOf and itemID) then return nil end
  local name, spellID = spellOf(itemID)
  if not (readable(name) or readable(spellID)) then return nil end
  local byID = lookup("C_UnitAuras.GetPlayerAuraBySpellID")
  if byID and spellID then
    local ok, aura = pcall(byID, spellID)
    if ok and aura then return true end
  end
  local byName = lookup("C_UnitAuras.GetAuraDataBySpellName")
  if byName and name then
    local ok, aura = pcall(byName, "player", name, "HELPFUL")
    if ok and aura then return true end
    ok, aura = pcall(byName, "player", name, "HARMFUL")
    if ok and aura then return true end
    return false
  end
  local unitAura = lookup("UnitAura")
  if unitAura and name then
    for _, filter in ipairs({ "HELPFUL", "HARMFUL" }) do
      for i = 1, 40 do
        local auraName, _, _, _, _, _, _, _, _, auraSpell = unitAura("player", i, filter)
        if not auraName then break end
        if readable(auraName) and (auraName == name or (spellID and auraSpell == spellID)) then return true end
      end
    end
    return false
  end
  return nil
end

-- Whether an aura (by its spell id) is on you: a debuff a quest needs (Mother's Milk). By the id,
-- else by the spell's name; nil when the game can't tell.
function Api.HasPlayerAura(spellID)
  if not spellID then return nil end
  local byID = lookup("C_UnitAuras.GetPlayerAuraBySpellID")
  if byID then
    local ok, aura = pcall(byID, spellID)
    if ok and aura then return true end
  end
  local nameOf = lookup("C_Spell.GetSpellName") or lookup("GetSpellInfo")
  local name = nameOf and nameOf(spellID)
  if not readable(name) then name = nil end
  local byName = lookup("C_UnitAuras.GetAuraDataBySpellName")
  if byName and name then
    for _, filter in ipairs({ "HARMFUL", "HELPFUL" }) do
      local ok, aura = pcall(byName, "player", name, filter)
      if ok and aura then return true end
    end
    return false
  end
  local unitAura = lookup("UnitAura")
  if unitAura then
    for _, filter in ipairs({ "HARMFUL", "HELPFUL" }) do
      for i = 1, 40 do
        local auraName, _, _, _, _, _, _, _, _, auraSpell = unitAura("player", i, filter)
        if not auraName then break end
        if (readable(auraSpell) and auraSpell == spellID) or (name and readable(auraName) and auraName == name) then return true end
      end
    end
    return false
  end
  return byID and false or nil
end

-- How many of an item you have in your bags and your bank (the bank counts once the game has
-- seen it); the bags alone when the client can't tell.
function Api.GetItemCountAll(itemID)
  local f = lookup("C_Item.GetItemCount") or lookup("GetItemCount")
  if not (f and itemID) then return 0 end
  local ok, count = pcall(f, itemID, true)
  if not ok then count = f(itemID) end
  return readable(count) and tonumber(count) or 0
end

-- An item's icon by ID (the game's own), or nil.
function Api.GetItemIcon(itemID)
  local f = lookup("C_Item.GetItemIconByID") or lookup("GetItemIcon")
  return f and itemID and f(itemID) or nil
end

-- True during a fight: the game locks its secure buttons (like the hearthstone one), which
-- can't be shown, hidden or moved until it ends.
function Api.InCombatLockdown()
  local f = lookup("InCombatLockdown")
  return f and f() and true or false
end

-- The flight master's map, while it is open: array of
-- { index, nodeID, name, known, mapID, x, y } (index: the node's slot, as the map's buttons
-- number them; position 0..1 on mapID, when the client gives it).
function Api.GetTaxiNodes()
  local getMapID = lookup("GetTaxiMapID")
  local getAll = lookup("C_TaxiMap.GetAllTaxiNodes")
  if getMapID and getAll then
    local mapID = getMapID()
    local nodes = mapID and getAll(mapID)
    if nodes and #nodes > 0 then
      local out = {}
      for _, node in ipairs(nodes) do
        local x, y
        if node.position then x, y = node.position:GetXY() end
        out[#out + 1] = {
          index = node.slotIndex,
          nodeID = node.nodeID,
          name = node.name,
          known = node.state == 0 or node.state == 1, -- Enum.FlightPathState: Current, Reachable
          current = node.state == 0, -- where you are
          mapID = mapID,
          x = x,
          y = y,
        }
      end
      return out
    end
  end

  local count, name, kind = lookup("NumTaxiNodes"), lookup("TaxiNodeName"), lookup("TaxiNodeGetType")
  if not (count and name and kind) then return {} end
  local out = {}
  for i = 1, count() or 0 do
    local state = kind(i)
    out[#out + 1] = { index = i, name = name(i), known = state == "CURRENT" or state == "REACHABLE", current = state == "CURRENT" }
  end
  return out
end

-- Quest item and target buttons (Buttons.lua) ---------------------------------------

-- The item a quest in your log gives you to use (the game's "special item": a flare, a
-- totem, a sample to take): { item = "item:<id>" (as /use and the secure button take it),
-- link, icon, showWhenComplete }, or nil.
function Api.GetQuestSpecialItem(questID)
  local getIndex, get = lookup("C_QuestLog.GetLogIndexForQuestID"), lookup("GetQuestLogSpecialItemInfo")
  if not (questID and getIndex and get) then return nil end
  local index = getIndex(questID)
  if not index then return nil end
  local link, icon, _, showWhenComplete = get(index)
  if not (readable(link) and type(link) == "string") then return nil end
  local id = link:match("item:(%d+)")
  if not id then return nil end
  return { item = "item:" .. id, link = link, icon = icon, showWhenComplete = showWhenComplete and true or false }
end

-- The NPC id of a unit ("target", "mouseover", "npc"), from its GUID
-- ("Creature-0-1-2-3-<id>-..."), or nil (a player, nothing there, or hidden by the game).
function Api.GetUnitNpcID(unit)
  local f = lookup("UnitGUID")
  if not f then return nil end
  local guid = f(unit)
  if not (readable(guid) and type(guid) == "string") then return nil end
  local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
  if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
  return tonumber(id)
end

-- A unit's name as the game shows it (in the client's language), or nil.
function Api.GetUnitName(unit)
  local f = lookup("UnitName")
  if not f then return nil end
  local name = f(unit)
  if not (readable(name) and type(name) == "string") or name == "" then return nil end
  return name
end

-- True when a player controls the unit (a pet, a summoned demon): its name is its own, not the
-- creature's (27/11/2026: the warlock's imp was learned as "Jubyap" for every Imp).
function Api.IsPlayerControlled(unit)
  local f = lookup("UnitPlayerControlled")
  if not f then return false end
  local controlled = f(unit)
  return readable(controlled) and controlled and true or false
end

-- True when you have a target (nil while the game hides it).
function Api.HasTarget()
  local f = lookup("UnitExists")
  if not f then return nil end
  local exists = f("target")
  if not readable(exists) then return nil end
  return exists and true or false
end

-- The key bound to one of guide.me's buttons ("CLICK GuideMeItemButton:LeftButton"), short
-- as the action bars show it ("S-3"), or nil.
function Api.GetButtonKey(buttonName)
  local getKey, getText = lookup("GetBindingKey"), lookup("GetBindingText")
  if not getKey then return nil end
  local key = getKey("CLICK " .. buttonName .. ":LeftButton")
  if not key then return nil end
  return getText and getText(key, true) or key
end

-- The flight paths the world map knows for a map (a continent, or the zone you are in),
-- without the flight master's map: { name, known, mapID, x, y }, with `known` only when the
-- game says so (`explicit` tells whether every node came with that). Empty when the client
-- can't tell.
function Api.GetWorldMapTaxiNodes(mapID)
  local get = lookup("C_TaxiMap.GetTaxiNodesForMap")
  if not (get and mapID) then return {}, false end
  local ok, nodes = pcall(get, mapID)
  if not (ok and type(nodes) == "table") then return {}, false end
  local states = _G.Enum and _G.Enum.FlightPathState
  local out, explicit = {}, true
  for _, node in ipairs(nodes) do
    if type(node) == "table" then
      local known
      if node.isUndiscovered == true then
        known = false
      elseif states and node.state ~= nil then
        known = node.state == states.Current or node.state == states.Reachable
      elseif node.isUndiscovered == false then
        known = true
      else
        known, explicit = false, false -- the game didn't say: not counted either way
      end
      local x, y
      if node.position and node.position.GetXY then x, y = node.position:GetXY() end
      -- Every field the game gave (not the position), for /gm debug.
      local fields = {}
      for key, value in pairs(node) do
        if key ~= "position" and type(value) ~= "table" then fields[#fields + 1] = key .. "=" .. tostring(value) end
      end
      table.sort(fields)
      out[#out + 1] = { name = node.name, known = known, mapID = mapID, x = x, y = y,
        fields = table.concat(fields, " ") }
    end
  end
  return out, explicit and #out > 0
end

-- The button of a node on the flight map (the Classic TaxiFrame), or nil.
function Api.GetTaxiButton(index)
  return index and _G["TaxiButton" .. index] or nil
end

-- Calls fn(node name) when you pick a flight on the flight master's map ("Ironforge, Dun
-- Morogh"), before the take-off. False when the client can't tell.
function Api.HookTakeTaxi(fn)
  local hook, name = lookup("hooksecurefunc"), lookup("TaxiNodeName")
  if not (hook and lookup("TakeTaxiNode")) then return false end
  hook("TakeTaxiNode", function(index) fn(name and name(index)) end)
  return true
end

-- Items and instances ---------------------------------------------------------

-- A Hardcore character (one death is the end): never suggest dying.
function Api.IsHardcore()
  local f = lookup("C_GameRules.IsHardcoreActive")
  if not f then return false end
  local ok, on = pcall(f)
  return ok and readable(on) and on and true or false
end

-- Dead or a ghost right now.
function Api.IsDeadOrGhost()
  local f = lookup("UnitIsDeadOrGhost")
  if not f then return false end
  local dead = f("player")
  return readable(dead) and dead and true or false
end

function Api.IsInInstance()
  local f = lookup("IsInInstance")
  return f and f() and true or false
end

-- Item details, or nil until the client has loaded the item (it is requested then):
-- { name, link, quality, level, requiredLevel, classID, subclassID, equipLoc }.
-- `item` is an item ID or an item link (a link keeps its random suffix, "of the Tiger").
-- The items guide.me asked for and the game hadn't loaded yet: only their arrival
-- (GET_ITEM_INFO_RECEIVED) concerns the window, the bag marks and the vendor panel. At the auction
-- house thousands of items load one after another (15/11/2026, in the game: the read "travando
-- bastante"), and redrawing all that for each of them froze the game.
local itemsWanted = {}
-- An item is asked for at most every few seconds, and one the game says doesn't exist (the
-- second value of GET_ITEM_INFO_RECEIVED false) not again: asking, the answer and redrawing went
-- round and round for such an item.
-- An item that arrived is no longer waited for (on the next frame: the others hear this arrival
-- first): before, any later arrival of it, asked by a window of the game, redrew the marks again
-- (15/11/2026, GuideMeDB.markFlips: the same items "arrived" 23 times). One that arrives three times
-- with nothing to show is not asked for again.
local ASK_AGAIN = 5
local EMPTY_ARRIVALS = 3
local itemsAsked, itemsDead, itemsEmpty = {}, {}, {}
do
  local frame = CreateFrame("Frame")
  frame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
  frame:SetScript("OnEvent", function(_, _, itemID, success)
    if not itemID then return end
    if success == false then
      itemsDead[itemID] = true
      return
    end
    if not itemsWanted[itemID] then return end
    local f = lookupKept("C_Item.GetItemInfo") or lookupKept("GetItemInfo")
    if f and f(itemID) then
      Api.After(0, function() itemsWanted[itemID] = nil end)
    else
      itemsEmpty[itemID] = (itemsEmpty[itemID] or 0) + 1
      if itemsEmpty[itemID] >= EMPTY_ARRIVALS then itemsDead[itemID] = true end
    end
  end)
end
local function ItemIDOf(item)
  if type(item) == "number" then return item end
  return tonumber(tostring(item or ""):match("item:(%d+)")) or tonumber(item)
end
local function RequestItem(item, quiet)
  local itemID = ItemIDOf(item)
  if not itemID or itemsDead[itemID] then return end
  if not quiet then itemsWanted[itemID] = true end
  local now = GetTime()
  if itemsAsked[itemID] and now - itemsAsked[itemID] < ASK_AGAIN then return end
  itemsAsked[itemID] = now
  local request = lookupKept("C_Item.RequestLoadItemDataByID")
  if request then pcall(request, itemID) end
end

-- Whether guide.me waits for this item (the arguments of GET_ITEM_INFO_RECEIVED).
function Api.IsItemWanted(itemID, success)
  return itemID ~= nil and success ~= false and itemsWanted[itemID] == true and not itemsDead[itemID]
end

-- (quiet: asked for without redrawing the window and the marks when it arrives: the Gear tab asks
-- for hundreds, and listens for them itself, Gear.lua)
function Api.GetItemInfo(item, quiet)
  local f = lookup("C_Item.GetItemInfo") or lookup("GetItemInfo")
  if not f then return nil end
  local name, link, quality, level, requiredLevel, _, _, stack, equipLoc, _, _, classID, subclassID, bindType = f(item)
  if not name then
    RequestItem(item, quiet)
    return nil
  end
  return {
    name = name, link = link, quality = quality, level = level, requiredLevel = requiredLevel,
    classID = classID, subclassID = subclassID, equipLoc = equipLoc, bindType = bindType, stack = stack,
  }
end

-- What the client knows of an item without asking the server: { equipLoc, classID, subclassID,
-- icon }, or nil for an item it doesn't have.
function Api.GetItemInfoInstant(itemID)
  local f = lookup("C_Item.GetItemInfoInstant") or lookup("GetItemInfoInstant")
  if not f then return nil end
  local id, _, _, equipLoc, icon, classID, subclassID = f(itemID)
  if not id then return nil end
  return { equipLoc = equipLoc, classID = classID, subclassID = subclassID, icon = icon }
end

-- An item the game said doesn't exist (asked for and answered "no").
function Api.IsItemMissing(itemID)
  return itemsDead[itemID] == true
end

-- Stats of an item link, e.g. { ITEM_MOD_STAMINA_SHORT = 5 }.
function Api.GetItemStats(link)
  local f = lookup("C_Item.GetItemStats") or lookup("GetItemStats")
  return f and link and f(link) or {}
end

function Api.GetEquippedItemLink(slot)
  return GetInventoryItemLink("player", slot)
end

-- Whether you can wear a weapon in each hand now (rogues from the start, warriors and
-- hunters once they learn it). nil when the client doesn't say.
function Api.CanDualWield()
  local f = lookup("CanDualWield")
  if not f then return nil end
  return f() and true or false
end

-- The lines of an item's tooltip as the game writes them for you:
-- { { text, r, g, b, right, rr, rg, rb } } (right: the text on the right, like the armor or
-- weapon type). The game paints red what you can't use (class, armor or weapon type,
-- level...), so this tells it in any language. From C_TooltipInfo, or a hidden tooltip in
-- older clients.
local scanTip
function Api.GetItemTooltipLines(link)
  if not link then return nil end
  local lines = {}
  local info = lookup("C_TooltipInfo.GetHyperlink")
  if info then
    local data = info(link)
    if data and data.lines then
      local surface = lookup("TooltipUtil.SurfaceArgs")
      for _, line in ipairs(data.lines) do
        if line.leftText == nil and surface then surface(line) end
        local color, rightColor = line.leftColor, line.rightColor
        lines[#lines + 1] = {
          text = line.leftText or "", r = color and color.r or 1, g = color and color.g or 1, b = color and color.b or 1,
          right = line.rightText, rr = rightColor and rightColor.r or 1, rg = rightColor and rightColor.g or 1,
          rb = rightColor and rightColor.b or 1,
        }
      end
      return lines
    end
  end
  if not scanTip then
    scanTip = CreateFrame("GameTooltip", "GuideMeScanTooltip", nil, "GameTooltipTemplate")
  end
  scanTip:SetOwner(WorldFrame or UIParent, "ANCHOR_NONE")
  scanTip:ClearLines()
  scanTip:SetHyperlink(link)
  for i = 1, scanTip:NumLines() do
    local left, right = _G["GuideMeScanTooltipTextLeft" .. i], _G["GuideMeScanTooltipTextRight" .. i]
    if left then
      local r, g, b = left:GetTextColor()
      local line = { text = left:GetText() or "", r = r or 1, g = g or 1, b = b or 1 }
      if right and right:IsShown() and right:GetText() then
        line.right = right:GetText()
        line.rr, line.rg, line.rb = right:GetTextColor()
      end
      lines[#lines + 1] = line
    end
  end
  scanTip:Hide()
  return lines
end

-- Runs fn(tooltip, link) after the game fills a tooltip with an item: through
-- TooltipDataProcessor where the client has it, else the tooltips' OnTooltipSetItem.
function Api.HookItemTooltips(fn)
  local add = lookup("TooltipDataProcessor.AddTooltipPostCall")
  local kinds = _G.Enum and _G.Enum.TooltipDataType
  if add and kinds and kinds.Item then
    add(kinds.Item, function(tooltip)
      if tooltip and tooltip.GetItem then
        local _, link = tooltip:GetItem()
        if readable(link) and type(link) == "string" then fn(tooltip, link) end
      end
    end)
    return "TooltipDataProcessor"
  end
  for _, name in ipairs({ "GameTooltip", "ItemRefTooltip" }) do
    local tooltip = _G[name]
    if tooltip and tooltip.HookScript then
      tooltip:HookScript("OnTooltipSetItem", function(self)
        local _, link = self:GetItem()
        if link then fn(self, link) end
      end)
    end
  end
  return "OnTooltipSetItem"
end

-- hooksecurefunc(name, fn) when both exist; false otherwise.
function Api.HookGlobal(name, fn)
  local hook = lookup("hooksecurefunc")
  if not (hook and lookup(name)) then return false end
  hook(name, fn)
  return true
end

-- Vendor -----------------------------------------------------------------------

function Api.GetMerchantItemLink(index)
  local f = lookup("GetMerchantItemLink")
  return f and f(index) or nil
end

-- False when the vendor shows the item in red (you can't use it, or not yet).
function Api.IsMerchantItemUsable(index)
  local modern = lookup("C_MerchantFrame.GetItemInfo")
  if modern then
    local info = modern(index)
    if info then return info.isUsable ~= false end
  end
  local f = lookup("GetMerchantItemInfo")
  if not f then return true end
  local name, _, _, _, _, _, isUsable = f(index)
  if not name then return true end
  return isUsable ~= false
end

-- Bags -------------------------------------------------------------------------

local BACKPACK_AND_BAGS = 4 -- bags 0 (the backpack) to 4

-- Grey items in your bags that a vendor buys: array of { bag, slot, itemID, value (copper) }.
function Api.GetJunkItems()
  local numSlots = lookup("C_Container.GetContainerNumSlots") or lookup("GetContainerNumSlots")
  local getInfo = lookup("C_Container.GetContainerItemInfo")
  local list = {}
  if not (numSlots and getInfo) then return list end
  local itemInfo = lookup("C_Item.GetItemInfo") or lookup("GetItemInfo")
  for bag = 0, (_G.NUM_BAG_SLOTS or BACKPACK_AND_BAGS) do
    for slot = 1, numSlots(bag) or 0 do
      local info = getInfo(bag, slot)
      if type(info) == "table" and info.itemID and not info.hasNoValue and not info.isLocked then
        -- (the quality from the item itself when the bag doesn't say)
        local quality, price
        if itemInfo then
          local _
          _, _, quality, _, _, _, _, _, _, _, price = itemInfo(info.hyperlink or info.itemID)
        end
        if info.quality ~= nil then quality = info.quality end
        if quality == 0 then
          list[#list + 1] = { bag = bag, slot = slot, itemID = info.itemID, value = (price or 0) * (info.stackCount or 1) }
        end
      end
    end
  end
  return list
end

-- Professions (Professions.lua) -----------------------------------------------------------

-- Your professions: { name, rank, max, skillLine (when the client gives it) }. The newer
-- client's profession list, else the Classic skill window's rows.
function Api.GetProfessionSkills()
  local list = {}
  local getProfessions, getInfo = lookup("GetProfessions"), lookup("GetProfessionInfo")
  if getProfessions and getInfo then
    local indexes = { getProfessions() }
    for i = 1, 6 do
      local index = indexes[i]
      if index then
        local name, _, rank, max, _, _, skillLine = getInfo(index)
        if name then list[#list + 1] = { name = name, rank = rank or 0, max = max or 0, skillLine = skillLine } end
      end
    end
    return list
  end
  local count, getLine = lookup("GetNumSkillLines"), lookup("GetSkillLineInfo")
  if not (count and getLine) then return list end
  for i = 1, count() or 0 do
    local name, isHeader, _, rank, _, _, max = getLine(i)
    if name and not isHeader and max and max > 1 then list[#list + 1] = { name = name, rank = rank or 0, max = max } end
  end
  return list
end

-- The open profession window (the crafting advisor, Crafting.lua) -------------------------
-- { name, rank, max, window, kind, recipes = { { id, name, icon, color ("orange", "yellow",
-- "green" or "gray"), available, reagents = { { itemID, name, need, have } } } } }, or nil when
-- no profession window is open. Three ways, whichever the client has: the newer profession
-- window (C_TradeSkillUI), Classic's trade skill window and Classic's craft window (Enchanting).

local DIFFICULTY_COLOR = { [0] = "orange", [1] = "yellow", [2] = "green", [3] = "gray" }
local TYPE_COLOR = { optimal = "orange", medium = "yellow", easy = "green", trivial = "gray" }

local function Shown(name)
  local frame = _G[name]
  return frame and frame.IsShown and frame:IsShown() and frame or nil
end

local function ItemIDOf(link)
  return type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
end

local function ModernCraft(window)
  local ids, info = lookup("C_TradeSkillUI.GetAllRecipeIDs"), lookup("C_TradeSkillUI.GetRecipeInfo")
  if not (ids and info) then return nil end
  local craft = { window = window, kind = "modern", recipes = {} }
  for _, getter in ipairs({ "C_TradeSkillUI.GetChildProfessionInfo", "C_TradeSkillUI.GetBaseProfessionInfo" }) do
    local f = lookup(getter)
    local ok, p = pcall(f or function() end)
    if ok and type(p) == "table" and (p.maxSkillLevel or 0) > 0 then
      craft.name, craft.rank, craft.max = p.professionName, p.skillLevel, p.maxSkillLevel
      break
    end
  end
  local schematic = lookup("C_TradeSkillUI.GetRecipeSchematic")
  for _, id in ipairs(ids() or {}) do
    local r = info(id)
    if type(r) == "table" and r.learned ~= false and r.name then
      local recipe = { id = id, name = r.name, icon = r.icon, color = DIFFICULTY_COLOR[r.relativeDifficulty] or "gray",
        available = r.numAvailable or 0, reagents = {}, spell = id }
      local ok, s = pcall(schematic or function() end, id, false)
      if ok and type(s) == "table" then
        for _, slot in ipairs(s.reagentSlotSchematics or {}) do
          local first = slot.reagents and slot.reagents[1]
          -- (the basic ones: the optional and finishing reagents aren't needed)
          if first and first.itemID and (slot.reagentType == nil or slot.reagentType == 1) then
            recipe.reagents[#recipe.reagents + 1] = { itemID = first.itemID, need = slot.quantityRequired or 1,
              have = Api.GetItemCount(first.itemID) }
          end
        end
      end
      craft.recipes[#craft.recipes + 1] = recipe
    end
  end
  return craft
end

-- Classic's trade skill window (prefix "TradeSkill") or craft window (prefix "Craft").
local function ClassicCraft(window, kind)
  local trade = kind == "trade"
  local count = lookup(trade and "GetNumTradeSkills" or "GetNumCrafts")
  local info = lookup(trade and "GetTradeSkillInfo" or "GetCraftInfo")
  if not (count and info) then return nil end
  local line = lookup(trade and "GetTradeSkillLine" or "GetCraftDisplaySkillLine")
  local craft = { window = window, kind = kind, recipes = {} }
  if line then craft.name, craft.rank, craft.max = line() end
  local numReagents = lookup(trade and "GetTradeSkillNumReagents" or "GetCraftNumReagents")
  local reagentInfo = lookup(trade and "GetTradeSkillReagentInfo" or "GetCraftReagentInfo")
  local reagentLink = lookup(trade and "GetTradeSkillReagentItemLink" or "GetCraftReagentItemLink")
  local icon = lookup(trade and "GetTradeSkillIcon" or "GetCraftIcon")
  -- the recipe's spell (its link is "enchant:<spell>" or "spell:<spell>") and what it makes
  local recipeLink = lookup(trade and "GetTradeSkillRecipeLink" or "GetCraftRecipeLink")
  local madeLink = lookup(trade and "GetTradeSkillItemLink" or "GetCraftItemLink")
  local function SpellOf(i)
    for _, f in ipairs({ recipeLink, madeLink }) do
      local ok, link = pcall(f or function() end, i)
      local spell = ok and type(link) == "string" and tonumber(link:match("enchant:(%d+)") or link:match("spell:(%d+)"))
      if spell then return spell end
    end
  end
  for i = 1, count() or 0 do
    local name, kindOf, available
    if trade then
      name, kindOf, available = info(i)
    else
      local _
      name, _, kindOf, available = info(i)
    end
    if name and kindOf ~= "header" and TYPE_COLOR[kindOf] then
      local made = madeLink and select(2, pcall(madeLink, i))
      local recipe = { id = i, name = name, icon = icon and icon(i), color = TYPE_COLOR[kindOf],
        available = available or 0, reagents = {}, spell = SpellOf(i), itemID = ItemIDOf(made) }
      for r = 1, numReagents and numReagents(i) or 0 do
        local reagentName, _, need, have = reagentInfo(i, r)
        recipe.reagents[#recipe.reagents + 1] = { itemID = ItemIDOf(reagentLink and reagentLink(i, r)),
          name = reagentName, need = need or 1, have = have or 0 }
      end
      craft.recipes[#craft.recipes + 1] = recipe
    end
  end
  return craft
end

-- Classic's windows first. The newer one only when the game says which profession it shows and
-- your skill in it: on Forever, a frame of that name is the professions book (the list of
-- your professions, no recipes), and the recipes it would read are the last window's.
function Api.GetOpenCraft()
  local window = Shown("TradeSkillFrame")
  if window then return ClassicCraft(window, "trade") end
  window = Shown("CraftFrame")
  if window then return ClassicCraft(window, "craft") end
  window = Shown("ProfessionsFrame")
  if window then
    local ready = lookup("C_TradeSkillUI.IsTradeSkillReady")
    if ready and not ready() then return nil end
    local craft = ModernCraft(window)
    if craft and craft.name and (craft.max or 0) > 0 then return craft end
  end
  return nil
end

-- Shows a recipe in the open window (a click on the advisor's line).
function Api.SelectCraftRecipe(craft, recipe)
  if craft.kind == "modern" then
    local f = lookup("C_TradeSkillUI.OpenRecipe")
    if f then pcall(f, recipe.id) end
  elseif craft.kind == "trade" then
    local f = lookup("TradeSkillFrame_SetSelection") or lookup("SelectTradeSkill")
    if f then pcall(f, recipe.id) end
    local update = lookup("TradeSkillFrame_Update")
    if update then pcall(update) end
  else
    local f = lookup("CraftFrame_SetSelection") or lookup("SelectCraft")
    if f then pcall(f, recipe.id) end
    local update = lookup("CraftFrame_Update")
    if update then pcall(update) end
  end
end

-- A faction's name in the client's language, or nil.
function Api.GetFactionName(factionID)
  local f = lookup("GetFactionInfoByID")
  if f then
    local ok, name = pcall(f, factionID)
    if ok and type(name) == "string" then return name end
  end
  f = lookup("C_Reputation.GetFactionDataByID")
  if f then
    local ok, info = pcall(f, factionID)
    if ok and type(info) == "table" then return info.name end
  end
  return nil
end

-- Groups and addon messages (Group.lua) --------------------------------------------------

-- In a party (not a raid).
function Api.IsInParty()
  local inGroup, inRaid = lookup("IsInGroup"), lookup("IsInRaid")
  if not inGroup then return false end
  return inGroup() and not (inRaid and inRaid()) or false
end

function Api.RegisterAddonPrefix(prefix)
  local f = lookup("C_ChatInfo.RegisterAddonMessagePrefix") or lookup("RegisterAddonMessagePrefix")
  if f then pcall(f, prefix) end
end

-- To the party, unseen in the chat.
function Api.SendAddonMessage(prefix, message)
  local f = lookup("C_ChatInfo.SendAddonMessage") or lookup("SendAddonMessage")
  if f then pcall(f, prefix, message, "PARTY") end
end

-- "Ana-Forever" -> "Ana".
function Api.ShortName(name)
  if type(name) ~= "string" then return nil end
  local ambiguate = lookup("Ambiguate")
  if ambiguate then return ambiguate(name, "short") end
  return name:match("^[^%-]+")
end

function Api.GetPlayerName()
  return (UnitName("player"))
end

-- True when that name is in your party.
function Api.IsInMyParty(name)
  for i = 1, 4 do
    local unitName = UnitName("party" .. i)
    if unitName and Api.ShortName(unitName) == name then return true end
  end
  return false
end

-- Every item in your bags: { bag, slot, itemID, link, count, quality, locked, noValue (a vendor
-- doesn't buy it), bound (true or false when the client says; nil when it doesn't: see
-- Api.IsBagItemBound) }.
function Api.GetBagItems()
  local numSlots = lookup("C_Container.GetContainerNumSlots") or lookup("GetContainerNumSlots")
  local getInfo = lookup("C_Container.GetContainerItemInfo")
  local list = {}
  if not (numSlots and getInfo) then return list end
  for bag = 0, (_G.NUM_BAG_SLOTS or BACKPACK_AND_BAGS) do
    for slot = 1, numSlots(bag) or 0 do
      local info = getInfo(bag, slot)
      if type(info) == "table" and info.itemID then
        list[#list + 1] = { bag = bag, slot = slot, itemID = info.itemID, link = info.hyperlink, count = info.stackCount or 1,
          quality = info.quality, locked = info.isLocked and true or false, noValue = info.hasNoValue and true or false,
          bound = type(info.isBound) == "boolean" and info.isBound or nil }
      end
    end
  end
  return list
end

-- Whether the item in a bag slot is bound to you (soulbound): the client's word when it gives
-- one, else the tooltip's "Soulbound" line. nil when neither tells.
local bagTip
function Api.IsBagItemBound(bag, slot)
  local getInfo = lookup("C_Container.GetContainerItemInfo")
  local info = getInfo and getInfo(bag, slot)
  if type(info) == "table" and type(info.isBound) == "boolean" then return info.isBound end
  local soulbound = type(_G.ITEM_SOULBOUND) == "string" and _G.ITEM_SOULBOUND
  if not soulbound then return nil end
  local tooltipInfo = lookup("C_TooltipInfo.GetBagItem")
  if tooltipInfo then
    local data = tooltipInfo(bag, slot)
    if data and data.lines then
      local surface = lookup("TooltipUtil.SurfaceArgs")
      for _, line in ipairs(data.lines) do
        if line.leftText == nil and surface then surface(line) end
        if line.leftText == soulbound then return true end
      end
      return false
    end
  end
  if not bagTip then bagTip = CreateFrame("GameTooltip", "GuideMeBagTooltip", nil, "GameTooltipTemplate") end
  if not bagTip.SetBagItem then return nil end
  bagTip:SetOwner(WorldFrame or UIParent, "ANCHOR_NONE")
  bagTip:ClearLines()
  bagTip:SetBagItem(bag, slot)
  local bound = false
  for i = 2, math.min(6, bagTip:NumLines()) do
    local left = _G["GuideMeBagTooltipTextLeft" .. i]
    if left and left:GetText() == soulbound then bound = true break end
  end
  bagTip:Hide()
  return bound
end

-- What a vendor pays for one of an item (copper), or nil until the game has loaded it (it is
-- requested then). `quiet`: the auction house's thousands, whose arrival concerns only it.
function Api.GetItemSellPrice(item, quiet)
  local f = lookupKept("C_Item.GetItemInfo") or lookupKept("GetItemInfo")
  if not (f and item) then return nil end
  local name, _, _, _, _, _, _, _, _, _, price = f(item)
  if not name then
    RequestItem(item, quiet)
    return nil
  end
  return tonumber(price) or 0
end

-- An item's required level and class (Market.lua: who uses it), asked like the vendor price above.
function Api.GetItemUseLevel(item, quiet)
  local f = lookupKept("C_Item.GetItemInfo") or lookupKept("GetItemInfo")
  if not (f and item) then return nil end
  local name, _, _, _, requiredLevel, _, _, _, equipLoc, _, _, classID, subclassID = f(item)
  if not name then
    RequestItem(item, quiet)
    return nil
  end
  return tonumber(requiredLevel) or 0, classID, subclassID, equipLoc
end

-- The levels of your guild's members online now or in the last `days` days (Market.lua: a sample
-- of who plays on the realm, for what they buy). nil outside a guild or before the roster loads.
function Api.GetGuildLevels(days)
  local inGuild, num, info = lookup("IsInGuild"), lookup("GetNumGuildMembers"), lookup("GetGuildRosterInfo")
  if not (inGuild and num and info and inGuild()) then return nil end
  local lastOnline = lookup("GetGuildRosterLastOnline")
  local total = num()
  if not readable(total) or (total or 0) <= 0 then return nil end
  local levels = {}
  for i = 1, total do
    local name, _, _, level, _, _, _, _, online = info(i)
    if name and readable(level) and (level or 0) > 0 then
      local recent = online
      if not recent and lastOnline then
        local years, months, d = lastOnline(i)
        recent = (years or 0) == 0 and (months or 0) == 0 and (d or 0) <= days
      end
      if recent then levels[#levels + 1] = level end
    end
  end
  return levels
end

-- Asks the game for the guild's roster (GUILD_ROSTER_UPDATE when it comes).
function Api.RequestGuildRoster()
  local f = lookup("C_GuildInfo.GuildRoster") or lookup("GuildRoster")
  if f then pcall(f) end
end

-- Your money, in copper.
function Api.GetMoney()
  local f = lookup("GetMoney")
  local money = f and f()
  return readable(money) and tonumber(money) or 0
end

-- "1g 23s 45c" with the game's coin icons (GetCoinTextureString), else in letters.
function Api.MoneyText(copper)
  copper = math.max(0, math.floor(copper or 0))
  local f = lookup("GetCoinTextureString")
  if f then
    local ok, text = pcall(f, copper)
    if ok and type(text) == "string" and text ~= "" then return text end
  end
  local gold, silver, rest = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
  local parts = {}
  if gold > 0 then parts[#parts + 1] = gold .. "g" end
  if silver > 0 then parts[#parts + 1] = silver .. "s" end
  if rest > 0 or #parts == 0 then parts[#parts + 1] = rest .. "c" end
  return table.concat(parts, " ")
end

-- The most worn piece you wear: { percent (0 to 100), broken (pieces at 0) }, or nil when
-- nothing you wear wears out.
function Api.GetDurability()
  local f = lookup("GetInventoryItemDurability")
  if not f then return nil end
  local lowest, broken
  for slot = 1, 18 do
    local current, maximum = f(slot)
    if readable(current) and readable(maximum) and current and maximum and maximum > 0 then
      local percent = current / maximum * 100
      if not lowest or percent < lowest then lowest = percent end
      if current <= 0 then broken = (broken or 0) + 1 end
    end
  end
  if not lowest then return nil end
  return { percent = lowest, broken = broken or 0 }
end

-- The open vendor's items: { { index, itemID, link, price (copper, for `per` of them), per (how
-- many one purchase gives), available (-1: no limit) } }.
function Api.GetMerchantItems()
  local count = lookup("GetMerchantNumItems")
  local list = {}
  if not count then return list end
  local modern, classic = lookup("C_MerchantFrame.GetItemInfo"), lookup("GetMerchantItemInfo")
  local idOf = lookup("GetMerchantItemID")
  for index = 1, count() or 0 do
    local price, per, available
    local info = modern and modern(index)
    if type(info) == "table" then
      price, per, available = info.price, info.stackCount, info.numAvailable
    elseif classic then
      local name, _, cost, quantity, left = classic(index)
      if name then price, per, available = cost, quantity, left end
    end
    local link = Api.GetMerchantItemLink(index)
    local itemID = idOf and idOf(index) or (link and tonumber(link:match("item:(%d+)")))
    if itemID then
      list[#list + 1] = { index = index, itemID = itemID, link = link, price = price or 0, per = math.max(1, per or 1),
        available = available or -1 }
    end
  end
  return list
end

-- What a vendor's item costs besides gold (a currency, like the trade camps' Merchant's Favor, or
-- an item): { { value, name, currency (its ID, from the link), item (its ID) } }, empty when none.
function Api.GetMerchantItemCost(index)
  local count, cost = lookup("GetMerchantItemCostInfo"), lookup("GetMerchantItemCostItem")
  local list = {}
  if not (count and cost) then return list end
  for i = 1, count(index) or 0 do
    local _, value, link, name = cost(index, i)
    if value then
      local text = type(link) == "string" and link or ""
      list[#list + 1] = { value = value, name = name, currency = tonumber(text:match("currency:(%d+)")),
        item = tonumber(text:match("item:(%d+)")) }
    end
  end
  return list
end

-- The lines of a vendor's item's tooltip (like Api.GetItemTooltipLines): what it asks of you, a
-- reputation among them. From C_TooltipInfo, else a hidden tooltip; nil when neither works.
function Api.GetMerchantItemTooltipLines(index)
  local info = lookup("C_TooltipInfo.GetMerchantItem")
  if info then
    local data = info(index)
    if data and data.lines then
      local lines = {}
      local surface = lookup("TooltipUtil.SurfaceArgs")
      for _, line in ipairs(data.lines) do
        if line.leftText == nil and surface then surface(line) end
        local color = line.leftColor
        lines[#lines + 1] = { text = line.leftText or "", r = color and color.r or 1, g = color and color.g or 1, b = color and color.b or 1 }
      end
      return lines
    end
  end
  if not scanTip then
    scanTip = CreateFrame("GameTooltip", "GuideMeScanTooltip", nil, "GameTooltipTemplate")
  end
  if not scanTip.SetMerchantItem then return nil end
  scanTip:SetOwner(WorldFrame or UIParent, "ANCHOR_NONE")
  scanTip:ClearLines()
  scanTip:SetMerchantItem(index)
  local lines = {}
  for i = 1, scanTip:NumLines() do
    local left = _G["GuideMeScanTooltipTextLeft" .. i]
    if left then
      local r, g, b = left:GetTextColor()
      lines[#lines + 1] = { text = left:GetText() or "", r = r or 1, g = g or 1, b = b or 1 }
    end
  end
  scanTip:Hide()
  return lines
end

-- How much of a currency you have (C_CurrencyInfo), or nil.
function Api.GetCurrencyQuantity(currencyID)
  local f = currencyID and lookup("C_CurrencyInfo.GetCurrencyInfo")
  local info = f and f(currencyID)
  return type(info) == "table" and info.quantity or nil
end

-- Buys `count` of a vendor's item (index): in stacks for one by one items, else one purchase
-- (of `per`) at a time until there are enough. Only while the vendor's window is open.
function Api.BuyMerchantItem(index, count, per)
  local buy = lookup("BuyMerchantItem")
  if not (buy and index and count and count > 0) then return end
  per = per or 1
  if per > 1 then
    for _ = 1, math.ceil(count / per) do buy(index) end
    return
  end
  local maxStack = lookup("GetMerchantItemMaxStack")
  local stack = math.max(1, maxStack and maxStack(index) or count)
  while count > 0 do
    local n = math.min(count, stack)
    buy(index, n)
    count = count - n
  end
end

-- Sells a bag item to the open vendor (with no vendor open it would use the item instead:
-- only call it while Api.IsMerchantOpen()).
function Api.SellBagItem(bag, slot)
  local use = lookup("C_Container.UseContainerItem") or lookup("UseContainerItem")
  if use then use(bag, slot) end
end

-- Whether the open vendor repairs.
function Api.CanMerchantRepair()
  local f = lookup("CanMerchantRepair")
  return f and f() and true or false
end

-- Whether a vendor's window is open, by the game's own events (MERCHANT_SHOW to MERCHANT_CLOSED).
-- The window's IsShown was the test until 14/11/2026, and the greys were never sold in the game:
-- when the event reaches guide.me, the game may not have shown its window yet, and the sale
-- stopped before it began. Only the events, never the window: with no vendor open, "selling" an
-- item uses it. This frame is made before Vendor.lua's, so it hears the events first.
local merchantOpen = false
local merchantWatch = CreateFrame("Frame")
merchantWatch:RegisterEvent("MERCHANT_SHOW")
merchantWatch:RegisterEvent("MERCHANT_CLOSED")
merchantWatch:SetScript("OnEvent", function(_, event) merchantOpen = event == "MERCHANT_SHOW" end)

function Api.IsMerchantOpen()
  return merchantOpen
end

-- The auction house window (the shopping list of the profession plans, CraftPlan.lua): open by
-- the game's events (AUCTION_HOUSE_SHOW to _CLOSED), and the window itself once it shows: the
-- newer one (AuctionHouseFrame) or Classic's (AuctionFrame).
local auctionOpen = false
local auctionWatch = CreateFrame("Frame")
pcall(auctionWatch.RegisterEvent, auctionWatch, "AUCTION_HOUSE_SHOW")
pcall(auctionWatch.RegisterEvent, auctionWatch, "AUCTION_HOUSE_CLOSED")
auctionWatch:SetScript("OnEvent", function(_, event) auctionOpen = event == "AUCTION_HOUSE_SHOW" end)

function Api.GetAuctionFrame()
  if not auctionOpen then return nil end
  for _, name in ipairs({ "AuctionHouseFrame", "AuctionFrame" }) do
    local frame = _G[name]
    if frame and frame.IsShown and frame:IsShown() then return frame end
  end
  return nil
end

-- Searches the open auction house for a name (a click on the shopping list: yours, never on its
-- own). True when a search box was there.
function Api.SearchAuctionHouse(name)
  local modern = _G.AuctionHouseFrame
  if modern and modern:IsShown() and modern.SearchBar then
    local mode = _G.AuctionHouseFrameDisplayMode
    if modern.SetDisplayMode and mode and mode.Buy then pcall(modern.SetDisplayMode, modern, mode.Buy) end
    local box = modern.SearchBar.SearchBox
    if box and box.SetText then box:SetText(name) end
    if modern.SearchBar.StartSearch then pcall(modern.SearchBar.StartSearch, modern.SearchBar) end
    return true
  end
  local classic = _G.AuctionFrame
  if classic and classic:IsShown() and _G.BrowseName then
    local tab = _G.AuctionFrameTab1
    if tab and _G.AuctionFrameTab_OnClick then pcall(_G.AuctionFrameTab_OnClick, tab) end
    _G.BrowseName:SetText(name)
    if _G.AuctionFrameBrowse_Search then pcall(_G.AuctionFrameBrowse_Search) end
    return true
  end
  return false
end

-- Key bindings that last while a frame wants them (SetOverrideBindingClick): `key` ("ALT-MOUSEWHEELUP")
-- clicks the button named `button` with the mouse button `mouse`. Not during a fight (the game
-- forbids it then). True when set.
function Api.SetOverrideClick(owner, key, button, mouse)
  local f = lookup("SetOverrideBindingClick")
  if not f or Api.InCombatLockdown() then return false end
  return (pcall(f, owner, true, key, button, mouse))
end

function Api.ClearOverrides(owner)
  local f = lookup("ClearOverrideBindings")
  if not f or Api.InCombatLockdown() then return false end
  return (pcall(f, owner))
end

-- Shows one item in the game's own auction house window, ready to buy (15/11/2026, the player: a
-- search button beside each row, "a pessoa cai direto no item"): the newer house opens the item's
-- page (SelectBrowseResult, as the game does when you click a result); else its name is searched.
function Api.OpenAuctionItem(itemID, name, minPrice)
  local frame = _G.AuctionHouseFrame
  local makeKey, keyInfo = lookup("C_AuctionHouse.MakeItemKey"), lookup("C_AuctionHouse.GetItemKeyInfo")
  if frame and frame:IsShown() and type(frame.SelectBrowseResult) == "function" and makeKey then
    local key = makeKey(itemID)
    local info = keyInfo and keyInfo(key)
    if info then
      local ok = pcall(frame.SelectBrowseResult, frame, { itemKey = key, minPrice = minPrice })
      if ok then return true end
    end
  end
  return name and Api.SearchAuctionHouse(name) or false
end

-- The item whose auctions the game's own window lists now (its item page, or the commodity page):
-- the itemID, false when a page is open but its item isn't known, nil on any other page. That list
-- reads the house's search results again after every answer, whatever item the search was for
-- (Blizzard_AuctionHouseItemBuyFrame): a search of ours for another item rebuilt it under the mouse,
-- and the game's own code broke on a row left without data (15/11/2026, in the game: "attempt to
-- index local 'rowData' (a nil value)" in Blizzard_AuctionHouseUtil.lua).
function Api.AuctionPageItem()
  local frame = _G.AuctionHouseFrame
  if not (frame and frame:IsShown()) then return nil end
  local items = frame.ItemBuyFrame
  if type(items) == "table" and items.IsShown and items:IsShown() then
    local key = items.itemKey
    return type(key) == "table" and tonumber(key.itemID) or false
  end
  local goods = frame.CommoditiesBuyFrame
  if type(goods) == "table" and goods.IsShown and goods:IsShown() then
    local ok, id = false, nil
    if type(goods.GetItemID) == "function" then ok, id = pcall(goods.GetItemID, goods) end
    return ok and tonumber(id) or false
  end
  return nil
end

-- Flips at the auction house (Auction.lua) --------------------------------------------------------
-- Forever has the newer auction house (C_AuctionHouse):
-- a full read of every auction at most once every 15 minutes (ReplicateItems), searches for one
-- item, and buying. Buying and confirming a purchase only work inside a click or key press of
-- yours (the game checks): Auction.lua calls them from a button, never on its own.

function Api.HasModernAuctionHouse()
  return lookup("C_AuctionHouse.ReplicateItems") ~= nil and lookup("C_AuctionHouse.SendSearchQuery") ~= nil
end

-- Which auction house is open. Forever's rulesets (Normal, RP, PvP, Hardcore) are separate worlds,
-- each with its own houses, named by the ruleset and the faction ("na-forever-pve Alliance"); the faction is
-- the auctioneer's (the goblins' are neutral), so this is read when the window opens. Returns the
-- name and what the house keeps of a sale: 5% at the faction houses, 15% at the neutral ones.
local auctionCut = 0.05
local function Region()
  local f = lookup("GetCurrentRegionName")
  local r = f and f()
  if not r or r == "" then
    local cvar = lookup("C_CVar.GetCVar")
    r = cvar and cvar("portal")
  end
  r = tostring(r or ""):lower():gsub("[^a-z]", "")
  if r == "us" then return "na" end
  return r ~= "" and r or "xx"
end
local function Ruleset()
  local active = {}
  local isActive = lookup("C_GameRules.IsGameRuleActive")
  local rules = _G.Enum and _G.Enum.GameRule
  for _, r in ipairs({ "RP", "PvP", "Hardcore" }) do
    local rule = rules and rules[r .. "Ruleset"]
    if rule and isActive and isActive(rule) then active[#active + 1] = r:lower() end
  end
  return #active > 0 and table.concat(active, "-") or "pve"
end
function Api.ReadAuctionHouse()
  local f = lookup("UnitFactionGroup")
  local faction = f and f("npc")
  if faction ~= "Alliance" and faction ~= "Horde" then faction = "Neutral" end
  auctionCut = faction == "Neutral" and 0.15 or 0.05
  return ("%s-forever-%s %s"):format(Region(), Ruleset(), faction), auctionCut
end
function Api.AuctionCut()
  return auctionCut
end

-- Asks for the full read. The game answers with REPLICATE_ITEM_LIST_UPDATE, or with nothing while
-- its 15 minutes aren't over (another addon may have asked first).
function Api.RequestAuctionScan()
  local f = lookup("C_AuctionHouse.ReplicateItems")
  return f and pcall(f) or false
end

function Api.GetAuctionScanCount()
  local f = lookup("C_AuctionHouse.GetNumReplicateItems")
  local n = f and f()
  return readable(n) and tonumber(n) or 0
end

-- One auction of the full read (index from 0): itemID, how many, the buyout of the whole auction
-- (0 when it only takes bids), the time left band (0 short, 1 medium, 2 long, 3 very long; 0 when
-- unknown) and whether it is yours (the game names the seller of your own auctions only).
function Api.GetAuctionScanEntry(index)
  local info = lookupKept("C_AuctionHouse.GetReplicateItemInfo")
  if not info then return nil end
  local _, _, count, _, _, _, _, _, _, buyout, _, _, _, owner, _, _, itemID = info(index)
  if not readable(itemID) then return nil end
  local timeLeft = lookupKept("C_AuctionHouse.GetReplicateItemTimeLeft")
  local band = timeLeft and timeLeft(index)
  return itemID, (count and count > 0) and count or 1, buyout or 0, tonumber(band) or 0, owner ~= nil and owner ~= ""
end

function Api.GetAuctionScanLink(index)
  local f = lookupKept("C_AuctionHouse.GetReplicateItemLink")
  return f and f(index)
end

-- Searches the open house for one item (Auction.lua's watch, and checking the price before a
-- purchase). The answer comes as COMMODITY_SEARCH_RESULTS_UPDATED (itemID) for what is sold by
-- the unit (cloth, herbs, ore...), else ITEM_SEARCH_RESULTS_UPDATED (an item key).
local ourSearch = false
function Api.SearchAuctionItem(itemID)
  local make, send = lookup("C_AuctionHouse.MakeItemKey"), lookup("C_AuctionHouse.SendSearchQuery")
  if not (make and send) then return false end
  local order = _G.Enum and _G.Enum.AuctionHouseSortOrder
  local sorts = { { sortOrder = order and order.Price or 0, reverseSort = false } }
  ourSearch = true
  local ok = pcall(send, make(itemID), sorts, true)
  ourSearch = false
  return ok
end

-- Whether the house takes a new request now (it queues them when they come too fast).
function Api.IsAuctionQueryReady()
  local f = lookup("C_AuctionHouse.IsThrottledMessageSystemReady")
  if not f then return true end
  return f() and true or false
end

-- fn() after each search that isn't ours: the house's own search box or another addon. The watch
-- keeps out of the way for a moment.
function Api.HookAuctionSearches(fn)
  local house = _G.C_AuctionHouse
  if type(house) ~= "table" then return false end
  for _, name in ipairs({ "SendBrowseQuery", "RequestMoreBrowseResults", "SendSearchQuery", "SendSellSearchQuery",
    "SearchForFavorites", "RefreshItemSearchResults", "RefreshCommoditySearchResults" }) do
    if type(house[name]) == "function" then
      hooksecurefunc(house, name, function() if not ourSearch then fn() end end)
    end
  end
  return true
end

-- fn() after each request for the full read, by guide.me or another addon.
function Api.HookAuctionReplicate(fn)
  local house = _G.C_AuctionHouse
  if type(house) ~= "table" or type(house.ReplicateItems) ~= "function" or not hooksecurefunc then return false end
  return (pcall(hooksecurefunc, house, "ReplicateItems", fn))
end

-- The auctions of one item after a search, cheapest first: { auctionID, quantity, unit (copper
-- each), buyout (the whole auction's, for items), seconds (time left, when the game says),
-- band (0 to 3, items only), mine, link (items only) }. Second value: true for what is sold by
-- the unit (one purchase buys the cheapest units), false for items (one purchase per auction),
-- nil when there is no answer.
function Api.GetAuctionResults(itemID)
  local list = {}
  local numC, infoC = lookup("C_AuctionHouse.GetNumCommoditySearchResults"),
    lookup("C_AuctionHouse.GetCommoditySearchResultInfo")
  local n = numC and numC(itemID) or 0
  if readable(n) and n > 0 and infoC then
    for i = 1, n do
      local r = infoC(itemID, i)
      if r and readable(r.unitPrice) and r.quantity and r.quantity > 0 then
        list[#list + 1] = { auctionID = r.auctionID, quantity = r.quantity, unit = r.unitPrice,
          seconds = r.timeLeftSeconds, mine = (r.numOwnerItems or 0) > 0 or r.containsOwnerItem or false }
      end
    end
    table.sort(list, function(a, b) return a.unit < b.unit end)
    return list, true
  end
  local make, numI, infoI = lookup("C_AuctionHouse.MakeItemKey"), lookup("C_AuctionHouse.GetNumItemSearchResults"),
    lookup("C_AuctionHouse.GetItemSearchResultInfo")
  if not (make and numI and infoI) then return list, nil end
  local key = make(itemID)
  local m = numI(key) or 0
  if not readable(m) or m <= 0 then return list, nil end
  -- An item's row groups identical auctions: `quantity` of them, each at `buyoutAmount` (the price of
  -- ONE). 15/11/2026, in the game: read as one auction of that many for that
  -- price, "4s 98c, 46" came out as 11c each, and the button bought at 5s 18c what a vendor pays 5s for.
  for i = 1, m do
    local r = infoI(key, i)
    if r and readable(r.buyoutAmount) and r.buyoutAmount and r.buyoutAmount > 0 then
      local q = math.max(r.quantity or 1, 1)
      list[#list + 1] = { auctionID = r.auctionID, quantity = q, unit = r.buyoutAmount,
        buyout = r.buyoutAmount, seconds = r.timeLeftSeconds, band = r.timeLeft, mine = r.containsOwnerItem or false,
        link = r.itemLink }
    end
  end
  table.sort(list, function(a, b) return a.unit < b.unit end)
  return list, false
end

-- Buying. A commodity takes two clicks: the first asks the price of the cheapest `quantity` units
-- (COMMODITY_PRICE_UPDATED: unit and total), the second confirms (COMMODITY_PURCHASE_SUCCEEDED or
-- _FAILED). An item is one click per auction, at its buyout. The confirming calls only work inside
-- a click or key press of yours.
function Api.StartCommodityPurchase(itemID, quantity)
  local f = lookup("C_AuctionHouse.StartCommoditiesPurchase")
  return f and pcall(f, itemID, quantity) or false
end
function Api.ConfirmCommodityPurchase(itemID, quantity)
  local f = lookup("C_AuctionHouse.ConfirmCommoditiesPurchase")
  return f and pcall(f, itemID, quantity) or false
end
function Api.CancelCommodityPurchase()
  local f = lookup("C_AuctionHouse.CancelCommoditiesPurchase")
  if f then pcall(f) end
end
function Api.BuyAuction(auctionID, buyout)
  local f = lookup("C_AuctionHouse.PlaceBid")
  return f and pcall(f, auctionID, buyout) or false
end

-- How many of an item are in your bags (not the bank).
function Api.GetItemCountBags(itemID)
  local f = lookup("C_Item.GetItemCount") or lookup("GetItemCount")
  if not (f and itemID) then return 0 end
  local count = f(itemID)
  return readable(count) and tonumber(count) or 0
end

-- An item's class (2 weapon, 4 armor, 7 trade goods...), right away, without loading the item.
function Api.GetItemClassInstant(itemID)
  local f = lookupKept("C_Item.GetItemInfoInstant") or lookupKept("GetItemInfoInstant")
  if not f then return nil end
  local _, _, _, _, _, classID = f(itemID)
  return classID
end

-- What you put up for sale: fn(itemID, quantity, unit price) after each auction you create (the
-- notebook learns how many go in each auction, for sale notices that don't say how many).
function Api.HookAuctionPosts(fn)
  local house = _G.C_AuctionHouse
  if type(house) ~= "table" then return end
  local function ItemAt(location)
    local f = lookup("C_Item.GetItemID")
    local ok, id = pcall(function() return f and location and f(location) end)
    return ok and id or nil
  end
  if type(house.PostCommodity) == "function" then
    hooksecurefunc(house, "PostCommodity", function(location, _, quantity, unitPrice)
      local id = ItemAt(location)
      if id and quantity and unitPrice then fn(id, quantity, unitPrice) end
    end)
  end
  if type(house.PostItem) == "function" then
    hooksecurefunc(house, "PostItem", function(location, _, quantity, _, buyout)
      local id = ItemAt(location)
      if id and quantity and quantity > 0 and buyout and buyout > 0 then fn(id, quantity, math.floor(buyout / quantity)) end
    end)
  end
end

-- Sale notices in the mailbox: { name, count (or nil when the game doesn't say), price (what the
-- auction sold for), cut (what the house kept), sent (about when the mail came, in seconds) }.
function Api.GetAuctionSaleNotices()
  local num, header, invoice = lookup("GetInboxNumItems"), lookup("GetInboxHeaderInfo"), lookup("GetInboxInvoiceInfo")
  if not (num and header and invoice) then return {} end
  local out = {}
  local now = time()
  for i = 1, (num() or 0) do
    local kind, name, _, bid, buyout, _, consignment, _, _, _, count = invoice(i)
    if kind == "seller" and name then
      local daysLeft = select(7, header(i))
      out[#out + 1] = { name = name, count = (tonumber(count) or 0) > 0 and count or nil,
        price = (buyout and buyout > 0) and buyout or (bid or 0), cut = consignment or 0,
        sent = daysLeft and math.floor(now - (30 - daysLeft) * 86400) or now }
    end
  end
  return out
end

-- Repairs everything when the open vendor can and you have the money. Returns the cost
-- (copper) or nil when nothing was repaired.
function Api.RepairAll()
  local can, cost, repair, money = lookup("CanMerchantRepair"), lookup("GetRepairAllCost"),
    lookup("RepairAllItems"), lookup("GetMoney")
  if not (can and cost and repair and money and can()) then return nil end
  local price, needed = cost()
  if not (needed and price and price > 0 and money() >= price) then return nil end
  repair()
  return price
end

-- Free slots in the bags that hold anything (not quivers, ammo or soul bags), or nil.
function Api.GetFreeBagSlots()
  local f = lookup("C_Container.GetContainerNumFreeSlots") or lookup("GetContainerNumFreeSlots")
  if not f then return nil end
  local free = 0
  for bag = 0, (_G.NUM_BAG_SLOTS or BACKPACK_AND_BAGS) do
    local n, family = f(bag)
    if n and (not family or family == 0) then free = free + n end
  end
  return free
end

-- Full bags (Bags.lua, 22/11/2026) -----------------------------------------------------------

-- Deletes what is in a bag slot (the game asks for a key press or a click of yours: call it
-- from one). True when it went.
function Api.DeleteBagItem(bag, slot)
  local pickup = lookup("C_Container.PickupContainerItem") or lookup("PickupContainerItem")
  local delete, cursor = lookup("DeleteCursorItem"), lookup("GetCursorInfo")
  if not (pickup and delete and cursor) or cursor() then return false end
  pickup(bag, slot)
  if not cursor() then return false end
  delete()
  return true
end

-- The loot window: a hook on picking an item up from it (LootSlot), picking one up, how many
-- there are, and each one's link and whether the game marks it as a quest item.
function Api.HookLootSlot(fn)
  local hook = lookup("hooksecurefunc")
  if not (hook and lookup("LootSlot")) then return false end
  hook("LootSlot", fn)
  return true
end
function Api.LootSlot(slot)
  local f = lookup("LootSlot")
  if f then f(slot) end
end
function Api.GetNumLootItems()
  local f = lookup("GetNumLootItems")
  return f and f() or 0
end
function Api.GetLootSlotItem(slot)
  local linkOf, infoOf = lookup("GetLootSlotLink"), lookup("GetLootSlotInfo")
  local link = linkOf and linkOf(slot)
  if type(link) ~= "string" then return nil end
  local isQuest = false
  if infoOf then
    local ok, _, _, _, _, _, _, questItem = pcall(infoOf, slot)
    isQuest = ok and questItem and true or false
  end
  return { link = link, itemID = tonumber(link:match("item:(%d+)")), isQuest = isQuest }
end

-- Uses (opens) what is in a bag slot: a clam, a satchel (from a key press or a click of yours).
function Api.OpenBagItem(bag, slot)
  local use = lookup("C_Container.UseContainerItem") or lookup("UseContainerItem")
  if not use then return false end
  use(bag, slot)
  return true
end

-- Puts one bag slot's stack onto another's (the same ammo on a partial stack). False when the
-- cursor is busy.
function Api.MoveBagItem(fromBag, fromSlot, toBag, toSlot)
  local pickup = lookup("C_Container.PickupContainerItem") or lookup("PickupContainerItem")
  local cursor, clear = lookup("GetCursorInfo"), lookup("ClearCursor")
  if not (pickup and cursor) or cursor() then return false end
  pickup(fromBag, fromSlot)
  pickup(toBag, toSlot)
  if clear and cursor() then clear() end
  return true
end

-- Every bag slot with something in it: { bag, slot, itemID, link, count, quality, hasLoot,
-- locked, family (the bag's: 0 any, 1 quiver, 2 ammo pouch...) }.
function Api.GetBagSlots()
  local numSlots = lookup("C_Container.GetContainerNumSlots") or lookup("GetContainerNumSlots")
  local getInfo = lookup("C_Container.GetContainerItemInfo")
  local free = lookup("C_Container.GetContainerNumFreeSlots") or lookup("GetContainerNumFreeSlots")
  local list = {}
  if not (numSlots and getInfo) then return list end
  for bag = 0, (_G.NUM_BAG_SLOTS or BACKPACK_AND_BAGS) do
    local family = free and select(2, free(bag)) or 0
    for slot = 1, numSlots(bag) or 0 do
      local info = getInfo(bag, slot)
      if type(info) == "table" and info.itemID then
        list[#list + 1] = { bag = bag, slot = slot, itemID = info.itemID, link = info.hyperlink,
          count = info.stackCount or 1, quality = info.quality, hasLoot = info.hasLoot and true or false,
          locked = info.isLocked and true or false, family = family or 0 }
      end
    end
  end
  return list
end

function Api.GetContainerItemLink(bag, slot)
  local f = lookup("C_Container.GetContainerItemLink") or lookup("GetContainerItemLink")
  if not (f and bag and slot) then return nil end
  return f(bag, slot)
end

-- The game's bag windows: the modern combined bag and ContainerFrame1..13 (one per bag, in
-- the classic and the modern UI). Bag addons draw their own.
local function BagFrames()
  local frames = {}
  if _G.ContainerFrameCombinedBags then frames[#frames + 1] = _G.ContainerFrameCombinedBags end
  for i = 1, (_G.NUM_CONTAINER_FRAMES or 13) do
    local frame = _G["ContainerFrame" .. i]
    if frame then frames[#frames + 1] = frame end
  end
  return frames
end

-- The item buttons of the open bags: { { button, bag, slot } }. The modern bag frames list
-- their buttons (EnumerateValidItems) and each button knows its bag (GetBagID); the classic
-- ones name them ContainerFrame<n>Item<i>, with the bag in the frame's ID. The slot is the
-- button's ID in both.
function Api.GetOpenBagButtons()
  local list, seen = {}, {}
  local function Add(button, frame)
    if not button or seen[button] or not (button.IsVisible and button:IsVisible()) then return end
    seen[button] = true
    local bag = button.GetBagID and button:GetBagID()
    if bag == nil and frame.GetID then bag = frame:GetID() end
    local slot = button.GetID and button:GetID()
    if bag and slot and slot > 0 then list[#list + 1] = { button = button, bag = bag, slot = slot } end
  end
  for _, frame in ipairs(BagFrames()) do
    if frame:IsVisible() then
      local listed = frame.EnumerateValidItems and pcall(function()
        for _, button in frame:EnumerateValidItems() do Add(button, frame) end
      end)
      if not listed then
        local name = frame:GetName()
        for i = 1, (_G.MAX_CONTAINER_ITEMS or 36) do Add(name and _G[name .. "Item" .. i], frame) end
      end
    end
  end
  return list
end

-- Runs fn whenever the game redraws a bag: the bag windows' OnShow, the modern UpdateItems
-- and the classic ContainerFrame_Update. Returns how, for /gm debug.
function Api.HookBagUpdates(fn)
  local hook = lookup("hooksecurefunc")
  local how = {}
  if hook and lookup("ContainerFrame_Update") then
    hook("ContainerFrame_Update", fn)
    how[#how + 1] = "ContainerFrame_Update"
  end
  local updates, shows = 0, 0
  for _, frame in ipairs(BagFrames()) do
    if frame.HookScript then
      frame:HookScript("OnShow", fn)
      shows = shows + 1
    end
    if hook and type(frame.UpdateItems) == "function" then
      hook(frame, "UpdateItems", fn)
      updates = updates + 1
    end
  end
  if updates > 0 then how[#how + 1] = "UpdateItems x" .. updates end
  if shows > 0 then how[#how + 1] = "OnShow x" .. shows end
  return #how > 0 and table.concat(how, ", ") or "none"
end

-- Trainers -----------------------------------------------------------------------
-- Only while a trainer's window is open does the game list what it teaches.

-- What the open trainer's window lists: { { name, rank, category, level } }, category being
-- "available", "unavailable" (not yet: level, or a spell before it) or "used" (known).
-- Headers are left out. Empty when no trainer is open or the client lacks the functions.
function Api.GetTrainerServices()
  local count = lookup("GetNumTrainerServices")
  local info = lookup("GetTrainerServiceInfo")
  local levelReq = lookup("GetTrainerServiceLevelReq")
  local list = {}
  if not (count and info) then return list end
  local skillReq = lookup("GetTrainerServiceSkillReq")
  local itemLink = lookup("GetTrainerServiceItemLink")
  local costOf = lookup("GetTrainerServiceCost")
  for i = 1, count() or 0 do
    local name, rank, category = info(i)
    if name and category and category ~= "header" then
      local entry = { name = name, rank = rank, category = category, level = levelReq and levelReq(i) or nil }
      -- (what it costs, in copper: the riding trainer's price, Riding.lua)
      if costOf then
        local ok, cost = pcall(costOf, i)
        if ok and readable(cost) and tonumber(cost) then entry.cost = tonumber(cost) end
      end
      -- at a profession trainer: the skill the recipe asks for, and what it makes
      if skillReq then
        local ok, skillName, skillRank = pcall(skillReq, i)
        if ok and skillName and tonumber(skillRank) then entry.skillName, entry.skill = skillName, tonumber(skillRank) end
      end
      if itemLink then
        local ok, link = pcall(itemLink, i)
        if ok then entry.itemID = ItemIDOf(link) end
      end
      list[#list + 1] = entry
    end
  end
  return list
end

-- At a profession trainer, the rank on top of its window (Forever's trainer window:
-- GetTrainerServiceStepIndex, ClassTrainerFrame.skillStepButton):
-- { name, category, skill } with the skill the rank asks for. Its category is "used" when the
-- highest rank the trainer teaches is one you already have (21/11/2026: Lilyssia Nightbreeze showed
-- Journeyman, learned, to an alchemist at 150/150). nil when the client has no such row.
function Api.GetTrainerStep()
  local stepIndex = lookup("GetTrainerServiceStepIndex")
  local info = lookup("GetTrainerServiceInfo")
  if not (stepIndex and info) then return nil end
  local ok, index = pcall(stepIndex)
  index = ok and tonumber(index) or nil
  if not index or index < 1 then return nil end
  local name, _, category = info(index)
  if not category or category == "header" then return nil end
  local step = { name = name, category = category }
  local skillReq = lookup("GetTrainerServiceSkillReq")
  if skillReq then
    local ok2, _, rank = pcall(skillReq, index)
    if ok2 and tonumber(rank) then step.skill = tonumber(rank) end
  end
  return step
end

-- Whether the trainer window shows one kind ("available", "unavailable", "used"): true,
-- false, or nil when the client doesn't say.
function Api.IsTrainerFilterOn(kind)
  local f = lookup("GetTrainerServiceTypeFilter")
  if not f then return nil end
  local on = f(kind)
  return on == true or on == 1
end

-- True at a profession trainer.
function Api.IsTradeskillTrainer()
  local f = lookup("IsTradeskillTrainer")
  return f and f() and true or false
end

-- Quest rewards in the quest window: the links of the rewards to choose from.
function Api.GetQuestChoiceLink(index)
  local f = lookup("GetQuestItemLink")
  return f and f("choice", index) or nil
end

-- What a reward to choose sells for at a vendor (copper, times how many you get), or nil
-- while the game hasn't loaded the item.
function Api.GetQuestChoiceValue(index)
  local link = Api.GetQuestChoiceLink(index)
  local itemInfo, questItem = lookup("C_Item.GetItemInfo") or lookup("GetItemInfo"), lookup("GetQuestItemInfo")
  if not (link and itemInfo) then return nil end
  local price = select(11, itemInfo(link))
  if price == nil then
    RequestItem(link)
    return nil
  end
  local count = questItem and select(3, questItem("choice", index)) or 1
  return price * math.max(count or 1, 1)
end

function Api.IsQuestChoiceUsable(index)
  local f = lookup("GetQuestItemInfo")
  if not f then return true end
  local name, _, _, _, isUsable = f("choice", index)
  if not name then return true end
  return isUsable ~= false
end

-- Localized class name for a class token ("WARLOCK" -> "Bruxa"). For your own class it
-- is the game's name for you (it follows your character's gender in Portuguese).
function Api.GetClassName(token)
  local name, playerToken = UnitClass("player")
  if token == playerToken then return name end
  local names = _G.LOCALIZED_CLASS_NAMES_MALE
  return names and names[token] or token
end

function Api.GetPlayerClassToken()
  return (select(2, UnitClass("player")))
end

-- Talents ---------------------------------------------------------------------

function Api.GetNumTalentTabs()
  local count = lookup("GetNumTalentTabs")
  return count and count() or 0
end

-- The talents of one tab of the talent window, in the game's own order (the index is what
-- the window's buttons use): { index, name, tier, column, rank, max }. Tier and column start
-- at 1, like in Data/Talents.lua.
function Api.GetTalents(tab)
  local count, info = lookup("GetNumTalents"), lookup("GetTalentInfo")
  local list = {}
  if not (count and info) then return list end
  for index = 1, count(tab) or 0 do
    local name, _, tier, column, rank, max = info(tab, index)
    if name and tier and column then
      list[#list + 1] = { index = index, name = name, tier = tier, column = column, rank = rank or 0, max = max or 0 }
    end
  end
  return list
end

-- Talent points you can still spend, and the API that told it.
function Api.GetUnspentTalentPoints()
  local unspent = lookup("GetUnspentTalentPoints")
  if unspent then return unspent(), "GetUnspentTalentPoints" end
  local points = lookup("UnitCharacterPoints")
  if points then return (points("player")), "UnitCharacterPoints" end
  return nil
end

-- The game's talent window: TalentFrame in Classic, PlayerTalentFrame in later clients. It is
-- loaded on demand (Blizzard_TalentUI), so it may not exist yet.
function Api.GetTalentFrame()
  return _G.TalentFrame or _G.PlayerTalentFrame
end

function Api.LoadTalentFrame()
  if Api.GetTalentFrame() then return Api.GetTalentFrame() end
  local load = lookup("TalentFrame_LoadUI")
  if load then
    load()
  else
    load = lookup("C_AddOns.LoadAddOn") or lookup("LoadAddOn")
    if load then pcall(load, "Blizzard_TalentUI") end
  end
  return Api.GetTalentFrame()
end

-- The button of talent `index` in the window, while the window shows its tab.
function Api.GetTalentButton(index)
  local frame = Api.GetTalentFrame()
  return frame and frame:GetName() and _G[frame:GetName() .. "Talent" .. index]
end

-- The window's tab button (1 to 3), and which tab it shows now.
function Api.GetTalentTabButton(tab)
  local frame = Api.GetTalentFrame()
  return frame and frame:GetName() and _G[frame:GetName() .. "Tab" .. tab]
end

function Api.GetSelectedTalentTab()
  local frame = Api.GetTalentFrame()
  if not frame then return nil end
  local selected = lookup("PanelTemplates_GetSelectedTab")
  return (selected and selected(frame)) or frame.selectedTab
end

-- Forever's talent window ------------------------------------------------------
-- Forever shows the talents in the newer window (PlayerSpellsFrame, from the on-demand addon
-- Blizzard_PlayerSpells), with the three trees side by side. Its talents are a trait tree
-- (C_Traits): one tree per class, each talent a node. The node IDs are the ones in
-- Data/Talents.lua, and each node's spell tells it still holds the same talent.

-- The part of PlayerSpellsFrame that shows the talents, once the game has loaded it.
function Api.GetTalentsTab()
  local window = _G.PlayerSpellsFrame
  local talents = type(window) == "table" and window.TalentsFrame
  return type(talents) == "table" and talents.IsVisible and talents or nil
end

local function NodeInfo(config, nodeID)
  local get = lookup("C_Traits.GetNodeInfo")
  if not (get and config and nodeID) then return nil end
  local ok, info = pcall(get, config, nodeID)
  if ok and type(info) == "table" and info.ID and info.ID ~= 0 and (info.maxRanks or 0) > 0 then return info end
  return nil
end

-- The trait config that has node `sample`: the active talent config, the talent window's own
-- (and its tree's), else each system's.
local function TraitConfig(sample)
  local active = lookup("C_ClassTalents.GetActiveConfigID")
  if active then
    local ok, config = pcall(active)
    if ok and NodeInfo(config, sample) then return config end
  end
  local talents = Api.GetTalentsTab()
  if talents then
    local info = type(talents.configurationInfo) == "table" and talents.configurationInfo
    if info and NodeInfo(info.ID, sample) then return info.ID end
    if type(talents.GetConfigID) == "function" then
      local ok, config = pcall(talents.GetConfigID, talents)
      if ok and NodeInfo(config, sample) then return config end
    end
    local byTree = lookup("C_Traits.GetConfigIDByTreeID")
    if byTree and type(talents.GetTalentTreeID) == "function" then
      local ok, tree = pcall(talents.GetTalentTreeID, talents)
      local okConfig, config = false, nil
      if ok and tree then okConfig, config = pcall(byTree, tree) end
      if okConfig and NodeInfo(config, sample) then return config end
    end
  end
  local bySystem = lookup("C_Traits.GetConfigIDBySystemID")
  if bySystem then
    for system = 1, 40 do
      local ok, config = pcall(bySystem, system)
      if ok and NodeInfo(config, sample) then return config end
    end
  end
  return nil
end

-- The config's tree that has node `sample`, and that tree's nodes.
local function TraitTree(config, sample)
  local ok, info = pcall(lookup("C_Traits.GetConfigInfo"), config)
  if not (ok and type(info) == "table") then return nil end
  for _, tree in ipairs(info.treeIDs or {}) do
    local okNodes, nodes = pcall(lookup("C_Traits.GetTreeNodes"), tree)
    for _, nodeID in ipairs(okNodes and type(nodes) == "table" and nodes or {}) do
      if nodeID == sample then return tree, nodes end
    end
  end
  return nil
end

local function NodeSpell(config, info)
  local entryInfo, definitionInfo = lookup("C_Traits.GetEntryInfo"), lookup("C_Traits.GetDefinitionInfo")
  local entryID = (info.activeEntry and info.activeEntry.entryID) or (info.entryIDs and info.entryIDs[1])
  if not (entryInfo and definitionInfo and entryID) then return nil end
  local ok, entry = pcall(entryInfo, config, entryID)
  if not (ok and type(entry) == "table" and entry.definitionID) then return nil end
  local okDefinition, definition = pcall(definitionInfo, entry.definitionID)
  if not (okDefinition and type(definition) == "table") then return nil end
  return definition.spellID or definition.overriddenSpellID
end

-- The character's talent tree in the trait system, or nil when the client has none or no tree
-- has node `sample` (one of the class's talents):
-- { config, tree, nodes = { [nodeID] = { rank, max, spell } }, bySpell = { [spellID] = nodeID },
--   unspent, spent (the tree's points, when the client tells them) }
-- A point placed in the window and not applied yet already counts.
function Api.ReadTalentTraits(sample)
  for _, name in ipairs({ "C_Traits.GetNodeInfo", "C_Traits.GetTreeNodes", "C_Traits.GetConfigInfo" }) do
    if not lookup(name) then return nil end
  end
  local config = TraitConfig(sample)
  local tree, nodeIDs
  if config then tree, nodeIDs = TraitTree(config, sample) end
  if not tree then return nil end
  local out = { config = config, tree = tree, nodes = {}, bySpell = {} }
  for _, nodeID in ipairs(nodeIDs) do
    local info = NodeInfo(config, nodeID)
    if info then
      local spell = NodeSpell(config, info)
      out.nodes[nodeID] = {
        rank = math.max(info.ranksPurchased or info.currentRank or 0, info.activeRank or 0),
        max = info.maxRanks,
        spell = spell,
      }
      if spell then out.bySpell[spell] = nodeID end
    end
  end
  local currency = lookup("C_Traits.GetTreeCurrencyInfo")
  if currency then
    local ok, list = pcall(currency, config, tree, false)
    local first = ok and type(list) == "table" and list[1]
    if type(first) == "table" and first.quantity then out.unspent, out.spent = first.quantity, first.spent end
  end
  return out
end

-- The button of node `nodeID` in Forever's talent window, or nil.
-- Forever's window keeps them in its nodeIDToButton table; newer
-- clients also have GetTalentButtonByNodeID.
function Api.GetTalentButtonByNode(nodeID)
  local talents = Api.GetTalentsTab()
  if not (talents and nodeID) then return nil end
  local button
  if type(talents.nodeIDToButton) == "table" then button = talents.nodeIDToButton[nodeID] end
  if not button and type(talents.GetTalentButtonByNodeID) == "function" then
    local ok, found = pcall(talents.GetTalentButtonByNodeID, talents, nodeID)
    if ok then button = found end
  end
  return type(button) == "table" and button.GetFrameLevel and button or nil
end

-- Opens the talent window: Forever's on its talents, else the Classic one on tab `tab` (a
-- click on its tab, as if you had clicked it). Not in a fight: the game keeps its windows then.
function Api.OpenTalentFrame(tab)
  local lockdown = lookup("InCombatLockdown")
  if lockdown and lockdown() then return false end
  if Api.GetTalentsTab() or lookup("PlayerSpellsUtil.OpenToClassTalentsTab") then
    local function open()
      local talents = Api.GetTalentsTab()
      return talents and talents:IsVisible()
    end
    for _, name in ipairs({ "PlayerSpellsUtil.OpenToClassTalentsTab", "PlayerSpellsUtil.ToggleClassTalentFrame", "ToggleTalentFrame" }) do
      if open() then break end
      local f = lookup(name)
      if f then pcall(f) end
    end
    return open() and true or false
  end

  local frame = Api.LoadTalentFrame()
  if not frame then return false end
  if not frame:IsShown() then
    local show = lookup("ShowUIPanel")
    if show then show(frame) else frame:Show() end
  end
  local button = tab and Api.GetTalentTabButton(tab)
  if button and Api.GetSelectedTalentTab() ~= tab then button:Click() end
  return true
end
