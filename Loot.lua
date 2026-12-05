-- guide.me: what your kills give, measured. For every mob you kill: how many you killed and how
-- long each fight took; for every quest item you still wanted at that moment, the kills ("tries")
-- and how many times it dropped. Kept for every character in GuideMeDB.drops[npcID] =
-- { k = kills, f = fights timed, s = seconds of those fights, l = corpses looted,
--   t = { [itemID] = kills while you wanted it }, d = { [itemID] = drops } }.
-- Tools outside the game read it to know the real drop chance of an item. Nothing on screen.

local _, ns = ...
local Api = ns.Api

local FIGHT_MAX = 300 -- seconds: a longer "fight" is a mob you hit and left
local KEEP = 400 -- dead mobs remembered (their loot can be opened a while after)

local engaged = {} -- GUID -> when you first hit it
local dead = {} -- GUID -> { npc, wanted = { [itemID] = true } }, for its loot
local deadOrder = {}
local looted = {} -- "GUID:itemID" counted already
local wanted, wantedDirty = {}, true
local myGUID, petGUID
local info = { combatLog = false, kills = 0, viaLog = 0, viaPoll = 0, drops = 0 }

local function DB()
  if not ns.db then return nil end
  ns.db.drops = ns.db.drops or {}
  return ns.db.drops
end

local function Record(npc)
  local db = DB()
  if not db then return nil end
  db[npc] = db[npc] or { k = 0, f = 0, s = 0, l = 0, t = {}, d = {} }
  return db[npc]
end

local function NpcOf(guid)
  if not (Api.Readable(guid) and type(guid) == "string") then return nil end
  local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
  if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
  return tonumber(id)
end

