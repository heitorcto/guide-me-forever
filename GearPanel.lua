-- guide.me: the Gear tab of the options (20/11/2026, the user's request; Gear.lua works it out).
--   the class (yours; "Another class" opens the nine to look at)
--   the spec, as words with a silver line under the chosen one, like the Guides tab's kinds;
--   for your class, which spec the item score uses and how it was found, with a link to use the
--   one you look at; when guide.me can't tell your spec, a warning to pick it
--   the band of levels ("Now (level 33)", "Up to 40", "Up to 50", "At 60") and "With dungeons"
--   one row per slot, in the character sheet's order (two rings, two trinkets): the best item
--   in its quality colour, how much better it is than what you wear ("+23%", or "Yours"), and
--   under it where it comes from, a link that takes the arrow there (or opens the dungeon's
--   guide); "3 more" under the slot's name shows the next ones. The game's item tooltip under
--   the mouse.
-- Built on SettingsPanel.lua's pieces (ns.SettingsKit), in its "gear" page.

local _, ns = ...
local L, Api = ns.L, ns.Api
local C, Text = ns.COLORS, ns.Text
local kit = ns.SettingsKit
if not (kit and kit.pages and kit.pages.gear) then return end

local page = kit.pages.gear
local W = kit.CONTENT_WIDTH
local Below, Note = kit.Below, kit.Note

local CHIP_HEIGHT = 24
local CHIP_GAP = 18
-- (05/12/2026, the user: "melhorar a exibição desses itens, está difícil assim"): each slot is a
-- card, its name on top with "3 more" at the right, and each item a row with a big icon, its name
-- in the quality colour, where it comes from under it, and what it's worth to you at the right.
local CARD_PAD = 12
local CARD_HEAD = 30 -- the slot's name
local ICON = 32
local ENTRY_HEIGHT = 46 -- an item: its icon, name and source
local EMPTY_HEIGHT = 26 -- a card with nothing in it: one line of words
local SLOT_WIDTH = CARD_PAD -- (where the entries start in the card)
local MORE_SHOWN = 3 -- the next ones under "3 more"
local REDRAW = 0.25 -- seconds: while the items are being scored
local QUALITY = {
  [0] = { 0.62, 0.62, 0.62 }, [1] = { 1, 1, 1 }, [2] = { 0.12, 1, 0 }, [3] = { 0, 0.44, 0.87 },
  [4] = { 0.64, 0.21, 0.93 }, [5] = { 1, 0.5, 0 },
}

-- The rows of the tab: { key of Gear.lua's row, index (the second ring...), label }.
local DISPLAY = {
  { key = "head" }, { key = "neck" }, { key = "shoulder" }, { key = "back" }, { key = "chest" },
  { key = "wrist" }, { key = "hands" }, { key = "waist" }, { key = "legs" }, { key = "feet" },
  { key = "finger", index = 1 }, { key = "finger", index = 2 },
  { key = "trinket", index = 1 }, { key = "trinket", index = 2 },
  { key = "mainhand" }, { key = "offhand" }, { key = "ranged" },
}
-- Classes with no ranged weapon to score (their slot holds a libram, totem or idol).
local NO_RANGED = { PALADIN = true, SHAMAN = true, DRUID = true }

-- (an empty table before the saved variables load: the switch below asks while it is built)
local function UI() return ns.db and ns.UISettings("gear") or {} end

local function OwnClass() return Api.GetPlayerClassToken() end

local function ViewClass()
  local class = UI().class
  if class and ns.ITEM_WEIGHTS and ns.ITEM_WEIGHTS[class] then return class end
  return OwnClass()
end

local function ViewSpec(class)
  local ui = UI()
  ui.spec = ui.spec or {}
  local specs = ns.GearSpecs(class)
  local wanted = ui.spec[class]
  for _, spec in ipairs(specs) do
    if spec.key == wanted then return spec, specs end
  end
  local default
  if class == OwnClass() then
    local mine = ns.ItemSpec and ns.ItemSpec()
    default = mine and mine.key
  end
  default = default or (ns.ITEM_DEFAULT_SPEC and ns.ITEM_DEFAULT_SPEC[class])
  for _, spec in ipairs(specs) do
    if spec.key == default then return spec, specs end
  end
  return specs[1], specs
end

local function ViewBand()
  local bands = ns.GearBands(Api.GetPlayerLevel() or 1)
  local wanted = UI().band
  for _, band in ipairs(bands) do
    if band.key == wanted then return band, bands end
  end
  return bands[1], bands
end

local function Dungeons()
  local on = UI().dungeons
  if on == nil then return true end
  return on
end

-- Chips: words with a silver line under the chosen one; they wrap onto more lines when they
-- don't fit. row.Set(list of { key, label }, chosen key, pick(key)).
local function ChipRow(after, gap)
  local row = CreateFrame("Frame", nil, page)
  row:SetSize(W, CHIP_HEIGHT)
  Below(row, page, after, gap)
  row.chips = {}
  local function Paint(chip)
    local on = chip.key == row.chosen
    chip.text:SetTextColor(unpack((on or chip.hover) and C.text or C.dim))
    chip.line:SetShown(on)
  end
  function row.Layout()
    -- (hidden: no room in the page, the next piece moves up)
    if not row:IsShown() then
      row:SetHeight(1)
      return
    end
    local x, y = 0, 0
    for _, chip in ipairs(row.chips) do
      if chip:IsShown() then
        local width = chip.text:GetStringWidth() or 0
        if width <= 0 then width = #(chip.text:GetText() or "") * 7 end
        chip:SetWidth(width + 2)
        if x > 0 and x + width > W then
          x, y = 0, y + CHIP_HEIGHT
        end
        chip:ClearAllPoints()
        chip:SetPoint("TOPLEFT", row, "TOPLEFT", x, -y)
        x = x + width + 2 + CHIP_GAP
      end
    end
    row:SetHeight(y + CHIP_HEIGHT)
  end
  function row.Set(list, chosen, pick)
    row.chosen = chosen
    for i, entry in ipairs(list) do
      local chip = row.chips[i]
      if not chip then
        chip = CreateFrame("Button", nil, row)
        chip:SetHeight(CHIP_HEIGHT)
        chip.text = Text(chip, 12, C.dim)
        chip.text:SetJustifyV("MIDDLE")
        chip.text:SetPoint("LEFT", 0, 3)
        chip.line = chip:CreateTexture(nil, "ARTWORK")
        chip.line:SetColorTexture(unpack(C.accent))
        chip.line:SetHeight(2)
        chip.line:SetPoint("BOTTOMLEFT", 0, 2)
        chip.line:SetPoint("BOTTOMRIGHT", 0, 2)
        chip:SetScript("OnEnter", function(self) self.hover = true Paint(self) end)
        chip:SetScript("OnLeave", function(self) self.hover = false Paint(self) end)
        chip:SetScript("OnClick", function(self) if self.pick then self.pick(self.key) end end)
        row.chips[i] = chip
      end
      chip.key, chip.pick = entry.key, pick
      chip.text:SetText(entry.label)
      chip:Show()
      Paint(chip)
    end
    for i = #list + 1, #row.chips do row.chips[i]:Hide() end
    row.Layout()
  end
  kit.sizers[#kit.sizers + 1] = row.Layout
  return row
end

-- A plain link ("Another class", "Use this spec for the item score").
local function Link(after, gap, onClick)
  local button = CreateFrame("Button", nil, page)
  button:SetSize(W, 18)
  Below(button, page, after, gap)
  button.text = Text(button, 11, C.accent)
  button.text:SetJustifyV("MIDDLE")
  button.text:SetPoint("LEFT", 0, 0)
  ns.LinkStyle(button, button.text)
  button:SetScript("OnClick", onClick)
  return button
end

-- The page -------------------------------------------------------------------------------

local Refresh, DrawRows

local last = kit.PageTitle(page, L.TAB_GEAR, L.GEAR_SUBTITLE)

-- The class: yours, or the one you look at, and a link to the others.
local classNote = Note(page, last, "", 14)
local showClasses = false
local classLink = Link(classNote, 4, function()
  if ViewClass() ~= OwnClass() then
    UI().class = nil
    showClasses = false
  else
    showClasses = not showClasses
  end
  Refresh()
end)
local classChips = ChipRow(classLink, 6)

-- The spec.
local specTitle = kit.SectionTitle(page, classChips, L.GEAR_SECTION_SPEC)
local specChips = ChipRow(specTitle, 8)
local specNote = Note(page, specChips, "", 6)
local specLink = Link(specNote, 4, function()
  local class = ViewClass()
  local spec = ViewSpec(class)
  local mine = ns.ItemSpec and ns.ItemSpec()
  if not (spec and mine) then return end
  if mine.source == "chosen" and mine.key == spec.key then
    ns.SetItemSpec(nil)
  else
    ns.SetItemSpec(spec.key)
  end
  Refresh()
end)

-- The band and the dungeons.
local bandTitle = kit.SectionTitle(page, specLink, L.GEAR_SECTION_LEVELS)
local bandChips = ChipRow(bandTitle, 8)
local dungeonSwitch = kit.Switch(page, bandChips, L.GEAR_WITH_DUNGEONS,
  function() return Dungeons() end,
  function(on)
    UI().dungeons = on and true or false
    Refresh()
  end)

local listTitle = kit.SectionTitle(page, dungeonSwitch, L.GEAR_SECTION_ITEMS)
local status = Note(page, listTitle, "", 8)

-- The rows ---------------------------------------------------------------------------------

local function ShowTip(owner, lines)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  for i, line in ipairs(lines) do
    local color = i == 1 and C.text or C.dim
    GameTooltip:AddLine(line, color[1], color[2], color[3], true)
  end
  GameTooltip:Show()
end

-- An item: a big icon, the name and under it where it comes from; at the right, what it's worth to
-- you ("+80%") and under it the level it asks for. A hairline over every item but the first.
local function NewEntry(parent)
  local entry = CreateFrame("Frame", nil, parent)
  entry:SetSize(W - 2 * CARD_PAD, ENTRY_HEIGHT)
  entry.rule = entry:CreateTexture(nil, "BORDER")
  entry.rule:SetColorTexture(1, 1, 1, 0.06)
  entry.rule:SetHeight(1)
  entry.rule:SetPoint("TOPLEFT", 0, 0)
  entry.rule:SetPoint("TOPRIGHT", 0, 0)
  local item = CreateFrame("Button", nil, entry)
  item:SetPoint("TOPLEFT", 0, -6)
  item:SetSize(ICON, ICON)
  entry.item = item
  item.icon = item:CreateTexture(nil, "ARTWORK")
  item.icon:SetAllPoints()
  item.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  item.frame = item:CreateTexture(nil, "OVERLAY")
  item.frame:SetPoint("TOPLEFT", -1, 1)
  item.frame:SetPoint("BOTTOMRIGHT", 1, -1)
  item.frame:SetTexture(ns.MEDIA .. "outline")
  item.frame:SetAlpha(0.8)
  item.gain = Text(entry, 14, C.done, nil, ns.DISPLAY_FONT)
  item.gain:SetJustifyH("RIGHT")
  item.gain:SetPoint("TOPRIGHT", entry, "TOPRIGHT", 0, -7)
  item.level = Text(entry, 11, C.dim)
  item.level:SetJustifyH("RIGHT")
  item.level:SetPoint("TOPRIGHT", item.gain, "BOTTOMRIGHT", 0, -3)
  item.name = Text(entry, 13, C.text)
  item.name:SetWordWrap(false)
  item.name:SetPoint("TOPLEFT", item, "TOPRIGHT", 10, -1)
  item.name:SetPoint("RIGHT", entry, "RIGHT", -96, 0)
  local function Over(self)
    if item.link then
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetHyperlink(item.link)
      GameTooltip:Show()
    end
  end
  item:SetScript("OnEnter", Over)
  item:SetScript("OnLeave", function() GameTooltip:Hide() end)
  -- (the name shows the item's tooltip too)
  local nameButton = CreateFrame("Button", nil, entry)
  nameButton:SetAllPoints(item.name)
  nameButton:SetScript("OnEnter", Over)
  nameButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
  local source = CreateFrame("Button", nil, entry)
  source:SetPoint("TOPLEFT", item.name, "BOTTOMLEFT", 0, -4)
  source:SetPoint("RIGHT", entry, "RIGHT", -96, 0)
  source:SetHeight(16)
  source.text = Text(source, 11, C.dim)
  source.text:SetJustifyV("MIDDLE")
  source.text:SetWordWrap(false)
  -- (one point only, set before the card: the card hangs from the text, and the text moved after it
  -- was refused by the game as anchoring to a region that depends on it; 10/12/2026. The button as
  -- wide as the words, FitLine below; ns.LinkStyle moves it in by the card's padding)
  source.text:SetPoint("LEFT", source, "LEFT", 0, 0)
  source.line = ns.LinkStyle(source, source.text)
  function source.FitLine()
    local width = source.text.GetUnboundedStringWidth and source.text:GetUnboundedStringWidth()
      or source.text:GetStringWidth() or 0
    local room = (source:GetWidth() or 0) - ns.LINK_PAD
    if room > 0 then width = math.min(width, room) end
    source.text:SetWidth(math.max(1, math.ceil(width) + 1))
  end
  kit.sizers[#kit.sizers + 1] = source.FitLine
  source:HookScript("OnEnter", function(self) if self.tip then ShowTip(self, self.tip) end end)
  source:HookScript("OnLeave", function(self)
    GameTooltip:Hide()
    if not self.action then self.text:SetTextColor(unpack(C.dim)) end
  end)
  source:SetScript("OnClick", function(self)
    GameTooltip:Hide()
    if self.action then ns.GearGo(self.action, self.itemName) end
  end)
  entry.source = source
  return entry
end

-- Fills an entry with a pick; worn = the score of what it replaces (nil: another class's look).
local function FillEntry(entry, pick, worn, yours)
  local item, source = entry.item, entry.source
  item.link = pick.link
  item.icon:SetTexture(pick.icon or (ns.MEDIA .. "circle"))
  item.name:SetText(pick.name or "?")
  local quality = QUALITY[pick.quality or 1] or QUALITY[1]
  item.name:SetTextColor(unpack(quality))
  item.frame:SetVertexColor(quality[1], quality[2], quality[3])
  local right, color = "", C.dim
  if yours then
    right, color = L.GEAR_YOURS, C.done
  elseif worn then
    if worn <= 0 then
      right, color = L.GEAR_NEW, C.done
    else
      local percent = (pick.score - worn) / worn * 100
      local value = math.min(999, math.floor(math.abs(percent) + 0.5))
      if percent >= 2 then
        right, color = "+" .. value .. "%", C.done
      elseif percent <= -2 then
        right, color = "-" .. value .. "%", C.dim
      else
        right, color = L.GEAR_SAME, C.dim
      end
    end
  end
  local level = Api.GetPlayerLevel() or 1
  item.gain:SetText(right)
  item.gain:SetTextColor(unpack(color))
  item.level:SetText(pick.required and pick.required > level and L.GEAR_LEVEL:format(pick.required) or "")
  local first = pick.sources and pick.sources[1]
  if first then
    local text, tip, action = ns.GearSourceText(first, pick.name)
    -- (more than one source: they all go in the tip)
    for i = 2, #pick.sources do
      local other = ns.GearSourceText(pick.sources[i], pick.name)
      tip[#tip + 1] = other
    end
    source.text:SetText(text)
    source.tip, source.action, source.itemName = tip, action, pick.name
    source.line.off = action == nil
    source.line:SetShown(action ~= nil)
    -- (no place to go: the words stay plain, in from the padding no more)
    source.text:SetPoint("LEFT", source, "LEFT", action and 9 or 0, 0)
    source.text:SetTextColor(unpack(action and C.accent or C.dim))
    source.FitLine()
  else
    source.text:SetText("")
    source.tip, source.action = nil, nil
    source.line.off = true
    source.line:Hide()
  end
  entry:Show()
end

local rows = {}
local previous = status
for i, display in ipairs(DISPLAY) do
  local row = CreateFrame("Frame", nil, page)
  row:SetSize(W, CARD_HEAD + ENTRY_HEIGHT + 4)
  Below(row, page, previous, i == 1 and 12 or 8)
  row.display = display
  ns.EdgedRect(row, 6, C.card)
  row.slot = Text(row, 12, C.text, nil, ns.DISPLAY_FONT)
  row.slot:SetWordWrap(false)
  row.slot:SetPoint("TOPLEFT", CARD_PAD, -10)
  row.slot:SetText(L["GEAR_SLOT_" .. display.key:upper() .. (display.index and tostring(display.index) or "")])
  row.more = CreateFrame("Button", nil, row)
  row.more:SetSize(120, 16)
  row.more:SetPoint("TOPRIGHT", -CARD_PAD, -9)
  row.more.text = Text(row.more, 11, C.accent)
  row.more.text:SetJustifyH("RIGHT")
  row.more.text:SetJustifyV("MIDDLE")
  row.more.text:SetPoint("RIGHT", 0, 0)
  ns.LinkStyle(row.more, row.more.text)
  row.more:SetScript("OnClick", function()
    row.expanded = not row.expanded
    DrawRows(true)
  end)
  row.empty = Text(row, 11, C.dim)
  row.empty:SetPoint("TOPLEFT", CARD_PAD, -CARD_HEAD)
  row.empty:SetWidth(W - 2 * CARD_PAD)
  row.entries = {}
  for e = 1, 1 + MORE_SHOWN do
    local entry = NewEntry(row)
    entry:SetPoint("TOPLEFT", row, "TOPLEFT", CARD_PAD, -CARD_HEAD - (e - 1) * ENTRY_HEIGHT)
    entry:Hide()
    row.entries[e] = entry
  end
  rows[i] = row
  previous = row
end

-- Draws the rows from the look (Gear.lua).
local look, drawn
DrawRows = function(force)
  if not look then
    for _, row in ipairs(rows) do row:Hide() end
    status:SetText("")
    return
  end
  if not force and drawn == look.version and look.done then return end
  drawn = look.version
  local class = ViewClass()
  local worn = look.own and look.worn or nil
  for _, row in ipairs(rows) do
    local display = row.display
    local picks = look.rows[display.key] or {}
    local index = display.index or 1
    local wornList = worn and worn[display.key] or {}
    -- What it replaces: the worn one of the same rank (the better ring for the first row).
    local wornScore = worn and (wornList[index] and wornList[index].score or 0) or nil
    -- The best; the next ones under "3 more" (for a pair of rows, under the second). With a
    -- two-hand weapon best, the off hand has none: its picks are the next ones, for a one-hand.
    local main, alts = nil, {}
    local from
    if display.key == "offhand" and look.twoHand then
      from = 1
    else
      main = picks[index]
      if not display.index then from = 2 elseif index == 2 then from = 3 end
    end
    if from then
      for k = from, from + MORE_SHOWN - 1 do
        if picks[k] then alts[#alts + 1] = picks[k] end
      end
    end
    row:SetShown(not (display.key == "ranged" and NO_RANGED[class]))

    local used = 0
    local function Put(pick)
      used = used + 1
      local entry = row.entries[used]
      entry:ClearAllPoints()
      entry:SetPoint("TOPLEFT", row, "TOPLEFT", CARD_PAD, -CARD_HEAD - (used - 1) * ENTRY_HEIGHT)
      entry.rule:SetShown(used > 1)
      local yours = false
      for _, w in ipairs(wornList) do
        if w.id == pick.id then yours = true end
      end
      FillEntry(entry, pick, wornScore, yours)
    end
    if main then
      Put(main)
      row.empty:Hide()
    else
      -- (a line of words in the best one's place)
      used = 1
      if display.key == "offhand" and look.twoHand then
        row.empty:SetText(L.GEAR_OFFHAND_TWOHAND)
      else
        row.empty:SetText(look.done and L.GEAR_NOTHING or L.GEAR_LOOKING)
      end
      row.empty:Show()
    end
    if row.expanded then
      for _, pick in ipairs(alts) do Put(pick) end
    end
    for e = used + 1, #row.entries do row.entries[e]:Hide() end
    if not main then row.entries[1]:Hide() end
    row.more:SetShown(#alts > 0)
    row.more.text:SetText(row.expanded and L.GEAR_LESS or L.GEAR_MORE:format(#alts))
    -- (a row with only words in it is one line high, unless "3 more" sits under its name)
    local height = CARD_HEAD + math.max(1, used) * ENTRY_HEIGHT + 2
    if not main and used == 1 then height = CARD_HEAD + EMPTY_HEIGHT end
    row:SetHeight(height)
  end
  -- How far the look is.
  if not look.done then
    local waiting = #look.waiting
    if look.i <= #look.ids and waiting == 0 then
      status:SetText(L.GEAR_STATUS_READING:format(math.min(look.i, look.total), look.total))
    else
      status:SetText(waiting == 1 and L.GEAR_STATUS_WAITING_ONE or L.GEAR_STATUS_WAITING:format(waiting))
    end
  elseif (look.missing or 0) > 0 then
    status:SetText(L.GEAR_STATUS_MISSING:format(look.missing))
  else
    status:SetText(look.own and L.GEAR_STATUS_YOURS or L.GEAR_STATUS_OTHER)
  end
end

-- Everything from the settings: the chips, the spec's line, and a new look when they changed.
Refresh = function()
  local own = OwnClass()
  local class = ViewClass()
  local classes = {}
  for _, token in ipairs(ns.GEAR_CLASSES) do
    classes[#classes + 1] = { key = token, label = Api.GetClassName(token) or token }
  end
  classNote:SetText(L.GEAR_CLASS:format(Api.GetClassName(class) or class or "?"))
  if class ~= own then
    classLink.text:SetText(L.GEAR_CLASS_MINE:format(Api.GetClassName(own) or own or "?"))
  else
    classLink.text:SetText(showClasses and L.GEAR_CLASS_HIDE or L.GEAR_CLASS_OTHER)
  end
  local chipsShown = showClasses or class ~= own
  classChips:SetShown(chipsShown)
  if chipsShown then
    classChips.Set(classes, class, function(key)
      UI().class = key ~= own and key or nil
      Refresh()
    end)
  else
    classChips:SetHeight(1)
  end

  local spec, specs = ViewSpec(class)
  local list = {}
  for _, s in ipairs(specs) do list[#list + 1] = { key = s.key, label = s.name } end
  specChips.Set(list, spec and spec.key, function(key)
    local ui = UI()
    ui.spec = ui.spec or {}
    ui.spec[class] = key
    Refresh()
  end)

  -- Your class: which spec the item score uses, and the link to use the one shown.
  local mine = class == own and ns.ItemSpec and ns.ItemSpec()
  if mine then
    local source = mine.custom and "ITEM_SPEC_CUSTOM" or ({ talents = "ITEM_SPEC_TALENTS", build = "ITEM_SPEC_BUILD",
      chosen = "ITEM_SPEC_CHOSEN" })[mine.source] or "ITEM_SPEC_RECOMMENDED"
    local text = L.GEAR_SCORE_USES:format(L[source]:format(mine.name))
    if ns.ItemSpecUnknown and ns.ItemSpecUnknown() then
      specNote:SetText(L.GEAR_SPEC_UNKNOWN .. " " .. text)
      specNote:SetTextColor(unpack(C.warning))
    else
      specNote:SetText(text)
      specNote:SetTextColor(unpack(C.dim))
    end
    if spec and mine.source ~= "talents" and spec.key ~= mine.key then
      specLink.text:SetText(L.GEAR_USE_SPEC:format(spec.name))
      specLink:Show()
    elseif spec and mine.source == "chosen" and spec.key == mine.key then
      specLink.text:SetText(L.GEAR_SPEC_AUTO)
      specLink:Show()
    elseif ns.ItemSpecUnknown and ns.ItemSpecUnknown() and spec then
      specLink.text:SetText(L.GEAR_USE_SPEC:format(spec.name))
      specLink:Show()
    else
      specLink.text:SetText("")
      specLink:Hide()
    end
  else
    specNote:SetText(L.GEAR_OTHER_CLASS)
    specNote:SetTextColor(unpack(C.dim))
    specLink.text:SetText("")
    specLink:Hide()
  end
  specLink:SetHeight(specLink:IsShown() and 18 or 1)

  local band, bands = ViewBand()
  local bandList = {}
  for _, b in ipairs(bands) do bandList[#bandList + 1] = { key = b.key, label = b.label } end
  bandChips.Set(bandList, band.key, function(key)
    UI().band = key
    Refresh()
  end)

  if look and look.stale then ns.GearForget() end
  if spec then
    look = ns.GearLook(class, spec.key, band, Dungeons())
  else
    look = nil
  end
  DrawRows(true)
end
kit.refreshers[#kit.refreshers + 1] = Refresh

-- While the tab shows and the items are being scored: the rows as they come.
local ticker = CreateFrame("Frame", nil, page)
local wait = 0
ticker:SetScript("OnUpdate", function(_, elapsed)
  wait = wait - elapsed
  if wait > 0 then return end
  wait = REDRAW
  if not kit.IsShown("gear") then return end
  if look and look.stale then
    Refresh()
    return
  end
  if look and (look.version ~= drawn or not look.done) then DrawRows(true) end
end)
