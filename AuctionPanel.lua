-- guide.me: the flips panel beside the auction house (the logic is in Auction.lua).
--
-- On the window's right (after the profession plans' shopping list when it is there, CraftPlan.lua),
-- or on its left when the screen has no room. Two views:
--   Now:       what is worth flipping, from the last full read and what was seen selling while you
--              stay; each item with its verdict, and its tooltip shows the sums (to learn from);
--   Notebook:  what you bought here, the price to break even, what sold and the profit.
-- A click on an item chooses it; the button under the list buys it. Buying is always a click of
-- yours (the game requires it); the button can also take a key or the mouse wheel (Key Bindings >
-- AddOns: GuideMeAuctionBuyButton).
-- Like the other panels (VendorPanel.lua, CraftPlan.lua), it hangs from UIParent, never inside the
-- game's window.

local _, ns = ...
local L, Api = ns.L, ns.Api
local A = ns.Auction

local WIDTH = 380
local GAP = 8
local ROW_H = 52
local HIGH_LEVEL = 2000 -- above the window's art

local panel
local view = "now"
local scroll = 0 -- the list's first row shown, less one (the mouse wheel over it)

local function Hex(color)
  return ("|cff%02x%02x%02x"):format(color[1] * 255, color[2] * 255, color[3] * 255)
end

-- Numbers and times ---------------------------------------------------------------------------

local function Money(copper) return Api.MoneyText(copper or 0) end

local function Count(n)
  n = math.floor(n or 0)
  if n >= 10000 then return L.AH_THOUSANDS:format(tostring(math.floor(n / 1000))) end
  if n >= 1000 and ns.Thousands then return ns.Thousands(n) end
  return tostring(n)
end

local function Ago(seconds)
  seconds = math.max(0, seconds or 0)
  if seconds < 90 then return L.AH_NOW end
  if seconds < 90 * 60 then return L.AH_AGO:format(math.floor(seconds / 60 + 0.5)) end
  return L.AH_AGO_HOURS:format(math.floor(seconds / 3600 + 0.5))
end

local function Duration(seconds)
  seconds = math.max(0, math.floor(seconds or 0))
  if seconds < 60 then return L.AH_SECONDS:format(seconds) end
  return L.AH_MINUTES:format(math.floor(seconds / 60))
end

-- A time watched or to wait: seconds, minutes, hours from 90 minutes on, days from 48 hours on.
local function Span(seconds)
  seconds = math.max(0, math.floor(seconds or 0))
  if seconds < 90 * 60 then return Duration(seconds) end
  if seconds < 48 * 3600 then return L.AH_HOURS:format(math.floor(seconds / 3600 + 0.5)) end
  return L.AH_DAYS:format(math.floor(seconds / 86400 + 0.5))
end

-- Building ------------------------------------------------------------------------------------

local function Above(frame, window)
  frame:SetFrameStrata(window:GetFrameStrata())
  frame:SetFrameLevel(math.min(9000, math.max(window:GetFrameLevel() + 50, HIGH_LEVEL)))
end

local function TextHeight(text, least)
  local h = text:GetStringHeight() or 0
  return math.max(h, least or 0)
end

local function ShowTooltip(row)
  if not row.Tooltip then return end
  GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
  row:Tooltip(GameTooltip)
  GameTooltip:Show()
end

local function NewRow()
  local C = ns.COLORS
  local row = CreateFrame("Button", nil, panel)
  row:SetSize(WIDTH - 8, ROW_H)
  row.background = ns.RoundedRect(row, 3, C.none)
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetSize(22, 22)
  row.icon:SetPoint("TOPLEFT", 8, -6)
  row.profit = ns.Text(row, 12, C.accent)
  row.profit:SetPoint("TOPRIGHT", row, "TOPRIGHT", -8, -5)
  row.profit:SetJustifyH("RIGHT")
  row.name = ns.Text(row, 12, C.text)
  row.name:SetPoint("TOPLEFT", 38, -5)
  row.name:SetPoint("RIGHT", row.profit, "LEFT", -8, 0)
  row.name:SetWordWrap(false)
  row.detail = ns.Text(row, 11, C.dim)
  row.detail:SetPoint("TOPLEFT", 38, -21)
  row.detail:SetPoint("RIGHT", row, "RIGHT", -8, 0)
  row.detail:SetWordWrap(false)
  row.verdict = ns.Text(row, 11, C.dim)
  row.verdict:SetPoint("TOPLEFT", 38, -36)
  row.verdict:SetPoint("RIGHT", row, "RIGHT", -8, 0)
  row.verdict:SetSpacing(1) -- (it may take two lines: the row grows, PlaceRow)
  local function Rest(self)
    local colors = ns.COLORS
    self.background:SetColor(unpack(self.selected and colors.card or colors.none))
  end
  row.Rest = Rest
  row:SetScript("OnEnter", function(self)
    if self.key and not self.selected then self.background:SetColor(unpack(ns.COLORS.hover)) end
    ShowTooltip(self)
  end)
  row:SetScript("OnLeave", function(self)
    Rest(self)
    GameTooltip:Hide()
  end)
  row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  row:SetScript("OnClick", function(self, mouse)
    -- (a notebook line: a right click takes it out)
    if mouse == "RightButton" and self.entry and not self.key then
      GameTooltip:Hide()
      A.RemoveEntry(self.entry)
      return
    end
    if self.key then
      GameTooltip:Hide()
      -- (choosing a row also opens the item in the game's own window, to look and buy there too:
      -- 15/11/2026, the player, "você clicou no item, ele já automaticamente busca do lado ali")
      local data = self.data
      local shown = false
      if A.state.selected ~= self.key and data and data.itemID then
        shown = Api.OpenAuctionItem(data.itemID, A.ItemName(data.itemID), data.low)
      end
      A.Select(self.key, shown)
    end
  end)
  row:Hide()
  return row
