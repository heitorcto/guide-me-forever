-- guide.me: which item is better for you.
--
-- Each item gets a score: its stats times what one point of each is worth to your class and
-- spec (WEIGHTS), compared with what you wear where it would go. The percent says how much
-- better or worse it is than that item ("+23%"). Shown in four places, always as guide.me's:
-- a line in the item's tooltip, a silver frame with the percent on the upgrades at the vendor and
-- in your bags, and the same frame on the quest reward to pick. Rewards.lua (the guide window)
-- uses the same score.
--
-- The spec is the talent tree with the most points (5 or more), else the build you follow
-- (the Talents tab). The weights are the stat priorities of each spec in WoW Forever,
-- adjusted for leveling alone (killing faster, resting less); docs/itens.md explains them.
-- The player can change any of them in the Items tab, or import a weight scale as text
-- (both at the end of this file): those weights then count everywhere. What you can't use comes from the game
-- itself: it paints red, in the item's tooltip, the class, armor or weapon type or level you
-- lack. A simple "more stats is better" score gets casters wrong: a staff with strength,
-- agility and melee damage is no upgrade over one with +34 shadow damage for a warlock.

local _, ns = ...
local L, Api = ns.L, ns.Api

local SAME = 2 -- percent: closer than this either way is "about the same"
local MIN_TREE_POINTS = 5 -- points in a tree for it to count as your spec
local OFF_HAND = 0.55 -- an off-hand weapon hits for half (a little more with talents)
local MAX_PERCENT = 999

local ARMOR, WEAPON, QUEST = 4, 2, 12 -- item class IDs
local QUEST_BIND = 4 -- bind type: a quest item
local CLOTH, LEATHER, MAIL, PLATE, SHIELD = 1, 2, 3, 4, 6
local WAND = 19

-- Weights --------------------------------------------------------------------------------
-- What one point of each stat is worth, with the spec's main stat at 1. Forever made hit and
-- crit one stat each for melee, ranged and spells, and added haste, expertise (fewer dodges
-- and parries) and spell piercing; crit, hit, haste, expertise, dodge, parry and block are
-- per 1%. dps is the main-hand weapon's damage per second (the off-hand counts OFF_HAND of
-- it), rangedDps a bow, gun, crossbow or thrown weapon's, wandDps a wand's (wandDpsLate from
-- LATE_LEVEL on, when the guide drops the wand). spell is damage of every school; holy, fire,
-- nature, frost, shadow and arcane are one school's. Keyed by the builds' spec/role
-- (Data/Talents.lua).
--
-- November 2026: each spec's stat priority for the order and, where known, the stat weights;
-- and what changes while leveling (the same specs as the talent builds). The stat guides are written for
-- level 60 against raid bosses, three levels above you: hit is worth about half here, since
-- the mobs you level on are your level or below.
local LATE_LEVEL = 30
local WEIGHTS = {
  WARRIOR = {
    -- Arms: 1.5 Agility is about 1 Strength. Fury: parry cuts downtime while leveling.
    ["arms/dps"] = { str = 1, agi = 0.67, ap = 0.5, crit = 14, hit = 10, expertise = 10, haste = 8,
      sta = 0.4, spi = 0.05, hp5 = 1, armor = 0.02, parry = 4, dodge = 3, defense = 0.15, dps = 7, rangedDps = 0.5 },
    ["fury/dps"] = { str = 1, agi = 0.6, ap = 0.5, crit = 14, hit = 10, expertise = 9, haste = 8,
      sta = 0.5, spi = 0.05, hp5 = 1, armor = 0.02, parry = 5, dodge = 3, defense = 0.15, dps = 7, rangedDps = 0.5 },
    -- The guide's balanced order; 1% is worth 34 attack power of crit, 60 of hit, 46 to 115
    -- of expertise and 21 of haste.
    ["protection/tank"] = { sta = 1, expertise = 12, hit = 9, defense = 1.2, armor = 0.1, str = 0.6, ap = 0.3,
      agi = 0.6, parry = 8, dodge = 8, crit = 10, block = 5, blockValue = 0.3, haste = 6, hp5 = 1.5, dps = 3,
      rangedDps = 0.3 },
  },
  PALADIN = {
    -- Retribution: the weapon first by far; most of the kit now scales with spell damage, and
    -- Champion of the Light turns Intellect into spell damage.
    ["retribution/dps"] = { str = 1, spell = 1.3, holy = 1.3, int = 1.1, ap = 0.5, agi = 0.5, crit = 8,
      hit = 9, expertise = 8, haste = 5, sta = 0.35, spi = 0.15, mp5 = 0.75, heal = 0.05, armor = 0.015, dps = 9 },
    -- Holy: Strength still helps the auto attacks and Holy Strike while leveling.
    ["holy/healer"] = { heal = 1, int = 0.9, crit = 10, spi = 0.5, mp5 = 1.5, haste = 4, sta = 0.4, spell = 0.4,
      holy = 0.4, str = 0.3, armor = 0.01, dps = 2 },
    -- Protection: spell power carries the threat; 1% is worth 12 spell power of crit, 21 of
    -- hit, 15 of expertise and 7 of haste.
    ["protection/tank"] = { sta = 1, spell = 0.8, holy = 0.8, defense = 1.2, armor = 0.1, agi = 0.6, block = 6,
      blockValue = 0.3, parry = 8, dodge = 8, str = 0.4, hit = 8, expertise = 6, crit = 5, haste = 3,
      int = 0.3, mp5 = 0.8, hp5 = 1, dps = 3 },
  },
  HUNTER = {
    -- Intellect comes before attack power (Careful Aim), then Spirit, then Stamina.
    ["beast-mastery/dps"] = { agi = 1, int = 0.45, rap = 0.4, ap = 0.08, crit = 12, hit = 8, haste = 4,
      spi = 0.15, sta = 0.2, str = 0.04, mp5 = 0.8, armor = 0.01, rangedDps = 6, dps = 0.4 },
    ["marksmanship/dps"] = { agi = 1, int = 0.45, rap = 0.4, ap = 0.04, crit = 13, hit = 8, haste = 4,
      spi = 0.15, sta = 0.2, mp5 = 0.8, armor = 0.01, rangedDps = 6, dps = 0.4 },
    -- Survival leans on melee now: Strength and attack power before Intellect.
    ["survival/dps"] = { agi = 1, str = 0.5, ap = 0.45, rap = 0.3, int = 0.3, crit = 12, hit = 8, haste = 4,
      spi = 0.12, sta = 0.2, mp5 = 0.6, armor = 0.01, dps = 5, rangedDps = 4 },
  },
  ROGUE = {
    -- The main-hand weapon matters most; crit and haste are worth the same.
    ["assassination/dps"] = { agi = 1, str = 0.55, ap = 0.55, crit = 11, haste = 11, hit = 10, expertise = 9,
      sta = 0.28, armor = 0.015, dps = 8, rangedDps = 0.5 },
    ["combat/dps"] = { agi = 1, str = 0.55, ap = 0.55, crit = 11, haste = 11, hit = 9, expertise = 9,
      sta = 0.28, armor = 0.015, dps = 8, rangedDps = 0.5 },
    ["subtlety/dps"] = { agi = 1, str = 0.55, ap = 0.55, crit = 11, haste = 11, hit = 9, expertise = 9,
      sta = 0.28, armor = 0.015, dps = 8, rangedDps = 0.5 },
  },
  PRIEST = {
    -- Shadow: crit gains from Shadowform. All three level on the wand (Wand Specialization).
    ["shadow/dps"] = { spell = 1, shadow = 1, holy = 0.15, crit = 10, hit = 5, haste = 4, pierce = 0.3,
      int = 0.45, spi = 0.5, sta = 0.4, mp5 = 1.5, heal = 0.05, wandDps = 2.5 },
    ["discipline/healer"] = { spell = 1, holy = 1, shadow = 0.4, heal = 0.75, int = 0.85, spi = 0.75,
      crit = 8, haste = 4, hit = 3, sta = 0.5, mp5 = 2, wandDps = 2.5 },
    ["holy/healer"] = { heal = 1, int = 0.8, mp5 = 1.5, spi = 0.6, crit = 6, haste = 4, sta = 0.3, spell = 0.4,
      holy = 0.4, wandDps = 2 },
  },
  SHAMAN = {
    -- Elemental: spell piercing and haste lead; Strength helps while leveling (melee with
    -- Flametongue).
    ["elemental/dps"] = { spell = 1, pierce = 1.1, nature = 0.8, fire = 0.6, frost = 0.3, haste = 9, crit = 8,
      hit = 5, int = 0.5, spi = 0.35, str = 0.3, sta = 0.4, mp5 = 1.5, heal = 0.05, armor = 0.01, dps = 2 },
    -- Enhancement is built around spells now: Intellect and spell damage before Strength.
    ["enhancement/dps"] = { str = 1, int = 1.2, spell = 1.1, pierce = 0.8, nature = 0.5, fire = 0.5, frost = 0.3,
      ap = 0.5, agi = 0.5, hit = 10, expertise = 9, haste = 8, crit = 8, spi = 0.3, sta = 0.3, mp5 = 1,
      armor = 0.015, dps = 7 },
    ["restoration/healer"] = { heal = 1, crit = 8, haste = 8, int = 0.8, spi = 0.5, mp5 = 1.5, spell = 0.3,
      nature = 0.3, sta = 0.3, armor = 0.01, dps = 1.5 },
  },
  MAGE = {
    -- Arcane scales with Intellect and maximum mana too (Arcane Blast, Arcane Wrath).
    ["arcane/dps"] = { spell = 1, arcane = 1, frost = 0.4, fire = 0.3, crit = 9, hit = 5, pierce = 0.5, haste = 6,
      int = 0.7, spi = 0.5, sta = 0.4, mp5 = 1.5, wandDps = 1.5 },
    -- Fire: crit counts most (Ignite).
    ["fire/dps"] = { spell = 1, fire = 1, frost = 0.15, arcane = 0.15, crit = 10, hit = 5, pierce = 0.5,
      haste = 6, int = 0.5, spi = 0.4, sta = 0.45, mp5 = 1.5, wandDps = 1.5 },
    -- Frost: frost and arcane damage both count; talents give 5 to 6% hit.
    ["frost/dps"] = { spell = 1, frost = 1, arcane = 0.4, fire = 0.1, crit = 9, hit = 2, haste = 5, pierce = 0.3,
      int = 0.5, spi = 0.4, sta = 0.45, mp5 = 1.5, wandDps = 1.5 },
  },
  WARLOCK = {
    -- Damage over time can crit in Forever, and Life Tap now adds your Spirit. While leveling
    -- the wand fills in until 30, then Drain Life (rank 3) beats any wand. Life Tap spends
    -- health: Stamina counts.
    -- Affliction: 1% is worth 9 spell power of crit and 2.5 to 6.5 of haste; Suppression
    -- covers the hit you need on mobs of your level.
    ["affliction/dps"] = { spell = 1, shadow = 1, fire = 0.15, crit = 9, haste = 3.5, hit = 1, pierce = 0.2,
      sta = 0.5, spi = 0.4, int = 0.3, mp5 = 0.6, hp5 = 0.5, wandDps = 2.5, wandDpsLate = 0.8 },
    -- Demonology: your demon uses your hit; crit 7 to 10, haste 6 to 7 per 1%.
    ["demonology/dps"] = { spell = 1, shadow = 0.8, fire = 0.4, crit = 8, hit = 5, haste = 6, pierce = 0.3,
      sta = 0.7, spi = 0.3, int = 0.35, mp5 = 0.6, hp5 = 0.5, wandDps = 2, wandDpsLate = 0.8 },
    -- Destruction: fire is two thirds of spell power and shadow a third at 60, but leveling
    -- still runs on Drain Life and shadow spells; crit 9.5 and haste 7 per 1%.
    ["destruction/dps"] = { spell = 1, fire = 0.6, shadow = 0.6, crit = 9.5, hit = 4, haste = 7, pierce = 0.4,
      sta = 0.4, spi = 0.35, int = 0.4, mp5 = 0.6, hp5 = 0.4, wandDps = 1.5, wandDpsLate = 0.6 },
  },
  DRUID = {
    -- Balance: Wrath is nature, Starfire and Moonfire arcane.
    ["balance/dps"] = { spell = 1, nature = 0.6, arcane = 0.6, pierce = 0.8, crit = 8, haste = 6, hit = 5,
      int = 0.5, spi = 0.4, sta = 0.4, mp5 = 1.5, heal = 0.05, armor = 0.01 },
    -- Feral: in Forever the weapon's damage counts in forms; Agility equals Strength. Spell
    -- power helps before Cat Form and keeps Thorns strong.
    ["feral/dps"] = { str = 1, agi = 1, ap = 0.5, feral = 0.5, crit = 14, haste = 10, hit = 10, expertise = 9,
      dps = 5, sta = 0.25, int = 0.15, spi = 0.1, spell = 0.1, armor = 0.015 },
    ["feral/tank"] = { sta = 1, armor = 0.2, agi = 0.8, defense = 1.2, dodge = 12, str = 0.5, ap = 0.25,
      feral = 0.25, hit = 6, expertise = 6, haste = 5, crit = 4, dps = 3 },
    ["restoration/healer"] = { heal = 1, crit = 7, haste = 7, spi = 0.6, int = 0.6, mp5 = 1.5, sta = 0.3,
      spell = 0.3, nature = 0.3, arcane = 0.2 },
  },
}
ns.ITEM_WEIGHTS = WEIGHTS
ns.ITEM_LATE_LEVEL = LATE_LEVEL

