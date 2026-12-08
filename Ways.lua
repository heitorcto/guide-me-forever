-- GuideMe: ways through the inside of a mountain (Data/Ways.lua). For a target in there, the arrow
-- and the maps go to the nearer gate and then from point to point of the way, instead of over the
-- mountain. The way you are on and the point you are at are kept for the character: a /reload
-- half way doesn't send you back to the gate.

local _, ns = ...
local Api = ns.Api

local GOAL_YARDS = 40 -- a target this near a way's end is what the way leads to
local NEAR_YARDS = 750 -- from farther than this, the trip there comes first
local ON_WAY = 25 -- yards: this near a stretch, you are on the way
local LOST = 60 -- yards: this far from the stretch you were on, you left it
local REACH = 7 -- yards: a point passed
local AHEAD = 1 -- points: how far on a corner can be cut (the way winds over itself)
local PAST_BOOK = 3 -- points past a book to take: you went on without it
local THERE = 30 -- yards from the target: straight to it

local function Dist(n1, w1, n2, w2) return math.sqrt((n1 - n2) ^ 2 + (w1 - w2) ^ 2) end

-- How far a point is from the stretch a-b, and how far along it (0 to 1).
local function ToStretch(n, w, an, aw, bn, bw)
  local dn, dw = bn - an, bw - aw
  local len2 = dn * dn + dw * dw
  local t = len2 > 0 and math.max(0, math.min(1, ((n - an) * dn + (w - aw) * dw) / len2)) or 0
  return Dist(n, w, an + dn * t, aw + dw * t), t
end

-- The ways to a place (yards), or nil.
local function WaysTo(n, w, continent)
  for i, entry in ipairs(ns.WAYS or {}) do
    if entry.continent == continent and Dist(n, w, entry.goal[1], entry.goal[2]) <= GOAL_YARDS then return entry, i end
  end
end

local function PlayerYards()
  local mapID = Api.GetPlayerMapID()
  if not mapID then return nil end
  local x, y = Api.GetPlayerPosition(mapID)
  if not (x and y) then return nil end
  return Api.MapToWorld(mapID, x, y)
end

-- What to do on the stretch you are on, for the window ("Get on the chain..."), or nil.
local said, saidAt
function ns.WayText()
  if said and Api.GetTime() - saidAt < 2 then return said end
end
local function Say(text)
  local changed = text ~= ns.WayText()
  said, saidAt = text, Api.GetTime()
  if changed and ns.UpdateWindow then ns.UpdateWindow() end
end

-- A book on the way, still to take (one of the library's).
local function WantsBook(book)
  return book ~= nil and Api.GetPlayerFaction() == book.faction and not Api.IsQuestCompleted(book.quest)
    and Api.GetItemCountAll(book.item) == 0
end

-- Whether a place (a map and 0 to 1 on it) is at the end of a way you are near enough to follow:
-- no trip to its zone then (the gates are in two zones).
function ns.NearWayTo(mapID, x, y)
  local pn, pw, pc = PlayerYards()
  local tn, tw, tc = Api.MapToWorld(mapID, x, y)
  if not (pn and tn) or pc ~= tc or not WaysTo(tn, tw, tc) then return false end
  return Dist(pn, pw, tn, tw) <= NEAR_YARDS
end

-- A target at the end of a way, as the arrow's next point. Second value true: follow it as it is
-- (with the rest of the way for the maps); false: the gate, reached over land. Nil: no way to it.
function ns.FollowWay(target)
  if not ns.WAYS then return nil end
  local tn, tw, tc = Api.MapToWorld(target.mapID, target.x, target.y)
  local entry, id
  if tn then entry, id = WaysTo(tn, tw, tc) end
  if not entry then return nil end
  local pn, pw, pc = PlayerYards()
  if not pn or pc ~= tc then return nil end
  local toTarget = Dist(pn, pw, tn, tw)
  if toTarget > NEAR_YARDS then return nil end

  local char = ns.charDB or {}
  local at = char.wayAt
  if at and (at.id ~= id or not entry.ways[at.way]) then at = nil end
  -- Left the way (out of the mountain, a fall): looked for again.
  if at then
    local way = entry.ways[at.way]
    at.n = math.max(2, math.min(at.n, #way / 2))
    local best = math.huge
    for k = math.max(2, at.n - 1), math.min(#way / 2, at.n + AHEAD) do
      best = math.min(best, (ToStretch(pn, pw, way[2 * k - 3], way[2 * k - 2], way[2 * k - 1], way[2 * k])))
    end
    if best > LOST then at = nil end
  end
  if not at then
    -- The stretch you are on (the first one, where the way winds over itself)...
    local best = ON_WAY
    for wayIndex, way in ipairs(entry.ways) do
      for k = 2, #way / 2 do
        local d = ToStretch(pn, pw, way[2 * k - 3], way[2 * k - 2], way[2 * k - 1], way[2 * k])
        if d < best - 5 or (not at and d < best) then at, best = { id = id, way = wayIndex, n = k }, d end
      end
    end
    char.wayAt = at
  end
  if not at then
    -- ...or the nearer gate.
    local gate, best
    for _, way in ipairs(entry.ways) do
      local d = Dist(pn, pw, way[1], way[2])
      if not best or d < best then gate, best = way, d end
    end
    local x, y = Api.WorldToMap(tc, gate[1], gate[2], entry.map)
    if not x then return nil end
    Say(ns.L.WAY_ENTER)
    return { mapID = entry.map, x = x, y = y, label = target.label, arriveAt = -1, action = target.action,
      focusStep = target.focusStep }, false
  end

  local way = entry.ways[at.way]
  local last = #way / 2
  -- The book: the arrow stays on it until it is in your bags, or you are well past it.
  local book = at.n == way.bookAt and WantsBook(entry.book)
  for k = math.min(last, at.n + (book and PAST_BOOK or AHEAD)), at.n + (book and PAST_BOOK or 0), -1 do
    local n, w = way[2 * k - 1], way[2 * k]
    local passed = Dist(pn, pw, n, w) <= REACH
    if not passed and k < last then
      local d, t = ToStretch(pn, pw, n, w, way[2 * k + 1], way[2 * k + 2])
      passed = d <= REACH and t > 0
    end
    if passed then
      at.n = math.min(last, k + 1)
      break
    end
  end
  if at.n >= last and toTarget <= THERE then return target, true end
  local text = ns.L["WAY_" .. way.says[#way.says][2]]
  if at.n == way.bookAt and WantsBook(entry.book) then
    text = ns.L.WAY_BOOK
  else
    for _, stretch in ipairs(way.says) do
      if at.n <= stretch[1] then
        text = ns.L["WAY_" .. stretch[2]]
        break
      end
    end
  end
  Say(text)

  local points, rest = {}, 0
  for k = at.n, last do points[#points + 1] = { n = way[2 * k - 1], w = way[2 * k] } end
  for i = 2, #points do rest = rest + Dist(points[i - 1].n, points[i - 1].w, points[i].n, points[i].w) end
  local x, y = Api.WorldToMap(tc, points[1].n, points[1].w, entry.map)
  if not x then return nil end
  return { mapID = entry.map, x = x, y = y, label = text, arriveAt = -1, action = target.action,
    final = target, path = points, continent = tc, pathRest = rest }, true
end
