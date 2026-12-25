-- guide.me: full bags (22/11/2026, the user's call). Three helpers in
-- Vendor and bags > Bags, nothing said in the chat:
--
--  * Delete junk to fit the loot (`deleteJunkForLoot`, 09/12/2026, OFF by default: it deletes).
--    Only when an item of the loot window doesn't fit AND it is worth it: a quest item, or gear
--    better for you (ns.ItemVerdict). Then the cheapest grey item goes and that item is looted.
--    What may go is checked hard: grey (quality 0) by the bag and by the item itself, never a
--    quest item (class 12 or one of ns.questItems), one a quest of the guide still needs
--    (ns.ItemKeptFor), one the guide buys, or a profession tool. The game deletes only on a key
--    press or click of yours: on the click on the loot item (a hook on LootSlot runs inside it)
--    or on your next click in the world or key press. The stop says what went (ns.BagsDeleted).
--  * Open what opens (`openContainers`): a clam, a satchel, a pouch (the bag's "has loot"), on
--    your next click in the world or key press, one at a time, out of a fight, with two slots
--    free for what is inside, and no vendor, bank, mail, trade or auction window open. A box
--    still locked stays (its tooltip says Locked).
--  * Ammo in one stack (`sortAmmo`): in a quiver or ammo pouch, partial stacks of the same
--    arrows or bullets go onto the first one, so the pouch keeps its slots.

local _, ns = ...
local Api, L = ns.Api, ns.L

local OPEN_EVERY = 1 -- seconds between two openings
local DELETED_SHOWN = 30 -- seconds the stop says what went
local QUEST_CLASS = 12

local lootOpen = false
local blocking = {} -- windows open that an opening would get in the way of
local lastOpen, opening = 0, nil -- (the slot just opened: an error right after it marks the item)
local noOpen = {} -- items the game wouldn't open this session (a box still locked)
local taking = false -- our own LootSlot is running: the hook on it leaves it alone
local pendingLoot = false -- the game said "inventory full" while looting: room waits for your next click
local deleted -- { link, count, loot (the link of what it made room for), at }

-- Deleting junk to fit the loot ---------------------------------------------------------

-- A grey item that may go: quality 0 by the bag and the item, and nothing the guide counts on.
local function MayGo(itemID)
  if not itemID then return false end
  local info = Api.GetItemInfo(itemID)
  if not info or info.quality ~= 0 then return false end
  local instant = Api.GetItemInfoInstant(itemID)
  if instant and instant.classID == QUEST_CLASS then return false end
  if ns.questItems and ns.questItems[itemID] then return false end
  if ns.IsToolItem and ns.IsToolItem(itemID) then return false end
  if ns.ItemKeptFor and ns.ItemKeptFor(itemID) then return false end
  if ns.BoughtByGuide and ns.BoughtByGuide(itemID) then return false end
  return true
end

-- The cheapest grey item that may go: { bag, slot, itemID, value }, or nil.
local function CheapestGrey()
  local best
  for _, item in ipairs(Api.GetJunkItems()) do
    if MayGo(item.itemID) and not (best and best.value <= item.value) then best = item end
  end
  return best
end
ns.BagsCheapestGrey = CheapestGrey -- (for /gm debug and the tests)

-- Whether a loot item is worth deleting junk for: a quest item, or gear better for you. Never a
-- grey item itself.
local function WorthRoom(item)
  if not item or not item.itemID then return false end
  local info = Api.GetItemInfo(item.link or item.itemID)
  if info and info.quality == 0 then return false end
  if item.isQuest then return "quest" end
  local instant = Api.GetItemInfoInstant(item.itemID)
  if instant and instant.classID == QUEST_CLASS then return "quest" end
  if ns.questItems and ns.questItems[item.itemID] then return "quest" end
  if ns.ItemKeptFor and ns.ItemKeptFor(item.itemID) then return "quest" end
  local verdict = ns.ItemVerdict and ns.ItemVerdict(item.link)
  if verdict and verdict.better and not verdict.level then return "better" end
  return false
end

-- The first loot slot worth making room for, or nil.
local function WantedLootSlot()
  for slot = 1, Api.GetNumLootItems() do
    local item = Api.GetLootSlotItem(slot)
    if WorthRoom(item) then return slot, item end
  end
end

-- Deletes the cheapest grey item (from a key press or click of yours) for a loot item. True
-- when one went.
local function MakeRoom(lootItem)
  if not ns.GetSetting("deleteJunkForLoot") or Api.InCombatLockdown() then return false end
  local item = CheapestGrey()
  if not item then return false end
  local link = Api.GetContainerItemLink(item.bag, item.slot)
  local count = 1
  for _, s in ipairs(Api.GetBagSlots()) do
    if s.bag == item.bag and s.slot == item.slot then count = s.count end
  end
  if not Api.DeleteBagItem(item.bag, item.slot) then return false end
  deleted = { link = link, count = count, loot = lootItem and lootItem.link, at = Api.GetTime() }
  if ns.db then
    ns.db.bagLog = ns.db.bagLog or {}
    table.insert(ns.db.bagLog, 1, { what = "deleted", item = item.itemID, count = count, value = item.value,
      loot = lootItem and lootItem.itemID, at = time() })
    while #ns.db.bagLog > 30 do table.remove(ns.db.bagLog) end
  end
  if ns.RefreshSoon then ns.RefreshSoon() end
  return true
end

-- The item just deleted to make room, for the stop ("Apagou X para caber Y"): link, count, the
-- loot's link; or nil.
function ns.BagsDeleted()
  if not deleted or Api.GetTime() - deleted.at > DELETED_SHOWN then return nil end
  return deleted.link, deleted.count, deleted.loot
end

-- Room for the loot item worth it, then loot it. True when something went.
local function Take(slot)
  taking = true
  Api.LootSlot(slot)
  taking = false
end

local function RoomForLoot(onlySlot)
  local slot, item
  if onlySlot then
    item = Api.GetLootSlotItem(onlySlot)
    if WorthRoom(item) then slot = onlySlot end
  else
    slot, item = WantedLootSlot()
  end
  if not slot then return false end
  local free = Api.GetFreeBagSlots()
  if free and free > 0 then Take(slot) return false end -- (room already: just loot it)
  if not MakeRoom(item) then return false end
  Take(slot)
  return true
end

-- What opens in your bags, the first one not tried yet: { bag, slot, itemID }, or nil.
local function Openable()
  for _, s in ipairs(Api.GetBagSlots()) do
    if s.hasLoot and not s.locked and not noOpen[s.itemID] then
      return s
    end
  end
end

local function MayOpen()
  if not ns.GetSetting("openContainers") or Api.InCombatLockdown() or lootOpen or next(blocking) then return false end
  if Api.GetTime() - lastOpen < OPEN_EVERY then return false end
  local free = Api.GetFreeBagSlots()
  return free and free >= 2
end

-- A key press or a click of yours: what waits for one.
local function OnInput()
  if pendingLoot and lootOpen and ns.GetSetting("deleteJunkForLoot") then
    pendingLoot = false
    RoomForLoot()
  end
  if MayOpen() then
    local s = Openable()
    if s then
      lastOpen = Api.GetTime()
      opening = s.itemID
      Api.OpenBagItem(s.bag, s.slot)
    end
  end
end

-- Partial stacks of the same ammo in a quiver or ammo pouch, the later one onto the first.
local function SortAmmo()
  if not ns.GetSetting("sortAmmo") or Api.InCombatLockdown() then return end
  local first = {}
  for _, s in ipairs(Api.GetBagSlots()) do
    if s.family == 1 or s.family == 2 then
      local info = Api.GetItemInfo(s.itemID)
      local maxStack = info and info.stack
      if maxStack and s.count < maxStack and not s.locked then
        local earlier = first[s.itemID]
        if earlier then
          Api.MoveBagItem(s.bag, s.slot, earlier.bag, earlier.slot)
          return -- (one move at a time: the slots stay locked until the game answers)
        end
        first[s.itemID] = s
      end
    end
  end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("LOOT_OPENED")
events:RegisterEvent("LOOT_CLOSED")
events:RegisterEvent("UI_ERROR_MESSAGE")
events:RegisterEvent("BAG_UPDATE_DELAYED")
for _, event in ipairs({ "MERCHANT_SHOW", "MERCHANT_CLOSED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "MAIL_SHOW",
  "MAIL_CLOSED", "TRADE_SHOW", "TRADE_CLOSED", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED" }) do
  pcall(events.RegisterEvent, events, event)
end
local OPENS = { MERCHANT_SHOW = "merchant", BANKFRAME_OPENED = "bank", MAIL_SHOW = "mail", TRADE_SHOW = "trade",
  AUCTION_HOUSE_SHOW = "auction" }
local CLOSES = { MERCHANT_CLOSED = "merchant", BANKFRAME_CLOSED = "bank", MAIL_CLOSED = "mail", TRADE_CLOSED = "trade",
  AUCTION_HOUSE_CLOSED = "auction" }

events:SetScript("OnEvent", function(_, event, ...)
  if event == "PLAYER_LOGIN" then
    -- The loot window's item clicked with the bags full: room is made in the same click (the
    -- game's "inventory full" comes later, so the bags are looked at here).
    Api.HookLootSlot(function(slot)
      if taking or not (lootOpen and ns.GetSetting("deleteJunkForLoot")) then return end
      local free = Api.GetFreeBagSlots()
      if not (pendingLoot or (free and free == 0)) then return end
      local item = Api.GetLootSlotItem(slot)
      if not item or (Api.GetItemCount(item.itemID) or 0) > 0 then
        -- (one more of something you carry may stack: wait for the game to say it doesn't fit)
        if not pendingLoot then return end
      end
      if RoomForLoot(slot) then pendingLoot = false end
    end)
    -- Your clicks in the world and your key presses.
    if WorldFrame then WorldFrame:HookScript("OnMouseDown", OnInput) end
    local keys = CreateFrame("Frame")
    keys:EnableKeyboard(true)
    pcall(keys.SetPropagateKeyboardInput, keys, true) -- (not in a fight: the game refuses it there)
    keys:SetScript("OnKeyDown", OnInput)
  elseif event == "LOOT_OPENED" then
    lootOpen = true
    -- (it did open: whatever else went wrong in that second wasn't about it)
    if opening and Api.GetTime() - lastOpen < 1 then noOpen[opening], opening = nil, nil end
  elseif event == "LOOT_CLOSED" then
    lootOpen, pendingLoot = false, false
  elseif event == "UI_ERROR_MESSAGE" then
    -- (the message is the second value in the newer client, the first in the older)
    local a, b = ...
    local message = type(b) == "string" and b or a
    -- (an "inventory full" right after a deletion is the answer to the try before it)
    local justDeleted = deleted and Api.GetTime() - deleted.at < 2
    if lootOpen and message == _G.ERR_INV_FULL and not justDeleted and ns.GetSetting("deleteJunkForLoot")
      and WantedLootSlot() then
      pendingLoot = true
    end
    -- an error right after an opening: the game won't open that item now (a box still locked)
    if opening and Api.GetTime() - lastOpen < 1 then noOpen[opening] = true end
  elseif event == "BAG_UPDATE_DELAYED" then
    opening = nil
    SortAmmo()
  elseif OPENS[event] then
    blocking[OPENS[event]] = true
  elseif CLOSES[event] then
    blocking[CLOSES[event]] = nil
  end
end)
