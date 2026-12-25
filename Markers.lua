-- guide.me: our own markers for where the arrow points (the step, or the corpse).
--   Minimap: a dot at the spot (on the edge when it is farther than the minimap shows)
--            and a thin straight line from the player to it.
--   World map: the dot with a ripple that spreads out from it every two seconds and the
--            line from the player, on the zone map and on the continent map.
-- Kept simple, like the guide window: a plain silver dot with a thin grey rim, a fine line in
-- the same silver, no outlines; a soft shadow under both makes them read on light and dark
-- maps. The dot and the line have their colours drawn in; only the ripple is tinted (orange
-- for the corpse). The line is one of the game's Line regions; a client without them gets a
-- row of small dots. The game's own waypoint is not used.

local _, ns = ...
local Api = ns.Api
local C, MEDIA = ns.COLORS, ns.MEDIA

local TICK = 0.04
local RIPPLE_SECONDS = 2.0 -- one ripple, then a short rest
local RIPPLE_SPREAD = 0.7 -- share of that time the ripple takes to spread out

local MINIMAP_SPOT_SIZE = 13
local MINIMAP_LINE = 12 -- thickness of the line with its shadow; the silver is about 2px of it
local EDGE_MARGIN = 8 -- keep the dot inside the round minimap

local WORLD_SPOT_SIZE = 16
local WORLD_RIPPLE_SIZE = 48
local WORLD_LINE = 13

-- On the world map the line starts right at the player, under the game's arrow (its frame
-- goes just below the arrow's). The minimap draws its arrow under anything an addon puts on
-- it, so there the line stops at the arrow's edge instead of covering it.
local WORLD_LINE_LEVEL = 2400 -- at most; lower when the player's arrow is lower
local MINIMAP_GAP = 6 -- screen pixels
local DOT_SIZE, DOT_SPACING = 8, 13 -- the dots, on a client without Line regions

local function RippleColor(target)
  if target.corpse then return C.warning end
  return C.accent
end

-- The ripple right now: how far it has spread (0..1) and how strong it still is (1..0), or
-- nil while it rests. Fast at first, then slowing down as it fades. Also for the flight map.
function ns.RippleNow(seconds)
  seconds = seconds or RIPPLE_SECONDS
  local t = (Api.GetTime() % seconds) / seconds / RIPPLE_SPREAD
  if t >= 1 then return nil end
  return 1 - (1 - t) ^ 3, (1 - t) ^ 1.5
end

-- The line from the player to the pin --------------------------------------------------

local function NewTrail(parent, maxDots)
  local trail = {}
  if parent.CreateLine then
    trail.line = parent:CreateLine(nil, "ARTWORK")
    trail.line:SetTexture(MEDIA .. "trail")
    trail.line:Hide()
  else
    trail.dots = {}
    for i = 1, maxDots do
      local dot = parent:CreateTexture(nil, "ARTWORK")
      dot:SetTexture(MEDIA .. "dot")
      dot:Hide()
      trail.dots[i] = dot
    end
  end
  return trail
end

local function HideTrail(trail)
  if trail.line then trail.line:Hide() end
  if trail.dots then for _, dot in ipairs(trail.dots) do dot:Hide() end end
end

