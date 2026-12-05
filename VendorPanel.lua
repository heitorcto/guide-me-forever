-- guide.me: beside the vendor's window and in your bags (14/11/2026, a guild member's wish for
-- selling greys; the rest came with it). The logic is in Vendor.lua.
--
-- Under the vendor's window (on its right when the screen has no room below), a small panel
-- (setting vendorPanel), only when it has something to say:
--   what guide.me did when the window opened: sold your greys, repaired, and kept the greys a
--     quest of the guide still needs. Nothing goes to the chat, so this is where you see it, and
--     the tooltip says where the options are.
--   the guide's purchases at this vendor ("Buy 7 Shiny Red Apple"): a click buys what is
--     missing; the item is framed in silver in the vendor's list, with how many.
--   a button that sells the gear that is no use to you (bound to you; your class never uses it
--     or it is much worse than yours: ns.NoUseItems), with the list in its tooltip. Never on its
--     own: a click of yours, 12 at most, so all of it is on the vendor's buyback tab.
-- In the bags and in any item's tooltip (setting keepQuestItems): an item a quest of your guides
-- still needs gets a small quest mark on its icon and "Keep: X needs it" in its tooltip.
-- Like the talent and profession windows' (Talents.lua, Crafting.lua), what we draw hangs from
-- UIParent, never inside the game's window.

local _, ns = ...
local L, Api = ns.L, ns.Api

local PANEL_WIDTH = 300
local GAP = 6
local TOP = 34 -- the title band and a little room
local PURCHASES = 3 -- rows for the guide's purchases
local HIGH_LEVEL = 2000 -- above the window's art
local TIP_ITEMS = 12 -- items named in the sell button's tooltip

local QUEST_CODE = "|cffffd100"

-- The panel ------------------------------------------------------------------------------

local panel

local function Above(frame, window)
  frame:SetFrameStrata(window:GetFrameStrata())
  frame:SetFrameLevel(math.min(9000, math.max(window:GetFrameLevel() + 50, HIGH_LEVEL)))
end

local function NewRow(index)
  local C = ns.COLORS
  local row = CreateFrame("Button", nil, panel)
  row:SetSize(PANEL_WIDTH - 8, 40) -- (the height follows its text: Update)
  row.background = ns.RoundedRect(row, 3, C.none)
  row.mark = row:CreateTexture(nil, "ARTWORK")
  row.mark:SetSize(12, 12)
  row.mark:SetPoint("TOPLEFT", 9, -5)
  row.name = ns.Text(row, 12, C.text)
  row.name:SetPoint("TOPLEFT", 28, -4)
  row.name:SetPoint("RIGHT", row, "RIGHT", -8, 0)
  row.detail = ns.Text(row, 11, C.dim)
  row.detail:SetPoint("TOPLEFT", 28, -20)
  row.detail:SetPoint("RIGHT", row, "RIGHT", -8, 0)
  row.detail:SetSpacing(1)
  row:SetScript("OnEnter", function(self)
    if self.OnClickRow then self.background:SetColor(unpack(ns.COLORS.current)) end
    if self.Tooltip then
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      self:Tooltip(GameTooltip)
      GameTooltip:Show()
    end
  end)
  row:SetScript("OnLeave", function(self)
    self.background:SetColor(unpack(ns.COLORS.none))
    GameTooltip:Hide()
  end)
  row:SetScript("OnClick", function(self)
    if self.OnClickRow then
      GameTooltip:Hide()
      self:OnClickRow()
    end
  end)
  row:Hide()
  return row
end

local function MakePanel()
  local C = ns.COLORS
  -- (named GuideMe..., so the themes paint it: Themes.lua)
  panel = CreateFrame("Frame", "GuideMeVendorPanel", UIParent)
  panel:SetWidth(PANEL_WIDTH)
  panel:EnableMouse(true)
  panel:SetFrameStrata("HIGH")
  panel:Hide()
  ns.EdgedRect(panel, 8, C.window)
  ns.TopBand(panel, 28, 8, C.header, 1)
  panel.title = ns.Text(panel, 12, C.text, nil, ns.DISPLAY_FONT)
  panel.title:SetPoint("TOPLEFT", 12, -8)
  panel.title:SetText(L.VENDOR_TITLE)
  panel.rows = {}
  for i = 1, PURCHASES + 2 do panel.rows[i] = NewRow(i) end
