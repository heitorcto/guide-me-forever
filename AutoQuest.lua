-- guide.me: quest automation, on by default since 13/11/2026 (settings panel).
-- It only answers dialogs the player opened by talking to an NPC, and only for the quests
-- of the stop the guide shows: accepts the ones to pick up there, and turns in the ones to
-- hand in there when there is no reward to choose (with a choice, the chat says so and the
-- dialog waits for you). Other quests are left to you.
-- Holding Shift while talking to the NPC pauses it.
-- The last decisions are kept in GuideMeDB.autoLog (time, dialog, quest, what was done or
-- why not), to find out outside the game why a dialog was left alone.

local _, ns = ...
local Api = ns.Api

local RETRY_GUARD = 2 -- seconds before picking the same entry again (e.g. the log is full)
local LOG_SIZE = 60
local lastPicked = {}

local function Log(text)
  if not ns.db then return end
  ns.db.autoLog = ns.db.autoLog or {}
  local log = ns.db.autoLog
  log[#log + 1] = date("%Y-%m-%d %H:%M:%S ") .. text
  while #log > LOG_SIZE do table.remove(log, 1) end
end
ns.AutoLog = Log -- (the flights taken by themselves go in the same log: FlightMap.lua)

local function Paused()
  return Api.IsShiftKeyDown()
end

local function AcceptOn()
  return ns.GetSetting("autoAccept") and not Paused()
end

local function TurnInOn()
  return ns.GetSetting("autoTurnIn") and not Paused()
end

-- Quests skipped with /gm skip are never accepted automatically.
local function SkippedByPlayer(questID)
  return questID and ns.charDB and ns.charDB.skippedQuests[questID]
end

-- Quests the guide itself leaves out, for you or by your choice, aren't taken by themselves either
-- (Pearl Diving without its pearls, a step skipped from its menu). Not one it only thinks closed
-- (its chain, your level, not offered): the NPC offering it says otherwise.
local LEFT_OUT = { skippedByYou = true, needItem = true, noSkill = true, group = true, rival = true, exclusive = true }

-- The quests of the stop shown with this action ("accept" or "turnin"): { [questID] = true },
-- and the same quests in the stop's order.
-- The guide is brought up to date first: right after a turn-in it waits a moment before
-- refreshing, and the next quest of the chain may be in the stop that comes after.
local function StopQuests(action)
  if ns.FlushUpdate then ns.FlushUpdate() end
  local state = ns.current
  local guide = state.guide
  local quests, order = {}, {}
  -- (a chain you missed that the stop starts with, by a word with an NPC: Guide.lua ns.ChainOnTheWay)
  local chain = state.trainer
  if chain and chain.chainQuest and chain.chainAction == action then
    quests[chain.chainQuest] = true
    order[#order + 1] = chain.chainQuest
  end
  if not (guide and state.index) then return quests, order end
  local first, last = state.index, state.index
  if state.stop then first, last = state.stop.first, state.stop.last end
  for i = first, last do
    local step = guide.steps[i]
    local leftOut = action == "accept" and state.status[i] == ns.SKIPPED and LEFT_OUT[state.reason[i]]
    if step and step.quest and not leftOut and not SkippedByPlayer(step.quest) and not quests[step.quest] then
      -- (a library book: the librarian offers its quest and takes it back at once, Guide.lua)
      if step.action == action or (action == "accept" and step.action == "turnin" and ns.BookQuest(guide, step)) then
        quests[step.quest] = true
        order[#order + 1] = step.quest
      end
    end
  end
  return quests, order
end

-- The quests that need each quest (pre or preAny in any guide): [questID] = { next... }.
-- Worked out once.
local nextQuests
local function NextQuests(questID)
  if not nextQuests then
    nextQuests = {}
    for _, guide in ipairs(ns.guides or {}) do
      for id, quest in pairs(guide.quests or {}) do
        for _, list in ipairs({ quest.pre or {}, quest.preAny or {} }) do
          for _, pre in ipairs(list) do
            nextQuests[pre] = nextQuests[pre] or {}
            nextQuests[pre][id] = true
          end
        end
      end
    end
  end
  return nextQuests[questID]
end

-- The stop's quests to hand in, in the order to hand them in: the stop's order (the window's),
-- except that a quest with a next one the stop doesn't pick up goes last. The NPC may offer
-- that next quest right after the turn-in, and the offer takes over the dialog: the other
-- quests would wait for another talk (13/11/2026, Kreldig Ungor in Desolace: The Karnitol
-- Shipwreck handed in first, its next part offered, and Reagents for Reclaimers Inc. left).
local function TurnInOrder()
  local wanted, order = StopQuests("turnin")
  local accept = StopQuests("accept")
  local plain, later = {}, {}
  for _, questID in ipairs(order) do
    local offersNext = false
    for nextID in pairs(NextQuests(questID) or {}) do
      if not accept[nextID] then offersNext = true break end
    end
    local list = offersNext and later or plain
    list[#list + 1] = questID
  end
  for _, questID in ipairs(later) do plain[#plain + 1] = questID end
  return wanted, plain
end

-- A turn-in just done here (any: by the automation or by you choosing a reward), so a quest
-- offered right after it is the next one of the chain: { time, target }. Forgotten once the
-- NPC's list shows again (a quest you open yourself from it is yours).
local CHAIN_SECONDS = 5
local lastTurnIn

local function NoteTurnIn()
  local kind, id = Api.GetDialogTarget()
  lastTurnIn = { time = Api.GetTime(), target = tostring(kind) .. ":" .. tostring(id) }
end

-- A quest of the stop still to hand in to the NPC (or object) the dialog is with, and ready.
local function WaitingHere()
  if ns.FlushUpdate then ns.FlushUpdate() end
  local state = ns.current
  local guide, stop = state.guide, state.stop
  local kind, id = Api.GetDialogTarget()
  if not (guide and stop and id) then return nil end
  for i = stop.first, stop.last do
    local step = guide.steps[i]
    if step.action == "turnin" and step.quest and state.status[i] == ns.PENDING
      and ((kind == "npc" and step.npc == id) or (kind == "object" and step.object == id))
      and not SkippedByPlayer(step.quest) and Api.IsOnQuest(step.quest) and Api.IsQuestReady(step.quest) then
      return step.quest
    end
  end
  return nil
end

-- "alliance-wetlands 12-14", for the log.
local function StopText()
  local state = ns.current
  if not (state.guide and state.index) then return "no stop" end
  local stop = state.stop or { first = state.index, last = state.index }
  return ("%s %d-%d"):format(state.guide.id, stop.first, stop.last)
end

-- Done and ready to hand in. The dialog's own flag isn't enough: the old window may not
-- give it, and the quest log is what the guide goes by.
local function Ready(isComplete, questID)
  if isComplete then return true end
  return questID ~= nil and Api.IsQuestReady(questID)
end

local function PickedRecently(key)
  local now = Api.GetTime()
  if lastPicked[key] and now - lastPicked[key] < RETRY_GUARD then return true end
  lastPicked[key] = now
  return false
end

-- NPC window with gossip options and quests: turn in first, then pick up.
local function OnGossip()
  lastTurnIn = nil
  local active, available = Api.GetGossipQuests()
  if not active then return end
  if TurnInOn() then
    local wanted, order = TurnInOrder()
    local listed = {}
    for _, quest in ipairs(active) do
      local id = quest.questID
      if id and wanted[id] then
        listed[id] = quest
      elseif Ready(quest.isComplete, id) then
        Log(("gossip %s: done, not in this stop (%s)"):format(tostring(id), StopText()))
      end
    end
    for _, id in ipairs(order) do
      local quest = listed[id]
      if quest then
        if not Ready(quest.isComplete, id) then
          Log(("gossip %d: not done yet"):format(id))
        elseif not PickedRecently("turnin:" .. id) then
          Log(("gossip %d: turn in%s"):format(id, quest.isComplete and "" or " (the quest log says done)"))
          Api.SelectGossipActiveQuest(id)
          return
        end
      end
    end
  end
  if AcceptOn() then
    local wanted = StopQuests("accept")
    for _, quest in ipairs(available) do
      local id = quest.questID
      if id and wanted[id] and not PickedRecently("accept:" .. id) then
        Log(("gossip %d: accept"):format(id))
        Api.SelectGossipAvailableQuest(id)
        return
      end
    end
  end
end

-- The old window may not tell which quest a line is: then the title tells, among the
-- quests the stop wants.
local function GreetingQuestID(quest, wanted)
  if quest.questID then return quest.questID end
  if not quest.title then return nil end
  local guide = ns.current.guide
  for questID in pairs(wanted) do
    local data = guide and guide.quests[questID]
    if Api.GetQuestName(questID) == quest.title or (data and ns.Localized(data.name) == quest.title) then
      return questID
    end
  end
  return nil
end

-- Older NPC window that only lists quests.
local function OnGreeting()
  lastTurnIn = nil
  local active, available = Api.GetGreetingQuests()
  if TurnInOn() then
    local wanted, order = TurnInOrder()
    local listed = {}
    for _, quest in ipairs(active) do
      local id = GreetingQuestID(quest, wanted)
      if id and wanted[id] then
        listed[id] = quest
      elseif not id then
        Log(("greeting: %q is not in this stop or has no ID (%s)"):format(tostring(quest.title), StopText()))
      end
    end
    for _, id in ipairs(order) do
      local quest = listed[id]
      if quest then
        local how = quest.questID and "" or " (by title)"
        if not Ready(quest.isComplete, id) then
          Log(("greeting %d: not done yet%s"):format(id, how))
        elseif not PickedRecently("greeting-turnin:" .. id) then
          Log(("greeting %d: turn in%s"):format(id, how))
          Api.SelectGreetingActiveQuest(quest.index)
          return
        end
      end
    end
  end
  if AcceptOn() then
    local wanted = StopQuests("accept")
    for _, quest in ipairs(available) do
      local id = GreetingQuestID(quest, wanted)
      if id and wanted[id] and not PickedRecently("greeting-accept:" .. id) then
        Log(("greeting %d: accept%s"):format(id, quest.questID and "" or " (by title)"))
        Api.SelectGreetingAvailableQuest(quest.index)
        return
      end
    end
  end
end

-- A quest's text with the "Accept" button.
local function OnDetail()
  local id = Api.GetDialogQuestID()
  if AcceptOn() and StopQuests("accept")[id] then
    Log(("detail %d: accept"):format(id))
    Api.AcceptDialogQuest()
    return
  end
  -- The next quest of a chain, offered right after a turn-in, while another quest of the stop
  -- is still to hand in here: declined, so the dialog doesn't stay on it (the quest is still
  -- in the NPC's list for later). Talking to the NPC again hands in the other one.
  local kind, target = Api.GetDialogTarget()
  local chained = lastTurnIn and Api.GetTime() - lastTurnIn.time <= CHAIN_SECONDS
    and lastTurnIn.target == tostring(kind) .. ":" .. tostring(target)
  lastTurnIn = nil
  if chained and TurnInOn() then
    local waiting = WaitingHere()
    if waiting then
      Log(("detail %s: offered after a turn-in, not in this stop; declined, %d still to hand in here"):format(
        tostring(id), waiting))
      Api.DeclineDialogQuest()
      return
    end
  end
  if AcceptOn() then
    Log(("detail %s: not in this stop (%s)"):format(tostring(id), StopText()))
  end
end

-- Items to hand in: continue if everything is there and it costs no money.
local function OnProgress()
  if not TurnInOn() then return end
  local id = Api.GetDialogQuestID()
  if not StopQuests("turnin")[id] then
    Log(("progress %s: not in this stop (%s)"):format(tostring(id), StopText()))
    return
  end
  local ok, why = Api.CanTurnInDialogQuest()
  if ok then
    Log(("progress %d: continue"):format(id))
    Api.ContinueDialogTurnIn()
  else
    Log(("progress %d: can't continue (%s)"):format(id, tostring(why)))
  end
end

-- Rewards: taken only when there is nothing to choose (the choice is yours).
local function OnComplete()
  if not TurnInOn() then return end
  local id = Api.GetDialogQuestID()
  if not StopQuests("turnin")[id] then
    Log(("complete %s: not in this stop (%s)"):format(tostring(id), StopText()))
    return
  end
  local choices = Api.GetDialogRewardChoices()
  if choices <= 1 then
    Log(("complete %d: take the reward"):format(id))
    NoteTurnIn()
    if ns.NoteHandingIn then ns.NoteHandingIn(id) end
    Api.TakeDialogReward(choices == 1 and 1 or 0)
    return
  end
  -- Left for you, with nothing in the chat: the reward that helps you most is framed in the
  -- dialog (ItemScore.lua).
  Log(("complete %d: %d rewards to choose from, waiting for you"):format(id, choices))
end

local rewardQuest -- the quest of the reward page shown (QUEST_COMPLETE)
local frame = CreateFrame("Frame")
frame:RegisterEvent("GOSSIP_SHOW")
frame:RegisterEvent("QUEST_GREETING")
frame:RegisterEvent("QUEST_DETAIL")
frame:RegisterEvent("QUEST_PROGRESS")
frame:RegisterEvent("QUEST_COMPLETE")
frame:RegisterEvent("QUEST_TURNED_IN")

frame:SetScript("OnEvent", function(_, event)
  if event == "QUEST_TURNED_IN" then
    -- (a reward you chose yourself; the automation noted its own before taking it)
    if not (lastTurnIn and Api.GetTime() - lastTurnIn.time <= CHAIN_SECONDS) then NoteTurnIn() end
  elseif event == "GOSSIP_SHOW" then
    OnGossip()
  elseif event == "QUEST_GREETING" then
    OnGreeting()
  elseif event == "QUEST_DETAIL" then
    OnDetail()
  elseif event == "QUEST_PROGRESS" then
    OnProgress()
  elseif event == "QUEST_COMPLETE" then
    rewardQuest = Api.GetDialogQuestID()
    OnComplete()
  end
end)

-- Your own click on the reward (the game's GetQuestReward): the guide counts the turn-in at once
-- too, before QUEST_TURNED_IN (ns.NoteHandingIn in Guide.lua). The quest is the one whose reward
-- page showed: after the click the dialog may already be closing.
Api.HookGlobal("GetQuestReward", function()
  if ns.NoteHandingIn then ns.NoteHandingIn(rewardQuest) end
end)

-- The stop's quest, selected in the game's quest log and tracker (option selectQuest; pedido do
-- usuário, 13/11/2026: "selecionasse automaticamente a missão que o guia tá na etapa"): once
-- each time the stop moves on to another quest that is in your log, so a quest you pick
-- yourself in the meantime stays picked. Not in combat.
local selected
ns.OnGuideUpdate(function()
  if not ns.GetSetting("selectQuest") then return end
  local step = ns.current and ns.current.step
  local questID = step and step.quest
  if not questID or questID == selected or not Api.IsOnQuest(questID) then return end
  if Api.InCombatLockdown() then return end
  selected = questID
  Api.SelectQuest(questID)
end)
