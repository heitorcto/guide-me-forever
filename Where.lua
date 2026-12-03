-- guide.me: "Onde fica" (18/11/2026, pedido do usuário: "uma abinha nova de onde fica"; feita do
-- zero). The nearest mailbox, bank, auction house, inn, flight
-- master, vendor who repairs, your class trainer, your professions' trainers, stable master
-- (hunters), battlemaster and dungeon meeting stone, from the game's own tracking lists
-- (Data/Travel.lua: services, inns, flights, trainers, repairers).
--   In the Guides tab (SettingsPanel.lua, the "Onde fica" filter) each kind is a row with where
--   the nearest one is in a straight line; a click takes the arrow to the one nearest by travel
--   time (flights, boats, the hearthstone...), like the class trainer's trip: Guide.lua puts it
--   in state.trainer, with the way there, the maps and the doors. Kept in GuideMeCharDB.whereTrip
--   until you talk to that NPC (its window opens), open a mailbox, or get within REACH_OBJECT
--   yards of a meeting stone; the line under the stop ends it.

local _, ns = ...
local Api, L = ns.Api, ns.L

local REACH_OBJECT = 10 -- yards: at a meeting stone the trip is over
local CANDIDATES = 6 -- the nearest in a straight line on your continent, then by travel time

local data = ns.travelData or {}
local services = data.services or {}

-- The kinds, in the order of the tab: key, the row's label, what to go to (a list of points
-- { npc or object, faction, mapID, x, y, place[, name] }), and who sees it.
local KINDS = {
  { key = "mailbox", list = services.mailbox },
  { key = "bank", list = services.banker },
  { key = "auction", list = services.auctioneer },
  { key = "inn", list = data.inns },
  { key = "flight", list = data.flights },
  { key = "repair", list = data.repairers },
  { key = "classTrainer" },
  { key = "profession" }, -- one row for each of your professions
  { key = "stable", list = services.stablemaster, class = "HUNTER" },
  { key = "battlemaster", list = services.battlemaster },
  { key = "meetingstone", list = services.meetingstone },
}

local function Faction()
  return Api.GetPlayerFaction()
end

-- Yours: your faction's or both, never in the other faction's home (its guards).
local function ForYou(point, faction)
  if point.mapID and ns.IsEnemyHome and ns.IsEnemyHome(point.mapID, faction) then return false end
  local wanted = faction == "Alliance" and "A" or "H"
  return point.faction == nil or point.faction == "AH" or point.faction == wanted
end

-- A point's place in yards, kept (the data never moves).
local worldOf = setmetatable({}, { __mode = "k" })
local function World(point)
  local w = worldOf[point]
  if not w then
    local north, west, continent = Api.MapToWorld(point.mapID, point.x / 100, point.y / 100)
    w = { north, west, continent }
    worldOf[point] = w
  end
  return w[1], w[2], w[3]
end

