-- GuideMe: the step list (it left with the 2.0 look and came back by popular demand). Every
-- step of the guide you follow, numbered as in the guide window: what is done with a green tick,
-- where you are on the silver strip, what is left out in a darker grey (the tooltip says for what). A click goes
-- to the step, a right click opens its menu (StepMenu.lua), and the box on top searches by
-- quest, NPC or place. Opened by the list button on the title bar or /gm list.

local _, ns = ...
local Api, L = ns.Api, ns.L
local C, MEDIA, Text = ns.COLORS, ns.MEDIA, ns.Text

local WIDTH = 360
local PAD = 14
local HEADER = 30
local ROWS, ROW = 14, 26
local LIST_TOP = HEADER + 70 -- the guide's name with its bar, and the search box
local FOOTER = 30
local NUMBER = 30 -- the numbers' column
local BAR = 4
local QUEST_CODE = "|cffffd100"
local BESIDE = 52 -- from the guide window, past the buttons beside it

local list = CreateFrame("Frame", "GuideMeStepList", UIParent)
list:SetSize(WIDTH, LIST_TOP + ROWS * ROW + FOOTER)
list:SetFrameStrata("MEDIUM")
list:Hide()
ns.MakeDraggable(list, "stepList")
ns.EdgedRect(list, 8, C.window)
ns.TopBand(list, HEADER - 2, 8, C.header, 1)
ns.CloseOnEscape("GuideMeStepList")

local title = Text(list, 12, C.text, nil, ns.DISPLAY_FONT)
title:SetPoint("TOPLEFT", PAD, -8)
title:SetText(L.LIST_TITLE)
local closeButton = ns.IconButton(list, 18, "close", function() list:Hide() end)
closeButton:SetPoint("TOPRIGHT", -8, -6)

-- The guide's name, how much of it is done, and a thin bar.
local count = Text(list, 11, C.dim)
count:SetJustifyH("RIGHT")
count:SetPoint("TOPRIGHT", -PAD, -HEADER - 8)
local guideName = Text(list, 11, C.text)
guideName:SetWordWrap(false)
guideName:SetPoint("TOPLEFT", PAD, -HEADER - 8)
guideName:SetPoint("RIGHT", count, "LEFT", -10, 0)
local track = list:CreateTexture(nil, "ARTWORK")
track:SetColorTexture(unpack(C.track))
track:SetHeight(3)
track:SetPoint("TOPLEFT", PAD, -HEADER - 26)
track:SetPoint("TOPRIGHT", -PAD, -HEADER - 26)
local fill = list:CreateTexture(nil, "OVERLAY")
fill:SetColorTexture(unpack(C.done))
fill:SetHeight(3)
fill:SetPoint("TOPLEFT", track, "TOPLEFT")

-- The search box.
local EDGE, EDGE_FOCUS = { 1, 1, 1, 0.15 }, { C.accent[1], C.accent[2], C.accent[3], 0.6 }
local box = CreateFrame("Frame", nil, list)
box:SetSize(WIDTH - 2 * PAD, 26)
box:SetPoint("TOPLEFT", PAD, -HEADER - 37)
local boxEdge = ns.RoundedRect(box, 4, EDGE, "BACKGROUND", 0, -8)
ns.RoundedRect(box, 3, C.header, "BACKGROUND", 1, -7)
local lens = box:CreateTexture(nil, "ARTWORK")
lens:SetTexture(MEDIA .. "search")
lens:SetSize(12, 12)
lens:SetPoint("LEFT", 8, 0)
lens:SetVertexColor(unpack(C.dim))
local hint = Text(box, 11, C.muted)
hint:SetJustifyV("MIDDLE")
hint:SetPoint("LEFT", 27, 0)
hint:SetText(L.LIST_SEARCH)
local edit = CreateFrame("EditBox", nil, box)
edit:SetAutoFocus(false)
ns.SetFont(edit, ns.FONT, 11, "")
edit:SetTextColor(unpack(C.text))
edit:SetMaxLetters(60)
edit:SetPoint("TOPLEFT", 27, 0)
edit:SetPoint("BOTTOMRIGHT", -26, 0)
local clear = ns.IconButton(box, 18, "close", function()
  edit:SetText("")
  edit:ClearFocus()
end)
clear:SetPoint("RIGHT", -4, 0)
clear:Hide()

-- The rows, the empty text, the scroll bar and the footer.
local area = CreateFrame("Frame", nil, list)
area:SetPoint("TOPLEFT", 1, -LIST_TOP)
area:SetSize(WIDTH - 2, ROWS * ROW)
local areaRule = list:CreateTexture(nil, "BORDER")
areaRule:SetColorTexture(unpack(C.line))
areaRule:SetHeight(1)
areaRule:SetPoint("BOTTOMLEFT", area, "TOPLEFT")
areaRule:SetPoint("BOTTOMRIGHT", area, "TOPRIGHT")
local empty = Text(area, 12, C.dim)
empty:SetPoint("TOPLEFT", PAD, -14)
empty:SetWidth(WIDTH - 2 * PAD)

