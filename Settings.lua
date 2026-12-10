-- guide.me: settings (account-wide, saved in GuideMeDB.settings).
-- The panel that edits them is SettingsPanel.lua.

local _, ns = ...

-- A gathering route's line on the maps (Markers.lua): the colours to choose from (the line's
-- texture is silver: the colour tints it) and its thickness in percent.
ns.ROUTE_LINE_CHOICES = { "silver", "yellow", "orange", "red", "green", "cyan", "blue", "purple" }
ns.ROUTE_LINE_COLORS = {
  silver = { 1, 1, 1 }, yellow = { 1, 0.86, 0.1 }, orange = { 1, 0.55, 0.12 }, red = { 1, 0.3, 0.3 },
  green = { 0.4, 0.95, 0.35 }, cyan = { 0.25, 0.9, 1 }, blue = { 0.4, 0.6, 1 }, purple = { 0.8, 0.45, 1 },
}
ns.ROUTE_LINE_WIDTH_MIN, ns.ROUTE_LINE_WIDTH_MAX, ns.ROUTE_LINE_WIDTH_STEP = 50, 300, 10

local DEFAULTS = {
  showLevelBar = false, -- your level and its bar
  showPace = false, -- XP per hour and time to the next level, under the level bar
  showZoneBar = true, -- how far you are in the guide
  showSuggestions = true, -- a dungeon and class quests worth doing, when a segment is done
  animations = true, -- ticks popping in, the next stop sliding in, bars filling up
  lockFrames = false, -- window, arrow and list can't be dragged
  windowAlpha = 100, -- the guide window's opacity, in percent (UI.lua; only that window)
  windowAlphaHover = true, -- with the mouse over the window, it comes back whole
  showMinimapButton = true,
  showArrow = true,
  arrowDocked = false, -- the arrow inside the guide window, under its title bar (Arrow.lua)
  showDistance = true,
  arrowTime = true, -- about how long it takes, after the distance under the arrow
  walkPaths = true, -- the arrow follows trails, passes and cave mouths (Paths.lua)
  arrowSize = 100, -- the arrow's pointer, in percent of its standard size
  arrowDistanceSize = 100, -- the distance under it ("12 m")
  arrowTextSize = 100, -- the text under the distance (where to go)
  arrowStyle = "triangle", -- the arrow's look: flat or 3D (ns.ARROW_STYLES, Themes.lua)
  theme = "grafite", -- the windows' colours (ns.THEMES, Themes.lua)
  font = "opensans", -- the windows' letters (ns.FONT_FACES, UI.lua; 22/11/2026)
  fontOutline = "none", -- an outline round the letters: none, thin, thick (ns.FONT_OUTLINES)
  mapPin = true, -- guide.me's dot and line on the world map
  minimapPin = true, -- guide.me's dot and line on the minimap
  routeLineColor = "silver", -- a gathering route's line on the maps (ns.ROUTE_LINE_COLORS, Markers.lua)
  routeLineWidth = 100, -- its thickness, in percent
  questMap = true, -- quest givers on the world map, and whether you can take their quests (QuestMap.lua)
  nameplateIcons = true, -- a quest mark on the nameplates of the monsters the stop asks for (Nameplates.lua)
  autoAccept = true, -- accept the current stop's quests when the NPC offers them (on since 13/11/2026)
  selectQuest = true, -- the stop's quest, selected in the game's quest log and tracker (AutoQuest.lua)
  autoTurnIn = true, -- turn in the current stop's quests when there is no reward to choose (on since 13/11/2026)
  itemButton = true, -- beside the window: the stop's quest item, to use (Buttons.lua)
  targetButton = true, -- beside the window: targets the stop's NPC or monsters (Buttons.lua)
  sellJunk = true, -- sell grey items at vendors (Vendor.lua)
  autoRepair = true, -- repair at vendors that can (Vendor.lua)
  bagWarning = true, -- a line in the stop when your bags are almost full (Vendor.lua)
  vendorPanel = true, -- under the vendor's window: what was sold, the guide's purchases, what is no use to you (VendorPanel.lua)
  keepQuestItems = true, -- items a quest of the guide still needs: tooltip line and bag mark (never sold either way)
  vendorOnWay = true, -- a vendor who repairs on the way when your gear is worn or your bags are full (Vendor.lua)
  deathSkip = true, -- dying as a shortcut when it saves a lot (never in Hardcore; Travel.lua)
  groupQuests = false, -- the elite quests for a group in the guides (quests[id].group)
  questDifficulty = true, -- how hard a quest is, under its line in the stop (quests[id].diff, UI.lua)
  holdEarly = true, -- a quest too early for your level waits while the visit has something else (Guide.lua)
  classTeleports = true, -- a mage's, druid's or shaman's teleports in the way (Travel.lua)
  groupSync = true, -- in a party, where the others are and who still needs a quest (Group.lua)
  groupShare = false, -- in a party, a row that shares the stop's quest with who doesn't have it (QuestCare.lua)
  questLogNotes = true, -- in the game's quest log, a line under each quest: what the guide still uses and what can go (QuestLogNotes.lua)
  autoFly = false, -- take the guide's flight as soon as the flight master's map opens (FlightMap.lua)
  leftoverItems = true, -- quest items left over from quests you have done, said in the stop (Vendor.lua)
  deleteJunkForLoot = false, -- full bags while looting a quest item or better gear: the cheapest grey item goes (Bags.lua; it deletes, so always off unless you turn it on)
  openContainers = true, -- clams, satchels and pouches opened on your next click or key press (Bags.lua)
  sortAmmo = true, -- partial stacks of the same ammo joined in a quiver or ammo pouch (Bags.lua)
  routeDungeons = true, -- the route sends you to dungeons where questing alone runs thin
  craftList = true, -- the crafting advisor's list itself; its switch under the window hides it
  craftAdvisor = true, -- beside the profession window, what to make to level it (Crafting.lua)
  craftShopping = true, -- beside the auction house, what the profession plans need (CraftPlan.lua)
  auctionFlip = true, -- beside the auction house, what is worth flipping, and the notebook (Auction.lua)
  trainerAdvisor = true, -- your class trainer when there is something new to learn (Trainer.lua)
  talentAdvisor = true, -- the next talent point in the window and framed in the talent window
  talentList = true, -- the build's list beside the talent window (its switch is on the window's bottom bar)
  itemAdvisor = true, -- items better for you: tooltip line, vendor and quest reward frames (ItemScore.lua)
}

