-- GuideMe: what is new in this version (09/12/2026, the user's request; a tab of its own since
-- 10/12/2026: "uma nova aba embaixo de ajuda chamada novidades"). The News tab of the options
-- shows the version's batch only: the new things in cards, each with a picture drawn with the
-- add-on's own pieces (the thing as it looks in the game, glowing) and, where it is an option, a
-- "Show me" button; then the improvements and the fixes, one line each. While the news is
-- unread, a yellow dot on the guide window's gear and "New" on the tab; opening the tab reads it
-- (GuideMeDB.newsRead, for the account). Nothing pops up and nothing goes to the chat.
--
-- Only the version's batch: when a version is released, its batch replaces the one before
-- (`since` is that version; change it when the release ends up with another number).

local ADDON_NAME, ns = ...
local L, Api = ns.L, ns.Api
local C = ns.COLORS

-- The batch. `items`: the new things (title, text, picture and, optionally, `tab` and `setting`
-- for the "Show me" button, ns.ShowSetting, or `open` = { tab, kind } to open a tab); `better`
-- and `fixes`: the keys of one line each.
local NEWS = {
  {
    -- (with 2.4.0's: that one went to the players together with this)
    since = "2.5.0",
    items = {
      { title = "NEWS_ARMOR_TITLE", text = "NEWS_ARMOR_TEXT", picture = "armor", open = { "guides", "class" } },
      { title = "NEWS_WINGS_TITLE", text = "NEWS_WINGS_TEXT", picture = "wings", open = { "guides", "dungeon" } },
      { title = "NEWS_PICK_TITLE", text = "NEWS_PICK_TEXT", picture = "pick" },
    },
    better = { "NEWS_BETTER_ALERTS", "NEWS_BETTER_TALK_FIRST", "NEWS_BETTER_MISSING", "NEWS_BETTER_DUNGEON_QUESTS",
      "NEWS_BETTER_PALADIN", "NEWS_BETTER_ONYXIA", "NEWS_BETTER_AUCTION", "NEWS_BETTER_SPARE" },
    fixes = { "NEWS_FIX_RITUAL", "NEWS_FIX_WHEEL", "NEWS_FIX_SPOTS", "NEWS_FIX_SWIM", "NEWS_FIX_MILK", "NEWS_FIX_T05_JUMP" },
  },
}

local PIC_W, PIC_H = 300, 132 -- the picture on the left of each card
local PICK_ITEMS

local function Hex(color)
  return ("|cff%02x%02x%02x"):format(math.floor(color[1] * 255 + 0.5), math.floor(color[2] * 255 + 0.5),
    math.floor(color[3] * 255 + 0.5))
end

-- "2.10.1" > "2.9.0": compares the numbers one by one.
local function Newer(a, b)
  local pa, pb = {}, {}
  for n in tostring(a or ""):gmatch("%d+") do pa[#pa + 1] = tonumber(n) end
  for n in tostring(b or ""):gmatch("%d+") do pb[#pb + 1] = tonumber(n) end
  for i = 1, math.max(#pa, #pb) do
    local x, y = pa[i] or 0, pb[i] or 0
    if x ~= y then return x > y end
  end
  return false
end
ns.VersionNewer = Newer

local function CurrentVersion()
  return Api.GetAddOnField(ADDON_NAME, "Version") or "0"
end

-- The batch of the version you run (a copy still on the number before the release the news is
-- for, as while testing: the newest).
local function LatestBatch()
  local current = CurrentVersion()
  for i = #NEWS, 1, -1 do
    if not Newer(NEWS[i].since, current) then return NEWS[i] end
  end
  return NEWS[#NEWS]
end
ns.WhatsNewBatch = LatestBatch -- (for the tests)

-- The pictures ----------------------------------------------------------------------------
-- Drawn with the add-on's own pieces (no image files): the thing as it looks in the game, with
-- a silver glow that breathes (glows[], one OnUpdate on the page).

local glows = {}

-- A glow round `target`: a soft wide halo and a thin bright ring, under it.
local function Glow(parent, target, radius)
  local halo = CreateFrame("Frame", nil, parent)
  halo:SetPoint("TOPLEFT", target, "TOPLEFT", -6, 6)
  halo:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", 6, -6)
  halo.base, halo.target = parent, target
  local r, g, b = unpack(C.accent)
  ns.RoundedRect(halo, radius + 6, { r, g, b, 0.22 }, "BACKGROUND", 0, -8)
  ns.RoundedRect(halo, radius + 2, { r, g, b, 1 }, "BACKGROUND", 4, -7)
  -- (the picture's dark inside the ring: a see-through card over it stays a card, not silver)
  ns.RoundedRect(halo, radius + 1, C.window, "BACKGROUND", 6, -6)
  glows[#glows + 1] = halo
  return halo
end

-- An icon of ours, in a colour.
local function Icon(parent, name, size, color)
  local t = parent:CreateTexture(nil, "ARTWORK")
  t:SetTexture(ns.MEDIA .. name)
  t:SetSize(size, size)
  t:SetVertexColor(unpack(color or C.dim))
  return t
end

-- One bag slot: a dark square, an icon in it, optionally a colour round it.
local function Slot(parent, size, icon, color, border)
  local slot = CreateFrame("Frame", nil, parent)
  slot:SetSize(size, size)
  if border then ns.RoundedRect(slot, 5, border, "BACKGROUND", 0, -8) end
  ns.RoundedRect(slot, 4, { 0.09, 0.09, 0.1, 1 }, "BACKGROUND", border and 2 or 0, -7)
  if icon then Icon(slot, icon, size * 0.6, color):SetPoint("CENTER") end
  return slot
end

-- The option as it is in the options: the box with its tick and the words.
local function MockSwitch(parent, label)
  local row = CreateFrame("Frame", nil, parent)
  ns.RoundedRect(row, 4, C.card, "BACKGROUND", 0, -8)
  local box = CreateFrame("Frame", nil, row)
  box:SetSize(18, 18)
  box:SetPoint("LEFT", 10, 0)
  ns.RoundedRect(box, 3, { 0.09, 0.09, 0.1, 1 })
  Icon(box, "check", 16, C.accent):SetPoint("CENTER", 1, 0)
  local text = ns.Text(row, 12, C.text)
  text:SetPoint("LEFT", box, "RIGHT", 8, 0)
  text:SetPoint("RIGHT", -10, 0)
  text:SetWordWrap(false)
  text:SetText(label)
  row:SetSize(PIC_W - 40, 30)
  return row
end

-- A row as it is under the guide's stop: a card with an edge, a mark, the words and the arrow
-- on the right (the chain and the mount rows).
local function MockCare(parent, mark, label, text)
  local row = CreateFrame("Frame", nil, parent)
  row:SetSize(PIC_W - 28, 54)
  ns.RoundedRect(row, 5, C.edge, "BACKGROUND", 0, -8)
  ns.RoundedRect(row, 4, C.card, "BACKGROUND", 1, -7)
  Icon(row, mark, 12, C.accent):SetPoint("TOPLEFT", 8, -8)
  local words = ns.Text(row, 11, C.text)
  words:SetPoint("TOPLEFT", 26, -6)
  words:SetPoint("RIGHT", -22, 0)
  words:SetJustifyH("LEFT")
  words:SetSpacing(1)
  words:SetText(Hex(C.accent) .. label .. "|r " .. text)
  Icon(row, "chevron", 12, C.dim):SetPoint("RIGHT", -6, 0)
  return row
end

-- The top of the guide window: the title bar with a title.
local function MockTitle(parent, title)
  local bar = CreateFrame("Frame", nil, parent)
  bar:SetSize(PIC_W - 28, 26)
  ns.RoundedRect(bar, 4, C.header, "BACKGROUND", 0, -8)
  local logo = bar:CreateTexture(nil, "ARTWORK")
  logo:SetTexture(ns.MEDIA .. "icon")
  logo:SetSize(16, 16)
  logo:SetPoint("LEFT", 6, 0)
  local text = ns.Text(bar, 12, C.text, nil, ns.DISPLAY_FONT)
  text:SetPoint("LEFT", logo, "RIGHT", 6, 0)
  text:SetPoint("RIGHT", -6, 0)
  text:SetJustifyH("LEFT")
  text:SetWordWrap(false)
  text:SetText(title)
  return bar
end

-- A name from the warlock's guide (the NPC or the item, in your language: the game's when it
-- showed it, the guide's dictionary otherwise).
local function WarlockGuide()
  return ns.GuideByID and (ns.GuideByID("alliance-class-warlock") or ns.GuideByID("horde-class-warlock"))
end
local function NpcName(id, english)
  local guide = WarlockGuide()
  return (guide and ns.NpcName and ns.NpcName(guide, id)) or english
end
local function ItemName(id, english)
  local guide = WarlockGuide()
  return (guide and ns.ItemName and ns.ItemName(guide, id)) or english
end

local PICTURES = {}

-- The sidebar of the options: Help, then News with the yellow "New".
function PICTURES.tab(pic)
  local bar = CreateFrame("Frame", nil, pic)
  bar:SetSize(190, 96)
  bar:SetPoint("CENTER")
  ns.RoundedRect(bar, 4, C.header, "BACKGROUND", 0, -8)
  local function Tab(y, label, chosen)
    local row = CreateFrame("Frame", nil, bar)
    row:SetSize(190, 30)
    row:SetPoint("TOPLEFT", 0, y)
    local text = ns.Text(row, 13, chosen and C.text or C.dim)
    text:SetPoint("LEFT", 16, 0)
    text:SetText(label)
    return row
  end
  Tab(-4, L.TAB_CLASS)
  Tab(-34, L.TAB_HELP)
  local news = Tab(-64, L.TAB_NEWS, true)
  local dot = Icon(news, "circle", 7, C.quest)
  dot:SetPoint("RIGHT", -56, 0)
  local badge = ns.Text(news, 11, C.quest, nil, ns.DISPLAY_FONT)
  badge:SetPoint("LEFT", dot, "RIGHT", 5, 0)
  badge:SetText(L.NEWS_BADGE)
  Glow(pic, news, 4)
end

-- The mount guide: its title, and the row that takes you to the dungeon's guide.
function PICTURES.mount(pic)
  local title = MockTitle(pic, L.CLASS_MOUNT_GUIDE:format(L.CLASS_MOUNT_NAME_WARLOCK))
  title:SetPoint("TOP", 0, -14)
  local row = MockCare(pic, "shield", L.CARE_MOUNT_LABEL .. ":", L.CARE_MOUNT_DUNGEON:format(L.NEWS_PIC_DUNGEON))
  row:SetPoint("TOP", title, "BOTTOM", 0, -18)
  Glow(pic, row, 5)
end

-- The chain row under a stop, glowing.
function PICTURES.chain(pic)
  local title = MockTitle(pic, L.NEWS_PIC_ZONE)
  title:SetPoint("TOP", 0, -14)
  local row = MockCare(pic, "list", L.CARE_CHAIN_LABEL,
    L.CARE_CHAIN_GO_MORE:format(L.NEWS_PIC_CHAIN_QUEST, 1, L.CARE_CHAIN_OPENS_ONE))
  row:SetPoint("TOP", title, "BOTTOM", 0, -18)
  Glow(pic, row, 5)
end

-- What Is Love?'s steps: two done, the torch at Talen's fire now, the cart next.
function PICTURES.task(pic)
  local list = CreateFrame("Frame", nil, pic)
  list:SetSize(PIC_W - 28, 104)
  list:SetPoint("CENTER")
  local lines = {
    { L.TASK_TALK:format(NpcName(185404, "Relathor Moonsong")), "done" },
    { L.TASK_TORCH:format(ItemName(190307, "Unlit Torch")), "done" },
    { L.TASK_LIGHT:format(NpcName(3846, "Talen")), "now" },
    { L.TASK_BURN:format(ItemName(190308, "Burning Torch")), "next" },
  }
  local now
  for i, line in ipairs(lines) do
    local row = CreateFrame("Frame", nil, list)
    row:SetSize(PIC_W - 28, 24)
    row:SetPoint("TOPLEFT", 0, -(i - 1) * 26)
    if line[2] == "done" then
      ns.RoundedRect(row, 3, C.doneStrip or { C.done[1], C.done[2], C.done[3], 0.15 }, "BACKGROUND", 0, -8)
    elseif line[2] == "now" then
      ns.RoundedRect(row, 3, C.card, "BACKGROUND", 0, -8)
      now = row
    end
    local mark = Icon(row, line[2] == "done" and "check" or "objective", 12,
      line[2] == "done" and C.done or (line[2] == "now" and C.accent or C.dim))
    mark:SetPoint("LEFT", 6, 0)
    local text = ns.Text(row, 11, line[2] == "next" and C.dim or C.text)
    text:SetPoint("LEFT", 24, 0)
    text:SetPoint("RIGHT", -4, 0)
    text:SetJustifyH("LEFT")
    text:SetWordWrap(false)
    text:SetText(line[1])
  end
  Glow(pic, now, 3)
end

-- Full bags: a grey item goes, the quest item comes in; under it, the option, glowing.
function PICTURES.junk(pic)
  local size, gap = 30, 6
  local slots = CreateFrame("Frame", nil, pic)
  slots:SetPoint("TOP", 0, -20)
  local x = 0
  for i = 1, 4 do
    local s = Slot(slots, size, i == 4 and "close" or "dot", i == 4 and C.danger or C.muted,
      i == 4 and { C.danger[1], C.danger[2], C.danger[3], 0.8 } or nil)
    s:SetPoint("LEFT", x, 0)
    x = x + size + gap
  end
  local arrow = Icon(slots, "chevron", 16, C.accent)
  arrow:SetPoint("LEFT", x + 2, 0)
  x = x + 24
  Slot(slots, size, "bang", C.quest, { C.quest[1], C.quest[2], C.quest[3], 1 }):SetPoint("LEFT", x, 0)
  x = x + size + gap
  Slot(slots, size, "levelup", C.done, { C.done[1], C.done[2], C.done[3], 1 }):SetPoint("LEFT", x, 0)
  slots:SetSize(x + size, size)
  local switch = MockSwitch(pic, L.NEWS_DELETE_JUNK_TITLE)
  switch:SetPoint("BOTTOM", 0, 20)
  Glow(pic, switch, 4)
end

-- The tier 0.5 guide: its title, and an orange "Watch out" under a step.
function PICTURES.armor(pic)
  local title = MockTitle(pic, L.CLASS_ARMOR_GUIDE:format(L.NEWS_PIC_CLASS))
  title:SetPoint("TOP", 0, -14)
  local row = MockCare(pic, "bang", L.ALERT_LABEL .. ":", L.NEWS_PIC_ALERT)
  row:SetPoint("TOP", title, "BOTTOM", 0, -18)
  Glow(pic, row, 5)
end

-- Wings of Blackrock Spire and Dire Maul, one guide each, as in the guide list.
function PICTURES.wings(pic)
  local list = CreateFrame("Frame", nil, pic)
  list:SetSize(PIC_W - 28, 112)
  list:SetPoint("CENTER")
  local chosen
  for i, area in ipairs({ 1583, 915832, 10027, 10025 }) do
    local guide = ns.GuideByID and (ns.GuideByID("alliance-dungeon-" .. area) or ns.GuideByID("horde-dungeon-" .. area))
    local row = CreateFrame("Frame", nil, list)
    row:SetSize(PIC_W - 28, 26)
    row:SetPoint("TOPLEFT", 0, -(i - 1) * 28)
    ns.RoundedRect(row, 3, i == 2 and C.card or C.header, "BACKGROUND", 0, -8)
    Icon(row, "dungeon", 12, i == 2 and C.accent or C.dim):SetPoint("LEFT", 8, 0)
    local text = ns.Text(row, 11, i == 2 and C.text or C.dim)
    text:SetPoint("LEFT", 26, 0)
    text:SetPoint("RIGHT", -6, 0)
    text:SetJustifyH("LEFT")
    text:SetWordWrap(false)
    text:SetText(guide and ns.GuideTitle and ns.GuideTitle(guide) or tostring(area))
    if i == 2 then chosen = row end
  end
  Glow(pic, chosen, 3)
end

-- The Ectoplasmic Distiller's objectives, the Greater Eternal Essence picked: the silver strip
-- and the edge on its line, the others dim.
PICK_ITEMS = { 16000, 16203, 13423 }
function PICTURES.pick(pic)
  local function Name(id, english)
    local info = Api.GetItemInfo(id)
    return info and info.name or (ns.Localized and ns.Localized(english)) or english
  end
  local list = CreateFrame("Frame", nil, pic)
  list:SetSize(PIC_W - 28, 88)
  list:SetPoint("CENTER")
  local lines = {
    { "0/1 " .. Name(16000, "Delicate Arcanite Converter") },
    { "0/4 " .. Name(16203, "Greater Eternal Essence"), true },
    { "0/10 " .. Name(13423, "Stonescale Oil") },
  }
  local picked
  for i, line in ipairs(lines) do
    local row = CreateFrame("Frame", nil, list)
    row:SetSize(PIC_W - 28, 26)
    row:SetPoint("TOPLEFT", 0, -(i - 1) * 30)
    if line[2] then
      local r, g, b = unpack(C.accent)
      ns.RoundedRect(row, 3, { r, g, b, 0.12 }, "BACKGROUND", 0, -8)
      local edge = row:CreateTexture(nil, "ARTWORK")
      edge:SetColorTexture(r, g, b, 1)
      edge:SetSize(2, 18)
      edge:SetPoint("LEFT", 2, 0)
      picked = row
    end
    Icon(row, "objective", 12, line[2] and C.accent or C.dim):SetPoint("LEFT", 10, 0)
    local text = ns.Text(row, 11, line[2] and C.text or C.dim)
    text:SetPoint("LEFT", 28, 0)
    text:SetPoint("RIGHT", -4, 0)
    text:SetJustifyH("LEFT")
    text:SetWordWrap(false)
    text:SetText(line[1])
  end
  Glow(pic, picked, 3)
end

-- The page ---------------------------------------------------------------------------------

-- A glow under what it lights, over the picture's background (a raise of the panel moves them).
local function Stack(glow)
  local base = glow.base:GetFrameLevel()
  if glow:GetFrameLevel() ~= base + 1 then glow:SetFrameLevel(base + 1) end
  if glow.target:GetFrameLevel() ~= base + 2 then glow.target:SetFrameLevel(base + 2) end
end

local built
local function Build(kit)
  local page = kit.pages.news
  if built or not page then return end
  built = true
  local batch = LatestBatch()
  local last = kit.PageTitle(page, L.NEWS_TITLE:format(batch.since), L.NEWS_INTRO)
  local width = kit.CONTENT_WIDTH
  local cards = {}

  if #batch.items > 0 then last = kit.SectionTitle(page, last, L.NEWS_SECTION_NEW) end
  for i, item in ipairs(batch.items) do
    -- A card: the picture on the left; the title, what it does and the button on the right.
    local card = CreateFrame("Frame", nil, page)
    card:SetSize(width, PIC_H + 24)
    kit.Below(card, page, last, i == 1 and 12 or 10)
    ns.RoundedRect(card, 6, C.edge, "BACKGROUND", 0, -8)
    ns.RoundedRect(card, 5, C.card, "BACKGROUND", 1, -7)
    local pic = CreateFrame("Frame", nil, card)
    pic:SetSize(PIC_W, PIC_H)
    pic:SetPoint("TOPLEFT", 12, -12)
    ns.RoundedRect(pic, 5, C.window, "BACKGROUND", 0, -8)
    if PICTURES[item.picture] then PICTURES[item.picture](pic) end
    local inner = width - PIC_W - 12 - 18 - 14
    local title = ns.Text(card, 15, C.text, nil, ns.DISPLAY_FONT)
    title:SetPoint("TOPLEFT", pic, "TOPRIGHT", 18, -2)
    title:SetWidth(inner)
    title:SetText(L[item.title] or item.title)
    local text = ns.Text(card, 12, C.dim)
    text:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    text:SetWidth(inner)
    text:SetSpacing(3)
    text:SetText(L[item.text] or item.text)
    local show
    if item.tab or item.open then
      show = ns.FlatButton(card, 120, 26, L.NEWS_SHOW, 12, function()
        if item.tab and ns.ShowSetting then
          ns.ShowSetting(item.tab, item.setting)
        elseif item.open then
          ns.OpenSettings(item.open[1], item.open[2])
        end
      end)
      -- (a real button, the add-on's look: a card with an edge, lighter under the mouse)
      local edge = ns.RoundedRect(show, 6, { C.accent[1], C.accent[2], C.accent[3], 0.5 }, "BACKGROUND", 0, -8)
      local fill = ns.RoundedRect(show, 5, C.window, "BACKGROUND", 1, -7)
      show.background:SetColor(0, 0, 0, 0)
      show.text:SetTextColor(unpack(C.text))
      show:SetScript("OnEnter", function()
        fill:SetColor(unpack(C.cardHover))
        edge:SetColor(unpack(C.accent))
      end)
      show:SetScript("OnLeave", function()
        fill:SetColor(unpack(C.window))
        edge:SetColor(C.accent[1], C.accent[2], C.accent[3], 0.5)
      end)
      show:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -12)
    end
    cards[#cards + 1] = { card = card, title = title, text = text, show = show }
    last = card
  end

  -- The improvements and the fixes: one line each, a mark on the left.
  local function List(keys, sectionText, mark, color)
    if not keys or #keys == 0 then return end
    last = kit.SectionTitle(page, last, sectionText)
    for i, key in ipairs(keys) do
      local line = ns.Text(page, 12, C.text)
      line.indent = 24
      line:SetWidth(width - 24)
      line:SetSpacing(3)
      line:SetText(L[key] or key)
      kit.Below(line, page, last, i == 1 and 12 or 8)
      local icon = Icon(page, mark, 13, color)
      icon:SetPoint("TOPLEFT", line, "TOPLEFT", -22, 0)
      last = line
    end
  end
  List(batch.better, L.NEWS_SECTION_BETTER, "plus", C.accent)
  List(batch.fixes, L.NEWS_SECTION_FIXES, "check", C.done)

  -- A card is as tall as its picture or its words, whichever is taller (the font may measure
  -- zero until it loads: measured again every moment while the panel shows).
  kit.sizers[#kit.sizers + 1] = function()
    for _, c in ipairs(cards) do
      local words = 12 + kit.TextHeight(c.title) + 8 + kit.TextHeight(c.text) + (c.show and (12 + 26) or 0) + 14
      c.card:SetHeight(math.max(PIC_H + 24, words))
    end
  end

  for _, glow in ipairs(glows) do Stack(glow) end
  -- The glows breathe while the tab shows, under what they light.
  local t = 0
  page:SetScript("OnUpdate", function(_, elapsed)
    t = t + elapsed
    local a = 0.7 + 0.3 * math.sin(t * 3)
    for _, glow in ipairs(glows) do
      glow:SetAlpha(a)
      Stack(glow)
    end
  end)
end

-- Unread: the yellow dot on the gear and "New" on the tab --------------------------------

function ns.NewsUnread()
  local batch = LatestBatch()
  if not (ns.db and batch) then return false end
  return ns.db.newsRead ~= batch.since
end

local dot, tabMark
local function UpdateMarks()
  local unread = ns.NewsUnread()
  local gear = ns.settingsButton
  if gear and not dot and unread then
    dot = gear:CreateTexture(nil, "OVERLAY", nil, 7)
    dot:SetTexture(ns.MEDIA .. "circle")
    dot:SetSize(7, 7)
    dot:SetPoint("TOPRIGHT", gear, "TOPRIGHT", 1, 1)
    dot:SetVertexColor(unpack(C.quest))
  end
  if dot then dot:SetShown(unread) end
  local kit = ns.SettingsKit
  local tab = kit and kit.tabs and kit.tabs.news
  if tab and not tabMark and unread then
    tabMark = CreateFrame("Frame", nil, tab)
    tabMark:SetSize(60, 16)
    tabMark:SetPoint("RIGHT", -12, 0)
    local mark = Icon(tabMark, "circle", 7, C.quest)
    mark:SetPoint("LEFT", 0, 0)
    local word = ns.Text(tabMark, 11, C.quest, nil, ns.DISPLAY_FONT)
    word:SetPoint("LEFT", mark, "RIGHT", 5, 0)
    word:SetText(L.NEWS_BADGE)
  end
  if tabMark then tabMark:SetShown(unread) end
end
ns.UpdateNewsMarks = UpdateMarks

function ns.MarkNewsRead()
  local batch = LatestBatch()
  if ns.db and batch then ns.db.newsRead = batch.since end
  UpdateMarks()
end

local kit = ns.SettingsKit
if kit then
  -- (any tab chosen runs the refreshers: the page is built the first time it shows, with the
  -- guides and their names loaded, and the News tab shown is the news read)
  kit.refreshers[#kit.refreshers + 1] = function()
    if not kit.IsShown("news") then return end
    Build(kit)
    if ns.NewsUnread() then ns.MarkNewsRead() end
  end
end

-- Login: the marks. A new install has nothing unread: what it runs is what it got.
local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
local newInstall = false
events:SetScript("OnEvent", function(self, event, arg1)
  if event == "ADDON_LOADED" then
    if arg1 == ADDON_NAME then
      local db = _G.GuideMeDB
      newInstall = type(db) ~= "table" or not (type(db.maps) == "table" and next(db.maps)) and db.settings == nil
      self:UnregisterEvent("ADDON_LOADED")
    end
  elseif event == "PLAYER_LOGIN" then
    if not ns.db then return end
    if newInstall and not ns.db.newsRead then ns.db.newsRead = LatestBatch().since end
    UpdateMarks()
    -- (the items of the line-picking picture: asked for now, in your language by the time the tab
    -- opens)
    for _, id in ipairs(PICK_ITEMS) do Api.GetItemInfo(id, true) end
  end
end)