-- From the player (x0, y0) to the spot (x1, y1), both offsets from `point` of `relativeTo`.
-- `unit` is the size of one screen pixel there (the world map's canvas is zoomed); the line
-- starts `gap` screen pixels away from the player.
local function DrawTrail(trail, relativeTo, point, x0, y0, x1, y1, thickness, unit, gap)
  local dx, dy = x1 - x0, y1 - y0
  local length = math.sqrt(dx * dx + dy * dy)
  gap = (gap or 0) * unit
  if length <= gap + 2 * unit then
    HideTrail(trail)
    return
  end
  if trail.line then
    trail.line:SetStartPoint(point, relativeTo, x0 + dx * gap / length, y0 + dy * gap / length)
    trail.line:SetEndPoint(point, relativeTo, x1, y1)
    trail.line:SetThickness(thickness * unit)
    trail.line:Show()
    return
  end
  local run = length - gap
  local spacing = math.max(DOT_SPACING * unit, run / #trail.dots)
  local count = math.floor(run / spacing) -- none on the pin itself
  for i, dot in ipairs(trail.dots) do
    if i <= count then
      local t = (gap + (i - 1) * spacing) / length
      dot:SetSize(DOT_SIZE * unit, DOT_SIZE * unit)
      dot:ClearAllPoints()
      dot:SetPoint("CENTER", relativeTo, point, x0 + dx * t, y0 + dy * t)
      dot:Show()
    else
      dot:Hide()
    end
  end
end

-- The way along trails and roads (Paths.lua): the same solid line as the straight one, a piece
-- per stretch of the way, from the player through its points to the spot (dots made no sense:
-- the user asked for the full line, 13/11/2026).

local function NewSegments(parent, count)
  local pool = {}
  for i = 1, count do pool[i] = NewTrail(parent, 20) end
  return pool
end

-- (only the ones in use, pool.used, are hidden: with nothing to draw, hiding every piece of every
-- line was some 4,800 calls to the game a second)
local function HideFrom(pool, first)
  for i = first, pool.used or 0 do HideTrail(pool[i]) end
  pool.used = first - 1
end

local function HideSegments(pool)
  HideFrom(pool, 1)
end

-- The part of the segment a-b inside the circle of `radius` round (0, 0), or nil.
local function ClipToCircle(x0, y0, x1, y1, radius)
  local dx, dy = x1 - x0, y1 - y0
  local a = dx * dx + dy * dy
  if a < 1e-9 then return nil end
  local b = 2 * (x0 * dx + y0 * dy)
  local c = x0 * x0 + y0 * y0 - radius * radius
  local disc = b * b - 4 * a * c
  if disc < 0 then return nil end
  local root = math.sqrt(disc)
  local from = math.max(0, (-b - root) / (2 * a))
  local to = math.min(1, (-b + root) / (2 * a))
  if from >= to then return nil end
  return x0 + dx * from, y0 + dy * from, x0 + dx * to, y0 + dy * to
end

-- pts: { { x, y }, ... } offsets from `point` of `relativeTo`, the player first. `unit`: one
-- screen pixel there; the line starts `gap` screen pixels from the player; `radius`, when
-- given, cuts it at the round minimap's edge.
local function DrawSegments(pool, relativeTo, point, pts, thickness, unit, gap, radius)
  local used = 0
  for i = 1, #pts - 1 do
    if used >= #pool then break end
    local x0, y0, x1, y1 = pts[i][1], pts[i][2], pts[i + 1][1], pts[i + 1][2]
    if radius then x0, y0, x1, y1 = ClipToCircle(x0, y0, x1, y1, radius) end
    if x0 then
      used = used + 1
      DrawTrail(pool[used], relativeTo, point, x0, y0, x1, y1, thickness, unit, i == 1 and gap or 0)
    end
  end
  HideFrom(pool, used + 1)
end

-- The player's place and the way's points in yards (north, west), or nil.
local function PathYards()
  -- (worked out once a frame by the arrow, Arrow.lua)
  if ns.PlayerWorldNow then return ns.PlayerWorldNow() end
  local mapID = Api.GetPlayerMapID()
  if not mapID then return nil end
  local px, py = Api.GetPlayerPosition(mapID)
  if not (px and py) then return nil end
  local pn, pw = Api.MapToWorld(mapID, px, py)
  if not pn then return nil end
  return pn, pw
end

-- Minimap ---------------------------------------------------------------------------

local minimapLayer = CreateFrame("Frame", nil, Minimap)
minimapLayer:SetAllPoints(Minimap)
minimapLayer:SetFrameLevel(Minimap:GetFrameLevel() + 5)

local minimapTrail = NewTrail(minimapLayer, 30)
local minimapSegments = NewSegments(minimapLayer, 24)

local minimapSpot = minimapLayer:CreateTexture(nil, "OVERLAY")
minimapSpot:SetTexture(MEDIA .. "spot")
minimapSpot:SetSize(MINIMAP_SPOT_SIZE, MINIMAP_SPOT_SIZE)
minimapSpot:Hide()

local function HideMinimapMarker()
  minimapSpot:Hide()
  HideTrail(minimapTrail)
  HideSegments(minimapSegments)
end

-- The minimap's scale and turn for this frame, and yards to its pixels (no new function or table
-- each frame).
local mm = { scale = 1, rotating = false, cos = 1, sin = 0, pts = {} }
local function ToPixels(north, west)
  local x, y = -west * mm.scale, north * mm.scale
  -- The minimap turns so that where you face is up.
  if mm.rotating then x, y = x * mm.cos - y * mm.sin, x * mm.sin + y * mm.cos end
  return x, y
end

local function UpdateMinimap(target)
  if not (target and ns.GetSetting("minimapPin") and not ns.IsAllHidden()) then
    HideMinimapMarker()
    return
  end
  -- On a trail the spot stays at the place; the line bends along the way to it.
  local place = target.final or target
  local dNorth, dWest, inYards = ns.GetTargetOffset(place)
  if not (dNorth and inYards) then
    HideMinimapMarker()
    return
  end

  -- Yards to minimap pixels: east to the right, north up.
  local radiusPixels = Minimap:GetWidth() / 2
  mm.scale = radiusPixels / Api.GetMinimapRadiusYards()
  mm.rotating = Api.IsMinimapRotating()
  local angle = -(Api.GetPlayerFacing() or 0)
  mm.cos, mm.sin = math.cos(angle), math.sin(angle)
  local x, y = ToPixels(dNorth, dWest)

  local length = math.sqrt(x * x + y * y)
  local edge = radiusPixels - EDGE_MARGIN
  local onEdge = length > edge
  if onEdge then x, y = x / length * edge, y / length * edge end

  minimapSpot:ClearAllPoints()
  minimapSpot:SetPoint("CENTER", minimapLayer, "CENTER", x, y)
  minimapSpot:SetAlpha(onEdge and 0.8 or 1)
  minimapSpot:Show()

  local pn, pw
  if target.path then pn, pw = PathYards() end
  if pn then
    HideTrail(minimapTrail)
    -- (the points' table and pairs are kept from frame to frame)
    local pts = mm.pts
    local n = #target.path + 1
    for i = 1, n do pts[i] = pts[i] or {} end
    pts[1][1], pts[1][2] = 0, 0
    for i, p in ipairs(target.path) do pts[i + 1][1], pts[i + 1][2] = ToPixels(p.n - pn, p.w - pw) end
    for i = #pts, n + 1, -1 do pts[i] = nil end
    DrawSegments(minimapSegments, minimapLayer, "CENTER", pts, MINIMAP_LINE, 1, MINIMAP_GAP, edge)
    return
  end
  HideSegments(minimapSegments)
  DrawTrail(minimapTrail, minimapLayer, "CENTER", 0, 0, x, y, MINIMAP_LINE, 1, MINIMAP_GAP)
end

-- World map -------------------------------------------------------------------------

local world -- frames on the world map, made the first time it is open

local function EnsureWorldMarker(canvas)
  if world then return world end
  world = {}

  world.line = CreateFrame("Frame", nil, canvas)
  world.line:SetAllPoints(canvas)
  world.line:SetFrameLevel(WORLD_LINE_LEVEL)
  world.lineLevel = WORLD_LINE_LEVEL
  world.trail = NewTrail(world.line, 120)
  world.segments = NewSegments(world.line, 80)

  world.anchor = CreateFrame("Frame", nil, canvas)
  world.anchor:SetSize(1, 1)
  world.marker = CreateFrame("Frame", nil, world.anchor)
  world.marker:SetSize(WORLD_RIPPLE_SIZE, WORLD_RIPPLE_SIZE)
  world.marker:SetPoint("CENTER", world.anchor, "CENTER", 0, 0)
  world.marker:SetFrameLevel(2500) -- above the map's own pins

  world.ripple = world.marker:CreateTexture(nil, "ARTWORK")
  world.ripple:SetTexture(MEDIA .. "ripple")
  world.ripple:SetPoint("CENTER", 0, 0)

  world.spot = world.marker:CreateTexture(nil, "OVERLAY")
  world.spot:SetTexture(MEDIA .. "spot")
  world.spot:SetSize(WORLD_SPOT_SIZE, WORLD_SPOT_SIZE)
  world.spot:SetPoint("CENTER", world.marker, "CENTER", 0, 0)
  return world
end

local function HideWorldMarker()
  if not world then return end
  world.anchor:Hide()
  HideTrail(world.trail)
  HideSegments(world.segments)
end

-- The line's frame just under the player's arrow, so the line runs under it. Looked up again
-- when the map changes, and on every update until the arrow is found.
local function PutLineUnderPlayer(mapID)
  if world.levelMap == mapID then return end
  local playerLevel = Api.GetWorldMapPlayerLevel()
  local level = WORLD_LINE_LEVEL
  if playerLevel and playerLevel <= level then level = math.max(1, playerLevel - 1) end
  if world.lineLevel ~= level then world.line:SetFrameLevel(level) end
  world.lineLevel, world.playerLevel = level, playerLevel
  if playerLevel then world.levelMap = mapID end
end

local function UpdateWorldLine(canvas, mapID, canvasScale, tx, ty, target)
  local px, py = Api.GetPlayerPosition(mapID)
  if not (px and py) then
    HideTrail(world.trail)
    HideSegments(world.segments)
    return
  end
  PutLineUnderPlayer(mapID)
  local width, height = canvas:GetWidth(), canvas:GetHeight()
  -- On a trail: the line bends through the way's points (yards on the continent) to the spot.
  if target.path then
    local pts = { { px * width, -py * height } }
    -- (the way's last point is the spot)
    for _, p in ipairs(target.path) do
      local x, y = Api.WorldToMap(target.continent, p.n, p.w, mapID)
      if x then pts[#pts + 1] = { x * width, -y * height } end
    end
    HideTrail(world.trail)
    DrawSegments(world.segments, canvas, "TOPLEFT", pts, WORLD_LINE, 1 / canvasScale, 0)
    return
  end
  HideSegments(world.segments)
  DrawTrail(world.trail, canvas, "TOPLEFT", px * width, -py * height, tx * width, -ty * height,
    WORLD_LINE, 1 / canvasScale)
end

local function UpdateWorldMap(target)
  local canvas, mapID, canvasScale = Api.GetWorldMapCanvas()
  if not canvas then return end
  EnsureWorldMarker(canvas)

  local x, y
  local place = target and (target.final or target)
  if place and ns.GetSetting("mapPin") and not ns.IsAllHidden() then
    x, y = Api.MapPositionOn(place.mapID, place.x, place.y, mapID)
  end
  if not (x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1) then
    HideWorldMarker()
    return
  end

  world.anchor:ClearAllPoints()
  world.anchor:SetPoint("CENTER", canvas, "TOPLEFT", x * canvas:GetWidth(), -y * canvas:GetHeight())
  world.marker:SetScale(1 / canvasScale) -- same size on screen at any zoom

  local spread, strength = ns.RippleNow()
  if spread then
    local size = WORLD_RIPPLE_SIZE * (0.15 + 0.85 * spread)
    local color = RippleColor(place)
    world.ripple:SetSize(size, size)
    world.ripple:SetVertexColor(color[1], color[2], color[3], 0.9 * strength)
    world.ripple:Show()
  else
    world.ripple:Hide()
  end
  world.anchor:Show()

  UpdateWorldLine(canvas, mapID, canvasScale, x, y, target)
end

-- Objective places ------------------------------------------------------------------
-- Where the objectives left at this stop are (the mobs, the objects, what drops the
-- items): a soft silver patch with a small diamond in the middle, on the world map and on
-- the minimap. Items with no fixed place get none (the window says so).

local PLACE_MARK_SIZE = 12 -- the diamond, in screen pixels on the world map
local PLACE_MINIMAP_MARK = 9
local PLACE_ALPHA = 0.22 -- the patch
local MAX_PLACES = 24

local function PlaceMark(parent, layer)
  local area = parent:CreateTexture(nil, "BORDER")
  area:SetTexture(MEDIA .. "circle")
  area:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], PLACE_ALPHA)
  area:Hide()
  local mark = parent:CreateTexture(nil, layer or "ARTWORK")
  mark:SetTexture(MEDIA .. "objective")
  mark:SetVertexColor(unpack(C.accent))
  mark:Hide()
  return { area = area, mark = mark }
end

-- The places with where they are in the world (yards), worked out once per refresh.
local places, placesVersion = {}, 0
ns.OnGuideUpdate(function(state)
  wipe(places)
  if ns.IsAllHidden() then return end
  for _, place in ipairs(state.places or {}) do
    if #places >= MAX_PLACES then break end
    local north, west, continent = Api.MapToWorld(place.mapID, place.x, place.y)
    local edgeNorth, edgeWest = Api.MapToWorld(place.mapID, math.min(1, place.x + place.r), place.y)
    local yards = north and edgeNorth and math.sqrt((edgeNorth - north) ^ 2 + (edgeWest - west) ^ 2) or nil
    places[#places + 1] = { mapID = place.mapID, x = place.x, y = place.y, r = place.r, north = north, west = west,
      continent = continent, yards = yards }
  end
  placesVersion = placesVersion + 1
end)

-- Minimap: the diamond and its patch, for the places inside the minimap's circle.
local minimapPlaces, placesShown = {}, 0
for i = 1, MAX_PLACES do minimapPlaces[i] = PlaceMark(minimapLayer) end
local function UpdateMinimapPlaces()
  local shown = 0
  if ns.GetSetting("minimapPin") and not ns.IsAllHidden() and #places > 0 then
    local mapID = Api.GetPlayerMapID()
    local px, py, pNorth, pWest, pContinent
    if mapID then px, py = Api.GetPlayerPosition(mapID) end
    if px and py then pNorth, pWest, pContinent = Api.MapToWorld(mapID, px, py) end
    if pNorth then
      local radiusPixels = Minimap:GetWidth() / 2
      local scale = radiusPixels / Api.GetMinimapRadiusYards()
      local rotating = Api.IsMinimapRotating()
      local angle = rotating and -(Api.GetPlayerFacing() or 0) or 0
      local cosA, sinA = math.cos(angle), math.sin(angle)
      for _, place in ipairs(places) do
        if place.north and place.continent == pContinent then
          local x, y = -(place.west - pWest) * scale, (place.north - pNorth) * scale
          if rotating then x, y = x * cosA - y * sinA, x * sinA + y * cosA end
          local size = math.max(PLACE_MINIMAP_MARK * 2, (place.yards or 0) * 2 * scale)
          if math.sqrt(x * x + y * y) + PLACE_MINIMAP_MARK / 2 < radiusPixels - 2 then
            shown = shown + 1
            local m = minimapPlaces[shown]
            m.mark:ClearAllPoints()
            m.mark:SetPoint("CENTER", minimapLayer, "CENTER", x, y)
            m.mark:SetSize(PLACE_MINIMAP_MARK, PLACE_MINIMAP_MARK)
            m.mark:Show()
            -- The patch only when it fits inside the round minimap.
            local fits = math.sqrt(x * x + y * y) + size / 2 < radiusPixels
            m.area:SetShown(fits)
            if fits then
              m.area:ClearAllPoints()
              m.area:SetPoint("CENTER", minimapLayer, "CENTER", x, y)
              m.area:SetSize(size, size)
            end
          end
        end
      end
    end
  end
  for i = shown + 1, placesShown do
    minimapPlaces[i].mark:Hide()
    minimapPlaces[i].area:Hide()
  end
  placesShown = shown
end

-- World map: placed again when the places or the map change; only the size follows the zoom.
local worldPlaces
local placedVersion, placedMap

local function UpdateWorldPlaces()
  local canvas, mapID, canvasScale = Api.GetWorldMapCanvas()
  if not canvas then return end
  if not worldPlaces then
    worldPlaces = { layer = CreateFrame("Frame", nil, canvas), marks = {} }
    worldPlaces.layer:SetAllPoints(canvas)
    for i = 1, MAX_PLACES do worldPlaces.marks[i] = PlaceMark(worldPlaces.layer) end
  end
  -- Under the dot and its line (which goes lower when the player's arrow is lower).
  local level = math.min(2300, (world and world.lineLevel or WORLD_LINE_LEVEL) - 1)
  if worldPlaces.level ~= level then
    worldPlaces.layer:SetFrameLevel(level)
    worldPlaces.level = level
  end
  local on = ns.GetSetting("mapPin") and not ns.IsAllHidden()
  worldPlaces.layer:SetShown(on)
  if not on then return end

  if placedVersion ~= placesVersion or placedMap ~= mapID then
    placedVersion, placedMap = placesVersion, mapID
    local width, height = canvas:GetWidth(), canvas:GetHeight()
    local shown = 0
    for _, place in ipairs(places) do
      local x, y = Api.MapPositionOn(place.mapID, place.x, place.y, mapID)
      local ex = Api.MapPositionOn(place.mapID, math.min(1, place.x + place.r), place.y, mapID)
      if x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
        shown = shown + 1
        local m = worldPlaces.marks[shown]
        local size = math.max(4, math.abs((ex or x) - x) * width * 2)
        m.area:ClearAllPoints()
        m.area:SetPoint("CENTER", canvas, "TOPLEFT", x * width, -y * height)
        m.area:SetSize(size, size)
        m.area:Show()
        m.mark:ClearAllPoints()
        m.mark:SetPoint("CENTER", canvas, "TOPLEFT", x * width, -y * height)
        m.mark:Show()
      end
    end
    for i = shown + 1, MAX_PLACES do
      worldPlaces.marks[i].area:Hide()
      worldPlaces.marks[i].mark:Hide()
    end
  end
  local size = PLACE_MARK_SIZE / canvasScale -- the diamond keeps its size on screen
  for _, m in ipairs(worldPlaces.marks) do
    if m.mark:IsShown() then m.mark:SetSize(size, size) end
  end
end

-- Route outline ---------------------------------------------------------------------
-- (28/11/2026, the user, in Tanaris on a gathering route: "cadê a linha de contorno da área?") A
-- gathering route (Professions.lua, state.outline) is drawn whole as a loop, on the world map and
-- on the minimap; on the route it is the only guide (no arrow). Its colour and thickness are
-- settings (routeLineColor, routeLineWidth in percent; Seta e mapas > Linha da rota de coleta).
-- A cave's spots get no line.

local OUTLINE_ALPHA = 0.9
local OUTLINE_WORLD = 11
local OUTLINE_MINIMAP = 11
local OUTLINE_MAX = 320 -- segments

-- (the colours to choose from: ns.ROUTE_LINE_COLORS, Settings.lua)

local function OutlineStyle()
  local key = ns.GetSetting("routeLineColor")
  local color = ns.ROUTE_LINE_COLORS[key] or ns.ROUTE_LINE_COLORS.silver
  local width = (tonumber(ns.GetSetting("routeLineWidth")) or 100) / 100
  return color, width, key
end

local function Tint(trail, color)
  if trail.line then trail.line:SetVertexColor(color[1], color[2], color[3]) end
  for _, dot in ipairs(trail.dots or {}) do dot:SetVertexColor(color[1], color[2], color[3]) end
end

local outline = { version = 0 } -- the loop in yards: { n, w } per point, its continent
ns.OnGuideUpdate(function(state)
  local o = not ns.IsAllHidden() and state.outline
  local spots = o and not o.cave and o.spots or nil
  if spots == outline.source then return end
  outline.source = spots
  outline.version = outline.version + 1
  outline.pts, outline.continent = nil, nil
  if not (spots and #spots > 1) then return end
  local pts = {}
  for _, s in ipairs(o.spots) do
    local n, w, continent = Api.MapToWorld(o.mapID, s[1] / 100, s[2] / 100)
    if n then
      pts[#pts + 1] = { n = n, w = w }
      outline.continent = continent
    end
  end
  if #pts > 1 then
    pts[#pts + 1] = pts[1] -- a loop
    outline.pts = pts
  end
end)

local function OutlinePool(parent, count)
  local pool = NewSegments(parent, count)
  for _, trail in ipairs(pool) do
    if trail.line then trail.line:SetAlpha(OUTLINE_ALPHA) end
    for _, dot in ipairs(trail.dots or {}) do dot:SetAlpha(OUTLINE_ALPHA) end
  end
  return pool
end

local minimapOutline = OutlinePool(minimapLayer, 120)

local function UpdateMinimapOutline()
  local pts = outline.pts
  local pn, pw, pc
  if pts and ns.GetSetting("minimapPin") then pn, pw, pc = PathYards() end
  if not pn or (outline.continent and pc and pc ~= outline.continent) then
    HideSegments(minimapOutline)
    return
  end
  local radiusPixels = Minimap:GetWidth() / 2
  mm.scale = radiusPixels / Api.GetMinimapRadiusYards()
  mm.rotating = Api.IsMinimapRotating()
  local angle = -(Api.GetPlayerFacing() or 0)
  mm.cos, mm.sin = math.cos(angle), math.sin(angle)
  -- (only the stretches near the minimap: the rest is cut off anyway. Near by any part of them, not
  -- by where they start: in the middle of a long one the line under you was missing)
  local reach = Api.GetMinimapRadiusYards() * 1.5
  local color, width = OutlineStyle()
  local used = 0
  for i = 1, #pts - 1 do
    local a, b = pts[i], pts[i + 1]
    if used >= #minimapOutline then break end
    if math.min(a.n, b.n) - pn < reach and pn - math.max(a.n, b.n) < reach
      and math.min(a.w, b.w) - pw < reach and pw - math.max(a.w, b.w) < reach then
      local x0, y0 = ToPixels(a.n - pn, a.w - pw)
      local x1, y1 = ToPixels(b.n - pn, b.w - pw)
      x0, y0, x1, y1 = ClipToCircle(x0, y0, x1, y1, radiusPixels - 2)
      if x0 then
        used = used + 1
        DrawTrail(minimapOutline[used], minimapLayer, "CENTER", x0, y0, x1, y1, OUTLINE_MINIMAP * width, 1, 0)
        Tint(minimapOutline[used], color)
      end
    end
  end
  HideFrom(minimapOutline, used + 1)
end

local worldOutline
local drawn = {}

local function UpdateWorldOutline()
  local canvas, mapID, canvasScale = Api.GetWorldMapCanvas()
  if not canvas then return end
  if not worldOutline then
    worldOutline = { layer = CreateFrame("Frame", nil, canvas) }
    worldOutline.layer:SetAllPoints(canvas)
    worldOutline.pool = OutlinePool(worldOutline.layer, OUTLINE_MAX)
  end
  local level = math.min(2300, (world and world.lineLevel or WORLD_LINE_LEVEL) - 1)
  if worldOutline.level ~= level then
    worldOutline.layer:SetFrameLevel(level)
    worldOutline.level = level
  end
  local on = outline.pts ~= nil and ns.GetSetting("mapPin") and not ns.IsAllHidden()
  worldOutline.layer:SetShown(on)
  if not on then return end
  local width, height = canvas:GetWidth(), canvas:GetHeight()
  local color, thickness, colorKey = OutlineStyle()
  if drawn.version == outline.version and drawn.map == mapID and drawn.scale == canvasScale
    and drawn.width == width and drawn.color == colorKey and drawn.thickness == thickness then return end
  drawn.version, drawn.map, drawn.scale, drawn.width = outline.version, mapID, canvasScale, width
  drawn.color, drawn.thickness = colorKey, thickness
  local used, prev = 0, nil
  for _, p in ipairs(outline.pts) do
    local x, y = Api.WorldToMap(outline.continent, p.n, p.w, mapID)
    local here = x and x >= -0.1 and x <= 1.1 and y >= -0.1 and y <= 1.1 and { x * width, -y * height } or nil
    if here and prev and used < OUTLINE_MAX then
      used = used + 1
      DrawTrail(worldOutline.pool[used], canvas, "TOPLEFT", prev[1], prev[2], here[1], here[2], OUTLINE_WORLD * thickness,
        1 / canvasScale)
      Tint(worldOutline.pool[used], color)
    end
    prev = here
  end
  for i = used + 1, OUTLINE_MAX do HideTrail(worldOutline.pool[i]) end
end

-- Updates -------------------------------------------------------------------------

local ticker = CreateFrame("Frame", nil, UIParent)
local elapsed = 0
ticker:SetScript("OnUpdate", function(_, delta)
  elapsed = elapsed + delta
  if elapsed < TICK then return end
  elapsed = 0
  local target = ns.GetNavTarget and ns.GetNavTarget()
  UpdateMinimapPlaces()
  UpdateMinimapOutline()
  UpdateMinimap(target)
  UpdateWorldPlaces()
  UpdateWorldOutline()
  UpdateWorldMap(target)
end)

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function()
  -- Remove the game waypoint that earlier versions placed, once.
  ns.db.ui = ns.db.ui or {}
  if not ns.db.ui.clearedGameWaypoint then
    Api.ClearGameWaypoint()
    ns.db.ui.clearedGameWaypoint = true
  end
end)

-- For /gm debug: what the markers are working with right now.
function ns.MarkerDebugInfo()
  local target = ns.GetNavTarget and ns.GetNavTarget()
  local info = { hasTarget = target ~= nil }
  if target then
    info.mapID, info.x, info.y = target.mapID, target.x, target.y
    info.dNorth, info.dWest, info.inYards = ns.GetTargetOffset(target)
  end
  info.minimapRadiusYards = Api.GetMinimapRadiusYards()
  info.minimapWidth = Minimap:GetWidth()
  info.minimapRotating = Api.IsMinimapRotating()
  info.minimapPinShown = minimapSpot:IsShown()
  info.mapLine = minimapTrail.line and "Line" or "dots" -- how the line to the spot is drawn
  if world then -- the world map's line goes just under the player's arrow, when found
    info.worldLineLevel, info.worldPlayerArrowLevel = world.lineLevel, world.playerLevel
  end
  return info
end
