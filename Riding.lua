-- guide.me: learning to ride at level 40.
--
-- (28/11/2026, pedido do usuário: a etapa da montaria "tem que aparecer só se o cara tiver 100 ou
-- mais de gold") Each race learns to ride at its riding trainer: "Learning to Ride" asks you to
-- train Apprentice Riding (about 100 g, 10% off at Honored with your home city), and the stable
-- master next to it gives "Your First ...", whose reward is one of the mounts you look at: the
-- mount is free. The steps are the riding guide (Guides/Extras.lua, `riding = true`, one per
-- faction with every race's chain).
--
-- From level 40, while your race's mount quest isn't done and you have the gold, a row under the
-- stop of a leveling or dungeon guide says so. A click opens the riding guide; once the mount quest
-- is done, the guide goes back to the one you were on (charDB.ridingReturn). A right click waits
-- for the next level (charDB.ridingWait); the "x" at its end hides it for good (charDB.ridingOff),
-- until you open the riding guide from the list yourself. Without the gold, nothing. The trainer's price, once its
-- window was open, replaces the estimate (charDB.ridingCost).

local _, ns = ...
local L, Api = ns.L, ns.Api

local LEVEL = 40
local COST = 1000000 -- copper: Apprentice Riding, before the discount
local HONORED = 9000 -- reputation points from the start of Neutral: 10% off from here
local HOME = { [1] = 72, [2] = 76, [3] = 47, [4] = 69, [5] = 68, [6] = 81, [7] = 54, [8] = 530 } -- race -> city

-- Your riding guide and your race's two quests: guide, learn, mount (nil when there is none).
local function Mine()
  local raceBit = ns.RACE_MASK and ns.RACE_MASK[Api.GetPlayerRaceID() or 0]
  if not raceBit then return nil end
  for _, guide in ipairs(ns.guides or {}) do
    if guide.riding then
      local learn, mount
      for id, quest in pairs(guide.quests or {}) do
        if quest.races and ns.HasFlag(quest.races, raceBit) then
          if quest.preAny then mount = id else learn = id end
        end
      end
      if learn and mount then return guide, learn, mount end
    end
  end
end

-- The trainer of your chain: its npc id (the first step that picks up the learning quest).
local function Trainer(guide, learn)
  for _, step in ipairs(guide.steps) do
    if step.quest == learn and step.action == "accept" then return step.npc end
  end
end

-- What training costs you: the trainer's own price, else the estimate with your reputation.
function ns.RidingCost()
  local seen = ns.charDB and ns.charDB.ridingCost
  if seen then return seen end
  local home = HOME[Api.GetPlayerRaceID() or 0]
  local rep = home and Api.GetReputation(home)
  if rep and rep >= HONORED then return math.ceil(COST * 0.9) end
  return COST
end

-- Whether the riding guide is due now (for the row, and for /gm debug): due, why not.
function ns.RidingDue()
  local db = ns.charDB
  if not db then return false, "nodb" end
  local guide, learn, mount = Mine()
  if not guide then return false, "noguide" end
  if ns.IsQuestDone(mount) then return false, "done" end
  local level = Api.GetPlayerLevel() or 1
  if level < LEVEL then return false, "level" end
  -- (the "x" on the row: not again for this character, until you open the riding guide yourself)
  if db.ridingOff then return false, "off" end
  if db.ridingWait == level then return false, "wait" end
  -- (trained already: the mount quest is free, no gold needed)
  local trained = ns.IsQuestDone(learn) or Api.IsQuestReady(learn)
  if not trained and Api.GetMoney() < ns.RidingCost() then return false, "gold" end
  return true, nil, guide, learn, mount
end

-- Back to the guide you were on: the mount quest done, or another guide picked.
function ns.RidingReturned()
  local db = ns.charDB
  local trip = db and db.ridingReturn
  if not trip then return end
  local guide, _, mount = Mine()
  if not guide or db.chosenGuide ~= guide.id or ns.IsQuestDone(mount) then
    db.ridingReturn = nil
    if guide and db.chosenGuide == guide.id then
      db.chosenGuide = trip.guide
      if db.cursors then db.cursors[trip.guide] = nil end
    end
  end
end

local function Back()
  local db = ns.charDB
  local trip = db and db.ridingReturn
  if not trip then return end
  db.ridingReturn = nil
  db.chosenGuide = trip.guide
  if db.cursors then db.cursors[trip.guide] = nil end
  ns.Refresh()
end

-- The row under the stop (Guide.lua puts it with the quest log's care).
function ns.RidingCare(state)
  local db = ns.charDB
  local current = state and state.guide
  if not (db and current) then return nil end
  local guide, learn = Mine()
  if not guide then return nil end
  if current.id == guide.id then
    db.ridingOff = nil -- (the riding guide opened: the row comes back)
    if not db.ridingReturn then return nil end
    local back = ns.GuideByID(db.ridingReturn.guide)
    return { kind = "chainTrip", mark = "list", label = L.CARE_RIDING_LABEL,
      text = L.CARE_RIDING_TRIP:format(back and ns.GuideTitle(back) or "?"),
      tip = { L.CARE_RIDING_TRIP_TIP }, click = Back }
  end
  if current.kind ~= "zone" and current.kind ~= "dungeon" then return nil end
  if not ns.RidingDue() then return nil end
  local npc = Trainer(guide, learn)
  local name = npc and ns.NpcName(guide, npc) or "?"
  local cost = Api.MoneyText(ns.RidingCost())
  return { kind = "riding", mark = "plus", label = L.CARE_RIDING_LABEL,
    text = L.CARE_RIDING_GO:format(name, cost),
    tip = { L.CARE_RIDING_TIP:format(cost), L.CARE_RIDING_TIP_CLICK },
    click = function()
      db.ridingReturn = { guide = current.id }
      db.chosenGuide = guide.id
      if db.cursors then db.cursors[guide.id] = nil end
      ns.Refresh()
    end,
    rightClick = function()
      db.ridingWait = Api.GetPlayerLevel()
      ns.Refresh()
    end,
    dismissTip = L.CARE_RIDING_OFF_TIP,
    dismiss = function()
      db.ridingOff = true
      ns.Refresh()
    end }
end

-- The trainer's price: its window open (your race's riding trainer), what it asks for what you
-- don't know yet.
local events = CreateFrame("Frame")
pcall(events.RegisterEvent, events, "TRAINER_SHOW")
pcall(events.RegisterEvent, events, "TRAINER_UPDATE")
events:SetScript("OnEvent", function()
  local guide, learn = Mine()
  if not (guide and ns.charDB) then return end
  local kind, id = Api.GetDialogTarget()
  if kind ~= "npc" or id ~= Trainer(guide, learn) then return end
  local cost
  for _, service in ipairs(Api.GetTrainerServices()) do
    if service.category ~= "used" and service.cost and service.cost > 0 then
      cost = cost and math.min(cost, service.cost) or service.cost
    end
  end
  if cost then ns.charDB.ridingCost = cost end
end)
