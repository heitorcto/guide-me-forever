-- guide.me: flips at the auction house (15/11/2026, the player's idea: stay a few minutes with the
-- auction house open, "a gente vai lendo e identificando: isso dá flip, isso não dá", with what is
-- happening there now, not what millions of players did).
--
-- When the auction house opens, guide.me reads all of it (the game lets addons read it whole once
-- every 15 minutes: some 40 s for 175,000 auctions) and, for each item, looks for a few cheap units
-- under the "wall", the price most of it is listed at. While you stay, it searches the best ones
-- every 30 s and sees, auction by auction, what sells and at what price. Each item gets a verdict:
--   No risk       listed for less than a vendor pays: buy it, sell it to any vendor;
--   Worth it      the cheap ones pay the house's cut and more, and the wall was seen selling;
--   Gamble        the same, but the wall wasn't seen selling yet (it may be people who don't know
--                 the price: nobody buys at the wall);
--   Not worth it  only a few listed, the discount doesn't pay the house's cut, or a lot of it is
--                 cheap (the price is falling). A few are shown, to teach.
-- Buying is always a click of yours (the game requires it): the panel's button, or a key or the
-- mouse wheel bound to it (Key Bindings > AddOns). What you buy goes in a notebook with the price to
-- break even and, once it sells (the sale notice in the mailbox), the profit.
--
-- What sold: comparing two full reads (an auction gone before its time could run out was bought or
-- cancelled; the game names no seller but you, so cancelled and bought look alike), and, while you
-- stay, the searches (an auction whose quantity went down was bought, for sure). A commodity is
-- always bought cheapest first: what went at a price while cheaper ones stayed was cancelled (a
-- seller undercutting), not bought, and doesn't count (15/11/2026, the player, looking at thousands
-- of light leathers listed under the price to resell at: "olha o tanto que tem na frente").
-- Everything stays on this computer (GuideMeAuctionDB): the last full read of each house, to compare
-- with the next one (about 1 MB), a few numbers per item seen selling, and the notebook.
-- AuctionPanel.lua draws it.

local _, ns = ...
local L, Api = ns.L, ns.Api

local A = {}
ns.Auction = A