-- The stats in the order the Items tab lists equal weights: damage first, then the main
-- stats, survival and the rest.
ns.ITEM_STAT_ORDER = { "spell", "shadow", "fire", "frost", "arcane", "nature", "holy", "heal", "pierce",
  "str", "agi", "ap", "rap", "feral", "sta", "int", "spi", "armor", "defense", "blockValue", "mp5", "hp5",
  "dps", "rangedDps", "wandDps", "crit", "hit", "haste", "expertise", "dodge", "parry", "block" }

-- Before any talent (and for a class without builds): the spec guide.me recommends.
local DEFAULT_SPEC = {
  WARRIOR = "arms/dps", PALADIN = "retribution/dps", HUNTER = "beast-mastery/dps",
  ROGUE = "combat/dps", PRIEST = "shadow/dps", SHAMAN = "enhancement/dps", MAGE = "frost/dps",
  WARLOCK = "affliction/dps", DRUID = "feral/dps",
}

-- Stats ----------------------------------------------------------------------------------
-- The game's stat names (GetItemStats) to ours. The usual ones by name; any other by the
-- words in it (SHADOW, FIRE... CRIT, HIT, HASTE), so a name we haven't met still counts.
-- Every name seen is kept in GuideMeDB.itemStatKeys, to check outside the game.

local EXACT = {
  ITEM_MOD_STRENGTH_SHORT = "str", ITEM_MOD_AGILITY_SHORT = "agi", ITEM_MOD_STAMINA_SHORT = "sta",
  ITEM_MOD_INTELLECT_SHORT = "int", ITEM_MOD_SPIRIT_SHORT = "spi",
  ITEM_MOD_ATTACK_POWER_SHORT = "ap", ITEM_MOD_RANGED_ATTACK_POWER_SHORT = "rap",
  ITEM_MOD_FERAL_ATTACK_POWER_SHORT = "feral", ITEM_MOD_DAMAGE_PER_SECOND_SHORT = "dps",
  ITEM_MOD_SPELL_POWER_SHORT = "spell", ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = "spell",
  ITEM_MOD_SPELL_HEALING_DONE_SHORT = "heal", ITEM_MOD_MANA_REGENERATION_SHORT = "mp5",
  ITEM_MOD_POWER_REGEN0_SHORT = "mp5", RESISTANCE0_NAME = "armor",
}

local SCHOOLS = { "HOLY", "FIRE", "NATURE", "FROST", "SHADOW", "ARCANE" }

-- Known but left out (no weight): resistances (RESISTANCE1_NAME... fire resistance and so on).
local IGNORED = "ignored"

local function Classify(key)
  if EXACT[key] then return EXACT[key] end
  if key:find("RESIST") then return IGNORED end
  -- Hit and crit are one stat each in Forever, for spells too.
  if key:find("CRIT") then return "crit" end
  if key:find("HIT") then return "hit" end
  if key:find("HASTE") then return "haste" end
  if key:find("EXPERTISE") then return "expertise" end
  if key:find("PENETRATION") or key:find("PIERC") then return "pierce" end
  for _, school in ipairs(SCHOOLS) do
    if key:find(school) then return school:lower() end
  end
  if key:find("HEALTH") then return "hp5" end
  if key:find("HEAL") then return "heal" end
  if key:find("SPELL") then return "spell" end
  if key:find("RANGED") and key:find("ATTACK") then return "rap" end
  if key:find("FERAL") then return "feral" end
  if key:find("ATTACK_POWER") then return "ap" end
  if key:find("MANA") or key:find("POWER_REGEN") then return "mp5" end
  if key:find("DEFENSE") then return "defense" end
  if key:find("DODGE") then return "dodge" end
  if key:find("PARRY") then return "parry" end
  if key:find("BLOCK_VALUE") then return "blockValue" end
  if key:find("BLOCK") then return "block" end
  return nil
end

-- Items give crit, hit, haste... in percent (1 = 1%; Forever has values like 0.5). A value
-- above 5 must be a rating: turned into percent with the level 60 ratios.
local RATING = { crit = 14, hit = 10, haste = 10, expertise = 4, dodge = 12, parry = 20, block = 5 }
local MAX_PERCENT_STAT = 5

