-- guide.me: startup, saved data and the /gm command.

local ADDON_NAME, ns = ...
local L, Api = ns.L, ns.Api

-- The name in the add-on's silver (05/12/2026: it was a blue left from the old look).
local PREFIX = "|cffbbbbc2GuideMe|r "

function ns.Print(message)
  print(PREFIX .. tostring(message))
end

-- Saved data -----------------------------------------------------------------

local DB_VERSION = 1

local function InitDB()
  GuideMeDB = GuideMeDB or {}
  GuideMeDB.version = GuideMeDB.version or DB_VERSION
  GuideMeDB.diagnostics = GuideMeDB.diagnostics or {} -- last /gm debug per character
  GuideMeDB.maps = GuideMeDB.maps or {}               -- every map ID seen in the game
  ns.db = GuideMeDB

  GuideMeCharDB = GuideMeCharDB or {}
  GuideMeCharDB.skippedQuests = GuideMeCharDB.skippedQuests or {} -- [questID] = true
  ns.charDB = GuideMeCharDB
end

-- Events ---------------------------------------------------------------------

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("ZONE_CHANGED_NEW_AREA")

frame:SetScript("OnEvent", function(self, event, arg1)
  if event == "ADDON_LOADED" then
    if arg1 == ADDON_NAME then
      InitDB()
      -- The auction tool is off (05/12/2026): what it watched (the last scan, the sales seen, the
      -- day-by-day prices, ~2.5 MB) only cost memory; the flips you bought are kept.
      if type(GuideMeAuctionDB) == "table" then
        GuideMeAuctionDB.houses, GuideMeAuctionDB.sample, GuideMeAuctionDB.buyErrors = nil, nil, nil
      end
      self:UnregisterEvent("ADDON_LOADED")
    end
  elseif event == "PLAYER_LOGIN" then
    -- The version, and where the options are (the minimap icon, or /gm config without it).
    local version = Api.GetAddOnField(ADDON_NAME, "Version") or "?"
    local text = ns.GetSetting("showMinimapButton") and L.LOADED or L.LOADED_NO_ICON
    ns.Print(text:format(version))
  elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
    ns.RecordCurrentMap()
  end
end)

-- Slash command --------------------------------------------------------------

local function ShowHelp()
  ns.Print(L.HELP_TITLE)
  ns.Print("  " .. L.HELP_GM)
  ns.Print("  " .. L.HELP_ARROW)
  ns.Print("  " .. L.HELP_STEP)
  ns.Print("  " .. L.HELP_LIST)
  ns.Print("  " .. L.HELP_WAY)
  ns.Print("  " .. L.HELP_CONFIG)
  ns.Print("  " .. L.HELP_SKIP)
  ns.Print("  " .. L.HELP_RESET)
  ns.Print("  " .. L.HELP_TALENTS)
  ns.Print("  " .. L.HELP_DEBUG)
  ns.Print("  " .. L.HELP_AUDIT)
  ns.Print("  " .. L.HELP_HELP)
end

-- Key bindings (Bindings.xml, set in the game's Key Bindings > AddOns).
function GuideMe_Binding(action)
  if action == "toggle" then
    ns.ToggleWindow()
  elseif action == "next" then
    ns.StepForward()
  elseif action == "back" then
    ns.StepBack()
  elseif action == "current" then
    ns.ResetCursor()
  end
end

SLASH_GUIDEME1 = "/gm"
SlashCmdList.GUIDEME = function(input)
  local command = (input or ""):match("^%s*(.-)%s*$"):lower()
  -- /gm talents <link>: import a build from a talent calculator link (Talents.lua).
  local link = (input or ""):match("^%s*%a+%s+(%S*/v%S+)")
  if link and (command:match("^talents%s") or command:match("^talentos%s")) then
    local _, message = ns.ImportTalentLink(link)
    ns.Print(message)
    return
  end
  -- /gm way 14 89 (or /gm gps): the arrow to those coordinates of your map (Where.lua).
  local wayArgs = command:match("^way%s+(.+)$") or command:match("^gps%s+(.+)$")
  if wayArgs or command == "way" or command == "gps" then
    ns.Print(ns.StartWay(wayArgs))
    return
  end

  if command == "" then
    ns.ToggleWindow()
  elseif command == "arrow" then
    ns.ToggleArrow()
  elseif command == "step" then
    ns.PrintStep(true)
  elseif command == "list" then
    ns.ToggleStepList()
  elseif command == "config" or command == "options" then
    ns.ToggleSettings()
  elseif command == "skip" then
    ns.SkipCurrentQuest()
  elseif command == "reset" then
    ns.ResetSkippedQuests()
  elseif command == "talents" or command == "talentos" then
    ns.PrintTalentAdvice()
  elseif command == "audit" then
    ns.RunAudit()
  elseif command == "debug" then
    ns.RunDiagnostic()
  elseif command == "help" then
    ShowHelp()
  elseif ns.DevCommand and ns.DevCommand(command) then
    -- (development only, not in the published addon)
  else
    ns.Print(L.UNKNOWN_COMMAND:format(command))
    ShowHelp()
  end
end
