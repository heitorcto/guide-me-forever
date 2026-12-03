-- guide.me: quest rewards in the guide window. Picks the reward item that suits you best and
-- tells whether it beats what you wear in that slot. The score is ItemScore.lua's (your
-- class and spec's weights, and what the game says you can use).

local _, ns = ...
local L, Api = ns.L, ns.Api

-- The reward to show for a quest: { item, upgrade, choices } or nil when there is none.
-- `pending` is true while some item is still loading (the window updates when it arrives).
function ns.BestReward(guide, questID)
  local quest = guide.quests[questID]
  if not (quest and quest.rewards) then return nil end

  local best, bestVerdict, pending
  for _, itemID in ipairs(quest.rewards) do
    local item = Api.GetItemInfo(itemID)
    if not item then
      pending = true
    else
      local verdict = ns.ItemVerdict(item.link)
      if verdict and (verdict.score or 0) > 0 and (not bestVerdict or verdict.gain > bestVerdict.gain) then
        best, bestVerdict = item, verdict
      end
    end
  end
  if not best then return { pending = pending, none = not pending, choices = #quest.rewards } end
  return {
    item = best, upgrade = bestVerdict.better and not bestVerdict.level, verdict = bestVerdict,
    choices = quest.choice and #quest.rewards or 1, pending = pending,
  }
end

-- One line for the card: "Reward: [Orb of Soran'ruk] - +23%".
function ns.RewardText(guide, questID)
  local reward = ns.BestReward(guide, questID)
  if not reward then return nil end
  if reward.none then return L.REWARD_NONE_FOR_YOU end
  if not reward.item then return nil end
  local text = (reward.choices > 1 and L.REWARD_CHOICE or L.REWARD):format(reward.item.link or reward.item.name)
  if reward.upgrade then
    local percent = ns.ItemPercentText(reward.verdict)
    text = text .. "  |cff5cd679" .. (percent or L.REWARD_UPGRADE) .. "|r"
  end
  return text
end

-- Items load in the background: refresh the window when one arrives (once per burst).
local scheduled = false
local events = CreateFrame("Frame")
events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
events:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
events:SetScript("OnEvent", function(_, event, itemID, success)
  -- (only an item the window asked for: at the auction house thousands arrive)
  if event == "GET_ITEM_INFO_RECEIVED" and not Api.IsItemWanted(itemID, success) then return end
  if scheduled then return end
  scheduled = true
  Api.After(0.5, function()
    scheduled = false
    ns.NotifyGuideUpdate()
  end)
end)
