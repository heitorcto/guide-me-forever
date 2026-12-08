-- guide.me: a quest mark on the nameplate of each monster the stop asks for (18/11/2026, pedido do
-- usuário: "o ícone na placa de nome... uma configuraçãozinha de ativa e desativa"). The monsters to kill, or that drop an item, for
-- the objectives of the stop shown that aren't done yet (quests[id].where[n].npcs, the ones the
-- window names, and .marks, all the others here), the ones with the same name (Forever's copies), and
-- those that drop the item that starts a quest of the stop. Option nameplateIcons (Seta e mapas >
-- Mapas); the nameplates must be on (V).
-- The mark sits on the left of the health bar, on our own small frame parented to the nameplate:
-- nothing of the game's frame is changed. A nameplate the game forbids addons to touch (friendly
-- ones inside an instance) is left alone, and so is a monster whose GUID the game hides (in some fights).

local _, ns = ...
local Api, C = ns.Api, ns.COLORS

local SIZE = 16
local wanted = {} -- [npcID] = true
-- The names of the monsters wanted, in the client's language: Forever has copies of some mobs
-- under other IDs, and a copy is the same monster to you (27/11/2026, the user: a monster named in
-- "Cai de" without the mark).
local wantedNames = {}
local marks = setmetatable({}, { __mode = "k" }) -- [nameplate] = its mark frame
local isMark = setmetatable({}, { __mode = "k" })

local function NamePlateOf(unit)
  local api = _G.C_NamePlate
  if not (api and api.GetNamePlateForUnit and unit) then return nil end
  local ok, plate = pcall(api.GetNamePlateForUnit, unit)
  if not ok or not plate then return nil end
  if plate.IsForbidden and plate:IsForbidden() then return nil end
  return plate
end

local function Table(v) return type(v) == "table" and v or nil end
local function Shown(frame)
  frame = Table(frame)
  if not (frame and frame.IsVisible) then return nil end
  if frame.IsForbidden and frame:IsForbidden() then return nil end
  return frame:IsVisible() and frame or nil
end

-- What the mark sits beside: the game's health bar when it shows; else the health bar another
-- addon draws on the nameplate (27/11/2026, the user's nameplates hide the game's bar on a hidden
-- frame off the screen, and the mark went there with it); else the nameplate itself.
local function AnchorOf(plate)
  local unitFrame = Table(plate.UnitFrame) or Table(plate.unitFrame)
  local bar = unitFrame and (Shown(unitFrame.healthBar) or Shown(unitFrame.HealthBar))
  if bar then return bar end
  for _, child in ipairs({ plate:GetChildren() }) do
    if child ~= unitFrame and not isMark[child] and not (child.IsForbidden and child:IsForbidden()) and child:IsVisible() then
      bar = Shown(child.health) or Shown(child.Health) or Shown(child.healthBar) or Shown(child.HealthBar)
      if bar then return bar end
    end
  end
  return plate
end

local function Place(mark, plate)
  local anchor = AnchorOf(plate)
  if mark.anchor == anchor then return end
  mark.anchor = anchor
  mark:ClearAllPoints()
  mark:SetPoint("RIGHT", anchor, "LEFT", -3, 0)
end

local function Mark(plate)
  local mark = marks[plate]
  if mark then return mark end
  mark = CreateFrame("Frame", nil, plate)
  isMark[mark] = true
  mark:SetSize(SIZE, SIZE)
  mark:SetFrameLevel((plate:GetFrameLevel() or 0) + 10)
  local shadow = mark:CreateTexture(nil, "BACKGROUND")
  shadow:SetTexture(ns.MEDIA .. "objective")
  shadow:SetVertexColor(0, 0, 0, 0.8)
  shadow:SetSize(SIZE + 4, SIZE + 4)
  shadow:SetPoint("CENTER", 0, -1)
  local icon = mark:CreateTexture(nil, "ARTWORK")
  icon:SetTexture(ns.MEDIA .. "objective")
  icon:SetVertexColor(unpack(C.quest))
  icon:SetAllPoints()
  mark:Hide()
  marks[plate] = mark
  return mark
end

local function On()
  return ns.GetSetting("nameplateIcons") ~= false
end

