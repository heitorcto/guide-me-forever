-- guide.me: /gm debug checks the Forever client's API and saves the results
-- in GuideMeDB.diagnostics, so they can be read outside the game in
-- WTF/Account/<account>/SavedVariables/GuideMe.lua.

local _, ns = ...
local L, Api = ns.L, ns.Api

local RED = "|cffff5555"
local GREEN = "|cff55ff55"
local GRAY = "|cff999999"
local END = "|r"

local MAX_LISTED_QUESTS = 5

local function percent(value)
  if not value then return "?" end
  return string.format("%.1f", value * 100)
end

local function via(source)
  return GRAY .. "(" .. L.DEBUG_VIA .. " " .. (source or L.DEBUG_MISSING) .. ")" .. END
end

local function yesNo(value)
  if value == nil then return "?" end
  return value and L.YES or L.NO
end

-- Runs one part of the diagnostic. An error in one part must not stop the others.
local function section(report, key, fn)
  local ok, err = pcall(fn)
  if not ok then
    report.errors[key] = tostring(err)
    ns.Print(RED .. key .. ": " .. L.DEBUG_ERROR .. " - " .. tostring(err) .. END)
  end
end

function ns.RunDiagnostic()
  local report = {
    time = date("%Y-%m-%d %H:%M:%S"),
    functions = {},
    errors = {},
  }

  -- Saved before anything runs, so partial results survive an error.
  if ns.db then
    ns.db.diagnostics[Api.GetCharacterKey()] = report
  end

  ns.Print(L.DEBUG_TITLE)

  -- Which of the APIs guide.me uses exist in this client.
  section(report, "functions", function()
    local available, missing = 0, {}
    for _, name in ipairs(Api.FUNCTIONS) do
      local exists = Api.Lookup(name) ~= nil
      report.functions[name] = exists
      if exists then
        available = available + 1
      else
        missing[#missing + 1] = name
      end
    end
    ns.Print(L.DEBUG_FUNCTIONS .. ": " .. L.DEBUG_SUMMARY:format(available, #Api.FUNCTIONS))
    for _, name in ipairs(missing) do
      ns.Print("  " .. RED .. name .. END .. " " .. L.DEBUG_MISSING)
    end
  end)

  -- The theme and arrow style (Themes.lua): how many colour calls of guide.me's windows were
  -- caught, to see in the game whether the colour swap reaches them.
  section(report, "theme", function()
    local stats = ns.ThemeStats and ns.ThemeStats() or {}
    local _, style = ns.ArrowStyle()
    stats.arrowStyle = style
    report.theme = stats
  end)

  -- Texts the game stopped drawing (UI.lua, ns.RedrawTexts): those on screen now that measure
  -- nothing, and what the redraw found since the last time.
  section(report, "texts", function()
    report.texts = ns.TextsReport and ns.TextsReport() or {}
  end)

  section(report, "client", function()
    local client = Api.GetClientInfo()
    report.client = client
    ns.Print(("%s: %s (build %s, interface %s) - %s: %s"):format(
      L.DEBUG_CLIENT, tostring(client.version), tostring(client.build),
      tostring(client.interface), L.DEBUG_LOCALE, tostring(client.locale)))
  end)

  section(report, "player", function()
    local player = Api.GetPlayerInfo()
    report.player = player
    ns.Print(("%s: %s (%s) - %s %s %s %s, %s"):format(
      L.DEBUG_PLAYER, tostring(player.name), tostring(player.realm),
      L.DEBUG_LEVEL, tostring(player.level), tostring(player.raceName),
      tostring(player.className), tostring(player.faction)))
  end)

  section(report, "map", function()
    local mapID, mapSource = Api.GetPlayerMapID()
    local info = Api.GetMapInfo(mapID) or {}
    local zone, subzone = Api.GetZoneText()
    local x, y, positionSource = Api.GetPlayerPosition(mapID)
    report.map = {
      mapID = mapID,
      name = info.name,
      mapType = info.mapType,
      parentMapID = info.parentMapID,
      zone = zone,
      subzone = subzone,
      x = x,
      y = y,
      mapSource = mapSource,
      positionSource = positionSource,
    }
    ns.Print(("%s: %s %s, %s %s, %s %s %s"):format(
      L.DEBUG_MAP, tostring(mapID), tostring(info.name),
      L.DEBUG_TYPE, tostring(info.mapType),
      L.DEBUG_PARENT, tostring(info.parentMapID), via(mapSource)))
    ns.Print(("  %s: %s / %s"):format(L.DEBUG_ZONE, tostring(zone), tostring(subzone)))
    ns.Print(("%s: %s, %s %s"):format(L.DEBUG_POSITION, percent(x), percent(y), via(positionSource)))
    ns.RecordCurrentMap()
  end)

  section(report, "questLog", function()
    local quests, source = Api.GetQuestLogQuests()
    report.questLog = quests
    report.questLogSource = source
    ns.Print(("%s: %d %s"):format(L.DEBUG_QUEST_LOG, #quests, via(source)))
    for i = 1, math.min(#quests, MAX_LISTED_QUESTS) do
      local q = quests[i]
      local ready = q.isComplete and (" " .. GREEN .. L.DEBUG_READY .. END) or ""
      ns.Print(("  [%s] %s (%s %s)%s"):format(
        tostring(q.questID), tostring(q.title), L.DEBUG_LEVEL, tostring(q.level), ready))
    end
    if #quests > MAX_LISTED_QUESTS then
      ns.Print(("  ... +%d"):format(#quests - MAX_LISTED_QUESTS))
    end
    -- Each of the game's answers to "ready to turn in?" and the objectives, per quest: on
    -- Forever the tracker once said ready while the guide still saw 9/10.
    report.questReady = {}
    for _, q in ipairs(quests) do
      if q.questID then report.questReady[q.questID] = Api.QuestReadySignals(q.questID) end
    end
    -- Where the game marks each quest on the map (C_QuestLog.GetQuestsOnMap): the arrow
    -- follows it when the data has no place for a quest.
    report.questMarksAPI = Api.Lookup("C_QuestLog.GetQuestsOnMap") ~= nil
    report.questMarks = {}
    for _, q in ipairs(quests) do
      local mark = q.questID and ns.FindGameMark(q.questID, nil)
      if mark then
        report.questMarks[q.questID] = { map = mark.mapID, x = tonumber(percent(mark.x)), y = tonumber(percent(mark.y)) }
      end
    end
  end)

  section(report, "completed", function()
    local ids, source = Api.GetCompletedQuestIDs()
    report.completedQuestIDs = ids
    report.completedSource = source
    ns.Print(("%s: %d %s"):format(L.DEBUG_COMPLETED, #ids, via(source)))

    -- Cross-check one completed quest with the other APIs:
    -- the flag should say "yes" and the name should come in the client's language.
    local sampleID = ids[#ids]
    if sampleID then
      local flagged, flagSource = Api.IsQuestCompleted(sampleID)
      local name, nameSource = Api.GetQuestName(sampleID)
      report.completedCheck = {
        questID = sampleID,
        flagged = flagged,
        flagSource = flagSource,
        name = name,
        nameSource = nameSource,
      }
      ns.Print(("  %s: [%d] %s %s"):format(L.DEBUG_CHECK, sampleID, tostring(name or "?"), via(nameSource)))
      ns.Print(("  %s: %s %s"):format(L.DEBUG_FLAGGED, yesNo(flagged), via(flagSource)))
    end
  end)

  section(report, "navigation", function()
    local info = ns.MarkerDebugInfo()
    report.navigation = info
    if not info.hasTarget then
      ns.Print(("%s: %s"):format(L.DEBUG_NAVIGATION, L.NO))
      return
    end
    ns.Print(("%s: map %s (%.3f, %.3f), %s %s / %s %s, yards: %s"):format(
      L.DEBUG_NAVIGATION, tostring(info.mapID), info.x or -1, info.y or -1,
      "N", tostring(info.dNorth and math.floor(info.dNorth)), "W",
      tostring(info.dWest and math.floor(info.dWest)), yesNo(info.inYards)))
    ns.Print(("  %s: %s yd, %s px, %s %s, %s %s"):format(
      L.DEBUG_MINIMAP, tostring(math.floor(info.minimapRadiusYards or 0)),
      tostring(math.floor(info.minimapWidth or 0)), L.DEBUG_ROTATING, yesNo(info.minimapRotating),
      L.DEBUG_PIN_SHOWN, yesNo(info.minimapPinShown)))
  end)

  -- Heights (Heights.lua): whether the client gives yours (UnitPosition's third value; 0 = no),
  -- the step's target's, and the floor between you.
  section(report, "heights", function()
    if not ns.HeightDebugInfo then return end
    local info = ns.HeightDebugInfo()
    report.heights = info
    local function n(v) return v and ("%.1f"):format(v) or "-" end
    local pos = info.unitPosition or {}
    ns.Print(("%s: UnitPosition %s %s %s, %s %s, %s %s, %s %s"):format(L.DEBUG_HEIGHT,
      n(pos.y), n(pos.x), n(pos.z), "game", yesNo(info.gameHeight ~= nil),
      "you", info.you and (n(info.you.z) .. " " .. info.you.source) or "-",
      "step", info.target and (n(info.target.z) .. " " .. info.target.source) or "-"))
    ns.Print(("  floor %s, passage %s, stairs %d, indoors %s"):format(
      info.floor and (info.floor.dir .. " " .. n(info.floor.dz)) or "-",
      info.passage and info.passage.kind or "-", info.stairs or 0, yesNo(info.indoors)))
    -- Followed over the floors (Floors.lua) and the game's navigation (C_Navigation).
    local track, nav = info.track or {}, info.navigation or {}
    ns.Print(("  track: area %s, %s %s, cell %s; C_Navigation %s %s, flat %s"):format(
      tostring(track.area or "-"), n(track.z), tostring(track.how or "-"), table.concat(track.cell or {}, " / "),
      yesNo(nav.exists), n(nav.distance), n(nav.flat)))
  end)

  section(report, "travel", function()
    local info = ns.TravelDebugInfo()
    report.travel = info
    ns.Print(("%s: %d + %d / %d, %s: %s, %s: %ds"):format(
      L.DEBUG_TRAVEL, info.knownFlights, info.extraFlights, info.dataFlights,
      "bind", tostring(info.bind), "hearth", math.floor(info.hearthCooldown or 0)))
    -- The hearthstone button in the arrow's place (Arrow.lua).
    local button = ns.HearthButtonDebugInfo and ns.HearthButtonDebugInfo()
    if button then
      report.travel.hearthButton = button
      ns.Print(("  %s: %s, %s %s, %s %s"):format("hearth button", tostring(button.place),
        "shown", yesNo(button.shown), "combat", yesNo(button.combat)))
    end
  end)

  -- The segment's fat (Guide.lua, Fat): the XP still missing to its last level, what the
  -- quests left give, the extras shown, and the ways to the level it offers (LevelOptions).
  section(report, "fat", function()
    local state = ns.current
    local guide = state and state.guide
    if not (guide and state.fat) then return end
    local options = {}
    for i, option in ipairs(state.levelOptions or {}) do
      options[i] = { kind = option.kind, guide = option.guide.id, quests = option.quests, xp = option.xp, minutes = option.minutes }
    end
    report.fat = {
      guide = guide.id, entryLevel = guide.entryLevel, exitLevel = guide.exitLevel,
      need = state.fat.need, coming = state.fat.coming, short = state.fat.short, extras = state.fat.extras,
      levelStep = state.step and state.step.action == "level" or false,
      levelChoice = state.levelChoice or false, levelOptions = options,
    }
  end)

  -- Quests too early for you now (Guide.lua, EarlyHold): the step put off, the visit's steps that
  -- wait (with the level each is safe from) and the line the stop has as the one to do now.
  section(report, "early", function()
    local state = ns.current
    local guide = state and state.guide
    if not (guide and (state.held or state.earlyLater)) then return end
    local held = {}
    for i in pairs(state.held or {}) do
      local step = guide.steps[i]
      held[#held + 1] = { index = i, quest = step and step.quest, safe = step and step.safe }
    end
    table.sort(held, function(a, b) return a.index < b.index end)
    report.early = { guide = guide.id, level = Api.GetPlayerLevel(), putOff = state.earlyLater, shown = state.index, held = held }
  end)

  -- Talents: where they were read (C_Traits in Forever, GetTalentInfo in Classic), points to
  -- spend (and which API told it), how many talents of each of our trees the game has, the
  -- build followed, the talent window, the next point and whether its button was found.
  section(report, "talents", function()
    local info = ns.TalentDebugInfo()
    report.talents = info
    ns.Print(("%s: %s, %s free %s, talents %s, %s"):format(
      L.DEBUG_TALENTS, tostring(info.source), tostring(info.unspent), via(info.unspentSource),
      info.matched, tostring(info.build)))
    ns.Print(("  %s (%s), next: %s%s%s, list %s%s"):format(
      tostring(info.frame), tostring(info.open), tostring(info.advice),
      info.nextLevel and (", level " .. info.nextLevel) or "",
      info.button and (", button " .. info.button) or "",
      info.list, info.listToggle and (" (switch: " .. info.listToggle .. ")") or ""))
  end)

  -- Items: the spec they are weighed for, how the tooltips are hooked, what you wear with
  -- the game's stat names and our score, and stat names we don't use (ItemScore.lua). Also the
  -- weights the player changed in the Items tab (custom: they count for this spec now;
  -- myWeights: every one, by class and spec).
  section(report, "items", function()
    local info = ns.ItemDebugInfo()
    report.items = info
    ns.Print(("%s: %s (%s, %s), %s %s, %d, %s"):format(L.DEBUG_ITEMS, tostring(info.specName),
      tostring(info.spec), tostring(info.specSource), L.DEBUG_VIA, tostring(info.tooltip), info.count or 0,
      #info.unknown > 0 and table.concat(info.unknown, " ") or "-"))
    local bags = info.bags or {}
    ns.Print(("  bags: %s, %s/%s%s"):format(tostring(bags.hook), tostring(bags.marked), tostring(bags.buttons),
      bags.error and (", " .. bags.error) or ""))
    local mine = {}
    for key, weights in pairs(info.myWeights or {}) do
      local stats = {}
      for stat, weight in pairs(weights) do stats[#stats + 1] = stat .. "=" .. tostring(weight) end
      table.sort(stats)
      mine[#mine + 1] = key .. " (" .. table.concat(stats, " ") .. ")"
    end
    table.sort(mine)
    ns.Print(("  weights: %s%s"):format(info.custom and "yours" or "the spec's",
      #mine > 0 and (", " .. table.concat(mine, "; ")) or ""))
  end)

  -- Faction data: which files of the faction's guides were compiled (ns.FactionData in
  -- Locales.lua), so a character with no guide can be told apart from one with no files.
  section(report, "factionData", function()
    report.factionData = { faction = Api.GetPlayerFaction(), loaded = ns.factionDataLoaded, guides = #ns.guides }
    ns.Print(("faction: %s, %d files, %d guides"):format(tostring(Api.GetPlayerFaction()),
      #(ns.factionDataLoaded or {}), #ns.guides))
  end)

  -- Class trainer: the level you trained at, what is due, the levels learned at trainers and
  -- the last trainer window read (Trainer.lua).
  section(report, "trainer", function()
    local info = ns.TrainerDebugInfo()
    report.trainer = info
    local due = info.due
    ns.Print(("%s: %s, %s, %d, %s"):format(L.DEBUG_TRAINER, tostring(info.trainedLevel),
      due and ("since " .. due.since) or "-", info.trainers or 0, tostring(info.learnedLevels or "-")))
  end)

  -- Quest map: the marks on the world map shown last (QuestMap.lua).
  section(report, "questMap", function()
    local info = ns.QuestMapDebugInfo()
    report.questMap = info
    ns.Print(("%s: %s, map %s, %d marks, %d/%d/%d/%d, green %s"):format(L.DEBUG_QUEST_MAP,
      yesNo(info.enabled), tostring(info.mapID), info.pins or 0, info.take or 0, info.handIn or 0,
      info.later or 0, info.done or 0, tostring(info.greenRange)))
  end)

  -- Curiosidades: how many facts and read, and the place recognized here.
  section(report, "trivia", function()
    if not ns.TriviaDebugInfo then return end -- (the Curiosidades left on 05/12/2026)
    local info = ns.TriviaDebugInfo()
    report.trivia = info
    ns.Print(("%s: %d / %d, %s: %s (%d)"):format(
      L.TAB_TRIVIA, info.read, info.total, L.DEBUG_ZONE, tostring(info.place), info.placeFacts))
  end)

  -- The quest item and target buttons beside the window (Buttons.lua), and the last vendor
  -- visit, the free bag slots, the gear's wear and a vendor on the way (Vendor.lua), with the
  -- panel under the vendor's window and the marks in the bags (VendorPanel.lua).
  section(report, "helpers", function()
    local buttons, vendor = ns.StepButtonsDebugInfo(), ns.VendorDebugInfo()
    vendor.panel = ns.VendorPanelDebugInfo and ns.VendorPanelDebugInfo()
    report.helpers = { buttons = buttons, vendor = vendor, restedXP = Api.GetRestedXP(), moveSpeed = Api.GetMoveSpeed(),
      group = ns.GroupDebugInfo and ns.GroupDebugInfo(), professions = ns.ProfessionDebugInfo and ns.ProfessionDebugInfo(),
      craft = ns.CraftDebugInfo and ns.CraftDebugInfo(),
      -- (18/11/2026: the "Onde fica" trip, and the monsters marked on their nameplates)
      where = ns.WhereDebugInfo and ns.WhereDebugInfo(),
      nameplates = ns.NameplateWanted and { on = ns.GetSetting("nameplateIcons"), wanted = ns.NameplateWanted() } }
    ns.Print(("helpers: item %s, target %s, bags %s free, sold %d"):format(tostring(buttons.item),
      tostring(buttons.target), tostring(vendor.freeSlots), vendor.sold or 0))
  end)

  -- Flips at the auction house (Auction.lua): the newer house's API, the last read of each house,
  -- what the list shows, the watch, a purchase going on and the notebook.
  section(report, "auction", function()
    if not ns.AuctionDebugInfo then return end -- (the auction tool is off for now, 05/12/2026)
    local info = ns.AuctionDebugInfo()
    info.panel = ns.AuctionPanelDebugInfo and ns.AuctionPanelDebugInfo()
    report.auction = info
    ns.Print(("auction: api %s, %s, %s auctions, %d worth it / %d gamble / %d no risk, notebook %d open, %d closed"):format(
      tostring(info.modern), tostring(info.phase), tostring(info.auctions or "-"), info.rows.flip or 0, info.rows.bet or 0,
      info.rows.vendor or 0, info.ledgerOpen or 0, info.flips or 0))
  end)

  -- The quest log's care (QuestCare.lua): how full the log is (and what the client says it holds),
  -- failed quests, what the window offered to abandon or share; and whether the guide flies by itself.
  section(report, "questCare", function()
    local info = ns.QuestCareDebugInfo()
    info.autoFly = ns.GetSetting("autoFly")
    info.gossipOptions = Api.Lookup("C_GossipInfo.GetOptions") ~= nil
    report.questCare = info
    ns.Print(("quest log: %s/%s (client %s), failed %d, abandon %s, share %s"):format(tostring(info.count),
      tostring(info.max), tostring(info.gameMax), #info.failed, yesNo(info.canAbandon), yesNo(info.canShare)))
  end)

  -- What your kills give (Loot.lua): how kills were seen (the combat log or the units on screen),
  -- the mobs and the item pairs measured, and the quest items wanted now.
  section(report, "loot", function()
    local info = ns.LootDebugInfo()
    report.loot = info
    ns.Print(("loot: combat log %s, %d kills (%d log, %d units), %d drops, %d mobs, %d mob-item pairs"):format(
      yesNo(info.combatLog), info.kills, info.viaLog, info.viaPoll, info.drops, info.mobs, info.pairs))
  end)

  -- Where every zone sits, in yards and on Azeroth's map (947), for the tools that trace the
  -- walking paths on the map's art outside the game. The same for every character:
  -- GuideMeDB.mapRects. Nothing in the chat.
  section(report, "mapRects", function()
    local WORLD = 947
    local rects = { time = report.time, maps = {} }
    rects.art = { Api.GetMapArtSize(WORLD) }
    for _, continent in ipairs({ 1414, 1415 }) do
      local list = { continent }
      for _, id in ipairs(Api.GetZoneMaps(continent) or {}) do list[#list + 1] = id end
      for _, id in ipairs(list) do
        local n0, w0, c0 = Api.MapToWorld(id, 0, 0)
        local n1, w1 = Api.MapToWorld(id, 1, 1)
        local l, r, t, b = Api.GetMapRectOnMap(id, WORLD)
        local info = Api.GetMapInfo(id)
        rects.maps[id] = {
          name = info and info.name, parent = info and info.parentMapID, continent = c0,
          yards = n0 and n1 and { n0, w0, n1, w1 } or nil,
          world = l and { l, r, t, b } or nil,
        }
      end
    end
    if ns.db then ns.db.mapRects = rects end
  end)

  report.finished = true
  ns.Print(GRAY .. L.DEBUG_SAVED .. END)
end

-- Remembers every map the player enters, so the Forever map IDs
-- (Riverglades, Mount Hyjal...) can be compared with the quest database later.
function ns.RecordCurrentMap()
  if not ns.db then return end
  local mapID = Api.GetPlayerMapID()
  if not mapID then return end

  local info = Api.GetMapInfo(mapID) or {}
  local zone = Api.GetZoneText()
  local entry = ns.db.maps[mapID] or {}
  entry.name = info.name
  entry.mapType = info.mapType
  entry.parentMapID = info.parentMapID
  entry.zone = zone
  entry.lastSeen = date("%Y-%m-%d %H:%M:%S")
  entry.visits = (entry.visits or 0) + 1
  ns.db.maps[mapID] = entry
end
