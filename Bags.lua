-- guide.me: full bags (22/11/2026, the user's call). Two helpers in
-- Vendor and bags > Bags, nothing said in the chat:
--
--  * Open what opens (`openContainers`): a clam, a satchel, a pouch (the bag's "has loot"), on
--    your next click in the world or key press, one at a time, out of a fight, with two slots
--    free for what is inside, and no vendor, bank, mail, trade or auction window open. A box
--    still locked stays (its tooltip says Locked).
--  * Ammo in one stack (`sortAmmo`): in a quiver or ammo pouch, partial stacks of the same
--    arrows or bullets go onto the first one, so the pouch keeps its slots.

local _, ns = ...
local Api, L = ns.Api, ns.L

local OPEN_EVERY = 1 -- seconds between two openings

local lootOpen = false
local blocking = {} -- windows open that an opening would get in the way of
local lastOpen, opening = 0, nil -- (the slot just opened: an error right after it marks the item)
local noOpen = {} -- items the game wouldn't open this session (a box still locked)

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
    -- Your clicks in the world and your key presses.
    if WorldFrame then WorldFrame:HookScript("OnMouseDown", OnInput) end
    local keys = CreateFrame("Frame")
    keys:EnableKeyboard(true)
    pcall(keys.SetPropagateKeyboardInput, keys, true) -- (not in a fight: the game refuses it there)
    keys:SetScript("OnKeyDown", OnInput)
  elseif event == "LOOT_OPENED" then
    lootOpen = true
  elseif event == "LOOT_CLOSED" then
    lootOpen = false
  elseif event == "UI_ERROR_MESSAGE" then
    -- (the message is the second value in the newer client, the first in the older)
    local a, b = ...
    local message = type(b) == "string" and b or a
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