end

local function Make()
  local C = ns.COLORS
  -- (named GuideMe..., so the themes paint it: Themes.lua)
  panel = CreateFrame("Frame", "GuideMeAuctionPanel", UIParent)
  panel:SetWidth(WIDTH)
  panel:EnableMouse(true)
  panel:SetFrameStrata("HIGH")
  panel:Hide()
  ns.RoundedRect(panel, 4, C.window)
  ns.TopBand(panel, 28, 4, C.header)
  panel.title = ns.Text(panel, 12, C.text, nil, ns.DISPLAY_FONT)
  panel.title:SetPoint("TOPLEFT", 12, -8)
  panel.title:SetText(L.AH_TITLE)
  -- The two views, on the right of the title band.
  local function Tab(label, key)
    local button = ns.FlatButton(panel, 60, 20, label, 11, function()
      view = key
      ns.UpdateAuctionPanel()
    end)
    button:SetWidth(math.max(40, (button.text:GetStringWidth() or 0) + 18, #label * 6 + 18))
    button.view = key
    return button
  end
  panel.bookTab = Tab(L.AH_TAB_BOOK, "book")
  panel.bookTab:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -5, -4)
  panel.nowTab = Tab(L.AH_TAB_NOW, "now")
  panel.nowTab:SetPoint("RIGHT", panel.bookTab, "LEFT", -2, 0)
  -- "Refresh": search again now (or the full read, when the game allows it again).
  local refresh = ns.FlatButton(panel, 60, 20, L.AH_REFRESH, 11, function() A.Refresh() end)
  refresh:SetWidth(math.max(50, (refresh.text:GetStringWidth() or 0) + 18, #L.AH_REFRESH * 6 + 18))
  refresh:SetPoint("RIGHT", panel.nowTab, "LEFT", -8, 0)
  refresh:HookScript("OnEnter", function(self)
    local wait = A.NextScanIn()
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(wait > 0 and L.AH_REFRESH_TIP:format(math.max(1, math.ceil(wait / 60))) or L.AH_REFRESH_TIP_NOW,
      1, 1, 1, true)
    GameTooltip:Show()
  end)
  refresh:HookScript("OnLeave", function() GameTooltip:Hide() end)
  panel.refresh = refresh
  -- How to make money: resell at the house or sell to a vendor (A.Mode), as two tabs under the status.
  local function ModeTab(label, mode, tip)
    local button = ns.FlatButton(panel, 60, 20, label, 11, function()
      scroll = 0
      A.SetMode(mode)
    end)
    button:SetWidth(math.max(60, (button.text:GetStringWidth() or 0) + 18, #label * 6 + 18))
    button:HookScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine(tip, 1, 1, 1, true)
      GameTooltip:Show()
    end)
    button:HookScript("OnLeave", function() GameTooltip:Hide() end)
    return button
  end
  panel.houseMode = ModeTab(L.AH_MODE_HOUSE, "house", L.AH_MODE_HOUSE_TIP)
  panel.vendorMode = ModeTab(L.AH_MODE_VENDOR, "vendor", L.AH_MODE_VENDOR_TIP)
  panel.gearMode = ModeTab(L.AH_MODE_GEAR, "gear", L.AH_MODE_GEAR_TIP)
  panel.status = ns.Text(panel, 11, C.dim)
  panel.status:SetWidth(WIDTH - 24)
  panel.status:SetSpacing(2)
  panel.track = panel:CreateTexture(nil, "ARTWORK")
  panel.track:SetColorTexture(unpack(C.track))
  panel.track:SetHeight(3)
  panel.fill = panel:CreateTexture(nil, "ARTWORK", nil, 1)
  panel.fill:SetColorTexture(unpack(C.accent))
  panel.fill:SetHeight(3)
  panel.rows = {}
  for i = 1, A.SHOWN do panel.rows[i] = NewRow() end
  -- The list is longer than its rows: the mouse wheel over the panel scrolls it (a key or the wheel
  -- bound to the buy button works elsewhere).
  panel:EnableMouseWheel(true)
  panel:SetScript("OnMouseWheel", function(_, delta)
    if view ~= "now" then return end
    scroll = scroll - delta
    ns.UpdateAuctionPanel()
  end)
  panel.more = ns.Text(panel, 11, C.dim)
  panel.more:SetWidth(WIDTH - 24)
  panel.more:SetSpacing(2)
  -- The buy button (named: Key Bindings > AddOns can give it a key or the mouse wheel).
  local buy = CreateFrame("Button", "GuideMeAuctionBuyButton", panel)
  buy:SetSize(WIDTH - 24, 30)
  buy.background = ns.RoundedRect(buy, 4, C.card)
  buy.text = ns.Text(buy, 12, C.accent, nil, ns.DISPLAY_FONT)
  buy.text:SetPoint("LEFT", 10, 0)
  buy.text:SetPoint("RIGHT", -10, 0)
  buy.text:SetJustifyH("CENTER")
  buy.text:SetJustifyV("MIDDLE")
  buy.text:SetWordWrap(false)
  buy:SetScript("OnEnter", function(self)
    self.background:SetColor(unpack(ns.COLORS.hover))
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(L.AH_BUY_HINT, 1, 1, 1, true)
    GameTooltip:Show()
  end)
  buy:SetScript("OnLeave", function(self)
    self.background:SetColor(unpack(ns.COLORS.card))
    GameTooltip:Hide()
  end)
  -- Gear: one purchase per auction, and the game asks a click or a key of yours for each one. Alt and
  -- the mouse wheel click this button while the panel is up (an override key binding: the game
  -- counts a binding as yours, not a wheel turn on a button; the
  -- first try, a wheel script on the button, didn't buy in the game). Alt, so that scrolling the
  -- list never buys (the player's idea). Only for gear ("Wheel"): a commodity's second click
  -- confirms a big purchase, and a wheel turns too easily for that.
  buy:SetScript("OnClick", function(_, mouse)
    local b = A.state.buy
    if mouse == "Wheel" and not (b and not b.commodity) then return end
    A.BuyClick()
  end)
  buy:EnableMouseWheel(true)
  buy:SetScript("OnMouseWheel", function(_, delta)
    if panel and panel:GetScript("OnMouseWheel") then panel:GetScript("OnMouseWheel")(panel, delta) end
  end)
  buy:Hide()
  panel.buy = buy
  -- How many of a commodity: a stack less or more (15/11/2026, the player wanted to try with a few).
  local qty = CreateFrame("Frame", nil, panel)
  qty:SetSize(WIDTH - 24, 22)
  qty.less = ns.FlatButton(qty, 26, 22, "-", 13, function() A.ChangeWant(-1) end)
  qty.less:SetPoint("LEFT", 0, 0)
  qty.more = ns.FlatButton(qty, 26, 22, "+", 13, function() A.ChangeWant(1) end)
  qty.more:SetPoint("LEFT", qty.less, "RIGHT", 3, 0)
  -- (half or all of the cheap ones at once)
  local function Wide(label, which)
    local button = ns.FlatButton(qty, 40, 22, label, 11, function() A.SetWant(which) end)
    button:SetWidth(math.max(40, (button.text:GetStringWidth() or 0) + 16, #label * 6 + 16))
    return button
  end
  qty.all = Wide(L.AH_QTY_ALL, "all")
  qty.all:SetPoint("RIGHT", 0, 0)
  qty.half = Wide(L.AH_QTY_HALF, "half")
  qty.half:SetPoint("RIGHT", qty.all, "LEFT", -3, 0)
  qty.text = ns.Text(qty, 12, C.text)
  qty.text:SetPoint("LEFT", qty.more, "RIGHT", 6, 0)
  qty.text:SetPoint("RIGHT", qty.half, "LEFT", -6, 0)
  qty.text:SetJustifyH("CENTER")
  qty.text:SetWordWrap(false)
  -- (they look like buttons: the card's colour at rest, and the text's)
  for _, button in ipairs({ qty.less, qty.more, qty.half, qty.all }) do
    button.restColor, button.textColor = C.card, C.text
    button.background:SetColor(unpack(C.card))
    button.text:SetTextColor(unpack(C.text))
  end
  qty:Hide()
  panel.qty = qty
  panel.note = ns.Text(panel, 11, C.dim)
  panel.note:SetWidth(WIDTH - 24)
  panel.note:SetSpacing(2)
end

-- Where it goes: right of the window (or of the shopping list there), else left of the window.
local function Place(window)
  Above(panel, window)
  panel:ClearAllPoints()
  local scale = window:GetEffectiveScale() / UIParent:GetEffectiveScale()
  local anchor, right = window, (window:GetRight() or 0) * scale
  local shop = _G.GuideMeShoppingPanel
  if shop and shop:IsShown() and (shop:GetLeft() or 0) >= (window:GetRight() or 0) * scale - 1 then
    anchor, right = shop, shop:GetRight() or right
  end
  if right + GAP + WIDTH <= (UIParent:GetWidth() or 1920) then
    panel:SetPoint("TOPLEFT", anchor, "TOPRIGHT", GAP, 0)
    panel.placed = anchor == window and "right" or "after-shop"
  else
    panel:SetPoint("TOPRIGHT", window, "TOPLEFT", -GAP, 0)
    panel.placed = "left"
  end
end

-- Texts ---------------------------------------------------------------------------------------------

local CLASS_LABEL = { vendor = "AH_CLASS_VENDOR", flip = "AH_CLASS_FLIP", bet = "AH_CLASS_BET", no = "AH_CLASS_NO" }

local function ClassCode(class)
  local C = ns.COLORS
  if class == "bet" then return Hex(C.warning) end
  if class == "no" then return Hex(C.muted) end
  return Hex(C.accent)
end

-- The item in its quality colour; gear with a random suffix by the link seen in the house ("Scout's
-- Cloak of the Monkey"), else the item's own name.
local function NameText(itemID, link)
  if type(link) == "string" and link:find("%[") then
    local code, name = link:match("^(|c%x%x%x%x%x%x%x%x)"), link:match("%[(.-)%]")
    if name then return (code or "") .. name .. (code and "|r" or "") end
  end
  local info = Api.GetItemInfo(itemID)
  if not info then return "#" .. tostring(itemID) end
  local code = type(info.link) == "string" and info.link:match("^(|c%x%x%x%x%x%x%x%x)")
  return (code or "") .. info.name .. (code and "|r" or "")
end

local function Reason(row)
  if row.class == "vendor" then return L.AH_WHY_VENDOR end
  -- (what sold at the price you would sell at or more, not under it: 15/11/2026, the player, "isso
  -- foi vendido por 50 de cobre? Quantas vezes?"; it said "went at up to" the dearest one seen, read
  -- as a ceiling)
  -- (and how long yours take at the pace it sells, when it was watched long enough: Market.lua)
  local hours = row.hours and row.hours < math.huge and L.AH_WHY_HOURS:format(Span(row.hours * 3600)) or ""
  if row.class == "flip" then
    local ev = row.evidence
    if ev.now then return L.AH_WHY_SEEN_NOW:format(Count(ev.units), Money(row.sellAt), Span(ev.secs)) .. hours end
    return L.AH_WHY_SEEN:format(Count(ev.units), Money(row.sellAt), Span(ev.secs)) .. hours
  end
  if row.class == "bet" then
    local text
    if row.few == 1 then
      text = L.AH_WHY_FEW_ONE:format(Money(row.sellAt))
    elseif row.few then
      text = L.AH_WHY_FEW:format(Count(row.few), Money(row.sellAt))
    else
      text = L.AH_WHY_NOT_SEEN:format(Money(row.sellAt))
    end
    -- (what is listed cheaper goes first: "olha o tanto que tem na frente")
    if (row.front or 0) > 0 then text = text .. L.AH_WHY_FRONT:format(Count(row.front)) end
    return text .. hours
  end
  if row.reason == "slow" then
    if (row.rate or 0) <= 0 then return L.AH_WHY_STILL:format(Span(row.watched)) end
    return L.AH_WHY_SLOW:format(Span(row.hours * 3600))
  end
  if row.reason == "thin" then return L.AH_WHY_THIN:format(row.auctions or 0) end
  if row.reason == "cut" then return L.AH_WHY_CUT:format(math.floor(A.state.cut * 100 + 0.5)) end
  if row.reason == "falling" then return L.AH_WHY_FALLING end
  return L.AH_WHY_SMALL
end

local function Detail(row)
  if row.class == "vendor" then
    if row.units == 1 then return L.AH_ROW_VENDOR_ONE:format(Money(row.max), Money(row.vendor)) end
    return L.AH_ROW_VENDOR:format(Count(row.units), Money(row.max), Money(row.vendor))
  end
  if row.units and row.units > 0 and row.class ~= "no" then
    if row.units == 1 then return L.AH_ROW_CHEAP_ONE:format(Money(row.max), Money(row.sellAt or row.wall)) end
    return L.AH_ROW_CHEAP:format(Count(row.units), Money(row.max), Money(row.sellAt or row.wall))
  end
  return L.AH_ROW_FROM:format(Money(row.low), Money(row.wall), Count(row.depth))
end

local function AddTip(tooltip, text, color)
  color = color or ns.COLORS.dim
  tooltip:AddLine(text, color[1], color[2], color[3], true)
end

-- A change in percent, "+20%".
local function Change(now, before)
  if not (before and before > 0) then return "" end
  return ("%+d%%"):format(math.floor((now / before - 1) * 100 + (now >= before and 0.5 or -0.5)))
end

local function AgoDays(seconds)
  if seconds >= 36 * 3600 then return L.AH_AGO_DAYS:format(math.floor(seconds / 86400 + 0.5)) end
  return Ago(seconds)
end

-- Who plays now, in a few words (Market.lua's sample).
local function PopulationText(long)
  local pop = ns.Market.Population()
  if long then
    if pop.source == "guild" then return L.AH_POPULATION_GUILD:format(pop.lo, pop.hi, pop.n) end
    return L.AH_POPULATION_GUESS:format(pop.lo, pop.hi)
  end
  if pop.source == "guild" then return L.AH_POP_GUILD:format(pop.n, pop.lo, pop.hi) end
  return L.AH_POP_GUESS:format(pop.lo, pop.hi)
end

-- 15/11/2026, the player: "imagina que você é um economista": where the price and the supply went
-- (the oldest read of another day), what that says, and who uses the item.
local TREND_PRICE, TREND_SUPPLY = 0.05, 0.15 -- changes this big count
local function Economics(tooltip, row)
  local C = ns.COLORS
  local t = row.wall and row.depth and A.TrendOf(row.key)
  if t then
    local dp, dq = row.wall / t.wall - 1, (t.qty > 0) and (row.depth / t.qty - 1) or 0
    AddTip(tooltip, L.AH_TIP_TREND_PRICE:format(Money(row.wall), Money(t.wall), AgoDays(t.ago), Change(row.wall, t.wall)))
    AddTip(tooltip, L.AH_TIP_TREND_SUPPLY:format(Count(row.depth), Count(t.qty), AgoDays(t.ago), Change(row.depth, t.qty)))
    local up, down = dp >= TREND_PRICE, dp <= -TREND_PRICE
    local more, fewer = dq >= TREND_SUPPLY, dq <= -TREND_SUPPLY
    local read = (up and fewer and L.AH_TIP_TREND_SCARCE) or (down and more and L.AH_TIP_TREND_FLOOD)
      or (up and more and L.AH_TIP_TREND_DEMAND_UP) or (down and fewer and L.AH_TIP_TREND_DEMAND_DOWN)
    if read then AddTip(tooltip, read, C.text) end
  elseif row.wall then
    AddTip(tooltip, L.AH_TIP_TREND_NONE)
  end
  local d = ns.Market.Demand(row.itemID)
  if d then
    local uses = {}
    for i = 1, math.min(5, #d.uses) do uses[i] = d.uses[i] end
    AddTip(tooltip, L.AH_TIP_DEMAND:format(table.concat(uses, ", ") .. (#d.uses > 5 and "..." or "")))
    AddTip(tooltip, L.AH_TIP_DEMAND_SHARE:format(math.floor(d.share * 100 + 0.5), PopulationText()), C.text)
    if d.late then AddTip(tooltip, L.AH_TIP_LATE, C.accent) end
  end
end

local function RowTooltip(self, tooltip)
  local row = self.data
  if not row then return end
  local C = ns.COLORS
  -- ("For you": the item itself, with the item score's lines on it, and what the click does)
  if row.class == "gear" then
    if not pcall(tooltip.SetHyperlink, tooltip, row.link) then pcall(tooltip.SetItemByID, tooltip, row.itemID) end
    tooltip:AddLine(" ")
    AddTip(tooltip, L.AH_GEAR_TIP:format(Money(row.price)), C.text)
    AddTip(tooltip, L.AH_TIP_CLICK, C.accent)
    return
  end
  pcall(tooltip.SetItemByID, tooltip, row.itemID)
  tooltip:AddLine(" ")
  tooltip:AddLine(L.AH_TITLE, C.accent[1], C.accent[2], C.accent[3])
  local cut = math.floor(A.state.cut * 100 + 0.5)
  if row.class == "vendor" then
    AddTip(tooltip, L.AH_TIP_CHEAP:format(Count(row.units), Money(row.max), Money(row.cost)))
    AddTip(tooltip, L.AH_TIP_VENDOR:format(Money(row.vendor), Money(row.profit)), C.text)
  elseif row.class == "no" then
    AddTip(tooltip, L.AH_TIP_FROM:format(Money(row.low), Money(row.wall), Count(row.depth)))
    local teach = { thin = L.AH_TIP_THIN, cut = L.AH_TIP_CUT:format(cut), falling = L.AH_TIP_FALLING, small = L.AH_TIP_SMALL }
    if row.reason == "slow" and (row.rate or 0) > 0 then
      AddTip(tooltip, L.AH_TIP_SLOW:format(Count(math.floor(row.rate + 0.5)), Count(row.underWall or 0), Span(row.hours * 3600)), C.text)
    elseif row.reason == "slow" then
      AddTip(tooltip, L.AH_WHY_STILL:format(Span(row.watched)), C.text)
    else
      AddTip(tooltip, teach[row.reason] or L.AH_TIP_SMALL, C.text)
    end
  else
    AddTip(tooltip, L.AH_TIP_CHEAP:format(Count(row.units), Money(row.max), Money(row.cost)))
    AddTip(tooltip, L.AH_TIP_WALL:format(Money(row.wall), Count(row.depth)))
    AddTip(tooltip, L.AH_TIP_RESELL:format(Money(row.sellAt), cut, Money(row.net)))
    AddTip(tooltip, L.AH_TIP_PROFIT:format(Money(row.profit), math.floor((row.margin or 0) * 100 + 0.5)), C.text)
    local ev = row.evidence
    if ev and ev.now then
      AddTip(tooltip, L.AH_TIP_SEEN_NOW:format(Span(ev.secs), Count(ev.units), Money(row.sellAt)), C.text)
    elseif ev then
      AddTip(tooltip, L.AH_TIP_SEEN:format(Count(ev.units), Money(row.sellAt), Span(ev.secs), Ago(ev.ago)), C.text)
    elseif row.few then
      AddTip(tooltip, L.AH_TIP_FEW:format(Count(row.few), Money(row.sellAt), A.MIN_SOLD), C.warning)
    else
      AddTip(tooltip, L.AH_TIP_NOT_SEEN:format(Money(row.sellAt)), C.warning)
    end
    if (row.front or 0) > 0 then AddTip(tooltip, L.AH_TIP_FRONT:format(Count(row.front), Money(row.sellAt))) end
    if A.IsCommodityKey(row.key) then AddTip(tooltip, L.AH_TIP_RULE:format(Money(row.sellAt))) end
    -- (the pace it sells at, and the price that sells yours in time: Auction.lua's SELL_HOURS)
    if row.rate then
      AddTip(tooltip, L.AH_TIP_PACE:format(Count(math.floor(row.rate + 0.5)), Span(row.watched)))
      if row.hours then AddTip(tooltip, L.AH_TIP_SELL_IN:format(Span(row.hours * 3600)), C.text) end
      if row.wall and row.sellAt < row.wall - 1 and row.hoursWall then
        AddTip(tooltip, L.AH_TIP_BELOW_WALL:format(Money(row.wall - 1), Span(row.hoursWall * 3600), Money(row.sellAt)))
      end
    end
  end
  if row.class ~= "vendor" then Economics(tooltip, row) end
  if row.class ~= "no" then AddTip(tooltip, L.AH_TIP_CLICK, C.accent) end
end

local function StatusText(st)
  -- (the read arriving: how many so far)
  local waiting = (st.arrived0 or 0) > 0 and L.AH_RECEIVING:format(Count(st.arrived0)) or L.AH_WAITING
  if st.phase == "waiting" and not st.scan then return waiting end
  if st.phase == "reading" then return L.AH_READING:format(math.floor((st.progress or 0) * 100)) end
  if not st.scan then return L.AH_NO_DATA:format(math.max(1, math.ceil(A.NextScanIn() / 60))) end
  local lines = { L.AH_READ:format(Ago(Api.Now() - st.scan.ts), Count(st.scan.auctions), Count(st.scan.items)) }
  lines[#lines + 1] = PopulationText(true)
  if st.phase == "waiting" then
    lines[#lines + 1] = waiting
  elseif Api.Now() - st.scan.ts >= 120 then
    local next = A.NextScanIn()
    if next > 0 then lines[#lines + 1] = L.AH_NEXT_READ:format(math.max(1, math.ceil(next / 60))) end
  end
  -- (the vendor prices of items the game hasn't loaded yet: the list grows by itself as they arrive,
  -- 15/11/2026, the player: the vendor tab said "nothing" at first)
  if A.Mode() == "vendor" and (st.pendingInfo or 0) > 0 then
    lines[#lines + 1] = L.AH_LOADING_PRICES:format(Count(st.pendingInfo))
  elseif A.Working() and st.phase ~= "reading" then
    lines[#lines + 1] = L.AH_LOADING
  end
  local compared = st.compared and st.compared.items or 0
  if compared == 1 then
    lines[#lines + 1] = L.AH_COMPARED_ONE:format(Duration(st.compared.after))
  elseif compared > 1 then
    lines[#lines + 1] = L.AH_COMPARED:format(Count(compared), Duration(st.compared.after))
  end
  if #st.watch > 0 and st.watchStart then
    local watched = GetTime() - st.watchStart
    local one = #st.watch == 1
    if watched < A.VISIT_GOAL then
      lines[#lines + 1] = one and L.AH_WATCHING_ONE:format(Duration(watched)) or L.AH_WATCHING:format(#st.watch, Duration(watched))
    else
      lines[#lines + 1] = one and L.AH_WATCH_DONE_ONE:format(Duration(watched)) or L.AH_WATCH_DONE:format(#st.watch, Duration(watched))
    end
  end
  return table.concat(lines, "\n")
end

-- The views -----------------------------------------------------------------------------------------

-- The row under the last one; as tall as its last line needs (it may wrap in longer languages).
local function PlaceRow(row, y)
  row:ClearAllPoints()
  row:SetPoint("TOPLEFT", panel, "TOPLEFT", 4, -y)
  local h = math.max(ROW_H, 36 + TextHeight(row.verdict, 13) + 3)
  row:SetHeight(h)
  row:Show()
  return y + h + 2
end

local function BuyTexts(st)
  local b = st.buy
  local row = b and st.byKey[b.key]
  if not (b and row) then return nil end
  local C = ns.COLORS
  local text, note, active = nil, nil, false
  if b.step == "checking" then
    text = L.AH_BUY_CHECKING
  elseif b.step == "ready" then
    active = true
    local cut = math.floor(A.state.cut * 100 + 0.5)
    if b.commodity then
      text = L.AH_BUY:format(Count(b.units), Money(b.total))
      -- (what that many give back: resold at the row's price after the house's cut, or at a vendor)
      if b.each and b.profit then
        if row.class == "vendor" then
          note = L.AH_BUY_PLAN_VENDOR:format(Money(b.each), Money(b.profit))
        else
          note = L.AH_BUY_PLAN:format(Money(row.sellAt or 0), Money(b.profit), cut)
        end
      end
    else
      local a = b.auctions[b.next]
      -- (one auction a click: one item, out of all the cheap ones)
      text = a and L.AH_BUY_ITEM:format(Count(1), Money(a.buyout), 1, b.units or 1) or L.AH_BUY_AGAIN
      if a and b.each then
        local profit = b.each - a.buyout
        if row.class == "vendor" then
          note = L.AH_BUY_PLAN_VENDOR:format(Money(b.each), Money(profit))
        else
          note = L.AH_BUY_PLAN_ITEM:format(Money(row.sellAt or 0), Money(profit), cut)
        end
        -- (all the ones left, and how to buy them quickly)
        local left, all = 0, 0
        for k = b.next, #b.auctions do
          local r = b.auctions[k]
          left, all = left + r.quantity, all + r.quantity * (b.each - r.buyout)
        end
        if left > 1 then note = note .. "\n" .. L.AH_BUY_ONE_EACH:format(left, Money(all)) end
      end
    end
    if b.note == "money" then note = L.AH_BUY_MONEY:format(Money(Api.GetMoney())) end
    if b.note == "busy" then note = L.AH_BUY_BUSY end
    note = note or L.AH_BUY_HINT_SHORT
  elseif b.step == "quote" then
    text = L.AH_BUY_QUOTE
  elseif b.step == "confirm" then
    active = true
    text = L.AH_BUY_CONFIRM:format(Count(b.units), Money(b.quoted or b.total))
    note = L.AH_BUY_HINT_SHORT
  elseif b.step == "buying" then
    text = L.AH_BUY_WAIT
  else
    active = true
    text = L.AH_BUY_AGAIN
    if (b.step == "bought" or b.step == "done") and row.class == "gear" then
      note = L.AH_GEAR_BOUGHT
    elseif b.step == "bought" or b.step == "done" then
      if row.class == "vendor" then
        note = L.AH_BUY_DONE_VENDOR:format(Count(b.bought), Money(b.spent), Money((row.vendor or 0) * (b.bought or 0)))
      else
        local cut = A.state.cut
        local even = math.ceil((b.spent or 0) / math.max(1, b.bought or 1) / (1 - cut))
        note = L.AH_BUY_DONE:format(Count(b.bought), Money(b.spent), Money(even), Money(row.sellAt or even))
      end
    elseif b.step == "changed" then
      note = L.AH_BUY_CHANGED
    elseif b.step == "gone" then
      note = L.AH_BUY_GONE
    else
      note = b.error and L.AH_BUY_FAILED_WHY:format(b.error) or L.AH_BUY_FAILED
    end
  end
  return text, note, active, C
end

-- A row of "For you": "+34% over Worn Belt" (or the slot is empty), and when you can wear it.
local function GearDetail(row)
  local better
  if row.empty or not row.percent then
    better = L.AH_GEAR_EMPTY
  else
    local over = row.replaced and NameText(nil, row.replaced) or "?"
    better = L.AH_GEAR_BETTER:format(math.floor(math.min(row.percent, 999) + 0.5), over)
  end
  return better
end
local function GearVerdict(row)
  local C = ns.COLORS
  if row.level then return Hex(C.warning) .. L.AH_GEAR_AT_LEVEL:format(row.level) .. "|r" end
  return Hex(C.done) .. L.AH_GEAR_NOW .. "|r"
end

local function FillNow(st, y)
  local rows = A.Rows()
  local shown = 0
  scroll = math.max(0, math.min(scroll, #rows - A.SHOWN))
  for i, row in ipairs(panel.rows) do
    local data = rows[i + scroll]
    if data then
      row.data, row.key = data, data.key
      row.selected = st.selected == data.key
      row.Tooltip = RowTooltip
      row.icon:SetTexture(Api.GetItemIcon(data.itemID) or 134400)
      row.name:SetText(NameText(data.itemID, data.link))
      if data.class == "gear" then
        -- ("For you": the price; how much better, and than what)
        row.profit:SetText(Money(data.price))
        row.detail:SetText(GearDetail(data))
        row.verdict:SetText(GearVerdict(data))
      else
        row.profit:SetText(data.class ~= "no" and data.profit and ("+" .. Money(data.profit)) or "")
        row.detail:SetText(Detail(data))
        row.verdict:SetText(ClassCode(data.class) .. L[CLASS_LABEL[data.class]] .. ":|r " .. Reason(data))
      end
      row:Rest()
      y = PlaceRow(row, y)
      shown = shown + 1
    else
      row:Hide()
      row.data, row.key = nil, nil
    end
  end
  local more
  if shown == 0 and st.scan and st.phase ~= "reading" then
    -- (still working out the list, or vendor prices still arriving: loading, not "nothing")
    if A.Working() or (A.Mode() == "vendor" and (st.pendingInfo or 0) > 0)
      or (A.Mode() == "gear" and next(st.gearWait or {})) then
      more = L.AH_LOADING
    else
      more = A.Mode() == "vendor" and L.AH_EMPTY_VENDOR or A.Mode() == "gear" and L.AH_EMPTY_GEAR or L.AH_EMPTY
    end
  elseif #rows > shown then
    more = L.AH_LIST_AT:format(scroll + 1, scroll + shown, Count(#rows))
  end
  if more then
    panel.more:SetText(more)
    panel.more:ClearAllPoints()
    panel.more:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -(y + 4))
    panel.more:Show()
    y = y + 4 + TextHeight(panel.more, 14) + 6
  else
    panel.more:Hide()
  end
  -- The purchase of the chosen item.
  local text, note, active = BuyTexts(st)
  -- (how many of a commodity, when there is more than one stack to choose from)
  local b = st.buy
  if text and b and b.commodity and b.step == "ready" and (b.max or 0) > (b.stack or 1) then
    panel.qty.text:SetText(L.AH_QTY:format(Count(b.units), Count(b.max)))
    panel.qty:ClearAllPoints()
    panel.qty:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -(y + 6))
    panel.qty:Show()
    y = y + 6 + 22
  else
    panel.qty:Hide()
  end
  if text then
    local buy = panel.buy
    buy.text:SetText(text)
    buy.text:SetTextColor(unpack(active and ns.COLORS.accent or ns.COLORS.muted))
    buy:ClearAllPoints()
    buy:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -(y + 6))
    buy:Show()
    y = y + 6 + 30
    if note then
      panel.note:SetText(note)
      panel.note:ClearAllPoints()
      panel.note:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -(y + 6))
      panel.note:Show()
      y = y + 6 + TextHeight(panel.note, 14)
    else
      panel.note:Hide()
    end
  else
    panel.buy:Hide()
    panel.note:Hide()
  end
  return y
end

local function BookTooltip(self, tooltip)
  local e = self.entry
  if not e then return end
  local C = ns.COLORS
  pcall(tooltip.SetItemByID, tooltip, e.item)
  tooltip:AddLine(" ")
  tooltip:AddLine(L.AH_TITLE, C.accent[1], C.accent[2], C.accent[3])
  AddTip(tooltip, L.AH_BOOK_TIP:format(Count(e.units), Money(e.cost), Ago(Api.Now() - (e.ts or 0))))
  if e.vendor then
    AddTip(tooltip, L.AH_BOOK_VENDOR:format(Money(e.vendor)), C.text)
  else
    AddTip(tooltip, L.AH_BOOK_TIP_EVEN:format(math.floor((e.cut or 0.05) * 100 + 0.5)), C.text)
  end
  AddTip(tooltip, L.AH_BOOK_REMOVE, C.dim)
end

local function FillBook(st, y)
  local led = GuideMeAuctionDB and GuideMeAuctionDB.ledger
  local open = led and led.open or {}
  local shown = 0
  for i, row in ipairs(panel.rows) do
    local e = open[#open - i + 1] -- the latest first
    if e then
      row.data, row.key, row.entry, row.selected = nil, nil, e, false
      row.Tooltip = BookTooltip
      row.icon:SetTexture(Api.GetItemIcon(e.item) or 134400)
      row.name:SetText(NameText(e.item, e.link))
      row.profit:SetText("")
      local each = Money(math.floor(e.cost / math.max(1, e.units)))
      row.detail:SetText(e.units == 1 and L.AH_BOOK_ROW_ONE:format(each, Count(e.left))
        or L.AH_BOOK_ROW:format(Count(e.units), each, Count(e.left)))
      local line
      if e.vendor then
        line = L.AH_BOOK_VENDOR:format(Money(e.vendor))
      else
        local suggested = A.SuggestedPrice(e)
        line = suggested and L.AH_BOOK_PRICES:format(Money(A.BreakEven(e)), Money(suggested))
          or L.AH_BOOK_PRICES_NO_WALL:format(Money(A.BreakEven(e)))
      end
      if (e.got or 0) > 0 then line = line .. "; " .. L.AH_BOOK_SOLD:format(Count(e.units - e.left), Money(e.got)) end
      row.verdict:SetText(line)
      row:Rest()
      y = PlaceRow(row, y)
      shown = shown + 1
    else
      row:Hide()
      row.entry = nil
    end
  end
  local lines = {}
  if shown == 0 then lines[#lines + 1] = L.AH_BOOK_EMPTY end
  if #open > shown then lines[#lines + 1] = L.AH_MORE:format(#open - shown) end
  if led and (led.flips or 0) > 0 then
    local profit = led.profit or 0
    lines[#lines + 1] = L.AH_BOOK_TOTAL:format((profit < 0 and "-" or "+") .. Money(math.abs(profit)), led.flips)
  end
  if #lines > 0 then
    panel.more:SetText(table.concat(lines, "\n"))
    panel.more:ClearAllPoints()
    panel.more:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -(y + 4))
    panel.more:Show()
    y = y + 4 + TextHeight(panel.more, 14) + 6
  else
    panel.more:Hide()
  end
  panel.buy:Hide()
  panel.qty:Hide()
  panel.note:Hide()
  return y
end

local function SetTab(button, on)
  local C = ns.COLORS
  button.restColor = on and C.card or C.none
  button.textColor = on and C.text or C.dim
  button.background:SetColor(unpack(button.restColor))
  button.text:SetTextColor(unpack(button.textColor))
end

-- Alt and the wheel on the buy button while the panel is up (see the button). With Alt held the
-- panel lets the wheel go, so the binding works with the mouse over it too.
local wheelBound = false
local function BindWheel(on)
  if on == wheelBound or not panel then return end
  if on then
    local up = Api.SetOverrideClick(panel, "ALT-MOUSEWHEELUP", "GuideMeAuctionBuyButton", "Wheel")
    local down = Api.SetOverrideClick(panel, "ALT-MOUSEWHEELDOWN", "GuideMeAuctionBuyButton", "Wheel")
    wheelBound = up and down
  else
    Api.ClearOverrides(panel)
    wheelBound = false
  end
end
local altWatch = CreateFrame("Frame")
pcall(altWatch.RegisterEvent, altWatch, "MODIFIER_STATE_CHANGED")
altWatch:SetScript("OnEvent", function(_, _, key, down)
  if not (panel and type(key) == "string" and key:find("ALT")) then return end
  local free = down == 1 or down == true
  panel:EnableMouseWheel(not free)
  panel.buy:EnableMouseWheel(not free)
end)

local function Update()
  local st = A.state
  local window = ns.GetSetting("auctionFlip") and st.open and Api.GetAuctionFrame()
  if not window then
    if panel then
      panel:Hide()
      BindWheel(false)
    end
    return
  end
  if not panel then Make() end
  BindWheel(true)
  SetTab(panel.nowTab, view == "now")
  SetTab(panel.bookTab, view == "book")
  local y = 36
  -- (the two ways to make money, on the "Now" view)
  if view == "now" then
    local mode = A.Mode()
    SetTab(panel.houseMode, mode == "house")
    SetTab(panel.vendorMode, mode == "vendor")
    SetTab(panel.gearMode, mode == "gear")
    panel.houseMode:ClearAllPoints()
    panel.houseMode:SetPoint("TOPLEFT", panel, "TOPLEFT", 8, -y)
    panel.vendorMode:ClearAllPoints()
    panel.vendorMode:SetPoint("LEFT", panel.houseMode, "RIGHT", 2, 0)
    panel.gearMode:ClearAllPoints()
    panel.gearMode:SetPoint("LEFT", panel.vendorMode, "RIGHT", 2, 0)
    panel.houseMode:Show()
    panel.vendorMode:Show()
    panel.gearMode:Show()
    y = y + 26
  else
    panel.houseMode:Hide()
    panel.vendorMode:Hide()
    panel.gearMode:Hide()
  end
  panel.status:SetText(StatusText(st))
  panel.status:ClearAllPoints()
  panel.status:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -y)
  y = y + TextHeight(panel.status, 14)
  if st.phase == "reading" then
    panel.track:ClearAllPoints()
    panel.track:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -(y + 6))
    panel.track:SetWidth(WIDTH - 24)
    panel.fill:ClearAllPoints()
    panel.fill:SetPoint("TOPLEFT", panel.track, "TOPLEFT", 0, 0)
    panel.fill:SetWidth(math.max(1, (WIDTH - 24) * (st.progress or 0)))
    panel.track:Show()
    panel.fill:Show()
    y = y + 9
  else
    panel.track:Hide()
    panel.fill:Hide()
  end
  y = y + 8
  if view == "book" then y = FillBook(st, y) else y = FillNow(st, y) end
  panel:SetHeight(y + 12)
  Place(window)
  panel:Show()
end

ns.UpdateAuctionPanel = function()
  local ok, err = pcall(Update)
  if not ok and ns.NoteError then ns.NoteError("AuctionPanel", err) end
end
-- Once a second while the house is open (Auction.lua): the times in the status, and the panel
-- itself when the house's window showed after the event (the game loads it on demand).
ns.UpdateAuctionPanelClock = function()
  if (panel and panel:IsShown()) or Api.GetAuctionFrame() then ns.UpdateAuctionPanel() end
end

-- (the window can close without the event reaching us: checked while the panel is up)
local watch = CreateFrame("Frame")
local since = 0
watch:SetScript("OnUpdate", function(_, elapsed)
  if not (panel and panel:IsShown()) then return end
  since = since + elapsed
  if since < 0.5 then return end
  since = 0
  if not Api.GetAuctionFrame() then
    panel:Hide()
    BindWheel(false)
  end
end)

-- For /gm debug.
function ns.AuctionPanelDebugInfo()
  return { shown = panel and panel:IsShown() or false, placed = panel and panel.placed, view = view }
end