end

-- How far things stick out of the window's right side, in the window's own scale.
local function SideOverhang(window)
  local right = window:GetRight()
  if not (right and window.GetChildren) then return 0 end
  local most = 0
  for _, child in ipairs({ window:GetChildren() }) do
    local childRight = child.IsShown and child:IsShown() and child.GetRight and child:GetRight()
    if childRight and childRight > right + 1 then most = math.max(most, childRight - right) end
  end
  return most
end

-- How far things hang below the window's bottom (the vendor's Merchant and Buyback tabs), in the
-- window's own scale: 0 when nothing does. (14/11/2026, in the game: the panel started right
-- under the window, and the tabs covered its title.)
local function BottomOverhang(window)
  local bottom = window:GetBottom()
  if not (bottom and window.GetChildren) then return 0 end
  local most = 0
  for _, child in ipairs({ window:GetChildren() }) do
    local childBottom = child.IsShown and child:IsShown() and child.GetBottom and child:GetBottom()
    if childBottom and childBottom < bottom - 1 then most = math.max(most, bottom - childBottom) end
  end
  return math.min(most, 60) -- (a frame that wanders far below isn't the window's)
end

-- Under the window and its tabs (its left corner), or on its right, level with its bottom, when
-- there is no room below. Returns "below" or "side".
local function Place(window, height)
  Above(panel, window)
  panel:ClearAllPoints()
  local scale = window:GetEffectiveScale() / UIParent:GetEffectiveScale()
  local below = BottomOverhang(window)
  local room = ((window:GetBottom() or 0) - below) * scale - GAP
  if room >= height then
    panel:SetPoint("TOPLEFT", window, "BOTTOMLEFT", 0, -(below + GAP))
    return "below"
  end
  panel:SetPoint("BOTTOMLEFT", window, "BOTTOMRIGHT", SideOverhang(window) + GAP, 0)
  return "side"
end

-- The item's name (the game's, else the guide's dictionary), without its colour.
local function ItemName(guide, itemID)
  if guide and ns.ItemName then return ns.ItemName(guide, itemID) end
  local info = Api.GetItemInfo(itemID)
  return info and info.name or ("#" .. itemID)
end

-- What each row says and does --------------------------------------------------------------

