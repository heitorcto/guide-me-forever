-- guide.me: walking paths. The arrow follows the trails and roads the map draws instead of a
-- straight line over the mountains (Data/Paths.lua, traced on the map's art outside the
-- game). It works for whatever the arrow points at (a quest giver, a flight
-- master, a door, the corpse): ns.FollowPath turns the target into the next point of the best
-- way there, and the minimap and the world map draw that way (Markers.lua).
--
-- The way: the trails and roads are a network, in yards on the continent. The player and the
-- target join it in a straight line, and each yard off the paths costs more (much more in rough
-- places, data.rough: cliffs between the trails). A walled place (data.areas: a town on a
-- plateau, a village among rocks) is entered and left only by the traced way through its
-- passage, and no straight line cuts across it; a cave (cave = true) the same, from inside it
-- (the player only when indoors).
-- The cheapest way wins (Dijkstra); when going straight is as good, the arrow stays as it was.

local _, ns = ...
local Api = ns.Api

local OFF = 1.3 -- each yard off the paths costs this much (more in rough places)
local ROAD = 0.95 -- a yard on a road
local JOIN = 60 -- yards: the end of a way joins another way this close
-- yards: the player and the target join the network at points this close (Sargeron to Nijel's
-- Point, 700 yards from its road, kept the arrow straight with 500). Inside a walled place, at
-- any distance: its passage is the only way out.
local LINK = 1500
local REACH = 20 -- yards: a point of the way counts as reached
local PASS = 40 -- yards: along the stretch after a point and this close to it, the point is passed
local REPLAN = 1 -- seconds between plans, at least
local REPLAN_MOVE = 8 -- yards walked before planning again
local REPLAN_ANYWAY = 5 -- seconds: plan again even standing still
local CROSS = 0.85 -- a straight line passing nearer than this share of an area's radius cuts across it
local JOINS = 60 -- the player and the target join the network at its nearest points, this many
local MIN_ALONG = 25 -- yards: a way round walks at least this much along the network
-- Outside a walled place or a cave traced by hand, a target nearer than SHORT yards stays straight
-- (the ground under a town's houses looks steep), and so does a way round longer than MAX_ROUND
-- times the straight line (a bridge, a lift or a door the terrain doesn't show: Freewind Post).
local SHORT = 120
local MAX_ROUND = 3
local WALL = 50 -- each yard over the terrain's walls (data.walls) costs this much: no way over
local TILE = 1600 / 3 -- yards: a terrain tile
local HALF = 32 * TILE -- yards from a continent's middle to its north-west corner
local WALL_CELL = TILE / 64 -- yards: a cell of the walls

local graphs = {}
local plan = {}

local function Dist(a, b)
  local dn, dw = a.n - b.n, a.w - b.w
  return math.sqrt(dn * dn + dw * dw)
end

local function Wipe(t)
  for k in pairs(t) do t[k] = nil end
end

-- Rough places (data.rough): a circle { n, w, r, f } or a polygon { f = f, poly = { n1, w1, n2, w2, ... } }
-- (a mountain, a cliff band, the rocks beside a passage). Each gets its bounding box once.
local function RoughShape(r)
  if r.poly then
    local pts, n0, n1, w0, w1 = {}, math.huge, -math.huge, math.huge, -math.huge
    for i = 1, #r.poly - 1, 2 do
      local n, w = r.poly[i], r.poly[i + 1]
      pts[#pts + 1] = { n = n, w = w }
      n0, n1, w0, w1 = math.min(n0, n), math.max(n1, n), math.min(w0, w), math.max(w1, w)
    end
    return { f = r.f, pts = pts, n0 = n0, n1 = n1, w0 = w0, w1 = w1 }
  end
  return { f = r.f, n = r.n, w = r.w, r = r.r, n0 = r.n - r.r, n1 = r.n + r.r, w0 = r.w - r.r, w1 = r.w + r.r }
end

local function InPolygon(pts, n, w)
  local inside, j = false, #pts
  for i = 1, #pts do
    local a, b = pts[i], pts[j]
    if (a.w > w) ~= (b.w > w) and n < (b.n - a.n) * (w - a.w) / (b.w - a.w) + a.n then inside = not inside end
    j = i
  end
  return inside
end

-- The parts (t from 0 to 1) of the segment a-b inside a rough shape, added to `out` as { t0, t1, f }.
local function InsideParts(s, a, b, out)
  local dn, dw = b.n - a.n, b.w - a.w
  if s.r then
    local fn, fw = a.n - s.n, a.w - s.w
    local A, B, C = dn * dn + dw * dw, 2 * (fn * dn + fw * dw), fn * fn + fw * fw - s.r * s.r
    if A == 0 then return end
    local disc = B * B - 4 * A * C
    if disc <= 0 then return end
    local q = math.sqrt(disc)
    local t0, t1 = math.max(0, (-B - q) / (2 * A)), math.min(1, (-B + q) / (2 * A))
    if t1 > t0 then out[#out + 1] = { t0, t1, s.f } end
    return
  end
  local ts, pts = { 0 }, s.pts
  local j = #pts
  for i = 1, #pts do
    local p, q = pts[j], pts[i]
    local en, ew = q.n - p.n, q.w - p.w
    local den = dn * ew - dw * en
    if den ~= 0 then
      local t = ((p.n - a.n) * ew - (p.w - a.w) * en) / den
      local u = ((p.n - a.n) * dw - (p.w - a.w) * dn) / den
      if t > 0 and t < 1 and u >= 0 and u <= 1 then ts[#ts + 1] = t end
    end
    j = i
  end
  ts[#ts + 1] = 1
  table.sort(ts)
  for i = 1, #ts - 1 do
    local t0, t1 = ts[i], ts[i + 1]
    if t1 > t0 then
      local m = (t0 + t1) / 2
      if InPolygon(pts, a.n + dn * m, a.w + dw * m) then out[#out + 1] = { t0, t1, s.f } end
    end
  end
end

-- The cost of walking straight from a to b off the paths in the rough shapes: OFF a yard, and
-- in rough places the highest factor of the shapes there, along the whole line (without the walls).
local function RoughCost(shapes, a, b, len)
  local n0, n1, w0, w1 = math.min(a.n, b.n), math.max(a.n, b.n), math.min(a.w, b.w), math.max(a.w, b.w)
  local parts = {}
  for _, s in ipairs(shapes) do
    if s.f > OFF and s.n1 >= n0 and s.n0 <= n1 and s.w1 >= w0 and s.w0 <= w1 then InsideParts(s, a, b, parts) end
  end
  if #parts == 0 then return len * OFF end
  -- Where shapes overlap, the highest factor counts (once).
  local cuts = {}
  for _, p in ipairs(parts) do cuts[#cuts + 1], cuts[#cuts + 2] = p[1], p[2] end
  table.sort(cuts)
  local extra = 0
  for i = 1, #cuts - 1 do
    local t0, t1 = cuts[i], cuts[i + 1]
    if t1 > t0 then
      local m, f = (t0 + t1) / 2, OFF
      for _, p in ipairs(parts) do
        if p[1] <= m and m <= p[2] and p[3] > f then f = p[3] end
      end
      extra = extra + (t1 - t0) * (f - OFF)
    end
  end
  return len * (OFF + extra)
end

-- A cave (area.cave) lies under the ground: the player is in it only indoors (on the hill above
-- it, they are outside), and a straight line over it is fine.
local function Inside(area, p)
  if area.cave and p.player and not p.indoors then return false end
  local dn, dw = p.n - area.n, p.w - area.w
  return dn * dn + dw * dw <= area.r * area.r
end

-- Nearest distance from the area's centre to the segment a-b.
local function Passes(area, a, b)
  local dn, dw = b.n - a.n, b.w - a.w
  local len2 = dn * dn + dw * dw
  local t = len2 > 0 and math.max(0, math.min(1, ((area.n - a.n) * dn + (area.w - a.w) * dw) / len2)) or 0
  local cn, cw = a.n + dn * t - area.n, a.w + dw * t - area.w
  return math.sqrt(cn * cn + cw * cw) < area.r * CROSS
end

-- The network of a continent, built the first time it is needed.
local function Graph(continent)
  local data = ns.PATHS and ns.PATHS[continent]
  if not data then return nil end
  if graphs[continent] then return graphs[continent] end
  local g = { nodes = {}, edges = {}, areas = {}, rough = {}, walls = data.walls or {}, wallRows = {} }
  g.hasWalls = next(g.walls) ~= nil
  for _, r in ipairs(data.rough or {}) do g.rough[#g.rough + 1] = RoughShape(r) end
  local function Add(n, w, way)
    local id = #g.nodes + 1
    g.nodes[id] = { n = n, w = w, way = way }
    g.edges[id] = {}
    return id
  end
  local function Link(a, b, cost)
    table.insert(g.edges[a], { b, cost })
    table.insert(g.edges[b], { a, cost })
  end
  local ends = {}
  for wayIndex, way in ipairs(data.ways or {}) do
    -- (a way made from the terrain, "open", costs what walking off the paths does: it only wins
    -- where the straight line runs into a wall)
    -- (and in rough places what walking there does: 09/12/2026, Moonglade, a way from the terrain
    -- went over the meadow at the price of a yard anywhere, and the roads lost)
    local factor = way[1] == "road" and ROAD or way[1] == "open" and OFF or 1
    local prev, first
    for i = 2, #way - 1, 2 do
      local id = Add(way[i], way[i + 1], wayIndex)
      if prev then
        local a, b = g.nodes[prev], g.nodes[id]
        local len = Dist(a, b)
        Link(prev, id, way[1] == "open" and RoughCost(g.rough, a, b, len) or len * factor)
      end
      first, prev = first or id, id
    end
    if first then
      ends[#ends + 1] = first
      ends[#ends + 1] = prev
    end
  end
  -- Each end of a way joins the nearest point of another way close by (the points kept in squares
  -- of JOIN yards, so only the 9 squares around an end are looked at).
  local cells = {}
  local function Cell(n, w) return math.floor(n / JOIN) .. ":" .. math.floor(w / JOIN) end
  for id, node in ipairs(g.nodes) do
    local key = Cell(node.n, node.w)
    cells[key] = cells[key] or {}
    table.insert(cells[key], id)
  end
  for _, e in ipairs(ends) do
    local node = g.nodes[e]
    local cn, cw = math.floor(node.n / JOIN), math.floor(node.w / JOIN)
    local best, bestD
    for dn = -1, 1 do
      for dw = -1, 1 do
        for _, j in ipairs(cells[(cn + dn) .. ":" .. (cw + dw)] or {}) do
          if g.nodes[j].way ~= node.way then
            local d = Dist(node, g.nodes[j])
            if d < JOIN and (not bestD or d < bestD) then best, bestD = j, d end
          end
        end
      end
    end
    if best then Link(e, best, bestD) end
  end
  -- Walled places: entered only by the ways that cross their edge.
  for _, a in ipairs(data.areas or {}) do
    g.areas[#g.areas + 1] = { n = a.n, w = a.w, r = a.r, cave = a.cave }
  end
  -- The mouths of the walled places' passages: the end outside of a way that crosses the edge
  -- (Booty Bay's tunnel: its mouth on the road). A target outside joins them at any
  -- distance within LINK, and so does a player outside going in: the points nearest to them can be
  -- bits of the terrain's ways cut off at the edge that lead nowhere, and then
  -- nothing joined the passage and the arrow went straight (22/11/2026: from Booty Bay's docks to the
  -- Wild Shore, over the cliffs). Past the mouth, the plan from there goes round the walls as anywhere.
  g.mouths = {}
  for _, area in ipairs(g.areas) do
    if not area.cave then
      for k = 1, #ends, 2 do
        local first, last = ends[k], ends[k + 1]
        local crosses = false
        for id = first, last - 1 do
          if Inside(area, g.nodes[id]) ~= Inside(area, g.nodes[id + 1]) then crosses = true end
        end
        if crosses then
          if not Inside(area, g.nodes[first]) then g.mouths[#g.mouths + 1] = first end
          if not Inside(area, g.nodes[last]) then g.mouths[#g.mouths + 1] = last end
        end
      end
    end
  end
  graphs[continent] = g
  return g
end

-- Whether a straight walk from a to b is allowed: never into, out of or across a walled place.
-- The way in is a traced way (its passage) that crosses its edge: the network's own lines are
-- not checked. (A "gate" you could walk to straight from anywhere outside let the arrow go from
-- the passage's mouth straight over the rocks to the place: Nijel's Point, 13/11/2026.)
local function Allowed(areas, a, b)
  for _, area in ipairs(areas) do
    local inA, inB = Inside(area, a), Inside(area, b)
    if inA ~= inB then return false end
    if not inA and not area.cave and Passes(area, a, b) then return false end
  end
  return true
end

-- The walled place a point is in, or nil.
local function AreaOf(areas, p)
  for _, area in ipairs(areas) do
    if Inside(area, p) then return area end
  end
end

-- The walls from the terrain (data.walls, made from the game's heights): per
-- terrain tile of 533.33 yards (key: row * 64 + col, counted from the continent's north-west
-- corner), 64 rows of 64 cells of 8.33 yards, each row the lengths of its runs (free first, then
-- walled, ...) in base 36. A tile's rows are read the first time a line passes over it, and kept
-- for WALL_TILES_KEPT tiles: then all are let go and read again as needed (they piled up the
-- more of the world you walked, 17/11/2026).
local WALL_TILES_KEPT = 150
local function WallRow(g, key, i)
  local rows = g.wallRows[key]
  if rows == nil then
    g.wallTiles = (g.wallTiles or 0) + 1
    if g.wallTiles > WALL_TILES_KEPT then
      g.wallRows, g.wallTiles = {}, 1
    end
    local text = g.walls[key]
    rows = false
    if text then
      rows = {}
      local index = 0
      for row in (text .. ";"):gmatch("([^;]*);") do
        index = index + 1
        if row ~= "" then
          local ends, at = {}, 0
          for part in row:gmatch("[^,]+") do
            at = at + tonumber(part, 36)
            ends[#ends + 1] = at
          end
          rows[index] = ends
        end
      end
    end
    g.wallRows[key] = rows
  end
  return rows and rows[i]
end

local function Walled(g, n, w)
  local sn, sw = HALF - n, HALF - w
  local tr, tc = math.floor(sn / TILE), math.floor(sw / TILE)
  local ends = WallRow(g, tr * 64 + tc, math.floor((sn - tr * TILE) / WALL_CELL) + 1)
  if not ends then return false end
  local j = math.floor((sw - tc * TILE) / WALL_CELL)
  local walled = false
  for k = 1, #ends do
    if j < ends[k] then return walled end
    walled = not walled
  end
  return false
end

-- Yards of the straight line a-b over the walls (a sample per cell).
local function WallYards(g, a, b, len)
  if not g.hasWalls then return 0 end
  local steps = math.max(1, math.ceil(len / WALL_CELL))
  local count = 0
  for k = 0, steps - 1 do
    local t = (k + 0.5) / steps
    if Walled(g, a.n + (b.n - a.n) * t, a.w + (b.w - a.w) * t) then count = count + 1 end
  end
  return count * len / steps
end

-- The cost of walking straight from a to b off the paths: OFF a yard, and in rough places the
-- highest factor of the shapes there, measured along the whole line (a mountain in the middle
-- of a long line counts, not only its ends and middle), plus WALL a yard over the terrain's
-- walls. `shapes`: the rough shapes near enough.
local function OffCost(g, shapes, a, b)
  local len = Dist(a, b)
  if len == 0 then return 0 end
  return RoughCost(shapes, a, b, len) + WallYards(g, a, b, len) * (WALL - OFF)
end

-- ---- Round the terrain's walls on their own grid ----
-- The network only has ways for the legs between the guides' steps:
-- from anywhere else, the straight line into it or out of it to the target can still go over a
-- mountain (Alterac, 14/11/2026: the Syndicate Documents sit in a horseshoe of cliffs open to the
-- north; coming from Hillsbrad, in the south, the arrow joined the nearest way and went straight
-- over the horseshoe's bottom). When the best plan still crosses a wall, the shortest walk round
-- the walls is searched on their grid of 8.33 yards (A*), in a box round the player and the
-- target, and pulled straight between its corners. It is kept for that target while the player
-- stays on it, so the search runs once, not at every plan.
local GRID_MARGIN = 200 -- yards round the player and the target the search may use
local GRID_SIDE = 240 -- cells: no search in a box longer than this on a side (2,000 yards)
local GRID_POPS = 15000 -- cells taken, at most, before giving up
-- cells taken at a time: the search goes on a slice a frame (ns.FollowPath's driver), so a long
-- one never stops the game for long (all at once took up to 150 ms; 2,500 cells
-- at each answer of the arrow, up to 5 ms: a hitch, 17/11/2026)
local GRID_SLICE = 600
local GRID_KEEP_TABLES = 4000 -- cells taken: after a search this big, new working tables (memory)
local GRID_NEAR = 6 -- cells: a player or a target on a wall starts from the nearest free cell this close
local GRID_KEEP = 40 -- yards: the way found is kept while the player is this close to it
local GRID_RETRY = 50 -- yards: after no way was found, the player walks this far before another search
local GRID_SKIP = 6 -- yards: a line from the player counts as clear when only its first yards are on a wall
local SQRT2 = math.sqrt(2)
-- the search's working tables, kept from one search to the next and emptied
local gridWork = { cost = {}, from = {}, shut = {}, free = {}, heapD = {}, heapV = {}, pn = {}, pw = {}, qn = {}, qw = {} }
-- the last way found: the target it is for, where the search started, its points (the player first)
local gridWay = { n = {}, w = {}, count = 0 }

-- Whether the wall cell R, C (counted from the continent's north-west corner) is walled.
local function CellWalled(g, R, C)
  local tr, tc = math.floor(R / 64), math.floor(C / 64)
  local ends = WallRow(g, tr * 64 + tc, R - tr * 64 + 1)
  if not ends then return false end
  local j, walled = C - tc * 64, false
  for k = 1, #ends do
    if j < ends[k] then return walled end
    walled = not walled
  end
  return false
end

-- Whether the straight line from a to b keeps off the walls (two samples a cell), its first `skip`
-- yards apart.
local function LineFree(g, an, aw, bn, bw, skip)
  local dn, dw = bn - an, bw - aw
  local len = math.sqrt(dn * dn + dw * dw)
  local steps = math.max(1, math.ceil(2 * len / WALL_CELL))
  for k = 0, steps - 1 do
    local t = (k + 0.5) / steps
    if t * len >= (skip or 0) and Walled(g, an + dn * t, aw + dw * t) then return false end
  end
  return true
end

-- Whether the cell r, c of the search's box is free of walls (each cell read once a search).
local function GridFree(g, r, c)
  local W = gridWork
  if r < 0 or c < 0 or r >= W.rows or c >= W.cols then return false end
  local i = r * W.cols + c + 1
  local v = W.free[i]
  if v == nil then
    v = not CellWalled(g, W.R0 + r, W.C0 + c)
    W.free[i] = v
  end
  return v
end

-- The nearest free cell to r, c (it, when free), or nil.
local function GridNear(g, r, c)
  if GridFree(g, r, c) then return r, c end
  for d = 1, GRID_NEAR do
    local best, br, bc
    for dr = -d, d do
      for dc = -d, d do
        if (dr == -d or dr == d or dc == -d or dc == d) and GridFree(g, r + dr, c + dc) then
          local dd = dr * dr + dc * dc
          if not best or dd < best then best, br, bc = dd, r + dr, c + dc end
        end
      end
    end
    if best then return br, bc end
  end
end

-- A new search from start to goal (A* on the walls' grid, in a box round them); false when there
-- can be none (too far, or the player or the target walled in).
local function BeginGrid(g, start, goal)
  local W = gridWork
  W.active = false
  Wipe(W.cost)
  Wipe(W.from)
  Wipe(W.shut)
  Wipe(W.free)
  local sR, sC = math.floor((HALF - start.n) / WALL_CELL), math.floor((HALF - start.w) / WALL_CELL)
  local tR, tC = math.floor((HALF - goal.n) / WALL_CELL), math.floor((HALF - goal.w) / WALL_CELL)
  local m = math.ceil(GRID_MARGIN / WALL_CELL)
  W.R0, W.C0 = math.min(sR, tR) - m, math.min(sC, tC) - m
  W.rows, W.cols = math.max(sR, tR) + m - W.R0 + 1, math.max(sC, tC) + m - W.C0 + 1
  if W.rows > GRID_SIDE or W.cols > GRID_SIDE then return false end
  local sr, sc = GridNear(g, sR - W.R0, sC - W.C0)
  local gr, gc = GridNear(g, tR - W.R0, tC - W.C0)
  if not (sr and gr) then return false end
  -- the player and the target themselves at the ends of the way, unless they stand on a wall
  W.startFree = sr == sR - W.R0 and sc == sC - W.C0
  W.goalFree = gr == tR - W.R0 and gc == tC - W.C0
  W.startN, W.startW, W.goalN, W.goalW = start.n, start.w, goal.n, goal.w
  W.gr, W.gc = gr, gc
  W.startI, W.goalI = sr * W.cols + sc + 1, gr * W.cols + gc + 1
  W.cost[W.startI] = 0
  W.heapD[1], W.heapV[1], W.size = 0, W.startI, 1
  W.pops = 0
  W.active = true
  return true
end

-- The cells' path back from the goal, pulled straight, into gridWay.
local function FinishGrid(g)
  local W, way = gridWork, gridWay
  local from, cols = W.from, W.cols
  -- the cells' middles from the player to the target
  local pn, pw = W.pn, W.pw
  local total = 0
  local i = W.goalI
  while i do
    total = total + 1
    i = from[i]
  end
  i = W.goalI
  for k = total, 1, -1 do
    local r, c = math.floor((i - 1) / cols), (i - 1) % cols
    pn[k], pw[k] = HALF - (W.R0 + r + 0.5) * WALL_CELL, HALF - (W.C0 + c + 0.5) * WALL_CELL
    i = from[i]
  end
  if W.startFree then pn[1], pw[1] = W.startN, W.startW end
  if not W.goalFree then total = total + 1 end
  pn[total], pw[total] = W.goalN, W.goalW
  -- only where it turns (and the ends): checking every cell made it slow (a straight stretch of
  -- 100 cells is 100 lines checked from each corner)
  local qn, qw = W.qn, W.qw
  local corners = 1
  qn[1], qw[1] = pn[1], pw[1]
  for k = 2, total - 1 do
    if math.abs((pn[k] - pn[k - 1]) - (pn[k + 1] - pn[k])) > 0.01
      or math.abs((pw[k] - pw[k - 1]) - (pw[k + 1] - pw[k])) > 0.01 then
      corners = corners + 1
      qn[corners], qw[corners] = pn[k], pw[k]
    end
  end
  corners = corners + 1
  qn[corners], qw[corners] = pn[total], pw[total]
  -- pulled straight: from each corner, as far on as the line stays clear
  way.count = 1
  way.n[1], way.w[1] = qn[1], qw[1]
  local a = 1
  while a < corners do
    local b = a + 1
    while b < corners and LineFree(g, qn[a], qw[a], qn[b + 1], qw[b + 1], a == 1 and GRID_SKIP or 0) do b = b + 1 end
    way.count = way.count + 1
    way.n[way.count], way.w[way.count] = qn[b], qw[b]
    a = b
  end
end

-- The search on, `budget` cells at most: "pending" while it goes on; at its end (or with none
-- going on) "done", with gridWay holding the way found, or marked failed.
local function StepGrid(g, budget)
  local W = gridWork
  if not W.active then return "done" end
  local cost, from, shut, heapD, heapV = W.cost, W.from, W.shut, W.heapD, W.heapV
  local cols, gr, gc, goalI = W.cols, W.gr, W.gc, W.goalI
  local size, pops = W.size, W.pops
  local function H(r, c) -- the octile distance to the goal, in cells
    local dr, dc = math.abs(r - gr), math.abs(c - gc)
    if dr > dc then return dr + (SQRT2 - 1) * dc end
    return dc + (SQRT2 - 1) * dr
  end
  local function Push(d, v)
    size = size + 1
    local i = size
    while i > 1 do
      local p = math.floor(i / 2)
      if heapD[p] <= d then break end
      heapD[i], heapV[i] = heapD[p], heapV[p]
      i = p
    end
    heapD[i], heapV[i] = d, v
  end
  local function Pop()
    local v = heapV[1]
    local lastD, lastV = heapD[size], heapV[size]
    size = size - 1
    if size > 0 then
      local i = 1
      while true do
        local l = 2 * i
        if l > size then break end
        if l + 1 <= size and heapD[l + 1] < heapD[l] then l = l + 1 end
        if heapD[l] >= lastD then break end
        heapD[i], heapV[i] = heapD[l], heapV[l]
        i = l
      end
      heapD[i], heapV[i] = lastD, lastV
    end
    return v
  end
  local found, over, stop = false, false, pops + budget
  while size > 0 and pops < stop do
    local i = Pop()
    if not shut[i] then
      shut[i] = true
      if i == goalI then
        found = true
        break
      end
      pops = pops + 1
      if pops > GRID_POPS then
        over = true
        break
      end
      local r, c = math.floor((i - 1) / cols), (i - 1) % cols
      local base = cost[i]
      for dr = -1, 1 do
        for dc = -1, 1 do
          -- 8 neighbours, never cutting a walled corner
          if (dr ~= 0 or dc ~= 0) and GridFree(g, r + dr, c + dc)
            and (dr == 0 or dc == 0 or (GridFree(g, r + dr, c) and GridFree(g, r, c + dc))) then
            local j = i + dr * cols + dc
            local nd = base + ((dr ~= 0 and dc ~= 0) and SQRT2 or 1)
            if not shut[j] and (not cost[j] or nd < cost[j]) then
              cost[j], from[j] = nd, i
              Push(nd + H(r + dr, c + dc), j)
            end
          end
        end
      end
    end
  end
  W.size, W.pops = size, pops
  -- the slice used up, with cells still to take: on later
  if not (found or over) and size > 0 then return "pending" end
  W.active = false
  local way = gridWay
  way.gn, way.gw, way.sn, way.sw = W.goalN, W.goalW, W.startN, W.startW
  way.failed = not found
  if found then FinishGrid(g) end
  -- After a big search the working tables keep their size (a few MB); new ones instead, and
  -- the old go with the garbage. (The small ones are kept: no garbage at every search.)
  if pops > GRID_KEEP_TABLES then
    W.cost, W.from, W.shut, W.free, W.heapD, W.heapV = {}, {}, {}, {}, {}, {}
  end
  return "done"
end

-- How far p is from the way found (its stretches).
local function OffGridWay(p)
  local way, best = gridWay, math.huge
  for k = 1, way.count - 1 do
    local an, aw, bn, bw = way.n[k], way.w[k], way.n[k + 1], way.w[k + 1]
    local dn, dw = bn - an, bw - aw
    local len2 = dn * dn + dw * dw
    local t = len2 > 0 and math.max(0, math.min(1, ((p.n - an) * dn + (p.w - aw) * dw) / len2)) or 0
    local cn, cw = an + dn * t - p.n, aw + dw * t - p.w
    best = math.min(best, math.sqrt(cn * cn + cw * cw))
  end
  return best
end

local function SameGoal(n, w, goal)
  return n and math.abs(n - goal.n) < 1 and math.abs(w - goal.w) < 1
end

-- The walk round the walls to the goal as a list of points ending at it (the player not in it), or
-- nil (and true while the search goes on): the way found for this target, from its furthest point
-- in plain sight, while the player is still on it; else a new search, a slice at a time (all at
-- once when `sync`: the tools outside the game).
local function GridPoints(g, start, goal, sync)
  local W, way = gridWork, gridWay
  local budget = sync and math.huge or GRID_SLICE
  local fresh = false
  if W.active then
    if not SameGoal(W.goalN, W.goalW, goal) then
      W.active = false -- a search for another target: dropped
    elseif StepGrid(g, budget) == "pending" then
      return nil, true
    else
      fresh = true
    end
  end
  local same = SameGoal(way.gn, way.gw, goal)
  if same and way.failed and (fresh or Dist(start, { n = way.sn, w = way.sw }) < GRID_RETRY) then
    return nil -- nothing found from near here: not again until the player has walked on
  end
  local first
  if same and not way.failed and (fresh or OffGridWay(start) <= GRID_KEEP) then
    for k = way.count, 2, -1 do
      if LineFree(g, start.n, start.w, way.n[k], way.w[k], GRID_SKIP) then
        first = k
        break
      end
    end
    -- (from where its search began, its first point, even with no clear line there: standing in a
    -- house or a cave under a cliff, every plan searched the whole way round again)
    if not first and (fresh or Dist(start, { n = way.sn, w = way.sw }) < REPLAN_MOVE) then first = 2 end
  end
  if not first then
    if not BeginGrid(g, start, goal) then
      way.gn, way.gw, way.sn, way.sw, way.failed = goal.n, goal.w, start.n, start.w, true
      return nil
    end
    if StepGrid(g, budget) == "pending" then return nil, true end
    if way.failed then return nil end
    first = 2
  end
  local points = {}
  for k = first, way.count do points[#points + 1] = { n = way.n[k], w = way.w[k] } end
  return points
end


-- Yards from start along the points.
local function Length(start, points)
  local length, last = 0, start
  for _, p in ipairs(points) do
    length = length + Dist(last, p)
    last = p
  end
  return length
end

-- Whether a plan (nil: straight) crosses a wall: straight, or on its lines into the network and out
-- of it (the network's own ways keep off the walls).
local function OverWalls(g, start, goal, points)
  if not points then return WallYards(g, start, goal, Dist(start, goal)) > 0 end
  local n = #points
  if WallYards(g, start, points[1], Dist(start, points[1])) > 0 then return true end
  return n > 1 and WallYards(g, points[n - 1], points[n], Dist(points[n - 1], points[n])) > 0
end

-- The rough shapes and walled places that can matter for lines from a and b to points within
-- LINK of them.
local function NearShapes(g, a, b)
  local n0, n1 = math.min(a.n, b.n) - LINK, math.max(a.n, b.n) + LINK
  local w0, w1 = math.min(a.w, b.w) - LINK, math.max(a.w, b.w) + LINK
  local shapes, areas = {}, {}
  for _, s in ipairs(g.rough) do
    if s.n1 >= n0 and s.n0 <= n1 and s.w1 >= w0 and s.w0 <= w1 then shapes[#shapes + 1] = s end
  end
  for _, area in ipairs(g.areas) do
    if area.n + area.r >= n0 and area.n - area.r <= n1 and area.w + area.r >= w0 and area.w - area.r <= w1 then
      areas[#areas + 1] = area
    end
  end
  return shapes, areas
end

-- A plan made in the background (ns.FollowPath, 17/11/2026: "a troca da linha da seta... dá uma
-- travadinha", Riverglades): a plan after every few yards walked took up to 6 ms in one frame. Now
-- it goes on a slice at a time, at most SLICE_MS a frame, while the arrow keeps the way it has.
-- Pause() gives the frame back when the slice is used up (only inside that job: the tools outside
-- the game plan all at once).
local SLICE_MS = 1.5 -- ms of planning a frame
local FIRST_MS = 4 -- ms for a new target's first plan (no way yet to show meanwhile)
local inJob, sliceStart, sliceBudget, sliceSteps = false, 0, SLICE_MS, 0
local function Pause()
  if not inJob then return end
  sliceSteps = sliceSteps + 1
  if sliceSteps % 4 ~= 0 then return end
  local now = Api.ProfileMs and Api.ProfileMs()
  if now and now - sliceStart > sliceBudget then coroutine.yield() end
end

-- The cheapest way from the player (start) to the target (goal), as a list of points ending
-- at the goal, or nil when going straight is as good.
-- The planner's working tables, kept from one plan to the next and emptied (a plan a second while
-- walking made about 1 MB of garbage with new ones, 13/11/2026).
local scratch = {
  joinIdx = {}, joinD = {}, -- the nearest points of the network to the player (then to the target)
  startCost = {}, -- the costs from the player to a point
  dist = {}, prev = {}, done = {},
  heapD = {}, heapV = {},
}

-- The JOINS points of the network nearest to p within LINK (every point when `all`), into
-- scratch.joinIdx (nearest first) with their distances; how many.
local function NearestPoints(g, p, all)
  local idx, dd = scratch.joinIdx, scratch.joinD
  local n = 0
  for j = 1, #g.nodes do
    local d = Dist(p, g.nodes[j])
    if all or d < LINK then
      if all then
        n = n + 1
        idx[n], dd[n] = j, d
      elseif n < JOINS or d < dd[n] then
        -- kept sorted, at most JOINS: in from the end
        local at = n < JOINS and n + 1 or n
        while at > 1 and dd[at - 1] > d do
          idx[at], dd[at] = idx[at - 1], dd[at - 1]
          at = at - 1
        end
        idx[at], dd[at] = j, d
        if n < JOINS then n = n + 1 end
      end
    end
  end
  return n
end

-- The target's side, worked out once per target and kept: the costs from the network's points
-- near it to the target (half of each plan, and the same at every plan while you walk to it).
-- The shapes and walled places near the target are the ones that can matter for those lines.
local goalSide = { cost = {} }
local function GoalCosts(g, goal, goalIn)
  local side = goalSide
  if side.ready and side.g == g and side.n == goal.n and side.w == goal.w and side.inArea == goalIn then
    return side.cost
  end
  side.ready = false
  side.g, side.n, side.w, side.inArea = g, goal.n, goal.w, goalIn
  local cost = side.cost
  Wipe(cost)
  local shapes, areas = NearShapes(g, goal, goal)
  local idx = scratch.joinIdx
  for i = 1, NearestPoints(g, goal, goalIn) do
    local j = idx[i]
    local node = g.nodes[j]
    if Allowed(areas, node, goal) then cost[j] = OffCost(g, shapes, node, goal) end
    Pause()
  end
  -- (and the passages' mouths, however many points are nearer)
  if not goalIn then
    for _, j in ipairs(g.mouths) do
      local node = g.nodes[j]
      if cost[j] == nil and Dist(node, goal) < LINK then
        local lineShapes, lineAreas = NearShapes(g, node, goal)
        if Allowed(lineAreas, node, goal) then cost[j] = OffCost(g, lineShapes, node, goal) end
        Pause()
      end
    end
  end
  side.ready = true
  return cost
end

local function Plan(g, start, goal, sync)
  local count = #g.nodes
  local S, G = count + 1, count + 2
  -- The player joins a point of the network "fresh" (FRESH + its id) and must walk along a way from
  -- there before leaving it for the target: a point used only as a stepping stone between two
  -- straight lines (out to it, back to the target) is never a real way round.
  local FRESH = count + 2
  local shapes, areas = NearShapes(g, start, goal)
  local startIn, goalIn = AreaOf(areas, start), AreaOf(areas, goal)
  local straight = Dist(start, goal)
  if not (startIn or goalIn) and straight < SHORT then return nil end
  local direct = Allowed(areas, start, goal) and OffCost(g, shapes, start, goal) or math.huge
  -- The player and the target join the network at its JOINS nearest points within LINK yards
  -- (inside a walled place, at any point of its passage).
  local goalCost = GoalCosts(g, goal, goalIn)
  local startCost = scratch.startCost
  Wipe(startCost)
  local idx = scratch.joinIdx
  for i = 1, NearestPoints(g, start, startIn) do
    local node = g.nodes[idx[i]]
    if Allowed(areas, start, node) then startCost[idx[i]] = OffCost(g, shapes, start, node) end
    Pause()
  end
  -- (and the passages' mouths, for a player outside: see Graph)
  if not startIn then
    for _, j in ipairs(g.mouths) do
      local node = g.nodes[j]
      if startCost[j] == nil and Dist(start, node) < LINK then
        local lineShapes, lineAreas = NearShapes(g, start, node)
        if Allowed(lineAreas, start, node) then startCost[j] = OffCost(g, lineShapes, start, node) end
        Pause()
      end
    end
  end
  -- Dijkstra with a binary heap (two arrays: the costs and the points).
  local dist, prev, done = scratch.dist, scratch.prev, scratch.done
  Wipe(dist)
  Wipe(prev)
  Wipe(done)
  local heapD, heapV, size = scratch.heapD, scratch.heapV, 0
  local function Push(d, v)
    size = size + 1
    local i = size
    while i > 1 do
      local p = math.floor(i / 2)
      if heapD[p] <= d then break end
      heapD[i], heapV[i] = heapD[p], heapV[p]
      i = p
    end
    heapD[i], heapV[i] = d, v
  end
  local function Pop()
    local d, v = heapD[1], heapV[1]
    local lastD, lastV = heapD[size], heapV[size]
    size = size - 1
    if size > 0 then
      local i = 1
      while true do
        local l = 2 * i
        if l > size then break end
        if l + 1 <= size and heapD[l + 1] < heapD[l] then l = l + 1 end
        if heapD[l] >= lastD then break end
        heapD[i], heapV[i] = heapD[l], heapV[l]
        i = l
      end
      heapD[i], heapV[i] = lastD, lastV
    end
    return d, v
  end
  local function Reach(v, nd, from)
    if not dist[v] or nd < dist[v] then
      dist[v], prev[v] = nd, from
      Push(nd, v)
    end
  end
  dist[S] = 0
  Push(0, S)
  local pops = 0
  while size > 0 do
    local d, v = Pop()
    pops = pops + 1
    if pops % 64 == 0 then Pause() end
    if not done[v] then
      done[v] = true
      if v == G then break end
      if v == S then
        if direct < math.huge then Reach(G, direct, S) end
        for j, cost in pairs(startCost) do Reach(FRESH + j, cost, S) end
      elseif v > FRESH then
        -- just joined: on along the way only
        for _, e in ipairs(g.edges[v - FRESH]) do Reach(e[1], d + e[2], v) end
      else
        for _, e in ipairs(g.edges[v]) do Reach(e[1], d + e[2], v) end
        local cost = goalCost[v]
        if cost then Reach(G, d + cost, v) end
      end
    end
  end
  local points
  if dist[G] and dist[G] < direct * 0.98 and prev[G] ~= S then
    points = {}
    local v = G
    local along = 0 -- yards walked on the network's own lines
    while v and v ~= S do
      local node = v == G and goal or (v > FRESH and g.nodes[v - FRESH] or g.nodes[v])
      local before = prev[v]
      if v ~= G and before and before ~= S then
        local other = before > FRESH and g.nodes[before - FRESH] or g.nodes[before]
        along = along + Dist(node, other)
      end
      table.insert(points, 1, { n = node.n, w = node.w })
      v = before
    end
    -- Hardly any way walked: no real way round (two straight lines through a far point), straight.
    if along < MIN_ALONG or (not (startIn or goalIn) and Length(start, points) > MAX_ROUND * straight) then
      points = nil
    end
  end
  -- Still over a wall (straight, or on the straight lines into the network and out of it to the
  -- target): the walk round the walls on their grid, when it costs less.
  -- (While the search goes on, the plan without it, and true: plan again when it ends.)
  if g.hasWalls and not (startIn or goalIn) and OverWalls(g, start, goal, points) then
    local way, pending = GridPoints(g, start, goal, sync)
    if pending then return points, true end
    if way and Length(start, way) <= MAX_ROUND * straight then
      local cost, last = 0, start
      for _, p in ipairs(way) do
        if not Allowed(areas, last, p) then
          cost = math.huge
          break
        end
        cost = cost + OffCost(g, shapes, last, p)
        last = p
      end
      if cost < (points and dist[G] or direct) * 0.98 then return way end
    end
  end
  return points
end

-- Whether the player has passed point a on the way to b: along the stretch a-b, beyond a, and
-- within PASS yards of it.
local function Passed(p, a, b)
  local dn, dw = b.n - a.n, b.w - a.w
  local len2 = dn * dn + dw * dw
  if len2 == 0 then return false end
  local t = ((p.n - a.n) * dn + (p.w - a.w) * dw) / len2
  if t <= 0 or t >= 1 then return false end
  local cn, cw = a.n + dn * t - p.n, a.w + dw * t - p.w
  return cn * cn + cw * cw < PASS * PASS
end

-- The plan being made (a coroutine), for the target `key`, and the frame that moves it on.
local job
local driver = CreateFrame and CreateFrame("Frame")
if driver then driver:Hide() end

local function StartJob(g, start, goal, key)
  job = { key = key, co = coroutine.create(function() return Plan(g, start, goal) end) }
  if driver then driver:Show() end
end

-- The job on, `budget` ms at most; when it ends, its way is the plan (if still for that target).
-- At most one slice a frame (the arrow's answer starts it, the driver goes on in later frames).
local ranAt
local function RunJob(budget)
  local current = job
  if not current then return end
  local now = Api.GetTime()
  if ranAt == now then return end
  ranAt = now
  sliceStart,sliceBudget, sliceSteps = Api.ProfileMs and Api.ProfileMs() or 0, budget, 0
  inJob = true
  local ok, points, pending = coroutine.resume(current.co)
  inJob = false
  if job ~= current then return end
  if not ok then
    job = nil
    if ns.NoteError then ns.NoteError("Paths", points) end
    return
  end
  if coroutine.status(current.co) ~= "dead" then return end
  job = nil
  if plan.key == current.key then
    plan.points, plan.pending = points, pending
    -- (the arrow asks again on its next frame, not up to 0.2 s later)
    if ns.ForgetNavTarget then ns.ForgetNavTarget() end
  end
end

-- Every frame while there is work: the job a slice at a time; then the search round the walls
-- (GRID_SLICE cells a frame), and when it ends, a plan again with the way it found.
if driver then
  driver:SetScript("OnUpdate", function(self)
    if job then
      RunJob(SLICE_MS)
    elseif plan.pending and plan.g then
      if StepGrid(plan.g, GRID_SLICE) == "done" then
        plan.pending = nil
        plan.time = -math.huge -- planned again at the arrow's next answer
        if ns.ForgetNavTarget then ns.ForgetNavTarget() end
      end
    else
      self:Hide()
    end
  end)
end

-- The target as the next point of the way there (same label; it never "arrives"), with the
-- whole way for the maps: final (the real target), path (the points left, in yards on
-- `continent`, ending at the target) and pathRest (yards from that point to the target along
-- the way). The target itself when there is no better way than straight.
function ns.FollowPath(target)
  if not (target and ns.PATHS) or target.sample or target.final then return target end
  if ns.GetSetting and ns.GetSetting("walkPaths") == false then return target end
  if Api.IsOnTaxi() then return target end
  -- Inside a mountain: its own way (Ways.lua), or the gate, over land like any target.
  if ns.FollowWay then
    local point, asIs = ns.FollowWay(target)
    if point and asIs then return point end
    target = point or target
  end
  local mapID = Api.GetPlayerMapID()
  if not mapID then return target end
  local px, py = Api.GetPlayerPosition(mapID)
  if not (px and py) then return target end
  local pn, pw, pc = Api.MapToWorld(mapID, px, py)
  local tn, tw, tc = Api.MapToWorld(target.mapID, target.x, target.y)
  if not (pn and tn) or pc ~= tc then return target end
  local g = Graph(pc)
  if not g then return target end
  local player = { n = pn, w = pw, player = true, indoors = Api.IsIndoors and Api.IsIndoors() or false }
  local key = ("%s:%.4f:%.4f"):format(tostring(target.mapID), target.x, target.y)
  local now = Api.GetTime()
  -- A new plan for a new target, after walking a few yards (a second at least), or now and then
  -- (going in or out of a cave changes the way without moving). A slice now, which is mostly
  -- enough; a longer plan goes on in the next frames, and until it is ready the arrow keeps the
  -- way it has (a new target: straight).
  local since = now - (plan.time or 0)
  local moved = plan.n and Dist(player, plan) or math.huge
  local newTarget = plan.key ~= key
  if newTarget or (since >= REPLAN and moved >= REPLAN_MOVE) or since >= REPLAN_ANYWAY then
    if newTarget or not (job and job.key == key) then
      if newTarget then plan.points, plan.pending = nil, nil end
      plan.key, plan.time, plan.n, plan.w, plan.g = key, now, pn, pw, g
      StartJob(g, player, { n = tn, w = tw }, key)
      ranAt = nil
      RunJob(newTarget and FIRST_MS or SLICE_MS)
    end
  end
  local points = plan.points
  if not points then return target end
  -- Points reached (or passed: the player is along the stretch to the next one, close to it) drop
  -- off. (Not "the next one is nearer": in a cave the way out can lead away from the target.)
  while #points > 1 and (Dist(player, points[1]) < REACH or Passed(player, points[1], points[2])) do
    table.remove(points, 1)
  end
  if #points <= 1 then return target end
  local x, y = Api.WorldToMap(pc, points[1].n, points[1].w, mapID)
  if not x then return target end
  local rest = 0
  for i = 2, #points do rest = rest + Dist(points[i - 1], points[i]) end
  return {
    mapID = mapID, x = x, y = y, label = target.label, arriveAt = 0, action = target.action,
    corpse = target.corpse, final = target, path = points, continent = pc, pathRest = rest,
  }
end

-- The way between two points in yards on a continent, or nil when straight is as good (for
-- checking the paths outside the game).
function ns.PathPlan(continent, startN, startW, goalN, goalW)
  local g = Graph(continent)
  return g and (Plan(g, { n = startN, w = startW }, { n = goalN, w = goalW }, true))
end

-- Yards of a way (from the start, through the points) over the terrain's walls (for the tools
-- outside the game: how much of the arrow's way goes over a mountain).
function ns.PathWallYards(continent, startN, startW, points)
  local g = Graph(continent)
  if not g then return 0 end
  local total, last = 0, { n = startN, w = startW }
  for _, p in ipairs(points) do
    total = total + WallYards(g, last, p, Dist(last, p))
    last = p
  end
  return total
end

-- Yards of the straight line between two points (yards on a continent) over the terrain's walls;
-- 0 where the terrain has none. Travel.lua: a place across a mountain is no short walk (21/11/2026,
-- the Badlands: a vendor 291 yards away in the Burning Steppes, 150 of them over the mountains).
local lineA, lineB = {}, {}
function ns.StraightWallYards(continent, aN, aW, bN, bW)
  local g = Graph(continent)
  if not g then return 0 end
  lineA.n, lineA.w, lineB.n, lineB.w = aN, aW, bN, bW
  return WallYards(g, lineA, lineB, Dist(lineA, lineB))
end
