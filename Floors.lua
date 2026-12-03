-- guide.me: your height, followed over the floors. The Forever client gives no height
-- (UnitPosition's z is 0: /gm debug of 13/11/2026), and waiting for you to talk to someone to
-- know it is no good (you need it to get to them). So, where NPCs stand on upper floors
-- (Data/Floors.lua, from the game's buildings and terrain), each 2-yard cell
-- has the heights you can stand at, and your height follows you over them as you walk: walking
-- is continuous, and stairs and ramps change it a little at a time.
--   * From one cell to the next: the floor nearest where your slope was taking you (on stairs
--     going up, the next step up, not the floor under the stairs).
--   * When it isn't known which floor you are on (arriving without walking: logging in, a
--     flight, the hearthstone, a portal; after swimming): the only floor of the cell, else the
--     ones the game's indoors agrees with, else the one a creature stands on right by you (flight
--     masters, innkeepers). Several left: each is followed as you walk, and the ones with no
--     floor to go on to drop out (or meet), until one is left.
--   * A fall: the highest floor under you where you come down, unless the fall lasted too long.
--   * Talking to an NPC whose height is known (Heights.lua) settles it.
-- Heights.lua asks ns.TrackedHeight(). Looks ten times a second inside an area, once a second
-- outside them.

local _, ns = ...
local Api = ns.Api

local CELL = 2
local TICK_NEAR = 0.1 -- seconds between looks inside an area
local TICK_FAR = 1 -- seconds between looks for an area, outside them
local MAX_STEP = 2.5 -- yards your height can change from one look to the next, walking
local MAX_GRADE = 1.2 -- yards up or down per yard walked (steep stairs)
local MOVED = 30 -- yards between two looks: you didn't walk there
local ANCHOR_CELLS = 3 -- a creature this many cells away (6 yards) settles your floor
local MAX_GUESSES = 4
local GRAVITY = 19.29 -- yards per second squared, as the game falls
local JUMP_SPEED = 7.96 -- yards per second up, as the game jumps
local JUMP_TOP = JUMP_SPEED * JUMP_SPEED / (2 * GRAVITY) + 0.1

local alphabet = ns.FLOOR_ALPHABET or ""
local BASE = #alphabet
local CODE = {}
for i = 1, BASE do CODE[alphabet:byte(i)] = i - 1 end
local DOT, RUN, REPEAT, OPEN, CLOSE, STAR, ROW = ("."):byte(), ("_"):byte(), ("|"):byte(),
  ("("):byte(), (")"):byte(), ("*"):byte(), ("/"):byte()

local areas = ns.FLOOR_AREAS or {}

local area -- the area you are in
-- The floors you may be on: guesses[i] = { z, grade } (yards up per yard walked); one when known.
local guesses, guessCount = { {}, {}, {}, {} }, 0
local how -- how it was settled last: "walk", "single", "indoors", "anchor", "talk", "fall", "guesses"
local fallStart
local lastNorth, lastWest
local cellRow, cellCol, cellNorth, cellWest -- the cell you were last in, and where you entered it
local layers, indoorsOf, count = {}, {}, 0 -- the floors of the cell you are in (reused)

local function AreaAt(continent, north, west)
  for i = 1, #areas do
    local a = areas[i]
    if a.c == continent and north <= a.n and west <= a.w and north > a.n - a.rows * CELL and west > a.w - a.cols * CELL then
      return a, i
    end
  end
  return nil
end