local footRule = list:CreateTexture(nil, "BORDER")
footRule:SetColorTexture(unpack(C.line))
footRule:SetHeight(1)
footRule:SetPoint("TOPLEFT", area, "BOTTOMLEFT")
footRule:SetPoint("TOPRIGHT", area, "BOTTOMRIGHT")
local footer = CreateFrame("Button", nil, list)
footer:SetHeight(18)
footer:SetPoint("BOTTOMLEFT", PAD, 6)
footer.text = Text(footer, 11, C.accent)
footer.text:SetJustifyV("MIDDLE")
footer.text:SetPoint("LEFT")
ns.LinkStyle(footer, footer.text)

local bar = CreateFrame("Frame", nil, area)
bar:SetWidth(BAR)
bar:SetPoint("TOPRIGHT", -4, -4)
bar:SetPoint("BOTTOMRIGHT", -4, 4)
bar:SetFrameLevel(area:GetFrameLevel() + 10)
ns.RoundedRect(bar, BAR / 2, C.line)
local thumb = CreateFrame("Frame", nil, bar)
thumb:SetWidth(BAR)
thumb:SetHitRectInsets(-6, -4, 0, 0)
thumb:EnableMouse(true)
ns.RoundedRect(thumb, BAR / 2, { C.dim[1], C.dim[2], C.dim[3], 0.5 })

local rows = {}
local entries = {} -- the lines listed: { stop = n, index = a step's (nil: a stop's title), first }
local numbers = {} -- [stop] = its number as the window shows it
local offset, query = 0, ""

-- A step the guide hasn't got to yet (it opens as you go), not one left out.
local AHEAD = { opensLater = true, notOnQuest = true, waiting = true }
local function IsAhead(state, i)
  return state.status[i] == ns.SKIPPED and state.reason and AHEAD[state.reason[i]] or false
end

local function Fold(text)
  return ns.FoldForSearch and ns.FoldForSearch(text) or text:lower()
end

local function Matches(guide, stop)
  local text = ns.StopTitle(guide, stop)
  for i = stop.first, stop.last do text = text .. " " .. ns.ShortStep(guide, guide.steps[i]) end
  return Fold(text):find(query, 1, true) ~= nil
end

