-- guide.me: Curiosidades, facts about the world to read during flights.
--
-- The facts live in Data/Trivia.lua, a generated file
-- (English and Brazilian Portuguese; the other clients get English).
-- Each one is tied to what it talks about: an area (a subzone), a zone, an NPC, a quest, a
-- dungeon, something WoW Forever added, or general lore.
--
-- They show up only in the air: the window opens by itself when a flight takes off and
-- closes after you land (option "triviaFlights", Navigation tab). It tells about the places
-- you fly over, then about where you are going, then the rest, moving on by itself. Tabs:
-- near you, lore, WoW Forever, dungeons; ‹ › and the mouse wheel go back and forth.
-- Nothing repeats while there is something you haven't read: GuideMeDB.trivia.seen keeps,
-- for every fact, the order in which you read it (all characters together).
-- Not done: cards when you arrive somewhere or talk to an NPC (the facts belong to the
-- flights only) and reading aloud (the system voices sound robotic).

local _, ns = ...
local L, Api = ns.L, ns.Api
local C, Text = ns.COLORS, ns.Text

local PT = ns.locale == "ptBR" -- the facts are in Portuguese here, in English elsewhere

local POLL = 0.5 -- seconds between checks for a take-off or a landing
local READ_SPEED = 14 -- characters a second, to give a fact time to be read
local FLIGHT_MIN, FLIGHT_MAX = 12, 34 -- seconds a fact stays up, before the next
local CLOSE_AFTER_LANDING = 3
local DESTINATION_FOR = 60 -- seconds a picked flight destination waits for the take-off
local NEAR_ZONE_SHARE = 0.65 -- near you: how often the zone wins over general lore
local HISTORY = 100

local WIDTH = 360
local PAD = 14
local HEADER = 30
local TABS_HEIGHT = 22
local FOOTER = 22

-- Data ------------------------------------------------------------------------------

local D -- ns.TriviaData
local loaded = false
local all = {}
local byArea, byAreaName, byZone, byNpc, byQuest = {}, {}, {}, {}, {}
local pools = { lore = {}, forever = {}, dungeons = {} } -- the window's tabs
local general = {} -- what is not tied to a place: lore, WoW Forever, dungeons
local areasByName, zonesByName, zoneByMap = {}, {}, {}
local readCount = 0

