-- guide.me: settings panel, with tabs on the left. Each option sits in the tab of the thing in the
-- game it changes (14/11/2026: a guild member found "sell the grey items" under Quests).
--   Guides           pick a guide (the route in order, like a table of contents); your
--                    professions and your pace are kinds of it too
--   Window           how the guide window looks
--   Arrow and maps   ("navigation") the arrow (and the size of each of its parts) and the maps
--   Travel           paths, shortcuts and flights
--   Quests           picking up and handing in, the route, the buttons, the group
--   Vendor and bags  selling, repairing, what to keep, and a vendor on the way
--   Items            which items are better for you, and how they are weighed
--   Gear             the best items of a spec and where each comes from (GearPanel.lua)
--   Class            ("talents") the class trainer, the talent advisor and its build
--   Help             how to tell us about a problem, the version and the data sources
-- Opens from the gear button, the zone name in the window header (Guides tab),
-- a right click on the minimap button, or /gm config. A page taller than the panel scrolls.

local ADDON_NAME, ns = ...
local L, Api = ns.L, ns.Api
local C, Text = ns.COLORS, ns.Text

local WIDTH, HEIGHT = 660, 540
local HEADER = 46
local SIDEBAR = 172
local PAD = 18
local CONTENT_WIDTH = WIDTH - SIDEBAR - 2 * PAD
local CONTENT_HEIGHT = HEIGHT - HEADER - 2 * PAD
local TAB_HEIGHT = 32
local TAB_GAP = 2

-- One grid for every page (14/11/2026, the panel's design pass): titles, sections and plain
-- texts start at the page's left edge; every row you can click (a switch, a guide, a build, a
-- profession trip) has its mark centred at MARK_X and its words at LABEL_X, with a hover strip
-- from edge to edge; what explains a switch hangs under its words, at LABEL_X too.
local MARK_X = 16
local LABEL_X = 34
local ROW_RIGHT = 10 -- room at a row's right end (counts, values)
local ROW_HEIGHT = 30 -- a switch with a one-line label
local ROW_PAD = 9 -- above a switch's words (and at least as much below them)
local NOTE_GAP = 4 -- between a switch's words and what explains them, inside the row
local NOTE_PAD = 8 -- under that explanation, to the row's bottom
local SECTION_GAP = 22 -- above a section's title
local HEADER_GAP = 14 -- under a page's title and line, before its first row

-- A page taller than the panel scrolls (the Navigation tab is).
-- The view runs from the header's line to just above the panel's rounded bottom edge, so a
-- scrolled page slides under the line instead of stopping short of it; at the top the page
-- sits where it always did.
local VIEW_TOP = HEADER + 1
local VIEW_BOTTOM = 4
local VIEW_WIDTH = WIDTH - SIDEBAR - 1
local PAGE_INSET = PAD - 1 -- the page inside the view: same place as before
local SCROLL_STEP = 40 -- per turn of the mouse wheel
local SCROLL_LATCH = 0.4 -- seconds a wheel scroll keeps going to the page (see PageWheel)
local BAR_WIDTH = 4
local BAR_MIN = 28

local DIVIDER = { C.text[1], C.text[2], C.text[3], 0.08 }
local BOX = { C.text[1], C.text[2], C.text[3], 0.12 }
local BOX_HOVER = 0.24 -- the box's alpha under the mouse
-- Under the mouse a step quieter than selected (C.hover over the panel came out almost the same
-- grey as C.card, so a hovered tab looked chosen): the silver bar and the lighter strip say
-- "chosen", the faint strip says "you can click".
local HOVER = { C.text[1], C.text[2], C.text[3], 0.04 }
local TAB_SELECTED = C.card
local TAB_HOVER = HOVER
local ROW_SELECTED = C.card
local ROW_HOVER = HOVER
-- The edge of a field (a line to copy, the talent link): faint, lighter under the mouse, silver
-- while you type in it.
local FIELD_EDGE = { C.text[1], C.text[2], C.text[3], 0.08 }
local FIELD_EDGE_HOVER = { C.text[1], C.text[2], C.text[3], 0.18 }
local FIELD_EDGE_FOCUS = { C.accent[1], C.accent[2], C.accent[3], 0.55 }
local DIM_CODE = "|cffbbbbc2" -- C.dim, inside a text

-- Panel -------------------------------------------------------------------------

local panel = CreateFrame("Frame", "GuideMeSettings", UIParent)
panel:SetSize(WIDTH, HEIGHT)
panel:SetFrameStrata("DIALOG")
panel:Hide()
ns.MakeDraggable(panel, "settings")
ns.RoundedRect(panel, 4, C.window)

ns.TopBand(panel, HEADER, 4, C.header) -- the title bar, a step darker
ns.CloseOnEscape("GuideMeSettings")

-- The logo before the name, as on the guide window's title bar.
local logo = panel:CreateTexture(nil, "ARTWORK")
logo:SetTexture(ns.MEDIA .. "icon")
logo:SetSize(18, 18)
logo:SetPoint("LEFT", panel, "TOPLEFT", PAD, -HEADER / 2)

local title = Text(panel, 15, C.text, nil, ns.DISPLAY_FONT)
title:SetJustifyV("MIDDLE")
title:SetPoint("LEFT", logo, "RIGHT", 8, 0)
title:SetText("guide.me")

local subtitle = Text(panel, 13, C.dim)
subtitle:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 8, 0)
subtitle:SetText(L.SETTINGS_TITLE)

local closeButton = ns.FlatButton(panel, 22, 22, "x", 13, function() panel:Hide() end)
closeButton:SetPoint("TOPRIGHT", -12, -12)

local function Divider(point, relativePoint, x, y, width, height)
  local line = panel:CreateTexture(nil, "BORDER")
  line:SetColorTexture(unpack(DIVIDER))
  line:SetPoint(point, panel, relativePoint, x, y)
  line:SetSize(width, height)
  return line
end
-- (the header line follows the panel when the grip makes it wider)
Divider("TOPLEFT", "TOPLEFT", 0, -HEADER, WIDTH, 1):SetPoint("TOPRIGHT", panel, "TOPRIGHT", 0, -HEADER)
Divider("TOPLEFT", "TOPLEFT", SIDEBAR, -HEADER, 1, HEIGHT - HEADER)

-- Widgets -----------------------------------------------------------------------

local refreshers = {} -- run when the panel opens, so it shows the current values
local sizers = {} -- run every moment while the panel shows: rows as tall as their words
local PageWheel -- scrolls the page that is shown (below, with the pages)

local function RunSizers()
  for _, fit in ipairs(sizers) do fit() end
end

-- How tall a text is: 0 while its font isn't loaded yet.
local function TextHeight(text)
  local height = text:GetStringHeight() or 0
  if height <= 0 then height = text:GetHeight() or 0 end
  return height
end

-- Pages are built top to bottom, each piece anchored under the one before it (`after`), so
-- the game itself works out how tall each text is. Measuring texts while the panel is being
-- built doesn't work: our font comes from a file the game may not have loaded yet, and an
-- unloaded font measures zero, which made texts pile up on each other.
-- A piece can sit further right than the page's edge (`indent`: what explains a switch hangs
-- under its words); the anchor takes both indents into account, so what comes after it goes
-- back to the edge by itself.
local function Below(region, page, after, gap)
  region:ClearAllPoints()
  local indent = region.indent or 0
  if after then
    region:SetPoint("TOPLEFT", after, "BOTTOMLEFT", indent - (after.indent or 0), -gap)
  else
    region:SetPoint("TOPLEFT", page, "TOPLEFT", indent, -gap)
  end
  return region
end

-- Title and one line of explanation at the top of a page. Returns the last piece.
local function PageTitle(page, titleText, subtitleText)
  local heading = Text(page, 16, C.text, nil, ns.DISPLAY_FONT)
  heading:SetWidth(CONTENT_WIDTH)
  heading:SetText(titleText)
  heading.kind = "header"
  Below(heading, page, nil, 0)
  if not subtitleText then return heading end
  local line = Text(page, 12, C.dim)
  line:SetWidth(CONTENT_WIDTH)
  line:SetSpacing(2)
  line:SetText(subtitleText)
  line.kind = "header"
  return Below(line, page, heading, 5)
end

