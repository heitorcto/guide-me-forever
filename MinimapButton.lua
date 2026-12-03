-- guide.me: minimap button. Left click hides or shows the whole guide (window, arrow and
-- list), right click opens the settings, drag moves it around the minimap.
-- Its name ends in "MinimapButton" so button collectors (MinimapButtonButton) pick it up.

local _, ns = ...
local L, Api = ns.L, ns.Api
local C, MEDIA = ns.COLORS, ns.MEDIA

local DEFAULT_ANGLE = 200 -- degrees, counter-clockwise from the right

local button = CreateFrame("Button", "GuideMeMinimapButton", Minimap)
button:SetSize(31, 31)
button:SetFrameStrata("MEDIUM")
button:SetFrameLevel(8)
button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
button:RegisterForDrag("LeftButton")
button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

-- Same layout as other minimap buttons: dark disc, icon, round border.
local background = button:CreateTexture(nil, "BACKGROUND")
background:SetTexture(MEDIA .. "circle")
background:SetSize(20, 20)
background:SetPoint("TOPLEFT", 7, -5)
background:SetVertexColor(C.window[1], C.window[2], C.window[3], 1)

local icon = button:CreateTexture(nil, "ARTWORK")
icon:SetTexture(MEDIA .. "arrow")
icon:SetSize(16, 16)
icon:SetPoint("CENTER", background, "CENTER", 0, 0)
icon:SetVertexColor(unpack(C.accent))
icon:SetRotation(-math.pi / 4)

local border = button:CreateTexture(nil, "OVERLAY")
border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
border:SetSize(53, 53)
border:SetPoint("TOPLEFT")

local function Settings()
  return ns.UISettings("minimap")
end

local function UpdatePosition()
  -- A button collector may have taken it off the minimap; then it places the button.
  if button:GetParent() ~= Minimap then return end
  local angle = math.rad(Settings().angle or DEFAULT_ANGLE)
  local radius = Minimap:GetWidth() / 2 + 5
  button:ClearAllPoints()
  button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function UpdateShown()
  button:SetShown(ns.GetSetting("showMinimapButton"))
end

button:SetScript("OnDragStart", function(self)
  if self:GetParent() ~= Minimap then return end
  self:SetScript("OnUpdate", function()
    local centerX, centerY = Minimap:GetCenter()
    local scale = Minimap:GetEffectiveScale()
    local cursorX, cursorY = Api.GetCursorPosition()
    Settings().angle = math.deg(math.atan2(cursorY / scale - centerY, cursorX / scale - centerX))
    UpdatePosition()
  end)
end)

button:SetScript("OnDragStop", function(self)
  self:SetScript("OnUpdate", nil)
end)

button:SetScript("OnClick", function(_, mouseButton)
  if mouseButton == "RightButton" then
    ns.ToggleSettings()
  else
    ns.ToggleAll()
  end
end)

button:SetScript("OnEnter", function(self)
  GameTooltip:SetOwner(self, "ANCHOR_LEFT")
  GameTooltip:AddLine("guide.me", C.accent[1], C.accent[2], C.accent[3])
  GameTooltip:AddLine(L.MINIMAP_LEFT, 1, 1, 1)
  GameTooltip:AddLine(L.MINIMAP_RIGHT, 1, 1, 1)
  GameTooltip:AddLine(L.MINIMAP_DRAG, 0.6, 0.6, 0.6)
  GameTooltip:Show()
end)

button:SetScript("OnLeave", function()
  GameTooltip:Hide()
end)

ns.OnSettingChanged(function(key)
  if key == "showMinimapButton" then UpdateShown() end
end)

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function()
  UpdatePosition()
  UpdateShown()
end)
