-- guide.me: two buttons beside the guide window, for the stop you are at.
--   The quest item: uses the item a quest of the stop gives you to use (a flare, a totem,
--   a sample to take), the game's "special item" of the quest.
--   The target: targets the NPC to talk to, or the nearest of the monsters the stop still
--   needs (to kill, or that drop what is left to collect).
-- Both are the game's secure buttons, so a key works on them (Key Bindings > AddOns), and
-- during a fight they can't be shown, hidden or moved: changes wait for its end. They are
-- placed by screen position next to the window, not anchored to it, so the window stays free
-- to move during a fight. They look like the hearthstone button on the arrow.

local _, ns = ...
local L, Api = ns.L, ns.Api
local C = ns.COLORS

local SIZE = 36
local GAP = 6 -- from the window, and between the buttons
local MACRO_LIMIT = 255 -- the most a macro can hold
local MISS_SECONDS = 0.8 -- the ring stays red this long when nothing was in range

-- Buttons -------------------------------------------------------------------------------

local function MakeButton(name)
  local button = CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate")
  button:SetSize(SIZE, SIZE)
  button:SetFrameStrata("MEDIUM")
  -- Down and up: the game's secure buttons act on one of the two, as its "cast on key down"
  -- option says, and ignore the other.
  button:RegisterForClicks("LeftButtonUp", "LeftButtonDown")
  button:Hide()
  button.look = ns.RoundButtonLook(button, SIZE)
  button.key = ns.Text(button, 9, C.dim)
  button.key:SetPoint("TOPRIGHT", button, "TOPRIGHT", 2, 2)
  button:HookScript("OnMouseDown", function(self)
    local inner = self.look.iconSize - 3
    self.look.icon:SetSize(inner, inner)
  end)
  button:HookScript("OnMouseUp", function(self)
    self.look.icon:SetSize(self.look.iconSize, self.look.iconSize)
  end)
  button:SetScript("OnLeave", function(self)
    if not self.missUntil then self.look.ring:SetVertexColor(unpack(C.accent)) end
    if GameTooltip and GameTooltip:GetOwner() == self then GameTooltip:Hide() end
  end)
  return button
end

local itemButton = MakeButton("GuideMeItemButton")
itemButton:SetAttribute("type", "item")
itemButton:SetScript("OnEnter", function(self)
  self.look.ring:SetVertexColor(unpack(C.text))
  if not GameTooltip then return end
  GameTooltip:SetOwner(self, "ANCHOR_LEFT")
  if self.link then
    GameTooltip:SetHyperlink(self.link)
  end
  GameTooltip:AddLine(L.BUTTON_ITEM_HINT, C.dim[1], C.dim[2], C.dim[3], true)
  GameTooltip:Show()
end)