-- A section's title, with a hairline from its last word to the page's right edge (or to the
-- link at the end of the title, SectionLink): the line says where a group starts, without a box
-- around it.
local function SectionTitle(page, after, text)
  local label = Text(page, 13, C.text, nil, ns.DISPLAY_FONT)
  label:SetWidth(CONTENT_WIDTH)
  label:SetWordWrap(false)
  label:SetText(text)
  label.kind = "section"
  Below(label, page, after, SECTION_GAP)
  local rule = page:CreateTexture(nil, "BORDER")
  rule:SetColorTexture(unpack(DIVIDER))
  rule:SetHeight(1)
  local placedAt
  local function Fit()
    local width = math.floor((label:GetStringWidth() or 0) + 0.5)
    rule:SetShown(width > 0)
    if width == placedAt then return end
    placedAt = width
    rule:ClearAllPoints()
    rule:SetPoint("LEFT", label, "LEFT", width + 12, -1)
    if label.ruleEnd then
      rule:SetPoint("RIGHT", label.ruleEnd, "LEFT", -12, -1)
    else
      rule:SetPoint("RIGHT", label, "RIGHT", 0, -1)
    end
  end
  label.FitRule = function() placedAt = nil Fit() end
  Fit()
  sizers[#sizers + 1] = Fit
  return label
end

-- An explanation, smaller and in the quieter colour. Right under a switch (no `gap` given), it
-- belongs to the switch: it goes inside the switch's row, under its words, and the row grows to
-- hold it, so the hover strip, the click and the lit text cover it too (14/11/2026, the user:
-- the strip lit only the switch's first line). Then it returns the row, and what comes next
-- sits under the whole row.
local function Note(page, after, text, gap)
  local attached = gap == nil and after and after.kind == "option" and after.AttachNote
  local note = Text(attached and after or page, 11, C.dim)
  note.indent = attached and LABEL_X or 0
  note.kind = "note"
  note:SetWidth(CONTENT_WIDTH - note.indent - (attached and ROW_RIGHT or 0))
  note:SetSpacing(3)
  note:SetText(text)
  if attached then
    after.AttachNote(note)
    return after
  end
  if gap == nil then
    gap = after and after.kind == "section" and 8 or 6
  end
  return Below(note, page, after, gap)
end

-- A numbered step ("1. Copy this address..."): the number in the marks' column and the words at
-- LABEL_X, so the steps read down one line and what belongs to a step (a line to copy) sits
-- under its words. A text without a number is a plain note.
local function Step(page, after, text, gap)
  local number, words = text:match("^%s*(%d+)%.%s+(.+)$")
  if not number then return Note(page, after, text, gap) end
  local body = Text(page, 12, C.text)
  body.indent = LABEL_X
  body.kind = "step"
  body:SetWidth(CONTENT_WIDTH - LABEL_X)
  body:SetSpacing(2)
  body:SetText(words)
  Below(body, page, after, gap or 12)
  local mark = Text(page, 12, C.dim, nil, ns.DISPLAY_FONT)
  mark:SetJustifyH("CENTER")
  mark:SetWidth(24)
  mark:SetPoint("TOP", body, "TOPLEFT", MARK_X - LABEL_X, 0)
  mark:SetText(number)
  return body
end

-- A field: a dark well with a faint edge, lighter under the mouse and silver while you type in
-- it. Returns the box, the well (texts go on it, so they show above it) and its state:
-- field.Set("hover" or "focus", on).
local FIELD_HEIGHT = 28

local function Field(parent, width)
  local box = CreateFrame("Frame", nil, parent)
  box:SetSize(width, FIELD_HEIGHT)
  local edge = ns.RoundedRect(box, 4, FIELD_EDGE)
  local well = CreateFrame("Frame", nil, box)
  well:SetPoint("TOPLEFT", 1, -1)
  well:SetPoint("BOTTOMRIGHT", -1, 1)
  ns.RoundedRect(well, 3, C.header)
  local field = { hover = false, focus = false }
  function field.Set(key, on)
    field[key] = on and true or false
    edge:SetColor(unpack(field.focus and FIELD_EDGE_FOCUS or field.hover and FIELD_EDGE_HOVER or FIELD_EDGE))
  end
  return box, well, field
end

-- The text box inside a field, above its well.
local function FieldEdit(box, well, field, maxLetters)
  local edit = CreateFrame("EditBox", nil, box)
  edit:SetFrameLevel(well:GetFrameLevel() + 1)
  edit:SetAutoFocus(false)
  ns.SetFont(edit, ns.FONT, 11, "")
  edit:SetTextColor(unpack(C.text))
  edit:SetShadowColor(0, 0, 0, 0.8)
  edit:SetShadowOffset(1, -1)
  edit:SetMaxLetters(maxLetters or 0)
  edit:SetPoint("TOPLEFT", 10, 0)
  edit:SetPoint("BOTTOMRIGHT", -10, 0)
  edit:SetScript("OnEnter", function() field.Set("hover", true) end)
  edit:SetScript("OnLeave", function() field.Set("hover", false) end)
  return edit
end

-- A line to copy, in a field: a click selects all of it and Ctrl+C copies it (the game
-- can't open a browser or write to the clipboard by itself). Typing doesn't change it. After
-- Ctrl+C the box lets go of the keyboard, so walking works again, and says "Copied".
-- It lines up with what it comes after (under a step's words, in the Help tab).
local COPY_HINT = 120 -- room on the right for "Ctrl+C to copy" while the box is selected

local function CopyBox(page, after, getText)
  local indent = after and after.indent or 0
  local box, well, field = Field(page, CONTENT_WIDTH - indent)
  box.indent = indent
  Below(box, page, after, 8)

  local edit = FieldEdit(box, well, field)

  local hint = Text(well, 11, C.dim)
  hint:SetJustifyH("RIGHT")
  hint:SetJustifyV("MIDDLE")
  hint:SetPoint("RIGHT", -9, 0)
  hint:Hide()

  local function Place(selected)
    edit:ClearAllPoints()
    edit:SetPoint("TOPLEFT", 10, 0)
    edit:SetPoint("BOTTOMRIGHT", selected and -COPY_HINT or -10, 0)
  end
  Place(false)

  local value, copiedAt = "", 0
  -- (runs with every tab change: an error here must not break the panel)
  local function Fill()
    local ok, text = pcall(getText)
    value = ok and text or ""
    edit:SetText(value)
    edit:SetCursorPosition(0)
  end

  edit:SetScript("OnEditFocusGained", function(self)
    field.Set("focus", true)
    Place(true)
    self:HighlightText()
    hint:SetText(L.HELP_COPY)
    hint:SetTextColor(unpack(C.dim))
    hint:Show()
  end)
  edit:SetScript("OnEditFocusLost", function(self)
    field.Set("focus", false)
    Place(false)
    self:HighlightText(0, 0)
    self:SetCursorPosition(0)
    if Api.GetTime() - copiedAt > 0.5 then hint:Hide() end
  end)
  edit:SetScript("OnMouseUp", function(self) self:HighlightText() end)
  edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  edit:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  edit:SetScript("OnTextChanged", function(self, userInput)
    if userInput then
      self:SetText(value)
      self:HighlightText()
    end
  end)
  edit:SetScript("OnKeyUp", function(self, key)
    if key == "C" and IsControlKeyDown and IsControlKeyDown() then
      copiedAt = Api.GetTime()
      self:ClearFocus()
      hint:SetText(L.HELP_COPIED)
      hint:SetTextColor(unpack(C.done))
      hint:Show()
      Api.After(2, function()
        if Api.GetTime() - copiedAt >= 1.9 and not edit:HasFocus() then hint:Hide() end
      end)
    end
  end)
  box:SetScript("OnHide", function() edit:ClearFocus() end)

  Fill()
  refreshers[#refreshers + 1] = Fill
  return box
end

-- On/off row: a small box that gets a silver tick, then the words. A long label wraps and the
-- row grows with it, the box staying by its first line. The whole row is the button, with a
-- hover strip like the guide list's rows.
local function Switch(page, after, label, isOn, setOn)
  local row = CreateFrame("Button", nil, page)
  row.kind = "option"
  row:SetSize(CONTENT_WIDTH, ROW_HEIGHT)
  local gap = 4
  if not after then
    gap = 0
  elseif after.kind == "header" then
    gap = HEADER_GAP
  elseif after.kind == "option" then
    gap = 0
  end
  Below(row, page, after, gap)
  local strip = ns.RoundedRect(row, 3, C.none)

  local box = CreateFrame("Frame", nil, row)
  box:SetSize(18, 18)
  box:SetPoint("TOPLEFT", MARK_X - 9, -(ROW_PAD - 3)) -- centred on the first line
  local boxLook = ns.RoundedRect(box, 3, BOX)
  local tick = box:CreateTexture(nil, "ARTWORK")
  tick:SetTexture(ns.MEDIA .. "check")
  tick:SetSize(16, 16)
  tick:SetPoint("CENTER", 1, 0)
  tick:SetVertexColor(unpack(C.accent))

  local text = Text(row, 12, C.text)
  text:SetSpacing(2)
  text:SetWidth(CONTENT_WIDTH - LABEL_X - ROW_RIGHT)
  text:SetPoint("TOPLEFT", LABEL_X, -ROW_PAD)
  text:SetText(label)

  -- What explains the switch (Note), under its words, inside the row.
  local note
  local height = ROW_HEIGHT
  local function Fit()
    local h = ROW_PAD + TextHeight(text) + ROW_PAD
    if note then h = h - ROW_PAD + NOTE_GAP + TextHeight(note) + NOTE_PAD end
    h = math.max(ROW_HEIGHT, math.ceil(h))
    if h ~= height then
      height = h
      row:SetHeight(h)
    end
  end
  function row.AttachNote(region)
    note = region
    note:ClearAllPoints()
    note:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -NOTE_GAP)
    Fit()
  end

  local function Update()
    local on = isOn() and true or false
    tick:SetShown(on)
    text:SetTextColor(unpack(on and C.text or C.dim))
    if note then note:SetTextColor(unpack(C.dim)) end
    Fit()
  end

  row:SetScript("OnClick", function()
    setOn(not isOn())
    Update()
  end)
  -- Hover: the strip behind the row, a lighter box and the words in white, the explanation too
  -- (the silver accent is too close to the words' white to show a hover by colour).
  row:SetScript("OnEnter", function()
    strip:SetColor(unpack(ROW_HOVER))
    boxLook:SetColor(BOX[1], BOX[2], BOX[3], BOX_HOVER)
    text:SetTextColor(unpack(C.text))
    if note then note:SetTextColor(unpack(C.text)) end
  end)
  row:SetScript("OnLeave", function()
    strip:SetColor(unpack(C.none))
    boxLook:SetColor(unpack(BOX))
    Update()
  end)

  Update()
  refreshers[#refreshers + 1] = Update
  sizers[#sizers + 1] = Fit
  return row
end

-- A switch bound to one setting.
local function SettingSwitch(page, after, key, label)
  return Switch(page, after, label,
    function() return ns.GetSetting(key) end,
    function(on) ns.SetSetting(key, on) end)
end

-- One of the arrow's sizes: the label, a thin bar with a silver knob (drag it, click along the
-- bar or turn the mouse wheel over it) and the value in percent. While it moves, the arrow
-- comes in front of this panel to show the change (ns.PreviewArrow in Arrow.lua). The label
-- lines up with the switches' words.
local SLIDER_ROW = 30
local SLIDER_LABEL = 150
local SLIDER_VALUE = 44
local THUMB = 14

-- `range` (optional): { min, max, step, default } for another setting in percent (the window's
-- opacity), which doesn't bring the arrow in front.
local function SizeSlider(page, after, key, labelText, range)
  local low = range and range[1] or ns.ARROW_SIZE_MIN
  local high = range and range[2] or ns.ARROW_SIZE_MAX
  local preview = not range
  local row = CreateFrame("Frame", nil, page)
  row.kind = "slider"
  row:SetSize(CONTENT_WIDTH, SLIDER_ROW)
  Below(row, page, after, after and after.kind == "slider" and 0 or 4)

  local text = Text(row, 12, C.text)
  text:SetJustifyV("MIDDLE")
  text:SetWordWrap(false)
  text:SetWidth(SLIDER_LABEL)
  text:SetPoint("LEFT", LABEL_X, 0)
  text:SetText(labelText)

  local valueText = Text(row, 12, C.dim)
  valueText:SetJustifyH("RIGHT")
  valueText:SetJustifyV("MIDDLE")
  valueText:SetWidth(SLIDER_VALUE)
  valueText:SetPoint("RIGHT", -ROW_RIGHT, 0)

  local step = range and range[3] or ns.ARROW_SIZE_STEP
  local slider = CreateFrame("Slider", nil, row)
  slider:SetOrientation("HORIZONTAL")
  slider:SetHeight(THUMB + 4)
  slider:SetPoint("LEFT", LABEL_X + SLIDER_LABEL + 10, 0)
  slider:SetPoint("RIGHT", -(ROW_RIGHT + SLIDER_VALUE + 12), 0)
  slider:SetMinMaxValues(low, high)
  slider:SetValueStep(step)
  if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
  slider:SetHitRectInsets(0, 0, -6, -6) -- easier to grab than the thin bar
  slider:EnableMouseWheel(true)

  slider:SetThumbTexture(ns.MEDIA .. "circle")
  local thumb = slider:GetThumbTexture()
  thumb:SetDrawLayer("OVERLAY")
  thumb:SetSize(THUMB, THUMB)
  thumb:SetVertexColor(unpack(C.accent))

  -- The bar runs between the knob's centre at either end; silver up to the knob.
  local track = slider:CreateTexture(nil, "BACKGROUND")
  track:SetColorTexture(unpack(C.track))
  track:SetHeight(4)
  track:SetPoint("LEFT", THUMB / 2, 0)
  track:SetPoint("RIGHT", -THUMB / 2, 0)
  local fill = slider:CreateTexture(nil, "BORDER")
  fill:SetColorTexture(unpack(C.accent))
  fill:SetHeight(4)
  fill:SetPoint("LEFT", track, "LEFT", 0, 0)
  fill:SetPoint("RIGHT", thumb, "CENTER", 0, 0)

  local updating, dragging = false, false
  slider:SetScript("OnValueChanged", function(_, value)
    value = math.floor(value / step + 0.5) * step
    valueText:SetText(L.OPT_SIZE_VALUE:format(value))
    if updating or value == ns.GetSetting(key) then return end
    ns.SetSetting(key, value)
    if preview then ns.PreviewArrow(dragging) end
  end)
  slider:SetScript("OnMouseDown", function()
    dragging = true
    if preview then ns.PreviewArrow(true) end
  end)
  slider:SetScript("OnMouseUp", function()
    dragging = false
    if preview then ns.ReleaseArrowPreview() end
  end)
  slider:SetScript("OnMouseWheel", function(self, delta)
    -- Scrolling the page past the bar keeps scrolling it; the wheel only changes the size
    -- once the page has been still for a moment.
    if PageWheel(delta, true) then return end
    self:SetValue(math.max(low, math.min(high, self:GetValue() + delta * step)))
  end)
  slider:SetScript("OnEnter", function() valueText:SetTextColor(unpack(C.text)) end)
  slider:SetScript("OnLeave", function() valueText:SetTextColor(unpack(C.dim)) end)

  local function Update()
    updating = true
    local value = math.max(low, math.min(high, tonumber(ns.GetSetting(key)) or (range and range[4]) or 100))
    slider:SetValue(value)
    valueText:SetText(L.OPT_SIZE_VALUE:format(value))
    updating = false
  end
  Update()
  refreshers[#refreshers + 1] = Update
  return row
end

-- A small link at the right end of a section title ("Reset"); the title's hairline stops short
-- of it.
local function SectionLink(sectionTitle, labelText, onClick)
  local button = CreateFrame("Button", nil, sectionTitle:GetParent())
  button:SetSize(200, 18)
  button:SetPoint("RIGHT", sectionTitle, "RIGHT", -ROW_RIGHT, 0)
  local text = Text(button, 11, C.accent)
  text:SetJustifyH("RIGHT")
  text:SetJustifyV("MIDDLE")
  text:SetPoint("RIGHT", 0, 0)
  text:SetText(labelText)
  ns.LinkStyle(button, text)
  button:SetScript("OnClick", onClick)
  sectionTitle.ruleEnd = text
  if sectionTitle.FitRule then sectionTitle.FitRule() end
  return button
end

-- Pages and tabs ------------------------------------------------------------------

local pages, views, tabs = {}, {}, {}
local currentTab

-- Scrolling ----------------------------------------------------------------------------
-- Each page but Guides sits in a view that clips it. How tall the page is gets measured from
-- what is on it once it shows (the lowest piece with something in it) and again every moment
-- while it shows, since a font that wasn't loaded yet measures zero at first and the Talents
-- and Items pages change with your class. Too tall: the mouse wheel scrolls it, and a thin grey
-- bar in the right margin shows where you are (drag it, or click above or below it for a page).
-- The Guides tab scrolls its own list (by lines) or its professions, and the same bar shows
-- where you are in them, along the list (guidesScroll, set by the Guides tab).

local bar = CreateFrame("Frame", nil, panel)
bar:SetWidth(BAR_WIDTH)
bar:SetFrameLevel(panel:GetFrameLevel() + 10) -- above the pages, which are made after it
bar:SetHitRectInsets(-5, -5, 0, 0) -- easier to hit than 4 px
bar:EnableMouse(true)
bar:EnableMouseWheel(true)
bar:Hide()
ns.RoundedRect(bar, BAR_WIDTH / 2, C.line)

local thumb = CreateFrame("Frame", nil, bar)
thumb:SetPoint("TOPLEFT")
thumb:SetPoint("TOPRIGHT")
thumb:SetHitRectInsets(-5, -5, 0, 0)
thumb:EnableMouse(true)
local THUMB_COLOR = { C.dim[1], C.dim[2], C.dim[3], 0.35 }
local THUMB_HOVER = { C.dim[1], C.dim[2], C.dim[3], 0.7 }
thumb.color = ns.RoundedRect(thumb, BAR_WIDTH / 2, THUMB_COLOR)

local guidesScroll -- (source) -> source: what the Guides tab scrolls now, or nil

local function ShownView()
  local view = currentTab and views[currentTab]
  return view and view:IsShown() and view or nil
end

local SetScroll

-- What the bar shows and moves now: how far it goes (`range`), where it is (`offset`), how much
-- of it shows out of all of it (`shown`, `full`), a page's worth (`page`), and either the view
-- or the Guides tab's `move` and `wheel`; `anchor`: where the bar starts (the panel's line when
-- nil). One table, filled again each time.
local source = {}
local function ScrollSource()
  if currentTab == "guides" then return guidesScroll and guidesScroll(source) or nil end
  local view = ShownView()
  if not view then return nil end
  source.view, source.move, source.wheel, source.anchor = view, nil, nil, nil
  source.range, source.offset = view.range or 0, view.offset or 0
  source.full, source.shown = view.holder:GetHeight() or 0, view:GetHeight() or 0
  source.page = source.shown - SCROLL_STEP
  return source
end

local function MoveSource(src, offset)
  if src.view then
    SetScroll(src.view, offset)
  elseif src.move then
    src.move(offset)
  end
end

local function UpdateBar()
  local src = ScrollSource()
  if not src or (src.range or 0) <= 0 then
    bar:Hide()
    return
  end
  bar:ClearAllPoints()
  if src.anchor then
    bar:SetPoint("TOPRIGHT", src.anchor, "TOPRIGHT", PAD - 7, 0)
  else
    bar:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -7, -(VIEW_TOP + 8))
  end
  bar:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -7, VIEW_BOTTOM + 8)
  bar:Show()
  local track = bar:GetHeight() or 0
  if track <= 0 or src.full <= 0 then return end
  local size = math.max(BAR_MIN, math.floor(track * math.min(1, src.shown / src.full) + 0.5))
  thumb:SetHeight(size)
  thumb:ClearAllPoints()
  local top = (track - size) * math.min(1, src.offset / src.range)
  thumb:SetPoint("TOPLEFT", 0, -top)
  thumb:SetPoint("TOPRIGHT", 0, -top)
end

SetScroll = function(view, offset)
  offset = math.max(0, math.min(view.range or 0, math.floor(offset + 0.5)))
  view.offset = offset
  view:SetVerticalScroll(offset)
  if view == ShownView() then UpdateBar() end
end

-- The lowest piece on the page with something in it: an empty text, or a hidden row waiting
-- for a build, doesn't count.
local function ContentBottom(page)
  local lowest
  local function Consider(region)
    if not region:IsShown() then return end
    if region:GetObjectType() == "FontString" and (region:GetText() or "") == "" then return end
    local bottom = region:GetBottom()
    if bottom and (not lowest or bottom < lowest) then lowest = bottom end
  end
  for _, child in ipairs({ page:GetChildren() }) do Consider(child) end
  for _, region in ipairs({ page:GetRegions() }) do Consider(region) end
  return lowest
end

local function MeasureView(view)
  local top, lowest = view.page:GetTop(), ContentBottom(view.page)
  local height = view:GetHeight()
  if not (top and lowest and height and height > 0) then return end
  -- the page's margin above and the same space under its last piece as above its first
  local full = PAGE_INSET + math.ceil(top - lowest) + (PAD - VIEW_BOTTOM)
  view.range = math.max(0, full - height)
  view.holder:SetHeight(math.max(full, height))
  SetScroll(view, view.offset or 0)
end

-- The mouse wheel over a page. `passing`: the wheel turned over something that takes it itself
-- (the size bars); the page keeps it only if it was being scrolled a moment ago, so scrolling
-- down past a bar doesn't change the arrow's size. Returns true when the page took it.
PageWheel = function(delta, passing)
  local view = ShownView()
  if not view or (view.range or 0) <= 0 then return false end
  if passing and Api.GetTime() - (view.wheelAt or 0) > SCROLL_LATCH then return false end
  view.wheelAt = Api.GetTime()
  SetScroll(view, (view.offset or 0) - delta * SCROLL_STEP)
  return true
end

thumb:SetScript("OnEnter", function(self) self.color:SetColor(unpack(THUMB_HOVER)) end)
thumb:SetScript("OnLeave", function(self)
  if not self.dragging then self.color:SetColor(unpack(THUMB_COLOR)) end
end)
local function StopDrag()
  if not thumb.dragging then return end
  thumb.dragging = false
  thumb:SetScript("OnUpdate", nil)
  if not thumb:IsMouseOver() then thumb.color:SetColor(unpack(THUMB_COLOR)) end
end
thumb:SetScript("OnMouseDown", function(self, button)
  local src = ScrollSource()
  if button ~= "LeftButton" or not src then return end
  local scale = self:GetEffectiveScale()
  local _, startY = Api.GetCursorPosition()
  startY = startY / scale
  local startOffset, tab = src.offset or 0, currentTab
  self.dragging = true
  self:SetScript("OnUpdate", function()
    local travel = bar:GetHeight() - self:GetHeight()
    local now = currentTab == tab and ScrollSource()
    if travel <= 0 or not now then return end
    local _, y = Api.GetCursorPosition()
    MoveSource(now, startOffset + (startY - y / scale) * now.range / travel)
  end)
end)
thumb:SetScript("OnMouseUp", StopDrag)
thumb:SetScript("OnHide", StopDrag)

bar:SetScript("OnMouseWheel", function(_, delta)
  local src = ScrollSource()
  if src and src.wheel then
    src.wheel(delta)
  else
    PageWheel(delta)
  end
end)

-- A click on the bar above or below the thumb: a page up or down.
bar:SetScript("OnMouseDown", function(self, button)
  local src = ScrollSource()
  if button ~= "LeftButton" or not src then return end
  local _, y = Api.GetCursorPosition()
  y = y / self:GetEffectiveScale()
  local thumbTop = thumb:GetTop()
  if not thumbTop then return end
  MoveSource(src, (src.offset or 0) + (y > thumbTop and -src.page or src.page))
end)

local function NewPage(key, fixed)
  if fixed then
    local page = CreateFrame("Frame", nil, panel)
    page:SetPoint("TOPLEFT", SIDEBAR + PAD, -HEADER - PAD)
    page:SetPoint("BOTTOMRIGHT", -PAD, PAD) -- (it grows with the panel: the grip below)
    page:Hide()
    pages[key] = page
    return page
  end
  local view = CreateFrame("ScrollFrame", nil, panel)
  view:SetPoint("TOPLEFT", SIDEBAR + 1, -VIEW_TOP)
  view:SetPoint("BOTTOMRIGHT", 0, VIEW_BOTTOM)
  view:Hide()
  local holder = CreateFrame("Frame", nil, view)
  holder:SetSize(VIEW_WIDTH, HEIGHT - VIEW_TOP - VIEW_BOTTOM)
  view:SetScrollChild(holder)
  local page = CreateFrame("Frame", nil, holder)
  page:SetPoint("TOPLEFT", PAGE_INSET, -PAGE_INSET)
  page:SetSize(CONTENT_WIDTH, CONTENT_HEIGHT)
  view.holder, view.page, view.offset, view.range = holder, page, 0, 0
  view:EnableMouseWheel(true)
  view:SetScript("OnMouseWheel", function(_, delta) PageWheel(delta) end)
  view:SetScript("OnUpdate", function(self, elapsed)
    self.wait = (self.wait or 0) - elapsed
    if self.wait > 0 then return end
    self.wait = 0.2
    MeasureView(self)
  end)
  views[key] = view
  pages[key] = page
  return page
end

local function SelectTab(key)
  if key ~= currentTab and views[key] then SetScroll(views[key], 0) end -- a new tab starts at the top
  currentTab = key
  ns.UISettings("settings").tab = key
  for tabKey, tab in pairs(tabs) do
    local selected = tabKey == key
    tab.background:SetColor(unpack(selected and TAB_SELECTED or C.none))
    tab.bar:SetShown(selected)
    tab.text:SetTextColor(unpack(selected and C.text or C.dim))
    local shown = views[tabKey] or pages[tabKey]
    shown:SetShown(selected)
  end
  for _, refresh in ipairs(refreshers) do refresh() end
  RunSizers()
  local view = views[key]
  if view then
    view.wait = 0.2
    MeasureView(view)
  end
  UpdateBar()
end

-- Every moment while the panel shows: rows as tall as their words (a font that wasn't loaded
-- yet measures zero at first, and a label can wrap once it does).
panel:SetScript("OnUpdate", function(self, elapsed)
  self.sizeWait = (self.sizeWait or 0) - elapsed
  if self.sizeWait > 0 then return end
  self.sizeWait = 0.2
  RunSizers()
end)

local TAB_ORDER = {
  { key = "guides", label = L.TAB_GUIDES },
  { key = "window", label = L.TAB_WINDOW },
  { key = "navigation", label = L.TAB_NAVIGATION },
  { key = "travel", label = L.TAB_TRAVEL },
  { key = "quests", label = L.TAB_QUESTS },
  { key = "vendor", label = L.TAB_VENDOR },
  { key = "auction", label = L.TAB_AUCTION },
  { key = "items", label = L.TAB_ITEMS },
  { key = "gear", label = L.TAB_GEAR }, -- (built by GearPanel.lua, 20/11/2026)
  { key = "talents", label = L.TAB_CLASS },
  { key = "help", label = L.TAB_HELP },
}

for i, entry in ipairs(TAB_ORDER) do
  local tab = CreateFrame("Button", nil, panel)
  tab:SetSize(SIDEBAR - 20, TAB_HEIGHT)
  tab:SetPoint("TOPLEFT", 10, -HEADER - 10 - (i - 1) * (TAB_HEIGHT + TAB_GAP))
  tab.background = ns.RoundedRect(tab, 3, C.none)
  tab.bar = tab:CreateTexture(nil, "ARTWORK")
  tab.bar:SetColorTexture(unpack(C.accent))
  tab.bar:SetSize(3, TAB_HEIGHT - 14)
  tab.bar:SetPoint("LEFT", 0, 0)
  tab.text = Text(tab, 13, C.dim)
  tab.text:SetJustifyV("MIDDLE")
  tab.text:SetPoint("LEFT", 14, 0)
  tab.text:SetText(entry.label)
  tab:SetScript("OnEnter", function(self)
    if currentTab == entry.key then return end
    self.background:SetColor(unpack(TAB_HOVER))
    self.text:SetTextColor(unpack(C.text))
  end)
  tab:SetScript("OnLeave", function(self)
    if currentTab == entry.key then return end
    self.background:SetColor(unpack(C.none))
    self.text:SetTextColor(unpack(C.dim))
  end)
  tab:SetScript("OnClick", function() SelectTab(entry.key) end)
  tabs[entry.key] = tab
  NewPage(entry.key, entry.key == "guides") -- the guide list scrolls by itself
end

-- The grip in the bottom-right corner, six dots like the guide window's: drag it sideways for a
-- wider panel (the Professions of the Guides tab fit more columns side by side). The left side
-- stays put; the width is kept in ui.settings.width. Hidden while "lock frames" is on.
local MAX_PANEL_WIDTH = 1100
local panelWidth = WIDTH
local OnPanelResized -- (set below the Guides tab)
local function ApplyPanelWidth(w)
  w = math.floor(math.max(WIDTH, math.min(MAX_PANEL_WIDTH, w)) + 0.5)
  if w == panelWidth then return false end
  panelWidth = w
  panel:SetWidth(w)
  return true
end
local panelGrip = CreateFrame("Button", nil, panel)
panelGrip:SetSize(14, 14)
panelGrip:SetPoint("BOTTOMRIGHT", 0, 0)
panelGrip:SetFrameLevel(panel:GetFrameLevel() + 30)
panelGrip.dots = {}
for column = 0, 2 do
  for row = 0, 2 - column do
    local dot = panelGrip:CreateTexture(nil, "OVERLAY")
    dot:SetSize(2, 2)
    dot:SetPoint("BOTTOMRIGHT", -3 - 4 * column, 3 + 4 * row)
    panelGrip.dots[#panelGrip.dots + 1] = dot
  end
end
local function PanelGripColor(color, alpha)
  for _, dot in ipairs(panelGrip.dots) do dot:SetColorTexture(color[1], color[2], color[3], alpha) end
end
PanelGripColor(C.dim, 0.45)
local function StopPanelSizing()
  if not panelGrip.sizing then return end
  panelGrip.sizing = false
  panelGrip:SetScript("OnUpdate", nil)
  ns.UISettings("settings").width = panelWidth
  ns.SavePosition(panel, "settings")
  if not panelGrip:IsMouseOver() then PanelGripColor(C.dim, 0.45) end
end
panelGrip:SetScript("OnEnter", function() PanelGripColor(C.text, 0.9) end)
panelGrip:SetScript("OnLeave", function(self)
  if not self.sizing then PanelGripColor(C.dim, 0.45) end
end)
panelGrip:SetScript("OnMouseDown", function(self, button)
  if button ~= "LeftButton" or ns.GetSetting("lockFrames") then return end
  -- the top-left corner stays where it is
  local left, top = panel:GetLeft(), panel:GetTop()
  if left and top then
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
  end
  local scale = panel:GetEffectiveScale()
  local startX, startWidth = Api.GetCursorPosition() / scale, panelWidth
  self.sizing = true
  self:SetScript("OnUpdate", function()
    if ApplyPanelWidth(startWidth + Api.GetCursorPosition() / scale - startX) and OnPanelResized then OnPanelResized() end
  end)
end)
panelGrip:SetScript("OnMouseUp", StopPanelSizing)
panelGrip:SetScript("OnHide", StopPanelSizing)

-- For the tests: the panel at a width (as the grip would leave it).
function ns.SetSettingsWidth(w)
  if ApplyPanelWidth(w) and OnPanelResized then OnPanelResized() end
end

-- Guides tab ----------------------------------------------------------------------

local guidesPage = pages.guides
local guidesTop = PageTitle(guidesPage, L.GUIDES_TITLE, L.GUIDES_SUBTITLE)

local autoSwitch = Switch(guidesPage, guidesTop, L.GUIDES_AUTO,
  function() return ns.GetChosenGuide() == nil end,
  function(on)
    if on then
      ns.ChooseGuide(nil)
    else
      -- Keep showing the guide you are on, now picked by hand.
      local guide = ns.current.guide or ns.GetGuideList()[1]
      ns.ChooseGuide(guide and guide.id)
    end
  end)

-- Kind filter: Leveling / Dungeons / Class / Professions / Your pace, as words with a silver line
-- under the chosen one, sitting on a hairline across the page (like tabs); white under the mouse.
local KINDS = {
  { key = "zone", label = L.KIND_ZONES },
  { key = "dungeon", label = L.KIND_DUNGEONS },
  { key = "class", label = L.KIND_CLASS },
  { key = "profession", label = L.KIND_PROFESSIONS },
  -- (18/11/2026: the special guides, Guides/Extras.lua, and "Onde fica", Where.lua)
  { key = "extra", label = L.KIND_EXTRAS },
  -- (03/12/2026: one guide per faction, Guides/Reputations.lua)
  { key = "reputation", label = L.KIND_REPUTATION },
  { key = "where", label = L.KIND_WHERE },
  { key = "progress", label = L.KIND_PROGRESS },
}
local cardKind = "zone"
local chips = {}
local RefreshGuides
local chipRow = CreateFrame("Frame", nil, guidesPage)
chipRow:SetSize(CONTENT_WIDTH, 26)
Below(chipRow, guidesPage, autoSwitch, 8)
local previousChip
for _, kind in ipairs(KINDS) do
  local chip = CreateFrame("Button", nil, chipRow)
  chip:SetHeight(26)
  chip.label = kind.label
  chip.text = Text(chip, 12, C.dim)
  chip.text:SetJustifyV("MIDDLE")
  chip.text:SetPoint("LEFT", 0, 3)
  chip.text:SetText(kind.label)
  chip.line = chip:CreateTexture(nil, "ARTWORK")
  chip.line:SetColorTexture(unpack(C.accent))
  chip.line:SetHeight(2)
  chip.line:SetPoint("BOTTOMLEFT", 0, 0)
  chip.line:SetPoint("BOTTOMRIGHT", 0, 0)
  chip:SetWidth(#kind.label * 8) -- a first guess; the real width is set when the panel shows
  if previousChip then
    chip:SetPoint("LEFT", previousChip, "RIGHT", 22, 0)
  else
    chip:SetPoint("LEFT", chipRow, "LEFT", 0, 0)
  end
  previousChip = chip
  chip:SetScript("OnClick", function()
    cardKind = kind.key
    RefreshGuides()
  end)
  chip:SetScript("OnEnter", function(self) self.text:SetTextColor(unpack(C.text)) end)
  chip:SetScript("OnLeave", function(self)
    self.text:SetTextColor(unpack(kind.key == cardKind and C.text or C.dim))
  end)
  chips[kind.key] = chip
end

-- The kind words take the width of their text once the font can be measured, and as much room
-- between them as the panel's width leaves (22 at most): with seven of them since 18/11/2026,
-- "Seu ritmo" ran past the panel's edge at its narrowest. Below 10 between them, a point smaller.
local function LayoutChips()
  local left, right = chipRow:GetLeft(), guidesPage:GetRight()
  local room = (left and right and right - left > 100) and right - left or CONTENT_WIDTH
  local gap
  -- (eight kinds since 03/12/2026, with Reputação: down to 10 points when 11 doesn't fit)
  for _, size in ipairs({ 12, 11, 10 }) do
    local total = 0
    for _, kind in ipairs(KINDS) do
      local chip = chips[kind.key]
      ns.SetFont(chip.text, ns.FONT, size, "")
      local width = chip.text:GetStringWidth()
      if not (width and width > 0) then return end
      chip:SetWidth(width + 2)
      total = total + width + 2
    end
    gap = math.min(22, (room - total) / (#KINDS - 1))
    if gap >= 10 then break end
  end
  local previous
  for _, kind in ipairs(KINDS) do
    local chip = chips[kind.key]
    if previous then chip:SetPoint("LEFT", previous, "RIGHT", math.max(4, math.floor(gap)), 0) end
    previous = chip
  end
end

-- The list, like a guide's table of contents: one line per segment, in the order you play
-- them (first the early zones, each race's own way, by level; then the route, with its
-- dungeons in between), "Wetlands (24-25)". A tick on the ones you finished; the one you
-- follow is highlighted. The Dungeons and Class kinds list their guides the same way.
local listArea = CreateFrame("Frame", nil, guidesPage)
listArea:SetPoint("TOPLEFT", chipRow, "BOTTOMLEFT", 0, -10)
listArea:SetPoint("BOTTOMRIGHT", guidesPage, "BOTTOMRIGHT", 0, 0)
-- (the filter's hairline, as wide as the list: it follows the panel when the grip widens it)
local chipBase = guidesPage:CreateTexture(nil, "BORDER")
chipBase:SetColorTexture(unpack(DIVIDER))
chipBase:SetHeight(1)
chipBase:SetPoint("BOTTOMLEFT", listArea, "TOPLEFT", 0, 10)
chipBase:SetPoint("BOTTOMRIGHT", listArea, "TOPRIGHT", 0, 10)
local ITEM_ROW = 24
local LIST_HEIGHT_GUESS = CONTENT_HEIGHT - 120

local scroll -- index of the first line shown; nil = start at the guide you follow
local itemCount = 0
local visibleRows = 0 -- lines the list shows at once
local rows = {}

-- The search of the leveling list (15/11/2026, a friend of the user's: "coloca um campo de
-- pesquisa de local, ela digita o nome e carrega o guia específico"): a field on top of the list,
-- with the lines under it (search.rows; the whole list area for the other kinds). What is typed
-- (search.query) finds any leveling guide of your faction, yours or not, by its zone, in the
-- client's language or in English, and by its levels (ns.GuideMatches). Empty: your way, as before.
-- Cleared when the options close.
local search = { query = "" }
do
  local SPACE = FIELD_HEIGHT + 10 -- the field and the gap under it
  search.space = SPACE
  search.rows = CreateFrame("Frame", nil, listArea)
  search.rows:SetAllPoints(listArea)

  local box, well, field = Field(listArea, CONTENT_WIDTH)
  box:ClearAllPoints()
  box:SetPoint("TOPLEFT", listArea, "TOPLEFT", 0, 0)
  box:SetPoint("TOPRIGHT", listArea, "TOPRIGHT", 0, 0)
  box:Hide()
  search.box = box
  local icon = well:CreateTexture(nil, "ARTWORK")
  icon:SetTexture(ns.MEDIA .. "search")
  icon:SetSize(12, 12)
  icon:SetPoint("LEFT", 10, 0)
  icon:SetVertexColor(unpack(C.muted))
  local edit = FieldEdit(box, well, field, 40)
  edit:ClearAllPoints()
  edit:SetPoint("TOPLEFT", 30, 0)
  edit:SetPoint("BOTTOMRIGHT", -30, 0)
  search.edit = edit
  -- What to type, in grey, while the field is empty and not being typed in.
  local hint = Text(well, 11, C.muted)
  hint:SetJustifyV("MIDDLE")
  hint:SetWordWrap(false)
  hint:SetPoint("LEFT", 30, 0)
  hint:SetPoint("RIGHT", -30, 0)
  hint:SetText(L.GUIDES_SEARCH)
  -- An × on the right empties it.
  local clear = CreateFrame("Button", nil, box)
  clear:SetSize(22, 22)
  clear:SetPoint("RIGHT", -4, 0)
  clear:SetFrameLevel(edit:GetFrameLevel() + 1)
  local cross = clear:CreateTexture(nil, "ARTWORK")
  cross:SetTexture(ns.MEDIA .. "plus")
  cross:SetSize(10, 10)
  cross:SetPoint("CENTER")
  cross:SetRotation(math.pi / 4)
  cross:SetVertexColor(unpack(C.dim))
  clear:Hide()
  clear:SetScript("OnEnter", function() cross:SetVertexColor(unpack(C.text)) end)
  clear:SetScript("OnLeave", function() cross:SetVertexColor(unpack(C.dim)) end)
  clear:SetScript("OnClick", function()
    edit:SetText("")
    edit:ClearFocus()
  end)

  -- "Nothing found", in the list's place.
  search.none = Text(search.rows, 12, C.dim)
  search.none:SetPoint("TOPLEFT", LABEL_X, -4)
  search.none:SetPoint("RIGHT", search.rows, "RIGHT", -ROW_RIGHT, 0)
  search.none:Hide()

  local function Show()
    local empty = edit:GetText() == ""
    hint:SetShown(empty and not edit:HasFocus())
    clear:SetShown(not empty)
  end
  edit:SetScript("OnEditFocusGained", function()
    field.Set("focus", true)
    Show()
  end)
  edit:SetScript("OnEditFocusLost", function()
    field.Set("focus", false)
    Show()
  end)
  edit:SetScript("OnTextChanged", function(self)
    Show()
    local query = self:GetText():gsub("^%s+", ""):gsub("%s+$", "")
    if query == search.query then return end
    search.query = query
    scroll = query == "" and nil or 0 -- (results from the top; back to the guide you follow)
    if RefreshGuides then RefreshGuides() end
  end)
  edit:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  edit:SetScript("OnEscapePressed", function(self)
    self:SetText("")
    self:ClearFocus()
  end)
  panel:HookScript("OnHide", function()
    edit:ClearFocus()
    edit:SetText("")
  end)
end

local function Row(i)
  local row = rows[i]
  if row then return row end
  row = CreateFrame("Button", nil, search.rows)
  row:SetSize(CONTENT_WIDTH, ITEM_ROW)
  row.background = ns.RoundedRect(row, 3, C.none)
  row.bar = row:CreateTexture(nil, "ARTWORK")
  row.bar:SetColorTexture(unpack(C.accent))
  row.bar:SetSize(2, ITEM_ROW - 8)
  row.bar:SetPoint("LEFT", 0, 0)
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetSize(12, 12)
  row.icon:SetPoint("CENTER", row, "LEFT", MARK_X, 0)
  row.text = Text(row, 12, C.text)
  row.text:SetJustifyV("MIDDLE")
  row.text:SetWordWrap(false)
  row.text:SetWidth(CONTENT_WIDTH - LABEL_X - 120)
  row.text:SetPoint("LEFT", LABEL_X, 0)
  row.note = Text(row, 11, C.dim)
  row.note:SetJustifyH("RIGHT")
  row.note:SetJustifyV("MIDDLE")
  row.note:SetPoint("RIGHT", -ROW_RIGHT, 0)
  row:SetScript("OnEnter", function(self)
    if not self.selected then self.background:SetColor(unpack(ROW_HOVER)) end
    -- ("Onde fica": what the click does)
    if self.where then
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(self.where.label, 1, 1, 1)
      GameTooltip:AddLine(self.selected and L.WHERE_TOOLTIP_STOP or L.WHERE_TOOLTIP, C.dim[1], C.dim[2], C.dim[3], true)
      GameTooltip:Show()
    end
  end)
  row:SetScript("OnLeave", function(self)
    self.background:SetColor(unpack(self.selected and ROW_SELECTED or C.none))
    GameTooltip:Hide()
  end)
  row:SetScript("OnClick", function(self)
    if self.where then
      GameTooltip:Hide()
      if self.selected then ns.StopWhereTrip() else ns.StartWhereTrip(self.where) end
      for _, refresh in ipairs(refreshers) do refresh() end
      return
    end
    if not self.guideID then return end
    search.edit:ClearFocus() -- (the keys walk again)
    ns.ChooseGuide(self.guideID)
    for _, refresh in ipairs(refreshers) do refresh() end -- the "follow the zone" switch too
  end)
  rows[i] = row
  return row
end

-- The guides of a kind, in the order to play them. Leveling: your way, zone visit by zone visit
-- (ns.LevelingPath: your race's way from its starting zone, then the route), with the route's
-- dungeons in between when they are on. With something typed in the search, every leveling
-- guide of your faction (yours first, in their order; then the others' by level, an Elwynn visit
-- for a dwarf), the ones that match.
local function Items(kind)
  local list = ns.GetGuideList(kind)
  if kind ~= "zone" then return list end -- dungeons and class guides: by level already
  local yours = {}
  for _, guide in ipairs(ns.GetGuideList()) do yours[guide] = true end
  local withDungeons = ns.GetSetting("routeDungeons")
  local items, listed = {}, {}
  local function Add(guide)
    -- (a big dungeon comes up more than once in the route: listed once)
    if guide and yours[guide] and not listed[guide] then
      listed[guide] = true
      items[#items + 1] = guide
    end
  end
  for _, item in ipairs(ns.LevelingPath()) do
    if item.dungeon then
      Add(withDungeons and ns.GuideByID(item.dungeon) or nil)
    else
      Add(item)
    end
  end
  if search.query == "" then return items end
  local others = {}
  for _, guide in ipairs(list) do
    if not listed[guide] then others[#others + 1] = guide end
  end
  table.sort(others, function(a, b)
    local la, lb = ns.ShownLevels(a), ns.ShownLevels(b)
    if la ~= lb then return la < lb end
    return a.id < b.id
  end)
  for _, guide in ipairs(others) do Add(guide) end
  local found = {}
  for _, guide in ipairs(items) do
    if ns.GuideMatches(guide, search.query) then found[#found + 1] = guide end
  end
  return found
end

-- "Stranglethorn Vale, part 3 of 6 (35)", "Zul'Farrak (44-50)", "Warlock quests (1-50)".
local function ItemName(guide)
  -- (a reputation guide: where you stand with the faction now, "Timbermaw Hold (Honored)")
  if guide.kind == "reputation" then
    local value = Api.GetReputation(guide.repFaction)
    if value then return ("%s (%s)"):format(ns.GuideTitle(guide), ns.RepStandingName((ns.RepStanding(value)))) end
  end
  return ("%s (%s)"):format(ns.GuideTitle(guide), ns.GuideLevels(guide))
end

-- Professions (a kind of the Guides tab): your professions side by side, as many columns as the
-- panel's width holds (the grip in its corner makes it wider), each with what its guide has you do
-- now and the link that follows that guide (the window shows it instead of the leveling one:
-- ProfGuide.lua); then the professions you could start (Professions.lua, ns.ProfessionGuide). The
-- switches of the professions on top. It scrolls with the wheel.
local PROF_MIN_COLUMN = 250
local PROF_ROW = 26 -- a row of what the guide can take you to
local PROF_ROW_HOVER = { 0.235, 0.235, 0.255, 1 } -- a step lighter than the row (C.card)
local PROF_GAP = 22
local PROF_MAX = 6
local PROF_LINKS = 11 -- (the professions you could start: up to eleven)

local profView = CreateFrame("ScrollFrame", nil, listArea)
profView:SetAllPoints(listArea)
profView:Hide()
local profContent = CreateFrame("Frame", nil, profView)
profContent:SetSize(CONTENT_WIDTH, 10)
profView:SetScrollChild(profContent)
profView.offset = 0

-- (the trainer of a profession in the leveling guide, option professionTrainer, left with the
-- profession guides, 21/11/2026: the cards hang under the last switch)
local profSwitch1 = SettingSwitch(profContent, nil, "craftAdvisor", L.OPT_CRAFT_ADVISOR)
local profSwitch2 = SettingSwitch(profContent, profSwitch1, "craftShopping", L.OPT_CRAFT_SHOPPING)
local profEmpty = Note(profContent, profSwitch2, L.PROF_NONE, 10)
local profFooter = Note(profContent, nil, L.PROF_NOTE)

local RefreshProfessions
local profCards = {}
for i = 1, PROF_MAX do
  local card = {}
  card.title = Text(profContent, 13, C.text, nil, ns.DISPLAY_FONT)
  card.body = Text(profContent, 11, C.dim)
  card.body:SetSpacing(3)
  card.links = {}
  -- What the guide can take you to, as rows you can tell are buttons (13/11/2026, the user:
  -- underlined links "não dá para identificar que é um guia para a pessoa clicar"): a dark
  -- row with an icon for what it is, the text, and a chevron; lighter under the mouse. The trip
  -- you are on has the silver bar on its left, like the guide you follow in the list.
  for k = 1, PROF_LINKS do
    local button = CreateFrame("Button", nil, profContent)
    button:SetHeight(PROF_ROW)
    button.background = ns.RoundedRect(button, 3, C.card)
    button.bar = button:CreateTexture(nil, "ARTWORK")
    button.bar:SetColorTexture(unpack(C.accent))
    button.bar:SetSize(2, PROF_ROW - 8)
    button.bar:SetPoint("LEFT", 0, 0)
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetSize(12, 12)
    button.icon:SetPoint("CENTER", button, "LEFT", MARK_X, 0)
    button.go = button:CreateTexture(nil, "ARTWORK")
    button.go:SetTexture(ns.MEDIA .. "chevron")
    button.go:SetSize(10, 10)
    button.go:SetPoint("RIGHT", -9, 0)
    button.go:SetVertexColor(unpack(C.dim))
    local text = Text(button, 11, C.text)
    text:SetJustifyH("LEFT")
    text:SetJustifyV("MIDDLE")
    text:SetPoint("LEFT", LABEL_X, 0)
    text:SetWordWrap(false)
    button.text = text
    -- (a row cut short by a narrow column: the whole of it on the tooltip)
    button:SetScript("OnEnter", function(self)
      self.background:SetColor(unpack(PROF_ROW_HOVER))
      self.go:SetVertexColor(unpack(C.accent))
      if self.text.IsTruncated and self.text:IsTruncated() then
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(self.text:GetText(), C.text[1], C.text[2], C.text[3], true)
        GameTooltip:Show()
      end
    end)
    button:SetScript("OnLeave", function(self)
      self.background:SetColor(unpack(C.card))
      self.go:SetVertexColor(unpack(C.dim))
      GameTooltip:Hide()
    end)
    button:SetScript("OnClick", function(self)
      GameTooltip:Hide()
      if self.action then ns.DoProfessionAction(self.action) end
      if RefreshProfessions then RefreshProfessions() end
    end)
    button:Hide()
    card.links[k] = button
  end
  profCards[i] = card
end

local UpdateGuidesBar -- (below)
local function ScrollProfessions(offset)
  local range = math.max(0, profContent:GetHeight() - profView:GetHeight())
  profView.offset = math.max(0, math.min(offset, range))
  profView:SetVerticalScroll(profView.offset)
  if UpdateGuidesBar then UpdateGuidesBar() end
end

-- Under what each column ends with: the note at the bottom, and the content's height for the
-- scroll. Worked out from where things really are on the screen (not from measured text, which can
-- be zero while the font loads: 13/11/2026, the user's print had the cards over each other).
local profColumnEnds = {} -- { frame, x } per column, from the last layout
local function PlaceProfFooter(count)
  profFooter:ClearAllPoints()
  if count == 0 then
    profFooter:SetPoint("TOPLEFT", profEmpty, "BOTTOMLEFT", 0, -16)
  else
    local lowest
    for _, column in pairs(profColumnEnds) do
      local bottom = column.frame:GetBottom()
      if bottom and (not lowest or bottom < lowest.bottom) then lowest = { frame = column.frame, x = column.x, bottom = bottom } end
    end
    lowest = lowest or (profColumnEnds[0] and { frame = profColumnEnds[0].frame, x = 0 })
    if lowest then
      profFooter:SetPoint("TOPLEFT", lowest.frame, "BOTTOMLEFT", -lowest.x, -18)
    else
      profFooter:SetPoint("TOPLEFT", profEmpty, "BOTTOMLEFT", 0, -16)
    end
  end
  -- the content's height: from its top to the bottom of the note
  local top, bottom = profContent:GetTop(), profFooter:GetBottom()
  if top and bottom and top > bottom then
    profContent:SetHeight(top - bottom + 12)
  end
  ScrollProfessions(profView.offset)
end

RefreshProfessions = function()
  local width = listArea:GetWidth()
  if not width or width < 100 then width = CONTENT_WIDTH end
  profContent:SetWidth(width)
  local ok, guide = pcall(ns.ProfessionGuide)
  if not ok then guide = {} end
  local count = math.min(#guide, PROF_MAX)
  local columns = math.max(1, math.floor((width + PROF_GAP) / (PROF_MIN_COLUMN + PROF_GAP)))
  columns = math.max(1, math.min(columns, count))
  local columnWidth = math.floor((width - PROF_GAP * (columns - 1)) / columns)
  -- Each column stacks its cards: a card hangs under the last thing of the card above it in its
  -- column (the first ones under the switches), so nothing depends on how tall a text measures.
  profColumnEnds = {}
  for i, card in ipairs(profCards) do
    local p = i <= count and guide[i]
    if p then
      local column = (i - 1) % columns
      local x = column * (columnWidth + PROF_GAP)
      card.title:SetWidth(columnWidth)
      -- "Mining 87/150": the rank a step quieter than the name
      local name, rank = tostring(p.title or ""):match("^(.-)%s+(%d+/%d+)$")
      card.title:SetText(name and (name .. " " .. DIM_CODE .. rank .. "|r") or p.title)
      card.title:ClearAllPoints()
      local above = profColumnEnds[column]
      if above then
        card.title:SetPoint("TOPLEFT", above.frame, "BOTTOMLEFT", 0, -20)
      else
        card.title:SetPoint("TOPLEFT", profSwitch2, "BOTTOMLEFT", x, -16)
      end
      card.title:Show()
      card.body:SetWidth(columnWidth)
      card.body:SetText(table.concat(p.lines, "\n"))
      card.body:ClearAllPoints()
      card.body:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -5)
      card.body:Show()
      local after = card.body
      for k, button in ipairs(card.links) do
        local action = p.actions and p.actions[k]
        button.action = action
        if action then
          button:SetWidth(columnWidth)
          button.text:SetWidth(columnWidth - LABEL_X - 24)
          button.text:SetText(action.text)
          local on = action.stop or action.guideStop
          button.icon:SetTexture(ns.MEDIA .. (on and "ring" or "list"))
          button.icon:SetVertexColor(unpack(on and C.text or C.accent))
          button.bar:SetShown(on or false)
          button:ClearAllPoints()
          button:SetPoint("TOPLEFT", after, "BOTTOMLEFT", 0, k == 1 and -8 or -4)
          button:Show()
          after = button
        else
          button:Hide()
        end
      end
      profColumnEnds[column] = { frame = after, x = x }
    else
      card.title:Hide()
      card.body:Hide()
      for _, button in ipairs(card.links) do button:Hide() end
    end
  end
  profEmpty:SetShown(count == 0)
  profFooter:SetWidth(width)
  profView.count = count
  PlaceProfFooter(count)
end

-- While the column view is open: the note and the height again, as the font finishes loading
-- (a text can measure short at first and grow).
local PROF_LOOK_EVERY = 0.25
profView.elapsed = 0
profView:SetScript("OnUpdate", function(self, delta)
  self.elapsed = self.elapsed + delta
  if self.elapsed < PROF_LOOK_EVERY then return end
  self.elapsed = 0
  PlaceProfFooter(self.count or 0)
end)

-- Your pace (a kind of the Guides tab; a section of the Window tab until 14/11/2026): your
-- leveling, level by level (Leveling.lua), written again whenever it shows.
-- (in a block: the file's main chunk is near Lua's limit of 200 locals)
local levelView, RefreshLeveling
do
  levelView = CreateFrame("Frame", nil, listArea)
  levelView:SetAllPoints(listArea)
  levelView:Hide()
  local intro = Text(levelView, 11, C.dim)
  intro:SetSpacing(3)
  intro:SetPoint("TOPLEFT", 0, 0)
  intro:SetWidth(CONTENT_WIDTH)
  intro:SetText(L.LEVELING_INTRO)
  local report = Text(levelView, 12, C.text)
  report:SetSpacing(6)
  report:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", 0, -14)
  report:SetWidth(CONTENT_WIDTH)

  local function Duration(seconds)
    local minutes = math.max(1, math.floor(seconds / 60 + 0.5))
    if minutes < 60 then return L.UI_MINUTES:format(minutes) end
    return L.UI_HOURS:format(math.floor(minutes / 60), minutes % 60)
  end

  RefreshLeveling = function()
    local width = listArea:GetWidth()
    if not width or width < 100 then width = CONTENT_WIDTH end
    intro:SetWidth(width)
    report:SetWidth(width)
    local levels = ns.LevelingReport and ns.LevelingReport() or {}
    if #levels == 0 then
      report:SetText(L.LEVELING_EMPTY)
      return
    end
    local lines = {}
    for _, row in ipairs(levels) do
      local total = row.questXp + row.otherXp
      local share = total > 0 and math.floor(row.questXp / total * 100 + 0.5) or 0
      local line = L.LEVELING_LINE:format(row.level, Duration(row.seconds), share)
      if row.deaths == 1 then
        line = line .. L.LEVELING_DEATH
      elseif row.deaths > 1 then
        line = line .. L.LEVELING_DEATHS:format(row.deaths)
      end
      if row.now then line = line .. L.LEVELING_NOW end
      lines[#lines + 1] = line
    end
    report:SetText(table.concat(lines, "\n"))
  end
end

local lastKind
RefreshGuides = function()
  LayoutChips()
  if cardKind ~= lastKind then
    scroll = nil
    lastKind = cardKind
  end
  for key, chip in pairs(chips) do
    local on = key == cardKind
    chip.line:SetShown(on)
    chip.text:SetTextColor(unpack(on and C.text or C.dim))
  end
  -- (the search only in Leveling: the lines start under it)
  local searching = cardKind == "zone"
  local top = searching and search.space or 0
  search.box:SetShown(searching)
  if not searching then search.edit:ClearFocus() end
  search.rows:ClearAllPoints()
  search.rows:SetPoint("TOPLEFT", listArea, "TOPLEFT", 0, -top)
  search.rows:SetPoint("BOTTOMRIGHT", listArea, "BOTTOMRIGHT", 0, 0)
  search.none:Hide()
  levelView:SetShown(cardKind == "progress")
  if cardKind == "progress" then
    for _, row in ipairs(rows) do row:Hide() end
    profView:Hide()
    itemCount, visibleRows = 0, 0 -- (nothing for the bar to scroll)
    RefreshLeveling()
    UpdateGuidesBar()
    return
  end
  if cardKind == "profession" then
    for _, row in ipairs(rows) do row:Hide() end
    profView:Show()
    RefreshProfessions()
    UpdateGuidesBar()
    return
  end
  profView:Hide()
  local listWidth = listArea:GetWidth()
  if not listWidth or listWidth < 100 then listWidth = CONTENT_WIDTH end

  -- "Onde fica" (Where.lua): a row for each service, with where the nearest one is (in a straight
  -- line) and how far; a click takes the arrow there, by the fastest way, and again stops it.
  if cardKind == "where" then
    local items = ns.WhereRows and ns.WhereRows() or {}
    local tripKind, tripSkill = ns.WhereTripKind()
    itemCount = #items
    local listHeight = listArea:GetHeight()
    if not listHeight or listHeight < 50 then listHeight = LIST_HEIGHT_GUESS end
    visibleRows = math.floor(listHeight / ITEM_ROW)
    scroll = math.max(0, math.min(scroll or 0, itemCount - visibleRows))
    for i = 1, math.max(visibleRows, #rows) do
      local item = i <= visibleRows and items[scroll + i]
      if item then
        local row = Row(i)
        row:SetWidth(listWidth)
        row.text:SetWidth(listWidth * 0.45)
        row.guideID, row.where = nil, item
        row.selected = tripKind == item.kind and (item.kind ~= "profession" or tripSkill == item.skill)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -(i - 1) * ITEM_ROW)
        row.background:SetColor(unpack(row.selected and ROW_SELECTED or C.none))
        row.bar:SetShown(row.selected)
        row.text:SetText(item.label)
        row.text:SetTextColor(unpack(C.text))
        row.icon:SetTexture(ns.MEDIA .. "pin")
        row.icon:SetVertexColor(unpack(row.selected and C.accent or C.muted))
        if row.selected then
          row.note:SetText(L.WHERE_GOING)
        else
          local point, yards = ns.WhereNearest(item)
          local distance = point and ns.FormatDistance(yards)
          row.note:SetText(not point and L.WHERE_FAR or distance and L.WHERE_NEAREST:format(ns.WherePlace(point), distance)
            or ns.WherePlace(point))
        end
        row:Show()
      elseif rows[i] then
        rows[i]:Hide()
      end
    end
    UpdateGuidesBar()
    return
  end

  local items = Items(cardKind)
  itemCount = #items
  local followed = ns.GuideByID(ns.GetChosenGuide() or (ns.current.guide and ns.current.guide.id))
  local listHeight = listArea:GetHeight()
  if not listHeight or listHeight < 50 then listHeight = LIST_HEIGHT_GUESS end
  local visible = math.floor((listHeight - top) / ITEM_ROW)
  visibleRows = visible
  if searching and search.query ~= "" and itemCount == 0 then
    search.none:SetText(L.GUIDES_SEARCH_NONE:format(search.query))
    search.none:Show()
  end

  -- Opening the list: start a few lines above the guide you follow.
  if scroll == nil then
    scroll = 0
    for i, guide in ipairs(items) do
      if guide == followed then scroll = i - 4 end
    end
  end
  scroll = math.max(0, math.min(scroll, itemCount - visible))

  for i = 1, math.max(visible, #rows) do
    local guide = i <= visible and items[scroll + i]
    if guide then
      local row = Row(i)
      row:SetWidth(listWidth)
      row.text:SetWidth(listWidth - LABEL_X - 120)
      local done, total = ns.GetGuideProgress(guide)
      local finished = total > 0 and done >= total
      row.guideID, row.where = guide.id, nil
      row.selected = guide == followed
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", 0, -(i - 1) * ITEM_ROW)
      row.background:SetColor(unpack(row.selected and ROW_SELECTED or C.none))
      row.bar:SetShown(row.selected)
      row.text:SetText(ItemName(guide))
      row.text:SetTextColor(unpack(finished and C.dim or C.text))
      if finished then
        row.icon:SetTexture(ns.MEDIA .. "check")
        row.icon:SetVertexColor(unpack(C.done))
        row.note:SetText("")
      elseif done > 0 then
        row.icon:SetTexture(ns.MEDIA .. "ring")
        row.icon:SetVertexColor(unpack(C.accent))
        row.note:SetText(L.GUIDES_STEPS:format(done, total))
      else
        row.icon:SetTexture(ns.MEDIA .. (guide.kind == "dungeon" and "objective" or "ring"))
        row.icon:SetVertexColor(unpack(C.muted))
        row.note:SetText("")
      end
      row:Show()
    elseif rows[i] then
      rows[i]:Hide()
    end
  end
  UpdateGuidesBar()
end
refreshers[#refreshers + 1] = RefreshGuides

UpdateGuidesBar = function()
  if currentTab == "guides" then UpdateBar() end
end

local function ListWheel(delta)
  if cardKind == "progress" then return end
  if cardKind == "profession" then
    ScrollProfessions(profView.offset - delta * SCROLL_STEP)
    return
  end
  scroll = (scroll or 0) - delta * 3
  RefreshGuides()
end

-- The list (or the line to start at, from the bar): whole lines.
local function MoveList(offset)
  local first = math.max(0, math.min(itemCount - visibleRows, math.floor(offset + 0.5)))
  if first == scroll then return end
  scroll = first
  RefreshGuides()
end

listArea:EnableMouseWheel(true)
listArea:SetScript("OnMouseWheel", function(_, delta) ListWheel(delta) end)

-- The scroll bar along the list: in lines for the guides, in pixels for the professions.
guidesScroll = function(src)
  src.view, src.anchor, src.wheel = nil, search.rows, ListWheel
  if cardKind == "profession" then
    local full, shown = profContent:GetHeight() or 0, profView:GetHeight() or 0
    src.range, src.offset = math.max(0, full - shown), profView.offset or 0
    src.full, src.shown = full, shown
    src.page, src.move = shown - SCROLL_STEP, ScrollProfessions
  else
    src.range, src.offset = math.max(0, itemCount - visibleRows), scroll or 0
    src.full, src.shown = itemCount, visibleRows
    src.page, src.move = math.max(1, visibleRows - 1), MoveList
  end
  return src
end

-- A wider or narrower panel: the list and the professions follow.
OnPanelResized = function()
  if currentTab == "guides" then RefreshGuides() end
  UpdateBar()
end

-- Theme and arrow style (14/11/2026, Themes.lua) ---------------------------------------------
-- A grid of cards, the chosen one with an edge in the accent. The theme cards show each theme in
-- its own colours (ns.KeepColors: they don't follow the theme in use); the arrow cards do.

local CARD_GAP = 6

local function ChoiceGrid(page, after, columns, height, keys, makeCard, chosen, choose)
  local grid = CreateFrame("Frame", nil, page)
  grid.kind = "grid"
  local width = math.floor((CONTENT_WIDTH - CARD_GAP * (columns - 1)) / columns)
  local rows = math.ceil(#keys / columns)
  grid:SetSize(CONTENT_WIDTH, rows * height + (rows - 1) * CARD_GAP)
  Below(grid, page, after, 10)
  local cards = {}
  local function Update()
    local key = chosen()
    for cardKey, card in pairs(cards) do
      card.edge:SetColor(unpack(cardKey == key and C.accent or card.hovered and FIELD_EDGE_HOVER or FIELD_EDGE))
    end
  end
  for i, key in ipairs(keys) do
    local card = CreateFrame("Button", nil, grid)
    card:SetSize(width, height)
    card:SetPoint("TOPLEFT", ((i - 1) % columns) * (width + CARD_GAP), -math.floor((i - 1) / columns) * (height + CARD_GAP))
    card.edge = ns.RoundedRect(card, 5, FIELD_EDGE)
    makeCard(card, key, width, height)
    card:SetScript("OnEnter", function() card.hovered = true Update() end)
    card:SetScript("OnLeave", function() card.hovered = false Update() end)
    card:SetScript("OnClick", function()
      choose(key)
      Update()
    end)
    cards[key] = card
  end
  Update()
  refreshers[#refreshers + 1] = Update
  return grid
end

-- A theme in its own colours: its window with its name, and dots in its accent, done, monster
-- and quest colours.
local THEME_DOTS = { "accent", "done", "mob", "quest" }

local function ThemeCard(card, key, width, height)
  local palette = ns.ThemePaletteOf(key)
  local inner = CreateFrame("Frame", nil, card)
  ns.KeepColors(inner)
  inner:SetPoint("TOPLEFT", 2, -2)
  inner:SetPoint("BOTTOMRIGHT", -2, 2)
  ns.RoundedRect(inner, 4, palette.window)
  local name = Text(inner, 12, palette.text, nil, ns.DISPLAY_FONT)
  name:SetShadowColor(0, 0, 0, palette.light and 0 or 0.8)
  name:SetJustifyV("MIDDLE")
  name:SetWordWrap(false)
  name:SetPoint("LEFT", 10, 0)
  name:SetWidth(width - 20 - #THEME_DOTS * 13)
  name:SetText(ns.ThemeName(key))
  for i, role in ipairs(THEME_DOTS) do
    local dot = inner:CreateTexture(nil, "ARTWORK")
    dot:SetTexture(ns.MEDIA .. "circle")
    dot:SetSize(9, 9)
    dot:SetPoint("RIGHT", -10 - (#THEME_DOTS - i) * 13, 0)
    dot:SetVertexColor(unpack(palette[role]))
  end
end

-- An arrow style: the arrow in the accent (a 3D one pointing right, where its depth shows best),
-- its name and whether it is flat or 3D.
local function ArrowCard(card, key, width, height)
  local style = ns.ARROW_STYLE[key]
  local fill = CreateFrame("Frame", nil, card)
  fill:SetPoint("TOPLEFT", 1, -1)
  fill:SetPoint("BOTTOMRIGHT", -1, 1)
  ns.RoundedRect(fill, 4, C.header)
  local icon = fill:CreateTexture(nil, "ARTWORK")
  icon:SetTexture(ns.MEDIA .. style.texture)
  icon:SetSize(height - 6, height - 6)
  icon:SetPoint("LEFT", 4, 0)
  if style.frames then ns.ShowArrowPicture(icon, 14) end
  icon:SetVertexColor(unpack(C.accent))
  local name = Text(fill, 12, C.text)
  name:SetWordWrap(false)
  name:SetWidth(width - height - 12)
  name:SetPoint("BOTTOMLEFT", icon, "RIGHT", 4, 1)
  name:SetText(L["ARROW_STYLE_" .. key:upper()])
  local kind = Text(fill, 11, C.dim)
  kind:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -3)
  kind:SetText(style.frames and L.ARROW_STYLE_KIND_3D or L.ARROW_STYLE_KIND_FLAT)
end

-- A new theme: the panel's rows show their state in the new colours.
ns.OnThemeChanged(function()
  if panel:IsShown() then
    for _, refresh in ipairs(refreshers) do refresh() end
  end
end)

-- Window tab ----------------------------------------------------------------------

do
  local page = pages.window
  local last = PageTitle(page, L.TAB_WINDOW, L.WINDOW_SUBTITLE)
  last = SectionTitle(page, last, L.SECTION_THEME)
  last = Note(page, last, L.OPT_THEME_NOTE)
  last = ChoiceGrid(page, last, 2, 34, ns.THEMES, ThemeCard, ns.CurrentTheme, function(key)
    ns.SetSetting("theme", key)
    ns.PreviewArrow()
  end)
  -- The letters (22/11/2026): each card in its own face, its name and a line of the window
  -- ("Passo 23 de 48"); then the outline, each card with its outline.
  local function FontCard(card, key, width, height)
    local face = ns.FONT_FACES[key]
    local fill = CreateFrame("Frame", nil, card)
    fill:SetPoint("TOPLEFT", 1, -1)
    fill:SetPoint("BOTTOMRIGHT", -1, 1)
    ns.RoundedRect(fill, 4, C.header)
    local name = Text(fill, 12, C.text)
    ns.FixFont(name, face.display or face.body, 13) -- (its own face, whatever is chosen)
    name:SetWordWrap(false)
    name:SetWidth(width - 20)
    name:SetPoint("TOPLEFT", 10, -8)
    name:SetText(face.name)
    local sample = Text(fill, 11, C.dim)
    ns.FixFont(sample, face.body, 12)
    sample:SetWordWrap(false)
    sample:SetWidth(width - 20)
    sample:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -3)
    sample:SetText(L["FONT_NOTE_" .. key:upper()])
  end
  last = SectionTitle(page, last, L.SECTION_FONT)
  last = Note(page, last, L.OPT_FONT_NOTE)
  last = ChoiceGrid(page, last, 2, 50, ns.FONT_CHOICES, FontCard, function() return ns.GetSetting("font") end,
    function(key) ns.SetSetting("font", key) end)
  local function OutlineCard(card, key, width, height)
    local fill = CreateFrame("Frame", nil, card)
    fill:SetPoint("TOPLEFT", 1, -1)
    fill:SetPoint("BOTTOMRIGHT", -1, 1)
    ns.RoundedRect(fill, 4, C.header)
    local name = Text(fill, 12, C.text)
    local face = ns.FONT_FACES[ns.GetSetting("font")] or ns.FONT_FACES.opensans
    ns.FixFont(name, face.body, 12, ns.FONT_OUTLINES[key])
    name:SetJustifyV("MIDDLE")
    name:SetPoint("LEFT", 10, 0)
    name:SetWidth(width - 20)
    name:SetText(L["FONT_OUTLINE_" .. key:upper()])
  end
  last = SectionTitle(page, last, L.SECTION_FONT_OUTLINE)
  last = ChoiceGrid(page, last, 3, 34, ns.FONT_OUTLINE_CHOICES, OutlineCard,
    function() return ns.GetSetting("fontOutline") end, function(key) ns.SetSetting("fontOutline", key) end)
  last = SectionTitle(page, last, L.SECTION_DISPLAY)
  last = SettingSwitch(page, last, "showZoneBar", L.OPT_SHOW_ZONE_BAR)
  last = SettingSwitch(page, last, "showLevelBar", L.OPT_SHOW_LEVEL_BAR)
  last = SettingSwitch(page, last, "showPace", L.OPT_SHOW_PACE)
  last = SettingSwitch(page, last, "animations", L.OPT_ANIMATIONS)
  -- The guide window's opacity (UI.lua), and whether the mouse over it brings it back whole.
  last = SectionTitle(page, last, L.SECTION_OPACITY)
  last = Note(page, last, L.OPT_WINDOW_ALPHA_NOTE)
  last = SizeSlider(page, last, "windowAlpha", L.OPT_WINDOW_ALPHA,
    { ns.WINDOW_ALPHA_MIN, 100, ns.WINDOW_ALPHA_STEP, 100 })
  last = SettingSwitch(page, last, "windowAlphaHover", L.OPT_WINDOW_ALPHA_HOVER)
  last = SectionTitle(page, last, L.SECTION_POSITION)
  last = SettingSwitch(page, last, "lockFrames", L.OPT_LOCK_FRAMES)
  last = SectionTitle(page, last, L.SECTION_EXTRAS)
  SettingSwitch(page, last, "showMinimapButton", L.OPT_MINIMAP_BUTTON)
end

-- Arrow and maps tab ("navigation") -----------------------------------------------------

do
  local page = pages.navigation
  local last = PageTitle(page, L.TAB_NAVIGATION, L.NAVIGATION_SUBTITLE)
  last = SectionTitle(page, last, L.SECTION_ARROW)
  last = SettingSwitch(page, last, "showArrow", L.OPT_SHOW_ARROW)
  -- In the guide window, under its title bar (Arrow.lua).
  last = SettingSwitch(page, last, "arrowDocked", L.OPT_ARROW_DOCKED)
  last = Note(page, last, L.OPT_ARROW_DOCKED_NOTE)
  last = SettingSwitch(page, last, "showDistance", L.OPT_SHOW_DISTANCE)
  last = SettingSwitch(page, last, "arrowTime", L.OPT_ARROW_TIME)
  last = SettingSwitch(page, last, "useMeters", L.OPT_USE_METERS)
  last = SectionTitle(page, last, L.SECTION_ARROW_STYLE)
  last = Note(page, last, L.OPT_ARROW_STYLE_NOTE)
  last = ChoiceGrid(page, last, 2, 50, ns.ARROW_STYLES, ArrowCard, function()
    local _, key = ns.ArrowStyle()
    return key
  end, function(key)
    ns.SetSetting("arrowStyle", key)
    ns.PreviewArrow()
  end)
  -- Each part of the arrow its own size.
  last = SectionTitle(page, last, L.SECTION_ARROW_SIZE)
  SectionLink(last, L.OPT_SIZE_RESET, function()
    for key in pairs(ns.ARROW_SIZE_KEYS) do ns.SetSetting(key, 100) end
    for _, refresh in ipairs(refreshers) do refresh() end
    ns.PreviewArrow()
  end)
  last = SizeSlider(page, last, "arrowSize", L.OPT_ARROW_SIZE)
  last = SizeSlider(page, last, "arrowDistanceSize", L.OPT_DISTANCE_SIZE)
  last = SizeSlider(page, last, "arrowTextSize", L.OPT_TEXT_SIZE)
  last = SectionTitle(page, last, L.SECTION_MAPS)
  last = SettingSwitch(page, last, "minimapPin", L.OPT_MINIMAP_PIN)
  last = SettingSwitch(page, last, "mapPin", L.OPT_MAP_PIN)
  last = SettingSwitch(page, last, "questMap", L.OPT_QUEST_MAP)
  last = SettingSwitch(page, last, "nameplateIcons", L.OPT_NAMEPLATE_ICONS)
  -- A gathering route's line on the maps (Markers.lua): its colour and thickness (28/11/2026).
  last = SectionTitle(page, last, L.SECTION_ROUTE_LINE)
  last = Note(page, last, L.OPT_ROUTE_LINE_NOTE)
  last = ChoiceGrid(page, last, 4, 30, ns.ROUTE_LINE_CHOICES, function(card, key, width, height)
    local fill = CreateFrame("Frame", nil, card)
    ns.KeepColors(fill)
    fill:SetPoint("TOPLEFT", 1, -1)
    fill:SetPoint("BOTTOMRIGHT", -1, 1)
    ns.RoundedRect(fill, 4, C.header)
    local color = ns.ROUTE_LINE_COLORS[key]
    local swatch = fill:CreateTexture(nil, "ARTWORK")
    swatch:SetTexture(ns.MEDIA .. "circle")
    swatch:SetVertexColor(color[1] * 0.93, color[2] * 0.93, color[3] * 0.95)
    swatch:SetSize(12, 12)
    swatch:SetPoint("LEFT", 8, 0)
    local name = Text(fill, 12, C.text)
    name:SetWordWrap(false)
    name:SetWidth(width - 30)
    name:SetPoint("LEFT", swatch, "RIGHT", 6, 0)
    name:SetText(L["ROUTE_COLOR_" .. key:upper()])
  end, function() return ns.GetSetting("routeLineColor") end, function(key) ns.SetSetting("routeLineColor", key) end)
  SizeSlider(page, last, "routeLineWidth", L.OPT_ROUTE_LINE_WIDTH,
    { ns.ROUTE_LINE_WIDTH_MIN, ns.ROUTE_LINE_WIDTH_MAX, ns.ROUTE_LINE_WIDTH_STEP, 100 })
end

-- Travel tab --------------------------------------------------------------------------
-- How the guide takes you from one place to another: the paths on foot, the shortcuts the
-- planner may use (Travel.lua) and the flights.

do
  local page = pages.travel
  local last = PageTitle(page, L.TAB_TRAVEL, L.TRAVEL_SUBTITLE)
  last = SectionTitle(page, last, L.SECTION_WAYS)
  -- Trails, passes and cave mouths instead of the straight line (Paths.lua).
  last = SettingSwitch(page, last, "walkPaths", L.OPT_WALK_PATHS)
  last = Note(page, last, L.OPT_WALK_PATHS_NOTE)
  -- Class teleports in the way (mage, druid, shaman; Travel.lua).
  last = SettingSwitch(page, last, "classTeleports", L.OPT_CLASS_TELEPORTS)
  -- Death as a shortcut in the way to a far stop (Travel.lua).
  last = SettingSwitch(page, last, "deathSkip", L.OPT_DEATH_SKIP)
  last = Note(page, last, L.OPT_DEATH_SKIP_NOTE)
  last = SectionTitle(page, last, L.SECTION_FLIGHTS)
  -- Taking the guide's flight by itself (FlightMap.lua; off by default).
  last = SettingSwitch(page, last, "autoFly", L.OPT_AUTO_FLY)
  last = Note(page, last, L.OPT_AUTO_FLY_NOTE)
  SettingSwitch(page, last, "triviaFlights", L.OPT_TRIVIA_FLIGHTS)
end

-- Quests tab ------------------------------------------------------------------------

do
  local page = pages.quests
  local last = PageTitle(page, L.TAB_QUESTS, L.QUESTS_SUBTITLE)
  last = SectionTitle(page, last, L.SECTION_AUTO)
  last = SettingSwitch(page, last, "autoAccept", L.OPT_AUTO_ACCEPT)
  last = SettingSwitch(page, last, "autoTurnIn", L.OPT_AUTO_TURNIN)
  -- (the note is about picking up and handing in by itself: under those two, not under the
  -- next switch, now that a note sits under the words of the switch above it)
  last = Note(page, last, L.OPT_SHIFT_NOTE)
  last = SettingSwitch(page, last, "selectQuest", L.OPT_SELECT_QUEST)
  last = SectionTitle(page, last, L.SECTION_ROUTE)
  last = SettingSwitch(page, last, "routeDungeons", L.OPT_ROUTE_DUNGEONS)
  last = Note(page, last, L.OPT_ROUTE_DUNGEONS_NOTE)
  last = SettingSwitch(page, last, "showSuggestions", L.OPT_SHOW_SUGGESTIONS)
  -- A quest too early for your level waits while the visit has something else (Guide.lua).
  last = SettingSwitch(page, last, "holdEarly", L.OPT_HOLD_EARLY)
  last = Note(page, last, L.OPT_HOLD_EARLY_NOTE)
  -- How hard each quest is, under its line in the stop (UI.lua).
  last = SettingSwitch(page, last, "questDifficulty", L.OPT_QUEST_DIFFICULTY)
  last = Note(page, last, L.OPT_QUEST_DIFFICULTY_NOTE)
  -- The buttons beside the window (Buttons.lua): what the note says is about both.
  last = SectionTitle(page, last, L.SECTION_BUTTONS)
  last = Note(page, last, L.OPT_BUTTONS_NOTE)
  last = SettingSwitch(page, last, "itemButton", L.OPT_ITEM_BUTTON)
  last = SettingSwitch(page, last, "targetButton", L.OPT_TARGET_BUTTON)
  -- Playing in a group: the elite quests (quests[id].group), the others' places (Group.lua)
  -- and sharing the stop's quest with who doesn't have it (QuestCare.lua; off by default).
  last = SectionTitle(page, last, L.SECTION_GROUP)
  last = SettingSwitch(page, last, "groupQuests", L.OPT_GROUP_QUESTS)
  last = Note(page, last, L.OPT_GROUP_QUESTS_NOTE)
  last = SettingSwitch(page, last, "groupSync", L.OPT_GROUP_SYNC)
  last = Note(page, last, L.OPT_GROUP_SYNC_NOTE)
  last = SettingSwitch(page, last, "groupShare", L.OPT_GROUP_SHARE)
  last = Note(page, last, L.OPT_GROUP_SHARE_NOTE)
  -- The game's quest log: what the guide says of each quest (QuestLogNotes.lua).
  last = SectionTitle(page, last, L.SECTION_QUEST_LOG)
  last = SettingSwitch(page, last, "questLogNotes", L.OPT_QUEST_LOG_NOTES)
  Note(page, last, L.OPT_QUEST_LOG_NOTES_NOTE)
end

-- Vendor and bags tab -------------------------------------------------------------------
-- Vendor.lua and VendorPanel.lua: what happens when a vendor opens, what the bags keep, and a
-- vendor who repairs on the way.

do
  local page = pages.vendor
  local last = PageTitle(page, L.TAB_VENDOR, L.VENDOR_SUBTITLE)
  last = SectionTitle(page, last, L.SECTION_AT_VENDOR)
  last = SettingSwitch(page, last, "sellJunk", L.OPT_SELL_JUNK)
  last = SettingSwitch(page, last, "autoRepair", L.OPT_AUTO_REPAIR)
  last = Note(page, last, L.OPT_VENDOR_NOTE)
  -- Under the vendor's window (VendorPanel.lua).
  last = SettingSwitch(page, last, "vendorPanel", L.OPT_VENDOR_PANEL)
  last = Note(page, last, L.OPT_VENDOR_PANEL_NOTE)
  last = SectionTitle(page, last, L.SECTION_BAGS)
  last = SettingSwitch(page, last, "keepQuestItems", L.OPT_KEEP_QUEST_ITEMS)
  last = Note(page, last, L.OPT_KEEP_QUEST_ITEMS_NOTE)
  last = SettingSwitch(page, last, "bagWarning", L.OPT_BAG_WARNING)
  last = SettingSwitch(page, last, "leftoverItems", L.OPT_LEFTOVER_ITEMS)
  -- Full bags (Bags.lua, 22/11/2026).
  last = SettingSwitch(page, last, "autoDeleteJunk", L.OPT_AUTO_DELETE_JUNK)
  last = Note(page, last, L.OPT_AUTO_DELETE_JUNK_NOTE)
  last = SettingSwitch(page, last, "openContainers", L.OPT_OPEN_CONTAINERS)
  last = Note(page, last, L.OPT_OPEN_CONTAINERS_NOTE)
  last = SettingSwitch(page, last, "sortAmmo", L.OPT_SORT_AMMO)
  last = SectionTitle(page, last, L.SECTION_ON_WAY)
  last = SettingSwitch(page, last, "vendorOnWay", L.OPT_VENDOR_ON_WAY)
  Note(page, last, L.OPT_VENDOR_ON_WAY_NOTE)
end

-- Auction house tab (15/11/2026, the player: "uma aba de opções só do leilão"; the switch was at
-- the end of Vendor and bags) ------------------------------------------------------------
-- The flips beside the auction house (Auction.lua, AuctionPanel.lua), how they work in short, and
-- the profession guide's shopping list there (CraftPlan.lua; the same switch as in Guides >
-- Professions).

do
  local page = pages.auction
  local last = PageTitle(page, L.TAB_AUCTION, L.AUCTION_SUBTITLE)
  last = SectionTitle(page, last, L.SECTION_FLIPS)
  last = SettingSwitch(page, last, "auctionFlip", L.OPT_AUCTION_FLIP)
  last = Note(page, last, L.OPT_AUCTION_FLIP_NOTE)
  last = SectionTitle(page, last, L.SECTION_AUCTION_HOW)
  last = Note(page, last, L.AUCTION_HOW_READ)
  last = Note(page, last, L.AUCTION_HOW_TABS)
  last = Note(page, last, L.AUCTION_HOW_BUY)
  last = Note(page, last, L.AUCTION_HOW_BOOK)
  last = SectionTitle(page, last, L.SECTION_AUCTION_SHOP)
  last = SettingSwitch(page, last, "craftShopping", L.OPT_CRAFT_SHOPPING)
  Note(page, last, L.OPT_CRAFT_SHOPPING_AUCTION_NOTE)
end

-- Class tab ("talents") ---------------------------------------------------------------
-- The class trainer (Trainer.lua), then the talents: the switches, where the next point goes,
-- and your class's builds: one line each, with a round mark that says only one is followed, the
-- one you follow highlighted like the guide you follow. A click picks it (for this character).

do
  local page = pages.talents
  local last = PageTitle(page, L.TAB_CLASS, L.CLASS_SUBTITLE)
  last = SectionTitle(page, last, L.SECTION_TRAINER)
  last = SettingSwitch(page, last, "trainerAdvisor", L.OPT_TRAINER_ADVISOR)
  last = SectionTitle(page, last, L.TAB_TALENTS)
  last = Note(page, last, L.TALENTS_SUBTITLE)
  last = SettingSwitch(page, last, "talentAdvisor", L.OPT_TALENT_ADVISOR)
  last = Note(page, last, L.OPT_TALENT_ADVISOR_NOTE)
  last = SettingSwitch(page, last, "talentList", L.OPT_TALENT_LIST)
  last = Note(page, last, L.OPT_TALENT_LIST_NOTE)
  last = SectionTitle(page, last, L.SECTION_TALENT_BUILD)
  local status = Note(page, last, "")

  local BUILD_ROW = 24 -- as tall as the guide list's lines
  local MAX_BUILDS = 10
  local buildRows = {}
  local RefreshBuilds
  for i = 1, MAX_BUILDS do
    local row = CreateFrame("Button", nil, page)
    row:SetSize(CONTENT_WIDTH, BUILD_ROW)
    Below(row, page, i == 1 and status or buildRows[i - 1], i == 1 and 10 or 0)
    row.background = ns.RoundedRect(row, 3, C.none)
    row.bar = row:CreateTexture(nil, "ARTWORK")
    row.bar:SetColorTexture(unpack(C.accent))
    row.bar:SetSize(2, BUILD_ROW - 8)
    row.bar:SetPoint("LEFT", 0, 0)
    -- the round mark: a ring, with a silver dot in it on the build you follow
    row.ring = row:CreateTexture(nil, "ARTWORK")
    row.ring:SetTexture(ns.MEDIA .. "ring")
    row.ring:SetSize(12, 12)
    row.ring:SetPoint("CENTER", row, "LEFT", MARK_X, 0)
    row.dot = row:CreateTexture(nil, "OVERLAY")
    row.dot:SetTexture(ns.MEDIA .. "circle")
    row.dot:SetSize(6, 6)
    row.dot:SetPoint("CENTER", row.ring, "CENTER", 0, 0)
    row.dot:SetVertexColor(unpack(C.accent))
    row.text = Text(row, 12, C.text)
    row.text:SetJustifyV("MIDDLE")
    row.text:SetWordWrap(false)
    row.text:SetWidth(CONTENT_WIDTH - LABEL_X - 80)
    row.text:SetPoint("LEFT", LABEL_X, 0)
    row.note = Text(row, 11, C.dim)
    row.note:SetJustifyH("RIGHT")
    row.note:SetJustifyV("MIDDLE")
    row.note:SetPoint("RIGHT", -ROW_RIGHT, 0)
    row:SetScript("OnEnter", function(self)
      if self.selected then return end
      self.background:SetColor(unpack(ROW_HOVER))
      self.text:SetTextColor(unpack(C.text))
    end)
    row:SetScript("OnLeave", function(self)
      self.background:SetColor(unpack(self.selected and ROW_SELECTED or C.none))
      self.text:SetTextColor(unpack(self.selected and C.text or C.dim))
    end)
    row:SetScript("OnClick", function(self)
      if self.build then
        ns.SetTalentBuild(self.build)
        RefreshBuilds()
      end
    end)
    row:Hide()
    buildRows[i] = row
  end
  local footer = Note(page, buildRows[MAX_BUILDS], L.TALENTS_NOTE)

  -- A build from a talent calculator link (Talents.lua): paste and Enter.
  local importTitle = SectionTitle(page, footer, L.SECTION_TALENT_IMPORT)
  local importNote = Note(page, importTitle, L.TALENT_IMPORT_HINT)
  local box, well, field = Field(page, CONTENT_WIDTH)
  Below(box, page, importNote, 8)
  local edit = FieldEdit(box, well, field, 400)
  -- "Paste the link here" while the field is empty and you are not typing in it
  local placeholder = Text(well, 11, C.muted)
  placeholder:SetJustifyV("MIDDLE")
  placeholder:SetPoint("LEFT", 9, 0)
  placeholder:SetText(L.TALENT_IMPORT_PLACEHOLDER)
  local function ShowPlaceholder()
    placeholder:SetShown(not edit:HasFocus() and (edit:GetText() or "") == "")
  end
  edit:SetScript("OnEditFocusGained", function()
    field.Set("focus", true)
    ShowPlaceholder()
  end)
  edit:SetScript("OnEditFocusLost", function()
    field.Set("focus", false)
    ShowPlaceholder()
  end)
  edit:SetScript("OnTextChanged", ShowPlaceholder)
  local importResult = Note(page, box, "")
  edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  edit:SetScript("OnEnterPressed", function(self)
    local ok, message = ns.ImportTalentLink(self:GetText())
    importResult:SetText(message or "")
    importResult:SetTextColor(unpack(ok and C.done or C.warning))
    if ok then self:SetText("") end
    self:ClearFocus()
    RefreshBuilds()
  end)

  RefreshBuilds = function()
    local builds = ns.GetTalentBuilds()
    local followed = ns.GetTalentBuild()
    local advice = ns.TalentAdvice()
    if not followed then
      status:SetText(L.TALENT_NO_BUILD)
    elseif not advice then
      status:SetText(L.TALENT_NO_DATA)
    elseif advice.done then
      status:SetText(L.TALENT_DONE)
    elseif advice.stuck then
      status:SetText(L.TALENT_STUCK)
    else
      status:SetText(L.TALENT_NEXT:format(ns.TalentAdviceText(advice), ns.TalentTreeName(advice.tree),
        advice.point, ns.TALENT_POINTS or 51))
    end

    local lastRow = status
    for i, row in ipairs(buildRows) do
      local build = builds[i]
      row.build = build
      if build then
        row.selected = build == followed
        row.background:SetColor(unpack(row.selected and ROW_SELECTED or C.none))
        row.bar:SetShown(row.selected)
        local name = ns.TalentBuildName(build)
        if build.recommended then name = name .. " " .. DIM_CODE .. "(" .. L.TALENT_RECOMMENDED .. ")|r" end
        row.text:SetText(name)
        row.text:SetTextColor(unpack(row.selected and C.text or C.dim))
        row.ring:SetVertexColor(unpack(row.selected and C.accent or C.muted))
        row.dot:SetShown(row.selected)
        row.note:SetText(build.split)
        row:Show()
        lastRow = row
      else
        row:Hide()
      end
    end
    Below(footer, page, lastRow, 14)
  end
  refreshers[#refreshers + 1] = RefreshBuilds
  ns.OnTalentsRefreshed = function()
    if panel:IsShown() and currentTab == "talents" then RefreshBuilds() end
  end
end

-- Items tab ---------------------------------------------------------------------------
-- The switch and how items are weighed for your spec (ItemScore.lua): what one point of each
-- stat is worth, and beside it what 1% (crit, hit...) or one point of weapon DPS is worth.
-- The ones that count most first. A click on a weight changes it: your weights, kept for the
-- account by class and spec, with a thin silver line beside each one you changed and a link
-- back to the spec's. The stats without weight show on demand, to weigh one of them too.
-- Below: a weight scale as text to paste, and the weights that count now to copy.

do
  local page = pages.items
  local last = PageTitle(page, L.TAB_ITEMS, L.ITEMS_SUBTITLE)
  last = SettingSwitch(page, last, "itemAdvisor", L.OPT_ITEM_ADVISOR)
  local weightsTitle = SectionTitle(page, last, L.SECTION_ITEM_WEIGHTS)
  local status = Note(page, weightsTitle, "")

  local WEIGHT_ROW = 20
  local MAX_ROWS = 24 -- every stat the score knows fits, when they all show
  local COLUMN = math.floor(CONTENT_WIDTH / 2) - 12
  local VALUE_WIDTH = 44 -- the weight's box; the box to type in is a little wider
  local EDIT_WIDTH = 56
  -- Per 1% or per point of weapon DPS; the rest is per point.
  local PER = { crit = true, hit = true, haste = true, expertise = true, dodge = true, parry = true,
    block = true, dps = true, rangedDps = true, wandDps = true }

  local RefreshWeights, AfterChange
  local showAll = false -- the stats without weight too (until the next /reload)
  local editing -- the row whose weight is being typed

  -- "0,35", "0,015": up to three decimals, in your language.
  local function Weight(value)
    local text = ("%.3f"):format(value):gsub("0+$", ""):gsub("%.$", "")
    if L.DECIMAL_SEPARATOR ~= "." then text = text:gsub("%.", L.DECIMAL_SEPARATOR) end
    return text
  end

  -- What was typed, with a comma or a point; nil when it isn't a weight.
  local function ParseWeight(text)
    local value = tonumber((tostring(text or ""):gsub(",", ".")))
    if not value or value < 0 then return nil end
    return value
  end

  local resetLink = SectionLink(weightsTitle, L.ITEM_WEIGHTS_RESET, function()
    ns.ResetItemWeights()
    AfterChange()
  end)
  resetLink:Hide()

  -- The box you type a weight in, over the number clicked.
  local edit = CreateFrame("EditBox", nil, page)
  edit:SetSize(EDIT_WIDTH, WEIGHT_ROW)
  edit:SetFrameLevel(page:GetFrameLevel() + 5) -- above the rows
  edit:SetAutoFocus(false)
  ns.SetFont(edit, ns.FONT, 11, "")
  edit:SetTextColor(unpack(C.text))
  edit:SetShadowColor(0, 0, 0, 0.8)
  edit:SetShadowOffset(1, -1)
  edit:SetJustifyH("RIGHT")
  edit:SetTextInsets(6, 6, 0, 0)
  edit:SetMaxLetters(7)
  ns.RoundedRect(edit, 3, C.header)
  local editLine = edit:CreateTexture(nil, "ARTWORK") -- a silver line under it: typing here
  editLine:SetColorTexture(unpack(C.accent))
  editLine:SetHeight(1)
  editLine:SetPoint("BOTTOMLEFT", 3, 0)
  editLine:SetPoint("BOTTOMRIGHT", -3, 0)
  edit:Hide()

  local function StopEdit(keep)
    local row = editing
    if not row then return end
    editing = nil
    local value = keep and ParseWeight(edit:GetText())
    edit:ClearFocus()
    edit:Hide()
    row.box:Show()
    if value then
      ns.SetItemWeight(row.stat, value)
      AfterChange()
    end
  end

  local function StartEdit(row)
    if not row.stat or editing == row then return end
    StopEdit(false)
    editing = row
    GameTooltip:Hide()
    row.box:Hide()
    edit:ClearAllPoints()
    edit:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    edit:SetText(Weight(row.weight))
    edit:Show()
    edit:SetFocus()
    edit:HighlightText()
  end

  edit:SetScript("OnEnterPressed", function() StopEdit(true) end)
  edit:SetScript("OnEscapePressed", function() StopEdit(false) end)
  edit:SetScript("OnEditFocusLost", function() StopEdit(false) end)
  edit:SetScript("OnHide", function() StopEdit(false) end)
  -- Digits and one decimal separator (a comma or a point) only.
  edit:SetScript("OnTextChanged", function(self, userInput)
    if not userInput then return end
    local text = self:GetText()
    local clean = text:gsub("[^%d%.,]", "")
    local head, tail = clean:match("^([^%.,]*[%.,])(.*)$")
    if head then clean = head .. tail:gsub("[%.,]", "") end
    if clean ~= text then self:SetText(clean) end
  end)

  -- One stat: the name, then its weight in a box that lights up under the mouse. The whole row
  -- is the click.
  local function NewRow(header, i)
    local row = CreateFrame("Button", nil, page)
    row:SetSize(COLUMN, WEIGHT_ROW)
    row:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -4 - (i - 1) * WEIGHT_ROW)
    row.mark = row:CreateTexture(nil, "ARTWORK") -- you changed it
    row.mark:SetColorTexture(unpack(C.accent))
    row.mark:SetSize(2, WEIGHT_ROW - 8)
    row.mark:SetPoint("RIGHT", row, "LEFT", -6, 0)
    row.name = Text(row, 11, C.dim)
    row.name:SetJustifyV("MIDDLE")
    row.name:SetWordWrap(false)
    row.name:SetWidth(COLUMN - VALUE_WIDTH - 4)
    row.name:SetPoint("LEFT", 0, 0)
    row.box = CreateFrame("Frame", nil, row)
    row.box:SetSize(VALUE_WIDTH, WEIGHT_ROW - 2)
    row.box:SetPoint("RIGHT", 0, 0)
    row.box.look = ns.RoundedRect(row.box, 3, C.none)
    row.value = Text(row.box, 11, C.text)
    row.value:SetJustifyH("RIGHT")
    row.value:SetJustifyV("MIDDLE")
    row.value:SetPoint("RIGHT", -6, 0)
    row:SetScript("OnEnter", function(self)
      self.box.look:SetColor(unpack(C.hover))
      self.name:SetTextColor(unpack(C.text))
      -- A weight you changed: what the spec's was.
      if self.changed and editing ~= self then
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(self.name:GetText(), C.text[1], C.text[2], C.text[3])
        GameTooltip:AddLine(L.ITEM_WEIGHT_YOURS:format(Weight(self.weight)), C.accent[1], C.accent[2], C.accent[3])
        GameTooltip:AddLine(L.ITEM_WEIGHT_SPEC:format(Weight(self.default)), C.dim[1], C.dim[2], C.dim[3])
        GameTooltip:Show()
      end
    end)
    row:SetScript("OnLeave", function(self)
      self.box.look:SetColor(unpack(C.none))
      self.name:SetTextColor(unpack(self.changed and C.text or C.dim))
      GameTooltip:Hide()
    end)
    row:SetScript("OnClick", StartEdit)
    row:Hide()
    return row
  end

  local columns = {}
  for c = 1, 2 do
    local header = Text(page, 11, C.text, nil, ns.DISPLAY_FONT)
    header:SetWidth(COLUMN)
    header:SetText(c == 1 and L.ITEM_WEIGHTS_POINT or L.ITEM_WEIGHTS_PER)
    header:SetPoint("TOPLEFT", status, "BOTTOMLEFT", (c - 1) * (COLUMN + 24), -12)
    local rows = {}
    for i = 1, MAX_ROWS do rows[i] = NewRow(header, i) end
    columns[c] = { header = header, rows = rows }
  end

  -- "Show the stats without weight (19)" under the table, a link like the section's.
  local more = CreateFrame("Button", nil, page)
  more:SetSize(COLUMN, 18)
  more.text = Text(more, 11, C.accent)
  more.text:SetJustifyV("MIDDLE")
  more.text:SetPoint("LEFT", 0, 0)
  ns.LinkStyle(more, more.text)
  more:SetScript("OnClick", function()
    StopEdit(false)
    showAll = not showAll
    RefreshWeights()
  end)

  local footer = Note(page, nil, L.ITEMS_NOTE)

  -- A scale to paste: Enter imports it (ItemScore.lua), for the spec you have now.
  local scaleTitle = SectionTitle(page, footer, L.SECTION_ITEM_SCALE)
  local scaleHint = Note(page, scaleTitle, "")
  -- (a field like the talent link's: the design pass of 1.4.0 took the old box's COPY_HEIGHT away)
  local importBox, importWell, importField = Field(page, CONTENT_WIDTH)
  Below(importBox, page, scaleHint, 8)
  local import = FieldEdit(importBox, importWell, importField)
  -- The format, in grey, while the box is empty.
  local example = Text(importWell, 11, C.muted)
  example:SetJustifyV("MIDDLE")
  example:SetWordWrap(false)
  example:SetWidth(CONTENT_WIDTH - 20)
  example:SetPoint("LEFT", 9, 0)
  example:SetText(L.ITEM_SCALE_EXAMPLE)
  local function ShowExample()
    example:SetShown(import:GetText() == "" and not import:HasFocus())
  end
  local importResult = Note(page, importBox, "")
  local ignoredNote = Note(page, importResult, "")
  local copyNote = Note(page, ignoredNote, "")
  -- (CopyBox adds its own refresher: run it after a change so the scale to copy follows at once;
  -- without one, it follows the next time the tab opens)
  local refresherCount = #refreshers
  CopyBox(page, copyNote, function() return ns.ExportItemScale and ns.ExportItemScale() or "" end)
  local FillExport = #refreshers > refresherCount and refreshers[#refreshers] or function() end

  -- The copy part goes right under what the import said (nothing: under the box).
  local function PlaceScale()
    local above = importBox
    if (importResult:GetText() or "") ~= "" then above = importResult end
    if (ignoredNote:GetText() or "") ~= "" then above = ignoredNote end
    Below(copyNote, page, above, above == importBox and 12 or 10)
  end

  import:SetScript("OnEditFocusGained", function(self)
    importField.Set("focus", true)
    self:HighlightText() -- so a paste replaces what was there
    ShowExample()
  end)
  import:SetScript("OnEditFocusLost", function(self)
    importField.Set("focus", false)
    self:HighlightText(0, 0)
    ShowExample()
  end)
  import:SetScript("OnTextChanged", ShowExample)
  import:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  import:SetScript("OnEnterPressed", function(self)
    local ok, message, ignored
    if ns.ImportItemScale then ok, message, ignored = ns.ImportItemScale(self:GetText()) end
    importResult:SetText(message or "")
    importResult:SetTextColor(unpack(ok and C.done or C.warning))
    ignoredNote:SetText(ignored or "")
    if ok then self:SetText("") end
    self:ClearFocus()
    if ok then AfterChange() else PlaceScale() end
  end)
  importBox:SetScript("OnHide", function() import:ClearFocus() end)

  local order = {}
  for i, stat in ipairs(ns.ITEM_STAT_ORDER or {}) do order[stat] = i end

  RefreshWeights = function()
    StopEdit(false)
    local spec = ns.ItemSpec and ns.ItemSpec()
    local lists = { {}, {} }
    local zeros = 0 -- the stats without weight that you didn't change
    if spec then
      status:SetText(L.ITEM_WEIGHTS_FOR:format(spec.name) .. " " .. L.ITEM_WEIGHTS_EDIT_HINT
        .. (ns.ItemSpecUnknown and ns.ItemSpecUnknown() and (" " .. L.ITEMS_SPEC_UNKNOWN) or ""))
      scaleHint:SetText(L.ITEM_SCALE_HINT:format(spec.name))
      copyNote:SetText(L.ITEM_SCALE_COPY:format(spec.name))
      for _, stat in ipairs(ns.ItemWeighableStats(spec.class)) do
        local weight, default = spec.weights[stat] or 0, spec.defaults[stat] or 0
        local changed = math.abs(weight - default) >= 0.0005
        if weight <= 0 and not changed then zeros = zeros + 1 end
        if weight > 0 or changed or showAll then
          table.insert(lists[PER[stat] and 2 or 1], { stat = stat, weight = weight, default = default, changed = changed })
        end
      end
    else
      status:SetText("")
      scaleHint:SetText("")
      copyNote:SetText("")
    end
    local deepest = 0
    for c, list in ipairs(lists) do
      table.sort(list, function(a, b)
        if a.weight ~= b.weight then return a.weight > b.weight end
        return (order[a.stat] or 99) < (order[b.stat] or 99)
      end)
      for i, row in ipairs(columns[c].rows) do
        local entry = list[i]
        row.stat = entry and entry.stat
        if entry then
          row.weight, row.default, row.changed = entry.weight, entry.default, entry.changed
          row.name:SetText(L["STAT_" .. entry.stat:upper()] or entry.stat)
          row.name:SetTextColor(unpack(entry.changed and C.text or C.dim))
          row.value:SetText(Weight(entry.weight))
          row.value:SetTextColor(unpack(entry.changed and C.accent or entry.weight > 0 and C.text or C.dim))
          row.mark:SetShown(entry.changed)
          row.box.look:SetColor(unpack(C.none))
          row:Show()
        else
          row:Hide()
        end
      end
      columns[c].header:SetShown(#list > 0)
      deepest = math.max(deepest, math.min(#list, MAX_ROWS))
    end
    resetLink:SetShown(spec and spec.custom or false)

    local tableEnd = -4 - deepest * WEIGHT_ROW
    more:ClearAllPoints()
    more:SetPoint("TOPLEFT", columns[1].header, "BOTTOMLEFT", 0, tableEnd - 6)
    more.text:SetText(showAll and L.ITEM_WEIGHTS_LESS or L.ITEM_WEIGHTS_MORE:format(zeros))
    more:SetShown(zeros > 0)
    footer:ClearAllPoints()
    if zeros > 0 then
      footer:SetPoint("TOPLEFT", more, "BOTTOMLEFT", 0, -10)
    else
      footer:SetPoint("TOPLEFT", columns[1].header, "BOTTOMLEFT", 0, tableEnd - 12)
    end
    ShowExample()
    PlaceScale()
  end

  -- After a change: the table and the scale to copy show it at once.
  AfterChange = function()
    RefreshWeights()
    FillExport()
  end
  refreshers[#refreshers + 1] = RefreshWeights
end

-- Help tab --------------------------------------------------------------------------
-- How to tell us about a problem: guide.me's page
-- on CurseForge to copy, what to write, a line with the version and the guide's step to paste
-- (in English, for us to read whatever your language), and the file for when we ask for more.

ns.REPORT_URL = "https://www.curseforge.com/wow/addons/guide-me"

-- "guide.me 0.20.0, WoW 1.60.1 (70888), ptBR, Gnome WARLOCK 23, map 1437,
-- guide alliance-wetlands-1, stop 12/40, step 37 turnin 98221".
function ns.ReportLine()
  local client = Api.GetClientInfo()
  local player = Api.GetPlayerInfo()
  local parts = {
    "guide.me " .. (Api.GetAddOnField(ADDON_NAME, "Version") or "?"),
    ("WoW %s (%s)"):format(tostring(client.version or "?"), tostring(client.build or "?")),
    tostring(client.locale or "?"),
    ("%s %s %s"):format(tostring(player.race or "?"), tostring(player.class or "?"), tostring(player.level or "?")),
    "map " .. tostring(Api.GetPlayerMapID() or "?"),
  }
  local state = ns.current or {}
  if state.guide then
    parts[#parts + 1] = "guide " .. tostring(state.guide.id)
    if state.stopIndex then parts[#parts + 1] = ("stop %d/%d"):format(state.stopIndex, #state.stops) end
    local step = state.step
    if step then
      local target = step.quest and (" " .. step.quest) or ""
      parts[#parts + 1] = ("step %d %s%s"):format(state.index, tostring(step.action or "?"), target)
    end
    if state.manual then parts[#parts + 1] = "picked by hand" end
    if state.travel then parts[#parts + 1] = "travel" end
  else
    parts[#parts + 1] = "no guide"
  end
  return table.concat(parts, ", ")
end

do
  local page = pages.help
  local last = PageTitle(page, L.TAB_HELP, L.HELP_SUBTITLE)
  -- the four steps, numbered down the marks' column, the lines to copy under their words
  last = SectionTitle(page, last, L.SECTION_REPORT)
  last = Step(page, last, L.HELP_REPORT_PAGE, 10)
  last = CopyBox(page, last, function() return ns.REPORT_URL end)
  last = Step(page, last, L.HELP_REPORT_TELL, 16)
  last = Step(page, last, L.HELP_REPORT_INFO, 16)
  last = CopyBox(page, last, ns.ReportLine)
  last = Step(page, last, L.HELP_REPORT_ERROR, 16)
  last = SectionTitle(page, last, L.SECTION_MORE_DETAILS)
  last = Note(page, last, L.HELP_DEBUG_FILE)
  -- GPS (26/11/2026, a player's request): /gm way, the one command worth knowing (Where.lua)
  last = SectionTitle(page, last, L.SECTION_GPS)
  last = Note(page, last, L.HELP_GPS)

  -- About (its own tab until 14/11/2026): the logo beside the name and the version, and where
  -- the data comes from. The /gm commands are not listed: a player does it all with the
  -- buttons, and /gm help still lists them.
  last = SectionTitle(page, last, L.TAB_ABOUT)
  local version = Api.GetAddOnField(ADDON_NAME, "Version") or "?"
  local LOGO = 36
  local block = CreateFrame("Frame", nil, page)
  block:SetSize(CONTENT_WIDTH, LOGO)
  block.kind = "header"
  Below(block, page, last, 12)
  local mark = block:CreateTexture(nil, "ARTWORK")
  mark:SetTexture(ns.MEDIA .. "icon")
  mark:SetSize(LOGO, LOGO)
  mark:SetPoint("TOPLEFT", 0, 0)
  local heading = Text(block, 15, C.text, nil, ns.DISPLAY_FONT)
  heading:SetPoint("TOPLEFT", mark, "TOPRIGHT", 12, -1)
  heading:SetText("guide.me")
  local line = Text(block, 12, C.dim)
  line:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -3)
  line:SetText(L.ABOUT_VERSION:format(version))
  last = SectionTitle(page, block, L.SECTION_DATA)
  Note(page, last, L.ABOUT_DATA)
end

-- Opening -------------------------------------------------------------------------

-- Never in combat (13/11/2026, pedido do usuário: a click by mistake on the gear or the minimap
-- button covered the screen in the middle of a fight): the game's red line says it opens after
-- combat, and the panel closes when a fight starts.
local function InCombat()
  if not Api.InCombatLockdown() then return false end
  if UIErrorsFrame and UIErrorsFrame.AddMessage then UIErrorsFrame:AddMessage(L.SETTINGS_IN_COMBAT, 1, 0.82, 0) end
  return true
end
local combat = CreateFrame("Frame")
combat:RegisterEvent("PLAYER_REGEN_DISABLED")
combat:SetScript("OnEvent", function() panel:Hide() end)

function ns.OpenSettings(tab, kind)
  if InCombat() then return end
  -- The Guides tab opens on the kind of guide you are following (or the one asked for).
  cardKind = kind or ns.current.guide and ns.current.guide.kind or "zone"
  tab = tab or ns.UISettings("settings").tab
  -- Tabs that moved (14/11/2026): a saved tab or a call from elsewhere goes where its options
  -- are now; a tab that no longer exists, to Guides.
  if tab == "professions" then tab, cardKind = "guides", "profession" end
  if tab == "about" then tab = "help" end
  if not tabs[tab] then tab = "guides" end
  ApplyPanelWidth(ns.UISettings("settings").width or WIDTH)
  panelGrip:SetShown(not ns.GetSetting("lockFrames"))
  scroll = nil -- start at the guide you follow
  for _, view in pairs(views) do SetScroll(view, 0) end -- and every page at its top
  panel:Show()
  SelectTab(tab or "guides")
end

function ns.ToggleSettings()
  if panel:IsShown() then
    panel:Hide()
  else
    ns.OpenSettings()
  end
end

ns.OnGuideUpdate(function()
  if panel:IsShown() and currentTab == "guides" then RefreshGuides() end
end)

-- Closed in the middle of dragging a size: the arrow goes back behind in a moment.
panel:HookScript("OnHide", function()
  if ns.ReleaseArrowPreview then ns.ReleaseArrowPreview() end
end)

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function()
  ns.RestorePosition(panel, "settings", "CENTER", "CENTER", 0, 40)
end)

-- What GearPanel.lua (the Gear tab, loaded after this file) builds its page with: the same
-- pieces as the other tabs. (A table, not locals: this file is near Lua's 200 locals.)
ns.SettingsKit = {
  panel = panel, pages = pages, refreshers = refreshers, sizers = sizers,
  PageTitle = PageTitle, SectionTitle = SectionTitle, SectionLink = SectionLink, Note = Note,
  Switch = Switch, Below = Below, TextHeight = TextHeight,
  CONTENT_WIDTH = CONTENT_WIDTH, MARK_X = MARK_X, LABEL_X = LABEL_X, ROW_RIGHT = ROW_RIGHT,
  HOVER = HOVER, ROW_SELECTED = ROW_SELECTED, DIVIDER = DIVIDER,
  IsShown = function(key) return panel:IsShown() and currentTab == key end,
}
