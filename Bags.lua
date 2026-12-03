-- guide.me: full bags (22/11/2026, the user's call). Three helpers in
-- Vendor and bags > Bags, nothing said in the chat:
--
--  * Make room for the loot (`autoDeleteJunk`, off by default: it deletes): when an item of the
--    loot window doesn't fit, the cheapest grey item in your bags goes and the item is looted.
--    Never a quest item, one a quest of the guide still needs (ns.ItemKeptFor) or a tool. The
--    game deletes only on a key press or click of yours: on the click on the loot window's item
--    (a hook on LootSlot runs inside it) or on your next click in the world or key press. The
--    stop says what went for a while (ns.BagsDeleted).
--  * Open what opens (`openContainers`): a clam, a satchel, a pouch (the bag's "has loot"), on
--    your next click in the world or key press, one at a time, out of a fight, with two slots
--    free for what is inside, and no vendor, bank, mail, trade or auction window open. A box
--    still locked stays (its tooltip says Locked).
--  * Ammo in one stack (`sortAmmo`): in a quiver or ammo pouch, partial stacks of the same
--    arrows or bullets go onto the first one, so the pouch keeps its slots.

local _, ns = ...
local Api, L = ns.Api, ns.L

local TOOLS = { [2901] = true, [7005] = true, [5956] = true, [6219] = true, [6256] = true } -- pick, skinning knife, hammer, wrench, pole
local OPEN_EVERY = 1 -- seconds between two openings
local DELETED_SHOWN = 20 -- seconds the stop says what went

local lootOpen, pendingDelete = false, false
local blocking = {} -- windows open that an opening would get in the way of
local lastOpen, opening = 0, nil -- (the slot just opened: an error right after it marks the item)
local noOpen = {} -- items the game wouldn't open this session (a box still locked)
local deleted -- { link, count, at }

-- The cheapest grey item that may go: { bag, slot, link, count, value }, or nil.
local function CheapestGrey()
  local best
  for _, item in ipairs(Api.GetJunkItems()) do
    if not TOOLS[item.itemID] and not (ns.ItemKeptFor and ns.ItemKeptFor(item.itemID))
      and not (best and best.value <= item.value) then
      best = item
    end
  end
  return best
end

-- Deletes the cheapest grey item (from a key press or click of yours). True when one went.
local function MakeRoom()
  local item = CheapestGrey()
  if not item then return false end
  local link = Api.GetContainerItemLink(item.bag, item.slot)
  local count = 1
  for _, s in ipairs(Api.GetBagSlots()) do
    if s.bag == item.bag and s.slot == item.slot then count = s.count end
  end
  if not Api.DeleteBagItem(item.bag, item.slot) then return false end
  deleted = { link = link, count = count, value = item.value, at = Api.GetTime() }
  if ns.db then
    ns.db.bagLog = ns.db.bagLog or {}
    table.insert(ns.db.bagLog, 1, { what = "deleted", item = item.itemID, count = count, value = item.value, at = time() })
    while #ns.db.bagLog > 30 do table.remove(ns.db.bagLog) end
  end
  if ns.RefreshSoon then ns.RefreshSoon() end
  return true
end

-- The item just deleted to make room, for the stop ("Apagou X para caber o saque"), or nil.
function ns.BagsDeleted()
  if not deleted or Api.GetTime() - deleted.at > DELETED_SHOWN then return nil end
  return deleted.link, deleted.count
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
  if pendingDelete and ns.GetSetting("autoDeleteJunk") then
    pendingDelete = false
    if MakeRoom() and lootOpen then
      for slot = Api.GetNumLootItems(), 1, -1 do Api.LootSlot(slot) end
    end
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
    -- The loot window's item clicked: when it didn't fit, room is made in the same click.
    Api.HookLootSlot(function(slot)
      if not (ns.GetSetting("autoDeleteJunk") and pendingDelete) then return end
      pendingDelete = false
      if MakeRoom() then Api.LootSlot(slot) end
    end)
    -- Your clicks in the world and your key presses.
    if WorldFrame then WorldFrame:HookScript("OnMouseDown", OnInput) end
    local keys = CreateFrame("Frame")
    keys:EnableKeyboard(true)
    pcall(keys.SetPropagateKeyboardInput, keys, true) -- (not in a fight: the game refuses it there)
    keys:SetScript("OnKeyDown", OnInput)
  elseif event == "LOOT_OPENED" then
    lootOpen = true
  elseif event == "LOOT_CLOSED" then
    lootOpen, pendingDelete = false, false
  elseif event == "UI_ERROR_MESSAGE" then
    -- (the message is the second value in the newer client, the first in the older)
    local a, b = ...
    local message = type(b) == "string" and b or a
    if lootOpen and message == _G.ERR_INV_FULL then pendingDelete = true end
    -- an error right after an opening: the game won't open that item now (a box still locked)
    if opening and Api.GetTime() - lastOpen < 1 then noOpen[opening] = true end
    opening = nil
  elseif event == "BAG_UPDATE_DELAYED" then
    opening = nil
    SortAmmo()
  elseif OPENS[event] then
    blocking[OPENS[event]] = true
  elseif CLOSES[event] then
    blocking[CLOSES[event]] = nil
  end
end)
