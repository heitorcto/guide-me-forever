-- guide.me: the auction house's economics (15/11/2026, the player: "imagina que você é um
-- economista... o nível que as pessoas estão agora, ali pelo 40, tem gente já no 50... futuramente
-- a maioria no 60. Que itens que vão comprar?"). Auction.lua and AuctionPanel.lua ask it:
--   who plays now (Population): your guild's members seen in the last 7 days are a sample of the
--     realm (saved, for when the roster hasn't loaded); with fewer than 8, an assumed spread, most
--     from about 38 to 52 and some at 60, as the player described the realm in November 2026;
--   who uses an item (Demand): the crafters whose skill still gets points from a recipe that takes
--     it (Data/Market.lua; a character's skill is about 5 times their level, so Alchemy 200-300 is
--     bought by players from about 40 to 60) and the top recipes made at 60; the quests that ask for
--     it; the levels its gear is worn at or its consumable used at; and the share of the players
--     those levels hold;
--   where its price and supply go (NoteTrend, Trend): one snapshot a day per item (the read's
--     usual price and how many are listed), kept 4 days, the oldest compared with now.
-- No server: everything comes from what this computer sees.

local _, ns = ...
local L, Api = ns.L, ns.Api

local M = {}
ns.Market = M

local SAMPLE_DAYS = 7 -- guild members seen this recently count
local SAMPLE_MIN = 8 -- fewer than this: the assumed spread
local SAMPLE_KEEP = 7 * 86400 -- a saved sample older than this isn't used
local GUESS_MEAN, GUESS_SD, GUESS_TOP = 45, 7, 0.1 -- the assumed spread: around 45, 10% at 60
local SKILL_PER_LEVEL = 5
local GEAR_SPAN = 6 -- a piece of gear is wanted from its level to this many over
local CONSUMABLE_SPAN = 14 -- a consumable, until the next one
local TO_SIXTY = 50 -- gear or a consumable from this level is used up to 60
local TREND_DAYS = 4
local TREND_MIN_AGE = 20 * 3600 -- a snapshot this old at least is compared with now
M.TREND_MIN_AGE = TREND_MIN_AGE

-- Who plays --------------------------------------------------------------------------------------

local pop -- { share = { [level] = share }, n, source = "guild" | "guess", lo, hi (the middle half) }

local function Spread(levels)
  local share, n = {}, #levels
  for l = 1, 60 do share[l] = 0 end
  -- (each one spread over its level and the two next to it: a sample of 30 has gaps)
  for _, level in ipairs(levels) do
    level = math.max(1, math.min(60, level))
    for d = -1, 1 do
      local l = math.max(1, math.min(60, level + d))
      share[l] = share[l] + (d == 0 and 0.5 or 0.25) / n
    end
  end
  return share
end

local function Guess()
  local share, sum = {}, 0
  for l = 1, 60 do
    share[l] = math.exp(-((l - GUESS_MEAN) / GUESS_SD) ^ 2 / 2)
    sum = sum + share[l]
  end
  for l = 1, 60 do share[l] = share[l] / sum * (1 - GUESS_TOP) end
  share[60] = share[60] + GUESS_TOP
  return share
end

-- The level under which `part` of the players are.
local function Quantile(share, part)
  local cum = 0
  for l = 1, 60 do
    cum = cum + share[l]
    if cum >= part then return l end
  end
  return 60
end

local function DB()
  GuideMeAuctionDB = type(GuideMeAuctionDB) == "table" and GuideMeAuctionDB or {}
  return GuideMeAuctionDB
end

function M.Population()
  if pop then return pop end
  local levels = Api.GetGuildLevels(SAMPLE_DAYS)
  local db = DB()
  if levels and #levels >= SAMPLE_MIN then
    db.sample = { at = Api.Now(), levels = table.concat(levels, ",") }
  elseif type(db.sample) == "table" and Api.Now() - (db.sample.at or 0) < SAMPLE_KEEP then
    levels = {}
    for l in tostring(db.sample.levels or ""):gmatch("%d+") do levels[#levels + 1] = tonumber(l) end
  end
  if levels and #levels >= SAMPLE_MIN then
    pop = { share = Spread(levels), n = #levels, source = "guild" }
  else
    pop = { share = Guess(), n = 0, source = "guess" }
  end
  pop.lo, pop.hi = Quantile(pop.share, 0.25), Quantile(pop.share, 0.75)
  return pop
end

-- The roster changed (or a new visit): worked out again when asked.
function M.Forget()
  pop = nil
  M.demand = {}
end
M.demand = {}

-- The share of the players at the levels in `levels` ({ [level] = true }).
local function ShareOf(levels)
  local share, sum = M.Population().share, 0
  for l in pairs(levels) do sum = sum + (share[l] or 0) end
  return math.min(1, sum)
end

-- Who uses an item ---------------------------------------------------------------------------------

local function Add(levels, lo, hi)
  for l = math.max(1, math.floor(lo)), math.min(60, math.ceil(hi)) do levels[l] = true end
end

-- { uses = { text, ... }, share (0 to 1), late (used mostly at 60, when most aren't yet) } or nil
-- when nothing is known (yet: the item's details may still be loading).
function M.Demand(itemID)
  local cached = M.demand[itemID]
  if cached ~= nil then return cached or nil end
  local uses, levels = {}, {}
  local craft = ns.marketCraft and ns.marketCraft[itemID]
  if craft then
    local endgame = craft:sub(-1) == "!"
    for skill, bands in (craft:gsub("!$", "")):gmatch("(%d+):([%d%-,]+)") do
      local name = ns.ProfessionName and ns.ProfessionName(tonumber(skill)) or skill
      for lo, hi in bands:gmatch("(%d+)%-(%d+)") do
        lo, hi = tonumber(lo), math.min(300, tonumber(hi))
        if lo <= 300 then
          uses[#uses + 1] = L.AH_USE_SKILL:format(name, lo, hi)
          Add(levels, lo / SKILL_PER_LEVEL, hi / SKILL_PER_LEVEL)
        end
      end
    end
    if endgame then
      uses[#uses + 1] = L.AH_USE_TOP
      levels[60] = true
    end
  end
  local quest = ns.marketQuest and ns.marketQuest[itemID]
  local letter = (Api.GetPlayerFaction and Api.GetPlayerFaction() == "Horde") and "H" or "A"
  if quest then
    local bands = quest:match(letter .. ":([%d%-,]+)")
    for lo, hi in tostring(bands or ""):gmatch("(%d+)%-(%d+)") do
      uses[#uses + 1] = L.AH_USE_QUEST:format(tonumber(lo), tonumber(hi))
      Add(levels, tonumber(lo), tonumber(hi))
    end
  end
  local required, classID = Api.GetItemUseLevel(itemID, true)
  if required == nil and #uses == 0 then return nil end -- (still loading: asked again later)
  if classID == 2 or classID == 4 then
    if (required or 0) > 1 then
      uses[#uses + 1] = L.AH_USE_GEAR:format(required)
      Add(levels, required, required >= TO_SIXTY and 60 or required + GEAR_SPAN)
    end
  elseif classID == 0 then
    if (required or 0) > 1 then
      uses[#uses + 1] = L.AH_USE_CONSUMABLE:format(required)
      Add(levels, required, required >= TO_SIXTY - 5 and 60 or required + CONSUMABLE_SPAN)
    end
  elseif classID == 1 then
    uses[#uses + 1] = L.AH_USE_BAG
    Add(levels, 1, 60)
  end
  if #uses == 0 then
    M.demand[itemID] = false
    return nil
  end
  local d = { uses = uses, share = ShareOf(levels) }
  -- (used only near 60 while most players aren't there yet: it should be wanted more later)
  local least = 60
  for l in pairs(levels) do if l < least then least = l end end
  d.late = least >= TO_SIXTY and M.Population().hi < 58
  M.demand[itemID] = d
  return d
end

-- Where its price goes -----------------------------------------------------------------------------

-- One snapshot a day: "ts:wall:qty/ts:wall:qty" (the latest read of each day), the last TREND_DAYS.
function M.NoteTrend(h, key, wall, qty, now)
  h.trend = type(h.trend) == "table" and h.trend or {}
  local today = math.floor(now / 86400)
  local kept = {}
  for ts, w, q in tostring(h.trend[key] or ""):gmatch("(%d+):(%d+):(%d+)") do
    ts = tonumber(ts)
    local day = math.floor(ts / 86400)
    if day ~= today and today - day < TREND_DAYS then kept[#kept + 1] = ("%d:%d:%d"):format(ts, w, q) end
  end
  kept[#kept + 1] = ("%d:%d:%d"):format(now, wall, qty)
  h.trend[key] = table.concat(kept, "/")
end

-- The oldest snapshot at least TREND_MIN_AGE old: { wall, qty, ago } or nil.
function M.Trend(h, key, now)
  local s = type(h.trend) == "table" and h.trend[key]
  if not s then return nil end
  for ts, w, q in s:gmatch("(%d+):(%d+):(%d+)") do
    local ago = now - tonumber(ts)
    if ago >= TREND_MIN_AGE then return { wall = tonumber(w), qty = tonumber(q), ago = ago } end
  end
  return nil
end

-- Drops the snapshots of items not read for TREND_DAYS.
function M.PruneTrend(h, now)
  if type(h.trend) ~= "table" then return end
  local old = {}
  for key, s in pairs(h.trend) do
    local last = tonumber(tostring(s):match("(%d+):%d+:%d+$")) or 0
    if now - last > TREND_DAYS * 86400 then old[#old + 1] = key end
  end
  for _, key in ipairs(old) do h.trend[key] = nil end
end