local MAX_KEYS = 200
local function Remember(key, stat, link)
  local db = ns.db
  if not db then return end
  db.itemStatKeys = db.itemStatKeys or {}
  local keys = db.itemStatKeys
  if keys[key] or keys.count and keys.count >= MAX_KEYS then return end
  keys.count = (keys.count or 0) + 1
  keys[key] = { stat = stat or false, label = type(_G[key]) == "string" and _G[key] or nil,
    item = link and link:match("%[(.-)%]") }
end

-- { str = 9, shadow = 34, dps = 23.0, ... } for an item link. Two names for the same thing
-- (spell power and spell damage) count once.
local statsCache = {}
local function ItemStats(link)
  local cached = statsCache[link]
  if cached then return cached end
  local stats = {}
  for key, value in pairs(Api.GetItemStats(link) or {}) do
    local stat = Classify(key)
    Remember(key, stat, link)
    if stat and type(value) == "number" then
      if RATING[stat] and value > MAX_PERCENT_STAT then value = value / RATING[stat] end
      if not stats[stat] or value > stats[stat] then stats[stat] = value end
    end
  end
  statsCache[link] = stats
  return stats
end
ns.ItemStats = ItemStats

-- Weapon damage counts by the slot: "melee" (main hand), "offhand", "ranged" or "wand".
local function DpsWeight(weights, kind)
  if kind == "wand" then return weights.wandDps or 0 end
  if kind == "ranged" then return weights.rangedDps or 0 end
  if kind == "offhand" then return (weights.dps or 0) * OFF_HAND end
  return weights.dps or 0
end

local function Score(stats, weights, kind)
  local score = 0
  for stat, value in pairs(stats) do
    local weight
    if stat == "dps" then weight = DpsWeight(weights, kind) else weight = weights[stat] or 0 end
    score = score + value * weight
  end
  return score
end

-- Your spec ------------------------------------------------------------------------------

-- Your own weights: the ones you changed in the Items tab (or imported), kept for the account by
-- class and spec, only what differs from the spec's: GuideMeDB.itemWeights.WARLOCK
-- ["affliction/dps"] = { sta = 0.8, crit = 12 }. nil when you changed nothing.
local function PlayerWeights(class, key)
  local all = ns.db and ns.db.itemWeights
  local byClass = type(all) == "table" and all[class]
  local mine = type(byClass) == "table" and byClass[key]
  if type(mine) ~= "table" or next(mine) == nil then return nil end
  return mine
end

-- The weights for your level: wandDpsLate takes the wand's place from LATE_LEVEL on; then your
-- own weights over the spec's. { weights, defaults (the spec's alone), custom } made once per
-- spec and stage, so the caches keyed by the spec stay right (a change of yours empties them).
local effective = {}
local function EffectiveWeights(class, key)
  local weights = WEIGHTS[class][key]
  local late = weights.wandDpsLate ~= nil and (Api.GetPlayerLevel() or 1) >= LATE_LEVEL
  local cacheKey = class .. "/" .. key .. (late and "@late" or "")
  local entry = effective[cacheKey]
  if not entry then
    local defaults = {}
    for stat, weight in pairs(weights) do
      if stat ~= "wandDpsLate" then defaults[stat] = weight end
    end
    if late then defaults.wandDps = weights.wandDpsLate end
    local mine = PlayerWeights(class, key)
    local merged = defaults
    if mine then
      merged = {}
      for stat, weight in pairs(defaults) do merged[stat] = weight end
      for stat, weight in pairs(mine) do
        if type(weight) == "number" then merged[stat] = weight end
      end
    end
    entry = { weights = merged, defaults = defaults, custom = mine ~= nil }
    -- (not kept before the saved variables load: your weights aren't known yet)
    if ns.db then effective[cacheKey] = entry end
  end
  return entry, late
end

-- { key = "affliction/dps", weights, defaults, custom, name = "Suplício", class, source } or nil
-- for an unknown class. source says how the spec was found: "talents" (the tree with the most
-- points, 5 or more), "chosen" (picked in the Gear or Items tab, ns.SetItemSpec: 20/11/2026, the
-- user wanted to pick it by hand when guide.me can't tell), "build" (the build picked in the
-- Talents tab) or "recommended" (no pick: guide.me's). weights are what counts (yours where you
-- changed one), defaults the spec's own, and custom says you changed some.
function ns.ItemSpec()
  local class = Api.GetPlayerClassToken()
  local byClass = class and WEIGHTS[class]
  if not byClass then return nil end
  local build = ns.GetTalentBuild and ns.GetTalentBuild()
  local source = ns.charDB and ns.charDB.talentBuild and "build" or "recommended"

  -- Your points: the tree with the most; if it isn't the build's, that tree's build (the
  -- same role first).
  local spent = ns.talentAdvice and ns.talentAdvice.spentByTree
  if spent then
    local most, points = nil, 0
    for tree, count in pairs(spent) do
      if count > points then most, points = tree, count end
    end
    if most and points >= MIN_TREE_POINTS then
      source = "talents"
      if not (build and build.tab == most) then
        local other
        for _, candidate in ipairs(ns.GetTalentBuilds()) do
          if candidate.tab == most then
            local better = not other or (build and candidate.role == build.role and other.role ~= build.role)
            if better then other = candidate end
          end
        end
        build = other or build
      end
    end
  end

  local key = build and (build.spec .. "/" .. build.role)
  -- No tree with 5 points: the spec you picked by hand comes before the Class tab's build.
  local chosen = source ~= "talents" and ns.charDB and ns.charDB.itemSpec
  if type(chosen) == "string" and byClass[chosen] then
    key, source, build = chosen, "chosen", nil
    local spec, role = chosen:match("^(.-)/(.+)$")
    for _, candidate in ipairs(ns.GetTalentBuilds and ns.GetTalentBuilds() or {}) do
      if candidate.spec == spec and candidate.role == role then
        build = candidate
        break
      end
    end
  end
  if not (key and byClass[key]) then
    key, build, source = DEFAULT_SPEC[class], nil, "recommended"
  end
  local name = build and ns.TalentTreeName and ns.TalentTreeName(build.tab)
  if not name or name == "?" then name = Api.GetClassName(class) end
  local entry, late = EffectiveWeights(class, key)
  -- (stage: the key the score caches use, which changes with the late weights)
  return { key = key, stage = late and (key .. "@" .. LATE_LEVEL) or key, weights = entry.weights,
    defaults = entry.defaults, custom = entry.custom, name = name, class = class, source = source }
end

-- Guide.me can't tell your spec: no tree with 5 points, no spec picked by hand, no build picked
-- in the Class tab (the recommended one counts). Only once your talents were read (before that,
-- every spec is "recommended" for a moment after logging in).
function ns.ItemSpecUnknown()
  if not ns.talentAdvice then return false end
  local spec = ns.ItemSpec()
  return spec ~= nil and spec.source == "recommended"
end

-- Picks the spec for the item score by hand ("affliction/dps"), or nil to drop the pick. Your
-- talents still come first once a tree has 5 points.
function ns.SetItemSpec(key)
  if not ns.charDB then return end
  ns.charDB.itemSpec = key
  if ns.RefreshItemMarks then ns.RefreshItemMarks() end
  if ns.Refresh then ns.Refresh() end
end

-- For the Gear tab (Gear.lua), which looks at any class's spec and at levels to come: the
-- spec's weights at that level (wandDpsLate from LATE_LEVEL) with your own over them, an item's
-- score with any weights, and whether a class can wear or wield an item (below).
function ns.SpecWeights(class, key, level)
  local weights = WEIGHTS[class] and WEIGHTS[class][key]
  if not weights then return nil end
  local out = {}
  for stat, weight in pairs(weights) do
    if stat ~= "wandDpsLate" then out[stat] = weight end
  end
  if weights.wandDpsLate ~= nil and (level or 1) >= LATE_LEVEL then out.wandDps = weights.wandDpsLate end
  for stat, weight in pairs(PlayerWeights(class, key) or {}) do
    if type(weight) == "number" then out[stat] = weight end
  end
  return out
end
ns.ITEM_DEFAULT_SPEC = DEFAULT_SPEC

function ns.ItemScoreWith(link, weights, kind)
  if not (link and weights) then return 0 end
  return Score(ItemStats(link), weights, kind or "melee")
end

-- What you can use -----------------------------------------------------------------------

-- A game text like "Requires Level %d" as a Lua pattern that captures the number.
local function Pattern(format)
  local pattern = format:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
  pattern = pattern:gsub("%%d", "(%%d+)"):gsub("%%s", "(.+)")
  return "^" .. pattern .. "$"
end

local function Red(r, g, b)
  return (r or 1) > 0.9 and (g or 1) < 0.3 and (b or 1) < 0.3
end

