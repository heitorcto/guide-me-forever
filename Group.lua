-- guide.me: playing in a group. Party members who also use guide.me tell each other, by addon
-- messages (nothing in the chat), where they are in the guide and which quests they have:
--   S|<guide>|<stop>|<stops>|<quests of the stop>|<its lines>   the guide and stop you are on
--                                                    (lines: "accept:111,turnin:106", to find the
--                                                    same place in a guide numbered otherwise)
--   L|<quest>[r],...                                 your quest log (r: ready to hand in): the
--                                                    quests of the others' stops first, then the
--                                                    rest, as many as fit
--   C|<quest>,...                                    which of the quests the others' stops ask
--                                                    about you have done
-- The window then says, under the stop, where the others are ("Ana at this stop, Beto at stop
-- 14") and, on a quest to pick up, who in the group still doesn't have it ("Ana doesn't have
-- it": share it, or wait for them). Only with the setting groupSync, and only in a party (a
-- raid is too many people for one line).

local _, ns = ...
local L, Api = ns.L, ns.Api

local PREFIX = "GuideMe"
local SEND_EVERY = 1 -- seconds: at most one message of each kind in this time
local MAX_MESSAGE = 250
local MAX_NAMES = 3 -- named in the stop's line; the rest are counted

local members = {} -- [name] = { guide, stop, stops, quests = { [id] = true }, log = { [id] = "a"|"r" }, done = { [id] = true } }
local sent = { S = "", L = "", C = "" }
local lastSend = { S = 0, L = 0, C = 0 }
local pending = {}

local function Enabled()
  return ns.GetSetting("groupSync") and Api.IsInParty()
end

-- Sending ----------------------------------------------------------------------------------

