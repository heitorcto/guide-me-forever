-- guide.me: the reputation guides' own step (Guides/Reputations.lua): "Reach Honored with the Cenarion
-- Circle". It is done once the game says your standing has got there (Api.GetReputation): the guide
-- stays on it while you kill, hand in or repeat a quest, as long as it takes.
--   { action = "rep", faction, goal | below, does, quest?, item?, per?, gain?, mobs?, handIn?, npc? }
-- goal: reputation points from the start of Neutral (Friendly starts at 3000); below: done once
-- you are under it (Hated with Booty Bay, for the Bloodsail). `does` is what to do, with "%s" for
-- the NPC's name; with an item, the window counts how many hand-ins are left.

local _, ns = ...
local L = ns.L
local Api = ns.Api

-- Where each standing starts, and how wide it is.
local STANDINGS = {
  { -42000, 36000 }, { -6000, 3000 }, { -3000, 3000 }, { 0, 3000 },
  { 3000, 6000 }, { 9000, 12000 }, { 21000, 21000 }, { 42000, 1000 },
}

-- The standing (1 Hated .. 8 Exalted) of a reputation value, with the points into it and its width.
function ns.RepStanding(value)
  local index = 1
  for i, s in ipairs(STANDINGS) do
    if value >= s[1] then index = i end
  end
  local s = STANDINGS[index]
  return index, value - s[1], s[2]
end

function ns.RepStandingName(index)
  return _G["FACTION_STANDING_LABEL" .. index] or L["REP_STANDING_" .. index] or "?"
end

-- The faction's name, as the game says it (else the guide's).
function ns.RepFactionName(guide, factionID)
  local name = Api.GetFactionName(factionID)
  if name then return name end
  if guide and guide.repFaction == factionID then return ns.Localized(guide.title) end
  return "?"
end

-- "done" once you got there; "pending" while not, or while the game can't tell.
function ns.RepStepDone(step)
  local value = Api.GetReputation(step.faction)
  if not value then return false end
  if step.below then return value <= step.below end
  return value >= step.goal
end

-- "Reach Honored with the Cenarion Circle", "Reach 11999/12000 into Honored with Ravenholdt",
-- "Drop to Hated with Booty Bay".
function ns.RepStepTitle(guide, step)
  local faction = ns.RepFactionName(guide, step.faction)
  if step.below then
    return L.REP_DROP:format(ns.RepStandingName(ns.RepStanding(step.below)), faction)
  end
  local index, into, width = ns.RepStanding(step.goal)
  if into == 0 then return L.REP_REACH:format(ns.RepStandingName(index), faction) end
  return L.REP_REACH_POINTS:format(ns.Thousands(into), ns.Thousands(width), ns.RepStandingName(index), faction)
end

-- What to do: "Kill the Twilight cultists around here", "Hand in Runecloth to Clavicus...".
function ns.RepStepDoes(guide, step, nameCode)
  local text = ns.Localized(step.does) or ""
  if text:find("%%s") then
    local name = step.npc and ns.NpcName(guide, step.npc) or "?"
    if nameCode then name = nameCode .. name .. "|r" end
    text = text:format(name)
  end
  return text
end

-- How many of the step's item you still have to hand in, and how many you have.
local function ItemsLeft(step)
  if not (step.item and step.per and step.gain) then return nil end
  local value = Api.GetReputation(step.faction)
  if not value or step.below then return nil end
  local need = math.max(0, step.goal - value)
  local turns = math.ceil(need / step.gain)
  return turns * step.per, Api.GetItemCount(step.item) or 0
end

-- The lines under the title: where you are now, what to do, the items left.
function ns.RepStepLines(guide, step)
  local lines = {}
  local value = Api.GetReputation(step.faction)
  if value then
    local index, into, width = ns.RepStanding(value)
    lines[#lines + 1] = L.REP_NOW:format(ns.RepStandingName(index), ns.Thousands(into), ns.Thousands(width))
  end
  local left, have = ItemsLeft(step)
  if left and left > 0 then
    local item = ns.ItemName(guide, step.item)
    if step.npc and have >= step.per then
      lines[#lines + 1] = L.REP_ITEMS_READY:format(ns.Thousands(have), item, ns.NpcName(guide, step.npc) or "?")
    else
      lines[#lines + 1] = L.REP_ITEMS_LEFT:format(ns.Thousands(left), item, step.per, step.gain, ns.Thousands(have))
    end
  end
  if step.quest and guide.quests and guide.quests[step.quest] then
    lines[#lines + 1] = L.REP_REPEAT:format(ns.QuestTitle(guide, step.quest))
  end
  return lines
end

-- Where the arrow goes: the place to kill or farm, or the NPC to hand in to once you have
-- enough items for a hand-in. map, x, y (percent), and whether it is someone to talk to.
function ns.RepStepSpot(guide, step)
  local hand = step.handIn
  if hand and step.item and step.per and (Api.GetItemCount(step.item) or 0) >= step.per then
    return hand.map, hand.x, hand.y, true
  end
  return ns.StepMap(guide, step), step.x, step.y, step.npc ~= nil and not hand
end
