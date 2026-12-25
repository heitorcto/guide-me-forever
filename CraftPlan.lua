-- guide.me: the profession plans (15/11/2026, the user: "upa de tanto ao tanto... vá na casa de
-- leilão e compre tanto, ou junte tanto de tal item para você fazer tanto desse").
--
-- For a crafting profession of yours (Alchemy, Blacksmithing, Leatherworking, Tailoring,
-- Engineering, Enchanting, Cooking, First Aid), the plan (Data/CraftPlans.lua, built outside the
-- game: the cheapest way to 300 with what any character can learn, from
-- the game's own recipe tables, Forever's changes included) says which recipe to make in each
-- stretch of skill. Here, at your rank:
--   how many more to make: Classic's skill-up chance from the recipe's colors (100% below its
--     yellow, then down in a straight line to 0 at its gray), so the count comes down as you
--     level and is right from any rank;
--   what that takes: each material, how many you have (bags and bank) and where it comes from
--     (a vendor, gathering, skinning, drops, the auction house), and what you make yourself first
--     (the bolts of cloth for Tailoring, the blasting powder for Engineering);
--   how to learn the recipe when the profession window didn't show it (the trainer, a recipe
--     vendor), and the stretch that comes next.
-- Shown in the Professions view of the Guides tab (Professions.lua), on top of the panel under the
-- profession window (Crafting.lua), and beside the auction house window as a shopping list up to
-- your rank's cap, a click searching for the item (setting craftShopping). Nothing in the chat.
--
-- At a profession trainer, the skill the game asks for each recipe is kept in
-- GuideMeDB.trainerSkills (the next build of the plans uses it over the tables).

local _, ns = ...
local L, Api = ns.L, ns.Api

local SHOP_ROWS = 10
local SHOP_WIDTH = 300
local HIGH_LEVEL = 2000

-- The plan ---------------------------------------------------------------------------------

local function Plans()
  local plans = ns.craftPlans
  if not plans then return nil end
  return plans[Api.GetPlayerFaction() == "Horde" and "Horde" or "Alliance"]
end

function ns.HasCraftPlan(skill)
  local plans = Plans()
  return plans and plans[skill] and #plans[skill] > 0 or false
end

local function Chance(stage, s)
  if s < stage.yellow then return 1 end
  if s >= stage.gray then return 0 end
  return (stage.gray - s) / (stage.gray - stage.yellow)
end

-- About how many crafts take you from skill `from` to `to` with a stretch's recipe, or nil when
-- it gives no points on the way. With `sure`, enough for about 19 tries in 20: in the yellow and
-- the green a point doesn't come with every craft, and the average left you short (12/12/2026, the
-- user, Alchemy 230 to 265 with the list's 43 Arthas' Tears: 263, "ficou faltando 2", and back to
-- the auction house). The crafts a point takes are geometric (mean 1/c, variance (1-c)/c^2); the
-- sure count is the mean plus SURE_Z standard deviations of their sum.
local SURE_Z = 1.65
function ns.CraftsFor(stage, from, to, sure)
  local n, var = 0, 0
  local ups = stage.ups or 1
  for s = from, to - 1 do
    local c = Chance(stage, s)
    if c <= 0 then return nil end
    n = n + 1 / (c * ups)
    var = var + (1 - c) / (c * c * ups)
  end
  if sure then n = n + SURE_Z * math.sqrt(var) end
  return math.ceil(n - 1e-9)
end

-- An item's name: the game's, else the plans' English one translated.
function ns.CraftItemName(itemID)
  local info = itemID and Api.GetItemInfo(itemID)
  if info and info.name then return info.name end
  local english = ns.craftNames and ns.craftNames[itemID]
  return english and (ns.Localized(english) or english) or ("#" .. tostring(itemID))
end