local function Send(kind, body)
  local message = kind .. "|" .. body
  -- (never in the middle of a quest's number: it would be another quest)
  if #message > MAX_MESSAGE then message = message:sub(1, MAX_MESSAGE + 1):gsub("[^,]*$", ""):gsub(",$", "") end
  if message == sent[kind] then return end
  local now = Api.GetTime()
  if now - lastSend[kind] < SEND_EVERY then
    -- (sent a moment later, the latest only)
    if not pending[kind] then
      pending[kind] = true
      Api.After(SEND_EVERY, function()
        pending[kind] = nil
        if ns.GroupSyncNow then ns.GroupSyncNow() end
      end)
    end
    return
  end
  lastSend[kind] = now
  sent[kind] = message
  Api.SendAddonMessage(PREFIX, message)
end

local function StopQuests(state)
  local list, seen = {}, {}
  local guide, stop = state.guide, state.stop
  if guide and stop then
    for i = stop.first, stop.last do
      local q = guide.steps[i].quest
      if q and not seen[q] then
        seen[q] = true
        list[#list + 1] = q
      end
    end
  end
  return list
end

-- What the stop's lines are ("accept:111,turnin:106"): the same place in another character's guide.
-- Two characters doing the same quests number their stops differently, by the steps of their class
-- and race (22/11/2026, a human paladin at "78 of 101" and a gnome warrior at "77 of 100", the same
-- place: the paladin has a class letter more; the window said "Bianca at step 77 of 100").
local function StopKeys(state)
  local list = {}
  local guide, stop = state.guide, state.stop
  if guide and stop then
    for i = stop.first, stop.last do
      local step = guide.steps[i]
      if step.quest then list[#list + 1] = step.action .. ":" .. step.quest end
    end
  end
  return list
end

-- The quests of the stops the others are on now, in order.
local function AskedQuests()
  local list, seen = {}, {}
  for _, member in pairs(members) do
    for q in pairs(member.quests) do
      if not seen[q] then seen[q] = true list[#list + 1] = q end
    end
  end
  table.sort(list)
  return list, seen
end

-- Tells the group where you are and what you have (when it changed).
function ns.GroupSyncNow()
  if not Enabled() then return end
  local state = ns.current or {}
  if state.guide and state.stopIndex then
    Send("S", table.concat({ state.guide.id, state.stopIndex, #state.stops, table.concat(StopQuests(state), ","),
      table.concat(StopKeys(state), ",") }, "|"))
  end
  local asked, isAsked = AskedQuests()
  local log, rest = {}, {}
  for _, quest in ipairs(Api.GetQuestLogQuests()) do
    local to = isAsked[quest.questID] and log or rest
    to[#to + 1] = quest.questID .. (quest.isComplete and "r" or "")
  end
  for _, entry in ipairs(rest) do log[#log + 1] = entry end
  Send("L", table.concat(log, ","))
  local done = {}
  for _, q in ipairs(asked) do
    if Api.IsQuestCompleted(q) then done[#done + 1] = q end
  end
  Send("C", table.concat(done, ","))
end

-- Receiving --------------------------------------------------------------------------------

local function Numbers(text)
  local list = {}
  for n in (text or ""):gmatch("%d+") do list[#list + 1] = tonumber(n) end
  return list
end

local function OnMessage(message, sender)
  local name = Api.ShortName(sender)
  if not name or name == Api.GetPlayerName() then return end
  local member = members[name] or { quests = {}, log = {}, done = {} }
  members[name] = member
  local kind, body = message:match("^(%a)|(.*)$")
  if kind == "S" then
    -- (the stop's lines after the quests since 22/11/2026; an older guide.me sends only the quests)
    local guide, stop, stops, quests, keys = body:match("^([^|]*)|(%d+)|(%d+)|([^|]*)|?(.*)$")
    member.guide, member.stop, member.stops = guide, tonumber(stop), tonumber(stops)
    member.keys = {}
    for key in (keys or ""):gmatch("[^,]+") do member.keys[key] = true end
    member.quests = {}
    for _, q in ipairs(Numbers(quests)) do member.quests[q] = true end
    ns.GroupSyncNow() -- (what they ask about now; the same answer isn't sent again)
  elseif kind == "L" then
    member.log = {}
    for id, ready in (body or ""):gmatch("(%d+)(r?)") do member.log[tonumber(id)] = ready == "r" and "r" or "a" end
  elseif kind == "C" then
    member.done = {}
    for _, q in ipairs(Numbers(body)) do member.done[q] = true end
  else
    return
  end
  member.at = Api.GetTime()
  ns.NotifyGuideUpdate()
end

-- Who left the group is forgotten.
local function Prune()
  for name in pairs(members) do
    if not Api.IsInMyParty(name) then members[name] = nil end
  end
end

-- What the window shows ---------------------------------------------------------------------

local function Names(list)
  if #list == 0 then return nil end
  local shown = {}
  for i = 1, math.min(#list, MAX_NAMES) do shown[i] = list[i] end
  local text = #shown == 1 and shown[1] or L.LIST_AND:format(table.concat(shown, ", ", 1, #shown - 1), shown[#shown])
  if #list > MAX_NAMES then text = text .. L.LEFTOVER_MORE:format(#list - MAX_NAMES) end
  return text
end

-- Where a member is, as a stop of your guide: the stop with one of the lines of theirs; without
-- their lines (an older guide.me), yours when their stop has one of your stop's quests. nil when it
-- isn't in your guide (a step of their class).
local function MyStop(state, m)
  local guide = state.guide
  if not (guide and state.stopOf) then return nil end
  if next(m.keys or {}) then
    local best
    for i, step in ipairs(guide.steps) do
      if step.quest and m.keys[step.action .. ":" .. step.quest] then
        local at = state.stopOf[i]
        -- (the one nearest their own number: a quest's line can be in two stops)
        if not best or math.abs(at - (m.stop or at)) < math.abs(best - (m.stop or best)) then best = at end
      end
    end
    return best
  end
  for _, q in ipairs(StopQuests(state)) do
    if m.quests[q] then return state.stopIndex end
  end
  return nil
end

-- "Ana at this stop, Beto at stop 14 of 40": where the others are, or nil.
function ns.GroupLine(state)
  if not Enabled() then return nil end
  local here, parts = {}, {}
  local names = {}
  for name in pairs(members) do names[#names + 1] = name end
  table.sort(names)
  for _, name in ipairs(names) do
    local m = members[name]
    if m.guide then
      local same = state.guide and m.guide == state.guide.id
      local at = same and MyStop(state, m)
      -- (their own number only without their lines: with them, a stop you don't have isn't yours)
      if same and (at or (not next(m.keys or {}) and m.stop)) == state.stopIndex then
        here[#here + 1] = name
      elseif same and at then
        -- (in your numbering)
        parts[#parts + 1] = L.GROUP_AT_STOP:format(name, at, #(state.stops or {}))
      elseif same then
        parts[#parts + 1] = L.GROUP_AT_STOP:format(name, m.stop, m.stops or 0)
      else
        parts[#parts + 1] = L.GROUP_OTHER_GUIDE:format(name)
      end
    end
  end
  if #here > 0 then table.insert(parts, 1, L.GROUP_HERE:format(Names(here))) end
  if #parts == 0 then return nil end
  return L.GROUP_LINE:format(table.concat(parts, "; "))
end

-- For a quest to pick up: the members who don't have it yet ("Ana and Beto"), or nil.
-- Only the ones who told us their log; done counts when they said so.
function ns.GroupMissing(questID)
  if not (Enabled() and questID) then return nil end
  local list = {}
  for name, m in pairs(members) do
    if m.at and not m.log[questID] and not m.done[questID] then list[#list + 1] = name end
  end
  table.sort(list)
  return Names(list)
end

function ns.GroupDebugInfo()
  local out = {}
  for name, m in pairs(members) do
    local logCount = 0
    for _ in pairs(m.log) do logCount = logCount + 1 end
    out[name] = ("%s stop %s/%s, log %d"):format(tostring(m.guide), tostring(m.stop), tostring(m.stops), logCount)
  end
  return { enabled = Enabled() and true or false, members = out, sent = sent.S }
end

-- Events -----------------------------------------------------------------------------------

local syncSoon = false -- (the quest log's event comes several times a second in a fight)
local function SyncSoon()
  if syncSoon or not Enabled() then return end
  syncSoon = true
  Api.After(SEND_EVERY, function()
    syncSoon = false
    ns.GroupSyncNow()
  end)
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("GROUP_ROSTER_UPDATE")
events:RegisterEvent("CHAT_MSG_ADDON")
events:RegisterEvent("QUEST_LOG_UPDATE")
events:SetScript("OnEvent", function(_, event, prefix, message, _, sender)
  if event == "PLAYER_LOGIN" then
    Api.RegisterAddonPrefix(PREFIX)
  elseif event == "CHAT_MSG_ADDON" then
    if prefix == PREFIX and ns.GetSetting("groupSync") then OnMessage(message or "", sender) end
  elseif event == "GROUP_ROSTER_UPDATE" then
    Prune()
    -- (someone new: they need our state, even if it didn't change)
    sent.S, sent.L, sent.C = "", "", ""
    ns.GroupSyncNow()
    ns.NotifyGuideUpdate()
  else
    SyncSoon()
  end
end)

-- The guide moved on: tell the group.
ns.OnGuideUpdate(function() ns.GroupSyncNow() end)