-- quest -> its items (Data/QuestItems.lua: quest items, and the other items quests ask for)
local itemsOfQuest
local function ItemsOfQuest()
  if itemsOfQuest then return itemsOfQuest end
  itemsOfQuest = {}
  for _, data in ipairs({ ns.questItems or {}, ns.questNeeds or {} }) do
    for item, quests in pairs(data) do
      if type(quests) == "number" then quests = { quests } end
      for _, q in ipairs(quests) do
        itemsOfQuest[q] = itemsOfQuest[q] or {}
        itemsOfQuest[q][#itemsOfQuest[q] + 1] = item
      end
    end
  end
  return itemsOfQuest
end

-- The quest items you still want now: those of quests in your log that aren't ready; when the
-- game knows the item's name, only if its objective isn't finished.
local function Wanted()
  if not wantedDirty then return wanted end
  wantedDirty = false
  wanted = {}
  local byQuest = ItemsOfQuest()
  for _, quest in ipairs((Api.GetQuestLogQuests())) do
    local items = byQuest[quest.questID]
    if items and not Api.IsQuestReady(quest.questID) then
      local objectives = Api.GetQuestObjectives(quest.questID) or {}
      for _, item in ipairs(items) do
        local itemInfo = Api.GetItemInfo(item, true)
        local name = itemInfo and itemInfo.name
        local finished
        if type(name) == "string" then
          for _, o in ipairs(objectives) do
            if type(o.text) == "string" and o.text:find(name, 1, true) then finished = o.finished end
          end
        end
        if not finished then wanted[item] = true end
      end
    end
  end
  return wanted
end

local function Killed(guid, how)
  if not guid or dead[guid] then return end
  local npc = NpcOf(guid)
  if not npc then return end
  local record = Record(npc)
  if not record then return end
  local now = Api.GetTime()
  local started = engaged[guid]
  engaged[guid] = nil
  record.k = record.k + 1
  if started and now - started <= FIGHT_MAX then
    record.f = record.f + 1
    record.s = math.floor((record.s + now - started) * 10 + 0.5) / 10
  end
  local want = {}
  for item in pairs(Wanted()) do
    want[item] = true
    record.t[item] = (record.t[item] or 0) + 1
  end
  dead[guid] = { npc = npc, want = want }
  deadOrder[#deadOrder + 1] = guid
  if #deadOrder > KEEP then
    local old = table.remove(deadOrder, 1)
    dead[old] = nil
    for key in pairs(looted) do if key:find(old, 1, true) == 1 then looted[key] = nil end end
  end
  info.kills = info.kills + 1
  info[how] = info[how] + 1
end

-- The loot window: each item, from which corpse (GetLootSourceInfo; without it, the dead target).
local function OnLoot()
  local num = Api.Lookup("GetNumLootItems")
  local linkOf = Api.Lookup("GetLootSlotLink")
  local sourceOf = Api.Lookup("GetLootSourceInfo")
  local unitGUID = Api.Lookup("UnitGUID")
  if not (num and linkOf) then return end
  local seenCorpse = {}
  for slot = 1, num() or 0 do
    local link = linkOf(slot)
    local item = type(link) == "string" and tonumber(link:match("item:(%d+)"))
    local guids = {}
    if sourceOf then
      local list = { sourceOf(slot) }
      for i = 1, #list, 2 do guids[#guids + 1] = list[i] end
    elseif unitGUID then
      local isDead = Api.Lookup("UnitIsDead")
      if isDead and isDead("target") then guids[1] = unitGUID("target") end
    end
    for _, guid in ipairs(guids) do
      local corpse = Api.Readable(guid) and dead[guid]
      if corpse then
        if not seenCorpse[guid] then
          seenCorpse[guid] = true
          if not looted[guid] then
            looted[guid] = true
            local record = Record(corpse.npc)
            if record then record.l = record.l + 1 end
          end
        end
        local key = guid .. ":" .. tostring(item)
        if item and corpse.want[item] and not looted[key] then
          looted[key] = true
          local record = Record(corpse.npc)
          if record then
            record.d[item] = (record.d[item] or 0) + 1
            info.drops = info.drops + 1
          end
        end
      end
    end
  end
end

-- Kills seen through the combat log: mobs you or your pet hit, when they die.
local MINE = _G.COMBATLOG_OBJECT_AFFILIATION_MINE or 1
local function OnCombatLog()
  local getInfo = Api.Lookup("CombatLogGetCurrentEventInfo")
  if not getInfo then return end
  local _, sub, _, source, _, sourceFlags, _, dest = getInfo()
  if not (Api.Readable(sub) and Api.Readable(dest)) then return end
  if sub == "UNIT_DIED" or sub == "PARTY_KILL" then
    if engaged[dest] then Killed(dest, "viaLog") end
    return
  end
  if not (Api.Readable(source) and Api.Readable(sourceFlags)) then return end
  if (source == myGUID or (petGUID and source == petGUID) or (type(sourceFlags) == "number" and bit.band(sourceFlags, MINE) > 0))
    and (sub:find("_DAMAGE", 1, true) or sub:find("_MISSED", 1, true) or sub == "SPELL_AURA_APPLIED")
    and NpcOf(dest) and not engaged[dest] then
    engaged[dest] = Api.GetTime()
  end
end

-- Without the combat log: the units you can see (target, nameplates) in a fight with you, and
-- when they lie dead.
local UNITS = { "target", "focus", "mouseover" }
for i = 1, 40 do UNITS[#UNITS + 1] = "nameplate" .. i end
local function Poll()
  local unitGUID, exists = Api.Lookup("UnitGUID"), Api.Lookup("UnitExists")
  local isDead, threat = Api.Lookup("UnitIsDead"), Api.Lookup("UnitThreatSituation")
  local tapDenied, affecting = Api.Lookup("UnitIsTapDenied"), Api.Lookup("UnitAffectingCombat")
  if not (unitGUID and exists and isDead) then return end
  local now = Api.GetTime()
  for _, unit in ipairs(UNITS) do
    if exists(unit) then
      local guid = unitGUID(unit)
      if Api.Readable(guid) and NpcOf(guid) and not dead[guid] then
        local d = isDead(unit)
        if Api.Readable(d) and d then
          local denied = tapDenied and tapDenied(unit)
          if engaged[guid] and not (Api.Readable(denied) and denied) then Killed(guid, "viaPoll") end
        elseif not engaged[guid] then
          local t = threat and threat("player", unit)
          local fighting = affecting and affecting(unit)
          if Api.Readable(t) and t and Api.Readable(fighting) and fighting then engaged[guid] = now end
        end
      end
    end
  end
  -- forget mobs hit long ago that never died where you could see
  for guid, at in pairs(engaged) do if now - at > FIGHT_MAX then engaged[guid] = nil end end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("LOOT_OPENED")
frame:RegisterEvent("QUEST_LOG_UPDATE")
frame:RegisterEvent("UNIT_PET")
-- The combat log is protected for addons in this client: registering it, even inside pcall, makes
-- the game report a forbidden action (03/12/2026, in game: ADDON_ACTION_FORBIDDEN 'UNKNOWN()' at
-- this line, three times). Deaths are seen by looking at the target and the nameplates.
info.combatLog = false
frame:SetScript("OnEvent", function(_, event, ...)
  if event == "COMBAT_LOG_EVENT_UNFILTERED" then
    OnCombatLog()
  elseif event == "LOOT_OPENED" then
    OnLoot()
  elseif event == "QUEST_LOG_UPDATE" then
    wantedDirty = true
  else
    local unitGUID = Api.Lookup("UnitGUID")
    myGUID = unitGUID and unitGUID("player")
    petGUID = unitGUID and unitGUID("pet")
    if not Api.Readable(petGUID) then petGUID = nil end
  end
end)
local elapsed = 0
frame:SetScript("OnUpdate", function(_, dt)
  elapsed = elapsed + dt
  if elapsed < 0.4 then return end
  elapsed = 0
  Poll()
end)

-- /gm debug: how kills were seen and what is stored.
function ns.LootDebugInfo()
  local out = { combatLog = info.combatLog, kills = info.kills, viaLog = info.viaLog, viaPoll = info.viaPoll,
    drops = info.drops, mobs = 0, pairs = 0, wanted = {} }
  for _, rec in pairs(DB() or {}) do
    out.mobs = out.mobs + 1
    for _ in pairs(rec.t or {}) do out.pairs = out.pairs + 1 end
  end
  for item in pairs(Wanted()) do out.wanted[#out.wanted + 1] = item end
  return out
end