-- From the game's tooltip: true, false, or the level you need when that is all that's
-- missing. nil when the game hasn't told (the item isn't loaded yet).
local usableCache = {}
local function UsableByGame(link, level)
  local key = link .. "@" .. level
  if usableCache[key] ~= nil then return usableCache[key] end
  local lines = Api.GetItemTooltipLines(link)
  if not (lines and #lines > 1) then return nil end
  -- ("Retrieving item information", in red, while the item loads: not a "can't use")
  local retrieving = _G.RETRIEVING_ITEM_INFO
  for _, line in ipairs(lines) do
    if retrieving and line.text == retrieving then return nil end
  end
  local minLevel = type(_G.ITEM_MIN_LEVEL) == "string" and Pattern(_G.ITEM_MIN_LEVEL)
  local durability = type(_G.DURABILITY_TEMPLATE) == "string" and Pattern(_G.DURABILITY_TEMPLATE)
  local startsQuest = type(_G.ITEM_STARTS_QUEST) == "string" and _G.ITEM_STARTS_QUEST
  local result = true
  for i = 2, #lines do -- the first line is the item's name
    local line = lines[i]
    -- "This Item Begins a Quest": a quest item, even with a slot and stats in the tooltip
    -- (Pendant of Myzrael, neck, +4 Stamina +6 Spirit, can't be worn).
    if startsQuest and line.text == startsQuest then
      result = false
      break
    end
    -- The armor or weapon type is on the right ("Head ... Plate"), in red if you lack it.
    if line.right and line.right ~= "" and Red(line.rr, line.rg, line.rb) then
      result = false
      break
    end
    if Red(line.r, line.g, line.b) then
      local needed = minLevel and tonumber(line.text:match(minLevel))
      if needed then
        if result == true then result = needed end
      elseif not (durability and line.text:match(durability)) then
        result = false
        break
      end
    end
  end
  usableCache[key] = result
  return result
end

-- Without the game's word: the weapon types each class can learn in Classic...
local WEAPONS = {
  WARRIOR = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18 },
  PALADIN = { 0, 1, 4, 5, 6, 7, 8 },
  HUNTER = { 0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 16, 18 },
  ROGUE = { 2, 3, 4, 7, 13, 15, 16, 18 },
  PRIEST = { 4, 10, 15, 19 },
  SHAMAN = { 0, 1, 4, 5, 10, 13, 15 },
  MAGE = { 7, 10, 15, 19 },
  WARLOCK = { 7, 10, 15, 19 },
  DRUID = { 4, 5, 10, 13, 15 },
}

-- ...and the heaviest armor (hunters and shamans move to mail, warriors and paladins to
-- plate at level 40). Lighter armor can be worn too.
local function HeaviestArmor(class, level)
  if class == "MAGE" or class == "PRIEST" or class == "WARLOCK" then return CLOTH end
  if class == "ROGUE" or class == "DRUID" then return LEATHER end
  if class == "HUNTER" or class == "SHAMAN" then return level >= 40 and MAIL or LEATHER end
  return level >= 40 and PLATE or MAIL
end

local function UsableByClass(info, class, level)
  if info.classID == WEAPON then
    for _, subclass in ipairs(WEAPONS[class] or {}) do
      if subclass == info.subclassID then return true end
    end
    return false
  end
  if info.classID == ARMOR then
    if info.subclassID == SHIELD then
      return class == "WARRIOR" or class == "PALADIN" or class == "SHAMAN"
    end
    -- Rings, necks, trinkets and held-in-hand items are subclass 0.
    return info.subclassID == 0 or (info.subclassID or 0) <= HeaviestArmor(class, level)
  end
  return false
end

ns.ItemUsableByClass = function(info, class, level) return UsableByClass(info, class, level) end
-- (and what the game's tooltip says about it: true, false, or the level you need; nil unknown)
ns.ItemUsableByGame = function(link, level) return UsableByGame(link, level) end

local function Usable(link, info, class, level)
  -- A quest item is not gear, whatever slot the game gives it.
  if info.classID == QUEST or info.bindType == QUEST_BIND then return false end
  local byGame = UsableByGame(link, level)
  if byGame ~= nil then return byGame end
  if not UsableByClass(info, class, level) then return false end
  if info.requiredLevel and info.requiredLevel > level then return info.requiredLevel end
  return true
end

-- Comparing with what you wear -----------------------------------------------------------

local SLOTS = {
  INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 },
  INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 },
  INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 },
  INVTYPE_CLOAK = { 15 }, INVTYPE_WEAPON = { 16, 17 }, INVTYPE_WEAPONMAINHAND = { 16 },
  INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_HOLDABLE = { 17 },
  INVTYPE_SHIELD = { 17 }, INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 },
}
ns.ITEM_SLOTS = SLOTS
local MAIN_HAND, OFF_HAND_SLOT, RANGED_SLOT = 16, 17, 18