-- The arrow's sizes (Arrow.lua): percent from MIN to MAX, in steps of STEP. They only change
-- how the arrow looks, so the guide isn't worked out again when they move.
ns.ARROW_SIZE_KEYS = { arrowSize = true, arrowDistanceSize = true, arrowTextSize = true }
ns.ARROW_SIZE_MIN, ns.ARROW_SIZE_MAX, ns.ARROW_SIZE_STEP = 50, 200, 5
-- The guide window's opacity (UI.lua): percent from MIN to 100, in steps of STEP. Below MIN the
-- window would be hard to find again.
ns.WINDOW_ALPHA_MIN, ns.WINDOW_ALPHA_STEP = 20, 5

-- Options that are no longer a choice (05/12/2026, the user): the end-of-segment suggestions, the
-- bag and leftover-item lines and the item advisor are always on; the auction tool is put away
-- (its files are not loaded) until it comes back better thought out. What was saved is ignored.
local FORCED = {
  showSuggestions = true, bagWarning = true, leftoverItems = true, itemAdvisor = true, auctionFlip = false,
  animations = true, -- (05/12/2026, the user: always on, no switch)
  showMinimapButton = true, -- (05/12/2026, the user: always there, no switch)
  showDistance = true, mapPin = true, minimapPin = true, -- (05/12/2026: always, no switch)
  walkPaths = true, classTeleports = true, deathSkip = true, -- (05/12/2026: the guide's shortcuts, always)
  -- (05/12/2026, the user: no route switches. Quests too early wait and the difficulty line
  -- shows, always; dungeons are not sent by the route any more, only offered at a finished zone
  -- guide, beside the next segment: state.nextDungeon in Guide.lua)
  holdEarly = true, questDifficulty = true, routeDungeons = false,
}

local listeners = {}

function ns.GetSetting(key)
  if FORCED[key] ~= nil then return FORCED[key] end
  local saved = ns.db and ns.db.settings and ns.db.settings[key]
  if saved == nil then return DEFAULTS[key] end
  return saved
end

function ns.SetSetting(key, value)
  ns.db.settings = ns.db.settings or {}
  ns.db.settings[key] = value
  for _, fn in ipairs(listeners) do fn(key, value) end
end

-- fn(key, value) runs after any setting changes.
function ns.OnSettingChanged(fn)
  listeners[#listeners + 1] = fn
end

-- "230 jardas" / "210 m", or nil when the distance is turned off.
function ns.FormatDistance(yards)
  if not yards or not ns.GetSetting("showDistance") then return nil end
  -- The unit each language of the game uses (05/12/2026, the user asked for it by language, no
  -- switch): English says yards, the others metres, with the same number, as the game's own
  -- texts do ("40 yd range", "Alcance de 40 m", "40 Meter Reichweite").
  return ns.L.UI_DISTANCE:format(math.floor(yards + 0.5))
end