-- What guide.me did when the window opened: { name, detail } or nil.
local function ReceiptText()
  local log = ns.VendorReceipt and ns.VendorReceipt()
  if not log then return nil end
  if log.skipped then return L.VENDOR_SKIPPED, L.VENDOR_SKIPPED_DETAIL end
  local name
  local details = {}
  if log.sold > 0 then
    local money = Api.MoneyText(log.soldCopper)
    name = log.sold == 1 and L.VENDOR_SOLD_ONE:format(money) or L.VENDOR_SOLD:format(log.sold, money)
    if log.repairedCopper > 0 then details[#details + 1] = L.VENDOR_REPAIRED:format(Api.MoneyText(log.repairedCopper)) end
  elseif log.repairedCopper > 0 then
    name = L.VENDOR_REPAIRED:format(Api.MoneyText(log.repairedCopper))
  end
  if log.keptCount > 0 then
    local names = {}
    for itemID in pairs(log.kept) do
      if #names < 2 then
        local info = Api.GetItemInfo(itemID)
        names[#names + 1] = info and info.name or ("#" .. itemID)
      end
    end
    table.sort(names)
    local list = #names == 1 and names[1] or L.LIST_AND:format(names[1], names[2])
    if log.keptCount > #names then list = list .. L.LEFTOVER_MORE:format(log.keptCount - #names) end
    details[#details + 1] = L.VENDOR_KEPT:format(list)
    name = name or L.VENDOR_NOTHING_SOLD
  end
  if not name then return nil end
  return name, #details > 0 and table.concat(details, "\n") or nil
end

local function SetMark(row, texture, color)
  row.mark:SetTexture(texture)
  if color then row.mark:SetVertexColor(unpack(color)) else row.mark:SetVertexColor(1, 1, 1, 1) end
end

local function ShowRow(row, y)
  -- As tall as its text (a long item name can take two lines): the next one goes below.
  local nameHeight = math.max(14, row.name:GetStringHeight() or 14)
  row.detail:ClearAllPoints()
  row.detail:SetPoint("TOPLEFT", 28, -(6 + nameHeight))
  row.detail:SetPoint("RIGHT", row, "RIGHT", -8, 0)
  local detailHeight = row.detail:IsShown() and (row.detail:GetText() or "") ~= "" and (math.max(13, row.detail:GetStringHeight() or 13) + 2) or 0
  local height = 6 + nameHeight + detailHeight + 6
  row:SetHeight(height)
  row:ClearAllPoints()
  row:SetPoint("TOPLEFT", 4, -y)
  row:Show()
  return y + height + 2
end

local function Update()
  local window = _G.MerchantFrame
  local open = ns.GetSetting("vendorPanel") and window and window:IsShown()
  if not open then
    if panel then panel:Hide() end
    return
  end
  local C = ns.COLORS
  local at = ns.AtVendor and ns.AtVendor()
  local guide = ns.current and ns.current.guide
  local purchases = at and at.npc and ns.GuidePurchases and ns.GuidePurchases(at.npc) or {}
  local noUse = ns.NoUseItems and ns.NoUseItems() or {}
  local receipt, receiptDetail = ReceiptText()
  if not receipt and #purchases == 0 and #noUse == 0 then
    if panel then panel:Hide() end
    return
  end
  if not panel then MakePanel() end
  -- As wide as the vendor's window (within reason): one block with it.
  local scale = window:GetEffectiveScale() / UIParent:GetEffectiveScale()
  local width = math.floor(math.max(PANEL_WIDTH - 20, math.min(PANEL_WIDTH + 100, (window:GetWidth() or PANEL_WIDTH) * scale)) + 0.5)
  panel:SetWidth(width)
  for _, row in ipairs(panel.rows) do row:SetWidth(width - 8) end

  local used, y = 0, TOP
  local function Next()
    used = used + 1
    local row = panel.rows[used]
    row.OnClickRow, row.Tooltip = nil, nil
    return row
  end

  -- What was done.
  if receipt then
    local row = Next()
    SetMark(row, ns.MEDIA .. "check", C.done)
    row.name:SetText(receipt)
    row.detail:SetText(receiptDetail or "")
    row.detail:SetShown(receiptDetail ~= nil)
    row.Tooltip = function(_, tooltip)
      tooltip:AddLine(L.VENDOR_RECEIPT_TOOLTIP, C.text[1], C.text[2], C.text[3], true)
      tooltip:AddLine(L.VENDOR_RECEIPT_TOOLTIP_WHERE:format(L.TAB_VENDOR, L.SECTION_AT_VENDOR), C.dim[1], C.dim[2], C.dim[3], true)
    end
    y = ShowRow(row, y)
  end

  -- The guide's purchases.
  local items = {}
  for _, item in ipairs(#purchases > 0 and Api.GetMerchantItems() or {}) do items[item.itemID] = item end
  local money = Api.GetMoney()
  for i = 1, math.min(#purchases, PURCHASES) do
    local purchase = purchases[i]
    local row = Next()
    SetMark(row, ns.MEDIA .. "plus", C.accent)
    local name = ItemName(purchase.guide or guide, purchase.item)
    row.name:SetText(L.VENDOR_BUY:format(purchase.need, name))
    local sold = items[purchase.item]
    local detail
    if not sold then
      detail = L.VENDOR_BUY_NOT_HERE:format(purchase.have, purchase.count)
    else
      local cost = math.ceil(purchase.need / sold.per) * (sold.price or 0)
      if cost > money then
        detail = L.VENDOR_BUY_NO_MONEY:format(purchase.have, purchase.count, Api.MoneyText(cost))
      else
        detail = L.VENDOR_BUY_DETAIL:format(purchase.have, purchase.count, Api.MoneyText(cost))
        row.OnClickRow = function() ns.BuyGuidePurchase(purchase) end
      end
    end
    row.detail:SetText(detail)
    row.detail:Show()
    y = ShowRow(row, y)
  end

  -- What is no use to you.
  if #noUse > 0 then
    local row = Next()
    SetMark(row, "Interface\\MoneyFrame\\UI-GoldIcon")
    local count = math.min(#noUse, ns.NO_USE_MAX or 12)
    local value = 0
    for i = 1, count do value = value + noUse[i].value end
    row.name:SetText(count == 1 and L.VENDOR_NO_USE_ONE:format(Api.MoneyText(value))
      or L.VENDOR_NO_USE:format(count, Api.MoneyText(value)))
    row.detail:SetText(L.VENDOR_NO_USE_DETAIL)
    row.detail:Show()
    row.OnClickRow = function() ns.SellNoUseItems() end
    row.Tooltip = function(_, tooltip)
      tooltip:AddLine(L.VENDOR_NO_USE_TOOLTIP, C.text[1], C.text[2], C.text[3], true)
      for i = 1, math.min(count, TIP_ITEMS) do
        local item = noUse[i]
        local why = item.why == "class" and L.VENDOR_WHY_CLASS
          or L.VENDOR_WHY_WORSE:format(ns.ItemPercentText(item.verdict) or "")
        tooltip:AddDoubleLine(item.link or ("#" .. item.itemID), why, 1, 1, 1, C.dim[1], C.dim[2], C.dim[3])
      end
      if #noUse > count then tooltip:AddLine(L.VENDOR_NO_USE_MORE:format(#noUse - count), C.dim[1], C.dim[2], C.dim[3], true) end
      tooltip:AddLine(L.VENDOR_NO_USE_BUYBACK, C.dim[1], C.dim[2], C.dim[3], true)
    end
    y = ShowRow(row, y)
  end

  for i = used + 1, #panel.rows do panel.rows[i]:Hide() end
  local height = y + 8
  panel:SetHeight(height)
  panel.placed = Place(window, height)
  panel:Show()
end
ns.UpdateVendorPanel = function() pcall(Update) end

-- The guide's purchases, framed in the vendor's list ---------------------------------------
-- A silver frame around the item's icon and how many to buy on its top left corner (the top
-- right one is the item score's percent, ItemScore.lua).

local ON_BUTTON_LEVEL = 1900
local MAX_MERCHANT_BUTTONS = 12
local buyMarks = {}

local function NewBuyMark()
  local C = ns.COLORS
  local mark = CreateFrame("Frame", nil, UIParent)
  mark:EnableMouse(false)
  mark:Hide()
  mark.outline = mark:CreateTexture(nil, "OVERLAY")
  mark.outline:SetTexture(ns.MEDIA .. "outline")
  mark.outline:SetVertexColor(unpack(C.accent))
  mark.outline:SetAllPoints()
  mark.badge = CreateFrame("Frame", nil, mark)
  mark.badge:SetSize(26, 15)
  mark.badge:EnableMouse(false)
  ns.RoundedRect(mark.badge, 4, C.header)
  mark.badge.text = ns.Text(mark.badge, 10, C.accent, nil, ns.DISPLAY_FONT)
  mark.badge.text:SetJustifyH("CENTER")
  mark.badge.text:SetJustifyV("MIDDLE")
  mark.badge.text:SetPoint("CENTER", 0, 0)
  mark.badge:SetPoint("TOPLEFT", mark, "TOPLEFT", -4, 4)
  return mark
end

local function MerchantIndex(i)
  local perPage = _G.MERCHANT_ITEMS_PER_PAGE or 10
  local page = _G.MerchantFrame and _G.MerchantFrame.page or 1
  return (page - 1) * perPage + i
end

local function UpdateBuyMarks()
  local frame = _G.MerchantFrame
  local wanted = {}
  if ns.GetSetting("vendorPanel") and frame and frame:IsShown() and frame.selectedTab ~= 2 then
    local at = ns.AtVendor and ns.AtVendor()
    for _, purchase in ipairs(at and at.npc and ns.GuidePurchases(at.npc) or {}) do wanted[purchase.item] = purchase.need end
  end
  for i = 1, MAX_MERCHANT_BUTTONS do
    local button = _G["MerchantItem" .. i .. "ItemButton"]
    local need
    if next(wanted) and button and button:IsShown() then
      local index = (button.GetID and button:GetID()) or 0
      if index <= 0 then index = MerchantIndex(i) end
      local link = button.link or Api.GetMerchantItemLink(index)
      local itemID = link and tonumber(link:match("item:(%d+)"))
      need = itemID and wanted[itemID]
    end
    local mark = buyMarks[i]
    if need then
      mark = mark or NewBuyMark()
      buyMarks[i] = mark
      mark:SetParent(button)
      mark:SetFrameStrata(button:GetFrameStrata())
      mark:SetFrameLevel(math.min(9000, math.max(ON_BUTTON_LEVEL, button:GetFrameLevel() + 50)))
      mark:ClearAllPoints()
      mark:SetPoint("TOPLEFT", button, "TOPLEFT", -4, 4)
      mark:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 4, -4)
      local text = L.VENDOR_BUY_BADGE:format(need)
      mark.badge.text:SetText(text)
      mark.badge:SetWidth(math.max(20, mark.badge.text:GetStringWidth() or 0, #text * 6) + 8)
      mark:Show()
    elseif mark then
      mark:Hide()
    end
  end
end

-- Items a quest still needs: the tooltip and the bags ------------------------------------------

local function ItemID(link)
  return type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
end

local function OnItemTooltip(tooltip, link)
  if not ns.GetSetting("keepQuestItems") then return end
  local name = tooltip.GetName and tooltip:GetName()
  if name and (name:find("^ShoppingTooltip") or name == "GuideMeScanTooltip" or name == "GuideMeBagTooltip") then return end
  local ok, kept = pcall(ns.ItemKeptFor, ItemID(link))
  if not (ok and kept) then return end
  local C = ns.COLORS
  tooltip:AddLine(" ")
  tooltip:AddDoubleLine(L.VENDOR_TITLE, L.KEEP_TOOLTIP_RIGHT, 1, 1, 1, C.accent[1], C.accent[2], C.accent[3])
  tooltip:AddLine((#kept > 1 and L.KEEP_TOOLTIP_MANY or L.KEEP_TOOLTIP):format(ns.KeptQuestNames(kept)),
    C.dim[1], C.dim[2], C.dim[3], true)
  tooltip:Show()
end

-- A small dark disk with the quest objective's diamond, in the quest yellow, on the bottom left
-- corner of the icon (the count is on the bottom right).
local keepMarks = {} -- by button
local function NewKeepMark()
  local C = ns.COLORS
  local mark = CreateFrame("Frame", nil, UIParent)
  mark:EnableMouse(false)
  mark:SetSize(15, 15)
  mark.disk = mark:CreateTexture(nil, "OVERLAY")
  mark.disk:SetTexture(ns.MEDIA .. "circle")
  mark.disk:SetAllPoints()
  mark.disk:SetVertexColor(unpack(C.header))
  mark.icon = mark:CreateTexture(nil, "OVERLAY", nil, 1)
  mark.icon:SetTexture(ns.MEDIA .. "objective")
  mark.icon:SetSize(10, 10)
  mark.icon:SetPoint("CENTER")
  mark.icon:SetVertexColor(unpack(C.quest))
  return mark
end

-- (and a trade camp's crate, ProfGuide.lua: the objective's diamond on one to fill, the hand-in's
-- question mark on a sealed one, in silver; 21/11/2026)
local function UpdateKeepMarks()
  local marked = {}
  local keep = ns.GetSetting("keepQuestItems")
  local C = ns.COLORS
  for _, entry in ipairs(Api.GetOpenBagButtons()) do
    local itemID = ItemID(Api.GetContainerItemLink(entry.bag, entry.slot))
    local crate = itemID and ns.CrateKind and ns.CrateKind(itemID)
    if crate or (keep and itemID and ns.questNeeds and ns.questNeeds[itemID] and ns.ItemKeptFor(itemID)) then
      local button = entry.button
      local mark = keepMarks[button] or NewKeepMark()
      keepMarks[button] = mark
      mark.icon:SetTexture(ns.MEDIA .. (crate == "sealed" and "query" or "objective"))
      mark.icon:SetVertexColor(unpack(crate and C.accent or C.quest))
      mark:SetParent(button)
      mark:SetFrameStrata(button:GetFrameStrata())
      mark:SetFrameLevel(math.min(9000, math.max(ON_BUTTON_LEVEL, button:GetFrameLevel() + 50)))
      mark:ClearAllPoints()
      mark:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 1, 1)
      mark:Show()
      marked[button] = true
    end
  end
  for button, mark in pairs(keepMarks) do
    if not marked[button] then mark:Hide() end
  end
end

-- Keeping it current ------------------------------------------------------------------------

local pending = false
local function UpdateSoon()
  if pending then return end
  pending = true
  Api.After(0.2, function()
    pending = false
    Update()
    pcall(UpdateBuyMarks)
    pcall(UpdateKeepMarks)
  end)
end

local bagHook = "-"
local events = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_LOGIN", "MERCHANT_SHOW", "MERCHANT_UPDATE", "MERCHANT_CLOSED", "BAG_UPDATE_DELAYED",
  "PLAYER_MONEY", "QUEST_TURNED_IN", "GET_ITEM_INFO_RECEIVED", "PLAYER_EQUIPMENT_CHANGED" }) do
  pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event, itemID, success)
  -- (only an item guide.me asked for: at the auction house thousands arrive)
  if event == "GET_ITEM_INFO_RECEIVED" and not Api.IsItemWanted(itemID, success) then return end
  if event == "PLAYER_LOGIN" then
    Api.HookItemTooltips(OnItemTooltip)
    Api.HookGlobal("MerchantFrame_UpdateMerchantInfo", function() pcall(UpdateBuyMarks) end)
    bagHook = Api.HookBagUpdates(UpdateSoon)
    return
  end
  if event == "MERCHANT_CLOSED" then
    if panel then panel:Hide() end
    pcall(UpdateBuyMarks)
    return
  end
  UpdateSoon()
end)

-- (the window can close without an event the panel hears: it checks while it is up)
local watch = 0
events:SetScript("OnUpdate", function(_, elapsed)
  if not (panel and panel:IsShown()) then return end
  watch = watch + elapsed
  if watch < 0.5 then return end
  watch = 0
  if not (_G.MerchantFrame and _G.MerchantFrame:IsShown()) then panel:Hide() end
end)

ns.OnSettingChanged(function(key)
  if key == "vendorPanel" or key == "keepQuestItems" then UpdateSoon() end
end)

-- For /gm debug.
function ns.VendorPanelDebugInfo()
  local buyShown = 0
  for _, mark in pairs(buyMarks) do if mark:IsShown() then buyShown = buyShown + 1 end end
  local keepShown = 0
  for _, mark in pairs(keepMarks) do if mark:IsShown() then keepShown = keepShown + 1 end end
  return { shown = panel and panel:IsShown() or false, placed = panel and panel.placed, buyMarks = buyShown,
    keepMarks = keepShown, bagHook = bagHook }
end
