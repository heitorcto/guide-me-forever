-- guide.me: your leveling, level by level. For each level: the time you spent at it (while
-- logged in), the XP from quests and from the rest (monsters, mostly) and how many times you
-- died. Kept per character (GuideMeCharDB.leveling) and shown in the options (Window tab).
-- Nothing in the chat.

local _, ns = ...
local Api = ns.Api

local TICK = 5 -- seconds between adding up the time
local SHOWN = 10 -- levels in the report

local lastLevel, lastXP, lastMax
local questPending = 0 -- quest XP handed in that the XP bar hasn't shown yet

local function Record(level)
  if not (ns.charDB and level) then return nil end
  ns.charDB.leveling = ns.charDB.leveling or {}
  ns.charDB.leveling[level] = ns.charDB.leveling[level] or { s = 0, q = 0, o = 0, d = 0 }
  return ns.charDB.leveling[level]
end

-- XP gained at a level: quest XP first (what was handed in), the rest is "other".
local function Gain(level, amount)
  local record = Record(level)
  if not record or amount <= 0 then return end
  local quest = math.min(questPending, amount)
  questPending = questPending - quest
  record.q = record.q + quest
  record.o = record.o + (amount - quest)
end

local function ReadXP()
  local xp, max = Api.GetPlayerXP()
  local level = Api.GetPlayerLevel()
  if not (xp and max and level) then return end
  if lastLevel and level == lastLevel and xp >= lastXP then
    Gain(level, xp - lastXP)
  elseif lastLevel and level > lastLevel then
    Gain(lastLevel, math.max(0, (lastMax or 0) - (lastXP or 0)))
    Gain(level, xp)
  end
  lastLevel, lastXP, lastMax = level, xp, max
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "QUEST_TURNED_IN", "PLAYER_DEAD" }) do
  events:RegisterEvent(event)
end
events:SetScript("OnEvent", function(_, event, ...)
  if event == "QUEST_TURNED_IN" then
    local _, xpReward = ...
    if Api.Readable(xpReward) and type(xpReward) == "number" then questPending = questPending + xpReward end
  elseif event == "PLAYER_DEAD" then
    local record = Record(Api.GetPlayerLevel())
    if record then record.d = record.d + 1 end
  elseif event == "PLAYER_ENTERING_WORLD" then
    lastLevel, lastXP, lastMax = nil, nil, nil
    ReadXP()
  else
    ReadXP()
  end
end)

local ticker = CreateFrame("Frame")
local elapsed = 0
ticker:SetScript("OnUpdate", function(_, delta)
  elapsed = elapsed + delta
  if elapsed < TICK then return end
  local record = Record(Api.GetPlayerLevel())
  if record then record.s = record.s + elapsed end
  elapsed = 0
end)

-- The last SHOWN levels you played, newest first: { level, seconds, questXp, otherXp, deaths, now }.
function ns.LevelingReport()
  local rows = {}
  local data = ns.charDB and ns.charDB.leveling or {}
  local current = Api.GetPlayerLevel()
  for level, record in pairs(data) do
    if record.s >= 60 or record.q + record.o > 0 then
      rows[#rows + 1] = { level = level, seconds = record.s, questXp = record.q, otherXp = record.o,
        deaths = record.d, now = level == current }
    end
  end
  table.sort(rows, function(a, b) return a.level > b.level end)
  while #rows > SHOWN do table.remove(rows) end
  return rows
end