-- Only the stop's item: until 20/11/2026 up to two more buttons below showed the items of the
-- other quests in your log (setting logItems), and a quest picked up for later put its item
-- beside a stop it has nothing to do with (the user's print in Arathi: the orb of "Um
-- favorzinho" next to "A princesa aprisionada"). They were taken out.

local targetButton = MakeButton("GuideMeTargetButton")
targetButton:SetAttribute("type", "macro")
-- Its icon is guide.me's own magnifying glass (media/search.tga), silver, not a game icon.
local SEARCH_ICON = math.floor(SIZE * 0.5)
targetButton.look.iconSize = SEARCH_ICON
targetButton.look.icon:SetTexture(ns.MEDIA .. "search")
targetButton.look.icon:SetTexCoord(0, 1, 0, 1)
targetButton.look.icon:SetSize(SEARCH_ICON, SEARCH_ICON)
targetButton.look.icon:SetVertexColor(unpack(C.accent))
targetButton:SetScript("OnEnter", function(self)
  self.look.ring:SetVertexColor(unpack(C.text))
  if not GameTooltip then return end
  GameTooltip:SetOwner(self, "ANCHOR_LEFT")
  local names = self.names or {}
  if self.kind == "talk" then
    GameTooltip:SetText(L.BUTTON_TARGET_TALK:format(names[1] or ""), C.text[1], C.text[2], C.text[3])
  else
    GameTooltip:SetText(L.BUTTON_TARGET_KILL, C.text[1], C.text[2], C.text[3])
    for _, name in ipairs(names) do GameTooltip:AddLine(name, C.dim[1], C.dim[2], C.dim[3]) end
  end
  GameTooltip:AddLine(L.BUTTON_TARGET_HINT, C.dim[1], C.dim[2], C.dim[3], true)
  GameTooltip:Show()
end)

-- They fade with the window (its opacity option, UI.lua), and the mouse over one brings both back.
ns.FadeWithWindow(itemButton)
ns.FadeWithWindow(targetButton)

-- Nothing in range: the ring turns red for a moment, on the button itself (nothing in the chat).
local function KeyDown()
  return GetCVarBool and GetCVarBool("ActionButtonUseKeyDown") or false
end
targetButton:SetScript("PostClick", function(self, _, down)
  if down ~= KeyDown() then return end
  if Api.HasTarget() ~= false then return end
  self.missUntil = Api.GetTime() + MISS_SECONDS
  self.look.ring:SetVertexColor(unpack(C.danger))
  Api.After(MISS_SECONDS, function()
    self.missUntil = nil
    self.look.ring:SetVertexColor(unpack(self:IsMouseOver() and C.text or C.accent))
  end)
end)

-- What the stop needs ---------------------------------------------------------------------

-- The steps of the stop, the current one first.
local function StopSteps(state)
  local guide, stop = state.guide, state.stop
  local list = {}
  if not (guide and stop) then return list end
  if state.index and state.index >= stop.first and state.index <= stop.last then list[1] = state.index end
  for i = stop.first, stop.last do
    if i ~= state.index then list[#list + 1] = i end
  end
  return list
end

-- The quest item to use at this stop: the first quest of the stop (current step first) in
-- your log that has one, while it still has something to do (or the game says the item is
-- also for after).
local function StopItem(state)
  if state.travel or not state.stop then return nil end
  local guide = state.guide
  for _, i in ipairs(StopSteps(state)) do
    local step = guide.steps[i]
    -- A quest that starts from an item in your bags: the item (using it offers the quest).
    if step and step.action == "accept" and step.item and state.status[i] == ns.PENDING
      and Api.GetItemCount(step.item) > 0 then
      local info = Api.GetItemInfo(step.item)
      return { item = "item:" .. step.item, link = info and info.link, icon = Api.GetItemIcon(step.item) }
    end
    -- Objectives inside an item in your bags (ns.PackToOpen): the item (using it opens it).
    local pack = step and state.status[i] == ns.PENDING and ns.PackToOpen(guide, step)
    if pack then
      local info = Api.GetItemInfo(pack)
      return { item = "item:" .. pack, link = info and info.link, icon = Api.GetItemIcon(pack) }
    end
    -- The item to use on the object once you carry every part (ns.PartsTool).
    local tool = step and state.status[i] == ns.PENDING and ns.PartsTool(guide, step)
    if tool then
      local info = Api.GetItemInfo(tool)
      return { item = "item:" .. tool, link = info and info.link, icon = Api.GetItemIcon(tool) }
    end
    -- An empty item to fill on a corpse (ns.FillToUse): the one for your target.
    local fill = step and state.status[i] == ns.PENDING and ns.FillToUse(guide, step)
    if fill then
      local info = Api.GetItemInfo(fill)
      return { item = "item:" .. fill, link = info and info.link, icon = Api.GetItemIcon(fill) }
    end
    if step and step.quest and state.status[i] ~= ns.DONE and Api.IsOnQuest(step.quest) then
      local special = Api.GetQuestSpecialItem(step.quest)
      if special and (special.showWhenComplete or not Api.IsQuestReady(step.quest)) then return special end
    end
  end
  return nil
end

-- NPC names as the game shows them ---------------------------------------------------------
-- /targetexact needs the name exactly as the game writes it, and our dictionary doesn't
-- have every NPC in every language (Forever's new ones above all). So the name the game
-- shows is learned whenever you target an NPC, put the mouse over it or talk to it
-- (GuideMeDB.npcNames[locale][id], for every character), and tried first.

local function LearnedNames()
  return ns.LearnedNames and ns.LearnedNames("npcNames")
end

-- True when the guide shown names this NPC (the window shows the learned name: Guide.lua).
local function InGuide(id)
  local guide = ns.current and ns.current.guide
  return guide ~= nil and guide.npcs ~= nil and guide.npcs[id] ~= nil
end

-- True when a name was learned (new or changed) for an NPC of the guide shown.
-- A new name for an NPC of the guide: the window and the arrow take it, with an update of the
-- guide, only when it is another name than the one they show (20/11/2026, the user felt a hitch
-- passing the mouse over monsters: the first time over each monster of the guide made a whole
-- update, 300 to 700 KB of garbage, even when the game's name was our own
-- translation).
-- Not a pet's or a summoned demon's own name, nor the game's "Unknown" before it has the unit
-- (27/11/2026: "Jubyap" for Imp, "Desconhecido" for two NPCs).
local function LearnUnit(unit)
  local id = Api.GetUnitNpcID(unit)
  if not id or Api.IsPlayerControlled(unit) then return false end
  local name = Api.GetUnitName(unit)
  if name == _G.UNKNOWNOBJECT or name == _G.UNKNOWN then return false end
  local names = name and LearnedNames()
  if not names or names[id] == name then return false end
  local guide = InGuide(id) and ns.current.guide
  local shown = guide and ns.NpcName and ns.NpcName(guide, id)
  names[id] = name
  if guide and shown ~= name and ns.RefreshSoon then ns.RefreshSoon() end
  return guide and true or false
end

-- The names to try for an NPC, best first: the one the game showed, our translation, English.
local function NpcNames(guide, id)
  local list, seen = {}, {}
  local function Add(name)
    if type(name) == "string" and name ~= "" and not seen[name] then
      seen[name] = true
      list[#list + 1] = name
    end
  end
  local learned = LearnedNames()
  Add(learned and learned[id])
  local raw = guide.npcs and guide.npcs[id]
  Add(ns.Localized(raw))
  Add(type(raw) == "table" and raw.enUS or raw)
  return list
end

-- The monster's name in a quest log line, as the game writes it: "0/10 Caçamaré Rancapina",
-- "Kobold Vermin slain: 3/10" -> "Caçamaré Rancapina", "Kobold Vermin".
local function ObjectiveMobName(text)
  if type(text) ~= "string" then return nil end
  local name = text:match("^%d+%s*/%s*%d+%s+(.+)$") or text:match("^(.-)%s*:%s*%d+%s*/%s*%d+$")
  if not name or name == "" then return nil end
  local before, after = L.OBJECTIVE_SLAIN:match("^(.-)%%s(.*)$")
  if after and after ~= "" and name:sub(-#after) == after then name = name:sub(1, -#after - 1) end
  if before and before ~= "" and name:sub(1, #before) == before then name = name:sub(#before + 1) end
  return (name:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- Who the target button looks for: the NPC of the current step when it is to pick up or
-- hand in a quest ("talk"), else the monsters of the stop's objectives still to do ("kill"):
-- the ones to kill and the ones that drop what is left to collect, current step first.
local function StopTargets(state)
  local names, seen = {}, {}
  if state.travel or not state.stop then return names, nil end
  local guide, step = state.guide, state.step
  -- (also the flight master or innkeeper of the route plan's travel steps)
  local talks = step and (step.action == "accept" or step.action == "turnin" or (ns.IsTravelStep and ns.IsTravelStep(step)))
  if talks and step.npc and not step.object then
    local list = NpcNames(guide, step.npc)
    if #list > 0 then return list, "talk" end
  end
  -- A quest that starts from an item not in your bags yet: the mobs that drop it.
  if step and step.action == "accept" and step.item and step.drops and Api.GetItemCount(step.item) == 0 then
    for _, id in ipairs(step.drops) do
      for _, name in ipairs(NpcNames(guide, id)) do
        if not seen[name] then
          seen[name] = true
          names[#names + 1] = name
        end
      end
    end
    if #names > 0 then return names, "kill" end
  end
  local function AddName(name)
    if name and not seen[name] then
      seen[name] = true
      names[#names + 1] = name
    end
  end
  local function Add(id)
    for _, name in ipairs(NpcNames(guide, id)) do AddName(name) end
  end
  for _, i in ipairs(StopSteps(state)) do
    local s = guide.steps[i]
    if s and state.status[i] == ns.PENDING then
      if s.action == "level" and s.mob then
        Add(s.mob)
      elseif s.action == "complete" and s.quest then
        local quest = guide.quests[s.quest]
        local objectives = Api.GetQuestObjectives(s.quest)
        local only
        if s.objectives then
          only = {}
          for _, n in ipairs(s.objectives) do only[n] = true end
        end
        -- The game's own line for a monster to kill first (the name exactly as it writes it).
        for n, objective in ipairs(objectives or {}) do
          if not objective.finished and (not only or only[n]) and objective.type == "monster" then
            AddName(ObjectiveMobName(objective.text))
          end
        end
        for n, place in pairs(quest and quest.where or {}) do
          local objective = objectives and objectives[n]
          local left = not (objective and objective.finished)
          -- (an item to click on an object: its creatures while you still need some of it)
          if left and (not only or only[n]) and (place.kind == "kill" or place.kind == "item"
            or (place.kind == "use" and ns.UseNeedsItems(place, s.quest, n))) then
            for _, id in ipairs(place.npcs or {}) do Add(id) end
          elseif left and (not only or only[n]) then
            for _, id in ipairs(place.slay or {}) do Add(id) end -- (killed for who you talk to to show up)
          end
        end
      end
    end
  end
  return names, (#names > 0) and "kill" or nil
end

-- A macro that targets the first of the names in range, then the next... /targetexact can
-- pick a corpse, so a dead target is dropped and the next name tried.
local function TargetMacro(names)
  local lines, used = { "/cleartarget" }, {}
  for i, name in ipairs(names) do
    local add = {
      (i == 1 and "/targetexact " or "/targetexact [noexists] ") .. name,
      "/cleartarget [dead]",
    }
    local text = table.concat(lines, "\n") .. "\n" .. table.concat(add, "\n")
    if #text > MACRO_LIMIT then break end
    lines[#lines + 1] = add[1]
    lines[#lines + 1] = add[2]
    used[#used + 1] = name
  end
  return table.concat(lines, "\n"), used
end

-- Placing and showing ---------------------------------------------------------------------

-- Where a button goes beside the window's top, as the button's corner and its x, y from
-- UIParent's bottom-left corner, in UIParent's units: on the window's left ("TOPRIGHT"), or on
-- its right ("TOPLEFT") when the window sits against the left edge of the screen. One button per
-- row. Nil when the window has no place yet. (UIParent's own corner counts, as in PinTop in
-- UI.lua: the window's edges are measured from the screen's corner, the buttons' anchor from
-- UIParent's.)
local function Spot(row)
  local window = _G.GuideMeWindow
  local left, right, top = window:GetLeft(), window:GetRight(), window:GetTop()
  local parentLeft, parentBottom = UIParent:GetLeft(), UIParent:GetBottom()
  if not (left and right and top and parentLeft and parentBottom) then return nil end
  local k = window:GetEffectiveScale() / UIParent:GetEffectiveScale()
  left, right, top = left * k, right * k, top * k
  local y = top - parentBottom - row * (SIZE + GAP)
  if left >= SIZE + GAP then return "TOPRIGHT", left - GAP - parentLeft, y end
  return "TOPLEFT", right + GAP - parentLeft, y
end

-- Where the button is now, measured the same way (its corner `point`). Nil when it has no place.
local function Actual(button, point)
  local edge = point == "TOPRIGHT" and button:GetRight() or button:GetLeft()
  local top = button:GetTop()
  local parentLeft, parentBottom = UIParent:GetLeft(), UIParent:GetBottom()
  if not (edge and top and parentLeft and parentBottom) then return nil end
  local k = button:GetEffectiveScale() / UIParent:GetEffectiveScale()
  return edge * k - parentLeft, top * k - parentBottom
end

-- Beside the window, in its row. False when the window has no place yet.
local function PlaceBesideWindow(button, row)
  local point, x, y = Spot(row)
  if not point then return false end
  button.row = row -- (the window moves: the button follows in its row, Fix below)
  button.point, button.x, button.y = point, x, y -- (where it was put: a button found elsewhere
  -- with the window still is a stray, counted for /gm debug)
  button:SetScale(1)
  button:ClearAllPoints()
  button:SetPoint(point, UIParent, "BOTTOMLEFT", x, y)
  return true
end

local pending = false -- changes asked in a fight, done after it

local function Update()
  if Api.InCombatLockdown() then
    pending = true
    return
  end
  pending = false
  local state = ns.current
  local window = _G.GuideMeWindow
  local open = state and state.guide and window and window:IsShown()

  local item = open and ns.GetSetting("itemButton") and StopItem(state) or nil
  local names, kind = {}, nil
  if open and ns.GetSetting("targetButton") then names, kind = StopTargets(state) end

  local row = 0
  if item then
    itemButton.link = item.link
    itemButton:SetAttribute("item", item.item)
    itemButton.look.icon:SetTexture(item.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    itemButton.key:SetText(Api.GetButtonKey("GuideMeItemButton") or "")
    if PlaceBesideWindow(itemButton, row) then
      itemButton:Show()
      row = row + 1
    else
      itemButton:Hide()
    end
  else
    itemButton:Hide()
    itemButton:SetAttribute("item", nil)
  end

  if kind then
    local macro, used = TargetMacro(names)
    targetButton.names, targetButton.kind = used, kind
    targetButton:SetAttribute("macrotext", macro)
    targetButton.key:SetText(Api.GetButtonKey("GuideMeTargetButton") or "")
    if PlaceBesideWindow(targetButton, row) then
      targetButton:Show()
      row = row + 1
    else
      targetButton:Hide()
    end
  else
    targetButton:Hide()
  end
end
ns.UpdateStepButtons = Update

ns.OnGuideUpdate(function() Update() end)
ns.OnSettingChanged(function(key)
  if key == "itemButton" or key == "targetButton" then Update() end
end)

-- Where the game shows an NPC's name: what you target, what the mouse is over, who you talk to.
local LEARN_UNIT = {
  PLAYER_TARGET_CHANGED = "target", UPDATE_MOUSEOVER_UNIT = "mouseover", GOSSIP_SHOW = "npc",
  QUEST_GREETING = "npc", QUEST_DETAIL = "npc", QUEST_PROGRESS = "npc", QUEST_COMPLETE = "npc",
}

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("UPDATE_BINDINGS")
events:RegisterEvent("BAG_UPDATE_DELAYED")
for event in pairs(LEARN_UNIT) do pcall(events.RegisterEvent, events, event) end
events:SetScript("OnEvent", function(_, event)
  if LEARN_UNIT[event] then
    local learned = LearnUnit(LEARN_UNIT[event])
    -- A name learned for the NPC the button is after: the button takes it (out of a fight). The
    -- mouse over a unit only when a name was learned: it redid the buttons over every monster
    -- (20/11/2026, about 7 KB of garbage each time).
    if event ~= "UPDATE_MOUSEOVER_UNIT" or learned then Update() end
    return
  end
  -- After a fight, everything again: the window may have moved or changed in it, and the
  -- buttons couldn't follow (until 22/11/2026 only when something had been asked in the fight).
  Update()
end)

-- The buttons stay beside the window (22/11/2026, the user's print in Stranglethorn: the
-- magnifying glass over the window's top-left corner, on the title bar). Until then the check
-- every frame looked at the window only, and moved the buttons when the window's edges changed
-- from what the check itself saw last: a button that was somewhere else with the window still
-- (a move the game didn't do, the window changed between two looks, anything) stayed there for
-- good. Now each frame, out of a fight, compares where each shown button IS with where it goes
-- (Spot), and puts it back when they differ: dragged, wider or narrower, longer or shorter,
-- collapsed, after a fight, after anything. The window is never an anchor of the buttons, so it
-- stays free to move in a fight; the game doesn't let protected buttons move in one, and
-- whatever changed in it is done after it.
local TOLERANCE = 1 -- in UIParent's units: less than this isn't seen
local strays = { count = 0 } -- buttons found away from their place with the window still

local function FixOne(button)
  if not (button:IsShown() and button.row) then return end
  local point, x, y = Spot(button.row)
  if not point then return end
  local ax, ay = Actual(button, point)
  if ax and math.abs(ax - x) <= TOLERANCE and math.abs(ay - y) <= TOLERANCE then return end
  -- (where it was put is still where it goes: the button left its place, not the window)
  if ax and button.point == point and math.abs((button.x or 0) - x) <= TOLERANCE
    and math.abs((button.y or 0) - y) <= TOLERANCE then
    strays.count = strays.count + 1
    strays.name, strays.dx, strays.dy, strays.at = button:GetName(), ax - x, ay - y, Api.GetTime()
  end
  PlaceBesideWindow(button, button.row)
end

local function Fix()
  if Api.InCombatLockdown() then
    pending = true
    return
  end
  FixOne(itemButton)
  FixOne(targetButton)
end

local watch = CreateFrame("Frame")
local seen = {}
watch:SetScript("OnUpdate", function()
  local window = _G.GuideMeWindow
  if not window or Api.InCombatLockdown() then return end
  -- Shown, hidden, laid out for the first time, or something left from a fight: everything
  -- again; else only the places.
  local shown = window:IsShown() and true or false
  local laidOut = window:GetLeft() ~= nil
  if pending or shown ~= seen.shown or laidOut ~= seen.laidOut then
    seen.shown, seen.laidOut = shown, laidOut
    Update()
    return
  end
  Fix()
end)

-- And at once when the window says it changed (the check above comes a frame later).
do
  local window = _G.GuideMeWindow
  if window and window.HookScript then
    window:HookScript("OnShow", function() Update() end)
    window:HookScript("OnHide", function() Update() end)
    window:HookScript("OnSizeChanged", Fix)
    window:HookScript("OnDragStop", Fix)
  end
end

-- For /gm debug.
function ns.StepButtonsDebugInfo()
  local function OffBy(button)
    if not (button:IsShown() and button.row) then return nil end
    local point, x, y = Spot(button.row)
    if not point then return "no place" end
    local ax, ay = Actual(button, point)
    if not ax then return "no place" end
    return ("%s %.1f,%.1f"):format(point, ax - x, ay - y)
  end
  return {
    item = itemButton:IsShown() and (itemButton:GetAttribute("item") or "?") or "hidden",
    target = targetButton:IsShown() and (targetButton.kind .. ": " .. table.concat(targetButton.names or {}, ", "))
      or "hidden",
    pending = pending,
    -- (how far each shown button is from its place now, and the ones found away from it with the
    -- window still: how many, the last one and how far, seconds ago)
    itemOff = OffBy(itemButton),
    targetOff = OffBy(targetButton),
    strays = strays.count,
    lastStray = strays.name and ("%s %.1f,%.1f %ds ago"):format(strays.name, strays.dx, strays.dy,
      math.floor(Api.GetTime() - strays.at)) or nil,
  }
end
