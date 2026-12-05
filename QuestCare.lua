-- guide.me: caring for the quest log (14/11/2026, pedido do usuário). In the window, as rows under
-- the stop like the talent's and the trainer's; nothing in the chat, nothing done without a click.
--   failed  a quest of the stop failed (an escort that died, a timer that ran out): the stop says so
--           and a row abandons it, after the game's own "Abandon?" box. The guide then goes back to
--           whoever gives it, to take it again (Guide.lua, RetakeFailed).
--   full    the log almost full (Forever's holds 40, the user said; the client may say 20, as
--           Classic's): a row offers to abandon a quest the guide has no more use for (a failed one,
--           then a grey one, then one your leveling ahead never asks for). Without one, the row only
--           says the log is full, and a click opens the game's log.
--   share   in a party, with the option groupShare (off by default): a quest of the stop in your log
--           that a party member who also uses guide.me doesn't have (Group.lua) is shared with a click.
-- And what the guide says of each quest of your log from the step you are on (ns.QuestLogVerdict):
-- the full log's row offers the ones it has no use for, and the game's own quest log shows a line
-- under each quest (QuestLogNotes.lua).

local _, ns = ...
local L, Api = ns.L, ns.Api

local LOG_MAX = 40 -- what Forever's log holds; the client's own number counts when it is larger
local LOG_FREE_WARN = 2 -- free places left when the row comes up (or fewer than the stop picks up)
local SHARE_WAIT = 60 -- seconds after sharing a quest before offering it again
local TIP_CANDIDATES = 5

-- Failed ---------------------------------------------------------------------------------------

-- The step of the guide that picks a quest up: its index, or nil.
local function GiverStep(guide, questID)
  for i, step in ipairs(guide.steps) do
    if step.action == "accept" and step.quest == questID then return i end
  end
  return nil
end

-- A quest of the stop that failed: { quest, title, giver (the name of who gives it, or nil) }, or nil.
function ns.FailedInStop(guide, state)
  local stop = state.stop
  if not (guide and stop) then return nil end
  for i = stop.first, stop.last do
    local step = guide.steps[i]
    local questID = step and step.quest
    if questID and step.action ~= "accept" and Api.IsQuestFailed(questID) then
      local giver = GiverStep(guide, questID)
      local name = giver and ns.StepTargetName and ns.StepTargetName(guide, guide.steps[giver])
      return { quest = questID, title = ns.QuestTitle(guide, questID), giver = name ~= "?" and name or nil }
    end
  end
  return nil
end