local function Add(index, key, value)
  if key == nil then return end
  local list = index[key]
  if not list then
    list = {}
    index[key] = list
  end
  list[#list + 1] = value
end

-- Indexes a localized name (lower case) once per value.
local function AddName(index, name, value)
  if type(name) ~= "string" or name == "" then return end
  local key = name:lower()
  local list = index[key]
  if not list then
    list = {}
    index[key] = list
  end
  for _, v in ipairs(list) do
    if v == value then return end
  end
  list[#list + 1] = value
end

-- { English, Portuguese } in the client's language.
local function Name(pair)
  if not pair then return nil end
  return PT and pair[2] or pair[1]
end

local function Store()
  if not ns.db then return nil end
  local store = ns.db.trivia
  if type(store) ~= "table" then
    store = {}
    ns.db.trivia = store
  end
  store.seen = store.seen or {}
  store.order = store.order or 0
  return store
end

-- The facts are only read in flight (23/11/2026, the memory check-up: 2 MB of tables kept from
-- the login on): Data/Trivia.lua keeps them as text, compiled at the first take-off and let go
-- when the window closes on the ground (Unload).
local function Load()
  if loaded then return true end
  if not (ns.TriviaSource and ns.db) then return false end
  local chunk = loadstring(ns.TriviaSource)
  local ok, data = pcall(chunk or error)
  if not (ok and type(data) == "table" and data.entries) then return false end
  D = data
  ns.TriviaData = D
  loaded = true

  local pt
  if PT and ns.TriviaPT then
    local ptChunk = loadstring(ns.TriviaPT)
    local ptOk, list = pcall(ptChunk or error)
    if ptOk and type(list) == "table" then pt = list end
  end

  for i, e in ipairs(D.entries) do
    e.text = pt and pt[i] or e[3]
    all[#all + 1] = e
    local kind = e[2]
    if kind == "area" then
      Add(byArea, e.a, e)
      if e.an then
        for _, name in ipairs(e.an) do AddName(byAreaName, name, e) end
      end
      Add(byZone, e.z, e)
    elseif kind == "zone" then
      Add(byZone, e.z, e)
    elseif kind == "npc" then
      Add(byNpc, e.n, e)
      Add(byZone, e.z, e)
    elseif kind == "quest" then
      Add(byQuest, e.q, e)
      Add(byZone, e.z, e)
      if e.q >= 80000 then Add(pools, "forever", e) end -- a WoW Forever quest
    elseif kind == "dungeon" then
      Add(pools, "dungeons", e)
      general[#general + 1] = e
    elseif kind == "forever" then
      Add(byZone, e.z, e)
      Add(pools, "forever", e)
      if not e.z then general[#general + 1] = e end
    else
      Add(pools, "lore", e)
      general[#general + 1] = e
    end
  end

  -- Names as the client shows them (C_Map.GetAreaInfo), and the data's English and
  -- Portuguese ones, to recognize where you are and where you fly to.
  for id, names in pairs(D.areas or {}) do
    AddName(areasByName, Api.GetAreaName(id), id)
    AddName(areasByName, names[1], id)
    AddName(areasByName, names[2], id)
  end
  for id, names in pairs(D.zones or {}) do
    AddName(zonesByName, Api.GetAreaName(id), id)
    AddName(zonesByName, names[1], id)
    AddName(zonesByName, names[2], id)
  end
  -- Two zones on one map (a valley inside its zone): the one with more facts.
  for zone, map in pairs(D.zoneMaps or {}) do
    local have = zoneByMap[map]
    if not have or #(byZone[zone] or {}) > #(byZone[have] or {}) then zoneByMap[map] = zone end
  end

  local store = Store()
  for _, e in ipairs(all) do
    if store.seen[e[1]] then readCount = readCount + 1 end
  end
  return true
end

local history, position, current, flightQueue -- (declared below; Unload starts them over)

-- Back to the text only: the tables and the indexes go (the next take-off compiles them again).
local function Unload()
  if not loaded then return end
  loaded, D, ns.TriviaData = false, nil, nil
  all, general, readCount = {}, {}, 0
  byArea, byAreaName, byZone, byNpc, byQuest = {}, {}, {}, {}, {}
  pools = { lore = {}, forever = {}, dungeons = {} }
  areasByName, zonesByName, zoneByMap = {}, {}, {}
  history, position, current, flightQueue = {}, 0, nil, nil
end

-- Read or not -------------------------------------------------------------------------

current = nil -- the fact in the window (declared above Unload)

local function MarkSeen(e)
  local store = Store()
  if not store then return end
  if not store.seen[e[1]] then readCount = readCount + 1 end
  store.order = store.order + 1
  store.seen[e[1]] = store.order
end

local function IsSeen(e)
  local store = Store()
  return store ~= nil and store.seen[e[1]] ~= nil
end

-- A fact from the list you haven't read, at random; with `again`, the one read longest ago.
local function PickFrom(list, again)
  if not list or #list == 0 then return nil end
  local store = Store()
  local seen = store and store.seen or {}
  local fresh = {}
  for _, e in ipairs(list) do
    if not seen[e[1]] and e ~= current then fresh[#fresh + 1] = e end
  end
  if #fresh > 0 then return fresh[math.random(#fresh)] end
  if not again then return nil end
  local oldest
  for _, e in ipairs(list) do
    if e ~= current and (not oldest or (seen[e[1]] or 0) < (seen[oldest[1]] or 0)) then oldest = e end
  end
  return oldest
end

-- Where you are -----------------------------------------------------------------------

local function CurrentZone()
  local map = Api.GetPlayerMapID()
  return map and zoneByMap[map] or nil
end

-- The facts about the subzone below you, and its name (lower case).
local function PlaceFacts()
  local _, subzone = Api.GetZoneText()
  if type(subzone) ~= "string" or subzone == "" then return nil, nil end
  local key = subzone:lower()
  local list = {}
  for _, e in ipairs(byAreaName[key] or {}) do list[#list + 1] = e end
  local ids = areasByName[key]
  if ids then
    -- Places that share a name: the one in the zone you are in.
    local zone = CurrentZone()
    for _, id in ipairs(ids) do
      if not zone or D.areas[id][3] == zone then
        for _, e in ipairs(byArea[id] or {}) do list[#list + 1] = e end
      end
    end
  end
  return list, key
end

-- A name from the data, or the client's. In Portuguese the data's comes first: the game shows
-- WoW Forever's new quests and places in English, and the facts name them in Portuguese
-- (our own translations), so the name above a fact matches its text.
local function Localized(pair, fromClient)
  if PT and pair and pair[2] and pair[2] ~= pair[1] then return pair[2] end
  return fromClient or Name(pair)
end

-- What to say above a fact: the place, NPC, quest or title, and a smaller line over it.
local function Label(e)
  local kind = e[2]
  if e.t and (kind == "lore" or kind == "forever" or kind == "zone") then return Name(e.t) end
  if kind == "area" then
    return (e.a and Localized(D.areas[e.a], Api.GetAreaName(e.a))) or Name(e.an)
  elseif kind == "zone" then
    return Localized(D.zones[e.z], Api.GetAreaName(e.z))
  elseif kind == "npc" then
    return Name(D.npcs[e.n])
  elseif kind == "quest" then
    return Localized(D.quests[e.q], Api.GetQuestName(e.q))
  elseif kind == "dungeon" then
    return Localized(D.dungeons[e.d], type(e.d) == "number" and Api.GetAreaName(e.d) or nil)
  end
  return Name(e.t)
end

local function ZoneLabel(zone)
  return zone and Localized(D.zones[zone], Api.GetAreaName(zone)) or nil
end

local function Over(e)
  local kind = e[2]
  if kind == "lore" then return L.TRIVIA_TOPICS[e.tp] or L.TRIVIA_TAB_LORE end
  if kind == "dungeon" then return L.TRIVIA_DUNGEON end
  local zone = ZoneLabel(e.z)
  if kind == "forever" or (kind == "quest" and e.q >= 80000) then
    return zone and L.TRIVIA_FOREVER_IN:format(zone) or L.TRIVIA_FOREVER
  end
  if kind == "zone" then return e.t and zone or nil end
  return zone
end

local function Thousands(n)
  local s = tostring(n)
  local separator = L.DECIMAL_SEPARATOR == "," and "." or ","
  local count
  repeat
    s, count = s:gsub("^(%d+)(%d%d%d)", "%1" .. separator .. "%2")
  until count == 0
  return s
end

-- Window ----------------------------------------------------------------------------------

local frame = CreateFrame("Frame", "GuideMeTrivia", UIParent)
frame:SetSize(WIDTH, 200)
frame:SetFrameStrata("MEDIUM")
frame:Hide()
ns.MakeDraggable(frame, "trivia")
ns.RoundedRect(frame, 4, C.window)
ns.TopBand(frame, HEADER, 4, C.header)
ns.CloseOnEscape("GuideMeTrivia")

local title = Text(frame, 13, C.text, nil, ns.DISPLAY_FONT)
title:SetJustifyV("MIDDLE")
title:SetPoint("LEFT", frame, "TOPLEFT", PAD, -HEADER / 2)
title:SetText(L.TRIVIA_TITLE)

local closeButton = ns.FlatButton(frame, 20, 20, "x", 12, function() frame:Hide() end)
closeButton:SetPoint("TOPRIGHT", -6, -5)

local flightText = Text(frame, 11, C.dim)
flightText:SetJustifyH("RIGHT")
flightText:SetJustifyV("MIDDLE")
flightText:SetPoint("RIGHT", closeButton, "LEFT", -6, 0)
flightText:SetPoint("LEFT", title, "RIGHT", 12, 0)

local over = Text(frame, 11, C.dim)
over:SetWidth(WIDTH - 2 * PAD)

local label = Text(frame, 13, C.accent, nil, ns.DISPLAY_FONT)
label:SetWidth(WIDTH - 2 * PAD)

local body = Text(frame, 12, C.text)
body:SetWidth(WIDTH - 2 * PAD)
body:SetSpacing(3)

local tab = "near"
history, position = {}, 0
local shownAt = 0
local relayout = 0 -- frames left to measure again (our font may load a frame late)
local flying = false
local destination, destinationName -- the zone and place you are flying to
flightQueue = nil -- a fact about a place you flew over: next in line
local takingOff = false -- the next pick is the first of a flight
local closeAt
local Forward, Back -- below

local tabButtons = {}
local TABS = {
  { key = "near", label = L.TRIVIA_TAB_NEAR },
  { key = "lore", label = L.TRIVIA_TAB_LORE },
  { key = "forever", label = L.TRIVIA_TAB_FOREVER },
  { key = "dungeons", label = L.TRIVIA_TAB_DUNGEONS },
}

local function UpdateTabs()
  for key, button in pairs(tabButtons) do
    local selected = key == tab
    button.line:SetShown(selected)
    button.text:SetTextColor(unpack(selected and C.text or C.dim))
  end
end

local function SelectTab(key)
  if tab == key then return end
  tab = key
  UpdateTabs()
  Forward()
end

local previousTab
for _, info in ipairs(TABS) do
  local button = CreateFrame("Button", nil, frame)
  button:SetSize(60, TABS_HEIGHT)
  button.text = Text(button, 12, C.dim)
  button.text:SetJustifyV("MIDDLE")
  button.text:SetPoint("LEFT", 0, 2)
  button.text:SetText(info.label)
  button.line = button:CreateTexture(nil, "ARTWORK")
  button.line:SetColorTexture(unpack(C.accent))
  button.line:SetHeight(2)
  button.line:SetPoint("BOTTOMLEFT", 0, 0)
  button.line:SetPoint("BOTTOMRIGHT", 0, 0)
  if previousTab then
    button:SetPoint("LEFT", previousTab, "RIGHT", 18, 0)
  else
    button:SetPoint("TOPLEFT", PAD, -(HEADER + 8))
  end
  previousTab = button
  button:SetScript("OnClick", function() SelectTab(info.key) end)
  button:SetScript("OnEnter", function(self) self.text:SetTextColor(unpack(C.text)) end)
  button:SetScript("OnLeave", function() UpdateTabs() end)
  tabButtons[info.key] = button
end

local backButton = ns.IconButton(frame, FOOTER, "chevron", function() Back() end, true)
backButton:SetPoint("BOTTOMLEFT", PAD - 5, 10)
local nextButton = ns.IconButton(frame, FOOTER, "chevron", function() Forward() end)
nextButton:SetPoint("LEFT", backButton, "RIGHT", 2, 0)

local counter = Text(frame, 10, C.dim)
counter:SetJustifyV("MIDDLE")
counter:SetPoint("LEFT", nextButton, "RIGHT", 8, 0)

local function Layout()
  for _, button in pairs(tabButtons) do
    local width = button.text:GetStringWidth()
    if width and width > 0 then button:SetWidth(width) end
  end
  local y = HEADER + 8 + TABS_HEIGHT + 14
  if over:IsShown() then
    over:ClearAllPoints()
    over:SetPoint("TOPLEFT", PAD, -y)
    y = y + over:GetStringHeight() + 3
  end
  label:ClearAllPoints()
  label:SetPoint("TOPLEFT", PAD, -y)
  y = y + label:GetStringHeight() + 6
  body:ClearAllPoints()
  body:SetPoint("TOPLEFT", PAD, -y)
  y = y + body:GetStringHeight()
  frame:SetHeight(math.max(160, y + 18 + FOOTER + 10))
end

local function UpdateCounter()
  if not loaded then
    counter:SetText("")
    return
  end
  local read, total
  if tab == "near" then
    read, total = readCount, #all
  else
    local list = pools[tab] or {}
    local seen = Store().seen
    read, total = 0, #list
    for _, e in ipairs(list) do
      if seen[e[1]] then read = read + 1 end
    end
  end
  counter:SetText(L.TRIVIA_COUNT:format(Thousands(read), Thousands(total)))
end

local function UpdateFlightText()
  -- (with the time left to landing, from the flight picked on the map: Travel.lua)
  local left = flying and ns.FlightTimeLeft and ns.FlightTimeLeft()
  if flying and destinationName and left and left > 3 then
    flightText:SetText(L.TRIVIA_FLYING_TO_ETA:format(destinationName, ns.Clock(left)))
  elseif flying and destinationName then
    flightText:SetText(L.TRIVIA_FLYING_TO:format(destinationName))
  elseif flying then
    flightText:SetText(L.TRIVIA_FLYING)
  else
    flightText:SetText("")
  end
end

local function Show(e)
  current = e
  if not e then
    over:Hide()
    label:SetText(L.TRIVIA_EMPTY)
    body:SetText(loaded and L.TRIVIA_EMPTY_NOTE or L.TRIVIA_NO_DATA)
  else
    MarkSeen(e)
    local overText = Over(e)
    over:SetText(overText or "")
    over:SetShown(overText ~= nil)
    label:SetText(Label(e) or "")
    body:SetText(e.text)
  end
  shownAt = Api.GetTime()
  backButton:SetEnabled(position > 1)
  backButton:SetAlpha(position > 1 and 1 or 0.35)
  UpdateCounter()
  Layout()
  relayout = 3
end

local function Push(e)
  for i = #history, position + 1, -1 do history[i] = nil end -- like a browser
  history[#history + 1] = e
  if #history > HISTORY then table.remove(history, 1) end
  position = #history
  Show(e)
end

-- Near you: the first fact of a flight is about where you are going; then the places you
-- fly over, the guide's quest and NPC, the zone (the destination first), then general lore;
-- what you read longest ago when all is read.
local function PickNear()
  local e
  if takingOff then
    takingOff = false
    e = PickFrom(destination and byZone[destination])
    if e then return e end
  end
  local queued = flightQueue
  flightQueue = nil
  if queued and not IsSeen(queued) then return queued end
  e = PickFrom((PlaceFacts()))
  if e then return e end

  local step = ns.current and ns.current.step
  if step then
    e = PickFrom(step.quest and byQuest[step.quest]) or PickFrom(step.npc and byNpc[step.npc])
    if e then return e end
  end

  local here = CurrentZone()
  local zone = destination or here
  local zoneFacts = zone and byZone[zone]
  local hereFacts = here and here ~= zone and byZone[here] or nil
  if math.random() < NEAR_ZONE_SHARE then
    e = PickFrom(zoneFacts) or PickFrom(hereFacts)
    if e then return e end
  end
  return PickFrom(general) or PickFrom(zoneFacts) or PickFrom(hereFacts)
    or PickFrom(zoneFacts, true) or PickFrom(general, true)
end

local function Pick()
  if not Load() then return nil end
  if tab == "near" then return PickNear() end
  return PickFrom(pools[tab]) or PickFrom(pools[tab], true)
end

function Forward()
  if position < #history then
    position = position + 1
    Show(history[position])
    return
  end
  local e = Pick()
  if e then
    Push(e)
  else
    Show(nil)
  end
end

function Back()
  if position > 1 then
    position = position - 1
    Show(history[position])
  end
end

frame:EnableMouseWheel(true)
frame:SetScript("OnMouseWheel", function(_, delta)
  if delta > 0 then Back() else Forward() end
end)

frame:SetScript("OnShow", function()
  UpdateTabs()
  UpdateFlightText()
  relayout = 3
end)

frame:SetScript("OnHide", function()
  closeAt = nil
end)

frame:SetScript("OnUpdate", function(self)
  if relayout > 0 then
    relayout = relayout - 1
    Layout()
  end
  local now = Api.GetTime()
  if closeAt then
    if now >= closeAt and not self:IsMouseOver() then self:Hide() end
    return
  end
  -- The facts move on by themselves; never while you point at the window.
  if not (flying and current) or self:IsMouseOver() then return end
  local dwell = math.min(FLIGHT_MAX, math.max(FLIGHT_MIN, #current.text / READ_SPEED + 4))
  if now - shownAt >= dwell then Forward() end
end)

-- Flights -------------------------------------------------------------------------------

local pickedDestination, pickedAt

-- The flight master's node you clicked ("Ironforge, Dun Morogh"): the zone you are going
-- to, by the first part that names a zone with facts (a city before its zone).
local function OnTakeTaxi(nodeName)
  if type(nodeName) ~= "string" or not Load() then return end
  local zone
  for part in nodeName:gmatch("[^,]+") do
    local ids = zonesByName[part:match("^%s*(.-)%s*$"):lower()]
    if ids and not zone then zone = ids[1] end
  end
  pickedDestination = { zone = zone, name = nodeName:match("^%s*([^,]+)") }
  pickedAt = Api.GetTime()
end

local function TakeOff()
  flying = true
  closeAt = nil
  destination, destinationName = nil, nil
  if pickedDestination and Api.GetTime() - pickedAt < DESTINATION_FOR then
    destination, destinationName = pickedDestination.zone, pickedDestination.name
  end
  pickedDestination = nil
  UpdateFlightText()
  if ns.GetSetting("triviaFlights") and not ns.IsAllHidden() and not frame:IsShown() and Load() then
    tab = "near"
    frame:Show()
    takingOff = true
    position = #history -- a new fact, even after browsing back
    Forward()
  end
end

local function Land()
  flying = false
  flightQueue = nil
  destination, destinationName = nil, nil
  UpdateFlightText()
  if frame:IsShown() then closeAt = Api.GetTime() + CLOSE_AFTER_LANDING else Unload() end
end

-- A new place below you: its fact is next in line.
local lastSubzone
local function CheckPlace()
  if not (flying and Load()) then return end
  local list, key = PlaceFacts()
  if key ~= lastSubzone then
    lastSubzone = key
    flightQueue = PickFrom(list) or flightQueue
  end
end

-- For /gm debug: facts, and the place recognized here.
function ns.TriviaDebugInfo()
  local wasLoaded = loaded
  Load()
  local list, key = nil, nil
  if loaded then list, key = PlaceFacts() end
  local out = {
    read = readCount,
    total = #all,
    place = key,
    placeFacts = list and #list or 0,
    zone = loaded and CurrentZone() or nil,
    loadedBefore = wasLoaded,
  }
  if not wasLoaded and not flying then Unload() end -- (only looked at for /gm debug)
  return out
end

-- Events --------------------------------------------------------------------------------

-- UnitOnTaxi turns true a moment after the take-off, so it is checked twice a second
-- instead of trusting PLAYER_CONTROL_LOST. Also catches a /reload in the air.
local poll = CreateFrame("Frame")
poll:Hide()
local sincePoll = 0
poll:SetScript("OnUpdate", function(_, elapsed)
  sincePoll = sincePoll + elapsed
  if sincePoll < POLL then return end
  sincePoll = 0
  local onTaxi = Api.IsOnTaxi()
  if onTaxi and not flying then
    TakeOff()
  elseif not onTaxi and flying then
    Land()
  elseif flying then
    UpdateFlightText() -- (the time left counts down)
  end
end)

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("ZONE_CHANGED")
events:RegisterEvent("ZONE_CHANGED_INDOORS")
events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
events:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_LOGIN" then
    -- What the Roleta do Grifo and the old cards left behind.
    if ns.charDB then ns.charDB.casino = nil end
    if ns.db and ns.db.ui then
      ns.db.ui.casino = nil
      ns.db.ui.triviaToast = nil
    end
    ns.RestorePosition(frame, "trivia", "CENTER", "CENTER", -330, 40)
    -- (the facts wait for the first take-off; closed on the ground, they go: Load, Unload)
    frame:HookScript("OnHide", function() if not flying then Unload() end end)
    Api.HookTakeTaxi(OnTakeTaxi)
    poll:Show()
  else
    CheckPlace()
  end
end)
