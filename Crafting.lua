-- guide.me: the crafting advisor. Beside the profession window (Alchemy, Blacksmithing,
-- Cooking, First Aid, Enchanting...), a small panel says what to make to level the profession:
-- the recipes that still give points, read from the game itself (Api.GetOpenCraft: the color
-- the game gives each recipe, the reagents and how many you can make), so it is right even
-- where Forever changed the recipes. The ones you can make now come first, then the ones that
-- only miss what a vendor sells (and which vendor, the nearest of your faction:
-- ns.ReagentVendor), then the rest; within each, orange (always a point) before yellow before
-- green. A click on a line shows that recipe in the window; making it is up to you. Option
-- craftAdvisor (Professions tab). Nothing in the chat.
--
-- Where: under the window (not on its side, where Classic's profession tabs are), after a
-- switch like the talent window's ("guide.me tips", setting craftList) that shows and hides it. When the screen has no room under the
-- window, on its right, level with its bottom and past anything that sticks out of its side
-- (Classic's profession tabs).

local _, ns = ...
local L, Api = ns.L, ns.Api

local PANEL_WIDTH = 290
local GAP = 8
local ROWS = 3
local ROW_GAP = 6 -- between one suggestion and the next
local TOP = 58 -- the title band, the profession and "To level up:"
local COLOR_SCORE = { orange = 3, yellow = 2, green = 1 }
local MAX_MISSING = 3 -- reagents named per line

-- The color of each difficulty, as the game shows it.
local DOT = {
  orange = { 1, 0.5, 0.25, 1 },
  yellow = { 1, 1, 0, 1 },
  green = { 0.25, 0.75, 0.25, 1 },
}

-- What to make: up to ROWS { recipe, missing = { { name, count, vendor } }, buyOnly }, best first.
function ns.CraftAdvice(craft)
  local list = {}
  for _, recipe in ipairs(craft and craft.recipes or {}) do
    local score = COLOR_SCORE[recipe.color]
    if score then
      local missing, buyOnly = {}, true
      for _, reagent in ipairs(recipe.reagents) do
        local short = math.max(0, (reagent.need or 1) - (reagent.have or 0))
        if short > 0 then
          local vendor = reagent.itemID and ns.ReagentVendor and ns.ReagentVendor(reagent.itemID)
          local info = reagent.itemID and Api.GetItemInfo(reagent.itemID)
          missing[#missing + 1] = { itemID = reagent.itemID, name = reagent.name or (info and info.name)
            or ("#" .. tostring(reagent.itemID)), count = short, vendor = vendor }
          if not vendor then buyOnly = false end
        end
      end
      local tier = (recipe.available or 0) > 0 and 3 or (#missing > 0 and buyOnly) and 2 or 1
      local shortCount = 0
      for _, m in ipairs(missing) do shortCount = shortCount + m.count end
      -- Where to buy: one vendor with everything that is missing, the nearest.
      local together
      if buyOnly and #missing > 1 then
        local ids = {}
        for _, m in ipairs(missing) do ids[#ids + 1] = m.itemID end
        together = ns.ReagentVendor(ids)
      end
      list[#list + 1] = { recipe = recipe, missing = missing, buyOnly = buyOnly and #missing > 0,
        tier = tier, score = score, short = shortCount, vendor = together or (#missing == 1 and missing[1].vendor) or nil }
    end
  end
  table.sort(list, function(a, b)
    if a.tier ~= b.tier then return a.tier > b.tier end
    if a.score ~= b.score then return a.score > b.score end
    if a.short ~= b.short then return a.short < b.short end
    return a.recipe.name < b.recipe.name
  end)
  while #list > ROWS do table.remove(list) end
  return list
end

-- The second line of a suggestion: how many you can make, or what is missing (and where to buy it).
function ns.CraftAdviceDetail(entry)
  if (entry.recipe.available or 0) > 0 then return L.CRAFT_CAN_MAKE:format(entry.recipe.available) end
  local parts = {}
  for i = 1, math.min(#entry.missing, MAX_MISSING) do
    local m = entry.missing[i]
    parts[i] = L.CRAFT_MISSING_ITEM:format(m.count, m.name)
  end
  local text = L.CRAFT_MISSING:format(table.concat(parts, ", "))
  if not entry.buyOnly then return text end
  if entry.vendor then
    -- one vendor sells all of it
    return text .. "\n" .. L.CRAFT_BUY:format(entry.vendor.name, ns.ZoneName(entry.vendor.mapID))
  end
  -- no single vendor has it all: each item and where
  for i = 1, math.min(#entry.missing, MAX_MISSING) do
    local m = entry.missing[i]
    if m.vendor then
      text = text .. "\n" .. L.CRAFT_BUY_ITEM:format(m.name, m.vendor.name, ns.ZoneName(m.vendor.mapID))
    end
  end
  return text
end

-- The panel ------------------------------------------------------------------------------------

local panel, toggle
local shownCraft
local TOGGLE_HEIGHT = 22
local HIGH_LEVEL = 2000 -- above the window's art (as the talent window's switch)

-- Strata and level: over the window and its art.
local function Above(frame, window)
  frame:SetFrameStrata(window:GetFrameStrata())
  frame:SetFrameLevel(math.min(9000, math.max(window:GetFrameLevel() + 50, HIGH_LEVEL)))
end

-- The switch under the window: a box with the silver tick and "guide.me tips", on a small dark
-- plate, like the talent window's.
local function MakeToggle()
  local C = ns.COLORS
  toggle = CreateFrame("Button", "GuideMeCraftToggle", UIParent)
  toggle:SetHeight(TOGGLE_HEIGHT)
  toggle:Hide()
  local background = ns.RoundedRect(toggle, 4, C.window)
  local box = CreateFrame("Frame", nil, toggle)
  box:SetSize(14, 14)
  box:SetPoint("LEFT", 8, 0)
  ns.RoundedRect(box, 3, { C.text[1], C.text[2], C.text[3], 0.12 })
  local tick = box:CreateTexture(nil, "ARTWORK")
  tick:SetTexture(ns.MEDIA .. "check")
  tick:SetSize(13, 13)
  tick:SetPoint("CENTER", 1, 0)
  tick:SetVertexColor(unpack(C.accent))
  local text = ns.Text(toggle, 11, C.text)
  text:SetJustifyV("MIDDLE")
  text:SetWordWrap(false)
  text:SetPoint("LEFT", box, "RIGHT", 6, 0)
  text:SetText(L.CRAFT_TOGGLE)
  toggle:SetWidth(math.ceil(8 + 14 + 6 + (text:GetStringWidth() or 90) + 10))
  function toggle.Update()
    local on = ns.GetSetting("craftList") and true or false
    tick:SetShown(on)
    text:SetTextColor(unpack(on and C.text or C.dim))
  end
  toggle:SetScript("OnEnter", function()
    background:SetColor(unpack(C.card))
    text:SetTextColor(unpack(C.text))
  end)
  toggle:SetScript("OnLeave", function()
    background:SetColor(unpack(C.window))
    toggle.Update()
  end)
  toggle:SetScript("OnClick", function() ns.SetSetting("craftList", not ns.GetSetting("craftList")) end)
end

local function MakePanel()
  local C = ns.COLORS
  panel = CreateFrame("Frame", "GuideMeCraftPanel", UIParent)
  panel:SetWidth(PANEL_WIDTH)
  panel:EnableMouse(true)
  panel:SetFrameStrata("HIGH")
  panel:Hide()
  ns.EdgedRect(panel, 8, C.window)
  ns.TopBand(panel, 28, 8, C.header, 1)
  panel.title = ns.Text(panel, 12, C.text, nil, ns.DISPLAY_FONT)
  panel.title:SetPoint("TOPLEFT", 12, -8)
  panel.title:SetText(L.CRAFT_TITLE)
  panel.skill = ns.Text(panel, 11, C.dim)
  panel.skill:SetPoint("TOPLEFT", 12, -36)
  panel.skill:SetPoint("RIGHT", panel, "RIGHT", -12, 0)
  panel.skill:SetWordWrap(false)
  panel.rows = {}
  for i = 0, ROWS do -- (0: the plan's line, CraftPlan.lua)
    local row = CreateFrame("Button", nil, panel)
    row:SetSize(PANEL_WIDTH - 8, 40) -- (the height follows its text: Update)
    row.background = ns.RoundedRect(row, 3, C.none)
    row.dot = row:CreateTexture(nil, "ARTWORK")
    row.dot:SetTexture(ns.MEDIA .. "circle")
    row.dot:SetSize(9, 9)
    row.dot:SetPoint("TOPLEFT", 10, -7)
    -- (widths of their own, not from the row's right edge: the panel is placed after its rows
    -- are measured, and a text with no width yet wraps at every word)
    row.name = ns.Text(row, 12, C.text)
    row.name:SetPoint("TOPLEFT", 26, -4)
    row.name:SetWidth(PANEL_WIDTH - 8 - 26 - 8)
    row.name:SetWordWrap(false)
    row.detail = ns.Text(row, 11, C.dim)
    row.detail:SetPoint("TOPLEFT", 26, -20)
    row.detail:SetWidth(PANEL_WIDTH - 8 - 26 - 8)
    row.detail:SetSpacing(1)
    row:SetScript("OnEnter", function(self) self.background:SetColor(unpack(C.current)) end)
    row:SetScript("OnLeave", function(self) self.background:SetColor(unpack(C.none)) end)
    row:SetScript("OnClick", function(self)
      if shownCraft and self.recipe then Api.SelectCraftRecipe(shownCraft, self.recipe) end
    end)
    panel.rows[i] = row
  end
  -- the plan's line: a silver mark instead of the color dot, the recipe's color on its name
  local plan = panel.rows[0]
  plan.mark = plan:CreateTexture(nil, "ARTWORK")
  plan.mark:SetTexture(ns.MEDIA .. "objective")
  plan.mark:SetSize(11, 11)
  plan.mark:SetPoint("TOPLEFT", 9, -6)
  plan.mark:SetVertexColor(unpack(C.accent))
  plan.dot:Hide()
  panel.plan = plan
  panel.note = ns.Text(panel, 11, C.dim)
  panel.note:SetWidth(PANEL_WIDTH - 24)
  panel.note:SetSpacing(2)
end

-- How far things stick out of the window's right side (Classic's profession tabs), in the
-- window's own scale: 0 when nothing does.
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

-- The switch right under the window (its left corner); the panel under the switch, or on the
-- window's right, level with its bottom and past its side tabs, when there is no room below.
-- Returns where: "below" or "side".
local function Place(window, height)
  Above(toggle, window)
  toggle:ClearAllPoints()
  toggle:SetPoint("TOPLEFT", window, "BOTTOMLEFT", 0, -4)
  if not panel then return nil end
  Above(panel, window)
  panel:ClearAllPoints()
  local scale = window:GetEffectiveScale() / UIParent:GetEffectiveScale()
  local room = (window:GetBottom() or 0) * scale - 4 - TOGGLE_HEIGHT - GAP
  if room >= height then
    panel:SetPoint("TOPLEFT", toggle, "BOTTOMLEFT", 0, -GAP)
    return "below"
  end
  panel:SetPoint("BOTTOMLEFT", window, "BOTTOMRIGHT", SideOverhang(window) + GAP, 0)
  return "side"
end

local function C_TEXT() return ns.COLORS.text end

local function Update()
  local craft = ns.GetSetting("craftAdvisor") and Api.GetOpenCraft() or nil
  if not craft then
    if panel then panel:Hide() end
    if toggle then toggle:Hide() end
    shownCraft = nil
    return
  end
  if not toggle then MakeToggle() end
  shownCraft = craft
  toggle.Update()
  toggle:Show()
  if not ns.GetSetting("craftList") then
    -- (the switch alone: the list is off)
    Place(craft.window, 0)
    if panel then panel:Hide() end
    return
  end
  if not panel then MakePanel() end
  if craft.name and craft.max then
    panel.skill:SetText(L.CRAFT_SKILL:format(craft.name, craft.rank or 0, craft.max))
  else
    panel.skill:SetText(L.CRAFT_SUBTITLE)
  end
  if ns.SaveKnownRecipes then ns.SaveKnownRecipes(craft) end
  local okPlan, planRow = pcall(ns.CraftPlanRow or function() end, craft)
  if not okPlan then planRow = nil end
  local advice = ns.CraftAdvice(craft)
  if ns.SaveCraftAdvice then ns.SaveCraftAdvice(craft.name, craft.rank, craft.max, advice) end
  -- (the plan's recipe is its own line: not again among the others)
  if planRow and planRow.recipe then
    for i = #advice, 1, -1 do
      if advice[i].recipe == planRow.recipe then table.remove(advice, i) end
    end
  end
  local last
  local y = TOP
  local plan = panel.plan
  plan.recipe = planRow and planRow.recipe
  if planRow then
    plan.name:SetText(planRow.name)
    plan.name:SetTextColor(unpack(DOT[planRow.color] or C_TEXT()))
    plan.detail:SetText(planRow.detail)
    local height = 22 + math.max(14, plan.detail:GetStringHeight() or 14) + 4
    plan:SetHeight(height)
    plan:ClearAllPoints()
    plan:SetPoint("TOPLEFT", 4, -y)
    y = y + height + ROW_GAP
    plan:Show()
    last = plan
  else
    plan:Hide()
  end
  for i, row in ipairs(panel.rows) do
    local entry = advice[i]
    row.recipe = entry and entry.recipe
    if entry then
      row.dot:SetVertexColor(unpack(DOT[entry.recipe.color]))
      row.name:SetText(entry.recipe.name)
      row.detail:SetText(ns.CraftAdviceDetail(entry))
      -- As tall as its text (a vendor's name can take two lines): the next one goes below.
      local height = 22 + math.max(14, row.detail:GetStringHeight() or 14) + 4
      row:SetHeight(height)
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", 4, -y)
      y = y + height + ROW_GAP
      row:Show()
      last = row
    else
      row:Hide()
    end
  end
  local note
  if #advice == 0 and not planRow then
    note = (craft.rank and craft.max and craft.rank >= craft.max and craft.max < 300) and L.CRAFT_CAPPED or L.CRAFT_NONE
  else
    note = L.CRAFT_NOTE
  end
  panel.note:SetText(note)
  panel.note:ClearAllPoints()
  if last then
    panel.note:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 8, -6)
  else
    panel.note:SetPoint("TOPLEFT", 12, -TOP)
  end
  local height = math.max(90, y + 6 + (panel.note:GetStringHeight() or 30) + 12)
  panel:SetHeight(height)
  panel.placed = Place(craft.window, height)
  panel:Show()
end
ns.UpdateCraftAdvisor = Update

-- Keeping it current: the window opens, its list or your bags change (a little later, once).
local scheduled = false
local function Schedule()
  if scheduled then return end
  scheduled = true
  Api.After(0.1, function()
    scheduled = false
    Update()
  end)
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_CLOSE", "TRADE_SKILL_UPDATE", "TRADE_SKILL_LIST_UPDATE",
  "TRADE_SKILL_DATA_SOURCE_CHANGED", "CRAFT_SHOW", "CRAFT_CLOSE", "CRAFT_UPDATE", "BAG_UPDATE_DELAYED",
  "SKILL_LINES_CHANGED" }) do
  pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event)
  if event == "BAG_UPDATE_DELAYED" and not (panel and panel:IsShown()) then return end
  Schedule()
end)

-- (the window can close without an event the panel hears: it checks while it is up)
local watch = 0
events:SetScript("OnUpdate", function(_, elapsed)
  if not (toggle and toggle:IsShown()) then return end
  watch = watch + elapsed
  if watch < 0.5 then return end
  watch = 0
  if not (shownCraft and shownCraft.window and shownCraft.window:IsShown()) then
    if panel then panel:Hide() end
    toggle:Hide()
    shownCraft = nil
  end
end)

ns.OnSettingChanged(function(key)
  if key == "craftAdvisor" or key == "craftList" then Update() end
end)

function ns.CraftDebugInfo()
  local craft = Api.GetOpenCraft()
  return {
    open = craft and craft.kind or nil,
    recipes = craft and #craft.recipes or nil,
    skill = craft and craft.name and ("%s %s/%s"):format(craft.name, tostring(craft.rank), tostring(craft.max)) or nil,
    shown = panel and panel:IsShown() or false,
    placed = panel and panel.placed,
    toggle = toggle and toggle:IsShown() or false,
  }
end
