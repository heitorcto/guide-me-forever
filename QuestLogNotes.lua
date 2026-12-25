-- guide.me: in the game's quest log (the world map's list, with its search and "Quests: 17/40"),
-- what the guide says of each quest (22/11/2026, the user, with a full log: "você não entregou
-- isso aqui até agora, desiste, não vai nos próximos passos do guia... não de forma automática,
-- mas só um meio de informar o cara"). The verdicts are QuestCare.lua's (ns.QuestLogVerdict),
-- from the step you are on.
--   a line under each quest (setting questLogNotes): red when it can go ("Not in the guide's next
--     steps (left in Badlands, part 2): it can go"), orange when it is ready but the guide doesn't
--     go back there, dim when the guide still uses it ("In the guide: Stranglethorn, part 6"). A
--     quest that can go has "Abandon" at the end of its line: the game's own "Abandon X?" box,
--     nothing without your yes.
--   guide.me's lines in the tooltip of each quest of the list, line or no line.
--   a button beside the search: how many can go (its tooltip lists them); a click shows or hides
--     the lines.
-- The list is the game's (QuestLogQuests_Update builds it again and again: each quest a button of
-- QuestScrollFrame.titleFramePool, its objectives under it, all stacked by Contents:Layout()). Our
-- line goes under the quest's last objective; the button is made that much taller and the list
-- stacked again. The game sets every button's height again at each update, and then our hook runs.

local _, ns = ...
local L, Api = ns.L, ns.Api

local LINE_SIZE = 11
local MARK_SIZE = 10
local MARK_GAP = 4 -- between the mark and the text
local LINK_GAP = 8 -- between the text and "Abandon"
local BUTTON_SIZE = 20
local BUTTON_GAP = 3
local TIP_QUESTS = 8 -- quests named in the button's tooltip

local hooked = false
local notes = setmetatable({}, { __mode = "k" }) -- [quest button] = our line
local added = setmetatable({}, { __mode = "k" }) -- [quest button] = height we added to it
local entered = setmetatable({}, { __mode = "k" }) -- quest buttons whose tooltip we add to
local toolbar
local searchBase, searchSet -- the search box's width as the game sets it, and as we set it
local lastCount, lastGo = 0, 0 -- for /gm debug

local function Enabled() return ns.GetSetting("questLogNotes") end

local function Ignored(frame)
  -- (the gamepad's navigation skips it: only the game's own parts of the list are stops)
  local ignore = _G.SmartNavigation_MarkFrameIgnored
  if ignore then pcall(ignore, frame) end
end

local function ColorOf(verdict)
  local C = ns.COLORS
  if verdict.go and not verdict.ready then return C.mob end
  if verdict.ready then return C.warning end
  return C.dim
end

local function MarkOf(verdict)
  if verdict.ready then return "query" end
  if verdict.go then return "bang" end
  return "objective"
end

-- The tooltip ------------------------------------------------------------------------------

local function TipLines(tooltip, verdict)
  local C = ns.COLORS
  tooltip:AddLine(" ")
  tooltip:AddLine("GuideMe", C.accent[1], C.accent[2], C.accent[3])
  local color = ColorOf(verdict)
  tooltip:AddLine(verdict.text, color[1], color[2], color[3], true)
  local more
  if verdict.kind == "failed" then
    more = L.QLOG_TIP_FAILED
  elseif verdict.kind == "readyHere" then
    more = L.QLOG_TIP_READY_HERE
  elseif verdict.ready then
    more = L.QLOG_TIP_READY
  elseif verdict.go then
    more = L.QLOG_TIP_GO
  else
    more = L.QLOG_TIP_KEPT
  end
  tooltip:AddLine(more, C.dim[1], C.dim[2], C.dim[3], true)
end

local function HookTooltip(button)
  if entered[button] or not button.HookScript then return end
  entered[button] = true
  button:HookScript("OnEnter", function(self)
    local verdict = self.questID and ns.QuestLogVerdict(self.questID, self.info, ns.current)
    if not verdict then return end
    TipLines(GameTooltip, verdict)
    GameTooltip:Show()
  end)
end

-- The line under a quest ---------------------------------------------------------------------

local function NewNote(button)
  local C = ns.COLORS
  local note = CreateFrame("Frame", nil, button)
  Ignored(note)
  note:EnableMouse(false) -- (the quest's own button keeps the clicks and the tooltip)
  note.mark = note:CreateTexture(nil, "OVERLAY")
  note.mark:SetSize(MARK_SIZE, MARK_SIZE)
  note.mark:SetPoint("TOPLEFT", 0, -1)
  note.text = ns.Text(note, LINE_SIZE, C.dim)
  note.text:SetPoint("TOPLEFT", MARK_SIZE + MARK_GAP, 0)
  note.text:SetSpacing(1)
  local link = CreateFrame("Button", nil, note)
  Ignored(link)
  link.text = ns.Text(link, LINE_SIZE, C.accent)
  link.text:SetPoint("TOPRIGHT", 0, 0)
  link.text:SetJustifyH("RIGHT")
  link.text:SetText(L.QLOG_ABANDON)
  link:SetPoint("TOPRIGHT", 0, 0)
  ns.LinkStyle(link, link.text)
  link:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(L.QLOG_ABANDON, 1, 1, 1)
    GameTooltip:AddLine(L.QLOG_ABANDON_TIP, C.dim[1], C.dim[2], C.dim[3], true)
    GameTooltip:Show()
  end)
  link:HookScript("OnLeave", function() GameTooltip:Hide() end)
  link:SetScript("OnClick", function(self)
    GameTooltip:Hide()
    if self.quest then Api.AskAbandonQuest(self.quest) end
  end)
  note.link = link
  notes[button] = note
  return note
end

-- How far below the button's top its quest's text ends: the title and the objective lines (the
-- game's objectiveFramePool, anchored under the title), as they are on screen. Nil when the game
-- hasn't placed them.
local function ContentDepth(scroll, button)
  local top = button:GetTop()
  if not top then return nil end
  local lowest = button.Text and button.Text:GetBottom()
  local pool = scroll.objectiveFramePool
  if pool and pool.EnumerateActive then
    for line in pool:EnumerateActive() do
      local bottom = line.questID == button.questID and line:IsShown() and line:GetBottom()
      if bottom and (not lowest or bottom < lowest) then lowest = bottom end
    end
  end
  return lowest and top - lowest or nil
end

-- Puts the line under the button's last objective: the height it adds (0 when none). base: the
-- button's height as the game made it.
local function PlaceNote(scroll, button, verdict, base)
  local note = notes[button]
  if not (verdict and Enabled()) then
    if note then note:Hide() end
    return 0
  end
  note = note or NewNote(button)
  local width = button:GetWidth() or 0
  local textLeft = 35
  local left, buttonLeft = button.Text and button.Text:GetLeft(), button:GetLeft()
  if left and buttonLeft then textLeft = math.max(0, left - buttonLeft) end
  local noteWidth = math.max(60, width - textLeft - 6)
  -- (under what is there: the game's height leaves 6 below its last line; a title that wraps
  -- more than the game counted still pushes the line down)
  local depth = ContentDepth(scroll, button)
  local at = math.max(base - 4, depth and depth + 3 or 0)
  note:ClearAllPoints()
  note:SetPoint("TOPLEFT", button, "TOPLEFT", textLeft, -at)
  note:SetWidth(noteWidth)
  note.mark:SetTexture(ns.MEDIA .. MarkOf(verdict))
  local color = ColorOf(verdict)
  note.mark:SetVertexColor(color[1], color[2], color[3], 1)
  note.text:SetTextColor(color[1], color[2], color[3], 1)
  local textWidth = noteWidth - MARK_SIZE - MARK_GAP
  if verdict.go then
    note.link.quest = button.questID
    note.link:SetSize((note.link.text:GetStringWidth() or 50) + ns.LINK_PAD, LINE_SIZE + 4)
    note.link:Show()
    textWidth = textWidth - note.link:GetWidth() - LINK_GAP
  else
    note.link.quest = nil
    note.link:Hide()
  end
  note.text:SetWidth(math.max(40, textWidth))
  note.text:SetText(verdict.text)
  local height = math.max(note.text:GetStringHeight() or LINE_SIZE, MARK_SIZE + 2)
  note:SetHeight(height)
  note:Show()
  return at + height + 6 - base
end

-- The button beside the search ------------------------------------------------------------------

local function Counts()
  local total, go, list = 0, 0, {}
  for _, entry in ipairs(ns.QuestLogVerdicts(ns.current)) do
    total = total + 1
    if entry.verdict.go then
      go = go + 1
      list[#list + 1] = entry
    end
  end
  return total, go, list
end

local function ToolbarTooltip(self)
  local C = ns.COLORS
  local total, go, list = Counts()
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  GameTooltip:SetText(L.QLOG_BUTTON_TITLE, C.accent[1], C.accent[2], C.accent[3])
  if go > 0 then
    GameTooltip:AddLine(L.QLOG_BUTTON_COUNT:format(go, total), C.text[1], C.text[2], C.text[3], true)
    for i = 1, math.min(#list, TIP_QUESTS) do
      local entry = list[i]
      local color = ColorOf(entry.verdict)
      GameTooltip:AddLine("  " .. entry.title, color[1], color[2], color[3])
    end
    if #list > TIP_QUESTS then
      GameTooltip:AddLine("  " .. (L.LEFTOVER_MORE:format(#list - TIP_QUESTS):gsub("^%s+", "")), C.dim[1], C.dim[2], C.dim[3])
    end
  else
    GameTooltip:AddLine(L.QLOG_BUTTON_NONE, C.text[1], C.text[2], C.text[3], true)
  end
  GameTooltip:AddLine(Enabled() and L.QLOG_BUTTON_HIDE or L.QLOG_BUTTON_SHOW, C.dim[1], C.dim[2], C.dim[3], true)
  GameTooltip:Show()
end

local function MakeToolbar(scroll)
  local C = ns.COLORS
  local button = CreateFrame("Button", nil, scroll)
  Ignored(button)
  button:SetSize(BUTTON_SIZE, BUTTON_SIZE)
  button.background = ns.RoundedRect(button, 4, C.header)
  button.icon = button:CreateTexture(nil, "ARTWORK")
  button.icon:SetTexture(ns.MEDIA .. "icon")
  button.icon:SetSize(BUTTON_SIZE - 4, BUTTON_SIZE - 4)
  button.icon:SetPoint("CENTER", 0, 0)
  -- (how many can go: a red disc on the corner)
  button.badge = CreateFrame("Frame", nil, button)
  button.badge:SetSize(14, 12)
  button.badge:SetPoint("CENTER", button, "TOPRIGHT", -2, -2)
  button.badge.background = ns.RoundedRect(button.badge, 6, C.danger)
  button.badge.text = ns.Text(button.badge, 9, C.text, nil, ns.DISPLAY_FONT)
  button.badge.text:SetPoint("CENTER", 0, 0)
  button.badge.text:SetJustifyH("CENTER")
  button.badge.text:SetJustifyV("MIDDLE")
  button:SetScript("OnEnter", function(self)
    self.background:SetColor(unpack(C.card))
    ToolbarTooltip(self)
  end)
  button:SetScript("OnLeave", function(self)
    self.background:SetColor(unpack(Enabled() and C.card or C.header))
    GameTooltip:Hide()
  end)
  button:SetScript("OnClick", function(self)
    ns.SetSetting("questLogNotes", not Enabled())
    if self:IsMouseOver() then ToolbarTooltip(self) end
  end)
  return button
end

-- Beside the search box: the box made narrower by the button's width, the count ("Quests: 17/40")
-- after the button. The game sets the box's width again at each update (QuestLogQuests_ShowQuestCount).
local function PlaceToolbar(scroll, fresh)
  local search = scroll.SearchBox
  if not search then return end
  toolbar = toolbar or MakeToolbar(scroll)
  local width = search:GetWidth() or 0
  if fresh or not searchBase then
    -- (a box the game didn't touch keeps the width we gave it: the base stays the one before)
    if not (searchSet and math.abs(width - searchSet) < 0.5 and searchBase) then searchBase = width end
  end
  searchSet = math.max(80, searchBase - BUTTON_SIZE - BUTTON_GAP)
  if math.abs(width - searchSet) >= 0.5 then search:SetWidth(searchSet) end
  toolbar:ClearAllPoints()
  toolbar:SetPoint("LEFT", search, "RIGHT", BUTTON_GAP, 0)
  toolbar:SetFrameLevel(search:GetFrameLevel() + 2)
  local count = _G.QuestLogCount
  if count and count.IsShown and count:IsShown() then
    count:ClearAllPoints()
    count:SetPoint("TOPLEFT", toolbar, "TOPRIGHT", BUTTON_GAP, 0)
  end
  toolbar:Show()
end

local function UpdateToolbar()
  if not toolbar then return end
  local C = ns.COLORS
  local total, go = Counts()
  lastCount, lastGo = total, go
  toolbar.badge:SetShown(go > 0)
  toolbar.badge.text:SetText(go > 9 and "9+" or tostring(go))
  toolbar.background:SetColor(unpack(Enabled() and C.card or C.header))
  toolbar.icon:SetAlpha(Enabled() and 1 or 0.6)
end

-- Every quest of the list ---------------------------------------------------------------------

-- fresh: right after the game built the list again (its heights are its own again).
local function Decorate(fresh)
  local scroll, pool = Api.GetQuestLogList()
  if not (scroll and pool) then return end
  if not (ns.current and ns.QuestLogVerdict) then return end
  local ok, err = pcall(function()
    PlaceToolbar(scroll, fresh)
    local changed = false
    for button in pool:EnumerateActive() do
      HookTooltip(button)
      local before = added[button] or 0
      if fresh then before = 0 end
      local height = button:GetHeight() or 0
      local base = height - before
      local verdict = button.questID and ns.QuestLogVerdict(button.questID, button.info, ns.current)
      local extra = PlaceNote(scroll, button, verdict, base)
      added[button] = extra
      if math.abs(base + extra - height) >= 0.5 then
        button:SetHeight(base + extra)
        changed = true
      end
    end
    if changed and scroll.Contents and scroll.Contents.Layout then scroll.Contents:Layout() end
    UpdateToolbar()
  end)
  if not ok and ns.NoteError then ns.NoteError("QuestLogNotes", err) end
end

local function Visible()
  local scroll = Api.GetQuestLogList()
  return scroll and scroll.IsVisible and scroll:IsVisible()
end

local function Hook()
  if hooked then return end
  hooked = Api.HookQuestLogUpdate(function() Decorate(true) end)
  if hooked and Visible() then Decorate(false) end
end

Hook()
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function()
  Hook()
  if hooked then events:UnregisterAllEvents() end
end)

-- The guide moved on (a step done, another guide) or the setting changed: the lines again, when the
-- list is on screen.
ns.OnGuideUpdate(function()
  if hooked and Visible() then Decorate(false) end
end)
ns.OnSettingChanged(function(key)
  if key == "questLogNotes" and hooked then Decorate(false) end
end)

function ns.QuestLogNotesDebugInfo()
  local scroll, pool = Api.GetQuestLogList()
  local shown = 0
  if pool then
    for button in pool:EnumerateActive() do
      if notes[button] and notes[button]:IsShown() then shown = shown + 1 end
    end
  end
  return {
    hooked = hooked, list = scroll ~= nil, pool = pool ~= nil, toolbar = toolbar ~= nil,
    enabled = Enabled() and true or false, lines = shown, quests = lastCount, canGo = lastGo,
  }
end