-- The lines to list, and how many stops there are and are done.
local function Build()
  local state = ns.current
  local guide = state.guide
  entries, numbers = {}, {}
  if not (guide and state.status) then return 0, 0 end
  local total, done = 0, 0
  for n, stop in ipairs(state.stops or {}) do
    -- (as in the window: not the stops that only wait for a chain you missed)
    if not (state.hidden and state.hidden[n]) or n == state.stopIndex then
      total = total + 1
      numbers[n] = total
      local anyDone, pending, ahead = false, false, false
      for i = stop.first, stop.last do
        if state.status[i] == ns.DONE then anyDone = true end
        if state.status[i] == ns.PENDING then pending = true end
        if IsAhead(state, i) then ahead = true end
      end
      local finished = anyDone and not pending and not ahead
      if finished then done = done + 1 end
      if query == "" or Matches(guide, stop) then
        local several = stop.last > stop.first
        if several then
          entries[#entries + 1] = { stop = n, first = true, finished = finished, pending = pending, ahead = ahead }
        end
        for i = stop.first, stop.last do
          entries[#entries + 1] = { stop = n, index = i, first = not several, indent = several }
        end
      end
    end
  end
  return total, done
end

local function MaxOffset() return math.max(0, #entries - ROWS) end

local function Draw()
  local state = ns.current
  local guide = state.guide
  offset = math.max(0, math.min(MaxOffset(), math.floor(offset + 0.5)))
  for r, row in ipairs(rows) do
    local entry = entries[offset + r]
    row.entry = entry
    row:SetShown(entry ~= nil)
    if entry then
      local here = entry.stop == state.stopIndex
      local step = entry.index and guide.steps[entry.index]
      local status = entry.index and state.status[entry.index]
        or entry.finished and ns.DONE or entry.pending and ns.PENDING or ns.SKIPPED
      local ahead
      if entry.index then ahead = IsAhead(state, entry.index) else ahead = entry.ahead end
      row.strip:SetShown(here)
      row.edge:SetShown(here)
      row.rule:SetShown(entry.first and r > 1)
      row.number:SetText(entry.first and numbers[entry.stop] or "")
      row.number:SetTextColor(unpack(here and C.text or C.muted))
      local left = NUMBER + 18 + (entry.indent and 4 or 0)
      local mark = status == ns.DONE and "check" or step and (ns.StepMark(guide, step) or "objective")
      row.icon:SetShown(mark and true or false)
      if mark then
        row.icon:SetTexture(MEDIA .. mark)
        row.icon:ClearAllPoints()
        row.icon:SetPoint("CENTER", row, "LEFT", left, 0)
        row.icon:SetVertexColor(unpack(status == ns.DONE and C.done
          or status == ns.PENDING and (ns.ACTION_COLOR[step.action] or C.accent) or ahead and C.dim or C.muted))
        left = left + 13
      else
        left = left - 6
      end
      local colored = status == ns.PENDING
      row.text:SetText(step and ns.ShortStep(guide, step, colored and QUEST_CODE or nil)
        or ns.StopTitle(guide, state.stops[entry.stop]))
      row.text:SetTextColor(unpack(colored and C.text or status ~= ns.DONE and ahead and C.dim or C.muted))
      row.text:ClearAllPoints()
      row.text:SetPoint("LEFT", left, 0)
      row.text:SetPoint("RIGHT", -PAD, 0)
    end
  end
  local range = MaxOffset()
  bar:SetShown(range > 0)
  if range > 0 then
    local height = ROWS * ROW - 8
    local size = math.max(24, height * ROWS / #entries)
    thumb:SetHeight(size)
    thumb:ClearAllPoints()
    thumb:SetPoint("TOPLEFT", 0, -(height - size) * offset / range)
  end
end

-- Scrolls so the stop you are at shows (`center`: a few lines from the top, even if it shows).
local function ShowCurrent(center)
  local n = ns.current.stopIndex or ns.current.firstPendingStop
  local first, last
  for i, entry in ipairs(entries) do
    if entry.stop == n then
      first = first or i
      last = i
    end
  end
  if first and (center or first <= offset or last > offset + ROWS) then offset = first - 4 end
end

local shownGuide, shownStop
local function Update(center)
  local state = ns.current
  local guide = state.guide
  local total, done = Build()
  guideName:SetText(guide and ns.GuideTitle(guide) or ns.ZoneName(state.mapID))
  count:SetText(guide and L.LIST_DONE:format(done, total) or "")
  local share = total > 0 and done / total or 0
  fill:SetShown(share > 0)
  fill:SetWidth(math.max(1, (WIDTH - 2 * PAD) * share))
  empty:SetText(not guide and L.GUIDE_NONE_FOR_ZONE:format(ns.ZoneName(state.mapID))
    or #entries == 0 and query ~= "" and L.LIST_SEARCH_NONE or "")
  -- (a finished guide has no current step to go to: 10/12/2026, the user clicked and nothing happened)
  footer:SetShown(guide ~= nil and (state.manual or state.step ~= nil))
  footer.text:SetText(state.manual and L.UI_GO_TO_OPEN or L.LIST_CURRENT)
  footer:SetWidth(math.max(40, (footer.text:GetStringWidth() or 0) + ns.LINK_PAD))
  local id = guide and guide.id
  if id ~= shownGuide then center = true end
  -- (another stop of the guide: the list follows it; otherwise it stays where you scrolled it)
  if query == "" and (center or state.stopIndex ~= shownStop) then ShowCurrent(center) end
  shownGuide, shownStop = id, state.stopIndex
  Draw()
end

local function RowTip(row)
  local entry, state = row.entry, ns.current
  local guide = state.guide
  if not (entry and guide) then return end
  GameTooltip:SetOwner(row, "ANCHOR_LEFT")
  local stop = state.stops[entry.stop]
  GameTooltip:AddLine(ns.StopTitle(guide, stop), C.text[1], C.text[2], C.text[3], true)
  for i = entry.index or stop.first, entry.index or stop.last do
    local step = guide.steps[i]
    GameTooltip:AddLine(ns.ShortStep(guide, step, QUEST_CODE), C.text[1], C.text[2], C.text[3], true)
    local why = ns.StatusText(guide, step, state.status[i], state.reason and state.reason[i])
    if why then GameTooltip:AddLine(why, C.dim[1], C.dim[2], C.dim[3], true) end
  end
  GameTooltip:AddLine(L.LIST_TIP, C.dim[1], C.dim[2], C.dim[3], true)
  GameTooltip:Show()
end

for r = 1, ROWS do
  local row = CreateFrame("Button", nil, area)
  row:SetSize(WIDTH - 2, ROW)
  row:SetPoint("TOPLEFT", 0, -(r - 1) * ROW)
  row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  row.strip = row:CreateTexture(nil, "BACKGROUND")
  row.strip:SetAllPoints()
  row.strip:SetColorTexture(unpack(C.current))
  row.hover = row:CreateTexture(nil, "BACKGROUND", nil, 1)
  row.hover:SetAllPoints()
  row.hover:SetColorTexture(unpack(C.hover))
  row.hover:Hide()
  row.edge = row:CreateTexture(nil, "ARTWORK")
  row.edge:SetColorTexture(unpack(C.accent))
  row.edge:SetWidth(2)
  row.edge:SetPoint("TOPLEFT", 3, 0)
  row.edge:SetPoint("BOTTOMLEFT", 3, 0)
  row.rule = row:CreateTexture(nil, "BORDER")
  row.rule:SetColorTexture(unpack(C.line))
  row.rule:SetHeight(1)
  row.rule:SetPoint("TOPLEFT")
  row.rule:SetPoint("TOPRIGHT")
  row.number = Text(row, 11, C.muted)
  row.number:SetJustifyH("RIGHT")
  row.number:SetJustifyV("MIDDLE")
  row.number:SetWidth(NUMBER)
  row.number:SetPoint("LEFT", 4, 0)
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetSize(12, 12)
  row.text = Text(row, 12, C.text)
  row.text:SetJustifyV("MIDDLE")
  row.text:SetWordWrap(false)
  row:SetScript("OnEnter", function(self)
    self.hover:Show()
    RowTip(self)
  end)
  row:SetScript("OnLeave", function(self)
    self.hover:Hide()
    GameTooltip:Hide()
  end)
  row:SetScript("OnClick", function(self, button)
    local entry = self.entry
    if not entry then return end
    edit:ClearFocus()
    GameTooltip:Hide()
    if button == "RightButton" then
      local stop = ns.current.stops[entry.stop]
      ns.OpenStepMenu(ns.current.guide, entry.index or stop.first)
    elseif entry.index then
      ns.GoToStep(entry.index)
    else
      ns.GoToStop(entry.stop)
    end
  end)
  -- (the list is dragged by its title bar and edges, not by its rows)
  rows[r] = row
end
list.rows, list.edit, list.footer = rows, edit, footer -- (for the tests)

list:EnableMouseWheel(true)
list:SetScript("OnMouseWheel", function(_, delta)
  offset = offset - delta * 3
  Draw()
  GameTooltip:Hide()
end)

thumb:SetScript("OnMouseDown", function(self, button)
  if button ~= "LeftButton" then return end
  local _, startY = Api.GetCursorPosition()
  local startOffset = offset
  self:SetScript("OnUpdate", function(me)
    local _, y = Api.GetCursorPosition()
    local travel = (bar:GetHeight() or 0) - (me:GetHeight() or 0)
    if travel <= 0 then return end
    offset = startOffset + (startY - y) / me:GetEffectiveScale() / travel * MaxOffset()
    Draw()
  end)
end)
local function StopDrag(self) self:SetScript("OnUpdate", nil) end
thumb:SetScript("OnMouseUp", StopDrag)
thumb:SetScript("OnHide", StopDrag)

footer:SetScript("OnClick", function()
  edit:SetText("")
  edit:ClearFocus()
  if ns.current.manual then ns.ResetCursor() end
  Update(true)
end)

edit:SetScript("OnEditFocusGained", function() boxEdge:SetColor(unpack(EDGE_FOCUS)) end)
edit:SetScript("OnEditFocusLost", function() boxEdge:SetColor(unpack(EDGE)) end)
edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
edit:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
edit:SetScript("OnTextChanged", function(self)
  local text = self:GetText() or ""
  hint:SetShown(text == "")
  clear:SetShown(text ~= "")
  query = Fold(text:match("^%s*(.-)%s*$"))
  offset = 0
  if list:IsShown() then Update(query == "") end
end)

-- Where you left it; the first time, beside the guide window (on the side with room).
local function Place()
  local window = ns.GuideWindow
  local left, right, top = window:GetLeft(), window:GetRight(), window:GetTop()
  if ns.UISettings("stepList").point or not (window:IsShown() and left and top) then
    ns.RestorePosition(list, "stepList", "RIGHT", "RIGHT", -380, 80)
    return
  end
  list:ClearAllPoints()
  local x = left >= WIDTH + BESIDE and left - WIDTH - BESIDE or right + 8
  list:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, top)
end

function ns.ToggleStepList()
  if list:IsShown() then
    list:Hide()
    return
  end
  Place()
  list:Show()
  Update(true)
end

list:SetScript("OnHide", function()
  edit:SetText("")
  edit:ClearFocus()
end)

ns.OnGuideUpdate(function()
  if not list:IsShown() then return end
  if ns.IsAllHidden() then
    list:Hide()
  else
    Update()
  end
end)
