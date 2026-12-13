-- guide.me: quests an NPC doesn't offer you yet.
-- The data doesn't know every requirement: many new Forever quests come without their
-- prerequisites (Shared Fury needs Vengeful Trail, and the data doesn't say so). When you
-- talk to the NPC of a step and the quest is not in its list, the guide skips it for now
-- (GuideMeCharDB.notOffered) and brings it back when it may open: you turn in a quest you
-- got from that NPC or bring to it, or one the data says it needs, or, when there is none,
-- you level up. When it opens
-- right after such a turn-in and you take it, that turn-in is remembered as its
-- prerequisite for all your characters (GuideMeDB.learnedPre), so the next one isn't sent
-- there too early.

local _, ns = ...
local L = ns.L
local Api = ns.Api

local function NotOffered()
  ns.charDB.notOffered = ns.charDB.notOffered or {}
  return ns.charDB.notOffered
end

local function Learned()
  ns.db.learnedPre = ns.db.learnedPre or {}
  return ns.db.learnedPre
end

-- [questID] = the quest whose turn-in brought it back, until you take it (or log out).
local reopenedBy = {}

local function TalksTo(step, kind, id)
  return (kind == "npc" and step.npc == id) or (kind == "object" and step.object == id)
end

-- Right after a turn-in the NPC's list may not show yet what it opens (12/12/2026, the user at
-- Deliana: An Earnest Proposition handed in, her conversation open again at once without A
-- Supernatural Device, and the guide put that quest aside for good): no judging for a while.
local FRESH = 15 -- seconds
local lastTurnIn -- GetTime() of the last turn-in

-- offered: { [questID] = true } with everything the NPC offers now. Looks at the accept
-- steps of the guide shown that happen at this NPC.
local function Judge(offered)
  local state = ns.current
  local guide = state.guide
  if not (guide and ns.charDB and ns.db) then return end
  if lastTurnIn and Api.GetTime() - lastTurnIn < FRESH then return end
  local kind, id = Api.GetDialogTarget()
  if not id then return end

  local inLog = {}
  for _, quest in ipairs((Api.GetQuestLogQuests())) do inLog[quest.questID] = true end

  -- A quest done and handed in here may be what opens it (turn in, then pick up the next
  -- one): it is still put aside, so the turn-in is learned as its prerequisite. Nothing goes
  -- to the chat: the window skips the step and says why.
  local changed = false
  for i, step in ipairs(guide.steps) do
    local questID = step.quest
    if step.action == "accept" and TalksTo(step, kind, id) and not inLog[questID] then
      if offered[questID] then
        if NotOffered()[questID] then
          NotOffered()[questID] = nil
          changed = true
        end
      elseif state.status[i] == ns.PENDING and not NotOffered()[questID]
        and not (guide.quests and guide.quests[questID] and guide.quests[questID].talkFirst) then
        -- (not one offered only after a conversation, talkFirst: its first page doesn't list it)
        -- What may open it: the quests in your log that you got from this NPC or bring to it.
        local after, seen = {}, {}
        for _, other in ipairs(guide.steps) do
          local q = other.quest
          if q ~= questID and inLog[q] and not seen[q] and TalksTo(other, kind, id) then
            seen[q] = true
            after[#after + 1] = q
          end
        end
        NotOffered()[questID] = { after = after, level = Api.GetPlayerLevel() }
        changed = true
      end
    end
  end
  if changed then ns.Refresh() end
end

-- Only the first page of a conversation lists the NPC's quests: the pages behind its
-- options ("Tell me more") list none, and must not count as "not offered".
local gossipWith -- the NPC whose conversation is open, once its first page was read

local function OnGossip()
  local kind, id = Api.GetDialogTarget()
  local who = tostring(kind) .. ":" .. tostring(id)
  if gossipWith == who then return end
  gossipWith = who
  local _, available = Api.GetGossipQuests()
  if not available then return end
  local offered = {}
  for _, quest in ipairs(available) do
    if quest.questID then offered[quest.questID] = true end
  end
  Judge(offered)
end

-- The older window only counts if the client says which quest each line is.
local function OnGreeting()
  local _, available = Api.GetGreetingQuests()
  local offered = {}
  for _, quest in ipairs(available) do
    if not quest.questID then return end
    offered[quest.questID] = true
  end
  Judge(offered)
end

-- True when a guide's data says questID needs `pre` (pre or preAny). Our data learned some
-- prerequisites late: you may have been told no before you had them.
local function NeedsInData(questID, pre)
  for _, guide in ipairs(ns.guides or {}) do
    local quest = guide.quests and guide.quests[questID]
    if quest then
      for _, list in ipairs({ quest.pre or {}, quest.preAny or {} }) do
        for _, p in ipairs(list) do
          if p == pre then return true end
        end
      end
    end
  end
  return false
end

local MAX_LEVEL = 60

local function OnTurnedIn(questID)
  lastTurnIn = Api.GetTime()
  if not (ns.charDB and ns.charDB.notOffered) then return end
  local level = Api.GetPlayerLevel()
  for waiting, entry in pairs(ns.charDB.notOffered) do
    local opens = false
    for _, q in ipairs(entry.after or {}) do
      if q == questID then
        opens = true
        -- Only a sure lesson when nothing else changed (a level up opens quests too).
        if entry.level == level then reopenedBy[waiting] = questID end
        break
      end
    end
    -- The NPC said no before you brought what the data says it needs (Image of Archmage
    -- Modera before An Alarming Request): bring it back now, not at the next level.
    -- (at the top level there is no level up to wait for: one with nothing else comes back with
    -- any turn-in)
    if (not entry.after or #entry.after == 0) and (level or 0) >= MAX_LEVEL then opens = true end
    if opens or NeedsInData(waiting, questID) then ns.charDB.notOffered[waiting] = nil end
  end
end

local function OnAccepted(questID)
  if not questID then return end
  if ns.charDB and ns.charDB.notOffered then ns.charDB.notOffered[questID] = nil end
  if reopenedBy[questID] and ns.db then
    Learned()[questID] = reopenedBy[questID]
    reopenedBy[questID] = nil
  end
end

-- A level up: bring back the ones that had nothing else to wait for.
local function OnLevelUp()
  if not (ns.charDB and ns.charDB.notOffered) then return end
  for waiting, entry in pairs(ns.charDB.notOffered) do
    if not entry.after or #entry.after == 0 then ns.charDB.notOffered[waiting] = nil end
  end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("GOSSIP_SHOW")
frame:RegisterEvent("GOSSIP_CLOSED")
frame:RegisterEvent("QUEST_GREETING")
frame:RegisterEvent("QUEST_TURNED_IN")
frame:RegisterEvent("QUEST_ACCEPTED")
frame:RegisterEvent("PLAYER_LEVEL_UP")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")

frame:SetScript("OnEvent", function(_, event, arg1, arg2)
  if event == "GOSSIP_SHOW" then
    OnGossip()
  elseif event == "GOSSIP_CLOSED" then
    gossipWith = nil
  elseif event == "QUEST_GREETING" then
    OnGreeting()
  elseif event == "QUEST_TURNED_IN" then
    OnTurnedIn(arg1)
  elseif event == "QUEST_ACCEPTED" then
    -- (questID), or (log index, questID) in some clients
    OnAccepted(arg2 or arg1)
  elseif event == "PLAYER_LEVEL_UP" then
    OnLevelUp()
  elseif event == "PLAYER_ENTERING_WORLD" then
    -- (at the top level, one put aside with nothing to wait for would never come back: back now)
    if (Api.GetPlayerLevel() or 0) >= MAX_LEVEL then OnLevelUp() end
  end
end)
