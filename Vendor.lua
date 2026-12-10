-- guide.me: help at vendors and with the bags.
--   When a vendor's window opens: repairs your gear when the vendor can (and you have the
--   money), then sells your grey items, a few at a time so the server keeps up. Hold Shift
--   while opening it to skip both. Nothing is written in the chat: the panel under the vendor's
--   window says what was done (VendorPanel.lua), and your money shows it.
--   Items a quest still needs (14/11/2026, a guild member's wish for selling greys; the rest came
--   with it): an item a quest of your guides asks for (Data/QuestItems.lua, questNeeds) is never
--   sold for you, not even a grey one; its tooltip says which quest and the bags mark it
--   (VendorPanel.lua).
--   Gear that is no use to you (ns.ItemNoUse): bound to you, and your class never uses it or it is
--   much worse than what you wear. The vendor panel has a button that sells it; never on its own.
--   The guide's purchases at this vendor: what the guide's "buy" steps still need.
--   Worn gear or full bags: a vendor who repairs close to the stop comes first ("Repair with X",
--   like the class trainer, Trainer.lua); very worn gear or full bags with none close, a line under
--   the stop says where the guide passes by one, and a click goes to the nearest now.
--   Bags almost full: a line in the stop says so, since quest items can't be looted into
--   full bags (the window's line, see ns.BagWarning; it goes once you have room again).
--   Quest items left over: a quest item in your bags whose quests are all done (the item to
--   collect, carry or use, or the one that starts it; Data/QuestItems.lua) is said in the
--   stop, to destroy (ns.LeftoverText). Items of quests that come back are not in the data.

local _, ns = ...
local L, Api = ns.L, ns.Api

local SELL_BATCH = 10 -- items sold at once
local SELL_PAUSE = 0.3 -- seconds between batches
local BAG_LOW = 2 -- free slots: at this many or fewer, the stop warns
local NO_USE_MAX = 12 -- items the "no use" button sells at once: the vendor's buyback tab holds 12
local NO_USE_QUALITY = 3 -- up to rare (blue): an epic is the player's call
local REPAIR_ON_WAY = 30 -- percent: the most worn piece at this or below, a repairer close to the stop comes first
local REPAIR_ROW = 15 -- percent (or a broken piece): a line under the stop
local VENDOR_NEAR = 400 -- yards from the stop: a short walk out of the way
local AHEAD_STEPS = 40 -- the guide's next steps looked at for a vendor you will pass by
local TRIP_CANDIDATES = 8 -- vendors nearest to you and to the step whose way there and back is weighed
local GRAY_BELOW = 10 -- levels: a quest this far below you is one the guide won't send you to

-- Profession tools a vendor buys: never sold for you.
local TOOLS = {
  [2901] = true, -- Mining Pick
  [7005] = true, -- Skinning Knife
  [5956] = true, -- Blacksmith Hammer
  [6219] = true, -- Arclight Spanner
  [6256] = true, [6365] = true, [6366] = true, [6367] = true, -- fishing poles
}

-- Items a quest still needs -------------------------------------------------------------

-- questID -> { guide, quest } of your faction's guides, made once they are loaded.
local questIndex
local function GuideQuest(questID)
  if not questIndex then
    if not (ns.guides and #ns.guides > 0) then return nil end
    questIndex = {}
    for _, guide in ipairs(ns.guides) do
      for id, quest in pairs(guide.quests or {}) do
        if questIndex[id] == nil then questIndex[id] = { guide = guide, quest = quest } end
      end
    end
  end
  return questIndex[questID]
end

-- Whether your race and class can do the quest.
local function ForMe(quest)
  local raceBit = ns.RACE_MASK and ns.RACE_MASK[Api.GetPlayerRaceID() or 0]
  local classID = Api.GetPlayerClassID()
  local classBit = classID and 2 ^ (classID - 1)
  if quest.races and raceBit and not ns.HasFlag(quest.races, raceBit) then return false end
  if quest.classes and classBit and not ns.HasFlag(quest.classes, classBit) then return false end
  return true
end

-- The quests of your guides that still need an item, not done yet and yours to do:
-- { { guide, questID } } (3 at most), or nil.
function ns.ItemKeptFor(itemID)
  local quests = itemID and ns.questNeeds and ns.questNeeds[itemID]
  if not quests then return nil end
  local level = Api.GetPlayerLevel() or 1
  local list
  local function Check(questID)
    local entry = GuideQuest(questID)
    if not entry or not ForMe(entry.quest) or ns.IsQuestDone(questID) then return end
    if entry.quest.level and entry.quest.level + GRAY_BELOW < level then return end
    list = list or {}
    list[#list + 1] = { guide = entry.guide, questID = questID }
  end
  if type(quests) == "number" then
    Check(quests)
  else
    for _, questID in ipairs(quests) do
      Check(questID)
      if list and #list >= 3 then break end
    end
  end
  return list
end

-- "Goretusk Liver Pie" or "A and B", in the game's quest yellow: the quests that need an item.
function ns.KeptQuestNames(kept)
  local names = {}
  for i, entry in ipairs(kept) do
    names[i] = "|cffffd100" .. ns.QuestTitle(entry.guide, entry.questID) .. "|r"
  end
  if #names == 1 then return names[1] end
  return L.LIST_AND:format(table.concat(names, ", ", 1, #names - 1), names[#names])
end

-- Selling and repairing -------------------------------------------------------------------

local selling = false
-- The last visit, for the panel under the vendor's window and /gm debug: sold (how many, for how
-- much), repaired (cost), kept (greys a quest needs, by item), skipped (Shift held).
local log = { sold = 0, soldCopper = 0, repairedCopper = 0, kept = {}, keptCount = 0 }
function ns.VendorReceipt() return log end

local function Changed()
  if ns.UpdateVendorPanel then ns.UpdateVendorPanel() end
end

local function SellBatch()
  if not selling then return end
  -- Only while the vendor's window is open: without it the same call would use the item.
  if not Api.IsMerchantOpen() then
    selling = false
    return
  end
  local junk = {}
  for _, item in ipairs(Api.GetJunkItems()) do
    if ns.ItemKeptFor(item.itemID) then
      if not log.kept[item.itemID] then
        log.kept[item.itemID] = true
        log.keptCount = log.keptCount + 1
      end
    else
      junk[#junk + 1] = item
    end
  end
  for i = 1, math.min(#junk, SELL_BATCH) do
    Api.SellBagItem(junk[i].bag, junk[i].slot)
    log.sold = log.sold + 1
    log.soldCopper = log.soldCopper + junk[i].value
  end
  if #junk > SELL_BATCH then
    Api.After(SELL_PAUSE, SellBatch)
  else
    selling = false
  end
  Changed()
end

-- Gear that is no use to you (ns.ItemNoUse), bound to you, that a vendor buys: { { bag, slot,
-- itemID, link, count, value (copper), why ("class" or "worse"), verdict } }, the most valuable
-- first. What a quest of the guide needs or buys, tools and anything above rare stay out.
local function BoughtByGuide(itemID)
  local guide = ns.current and ns.current.guide
  for _, step in ipairs(guide and guide.steps or {}) do
    if step.action == "buy" and step.item == itemID then return true end
  end
  return false
end

-- (Bags.lua asks the same before deleting anything to make room for the loot)
ns.BoughtByGuide = BoughtByGuide
function ns.IsToolItem(itemID) return TOOLS[itemID] == true end

function ns.NoUseItems()
  local list = {}
  if not ns.ItemNoUse then return list end
  for _, item in ipairs(Api.GetBagItems()) do
    local quality = item.quality or 1
    if item.link and not item.locked and not item.noValue and quality >= 1 and quality <= NO_USE_QUALITY
      and not TOOLS[item.itemID] and not ns.ItemKeptFor(item.itemID) and not BoughtByGuide(item.itemID) then
      local why, verdict = ns.ItemNoUse(item.link)
      if why then
        local bound = item.bound
        if bound == nil then bound = Api.IsBagItemBound(item.bag, item.slot) end
        local price = bound and Api.GetItemSellPrice(item.link)
        if price and price > 0 then
          list[#list + 1] = { bag = item.bag, slot = item.slot, itemID = item.itemID, link = item.link, count = item.count,
            value = price * (item.count or 1), why = why, verdict = verdict }
        end
      end
    end
  end
  table.sort(list, function(a, b) return a.value > b.value end)
  return list
end

-- Sells them (the panel's button, a click of yours): NO_USE_MAX at most, so all of them are on
-- the vendor's buyback tab. Returns how many.
function ns.SellNoUseItems()
  if not Api.IsMerchantOpen() then return 0 end
  local list = ns.NoUseItems()
  local count = math.min(#list, NO_USE_MAX)
  for i = 1, count do
    Api.SellBagItem(list[i].bag, list[i].slot)
    log.sold = log.sold + 1
    log.soldCopper = log.soldCopper + list[i].value
  end
  Changed()
  return count
end
ns.NO_USE_MAX = NO_USE_MAX

-- The guide's purchases ------------------------------------------------------------------

-- What the guide still has you buy from this vendor (its "buy" steps in the guide you follow,
-- not done or skipped): { { item, count, have, need, guide } }.
function ns.GuidePurchases(npc)
  local state = ns.current
  local guide = state and state.guide
  local list = {}
  if not (guide and npc and state.status) then return list end
  local seen = {}
  for k, step in ipairs(guide.steps) do
    if step.action == "buy" and step.npc == npc and state.status[k] == ns.PENDING and not seen[step.item] then
      seen[step.item] = true
      local have = Api.GetItemCount(step.item)
      local count = step.count or 1
      if have < count then
        list[#list + 1] = { item = step.item, count = count, have = have, need = count - have, guide = guide }
      end
    end
  end
  return list
end

-- Buys what is missing of one of them at the open vendor: true when it was there.
function ns.BuyGuidePurchase(purchase)
  if not (purchase and Api.IsMerchantOpen()) then return false end
  for _, item in ipairs(Api.GetMerchantItems()) do
    if item.itemID == purchase.item then
      Api.BuyMerchantItem(item.index, purchase.need, item.per)
      return true
    end
  end
  return false
end

-- Bags ------------------------------------------------------------------------------------

local free -- free general slots, as last counted

local function CountFree()
  local before = free
  free = Api.GetFreeBagSlots()
  local wasLow = before ~= nil and before <= BAG_LOW
  local isLow = free ~= nil and free <= BAG_LOW
  -- The line comes or goes, or its number changes: the window draws the stop again.
  if wasLow ~= isLow or (isLow and before ~= free) then ns.NotifyGuideUpdate() end
end

-- Quest items left over -------------------------------------------------------------------
local LEFTOVER_NAMES = 3 -- named in the line; the rest are counted
local leftovers = {} -- { itemID, link }, as last counted
local leftoverKey = ""

-- True once every quest the item is for is done (and none is in your log).
local function AllDone(quests)
  if type(quests) == "number" then quests = { quests } end
  for _, questID in ipairs(quests) do
    if Api.IsOnQuest(questID) or not Api.IsQuestCompleted(questID) then return false end
  end
  return true
end

local function CountLeftovers()
  local list, seen, keys = {}, {}, {}
  local data = ns.questItems or {}
  for _, item in ipairs(Api.GetBagItems()) do
    local quests = data[item.itemID]
    if quests and not seen[item.itemID] and AllDone(quests) then
      seen[item.itemID] = true
      list[#list + 1] = { itemID = item.itemID, link = item.link }
      keys[#keys + 1] = item.itemID
    end
  end
  table.sort(keys)
  local key = table.concat(keys, ",")
  leftovers = list
  -- The line comes, goes or changes: the window draws the stop again.
  if key ~= leftoverKey then
    leftoverKey = key
    ns.NotifyGuideUpdate()
  end
end

-- "Garrick's Head and Torn Note" (and "+2 more"), or nil: the quest items in your bags left
-- over from quests you have done (setting leftoverItems).
function ns.LeftoverText()
  if not ns.GetSetting("leftoverItems") or #leftovers == 0 then return nil end
  local names = {}
  for i = 1, math.min(#leftovers, LEFTOVER_NAMES) do
    local info = Api.GetItemInfo(leftovers[i].itemID)
    names[i] = (info and info.link) or leftovers[i].link or ("#" .. leftovers[i].itemID)
  end
  local text
  if #names == 1 then
    text = names[1]
  else
    text = L.LIST_AND:format(table.concat(names, ", ", 1, #names - 1), names[#names])
  end
  if #leftovers > LEFTOVER_NAMES then text = text .. L.LEFTOVER_MORE:format(#leftovers - LEFTOVER_NAMES) end
  return text
end

-- Free slots when the bags are almost full (and the setting is on), else nil.
function ns.BagWarning()
  if not ns.GetSetting("bagWarning") then return nil end
  if free == nil or free > BAG_LOW then return nil end
  return free
end

-- A vendor on the way --------------------------------------------------------------------
-- Vendors who repair (they buy your items too), from Data/Travel.lua.

local allRepairers = ns.travelData and ns.travelData.repairers or {}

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

local mine
local function Mine()
  if not mine then
    local faction = Api.GetPlayerFaction()
    if not faction then return {} end
    mine = {}
    for _, vendor in ipairs(allRepairers) do
      if ForFaction(vendor, faction) then mine[#mine + 1] = vendor end
    end
  end
  return mine
end

local function ByNpc(npc)
  for _, vendor in ipairs(Mine()) do
    if vendor.npc == npc then return vendor end
  end
  return nil
end

-- What you need a vendor for: { kind = "repair", percent, broken, urgent } when your most worn
-- piece is at REPAIR_ON_WAY or below (urgent at REPAIR_ROW or broken), { kind = "bags", free,
-- urgent = true } when the bags are almost full; nil otherwise, with the setting off, or after
-- you visited a vendor this level and it didn't help (charDB.vendorWait).
local function Need(ignoreWait)
  if not ns.GetSetting("vendorOnWay") then return nil end
  if not ignoreWait and ns.charDB and ns.charDB.vendorWait == Api.GetPlayerLevel() then return nil end
  local wear = Api.GetDurability()
  if wear and (wear.broken > 0 or wear.percent <= REPAIR_ON_WAY) then
    return { kind = "repair", percent = math.floor(wear.percent + 0.5), broken = wear.broken,
      urgent = wear.broken > 0 or wear.percent <= REPAIR_ROW }
  end
  if free and free <= BAG_LOW then return { kind = "bags", free = free, urgent = true } end
  return nil
end

-- A step-like target for the guide (Guide.lua puts it in state.trainer, like the class
-- trainer's: the arrow, the maps, the doors and the way there follow it).
local function Target(vendor, need, trip)
  local name = ns.Localized(vendor.name) or vendor.name
  local title, detail
  if need.kind == "repair" then
    title = L.STOP_REPAIR:format(name)
    detail = need.broken > 0 and L.STOP_REPAIR_BROKEN:format(need.broken) or L.STOP_REPAIR_DETAIL:format(need.percent)
  else
    title = L.STOP_SELL:format(name)
    detail = L.STOP_SELL_DETAIL:format(need.free)
  end
  return {
    npc = vendor.npc, name = name, title = title, detail = detail, arrowLabel = title,
    rowText = L.TRAINER_ROW_TRIP:format(name), vendorTrip = trip or nil,
    mapID = vendor.mapID, x = vendor.x, y = vendor.y,
    step = { action = "trainer", npc = vendor.npc, map = vendor.mapID, x = vendor.x, y = vendor.y },
  }
end

-- The nearest vendor who repairs within `radius` yards of a map spot on foot (ns.ShortWalk in
-- Travel.lua: the same side of a city's gate, no mountain on the way, into another zone only
-- through a crossing). 21/11/2026: in the Badlands the stop sent you to Yuka Screwspigot, 291
-- yards away in a straight line but in the Burning Steppes, over the mountains.
local function Nearest(mapID, x, y, radius)
  local north, west, continent = Api.MapToWorld(mapID, x / 100, y / 100)
  if not (north and ns.ShortWalk) then return nil end
  local best, bestDistance
  for _, vendor in ipairs(Mine()) do
    local vNorth, vWest, vContinent = World(vendor)
    -- (the straight line first: the way on foot is never shorter)
    if vNorth and vContinent == continent and (vNorth - north) ^ 2 + (vWest - west) ^ 2 <= radius * radius then
      local d = ns.ShortWalk(mapID, x, y, vendor.mapID, vendor.x, vendor.y, radius)
      if d and (not bestDistance or d < bestDistance) then best, bestDistance = vendor, d end
    end
  end
  return best
end

-- A vendor who repairs close to a spot (a stop; x, y in percent), when you need one.
function ns.VendorOnTheWay(mapID, x, y)
  local need = Need()
  if not (need and mapID and x and y) then return nil end
  local vendor = Nearest(mapID, x, y, VENDOR_NEAR)
  local target = vendor and Target(vendor, need) or nil
  if target then target.onWay = "vendor" end -- (skipped with the link under it: UI.lua)
  return target
end

-- The vendors nearest in a straight line to a spot (x, y in 0..1) on its continent, added to
-- `pool` once each (`seen`).
local function AddNearest(pool, seen, mapID, x, y)
  local north, west, continent = Api.MapToWorld(mapID, x, y)
  if not north then return end
  local near = {}
  for _, vendor in ipairs(Mine()) do
    local vNorth, vWest, vContinent = World(vendor)
    if vNorth and vContinent == continent then
      near[#near + 1] = { vendor = vendor, d = (vNorth - north) ^ 2 + (vWest - west) ^ 2 }
    end
  end
  table.sort(near, function(a, b) return a.d < b.d end)
  for i = 1, math.min(#near, TRIP_CANDIDATES) do
    local vendor = near[i].vendor
    if not seen[vendor] then
      seen[vendor] = true
      pool[#pool + 1] = vendor
    end
  end
end

-- The trip you asked for: the vendor who repairs with the shortest way there (flights, tram,
-- boats) and back to the guide's step, from where you are (ns.SideTripCost: the hearthstone
-- weighed with its keep). Of the TRIP_CANDIDATES nearest in a straight line to you and to the
-- step (every one of yours when none is on those continents). Kept in GuideMeCharDB.vendorTrip
-- (the NPC) until you open a vendor or the need goes.
-- 19/11/2026: from Riverglades with full bags it chose Jutak in Booty Bay by the stone (1 min
-- without the keep), with three vendors in Riverglades and the quests there.
function ns.StartVendorTrip()
  local need = Need(true)
  local mapID = Api.GetPlayerMapID()
  local px, py
  if mapID then px, py = Api.GetPlayerPosition(mapID) end
  if not (need and px and ns.SideTripCost) then return end
  local backMap, backX, backY = ns.SideTripBack()
  local pool, seen = {}, {}
  AddNearest(pool, seen, mapID, px, py)
  if backMap then AddNearest(pool, seen, backMap, backX, backY) end
  if #pool == 0 then pool = Mine() end
  local best, bestCost
  for _, vendor in ipairs(pool) do
    local cost = ns.SideTripCost(mapID, px, py, vendor.mapID, vendor.x / 100, vendor.y / 100, backMap, backX, backY)
    if cost and (not bestCost or cost < bestCost) then best, bestCost = vendor, cost end
  end
  if not best then return end
  ns.charDB.vendorTrip = best.npc
  ns.Refresh()
end

-- Back to the guide; `wait`: and no reminder until the next level.
function ns.StopVendorTrip(wait)
  if not ns.charDB then return end
  ns.charDB.vendorTrip = nil
  if wait then ns.charDB.vendorWait = Api.GetPlayerLevel() end
  ns.Refresh()
end

-- The vendor you are going to, as a target, while the trip is on and you still need one.
function ns.VendorTrip()
  local npc = ns.charDB and ns.charDB.vendorTrip
  if not npc then return nil end
  local need = Need(true)
  local vendor = need and ByNpc(npc)
  if not vendor then
    ns.charDB.vendorTrip = nil
    return nil
  end
  return Target(vendor, need, true)
end

-- The first of the guide's next steps with a vendor who repairs close by: its stop number, or nil.
local aheadKey, aheadStop
local function Ahead(state)
  local guide = state.guide
  if not (guide and state.index) then return nil end
  local key = guide.id .. ":" .. state.index
  if key == aheadKey then return aheadStop end
  aheadKey, aheadStop = key, nil
  local _, stopOf = ns.GetStops(guide)
  for k = state.index + 1, math.min(#guide.steps, state.index + AHEAD_STEPS) do
    local step = guide.steps[k]
    if step.x and step.y and state.status[k] == ns.PENDING and Nearest(ns.StepMap(guide, step), step.x, step.y, VENDOR_NEAR) then
      aheadStop = stopOf and stopOf[k]
      break
    end
  end
  return aheadStop
end

-- The line under the stop: { label, text, vendor = true } when your gear is very worn or your
-- bags are full and no vendor is on the way; nil otherwise. A click goes to the nearest one now
-- (StartVendorTrip); a right click waits for the next level.
function ns.VendorReminder(state)
  if not (state and state.guide and state.step) or state.inInstance or state.trainer then return nil end
  local need = Need()
  if not (need and need.urgent) or #Mine() == 0 then return nil end
  local stop = Ahead(state)
  local label, text
  if need.kind == "repair" then
    label = L.VENDOR_LABEL_REPAIR
    local what = need.broken > 0 and L.VENDOR_ROW_BROKEN:format(need.broken) or L.VENDOR_ROW_WORN:format(need.percent)
    text = stop and L.VENDOR_ROW_AHEAD:format(what, stop) or what
  else
    label = L.VENDOR_LABEL_BAGS
    local what = L.VENDOR_ROW_FREE:format(need.free)
    text = stop and L.VENDOR_ROW_AHEAD:format(what, stop) or what
  end
  return { label = label, text = text, vendor = true }
end

-- Watching your gear and bags: the guide is worked out again when what you need changes.
local needKey = ""
local function CheckNeed()
  local need = Need()
  local key = need and (need.kind .. (need.urgent and "!" or "") .. (need.kind == "bags" and need.free or need.broken)) or ""
  if key ~= needKey then
    needKey = key
    if ns.RefreshSoon then ns.RefreshSoon() end
  end
end

-- At the vendor ---------------------------------------------------------------------------

local atVendor -- { npc, canRepair } while the vendor's window is open

local events = CreateFrame("Frame")
for _, event in ipairs({ "MERCHANT_SHOW", "MERCHANT_CLOSED", "BAG_UPDATE_DELAYED", "PLAYER_ENTERING_WORLD",
  "QUEST_TURNED_IN", "UPDATE_INVENTORY_DURABILITY", "PLAYER_LEVEL_UP" }) do
  pcall(events.RegisterEvent, events, event)
end

events:SetScript("OnEvent", function(_, event)
  if event == "MERCHANT_SHOW" then
    local kind, id = Api.GetDialogTarget()
    atVendor = { npc = kind == "npc" and id or nil, canRepair = Api.CanMerchantRepair() }
    log = { sold = 0, soldCopper = 0, repairedCopper = 0, kept = {}, keptCount = 0 }
    -- You are at a vendor who helps (one who repairs, or any one for full bags): the trip is over.
    local need = Need(true)
    if ns.charDB and ns.charDB.vendorTrip and (atVendor.canRepair or (need and need.kind == "bags")) then
      ns.charDB.vendorTrip = nil
      if ns.RefreshSoon then ns.RefreshSoon() end
    end
    if Api.IsShiftKeyDown() then
      log.skipped = true
      Changed()
      return
    end
    if ns.GetSetting("autoRepair") then log.repairedCopper = Api.RepairAll() or 0 end
    -- For /gm debug: the greys seen as the window opened, and whether the game had shown it yet.
    log.greysSeen = #Api.GetJunkItems()
    log.windowShown = _G.MerchantFrame and _G.MerchantFrame:IsShown() and true or false
    if ns.GetSetting("sellJunk") then
      -- (a moment later: the game shows its window and fills the vendor's list after the event)
      selling = true
      Api.After(0.2, SellBatch)
    end
    Changed()
  elseif event == "MERCHANT_CLOSED" then
    selling = false
    -- A vendor that could have helped and didn't (no money, nothing to sell): no more on the way
    -- this level (a moment later: the repair and the sales take a little to show).
    local visit = atVendor
    atVendor = nil
    Api.After(1, function()
      local need = Need()
      if visit and need and (need.kind == "bags" or visit.canRepair) and ns.charDB then
        ns.charDB.vendorWait = Api.GetPlayerLevel()
      end
      CheckNeed()
    end)
  elseif event == "QUEST_TURNED_IN" then
    -- (the game marks the quest done a moment later)
    Api.After(1, CountLeftovers)
  elseif event == "UPDATE_INVENTORY_DURABILITY" or event == "PLAYER_LEVEL_UP" then
    CheckNeed()
  else
    CountFree()
    CountLeftovers()
    CheckNeed()
  end
end)

-- The open vendor: { npc, canRepair } or nil.
function ns.AtVendor() return atVendor end

ns.OnSettingChanged(function(key)
  if key == "vendorOnWay" then needKey = "" end
end)

-- For /gm debug.
function ns.VendorDebugInfo()
  local left = {}
  for _, item in ipairs(leftovers) do left[#left + 1] = item.itemID end
  local kept = {}
  for itemID in pairs(log.kept or {}) do kept[#kept + 1] = itemID end
  local noUse = {}
  for _, item in ipairs(Api.IsMerchantOpen() and ns.NoUseItems() or {}) do noUse[#noUse + 1] = item.itemID .. ":" .. item.why end
  local need = Need(true)
  local state = ns.current or {}
  return { freeSlots = free, sold = log.sold, soldCopper = log.soldCopper, repairedCopper = log.repairedCopper,
    keptGreys = table.concat(kept, " "), skipped = log.skipped, greysSeen = log.greysSeen, windowShown = log.windowShown,
    greysNow = #Api.GetJunkItems(),
    questItems = ns.questItems and true or false, questNeeds = ns.questNeeds and true or false,
    leftovers = table.concat(left, " "), noUse = table.concat(noUse, " "),
    durability = Api.GetDurability(), need = need, repairers = #Mine(),
    trip = ns.charDB and ns.charDB.vendorTrip, wait = ns.charDB and ns.charDB.vendorWait,
    onTheWay = state.trainer and state.trainer.title and state.trainer.npc }
end
