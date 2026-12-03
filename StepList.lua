-- guide.me: the step list. Every step of the zone's guide with its status
-- (done, still to do, skipped); click a step to go to it, scroll with the mouse wheel.

local _, ns = ...
local L = ns.L
local C, MEDIA, Text = ns.COLORS, ns.MEDIA, ns.Text

local WIDTH = 330
local PAD = 12
local ROWS = 18
local ROW_HEIGHT = 18
local HEADER_HEIGHT = 34
local FOOTER_HEIGHT = 26

local list = CreateFrame("Frame", "GuideMeStepList", UIParent)
list:SetSize(WIDTH, HEADER_HEIGHT + ROWS * ROW_HEIGHT + FOOTER_HEIGHT)
list:SetFrameStrata("MEDIUM")
list:Hide()
ns.MakeDraggable(list, "stepList")
ns.RoundedRect(list, 4, C.window)
ns.CloseOnEscape("GuideMeStepList")

local title = Text(list, 13, C.text, nil, ns.DISPLAY_FONT)
title:SetPoint("TOPLEFT", PAD, -11)
title:SetText(L.LIST_TITLE)

local closeButton = ns.FlatButton(list, 20, 20, "x", 12, function() list:Hide() end)
closeButton:SetPoint("TOPRIGHT", -8, -7)

local zoneText = Text(list, 11, C.dim)
zoneText:SetJustifyH("RIGHT")
zoneText:SetJustifyV("MIDDLE")
zoneText:SetWordWrap(false)
zoneText:SetWidth(170)
zoneText:SetPoint("RIGHT", closeButton, "LEFT", -6, 0)

local footer = Text(list, 10, C.dim)
footer:SetPoint("BOTTOMLEFT", PAD, 9)
footer:SetWidth(WIDTH - 2 * PAD)

local offset = 0
local rows = {}

local function MaxOffset()
  local guide = ns.current.guide
  return guide and math.max(0, #guide.steps - ROWS) or 0
end

local function Update()
  local state = ns.current
  local guide = state.guide
  zoneText:SetText(guide and ns.GuideTitle(guide) or ns.ZoneName(state.mapID))
  offset = math.max(0, math.min(offset, MaxOffset()))

  for r, row in ipairs(rows) do
    local index = offset + r
    local step = guide and guide.steps[index]
    if step then
      local status = state.status[index]
      local isCurrent = index == state.index
      row.index = index
      row.background:SetColor(unpack(isCurrent and C.card or C.none))
      if status == ns.DONE then
        -- Done: the whole row on green, like in the guide window.
        row.background:SetColor(unpack(C.doneStrip))
        row.icon:SetTexture(MEDIA .. "check")
        row.icon:SetVertexColor(unpack(C.done))
        row.text:SetTextColor(unpack(C.doneText))
      elseif status == ns.PENDING then
        row.icon:SetTexture(MEDIA .. ns.ACTION_MARK[step.action])
        row.icon:SetVertexColor(unpack(ns.ACTION_COLOR[step.action]))
        row.text:SetTextColor(unpack(isCurrent and C.quest or C.text))
      else
        row.icon:SetTexture(MEDIA .. "ring")
        row.icon:SetVertexColor(C.muted[1], C.muted[2], C.muted[3], 0.7)
        row.text:SetTextColor(unpack(C.muted))
      end
      -- Steps of the same stop go together: the stop's number on the first, the rest indented.
      local number = state.stopOf[index]
      local stop = number and state.stops[number]
      local first = not stop or stop.first == index
      local indent = first and 0 or 14
      row.icon:ClearAllPoints()
      row.icon:SetPoint("LEFT", 6 + indent, 0)
      row.text:ClearAllPoints()
      row.text:SetPoint("LEFT", 22 + indent, 0)
      row.text:SetWidth(WIDTH - 2 * PAD - 26 - indent)
      if first then
        row.text:SetText(("%d.  %s"):format(number or index, ns.ShortStep(guide, step)))
      else
        row.text:SetText(ns.ShortStep(guide, step))
      end
      row:Show()
    else
      row:Hide()
    end
  end

  if guide then
    footer:SetText(L.LIST_FOOTER:format(offset + 1, math.min(offset + ROWS, #guide.steps), #guide.steps, state.done))
  else
    footer:SetText(L.GUIDE_NONE_FOR_ZONE:format(ns.ZoneName(state.mapID)))
  end
end

for r = 1, ROWS do
  local row = CreateFrame("Button", nil, list)
  row:SetSize(WIDTH - 2 * PAD, ROW_HEIGHT)
  row:SetPoint("TOPLEFT", PAD, -HEADER_HEIGHT - (r - 1) * ROW_HEIGHT)
  row.background = ns.RoundedRect(row, 4, C.none)
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetSize(11, 11)
  row.icon:SetPoint("LEFT", 6, 0)
  row.text = Text(row, 11, C.text)
  row.text:SetJustifyV("MIDDLE")
  row.text:SetWordWrap(false)
  row.text:SetWidth(WIDTH - 2 * PAD - 26)
  row.text:SetPoint("LEFT", 22, 0)
  row:SetScript("OnEnter", function(self)
    if self.index ~= ns.current.index then self.background:SetColor(unpack(C.hover)) end
  end)
  row:SetScript("OnLeave", function() Update() end)
  row:SetScript("OnClick", function(self)
    if self.index then ns.GoToStep(self.index) end
  end)
  rows[r] = row
end

list:EnableMouseWheel(true)
list:SetScript("OnMouseWheel", function(_, delta)
  offset = offset - delta * 3
  Update()
end)

function ns.ToggleStepList()
  if list:IsShown() then
    list:Hide()
    return
  end
  -- Open with the current step a few rows from the top.
  offset = math.max(0, (ns.current.index or 1) - 4)
  list:Show()
  Update()
end

ns.OnGuideUpdate(function()
  if not list:IsShown() then return end
  if ns.IsAllHidden() then
    list:Hide()
  else
    Update()
  end
end)

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function()
  ns.RestorePosition(list, "stepList", "RIGHT", "RIGHT", -380, 80)
end)
