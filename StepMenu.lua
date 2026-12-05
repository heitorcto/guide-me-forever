-- GuideMe: the step's menu (05/12/2026, the user, with another guide's step menu: "pular steps
-- e outras opções devem ser possíveis por opção"). A right click on a step's line in the guide
-- window opens a small menu: skip this step, mark it done, skip or bring back the whole quest,
-- show the quest in the game's log. Each skip or mark is this character's
-- (charDB.stepMarks, Guide.lua) and can be undone from the same menu. Esc or a click
-- elsewhere closes it.

local _, ns = ...
local Api, L, C = ns.Api, ns.L, ns.COLORS

local WIDTH = 230
local ROW = 24
local PAD = 6

local menu = CreateFrame("Frame", "GuideMeStepMenu", UIParent)
menu:SetFrameStrata("DIALOG")
menu:SetClampedToScreen(true)
menu:EnableMouse(true)
menu:Hide()
ns.EdgedRect(menu, 8, C.window)
tinsert(UISpecialFrames, "GuideMeStepMenu") -- (Esc closes it)

local title = ns.Text(menu, 12, C.dim)
title:SetPoint("TOPLEFT", menu, "TOPLEFT", 12, -10)
title:SetPoint("RIGHT", menu, "RIGHT", -12, 0)
title:SetJustifyH("LEFT")
title:SetWordWrap(false)

local rows = {}
local function Row(i)
  local row = rows[i]
  if row then return row end
  row = CreateFrame("Button", nil, menu)
  row:SetHeight(ROW)
  row.hover = row:CreateTexture(nil, "BACKGROUND")
  row.hover:SetPoint("TOPLEFT", 1, 0)
  row.hover:SetPoint("BOTTOMRIGHT", -1, 0)
  row.hover:SetColorTexture(unpack(C.current))
  row.hover:Hide()
  row.text = ns.Text(row, 12, C.text)
  row.text:SetPoint("LEFT", row, "LEFT", 12, 0)
  row.text:SetPoint("RIGHT", row, "RIGHT", -12, 0)
  row.text:SetJustifyH("LEFT")
  row.text:SetWordWrap(false)
  row:SetScript("OnEnter", function(self) self.hover:Show() end)
  row:SetScript("OnLeave", function(self) self.hover:Hide() end)
  row:SetScript("OnClick", function(self)
    menu:Hide()
    if self.action then self.action() end
  end)
  rows[i] = row
  return row
end

-- What the menu offers for this step.
local function Items(guide, step)
  local items = {}
  local function Add(text, action, color) items[#items + 1] = { text = text, action = action, color = color } end
  local mark = ns.GetStepMark(guide, step)
  if mark == "skip" then
    Add(L.STEPMENU_UNSKIP, function() ns.SetStepMark(guide, step, nil) end)
  else
    Add(L.STEPMENU_SKIP, function() ns.SetStepMark(guide, step, "skip") end)
  end
  if mark == "done" then
    Add(L.STEPMENU_UNDONE, function() ns.SetStepMark(guide, step, nil) end)
  else
    Add(L.STEPMENU_DONE, function() ns.SetStepMark(guide, step, "done") end)
  end
  local questID = step.quest
  if questID then
    local skipped = ns.charDB and ns.charDB.skippedQuests and ns.charDB.skippedQuests[questID]
    if skipped then
      Add(L.STEPMENU_QUEST_BACK, function() ns.SetQuestSkipped(questID, false) end)
    else
      Add(L.STEPMENU_QUEST_SKIP, function() ns.SetQuestSkipped(questID, true) end)
    end
    if Api.IsOnQuest(questID) then
      Add(L.STEPMENU_QUEST_LOG, function()
        Api.SelectQuest(questID)
        Api.OpenQuestLog()
      end)
    end
  end
  Add(L.STEPMENU_CANCEL, nil, C.dim)
  return items
end

-- Opens the menu for guide's step index, at the cursor.
function ns.OpenStepMenu(guide, index)
  local step = guide and guide.steps and guide.steps[index]
  if not step then return end
  local items = Items(guide, step)
  local name = step.quest and ns.QuestTitle and ns.QuestTitle(guide, step.quest)
  title:SetText(name and L.STEPMENU_TITLE_QUEST:format(name) or L.STEPMENU_TITLE)
  local y = -30
  for i, item in ipairs(items) do
    local row = Row(i)
    row.action = item.action
    row.text:SetText(item.text)
    row.text:SetTextColor(unpack(item.color or C.text))
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", menu, "TOPLEFT", 0, y)
    row:SetPoint("TOPRIGHT", menu, "TOPRIGHT", 0, y)
    row:Show()
    y = y - ROW
  end
  for i = #items + 1, #rows do rows[i]:Hide() end
  menu:SetSize(WIDTH, -y + PAD)
  local x, cy = GetCursorPosition()
  local scale = menu:GetEffectiveScale()
  menu:ClearAllPoints()
  menu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale - 4, cy / scale + 4)
  menu:Show()
  menu.openedAt = GetTime()
end

-- A click anywhere else closes it.
menu:SetScript("OnEvent", function(self)
  if self:IsShown() and not self:IsMouseOver() and GetTime() - (self.openedAt or 0) > 0.1 then self:Hide() end
end)
menu:SetScript("OnShow", function(self) pcall(self.RegisterEvent, self, "GLOBAL_MOUSE_DOWN") end)
menu:SetScript("OnHide", function(self) pcall(self.UnregisterEvent, self, "GLOBAL_MOUSE_DOWN") end)
