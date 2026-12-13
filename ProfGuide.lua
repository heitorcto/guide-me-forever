-- guide.me: profession guides (21/11/2026, the user: the profession help mixed with the quests,
-- "isso me incomoda muito"; a profession should be "igual o que a gente tem de um leveling": you
-- pick its guide, and the window shows only the profession, step by step, the leveling set aside).
--
-- A profession guide is a guide like the zone ones (kind "profession", id "prof-<skill line>"),
-- made here from what guide.me knows of the profession; whether each step is done is worked out
-- again from your skill at every update:
--   start   learn the profession at a trainer (you don't have it yet)
--   train   at a trainer: the next rank and/or the recipes the plan needs next
--   book    a rank that comes from a book (Expert First Aid, Expert Cooking)
--   rquest  a rank that comes from a quest (Artisan First Aid, Artisan Cooking)
--   buy     a recipe sold by a vendor
--   craft   make the plan's recipe from one skill to the next (Data/CraftPlans.lua, CraftPlan.lua)
--   gather  Mining and Herbalism: the vein or herb that gives you points now, and its route
--   skin    Skinning: beasts up to the level you can skin
-- A step is done by your skill, your rank's cap and the recipes you know (the profession window
-- and the trainer's show them); one that waits for your skill or level is skipped until then, so
-- you make the plan's recipe until your rank's cap and then go to the trainer. The window shows a
-- step like a stop: its place (a trainer, a vendor, the route's next spot) as a trip (state.trainer:
-- the arrow, the way there, the maps), its lines as a checklist. "Back to leveling" (the window's
-- footer, or any guide picked in the list) leaves it. Followed: GuideMeCharDB.craftGuide (the
-- skill line; the auction house's shopping list follows it too, CraftPlan.lua).
--
-- The ranks above Apprentice (cap, fee, the skill and level they ask for), and those that come
-- from a book or a quest, are in the tables below.

local _, ns = ...
local L, Api = ns.L, ns.Api

local GATHER = { [186] = "mining", [182] = "herbalism" }
local SKINNING = 393
local PRIMARY = { [164] = true, [165] = true, [171] = true, [182] = true, [186] = true, [197] = true,
  [202] = true, [333] = true, [393] = true }
-- The professions with a guide: the crafting ones with a plan (Data/CraftPlans.lua), and these.
local GATHERING = { 186, 182, 393 }

-- [skill line] = { { cap, fee (copper), skill, level } }: ranks taught by a trainer.
local RANKS = {
  [129] = { { 150, 500, 50, 0 } },
  [164] = { { 150, 450, 50, 10 }, { 225, 4500, 125, 20 }, { 300, 50000, 200, 35 } },
  [165] = { { 150, 500, 50, 10 }, { 225, 5000, 125, 20 }, { 300, 50000, 200, 35 } },
  [171] = { { 150, 450, 50, 10 }, { 225, 5000, 125, 20 }, { 300, 45000, 200, 35 } },
  [182] = { { 150, 500, 50, 0 }, { 225, 5000, 125, 0 }, { 300, 50000, 200, 0 } },
  [185] = { { 150, 500, 50, 10 } },
  [186] = { { 150, 500, 50, 0 }, { 225, 4500, 125, 0 }, { 300, 50000, 200, 0 } },
  [197] = { { 150, 450, 50, 10 }, { 225, 4500, 125, 20 }, { 300, 50000, 200, 0 } },
  [202] = { { 150, 450, 50, 10 }, { 225, 4500, 125, 20 }, { 300, 45000, 200, 35 } },
  [333] = { { 150, 500, 50, 10 }, { 225, 5000, 125, 20 }, { 300, 50000, 200, 35 } },
  [393] = { { 150, 500, 50, 0 }, { 225, 5000, 125, 0 }, { 300, 50000, 200, 35 } },
}
-- [skill line] = { cap, book item, price (copper), skill, level }: a rank from a book.
local BOOKS = {
  [129] = { 225, 16084, 10000, 125, 0 }, -- Expert First Aid - Under Wraps
  [185] = { 225, 16072, 10000, 125, 0 }, -- Expert Cookbook
}
-- [skill line] = { cap, skill, level, Alliance = { quest, npc, mapID, x, y }, Horde = {...} }:
-- a rank from a quest (its giver's place).
local QUESTS = {
  [129] = { 300, 225, 35, Alliance = { 6624, 12939, "Doctor Gustaf VanHowzen", 1445, 67.76, 48.97 },
    Horde = { 6622, 12920, "Doctor Gregory Victor", 1417, 73.41, 36.89 } },
  [185] = { 300, 225, 35, Alliance = { 6610, 8125, "Dirge Quikcleave", 1446, 52.63, 28.11 },
    Horde = { 6610, 8125, "Dirge Quikcleave", 1446, 52.63, 28.11 } },
}
local TIERS = { { 1, 75 }, { 75, 150 }, { 150, 225 }, { 225, 300 } } -- gathering and skinning

local CANDIDATES = 6 -- of the nearest in a straight line, the nearest by travel time
local CHOICE_KEEP = 90 -- seconds a choice of trainer or vendor stands...
local CHOICE_MOVED = 250 -- ...or until you are this many yards from where it was made

local DONE, SKIPPED, PENDING = "done", "skipped", "pending" -- (Guide.lua's ns.DONE...)

-- Your professions ---------------------------------------------------------------------------

local function Mine(skill)
  for _, p in ipairs(ns.MyProfessions and ns.MyProfessions() or {}) do
    if p.skill == skill then return p end
  end
  return nil
end

local function Plan(skill)
  local plans = ns.craftPlans and ns.craftPlans[Api.GetPlayerFaction() == "Horde" and "Horde" or "Alliance"]
  local plan = plans and plans[skill]
  return plan and #plan > 0 and plan or nil
end

-- What a recipe makes, when it is better gear for you than what you wear (ItemScore.lua, your
-- spec's weights): its verdict ("+12%"), else nil (not gear, not better, a level to wait for, or
-- the game hasn't loaded the item yet). Phase 3 of the profession guides (21/11/2026): the best
-- recipes for your class come first.
local function Upgrade(itemID)
  if not (itemID and ns.ItemVerdict) then return nil end
  local ok, verdict = pcall(ns.ItemVerdict, "item:" .. itemID)
  if ok and verdict and verdict.better and verdict.percent and not verdict.level then return verdict end
  return nil
end
ns.ProfessionUpgrade = Upgrade

-- Whether a profession has a guide here.
function ns.HasProfessionGuide(skill)
  if GATHER[skill] or skill == SKINNING then return true end
  return Plan(skill) ~= nil
end

-- The professions with a guide, in the order of the list: { skill } (the crafting ones first).
function ns.ProfessionGuideSkills()
  local list = {}
  local plans = ns.craftPlans and ns.craftPlans.Alliance or {}
  for skill in pairs(plans) do
    if Plan(skill) then list[#list + 1] = skill end
  end
  table.sort(list, function(a, b) return (ns.ProfessionName(a) or "") < (ns.ProfessionName(b) or "") end)
  for _, skill in ipairs(GATHERING) do list[#list + 1] = skill end
  return list
end

-- The guide ------------------------------------------------------------------------------------

local function AddRanks(skill, entries, upTo)
  for _, r in ipairs(RANKS[skill] or {}) do
    if r[1] - 75 < upTo then
      entries[#entries + 1] = { kind = "train", at = r[3], order = 1, cap = r[1], fee = r[2], level = r[4] }
    end
  end
  local book = BOOKS[skill]
  if book and book[1] - 75 < upTo then
    entries[#entries + 1] = { kind = "book", at = book[4], order = 1, cap = book[1], item = book[2], price = book[3],
      level = book[5] }
  end
  local quest = QUESTS[skill]
  if quest and quest[1] - 75 < upTo then
    entries[#entries + 1] = { kind = "rquest", at = quest[2], order = 1, cap = quest[1], level = quest[3] }
  end
end

local function SortEntries(entries)
  table.sort(entries, function(a, b)
    if a.at ~= b.at then return a.at < b.at end
    if a.order ~= b.order then return a.order < b.order end
    if (a.stage or 0) ~= (b.stage or 0) then return (a.stage or 0) < (b.stage or 0) end
    return (a.from or 0) < (b.from or 0)
  end)
end

local function StepKey(step)
  return table.concat({ step.kind, step.at or 0, step.cap or "", step.stage or "", step.from or "" }, ":")
end

-- A crafting profession: the plan's stretches, each recipe learned (at a trainer, the recipes of
-- the same visit together) or bought before it is made, and the ranks where they come.
local function CraftingSteps(skill, plan, steps)
  local entries = {}
  for i, stage in ipairs(plan) do
    local recipe = tonumber(stage.how)
    if stage.how == "trainer" then
      entries[#entries + 1] = { kind = "learn", at = stage.learn or stage.from, order = 2, stage = i }
    elseif recipe then
      entries[#entries + 1] = { kind = "buy", at = stage.learn or stage.from, order = 3, stage = i, item = recipe }
    end
    entries[#entries + 1] = { kind = "craft", at = stage.from, order = 4, stage = i, from = stage.from, to = stage.to }
  end
  AddRanks(skill, entries, plan[#plan].to)
  SortEntries(entries)
  -- The cap you need to have a skill (75, 150, 225, 300).
  local function CapNeeded(s)
    if s <= 75 then return 75 end
    if s <= 150 then return 150 end
    if s <= 225 then return 225 end
    return 300
  end
  for _, e in ipairs(entries) do
    local last = steps[#steps]
    if e.kind == "learn" then
      -- (with the trainer visit right before it, when nothing is made in between, and only when
      -- you can learn it on that visit: 21/11/2026, print do usuário em Alquimia 225/225: the
      -- Artisan rank (from 200) took in the Elixir of Greater Intellect (learned at 235) and waited
      -- for skill 235, which the cap of 225 never lets you reach; the guide stood still)
      local sameVisit = last and last.kind == "train"
        and (last.cap and e.at <= last.cap - 75 or not last.cap and CapNeeded(e.at) == CapNeeded(last.at))
      if sameVisit then
        last.recipes[#last.recipes + 1] = e.stage
        last.at = math.max(last.at, e.at)
      else
        steps[#steps + 1] = { kind = "train", at = e.at, recipes = { e.stage } }
      end
    elseif e.kind == "train" then
      steps[#steps + 1] = { kind = "train", at = e.at, cap = e.cap, fee = e.fee, level = e.level, recipes = {} }
    else
      steps[#steps + 1] = e
    end
  end
end

-- Gathering and Skinning: a step for each rank's stretch, and the ranks between them.
local function GatheringSteps(skill, steps)
  local entries = {}
  for _, tier in ipairs(TIERS) do
    entries[#entries + 1] = { kind = skill == SKINNING and "skin" or "gather", at = tier[1], order = 4,
      from = tier[1], to = tier[2] }
  end
  AddRanks(skill, entries, 300)
  SortEntries(entries)
  for _, e in ipairs(entries) do
    if e.kind == "train" then e.recipes = {} end
    steps[#steps + 1] = e
  end
end

local guides = {} -- [skill] = the guide (made once a session: the plans don't change)

function ns.ProfessionGuideFor(skill)
  local faction = Api.GetPlayerFaction() == "Horde" and "Horde" or "Alliance"
  local kept = guides[skill]
  if kept and kept.faction == faction then return kept end
  if not ns.HasProfessionGuide(skill) then return nil end
  local steps = { { kind = "start", at = 0, cap = 75 } }
  local plan = Plan(skill)
  if plan and not GATHER[skill] and skill ~= SKINNING then
    CraftingSteps(skill, plan, steps)
  else
    GatheringSteps(skill, steps)
  end
  for _, step in ipairs(steps) do
    step.action = "prof"
    step.skill = skill
    step.key = StepKey(step)
    step.order = nil
  end
  local guide = { id = "prof-" .. skill, kind = "profession", format = 1, skill = skill, faction = faction,
    steps = steps, quests = {}, npcs = {}, objects = {}, items = {} }
  guides[skill] = guide
  return guide
end

-- Following one -----------------------------------------------------------------------------------

-- The profession guide you follow (its skill line), or nil.
function ns.ProfessionGuideSkill()
  local skill = ns.charDB and ns.charDB.craftGuide
  if skill and not ns.HasProfessionGuide(skill) then return nil end
  return skill
end

-- The guide the window shows instead of the leveling one, or nil.
function ns.ActiveProfessionGuide()
  local skill = ns.ProfessionGuideSkill()
  return skill and ns.ProfessionGuideFor(skill) or nil
end

function ns.StartProfessionGuide(skill)
  if not (ns.charDB and skill and ns.HasProfessionGuide(skill)) then return end
  ns.charDB.craftGuide = skill
  ns.charDB.profTrip = nil
  if ns.UpdateShoppingList then ns.UpdateShoppingList() end
  if ns.IsWindowShown and not ns.IsWindowShown() and ns.SetWindowShown then ns.SetWindowShown(true) end
  ns.Refresh()
end

-- Back to the leveling guide.
function ns.StopProfessionGuide()
  if not ns.charDB then return end
  ns.charDB.craftGuide = nil
  ns.charDB.profTrip = nil
  if ns.UpdateShoppingList then ns.UpdateShoppingList() end
  ns.Refresh()
end

-- What is done ---------------------------------------------------------------------------------

-- Whether you know a stretch's recipe: the game (a spell you know), the profession window the last
-- time it was open (CraftPlan.lua), or a trainer that showed it learned (charDB.knownRecipes[skill].trained).
local function KnowsRecipe(skill, stage)
  if stage.spell and Api.IsSpellKnown(stage.spell) then return true end
  if ns.KnowsCraftRecipe and ns.KnowsCraftRecipe(skill, stage) then return true end
  local known = ns.charDB and ns.charDB.knownRecipes and ns.charDB.knownRecipes[skill]
  local name = ns.CraftRecipeName and ns.CraftRecipeName(stage)
  return known and known.trained and name and known.trained[name] and true or false
end

-- Whether a recipe of the plan is still needed: not known, and your skill not past its stretch.
local function RecipeNeeded(skill, index, rank)
  local plan = Plan(skill)
  local stage = plan and plan[index]
  if not stage or rank >= stage.to then return false end
  return not KnowsRecipe(skill, stage)
end

local function StepStatus(guide, step, p, level)
  local rank, cap = p and p.rank or 0, p and p.max or 0
  local skill = guide.skill
  if step.kind == "start" then return p and DONE or PENDING end
  if not p then return SKIPPED, "start" end
  if step.kind == "train" or step.kind == "book" or step.kind == "rquest" then
    local rankDone = not step.cap or cap >= step.cap
    local recipesDone = true
    for _, index in ipairs(step.recipes or {}) do
      if RecipeNeeded(skill, index, rank) then recipesDone = false end
    end
    if rankDone and recipesDone then return DONE end
    if rank < step.at then return SKIPPED, "skill" end
    if level < (step.level or 0) then return SKIPPED, "level" end
    -- (only the rank left: it waits for your rank's cap, while the recipe you make still gives
    -- points; 21/11/2026, at Tailoring 140/150 the guide sent you to train Expert with 10 points to go)
    if recipesDone and rank < cap then return SKIPPED, "later" end
    return PENDING
  end
  if step.kind == "buy" then
    if not RecipeNeeded(skill, step.stage, rank) then return DONE end
    if rank < step.at then return SKIPPED, "skill" end
    return PENDING
  end
  -- craft, gather, skin
  if rank >= step.to then return DONE end
  if cap <= rank and cap < step.to then return SKIPPED, "capped" end
  return PENDING
end

-- Like ns.GetGuideState (Guide.lua): pending (in order), how many are done, status and reason
-- by step.
function ns.ProfessionGuideState(guide)
  local p = Mine(guide.skill)
  local level = Api.GetPlayerLevel() or 0
  local pending, status, reason, done = {}, {}, {}, 0
  for i, step in ipairs(guide.steps) do
    local s, why = StepStatus(guide, step, p, level)
    status[i], reason[i] = s, why
    if s == PENDING then pending[#pending + 1] = i end
    if s == DONE then done = done + 1 end
  end
  return pending, done, status, reason
end

-- Your rank in the guide's profession: { name, rank, max }, or nil.
function ns.ProfessionGuideRank(guide)
  local p = guide and Mine(guide.skill)
  if p then return p end
  return guide and { name = ns.ProfessionName(guide.skill) or "?", rank = 0, max = 0 } or nil
end

-- Where to go -----------------------------------------------------------------------------------

local function Here()
  local mapID = Api.GetPlayerMapID()
  local px, py
  if mapID then px, py = Api.GetPlayerPosition(mapID) end
  if not px then return nil end
  local north, west, continent = Api.MapToWorld(mapID, px, py)
  return mapID, px, py, north, west, continent
end

local function WorldOf(point)
  if point.worldNorth == nil then
    local north, west, continent = Api.MapToWorld(point.mapID, point.x / 100, point.y / 100)
    point.worldNorth, point.worldWest, point.worldContinent = north or false, west, continent
  end
  if not point.worldNorth then return nil end
  return point.worldNorth, point.worldWest, point.worldContinent
end

-- Of points ({ mapID, x, y }), the one to go to: of the CANDIDATES nearest in a straight line on
-- your continent (every one when none is there), the nearest by travel time (Travel.lua). Kept for
-- `key` a while, or until you move off.
local choice = {}
local function Choose(key, points)
  local mapID, px, py, pn, pw, pc = Here()
  if not mapID then return points[1] end
  local now = Api.GetTime()
  if choice.key == key and choice.point and now - choice.at < CHOICE_KEEP and choice.north
    and (pn - choice.north) ^ 2 + (pw - choice.west) ^ 2 < CHOICE_MOVED * CHOICE_MOVED then
    return choice.point
  end
  local near, far = {}, {}
  for _, point in ipairs(points) do
    local north, west, continent = WorldOf(point)
    if north and continent == pc then
      near[#near + 1] = { point = point, d = (north - pn) ^ 2 + (west - pw) ^ 2 }
    elseif north then
      far[#far + 1] = { point = point }
    end
  end
  table.sort(near, function(a, b) return a.d < b.d end)
  local pool = #near > 0 and near or far
  local best, bestCost
  for i = 1, math.min(#pool, CANDIDATES) do
    local point = pool[i].point
    local cost = ns.SideTripCost and ns.SideTripCost(mapID, px, py, point.mapID, point.x / 100, point.y / 100)
    if cost and (not bestCost or cost < bestCost) then best, bestCost = point, cost end
  end
  best = best or (pool[1] and pool[1].point)
  choice = { key = key, point = best, at = now, north = pn, west = pw }
  return best
end

local function CapFor(skill)
  if skill <= 150 then return 150 end
  if skill <= 225 then return 225 end
  return 300
end

-- The trainers who teach a step: its rank, and its recipes (the cap of the highest one's skill).
local function TrainerUpTo(guide, step)
  local upTo = step.cap or 75
  local plan = Plan(guide.skill)
  for _, index in ipairs(step.recipes or {}) do
    local stage = plan and plan[index]
    if stage then upTo = math.max(upTo, CapFor(stage.learn or stage.from)) end
  end
  return upTo
end

local function TrainerFor(guide, step)
  local skill = guide.skill
  local upTo = TrainerUpTo(guide, step)
  local points = {}
  for _, t in ipairs(ns.ProfessionTrainers and ns.ProfessionTrainers(skill, upTo) or {}) do points[#points + 1] = t.trainer end
  -- (no trainer teaches past Journeyman First Aid: the doctor of the Artisan quest teaches its
  -- Artisan recipes, Runecloth Bandage)
  local quest = #points == 0 and QUESTS[skill] and QUESTS[skill][guide.faction]
  if quest then points[1] = { npc = quest[2], name = quest[3], mapID = quest[4], x = quest[5], y = quest[6] } end
  if #points == 0 then return nil end
  return Choose(guide.id .. ":" .. guide.faction .. ":" .. step.key, points)
end

-- The vendors of an item among the profession's recipe vendors (Data/Professions.lua).
local function VendorOf(guide, step, item)
  local points = {}
  for _, v in ipairs(ns.RecipeVendors and ns.RecipeVendors(guide.skill) or {}) do
    for _, id in ipairs(v.vendor.items or {}) do
      if id == item then
        points[#points + 1] = v.vendor
        break
      end
    end
  end
  if #points == 0 then return nil end
  return Choose(guide.id .. ":" .. guide.faction .. ":" .. step.key, points)
end

-- Steps done next door ------------------------------------------------------------------------------
-- 22/11/2026, the user: sent to Feathermoon to buy the Nature Protection Potion recipe at about 190,
-- then home, and at 225 all the way back, to Kylanna Windwhisper next to that vendor, for Artisan
-- ("seria interessante o addon entender e já me fazer treinar ali"). Two things now:
--   at a trainer or vendor, what it does for the guide that you can do already is done now (a rank
--   that waited for your rank's cap, a recipe further on: ns.ProfessionStepHere);
--   where the guide sends you (or where you are), a rank or recipe a few points of skill away, taught
--   in the same place, is said: make the points there and train before you leave
--   (ns.ProfessionNearby).
local HERE_YARDS = 100 -- you are at that trainer or vendor
local NEAR_YARDS = 150 -- the same place as where the guide sends you
local NEAR_SKILL = 15 -- points of skill still to make there, at most

local function DistanceOf(point, north, west, continent)
  local n, w, c = WorldOf(point)
  if not n or c ~= continent then return math.huge end
  return math.sqrt((n - north) ^ 2 + (w - west) ^ 2)
end

-- Who does a step (a trainer for a rank or recipes, a vendor for a recipe or book) within `yards` of
-- a point in the world: the nearest, or nil.
local function PlaceNear(guide, step, north, west, continent, yards)
  local best, bestDistance
  local function Try(point)
    local d = DistanceOf(point, north, west, continent)
    if d <= yards and (not bestDistance or d < bestDistance) then best, bestDistance = point, d end
  end
  if step.kind == "train" then
    for _, t in ipairs(ns.ProfessionTrainers and ns.ProfessionTrainers(guide.skill, TrainerUpTo(guide, step)) or {}) do
      Try(t.trainer)
    end
  elseif step.kind == "buy" or step.kind == "book" then
    for _, v in ipairs(ns.RecipeVendors and ns.RecipeVendors(guide.skill) or {}) do
      for _, id in ipairs(v.vendor.items or {}) do
        if id == step.item then
          Try(v.vendor)
          break
        end
      end
    end
  end
  return best
end

-- The step to do now because who does it is right next to you, or nil.
function ns.ProfessionStepHere(guide, status, reason)
  local mapID, _, _, north, west, continent = Here()
  if not mapID then return nil end
  for i, step in ipairs(guide.steps) do
    local s = status[i]
    if (step.kind == "train" or step.kind == "buy" or step.kind == "book")
      and (s == PENDING or s == SKIPPED and reason[i] == "later")
      and PlaceNear(guide, step, north, west, continent, HERE_YARDS) then
      return i
    end
  end
  return nil
end

local function NameOf(point)
  return point and (ns.Localized(point.name) or point.name) or "?"
end

local function NpcTarget(point, title, detail)
  return {
    npc = point.npc, name = NameOf(point), mapID = point.mapID, x = point.x, y = point.y, profGuide = true,
    title = title, detail = detail, arrowLabel = title,
    step = { action = "trainer", npc = point.npc, map = point.mapID, x = point.x, y = point.y },
  }
end

-- Where a material comes from for you: the plan's source, but "the auction house" for one the
-- plan says a vendor sells when no vendor of your faction does (a Mana Potion for the Horde).
local function SourceOf(m)
  if m.src == "vendor" and not (ns.ReagentVendor and ns.ReagentVendor(m.item)) then return "ah" end
  return m.src
end

-- The materials a craft step still needs from a vendor, as items.
local function VendorMaterials(need)
  local items = {}
  for _, m in ipairs(need and need.materials or {}) do
    if (m.have or 0) < m.need and SourceOf(m) == "vendor" then items[#items + 1] = m.item end
  end
  return items
end

local function Needs(guide, step, p)
  if step.kind ~= "craft" or not ns.CraftStageNeeds then return nil end
  return ns.CraftStageNeeds(guide.skill, step.stage, p and p.rank or 1, p and p.max or 75)
end

-- One trip to a trainer far from any auction house (10/12/2026, the user, Alchemy with Kylanna
-- Windwhisper in Feralas: "treino com o cara até tal nível, aí eu tenho que voltar lá para casa de
-- leilão... comprar as coisas, depois voltar pro cara"; "compra toda essa lista aqui e vai lá
-- treinar do lado do treinador"). When the next trainer the guide sends you to has no auction house
-- near (none of the trainers who teach that step), the materials of every craft from your skill up
-- to where the guide would send you somewhere else again (a trainer or vendor not next to that one,
-- or the cap you will have) are one list: bought at once, and the crafts made next to the trainer,
-- before and after training. { trainer, index (the trainer's step), upTo, materials, make }, or nil.
local AUCTION_NEAR = 400 -- yards: a trainer this near an auction house is not far from it
local batchKept = {}
local function NearAuction(point)
  local n, w, c = WorldOf(point)
  if not n then return true end
  local faction = Api.GetPlayerFaction()
  local wanted = faction == "Horde" and "H" or "A"
  local services = ns.travelData and ns.travelData.services
  for _, a in ipairs(services and services.auctioneer or {}) do
    if (a.faction == nil or a.faction == "AH" or a.faction == wanted)
      and not (ns.IsEnemyHome and ns.IsEnemyHome(a.mapID, faction))
      and DistanceOf(a, n, w, c) <= AUCTION_NEAR then
      return true
    end
  end
  return false
end

local function Batch(guide)
  local p = Mine(guide.skill)
  local plan = Plan(guide.skill)
  if not (p and plan) or GATHER[guide.skill] or guide.skill == SKINNING then return nil end
  local now = Api.GetTime()
  local kept = batchKept[guide.skill]
  if kept and now - kept.at < 2 and kept.rank == p.rank and kept.max == p.max then
    -- (what you have changes with every purchase: counted again)
    for _, m in ipairs(kept.batch and kept.batch.materials or {}) do m.have = Api.GetItemCountAll(m.item) end
    return kept.batch
  end
  local batch
  local pending, _, status = ns.ProfessionGuideState(guide)
  local level = Api.GetPlayerLevel() or 0
  local steps = guide.steps
  -- the next place the guide sends you to: a trainer far from an auction house, or no batch
  local farIndex, trainer
  for i = pending[1] or #steps + 1, #steps do
    local step = steps[i]
    if status[i] ~= DONE then
      if step.kind == "train" then
        if level >= (step.level or 0) then
          local trainers = ns.ProfessionTrainers and ns.ProfessionTrainers(guide.skill, TrainerUpTo(guide, step)) or {}
          local nearest, nearestD
          local _, _, _, pn, pw, pc = Here()
          for _, t in ipairs(trainers) do
            if NearAuction(t.trainer) then nearest = nil break end
            local d = pn and DistanceOf(t.trainer, pn, pw, pc) or 0
            if not nearestD or d < nearestD then nearest, nearestD = t.trainer, d end
          end
          if nearest then farIndex, trainer = i, nearest end
        end
        break
      elseif step.kind == "buy" or step.kind == "book" then
        -- (a recipe bought where there is an auction house on the way, Booty Bay's Glyx Brewright:
        -- the list is bought there too)
        local nearAuction = false
        for _, v in ipairs(ns.RecipeVendors and ns.RecipeVendors(guide.skill) or {}) do
          for _, id in ipairs(v.vendor.items or {}) do
            if id == step.item and NearAuction(v.vendor) then nearAuction = true end
          end
        end
        if not nearAuction then break end
      elseif step.kind == "rquest" then
        break
      end
    end
  end
  if farIndex then
    local far = steps[farIndex]
    local cap = math.max(p.max or 0, far.cap or 0)
    local upTo = plan[#plan].to
    local n, w, c = WorldOf(trainer)
    for j = farIndex + 1, #steps do
      local step = steps[j]
      if status[j] ~= DONE and step.kind ~= "craft" then
        if (step.kind == "train" or step.kind == "buy" or step.kind == "book")
          and level >= (step.level or 0) and PlaceNear(guide, step, n, w, c, NEAR_YARDS) then
          if step.cap then cap = math.max(cap, step.cap) end
        else
          upTo = step.at
          break
        end
      end
    end
    upTo = math.min(upTo, cap)
    -- (worth it only when something is made after training there)
    if upTo > (far.cap and (p.max or 0) or far.at) and ns.CraftShopping then
      local shopping = ns.CraftShopping(guide.skill, p.rank, upTo)
      if shopping and #shopping.materials > 0 then
        batch = { trainer = trainer, index = farIndex, upTo = upTo, materials = shopping.materials, make = shopping.make,
          spare = shopping.spare }
      end
    end
  end
  batchKept[guide.skill] = { at = now, rank = p.rank, max = p.max, batch = batch }
  return batch
end
ns.ProfessionBatch = Batch

-- What the batch still needs bought: from the auction house (anything but a vendor's), and from a
-- vendor.
local function BatchMissing(batch)
  local auction, vendor = {}, {}
  for _, m in ipairs(batch.materials) do
    if (m.have or 0) < m.need then
      if SourceOf(m) == "vendor" then vendor[#vendor + 1] = m.item else auction[#auction + 1] = m end
    end
  end
  return auction, vendor
end

-- The batch's list for the auction house panel (CraftPlan.lua's shopping list), or nil.
function ns.ProfessionBatchShopping(skill)
  local guide = ns.ProfessionGuideFor(skill)
  local batch = guide and Batch(guide)
  if not batch then return nil end
  return batch.materials, batch.upTo
end

-- Where to go for a batch: a vendor for what a vendor sells, the auction house for the rest, then
-- the trainer, to craft next to it. For the craft steps before that trainer and the trainer's own.
local function BatchTarget(guide, step)
  local batch = Batch(guide)
  if not batch or not (step.kind == "craft" or guide.steps[batch.index] == step) then return nil end
  -- (by the trainer, its own step is done there and then: train first)
  if step.kind == "train" then
    local mapID, _, _, pn, pw, pc = Here()
    if mapID and DistanceOf(batch.trainer, pn, pw, pc) <= NEAR_YARDS then return nil end
  end
  local auction, vendor = BatchMissing(batch)
  if #vendor > 0 and ns.ReagentVendor then
    local seller = ns.ReagentVendor(vendor) or ns.ReagentVendor(vendor[1])
    if seller then
      local names = {}
      for _, item in ipairs(vendor) do names[#names + 1] = ns.CraftItemName(item) end
      return NpcTarget(seller, L.PGUIDE_BUY_FROM:format(NameOf(seller)), table.concat(names, ", "))
    end
  end
  if #auction > 0 then
    local auctioneer = ns.WhereChoose and ns.WhereChoose("auction")
    if auctioneer then
      return NpcTarget(auctioneer, L.PGUIDE_BATCH_AH_TITLE,
        L.PGUIDE_BATCH_AH_DETAIL:format(ns.ProfessionName(guide.skill) or "?", batch.upTo, NameOf(batch.trainer)))
    end
  end
  return NpcTarget(batch.trainer, L.PGUIDE_BATCH_GO_TITLE:format(NameOf(batch.trainer)),
    L.PGUIDE_BATCH_GO_DETAIL:format(ns.ZoneName(batch.trainer.mapID)))
end

-- Where the step is done, as a trip target (Guide.lua puts it in state.trainer: the arrow, the way
-- there, the maps), or nil (making something is done anywhere).
function ns.ProfessionStepTarget(guide, step)
  if not (guide and step) then return nil end
  local p = Mine(guide.skill)
  -- (a gathering route you asked for still comes first: MaterialCare)
  local trip = ns.charDB and ns.charDB.profTrip
  if not (trip and trip.kind == "gather" and trip.forItem) then
    local target = BatchTarget(guide, step)
    if target then return target end
  end
  if step.kind == "start" or step.kind == "train" then
    local trainer = TrainerFor(guide, step)
    if not trainer then return nil end
    -- (a trainer inside a dungeon, at its entrance: Annora, Artisan Enchanting, in Uldaman)
    local dungeon
    for _, g in ipairs(trainer.dungeon and ns.guides or {}) do
      if g.dungeons and g.dungeons[trainer.dungeon] then dungeon = ns.DungeonName(g, trainer.dungeon) break end
    end
    local detail = dungeon and L.PGUIDE_WHERE_DUNGEON:format(dungeon) or L.PGUIDE_WHERE:format(ns.ZoneName(trainer.mapID))
    return NpcTarget(trainer, L.STOP_TRAINER:format(NameOf(trainer)), detail)
  end
  if step.kind == "book" or step.kind == "buy" then
    local vendor = VendorOf(guide, step, step.item)
    if not vendor then return nil end
    return NpcTarget(vendor, L.PGUIDE_BUY_FROM:format(NameOf(vendor)), L.PGUIDE_WHERE:format(ns.ZoneName(vendor.mapID)))
  end
  if step.kind == "rquest" then
    local q = QUESTS[guide.skill] and QUESTS[guide.skill][Api.GetPlayerFaction() == "Horde" and "Horde" or "Alliance"]
    if not q then return nil end
    local point = { npc = q[2], name = q[3], mapID = q[4], x = q[5], y = q[6] }
    return NpcTarget(point, L.STOP_TALK:format(NameOf(point)), L.PGUIDE_WHERE:format(ns.ZoneName(point.mapID)))
  end
  if step.kind == "gather" then
    -- a drawn route for your skill now, else the route of the vein or herb that gives you points
    -- now (Professions.lua)
    if not p then return nil end
    local trip = ns.charDB and ns.charDB.profTrip
    local keep = trip and trip.kind == "gather" and trip.skill == guide.skill and not trip.forItem
    if keep and trip.route then
      keep = ns.DrawnRouteFits(guide.skill, trip.route, p.rank)
    elseif keep then
      local advice = ns.GatherAdvice(guide.skill, p.rank, Api.GetPlayerLevel())
      keep = advice and trip.node == advice.node.name and #ns.DrawnRoutes(guide.skill, p.rank) == 0
    end
    if not keep then
      if not (ns.MakeGatherRoute and ns.MakeGatherRoute(guide.skill)) then return nil end
    end
    local target = ns.ProfessionTrip and ns.ProfessionTrip()
    if target then target.profGuide = true end
    return target
  end
  if step.kind == "craft" then
    local need = Needs(guide, step, p)
    -- a gathering route you asked for (the row under the step, MaterialCare), until you have enough
    local trip = ns.charDB and ns.charDB.profTrip
    if trip and trip.kind == "gather" and trip.forItem then
      local missing = false
      for _, m in ipairs(need and need.materials or {}) do
        if m.item == trip.forItem and (m.have or 0) < m.need then missing = true end
      end
      if missing then
        local target = ns.ProfessionTrip and ns.ProfessionTrip()
        if target then return target end
      else
        ns.charDB.profTrip = nil
      end
    end
    -- what a vendor sells and you don't have yet: the vendor nearest who has it all
    local items = VendorMaterials(need)
    if #items == 0 then
      -- (nothing to buy, but some in the bank: the nearest banker)
      local inBank = {}
      for _, m in ipairs(need and need.materials or {}) do
        if ns.CraftInBank(m) > 0 then inBank[#inBank + 1] = ns.CraftItemName(m.item) end
      end
      local banker = #inBank > 0 and ns.WhereChoose and ns.WhereChoose("bank")
      if banker then return NpcTarget(banker, L.WHERE_GO_BANK, L.PGUIDE_BANK_TAKE:format(table.concat(inBank, ", "))) end
      return nil
    end
    if not ns.ReagentVendor then return nil end
    local vendor = ns.ReagentVendor(items) or ns.ReagentVendor(items[1])
    if not vendor then return nil end
    local names = {}
    for _, item in ipairs(items) do names[#names + 1] = ns.CraftItemName(item) end
    return NpcTarget(vendor, L.PGUIDE_BUY_FROM:format(NameOf(vendor)), table.concat(names, ", "))
  end
  return nil
end

-- What the window says ------------------------------------------------------------------------------

local function StageName(guide, index)
  local stage = (Plan(guide.skill) or {})[index]
  return stage and ns.CraftRecipeName(stage) or "?"
end

-- "Learn Alchemy", "Train: up to 150", "Make Minor Healing Potion, 1 to 60": a step in one line
-- (the list of steps, the arrow, /gm step).
function ns.ProfessionStepText(guide, step)
  local name = ns.ProfessionName(guide.skill) or "?"
  if step.kind == "start" then return L.PGUIDE_SHORT_START:format(name) end
  if step.kind == "train" then
    if step.cap then return L.PGUIDE_SHORT_RANK:format(step.cap) end
    local names = {}
    for _, index in ipairs(step.recipes or {}) do names[#names + 1] = StageName(guide, index) end
    return L.PGUIDE_SHORT_LEARN:format(table.concat(names, ", "))
  end
  if step.kind == "book" then return L.PGUIDE_SHORT_BOOK:format(ns.CraftItemName(step.item), step.cap) end
  if step.kind == "rquest" then return L.PGUIDE_SHORT_QUEST:format(step.cap) end
  if step.kind == "buy" then return L.PGUIDE_SHORT_BUY:format(ns.CraftItemName(step.item)) end
  if step.kind == "craft" then return L.PGUIDE_SHORT_CRAFT:format(StageName(guide, step.stage), step.from, step.to) end
  if step.kind == "skin" then return L.PGUIDE_SHORT_SKIN:format(step.from, step.to) end
  -- (the stretch you are in: the vein or herb that gives you points now, "Tin Vein, 75 to 150")
  local p = Mine(guide.skill)
  if p and p.rank >= step.from and p.rank < step.to then
    local advice = ns.GatherAdvice(guide.skill, p.rank, Api.GetPlayerLevel())
    if advice then name = ns.Localized(advice.node.name) or advice.node.name end
  end
  return L.PGUIDE_SHORT_GATHER:format(name, step.from, step.to)
end

local function Wait(guide, step, reason)
  if reason == "skill" then return L.PGUIDE_WAIT_SKILL:format(ns.ProfessionName(guide.skill) or "?", step.at) end
  if reason == "level" then return L.PGUIDE_WAIT_LEVEL:format(step.level or 0) end
  if reason == "capped" then return L.PGUIDE_WAIT_CAPPED end
  if reason == "later" then return L.PGUIDE_WAIT_LATER end
  if reason == "start" then return L.PGUIDE_WAIT_START:format(ns.ProfessionName(guide.skill) or "?") end
  return nil
end

local function PrimaryCount()
  local n = 0
  for _, p in ipairs(ns.MyProfessions and ns.MyProfessions() or {}) do
    if PRIMARY[p.skill] then n = n + 1 end
  end
  return n
end

-- A rank or recipe further on, taught in the same place as where the current step takes you (or
-- where you are, for a step done anywhere), that you can learn now or in a few points of skill: the
-- text to say so, or nil. (Within your rank's cap, or the cap the rank you train now gives.)
function ns.ProfessionNearby(guide, state)
  local p = Mine(guide.skill)
  if not (p and state.step and state.status) then return nil end
  -- (the places: where the step takes you, and where you are)
  local places = {}
  local target = state.trainer
  if target and target.mapID and target.x then
    local n, w, c = Api.MapToWorld(target.mapID, target.x / 100, target.y / 100)
    if n then places[#places + 1] = { n, w, c } end
  end
  local mapID, _, _, pn, pw, pc = Here()
  if mapID and pn then places[#places + 1] = { pn, pw, pc } end
  if #places == 0 then return nil end
  local cap = p.max or 0
  if state.step.kind == "train" and state.step.cap and state.stepStatus ~= DONE then cap = math.max(cap, state.step.cap) end
  local level = Api.GetPlayerLevel() or 0
  local profession = ns.ProfessionName(guide.skill) or "?"
  for i, step in ipairs(guide.steps) do
    local s, why = state.status[i], state.reason and state.reason[i]
    local soon = s == SKIPPED and why == "skill" and step.at <= cap and step.at - (p.rank or 0) <= NEAR_SKILL
    local now = s == PENDING or s == SKIPPED and why == "later"
    if i ~= state.index and step.kind == "train" and (soon or now) and level >= (step.level or 0) then
      local near
      for _, place in ipairs(places) do
        near = near or PlaceNear(guide, step, place[1], place[2], place[3], NEAR_YARDS)
      end
      if near then
        local who = NameOf(near)
        local gap = step.at - (p.rank or 0)
        local recipe = step.recipes and step.recipes[1] and StageName(guide, step.recipes[1])
        if step.cap then
          return soon and L.PGUIDE_NEAR_RANK_SOON:format(who, step.cap, profession, step.at, gap)
            or L.PGUIDE_NEAR_RANK_NOW:format(who, step.cap)
        elseif recipe then
          return soon and L.PGUIDE_NEAR_RECIPE_SOON:format(who, recipe, profession, step.at, gap)
            or L.PGUIDE_NEAR_RECIPE_NOW:format(who, recipe)
        end
      end
    end
  end
  return nil
end

-- A batch's lines in the stop (Batch): why, and the whole list with what you have.
local function BatchLines(guide, batch, Add)
  local profession = ns.ProfessionName(guide.skill) or "?"
  local auction, vendor = BatchMissing(batch)
  local who, zone = NameOf(batch.trainer), ns.ZoneName(batch.trainer.mapID)
  if #auction + #vendor > 0 then
    Add({ text = L.PGUIDE_BATCH:format(who, zone, profession, batch.upTo), note = true, warn = true, mark = "coins", key = "batch" })
  else
    Add({ text = L.PGUIDE_BATCH_READY:format(profession, batch.upTo, who, zone), note = true, warn = true, mark = "check",
      key = "batch" })
  end
  -- (the list is for more crafts than the average: CraftPlan.lua's CraftsFor)
  if batch.spare and #auction + #vendor > 0 then Add({ text = L.PGUIDE_BATCH_SPARE, note = true, key = "bspare" }) end
  for _, e in ipairs(batch.make or {}) do
    if (e.crafts or 0) > 0 then
      Add({ text = L.PGUIDE_MAKE:format(e.crafts, ns.CraftItemName(e.item)), mark = "objective", key = "bmake:" .. e.item })
    end
  end
  for _, m in ipairs(batch.materials) do
    local have = math.min(m.have or 0, m.need)
    local bank = ns.CraftInBank(m)
    local text = bank > 0 and L.PGUIDE_MATERIAL_BANK:format(ns.CraftItemName(m.item), have, m.need, bank)
      or L.PGUIDE_MATERIAL:format(ns.CraftItemName(m.item), have, m.need)
    local sub = have < m.need and ns.CraftSourceText(SourceOf(m)) or (bank > 0 and L.PGUIDE_BANK_FETCH) or nil
    Add({ text = text, sub = sub, done = have >= m.need and bank == 0, mark = "objective", key = "bmat:" .. m.item })
  end
  local cost = ns.CraftCost and ns.CraftCost(batch.materials)
  if cost and cost > 0 and Api.MoneyText then Add({ text = L.PGUIDE_COST:format(Api.MoneyText(cost)), note = true, key = "bcost" }) end
end

-- The stop's view: { title, detail, lines = { { text, sub, mark, done, main, note, warn, key } } }.
-- `main`: the line to do now (on the silver strip, unless the way there is first); `note`: a quiet
-- line; `warn`: a note with the warning pin.
function ns.ProfessionStopView(guide, state)
  local step = state.step
  local p = Mine(guide.skill)
  local name = ns.ProfessionName(guide.skill) or "?"
  local rank, cap = p and p.rank or 0, p and p.max or 0
  local status, reason = state.stepStatus, state.stepReason
  local isDone = status == DONE
  -- (your skill is on the bar under the stop: the detail is the stretch, for what has one)
  local view = { lines = {}, detail = step.to and L.PGUIDE_RANGE:format(step.from, step.to) or nil }
  local lines = view.lines
  local function Add(line) lines[#lines + 1] = line end
  -- (a step done now next door doesn't wait for anything: "you can learn it already..." would say otherwise)
  local wait = not isDone and status ~= PENDING and not state.here and Wait(guide, step, reason)
  local unsure = ns.charDB and not (ns.charDB.knownRecipes and ns.charDB.knownRecipes[guide.skill])

  if step.kind == "start" then
    view.title = L.PGUIDE_SHORT_START:format(name)
    Add({ text = L.PGUIDE_START_LINE:format(name), done = isDone, main = true, mark = "plus", key = "start" })
    if not isDone and PRIMARY[guide.skill] and PrimaryCount() >= 2 then
      Add({ text = L.PGUIDE_START_FULL, note = true, warn = true, mark = "bang", key = "full" })
    end
  elseif step.kind == "train" then
    view.title = L.PGUIDE_TRAIN_TITLE:format(name)
    if step.cap then
      local fee = step.fee and step.fee > 0 and Api.MoneyText and Api.MoneyText(step.fee)
      Add({ text = fee and L.PGUIDE_RANK_FEE:format(step.cap, fee) or L.PGUIDE_RANK:format(step.cap),
        done = cap >= step.cap, main = true, mark = "plus", key = "rank" })
    end
    for _, index in ipairs(step.recipes or {}) do
      Add({ text = L.PGUIDE_RECIPE:format(StageName(guide, index)), done = not RecipeNeeded(guide.skill, index, rank),
        main = true, mark = "plus", key = "recipe:" .. index })
    end
    if wait then Add({ text = wait, note = true, key = "wait" }) end
    local batch = not isDone and Batch(guide)
    if batch and guide.steps[batch.index] == step then BatchLines(guide, batch, Add) end
    if #(step.recipes or {}) > 0 and unsure and not isDone then
      Add({ text = L.PGUIDE_UNSURE:format(name), note = true, key = "unsure" })
    end
  elseif step.kind == "book" then
    view.title = L.PGUIDE_BOOK_TITLE
    local price = step.price and Api.MoneyText and Api.MoneyText(step.price)
    Add({ text = L.PGUIDE_BOOK_LINE:format(ns.CraftItemName(step.item), step.cap), sub = price, done = cap >= step.cap,
      main = true, mark = "plus", key = "book" })
    if not state.trainer and not isDone then Add({ text = L.PGUIDE_BUY_ANY, note = true, key = "any" }) end
    if wait then Add({ text = wait, note = true, key = "wait" }) end
  elseif step.kind == "rquest" then
    view.title = L.PGUIDE_QUEST_TITLE
    local q = QUESTS[guide.skill] and QUESTS[guide.skill][Api.GetPlayerFaction() == "Horde" and "Horde" or "Alliance"]
    local title = q and (ns.GameQuestName and ns.GameQuestName(q[1])) or (q and ns.questMapData and ns.questMapData.quests[q[1]]
      and ns.Localized(ns.questMapData.quests[q[1]][1])) or "?"
    Add({ text = L.PGUIDE_QUEST_LINE:format(title, q and (ns.Localized(q[3]) or q[3]) or "?", step.cap), done = cap >= step.cap,
      main = true, mark = "bang", key = "quest" })
    if wait then Add({ text = wait, note = true, key = "wait" }) end
  elseif step.kind == "buy" then
    view.title = L.PGUIDE_BUY_TITLE
    Add({ text = L.PGUIDE_BUY_LINE:format(ns.CraftItemName(step.item)), sub = L.PGUIDE_FOR:format(StageName(guide, step.stage)),
      done = isDone, main = true, mark = "plus", key = "buy" })
    if not state.trainer and not isDone then Add({ text = L.PGUIDE_BUY_ANY, note = true, key = "any" }) end
    -- (bought with Merchant's Favor at a trade camp; or a recipe item new in Forever, which may ask for
    -- a reputation: Data/CraftPlans.lua's favor and unsure)
    local stage = (Plan(guide.skill) or {})[step.stage]
    if stage and stage.favor and not isDone then
      local price = ns.db and ns.db.favor and ns.db.favor.prices and ns.db.favor.prices[step.item]
      Add({ text = price and L.PGUIDE_FAVOR_PRICE:format(price, ns.FavorName()) or L.PGUIDE_FAVOR_BUY:format(ns.FavorName()),
        note = true, warn = true, mark = "bang", key = "favor" })
    elseif stage and stage.unsure and not isDone then
      Add({ text = L.PGUIDE_UNSURE_REP, note = true, key = "rep" })
    end
    -- (on the way to a trainer far from an auction house: the list to buy here too)
    local batch = not isDone and Batch(guide)
    if batch then BatchLines(guide, batch, Add) end
    if wait then Add({ text = wait, note = true, key = "wait" }) end
    if unsure and not isDone then Add({ text = L.PGUIDE_UNSURE:format(name), note = true, key = "unsure" }) end
  elseif step.kind == "craft" then
    local recipe = StageName(guide, step.stage)
    view.title = L.PGUIDE_CRAFT_TITLE:format(recipe)
    local need = Needs(guide, step, p)
    if isDone or not need then
      Add({ text = L.PGUIDE_SHORT_CRAFT:format(recipe, step.from, step.to), done = isDone, main = true, key = "craft" })
    else
      if (need.crafts or 0) > 0 then
        Add({ text = L.PGUIDE_CRAFT_LINE:format(need.crafts, recipe, need.upTo), main = true, key = "craft" })
      else
        Add({ text = L.PGUIDE_SHORT_CRAFT:format(recipe, step.from, step.to), main = true, key = "craft" })
      end
      if need.gap then Add({ text = L.PLAN_GAP:format(rank, need.stage.from), note = true, warn = true, mark = "bang", key = "gap" }) end
      local batch = Batch(guide)
      -- (the materials are for more crafts than the average: CraftPlan.lua's CraftsFor)
      if not batch and (need.sure or 0) > (need.crafts or 0) and (need.crafts or 0) > 0 then
        Add({ text = L.PLAN_SPARE:format(need.sure), note = true, key = "spare" })
      end
      if batch then BatchLines(guide, batch, Add) end
      for _, e in ipairs(not batch and need.make or {}) do
        if (e.crafts or 0) > 0 then
          Add({ text = L.PGUIDE_MAKE:format(e.crafts, ns.CraftItemName(e.item)), mark = "objective", key = "make:" .. e.item })
        end
      end
      for _, m in ipairs(not batch and need.materials or {}) do
        local have = math.min(m.have or 0, m.need)
        -- (some in the bank: said, and not ticked until they are in your bags)
        local bank = ns.CraftInBank(m)
        local text = bank > 0 and L.PGUIDE_MATERIAL_BANK:format(ns.CraftItemName(m.item), have, m.need, bank)
          or L.PGUIDE_MATERIAL:format(ns.CraftItemName(m.item), have, m.need)
        local sub = have < m.need and ns.CraftSourceText(SourceOf(m)) or (bank > 0 and L.PGUIDE_BANK_FETCH) or nil
        Add({ text = text, sub = sub, done = have >= m.need and bank == 0, mark = "objective", key = "mat:" .. m.item })
      end
      if need.capped and not batch then Add({ text = L.PGUIDE_CRAFT_CAPPED:format(need.upTo), note = true, key = "capped" }) end
      -- (the next rank can be learned already: when you pass by a trainer; with a batch, its line says
      -- where)
      for i, s in ipairs(not batch and guide.steps or {}) do
        if s.kind == "train" and s.cap and state.reason and state.reason[i] == "later" then
          Add({ text = L.PGUIDE_CAN_TRAIN:format(s.cap), note = true, key = "canTrain" })
          break
        end
      end
      local cost = not batch and ns.CraftCost and ns.CraftCost(need.materials)
      if cost and cost > 0 and Api.MoneyText then Add({ text = L.PGUIDE_COST:format(Api.MoneyText(cost)), note = true, key = "cost" }) end
      -- (what it makes is better than what you wear: worth keeping one)
      local better = Upgrade(need.stage.item)
      if better and ns.ItemPercentText then
        Add({ text = L.PGUIDE_UPGRADE:format(ns.ItemPercentText(better)), note = true, warn = true, mark = "plus", key = "upgrade" })
      end
      Add({ text = L.PGUIDE_WINDOW:format(name), note = true, key = "window" })
    end
    if wait then Add({ text = wait, note = true, key = "wait" }) end
  elseif step.kind == "gather" then
    local advice = p and ns.GatherAdvice(guide.skill, rank, Api.GetPlayerLevel())
    local node = advice and (ns.Localized(advice.node.name) or advice.node.name)
    view.title = node and L.PGUIDE_GATHER_TITLE:format(node) or L.PGUIDE_SHORT_GATHER:format(name, step.from, step.to)
    if isDone then
      Add({ text = L.PGUIDE_SHORT_GATHER:format(name, step.from, step.to), done = true, key = "gather" })
    elseif advice then
      Add({ text = L["PROF_GATHER_" .. advice.color:upper()]:format(node), sub = L.PGUIDE_UP_TO:format(math.min(step.to, cap)),
        main = true, mark = "objective", key = "gather" })
      local zones = {}
      for _, z in ipairs(advice.zones) do
        local zone = ns.ZoneName(z.mapID)
        if z.min then zone = L.PROF_ZONE_LEVELS:format(zone, z.min, z.max) end
        zones[#zones + 1] = zone
      end
      if #zones > 0 then Add({ text = L.PROF_WHERE:format(table.concat(zones, ", ")), note = true, key = "zones" }) end
      local others = {}
      for _, o in ipairs(advice.others) do others[#others + 1] = ns.Localized(o.node.name) or o.node.name end
      if #others > 0 then Add({ text = L.PROF_ALSO:format(table.concat(others, ", ")), note = true, key = "also" }) end
      if advice.nextNode then
        Add({ text = L.PROF_NEXT_NODE:format(ns.Localized(advice.nextNode.name) or advice.nextNode.name, advice.nextNode.skill),
          note = true, key = "next" })
      end
    else
      Add({ text = L.PGUIDE_SHORT_GATHER:format(name, step.from, step.to), main = true, key = "gather" })
    end
    if wait then Add({ text = wait, note = true, key = "wait" }) end
  elseif step.kind == "skin" then
    view.title = L.PGUIDE_SKIN_TITLE
    Add({ text = L.PGUIDE_SKIN_LINE:format(ns.SkinningLevel(math.max(rank, 1)), math.min(step.to, math.max(cap, step.from))),
      sub = not isDone and L.PGUIDE_SKIN_NOTE or nil, done = isDone, main = true, mark = "objective", key = "skin" })
    if wait then Add({ text = wait, note = true, key = "wait" }) end
  end
  -- (done now because who does it is right next to you; and what is taught in the same place)
  if state.here and not isDone then Add({ text = L.PGUIDE_HERE_NOW, note = true, key = "here" }) end
  local nearby = not isDone and ns.ProfessionNearby(guide, state)
  if nearby then Add({ text = nearby, note = true, warn = true, mark = "plus", key = "nearby" }) end
  return view
end

-- A line for the Guides tab: what the guide has you do now, or nil.
function ns.ProfessionGuideNow(skill)
  local guide = ns.ProfessionGuideFor(skill)
  if not guide then return nil end
  local pending = ns.ProfessionGuideState(guide)
  local index = pending[1]
  if not index then return L.PGUIDE_ALL_DONE end
  return ns.ProfessionStepText(guide, guide.steps[index])
end

-- Merchant's Favor ---------------------------------------------------------------------------------
-- (21/11/2026, phase 2 of the profession guides; the user: "você pega umas caixinhas, coloca várias
-- coisas dentro, entrega, ganha umas moedinhas... consegue comprar novas receitas, receitas melhores")
-- WoW Forever's trade camps: Waylaid Crates drop from monsters from level 10 on; you fill one with
-- one bundle of its list (right click) and it turns into a sealed crate, which you hand in at your
-- faction's camp for Merchant's Favor (5 to 30 a crate). The camp's vendors sell recipes for it
-- (Data/CraftPlans.lua, ns.craftFavor), some of them for a reputation with the camp too. Their prices
-- and what they ask are in no free data: guide.me learns them at the camp's vendors
-- (GuideMeDB.favor = { currency, name, prices[item], asks[item] }), for every character.
-- In a profession guide, a row under the step (state.care): your Favor, your crates and the camp's
-- recipes that give points at your skill now; a click takes you to the camp (to hand in your sealed
-- crates, else to your profession's vendor). Outside the profession guide, only the crates' tooltip
-- and their mark in the bags (VendorPanel.lua): nothing in the leveling guide.

-- The camps: who takes the crates, and each profession's vendor.
local CAMPS = {
  Alliance = { place = 1433, intake = { npc = 256390, name = "Marcy Baker", mapID = 1433, x = 9.71, y = 70.86 },
    vendors = { [171] = 256729, [164] = 256730, [185] = 256731, [333] = 256732, [202] = 256733, [165] = 256734, [197] = 256735 } },
  Horde = { place = 1413, intake = { npc = 256386, name = "Dokimi", mapID = 1413, x = 50.13, y = 29.37 },
    vendors = { [171] = 248196, [164] = 248197, [185] = 248198, [333] = 248199, [202] = 248200, [165] = 248201, [197] = 248202 } },
}
local FAVOR_FACTIONS = { 2586, 2587 } -- Azeroth Commerce Authority, Durotar Supply and Logistics

local function Camp()
  return CAMPS[Api.GetPlayerFaction() == "Horde" and "Horde" or "Alliance"]
end

-- Who takes the crates, in your language.
local function IntakeName(intake)
  return ns.Localized(intake.name) or intake.name
end

-- A crate: "empty" (a Waylaid Crate to fill), "sealed" (to hand in) or nil.
function ns.CrateKind(itemID)
  if not itemID then return nil end
  if itemID >= 248765 and itemID <= 248772 then return "sealed" end
  if itemID == 248549 or (itemID >= 248682 and itemID <= 248713) then return "empty" end
  return nil
end

local function Crates()
  local empty, sealed = 0, 0
  for _, it in ipairs(Api.GetBagItems()) do
    local kind = ns.CrateKind(it.itemID)
    if kind == "sealed" then sealed = sealed + (it.count or 1) elseif kind == "empty" then empty = empty + (it.count or 1) end
  end
  return empty, sealed
end

local function FavorDB()
  if not ns.db then return nil end
  ns.db.favor = ns.db.favor or { prices = {}, asks = {} }
  return ns.db.favor
end

-- The currency's name: the game's, once a camp's vendor showed it; else ours.
function ns.FavorName()
  local db = FavorDB()
  return db and db.name or L.FAVOR_NAME
end

-- How much Merchant's Favor you have, or nil (not known until a camp's vendor showed the currency).
function ns.FavorAmount()
  local db = FavorDB()
  return db and db.currency and Api.GetCurrencyQuantity(db.currency) or nil
end

-- The camp's recipes of a profession that give points at a rank: { recipe }, the cheapest known
-- first.
function ns.FavorRecipes(skill, rank)
  local list = {}
  for _, r in ipairs(ns.craftFavor and ns.craftFavor[skill] or {}) do
    if r.learn <= rank and rank < r.gray then list[#list + 1] = r end
  end
  local prices = (FavorDB() or {}).prices or {}
  local gain = {}
  for _, r in ipairs(list) do
    local better = Upgrade(r.made)
    gain[r] = better and better.percent or 0
  end
  table.sort(list, function(a, b)
    if gain[a] ~= gain[b] then return gain[a] > gain[b] end
    local pa, pb = prices[a.item] or math.huge, prices[b.item] or math.huge
    if pa ~= pb then return pa < pb end
    return a.yellow > b.yellow
  end)
  return list
end

-- "Mooncloth Bag: 120 Merchant's Favor" (and what it asks, as the vendor's tooltip said).
local function FavorRecipeText(r)
  local db = FavorDB() or {}
  local name = ns.CraftItemName(r.made or r.item)
  local price = db.prices and db.prices[r.item]
  local text = price and L.FAVOR_RECIPE_PRICE:format(name, price, ns.FavorName()) or L.FAVOR_RECIPE_NO_PRICE:format(name)
  local ask = db.asks and db.asks[r.item]
  if ask then text = text .. " (" .. ask .. ")" end
  local better = Upgrade(r.made)
  if better and ns.ItemPercentText then text = text .. " " .. L.FAVOR_FOR_YOU:format(ns.ItemPercentText(better)) end
  return text
end

-- Takes you to the camp: to hand in your sealed crates, else to your profession's vendor there.
local function GoToCamp(skill, sealed)
  local camp = Camp()
  local point
  if sealed > 0 or not camp.vendors[skill] then
    point = camp.intake
    if ns.StartPlaceTrip then ns.StartPlaceTrip("favor", L.FAVOR_GO_INTAKE:format(IntakeName(point)), point) end
    return
  end
  for _, v in ipairs(ns.RecipeVendors and ns.RecipeVendors(skill) or {}) do
    if v.vendor.npc == camp.vendors[skill] then point = v.vendor end
  end
  if point and ns.StartPlaceTrip then
    ns.StartPlaceTrip("favor", L.FAVOR_GO_VENDOR:format(ns.Localized(point.name) or point.name),
      { npc = point.npc, name = point.name, mapID = point.mapID, x = point.x, y = point.y })
  end
end

-- The row under a profession guide's step (Guide.lua puts it in state.care), or nil when the
-- profession has nothing at the camps and you have no crate.
function ns.FavorCare(guide)
  local skill = guide and guide.skill
  if not skill then return nil end
  local p = Mine(skill)
  local rank = p and p.rank or 0
  local recipes = p and ns.FavorRecipes(skill, rank) or {}
  local empty, sealed = Crates()
  local amount = ns.FavorAmount()
  if #recipes == 0 and empty + sealed == 0 and not (amount and amount > 0) then return nil end
  local parts = {}
  if amount then parts[#parts + 1] = tostring(amount) end
  if sealed > 0 then parts[#parts + 1] = L.FAVOR_SEALED:format(sealed) end
  if empty > 0 then parts[#parts + 1] = L.FAVOR_EMPTY:format(empty) end
  if #recipes > 0 then
    local better = 0
    for _, r in ipairs(recipes) do
      if Upgrade(r.made) then better = better + 1 end
    end
    parts[#parts + 1] = better > 0 and L.FAVOR_RECIPES_BETTER:format(#recipes, better) or L.FAVOR_RECIPES:format(#recipes)
  end
  local camp = Camp()
  local intake = camp.intake
  local tip = { L.FAVOR_TIP_TITLE:format(ns.FavorName()),
    L.FAVOR_TIP_HOW:format(IntakeName(intake), ns.ZoneName(intake.mapID)) }
  if amount == nil then tip[#tip + 1] = L.FAVOR_TIP_UNKNOWN end
  for i, r in ipairs(recipes) do
    if i > 8 then
      tip[#tip + 1] = L.FAVOR_TIP_MORE:format(#recipes - 8)
      break
    end
    tip[#tip + 1] = FavorRecipeText(r)
  end
  tip[#tip + 1] = sealed > 0 and L.FAVOR_TIP_CLICK_INTAKE:format(IntakeName(intake)) or L.FAVOR_TIP_CLICK_VENDOR
  return { kind = "favor", mark = "plus", label = ns.FavorName() .. ":", text = table.concat(parts, "; "), tip = tip,
    click = function() GoToCamp(skill, sealed) end }
end

-- At a camp's vendor: the price of each of its recipes and what it asks for, and the currency.
local function NoteCampVendor()
  local kind, id = Api.GetDialogTarget()
  if kind ~= "npc" then return end
  local camp
  for _, c in pairs(CAMPS) do
    for _, npc in pairs(c.vendors) do
      if npc == id then camp = c end
    end
  end
  if not camp then return end
  local db = FavorDB()
  if not db then return end
  local factionNames = {}
  for _, faction in ipairs(FAVOR_FACTIONS) do
    local name = Api.GetFactionName(faction)
    if name then factionNames[#factionNames + 1] = name end
  end
  for _, item in ipairs(Api.GetMerchantItems()) do
    for _, cost in ipairs(Api.GetMerchantItemCost(item.index)) do
      if cost.currency then
        db.currency, db.name = cost.currency, cost.name or db.name
        db.prices[item.itemID] = cost.value
      end
    end
    -- (the reputation it asks for: the tooltip's line that names the camp's faction)
    local lines = #factionNames > 0 and Api.GetMerchantItemTooltipLines(item.index)
    for _, line in ipairs(lines or {}) do
      for _, name in ipairs(factionNames) do
        if line.text:find(name, 1, true) then db.asks[item.itemID] = line.text end
      end
    end
  end
  db.seen = Api.Now and Api.Now() or nil
end

-- A crate's tooltip: what to do with it and where it goes (hooked at login, like the others).
local function OnCrateTooltip(tooltip, link)
  local itemID = type(link) == "string" and tonumber(link:match("item:(%d+)"))
  local kind = ns.CrateKind(itemID)
  if not kind then return end
  local intake = Camp().intake
  local C = ns.COLORS
  tooltip:AddLine(" ")
  tooltip:AddLine("GuideMe", C.accent[1], C.accent[2], C.accent[3])
  tooltip:AddLine((kind == "sealed" and L.CRATE_TIP_SEALED or L.CRATE_TIP_EMPTY):format(IntakeName(intake), ns.ZoneName(intake.mapID),
    ns.FavorName()), C.dim[1], C.dim[2], C.dim[3], true)
  tooltip:Show()
end

-- Gathering a material ----------------------------------------------------------------------------
-- (phase 3, 21/11/2026) A craft step's material your gathering profession gathers (Peacebloom with
-- Herbalism, Copper Ore with Mining) and you don't have enough of: a row under the step,
-- "Gathering route: Peacebloom (12 to go)"; a click takes you along that herb's or vein's route
-- (Professions.lua, ns.MakeGatherRoute), in the zone you get to soonest, until you have enough.

local GATHERING_OF = { herb = 182, ore = 186 } -- the source of a material (Data/CraftPlans.lua) -> who gathers it

-- The vein or herb that gives a material, by their English names: the herb itself, or "Copper Vein",
-- "Iron Deposit", "Small Thorium Vein" for an ore.
local function NodeOf(skill, itemID)
  local name = ns.craftNames and ns.craftNames[itemID]
  local nodes = ns.professionData and ns.professionData.gathering[GATHER[skill]]
  if not (name and nodes) then return nil end
  local base = skill == 186 and name:match("^(.-) Ore$")
  for _, node in ipairs(nodes) do
    if skill == 182 and node.name == name then return node end
    if base and (node.name == base .. " Vein" or node.name == base .. " Deposit" or node.name == "Small " .. base .. " Vein") then
      return node
    end
  end
  return nil
end

-- The rows under a craft step (at most two), or {}.
function ns.MaterialCare(guide, state)
  local rows = {}
  local step = state and state.step
  if not (guide and step and step.kind == "craft") or state.stepStatus ~= PENDING then return rows end
  local need = Needs(guide, step, Mine(guide.skill))
  for _, m in ipairs(need and need.materials or {}) do
    local gatherSkill = GATHERING_OF[m.src]
    local gatherer = gatherSkill and Mine(gatherSkill)
    local node = gatherer and (m.have or 0) < m.need and NodeOf(gatherSkill, m.item)
    if node and gatherer.rank >= node.skill and node.routes and next(node.routes) and #rows < 2 then
      local name = ns.CraftItemName(m.item)
      local item, nodeName = m.item, node.name
      rows[#rows + 1] = { kind = "route", mark = "objective", label = L.MATROUTE_LABEL,
        text = L.MATROUTE_TEXT:format(name, m.need - (m.have or 0)),
        tip = { L.MATROUTE_TIP:format(gatherer.name), L.MATROUTE_TIP_CLICK },
        click = function()
          if ns.MakeGatherRoute(gatherSkill, nil, nodeName) then
            ns.charDB.profTrip.forItem = item
            ns.Refresh()
          end
        end }
    end
  end
  return rows
end

-- Choosing the route ------------------------------------------------------------------------------
-- (28/11/2026, the user: "para o cara poder selecionar as rotas") Under a gathering step, a row for
-- each drawn route for your skill now (Data/GatherRoutes.lua): "Route: Loch Modan, 75 to 115
-- (following)"; a click follows that one (kept in charDB.gatherRouteChoice while it fits your skill).

local ROUTE_ROWS = 4

function ns.GatherRouteCare(guide, state)
  local rows = {}
  local step = state and state.step
  if not (guide and step and step.kind == "gather") or state.stepStatus ~= PENDING then return rows end
  local p = Mine(guide.skill)
  if not p then return rows end
  local list = ns.DrawnRoutes(guide.skill, p.rank)
  local trip = ns.charDB and ns.charDB.profTrip
  local current = trip and trip.kind == "gather" and trip.skill == guide.skill and trip.route
  -- (the one you follow first, then the others in their order)
  table.sort(list, function(a, b)
    local ac, bc = a.route.id == current, b.route.id == current
    if ac ~= bc then return ac end
    if a.mine ~= b.mine then return a.mine end
    return a.distance < b.distance
  end)
  for _, entry in ipairs(list) do
    if #rows >= ROUTE_ROWS then break end
    local route = entry.route
    local on = route.id == current
    local nodes = {}
    for _, n in ipairs(route.nodes) do nodes[#nodes + 1] = ns.Localized(n) or n end
    local skill, id = guide.skill, route.id
    rows[#rows + 1] = { kind = "route", mark = on and "check" or "objective", label = L.GROUTE_LABEL,
      text = (on and L.GROUTE_ON or L.GROUTE_TEXT):format(ns.DrawnRouteName(route), route.from, route.to),
      tip = { L.GROUTE_TIP:format(table.concat(nodes, ", ")), on and L.GROUTE_TIP_ON or L.GROUTE_TIP_CLICK },
      click = function()
        ns.charDB.gatherRouteChoice = ns.charDB.gatherRouteChoice or {}
        ns.charDB.gatherRouteChoice[skill] = id
        if ns.MakeGatherRoute(skill, nil, nil, id) then ns.Refresh() end
      end }
  end
  -- (a single route: nothing to choose)
  if #rows < 2 then return {} end
  return rows
end

-- Keeping up ---------------------------------------------------------------------------------------

-- At a profession trainer: the recipes it shows as learned (its "used" ones), by name, for the
-- guide's steps (a recipe you learned there is known even when the game can't tell by its spell).
local function NoteTrainer()
  if not (ns.charDB and Api.IsTradeskillTrainer and Api.IsTradeskillTrainer()) then return end
  local kind, id = Api.GetDialogTarget()
  if kind ~= "npc" then return end
  local skill
  for _, t in ipairs(ns.travelData and ns.travelData.professionTrainers or {}) do
    if t.npc == id then skill = t.skill break end
  end
  if not skill then return end
  ns.charDB.knownRecipes = ns.charDB.knownRecipes or {}
  local known = ns.charDB.knownRecipes[skill] or {}
  ns.charDB.knownRecipes[skill] = known
  known.trained = known.trained or {}
  for _, service in ipairs(Api.GetTrainerServices()) do
    if service.category == "used" and service.name then known.trained[service.name] = true end
  end
end

-- At a profession trainer: the highest rank it teaches, from the rank on top of its window, for every
-- character (GuideMeDB.trainerRanks[npc] = { max, min }; Professions.lua's ns.TrainerCap uses it over
-- the data's). 21/11/2026, print do usuário em Ventobravo: the guide sent an alchemist at 150/150 to
-- Lilyssia Nightbreeze for Expert, and her window had only Journeyman, learned. "used" there means
-- she teaches nothing above your cap; it counts only when you could learn the next rank (its skill
-- and level), in case a trainer shows the one you have while the next waits. A rank she offers
-- (available or not yet) means she teaches at least that one.
local function CapOfRank(skill, req)
  for _, r in ipairs(RANKS[skill] or {}) do
    if req and r[3] == req then return r[1] end
  end
  return nil
end

local function NoteTrainerRank()
  if not (ns.db and Api.GetTrainerStep and Api.IsTradeskillTrainer and Api.IsTradeskillTrainer()) then return end
  local kind, id = Api.GetDialogTarget()
  if kind ~= "npc" then return end
  local skill
  for _, t in ipairs(ns.travelData and ns.travelData.professionTrainers or {}) do
    if t.npc == id then skill = t.skill break end
  end
  local step = Api.GetTrainerStep()
  local p = skill and Mine(skill)
  if not (step and p and p.max) then return end
  local before = ns.TrainerCap and ns.TrainerCap(id)
  ns.db.trainerRanks = ns.db.trainerRanks or {}
  local seen = ns.db.trainerRanks[id] or {}
  if step.category == "used" then
    local nextRank
    for _, r in ipairs(RANKS[skill] or {}) do
      if r[1] > p.max then nextRank = r break end
    end
    if not nextRank or (p.rank or 0) < nextRank[3] or Api.GetPlayerLevel() < nextRank[4] then return end
    local cap = math.min(CapOfRank(skill, step.skill) or p.max, p.max)
    seen.max = math.min(seen.max or cap, cap)
    if seen.min and seen.min > seen.max then seen.min = nil end
  elseif step.category == "available" or step.category == "unavailable" then
    local cap = CapOfRank(skill, step.skill) or (p.max < 300 and p.max + 75) or nil
    if not cap then return end
    seen.min = math.max(seen.min or cap, cap)
    if seen.max and seen.max < seen.min then seen.max = nil end
  else
    return
  end
  ns.db.trainerRanks[id] = seen
  ns.db.trainerStepSeen = { npc = id, skill = skill, name = step.name, category = step.category, req = step.skill,
    rank = p.rank, max = p.max, at = time and time() or nil }
  -- (a trainer who turned out not to teach it: the guide picks another one now)
  if ns.TrainerCap and ns.TrainerCap(id) ~= before then
    choice = {}
    if ns.RefreshSoon then ns.RefreshSoon() end
  end
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "SKILL_LINES_CHANGED", "CHAT_MSG_SKILL", "TRAINER_SHOW", "TRAINER_UPDATE", "TRAINER_CLOSED",
  "LEARNED_SPELL_IN_TAB", "NEW_RECIPE_LEARNED", "TRADE_SKILL_SHOW", "TRADE_SKILL_CLOSE", "CRAFT_SHOW", "CRAFT_CLOSE",
  "BAG_UPDATE_DELAYED", "MERCHANT_SHOW", "MERCHANT_UPDATE", "MERCHANT_CLOSED", "PLAYER_LEVEL_UP", "PLAYER_LOGIN" }) do
  pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_LOGIN" then
    if Api.HookItemTooltips then Api.HookItemTooltips(OnCrateTooltip) end
    return
  end
  -- (a camp's vendor: its prices are learned whether or not a profession guide is on)
  if event == "MERCHANT_SHOW" or event == "MERCHANT_UPDATE" then
    local ok, err = pcall(NoteCampVendor)
    if not ok and ns.NoteError then ns.NoteError("NoteCampVendor", err) end
  end
  -- (a trainer's highest rank: learned whether or not a profession guide is on)
  if event == "TRAINER_SHOW" or event == "TRAINER_UPDATE" then
    local ok, err = pcall(NoteTrainerRank)
    if not ok and ns.NoteError then ns.NoteError("NoteTrainerRank", err) end
  end
  if not ns.ProfessionGuideSkill() then return end
  if event == "TRAINER_SHOW" or event == "TRAINER_UPDATE" or event == "TRAINER_CLOSED" then NoteTrainer() end
  if ns.RefreshSoon then ns.RefreshSoon() end
end)

function ns.ProfessionGuideDebugInfo()
  local guide = ns.ActiveProfessionGuide()
  -- (the trainers' ranks learned in their windows, and the last rank seen on top of one)
  local ranks = {}
  for npc, seen in pairs(ns.db and ns.db.trainerRanks or {}) do
    ranks[#ranks + 1] = ("%d max %s min %s"):format(npc, tostring(seen.max), tostring(seen.min))
  end
  table.sort(ranks)
  local trainers = { ranks = table.concat(ranks, "; "), lastStep = ns.db and ns.db.trainerStepSeen }
  if not guide then return { skill = ns.charDB and ns.charDB.craftGuide, trainers = trainers } end
  local pending, done, status = ns.ProfessionGuideState(guide)
  local steps = {}
  for i, step in ipairs(guide.steps) do steps[#steps + 1] = ("%d %s %s"):format(i, step.key, status[i]) end
  return { skill = guide.skill, steps = #guide.steps, done = done, current = pending[1], list = table.concat(steps, " | "),
    trainers = trainers }
end