-- A nameplate's mark shown or hidden for its unit.
local function Update(unit)
  local plate = NamePlateOf(unit)
  if not plate then return end
  local npc = On() and Api.GetUnitNpcID(unit)
  local show = npc and (wanted[npc] or (next(wantedNames) ~= nil and wantedNames[Api.GetUnitName(unit) or false])) or false
  if show then
    local mark = Mark(plate)
    -- (on the left of the health bar: looked for each time, the bar can change hands)
    Place(mark, plate)
    mark:Show()
  elseif marks[plate] then
    marks[plate]:Hide()
  end
end

local function UpdateAll()
  local api = _G.C_NamePlate
  if not (api and api.GetNamePlates) then return end
  local ok, plates = pcall(api.GetNamePlates)
  if not ok or type(plates) ~= "table" then return end
  for _, plate in ipairs(plates) do
    local unitFrame = type(plate.UnitFrame) == "table" and plate.UnitFrame or nil
    local unit = plate.namePlateUnitToken or (unitFrame and unitFrame.unit)
    if unit then
      Update(unit)
    elseif marks[plate] then
      marks[plate]:Hide()
    end
  end
end

-- The monsters the stop shown still asks for: the ones the window names (npcs) and the others the
-- objective asks for (marks: every monster here that drops the item, kill credits).
local function Want(list)
  for _, npc in ipairs(list or {}) do wanted[npc] = true end
end

local function Collect(state)
  for k in pairs(wanted) do wanted[k] = nil end
  for k in pairs(wantedNames) do wantedNames[k] = nil end
  local guide, stop = state and state.guide, state and state.stop
  if not (guide and stop and stop.first and guide.steps) then return end
  for i = stop.first, stop.last or stop.first do
    local step = guide.steps[i]
    local pending = state.status and state.status[i] == ns.PENDING
    local quest = step and step.quest and guide.quests and guide.quests[step.quest]
    if pending and step.action == "complete" and quest and quest.where and Api.IsOnQuest(step.quest) then
      local objectives = Api.GetQuestObjectives(step.quest) or {}
      local only
      if step.objectives then
        only = {}
        for _, n in ipairs(step.objectives) do only[n] = true end
      end
      for n, place in pairs(quest.where) do
        local done = objectives[n] and objectives[n].finished
        -- (an item to click on an object: its creatures while you still need some of it)
        if not done and (not only or only[n]) and (place.kind == "kill" or place.kind == "item"
          or (place.kind == "use" and ns.UseNeedsItems(place, step.quest, n))) then
          Want(place.npcs)
          Want(place.marks)
        elseif not done and (not only or only[n]) then
          Want(place.slay) -- (killed for who you talk to to show up)
        end
      end
    elseif pending and step.action == "accept" and step.item and step.drops then
      -- (the item that starts the quest, still to find)
      if Api.GetItemCount(step.item) == 0 then Want(step.drops) end
    end
  end
  -- (their names, for the copies: the ones the guide names in its book)
  for npc in pairs(wanted) do
    local name = guide.npcs and guide.npcs[npc] and ns.NpcName(guide, npc)
    if name then wantedNames[name] = true end
  end
end

ns.OnGuideUpdate(function(state)
  Collect(state)
  UpdateAll()
end)

ns.OnSettingChanged(function(key)
  if key == "nameplateIcons" then UpdateAll() end
end)

local events = CreateFrame("Frame")
pcall(events.RegisterEvent, events, "NAME_PLATE_UNIT_ADDED")
pcall(events.RegisterEvent, events, "NAME_PLATE_UNIT_REMOVED")
events:SetScript("OnEvent", function(_, event, unit)
  if event == "NAME_PLATE_UNIT_ADDED" then
    Update(unit)
    -- (and again a moment later: an addon that draws its own nameplates takes the game's over in
    -- the same event, maybe after us, and the mark goes beside its bar)
    Api.After(0.1, function() Update(unit) end)
  else
    local plate = NamePlateOf(unit)
    if plate and marks[plate] then marks[plate]:Hide() end
  end
end)

-- For the tests: whether a unit's nameplate shows the mark (and the mark).
function ns.NameplateMarkShown(unit)
  local plate = NamePlateOf(unit)
  return plate ~= nil and marks[plate] ~= nil and marks[plate]:IsShown(), plate and marks[plate]
end

-- For /gm debug and the tests: the monsters marked now.
function ns.NameplateWanted()
  local list = {}
  for npc in pairs(wanted) do list[#list + 1] = npc end
  table.sort(list)
  return list
end