-- What the guide says of each quest of your log (22/11/2026, the user: "você não entregou isso
-- aqui até agora, desiste, não vai nos próximos passos do guia"; only to tell, never on its own) -

-- Where your leveling is: the guide you follow and, when it is on your way (ns.LevelingPath), its
-- place there. Following a dungeon's, a class's or a profession's guide (or none), the leveling
-- guide you followed last, else the visit of your level.
local function PathPosition(state, path)
  local guide = state.guide
  local function IndexOf(id)
    if not id then return nil end
    for i, item in ipairs(path) do
      if item.id == id or item.dungeon == id then return i end
    end
    return nil
  end
  local at = guide and IndexOf(guide.id)
  if at then return at, true end
  at = IndexOf(ns.charDB and ns.charDB.lastGuide)
  if at then return at, false end
  local level = Api.GetPlayerLevel() or 1
  for i, item in ipairs(path) do
    if not item.dungeon then
      local _, exit = ns.ShownLevels(item)
      if (exit or 0) >= level then return i, false end
    end
  end
  return #path + 1, false
end

-- The guide of a place of the way: the visit itself, or the dungeon guide of a dungeon run.
local function PathGuide(item)
  if item.dungeon then return ns.GuideByID(item.dungeon) end
  return item
end

-- What the guides have of each quest, from where you are on: worked out again when the guide,
-- its first step to do or the guides change (the log is read at every look, this is not).
--   ahead[q]   the first guide after this one on your way with a step for q
--   behind[q]  the last guide before this one on your way with a step for q
--   opens[q]   a quest ahead (the rest of this guide, or the guides after it) that needs q first
--   other[q]   a dungeon guide, your class's guide or a special guide with q
local aheadCache
local function Ahead(state)
  local guide = state.guide
  local key = table.concat({ guide and guide.id or "-", tostring(state.firstPending or state.index),
    #state.pending, #(ns.guides or {}), Api.GetPlayerRaceID() or 0 }, ":")
  if aheadCache and aheadCache.key == key then return aheadCache end
  local info = { key = key, ahead = {}, behind = {}, opens = {}, other = {} }
  local function Needs(g, questID, quest)
    for _, pre in ipairs(quest.pre or {}) do
      if not info.opens[pre] then info.opens[pre] = { guide = g, quest = questID } end
    end
    for _, pre in ipairs(quest.preAny or {}) do
      if not info.opens[pre] then info.opens[pre] = { guide = g, quest = questID } end
    end
  end
  local path = ns.LevelingPath and ns.LevelingPath() or {}
  local at, onPath = PathPosition(state, path)
  -- (following a guide on your way, its own steps say what is ahead; else that place counts whole)
  for i = onPath and at + 1 or at, #path do
    local g = PathGuide(path[i])
    if g then
      for _, step in ipairs(g.steps or {}) do
        if step.quest and not info.ahead[step.quest] then info.ahead[step.quest] = g end
      end
      for id, quest in pairs(g.quests or {}) do Needs(g, id, quest) end
    end
  end
  for i = 1, math.min(at - 1, #path) do
    local g = PathGuide(path[i])
    if g then
      for _, step in ipairs(g.steps or {}) do
        if step.quest then info.behind[step.quest] = g end
      end
    end
  end
  -- (the rest of the guide you follow: the quests of the steps still to do, and what they need)
  if guide and guide.steps and state.status then
    for i, step in ipairs(guide.steps) do
      local quest = step.quest and guide.quests and guide.quests[step.quest]
      if quest and state.status[i] ~= ns.DONE then Needs(guide, step.quest, quest) end
    end
  end
  local classToken = Api.GetPlayerClassToken()
  for _, g in ipairs(ns.guides or {}) do
    if g.kind == "dungeon" or g.kind == "extra" or g.kind == "reputation" or (g.kind == "class" and g.class == classToken) then
      for id in pairs(g.quests or {}) do
        if not info.other[id] then info.other[id] = g end
      end
    end
  end
  aheadCache = info
  return info
end

-- Who takes a quest back and where, for a quest ready to hand in: the guides' hand-in step, else
-- the quest map's data. "Cirurgião Groy", "Pântano Vadeoso", its map (or nil, nil, nil). Kept per
-- quest (the guides are searched once).
local handIns = {}
local function HandInPlace(questID)
  local kept = handIns[questID]
  if kept then return kept[1], kept[2], kept[3] end
  local name, zone, map
  for _, g in ipairs(ns.guides or {}) do
    for _, step in ipairs(g.steps or {}) do
      if not map and step.action == "turnin" and step.quest == questID and (step.npc or step.object) then
        name = ns.StepTargetName and ns.StepTargetName(g, step)
        if name == "?" then name = nil end
        map = step.map or g.mapID
      end
    end
    if map then break end
  end
  if not map then
    local data = ns.questMapData
    local quest = data and data.quests and data.quests[questID]
    local npc = quest and quest.t and quest.t[1]
    local entry = npc and data.npcs and data.npcs[npc]
    if entry then
      local learned = ns.LearnedNames and ns.LearnedNames("npcNames")
      name = (learned and learned[npc]) or ns.Localized(entry[1])
      for mapID in pairs(entry[2] or {}) do
        map = mapID
        break
      end
    end
  end
  zone = map and ns.ZoneName(map) or nil
  if map then handIns[questID] = { name, zone, map } end
  return name, zone, map
end

-- The verdict on one quest of your log, from where you are in the guide:
--   { kind, go (true when the guide has no more use for it), ready, text (the line), tip (more) }
-- kind: "here" (a step of the guide you follow still to do), "ahead" (a guide after it on your
-- way), "opens" (a quest ahead needs it first), "dungeon", "class", "extra", "failed", "skipped"
-- (you skipped it in the guide), "grey", "behind" (the guide passed it: in this guide before
-- where you are, or in an earlier visit), "unused" (no guide has it). A quest ready to hand in that
-- the guide has no more use for says so (ready = true): handing it in still gives XP; with who takes
-- it back in the zone you are in, it is "readyHere", one to hand in and not to abandon.
local KEPT = { here = true, ahead = true, opens = true, dungeon = true, class = true, extra = true }
-- (a step skipped for these never comes back: the guide won't ask for it, even ahead)
local NEVER_BACK = { skippedByYou = true, rival = true, noSkill = true, trivial = true }
function ns.QuestLogVerdict(questID, logQuest, state)
  state = state or ns.current
  if not (questID and state) then return nil end
  local info = Ahead(state)
  local guide = state.guide
  local level = Api.GetPlayerLevel() or 1
  local green = Api.GetQuestGreenRange(level) or 8
  local questLevel = logQuest and logQuest.level or 0
  local grey = questLevel > 0 and level - questLevel > green
  local ready = Api.IsQuestReady(questID)
  local v = { quest = questID }

  if (logQuest and logQuest.failed) or Api.IsQuestFailed(questID) then
    v.kind, v.go = "failed", true
    v.text = L.QLOG_FAILED
    return v
  end
  -- The guide you follow: a step still to do (pending, or one that waits for something that
  -- comes: your level, the objectives of a quest whose turn is ahead) keeps it; one you skipped,
  -- or one it passed, doesn't.
  local hereStep, skipped, behindHere
  -- (where the guide is: its first step still to do; a guide with none left has nothing ahead)
  local from = math.min(state.pending and state.pending[1] or math.huge, state.firstPending or math.huge)
  if from == math.huge then from = guide and guide.steps and #guide.steps + 1 or 1 end
  if guide and guide.steps and state.status and guide.kind ~= "profession" then
    for i, step in ipairs(guide.steps) do
      if step.quest == questID then
        local status, why = state.status[i], state.reason and state.reason[i]
        if status == ns.SKIPPED and why == "skippedByYou" then
          skipped = true
        elseif status == ns.PENDING or (status == ns.SKIPPED and i >= from and not NEVER_BACK[why]) then
          hereStep = hereStep or i
        elseif status == ns.SKIPPED then
          behindHere = true
        end
      end
    end
  end
  if hereStep then
    v.kind = "here"
    local number = state.stopOf and state.stopOf[hereStep]
    local shown = number and ns.StopNumber and ns.StopNumber(state, number)
    v.text = shown and L.QLOG_HERE:format(shown) or L.QLOG_HERE_PLAIN
  elseif info.ahead[questID] then
    v.kind = "ahead"
    v.text = L.QLOG_AHEAD:format(ns.GuideTitle(info.ahead[questID]))
  elseif info.opens[questID] then
    local opens = info.opens[questID]
    v.kind = "opens"
    v.text = L.QLOG_OPENS:format(ns.QuestTitle(opens.guide, opens.quest))
  elseif info.other[questID] and not grey then
    local g = info.other[questID]
    v.kind = g.kind == "dungeon" and "dungeon" or g.kind == "class" and "class" or "extra"
    if v.kind == "dungeon" then
      v.text = L.QLOG_DUNGEON:format(ns.GuideTitle(g))
    elseif v.kind == "class" then
      v.text = L.QLOG_CLASS
    else
      v.text = L.QLOG_EXTRA:format(ns.GuideTitle(g))
    end
  elseif skipped then
    v.kind, v.go, v.text = "skipped", true, L.QLOG_SKIPPED
  elseif grey then
    v.kind, v.go, v.text = "grey", true, L.QLOG_GREY
  elseif behindHere or info.behind[questID] then
    v.kind, v.go = "behind", true
    local g = behindHere and guide or info.behind[questID]
    v.text = L.QLOG_BEHIND:format(ns.GuideTitle(g))
  else
    v.kind, v.go, v.text = "unused", true, L.QLOG_UNUSED
  end
  if v.go and ready and v.kind ~= "failed" then
    -- (it still gives XP: hand it in if you pass by, else it can go; with who takes it back in the
    -- zone you are in, it is one to hand in, not to abandon: "readyHere")
    v.ready = true
    local who, zone, map = HandInPlace(questID)
    local here = Api.GetPlayerMapID()
    if who and zone and map and here and (here == map or ns.IsMapInside(here, map)) then
      v.kind, v.go = "readyHere", false
      v.text = L.QLOG_READY_HERE:format(who, zone)
    elseif who and zone then
      v.text = L.QLOG_READY:format(who, zone)
    elseif who or zone then
      v.text = L.QLOG_READY:format(who or "?", zone or "?")
    else
      v.text = L.QLOG_READY_PLAIN
    end
  end
  v.kept = KEPT[v.kind] or false
  return v
end

-- Every quest of your log with its verdict, in the log's order: array of { quest, title, level,
-- verdict }.
function ns.QuestLogVerdicts(state)
  local list = {}
  for _, quest in ipairs((Api.GetQuestLogQuests())) do
    local id = quest.questID
    local verdict = id and ns.QuestLogVerdict(id, quest, state)
    if verdict then
      list[#list + 1] = { quest = id, title = quest.title or Api.GetQuestName(id) or ("#" .. id),
        level = quest.level or 0, verdict = verdict }
    end
  end
  return list
end

-- A full log ----------------------------------------------------------------------------------

-- Quests of your log the guide can do without, best to abandon first: failed ones, grey ones (the
-- lowest first), then ones your leveling ahead never asks for (ns.QuestLogVerdict: skipped by you,
-- passed by the guide, in no guide). Never one of the stop, nor one ready to hand in (it still
-- gives XP). { quest, title, why = "failed"|"grey"|"unused" }.
local WHY_ORDER = { failed = 1, grey = 2, unused = 3 }
local WHY_OF = { failed = "failed", grey = "grey", skipped = "unused", behind = "unused", unused = "unused" }
local function Candidates(state)
  local guide = state.guide
  local inStop = {}
  if guide and state.stop then
    for i = state.stop.first, state.stop.last do
      local q = guide.steps[i] and guide.steps[i].quest
      if q then inStop[q] = true end
    end
  end
  local list = {}
  for _, quest in ipairs((Api.GetQuestLogQuests())) do
    local id = quest.questID
    if id and not inStop[id] and not quest.isComplete then
      local verdict = ns.QuestLogVerdict(id, quest, state)
      local why = verdict and verdict.go and not verdict.ready and WHY_OF[verdict.kind]
      if why then
        list[#list + 1] = { quest = id, title = quest.title or Api.GetQuestName(id) or ("#" .. id),
          why = why, level = quest.level or 0 }
      end
    end
  end
  table.sort(list, function(a, b)
    if a.why ~= b.why then return WHY_ORDER[a.why] < WHY_ORDER[b.why] end
    if a.level ~= b.level then return a.level < b.level end
    return a.quest < b.quest
  end)
  return list
end

-- The log close to full: { count, max, free, list }, or nil.
local function LogFull(state)
  local count, gameMax = Api.GetQuestLogCount()
  if not count then return nil end
  local max = math.max(LOG_MAX, gameMax or 0)
  local free = max - count
  local accepts = 0
  local guide, stop = state.guide, state.stop
  if guide and stop then
    for i = stop.first, stop.last do
      if guide.steps[i].action == "accept" and state.status[i] == ns.PENDING then accepts = accepts + 1 end
    end
  end
  if free > LOG_FREE_WARN and free >= accepts then return nil end
  return { count = count, max = max, gameMax = gameMax, free = free, list = Candidates(state) }
end

-- Sharing -------------------------------------------------------------------------------------

local sharedAt = {} -- [questID] = when you shared it (the same quest isn't offered again for a minute)

-- A quest of the stop in your log that a party member doesn't have: { quest, title, names }, or nil.
local function ShareCandidate(state)
  if not (ns.GetSetting("groupShare") and ns.GroupMissing) then return nil end
  local guide, stop = state.guide, state.stop
  if not (guide and stop) then return nil end
  local now = Api.GetTime()
  local seen = {}
  for i = stop.first, stop.last do
    local questID = guide.steps[i].quest
    if questID and not seen[questID] then
      seen[questID] = true
      local names = Api.IsOnQuest(questID) and not (sharedAt[questID] and now - sharedAt[questID] < SHARE_WAIT)
        and ns.GroupMissing(questID)
      if names and not Api.IsQuestFailed(questID) and Api.CanShareQuest(questID) then
        return { quest = questID, title = ns.QuestTitle(guide, questID), names = names }
      end
    end
  end
  return nil
end

-- The rows ------------------------------------------------------------------------------------

local WHY_TEXT = { failed = "CARE_WHY_FAILED", grey = "CARE_WHY_GREY", unused = "CARE_WHY_UNUSED" }

local lastFull, lastShare -- for /gm debug

-- The rows the window shows under the stop (UI.lua): array of { kind, mark, label, text, tip = {
-- lines }, click }, or nil.
function ns.QuestCare(state)
  local rows -- (made only when there is a row: the guide is worked out many times a minute)
  local failed = state.failed
  if failed then
    rows = rows or {}
    rows[#rows + 1] = {
      kind = "failed", mark = "bang", label = L.CARE_FAILED_LABEL, text = failed.title,
      tip = { L.CARE_FAILED_TIP, failed.giver and L.CARE_FAILED_TIP_GIVER:format(failed.giver) or L.CARE_FAILED_TIP_PLAIN },
      click = function() Api.AskAbandonQuest(failed.quest) end,
    }
  end

  local full = LogFull(state)
  lastFull = full
  if full then
    local label = L.CARE_LOG_LABEL:format(full.count, full.max)
    local first = full.list[1]
    if first then
      local tip = { L.CARE_LOG_TIP_TITLE }
      for i = 1, math.min(#full.list, TIP_CANDIDATES) do
        local c = full.list[i]
        tip[#tip + 1] = "  " .. L.CARE_LOG_TIP_LINE:format(c.title, L[WHY_TEXT[c.why]])
      end
      if #full.list > TIP_CANDIDATES then
        tip[#tip + 1] = "  " .. (L.LEFTOVER_MORE:format(#full.list - TIP_CANDIDATES):gsub("^%s+", ""))
      end
      tip[#tip + 1] = L.CARE_LOG_TIP_CLICK
      rows = rows or {}
      rows[#rows + 1] = {
        kind = "full", mark = "bang", label = label,
        text = L.CARE_LOG_ABANDON:format(first.title, L[WHY_TEXT[first.why]]),
        tip = tip, click = function() Api.AskAbandonQuest(first.quest) end,
      }
    else
      rows = rows or {}
      rows[#rows + 1] = {
        kind = "full", mark = "bang", label = label, text = L.CARE_LOG_NONE,
        tip = { L.CARE_LOG_TIP_NONE }, click = function() Api.OpenQuestLog() end,
      }
    end
  end

  local share = ShareCandidate(state)
  lastShare = share
  if share then
    -- ("Share with Ana: The Defias Brotherhood": who first, the row ends in "..." when it is long)
    rows = rows or {}
    rows[#rows + 1] = {
      kind = "share", mark = "plus", label = L.CARE_SHARE_LABEL:format(share.names), text = share.title,
      tip = { L.CARE_SHARE_ROW:format(share.title, share.names), L.CARE_SHARE_TIP },
      click = function()
        if Api.ShareQuest(share.quest) then
          sharedAt[share.quest] = Api.GetTime()
          ns.Refresh()
        end
      end,
    }
  end
  return rows
end

function ns.QuestCareDebugInfo()
  local count, gameMax = Api.GetQuestLogCount()
  local failed = {}
  for _, quest in ipairs((Api.GetQuestLogQuests())) do
    if quest.failed or Api.IsQuestFailed(quest.questID) then failed[#failed + 1] = quest.questID end
  end
  local candidates = {}
  for i, c in ipairs(lastFull and lastFull.list or {}) do
    if i > 10 then break end
    candidates[#candidates + 1] = ("%d %s (%s)"):format(c.quest, tostring(c.title), c.why)
  end
  -- (what the guide says of each quest of your log, as the game's quest log shows it: QuestLogNotes.lua)
  local verdicts = {}
  for _, entry in ipairs(ns.QuestLogVerdicts(ns.current)) do
    verdicts[#verdicts + 1] = ("%d %s: %s%s"):format(entry.quest, tostring(entry.title), entry.verdict.kind,
      entry.verdict.ready and " (ready)" or "")
  end
  return {
    verdicts = verdicts, logNotes = ns.QuestLogNotesDebugInfo and ns.QuestLogNotesDebugInfo() or nil,
    count = count, gameMax = gameMax, max = math.max(LOG_MAX, gameMax or 0), failed = failed,
    stopFailed = ns.current and ns.current.failed and ns.current.failed.quest or nil,
    warned = lastFull ~= nil, candidates = candidates,
    share = ns.GetSetting("groupShare"), shareQuest = lastShare and lastShare.quest or nil,
    canAbandon = Api.Lookup("QuestMapQuestOptions_AbandonQuest") ~= nil
      or (Api.Lookup("StaticPopup_Show") ~= nil and (Api.Lookup("C_QuestLog.SetAbandonQuest") or Api.Lookup("SetAbandonQuest")) ~= nil),
    canShare = Api.Lookup("QuestLogPushQuest") ~= nil,
  }
end
