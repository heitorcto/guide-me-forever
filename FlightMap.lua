-- guide.me: on the flight master's map, the place the guide's way there flies to pulses
-- (a silver ripple that keeps spreading out, like the map pin's), with "Fly here" under it.
-- Only when the guide is taking you somewhere (another zone) and the way goes by air.
-- Flying by itself (option autoFly, off by default; 14/11/2026, pedido do usuário): the flight to
-- that place is taken as soon as the map opens; and a flight master's gossip ("Show me where I can
-- fly") opens the map, only at the flight master the guide's way flies from. Holding Shift while
-- talking to the flight master leaves the map to you, as with the quests (AutoQuest.lua).

local _, ns = ...
local L, Api = ns.L, ns.Api
local C, MEDIA = ns.COLORS, ns.MEDIA

local PULSE_SECONDS = 1.6
local RING = 26 -- the steady ring around the node
local PULSE_FROM, PULSE_TO = 20, 60

local mark

local function MakeMark()
  mark = CreateFrame("Frame")
  mark:SetSize(PULSE_TO, PULSE_TO)
  mark:Hide()

  mark.pulse = mark:CreateTexture(nil, "OVERLAY")
  mark.pulse:SetTexture(MEDIA .. "ripple")
  mark.pulse:SetPoint("CENTER")

  mark.ring = mark:CreateTexture(nil, "OVERLAY", nil, 1)
  mark.ring:SetTexture(MEDIA .. "ring")
  mark.ring:SetSize(RING, RING)
  mark.ring:SetPoint("CENTER")
  mark.ring:SetVertexColor(unpack(C.accent))

  -- "Fly here" on a small dark label, readable on the parchment.
  mark.label = CreateFrame("Frame", nil, mark)
  mark.label:SetPoint("TOP", mark.ring, "BOTTOM", 0, -3)
  ns.RoundedRect(mark.label, 3, C.window)
  mark.text = ns.Text(mark.label, 11, C.text, nil, ns.DISPLAY_FONT)
  mark.text:SetPoint("CENTER")

  mark:SetScript("OnUpdate", function(self)
    local spread, strength = ns.RippleNow(PULSE_SECONDS)
    if not spread then
      self.pulse:Hide()
      return
    end
    local size = PULSE_FROM + (PULSE_TO - PULSE_FROM) * spread
    self.pulse:SetSize(size, size)
    self.pulse:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 0.9 * strength)
    self.pulse:Show()
  end)
end

local function Hide()
  if mark then mark:Hide() end
end

local function AutoFlyOn()
  return ns.GetSetting("autoFly") and not Api.IsShiftKeyDown()
end

local function Log(text)
  if ns.AutoLog then ns.AutoLog(text) end
end

-- The flight to the guide's node, when it is one you have and not where you are.
local function AutoFly(node)
  if not AutoFlyOn() then return false end
  if not node.known or node.current then
    Log(("taxi: %s is not a flight you have from here"):format(tostring(node.name)))
    return false
  end
  Log(("taxi: fly to %s"):format(tostring(node.name)))
  return Api.TakeTaxiNode(node.index)
end

-- True when the guide's way flies from this flight master now: the guide's own "Fly to X" from it
-- (a step of the route plan), or the planner's way, whose first ride is a flight from it.
local function FliesFrom(npcID)
  local state = ns.current
  if not (state and npcID) then return false end
  local step = state.step
  if step and step.action == "fly" and step.npc == npcID and state.stepStatus == ns.PENDING then return true end
  if not (state.travel or state.routeHint) then return false end
  for _, leg in ipairs(state.route and state.route.legs or {}) do
    if leg.kind == "flight" then
      return leg.from ~= nil and leg.from.point ~= nil and leg.from.point.npc == npcID
    end
    if leg.kind ~= "walk" then return false end
  end
  return false
end

-- A flight master's gossip: "Show me where I can fly", when the guide flies from this one.
local function OnGossip()
  if not AutoFlyOn() then return end
  local kind, id = Api.GetDialogTarget()
  if kind ~= "npc" or not FliesFrom(id) then return end
  local option = Api.GetGossipTaxiOption()
  if not option then return end
  Log(("gossip %d: open the flight map"):format(id))
  Api.SelectGossipOption(option)
end

local function Show()
  local node = ns.FlightDestination and ns.FlightDestination()
  if node and AutoFly(node) then
    Hide()
    return
  end
  local button = node and Api.GetTaxiButton(node.index)
  if not (button and button:IsShown()) then
    Hide()
    return
  end
  if not mark then MakeMark() end
  mark:SetParent(button:GetParent() or button)
  mark:SetFrameStrata(button:GetFrameStrata())
  mark:SetFrameLevel(button:GetFrameLevel() + 5)
  mark:ClearAllPoints()
  mark:SetPoint("CENTER", button, "CENTER")
  mark.text:SetText(L.FLY_HERE)
  local width = mark.text:GetStringWidth()
  mark.label:SetSize((width > 0 and width or 60) + 12, 18)
  mark:Show()
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("TAXIMAP_OPENED")
frame:RegisterEvent("TAXIMAP_CLOSED")
frame:RegisterEvent("GOSSIP_SHOW")
frame:SetScript("OnEvent", function(_, event)
  if event == "TAXIMAP_CLOSED" then
    Hide()
    return
  end
  if event == "GOSSIP_SHOW" then
    OnGossip()
    return
  end
  -- The map places its buttons when it opens: look a moment later.
  Api.After(0.1, Show)
end)