-- Where each row of an area starts in its text (worked out once, the first time you are there).
local function RowStarts(a)
  if a.rowAt then return a.rowAt end
  local at, s = { 1 }, a.cells
  local i = s:find("/", 1, true)
  while i do
    at[#at + 1] = i + 1
    i = s:find("/", i + 1, true)
  end
  a.rowAt = at
  return at
end

-- The floors written at s[i] ("*"? code, or "(" codes ")"), into layers and indoorsOf.
local function Decode(a, s, i)
  count = 0
  if not i then return 0 end
  local b = s:byte(i)
  if b ~= OPEN then
    local indoor = b == STAR
    if indoor then b = s:byte(i + 1) end
    count = 1
    layers[1], indoorsOf[1] = a.z0 + a.step * (CODE[b] or 0), indoor
    return 1
  end
  local indoor = false
  i = i + 1
  b = s:byte(i)
  while b and b ~= CLOSE do
    if b == STAR then
      indoor = true
    else
      count = count + 1
      layers[count], indoorsOf[count] = a.z0 + a.step * (CODE[b] or 0), indoor
      indoor = false
    end
    i = i + 1
    b = s:byte(i)
  end
  return count
end

-- The floors of the cell at (row, col) of an area: how many (layers and indoorsOf hold them).
local function ReadCell(a, row, col)
  count = 0
  if row < 0 or col < 0 or row >= a.rows or col >= a.cols then return 0 end
  local s = a.cells
  local i = RowStarts(a)[row + 1]
  if not i then return 0 end
  local len, k, previous = #s, 0, nil
  while i <= len do
    local b = s:byte(i)
    if b == ROW then return 0 end
    if b == DOT then
      if k == col then return 0 end
      k, i, previous = k + 1, i + 1, nil
    elseif b == RUN then
      local run = (CODE[s:byte(i + 1)] or 0) * BASE + (CODE[s:byte(i + 2)] or 0)
      if col < k + run then return 0 end
      k, i, previous = k + run, i + 3, nil
    elseif b == REPEAT then
      local more = (CODE[s:byte(i + 1)] or 0) + 1
      if col < k + more then return Decode(a, s, previous) end
      k, i = k + more, i + 2
    else
      if k == col then return Decode(a, s, i) end
      previous = i
      if b == OPEN then
        i = (s:find(")", i, true) or len) + 1
      elseif b == STAR then
        i = i + 2
      else
        i = i + 1
      end
      k = k + 1
    end
  end
  return 0
end

local function NearestLayer(target)
  local best, gap = nil, math.huge
  for i = 1, count do
    local d = math.abs(layers[i] - target)
    if d < gap then best, gap = i, d end
  end
  return best, gap
end

-- The guesses ----------------------------------------------------------------------------------

local function Guess(z, indoor)
  if guessCount >= MAX_GUESSES then return end
  for i = 1, guessCount do
    if math.abs(guesses[i].z - z) < 0.3 then return end
  end
  guessCount = guessCount + 1
  guesses[guessCount].z, guesses[guessCount].grade, guesses[guessCount].indoor = z, 0, indoor
end

local function Drop(i)
  guesses[i], guesses[guessCount] = guesses[guessCount], guesses[i]
  guessCount = guessCount - 1
end

-- The height of the creature standing nearest a cell (within ANCHOR_CELLS), or nil.
local function NearestAnchor(a, row, col)
  local s = a.anchors
  local best, bestD = nil, ANCHOR_CELLS * ANCHOR_CELLS + 1
  for i = 1, #s - 4, 5 do
    local r = (CODE[s:byte(i)] or 0) * BASE + (CODE[s:byte(i + 1)] or 0)
    local c = (CODE[s:byte(i + 2)] or 0) * BASE + (CODE[s:byte(i + 3)] or 0)
    local d = (r - row) ^ 2 + (c - col) ^ 2
    if d < bestD then best, bestD = a.z0 + a.step * (CODE[s:byte(i + 4)] or 0), d end
  end
  return best
end

-- Not known which floor you are on: the cell's floors as guesses (Settle, above).
local function Settle(a, row, col)
  guessCount = 0
  if count == 1 then
    Guess(layers[1], indoorsOf[1])
    how = "single"
    return
  end
  local indoors = Api.IsIndoors()
  local agree = 0
  for i = 1, count do
    if indoorsOf[i] == indoors then agree = agree + 1 end
  end
  local anchor = NearestAnchor(a, row, col)
  if anchor then
    local i, gap = NearestLayer(anchor)
    if gap <= 1 and (agree == 0 or indoorsOf[i] == indoors) then
      Guess(layers[i], indoorsOf[i])
      how = "anchor"
      return
    end
  end
  for i = 1, count do
    if agree == 0 or indoorsOf[i] == indoors then Guess(layers[i], indoorsOf[i]) end
  end
  how = agree == 1 and "indoors" or "guesses"
end

-- Into the next cell (d yards on the map from where you entered the last one): each guess to the
-- floor its slope takes it to.
local function Walk(d)
  local indoors = Api.IsIndoors()
  for g = guessCount, 1, -1 do
    local guess = guesses[g]
    local i, gap = NearestLayer(guess.z + guess.grade * d)
    if not i or math.abs(layers[i] - guess.z) > MAX_STEP then
      Drop(g)
    else
      if d >= 1 then
        local grade = (layers[i] - guess.z) / d
        guess.grade = math.max(-MAX_GRADE, math.min(MAX_GRADE, grade))
      end
      guess.z = layers[i]
      guess.indoor = indoorsOf[i]
    end
  end
  -- Two guesses on one floor are one; one on a floor the game's indoors disagrees with goes
  -- (while another agrees).
  for g = guessCount, 2, -1 do
    for h = 1, g - 1 do
      if math.abs(guesses[g].z - guesses[h].z) < 0.3 then
        Drop(g)
        break
      end
    end
  end
  if guessCount > 1 then
    local agree = 0
    for g = 1, guessCount do if guesses[g].indoor == indoors then agree = agree + 1 end end
    if agree > 0 and agree < guessCount then
      for g = guessCount, 1, -1 do if guesses[g].indoor ~= indoors then Drop(g) end end
    end
  end
end

-- After a fall of t seconds: each guess lands on the highest floor under it where you come
-- down (a jump reaches JUMP_TOP above where it started), unless the fall lasted too long for it
-- (walking off is the shortest fall, jumping off the longest): then the next one down that fits.
-- (A jump on the spot lasts about 0.8 s, as long as a fall of 4 yards: the time alone can't tell.)
local function Land(t)
  for g = guessCount, 1, -1 do
    local from, landed = guesses[g].z, nil
    for i = count, 1, -1 do
      local h = from - layers[i]
      if h >= -JUMP_TOP then
        landed = landed or layers[i]
        local drop = math.max(h, 0)
        local longest = (JUMP_SPEED + math.sqrt(JUMP_SPEED * JUMP_SPEED + 2 * GRAVITY * drop)) / GRAVITY
        if t <= longest + 0.25 then
          landed = layers[i]
          break
        end
      end
    end
    if landed then
      guesses[g].z, guesses[g].grade = landed, 0
      guesses[g].indoor = nil
    else
      Drop(g)
    end
  end
end

local function Forget()
  guessCount, how, fallStart, cellRow = 0, nil, nil, nil
end

local function Look()
  local north, west, continent
  if ns.PlayerWorldNow then north, west, continent = ns.PlayerWorldNow() end
  if not north or Api.IsOnTaxi() then
    area, lastNorth = nil, nil
    Forget()
    return TICK_FAR
  end
  local a = AreaAt(continent, north, west)
  if a ~= area then
    area = a
    Forget()
  end
  local d = lastNorth and math.sqrt((north - lastNorth) ^ 2 + (west - lastWest) ^ 2) or 0
  local was = lastNorth
  lastNorth, lastWest = north, west
  if not a then return TICK_FAR end
  if not was or d > MOVED or Api.IsSwimming() then Forget() end
  if Api.IsFalling() then
    fallStart = fallStart or Api.GetTime()
    return TICK_NEAR
  end
  local row, col = math.floor((a.n - north) / CELL), math.floor((a.w - west) / CELL)
  if ReadCell(a, row, col) == 0 then
    -- (nothing to stand on in the data: a boat, a crate, the sea; what you had holds)
    fallStart = nil
    return TICK_NEAR
  end
  local newCell = row ~= cellRow or col ~= cellCol
  if fallStart then
    local t = Api.GetTime() - fallStart
    fallStart = nil
    if guessCount > 0 then
      Land(t)
      if guessCount > 0 then how = "fall" end
    end
  elseif guessCount > 0 and newCell and cellRow then
    Walk(math.sqrt((north - cellNorth) ^ 2 + (west - cellWest) ^ 2))
    if how ~= "talk" and how ~= "guesses" then how = "walk" end
  end
  if newCell then cellRow, cellCol, cellNorth, cellWest = row, col, north, west end
  if guessCount == 0 then Settle(a, row, col) end
  if guessCount == 1 and how == "guesses" then how = "walk" end
  return TICK_NEAR
end

local wait, elapsed, told = TICK_FAR, 0, nil
local ticker = CreateFrame("Frame")
ticker:SetScript("OnUpdate", function(_, delta)
  elapsed = elapsed + delta
  if elapsed < wait then return end
  elapsed = 0
  wait = Look()
  -- Your floor settled, lost or changed: the window and the arrow at once (Passages.lua).
  local now = area and guessCount == 1 and guesses[1].z or nil
  if (now == nil) ~= (told == nil) or (now and math.abs(now - told) >= 1) then
    told = now
    if ns.CheckPassage then ns.CheckPassage() end
  end
end)

-- Your height from the floors, while you are in an area and it is known: z, how it was settled.
function ns.TrackedHeight()
  if area and guessCount == 1 then return guesses[1].z, how end
  return nil
end

-- Whether there is a floor within tolerance of height z at a place (mapID, x, y in percent):
-- true, false, or nil where the floors are not in the data (Passages.lua: is a door on the
-- target's floor?).
function ns.FloorNear(mapID, x, y, z, tolerance)
  local north, west, continent = Api.MapToWorld(mapID, x / 100, y / 100)
  if not north then return nil end
  local a = AreaAt(continent, north, west)
  if not a then return nil end
  if ReadCell(a, math.floor((a.n - north) / CELL), math.floor((a.w - west) / CELL)) == 0 then return nil end
  local _, gap = NearestLayer(z)
  return gap < tolerance
end

-- Whether you are in an area of floors (Passages.lua looks for floors there).
function ns.InFloorArea() return area ~= nil end

-- You are talking to an NPC or an object whose height is known (Heights.lua): you are on its
-- floor.
function ns.FloorHint(height)
  if not (area and height and lastNorth) then return end
  local row, col = math.floor((area.n - lastNorth) / CELL), math.floor((area.w - lastWest) / CELL)
  if ReadCell(area, row, col) == 0 then return end
  local i, gap = NearestLayer(height)
  if gap <= 1.5 then
    guessCount = 0
    Guess(layers[i], indoorsOf[i])
    how = "talk"
  end
end

-- For /gm debug.
function ns.FloorDebugInfo()
  local info = { areas = #areas, how = how, guesses = {} }
  for g = 1, guessCount do info.guesses[g] = math.floor(guesses[g].z * 10 + 0.5) / 10 end
  info.z = guessCount == 1 and guesses[1].z or nil
  if area then
    for i = 1, #areas do if areas[i] == area then info.area = i end end
    if lastNorth then
      local row, col = math.floor((area.n - lastNorth) / CELL), math.floor((area.w - lastWest) / CELL)
      local n = ReadCell(area, row, col)
      local cell = {}
      for i = 1, n do cell[i] = math.floor(layers[i] * 10 + 0.5) / 10 .. (indoorsOf[i] and " in" or "") end
      info.cell = cell
    end
  end
  return info
end
