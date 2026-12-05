-- GuideMe: "Onde fica" as a row of buttons over the guide window (05/12/2026, the user: "não
-- deveria ser um guia, deveria reconhecer que você está em uma capital e aparecer botões em cima
-- do guia com o ícone de cada coisa"). In a capital (ns.CapitalOf), one round-cornered button per
-- service of Where.lua (mailbox, bank, auction house, inn, flight master, repair, your class
-- trainer, each of your professions' trainers, stable master for hunters, battlemaster), with
-- the game's own tracking icon. The tooltip says the nearest one and how far; a click takes the
-- arrow there (ns.StartWhereTrip, the same trip as before), and again stops it. Nothing outside
-- the capitals.

local _, ns = ...
local Api, L, C = ns.Api, ns.L, ns.COLORS

local SIZE = 26
local GAP = 4
local LOOK_EVERY = 1 -- seconds: in a capital or not, and which trip is on

local ICONS = {
  mailbox = "Interface\\Minimap\\Tracking\\Mailbox",
  bank = "Interface\\Minimap\\Tracking\\Banker",
  auction = "Interface\\Minimap\\Tracking\\Auctioneer",
  inn = "Interface\\Minimap\\Tracking\\Innkeeper",
  flight = "Interface\\Minimap\\Tracking\\FlightMaster",
  repair = "Interface\\Minimap\\Tracking\\Repair",
  classTrainer = "Interface\\Minimap\\Tracking\\Class",
  profession = "Interface\\Minimap\\Tracking\\Profession",
  stable = "Interface\\Minimap\\Tracking\\StableMaster",
  battlemaster = "Interface\\Minimap\\Tracking\\BattleMaster",
}
local EDGE = { 1, 1, 1, 0.15 }
local EDGE_HOVER = { 1, 1, 1, 0.35 }

local bar = CreateFrame("Frame", "GuideMeWhereBar", UIParent)
bar:SetSize(SIZE, SIZE)
bar:SetFrameStrata("MEDIUM")
bar:Hide()

local buttons = {}
local rowsShown = {}

local function Selected(row)
  local kind, skill = ns.WhereTripKind()
  return kind == row.kind and (row.kind ~= "profession" or skill == row.skill)
end

local function Paint(button)
  local on = button.row and Selected(button.row)
  button.edge:SetColor(unpack(on and C.accent or button.hovered and EDGE_HOVER or EDGE))
end

local function ShowTip(button)
  local row = button.row
  if not row then return end
  GameTooltip:SetOwner(button, "ANCHOR_TOP")
  GameTooltip:SetText(row.label, 1, 1, 1)
  if Selected(row) then
    GameTooltip:AddLine(L.WHERE_GOING, C.accent[1], C.accent[2], C.accent[3])
    GameTooltip:AddLine(L.WHERE_TOOLTIP_STOP, C.dim[1], C.dim[2], C.dim[3], true)
  else
    local point, yards = ns.WhereNearest(row)
    local distance = point and ns.FormatDistance(yards)
    local where = not point and L.WHERE_FAR or distance and L.WHERE_NEAREST:format(ns.WherePlace(point), distance)
      or ns.WherePlace(point)
    GameTooltip:AddLine(where, C.dim[1], C.dim[2], C.dim[3], true)
    GameTooltip:AddLine(L.WHERE_TOOLTIP, C.dim[1], C.dim[2], C.dim[3], true)
  end
  GameTooltip:Show()
end

local function Button(i)
  local button = buttons[i]
  if button then return button end
  button = CreateFrame("Button", nil, bar)
  button:SetSize(SIZE, SIZE)
  button:SetPoint("BOTTOMLEFT", (i - 1) * (SIZE + GAP), 0)
  button.edge = ns.RoundedRect(button, 5, EDGE, "BACKGROUND", 0, -8)
  ns.RoundedRect(button, 4, C.window, "BACKGROUND", 1, -7)
  button.icon = button:CreateTexture(nil, "ARTWORK")
  button.icon:SetSize(SIZE - 8, SIZE - 8)
  button.icon:SetPoint("CENTER")
  button:SetScript("OnEnter", function(self)
    self.hovered = true
    Paint(self)
    ShowTip(self)
  end)
  button:SetScript("OnLeave", function(self)
    self.hovered = false
    Paint(self)
    GameTooltip:Hide()
  end)
  button:SetScript("OnClick", function(self)
    local row = self.row
    if not row then return end
    if Selected(row) then ns.StopWhereTrip() else ns.StartWhereTrip(row) end
    for _, b in ipairs(buttons) do Paint(b) end
    if GameTooltip:IsOwned(self) then ShowTip(self) end
  end)
  buttons[i] = button
  return button
end

-- In a capital with the guide window up: the buttons, laid over the window's top-left corner.
local function Update()
  local window = ns.GuideWindow
  local capital = ns.CapitalOf and ns.CapitalOf(Api.GetPlayerMapID())
  if not (capital and window and window:IsShown()) then
    bar:Hide()
    return
  end
  local rows = ns.WhereRows and ns.WhereRows() or {}
  wipe(rowsShown)
  for _, row in ipairs(rows) do
    if ICONS[row.kind] then rowsShown[#rowsShown + 1] = row end
  end
  for i, row in ipairs(rowsShown) do
    local button = Button(i)
    button.row = row
    button.icon:SetTexture(ICONS[row.kind])
    Paint(button)
    button:Show()
  end
  for i = #rowsShown + 1, #buttons do
    buttons[i].row = nil
    buttons[i]:Hide()
  end
  bar:ClearAllPoints()
  bar:SetPoint("BOTTOMLEFT", window, "TOPLEFT", 0, 4)
  bar:SetWidth(math.max(SIZE, #rowsShown * (SIZE + GAP) - GAP))
  bar:SetAlpha(window:GetAlpha() or 1)
  bar:Show()
end
ns.UpdateWhereBar = Update

local watch = CreateFrame("Frame")
watch.wait = 0
watch:SetScript("OnUpdate", function(self, elapsed)
  self.wait = self.wait - elapsed
  if self.wait > 0 then return end
  self.wait = LOOK_EVERY
  Update()
end)