-- The points of a row: { kind, skill } (skill for a profession's trainers).
local function Points(row)
  if row.kind == "classTrainer" then
    local class, list = Api.GetPlayerClassToken(), {}
    for _, t in ipairs(data.trainers or {}) do
      if t.class == class then list[#list + 1] = t end
    end
    return list
  end
  if row.kind == "profession" then
    local list = {}
    for _, t in ipairs(data.professionTrainers or {}) do
      if t.skill == row.skill then list[#list + 1] = t end
    end
    return list
  end
  for _, kind in ipairs(KINDS) do
    if kind.key == row.kind then return kind.list or {} end
  end
  return {}
end

-- The rows of the tab, for this character: { kind, skill, label }.
function ns.WhereRows()
  local rows = {}
  local class = Api.GetPlayerClassToken()
  for _, kind in ipairs(KINDS) do
    if kind.key == "profession" then
      for _, p in ipairs(ns.MyProfessions and ns.MyProfessions() or {}) do
        if p.skill then
          rows[#rows + 1] = { kind = "profession", skill = p.skill,
            label = L.WHERE_PROFESSION:format(ns.ProfessionName and ns.ProfessionName(p.skill) or p.name or "?") }
        end
      end
    elseif not kind.class or kind.class == class then
      local label = kind.key == "classTrainer" and L.WHERE_CLASS_TRAINER:format(Api.GetClassName(class) or class or "?")
        or L["WHERE_" .. kind.key:upper()]
      rows[#rows + 1] = { kind = kind.key, label = label }
    end
  end
  return rows
end

local function Here()
  local mapID = Api.GetPlayerMapID()
  local px, py
  if mapID then px, py = Api.GetPlayerPosition(mapID) end
  if not px then return nil end
  local north, west, continent = Api.MapToWorld(mapID, px, py)
  return mapID, px, py, north, west, continent
end

-- The nearest of a row's points in a straight line on your continent: the point and its yards,
-- or nil (then none is on your continent, or where you are is unknown).
function ns.WhereNearest(row)
  local _, _, _, pn, pw, pc = Here()
  if not pn then return nil end
  local faction = Faction()
  local best, bestD
  for _, point in ipairs(Points(row)) do
    if ForYou(point, faction) then
      local north, west, continent = World(point)
      if north and continent == pc then
        local d = math.sqrt((north - pn) ^ 2 + (west - pw) ^ 2)
        if not bestD or d < bestD then best, bestD = point, d end
      end
    end
  end
  return best, bestD
end

-- The one to go to: of the CANDIDATES nearest in a straight line on your continent (every one
-- of yours when none is there), the nearest by travel time.
local function Choose(row)
  local mapID, px, py, pn, pw, pc = Here()
  if not mapID then return nil end
  local faction = Faction()
  local near, far = {}, {}
  for _, point in ipairs(Points(row)) do
    if ForYou(point, faction) then
      local north, west, continent = World(point)
      if north and continent == pc then
        near[#near + 1] = { point = point, d = math.sqrt((north - pn) ^ 2 + (west - pw) ^ 2) }
      elseif north then
        far[#far + 1] = { point = point }
      end
    end
  end
  table.sort(near, function(a, b) return a.d < b.d end)
  local pool = near
  if #near == 0 then pool = far end
  local best, bestCost
  for i = 1, math.min(#pool, #near > 0 and CANDIDATES or #pool) do
    local point = pool[i].point
    -- (the hearthstone weighed with its keep: not spent on a mailbox, 19/11/2026)
    local cost = ns.SideTripCost and ns.SideTripCost(mapID, px, py, point.mapID, point.x / 100, point.y / 100)
    if cost and (not bestCost or cost < bestCost) then best, bestCost = point, cost end
  end
  -- (no way the planner knows of: the nearest in a straight line)
  return best or (near[1] and near[1].point)
end

-- The one to go to of a kind ("bank"), as the tab's click picks it: a point, or nil (ProfGuide.lua:
-- the materials of a craft step left in the bank).
function ns.WhereChoose(key)
  return Choose({ kind = key })
end

-- The place's name: the subzone of the data, else the zone.
function ns.WherePlace(point)
  if not point then return "" end
  return ns.Localized(point.place) or ns.ZoneName(point.mapID)
end

local function Trip() return ns.charDB and ns.charDB.whereTrip end

function ns.StartWhereTrip(row)
  if not ns.charDB then return false end
  local point = Choose(row)
  if not point then return false end
  ns.charDB.whereTrip = { kind = row.kind, skill = row.skill, label = row.label, npc = point.npc, object = point.object,
    name = point.name, mapID = point.mapID, x = point.x, y = point.y, place = point.place }
  -- (the trips of the trainer, the vendor and the Professions tab come first in the guide)
  ns.charDB.trainerTrip, ns.charDB.vendorTrip, ns.charDB.profTrip = nil, nil, nil
  ns.Refresh()
  return true
end

-- A trip to one place: an item of the Gear tab (Gear.lua) to fetch, at the NPC who gives its
-- quest or sells it, or at a dungeon's entrance. point = { npc, mapID, x, y, name }.
function ns.StartPlaceTrip(kind, label, point)
  if not (ns.charDB and point and point.mapID and point.x) then return false end
  ns.charDB.whereTrip = { kind = kind, label = label, npc = point.npc, name = point.name,
    mapID = point.mapID, x = point.x, y = point.y }
  ns.charDB.trainerTrip, ns.charDB.vendorTrip, ns.charDB.profTrip = nil, nil, nil
  ns.Refresh()
  return true
end

function ns.StopWhereTrip()
  if not ns.charDB then return end
  ns.charDB.whereTrip = nil
  ns.Refresh()
end

-- The row of the tab with a trip on.
function ns.WhereTripKind()
  local trip = Trip()
  return trip and trip.kind, trip and trip.skill
end

-- The trip as a target where the class trainer's goes (Guide.lua, like ns.ProfessionTrip).
-- Coordinates as the game's map shows them: "14,5 89,0" (the client's decimal separator).
local function Coords(x, y)
  local text = ("%.1f %.1f"):format(x, y)
  if L.DECIMAL_SEPARATOR ~= "." then text = text:gsub("%.", L.DECIMAL_SEPARATOR) end
  return text
end

function ns.WhereTrip()
  local trip = Trip()
  if not trip then return nil end
  local place = ns.Localized(trip.place) or ns.ZoneName(trip.mapID)
  -- /gm way (the GPS, below): the coordinates themselves are where you go
  if trip.kind == "coords" then
    local spot = Coords(trip.x, trip.y)
    return {
      name = spot, whereTrip = true, mark = "pin",
      title = L.WAY_GO:format(spot),
      detail = L.WHERE_DETAIL:format(place or "?"),
      arrowLabel = spot,
      rowLabel = L.WAY_LABEL,
      rowText = L.WAY_ROW:format(spot, place or "?"),
      mapID = trip.mapID, x = trip.x, y = trip.y,
      step = { action = "trainer", map = trip.mapID, x = trip.x, y = trip.y },
    }
  end
  local name = trip.name and (ns.Localized(trip.name) or trip.name)
  local what = L["WHERE_GO_" .. trip.kind:upper()]
  if trip.kind == "profession" then what = L.WHERE_GO_PROFESSION:format(ns.ProfessionName(trip.skill) or "?") end
  if trip.kind == "classTrainer" then what = L.WHERE_GO_CLASSTRAINER end
  -- (an item of the Gear tab, Gear.lua: "Fetch Staff of Soran'ruk" in the label)
  -- (and the trade camp of a profession guide, ProfGuide.lua: "Hand in your crates to Marcy Baker")
  local gear = trip.kind == "gear"
  if gear or trip.kind == "favor" then what = trip.label end
  what = what or trip.label or "?"
  return {
    npc = trip.npc, name = name or what, whereTrip = true, mark = "pin",
    title = what,
    detail = name and L.WHERE_DETAIL_NAME:format(name, place) or L.WHERE_DETAIL:format(place),
    arrowLabel = what,
    rowLabel = gear and L.GEAR_TRIP_LABEL or L.WHERE_LABEL,
    rowText = L.WHERE_ROW:format(place),
    mapID = trip.mapID, x = trip.x, y = trip.y,
    step = { action = "trainer", npc = trip.npc, object = trip.object, map = trip.mapID, x = trip.x, y = trip.y },
  }
end

-- At it: its window (that NPC's), the mail (any mailbox), or close to a meeting stone.
local events = CreateFrame("Frame")
for _, event in ipairs({ "MAIL_SHOW", "BANKFRAME_OPENED", "AUCTION_HOUSE_SHOW", "TAXIMAP_OPENED", "TRAINER_SHOW",
  "MERCHANT_SHOW", "GOSSIP_SHOW", "PET_STABLE_SHOW", "BATTLEFIELDS_SHOW", "QUEST_GREETING" }) do
  pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event)
  local trip = Trip()
  if not trip then return end
  if event == "MAIL_SHOW" then
    if trip.kind == "mailbox" then ns.StopWhereTrip() end
    return
  end
  local kind, id = Api.GetDialogTarget()
  if trip.npc and kind == "npc" and id == trip.npc then ns.StopWhereTrip() end
end)

local REACH_WAY = 6 -- yards: at /gm way's coordinates (the arrow says "Arrived" there)
local WAY_LINGER = 3 -- seconds the arrow shows "Arrived" before the guide comes back

local watch = CreateFrame("Frame")
local wait = 0
watch:SetScript("OnUpdate", function(_, elapsed)
  wait = wait - elapsed
  if wait > 0 then return end
  wait = 1
  local trip = Trip()
  local coords = trip and trip.kind == "coords"
  if not (trip and (trip.object or coords) and trip.kind ~= "mailbox") then return end
  local _, _, _, pn, pw, pc = Here()
  local north, west, continent = Api.MapToWorld(trip.mapID, trip.x / 100, trip.y / 100)
  local there = pn and north and continent == pc
    and math.sqrt((north - pn) ^ 2 + (west - pw) ^ 2) <= (coords and REACH_WAY or REACH_OBJECT)
  if not coords then
    if there then ns.StopWhereTrip() end
    return
  end
  -- (the coordinates: a moment with "Arrived" first; walking off again starts the wait anew)
  if not there then trip.arrivedAt = nil return end
  local now = Api.GetTime()
  trip.arrivedAt = trip.arrivedAt or now
  if now - trip.arrivedAt >= WAY_LINGER then ns.StopWhereTrip() end
end)

-- GPS (26/11/2026, a player asked the user for it: "coloca a coordenada... e ele faz aquele
-- caminho que ele já faz na missão"): /gm way 14 89 takes the arrow to those coordinates of the
-- map you are on (the one the game gives for where you stand: the zone, or the city), as an
-- "Onde fica" trip: the way there (paths, passages, the travel planner), the line on the maps
-- and "Give up" under it. Over a moment after you get there; /gm way alone ends it.

-- "14 89", "14,89", "14.5 89.2", "14,5 89,2", "14.5, 89.2": x and y in percent of the map, or nil.
function ns.ParseWay(text)
  text = (text or ""):match("^%s*(.-)%s*$")
  local a, b = text:match("^([%d%.,]+)[%s,;]+([%d%.,]+)$")
  if not a then return nil end
  a = a:gsub(",$", "")
  local x, y = tonumber((a:gsub(",", "."))), tonumber((b:gsub(",", ".")))
  if not (x and y) or x < 0 or x > 100 or y < 0 or y > 100 then return nil end
  return x, y
end

-- /gm way [x y]: the line to say in the chat (a typed command answers there).
function ns.StartWay(text)
  if (text or ""):match("^%s*$") then
    local trip = Trip()
    if trip and trip.kind == "coords" then
      ns.StopWhereTrip()
      return L.WAY_STOPPED
    end
    return L.WAY_USAGE
  end
  local x, y = ns.ParseWay(text)
  if not x then return L.WAY_USAGE end
  local mapID = Api.GetPlayerMapID()
  if not (mapID and ns.StartPlaceTrip("coords", nil, { mapID = mapID, x = x, y = y })) then
    return L.WAY_NO_MAP
  end
  return L.WAY_STARTED:format(Coords(x, y), ns.ZoneName(mapID) or "?")
end

-- For /gm debug.
function ns.WhereDebugInfo()
  local counts = {}
  for _, kind in ipairs(KINDS) do counts[kind.key] = kind.list and #kind.list or nil end
  return { trip = Trip(), counts = counts }
end