-- The same item: its ID, enchant and random suffix ("of the Tiger").
local function ItemKey(link)
  local itemString = link and link:match("item:([%-%d:]+)")
  if not itemString then return link end
  local fields = {}
  for field in (itemString .. ":"):gmatch("([^:]*):") do fields[#fields + 1] = field end
  return ("%s:%s:%s"):format(fields[1] or "", fields[2] or "", fields[7] or "")
end

local function KindIn(slot, info)
  if slot == RANGED_SLOT then return info and info.subclassID == WAND and "wand" or "ranged" end
  if slot == OFF_HAND_SLOT and info and info.classID == WEAPON then return "offhand" end
  return "melee"
end

local scoreCache = {}
local function CachedScore(link, spec, kind)
  local key = link .. "|" .. spec.stage .. "|" .. kind
  local score = scoreCache[key]
  if not score then
    score = Score(ItemStats(link), spec.weights, kind)
    scoreCache[key] = score
  end
  return score
end

-- What you wear in a slot: its score (0 when empty) and link.
local function Worn(slot, spec)
  local link = Api.GetEquippedItemLink(slot)
  if not link then return 0, nil end
  return CachedScore(link, spec, KindIn(slot, Api.GetItemInfo(link))), link
end

-- How an item compares with what you wear, for your spec:
--   { score, worn (the score of what it replaces), gain, percent (nil when what you wear
--     scores nothing), better | worse | same | nothing, empty (the slot is empty),
--     replaced (the links of what it replaces), kind (how its weapon damage counts),
--     level (you need this level first), spec }
-- or nil when it isn't gear, you can't use it, you wear it, or the game hasn't loaded it.
function ns.ItemVerdict(link)
  if type(link) ~= "string" then return nil end
  local info = Api.GetItemInfo(link)
  local slots = info and SLOTS[info.equipLoc]
  if not slots then return nil end
  local spec = ns.ItemSpec()
  if not spec then return nil end
  local level = Api.GetPlayerLevel() or 1
  local usable = Usable(link, info, spec.class, level)
  if usable == false then return nil end

  local key = ItemKey(link)
  for _, slot in ipairs(slots) do
    if ItemKey(Api.GetEquippedItemLink(slot)) == key then return nil end
  end

  local loc = info.equipLoc
  local best
  local function Consider(new, old, kind, ...)
    if not best or new - old > best.new - best.old then
      local replaced = {}
      for i = 1, select("#", ...) do
        local wornLink = select(i, ...)
        if wornLink then replaced[#replaced + 1] = wornLink end
      end
      best = { new = new, old = old, kind = kind, replaced = replaced, empty = #replaced == 0 }
    end
  end

  local mainLink = Api.GetEquippedItemLink(MAIN_HAND)
  local mainInfo = mainLink and Api.GetItemInfo(mainLink)
  local twoHanded = mainInfo and mainInfo.equipLoc == "INVTYPE_2HWEAPON"

  if loc == "INVTYPE_2HWEAPON" then
    local main, mainWorn = Worn(MAIN_HAND, spec)
    local off, offWorn = Worn(OFF_HAND_SLOT, spec)
    Consider(CachedScore(link, spec, "melee"), main + off, "melee", mainWorn, offWorn)
  elseif loc == "INVTYPE_WEAPON" or loc == "INVTYPE_WEAPONMAINHAND" then
    local main, worn = Worn(MAIN_HAND, spec)
    Consider(CachedScore(link, spec, "melee"), main, "melee", worn)
    if loc == "INVTYPE_WEAPON" and not twoHanded and Api.CanDualWield() then
      local off, offWorn = Worn(OFF_HAND_SLOT, spec)
      Consider(CachedScore(link, spec, "offhand"), off, "offhand", offWorn)
    end
  elseif loc == "INVTYPE_WEAPONOFFHAND" or loc == "INVTYPE_SHIELD" or loc == "INVTYPE_HOLDABLE" then
    -- Beside a two-hand weapon it needs a one-hand weapon too: no fair comparison.
    if twoHanded then return nil end
    if loc == "INVTYPE_WEAPONOFFHAND" and Api.CanDualWield() == false then return nil end
    local kind = loc == "INVTYPE_WEAPONOFFHAND" and "offhand" or "melee"
    local off, worn = Worn(OFF_HAND_SLOT, spec)
    Consider(CachedScore(link, spec, kind), off, kind, worn)
  elseif slots[1] == RANGED_SLOT then
    local kind = info.subclassID == WAND and "wand" or "ranged"
    local old, worn = Worn(RANGED_SLOT, spec)
    Consider(CachedScore(link, spec, kind), old, kind, worn)
  else
    -- Rings and trinkets: the one it beats by more (the weaker, or an empty slot).
    local new = CachedScore(link, spec, "melee")
    for _, slot in ipairs(slots) do
      local old, worn = Worn(slot, spec)
      Consider(new, old, "melee", worn)
    end
  end

  local verdict = {
    score = best.new, worn = best.old, gain = best.new - best.old, empty = best.empty, spec = spec,
    replaced = best.replaced, kind = best.kind, level = type(usable) == "number" and usable or nil,
  }
  if best.old > 0 then
    verdict.percent = (best.new - best.old) / best.old * 100
    if verdict.percent >= SAME then
      verdict.better = true
    elseif verdict.percent <= -SAME then
      verdict.worse = true
    else
      verdict.same = true
    end
  elseif best.new > 0 then
    verdict.better = true
  else
    verdict.nothing = true
  end
  return verdict
end

-- Gear that is no use to you, to sell at the vendor (VendorPanel.lua, a button: never on its
-- own): "class" when your class never wears or wields it (a weapon type it can't learn, armor
-- heavier than it ever wears, a shield), or "worse" with the verdict when it scores half of what
-- you wear or less, for the spec the guide follows. nil for anything else: what you can use
-- later (a level to wait for), what scores nothing either way, fishing poles and other tools.
-- The caller keeps to items bound to you: the rest may be worth more at the auction house.
local NO_USE_WORSE = -50 -- percent
local TOOL_WEAPONS = { [14] = true, [20] = true } -- miscellaneous weapons, fishing poles
function ns.ItemNoUse(link)
  local info = type(link) == "string" and Api.GetItemInfo(link)
  if not (info and SLOTS[info.equipLoc]) then return nil end
  if info.classID == QUEST or info.bindType == QUEST_BIND then return nil end
  if info.classID == WEAPON and TOOL_WEAPONS[info.subclassID] then return nil end
  local class = Api.GetPlayerClassToken()
  if class and (info.classID == WEAPON or info.classID == ARMOR) and not UsableByClass(info, class, 60) then
    return "class"
  end
  local verdict = ns.ItemVerdict(link)
  if verdict and verdict.worse and not verdict.level and verdict.percent and verdict.percent <= NO_USE_WORSE then
    return "worse", verdict
  end
  return nil
end

-- "+23%", "-80%", or nil without a percent.
function ns.ItemPercentText(verdict)
  if not verdict.percent then return nil end
  local value = math.min(MAX_PERCENT, math.floor(math.abs(verdict.percent) + 0.5))
  return (verdict.percent < 0 and "-" or "+") .. value .. "%"
end

-- Keeping it current ---------------------------------------------------------------------

-- Scores are kept per item link and spec; what you can use changes with level and skills.
local function ClearCaches(all)
  usableCache = {}
  if all then
    statsCache, scoreCache = {}, {}
  end
end

-- The tooltip block -----------------------------------------------------------------------
-- Apart from the rest by a blank line:
--   guide.me                         Suplício, from your talents
--   Worse than Staff of Soran'ruk                          -100%
--   Strength, Agility and Weapon DPS don't count
-- The first line says whose word it is and how the spec was found; the second compares with
-- what you wear (named, in its quality colour); the third says why: the stats that count
-- most, or that none of the item's does.

local BRAND = "|cffececf1guide.me|r" -- the accent, silver
local WHITE = { 0.95, 0.95, 0.95 } -- #F2F2F2
local GREEN = { 0.36, 0.75, 0.29 } -- #5CBF4A
local RED = { 0.88, 0.33, 0.33 } -- #E05555
local DIM = { 0.73, 0.73, 0.76 } -- #BBBBC2
local MAX_REASONS = 3

local PER_PERCENT = { crit = true, hit = true, haste = true, expertise = true, dodge = true, parry = true, block = true }
local DPS_NAME = { melee = "STAT_DPS", offhand = "STAT_DPS", ranged = "STAT_RANGEDDPS", wand = "STAT_WANDDPS" }

local function StatName(stat, kind)
  if stat == "dps" then return L[DPS_NAME[kind] or "STAT_DPS"] end
  return L["STAT_" .. stat:upper()] or stat
end

-- "5", "12,5" or "1%".
local function Amount(stat, value)
  local text
  if math.abs(value - math.floor(value + 0.5)) < 0.05 then
    text = tostring(math.floor(value + 0.5))
  else
    text = ("%.1f"):format(value)
    if L.DECIMAL_SEPARATOR ~= "." then text = text:gsub("%.", L.DECIMAL_SEPARATOR) end
  end
  if PER_PERCENT[stat] then text = text .. "%" end
  return text
end

-- "A, B and C" in your language.
local function List(names)
  if #names == 1 then return names[1] end
  return L.LIST_AND:format(table.concat(names, ", ", 1, #names - 1), names[#names])
end

-- The item's name in its quality colour, without the brackets.
local function ItemName(link)
  local color = link:match("^(|c%x%x%x%x%x%x%x%x)")
  local name = link:match("%[(.-)%]") or link
  return color and (color .. name .. "|r") or name
end

-- Why: "Counts: 5 Stamina, 5 Intellect" (the most first), or "Strength and Agility don't
-- count" when nothing of the item counts. nil for an item without stats.
local function Reason(link, verdict)
  local weights, kind = verdict.spec.weights, verdict.kind or "melee"
  local counting, other = {}, {}
  for stat, value in pairs(ItemStats(link)) do
    local weight
    if stat == "dps" then weight = DpsWeight(weights, kind) else weight = weights[stat] or 0 end
    if L["STAT_" .. stat:upper()] then
      if weight > 0 then
        counting[#counting + 1] = { stat = stat, value = value, worth = value * weight }
      else
        other[#other + 1] = { stat = stat, value = value }
      end
    end
  end
  if #counting > 0 then
    table.sort(counting, function(a, b) return a.worth > b.worth end)
    local names = {}
    for i = 1, math.min(MAX_REASONS, #counting) do
      names[i] = Amount(counting[i].stat, counting[i].value) .. " " .. StatName(counting[i].stat, kind)
    end
    return L.ITEM_COUNTS:format(table.concat(names, ", "))
  end
  if #other == 0 then return nil end
  local order = {}
  for i, stat in ipairs(ns.ITEM_STAT_ORDER) do order[stat] = i end
  table.sort(other, function(a, b) return (order[a.stat] or 99) < (order[b.stat] or 99) end)
  local names = {}
  for i = 1, math.min(MAX_REASONS, #other) do names[i] = StatName(other[i].stat, kind) end
  return (#names == 1 and L.ITEM_NOT_COUNT_ONE or L.ITEM_NOT_COUNT_MANY):format(List(names))
end

local SPEC_SOURCE = { talents = "ITEM_SPEC_TALENTS", build = "ITEM_SPEC_BUILD", recommended = "ITEM_SPEC_RECOMMENDED",
  chosen = "ITEM_SPEC_CHOSEN" }

-- The block's lines: { left, right, leftColor, rightColor }.
function ns.ItemTooltipLines(link, verdict)
  local spec = verdict.spec
  -- With weights of your own, they are what the line names ("Suplício, with your weights").
  local source = spec.custom and "ITEM_SPEC_CUSTOM" or SPEC_SOURCE[spec.source] or "ITEM_SPEC_RECOMMENDED"
  local lines = {
    { BRAND, L[source]:format(spec.name), WHITE, DIM },
  }

  local names = {}
  for i, wornLink in ipairs(verdict.replaced or {}) do names[i] = ItemName(wornLink) end
  local yours = #names > 0 and List(names)
  local left, right, color
  if verdict.better then
    color = GREEN
    if verdict.empty then
      left = L.ITEM_FOR_EMPTY
    else
      left = L.ITEM_BETTER_THAN:format(yours)
      right = ns.ItemPercentText(verdict) or L.ITEM_YOURS_NOTHING
    end
  elseif verdict.worse then
    left, right, color = L.ITEM_WORSE_THAN:format(yours), ns.ItemPercentText(verdict), RED
  elseif verdict.same then
    left, right, color = L.ITEM_SAME_AS:format(yours), ns.ItemPercentText(verdict), DIM
  end
  if verdict.level then
    right = right and L.ITEM_AT_LEVEL:format(right, verdict.level) or L.ITEM_LEVEL:format(verdict.level)
  end
  local reason = Reason(link, verdict)
  if left then
    lines[#lines + 1] = { left, right, WHITE, color }
  elseif not reason then
    lines[#lines + 1] = { L.ITEM_NOTHING_COUNTS, nil, DIM }
  end
  if reason then lines[#lines + 1] = { reason, nil, DIM } end
  -- guide.me can't tell your spec: where to pick it (nothing in the chat).
  if spec.source == "recommended" and ns.ItemSpecUnknown() then
    lines[#lines + 1] = { L.ITEM_SPEC_PICK, nil, DIM }
  end
  return lines
end

local inTooltip = false
local function OnItemTooltip(tooltip, link)
  if inTooltip or not ns.GetSetting("itemAdvisor") then return end
  local name = tooltip.GetName and tooltip:GetName()
  -- The comparison tooltips show what you wear; ours is hidden.
  if name and (name:find("^ShoppingTooltip") or name == "GuideMeScanTooltip") then return end
  inTooltip = true
  local ok, verdict = pcall(ns.ItemVerdict, link)
  inTooltip = false
  if not (ok and verdict) then return end
  local built, lines = pcall(ns.ItemTooltipLines, link, verdict)
  if not built then return end
  tooltip:AddLine(" ")
  for _, line in ipairs(lines) do
    local left, right, leftColor, rightColor = line[1], line[2], line[3], line[4] or line[3]
    if right then
      tooltip:AddDoubleLine(left, right, leftColor[1], leftColor[2], leftColor[3],
        rightColor[1], rightColor[2], rightColor[3])
    else
      tooltip:AddLine(left, leftColor[1], leftColor[2], leftColor[3], true)
    end
  end
  tooltip:Show()
end

-- Marks on the game's item buttons ---------------------------------------------------------
-- A silver frame around the icon and the percent on its top right corner, like the talent
-- numbers (Talents.lua): plain frames without mouse or scripts, set on the button itself so
-- they move and hide with it and sit above its art.

local ON_BUTTON_LEVEL = 1900

local function NewMark()
  local C = ns.COLORS
  local mark = CreateFrame("Frame", nil, UIParent)
  mark:EnableMouse(false)
  mark:Hide()
  mark.outline = mark:CreateTexture(nil, "OVERLAY")
  mark.outline:SetTexture(ns.MEDIA .. "outline")
  mark.outline:SetVertexColor(unpack(C.accent))
  mark.outline:SetAllPoints()
  mark.badge = CreateFrame("Frame", nil, mark)
  mark.badge:SetSize(30, 15)
  mark.badge:EnableMouse(false)
  ns.RoundedRect(mark.badge, 4, C.header)
  mark.badge.text = ns.Text(mark.badge, 10, C.accent, nil, ns.DISPLAY_FONT)
  mark.badge.text:SetJustifyH("CENTER")
  mark.badge.text:SetJustifyV("MIDDLE")
  mark.badge.text:SetPoint("CENTER", 0, 0)
  return mark
end

local function ShowMark(mark, button, verdict)
  mark:SetParent(button)
  mark:SetFrameStrata(button:GetFrameStrata())
  mark:SetFrameLevel(math.min(9000, math.max(ON_BUTTON_LEVEL, button:GetFrameLevel() + 50)))
  mark:ClearAllPoints()
  mark:SetPoint("TOPLEFT", button, "TOPLEFT", -4, 4)
  mark:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 4, -4)
  local text = ns.ItemPercentText(verdict) or L.ITEM_BADGE_NEW
  if not verdict.better then text = nil end
  if text then
    mark.badge.text:SetText(text)
    -- (a font the game hasn't loaded yet measures zero: count the letters too)
    mark.badge:SetWidth(math.max(22, mark.badge.text:GetStringWidth() or 0, #text * 6) + 8)
    mark.badge:ClearAllPoints()
    mark.badge:SetPoint("TOPRIGHT", mark, "TOPRIGHT", 4, 4)
    mark.badge:Show()
  else
    mark.badge:Hide()
  end
  mark:Show()
end

-- Vendor: every item that is better than what you wear and that you can use now.
local MAX_MERCHANT_BUTTONS = 12
local merchantMarks = {}

local function MerchantIndex(i)
  local perPage = _G.MERCHANT_ITEMS_PER_PAGE or 10
  local page = _G.MerchantFrame and _G.MerchantFrame.page or 1
  return (page - 1) * perPage + i
end

function ns.UpdateMerchantMarks()
  local frame = _G.MerchantFrame
  local on = ns.GetSetting("itemAdvisor") and frame and frame:IsShown() and frame.selectedTab ~= 2
  for i = 1, MAX_MERCHANT_BUTTONS do
    local button = _G["MerchantItem" .. i .. "ItemButton"]
    local verdict
    if on and button and button:IsShown() then
      local index = (button.GetID and button:GetID()) or 0
      if index <= 0 then index = MerchantIndex(i) end
      local link = button.link or Api.GetMerchantItemLink(index)
      if link and Api.IsMerchantItemUsable(index) then verdict = ns.ItemVerdict(link) end
    end
    local mark = merchantMarks[i]
    if verdict and verdict.better and not verdict.level then
      mark = mark or NewMark()
      merchantMarks[i] = mark
      ShowMark(mark, button, verdict)
    elseif mark then
      mark:Hide()
    end
  end
end

-- Bags: the same mark on what you carry that beats what you wear and that you can use now.
-- The game's own bags only: other bag addons draw their own
-- buttons. A mark belongs to a button, and the button shows whatever item is in its slot,
-- so every redraw of the bags checks them all again.
local bagMarks = {} -- by button
local bagInfo = { hook = "-", buttons = 0, marked = 0 }

-- The marks in the bags blinking (15/11/2026, in the game, at the auction house): each mark that
-- comes or goes is kept with what had the marks redrawn (GuideMeDB.markFlips: how many redraws by
-- each cause, and the last 40 changes), to find the cause.
local FLIPS_KEPT = 40
local redrawWhy = {}
local function NoteMarkFlip(entry, shown, link, verdict)
  if not ns.db then return end
  local log = ns.db.markFlips or { updates = {}, changes = {} }
  ns.db.markFlips = log
  local why = {}
  for reason in pairs(redrawWhy) do why[#why + 1] = reason end
  table.sort(why)
  -- (what decided it: the scores, what you wear there, or why there is no verdict)
  local verdictWhy
  if not verdict and link then
    local info = Api.GetItemInfo(link)
    local spec = ns.ItemSpec()
    if not info then
      verdictWhy = "no item info"
    elseif not SLOTS[info.equipLoc] then
      verdictWhy = "not gear"
    elseif not spec then
      verdictWhy = "no spec"
    else
      local usable = Usable(link, info, spec.class, Api.GetPlayerLevel() or 1)
      verdictWhy = usable == false and "can't use" or "worn already"
    end
  end
  local worn = {}
  for _, l in ipairs(verdict and verdict.replaced or {}) do worn[#worn + 1] = l:match("%[(.-)%]") or l end
  log.changes[#log.changes + 1] = { at = date("%H:%M:%S"), t = math.floor(GetTime() * 10) / 10, bag = entry.bag,
    slot = entry.slot, shown = shown, item = link and link:match("%[(.-)%]"),
    better = verdict and verdict.better, level = verdict and verdict.level, why = table.concat(why, ","),
    score = verdict and verdict.score, wornScore = verdict and verdict.worn, empty = verdict and verdict.empty,
    worn = #worn > 0 and table.concat(worn, ", ") or nil, noVerdict = verdictWhy,
    tooltip = link and usableCache[link .. "@" .. (Api.GetPlayerLevel() or 1)] }
  while #log.changes > FLIPS_KEPT do table.remove(log.changes, 1) end
end

local function UpdateBagMarks()
  local marked = {}
  local buttons, count = 0, 0
  if ns.GetSetting("itemAdvisor") then
    for _, entry in ipairs(Api.GetOpenBagButtons()) do
      buttons = buttons + 1
      local link = Api.GetContainerItemLink(entry.bag, entry.slot)
      local verdict = link and ns.ItemVerdict(link)
      local was = bagMarks[entry.button] and bagMarks[entry.button]:IsShown() or false
      if verdict and verdict.better and not verdict.level then
        local mark = bagMarks[entry.button] or NewMark()
        bagMarks[entry.button] = mark
        ShowMark(mark, entry.button, verdict)
        marked[entry.button] = true
        count = count + 1
        if not was then NoteMarkFlip(entry, true, link, verdict) end
      elseif was then
        NoteMarkFlip(entry, false, link, verdict)
      end
    end
  end
  for button, mark in pairs(bagMarks) do
    if not marked[button] then mark:Hide() end
  end
  if ns.db and ns.db.markFlips then
    local updates = ns.db.markFlips.updates
    for reason in pairs(redrawWhy) do updates[reason] = (updates[reason] or 0) + 1 end
  end
  redrawWhy = {}
  bagInfo.buttons, bagInfo.marked = buttons, count
end

-- (the bag windows differ between clients: an error here must not stop the vendor's marks)
function ns.UpdateBagMarks()
  local ok, err = pcall(UpdateBagMarks)
  bagInfo.error = not ok and tostring(err) or nil
end

-- Quest window: the reward to pick, when it beats what you wear.
local rewardMark

local function RewardButtons()
  local frame = _G.QuestInfoRewardsFrame
  local buttons = {}
  if frame and type(frame.RewardButtons) == "table" then
    for _, button in ipairs(frame.RewardButtons) do buttons[#buttons + 1] = button end
  end
  if #buttons == 0 then
    for i = 1, 10 do
      local button = _G["QuestInfoRewardsFrameQuestInfoItem" .. i] or _G["QuestInfoItem" .. i]
      if button then buttons[#buttons + 1] = button end
    end
  end
  return buttons
end

-- The choice that improves you the most: { button, verdict } or nil.
function ns.BestQuestChoice()
  local best
  for _, button in ipairs(RewardButtons()) do
    if button:IsVisible() and button.type == "choice" then
      local index = button:GetID()
      local link = Api.GetQuestChoiceLink(index)
      if link and Api.IsQuestChoiceUsable(index) then
        local verdict = ns.ItemVerdict(link)
        if verdict and verdict.better and not verdict.level and (not best or verdict.gain > best.verdict.gain) then
          best = { button = button, verdict = verdict, index = index }
        end
      end
    end
  end
  return best
end

-- The choice that sells for the most at a vendor (2 or more to pick from): { button, index }
-- or nil, also while an item hasn't loaded. When none is better for you, that's the one to
-- take.
function ns.RichestQuestChoice()
  local richest, richestValue, count = nil, 0, 0
  for _, button in ipairs(RewardButtons()) do
    if button:IsVisible() and button.type == "choice" then
      count = count + 1
      local value = Api.GetQuestChoiceValue(button:GetID())
      if value == nil then return nil end
      if value > richestValue then richest, richestValue = button, value end
    end
  end
  if count < 2 or not richest then return nil end
  return { button = richest, index = richest:GetID(), value = richestValue }
end

-- A small gold coin on the top left corner of the richest choice's icon.
local coinMark
local function UpdateCoinMark()
  local richest = ns.GetSetting("itemAdvisor") and ns.RichestQuestChoice()
  if not richest then
    if coinMark then coinMark:Hide() end
    return
  end
  local button = richest.button
  local icon = button.Icon or button.icon or _G[(button:GetName() or "") .. "IconTexture"] or button
  if not coinMark then
    coinMark = CreateFrame("Frame", nil, UIParent)
    coinMark:SetSize(14, 14)
    coinMark.texture = coinMark:CreateTexture(nil, "OVERLAY")
    coinMark.texture:SetAllPoints()
    coinMark.texture:SetTexture("Interface\\MoneyFrame\\UI-GoldIcon")
  end
  -- On the button, above its art, like the frame of the upgrade.
  coinMark:SetParent(button)
  coinMark:SetFrameLevel(button:GetFrameLevel() + 5)
  coinMark:ClearAllPoints()
  coinMark:SetPoint("TOPLEFT", icon, "TOPLEFT", -3, 3)
  coinMark:Show()
end

function ns.UpdateRewardMark()
  UpdateCoinMark()
  local best = ns.GetSetting("itemAdvisor") and ns.BestQuestChoice()
  if best then
    rewardMark = rewardMark or NewMark()
    local icon = best.button.Icon or best.button.icon or _G[(best.button:GetName() or "") .. "IconTexture"]
    -- The frame goes around the icon (the button is the icon and the name beside it).
    ShowMark(rewardMark, best.button, best.verdict)
    if icon then
      rewardMark:ClearAllPoints()
      rewardMark:SetPoint("TOPLEFT", icon, "TOPLEFT", -4, 4)
      rewardMark:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", 4, -4)
    end
  elseif rewardMark then
    rewardMark:Hide()
  end
end

-- For /gm debug: the spec, how the tooltips are hooked, what you wear with its score, and
-- the stat names the game gave that we don't use.
local tooltipHook = "-"
function ns.ItemDebugInfo()
  local spec = ns.ItemSpec()
  local info = { spec = spec and spec.key, specName = spec and spec.name, specSource = spec and spec.source,
    tooltip = tooltipHook, bags = bagInfo,
    dualWield = Api.CanDualWield(), equipped = {}, unknown = {} }
  -- Your own weights: whether they count for this spec now, and every one you changed (all
  -- classes and specs, as kept in GuideMeDB.itemWeights).
  info.custom = spec and spec.custom or false
  info.myWeights = {}
  for class, specs in pairs(type(ns.db and ns.db.itemWeights) == "table" and ns.db.itemWeights or {}) do
    for key, weights in pairs(type(specs) == "table" and specs or {}) do
      local copy = {}
      for stat, weight in pairs(type(weights) == "table" and weights or {}) do copy[stat] = weight end
      info.myWeights[class .. " " .. tostring(key)] = copy
    end
  end
  if not spec then return info end
  local count = 0
  for slot = 1, 18 do
    local link = Api.GetEquippedItemLink(slot)
    if link then
      count = count + 1
      local raw = {}
      for key, value in pairs(Api.GetItemStats(link) or {}) do raw[key] = value end
      info.equipped[slot] = { item = link:match("%[(.-)%]"), stats = raw,
        score = math.floor(CachedScore(link, spec, KindIn(slot, Api.GetItemInfo(link))) * 10 + 0.5) / 10 }
    end
  end
  info.count = count
  for key, entry in pairs(ns.db and ns.db.itemStatKeys or {}) do
    if type(entry) == "table" and not entry.stat then info.unknown[#info.unknown + 1] = key end
  end
  table.sort(info.unknown)
  return info
end

-- Events ---------------------------------------------------------------------------------

local pending = false
local function UpdateSoon(why)
  redrawWhy[type(why) == "string" and why or "?"] = true
  if pending then return end
  pending = true
  Api.After(0.2, function()
    pending = false
    ns.UpdateMerchantMarks()
    ns.UpdateRewardMark()
    ns.UpdateBagMarks()
  end)
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_LOGIN", "MERCHANT_SHOW", "MERCHANT_UPDATE", "MERCHANT_CLOSED",
  "PLAYER_EQUIPMENT_CHANGED", "GET_ITEM_INFO_RECEIVED", "PLAYER_LEVEL_UP", "SKILL_LINES_CHANGED",
  "QUEST_DETAIL", "QUEST_COMPLETE", "BAG_UPDATE_DELAYED" }) do
  pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event, itemID, success)
  -- (only an item guide.me asked for: at the auction house thousands arrive, and each one cleared
  -- the caches and redrew the bag marks)
  if event == "GET_ITEM_INFO_RECEIVED" and not Api.IsItemWanted(itemID, success) then return end
  if event == "PLAYER_LOGIN" then
    tooltipHook = Api.HookItemTooltips(OnItemTooltip)
    -- The vendor's pages and its buyback tab, the quest window's rewards and the bags.
    Api.HookGlobal("MerchantFrame_UpdateMerchantInfo", ns.UpdateMerchantMarks)
    Api.HookGlobal("MerchantFrame_UpdateBuybackInfo", ns.UpdateMerchantMarks)
    Api.HookGlobal("QuestInfo_Display", function() UpdateSoon("quest window") end)
    bagInfo.hook = Api.HookBagUpdates(function() UpdateSoon("bags redrawn") end)
    return
  end
  if event == "PLAYER_LEVEL_UP" or event == "SKILL_LINES_CHANGED" then ClearCaches(false) end
  if event == "GET_ITEM_INFO_RECEIVED" then ClearCaches(false) end
  UpdateSoon(event == "GET_ITEM_INFO_RECEIVED" and (event .. " " .. tostring(itemID)) or event)
end)

ns.OnSettingChanged(function(key)
  if key == "itemAdvisor" then UpdateSoon("setting") end
end)

-- The spec can change with talents or the build you pick.
function ns.RefreshItemMarks()
  UpdateSoon("spec")
end

-- Your own weights ------------------------------------------------------------------------
-- Changed one by one in the Items tab (SettingsPanel.lua) or all at once from a weight scale
-- as text, for the spec you have now. Kept as the differences from the spec's own weights
-- (PlayerWeights, above), so a weight you never touched follows guide.me's; the spec's again
-- when nothing differs. Every change counts at once: the tooltip, the frames at the vendor and
-- in the bags, the quest reward and the guide window's "Get:" line.

local MAX_WEIGHT = 999
local CHANGED = 0.0005 -- weights are kept with three decimals

local function RoundWeight(value)
  return math.floor(math.max(0, math.min(MAX_WEIGHT, value)) * 1000 + 0.5) / 1000
end

-- The ranged weapon your class uses: a wand (priests, mages, warlocks) or a bow, gun, crossbow
-- or thrown weapon.
local function RangedStat(class)
  for _, subclass in ipairs(WEAPONS[class] or {}) do
    if subclass == WAND then return "wandDps" end
  end
  return "rangedDps"
end

-- The stats you can weigh, in the Items tab's order: every one the score knows, less the
-- ranged weapon your class doesn't use.
function ns.ItemWeighableStats(class)
  local skip = RangedStat(class) == "wandDps" and "rangedDps" or "wandDps"
  local list = {}
  for _, stat in ipairs(ns.ITEM_STAT_ORDER) do
    if stat ~= skip then list[#list + 1] = stat end
  end
  return list
end

local function Changed()
  effective = {}
  ClearCaches(true)
  UpdateSoon("weights")
  if ns.NotifyGuideUpdate then ns.NotifyGuideUpdate() end
end

-- Keeps `weights` (stat -> weight) as yours for the spec you have now: only what differs from
-- the spec's.
local function Keep(spec, weights)
  local db = ns.db
  if not db then return false end
  local mine = {}
  for stat, value in pairs(weights) do
    value = RoundWeight(value)
    if math.abs(value - (spec.defaults[stat] or 0)) >= CHANGED then mine[stat] = value end
  end
  if type(db.itemWeights) ~= "table" then db.itemWeights = {} end
  local byClass = db.itemWeights[spec.class]
  if type(byClass) ~= "table" then
    byClass = {}
    db.itemWeights[spec.class] = byClass
  end
  byClass[spec.key] = next(mine) and mine or nil
  if next(byClass) == nil then db.itemWeights[spec.class] = nil end
  Changed()
  return true
end

-- One weight of the spec you have now (0 to 999).
function ns.SetItemWeight(stat, value)
  local spec = ns.ItemSpec()
  if not (spec and type(stat) == "string" and type(value) == "number") then return false end
  local weights = {}
  for name, weight in pairs(spec.weights) do weights[name] = weight end
  weights[stat] = value
  return Keep(spec, weights)
end

-- The spec's own weights again.
function ns.ResetItemWeights()
  local spec = ns.ItemSpec()
  if not spec then return false end
  return Keep(spec, spec.defaults)
end

-- Weight scales as text --------------------------------------------------------------------
-- The text players share stat weights in (L.ITEM_SCALE_EXAMPLE). Read and written here by the
-- format's names for the stats this score knows. It counts crit, hit and the like per 1%, as we do; the
-- melee and spell versions are one stat in Forever, so the larger weight of the two counts.
-- Weapon damage: Dps counts for every weapon, MeleeDps (or MainHandDps, OneHandDps,
-- TwoHandDps) on top of it for melee weapons and RangedDps for bows, guns, thrown weapons and
-- wands. A scale is a whole set of weights: what it leaves out counts 0. Any other name is
-- left out and named back.
local SCALE_STATS = {
  Strength = "str", Agility = "agi", Stamina = "sta", Intellect = "int", Spirit = "spi",
  Armor = "armor", Ap = "ap", Rap = "rap", FeralAp = "feral",
  SpellDamage = "spell", SpellPower = "spell", Healing = "heal",
  HolySpellDamage = "holy", FireSpellDamage = "fire", NatureSpellDamage = "nature",
  FrostSpellDamage = "frost", ShadowSpellDamage = "shadow", ArcaneSpellDamage = "arcane",
  Mp5 = "mp5", Hp5 = "hp5",
  CritRating = "crit", Crit = "crit", SpellCritRating = "crit", SpellCrit = "crit",
  HitRating = "hit", Hit = "hit", SpellHitRating = "hit", SpellHit = "hit",
  HasteRating = "haste", Haste = "haste", SpellHasteRating = "haste",
  ExpertiseRating = "expertise", Expertise = "expertise", SpellPenetration = "pierce",
  DefenseRating = "defense", Defense = "defense", DodgeRating = "dodge", Dodge = "dodge",
  ParryRating = "parry", Parry = "parry", BlockRating = "block", Block = "block", BlockValue = "blockValue",
}
local SCALE_MELEE_DPS = { MeleeDps = true, MainHandDps = true, OneHandDps = true, TwoHandDps = true }
local SCALE_ABOUT = { Class = true, Spec = true } -- who the scale is for, not a stat
local MAX_IGNORED = 8

-- How a scale is written: our stats in this order, by these names ("ranged": the class's).
local SCALE_EXPORT = {
  { "str", "Strength" }, { "agi", "Agility" }, { "sta", "Stamina" }, { "int", "Intellect" },
  { "spi", "Spirit" }, { "armor", "Armor" }, { "ap", "Ap" }, { "rap", "Rap" }, { "feral", "FeralAp" },
  { "spell", "SpellDamage" }, { "heal", "Healing" }, { "holy", "HolySpellDamage" },
  { "fire", "FireSpellDamage" }, { "nature", "NatureSpellDamage" }, { "frost", "FrostSpellDamage" },
  { "shadow", "ShadowSpellDamage" }, { "arcane", "ArcaneSpellDamage" }, { "mp5", "Mp5" }, { "hp5", "Hp5" },
  { "crit", "CritRating" }, { "hit", "HitRating" }, { "haste", "HasteRating" },
  { "expertise", "ExpertiseRating" }, { "pierce", "SpellPenetration" }, { "defense", "DefenseRating" },
  { "dodge", "DodgeRating" }, { "parry", "ParryRating" }, { "block", "BlockRating" },
  { "blockValue", "BlockValue" }, { "dps", "MeleeDps" }, { "ranged", "RangedDps" },
}

-- "Speed, IsCloth and 3 more".
local function IgnoredText(names)
  if #names == 0 then return nil end
  local text
  if #names <= MAX_IGNORED then
    text = table.concat(names, ", ")
  else
    text = L.ITEM_SCALE_MORE:format(table.concat(names, ", ", 1, MAX_IGNORED), #names - MAX_IGNORED)
  end
  return L.ITEM_SCALE_IGNORED:format(text)
end

-- Your weights for the spec you have now from a scale's text. Returns ok, the message, and a
-- line naming what was left out (nil when nothing).
function ns.ImportItemScale(text)
  local spec = ns.ItemSpec()
  local name, body = tostring(text or ""):match('%(%s*Pawn%s*:%s*v%d+%s*:%s*"([^"]*)"%s*:(.*)%)')
  if not (spec and body) then return false, L.ITEM_SCALE_BAD end

  local found, ignored, seen = {}, {}, {}
  local dps, melee, ranged
  for entry in (body .. ","):gmatch("([^,]*),") do
    local key, value = entry:match("^%s*([%w_]+)%s*=%s*(.-)%s*$")
    local number = value and tonumber(value)
    if key and SCALE_ABOUT[key] then
      -- (the class or spec the scale was made for)
    elseif key and number then
      number = math.max(0, number)
      if key == "Dps" then
        dps = number
      elseif SCALE_MELEE_DPS[key] then
        melee = math.max(melee or 0, number)
      elseif key == "RangedDps" then
        ranged = number
      elseif SCALE_STATS[key] then
        local stat = SCALE_STATS[key]
        found[stat] = math.max(found[stat] or 0, number)
      elseif not seen[key] then
        seen[key] = true
        ignored[#ignored + 1] = key
      end
    elseif entry:match("%S") then
      local label = key or entry:match("^%s*(.-)%s*$")
      if not seen[label] then
        seen[label] = true
        ignored[#ignored + 1] = label
      end
    end
  end
  if dps or melee then found.dps = (dps or 0) + (melee or 0) end
  if dps or ranged then found[RangedStat(spec.class)] = (dps or 0) + (ranged or 0) end

  local count = 0
  for _ in pairs(found) do count = count + 1 end
  if count == 0 then return false, L.ITEM_SCALE_NONE, IgnoredText(ignored) end
  local weights = {}
  for _, stat in ipairs(ns.ItemWeighableStats(spec.class)) do weights[stat] = found[stat] or 0 end
  Keep(spec, weights)
  return true, L.ITEM_SCALE_DONE:format(name, count), IgnoredText(ignored)
end

-- "0.35", "12": the format writes its numbers with a point in every language.
local function ScaleNumber(value)
  local text = ("%.3f"):format(value):gsub("0+$", ""):gsub("%.$", "")
  return text
end

-- The weights that count now for your spec, as a scale to copy ("" for an unknown class).
function ns.ExportItemScale()
  local spec = ns.ItemSpec()
  if not spec then return "" end
  local ranged = RangedStat(spec.class)
  local parts = {}
  for _, pair in ipairs(SCALE_EXPORT) do
    local stat = pair[1] == "ranged" and ranged or pair[1]
    local value = spec.weights[stat] or 0
    if value > 0 then parts[#parts + 1] = pair[2] .. "=" .. ScaleNumber(value) end
  end
  return ('( Pawn: v1: "guide.me %s": %s )'):format(spec.name, table.concat(parts, ", "))
end