-- Of what a material needs, how many are in your bank and not in your bags (the counts are of both,
-- so as not to buy what you have; 21/11/2026, the user: 10 Empty Vials in the bank and the line
-- ticked, "it would be good to say so").
function ns.CraftInBank(m)
  if not (m and m.item) then return 0 end
  local bags = Api.GetItemCountBags(m.item)
  return math.max(0, math.min(m.have or 0, m.need) - bags)
end

-- A stretch's recipe by name: what it makes, else the spell's name (an enchantment).
function ns.CraftRecipeName(stage)
  if stage.item then return ns.CraftItemName(stage.item) end
  return Api.GetSpellName(stage.spell) or ("#" .. tostring(stage.spell))
end

-- What making `crafts` of a stretch's recipe takes, from what you have: { materials, make }, with
-- materials = { { item, need, have, src, price } } (what to buy or gather; what you make yourself
-- is broken down into its own materials) and make = { { item, crafts, made } }.
local function Materials(stage, crafts, into, makeInto)
  local materials = into or {}
  local make = makeInto or {}
  local byItem = {}
  for _, m in ipairs(materials) do byItem[m.item] = m end
  local function Add(item, count)
    local m = byItem[item]
    if not m then
      m = { item = item, need = 0, src = ns.craftSources and ns.craftSources[item],
        price = ns.craftPrices and ns.craftPrices[item] }
      byItem[item] = m
      materials[#materials + 1] = m
    end
    m.need = m.need + count
  end
  local makeOf = {}
  for _, q in ipairs(stage.make or {}) do makeOf[q.item] = q end
  local reagents = stage.reagents or {}
  for k = 1, #reagents - 1, 2 do
    local item, per = reagents[k], reagents[k + 1]
    local q = makeOf[item]
    if q then
      -- made by you: what you have of it counts, the rest is made from its own materials
      local entry
      for _, e in ipairs(make) do if e.item == item then entry = e end end
      if not entry then
        entry = { item = item, need = 0, made = q.n or 1, spell = q.spell, reagents = q.reagents }
        make[#make + 1] = entry
      end
      entry.need = entry.need + per * crafts
    else
      Add(item, per * crafts)
    end
  end
  for _, e in ipairs(make) do
    local have = Api.GetItemCountAll(e.item)
    e.have = have
    local short = math.max(0, e.need - have)
    local newCrafts = math.ceil(short / (e.made or 1))
    local more = newCrafts - (e.crafts or 0)
    e.crafts = newCrafts
    if more > 0 then
      for k = 1, #(e.reagents or {}) - 1, 2 do Add(e.reagents[k], e.reagents[k + 1] * more) end
    end
  end
  for _, m in ipairs(materials) do m.have = Api.GetItemCountAll(m.item) end
  return materials, make
end

-- The plan for a profession at your rank (cap: your rank's cap), or nil when there is none:
-- { stage, index, from, upTo, crafts, materials, make, nextStage, gap (your rank is between two
--   stretches: the plan has nothing for it), done (past the plan's end) }.
function ns.CraftPlan(skill, rank, cap)
  local plan = Plans()
  plan = plan and plan[skill]
  if not plan or #plan == 0 then return nil end
  rank = math.max(1, rank or 1)
  cap = math.min(cap and cap > 0 and cap or 300, 300)
  for i, stage in ipairs(plan) do
    if stage.to > rank then
      local result = { stage = stage, index = i, total = #plan, nextStage = plan[i + 1] }
      if rank < stage.from then
        result.gap = true
        result.gapFrom = rank
        result.from, result.upTo = stage.from, math.min(stage.to, cap)
        return result
      end
      result.from = rank
      result.upTo = math.min(stage.to, cap)
      result.capped = cap < stage.to
      if result.upTo > rank then
        result.crafts = ns.CraftsFor(stage, rank, result.upTo)
        result.sure = ns.CraftsFor(stage, rank, result.upTo, true)
        result.materials, result.make = Materials(stage, result.sure or 0)
      end
      return result
    end
  end
  return { done = true }
end

-- A stretch of the plan for the profession guide (ProfGuide.lua), from your rank: { stage, from,
-- upTo (its end, or your rank's cap), capped, crafts, materials, make, gap (your rank is below the
-- stretch: the plan has nothing between) }, or nil.
function ns.CraftStageNeeds(skill, index, rank, cap)
  local plan = Plans()
  local stage = plan and plan[skill] and plan[skill][index]
  if not stage then return nil end
  rank = math.max(1, rank or 1)
  cap = math.min(cap and cap > 0 and cap or 75, 300)
  local result = { stage = stage, from = math.max(rank, stage.from) }
  result.gap = rank < stage.from and index > 1 and plan[skill][index - 1].to <= rank or nil
  result.upTo = math.min(stage.to, math.max(cap, result.from))
  result.capped = cap < stage.to
  if result.upTo > result.from then
    result.crafts = ns.CraftsFor(stage, result.from, result.upTo)
    result.sure = ns.CraftsFor(stage, result.from, result.upTo, true)
    result.materials, result.make = Materials(stage, result.sure or 0)
  end
  return result
end

-- Everything the plan takes from your rank to `upTo` (your rank's cap), over its stretches:
-- { materials, make, crafts = { { stage, crafts, sure, from, to } }, spare (the materials are for
-- more crafts than the average: CraftsFor's sure) }.
function ns.CraftShopping(skill, rank, upTo)
  local plan = Plans()
  plan = plan and plan[skill]
  if not plan then return nil end
  rank = math.max(1, rank or 1)
  local materials, make, crafts = {}, {}, {}
  local spare = false
  for _, stage in ipairs(plan) do
    local from, to = math.max(rank, stage.from), math.min(stage.to, upTo)
    if to > from then
      local n = ns.CraftsFor(stage, from, to)
      if n and n > 0 then
        local sure = ns.CraftsFor(stage, from, to, true) or n
        if sure > n then spare = true end
        crafts[#crafts + 1] = { stage = stage, crafts = n, sure = sure, from = from, to = to }
        Materials(stage, sure, materials, make) -- (one list: what you have of a made item counts once)
      end
    end
  end
  -- (Materials counted what you have each time: once, here)
  for _, m in ipairs(materials) do m.have = Api.GetItemCountAll(m.item) end
  return { materials = materials, make = make, crafts = crafts, spare = spare }
end

-- What you have to pay at the auction house for what is missing (copper), or nil.
function ns.CraftCost(materials)
  local total, any = 0, false
  for _, m in ipairs(materials or {}) do
    local short = math.max(0, m.need - (m.have or 0))
    if short > 0 and m.price and m.src ~= "vendor" then
      total = total + short * m.price
      any = true
    end
  end
  return any and total or nil
end

-- Texts ----------------------------------------------------------------------------------------

local SOURCE_TEXT = {
  vendor = "SRC_VENDOR", herb = "SRC_HERB", ore = "SRC_ORE", bar = "SRC_BAR", cloth = "SRC_CLOTH",
  leather = "SRC_LEATHER", meat = "SRC_MEAT", fish = "SRC_FISH", drop = "SRC_DROP", ah = "SRC_AH",
}
function ns.CraftSourceText(src)
  return L[SOURCE_TEXT[src] or "SRC_AH"]
end

-- Whether you know a stretch's recipe: the game (a spell you know), what the profession window
-- showed the last time it was open (Crafting.lua keeps it: the spells and the names) or a trainer
-- that showed it learned (.trained); nil when there is nothing to tell by.
local function Known(skill, stage)
  if stage.spell and Api.IsSpellKnown(stage.spell) then return true end
  local known = ns.charDB and ns.charDB.knownRecipes and ns.charDB.knownRecipes[skill]
  if not known then return nil end
  if known.spells and known.spells[stage.spell] then return true end
  local name = ns.CraftRecipeName(stage)
  if name and (known.names and known.names[name] or known.trained and known.trained[name]) then return true end
  return false
end
ns.KnowsCraftRecipe = Known

-- How to learn a stretch's recipe: "From a trainer (needs 125)", "Recipe: X, sold by Y (Zone)".
function ns.CraftLearnText(skill, stage)
  if stage.how == "start" then return L.PLAN_LEARN_START end
  if stage.how == "trainer" then return L.PLAN_LEARN_TRAINER:format(stage.learn or 1) end
  local recipe = tonumber(stage.how)
  if recipe then
    local name = ns.CraftItemName(recipe)
    for _, v in ipairs(ns.RecipeVendors and ns.RecipeVendors(skill) or {}) do
      for _, id in ipairs(v.vendor.items or {}) do
        if id == recipe then
          return L.PLAN_LEARN_RECIPE:format(name, ns.Localized(v.vendor.name) or v.vendor.name, ns.ZoneName(v.vendor.mapID), stage.learn or 1)
        end
      end
    end
    return L.PLAN_LEARN_RECIPE_ANY:format(name, stage.learn or 1)
  end
  return nil
end

-- What the profession window shows, kept for the plan (Crafting.lua calls it whenever the window
-- is read): the recipes you know, by spell and by name.
function ns.SaveKnownRecipes(craft)
  if not (ns.charDB and craft and craft.name) then return end
  local skill = ns.ProfessionSkillByName and ns.ProfessionSkillByName(craft.name)
  if not skill then return end
  local spells, names = {}, {}
  for _, r in ipairs(craft.recipes or {}) do
    if r.spell then spells[r.spell] = true end
    if r.name then names[r.name] = true end
  end
  ns.charDB.knownRecipes = ns.charDB.knownRecipes or {}
  ns.charDB.knownRecipes[skill] = { spells = spells, names = names }
end

-- The plan's line for the panel under the profession window: { name, detail, color, recipe }
-- (recipe: the window's own, when you know it), or nil.
function ns.CraftPlanRow(craft)
  local skill = craft and craft.name and ns.ProfessionSkillByName and ns.ProfessionSkillByName(craft.name)
  if not skill then return nil end
  local p = ns.CraftPlan(skill, craft.rank, craft.max)
  if not p or p.done then return nil end
  local name = ns.CraftRecipeName(p.stage)
  local mine
  for _, r in ipairs(craft.recipes or {}) do
    if (r.spell and r.spell == p.stage.spell) or r.name == name then mine = r end
  end
  local lines = {}
  if p.gap then
    return { name = L.CRAFT_PLAN:format(name), detail = L.PLAN_GAP:format(p.gapFrom, p.stage.from), color = "gray" }
  end
  if p.crafts and p.crafts > 0 then
    lines[#lines + 1] = L.CRAFT_PLAN_COUNT:format(p.crafts, p.upTo)
    if (p.sure or 0) > p.crafts then lines[#lines + 1] = L.PLAN_SPARE:format(p.sure) end
  else
    lines[#lines + 1] = L.PLAN_NOW_CAP:format(name)
  end
  if not mine then
    local learn = ns.CraftLearnText(skill, p.stage)
    if learn then lines[#lines + 1] = learn end
  end
  local missing = {}
  for _, e in ipairs(p.make or {}) do
    if (e.crafts or 0) > 0 then lines[#lines + 1] = L.PLAN_MAKE_FIRST:format(e.crafts, ns.CraftItemName(e.item)) end
  end
  local inBank = {}
  for _, m in ipairs(p.materials or {}) do
    local short = m.need - (m.have or 0)
    if short > 0 then missing[#missing + 1] = L.CRAFT_MISSING_ITEM:format(short, ns.CraftItemName(m.item)) end
    local bank = ns.CraftInBank(m)
    if bank > 0 then inBank[#inBank + 1] = L.CRAFT_MISSING_ITEM:format(bank, ns.CraftItemName(m.item)) end
  end
  if #missing > 0 then lines[#lines + 1] = L.CRAFT_MISSING:format(table.concat(missing, ", ")) end
  if #inBank > 0 then lines[#lines + 1] = L.CRAFT_IN_BANK:format(table.concat(inBank, ", ")) end
  return { name = L.CRAFT_PLAN:format(name), detail = table.concat(lines, "\n"), color = mine and mine.color or "gray",
    recipe = mine }
end

-- At a profession trainer: the skill the game asks for each recipe ---------------------------
-- GuideMeDB.trainerSkills[skill line][what it makes, or "n:" .. its name] = skill.

local trainerEvents = CreateFrame("Frame")
pcall(trainerEvents.RegisterEvent, trainerEvents, "TRAINER_SHOW")
pcall(trainerEvents.RegisterEvent, trainerEvents, "TRAINER_UPDATE")
trainerEvents:SetScript("OnEvent", function()
  if not (ns.db and Api.IsTradeskillTrainer()) then return end
  for _, s in ipairs(Api.GetTrainerServices()) do
    local skill = s.skillName and ns.ProfessionSkillByName and ns.ProfessionSkillByName(s.skillName)
    if skill and s.skill then
      ns.db.trainerSkills = ns.db.trainerSkills or {}
      ns.db.trainerSkills[skill] = ns.db.trainerSkills[skill] or {}
      ns.db.trainerSkills[skill][s.itemID or ("n:" .. s.name)] = s.skill
    end
  end
end)

-- The shopping list beside the auction house -----------------------------------------------------

local shop

local function Above(frame, window)
  frame:SetFrameStrata(window:GetFrameStrata())
  frame:SetFrameLevel(math.min(9000, math.max(window:GetFrameLevel() + 50, HIGH_LEVEL)))
end

local function MakeShop()
  local C = ns.COLORS
  shop = CreateFrame("Frame", "GuideMeShoppingPanel", UIParent)
  shop:SetWidth(SHOP_WIDTH)
  shop:EnableMouse(true)
  shop:SetFrameStrata("HIGH")
  shop:Hide()
  ns.EdgedRect(shop, 8, C.window)
  ns.TopBand(shop, 28, 8, C.header, 1)
  shop.title = ns.Text(shop, 12, C.text, nil, ns.DISPLAY_FONT)
  shop.title:SetPoint("TOPLEFT", 12, -8)
  shop.title:SetText(L.SHOP_TITLE)
  shop.rows = {}
  for i = 1, SHOP_ROWS do
    local row = CreateFrame("Button", nil, shop)
    row:SetSize(SHOP_WIDTH - 8, 36)
    row.background = ns.RoundedRect(row, 3, C.none)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(20, 20)
    row.icon:SetPoint("TOPLEFT", 8, -4)
    row.name = ns.Text(row, 12, C.text)
    row.name:SetPoint("TOPLEFT", 34, -4)
    row.name:SetPoint("RIGHT", row, "RIGHT", -8, 0)
    row.name:SetWordWrap(false)
    row.detail = ns.Text(row, 11, C.dim)
    row.detail:SetPoint("TOPLEFT", 34, -19)
    row.detail:SetPoint("RIGHT", row, "RIGHT", -8, 0)
    row.detail:SetWordWrap(false)
    row:SetScript("OnEnter", function(self)
      self.background:SetColor(unpack(ns.COLORS.current))
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      if self.itemID then pcall(GameTooltip.SetItemByID, GameTooltip, self.itemID) end
      GameTooltip:AddLine(" ")
      GameTooltip:AddLine(L.SHOP_CLICK, ns.COLORS.accent[1], ns.COLORS.accent[2], ns.COLORS.accent[3], true)
      GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function(self)
      self.background:SetColor(unpack(ns.COLORS.none))
      GameTooltip:Hide()
    end)
    row:SetScript("OnClick", function(self)
      if self.searchName then Api.SearchAuctionHouse(self.searchName) end
    end)
    row:Hide()
    shop.rows[i] = row
  end
  shop.note = ns.Text(shop, 11, C.dim)
  shop.note:SetWidth(SHOP_WIDTH - 24)
  shop.note:SetSpacing(2)
end

-- The profession guide you follow (GuideMeCharDB.craftGuide, its skill line): set in the
-- Professions tab. Only then does the shopping list show at the auction house (15/11/2026, the
-- player: always open, with every profession up to the rank's cap, "não faz muito sentido").
function ns.CraftGuide()
  return ns.charDB and ns.charDB.craftGuide or nil
end

-- What to buy for the guide's step now: its recipe when you don't know it and it is an item
-- ("compre a receita"), else what its crafts need (not what a vendor sells or what you make),
-- most needed first. Second value: a note when there is nothing to buy (a recipe from a trainer).
function ns.ShoppingList()
  local list, note = {}, nil
  local skill = ns.CraftGuide()
  if not skill then return list end
  -- (one trip to a trainer far from an auction house: the whole list up to after it, even at your
  -- rank's cap; ProfGuide.lua)
  local batch, batchUpTo
  if ns.ProfessionBatchShopping then batch, batchUpTo = ns.ProfessionBatchShopping(skill) end
  for _, m in ipairs(batch or {}) do
    local short = m.need - (m.have or 0)
    if short > 0 and m.src ~= "vendor" then
      list[#list + 1] = { item = m.item, short = short, need = m.need, have = m.have or 0, price = m.price,
        profession = ns.ProfessionName and ns.ProfessionName(skill), upTo = batchUpTo, src = m.src }
    end
  end
  for _, p in ipairs(not batch and ns.MyProfessions and ns.MyProfessions() or {}) do
    if p.skill == skill and ns.HasCraftPlan(skill) and p.rank < p.max then
      local plan = ns.CraftPlan(skill, p.rank, p.max)
      if plan and not plan.done and not plan.gap then
        local name = ns.CraftRecipeName(plan.stage)
        local recipe = tonumber(plan.stage.how)
        if Known(skill, plan.stage) == false and recipe then
          list[#list + 1] = { item = recipe, short = 1, need = 1, have = Api.GetItemCountAll(recipe), recipe = true,
            profession = p.name, learn = plan.stage.learn or 1 }
        elseif Known(skill, plan.stage) == false and plan.stage.how == "trainer" then
          note = L.SHOP_TRAINER:format(name, plan.stage.learn or 1)
        else
          for _, m in ipairs(plan.materials or {}) do
            local short = m.need - (m.have or 0)
            if short > 0 and m.src ~= "vendor" then
              list[#list + 1] = { item = m.item, short = short, need = m.need, have = m.have or 0, price = m.price,
                profession = p.name, upTo = plan.upTo, src = m.src }
            end
          end
        end
      end
    end
  end
  table.sort(list, function(a, b)
    if (a.recipe or false) ~= (b.recipe or false) then return a.recipe or false end
    local ca, cb = (a.price or 0) * a.short, (b.price or 0) * b.short
    if ca ~= cb then return ca > cb end
    return a.item < b.item
  end)
  return list, note
end

local function UpdateShop()
  local window = ns.GetSetting("craftShopping") and Api.GetAuctionFrame()
  if not window then
    if shop then shop:Hide() end
    return
  end
  local list, note = ns.ShoppingList()
  if #list == 0 and not note then
    if shop then shop:Hide() end
    return
  end
  if not shop then MakeShop() end
  local y = 34
  local last
  local guideName
  for _, p in ipairs(ns.MyProfessions and ns.MyProfessions() or {}) do
    if p.skill == ns.CraftGuide() then guideName = p.name end
  end
  for i, row in ipairs(shop.rows) do
    local e = list[i]
    if e then
      local name = ns.CraftItemName(e.item)
      row.itemID, row.searchName = e.item, name
      row.icon:SetTexture(Api.GetItemIcon(e.item) or 134400)
      row.name:SetText(e.recipe and name or L.SHOP_ROW:format(e.short, name))
      local detail
      if e.recipe then
        detail = L.SHOP_RECIPE:format(e.profession, e.learn)
      else
        detail = L.SHOP_FOR:format(e.profession, e.upTo)
        if e.have > 0 then detail = detail .. "; " .. L.SHOP_HAVE:format(e.have) end
        if e.price then detail = detail .. "; " .. L.SHOP_PRICE:format(Api.MoneyText(e.price)) end
      end
      row.detail:SetText(detail)
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", 4, -y)
      y = y + 38
      row:Show()
      last = row
    else
      row:Hide()
    end
  end
  local text = note or L.SHOP_NOTE_GUIDE:format(guideName or "?")
  shop.note:SetText(#list > SHOP_ROWS and L.SHOP_MORE:format(#list - SHOP_ROWS) .. "\n" .. text or text)
  shop.note:ClearAllPoints()
  if last then
    shop.note:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 8, -6)
  else
    shop.note:SetPoint("TOPLEFT", shop, "TOPLEFT", 12, -(y + 2))
  end
  shop:SetHeight(y + 10 + (shop.note:GetStringHeight() or 30) + 10)
  Above(shop, window)
  shop:ClearAllPoints()
  -- on the window's right, level with its top; on its left when the screen has no room
  local right = (window:GetRight() or 0) * window:GetEffectiveScale() / UIParent:GetEffectiveScale()
  if right + SHOP_WIDTH + 8 <= (UIParent:GetWidth() or 1920) then
    shop:SetPoint("TOPLEFT", window, "TOPRIGHT", 8, 0)
  else
    shop:SetPoint("TOPRIGHT", window, "TOPLEFT", -8, 0)
  end
  shop:Show()
end
ns.UpdateShoppingList = UpdateShop

local shopEvents = CreateFrame("Frame")
for _, event in ipairs({ "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "BAG_UPDATE_DELAYED" }) do
  pcall(shopEvents.RegisterEvent, shopEvents, event)
end
shopEvents:SetScript("OnEvent", function(_, event)
  if event == "AUCTION_HOUSE_CLOSED" then
    if shop then shop:Hide() end
    return
  end
  if event == "BAG_UPDATE_DELAYED" and not (shop and shop:IsShown()) then return end
  -- (the window shows a moment after the event)
  Api.After(0.2, UpdateShop)
end)
-- (the window can close without the event reaching us: checked while the list is up)
local shopWatch = 0
shopEvents:SetScript("OnUpdate", function(_, elapsed)
  if not (shop and shop:IsShown()) then return end
  shopWatch = shopWatch + elapsed
  if shopWatch < 0.5 then return end
  shopWatch = 0
  if not Api.GetAuctionFrame() then shop:Hide() end
end)

ns.OnSettingChanged(function(key)
  if key == "craftShopping" then UpdateShop() end
end)

function ns.CraftPlanDebugInfo()
  local out = {}
  for _, p in ipairs(ns.MyProfessions and ns.MyProfessions() or {}) do
    local plan = ns.HasCraftPlan(p.skill) and ns.CraftPlan(p.skill, p.rank, p.max)
    if plan then
      out[#out + 1] = ("%d %d/%d: %s"):format(p.skill, p.rank, p.max, plan.done and "done"
        or ("%s %d-%d x%s%s"):format(tostring(plan.stage.spell), plan.from or 0, plan.upTo or 0, tostring(plan.crafts),
          plan.gap and " gap" or ""))
    end
  end
  local seen = 0
  for _, list in pairs(ns.db and ns.db.trainerSkills or {}) do for _ in pairs(list) do seen = seen + 1 end end
  return { plans = table.concat(out, "; "), trainerSkills = seen, shopping = shop and shop:IsShown() or false,
    shoppingRows = #ns.ShoppingList() }
end