local SCAN_EVERY = 15 * 60 + 5 -- the game's full read, at most once every 15 minutes
local SCAN_WAIT = 2 -- after the house opens: another addon may ask first
local SCAN_TIMEOUT = 60 -- no auction arrived: the game's 15 minutes weren't over
-- The read arrives without a word: the number of auctions grows for up to a minute or more, and the
-- game's "ready" comes at the end (also one at once, in the same frame as the request, from wiping
-- the old list). It is read once the number stops growing: after the game's "ready", for
-- SETTLE seconds; without it, for SETTLE_QUIET seconds.
local SETTLE = 1
local SETTLE_QUIET = 8
local hookedReplicate -- whether requests for the full read are seen (Api.HookAuctionReplicate)
local SCAN_KEEP = 24 * 3600 -- an older read isn't shown while waiting for a new one
-- The long work (the full read, the comparison with the last one, the analysis of thousands of
-- items, the saved text) runs a few milliseconds a frame (15/11/2026, in the game: 2,000 auctions a
-- frame and the analysis at once froze it).
local SLICE_MS = 4
local SLICE_STEPS = 5000 -- steps a frame at most (and without a precise clock)
local ANALYZE_EVERY = 5 -- seconds: again while vendor prices keep arriving
local WATCH_EVERY = 30 -- a round of searches
local WATCH_MAX = 12 -- items searched each round (24 a minute; the house takes 100)
local WATCH_SPACING = 0.6 -- between two searches of a round
local QUIET = 15 -- after a search of yours, the watch waits
local VISIT_GOAL = 5 * 60 -- "stay about 5 minutes"
local WALL_SHARE = 0.25 -- the wall: the price where a quarter of what is listed is reached
local MAX_CHEAP_SHARE = 0.15 -- more than this cheap: the price is falling
local MIN_MARGIN = 0.10 -- profit over what you pay
local MIN_PROFIT = 500 -- 5 silver
-- Selling to a vendor: any profit at all (15/11/2026, the player: "mesmo que seja pouco silver, se
-- você fizer várias vezes, é para dar certo"; with 50 copper a purchase, the vendor tab was empty).
local MIN_VENDOR_PROFIT = 1
local MIN_PER_CLICK = 50 -- copper of profit for each purchase at the house (gear: one purchase per auction)
local TEACH_DISCOUNT = 0.25 -- "not worth it" rows shown: at least this far under the wall
local THIN = 4 -- fewer auctions than this: their price says little
-- "Sells" takes this many sold at the price you would sell at or more (15/11/2026, the player:
-- "vendeu 1 a 14, foda-se... vendeu 5 a 14? Então realmente estão sendo comprados"; and later "isso
-- foi vendido por 50 de cobre? Quantas vezes foi vendido por 50 de cobre?"). Only those count: the
-- cheap ones that went may be what you bought yourself, and one sold a copper under your price says
-- nothing about yours. Until then a sale counted from 90% of that price.
local MIN_SOLD = 3
-- What sold, by price, kept per item: at most this many prices (the closest two are joined into the
-- cheaper one, so "this many at X or more" never says more than was seen), only from this share of
-- the price you would sell at (the cheap ones would push out the ones that matter).
local HIST_MAX = 8
local HIST_FLOOR = 0.8
-- The price to resell a commodity at (15/11/2026, the player: a resale price with thousands listed
-- cheaper "na frente"): the dearest one where what is listed cheaper, yours included, goes in
-- SELL_HOURS at the pace it was seen being bought (half the shortest auction you can post, 24 h:
-- others list cheaper meanwhile). The pace counts once the item was watched RATE_MIN_SECS.
local SELL_HOURS = 12
local RATE_MIN_SECS = 30 * 60
local RATE_ZERO_SECS = 2 * 3600
A.SELL_HOURS = SELL_HOURS
local EVIDENCE_DAYS = 3
local HALF_LIFE = 3 * 86400 -- what was seen selling counts half after 3 days
local KEEP_DAYS = 14
local NOTICE_MATCH = 120 -- seconds: the same sale notice seen again
-- The least time an auction still had in each band (0 short, 1 medium, 2 long, 3 very long): one
-- gone sooner than this was bought or cancelled, it didn't run out. (Classic's are 30 min, 2 h, 8 h
-- and 24 h; the newer house's 30 min, 2 h, 12 h and 48 h: the lower ones.)
local BAND_MIN = { [0] = 0, [1] = 30 * 60, [2] = 2 * 3600, [3] = 8 * 3600 }

-- Long work in slices ----------------------------------------------------------------------------------
-- Each job is a coroutine resumed once a frame; Pause() inside it gives the frame back when its
-- few milliseconds are over. Outside a job, Pause() does nothing. Never inside a pcall: the game's
-- Lua (5.1) can't pause a coroutine there ("attempt to yield across metamethod/C-call boundary";
-- 15/11/2026, the analysis after the read failed so in the game). A job's error goes to its
-- `failed` and to GuideMeDB.errors.

local jobs = {}
local sliceStart, sliceSteps = 0, 0
local runner = CreateFrame("Frame")
runner:Hide()

local function InJob()
  local co, main = coroutine.running()
  return co ~= nil and not main
end

-- True when it paused (the job then checks that what it works on is still there).
local function Pause()
  sliceSteps = sliceSteps + 1
  if sliceSteps % 25 ~= 0 or not InJob() then return false end
  local now = Api.ProfileMs()
  if sliceSteps >= SLICE_STEPS or (now and now - sliceStart > SLICE_MS) then
    coroutine.yield()
    return true
  end
  return false
end

-- Whether long work is going on (the panel says it is loading, not that there is nothing).
function A.Working()
  return #jobs > 0
end

local function RunJob(name, fn, failed)
  for _, job in ipairs(jobs) do
    if job.name == name and not job.started then return end
  end
  jobs[#jobs + 1] = { name = name, co = coroutine.create(fn), failed = failed }
  runner:Show()
end

runner:SetScript("OnUpdate", function()
  local job = jobs[1]
  if not job then
    runner:Hide()
    return
  end
  job.started = true
  sliceStart, sliceSteps = Api.ProfileMs() or 0, 0
  local ok, err = coroutine.resume(job.co)
  if not ok then
    table.remove(jobs, 1)
    if ns.NoteError then ns.NoteError("Auction", err) end
    if job.failed then job.failed(err) end
  elseif coroutine.status(job.co) == "dead" then
    table.remove(jobs, 1)
  end
end)

local function Contains(list, value)
  for _, v in ipairs(list) do if v == value then return true end end
  return false
end

A.SHOWN = 8
A.VISIT_GOAL = VISIT_GOAL
A.MIN_MARGIN = MIN_MARGIN

local st = {
  open = false, house = nil, cut = 0.05,
  phase = "idle", -- waiting (for the full read), reading, ready, noscan
  progress = 0,
  scan = nil, -- { ts, auctions, items, levels = { [key] = { [price*4+band] = units } }, counts = { [key] = auctions }, dirty }
  list = {}, byKey = {},
  watch = {}, watchStart = nil, watchGen = 0,
  live = {}, -- [itemID] = { at, commodity, list, byID }
  seen = {}, -- [key] = { hist = { [price] = units }, secs }: sold while you watched (this visit)
  quietUntil = 0,
  selected = nil, buy = nil,
  lastRead = -1000,
}
A.state = st

-- Saved data --------------------------------------------------------------------------------------

local function DB()
  GuideMeAuctionDB = type(GuideMeAuctionDB) == "table" and GuideMeAuctionDB or {}
  local db = GuideMeAuctionDB
  db.houses = db.houses or {}
  db.ledger = db.ledger or {}
  local led = db.ledger
  led.open, led.closed, led.notices, led.posts = led.open or {}, led.closed or {}, led.notices or {}, led.posts or {}
  led.flips, led.profit = led.flips or 0, led.profit or 0
  return db
end

local function House()
  local db = DB()
  local h = db.houses[st.house or "?"]
  if not h then
    h = { items = {} }
    db.houses[st.house or "?"] = h
  end
  h.items = h.items or {}
  return h
end

-- Item keys: the item, and for gear its random suffix ("of the Monkey" and "of the Whale" share the
-- item but not the price).

local classes = {}
local function IsGear(itemID)
  local c = classes[itemID]
  if c == nil then
    c = Api.GetItemClassInstant(itemID) or false
    classes[itemID] = c
  end
  return c == 2 or c == 4
end

local function SuffixOf(link)
  if type(link) ~= "string" then return 0 end
  local s = link:match("item:%-?%d+:[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:([^:|]*)")
  return tonumber(s) or 0
end

local function KeyOf(itemID, link)
  local suffix = SuffixOf(link)
  if suffix ~= 0 then return itemID .. ":" .. suffix end
  return tostring(itemID)
end
A.KeyOf = KeyOf

local function ItemOfKey(key)
  return tonumber(key:match("^(%d+)"))
end
A.ItemOfKey = ItemOfKey

-- The read, kept as text: "key=auctions|price*4+band.units,...;..." in base 36.
local DIGITS = "0123456789abcdefghijklmnopqrstuvwxyz"
local function B36(n)
  n = math.floor(n)
  if n <= 0 then return "0" end
  local out = {}
  while n > 0 do
    local d = n % 36
    out[#out + 1] = DIGITS:sub(d + 1, d + 1)
    n = math.floor(n / 36)
  end
  return string.reverse(table.concat(out))
end

local function Encode(levels, counts)
  local parts = {}
  for key, lv in pairs(levels) do
    local sub = {}
    for pk, u in pairs(lv) do sub[#sub + 1] = B36(pk) .. "." .. B36(u) end
    parts[#parts + 1] = key .. "=" .. B36(counts[key] or 0) .. "|" .. table.concat(sub, ",")
    Pause()
  end
  return table.concat(parts, ";")
end

local function Decode(data)
  local levels, counts = {}, {}
  local items, auctions = 0, 0
  for key, n, body in tostring(data or ""):gmatch("([^;=]+)=(%w+)|([^;]*)") do
    local lv = {}
    for pk, u in body:gmatch("(%w+)%.(%w+)") do lv[tonumber(pk, 36)] = tonumber(u, 36) end
    levels[key] = lv
    counts[key] = tonumber(n, 36) or 0
    items = items + 1
    auctions = auctions + counts[key]
    Pause()
  end
  return levels, counts, items, auctions
end

-- Units sold at `price` or more, in a { [price] = units }.
local function SoldFrom(hist, price)
  local n = 0
  for p, u in pairs(hist or {}) do
    if p >= price then n = n + u end
  end
  return n
end
A.SoldFrom = SoldFrom

-- At most HIST_MAX prices: the two closest are joined into the cheaper one.
local function CapHist(hist)
  local P = {}
  for p, u in pairs(hist) do
    if u >= 0.05 then P[#P + 1] = p else hist[p] = nil end
  end
  if #P <= HIST_MAX then return end
  table.sort(P)
  while #P > HIST_MAX do
    local best, at = math.huge, 2
    for i = 2, #P do
      local r = P[i] / math.max(1, P[i - 1])
      if r < best then best, at = r, i end
    end
    hist[P[at - 1]] = hist[P[at - 1]] + hist[P[at]]
    hist[P[at]] = nil
    table.remove(P, at)
  end
end

-- What was seen selling, per item: "sold,observed,top,last,updated,h<price>:<units>/..." (units
-- bought, seconds watched, the dearest price bought at, when the last one was, when the numbers were
-- last updated, and the units bought at each price). Units and seconds count half after HALF_LIFE.
-- The ones saved before 15/11/2026 (with "near" and no prices) counted sales a little under your
-- price and, in a commodity, cancelled ones: they are dropped.
local function Summary(h, key, now)
  local s = h.items[key]
  if type(s) ~= "string" then return nil end
  local sold, seen, top, last, upd, hs = s:match("^([%d%.]+),([%d%.]+),(%d+),(%d+),(%d+),h(.*)$")
  if not sold then return nil end
  local f = 0.5 ^ (math.max(0, now - tonumber(upd)) / HALF_LIFE)
  local hist = {}
  for p, u in hs:gmatch("(%d+):([%d%.]+)") do hist[tonumber(p)] = tonumber(u) * f end
  return { sold = tonumber(sold) * f, seen = tonumber(seen) * f, top = tonumber(top), last = tonumber(last), hist = hist,
    upd = tonumber(upd) }
end

-- `bought`: { [price] = units } bought (not cancelled, as far as can be told); `floor`: the cheapest
-- price kept by price (HIST_FLOOR of the price you would sell at); `create`: noted even with nothing
-- bought (an item that could be flipped: its quiet hours count for its pace).
local function NoteSales(h, key, bought, observed, now, when, floor, create)
  local sold, top = 0, 0
  for p, u in pairs(bought) do
    sold = sold + u
    if p > top then top = p end
  end
  local s = Summary(h, key, now)
  if not s and sold <= 0 and not create then return end
  s = s or { sold = 0, seen = 0, top = 0, last = 0, hist = {} }
  -- (nothing bought in EVIDENCE_DAYS: the old prices say nothing about now)
  if now - s.last > EVIDENCE_DAYS * 86400 then s.top, s.hist = 0, {} end
  s.sold, s.seen = s.sold + sold, s.seen + observed
  if sold > 0 then
    s.last = math.floor(when or now)
    if top > s.top then s.top = top end
    for p, u in pairs(bought) do
      if p >= (floor or 0) then s.hist[p] = (s.hist[p] or 0) + u end
    end
    CapHist(s.hist)
  end
  local parts = {}
  for p, u in pairs(s.hist) do
    if u >= 0.05 then parts[#parts + 1] = ("%d:%.1f"):format(p, u) end
  end
  table.sort(parts)
  h.items[key] = ("%.1f,%d,%d,%d,%d,h%s"):format(s.sold, s.seen, s.top, s.last, now, table.concat(parts, "/"))
end

local function PruneSummaries(h, now)
  -- (the keys first: a search's answer may add one while this pauses)
  local keys = {}
  for key in pairs(h.items) do keys[#keys + 1] = key end
  for _, key in ipairs(keys) do
    local s = Summary(h, key, now)
    if not s or now - math.max(s.last, s.upd or 0) > KEEP_DAYS * 86400 then h.items[key] = nil end
    Pause()
  end
end

-- Notifying the panel -------------------------------------------------------------------------------

local changedSoon = false
function A.Changed()
  if changedSoon then return end
  changedSoon = true
  Api.After(0.1, function()
    changedSoon = false
    if ns.UpdateAuctionPanel then ns.UpdateAuctionPanel() end
  end)
end

-- The analysis ----------------------------------------------------------------------------------------

-- Units by price, cheapest first, from a read's levels ({ [price*4+band] = units }).
local function Levels(lv)
  local byPrice = {}
  for pk, u in pairs(lv) do
    local p = math.floor(pk / 4)
    byPrice[p] = (byPrice[p] or 0) + u
  end
  local P = {}
  for p in pairs(byPrice) do P[#P + 1] = p end
  table.sort(P)
  local U, Q = {}, 0
  for i, p in ipairs(P) do
    U[i] = byPrice[p]
    Q = Q + U[i]
  end
  return P, U, Q
end

-- The wall: where a quarter of what is listed is reached. Its index, or nil when that is the
-- cheapest price (nothing under it to flip).
local function WallIndex(U, Q)
  local cum, need = 0, WALL_SHARE * Q
  for i = 1, #U do
    cum = cum + U[i]
    if cum >= need then return i > 1 and i or nil end
  end
  return nil
end

-- Whether a key is bought by the unit, cheapest first (a commodity), and not auction by auction.
local function Commodity(key)
  if key:find(":") then return false end
  local itemID = ItemOfKey(key)
  local live = itemID and st.live[itemID]
  if live and live.commodity ~= nil then return live.commodity end
  return not IsGear(itemID)
end
A.IsCommodityKey = Commodity

-- Whether it was seen selling at the price you would sell at or more, MIN_SOLD or more: { units (at
-- that price or more), secs (the time it was watched for them), now (while you watched) | ago (the
-- last sale) }. Else nil, and how many did when some did (a gamble still).
local function Evidence(key, sellAt, h, now)
  local live = st.seen[key]
  local liveUnits = live and math.floor(SoldFrom(live.hist, sellAt) + 0.5) or 0
  if liveUnits >= MIN_SOLD then
    return { units = liveUnits, secs = live.secs, now = true }
  end
  local s = Summary(h, key, now)
  local recent = s and now - s.last <= EVIDENCE_DAYS * 86400
  local saved = recent and math.floor(SoldFrom(s.hist, sellAt) + 0.5) or 0
  if saved >= MIN_SOLD then
    return { units = saved, secs = s.seen, ago = now - s.last }
  end
  local few = math.max(liveUnits, saved)
  return nil, few > 0 and few or nil
end

-- How many are bought an hour (all prices: a commodity is bought cheapest first, so this is how fast
-- the cheap end of the list goes), once it was watched RATE_MIN_SECS; and for how long it was.
local function SellRate(key, h, now)
  local s = Summary(h, key, now)
  if not (s and s.seen >= RATE_MIN_SECS) then return nil end
  -- (nothing seen bought: only after RATE_ZERO_SECS, since what is counted is what can be proven, and
  -- a seller listing again at a cheaper price hides a sale)
  if s.sold < 0.5 and s.seen < RATE_ZERO_SECS then return nil end
  return s.sold / s.seen * 3600, s.seen
end
A.SellRate = SellRate

-- Where an item's usual price and supply went (Market.lua): { wall, qty, ago } of an older day, or nil.
function A.TrendOf(key)
  return ns.Market.Trend(House(), key, Api.Now())
end
A.MIN_SOLD = MIN_SOLD

-- What a vendor pays, kept once known (asked quietly: thousands of items load here, and only this
-- file waits for them).
local sellPrices = {}
local function SellPrice(itemID)
  local price = sellPrices[itemID]
  if price == nil then
    price = Api.GetItemSellPrice(itemID, true)
    sellPrices[itemID] = price
  end
  return price
end

-- One item: a row for the list, or nil when there is nothing to say.
local function AnalyzeKey(key, P, U, Q, auctions, h, now)
  local m = #P
  if m == 0 then return nil end
  local itemID = ItemOfKey(key)
  local row = { key = key, itemID = itemID, depth = Q, auctions = auctions, low = P[1],
    link = st.scan and st.scan.links and st.scan.links[key] or nil }
  -- Under what a vendor pays: no risk.
  local sell = SellPrice(itemID)
  if sell and sell > 0 and P[1] < sell then
    local n, cost, top = 0, 0, 0
    for i = 1, m do
      if P[i] >= sell then break end
      n, cost, top = n + U[i], cost + P[i] * U[i], P[i]
    end
    local profit = n * sell - cost
    if profit >= MIN_VENDOR_PROFIT then
      row.class, row.units, row.cost, row.profit, row.vendor, row.max, row.limit = "vendor", n, cost, profit, sell, top, sell - 1
      return row
    end
  end
  if m < 2 then return nil end
  -- Only a few listed: their price says little.
  if auctions < THIN then
    if P[1] <= P[2] * (1 - TEACH_DISCOUNT) then
      row.class, row.reason, row.wall = "no", "thin", P[2]
      return row
    end
    return nil
  end
  local w = WallIndex(U, Q)
  if not w then return nil end
  local wall = P[w]
  local discount = 1 - P[1] / wall
  -- A commodity: the dearest price that sells yours within SELL_HOURS at the pace it was seen being
  -- bought (everything listed cheaper goes first, yours with it); without a pace yet, just under the
  -- usual price, as before.
  local at = w
  if Commodity(key) then
    local rate, watched = SellRate(key, h, now)
    if rate then
      row.rate, row.watched = rate, watched
      local under, hoursAt = 0, {}
      for i = 1, w - 1 do
        under = under + U[i]
        hoursAt[i + 1] = rate > 0 and under / rate or math.huge -- (to sell all under P[i + 1])
      end
      row.hoursWall = hoursAt[w]
      at = nil
      for i = w, 2, -1 do
        if hoursAt[i] <= SELL_HOURS then
          at = i
          break
        end
      end
      if not at then
        if discount < TEACH_DISCOUNT then return nil end
        row.class, row.reason, row.wall, row.sellAt, row.hours = "no", "slow", wall, wall - 1, hoursAt[w]
        row.underWall = under
        return row
      end
      row.hours = hoursAt[at]
    end
  end
  local sellAt = P[at] - 1
  local net = math.floor(sellAt * (1 - st.cut))
  local limit = math.floor(net / (1 + MIN_MARGIN))
  row.wall, row.sellAt, row.net, row.limit = wall, sellAt, net, limit
  local n, cost, top = 0, 0, 0
  for i = 1, w - 1 do
    if P[i] <= limit then n, cost, top = n + U[i], cost + P[i] * U[i], P[i] end
  end
  if n == 0 then
    if discount >= TEACH_DISCOUNT then
      row.class, row.reason = "no", "cut"
      return row
    end
    return nil
  end
  row.units, row.cost, row.max = n, cost, top
  -- (what is listed under the price you would sell at, besides the cheap ones you would buy: it all
  -- goes before yours)
  local under = 0
  for i = 1, at - 1 do under = under + U[i] end
  row.front = math.max(0, under - n)
  row.profit = n * net - cost
  row.margin = cost > 0 and row.profit / cost or 0
  if n / Q > MAX_CHEAP_SHARE then
    row.class, row.reason = "no", "falling"
    return row
  end
  if row.profit < MIN_PROFIT then
    if discount >= TEACH_DISCOUNT then
      row.class, row.reason = "no", "small"
      return row
    end
    return nil
  end
  row.evidence, row.few = Evidence(key, sellAt, h, now)
  row.class = row.evidence and "flip" or "bet"
  return row
end

-- Profit for each purchase: gear is bought auction by auction (a click each), the rest by the unit
-- (two clicks for all of it). 15/11/2026, in the game: the list was all "no risk" rows like 56
-- swords for 4 silver in all, a click each, and the flips at the house itself came after them.
local function PerClick(row)
  -- (what the item's search said, when there was one: a commodity, or one auction a click; else gear
  -- is bought by the auction, the rest by the unit)
  local live = st.live[row.itemID]
  local byAuction
  if live and live.commodity ~= nil then byAuction = not live.commodity else byAuction = IsGear(row.itemID) end
  local clicks = byAuction and math.max(1, row.units or 1) or 2
  return (row.profit or 0) / clicks
end
A.PerClick = PerClick

-- The list's order (15/11/2026, the player: "ranquear as que mais saíram"; a gamble with a big
-- profit came first and said nothing, and 213 sold near the price is the best candidate): at the
-- house, what was seen selling near the price you would sell at, the most sold first; then the
-- gambles, the ones that sold 1 or 2 first; the "not worth it" ones at the end. Ties, and the
-- vendor tab (nothing to prove there): what pays most for each click.
local RANK = { vendor = 1, flip = 1, bet = 2, no = 3 }

local function Sold(row)
  if row.evidence then return row.evidence.units end
  return row.few or 0
end

local function Better(a, b)
  local ra, rb = RANK[a.class] or 2, RANK[b.class] or 2
  if ra ~= rb then return ra < rb end
  if a.class == "no" then return (1 - a.low / (a.wall or a.low)) > (1 - b.low / (b.wall or b.low)) end
  local sa, sb = Sold(a), Sold(b)
  if sa ~= sb then return sa > sb end
  -- (gambles that sold alike: the one more players use first, Market.lua)
  if a.class == "bet" then
    local da, db = ns.Market.Demand(a.itemID), ns.Market.Demand(b.itemID)
    -- (in tenths: a sort needs a consistent order)
    local xa, xb = math.floor((da and da.share or 0) * 10), math.floor((db and db.share or 0) * 10)
    if xa ~= xb then return xa > xb end
  end
  local va, vb = PerClick(a), PerClick(b)
  if va ~= vb then return va > vb end
  return a.key < b.key
end

-- A key's latest numbers from the search results while you watch: the cheap units under the read's
-- wall, as they are now (someone may have bought them, or listed more).
local function FromLive(row)
  local live = st.live[row.itemID]
  if not (live and row.limit) then return row end
  local n, cost, top = 0, 0, 0
  for _, r in ipairs(live.list) do
    local key = row.scanKey or row.key
    if not r.mine and (live.commodity or KeyOf(row.itemID, r.link) == key or not key:find(":")) then
      if r.link and not row.link and row.key:find(":") then row.link = r.link end
      if r.unit > row.limit then break end
      n, cost, top = n + r.quantity, cost + r.unit * r.quantity, r.unit
    end
  end
  if row.class == "vendor" then
    row.units, row.cost, row.max, row.profit = n, cost, top, n * row.vendor - cost
  elseif row.class ~= "no" then
    row.units, row.cost, row.max = n, cost, top
    row.profit = n * row.net - cost
    row.margin = cost > 0 and row.profit / cost or 0
  end
  row.fresh = live.at
  return row
end

-- One key's row for the list, or nil.
local function RowOf(scan, key, h, now)
  local P, U, Q = Levels(scan.levels[key])
  local row = AnalyzeKey(key, P, U, Q, scan.counts[key] or 0, h, now)
  if not row then return nil end
  if row.class ~= "no" then FromLive(row) end
  if row.class == "no" then return row end
  if (row.units or 0) > 0 and (row.class == "vendor" or PerClick(row) >= MIN_PER_CLICK) then return row end
  return nil
end

-- The list from every row of the read: sorted, with a few "not worth it" ones to teach.
local function Publish(all)
  local rows = {}
  for _, row in pairs(all) do rows[#rows + 1] = row end
  table.sort(rows, Better)
  local kept, byKey, no = {}, {}, 0
  for _, row in ipairs(rows) do
    if row.class ~= "no" or no < 3 then
      if row.class == "no" then no = no + 1 end
      kept[#kept + 1] = row
      byKey[row.key] = row
    end
  end
  -- (and the "For you" tab's rows: GearRows)
  for _, r in ipairs(st.gearRows or {}) do byKey[r.key] = r end
  st.list, st.byKey = kept, byKey
  A.Changed()
end

-- Every item of the read (in a job: a few milliseconds a frame); the list changes at the end. The
-- items whose vendor price hasn't loaded are kept (st.waiting): when one arrives, only its rows are
-- worked out again (AnalyzeArrived). Before, the whole read was analysed again every few seconds
-- while any was missing, and some never load.
local function AnalyzeNow()
  local scan = st.scan
  if not scan then
    st.list, st.byKey, st.allRows, st.waiting, st.keysOf = {}, {}, {}, {}, {}
    A.Changed()
    return
  end
  local h, now = House(), Api.Now()
  local all, waiting, keysOf = {}, {}, {}
  local pendingInfo = 0
  for key in pairs(scan.levels) do
    local row = RowOf(scan, key, h, now)
    if row then all[key] = row end
    local itemID = ItemOfKey(key)
    if itemID then
      local keys = keysOf[itemID]
      if keys then keys[#keys + 1] = key else keysOf[itemID] = { key } end
      if sellPrices[itemID] == nil then
        waiting[itemID] = true
        pendingInfo = pendingInfo + 1
      end
    end
    if Pause() and st.scan ~= scan then return end
  end
  -- (a newer read came meanwhile: its own analysis follows)
  if st.scan ~= scan then return end
  st.pendingInfo, st.waiting, st.keysOf, st.allRows, st.arrived = pendingInfo, waiting, keysOf, all, {}
  Publish(all)
end

-- The items that loaded since: their rows again, and the list.
local function AnalyzeArrived()
  local scan = st.scan
  if not (scan and st.allRows and st.arrived) then return end
  local arrived = st.arrived
  st.arrived = {}
  local h, now = House(), Api.Now()
  for itemID in pairs(arrived) do
    if SellPrice(itemID) ~= nil then
      st.waiting[itemID] = nil
      st.pendingInfo = math.max(0, (st.pendingInfo or 1) - 1)
      for _, key in ipairs(st.keysOf[itemID] or {}) do
        if scan.levels[key] then st.allRows[key] = RowOf(scan, key, h, now) end
      end
    end
    if Pause() and st.scan ~= scan then return end
  end
  if st.scan == scan then Publish(st.allRows) end
end

-- Gear better than yours, for sale now (22/11/2026, the user's call): the
-- "For you" tab. From the last read, every piece of equipment your class wears (the game's item
-- type, without asking the server), scored for the spec the item score follows against what you
-- wear (ns.ItemVerdict, as on its tooltip): the better ones you can use now or within GEAR_AHEAD
-- levels, the most gain first (an empty slot before all), at the cheapest price listed. An item
-- whose details the game hasn't sent is asked for in silence, and the list is made again when it
-- comes (st.gearWait). Rows keyed "gear:<key>" (a flip row of the same item keeps its own).
local GEAR_AHEAD = 2 -- levels
local GEAR_MAX = 60 -- rows
local GEAR_PRICE_ROOM = 1.02 -- the purchase takes auctions up to this much over the cheapest
local gearFor -- the read the list was made from
local gearQueued -- the read a list is being made from
local gearSoon = false -- an item of the list arrived: the list again in a moment
local function GearRows()
  local scan = st.scan
  if not scan then return end
  local level = Api.GetPlayerLevel() or 1
  local class = Api.GetPlayerClassToken()
  local rows, wait = {}, {}
  for key, lv in pairs(scan.levels) do
    local itemID = ItemOfKey(key)
    if itemID and IsGear(itemID) then
      local instant = Api.GetItemInfoInstant(itemID)
      if instant and instant.equipLoc and instant.equipLoc ~= ""
        and not (class and not ns.ItemUsableByClass(instant, class, level)) then
        local link = scan.links and scan.links[key] or ("item:" .. itemID)
        local info = Api.GetItemInfo(link, true)
        if not info then
          wait[itemID] = true
        elseif (info.requiredLevel or 1) <= level + GEAR_AHEAD then
          local verdict = ns.ItemVerdict(info.link or link)
          if verdict and verdict.better then
            local P = Levels(lv)
            rows[#rows + 1] = { key = "gear:" .. key, scanKey = key, itemID = itemID, link = info.link or link,
              class = "gear", price = P[1], limit = math.floor(P[1] * GEAR_PRICE_ROOM + 0.5),
              percent = verdict.percent, empty = verdict.empty, score = verdict.score, level = verdict.level,
              replaced = verdict.replaced and verdict.replaced[1] }
          end
        end
      end
    end
    if Pause() and st.scan ~= scan then return end
  end
  table.sort(rows, function(a, b)
    if (a.empty or false) ~= (b.empty or false) then return a.empty and true or false end
    -- (two for an empty slot: the one that scores more; else the most gain)
    local ga, gb = a.empty and (a.score or 0) or (a.percent or 0), b.empty and (b.score or 0) or (b.percent or 0)
    if ga ~= gb then return ga > gb end
    return (a.price or 0) < (b.price or 0)
  end)
  for i = #rows, GEAR_MAX + 1, -1 do rows[i] = nil end
  st.gearRows, st.gearWait = rows, wait
  st.byKey = st.byKey or {}
  for _, r in ipairs(rows) do st.byKey[r.key] = r end
  gearFor, gearQueued = scan, nil
  A.Changed()
end

function A.AnalyzeGear()
  if not st.scan then return end
  gearQueued = st.scan
  RunJob("gear", GearRows, function() gearQueued = nil end)
end
-- (the read changed, or the list was never made: when the tab is shown)
function A.GearStale()
  return st.scan ~= nil and gearFor ~= st.scan and gearQueued ~= st.scan
end

-- `after`: what to do once the list is ready (the watch starts from it).
function A.Analyze(after)
  RunJob(after and "analyze+" or "analyze", function()
    AnalyzeNow()
    if after then after() end
  end)
end

-- Item details arrive bit by bit after the read: the rows of the ones that came are worked out again
-- (at most every 5 s).
local analyzeSoon = false
local function AnalyzeSoon()
  if analyzeSoon or not st.open or not st.scan then return end
  analyzeSoon = true
  Api.After(ANALYZE_EVERY, function()
    analyzeSoon = false
    if st.open and st.scan then RunJob("arrived", AnalyzeArrived) end
  end)
end

-- What sold between two reads ---------------------------------------------------------------------

-- What was bought between two looks at an item: `before` and `after` { [price] = units }, `unsure`
-- { [price] = true } where some could have run out (not counted as bought). A commodity is bought
-- cheapest first: from the first price where some of the old ones stayed, what went was cancelled.
-- (New ones listed at the same price look like old ones that stayed: that only counts less.)
local function Bought(before, after, unsure, commodity)
  local bought = {}
  local P = {}
  for p in pairs(before) do P[#P + 1] = p end
  table.sort(P)
  for _, p in ipairs(P) do
    local left = after[p] or 0
    local gone = before[p] - left
    if gone > 0 and not unsure[p] then bought[p] = gone end
    if commodity and left > 0 then break end
  end
  return bought
end
A.Bought = Bought

local function CompareReads(prevLevels, levels, dt, h, now, liveSince)
  if dt <= 0 or dt > BAND_MIN[3] then return 0 end
  local items = 0
  for key, prev in pairs(prevLevels) do
    local prevAll, unsure = {}, {}
    for pk, u in pairs(prev) do
      local price, band = math.floor(pk / 4), pk % 4
      prevAll[price] = (prevAll[price] or 0) + u
      if BAND_MIN[band] <= dt then unsure[price] = true end
    end
    local nowBy = {}
    for pk, u in pairs(levels[key] or {}) do
      local price = math.floor(pk / 4)
      nowBy[price] = (nowBy[price] or 0) + u
    end
    -- (an unsure price that stayed is still there, cheaper: it holds back the dearer ones)
    local bought = Bought(prevAll, nowBy, unsure, Commodity(key))
    local live = liveSince and liveSince[key]
    if next(bought) or (live and next(live.hist)) then items = items + 1 end
    -- What the watch already counted since the last read: not again (and its time neither).
    local observed = dt
    if live then
      for p, u in pairs(live.hist) do
        if bought[p] then bought[p] = math.max(0, bought[p] - u) end
      end
      observed = math.max(0, dt - live.secs)
    end
    -- (the price you would sell at, by the new read: by price only from HIST_FLOOR of it)
    local P, U, Q = Levels(levels[key] or prev)
    local w = WallIndex(U, Q)
    -- (sold some time between the two reads: the middle of it. Noted even with nothing bought when
    -- something is listed under the usual price: its quiet hours count for its pace too)
    NoteSales(h, key, bought, observed, now, now - dt / 2, w and (P[w] - 1) * HIST_FLOOR or nil, w ~= nil)
    Pause()
  end
  return items
end

-- The full read ------------------------------------------------------------------------------------

-- The read, kept for the next visit (in a job when the house closes; at once when you log out).
local unsaved
local function Save(scan)
  scan = scan or unsaved
  if not (scan and scan.dirty and scan.house and scan.levels) then return end
  local data = Encode(scan.levels, scan.counts)
  local db = DB()
  local h = db.houses[scan.house] or { items = {} }
  db.houses[scan.house] = h
  h.ts, h.n, h.data = scan.ts, scan.auctions, data
  scan.dirty = false
  if unsaved == scan then unsaved = nil end
end

local function Finish(levels, counts, total, links)
  local now = Api.Now()
  local h = House()
  -- What sold since the last read: this visit's, else the saved one.
  local prevLevels, prevTs = nil, nil
  if st.scan and st.scan.levels and st.scan.house == st.house then
    prevLevels, prevTs = st.scan.levels, st.scan.ts
  elseif h.data and h.ts then
    prevLevels, prevTs = Decode(h.data), h.ts
  end
  local items = 0
  for _ in pairs(levels) do items = items + 1 end
  st.compared = nil
  if prevLevels then
    st.compared = { items = CompareReads(prevLevels, levels, now - prevTs, h, now, h.since), after = now - prevTs }
  end
  -- (what the watch counted since the last read, kept with the house across visits: the next read
  -- doesn't count it again)
  h.since = {}
  PruneSummaries(h, now)
  -- One snapshot a day of each item's usual price and how many are listed, to see where they go
  -- (Market.lua): the items with a few auctions at least.
  for key, lv in pairs(levels) do
    if (counts[key] or 0) >= THIN then
      local P, U, Q = Levels(lv)
      local w = WallIndex(U, Q)
      ns.Market.NoteTrend(h, key, w and P[w] or P[1], Q, now)
    end
    Pause()
  end
  ns.Market.PruneTrend(h, now)
  st.scan = { ts = now, auctions = total, items = items, levels = levels, counts = counts, links = links, house = st.house,
    dirty = true }
  unsaved = st.scan
  DB().lastScan = now
  st.phase = "ready"
  st.progress = 1
  AnalyzeNow()
  A.StartWatch()
end

local function ReadScan()
  local n = Api.GetAuctionScanCount()
  if n <= 0 then return end
  st.phase, st.progress, st.lastRead = "reading", 0, GetTime()
  local house = st.house
  RunJob("read", function()
    local levels, counts, links = {}, {}, {}
    local total = 0
    for idx = 0, n - 1 do
      local itemID, count, buyout, band, mine = Api.GetAuctionScanEntry(idx)
      if itemID and buyout > 0 and not mine then
        local key
        if IsGear(itemID) then
          local link = Api.GetAuctionScanLink(idx)
          key = KeyOf(itemID, link)
          -- (the name with its suffix, "of the Monkey", for the list)
          if link and not links[key] and key:find(":") then links[key] = link end
        else
          key = tostring(itemID)
        end
        local pk = math.ceil(buyout / count) * 4 + band
        local lv = levels[key]
        if not lv then
          lv = {}
          levels[key], counts[key] = lv, 0
        end
        lv[pk] = (lv[pk] or 0) + count
        counts[key] = counts[key] + 1
        total = total + 1
      end
      if Pause() then
        st.progress = (idx + 1) / n
        A.Changed()
        -- (the house closed, or another one: the read is dropped)
        if not st.open or st.house ~= house then
          if st.phase == "reading" then st.phase = st.scan and "ready" or "noscan" end
          return
        end
      end
    end
    Finish(levels, counts, total, links)
    A.Changed()
  end, function()
    if st.phase == "reading" then st.phase = st.scan and "ready" or "noscan" end
    A.Changed()
  end)
end

local function AskForScan()
  if not st.open then return end
  st.phase, st.waitSince = "waiting", GetTime()
  A.Changed()
  local since = st.waitSince
  Api.After(SCAN_WAIT, function()
    if st.open and st.phase == "waiting" and st.waitSince == since then
      Api.RequestAuctionScan()
      -- (without the hook, the request is noted here)
      if not hookedReplicate then A.NoteRequest() end
    end
  end)
end

-- A request for the full read (ours or another addon's): the arrival is watched from now.
function A.NoteRequest()
  st.askedAt, st.gotReady, st.arrived0, st.countAt = GetTime(), false, -1, GetTime()
end

-- Once a second while the house is open: the read that is arriving, read when it stops growing; a
-- request with nothing arriving in SCAN_TIMEOUT seconds was refused (the game's 15 minutes).
local function WatchArrival()
  if st.phase == "reading" or not (st.askedAt and st.askedAt > st.lastRead) then return end
  local now = GetTime()
  local n = Api.GetAuctionScanCount()
  if n ~= st.arrived0 then
    st.arrived0, st.countAt = n, now
    if st.phase == "waiting" then A.Changed() end
    return
  end
  local still = now - st.countAt
  if n > 0 and (still >= SETTLE_QUIET or (st.gotReady and still >= SETTLE)) then
    ReadScan()
  elseif n <= 0 and st.phase == "waiting" and now - st.askedAt > SCAN_TIMEOUT then
    st.phase = st.scan and "ready" or "noscan"
    st.askedAt = nil
    -- (the game's 15 minutes weren't over: counted from now)
    DB().lastScan = Api.Now()
    A.Changed()
  end
end
A.WatchArrival = WatchArrival

function A.NextScanIn()
  return math.max(0, (DB().lastScan or 0) + SCAN_EVERY - Api.Now())
end

-- The watch -----------------------------------------------------------------------------------------

local pending = {} -- [itemID] = GetTime() of our search

local function Search(itemID)
  if not (st.open and itemID) then return false end
  if Api.SearchAuctionItem(itemID) then
    pending[itemID] = GetTime()
    return true
  end
  return false
end

-- (not while a row is chosen to buy: a search of ours arriving with the purchase may be what the
-- game answered with an "internal auction house error", 15/11/2026)
local function CanWatch()
  return st.open and GetTime() >= st.quietUntil and Api.IsAuctionQueryReady() and not st.buy
end

-- (while the game's own window lists one item's auctions, only that item: its list reads the house's
-- answers again after any search, and ours for other items rebuilt it under the mouse until the
-- game's code broke on a row without data, 15/11/2026, Api.AuctionPageItem)
local function PageAllows(itemID)
  local shown = Api.AuctionPageItem()
  return shown == nil or shown == itemID
end

local function Round(gen)
  if not st.open or gen ~= st.watchGen then return end
  local keys = {}
  local seen = {}
  for _, key in ipairs(st.watch) do
    local itemID = ItemOfKey(key)
    if itemID and not seen[itemID] then
      seen[itemID] = true
      keys[#keys + 1] = itemID
    end
  end
  for k, itemID in ipairs(keys) do
    Api.After((k - 1) * WATCH_SPACING, function()
      if gen == st.watchGen and CanWatch() and PageAllows(itemID) then Search(itemID) end
    end)
  end
  Api.After(WATCH_EVERY, function() Round(gen) end)
end

-- How you want to make money (15/11/2026, the player): reselling at the house ("house": what is
-- worth it and the gambles, with the "not worth it" ones to teach) or selling to a vendor
-- ("vendor": what is listed for less than a vendor pays; buy, sell, buy, sell). Any vendor pays the
-- same for an item: the price is the item's.
function A.Mode()
  local mode = DB().mode
  if mode == "gear" then return "gear" end
  return mode == "vendor" and "vendor" or "house"
end

-- The list's rows for that way.
-- While a row is chosen, the list keeps its order (st.frozen: each key's place when you chose it):
-- the numbers change, the rows don't move (15/11/2026, the player: "eu clico no item, aí ele
-- atualiza, aí eu perco o item da minha tela"). New rows go at the end.
function A.Rows()
  -- (the "For you" tab: gear better than yours, made when shown after a new read)
  if A.Mode() == "gear" then
    if A.GearStale() then A.AnalyzeGear() end
    return st.gearRows or {}
  end
  local vendor = A.Mode() == "vendor"
  local rows = {}
  for _, row in ipairs(st.list) do
    if (row.class == "vendor") == vendor then rows[#rows + 1] = row end
  end
  local frozen = st.frozen
  if frozen then
    table.sort(rows, function(a, b)
      local ia, ib = frozen[a.key] or math.huge, frozen[b.key] or math.huge
      if ia ~= ib then return ia < ib end
      return Better(a, b)
    end)
  end
  return rows
end

function A.SetMode(mode)
  DB().mode = (mode == "vendor" or mode == "gear") and mode or nil
  -- (the row chosen in the other tab goes, unless a purchase of it is under way: 15/11/2026, its
  -- "Buy 285" stayed under an empty vendor tab)
  local b = st.buy
  if not (b and (b.step == "quote" or b.step == "confirm" or b.step == "buying")) then
    st.selected, st.buy, st.frozen = nil, nil, nil
  end
  if st.open and st.scan then A.StartWatch() end
  A.Changed()
end

function A.StartWatch()
  -- (the "For you" tab is no flip: nothing to watch selling)
  if A.Mode() == "gear" then
    st.watch = {}
    return
  end
  local keys = {}
  for _, row in ipairs(A.Rows()) do
    if row.class ~= "no" then keys[#keys + 1] = row.key end
    if #keys >= WATCH_MAX then break end
  end
  if st.selected and not Contains(keys, st.selected) then keys[#keys + 1] = st.selected end
  st.watch = keys
  if #keys == 0 then return end
  if not st.watchStart then st.watchStart = GetTime() end
  st.watchGen = st.watchGen + 1
  Round(st.watchGen)
end

-- The panel's "Refresh" (15/11/2026, the player: "quero atualizar agora para ele verificar de
-- novo"): the full read when the game allows it (once every 15 minutes), else the chosen item and
-- the list's best ones searched again now.
function A.Refresh()
  if not st.open then return end
  if A.NextScanIn() <= 0 and st.phase ~= "reading" and st.phase ~= "waiting" then
    AskForScan()
    return
  end
  st.quietUntil = 0
  local b = st.buy
  if b and not (b.step == "quote" or b.step == "confirm" or b.step == "buying") then
    b.step, b.note, b.error = "checking", nil, nil
    st.live[b.itemID] = nil
    if not Search(b.itemID) then b.step = "gone" end
  end
  if st.scan then A.StartWatch() end
  A.Changed()
end

-- Search results: what sold since the last search of the same item (an auction whose quantity went
-- down was bought; one gone before its time could run out was bought or cancelled), and the cheap
-- units as they are now.
local function OnResults(itemID)
  local list, commodity = Api.GetAuctionResults(itemID)
  if commodity == nil then return end
  local now, t = Api.Now(), GetTime()
  local cur = { at = t, commodity = commodity, list = list, byID = {} }
  local dearest = 0
  for _, r in ipairs(list) do
    if r.auctionID then cur.byID[r.auctionID] = r end
    if r.unit > dearest then dearest = r.unit end
  end
  local prev = st.live[itemID]
  if prev and prev.commodity == commodity then
    local dt = t - prev.at
    -- (by price and link: an item's row groups identical auctions, and its ID changes when one of them
    -- is bought; matched by ID, buying one made the whole group look sold)
    local function Group(r) return r.unit .. "|" .. (commodity and "" or (r.link or "")) end
    local nowQty = {}
    for _, r in ipairs(list) do
      if not r.mine then nowQty[Group(r)] = (nowQty[Group(r)] or 0) + r.quantity end
    end
    -- Per key, by price: before, now, and where some could have run out.
    local byKey = {}
    local function Of(key)
      local k = byKey[key]
      if not k then
        k = { before = {}, after = {}, unsure = {} }
        byKey[key] = k
      end
      return k
    end
    for _, old in ipairs(prev.list) do
      -- (only what the answer still covers: a long list comes cheapest first, cut at the end)
      if not old.mine and old.unit <= dearest then
        local k = Of(commodity and tostring(itemID) or KeyOf(itemID, old.link))
        k.before[old.unit] = (k.before[old.unit] or 0) + old.quantity
        -- (all of it gone: bought or cancelled, unless its time could have run out)
        if not nowQty[Group(old)] and ((old.seconds and old.seconds <= dt + 60)
          or (not old.seconds and BAND_MIN[old.band or 0] <= dt)) then
          k.unsure[old.unit] = true
        end
      end
    end
    for _, r in ipairs(list) do
      if not r.mine then
        local k = byKey[commodity and tostring(itemID) or KeyOf(itemID, r.link)]
        if k then k.after[r.unit] = (k.after[r.unit] or 0) + r.quantity end
      end
    end
    local h = House()
    h.since = type(h.since) == "table" and h.since or {}
    for key, k in pairs(byKey) do
      -- (a commodity cheapest first: what went at a price while cheaper ones stayed was cancelled)
      local bought = Bought(k.before, k.after, k.unsure, commodity)
      local s = st.seen[key] or { hist = {}, secs = 0 }
      local since = h.since[key] or { hist = {}, secs = 0 }
      st.seen[key], h.since[key] = s, since
      s.secs, since.secs = s.secs + dt, since.secs + dt
      for p, u in pairs(bought) do
        s.hist[p] = (s.hist[p] or 0) + u
        since.hist[p] = (since.hist[p] or 0) + u
      end
      local row = st.byKey[key] or (st.allRows and st.allRows[key])
      NoteSales(h, key, bought, dt, now, nil, row and row.sellAt and row.sellAt * HIST_FLOOR or nil, true)
    end
  end
  st.live[itemID] = cur
  -- The rows of this item, again.
  if st.scan then
    local h = House()
    for key, row in pairs(st.byKey) do
      if row.itemID == itemID and row.class ~= "no" then
        if row.class ~= "vendor" and row.sellAt then
          row.evidence, row.few = Evidence(key, row.sellAt, h, now)
          row.class = row.evidence and "flip" or "bet"
        end
        FromLive(row)
      end
    end
    table.sort(st.list, Better)
  end
  if st.buy and st.buy.itemID == itemID and st.buy.step == "checking" then A.PlanBuy() end
  A.Changed()
end

-- Buying ----------------------------------------------------------------------------------------------

local function ItemName(itemID)
  local info = Api.GetItemInfo(itemID)
  return info and info.name or ("#" .. tostring(itemID))
end
A.ItemName = ItemName

-- What a click buys for the selected row, from the latest search. A commodity: the cheapest units,
-- one stack at first (15/11/2026, the player: "comprar de poucas quantidades, postar essa pouca
-- quantidade... pra até fazer teste"; before, the click bought all the cheap ones), more or fewer
-- a stack at a time (A.ChangeWant), up to all of them. Gear: the cheap auctions, one per click.
local function StackOf(itemID)
  local info = Api.GetItemInfo(itemID)
  return math.max(1, info and info.stack or 20)
end

function A.PlanBuy()
  local b = st.buy
  local row = b and st.byKey[b.key]
  local live = row and st.live[row.itemID]
  if not (row and live and row.limit) then return end
  b.units, b.total, b.auctions, b.next = 0, 0, {}, 1
  b.commodity = live.commodity
  local cheap = {}
  for _, r in ipairs(live.list) do
    if not r.mine and (live.commodity or KeyOf(row.itemID, r.link) == row.key or not row.key:find(":")) then
      if r.unit > row.limit then break end
      cheap[#cheap + 1] = r
      b.units = b.units + r.quantity
      if not live.commodity then b.auctions[#b.auctions + 1] = r end
    end
  end
  b.max = b.units
  if b.commodity and b.max > 0 then
    b.stack = StackOf(row.itemID)
    b.want = math.max(1, math.min(b.want or b.stack, b.max))
    b.units = b.want
  end
  -- (what those units cost: the cheapest first)
  local left = b.units
  for _, r in ipairs(cheap) do
    if left <= 0 then break end
    local take = math.min(left, r.quantity)
    b.total, left = b.total + take * r.unit, left - take
  end
  -- What they give back: resold at the row's price after the house's cut, or at a vendor.
  local each = row.class == "vendor" and row.vendor or row.net
  b.each = each
  b.profit = each and b.units * each - b.total or nil
  b.step = b.units > 0 and "ready" or "gone"
  A.Changed()
end

-- Half or all of the cheap ones of a commodity (15/11/2026, the player: besides - and +, "comprar
-- metade ou comprar tudo").
function A.SetWant(which)
  local b = st.buy
  if not (b and b.commodity and b.step == "ready" and b.max and b.max > 0) then return end
  b.want = which == "half" and math.max(1, math.floor(b.max / 2)) or b.max
  A.PlanBuy()
end

-- More or fewer of a commodity, a stack at a time (`delta` 1 or -1).
function A.ChangeWant(delta)
  local b = st.buy
  if not (b and b.commodity and b.step == "ready" and b.max and b.max > 0) then return end
  local stack = b.stack or 1
  local want = b.want or stack
  if delta > 0 then
    want = math.min(b.max, (math.floor(want / stack) + 1) * stack)
  else
    want = math.max(math.min(stack, b.max), (math.ceil(want / stack) - 1) * stack)
  end
  b.want = want
  A.PlanBuy()
end

-- `shown`: the item was just opened in the game's own window (the row's click), whose search answers
-- for us too: no search of ours unless its answer doesn't come (15/11/2026, the player: two searches
-- for one item, ours and the window's, and the house answers one at a time).
local OWN_SEARCH_AFTER = 3 -- seconds
function A.Select(key, shown)
  if st.buy and (st.buy.step == "quote" or st.buy.step == "confirm" or st.buy.step == "buying") then return end
  if st.selected == key then
    st.selected, st.buy, st.frozen = nil, nil, nil
    A.Changed()
    return
  end
  local row = st.byKey[key]
  -- (the order as it is now, kept while a row is chosen)
  if not st.frozen then
    local frozen = {}
    for i, r in ipairs(A.Rows()) do frozen[r.key] = i end
    st.frozen = frozen
  end
  st.selected = key
  st.buy = nil
  if row and row.class ~= "no" then
    st.buy = { key = key, itemID = row.itemID, step = "checking" }
    local live = st.live[row.itemID]
    local b = st.buy
    if live and GetTime() - live.at < 15 then
      A.PlanBuy()
    elseif shown then
      pending[row.itemID] = GetTime()
      Api.After(OWN_SEARCH_AFTER, function()
        if st.buy == b and b.step == "checking" then
          if not Search(row.itemID) then b.step = "gone" end
          A.Changed()
        end
      end)
    elseif not Search(row.itemID) then
      st.buy.step = "gone"
    end
    if not Contains(st.watch, key) then st.watch[#st.watch + 1] = key end
  end
  A.Changed()
end

local function Record(b, units, total)
  local row = st.byKey[b.key]
  -- (gear bought to wear: no flip in the ledger)
  if row and row.class == "gear" then
    b.bought = (b.bought or 0) + units
    b.spent = (b.spent or 0) + total
    st.live[b.itemID] = nil
    return
  end
  local led = DB().ledger
  -- (gear with a random suffix by its whole name, as the sale notice in the mailbox names it)
  local link = row and row.link
  local name = type(link) == "string" and link:match("%[(.-)%]") or ItemName(b.itemID)
  -- (bought again within a few minutes, unsold: the same line)
  local last = led.open[#led.open]
  if last and last.key == b.key and last.house == st.house and last.left == last.units and Api.Now() - (last.ts or 0) < 600 then
    last.units, last.left, last.cost = last.units + units, last.left + units, last.cost + total
    b.bought = (b.bought or 0) + units
    b.spent = (b.spent or 0) + total
    st.live[b.itemID] = nil
    return
  end
  led.open[#led.open + 1] = { key = b.key, item = b.itemID, name = name, link = link, units = units, left = units,
    cost = total, got = 0, ts = Api.Now(), house = st.house, cut = st.cut,
    vendor = row and row.class == "vendor" and row.vendor or nil,
    -- (the price to sell at, as the read said when you bought: shown on the item's tooltip later,
    -- away from the house)
    sellAt = row and row.class ~= "vendor" and row.sellAt or nil }
  b.bought = (b.bought or 0) + units
  b.spent = (b.spent or 0) + total
  -- (what we bought must not count as sold in the next comparison)
  st.live[b.itemID] = nil
end

-- The click (the panel's button, or the key bound to it). The game only allows buying and
-- confirming inside a click or key press of yours: this runs in one.
function A.BuyClick()
  local b = st.buy
  if not (st.open and b) then return end
  local money = Api.GetMoney()
  if b.step == "ready" and not Api.IsAuctionQueryReady() then
    -- (the house is still answering another request: a click a moment later)
    b.note = "busy"
    A.Changed()
    return
  end
  if b.step == "ready" then
    b.note = nil
    if b.commodity then
      if money < b.total then
        b.note = "money"
        A.Changed()
        return
      end
      b.step, b.at = "quote", GetTime()
      if not Api.StartCommodityPurchase(b.itemID, b.units) then b.step = "failed" end
    else
      local a = b.auctions[b.next]
      local row = st.byKey[b.key]
      if not a then
        b.step = "gone"
      elseif not (row and row.limit and a.buyout <= row.limit) then
        -- (never above the price that still pays: a vendor's price less a copper, or the resale's)
        b.step = "gone"
      elseif money < a.buyout then
        b.note = "money"
      else
        b.step, b.at, b.moneyBefore, b.pendingAuction = "buying", GetTime(), money, a
        if not Api.BuyAuction(a.auctionID, a.buyout) then b.step = "failed" end
      end
    end
  elseif b.step == "confirm" then
    b.step, b.at, b.moneyBefore = "buying", GetTime(), money
    if not Api.ConfirmCommodityPurchase(b.itemID, b.units) then b.step = "failed" end
  elseif b.step == "done" or b.step == "changed" or b.step == "gone" or b.step == "failed" then
    b.step = "checking"
    b.note, b.error = nil, nil
    if not Search(b.itemID) then b.step = "gone" end
  end
  A.Changed()
end

local function AfterPurchase(b)
  Api.After(1, function()
    if st.buy == b and st.open then
      b.step = "done"
      Search(b.itemID)
      A.Changed()
    end
  end)
end

-- The notebook ----------------------------------------------------------------------------------------

-- The price to break even (each), after the house's cut.
-- Out of the notebook (a right click on its line): a purchase you don't want followed.
function A.RemoveEntry(entry)
  local led = DB().ledger
  for i, e in ipairs(led.open) do
    if e == entry then
      table.remove(led.open, i)
      A.Changed()
      return true
    end
  end
  return false
end

function A.BreakEven(entry)
  if (entry.units or 0) <= 0 then return 0 end
  return math.ceil(entry.cost / entry.units / (1 - (entry.cut or 0.05)))
end

-- The price to sell at now: just under the wall of the latest read of that house.
function A.SuggestedPrice(entry)
  local row = st.byKey[entry.key]
  if row and row.sellAt and st.house == entry.house then return row.sellAt end
  local scan = st.scan
  local lv = scan and scan.house == entry.house and scan.levels[entry.key]
  if not lv then return nil end
  local P, U, Q = Levels(lv)
  local w = WallIndex(U, Q)
  return w and P[w] - 1 or (P[1] and P[1] - 1) or nil
end

-- On the item's tooltip (in your bags, at the house, anywhere): what you paid for it through the
-- guide and what to sell it at (15/11/2026, the player: "por quanto que eu tinha que vender isso aqui
-- mesmo?"). From the notebook's open flips of that item.
local function OnFlipTooltip(tooltip, link)
  local led = GuideMeAuctionDB and GuideMeAuctionDB.ledger
  if not (led and led.open and #led.open > 0 and type(link) == "string") then return end
  local name = tooltip.GetName and tooltip:GetName()
  if name and (name:find("^ShoppingTooltip") or name == "GuideMeScanTooltip" or name == "GuideMeBagTooltip") then return end
  local itemID = tonumber(link:match("item:(%d+)"))
  if not itemID then return end
  local key = IsGear(itemID) and KeyOf(itemID, link) or tostring(itemID)
  local units, left, cost, got, even, sellAt, vendor = 0, 0, 0, 0, 0, nil, nil
  for _, e in ipairs(led.open) do
    if e.key == key then
      units, left, cost, got = units + e.units, left + e.left, cost + e.cost, got + e.got
      even = math.max(even, A.BreakEven(e))
      sellAt = A.SuggestedPrice(e) or e.sellAt or sellAt
      vendor = e.vendor or vendor
    end
  end
  if units <= 0 then return end
  local C = ns.COLORS
  local function Line(text, color)
    color = color or C.dim
    tooltip:AddLine(text, color[1], color[2], color[3], true)
  end
  tooltip:AddLine(" ")
  Line(L.AH_TITLE, C.accent)
  Line(L.AH_ITEM_BOUGHT:format(ns.Thousands and ns.Thousands(units) or units, Api.MoneyText(math.floor(cost / units))))
  if vendor then
    Line(L.AH_ITEM_VENDOR:format(Api.MoneyText(vendor)), C.text)
  elseif sellAt and sellAt > even then
    Line(L.AH_ITEM_SELL:format(Api.MoneyText(sellAt), Api.MoneyText(even)), C.text)
  else
    Line(L.AH_ITEM_EVEN:format(Api.MoneyText(even)), C.text)
  end
  if units > left then Line(L.AH_ITEM_SOLD:format(units - left, Api.MoneyText(got))) end
  tooltip:Show()
end

local function Close(led, i)
  local e = table.remove(led.open, i)
  led.flips = led.flips + 1
  led.profit = led.profit + (e.got - e.cost)
  table.insert(led.closed, 1, { name = e.name, item = e.item, units = e.units, cost = e.cost, got = e.got, ts = Api.Now() })
  while #led.closed > 10 do table.remove(led.closed) end
end

-- Sale notices in the mailbox: each one once, given to the oldest flip of that item.
local function ReadNotices()
  local led = DB().ledger
  if #led.open == 0 then return end
  local now = Api.Now()
  for i = #led.notices, 1, -1 do
    if now - (led.notices[i].sent or 0) > 35 * 86400 then table.remove(led.notices, i) end
  end
  for _, n in ipairs(Api.GetAuctionSaleNotices()) do
    local known = false
    for _, k in ipairs(led.notices) do
      if k.name == n.name and k.price == n.price and k.count == n.count and math.abs((k.sent or 0) - n.sent) <= NOTICE_MATCH then
        known = true
        break
      end
    end
    if not known then
      led.notices[#led.notices + 1] = { name = n.name, price = n.price, count = n.count, sent = n.sent }
      local units = n.count
      if not units then
        local unit = led.posts[n.name]
        units = unit and unit > 0 and math.max(1, math.floor(n.price / unit + 0.5)) or 1
      end
      local money = n.price - n.cut
      for i = 1, #led.open do
        local e = led.open[i]
        if e.name == n.name and not e.vendor and e.left > 0 and n.sent >= (e.ts or 0) - 60 then
          local take = math.min(units, e.left)
          e.left = e.left - take
          e.got = e.got + math.floor(money * take / units)
          if e.left <= 0 then Close(led, i) end
          break
        end
      end
    end
  end
  A.Changed()
end

-- No-risk flips sold to a vendor: what left your bags while a vendor's window was open.
local function CheckVendorSales()
  if not Api.IsMerchantOpen() then return end
  local led = DB().ledger
  for i = #led.open, 1, -1 do
    local e = led.open[i]
    if e.vendor and e.left > 0 then
      local have = Api.GetItemCountBags(e.item)
      if have < e.left then
        local sold = e.left - have
        e.left = have
        e.got = e.got + sold * e.vendor
        if e.left <= 0 then Close(led, i) end
      end
    end
  end
end

-- Events ----------------------------------------------------------------------------------------------

local function Open()
  if not (ns.GetSetting("auctionFlip") and Api.HasModernAuctionHouse()) then return end
  st.house, st.cut = Api.ReadAuctionHouse()
  st.open = true
  st.visitStart = GetTime()
  st.watchStart, st.seen, st.live, st.selected, st.buy, st.quietUntil = nil, {}, {}, nil, nil, 0
  -- (who plays now: your guild's roster, asked again)
  ns.Market.Forget()
  Api.RequestGuildRoster()
  if not hookedReplicate then
    hookedReplicate = Api.HookAuctionReplicate(function() A.NoteRequest() end) and true or nil
  end
  -- Meanwhile, the last read of this house (in a job: it is a big text).
  local house = st.house
  if not (st.scan and st.scan.house == house) then
    st.scan = nil
    local h = House()
    if h.data and h.ts and Api.Now() - h.ts < SCAN_KEEP then
      local data, ts, n = h.data, h.ts, h.n
      RunJob("load", function()
        local levels, counts, items, auctions = Decode(data)
        -- (not if the house closed, or a new read came first)
        if not (st.open and st.house == house) or st.scan then return end
        st.scan = { ts = ts, auctions = n or auctions, items = items, levels = levels, counts = counts, house = house }
        if st.phase == "noscan" then st.phase = "ready" end
        AnalyzeNow()
        A.StartWatch()
      end)
    end
  elseif st.scan then
    A.Analyze(A.StartWatch)
  end
  st.phase = st.scan and "ready" or "noscan"
  if A.NextScanIn() <= 0 then AskForScan() end
  A.Changed()
end

local function Closed()
  if not st.open then return end
  st.open = false
  st.watchGen = st.watchGen + 1
  if st.buy and st.buy.step == "quote" then Api.CancelCommodityPurchase() end
  st.buy, st.selected = nil, nil
  -- (the read goes to the saved data a few milliseconds a frame; the table goes after)
  local scan = st.scan
  if scan and scan.dirty then
    unsaved = scan
    RunJob("save", function() Save(scan) end)
  end
  st.scan, st.list, st.byKey, st.live = nil, {}, {}, {}
  st.allRows, st.waiting, st.keysOf, st.arrived, st.frozen = nil, nil, nil, nil, nil
  A.Changed()
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_LOGIN", "PLAYER_LOGOUT", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED",
  "REPLICATE_ITEM_LIST_UPDATE", "COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED",
  "COMMODITY_PRICE_UPDATED", "COMMODITY_PRICE_UNAVAILABLE", "COMMODITY_PURCHASE_SUCCEEDED", "COMMODITY_PURCHASE_FAILED",
  "PLAYER_MONEY", "UI_ERROR_MESSAGE", "GET_ITEM_INFO_RECEIVED", "MAIL_SHOW", "MAIL_INBOX_UPDATE", "BAG_UPDATE_DELAYED",
  "GUILD_ROSTER_UPDATE", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP" }) do
  pcall(events.RegisterEvent, events, event)
end

events:SetScript("OnEvent", function(_, event, ...)
  -- (what you wear or your level changed: the "For you" list again)
  if event == "PLAYER_EQUIPMENT_CHANGED" or event == "PLAYER_LEVEL_UP" then
    if st.open and A.Mode() == "gear" then A.AnalyzeGear() end
    return
  end
  if event == "PLAYER_LOGIN" then
    DB()
    Api.HookAuctionSearches(function() st.quietUntil = GetTime() + QUIET end)
    hookedReplicate = Api.HookAuctionReplicate(function() A.NoteRequest() end) and true or nil
    Api.HookItemTooltips(OnFlipTooltip)
    Api.HookAuctionPosts(function(itemID, _, unit)
      local name = Api.GetItemInfo(itemID)
      if name and name.name then DB().ledger.posts[name.name] = unit end
    end)
    return
  elseif event == "PLAYER_LOGOUT" then
    -- (no frames after this: what is still unsaved, at once)
    pcall(Save)
    return
  elseif event == "AUCTION_HOUSE_SHOW" then
    Open()
    return
  elseif event == "AUCTION_HOUSE_CLOSED" then
    Closed()
    return
  elseif event == "MAIL_SHOW" or event == "MAIL_INBOX_UPDATE" then
    pcall(ReadNotices)
    return
  elseif event == "BAG_UPDATE_DELAYED" then
    pcall(CheckVendorSales)
    return
  elseif event == "GUILD_ROSTER_UPDATE" then
    -- (who plays: Market.lua's sample, worked out again when asked)
    if ns.Market then ns.Market.Forget() end
    return
  end
  if not st.open then return end
  if event == "REPLICATE_ITEM_LIST_UPDATE" then
    -- It comes at the end of the read (and once in the same frame as the request, from wiping the old
    -- list), then thousands of times as the item details load: it only says the read that was asked
    -- for is in (WatchArrival reads it). 15/11/2026, in the game: a minute after the read, each of
    -- those read all 184,000 auctions again.
    if st.askedAt and st.askedAt > st.lastRead and GetTime() > st.askedAt then
      st.gotReady = true
      WatchArrival()
    end
  elseif event == "COMMODITY_SEARCH_RESULTS_UPDATED" then
    local itemID = ...
    if itemID and (pending[itemID] or st.live[itemID]) then OnResults(itemID) end
  elseif event == "ITEM_SEARCH_RESULTS_UPDATED" then
    local itemKey = ...
    local itemID = type(itemKey) == "table" and itemKey.itemID
    if itemID and (pending[itemID] or st.live[itemID]) then OnResults(itemID) end
  elseif event == "GET_ITEM_INFO_RECEIVED" then
    local itemID = ...
    -- (an item of the "For you" list arrived: the list again, at most every few seconds)
    if st.gearWait and st.gearWait[itemID] then
      st.gearWait[itemID] = nil
      if not gearSoon and st.open then
        gearSoon = true
        Api.After(ANALYZE_EVERY, function()
          gearSoon = false
          if st.open and A.Mode() == "gear" then A.AnalyzeGear() end
        end)
      end
    end
    if st.waiting and st.waiting[itemID] then
      st.arrived = st.arrived or {}
      st.arrived[itemID] = true
      AnalyzeSoon()
    end
  else
    local b = st.buy
    if not b then return end
    if event == "COMMODITY_PRICE_UPDATED" and b.step == "quote" then
      local _, total = ...
      if total and total <= b.total then
        b.step, b.quoted = "confirm", total
      else
        Api.CancelCommodityPurchase()
        b.step = "changed"
        st.live[b.itemID] = nil
        Search(b.itemID)
      end
    elseif event == "COMMODITY_PRICE_UNAVAILABLE" and b.step == "quote" then
      b.step = "gone"
    elseif event == "COMMODITY_PURCHASE_SUCCEEDED" and b.step == "buying" then
      Record(b, b.units, b.quoted or b.total)
      b.step = "bought"
      AfterPurchase(b)
    elseif event == "COMMODITY_PURCHASE_FAILED" and b.step == "buying" then
      b.step = "failed"
    elseif event == "PLAYER_MONEY" and b.step == "buying" and not b.commodity and b.pendingAuction then
      local spent = (b.moneyBefore or 0) - Api.GetMoney()
      if spent >= b.pendingAuction.buyout - 1 then
        -- (one auction is one item; the next one of the group has another ID: searched again)
        Record(b, 1, b.pendingAuction.buyout)
        b.pendingAuction = nil
        b.step = "checking"
        if not Search(b.itemID) then b.step = "bought" end
      end
    elseif event == "UI_ERROR_MESSAGE" and (b.step == "buying" or b.step == "quote") and GetTime() - (b.at or 0) < 5 then
      -- (the game's own words, shown under the button and kept for /gm debug: 15/11/2026, an
      -- "internal auction house error" on a purchase)
      local _, message = ...
      b.step, b.error = "failed", type(message) == "string" and message or nil
      local db = DB()
      db.buyErrors = db.buyErrors or {}
      db.buyErrors[#db.buyErrors + 1] = ("%s %s item %s, %s units for %s: %s"):format(date("%Y-%m-%d %H:%M:%S"),
        b.commodity and "commodity" or "item", tostring(b.itemID), tostring(b.units), tostring(b.total), tostring(message))
      while #db.buyErrors > 10 do table.remove(db.buyErrors, 1) end
    end
    A.Changed()
  end
end)

-- Once a second while the house is open: a new full read when the game allows it, and a purchase
-- that got no answer.
local tick = 0
events:SetScript("OnUpdate", function(_, elapsed)
  if not st.open then return end
  tick = tick + elapsed
  if tick < 1 then return end
  tick = 0
  if (st.phase == "ready" or st.phase == "noscan") and A.NextScanIn() <= 0 then AskForScan() end
  WatchArrival()
  local b = st.buy
  if b and (b.step == "buying" or b.step == "quote") and GetTime() - (b.at or 0) > 10 then
    if b.step == "quote" then Api.CancelCommodityPurchase() end
    b.step = "failed"
    A.Changed()
  end
  if ns.UpdateAuctionPanelClock then ns.UpdateAuctionPanelClock() end
end)

ns.OnSettingChanged(function(key)
  if key ~= "auctionFlip" then return end
  if ns.GetSetting("auctionFlip") then
    if Api.GetAuctionFrame() and not st.open then Open() end
  else
    Closed()
  end
end)

-- For /gm debug.
function ns.AuctionDebugInfo()
  local db = DB()
  local counts = { vendor = 0, flip = 0, bet = 0, no = 0 }
  for _, row in ipairs(st.list) do counts[row.class] = (counts[row.class] or 0) + 1 end
  local houses, saved = {}, 0
  for name, h in pairs(db.houses) do
    local n = 0
    for _ in pairs(h.items or {}) do n = n + 1 end
    houses[#houses + 1] = ("%s: read %s, %d auctions, %d items seen selling"):format(name,
      h.ts and (math.floor((Api.Now() - h.ts) / 60) .. " min ago") or "never", h.n or 0, n)
    saved = saved + #(h.data or "")
  end
  local seen = 0
  for _, s in pairs(st.seen) do
    if next(s.hist) then seen = seen + 1 end
  end
  return { modern = Api.HasModernAuctionHouse(), open = st.open, house = st.house, phase = st.phase,
    auctions = st.scan and st.scan.auctions, items = st.scan and st.scan.items, rows = counts, watch = #st.watch,
    watching = st.watchStart and math.floor(GetTime() - st.watchStart) or 0, seenSelling = seen,
    mode = A.Mode(), buyErrors = db.buyErrors,
    compared = st.compared, nextScan = A.NextScanIn(), buy = st.buy and st.buy.step, houses = houses,
    savedBytes = saved, ledgerOpen = #db.ledger.open, flips = db.ledger.flips, profit = db.ledger.profit,
    -- (who plays, Market.lua: your guild as a sample, or the assumed spread)
    population = (function()
      local p = ns.Market.Population()
      return { source = p.source, n = p.n, lo = p.lo, hi = p.hi }
    end)() }
end
