-- guide.me: talent builds for leveling, for every class and spec of WoW Forever.
-- Generated file: do not edit by hand.
-- Trees: the WoW Forever talent calculator (layout vkndmh, 2026-11-12).
--
-- trees[tab].talents[n]: tier and column as GetTalentInfo gives them (from 1), max rank, the talent it needs (req, with reqRank points),
-- node (the trait node of Forever's talent window, C_Traits), spell (the talent's spell, to check the node) and name.
-- builds[n].order: runs of { tab, talent, points }, in the order the points are spent.
-- madeOrder: the guide gave no point order, so guide.me made one (lowest tier first).

local _, ns = ...

ns.TALENT_POINTS = 51
ns.TALENT_HASH = "vkndmh"
ns.talentBuilds = {
  WARRIOR = {
    recommended = "arms",
    trees = {
      { name = "Arms", talents = {
        { tier = 1, column = 1, max = 3, node = 105958, spell = 12282, name = "Improved Heroic Strike" },
        { tier = 1, column = 2, max = 5, node = 105957, spell = 16462, name = "Deflection" },
        { tier = 1, column = 3, max = 3, node = 105956, spell = 12286, name = "Improved Rend" },
        { tier = 2, column = 1, max = 2, node = 105955, spell = 12285, name = "Improved Charge" },
        { tier = 2, column = 2, max = 3, node = 105954, spell = 12295, name = "Improved Tactical Mastery" },
        { tier = 2, column = 4, max = 2, node = 105952, spell = 12290, name = "Improved Overpower" },
        { tier = 3, column = 2, max = 1, req = 5, reqRank = 3, node = 105951, spell = 12296, name = "Anger Management" },
        { tier = 3, column = 3, max = 3, req = 3, reqRank = 3, node = 105950, spell = 12834, name = "Deep Wounds" },
        { tier = 4, column = 1, max = 1, node = 105949, spell = 1310222, name = "Spearing Strike" },
        { tier = 4, column = 2, max = 3, node = 105948, spell = 12163, name = "Two-Handed Weapon Specialization" },
        { tier = 4, column = 3, max = 2, req = 8, reqRank = 3, node = 105947, spell = 16493, name = "Impale" },
        { tier = 5, column = 1, max = 2, node = 110524, spell = 1289682, name = "Bloodthrill" },
        { tier = 5, column = 2, max = 1, node = 105945, spell = 12292, name = "Sweeping Strikes" },
        { tier = 5, column = 3, max = 5, node = 105944, spell = 1290261, name = "Weaponmaster" },
        { tier = 6, column = 1, max = 2, node = 110858, spell = 12862, name = "Improved Slam" },
        { tier = 6, column = 3, max = 3, node = 105942, spell = 12289, name = "Improved Hamstring" },
        { tier = 7, column = 2, max = 1, req = 13, reqRank = 1, node = 105941, spell = 12294, name = "Mortal Strike" },
      } },
      { name = "Fury", talents = {
        { tier = 1, column = 2, max = 5, node = 105938, spell = 12321, name = "Booming Voice" },
        { tier = 1, column = 3, max = 5, node = 105939, spell = 12320, name = "Cruelty" },
        { tier = 2, column = 2, max = 5, node = 110857, spell = 1323964, name = "Lingering Rage" },
        { tier = 2, column = 3, max = 5, node = 105937, spell = 12322, name = "Unbridled Wrath" },
        { tier = 3, column = 1, max = 3, node = 105953, spell = 1323963, name = "Furious Precision" },
        { tier = 3, column = 2, max = 1, node = 105935, spell = 12323, name = "Piercing Howl" },
        { tier = 3, column = 3, max = 3, node = 105934, spell = 16487, name = "Blood Craze" },
        { tier = 3, column = 4, max = 5, node = 105931, spell = 12317, name = "Enrage" },
        { tier = 4, column = 1, max = 5, node = 105933, spell = 23584, name = "Dual Wield Specialization" },
        { tier = 4, column = 2, max = 1, node = 113636, spell = 1329555, name = "Reckless Swings" },
        { tier = 4, column = 4, max = 2, node = 105932, spell = 20502, name = "Improved Execute" },
        { tier = 5, column = 1, max = 2, node = 105978, spell = 20500, name = "Improved Berserker Rage" },
        { tier = 5, column = 2, max = 1, node = 105927, spell = 12328, name = "Death Wish" },
        { tier = 5, column = 3, max = 2, req = 7, reqRank = 3, node = 113569, spell = 1323967, name = "Gore Drinker" },
        { tier = 5, column = 4, max = 2, node = 105926, spell = 20504, name = "Improved Intercept" },
        { tier = 6, column = 1, max = 2, node = 105977, spell = 1310315, name = "Improved Whirlwind" },
        { tier = 6, column = 3, max = 3, node = 105928, spell = 12319, name = "Flurry" },
        { tier = 7, column = 2, max = 1, req = 13, reqRank = 1, node = 105930, spell = 23881, name = "Bloodthirst" },
      } },
      { name = "Protection", talents = {
        { tier = 1, column = 1, max = 2, node = 105974, spell = 12301, name = "Improved Bloodrage" },
        { tier = 1, column = 2, max = 5, node = 105976, spell = 12298, name = "Shield Specialization" },
        { tier = 1, column = 3, max = 5, node = 113570, spell = 12962, name = "Iron Will" },
        { tier = 2, column = 1, max = 5, node = 105975, spell = 12297, name = "Anticipation" },
        { tier = 2, column = 3, max = 3, node = 105969, spell = 12797, name = "Improved Revenge" },
        { tier = 2, column = 4, max = 3, node = 105972, spell = 12287, name = "Improved Thunder Clap" },
        { tier = 3, column = 1, max = 1, node = 105970, spell = 12975, name = "Last Stand" },
        { tier = 3, column = 2, max = 2, req = 2, reqRank = 5, node = 105971, spell = 1310316, name = "Master of Defense" },
        { tier = 3, column = 3, max = 3, node = 105967, spell = 12313, name = "Improved Disarm" },
        { tier = 3, column = 4, max = 3, node = 110856, spell = 12792, name = "Defiance" },
        { tier = 4, column = 1, max = 3, node = 105968, spell = 12308, name = "Improved Sunder Armor" },
        { tier = 4, column = 2, max = 1, node = 105966, spell = 1310317, name = "Vanguard" },
        { tier = 4, column = 3, max = 2, node = 105963, spell = 12311, name = "Improved Shield Bash" },
        { tier = 5, column = 1, max = 2, node = 105964, spell = 12312, name = "Improved Shield Wall" },
        { tier = 5, column = 2, max = 1, node = 105965, spell = 12809, name = "Concussion Blow" },
        { tier = 5, column = 3, max = 3, node = 105961, spell = 29787, name = "Focused Rage" },
        { tier = 6, column = 3, max = 5, node = 105962, spell = 16538, name = "Bastion" },
        { tier = 7, column = 2, max = 1, req = 15, reqRank = 1, node = 105959, spell = 23922, name = "Shield Slam" },
      } },
    },
    builds = {
      {
        spec = "arms", tab = 1, role = "dps", split = "35/16/0",
        recommended = true,
        order = {
          { 1, 3, 3 }, -- Improved Rend
          { 1, 2, 2 }, -- Deflection
          { 1, 6, 2 }, -- Improved Overpower
          { 1, 5, 3 }, -- Improved Tactical Mastery
          { 1, 8, 3 }, -- Deep Wounds
          { 1, 7, 1 }, -- Anger Management
          { 1, 4, 1 }, -- Improved Charge
          { 1, 10, 3 }, -- Two-Handed Weapon Specialization
          { 1, 11, 2 }, -- Impale
          { 1, 12, 2 }, -- Bloodthrill
          { 1, 13, 1 }, -- Sweeping Strikes
          { 1, 14, 2 }, -- Weaponmaster
          { 1, 15, 1 }, -- Improved Slam
          { 1, 14, 3 }, -- Weaponmaster
          { 1, 15, 1 }, -- Improved Slam
          { 1, 17, 1 }, -- Mortal Strike
          { 2, 2, 5 }, -- Cruelty
          { 2, 3, 5 }, -- Lingering Rage
          { 2, 8, 3 }, -- Enrage
          { 2, 6, 1 }, -- Piercing Howl
          { 2, 8, 2 }, -- Enrage
          { 1, 4, 1 }, -- Improved Charge
          { 1, 2, 3 }, -- Deflection
        },
      },
      {
        spec = "fury", tab = 2, role = "dps", split = "11/40/0",
        order = {
          { 2, 2, 5 }, -- Cruelty
          { 2, 4, 5 }, -- Unbridled Wrath
          { 2, 8, 2 }, -- Enrage
          { 2, 7, 3 }, -- Blood Craze
          { 2, 10, 1 }, -- Reckless Swings
          { 2, 9, 4 }, -- Dual Wield Specialization
          { 2, 13, 1 }, -- Death Wish
          { 2, 14, 2 }, -- Gore Drinker
          { 2, 9, 1 }, -- Dual Wield Specialization
          { 2, 8, 1 }, -- Enrage
          { 2, 17, 3 }, -- Flurry
          { 2, 16, 2 }, -- Improved Whirlwind
          { 2, 18, 1 }, -- Bloodthirst
          { 2, 8, 2 }, -- Enrage
          { 2, 5, 3 }, -- Furious Precision
          { 1, 2, 5 }, -- Deflection
          { 2, 11, 2 }, -- Improved Execute
          { 2, 12, 2 }, -- Improved Berserker Rage
          { 1, 6, 2 }, -- Improved Overpower
          { 1, 5, 3 }, -- Improved Tactical Mastery
          { 1, 7, 1 }, -- Anger Management
        },
      },
      {
        spec = "protection", tab = 3, role = "tank", split = "0/19/32",
        order = {
          { 3, 2, 5 }, -- Shield Specialization
          { 3, 5, 3 }, -- Improved Revenge
          { 3, 6, 2 }, -- Improved Thunder Clap
          { 3, 8, 2 }, -- Master of Defense
          { 3, 6, 1 }, -- Improved Thunder Clap
          { 3, 7, 1 }, -- Last Stand
          { 3, 10, 1 }, -- Defiance
          { 3, 12, 1 }, -- Vanguard
          { 3, 10, 2 }, -- Defiance
          { 3, 1, 2 }, -- Improved Bloodrage
          { 3, 15, 1 }, -- Concussion Blow
          { 3, 16, 3 }, -- Focused Rage
          { 3, 14, 1 }, -- Improved Shield Wall
          { 3, 17, 5 }, -- Bastion
          { 3, 18, 1 }, -- Shield Slam
          { 3, 14, 1 }, -- Improved Shield Wall
          { 2, 2, 5 }, -- Cruelty
          { 2, 1, 5 }, -- Booming Voice
          { 2, 8, 5 }, -- Enrage
          { 2, 6, 1 }, -- Piercing Howl
          { 2, 7, 3 }, -- Blood Craze
        },
      },
      {
        spec = "protection", tab = 3, role = "tank", split = "28/5/18",
        order = {
          { 1, 2, 4 }, -- Deflection
          { 3, 2, 5 }, -- Shield Specialization
          { 3, 5, 3 }, -- Improved Revenge
          { 3, 6, 2 }, -- Improved Thunder Clap
          { 3, 8, 2 }, -- Master of Defense
          { 3, 10, 3 }, -- Defiance
          { 3, 12, 1 }, -- Vanguard
          { 3, 7, 1 }, -- Last Stand
          { 3, 6, 1 }, -- Improved Thunder Clap
          { 1, 2, 1 }, -- Deflection
          { 1, 3, 3 }, -- Improved Rend
          { 1, 1, 3 }, -- Improved Heroic Strike
          { 1, 8, 3 }, -- Deep Wounds
          { 1, 5, 3 }, -- Improved Tactical Mastery
          { 1, 7, 1 }, -- Anger Management
          { 1, 11, 2 }, -- Impale
          { 1, 13, 1 }, -- Sweeping Strikes
          { 1, 14, 5 }, -- Weaponmaster
          { 2, 2, 5 }, -- Cruelty
          { 1, 15, 2 }, -- Improved Slam
        },
      },
    },
  },
  PALADIN = {
    recommended = "retribution",
    trees = {
      { name = "Holy", talents = {
        { tier = 1, column = 2, max = 5, node = 105335, spell = 20205, name = "Spiritual Focus" },
        { tier = 1, column = 3, max = 5, node = 113630, spell = 20262, name = "Divine Strength" },
        { tier = 2, column = 1, max = 3, node = 105333, spell = 20237, name = "Healing Light" },
        { tier = 2, column = 2, max = 2, node = 110871, spell = 1310899, name = "Reverence" },
        { tier = 2, column = 3, max = 5, node = 105334, spell = 20224, name = "Improved Seals" },
        { tier = 2, column = 4, max = 2, node = 105327, spell = 429144, name = "Purifying Power" },
        { tier = 3, column = 1, max = 1, node = 105325, spell = 20216, name = "Divine Favor" },
        { tier = 3, column = 2, max = 5, req = 4, reqRank = 2, node = 105329, spell = 20210, name = "Illumination" },
        { tier = 3, column = 3, max = 2, node = 105704, spell = 1237268, name = "Holy Conduit" },
        { tier = 4, column = 1, max = 2, node = 105324, spell = 1310904, name = "Divine Precision" },
        { tier = 4, column = 2, max = 2, node = 110873, spell = 426065, name = "Infusion of Light" },
        { tier = 4, column = 3, max = 1, node = 105330, spell = 1328548, name = "Oath of Light" },
        { tier = 5, column = 1, max = 2, node = 110872, spell = 1310905, name = "Consecrated Ground" },
        { tier = 5, column = 2, max = 1, node = 105323, spell = 1311606, name = "Holy Shock" },
        { tier = 5, column = 3, max = 2, req = 14, reqRank = 1, node = 113631, spell = 1328550, name = "Boundless Light" },
        { tier = 6, column = 3, max = 5, node = 105321, spell = 5923, name = "Holy Power" },
        { tier = 7, column = 2, max = 1, req = 14, reqRank = 1, node = 105320, spell = 1310911, name = "Light's Vigil" },
      } },
      { name = "Protection", talents = {
        { tier = 1, column = 2, max = 5, node = 105332, spell = 20257, name = "Divine Intellect" },
        { tier = 1, column = 3, max = 5, node = 105626, spell = 20127, name = "Redoubt" },
        { tier = 2, column = 1, max = 3, node = 105638, spell = 20189, name = "Precision" },
        { tier = 2, column = 2, max = 2, node = 105637, spell = 20174, name = "Guardian's Favor" },
        { tier = 2, column = 4, max = 2, node = 105632, spell = 1224697, name = "Sacred Duty" },
        { tier = 3, column = 1, max = 1, node = 105625, spell = 1311015, name = "Templar's Bulwark" },
        { tier = 3, column = 2, max = 3, node = 105633, spell = 20487, name = "Improved Hammer of Justice" },
        { tier = 3, column = 3, max = 2, req = 2, reqRank = 5, node = 110874, spell = 20150, name = "Shield Specialization" },
        { tier = 3, column = 4, max = 5, node = 105630, spell = 20143, name = "Toughness" },
        { tier = 4, column = 1, max = 1, req = 6, reqRank = 1, node = 110878, spell = 1310994, name = "Swift Judgement" },
        { tier = 4, column = 2, max = 3, node = 105634, spell = 20468, name = "Improved Righteous Fury" },
        { tier = 4, column = 3, max = 5, node = 105636, spell = 20096, name = "Anticipation" },
        { tier = 5, column = 1, max = 2, node = 105639, spell = 1328546, name = "Stoicism" },
        { tier = 5, column = 2, max = 1, node = 105628, spell = 20925, name = "Holy Shield" },
        { tier = 5, column = 3, max = 5, node = 105627, spell = 20177, name = "Reckoning" },
        { tier = 6, column = 3, max = 3, node = 110879, spell = 1311034, name = "Iron Creed" },
        { tier = 7, column = 2, max = 1, req = 14, reqRank = 1, node = 110875, spell = 1328544, name = "Shieldsworn" },
      } },
      { name = "Retribution", talents = {
        { tier = 1, column = 2, max = 5, node = 105707, spell = 20060, name = "Deflection" },
        { tier = 1, column = 3, max = 5, node = 105706, spell = 20101, name = "Benediction" },
        { tier = 2, column = 1, max = 2, node = 105705, spell = 25956, name = "Improved Judgement" },
        { tier = 2, column = 2, max = 3, node = 105703, spell = 20117, name = "Conviction" },
        { tier = 2, column = 3, max = 3, node = 105701, spell = 1311074, name = "Sanctified Judgement" },
        { tier = 3, column = 1, max = 3, node = 105702, spell = 9452, name = "Vindication" },
        { tier = 3, column = 2, max = 2, node = 105331, spell = 9453, name = "Unyielding Faith" },
        { tier = 3, column = 3, max = 1, node = 105696, spell = 20375, name = "Seal of Command" },
        { tier = 3, column = 4, max = 2, node = 105699, spell = 26022, name = "Pursuit of Justice" },
        { tier = 4, column = 1, max = 2, node = 105698, spell = 9799, name = "Eye for an Eye" },
        { tier = 4, column = 2, max = 1, node = 105700, spell = 1311087, name = "Sacred Arbiter" },
        { tier = 4, column = 4, max = 3, node = 105697, spell = 20111, name = "Two-Handed Weapon Specialization" },
        { tier = 5, column = 1, max = 2, node = 113629, spell = 1328370, name = "Turn Evil" },
        { tier = 5, column = 2, max = 1, node = 105694, spell = 20066, name = "Repentance" },
        { tier = 5, column = 3, max = 3, req = 8, reqRank = 1, node = 105693, spell = 20049, name = "Vengeance" },
        { tier = 6, column = 3, max = 5, node = 110882, spell = 1311084, name = "Champion of the Light" },
        { tier = 7, column = 2, max = 1, req = 14, reqRank = 1, node = 105692, spell = 1310735, name = "Unsealed Wrath" },
      } },
    },
    builds = {
      {
        spec = "holy", tab = 1, role = "healer", split = "34/5/12",
        madeOrder = true,
        order = {
          { 1, 1, 5 }, -- Spiritual Focus
          { 1, 4, 2 }, -- Reverence
          { 3, 2, 5 }, -- Benediction
          { 3, 3, 2 }, -- Improved Judgement
          { 3, 4, 3 }, -- Conviction
          { 3, 9, 2 }, -- Pursuit of Justice
          { 1, 3, 3 }, -- Healing Light
          { 1, 8, 5 }, -- Illumination
          { 1, 7, 1 }, -- Divine Favor
          { 1, 11, 2 }, -- Infusion of Light
          { 1, 12, 1 }, -- Oath of Light
          { 1, 10, 1 }, -- Divine Precision
          { 1, 14, 1 }, -- Holy Shock
          { 1, 15, 2 }, -- Boundless Light
          { 1, 10, 1 }, -- Divine Precision
          { 1, 13, 1 }, -- Consecrated Ground
          { 1, 16, 5 }, -- Holy Power
          { 1, 17, 1 }, -- Light's Vigil
          { 1, 13, 1 }, -- Consecrated Ground
          { 1, 9, 2 }, -- Holy Conduit
          { 2, 1, 5 }, -- Divine Intellect
        },
      },
      {
        spec = "protection", tab = 2, role = "tank", split = "0/32/19",
        order = {
          { 3, 2, 5 }, -- Benediction
          { 3, 5, 3 }, -- Sanctified Judgement
          { 3, 4, 2 }, -- Conviction
          { 3, 9, 2 }, -- Pursuit of Justice
          { 2, 2, 5 }, -- Redoubt
          { 2, 3, 3 }, -- Precision
          { 2, 4, 2 }, -- Guardian's Favor
          { 2, 6, 1 }, -- Templar's Bulwark
          { 2, 8, 2 }, -- Shield Specialization
          { 2, 9, 2 }, -- Toughness
          { 2, 10, 1 }, -- Swift Judgement
          { 2, 11, 3 }, -- Improved Righteous Fury
          { 2, 9, 1 }, -- Toughness
          { 2, 14, 1 }, -- Holy Shield
          { 2, 15, 5 }, -- Reckoning
          { 2, 16, 3 }, -- Iron Creed
          { 2, 5, 1 }, -- Sacred Duty
          { 2, 17, 1 }, -- Shieldsworn
          { 3, 3, 2 }, -- Improved Judgement
          { 3, 6, 1 }, -- Vindication
          { 3, 11, 1 }, -- Sacred Arbiter
          { 3, 6, 2 }, -- Vindication
          { 3, 4, 1 }, -- Conviction
          { 2, 5, 1 }, -- Sacred Duty
        },
      },
      {
        spec = "retribution", tab = 3, role = "dps", split = "14/6/31",
        recommended = true,
        order = {
          { 3, 2, 5 }, -- Benediction
          { 3, 3, 2 }, -- Improved Judgement
          { 3, 5, 3 }, -- Sanctified Judgement
          { 3, 8, 1 }, -- Seal of Command
          { 3, 9, 2 }, -- Pursuit of Justice
          { 3, 4, 2 }, -- Conviction
          { 3, 11, 1 }, -- Sacred Arbiter
          { 3, 12, 3 }, -- Two-Handed Weapon Specialization
          { 3, 4, 1 }, -- Conviction
          { 3, 15, 3 }, -- Vengeance
          { 3, 14, 1 }, -- Repentance
          { 3, 7, 1 }, -- Unyielding Faith
          { 3, 16, 5 }, -- Champion of the Light
          { 3, 17, 1 }, -- Unsealed Wrath
          { 1, 2, 5 }, -- Divine Strength
          { 1, 5, 5 }, -- Improved Seals
          { 2, 1, 5 }, -- Divine Intellect
          { 2, 3, 1 }, -- Precision
          { 1, 9, 2 }, -- Holy Conduit
          { 1, 4, 2 }, -- Reverence
        },
      },
    },
  },
  HUNTER = {
    recommended = "beast-mastery",
    trees = {
      { name = "Beast Mastery", talents = {
        { tier = 1, column = 2, max = 5, node = 104960, spell = 19552, name = "Deadly Aspects" },
        { tier = 1, column = 3, max = 5, node = 104976, spell = 19583, name = "Endurance Training" },
        { tier = 2, column = 1, max = 2, node = 104975, spell = 1223755, name = "Focused Fire" },
        { tier = 2, column = 2, max = 3, node = 104974, spell = 19549, name = "Improved Aspect of the Monkey" },
        { tier = 2, column = 3, max = 2, node = 104972, spell = 24443, name = "Improved Revive Pet" },
        { tier = 3, column = 1, max = 2, node = 104973, spell = 19559, name = "Pathfinding" },
        { tier = 3, column = 2, max = 1, node = 104970, spell = 19596, name = "Bestial Swiftness" },
        { tier = 3, column = 3, max = 5, node = 104969, spell = 19616, name = "Unleashed Fury" },
        { tier = 4, column = 1, max = 2, node = 104968, spell = 19572, name = "Improved Mend Pet" },
        { tier = 4, column = 3, max = 5, node = 104967, spell = 19598, name = "Ferocity" },
        { tier = 4, column = 4, max = 1, node = 104966, spell = 1293241, name = "Summon Hawk" },
        { tier = 5, column = 1, max = 2, node = 104965, spell = 19578, name = "Spirit Bond" },
        { tier = 5, column = 2, max = 1, req = 7, reqRank = 1, node = 104964, spell = 19577, name = "Intimidation" },
        { tier = 5, column = 4, max = 2, node = 104963, spell = 19590, name = "Bestial Discipline" },
        { tier = 6, column = 3, max = 5, req = 10, reqRank = 5, node = 104962, spell = 19621, name = "Frenzy" },
        { tier = 7, column = 2, max = 1, req = 13, reqRank = 1, node = 104961, spell = 19574, name = "Bestial Wrath" },
      } },
      { name = "Marksmanship", talents = {
        { tier = 1, column = 1, max = 3, node = 105013, spell = 19498, name = "Hawk Eye" },
        { tier = 1, column = 2, max = 5, node = 105012, spell = 19407, name = "Improved Concussive Shot" },
        { tier = 1, column = 3, max = 5, node = 105011, spell = 19426, name = "Lethal Attacks" },
        { tier = 2, column = 1, max = 3, node = 110870, spell = 1310661, name = "Improved Stings" },
        { tier = 2, column = 2, max = 5, node = 105009, spell = 19416, name = "Efficiency" },
        { tier = 2, column = 3, max = 5, node = 105008, spell = 1223984, name = "Careful Aim" },
        { tier = 3, column = 1, max = 2, node = 105005, spell = 415405, name = "Rapid Killing" },
        { tier = 3, column = 2, max = 5, node = 105006, spell = 19454, name = "Improved Arcane Shot" },
        { tier = 3, column = 4, max = 1, node = 105007, spell = 415370, name = "Lone Wolf" },
        { tier = 4, column = 2, max = 1, node = 105004, spell = 1299346, name = "Trueshot Aura" },
        { tier = 4, column = 3, max = 5, req = 6, reqRank = 5, node = 105002, spell = 19485, name = "Mortal Shots" },
        { tier = 5, column = 1, max = 2, req = 7, reqRank = 2, node = 104999, spell = 1223987, name = "Rapid Recuperation" },
        { tier = 5, column = 3, max = 3, node = 105001, spell = 19461, name = "Barrage" },
        { tier = 5, column = 4, max = 1, node = 105000, spell = 19503, name = "Scatter Shot" },
        { tier = 6, column = 3, max = 5, node = 104998, spell = 19507, name = "Ranged Weapon Specialization" },
        { tier = 7, column = 2, max = 1, req = 10, reqRank = 1, node = 104997, spell = 1310687, name = "Sniper Shot" },
      } },
      { name = "Survival", talents = {
        { tier = 1, column = 2, max = 5, node = 104996, spell = 24293, name = "Improved Tracking" },
        { tier = 1, column = 3, max = 5, node = 104995, spell = 19295, name = "Deflection" },
        { tier = 2, column = 1, max = 5, node = 104994, spell = 19184, name = "Entrapment" },
        { tier = 2, column = 2, max = 2, node = 104993, spell = 19159, name = "Savage Strikes" },
        { tier = 2, column = 3, max = 5, node = 104992, spell = 19255, name = "Survivalist" },
        { tier = 2, column = 4, max = 3, node = 104990, spell = 19228, name = "Improved Wing Clip" },
        { tier = 3, column = 1, max = 2, node = 104991, spell = 19239, name = "Clever Traps" },
        { tier = 3, column = 2, max = 3, node = 104987, spell = 19290, name = "Surefooted" },
        { tier = 3, column = 3, max = 1, node = 104986, spell = 19263, name = "Deterrence" },
        { tier = 4, column = 1, max = 2, node = 104988, spell = 19376, name = "Survival Tactics" },
        { tier = 4, column = 2, max = 5, node = 110861, spell = 1310627, name = "Predator's Edge" },
        { tier = 4, column = 3, max = 1, req = 9, reqRank = 1, node = 104989, spell = 19306, name = "Counterattack" },
        { tier = 5, column = 1, max = 2, node = 104983, spell = 440529, name = "Resourcefulness" },
        { tier = 5, column = 2, max = 2, node = 104985, spell = 1310532, name = "Expose Prey" },
        { tier = 5, column = 3, max = 2, node = 110860, spell = 1310496, name = "Survivalist's Discipline" },
        { tier = 5, column = 4, max = 1, node = 104981, spell = 1317257, name = "Strider Kick" },
        { tier = 6, column = 3, max = 5, node = 110859, spell = 19168, name = "Lightning Reflexes" },
        { tier = 7, column = 2, max = 1, req = 14, reqRank = 2, node = 104984, spell = 1310533, name = "Lacerating Strikes" },
      } },
    },
    builds = {
      {
        spec = "beast-mastery", tab = 1, role = "dps", split = "31/16/4",
        recommended = true,
        order = {
          { 1, 1, 5 }, -- Deadly Aspects
          { 1, 3, 2 }, -- Focused Fire
          { 1, 2, 3 }, -- Endurance Training
          { 1, 7, 1 }, -- Bestial Swiftness
          { 1, 8, 4 }, -- Unleashed Fury
          { 1, 11, 1 }, -- Summon Hawk
          { 1, 8, 1 }, -- Unleashed Fury
          { 1, 10, 3 }, -- Ferocity
          { 1, 13, 1 }, -- Intimidation
          { 1, 14, 2 }, -- Bestial Discipline
          { 1, 10, 2 }, -- Ferocity
          { 1, 15, 5 }, -- Frenzy
          { 1, 16, 1 }, -- Bestial Wrath
          { 2, 3, 5 }, -- Lethal Attacks
          { 2, 6, 5 }, -- Careful Aim
          { 2, 4, 3 }, -- Improved Stings
          { 2, 7, 2 }, -- Rapid Killing
          { 2, 10, 1 }, -- Trueshot Aura
          { 3, 1, 4 }, -- Improved Tracking
        },
      },
      {
        spec = "marksmanship", tab = 2, role = "dps", split = "15/36/0",
        order = {
          { 2, 3, 5 }, -- Lethal Attacks
          { 2, 6, 5 }, -- Careful Aim
          { 2, 7, 2 }, -- Rapid Killing
          { 2, 5, 3 }, -- Efficiency
          { 2, 10, 1 }, -- Trueshot Aura
          { 2, 11, 4 }, -- Mortal Shots
          { 2, 12, 2 }, -- Rapid Recuperation
          { 2, 11, 1 }, -- Mortal Shots
          { 2, 5, 2 }, -- Efficiency
          { 2, 15, 5 }, -- Ranged Weapon Specialization
          { 1, 1, 5 }, -- Deadly Aspects
          { 1, 3, 2 }, -- Focused Fire
          { 1, 2, 3 }, -- Endurance Training
          { 1, 7, 1 }, -- Bestial Swiftness
          { 2, 14, 1 }, -- Scatter Shot
          { 1, 8, 4 }, -- Unleashed Fury
          { 2, 8, 5 }, -- Improved Arcane Shot
        },
      },
      {
        spec = "survival", tab = 3, role = "dps", split = "16/9/26",
        order = {
          { 3, 1, 5 }, -- Improved Tracking
          { 3, 4, 2 }, -- Savage Strikes
          { 3, 5, 3 }, -- Survivalist
          { 3, 9, 1 }, -- Deterrence
          { 3, 8, 3 }, -- Surefooted
          { 3, 7, 1 }, -- Clever Traps
          { 3, 12, 1 }, -- Counterattack
          { 3, 11, 4 }, -- Predator's Edge
          { 3, 16, 1 }, -- Strider Kick
          { 3, 13, 2 }, -- Resourcefulness
          { 3, 11, 1 }, -- Predator's Edge
          { 3, 14, 2 }, -- Expose Prey
          { 1, 1, 5 }, -- Deadly Aspects
          { 1, 3, 2 }, -- Focused Fire
          { 1, 2, 3 }, -- Endurance Training
          { 1, 7, 1 }, -- Bestial Swiftness
          { 1, 8, 4 }, -- Unleashed Fury
          { 1, 11, 1 }, -- Summon Hawk
          { 2, 3, 5 }, -- Lethal Attacks
          { 2, 6, 4 }, -- Careful Aim
        },
      },
    },
  },
  ROGUE = {
    recommended = "combat",
    trees = {
      { name = "Assassination", talents = {
        { tier = 1, column = 1, max = 3, node = 105742, spell = 13741, name = "Improved Gouge" },
        { tier = 1, column = 2, max = 2, node = 105723, spell = 14144, name = "Remorseless Attacks" },
        { tier = 1, column = 3, max = 5, node = 105722, spell = 14138, name = "Malice" },
        { tier = 2, column = 1, max = 3, node = 105721, spell = 14156, name = "Ruthlessness" },
        { tier = 2, column = 2, max = 2, node = 105717, spell = 14168, name = "Improved Expose Armor" },
        { tier = 2, column = 4, max = 3, node = 105739, spell = 14165, name = "Improved Slice and Dice" },
        { tier = 3, column = 1, max = 2, node = 105720, spell = 14983, name = "Vigor" },
        { tier = 3, column = 2, max = 1, node = 105718, spell = 1329256, name = "Blood Splatter" },
        { tier = 3, column = 3, max = 2, req = 3, reqRank = 5, node = 105716, spell = 14128, name = "Lethality" },
        { tier = 4, column = 1, max = 5, node = 105714, spell = 16513, name = "Vile Poisons" },
        { tier = 4, column = 2, max = 1, node = 105715, spell = 14177, name = "Cold Blood" },
        { tier = 4, column = 3, max = 5, node = 105713, spell = 14113, name = "Improved Poisons" },
        { tier = 5, column = 1, max = 5, node = 113633, spell = 14179, name = "Relentless Strikes" },
        { tier = 5, column = 2, max = 1, node = 105712, spell = 1329328, name = "Venom" },
        { tier = 5, column = 3, max = 2, node = 105711, spell = 14174, name = "Improved Kidney Shot" },
        { tier = 6, column = 3, max = 3, node = 105710, spell = 14186, name = "Seal Fate" },
        { tier = 7, column = 2, max = 1, req = 14, reqRank = 1, node = 105709, spell = 399956, name = "Mutilate" },
      } },
      { name = "Combat", talents = {
        { tier = 1, column = 1, max = 3, node = 105708, spell = 14162, name = "Coup de Grace" },
        { tier = 1, column = 2, max = 2, node = 105741, spell = 13732, name = "Efficient Strikes" },
        { tier = 1, column = 3, max = 5, node = 113398, spell = 13712, name = "Lightning Reflexes" },
        { tier = 2, column = 1, max = 3, node = 105719, spell = 1224716, name = "Puncturing Wounds" },
        { tier = 2, column = 2, max = 3, node = 105738, spell = 13713, name = "Deflection" },
        { tier = 2, column = 3, max = 3, node = 105737, spell = 13705, name = "Precision" },
        { tier = 2, column = 4, max = 2, node = 105732, spell = 13743, name = "Improved Sprint" },
        { tier = 3, column = 1, max = 2, node = 105736, spell = 13742, name = "Endurance" },
        { tier = 3, column = 2, max = 1, req = 5, reqRank = 3, node = 105735, spell = 14251, name = "Riposte" },
        { tier = 3, column = 4, max = 2, node = 105759, spell = 1329265, name = "Composure" },
        { tier = 4, column = 1, max = 2, node = 105733, spell = 13754, name = "Improved Kick" },
        { tier = 4, column = 2, max = 1, node = 108100, spell = 1310711, name = "Flawless Execution" },
        { tier = 4, column = 3, max = 2, req = 6, reqRank = 3, node = 105726, spell = 30919, name = "Weapon Expertise" },
        { tier = 4, column = 4, max = 3, node = 105730, spell = 18427, name = "Aggression" },
        { tier = 5, column = 1, max = 2, node = 113635, spell = 13715, name = "Dual Wield Specialization" },
        { tier = 5, column = 2, max = 1, node = 105728, spell = 13877, name = "Blade Flurry" },
        { tier = 5, column = 3, max = 5, node = 105727, spell = 13960, name = "Hack and Slash" },
        { tier = 6, column = 3, max = 5, node = 105740, spell = 1329284, name = "Flash of Steel" },
        { tier = 7, column = 2, max = 1, req = 16, reqRank = 1, node = 105724, spell = 13750, name = "Adrenaline Rush" },
      } },
      { name = "Subtlety", talents = {
        { tier = 1, column = 1, max = 3, node = 105751, spell = 13983, name = "Setup" },
        { tier = 1, column = 2, max = 3, node = 105761, spell = 13958, name = "Master of Deception" },
        { tier = 1, column = 3, max = 5, node = 105760, spell = 14057, name = "Opportunity" },
        { tier = 2, column = 1, max = 2, node = 105745, spell = 14082, name = "Dirty Deeds" },
        { tier = 2, column = 2, max = 3, node = 105756, spell = 13975, name = "Camouflage" },
        { tier = 2, column = 3, max = 3, node = 105749, spell = 14079, name = "Improved Ambush" },
        { tier = 2, column = 4, max = 2, node = 105757, spell = 1224782, name = "Dirty Tricks" },
        { tier = 3, column = 1, max = 3, node = 105755, spell = 13976, name = "Initiative" },
        { tier = 3, column = 2, max = 1, node = 105743, spell = 14183, name = "Premeditation" },
        { tier = 3, column = 3, max = 3, node = 105752, spell = 14171, name = "Serrated Blades" },
        { tier = 4, column = 1, max = 2, node = 105753, spell = 13981, name = "Elusiveness" },
        { tier = 4, column = 2, max = 1, node = 105754, spell = 14278, name = "Ghostly Strike" },
        { tier = 4, column = 4, max = 2, req = 7, reqRank = 2, node = 110867, spell = 1310728, name = "Quick Getaway" },
        { tier = 5, column = 1, max = 2, node = 105747, spell = 30894, name = "Heightened Senses" },
        { tier = 5, column = 2, max = 1, node = 105746, spell = 14185, name = "Preparation" },
        { tier = 5, column = 3, max = 1, req = 10, reqRank = 3, node = 105748, spell = 16511, name = "Hemorrhage" },
        { tier = 6, column = 3, max = 5, node = 105750, spell = 1329286, name = "Boot Knife" },
        { tier = 7, column = 2, max = 1, req = 15, reqRank = 1, node = 110866, spell = 1316709, name = "Death Mark" },
      } },
    },
    builds = {
      {
        spec = "assassination", tab = 1, role = "dps", split = "21/30/0",
        order = {
          { 2, 2, 2 }, -- Efficient Strikes
          { 1, 2, 2 }, -- Remorseless Attacks
          { 1, 3, 5 }, -- Malice
          { 1, 6, 3 }, -- Improved Slice and Dice
          { 1, 9, 2 }, -- Lethality
          { 1, 7, 2 }, -- Vigor
          { 1, 8, 1 }, -- Blood Splatter
          { 1, 11, 1 }, -- Cold Blood
          { 1, 12, 4 }, -- Improved Poisons
          { 1, 14, 1 }, -- Venom
          { 2, 1, 3 }, -- Coup de Grace
          { 2, 5, 3 }, -- Deflection
          { 2, 6, 2 }, -- Precision
          { 2, 9, 1 }, -- Riposte
          { 2, 10, 2 }, -- Composure
          { 2, 6, 1 }, -- Precision
          { 2, 8, 1 }, -- Endurance
          { 2, 13, 2 }, -- Weapon Expertise
          { 2, 14, 3 }, -- Aggression
          { 2, 16, 1 }, -- Blade Flurry
          { 2, 15, 2 }, -- Dual Wield Specialization
          { 2, 12, 1 }, -- Flawless Execution
          { 2, 17, 1 }, -- Hack and Slash
          { 2, 18, 5 }, -- Flash of Steel
        },
      },
      {
        spec = "combat", tab = 2, role = "dps", split = "16/35/0",
        recommended = true,
        order = {
          { 2, 2, 2 }, -- Efficient Strikes
          { 1, 2, 2 }, -- Remorseless Attacks
          { 2, 1, 3 }, -- Coup de Grace
          { 2, 6, 2 }, -- Precision
          { 2, 5, 3 }, -- Deflection
          { 2, 9, 1 }, -- Riposte
          { 2, 10, 2 }, -- Composure
          { 2, 6, 1 }, -- Precision
          { 2, 8, 1 }, -- Endurance
          { 2, 13, 2 }, -- Weapon Expertise
          { 2, 14, 3 }, -- Aggression
          { 2, 16, 1 }, -- Blade Flurry
          { 2, 15, 2 }, -- Dual Wield Specialization
          { 2, 12, 1 }, -- Flawless Execution
          { 2, 17, 1 }, -- Hack and Slash
          { 2, 18, 5 }, -- Flash of Steel
          { 2, 19, 1 }, -- Adrenaline Rush
          { 2, 17, 4 }, -- Hack and Slash
          { 1, 3, 3 }, -- Malice
          { 1, 6, 3 }, -- Improved Slice and Dice
          { 1, 3, 2 }, -- Malice
          { 1, 7, 2 }, -- Vigor
          { 1, 9, 2 }, -- Lethality
          { 1, 4, 1 }, -- Ruthlessness
          { 1, 11, 1 }, -- Cold Blood
        },
      },
      {
        spec = "subtlety", tab = 3, role = "dps", split = "2/27/22",
        order = {
          { 2, 2, 2 }, -- Efficient Strikes
          { 1, 2, 2 }, -- Remorseless Attacks
          { 3, 3, 5 }, -- Opportunity
          { 3, 6, 3 }, -- Improved Ambush
          { 3, 2, 1 }, -- Master of Deception
          { 3, 5, 1 }, -- Camouflage
          { 3, 10, 3 }, -- Serrated Blades
          { 3, 8, 2 }, -- Initiative
          { 3, 12, 1 }, -- Ghostly Strike
          { 3, 8, 1 }, -- Initiative
          { 3, 9, 1 }, -- Premeditation
          { 3, 5, 1 }, -- Camouflage
          { 3, 2, 1 }, -- Master of Deception
          { 3, 16, 1 }, -- Hemorrhage
          { 3, 15, 1 }, -- Preparation
          { 2, 1, 3 }, -- Coup de Grace
          { 2, 6, 2 }, -- Precision
          { 2, 5, 3 }, -- Deflection
          { 2, 9, 1 }, -- Riposte
          { 2, 10, 2 }, -- Composure
          { 2, 6, 1 }, -- Precision
          { 2, 8, 1 }, -- Endurance
          { 2, 13, 2 }, -- Weapon Expertise
          { 2, 12, 1 }, -- Flawless Execution
          { 2, 8, 1 }, -- Endurance
          { 2, 14, 1 }, -- Aggression
          { 2, 16, 1 }, -- Blade Flurry
          { 2, 15, 2 }, -- Dual Wield Specialization
          { 2, 17, 2 }, -- Hack and Slash
          { 2, 18, 2 }, -- Flash of Steel
        },
      },
    },
  },
  PRIEST = {
    recommended = "shadow",
    trees = {
      { name = "Discipline", talents = {
        { tier = 1, column = 1, max = 5, node = 110853, spell = 1309969, name = "Power in Light" },
        { tier = 1, column = 2, max = 2, node = 105850, spell = 14524, name = "Wand Specialization" },
        { tier = 1, column = 3, max = 5, node = 105849, spell = 1225132, name = "Twin Disciplines" },
        { tier = 2, column = 1, max = 3, node = 105848, spell = 14523, name = "Silent Resolve" },
        { tier = 2, column = 2, max = 3, node = 110852, spell = 1309957, name = "Holy Precision" },
        { tier = 2, column = 3, max = 5, node = 105837, spell = 18551, name = "Mental Strength" },
        { tier = 2, column = 4, max = 2, node = 105845, spell = 14531, name = "Martyrdom" },
        { tier = 3, column = 1, max = 3, node = 105842, spell = 14520, name = "Mental Agility" },
        { tier = 3, column = 2, max = 1, node = 105844, spell = 14751, name = "Inner Focus" },
        { tier = 3, column = 3, max = 3, node = 105846, spell = 14748, name = "Improved Power Word: Shield" },
        { tier = 3, column = 4, max = 3, node = 105843, spell = 14521, name = "Meditation" },
        { tier = 4, column = 1, max = 3, node = 105841, spell = 14747, name = "Improved Inner Fire" },
        { tier = 4, column = 2, max = 2, node = 105838, spell = 14750, name = "Improved Mana Burn" },
        { tier = 4, column = 3, max = 1, req = 10, reqRank = 3, node = 105839, spell = 402000, name = "Soul Warding" },
        { tier = 5, column = 2, max = 1, node = 105834, spell = 402174, name = "Penance" },
        { tier = 5, column = 3, max = 5, req = 14, reqRank = 1, node = 105835, spell = 425280, name = "Renewed Hope" },
        { tier = 6, column = 3, max = 3, node = 105840, spell = 431622, name = "Divine Aegis" },
        { tier = 7, column = 2, max = 1, req = 15, reqRank = 1, node = 105836, spell = 10060, name = "Power Infusion" },
      } },
      { name = "Holy", talents = {
        { tier = 1, column = 1, max = 3, node = 105867, spell = 14913, name = "Twilight Focus" },
        { tier = 1, column = 2, max = 3, node = 105866, spell = 14908, name = "Improved Renew" },
        { tier = 1, column = 3, max = 5, node = 110855, spell = 14889, name = "Holy Specialization" },
        { tier = 2, column = 2, max = 5, node = 105864, spell = 27900, name = "Spell Warding" },
        { tier = 2, column = 3, max = 5, node = 105863, spell = 18530, name = "Divine Fury" },
        { tier = 3, column = 1, max = 1, node = 105862, spell = 15237, name = "Holy Nova" },
        { tier = 3, column = 2, max = 3, node = 105861, spell = 27811, name = "Blessed Recovery" },
        { tier = 3, column = 4, max = 3, node = 105860, spell = 14892, name = "Inspiration" },
        { tier = 4, column = 1, max = 2, node = 105859, spell = 27789, name = "Holy Reach" },
        { tier = 4, column = 2, max = 3, node = 105858, spell = 14912, name = "Improved Healing" },
        { tier = 4, column = 3, max = 2, req = 5, reqRank = 5, node = 105857, spell = 14909, name = "Searing Light" },
        { tier = 4, column = 4, max = 1, node = 105856, spell = 1328569, name = "Holy Binding" },
        { tier = 5, column = 1, max = 2, node = 105855, spell = 1317006, name = "Litany of Light" },
        { tier = 5, column = 2, max = 1, node = 105854, spell = 20711, name = "Spirit of Redemption" },
        { tier = 5, column = 3, max = 5, node = 105853, spell = 14901, name = "Spiritual Guidance" },
        { tier = 6, column = 3, max = 3, node = 105852, spell = 14898, name = "Spiritual Healing" },
        { tier = 7, column = 2, max = 1, req = 14, reqRank = 1, node = 105851, spell = 401859, name = "Prayer of Mending" },
      } },
      { name = "Shadow Magic", talents = {
        { tier = 1, column = 1, max = 5, node = 110851, spell = 15260, name = "Shadow Focus" },
        { tier = 1, column = 2, max = 5, node = 105832, spell = 15326, name = "Blackout" },
        { tier = 1, column = 3, max = 5, node = 105833, spell = 15270, name = "Spirit Tap" },
        { tier = 2, column = 1, max = 5, node = 105831, spell = 15273, name = "Improved Mind Blast" },
        { tier = 2, column = 3, max = 2, node = 105830, spell = 15275, name = "Improved Shadow Word: Pain" },
        { tier = 2, column = 4, max = 2, node = 105829, spell = 17322, name = "Shadow Reach" },
        { tier = 3, column = 2, max = 2, req = 2, reqRank = 5, node = 105828, spell = 15392, name = "Improved Psychic Scream" },
        { tier = 3, column = 3, max = 1, node = 105826, spell = 15407, name = "Mind Flay" },
        { tier = 3, column = 4, max = 2, req = 8, reqRank = 1, node = 105825, spell = 1225139, name = "Improved Mind Flay" },
        { tier = 4, column = 1, max = 5, node = 105823, spell = 1326159, name = "Dark Inspiration" },
        { tier = 4, column = 2, max = 1, node = 105820, spell = 15286, name = "Vampiric Embrace" },
        { tier = 4, column = 3, max = 3, node = 105821, spell = 15257, name = "Shadow Weaving" },
        { tier = 5, column = 1, max = 1, node = 105824, spell = 15487, name = "Silence" },
        { tier = 5, column = 3, max = 2, node = 105819, spell = 1309950, name = "Devouring Contagion" },
        { tier = 6, column = 1, max = 2, node = 110854, spell = 1310076, name = "Early Demise" },
        { tier = 6, column = 3, max = 5, node = 105818, spell = 15259, name = "Darkness" },
        { tier = 7, column = 2, max = 1, req = 11, reqRank = 1, node = 105817, spell = 15473, name = "Shadowform" },
      } },
    },
    builds = {
      {
        spec = "discipline", tab = 1, role = "healer", split = "28/18/5",
        order = {
          { 1, 2, 2 }, -- Wand Specialization
          { 1, 1, 3 }, -- Power in Light
          { 1, 5, 1 }, -- Holy Precision
          { 1, 6, 4 }, -- Mental Strength
          { 1, 11, 3 }, -- Meditation
          { 1, 9, 1 }, -- Inner Focus
          { 1, 10, 1 }, -- Improved Power Word: Shield
          { 1, 12, 3 }, -- Improved Inner Fire
          { 1, 10, 2 }, -- Improved Power Word: Shield
          { 1, 15, 1 }, -- Penance
          { 1, 14, 1 }, -- Soul Warding
          { 2, 1, 3 }, -- Twilight Focus
          { 2, 3, 2 }, -- Holy Specialization
          { 2, 5, 5 }, -- Divine Fury
          { 2, 6, 1 }, -- Holy Nova
          { 3, 3, 5 }, -- Spirit Tap
          { 1, 8, 3 }, -- Mental Agility
          { 1, 1, 2 }, -- Power in Light
          { 2, 3, 3 }, -- Holy Specialization
          { 2, 7, 1 }, -- Blessed Recovery
          { 2, 11, 2 }, -- Searing Light
          { 1, 6, 1 }, -- Mental Strength
          { 2, 9, 1 }, -- Holy Reach
        },
      },
      {
        spec = "holy", tab = 2, role = "healer", split = "16/35/0",
        madeOrder = true,
        order = {
          { 2, 2, 3 }, -- Improved Renew
          { 2, 3, 5 }, -- Holy Specialization
          { 2, 5, 5 }, -- Divine Fury
          { 2, 6, 1 }, -- Holy Nova
          { 2, 8, 1 }, -- Inspiration
          { 2, 12, 1 }, -- Holy Binding
          { 2, 8, 2 }, -- Inspiration
          { 2, 9, 2 }, -- Holy Reach
          { 2, 10, 3 }, -- Improved Healing
          { 2, 13, 2 }, -- Litany of Light
          { 2, 14, 1 }, -- Spirit of Redemption
          { 2, 15, 5 }, -- Spiritual Guidance
          { 2, 16, 3 }, -- Spiritual Healing
          { 2, 17, 1 }, -- Prayer of Mending
          { 1, 2, 2 }, -- Wand Specialization
          { 1, 3, 5 }, -- Twin Disciplines
          { 1, 6, 5 }, -- Mental Strength
          { 1, 9, 1 }, -- Inner Focus
          { 1, 11, 3 }, -- Meditation
        },
      },
      {
        spec = "shadow", tab = 3, role = "dps", split = "16/3/32",
        recommended = true,
        order = {
          { 1, 2, 2 }, -- Wand Specialization
          { 3, 3, 5 }, -- Spirit Tap
          { 3, 5, 2 }, -- Improved Shadow Word: Pain
          { 3, 6, 2 }, -- Shadow Reach
          { 3, 1, 1 }, -- Shadow Focus
          { 3, 8, 1 }, -- Mind Flay
          { 3, 9, 2 }, -- Improved Mind Flay
          { 3, 1, 2 }, -- Shadow Focus
          { 3, 12, 3 }, -- Shadow Weaving
          { 3, 11, 1 }, -- Vampiric Embrace
          { 3, 4, 1 }, -- Improved Mind Blast
          { 3, 14, 2 }, -- Devouring Contagion
          { 3, 4, 3 }, -- Improved Mind Blast
          { 3, 16, 5 }, -- Darkness
          { 3, 17, 1 }, -- Shadowform
          { 1, 3, 3 }, -- Twin Disciplines
          { 1, 4, 3 }, -- Silent Resolve
          { 1, 6, 2 }, -- Mental Strength
          { 1, 11, 3 }, -- Meditation
          { 2, 1, 3 }, -- Twilight Focus
          { 3, 13, 1 }, -- Silence
          { 1, 6, 3 }, -- Mental Strength
        },
      },
    },
  },
  SHAMAN = {
    recommended = "enhancement",
    trees = {
      { name = "Elemental Combat", talents = {
        { tier = 1, column = 2, max = 5, node = 104773, spell = 16039, name = "Convection" },
        { tier = 1, column = 3, max = 5, node = 104772, spell = 16035, name = "Concussion" },
        { tier = 2, column = 1, max = 3, node = 104769, spell = 30160, name = "Elemental Devastation" },
        { tier = 2, column = 2, max = 5, node = 104767, spell = 16040, name = "Reverberation" },
        { tier = 2, column = 3, max = 3, node = 104771, spell = 16578, name = "Elemental Alacrity" },
        { tier = 2, column = 4, max = 3, node = 104770, spell = 16038, name = "Call of Flame" },
        { tier = 3, column = 1, max = 1, node = 104768, spell = 16164, name = "Elemental Focus" },
        { tier = 3, column = 2, max = 3, node = 104765, spell = 28996, name = "Elemental Warding" },
        { tier = 4, column = 1, max = 2, node = 104764, spell = 16086, name = "Trial by Fire" },
        { tier = 4, column = 2, max = 3, node = 104763, spell = 29062, name = "Eye of the Storm" },
        { tier = 4, column = 4, max = 1, node = 104762, spell = 1222988, name = "Earthbound" },
        { tier = 5, column = 1, max = 2, node = 104761, spell = 28999, name = "Elemental Reach" },
        { tier = 5, column = 2, max = 1, node = 104760, spell = 16120, name = "Call of Thunder" },
        { tier = 5, column = 3, max = 3, req = 5, reqRank = 3, node = 104759, spell = 408438, name = "Lightning Overload" },
        { tier = 6, column = 3, max = 5, req = 14, reqRank = 3, node = 104766, spell = 16089, name = "Elemental Fury" },
        { tier = 7, column = 2, max = 1, req = 13, reqRank = 1, node = 104758, spell = 16166, name = "Lightning Mastery" },
      } },
      { name = "Enhancement", talents = {
        { tier = 1, column = 1, max = 2, node = 104757, spell = 16043, name = "Earth's Grasp" },
        { tier = 1, column = 2, max = 5, node = 104753, spell = 16255, name = "Thundering Strikes" },
        { tier = 1, column = 3, max = 5, node = 104756, spell = 17485, name = "Ancestral Knowledge" },
        { tier = 2, column = 1, max = 2, node = 104754, spell = 16258, name = "Guardian Totems" },
        { tier = 2, column = 2, max = 3, node = 104755, spell = 415140, name = "Mental Dexterity" },
        { tier = 2, column = 3, max = 3, node = 104751, spell = 16261, name = "Improved Lightning Shield" },
        { tier = 3, column = 1, max = 3, node = 104750, spell = 16266, name = "Elemental Weapons" },
        { tier = 3, column = 3, max = 1, node = 104749, spell = 1223030, name = "Shamanistic Focus" },
        { tier = 3, column = 4, max = 3, node = 104748, spell = 16254, name = "Anticipation" },
        { tier = 4, column = 1, max = 5, node = 104746, spell = 16252, name = "Toughness" },
        { tier = 4, column = 2, max = 5, req = 5, reqRank = 3, node = 104747, spell = 16256, name = "Flurry" },
        { tier = 4, column = 3, max = 1, node = 104743, spell = 17364, name = "Stormstrike" },
        { tier = 4, column = 4, max = 2, node = 104752, spell = 16262, name = "Improved Ghost Wolf" },
        { tier = 5, column = 1, max = 1, node = 104745, spell = 16268, name = "Spirit Weapons" },
        { tier = 5, column = 2, max = 2, node = 104744, spell = 30812, name = "Mental Quickness" },
        { tier = 5, column = 3, max = 2, req = 12, reqRank = 1, node = 104742, spell = 1223031, name = "Improved Stormstrike" },
        { tier = 6, column = 3, max = 5, node = 104741, spell = 408498, name = "Maelstrom Weapon" },
        { tier = 7, column = 2, max = 1, req = 15, reqRank = 2, node = 104740, spell = 425336, name = "Rage of the Farseer" },
      } },
      { name = "Restoration", talents = {
        { tier = 1, column = 2, max = 5, node = 104739, spell = 16182, name = "Improved Healing Wave" },
        { tier = 1, column = 3, max = 5, node = 104729, spell = 16179, name = "Tidal Focus" },
        { tier = 2, column = 1, max = 3, node = 104734, spell = 1223033, name = "Mindfulness" },
        { tier = 2, column = 2, max = 3, node = 104736, spell = 29187, name = "Natural Grace" },
        { tier = 2, column = 3, max = 5, node = 104735, spell = 16173, name = "Totemic Focus" },
        { tier = 2, column = 4, max = 2, node = 104737, spell = 16184, name = "Improved Reincarnation" },
        { tier = 3, column = 1, max = 3, node = 104731, spell = 16176, name = "Ancestral Healing" },
        { tier = 3, column = 2, max = 3, node = 104733, spell = 16181, name = "Healing Focus" },
        { tier = 3, column = 3, max = 1, node = 104732, spell = 408510, name = "Water Shield" },
        { tier = 4, column = 1, max = 5, node = 104738, spell = 16194, name = "Tidal Mastery" },
        { tier = 4, column = 2, max = 5, node = 104730, spell = 16187, name = "Restorative Totems" },
        { tier = 4, column = 3, max = 1, node = 104728, spell = 16190, name = "Mana Tide Totem" },
        { tier = 5, column = 2, max = 3, node = 104727, spell = 29206, name = "Healing Way" },
        { tier = 5, column = 3, max = 1, node = 104726, spell = 16188, name = "Nature's Swiftness" },
        { tier = 6, column = 3, max = 5, node = 104725, spell = 16178, name = "Purification" },
        { tier = 7, column = 2, max = 1, req = 13, reqRank = 3, node = 104724, spell = 408521, name = "Riptide" },
      } },
    },
    builds = {
      {
        spec = "elemental", tab = 1, role = "dps", split = "33/7/11",
        variant = "True Elemental",
        order = {
          { 3, 2, 5 }, -- Tidal Focus
          { 3, 3, 3 }, -- Mindfulness
          { 3, 5, 2 }, -- Totemic Focus
          { 3, 9, 1 }, -- Water Shield
          { 1, 2, 5 }, -- Concussion
          { 1, 5, 3 }, -- Elemental Alacrity
          { 1, 6, 2 }, -- Call of Flame
          { 1, 7, 1 }, -- Elemental Focus
          { 1, 6, 1 }, -- Call of Flame
          { 1, 1, 3 }, -- Convection
          { 1, 10, 3 }, -- Eye of the Storm
          { 1, 11, 1 }, -- Earthbound
          { 1, 9, 1 }, -- Trial by Fire
          { 1, 13, 1 }, -- Call of Thunder
          { 1, 14, 3 }, -- Lightning Overload
          { 1, 1, 1 }, -- Convection
          { 1, 15, 5 }, -- Elemental Fury
          { 1, 16, 1 }, -- Lightning Mastery
          { 1, 9, 1 }, -- Trial by Fire
          { 1, 1, 1 }, -- Convection
          { 2, 2, 5 }, -- Thundering Strikes
          { 2, 3, 2 }, -- Ancestral Knowledge
        },
      },
      {
        spec = "elemental", tab = 1, role = "dps", split = "18/25/8",
        variant = "Spellhance 31-60",
        order = {
          { 2, 2, 5 }, -- Thundering Strikes
          { 2, 5, 3 }, -- Mental Dexterity
          { 2, 6, 2 }, -- Improved Lightning Shield
          { 2, 8, 1 }, -- Shamanistic Focus
          { 2, 7, 3 }, -- Elemental Weapons
          { 2, 6, 1 }, -- Improved Lightning Shield
          { 2, 13, 2 }, -- Improved Ghost Wolf
          { 2, 12, 1 }, -- Stormstrike
          { 2, 11, 2 }, -- Flurry
          { 2, 16, 2 }, -- Improved Stormstrike
          { 2, 15, 2 }, -- Mental Quickness
          { 2, 14, 1 }, -- Spirit Weapons
          { 3, 2, 5 }, -- Tidal Focus
          { 3, 3, 3 }, -- Mindfulness
          { 1, 2, 5 }, -- Concussion
          { 1, 6, 3 }, -- Call of Flame
          { 1, 3, 2 }, -- Elemental Devastation
          { 1, 7, 1 }, -- Elemental Focus
          { 1, 3, 1 }, -- Elemental Devastation
          { 1, 1, 3 }, -- Convection
          { 1, 9, 2 }, -- Trial by Fire
          { 1, 11, 1 }, -- Earthbound
        },
      },
      {
        spec = "enhancement", tab = 2, role = "dps", split = "18/25/8",
        recommended = true,
        order = {
          { 2, 2, 5 }, -- Thundering Strikes
          { 2, 5, 3 }, -- Mental Dexterity
          { 2, 3, 2 }, -- Ancestral Knowledge
          { 2, 8, 1 }, -- Shamanistic Focus
          { 2, 7, 3 }, -- Elemental Weapons
          { 2, 9, 1 }, -- Anticipation
          { 2, 13, 1 }, -- Improved Ghost Wolf
          { 2, 12, 1 }, -- Stormstrike
          { 2, 13, 1 }, -- Improved Ghost Wolf
          { 2, 11, 2 }, -- Flurry
          { 2, 16, 2 }, -- Improved Stormstrike
          { 2, 15, 2 }, -- Mental Quickness
          { 2, 14, 1 }, -- Spirit Weapons
          { 3, 2, 5 }, -- Tidal Focus
          { 3, 3, 3 }, -- Mindfulness
          { 1, 2, 5 }, -- Concussion
          { 1, 6, 3 }, -- Call of Flame
          { 1, 3, 2 }, -- Elemental Devastation
          { 1, 7, 1 }, -- Elemental Focus
          { 1, 3, 1 }, -- Elemental Devastation
          { 1, 4, 3 }, -- Reverberation
          { 1, 9, 2 }, -- Trial by Fire
          { 1, 11, 1 }, -- Earthbound
        },
      },
      {
        spec = "restoration", tab = 3, role = "healer", split = "0/17/34",
        order = {
          { 3, 2, 5 }, -- Tidal Focus
          { 3, 3, 3 }, -- Mindfulness
          { 3, 6, 2 }, -- Improved Reincarnation
          { 3, 9, 1 }, -- Water Shield
          { 3, 8, 3 }, -- Healing Focus
          { 3, 1, 1 }, -- Improved Healing Wave
          { 3, 12, 1 }, -- Mana Tide Totem
          { 3, 10, 4 }, -- Tidal Mastery
          { 3, 14, 1 }, -- Nature's Swiftness
          { 3, 13, 3 }, -- Healing Way
          { 3, 10, 1 }, -- Tidal Mastery
          { 3, 15, 5 }, -- Purification
          { 3, 16, 1 }, -- Riptide
          { 2, 2, 5 }, -- Thundering Strikes
          { 2, 5, 3 }, -- Mental Dexterity
          { 2, 3, 2 }, -- Ancestral Knowledge
          { 2, 8, 1 }, -- Shamanistic Focus
          { 2, 3, 3 }, -- Ancestral Knowledge
          { 2, 7, 1 }, -- Elemental Weapons
          { 2, 13, 2 }, -- Improved Ghost Wolf
          { 3, 7, 3 }, -- Ancestral Healing
        },
      },
    },
  },
  MAGE = {
    recommended = "frost",
    trees = {
      { name = "Arcane", talents = {
        { tier = 1, column = 1, max = 2, node = 105815, spell = 6057, name = "Wand Specialization" },
        { tier = 1, column = 2, max = 5, node = 105813, spell = 11237, name = "Improved Channeling" },
        { tier = 1, column = 3, max = 3, node = 105802, spell = 28574, name = "Arcane Resilience" },
        { tier = 2, column = 1, max = 2, node = 105812, spell = 11210, name = "Arcane Subtlety" },
        { tier = 2, column = 2, max = 2, node = 105811, spell = 29441, name = "Magic Absorption" },
        { tier = 2, column = 3, max = 5, node = 105810, spell = 11213, name = "Arcane Concentration" },
        { tier = 2, column = 4, max = 2, node = 105809, spell = 400588, name = "Missile Barrage" },
        { tier = 3, column = 1, max = 2, node = 105808, spell = 11247, name = "Arcane Geometry" },
        { tier = 3, column = 2, max = 3, node = 105807, spell = 11242, name = "Arcane Impact" },
        { tier = 3, column = 4, max = 1, node = 105806, spell = 400574, name = "Arcane Blast" },
        { tier = 4, column = 1, max = 2, node = 105805, spell = 11252, name = "Arcane Shielding" },
        { tier = 4, column = 2, max = 2, node = 105804, spell = 11255, name = "Improved Counterspell" },
        { tier = 4, column = 3, max = 3, req = 6, reqRank = 5, node = 105803, spell = 18462, name = "Arcane Meditation" },
        { tier = 4, column = 4, max = 1, req = 10, reqRank = 1, node = 113627, spell = 1326079, name = "Arcane Wrath" },
        { tier = 5, column = 2, max = 1, node = 105801, spell = 12043, name = "Presence of Mind" },
        { tier = 5, column = 3, max = 5, node = 105800, spell = 11232, name = "Arcane Mind" },
        { tier = 6, column = 3, max = 3, node = 105799, spell = 15058, name = "Arcane Instability" },
        { tier = 7, column = 2, max = 1, req = 15, reqRank = 1, node = 105798, spell = 12042, name = "Arcane Power" },
      } },
      { name = "Fire", talents = {
        { tier = 1, column = 2, max = 5, node = 105796, spell = 18459, name = "Incineration" },
        { tier = 1, column = 3, max = 5, node = 105795, spell = 11069, name = "Accelerant" },
        { tier = 2, column = 1, max = 5, node = 105794, spell = 11119, name = "Ignite" },
        { tier = 2, column = 2, max = 2, node = 105793, spell = 11100, name = "Flame Throwing" },
        { tier = 2, column = 3, max = 3, node = 105792, spell = 11103, name = "Impact" },
        { tier = 3, column = 1, max = 3, node = 105789, spell = 11083, name = "Burning Soul" },
        { tier = 3, column = 2, max = 3, node = 105791, spell = 11108, name = "Improved Flamestrike" },
        { tier = 3, column = 3, max = 1, node = 105790, spell = 11366, name = "Pyroblast" },
        { tier = 3, column = 4, max = 2, node = 105797, spell = 11078, name = "Improved Fire Blast" },
        { tier = 4, column = 1, max = 3, node = 105788, spell = 11095, name = "Improved Scorch" },
        { tier = 4, column = 2, max = 2, node = 105787, spell = 11094, name = "Improved Fire Ward" },
        { tier = 4, column = 3, max = 1, req = 8, reqRank = 1, node = 105786, spell = 400624, name = "Heating Up" },
        { tier = 4, column = 4, max = 3, node = 105785, spell = 29074, name = "Master of Elements" },
        { tier = 5, column = 2, max = 3, node = 105784, spell = 11115, name = "Critical Mass" },
        { tier = 5, column = 3, max = 1, node = 105783, spell = 11113, name = "Blast Wave" },
        { tier = 6, column = 3, max = 3, node = 105782, spell = 11124, name = "Fire Power" },
        { tier = 7, column = 2, max = 1, req = 14, reqRank = 3, node = 105781, spell = 11129, name = "Combustion" },
      } },
      { name = "Frost", talents = {
        { tier = 1, column = 1, max = 2, node = 105780, spell = 11189, name = "Frost Warding" },
        { tier = 1, column = 2, max = 5, node = 105779, spell = 11070, name = "Improved Frostbolt" },
        { tier = 1, column = 3, max = 3, node = 105778, spell = 29438, name = "Precision" },
        { tier = 2, column = 1, max = 5, node = 105777, spell = 11207, name = "Ice Shards" },
        { tier = 2, column = 2, max = 3, node = 105774, spell = 11071, name = "Frostbite" },
        { tier = 2, column = 3, max = 2, node = 105775, spell = 11165, name = "Improved Frost Nova" },
        { tier = 2, column = 4, max = 3, node = 105776, spell = 11175, name = "Permafrost" },
        { tier = 3, column = 1, max = 3, node = 105772, spell = 11160, name = "Frost Channeling" },
        { tier = 3, column = 2, max = 3, node = 105771, spell = 11185, name = "Improved Blizzard" },
        { tier = 3, column = 3, max = 1, node = 105767, spell = 1312002, name = "Ice Lance" },
        { tier = 4, column = 1, max = 2, node = 105770, spell = 16757, name = "Arctic Reach" },
        { tier = 4, column = 2, max = 1, node = 105769, spell = 11958, name = "Ice Block" },
        { tier = 4, column = 4, max = 3, node = 105768, spell = 11170, name = "Shatter" },
        { tier = 5, column = 1, max = 3, node = 105765, spell = 11190, name = "Improved Cone of Cold" },
        { tier = 5, column = 2, max = 1, node = 105766, spell = 12472, name = "Cold Snap" },
        { tier = 5, column = 3, max = 2, req = 10, reqRank = 1, node = 105764, spell = 400647, name = "Fingers of Frost" },
        { tier = 6, column = 3, max = 5, node = 105763, spell = 11180, name = "Winter's Chill" },
        { tier = 7, column = 2, max = 1, req = 15, reqRank = 1, node = 105762, spell = 11426, name = "Ice Barrier" },
      } },
    },
    builds = {
      {
        spec = "arcane", tab = 1, role = "dps", split = "36/12/3",
        order = {
          { 1, 1, 2 }, -- Wand Specialization
          { 3, 3, 1 }, -- Precision
          { 1, 2, 3 }, -- Improved Channeling
          { 1, 7, 2 }, -- Missile Barrage
          { 1, 4, 2 }, -- Arcane Subtlety
          { 1, 2, 1 }, -- Improved Channeling
          { 1, 10, 1 }, -- Arcane Blast
          { 1, 2, 1 }, -- Improved Channeling
          { 1, 6, 3 }, -- Arcane Concentration
          { 1, 14, 1 }, -- Arcane Wrath
          { 1, 6, 2 }, -- Arcane Concentration
          { 1, 13, 3 }, -- Arcane Meditation
          { 3, 3, 1 }, -- Precision
          { 1, 16, 5 }, -- Arcane Mind
          { 1, 15, 1 }, -- Presence of Mind
          { 1, 9, 3 }, -- Arcane Impact
          { 1, 17, 3 }, -- Arcane Instability
          { 2, 2, 5 }, -- Accelerant
          { 2, 1, 5 }, -- Incineration
          { 1, 18, 1 }, -- Arcane Power
          { 3, 3, 1 }, -- Precision
          { 1, 8, 2 }, -- Arcane Geometry
          { 2, 9, 2 }, -- Improved Fire Blast
        },
      },
      {
        spec = "fire", tab = 2, role = "dps", split = "18/31/2",
        order = {
          { 2, 2, 5 }, -- Accelerant
          { 3, 3, 1 }, -- Precision
          { 2, 1, 5 }, -- Incineration
          { 2, 8, 1 }, -- Pyroblast
          { 2, 9, 2 }, -- Improved Fire Blast
          { 2, 3, 2 }, -- Ignite
          { 2, 12, 1 }, -- Heating Up
          { 2, 3, 3 }, -- Ignite
          { 1, 2, 5 }, -- Improved Channeling
          { 1, 7, 2 }, -- Missile Barrage
          { 1, 4, 2 }, -- Arcane Subtlety
          { 2, 4, 2 }, -- Flame Throwing
          { 2, 14, 3 }, -- Critical Mass
          { 2, 6, 1 }, -- Burning Soul
          { 2, 16, 3 }, -- Fire Power
          { 2, 6, 2 }, -- Burning Soul
          { 2, 17, 1 }, -- Combustion
          { 3, 3, 1 }, -- Precision
          { 1, 6, 5 }, -- Arcane Concentration
          { 1, 10, 1 }, -- Arcane Blast
          { 1, 13, 3 }, -- Arcane Meditation
        },
      },
      {
        spec = "frost", tab = 3, role = "dps", split = "7/0/44",
        recommended = true,
        order = {
          { 1, 1, 2 }, -- Wand Specialization
          { 3, 2, 5 }, -- Improved Frostbolt
          { 3, 5, 3 }, -- Frostbite
          { 3, 3, 2 }, -- Precision
          { 3, 10, 1 }, -- Ice Lance
          { 3, 9, 1 }, -- Improved Blizzard
          { 3, 4, 3 }, -- Ice Shards
          { 3, 13, 3 }, -- Shatter
          { 3, 4, 2 }, -- Ice Shards
          { 3, 16, 2 }, -- Fingers of Frost
          { 3, 15, 1 }, -- Cold Snap
          { 3, 14, 2 }, -- Improved Cone of Cold
          { 3, 17, 5 }, -- Winter's Chill
          { 3, 18, 1 }, -- Ice Barrier
          { 3, 12, 1 }, -- Ice Block
          { 3, 14, 1 }, -- Improved Cone of Cold
          { 3, 3, 1 }, -- Precision
          { 3, 9, 2 }, -- Improved Blizzard
          { 3, 8, 3 }, -- Frost Channeling
          { 3, 7, 3 }, -- Permafrost
          { 3, 11, 2 }, -- Arctic Reach
          { 1, 3, 3 }, -- Arcane Resilience
          { 1, 4, 2 }, -- Arcane Subtlety
        },
      },
    },
  },
  WARLOCK = {
    recommended = "affliction",
    trees = {
      { name = "Affliction", talents = {
        { tier = 1, column = 1, max = 2, node = 105921, spell = 18182, name = "Improved Life Tap" },
        { tier = 1, column = 2, max = 5, node = 105925, spell = 18174, name = "Suppression" },
        { tier = 1, column = 3, max = 5, node = 105924, spell = 17810, name = "Improved Corruption" },
        { tier = 2, column = 1, max = 2, node = 105923, spell = 18218, name = "Grim Reach" },
        { tier = 2, column = 2, max = 2, node = 105922, spell = 437032, name = "Soul Harvest" },
        { tier = 2, column = 3, max = 3, node = 105920, spell = 403511, name = "Improved Drains" },
        { tier = 3, column = 1, max = 2, node = 105919, spell = 18827, name = "Improved Bane of Agony" },
        { tier = 3, column = 2, max = 3, node = 105918, spell = 17783, name = "Fel Concentration" },
        { tier = 3, column = 3, max = 1, node = 105916, spell = 18288, name = "Amplify Curse" },
        { tier = 3, column = 4, max = 3, node = 105917, spell = 427712, name = "Pandemic" },
        { tier = 4, column = 1, max = 5, node = 110876, spell = 1310949, name = "Malevolence" },
        { tier = 4, column = 2, max = 2, node = 105914, spell = 18094, name = "Nightfall" },
        { tier = 4, column = 3, max = 1, req = 9, reqRank = 1, node = 105913, spell = 18223, name = "Curse of Exhaustion" },
        { tier = 5, column = 2, max = 1, node = 105912, spell = 18265, name = "Siphon Life" },
        { tier = 5, column = 3, max = 3, node = 105911, spell = 17804, name = "Soul Siphon" },
        { tier = 6, column = 3, max = 5, node = 105910, spell = 18271, name = "Shadow Mastery" },
        { tier = 7, column = 2, max = 1, req = 14, reqRank = 1, node = 105909, spell = 1316697, name = "Wrack" },
      } },
      { name = "Demonology", talents = {
        { tier = 1, column = 1, max = 2, node = 105905, spell = 18703, name = "Improved Health Funnel" },
        { tier = 1, column = 2, max = 3, node = 105908, spell = 18694, name = "Improved Imp" },
        { tier = 1, column = 3, max = 5, node = 105907, spell = 18697, name = "Demonic Embrace" },
        { tier = 1, column = 4, max = 5, node = 105906, spell = 18769, name = "Unholy Power" },
        { tier = 2, column = 1, max = 2, node = 105902, spell = 1235316, name = "Demonic Aegis" },
        { tier = 2, column = 2, max = 3, node = 105904, spell = 18705, name = "Improved Voidwalker" },
        { tier = 2, column = 3, max = 3, node = 105903, spell = 18731, name = "Fel Vitality" },
        { tier = 2, column = 4, max = 2, node = 105899, spell = 1225214, name = "Demonic Energies" },
        { tier = 3, column = 1, max = 3, node = 105901, spell = 18754, name = "Improved Sayaad" },
        { tier = 3, column = 2, max = 1, node = 105900, spell = 18788, name = "Demonic Sacrifice" },
        { tier = 3, column = 3, max = 2, node = 105898, spell = 18709, name = "Master Summoner" },
        { tier = 4, column = 1, max = 2, node = 105897, spell = 440870, name = "Decimation" },
        { tier = 4, column = 3, max = 1, req = 11, reqRank = 2, node = 105895, spell = 18708, name = "Fel Domination" },
        { tier = 4, column = 4, max = 3, node = 105896, spell = 1293695, name = "Demonic Brand" },
        { tier = 5, column = 1, max = 3, node = 105894, spell = 1225217, name = "Improved Felhunter" },
        { tier = 5, column = 2, max = 1, req = 10, reqRank = 1, node = 105892, spell = 19028, name = "Soul Link" },
        { tier = 5, column = 3, max = 3, node = 105893, spell = 412732, name = "Demonic Knowledge" },
        { tier = 6, column = 3, max = 5, node = 105891, spell = 23785, name = "Master Demonologist" },
        { tier = 7, column = 2, max = 1, req = 16, reqRank = 1, node = 105890, spell = 425464, name = "Demonic Pact" },
      } },
      { name = "Destruction", talents = {
        { tier = 1, column = 1, max = 2, node = 105881, spell = 17917, name = "Destructive Reach" },
        { tier = 1, column = 2, max = 5, node = 105889, spell = 17793, name = "Improved Shadow Bolt" },
        { tier = 1, column = 3, max = 5, node = 105888, spell = 17788, name = "Bane" },
        { tier = 2, column = 1, max = 5, node = 105885, spell = 1225220, name = "Molten Skin" },
        { tier = 2, column = 2, max = 3, node = 105887, spell = 17778, name = "Cataclysm" },
        { tier = 2, column = 3, max = 5, node = 105886, spell = 18119, name = "Aftermath" },
        { tier = 3, column = 2, max = 5, node = 105883, spell = 17959, name = "Ruin" },
        { tier = 3, column = 3, max = 1, node = 105884, spell = 17877, name = "Shadowburn" },
        { tier = 4, column = 1, max = 3, node = 105882, spell = 18135, name = "Intensity" },
        { tier = 4, column = 2, max = 3, node = 105879, spell = 17927, name = "Agonizing Flames" },
        { tier = 4, column = 3, max = 1, node = 105880, spell = 1293817, name = "Conflagrate" },
        { tier = 5, column = 1, max = 2, req = 9, reqRank = 3, node = 105878, spell = 18073, name = "Pyroclasm" },
        { tier = 5, column = 2, max = 1, node = 105876, spell = 1225228, name = "Bane of Havoc" },
        { tier = 5, column = 3, max = 3, req = 11, reqRank = 1, node = 105877, spell = 412751, name = "Fire and Brimstone" },
        { tier = 6, column = 3, max = 5, node = 105875, spell = 426316, name = "Shadow and Flame" },
        { tier = 7, column = 2, max = 1, req = 13, reqRank = 1, node = 105874, spell = 412758, name = "Incinerate" },
      } },
    },
    builds = {
      {
        spec = "affliction", tab = 1, role = "dps", split = "41/7/3",
        recommended = true,
        order = {
          { 1, 3, 5 }, -- Improved Corruption
          { 1, 2, 3 }, -- Suppression
          { 2, 4, 5 }, -- Unholy Power
          { 2, 8, 2 }, -- Demonic Energies
          { 1, 6, 3 }, -- Improved Drains
          { 1, 9, 1 }, -- Amplify Curse
          { 1, 7, 2 }, -- Improved Bane of Agony
          { 1, 2, 2 }, -- Suppression
          { 1, 10, 3 }, -- Pandemic
          { 1, 1, 1 }, -- Improved Life Tap
          { 1, 14, 1 }, -- Siphon Life
          { 1, 15, 3 }, -- Soul Siphon
          { 1, 1, 1 }, -- Improved Life Tap
          { 1, 16, 5 }, -- Shadow Mastery
          { 1, 17, 1 }, -- Wrack
          { 1, 11, 5 }, -- Malevolence
          { 1, 8, 3 }, -- Fel Concentration
          { 1, 12, 2 }, -- Nightfall
          { 3, 2, 3 }, -- Improved Shadow Bolt
        },
      },
      {
        spec = "demonology", tab = 2, role = "dps", split = "20/31/0",
        order = {
          { 2, 4, 5 }, -- Unholy Power
          { 2, 8, 2 }, -- Demonic Energies
          { 2, 7, 3 }, -- Fel Vitality
          { 2, 11, 2 }, -- Master Summoner
          { 2, 9, 3 }, -- Improved Sayaad
          { 2, 14, 3 }, -- Demonic Brand
          { 2, 10, 1 }, -- Demonic Sacrifice
          { 2, 13, 1 }, -- Fel Domination
          { 2, 16, 1 }, -- Soul Link
          { 2, 17, 3 }, -- Demonic Knowledge
          { 2, 3, 1 }, -- Demonic Embrace
          { 2, 18, 5 }, -- Master Demonologist
          { 2, 19, 1 }, -- Demonic Pact
          { 1, 3, 5 }, -- Improved Corruption
          { 1, 1, 2 }, -- Improved Life Tap
          { 1, 2, 5 }, -- Suppression
          { 1, 6, 3 }, -- Improved Drains
          { 1, 10, 3 }, -- Pandemic
          { 1, 9, 1 }, -- Amplify Curse
          { 1, 11, 1 }, -- Malevolence
        },
      },
      {
        spec = "destruction", tab = 3, role = "dps", split = "23/5/23",
        variant = "Solo Build",
        order = {
          { 3, 3, 5 }, -- Bane
          { 3, 6, 5 }, -- Aftermath
          { 3, 8, 1 }, -- Shadowburn
          { 3, 5, 3 }, -- Cataclysm
          { 3, 4, 1 }, -- Molten Skin
          { 3, 11, 1 }, -- Conflagrate
          { 3, 10, 3 }, -- Agonizing Flames
          { 3, 4, 1 }, -- Molten Skin
          { 3, 14, 3 }, -- Fire and Brimstone
          { 2, 4, 5 }, -- Unholy Power
          { 1, 2, 5 }, -- Suppression
          { 1, 1, 2 }, -- Improved Life Tap
          { 1, 6, 3 }, -- Improved Drains
          { 1, 9, 1 }, -- Amplify Curse
          { 1, 10, 3 }, -- Pandemic
          { 1, 7, 2 }, -- Improved Bane of Agony
          { 1, 11, 5 }, -- Malevolence
          { 1, 15, 2 }, -- Soul Siphon
        },
      },
      {
        spec = "destruction", tab = 3, role = "dps", split = "17/3/31",
        variant = "Dungeon Build",
        order = {
          { 3, 3, 5 }, -- Bane
          { 3, 6, 5 }, -- Aftermath
          { 3, 8, 1 }, -- Shadowburn
          { 3, 5, 3 }, -- Cataclysm
          { 3, 7, 1 }, -- Ruin
          { 3, 11, 1 }, -- Conflagrate
          { 3, 10, 3 }, -- Agonizing Flames
          { 3, 7, 1 }, -- Ruin
          { 3, 13, 1 }, -- Bane of Havoc
          { 3, 14, 3 }, -- Fire and Brimstone
          { 3, 7, 1 }, -- Ruin
          { 3, 15, 5 }, -- Shadow and Flame
          { 3, 16, 1 }, -- Incinerate
          { 2, 2, 3 }, -- Improved Imp
          { 1, 2, 5 }, -- Suppression
          { 1, 3, 5 }, -- Improved Corruption
          { 1, 9, 1 }, -- Amplify Curse
          { 1, 10, 3 }, -- Pandemic
          { 1, 1, 2 }, -- Improved Life Tap
          { 1, 11, 1 }, -- Malevolence
        },
      },
    },
  },
  DRUID = {
    recommended = "feral",
    trees = {
      { name = "Balance", talents = {
        { tier = 1, column = 2, max = 5, node = 104923, spell = 16814, name = "Improved Wrath" },
        { tier = 1, column = 3, max = 5, node = 104924, spell = 1223081, name = "Genesis" },
        { tier = 2, column = 1, max = 3, node = 104925, spell = 16845, name = "Moonglow" },
        { tier = 2, column = 2, max = 2, node = 104931, spell = 16821, name = "Improved Moonfire" },
        { tier = 2, column = 3, max = 2, node = 104927, spell = 1223082, name = "Nature's Majesty" },
        { tier = 2, column = 4, max = 2, node = 104929, spell = 16819, name = "Nature's Reach" },
        { tier = 3, column = 1, max = 3, node = 104926, spell = 16918, name = "Improved Entangling Roots" },
        { tier = 3, column = 3, max = 1, req = 5, reqRank = 2, node = 104928, spell = 1223083, name = "Nature's Splendor" },
        { tier = 4, column = 1, max = 1, node = 104930, spell = 5570, name = "Insect Swarm" },
        { tier = 4, column = 2, max = 5, req = 4, reqRank = 2, node = 104932, spell = 16909, name = "Vengeance" },
        { tier = 4, column = 3, max = 5, node = 104933, spell = 16850, name = "Improved Starfire" },
        { tier = 5, column = 1, max = 2, node = 110844, spell = 17245, name = "Overgrowth" },
        { tier = 5, column = 2, max = 1, node = 104934, spell = 16880, name = "Nature's Grace" },
        { tier = 5, column = 3, max = 3, node = 104935, spell = 408248, name = "Eclipse" },
        { tier = 6, column = 2, max = 5, node = 104936, spell = 16896, name = "Moonfury" },
        { tier = 7, column = 2, max = 1, node = 104937, spell = 24858, name = "Moonkin Form" },
      } },
      { name = "Feral Combat", talents = {
        { tier = 1, column = 2, max = 5, node = 104938, spell = 16934, name = "Ferocity" },
        { tier = 1, column = 3, max = 5, node = 104939, spell = 17056, name = "Furor" },
        { tier = 2, column = 1, max = 2, node = 104943, spell = 17002, name = "Feral Swiftness" },
        { tier = 2, column = 2, max = 3, node = 104940, spell = 16947, name = "Feral Instinct" },
        { tier = 2, column = 3, max = 2, node = 104941, spell = 16940, name = "Brutal Impact" },
        { tier = 2, column = 4, max = 3, node = 104942, spell = 16929, name = "Thick Hide" },
        { tier = 3, column = 1, max = 3, node = 104945, spell = 16966, name = "Shredding Attacks" },
        { tier = 3, column = 2, max = 2, node = 104948, spell = 16998, name = "Savage Fury" },
        { tier = 3, column = 3, max = 1, node = 104944, spell = 1238122, name = "Feral Charge" },
        { tier = 3, column = 4, max = 2, node = 104946, spell = 16942, name = "Sharpened Claws" },
        { tier = 4, column = 1, max = 3, node = 104952, spell = 16972, name = "Predatory Strikes" },
        { tier = 4, column = 2, max = 1, req = 8, reqRank = 2, node = 104949, spell = 1328617, name = "Lacerate" },
        { tier = 4, column = 3, max = 1, node = 104951, spell = 1328613, name = "Predatory Discipline" },
        { tier = 4, column = 4, max = 2, req = 10, reqRank = 2, node = 104947, spell = 16958, name = "Blood Frenzy" },
        { tier = 5, column = 2, max = 1, node = 104955, spell = 17007, name = "Leader of the Pack" },
        { tier = 5, column = 4, max = 2, node = 104950, spell = 1223242, name = "Natural Instinct" },
        { tier = 6, column = 1, max = 5, req = 11, reqRank = 3, node = 104953, spell = 1223246, name = "Rend and Tear" },
        { tier = 6, column = 4, max = 5, node = 104954, spell = 417051, name = "Natural Reaction" },
        { tier = 7, column = 2, max = 1, req = 15, reqRank = 1, node = 104956, spell = 407995, name = "Primal Bite" },
        { tier = 7, column = 3, max = 1, req = 13, reqRank = 1, node = 113563, spell = 1322605, name = "Shifting Power" },
      } },
      { name = "Restoration", talents = {
        { tier = 1, column = 2, max = 5, node = 104957, spell = 17063, name = "Nature's Focus" },
        { tier = 1, column = 3, max = 5, node = 104958, spell = 17003, name = "Heart of the Wild" },
        { tier = 2, column = 1, max = 5, node = 104922, spell = 17069, name = "Naturalist" },
        { tier = 2, column = 2, max = 3, node = 104920, spell = 17106, name = "Reflection" },
        { tier = 2, column = 3, max = 3, node = 104919, spell = 16833, name = "Natural Shapeshifter" },
        { tier = 3, column = 2, max = 3, node = 104917, spell = 17118, name = "Subtlety" },
        { tier = 3, column = 3, max = 5, node = 104916, spell = 17104, name = "Gift of Nature" },
        { tier = 3, column = 4, max = 1, node = 104918, spell = 1328621, name = "Bloom" },
        { tier = 4, column = 2, max = 5, node = 104915, spell = 24968, name = "Tranquil Spirit" },
        { tier = 4, column = 3, max = 3, node = 104914, spell = 17111, name = "Improved Rejuvenation" },
        { tier = 4, column = 4, max = 1, node = 104912, spell = 18562, name = "Swiftmend" },
        { tier = 5, column = 1, max = 1, req = 3, reqRank = 5, node = 104921, spell = 17116, name = "Nature's Swiftness" },
        { tier = 5, column = 2, max = 3, node = 104911, spell = 1309631, name = "Living Spirit" },
        { tier = 5, column = 4, max = 2, node = 104909, spell = 17123, name = "Improved Tranquility" },
        { tier = 6, column = 3, max = 5, req = 10, reqRank = 3, node = 104913, spell = 17074, name = "Improved Regrowth" },
        { tier = 7, column = 2, max = 1, req = 13, reqRank = 3, node = 104910, spell = 408120, name = "Wild Growth" },
      } },
    },
    builds = {
      {
        spec = "balance", tab = 1, role = "dps", split = "38/0/13",
        variant = "Mixed Single Target & Cleave",
        order = {
          { 1, 1, 5 }, -- Improved Wrath
          { 1, 3, 3 }, -- Moonglow
          { 1, 5, 2 }, -- Nature's Majesty
          { 1, 6, 2 }, -- Nature's Reach
          { 1, 4, 2 }, -- Improved Moonfire
          { 1, 8, 1 }, -- Nature's Splendor
          { 1, 9, 1 }, -- Insect Swarm
          { 1, 11, 4 }, -- Improved Starfire
          { 1, 14, 3 }, -- Eclipse
          { 1, 11, 1 }, -- Improved Starfire
          { 1, 13, 1 }, -- Nature's Grace
          { 1, 15, 5 }, -- Moonfury
          { 1, 16, 1 }, -- Moonkin Form
          { 3, 1, 5 }, -- Nature's Focus
          { 3, 4, 3 }, -- Reflection
          { 3, 3, 5 }, -- Naturalist
          { 1, 2, 2 }, -- Genesis
          { 1, 10, 5 }, -- Vengeance
        },
      },
      {
        spec = "balance", tab = 1, role = "dps", split = "38/0/13",
        variant = "Risk-Averse Single Target",
        order = {
          { 1, 1, 5 }, -- Improved Wrath
          { 1, 3, 3 }, -- Moonglow
          { 1, 5, 2 }, -- Nature's Majesty
          { 1, 6, 2 }, -- Nature's Reach
          { 1, 4, 2 }, -- Improved Moonfire
          { 1, 8, 1 }, -- Nature's Splendor
          { 1, 9, 1 }, -- Insect Swarm
          { 1, 11, 4 }, -- Improved Starfire
          { 1, 14, 3 }, -- Eclipse
          { 1, 11, 1 }, -- Improved Starfire
          { 1, 13, 1 }, -- Nature's Grace
          { 1, 12, 2 }, -- Overgrowth
          { 1, 15, 5 }, -- Moonfury
          { 1, 16, 1 }, -- Moonkin Form
          { 3, 1, 5 }, -- Nature's Focus
          { 3, 4, 3 }, -- Reflection
          { 3, 3, 5 }, -- Naturalist
          { 1, 2, 2 }, -- Genesis
          { 1, 10, 3 }, -- Vengeance
        },
      },
      {
        spec = "balance", tab = 1, role = "dps", split = "38/0/13",
        variant = "Reflection First, Delayed Moonkin Form",
        order = {
          { 1, 1, 5 }, -- Improved Wrath
          { 3, 1, 5 }, -- Nature's Focus
          { 3, 4, 3 }, -- Reflection
          { 3, 3, 5 }, -- Naturalist
          { 1, 3, 3 }, -- Moonglow
          { 1, 6, 2 }, -- Nature's Reach
          { 1, 5, 2 }, -- Nature's Majesty
          { 1, 8, 1 }, -- Nature's Splendor
          { 1, 4, 2 }, -- Improved Moonfire
          { 1, 9, 1 }, -- Insect Swarm
          { 1, 11, 5 }, -- Improved Starfire
          { 1, 14, 3 }, -- Eclipse
          { 1, 13, 1 }, -- Nature's Grace
          { 1, 15, 5 }, -- Moonfury
          { 1, 16, 1 }, -- Moonkin Form
          { 1, 10, 5 }, -- Vengeance
          { 1, 2, 2 }, -- Genesis
        },
      },
      {
        spec = "balance", tab = 1, role = "dps", split = "38/0/13",
        variant = "Multi-dot Cleave Focus",
        order = {
          { 1, 2, 5 }, -- Genesis
          { 1, 3, 3 }, -- Moonglow
          { 1, 4, 2 }, -- Improved Moonfire
          { 1, 5, 2 }, -- Nature's Majesty
          { 1, 8, 1 }, -- Nature's Splendor
          { 1, 6, 2 }, -- Nature's Reach
          { 1, 9, 1 }, -- Insect Swarm
          { 1, 1, 5 }, -- Improved Wrath
          { 1, 13, 1 }, -- Nature's Grace
          { 1, 14, 3 }, -- Eclipse
          { 1, 15, 5 }, -- Moonfury
          { 1, 16, 1 }, -- Moonkin Form
          { 3, 1, 5 }, -- Nature's Focus
          { 3, 4, 3 }, -- Reflection
          { 3, 3, 5 }, -- Naturalist
          { 1, 10, 5 }, -- Vengeance
          { 1, 11, 2 }, -- Improved Starfire
        },
      },
      {
        spec = "feral", tab = 2, role = "dps", split = "9/32/10",
        recommended = true,
        order = {
          { 2, 1, 5 }, -- Ferocity
          { 2, 2, 3 }, -- Furor
          { 2, 3, 2 }, -- Feral Swiftness
          { 2, 9, 1 }, -- Feral Charge
          { 2, 8, 2 }, -- Savage Fury
          { 2, 10, 2 }, -- Sharpened Claws
          { 2, 13, 1 }, -- Predatory Discipline
          { 2, 14, 2 }, -- Blood Frenzy
          { 2, 12, 1 }, -- Lacerate
          { 2, 11, 1 }, -- Predatory Strikes
          { 2, 15, 1 }, -- Leader of the Pack
          { 2, 16, 2 }, -- Natural Instinct
          { 2, 11, 2 }, -- Predatory Strikes
          { 2, 17, 5 }, -- Rend and Tear
          { 2, 19, 1 }, -- Primal Bite
          { 2, 20, 1 }, -- Shifting Power
          { 3, 2, 5 }, -- Heart of the Wild
          { 3, 3, 5 }, -- Naturalist
          { 1, 2, 5 }, -- Genesis
          { 1, 6, 2 }, -- Nature's Reach
          { 1, 5, 2 }, -- Nature's Majesty
        },
      },
      {
        spec = "feral", tab = 2, role = "tank", split = "0/34/17",
        order = {
          { 2, 1, 5 }, -- Ferocity
          { 2, 2, 3 }, -- Furor
          { 2, 3, 2 }, -- Feral Swiftness
          { 2, 9, 1 }, -- Feral Charge
          { 2, 8, 2 }, -- Savage Fury
          { 2, 10, 2 }, -- Sharpened Claws
          { 2, 12, 1 }, -- Lacerate
          { 2, 13, 1 }, -- Predatory Discipline
          { 2, 11, 3 }, -- Predatory Strikes
          { 2, 15, 1 }, -- Leader of the Pack
          { 2, 16, 2 }, -- Natural Instinct
          { 2, 14, 1 }, -- Blood Frenzy
          { 2, 2, 1 }, -- Furor
          { 2, 17, 4 }, -- Rend and Tear
          { 2, 2, 1 }, -- Furor
          { 2, 19, 1 }, -- Primal Bite
          { 2, 20, 1 }, -- Shifting Power
          { 3, 2, 5 }, -- Heart of the Wild
          { 3, 3, 5 }, -- Naturalist
          { 3, 5, 3 }, -- Natural Shapeshifter
          { 3, 4, 3 }, -- Reflection
          { 3, 11, 1 }, -- Swiftmend
          { 2, 17, 1 }, -- Rend and Tear
          { 2, 14, 1 }, -- Blood Frenzy
        },
      },
      {
        spec = "feral", tab = 2, role = "tank", split = "8/32/11",
        order = {
          { 2, 1, 5 }, -- Ferocity
          { 2, 2, 3 }, -- Furor
          { 2, 3, 2 }, -- Feral Swiftness
          { 2, 9, 1 }, -- Feral Charge
          { 2, 8, 2 }, -- Savage Fury
          { 2, 10, 2 }, -- Sharpened Claws
          { 2, 12, 1 }, -- Lacerate
          { 2, 11, 3 }, -- Predatory Strikes
          { 2, 13, 1 }, -- Predatory Discipline
          { 2, 15, 1 }, -- Leader of the Pack
          { 2, 16, 2 }, -- Natural Instinct
          { 2, 14, 1 }, -- Blood Frenzy
          { 2, 2, 1 }, -- Furor
          { 2, 17, 5 }, -- Rend and Tear
          { 2, 19, 1 }, -- Primal Bite
          { 2, 20, 1 }, -- Shifting Power
          { 3, 2, 5 }, -- Heart of the Wild
          { 3, 3, 5 }, -- Naturalist
          { 3, 8, 1 }, -- Bloom
          { 1, 2, 5 }, -- Genesis
          { 1, 6, 2 }, -- Nature's Reach
          { 1, 5, 1 }, -- Nature's Majesty
        },
      },
      {
        spec = "restoration", tab = 3, role = "healer", split = "23/0/28",
        order = {
          { 1, 1, 5 }, -- Improved Wrath
          { 3, 1, 5 }, -- Nature's Focus
          { 3, 4, 3 }, -- Reflection
          { 3, 3, 2 }, -- Naturalist
          { 3, 8, 1 }, -- Bloom
          { 1, 5, 2 }, -- Nature's Majesty
          { 1, 2, 3 }, -- Genesis
          { 1, 8, 1 }, -- Nature's Splendor
          { 1, 7, 3 }, -- Improved Entangling Roots
          { 1, 2, 1 }, -- Genesis
          { 1, 9, 1 }, -- Insect Swarm
          { 1, 2, 1 }, -- Genesis
          { 1, 3, 3 }, -- Moonglow
          { 1, 13, 1 }, -- Nature's Grace
          { 1, 12, 2 }, -- Overgrowth
          { 3, 7, 4 }, -- Gift of Nature
          { 3, 11, 1 }, -- Swiftmend
          { 3, 7, 1 }, -- Gift of Nature
          { 3, 3, 3 }, -- Naturalist
          { 3, 12, 1 }, -- Nature's Swiftness
          { 3, 10, 3 }, -- Improved Rejuvenation
          { 3, 13, 1 }, -- Living Spirit
          { 3, 15, 3 }, -- Improved Regrowth
        },
      },
      {
        spec = "restoration", tab = 3, role = "healer", split = "13/5/33",
        madeOrder = true,
        order = {
          { 1, 1, 5 }, -- Improved Wrath
          { 3, 1, 5 }, -- Nature's Focus
          { 3, 4, 3 }, -- Reflection
          { 3, 3, 2 }, -- Naturalist
          { 3, 8, 1 }, -- Bloom
          { 3, 7, 4 }, -- Gift of Nature
          { 3, 11, 1 }, -- Swiftmend
          { 3, 7, 1 }, -- Gift of Nature
          { 3, 3, 3 }, -- Naturalist
          { 3, 12, 1 }, -- Nature's Swiftness
          { 3, 10, 3 }, -- Improved Rejuvenation
          { 3, 13, 3 }, -- Living Spirit
          { 3, 15, 3 }, -- Improved Regrowth
          { 3, 16, 1 }, -- Wild Growth
          { 3, 15, 2 }, -- Improved Regrowth
          { 1, 2, 3 }, -- Genesis
          { 1, 5, 2 }, -- Nature's Majesty
          { 1, 8, 1 }, -- Nature's Splendor
          { 1, 2, 2 }, -- Genesis
          { 2, 2, 5 }, -- Furor
        },
      },
    },
  },
}

-- The names above in the other languages, keyed by the English text (ns.AddNames in Locales.lua).
ns.AddNames({
ptBR = [[return {
["Accelerant"]="Catalisador",
["Adrenaline Rush"]="Adrenalina",
["Affliction"]="Suplício",
["Aftermath"]="Consequência",
["Aggression"]="Agressão",
["Agonizing Flames"]="Chamas Agonizantes",
["Amplify Curse"]="Amplificar Maldição",
["Ancestral Healing"]="Cura Ancestral",
["Ancestral Knowledge"]="Conhecimento Ancestral",
["Anger Management"]="Controle de Raiva",
["Anticipation"]="Antecipação",
["Arcane"]="Arcano",
["Arcane Blast"]="Impacto Arcano",
["Arcane Concentration"]="Concentração Arcana",
["Arcane Geometry"]="Geometria Arcana",
["Arcane Impact"]="Impacto Arcano",
["Arcane Instability"]="Instabilidade Arcana",
["Arcane Meditation"]="Meditação Arcana",
["Arcane Mind"]="Mente Arcana",
["Arcane Power"]="Poder Arcano",
["Arcane Resilience"]="Resiliência Arcana",
["Arcane Shielding"]="Anteparo Arcano",
["Arcane Subtlety"]="Subterfúgio Arcano",
["Arcane Wrath"]="Ira Arcana",
["Arctic Reach"]="Alcance Ártico",
["Arms"]="Armas",
["Assassination"]="Assassinato",
["Balance"]="Equilíbrio",
["Bane"]="Ruína",
["Bane of Havoc"]="Ruína Devastadora",
["Barrage"]="Barragem",
["Bastion"]="Bastião",
["Beast Mastery"]="Domínio das Feras",
["Benediction"]="Bênção",
["Bestial Discipline"]="Disciplina das Feras",
["Bestial Swiftness"]="Rapidez Bestial",
["Bestial Wrath"]="Ira Bestial",
["Blackout"]="Apagão",
["Blade Flurry"]="Rajada de Lâminas",
["Blast Wave"]="Onda de Impacto",
["Blessed Recovery"]="Recuperação Abençoada",
["Blood Craze"]="Fervor Sangrento",
["Blood Frenzy"]="Frenesi de Sangue",
["Bloodthirst"]="Sede de Sangue",
["Bloodthrill"]="Euforia Sanguínea",
["Booming Voice"]="Voz Estrondosa",
["Boundless Light"]="Luz Irrestrita",
["Brutal Impact"]="Impacto Brutal",
["Burning Soul"]="Alma Ardente",
["Call of Flame"]="Clamor da Chama",
["Call of Thunder"]="Chamado do Trovão",
["Camouflage"]="Camuflagem",
["Careful Aim"]="Mira Cuidadosa",
["Cataclysm"]="Cataclismo",
["Champion of the Light"]="Campeão da Luz",
["Clever Traps"]="Armadilhas Espertas",
["Cold Blood"]="Sangue Frio",
["Cold Snap"]="Ruptura do Gelo",
["Combat"]="Combate",
["Combustion"]="Combustão",
["Composure"]="Compostura",
["Concussion"]="Concussão",
["Concussion Blow"]="Pancada de Concussão",
["Conflagrate"]="Conflagrar",
["Consecrated Ground"]="Solo Consagrado",
["Convection"]="Convecção",
["Conviction"]="Convicção",
["Counterattack"]="Contra-ataque",
["Coup de Grace"]="Golpe de Misericórdia",
["Critical Mass"]="Massa Crítica",
["Cruelty"]="Crueldade",
["Curse of Exhaustion"]="Maldição da Exaustão",
["Dark Inspiration"]="Inspiração Sombria",
["Darkness"]="Trevas",
["Deadly Aspects"]="Aspectos Mortais",
["Death Mark"]="Marca da Morte",
["Death Wish"]="Desejo de Matar",
["Decimation"]="Dizimação",
["Deep Wounds"]="Feridas Profundas",
["Defiance"]="Desafio",
["Deflection"]="Deflexão",
["Demonic Aegis"]="Égide Demoníaca",
["Demonic Brand"]="Marca Demoníaca",
["Demonic Embrace"]="Abraço Demoníaco",
["Demonic Energies"]="Energias Demoníacas",
["Demonic Knowledge"]="Conhecimento Demoníaco",
["Demonic Pact"]="Pacto Demoníaco",
["Demonic Sacrifice"]="Sacrifício Demoníaco",
["Demonology"]="Demonologia",
["Destruction"]="Destruição",
["Destructive Reach"]="Alcance Destrutivo",
["Deterrence"]="Coibição",
["Devouring Contagion"]="Contágio Devorador",
["Dirty Deeds"]="Vigarice",
["Dirty Tricks"]="Truques Sujos",
["Discipline"]="Disciplina",
["Divine Aegis"]="Égide Divina",
["Divine Favor"]="Favorecimento Divino",
["Divine Fury"]="Fúria Divina",
["Divine Intellect"]="Intelecto Divino",
["Divine Precision"]="Precisão Divina",
["Divine Strength"]="Força Divina",
["Dual Wield Specialization"]="Especialização em Duas Armas",
["Early Demise"]="Morte Prematura",
["Earth's Grasp"]="Domínio da Terra",
["Earthbound"]="Prisão Terrena",
["Efficiency"]="Eficiência",
["Efficient Strikes"]="Golpes Eficientes",
["Elemental Alacrity"]="Diligência Elemental",
["Elemental Combat"]="Combate Elemental",
["Elemental Devastation"]="Devastação Elemental",
["Elemental Focus"]="Concentração Elemental",
["Elemental Fury"]="Fúria Elemental",
["Elemental Reach"]="Alcance Elemental",
["Elemental Warding"]="Proteção Elemental",
["Elemental Weapons"]="Armas Elementais",
["Elusiveness"]="Escorregadio",
["Endurance"]="Resistência",
["Endurance Training"]="Treinamento de Resistência",
["Enhancement"]="Aperfeiçoamento",
["Enrage"]="Enfurecer",
["Entrapment"]="Cilada",
["Expose Prey"]="Expor Presa",
["Eye for an Eye"]="Olho por Olho",
["Eye of the Storm"]="Olho da Tormenta",
["Fel Concentration"]="Concentração Vil",
["Fel Domination"]="Dominância Vil",
["Fel Vitality"]="Vitalidade Vil",
["Feral Charge"]="Investida Feral",
["Feral Combat"]="Combate Feral",
["Feral Instinct"]="Instinto Feral",
["Feral Swiftness"]="Rapidez Feral",
["Ferocity"]="Ferocidade",
["Fingers of Frost"]="Dedos Glaciais",
["Fire"]="Fogo",
["Fire Power"]="Poder de Fogo",
["Fire and Brimstone"]="Fogo e Enxofre",
["Flame Throwing"]="Arremesso Flamejante",
["Flawless Execution"]="Execução Impecável",
["Flurry"]="Ímpeto",
["Focused Fire"]="Fogo Focalizado",
["Focused Rage"]="Raiva Concentrada",
["Frenzy"]="Frenesi",
["Frost"]="Gelo",
["Frost Channeling"]="Canalização Glacial",
["Frost Warding"]="Proteção Gélida",
["Frostbite"]="Queimadura de Frio",
["Furious Precision"]="Precisão Furiosa",
["Fury"]="Fúria",
["Genesis"]="Gênese",
["Ghostly Strike"]="Golpe Fantasmagórico",
["Gift of Nature"]="Dom da Natureza",
["Gore Drinker"]="Bebedor de Sangue",
["Grim Reach"]="Borda Sinistra",
["Guardian Totems"]="Totens Guardiões",
["Guardian's Favor"]="Estima do Guardião",
["Hack and Slash"]="Carnificina",
["Hawk Eye"]="Olho de Águia",
["Healing Focus"]="Foco de Cura",
["Healing Light"]="Luz Curativa",
["Healing Way"]="Caminho da Cura",
["Heart of the Wild"]="Coração das Selvas",
["Heating Up"]="Aquecendo",
["Heightened Senses"]="Sentidos Aguçados",
["Hemorrhage"]="Hemorragia",
["Holy"]="Sagrado",
["Holy Conduit"]="Conduíte Sagrado",
["Holy Nova"]="Nova Sagrada",
["Holy Power"]="Poder Sagrado",
["Holy Precision"]="Precisão Sagrada",
["Holy Reach"]="Alcance Sagrado",
["Holy Shield"]="Escudo Sagrado",
["Holy Shock"]="Choque Sagrado",
["Holy Specialization"]="Especialização Sagrada",
["Ice Barrier"]="Barreira de Gelo",
["Ice Block"]="Bloco de Gelo",
["Ice Lance"]="Lança de Gelo",
["Ice Shards"]="Estilhaços de Gelo",
["Ignite"]="Incendiar",
["Illumination"]="Iluminação",
["Impact"]="Impacto",
["Impale"]="Empalar",
["Improved Ambush"]="Emboscada Aprimorada",
["Improved Arcane Shot"]="Tiro Arcano Aprimorado",
["Improved Aspect of the Monkey"]="Aspecto do Macaco Aprimorado",
["Improved Bane of Agony"]="Ruína da Agonia Aprimorada",
["Improved Berserker Rage"]="Raiva Incontrolada Aprimorada",
["Improved Blizzard"]="Nevasca Aprimorada",
["Improved Bloodrage"]="Fúria Sanguinária Aprimorada",
["Improved Channeling"]="Canalização Aprimorada",
["Improved Charge"]="Investida Aprimorada",
["Improved Concussive Shot"]="Tiro de Concussão Aprimorado",
["Improved Cone of Cold"]="Cone de Frio Aprimorado",
["Improved Corruption"]="Corrupção Aprimorada",
["Improved Counterspell"]="Contrafeitiço Aprimorado",
["Improved Disarm"]="Desarmar Aprimorado",
["Improved Drains"]="Drenagens Aprimoradas",
["Improved Entangling Roots"]="Raízes Enredantes Aprimoradas",
["Improved Execute"]="Executar Aprimorado",
["Improved Expose Armor"]="Expor Armadura Aprimorado",
["Improved Felhunter"]="Caçador Vil Aprimorado",
["Improved Fire Blast"]="Impacto de Fogo Aprimorado",
["Improved Fire Ward"]="Proteção contra Fogo Aprimorada",
["Improved Flamestrike"]="Golpe Flamejante Aprimorado",
["Improved Frost Nova"]="Nova Congelante Aprimorada",
["Improved Frostbolt"]="Seta de Gelo Aprimorada",
["Improved Ghost Wolf"]="Lobo Fantasma Aprimorado",
["Improved Gouge"]="Esfaquear Aprimorado",
["Improved Hammer of Justice"]="Martelo da Justiça Aprimorado",
["Improved Hamstring"]="Cortar Tendão Aprimorado",
["Improved Healing"]="Cura Aprimorada",
["Improved Healing Wave"]="Onda Curativa Aprimorada",
["Improved Health Funnel"]="Funil de Vida Aprimorado",
["Improved Heroic Strike"]="Golpe Heroico Aprimorado",
["Improved Imp"]="Diabrete Aprimorado",
["Improved Inner Fire"]="Fogo Interior Aprimorado",
["Improved Intercept"]="Interceptar Aprimorado",
["Improved Judgement"]="Julgamento Aprimorado",
["Improved Kick"]="Chute Aprimorado",
["Improved Kidney Shot"]="Golpe no Rim Aprimorado",
["Improved Life Tap"]="Conversão de Vida Aprimorada",
["Improved Lightning Shield"]="Escudo de Raios Aprimorado",
["Improved Mana Burn"]="Exaurir Mana Aprimorado",
["Improved Mend Pet"]="Curar Ajudante Aprimorado",
["Improved Mind Blast"]="Impacto Mental Aprimorado",
["Improved Mind Flay"]="Açoite Mental Aprimorado",
["Improved Moonfire"]="Fogo Lunar Aprimorado",
["Improved Overpower"]="Subjugar Aprimorado",
["Improved Poisons"]="Venenos Aprimorados",
["Improved Power Word: Shield"]="Palavra de Poder Aprimorada: Escudo",
["Improved Psychic Scream"]="Grito Psíquico Aprimorado",
["Improved Regrowth"]="Recrescimento Aprimorado",
["Improved Reincarnation"]="Reencarnação Aprimorada",
["Improved Rejuvenation"]="Rejuvenescimento Aprimorado",
["Improved Rend"]="Dilacerar Aprimorado",
["Improved Renew"]="Renovar Aprimorado",
["Improved Revenge"]="Revanche Aprimorada",
["Improved Revive Pet"]="Reviver Ajudante Aprimorado",
["Improved Righteous Fury"]="Fúria Íntegra Aprimorada",
["Improved Sayaad"]="Sayaad Aprimorado",
["Improved Scorch"]="Calcinar Aprimorado",
["Improved Seals"]="Selos Aprimorados",
["Improved Shadow Bolt"]="Seta Sombria Aprimorada",
["Improved Shadow Word: Pain"]="Palavra Sombria Aprimorada: Dor",
["Improved Shield Bash"]="Trombada com Escudo Aprimorada",
["Improved Shield Wall"]="Muralha de Escudos Aprimorada",
["Improved Slam"]="Batida Aprimorada",
["Improved Slice and Dice"]="Retalhar Aprimorado",
["Improved Sprint"]="Disparada Aprimorada",
["Improved Starfire"]="Fogo Estelar Aprimorado",
["Improved Stings"]="Picadas Aprimoradas",
["Improved Stormstrike"]="Ataque da Tempestade Aprimorado",
["Improved Sunder Armor"]="Fender Armadura Aprimorado",
["Improved Tactical Mastery"]="Proficiência Tática Aprimorada",
["Improved Thunder Clap"]="Trovoada Aprimorada",
["Improved Tracking"]="Rastreamento Aprimorado",
["Improved Tranquility"]="Tranquilidade Aprimorada",
["Improved Voidwalker"]="Emissário do Caos Aprimorado",
["Improved Whirlwind"]="Redemoinho Aprimorado",
["Improved Wing Clip"]="Tosquiar Asas Aprimorado",
["Improved Wrath"]="Ira Aprimorada",
["Incinerate"]="Incinerar",
["Incineration"]="Incineração",
["Infusion of Light"]="Infusão de Luz",
["Initiative"]="Iniciativa",
["Inner Focus"]="Concentração Interior",
["Insect Swarm"]="Nuvem de Insetos",
["Inspiration"]="Inspiração",
["Intensity"]="Intensidade",
["Intimidation"]="Intimidação",
["Iron Creed"]="Doutrina do Ferro",
["Iron Will"]="Determinação Férrea",
["Lacerate"]="Lacerar",
["Lacerating Strikes"]="Ataques Lacerantes",
["Last Stand"]="Último Recurso",
["Leader of the Pack"]="Líder do Bando",
["Lethal Attacks"]="Ataques Letais",
["Lethality"]="Letalidade",
["Light's Vigil"]="Luz Zelosa",
["Lightning Mastery"]="Maestria em Raio",
["Lightning Overload"]="Raios Sobrecarregados",
["Lightning Reflexes"]="Reflexo Relâmpago",
["Lingering Rage"]="Raiva Duradoura",
["Litany of Light"]="Litania da Luz",
["Living Spirit"]="Espírito Vivo",
["Lone Wolf"]="Lobo Solitário",
["Maelstrom Weapon"]="Arma da Voragem",
["Magic Absorption"]="Absorção Mágica",
["Malevolence"]="Malevolência",
["Malice"]="Malícia",
["Mana Tide Totem"]="Totem de Vagalhão de Mana",
["Marksmanship"]="Precisão",
["Martyrdom"]="Martírio",
["Master Demonologist"]="Mestre Demonologista",
["Master Summoner"]="Mestre-evocador",
["Master of Deception"]="Mestre da Enganação",
["Master of Defense"]="Mestre da Defesa",
["Master of Elements"]="Domínio dos Elementos",
["Meditation"]="Meditação",
["Mental Agility"]="Agilidade Mental",
["Mental Dexterity"]="Destreza Mental",
["Mental Quickness"]="Rapidez Mental",
["Mental Strength"]="Força Mental",
["Mind Flay"]="Açoite Mental",
["Mindfulness"]="Atenção Plena",
["Missile Barrage"]="Salva de Mísseis",
["Molten Skin"]="Pele Derretida",
["Moonfury"]="Fúria Lunar",
["Moonglow"]="Brilho da Lua",
["Moonkin Form"]="Forma de Luniscante",
["Mortal Shots"]="Tiros Mortais",
["Mortal Strike"]="Golpe Mortal",
["Mutilate"]="Mutilar",
["Natural Grace"]="Graça Natural",
["Natural Instinct"]="Instinto Natural",
["Natural Reaction"]="Reação Natural",
["Natural Shapeshifter"]="Metamorfo Natural",
["Naturalist"]="Naturalista",
["Nature's Focus"]="Concentração da Natureza",
["Nature's Grace"]="Graça da Natureza",
["Nature's Majesty"]="Majestade da Natureza",
["Nature's Reach"]="Alcance da Natureza",
["Nature's Splendor"]="Esplendor da Natureza",
["Nature's Swiftness"]="Rapidez da Natureza",
["Nightfall"]="Martelo do Ocaso",
["Oath of Light"]="Juramento de Luz",
["Opportunity"]="Oportunidade",
["Overgrowth"]="Exuberância",
["Pandemic"]="Pandemia",
["Pathfinding"]="Desbravamento",
["Penance"]="Penitência",
["Permafrost"]="Permafrio",
["Piercing Howl"]="Uivo Perfurante",
["Power Infusion"]="Infusão de Poder",
["Power in Light"]="Poder na Luz",
["Prayer of Mending"]="Prece da Recomposição",
["Precision"]="Precisão",
["Predator's Edge"]="Gume do Predador",
["Predatory Strikes"]="Golpes Predatórios",
["Premeditation"]="Premeditação",
["Preparation"]="Preparação",
["Presence of Mind"]="Presença de Espírito",
["Primal Bite"]="Mordida Primeva",
["Protection"]="Proteção",
["Puncturing Wounds"]="Feridas Perfurantes",
["Purification"]="Purificação",
["Purifying Power"]="Poder Purificador",
["Pursuit of Justice"]="Busca de Justiça",
["Pyroblast"]="Ignimpacto",
["Pyroclasm"]="Piroclasma",
["Quick Getaway"]="Fuga Rápida",
["Rage of the Farseer"]="Fúria do Clarividente",
["Ranged Weapon Specialization"]="Especialização em Arma de Longo Alcance",
["Rapid Killing"]="Matança Veloz",
["Rapid Recuperation"]="Recuperação Veloz",
["Reckless Swings"]="Golpes Imprudentes",
["Reckoning"]="Ajuste de Contas",
["Redoubt"]="Reduto",
["Reflection"]="Reflexão",
["Relentless Strikes"]="Golpes Implacáveis",
["Remorseless Attacks"]="Ataques Impiedosos",
["Rend and Tear"]="Rasgar e Despedaçar",
["Renewed Hope"]="Esperança Renovada",
["Repentance"]="Contrição",
["Resourcefulness"]="Desenvoltura",
["Restoration"]="Restauração",
["Restorative Totems"]="Totens Restauradores",
["Retribution"]="Retribuição",
["Reverberation"]="Reverberação",
["Reverence"]="Reverência",
["Riposte"]="Ripostar",
["Riptide"]="Contracorrente",
["Ruin"]="Ruína",
["Ruthlessness"]="Malevolência",
["Sacred Arbiter"]="Arbítrio Sagrado",
["Sacred Duty"]="Dever Sagrado",
["Sanctified Judgement"]="Julgamento Santificado",
["Savage Fury"]="Fúria Selvagem",
["Savage Strikes"]="Golpes Selvagens",
["Scatter Shot"]="Tiro de Dispersão",
["Seal Fate"]="Selar o Destino",
["Seal of Command"]="Selo de Comando",
["Searing Light"]="Luz Calcinante",
["Serrated Blades"]="Lâminas Serrilhadas",
["Setup"]="Armação",
["Shadow Focus"]="Concentração Sombria",
["Shadow Magic"]="Magia Sombria",
["Shadow Mastery"]="Maestria em Sombras",
["Shadow Reach"]="Alcance Sombrio",
["Shadow Weaving"]="Trama Sombria",
["Shadow and Flame"]="Sombra e Chama",
["Shadowburn"]="Sombra Ardente",
["Shadowform"]="Forma de Sombra",
["Shamanistic Focus"]="Concentração Xamanística",
["Sharpened Claws"]="Garras Afiadas",
["Shatter"]="Estilhaçar",
["Shield Slam"]="Escudada",
["Shield Specialization"]="Especialização em Escudo",
["Shieldsworn"]="Juramentado do Escudo",
["Shifting Power"]="Poder Cambiante",
["Shredding Attacks"]="Ataques Retalhadores",
["Silence"]="Silêncio",
["Silent Resolve"]="Determinação Silenciosa",
["Siphon Life"]="Sifão de Vida",
["Sniper Shot"]="Tiro de Franco-atirador",
["Soul Harvest"]="Colheita de Almas",
["Soul Link"]="Vínculo Anímico",
["Soul Siphon"]="Sifão da Alma",
["Soul Warding"]="Proteção Anímica",
["Spearing Strike"]="Golpe Lanceador",
["Spell Warding"]="Proteção contra Feitiços",
["Spirit Bond"]="Vínculo Espiritual",
["Spirit Tap"]="Transfusão de Espírito",
["Spirit Weapons"]="Armas Espirituais",
["Spirit of Redemption"]="Espírito da Redenção",
["Spiritual Focus"]="Foco Espiritual",
["Spiritual Guidance"]="Orientação Espiritual",
["Spiritual Healing"]="Cura Espiritual",
["Stoicism"]="Estoicismo",
["Stormstrike"]="Ataque da Tempestade",
["Strider Kick"]="Chute de Moa",
["Subtlety"]="Subterfúgio",
["Summon Hawk"]="Evocar Falcão",
["Suppression"]="Supressão",
["Surefooted"]="Firmeza",
["Survival"]="Sobrevivência",
["Survival Tactics"]="Táticas de Sobrevivência",
["Survivalist"]="Sobrevivencialista",
["Survivalist's Discipline"]="Disciplina de Sobrevivencialista",
["Sweeping Strikes"]="Golpes a Esmo",
["Swift Judgement"]="Julgamento Célere",
["Swiftmend"]="Recomposição Rápida",
["Templar's Bulwark"]="Baluarte do Templário",
["Thick Hide"]="Pelego Grosso",
["Thundering Strikes"]="Golpes Trovejantes",
["Tidal Focus"]="Concentração das Marés",
["Tidal Mastery"]="Maestria das Marés",
["Totemic Focus"]="Concentração Totêmica",
["Toughness"]="Resistência",
["Tranquil Spirit"]="Espírito Tranquilo",
["Trial by Fire"]="Prova de Fogo",
["Trueshot Aura"]="Aura de Tiro Certeiro",
["Twilight Focus"]="Foco do Crepúsculo",
["Twin Disciplines"]="Disciplinas Gêmeas",
["Two-Handed Weapon Specialization"]="Especialização em Arma de Duas Mãos",
["Unbridled Wrath"]="Ira Descontrolada",
["Unholy Power"]="Poder Profano",
["Unleashed Fury"]="Fúria Liberada",
["Unsealed Wrath"]="Ira Desatada",
["Unyielding Faith"]="Fé Inabalável",
["Vampiric Embrace"]="Abraço Vampírico",
["Vanguard"]="Vanguarda",
["Vengeance"]="Vingança",
["Venom"]="Peçonha",
["Vigor"]="Viril",
["Vile Poisons"]="Venenos Torpes",
["Vindication"]="Vindicação",
["Wand Specialization"]="Especialização em Varinha",
["Water Shield"]="Escudo de Água",
["Weapon Expertise"]="Aptidão com Arma",
["Weaponmaster"]="Mestre de Armas",
["Wild Growth"]="Crescimento Silvestre",
["Winter's Chill"]="Calafrio do Inverno",
["Wrack"]="Destruição",
}]],
deDE = [[return {
["Accelerant"]="Beschleuniger",
["Adrenaline Rush"]="Adrenalinrausch",
["Affliction"]="Gebrechen",
["Aftermath"]="Nachwirkung",
["Agonizing Flames"]="Peinigende Flammen",
["Amplify Curse"]="Fluch verstärken",
["Ancestral Healing"]="Heilung der Ahnen",
["Ancestral Knowledge"]="Wissen der Ahnen",
["Anger Management"]="Aggressionskontrolle",
["Anticipation"]="Vorahnung",
["Arcane"]="Arkan",
["Arcane Blast"]="Arkanschlag",
["Arcane Concentration"]="Arkane Konzentration",
["Arcane Geometry"]="Arkane Geometrie",
["Arcane Impact"]="Arkaner Einschlag",
["Arcane Instability"]="Arkane Instabilität",
["Arcane Meditation"]="Arkane Meditation",
["Arcane Mind"]="Arkaner Geist",
["Arcane Power"]="Arkane Macht",
["Arcane Resilience"]="Arkane Widerstandsfähigkeit",
["Arcane Shielding"]="Arkane Schilde",
["Arcane Subtlety"]="Arkanes Feingefühl",
["Arcane Wrath"]="Arkaner Zorn",
["Arctic Reach"]="Arktische Reichweite",
["Arms"]="Waffen",
["Assassination"]="Meucheln",
["Balance"]="Gleichgewicht",
["Bane"]="Dunkle Macht",
["Bane of Havoc"]="Omen der Verwüstung",
["Barrage"]="Sperrfeuer",
["Beast Mastery"]="Tierherrschaft",
["Benediction"]="Segnung",
["Bestial Discipline"]="Wildtierdisziplin",
["Bestial Swiftness"]="Erhöhte Tiergeschwindigkeit",
["Bestial Wrath"]="Zorn des Wildtiers",
["Blade Flurry"]="Klingenwirbel",
["Blast Wave"]="Druckwelle",
["Blessed Recovery"]="Gesegnete Erholung",
["Blood Craze"]="Blutwahnsinn",
["Blood Frenzy"]="Blutraserei",
["Bloodthirst"]="Blutdurst",
["Bloodthrill"]="Rausch des Blutes",
["Booming Voice"]="Donnernde Stimme",
["Boundless Light"]="Grenzenloses Licht",
["Brutal Impact"]="Brutaler Hieb",
["Burning Soul"]="Brennende Seele",
["Call of Flame"]="Ruf der Flamme",
["Call of Thunder"]="Ruf des Donners",
["Careful Aim"]="Sorgfältiges Zielen",
["Cataclysm"]="Katastrophe",
["Champion of the Light"]="Champion des Lichts",
["Clever Traps"]="Falleneffizienz",
["Cold Blood"]="Kaltblütigkeit",
["Cold Snap"]="Kälteeinbruch",
["Combat"]="Kampf",
["Combustion"]="Verbrennung",
["Composure"]="Gelassenheit",
["Concussion"]="Erschütterung",
["Concussion Blow"]="Erschütternder Schlag",
["Conflagrate"]="Feuersbrunst",
["Consecrated Ground"]="Geweihter Boden",
["Convection"]="Konvektion",
["Conviction"]="Überzeugung",
["Counterattack"]="Gegenangriff",
["Coup de Grace"]="Gnadenstoß",
["Critical Mass"]="Kritische Masse",
["Cruelty"]="Grausamkeit",
["Curse of Exhaustion"]="Fluch der Erschöpfung",
["Dark Inspiration"]="Dunkle Inspiration",
["Darkness"]="Dunkelheit",
["Deadly Aspects"]="Tödliche Aspekte",
["Death Mark"]="Todesmal",
["Death Wish"]="Todeswunsch",
["Decimation"]="Dezimierung",
["Deep Wounds"]="Tiefe Wunden",
["Defiance"]="Trotz",
["Deflection"]="Abwehr",
["Demonic Aegis"]="Dämonische Ägide",
["Demonic Brand"]="Dämonisches Brandmal",
["Demonic Embrace"]="Dämonische Umarmung",
["Demonic Energies"]="Dämonische Energien",
["Demonic Knowledge"]="Dämonisches Wissen",
["Demonic Pact"]="Dämonischer Pakt",
["Demonic Sacrifice"]="Dämonische Opferung",
["Demonology"]="Dämonologie",
["Destruction"]="Zerstörung",
["Destructive Reach"]="Zerstörerische Reichweite",
["Deterrence"]="Abschreckung",
["Devouring Contagion"]="Verschlingende Ansteckung",
["Dirty Deeds"]="Gemeinheiten",
["Dirty Tricks"]="Faule Tricks",
["Discipline"]="Disziplin",
["Divine Aegis"]="Göttliche Aegis",
["Divine Favor"]="Göttliche Gunst",
["Divine Fury"]="Göttlicher Furor",
["Divine Intellect"]="Göttliche Weisheit",
["Divine Precision"]="Göttliche Präzision",
["Divine Strength"]="Göttliche Stärke",
["Dual Wield Specialization"]="Beidhändigkeits-Spezialisierung",
["Early Demise"]="Vorzeitiges Ableben",
["Earth's Grasp"]="Griff der Erde",
["Earthbound"]="Erdgebunden",
["Eclipse"]="Finsternis",
["Efficiency"]="Effizienz",
["Efficient Strikes"]="Effiziente Schläge",
["Elemental Alacrity"]="Elementare Geschwindigkeit",
["Elemental Combat"]="Elementarkampf",
["Elemental Devastation"]="Elementarverwüstung",
["Elemental Focus"]="Elementarfokus",
["Elemental Fury"]="Elementarfuror",
["Elemental Reach"]="Elementare Reichweite",
["Elemental Warding"]="Schutz der Elemente",
["Elemental Weapons"]="Elementarwaffen",
["Elusiveness"]="Flüchtigkeit",
["Endurance"]="Durchhaltevermögen",
["Endurance Training"]="Belastbarkeit-Ausbildung",
["Enhancement"]="Verstärkung",
["Enrage"]="Wutanfall",
["Entrapment"]="Einfangen",
["Expose Prey"]="Beute aufspüren",
["Eye for an Eye"]="Auge um Auge",
["Eye of the Storm"]="Auge des Sturms",
["Fel Concentration"]="Teufelskonzentration",
["Fel Domination"]="Teufelsbeherrschung",
["Fel Vitality"]="Teuflische Vitalität",
["Feral Charge"]="Wilde Attacke",
["Feral Combat"]="Wilder Kampf",
["Feral Instinct"]="Instinkt der Wildnis",
["Feral Swiftness"]="Schnelligkeit der Wildnis",
["Ferocity"]="Wildheit",
["Fingers of Frost"]="Eisige Finger",
["Fire"]="Feuer",
["Fire Power"]="Feuermacht",
["Fire and Brimstone"]="Feuer und Schwefel",
["Flame Throwing"]="Flammenwerfen",
["Flawless Execution"]="Perfekte Ausführung",
["Flurry"]="Schlaghagel",
["Focused Fire"]="Konzentriertes Feuer",
["Focused Rage"]="Fokussierte Wut",
["Frenzy"]="Raserei",
["Frost Channeling"]="Frost-Kanalisierung",
["Frost Warding"]="Schutz des Frostes",
["Frostbite"]="Erfrierung",
["Furious Precision"]="Zornige Präzision",
["Furor"]="Ingrimm",
["Fury"]="Furor",
["Ghostly Strike"]="Geisterhafter Stoß",
["Gift of Nature"]="Geschenk der Natur",
["Gore Drinker"]="Blutgier",
["Grim Reach"]="Grimmige Reichweite",
["Guardian Totems"]="Wächtertotems",
["Guardian's Favor"]="Gunst des Hüters",
["Hack and Slash"]="Niedermetzeln",
["Hawk Eye"]="Falkenauge",
["Healing Focus"]="Heilfokus",
["Healing Light"]="Heilendes Licht",
["Healing Way"]="Pfad der Heilung",
["Heart of the Wild"]="Herz der Wildnis",
["Heating Up"]="Aufwärmen",
["Heightened Senses"]="Geschärfte Sinne",
["Hemorrhage"]="Blutsturz",
["Holy"]="Heilig",
["Holy Conduit"]="Heiliges Medium",
["Holy Nova"]="Heilige Nova",
["Holy Power"]="Heilige Kraft",
["Holy Precision"]="Heilige Präzision",
["Holy Reach"]="Heilige Reichweite",
["Holy Shield"]="Heiliger Schild",
["Holy Shock"]="Heiliger Schock",
["Holy Specialization"]="Heiligspezialisierung",
["Ice Barrier"]="Eisbarriere",
["Ice Block"]="Eisblock",
["Ice Lance"]="Eislanze",
["Ice Shards"]="Eissplitter",
["Ignite"]="Entzünden",
["Impact"]="Einschlag",
["Impale"]="Durchbohren",
["Improved Ambush"]="Verbesserter Hinterhalt",
["Improved Arcane Shot"]="Verbesserter arkaner Schuss",
["Improved Aspect of the Monkey"]="Verbesserter Aspekt des Affen",
["Improved Bane of Agony"]="Verbessertes Omen der Pein",
["Improved Berserker Rage"]="Verbesserte Berserkerwut",
["Improved Blizzard"]="Verbesserter Blizzard",
["Improved Bloodrage"]="Verbesserter Blutrausch",
["Improved Channeling"]="Verbesserte Kanalisierung",
["Improved Charge"]="Verbesserter Sturmangriff",
["Improved Concussive Shot"]="Verbesserter erschütternder Schuss",
["Improved Cone of Cold"]="Verbesserter Kältekegel",
["Improved Corruption"]="Verbesserte Verderbnis",
["Improved Counterspell"]="Verbesserter Gegenzauber",
["Improved Disarm"]="Verbessertes Entwaffnen",
["Improved Drains"]="Verbessertes Entziehen",
["Improved Entangling Roots"]="Verbesserte Wucherwurzeln",
["Improved Execute"]="Verbessertes Hinrichten",
["Improved Expose Armor"]="Verbessertes Rüstung schwächen",
["Improved Felhunter"]="Verbesserter Teufelsjäger",
["Improved Fire Blast"]="Verbesserter Feuerschlag",
["Improved Fire Ward"]="Verbesserter Feuerzauberschutz",
["Improved Flamestrike"]="Verbesserter Flammenstoß",
["Improved Frost Nova"]="Verbesserte Frostnova",
["Improved Frostbolt"]="Verbesserter Frostblitz",
["Improved Ghost Wolf"]="Verbesserter Geisterwolf",
["Improved Gouge"]="Verbesserter Solarplexus",
["Improved Hammer of Justice"]="Verbesserter Hammer der Gerechtigkeit",
["Improved Hamstring"]="Verbesserte Kniesehne",
["Improved Healing"]="Verbesserte Heilung",
["Improved Healing Wave"]="Verbesserte Welle der Heilung",
["Improved Health Funnel"]="Verbesserte Lebenslinie",
["Improved Heroic Strike"]="Verbesserter heldenhafter Stoß",
["Improved Imp"]="Verbesserter Wichtel",
["Improved Inner Fire"]="Verbessertes inneres Feuer",
["Improved Intercept"]="Verbessertes Abfangen",
["Improved Judgement"]="Verbessertes Richturteil",
["Improved Kick"]="Verbesserter Tritt",
["Improved Kidney Shot"]="Verbesserter Nierenhieb",
["Improved Life Tap"]="Verbesserter Aderlass",
["Improved Lightning Shield"]="Verbesserter Blitzschlagschild",
["Improved Mana Burn"]="Verbesserter Manabrand",
["Improved Mend Pet"]="Verbessertes Tier heilen",
["Improved Mind Blast"]="Verbesserter Gedankenschlag",
["Improved Mind Flay"]="Verbessertes Gedankenschinden",
["Improved Moonfire"]="Verbessertes Mondfeuer",
["Improved Overpower"]="Verbessertes Überwältigen",
["Improved Poisons"]="Verbesserte Gifte",
["Improved Power Word: Shield"]="Verbessertes Machtwort: Schild",
["Improved Psychic Scream"]="Verbesserter psychischer Schrei",
["Improved Regrowth"]="Verbessertes Nachwachsen",
["Improved Reincarnation"]="Verbesserte Reinkarnation",
["Improved Rejuvenation"]="Verbesserte Verjüngung",
["Improved Rend"]="Verbessertes Verwunden",
["Improved Renew"]="Verbesserte Erneuerung",
["Improved Revenge"]="Verbesserte Rache",
["Improved Revive Pet"]="Verbessertes Tier wiederbeleben",
["Improved Righteous Fury"]="Verbesserter Zorn der Gerechtigkeit",
["Improved Sayaad"]="Verbesserte Sayaad",
["Improved Scorch"]="Verbessertes Versengen",
["Improved Seals"]="Verbesserte Siegel",
["Improved Shadow Bolt"]="Verbesserter Schattenblitz",
["Improved Shadow Word: Pain"]="Verbessertes Schattenwort: Schmerz",
["Improved Shield Bash"]="Verbesserter Schildhieb",
["Improved Shield Wall"]="Verbesserter Schildwall",
["Improved Slam"]="Verbessertes Zerschmettern",
["Improved Slice and Dice"]="Verbessertes Zerhäckseln",
["Improved Sprint"]="Verbessertes Sprinten",
["Improved Starfire"]="Verbessertes Sternenfeuer",
["Improved Stings"]="Verbesserte Stiche und Bisse",
["Improved Stormstrike"]="Verbesserter Sturmschlag",
["Improved Sunder Armor"]="Verbessertes Rüstung zerreißen",
["Improved Tactical Mastery"]="Verbesserter Taktiker",
["Improved Thunder Clap"]="Verbesserter Donnerknall",
["Improved Tracking"]="Verbessertes Fährtenlesen",
["Improved Tranquility"]="Verbesserte Gelassenheit",
["Improved Voidwalker"]="Verbesserter Leerwandler",
["Improved Whirlwind"]="Verbesserter Wirbelwind",
["Improved Wing Clip"]="Verbessertes Zurechtstutzen",
["Improved Wrath"]="Verbesserter Zorn",
["Incinerate"]="Verbrennen",
["Incineration"]="Verbrennung",
["Infusion of Light"]="Lichtinfusion",
["Inner Focus"]="Innerer Fokus",
["Insect Swarm"]="Insektenschwarm",
["Intensity"]="Intensität",
["Intimidation"]="Einschüchterung",
["Iron Creed"]="Eiserner Glaube",
["Iron Will"]="Eiserner Wille",
["Lacerate"]="Aufschlitzen",
["Lacerating Strikes"]="Aufschlitzende Schläge",
["Last Stand"]="Letztes Gefecht",
["Leader of the Pack"]="Rudelführer",
["Lethal Attacks"]="Tödliche Angriffe",
["Lethality"]="Tödlichkeit",
["Light's Vigil"]="Lichtwacht",
["Lightning Mastery"]="Blitzbeherrschung",
["Lightning Overload"]="Blitzschlag-Überladung",
["Lightning Reflexes"]="Blitzartige Reflexe",
["Lingering Rage"]="Schwelende Wut",
["Litany of Light"]="Litanei des Lichts",
["Living Spirit"]="Geist des Lebens",
["Lone Wolf"]="Einsamer Wolf",
["Maelstrom Weapon"]="Waffe des Mahlstroms",
["Magic Absorption"]="Magische Vereinnahmung",
["Malevolence"]="Böswilligkeit",
["Malice"]="Tücke",
["Mana Tide Totem"]="Totem der Manaflut",
["Marksmanship"]="Treffsicherheit",
["Martyrdom"]="Märtyrertum",
["Master Demonologist"]="Meister der Dämonologie",
["Master Summoner"]="Meister der Beschwörung",
["Master of Deception"]="Meister der Täuschung",
["Master of Defense"]="Meister der Verteidigung",
["Master of Elements"]="Meister der Elemente",
["Mental Agility"]="Mentale Beweglichkeit",
["Mental Dexterity"]="Geistige Gewandtheit",
["Mental Quickness"]="Geistige Schnelligkeit",
["Mental Strength"]="Mentale Stärke",
["Mind Flay"]="Gedankenschinden",
["Mindfulness"]="Achtsamkeit",
["Missile Barrage"]="Geschosssalve",
["Molten Skin"]="Geschmolzene Haut",
["Moonfury"]="Mondfuror",
["Moonglow"]="Mondschein",
["Moonkin Form"]="Moonkingestalt",
["Mortal Shots"]="Todbringende Schüsse",
["Mortal Strike"]="Tödlicher Stoß",
["Mutilate"]="Verstümmeln",
["Natural Grace"]="Natürliche Anmut",
["Natural Instinct"]="Instinkt der Natur",
["Natural Reaction"]="Natürliche Reaktion",
["Natural Shapeshifter"]="Schnellwandlung",
["Nature's Focus"]="Naturfokus",
["Nature's Grace"]="Anmut der Natur",
["Nature's Majesty"]="Erhabenheit der Natur",
["Nature's Reach"]="Reichweite der Natur",
["Nature's Splendor"]="Pracht der Natur",
["Nature's Swiftness"]="Schnelligkeit der Natur",
["Nightfall"]="Einbruch der Nacht",
["Oath of Light"]="Eid des Lichts",
["Opportunity"]="Günstige Gelegenheit",
["Overgrowth"]="Wildes Wachstum",
["Pandemic"]="Pandemie",
["Pathfinding"]="Orientierung",
["Penance"]="Sühne",
["Permafrost"]="Dauerfrost",
["Piercing Howl"]="Durchdringendes Heulen",
["Power Infusion"]="Seele der Macht",
["Power in Light"]="Macht im Licht",
["Prayer of Mending"]="Gebet der Besserung",
["Precision"]="Präzision",
["Predator's Edge"]="Vorteil des Raubtiers",
["Predatory Strikes"]="Raubtierschläge",
["Premeditation"]="Konzentration",
["Preparation"]="Vorbereitung",
["Presence of Mind"]="Geistesgegenwart",
["Primal Bite"]="Urtümlicher Biss",
["Protection"]="Schutz",
["Puncturing Wounds"]="Durchbohrende Wunden",
["Purification"]="Läuterung",
["Purifying Power"]="Reinigende Macht",
["Pursuit of Justice"]="Streben nach Gerechtigkeit",
["Pyroblast"]="Pyroschlag",
["Pyroclasm"]="Feuerschwall",
["Quick Getaway"]="Rasante Flucht",
["Rage of the Farseer"]="Zorn des Scharfsehers",
["Ranged Weapon Specialization"]="Distanzwaffen-Spezialisierung",
["Rapid Killing"]="Schneller Tod",
["Rapid Recuperation"]="Rasche Erholung",
["Reckless Swings"]="Tollkühne Schwünge",
["Reckoning"]="Abrechnung",
["Redoubt"]="Verschanzen",
["Reflection"]="Reflexion",
["Relentless Strikes"]="Unerbittliche Stöße",
["Remorseless Attacks"]="Gnadenlose Angriffe",
["Rend and Tear"]="Beißen und Reißen",
["Renewed Hope"]="Erneuerte Hoffnung",
["Repentance"]="Buße",
["Resourcefulness"]="Einfallsreichtum",
["Restoration"]="Wiederherstellung",
["Restorative Totems"]="Regenerationstotems",
["Retribution"]="Vergeltung",
["Reverberation"]="Nachklingen",
["Reverence"]="Andacht",
["Riptide"]="Springflut",
["Ruin"]="Verderben",
["Ruthlessness"]="Skrupellosigkeit",
["Sacred Arbiter"]="Heiliger Richter",
["Sacred Duty"]="Heilige Pflicht",
["Sanctified Judgement"]="Gesegnetes Richturteil",
["Savage Fury"]="Ungezähmte Wut",
["Savage Strikes"]="Wilde Schläge",
["Scatter Shot"]="Streuschuss",
["Seal Fate"]="Schicksal besiegeln",
["Seal of Command"]="Siegel des Befehls",
["Searing Light"]="Sengendes Licht",
["Serrated Blades"]="Gezahnte Klingen",
["Setup"]="Reinlegen",
["Shadow Focus"]="Schattenfokus",
["Shadow Magic"]="Schattenmagie",
["Shadow Mastery"]="Schattenbeherrschung",
["Shadow Reach"]="Schattenreichweite",
["Shadow Weaving"]="Schattenwirken",
["Shadow and Flame"]="Schatten und Flamme",
["Shadowburn"]="Schattenbrand",
["Shadowform"]="Schattengestalt",
["Shamanistic Focus"]="Schamanistischer Fokus",
["Sharpened Claws"]="Geschärfte Klauen",
["Shatter"]="Zertrümmern",
["Shield Slam"]="Schildschlag",
["Shield Specialization"]="Schild-Spezialisierung",
["Shieldsworn"]="Schildgeschworen",
["Shifting Power"]="Machtverschiebung",
["Shredding Attacks"]="Schreddernde Angriffe",
["Silence"]="Stille",
["Silent Resolve"]="Schweigsame Entschlossenheit",
["Siphon Life"]="Lebensentzug",
["Sniper Shot"]="Heckenschützenschuss",
["Soul Harvest"]="Seelenernte",
["Soul Link"]="Seelenverbindung",
["Soul Siphon"]="Seelenentzug",
["Soul Warding"]="Seelenwehr",
["Spearing Strike"]="Aufspießender Stoß",
["Spell Warding"]="Zauberschutz",
["Spirit Bond"]="Geistbande",
["Spirit Tap"]="Willensentzug",
["Spirit Weapons"]="Waffen der Geister",
["Spirit of Redemption"]="Geist der Erlösung",
["Spiritual Focus"]="Spiritueller Fokus",
["Spiritual Guidance"]="Geistige Führung",
["Spiritual Healing"]="Spirituelle Heilung",
["Stoicism"]="Stoizismus",
["Stormstrike"]="Sturmschlag",
["Strider Kick"]="Streichertritt",
["Subtlety"]="Feingefühl",
["Summon Hawk"]="Falke beschwören",
["Suppression"]="Unterdrückung",
["Surefooted"]="Sicherer Stand",
["Survival"]="Überleben",
["Survival Tactics"]="Überlebenstaktik",
["Survivalist"]="Überlebenskünstler",
["Survivalist's Discipline"]="Disziplin des Überlebenskünstlers",
["Sweeping Strikes"]="Weitreichende Stöße",
["Swift Judgement"]="Schnelles Richturteil",
["Swiftmend"]="Rasche Heilung",
["Templar's Bulwark"]="Bollwerk des Templers",
["Thick Hide"]="Dickes Fell",
["Thundering Strikes"]="Donnernde Stöße",
["Tidal Focus"]="Gezeitenfokus",
["Tidal Mastery"]="Gezeitenbeherrschung",
["Totemic Focus"]="Totemfokus",
["Toughness"]="Zähigkeit",
["Tranquil Spirit"]="Gelassener Geist",
["Trial by Fire"]="Feuerprobe",
["Trueshot Aura"]="Aura des Volltreffers",
["Twilight Focus"]="Zwielichtfokus",
["Twin Disciplines"]="Zwillingsdisziplinen",
["Two-Handed Weapon Specialization"]="Zweihandwaffen-Spezialisierung",
["Unbridled Wrath"]="Entfesselter Zorn",
["Unholy Power"]="Unheilige Macht",
["Unleashed Fury"]="Entfesselter Zorn",
["Unsealed Wrath"]="Entfesselter Zorn",
["Unyielding Faith"]="Unumstößlicher Glaube",
["Vampiric Embrace"]="Vampirumarmung",
["Vanguard"]="Frontkämpfer",
["Vengeance"]="Rache",
["Venom"]="Toxin",
["Vigor"]="Lebenskraft",
["Vile Poisons"]="Üble Gifte",
["Vindication"]="Rechtschaffene Schwächung",
["Wand Specialization"]="Zauberstab-Spezialisierung",
["Water Shield"]="Wasserschild",
["Weapon Expertise"]="Waffenexperte",
["Weaponmaster"]="Waffenmeister",
["Wild Growth"]="Wildwuchs",
["Winter's Chill"]="Winterkälte",
["Wrack"]="Zermürben",
}]],
frFR = [[return {
["Accelerant"]="Empressement",
["Adrenaline Rush"]="Poussée d'adrénaline",
["Aftermath"]="Conséquences",
["Aggression"]="Agressivité",
["Agonizing Flames"]="Flammes déchirantes",
["Amplify Curse"]="Malédiction amplifiée",
["Ancestral Healing"]="Guérison des anciens",
["Ancestral Knowledge"]="Connaissance ancestrale",
["Anger Management"]="Maîtrise de la Rage",
["Arcane Blast"]="Déflagration des arcanes",
["Arcane Concentration"]="Concentration des arcanes",
["Arcane Geometry"]="Géométrie des arcanes",
["Arcane Impact"]="Impact des arcanes",
["Arcane Instability"]="Instabilité des arcanes",
["Arcane Meditation"]="Méditation des arcanes",
["Arcane Mind"]="Esprit des arcanes",
["Arcane Power"]="Pouvoir des arcanes",
["Arcane Resilience"]="Résistance des arcanes",
["Arcane Shielding"]="Sauvegarde des arcanes",
["Arcane Subtlety"]="Subtilité des arcanes",
["Arcane Wrath"]="Colère des arcanes",
["Arctic Reach"]="Allonge arctique",
["Arms"]="Armes",
["Assassination"]="Assassinat",
["Balance"]="Equilibre",
["Bane"]="Fléau",
["Bane of Havoc"]="Plaie de tumulte",
["Beast Mastery"]="Maîtrise des bêtes",
["Benediction"]="Bénédiction",
["Bestial Discipline"]="Discipline bestiale",
["Bestial Swiftness"]="Rapidité bestiale",
["Bestial Wrath"]="Courroux bestial",
["Blackout"]="Aveuglement",
["Blade Flurry"]="Déluge de lames",
["Blast Wave"]="Vague explosive",
["Blessed Recovery"]="Rétablissement béni",
["Blood Craze"]="Folie sanguinaire",
["Blood Frenzy"]="Frénésie sanglante",
["Bloodthirst"]="Sanguinaire",
["Bloodthrill"]="Exaltation sanguinaire",
["Booming Voice"]="Voix tonitruante",
["Boundless Light"]="Lumière illimitée",
["Brutal Impact"]="Impact brutal",
["Burning Soul"]="Ame ardente",
["Call of Flame"]="Appel des flammes",
["Call of Thunder"]="Appel de la foudre",
["Camouflage"]="Dissimulation",
["Careful Aim"]="Visée minutieuse",
["Cataclysm"]="Cataclysme",
["Champion of the Light"]="Champion de la lumière",
["Clever Traps"]="Pièges astucieux",
["Cold Blood"]="Sang froid",
["Cold Snap"]="Morsure du froid",
["Composure"]="Sang-froid",
["Concussion"]="Commotion",
["Concussion Blow"]="Bourrasque",
["Conflagrate"]="Conflagration",
["Consecrated Ground"]="Terre consacrée",
["Counterattack"]="Contre-attaque",
["Coup de Grace"]="Achèvement",
["Critical Mass"]="Masse critique",
["Cruelty"]="Cruauté",
["Curse of Exhaustion"]="Malédiction de fatigue",
["Dark Inspiration"]="Sombre inspiration",
["Darkness"]="Ténèbres",
["Deadly Aspects"]="Aspects mortels",
["Death Mark"]="Marque de mort",
["Death Wish"]="Souhait mortel",
["Decimation"]="Décimation",
["Deep Wounds"]="Blessures profondes",
["Defiance"]="Défi",
["Deflection"]="Déviation",
["Demonic Aegis"]="Égide démoniaque",
["Demonic Brand"]="Marque démoniaque",
["Demonic Embrace"]="Baiser démoniaque",
["Demonic Energies"]="Énergie démoniaque",
["Demonic Knowledge"]="Connaissance démoniaque",
["Demonic Pact"]="Pacte démoniaque",
["Demonic Sacrifice"]="Sacrifice démoniaque",
["Demonology"]="Démonologie",
["Destructive Reach"]="Allonge de destruction",
["Deterrence"]="Dissuasion",
["Devouring Contagion"]="Contagion dévorante",
["Dirty Deeds"]="Coups fourrés",
["Dirty Tricks"]="Coup tordu",
["Divine Aegis"]="Égide divine",
["Divine Favor"]="Faveur divine",
["Divine Fury"]="Fureur divine",
["Divine Intellect"]="Intelligence divine",
["Divine Precision"]="Précision divine",
["Divine Strength"]="Force divine",
["Dual Wield Specialization"]="Spécialisation Ambidextrie",
["Early Demise"]="Trépas prématuré",
["Earth's Grasp"]="Emprise de la terre",
["Earthbound"]="Lien terrestre",
["Eclipse"]="Éclipse",
["Efficiency"]="Efficacité",
["Efficient Strikes"]="Attaques optimisées",
["Elemental Alacrity"]="Empressement élémentaire",
["Elemental Combat"]="Combat élémentaire",
["Elemental Devastation"]="Dévastation élémentaire",
["Elemental Focus"]="Focalisation élémentaire",
["Elemental Fury"]="Fureur élémentaire",
["Elemental Reach"]="Allonge élémentaire",
["Elemental Warding"]="Protection contre les éléments",
["Elemental Weapons"]="Armes élémentaires",
["Elusiveness"]="Insaisissable",
["Endurance"]="Endurcissement",
["Endurance Training"]="Entraînement à l'Endurance",
["Enhancement"]="Amélioration",
["Enrage"]="Enrager",
["Entrapment"]="Piège",
["Expose Prey"]="Exposition de proie",
["Eye for an Eye"]="Oeil pour oeil",
["Eye of the Storm"]="Oeil du cyclone",
["Fel Concentration"]="Concentration corrompue",
["Fel Domination"]="Domination corrompue",
["Fel Vitality"]="Vitalité gangrenée",
["Feral Charge"]="Charge farouche",
["Feral Combat"]="Combat farouche",
["Feral Instinct"]="Instinct farouche",
["Feral Swiftness"]="Célérité farouche",
["Ferocity"]="Ferocité",
["Fingers of Frost"]="Doigts de givre",
["Fire"]="Feu",
["Fire Power"]="Puissance du feu",
["Fire and Brimstone"]="Feu et soufre",
["Flame Throwing"]="Jet de flammes",
["Flawless Execution"]="Exécution parfaite",
["Flurry"]="Rafale",
["Focused Fire"]="Feu focalisé",
["Focused Rage"]="Rage focalisée",
["Frenzy"]="Frénésie",
["Frost"]="Givre",
["Frost Channeling"]="Canalisation du givre",
["Frost Warding"]="Protection contre le Givre",
["Frostbite"]="Morsure de givre",
["Furious Precision"]="Précision furieuse",
["Furor"]="Fureur",
["Fury"]="Fureur",
["Genesis"]="Genèse",
["Ghostly Strike"]="Frappe fantomatique",
["Gift of Nature"]="Don de la Nature",
["Gore Drinker"]="Tripes désaltérantes",
["Grim Reach"]="Allonge sinistre",
["Guardian Totems"]="Totems gardiens",
["Guardian's Favor"]="Faveur du Gardien",
["Hack and Slash"]="Taillader et trancher",
["Hawk Eye"]="Oeil de faucon",
["Healing Focus"]="Focalisation des soins",
["Healing Light"]="Lumière guérisseuse",
["Healing Way"]="Flots de soins",
["Heart of the Wild"]="Cœur de fauve",
["Heating Up"]="Réchauffement",
["Heightened Senses"]="Sens amplifiés",
["Hemorrhage"]="Hémorragie",
["Holy"]="Sacré",
["Holy Conduit"]="Conduit sacré",
["Holy Nova"]="Nova sacrée",
["Holy Power"]="Puissance sacrée",
["Holy Precision"]="Précision sacrée",
["Holy Reach"]="Allonge du Sacré",
["Holy Shield"]="Bouclier sacré",
["Holy Shock"]="Horion sacré",
["Holy Specialization"]="Spécialisation (Sacré)",
["Ice Barrier"]="Barrière de glace",
["Ice Block"]="Bloc de glace",
["Ice Lance"]="Javelot de glace",
["Ice Shards"]="Eclats de glace",
["Ignite"]="Enflammer",
["Impale"]="Empaler",
["Improved Ambush"]="Embuscade améliorée",
["Improved Arcane Shot"]="Tir des arcanes amélioré",
["Improved Aspect of the Monkey"]="Aspect du singe amélioré",
["Improved Bane of Agony"]="Plaie d’agonie améliorée",
["Improved Berserker Rage"]="Rage berserker améliorée",
["Improved Blizzard"]="Blizzard amélioré",
["Improved Bloodrage"]="Rage sanguinaire améliorée",
["Improved Channeling"]="Canalisation améliorée",
["Improved Charge"]="Charge améliorée",
["Improved Concussive Shot"]="Trait de choc amélioré",
["Improved Cone of Cold"]="Cône de froid amélioré",
["Improved Corruption"]="Corruption améliorée",
["Improved Counterspell"]="Contresort amélioré",
["Improved Disarm"]="Désarmement amélioré",
["Improved Drains"]="Drains améliorés",
["Improved Entangling Roots"]="Sarments améliorés",
["Improved Execute"]="Exécution améliorée",
["Improved Expose Armor"]="Exposer l'armure amélioré",
["Improved Felhunter"]="Chasseur corrompu amélioré",
["Improved Fire Blast"]="Trait de feu amélioré",
["Improved Fire Ward"]="Gardien de feu amélioré",
["Improved Flamestrike"]="Choc de flammes amélioré",
["Improved Frost Nova"]="Nova de givre améliorée",
["Improved Frostbolt"]="Eclair de givre amélioré",
["Improved Ghost Wolf"]="Loup fantôme amélioré",
["Improved Gouge"]="Suriner amélioré",
["Improved Hammer of Justice"]="Marteau de la justice amélioré",
["Improved Hamstring"]="Brise-genou amélioré",
["Improved Healing"]="Soin amélioré",
["Improved Healing Wave"]="Vague de soins améliorée",
["Improved Health Funnel"]="Captation de vie améliorée",
["Improved Heroic Strike"]="Frappe héroïque améliorée",
["Improved Imp"]="Diablotin amélioré",
["Improved Inner Fire"]="Feu intérieur amélioré",
["Improved Intercept"]="Interception améliorée",
["Improved Judgement"]="Jugement amélioré",
["Improved Kick"]="Coup de pied amélioré",
["Improved Kidney Shot"]="Aiguillon perfide amélioré",
["Improved Life Tap"]="Connexion améliorée",
["Improved Lightning Shield"]="Bouclier de foudre amélioré",
["Improved Mana Burn"]="Brûlure de mana améliorée",
["Improved Mend Pet"]="Guérison du familier améliorée",
["Improved Mind Blast"]="Attaque mentale améliorée",
["Improved Mind Flay"]="Fouet mental amélioré",
["Improved Moonfire"]="Eclat lunaire amélioré",
["Improved Overpower"]="Fulgurance améliorée",
["Improved Poisons"]="Poisons améliorés",
["Improved Power Word: Shield"]="Mot de pouvoir : Bouclier amélioré",
["Improved Psychic Scream"]="Cri psychique amélioré",
["Improved Regrowth"]="Rétablissement amélioré",
["Improved Reincarnation"]="Réincarnation améliorée",
["Improved Rejuvenation"]="Récupération améliorée",
["Improved Rend"]="Pourfendre amélioré",
["Improved Renew"]="Rénovation améliorée",
["Improved Revenge"]="Vengeance améliorée",
["Improved Revive Pet"]="Ressusciter le familier amélioré",
["Improved Righteous Fury"]="Fureur vertueuse améliorée",
["Improved Sayaad"]="Sayaad amélioré",
["Improved Scorch"]="Brûlure améliorée",
["Improved Seals"]="Sceaux améliorés",
["Improved Shadow Bolt"]="Trait de l'ombre amélioré",
["Improved Shadow Word: Pain"]="Mot de l'ombre : Douleur amélioré",
["Improved Shield Bash"]="Coup de bouclier amélioré",
["Improved Shield Wall"]="Mur protecteur amélioré",
["Improved Slam"]="Heurtoir amélioré",
["Improved Slice and Dice"]="Débiter amélioré",
["Improved Sprint"]="Sprint amélioré",
["Improved Starfire"]="Feu stellaire amélioré",
["Improved Stings"]="Morsures et piqûres améliorées",
["Improved Stormstrike"]="Frappe-tempête amélioré",
["Improved Sunder Armor"]="Fracasser armure amélioré",
["Improved Tactical Mastery"]="Maîtrise tactique améliorée",
["Improved Thunder Clap"]="Coup de tonnerre amélioré",
["Improved Tracking"]="Pistage amélioré",
["Improved Tranquility"]="Tranquillité améliorée",
["Improved Voidwalker"]="Marcheur du Vide amélioré",
["Improved Whirlwind"]="Tourbillon amélioré",
["Improved Wing Clip"]="Coupure d'ailes améliorée",
["Improved Wrath"]="Colère améliorée",
["Incinerate"]="Incinérer",
["Incineration"]="Incinération",
["Infusion of Light"]="Imprégnation de lumière",
["Inner Focus"]="Focalisation améliorée",
["Insect Swarm"]="Essaim d'insectes",
["Intensity"]="Intensité",
["Iron Creed"]="Credo de fer",
["Iron Will"]="Volonté de fer",
["Lacerate"]="Lacérer",
["Lacerating Strikes"]="Frappes lacérantes",
["Last Stand"]="Dernier rempart",
["Leader of the Pack"]="Chef de la meute",
["Lethal Attacks"]="Attaques mortelles",
["Lethality"]="Mortalité",
["Light's Vigil"]="Vigile de Lumière",
["Lightning Mastery"]="Maîtrise de la foudre",
["Lightning Overload"]="Surcharge de foudre",
["Lightning Reflexes"]="Réflexes éclairs",
["Lingering Rage"]="Rage rémanente",
["Litany of Light"]="Litanie de Lumière",
["Living Spirit"]="Esprit vif",
["Lone Wolf"]="Loup solitaire",
["Maelstrom Weapon"]="Arme du Maelström",
["Magic Absorption"]="Absorption de magie",
["Malevolence"]="Malveillance",
["Mana Tide Totem"]="Totem de Vague de mana",
["Marksmanship"]="Précision",
["Martyrdom"]="Martyre",
["Master Demonologist"]="Maître démonologue",
["Master Summoner"]="Maître invocateur",
["Master of Deception"]="Maître des illusions",
["Master of Defense"]="Maîtrise de la défense",
["Master of Elements"]="Maître des éléments",
["Meditation"]="Méditation",
["Mental Agility"]="Sagacité",
["Mental Dexterity"]="Dextérité mentale",
["Mental Quickness"]="Rapidité mentale",
["Mental Strength"]="Force mentale",
["Mind Flay"]="Fouet mental",
["Mindfulness"]="Pleine conscience",
["Missile Barrage"]="Barrage de projectiles",
["Molten Skin"]="Peau de la fournaise",
["Moonfury"]="Fureur lunaire",
["Moonglow"]="Lueur de la lune",
["Moonkin Form"]="Forme de sélénien",
["Mortal Shots"]="Coups mortels",
["Mortal Strike"]="Frappe mortelle",
["Mutilate"]="Estropier",
["Natural Grace"]="Grâce naturelle",
["Natural Instinct"]="Instinct naturel",
["Natural Reaction"]="Réaction naturelle",
["Natural Shapeshifter"]="Changeforme naturel",
["Naturalist"]="Naturaliste",
["Nature's Focus"]="Focalisation de la nature",
["Nature's Grace"]="Grâce de la nature",
["Nature's Majesty"]="Majesté de la nature",
["Nature's Reach"]="Allonge de la Nature",
["Nature's Splendor"]="Splendeur de la nature",
["Nature's Swiftness"]="Rapidité de la nature",
["Nightfall"]="Crépuscule",
["Oath of Light"]="Serment de lumière",
["Opportunity"]="Opportunité",
["Overgrowth"]="Lacis",
["Pandemic"]="Pandémie",
["Pathfinding"]="Science des chemins",
["Penance"]="Pénitence",
["Permafrost"]="Gel prolongé",
["Piercing Howl"]="Hurlement perçant",
["Power Infusion"]="Infusion de puissance",
["Power in Light"]="Puissance de la Lumière",
["Prayer of Mending"]="Prière de guérison",
["Precision"]="Précision",
["Predator's Edge"]="Tranchant de prédateur",
["Predatory Strikes"]="Frappes de prédateur",
["Premeditation"]="Préméditation",
["Preparation"]="Préparation",
["Presence of Mind"]="Présence spirituelle",
["Primal Bite"]="Morsure primordiale",
["Puncturing Wounds"]="Blessures transperçantes",
["Purifying Power"]="Puissance purifiante",
["Pursuit of Justice"]="Poursuite de la justice",
["Pyroblast"]="Explosion pyrotechnique",
["Pyroclasm"]="Pyroclasme",
["Quick Getaway"]="Fuite rapide",
["Rage of the Farseer"]="Rage long-voyante",
["Ranged Weapon Specialization"]="Spécialisation Armes à distance",
["Rapid Killing"]="Tueur rapide",
["Rapid Recuperation"]="Recouvrement rapide",
["Reckless Swings"]="Frappes téméraires",
["Reckoning"]="Rétribution",
["Redoubt"]="Redoute",
["Reflection"]="Renvoi",
["Relentless Strikes"]="Frappes implacables",
["Remorseless Attacks"]="Attaques impitoyables",
["Rend and Tear"]="Pourfendre et déchirer",
["Renewed Hope"]="Regain d’espoir",
["Repentance"]="Repentir",
["Resourcefulness"]="Ingéniosité",
["Restoration"]="Restauration",
["Restorative Totems"]="Totems de restauration",
["Retribution"]="Vindicte",
["Reverberation"]="Réverbération",
["Reverence"]="Révérence",
["Riptide"]="Remous",
["Ruin"]="Ruine",
["Ruthlessness"]="Némésis",
["Sacred Arbiter"]="Sentence sacrée",
["Sacred Duty"]="Devoir sacré",
["Sanctified Judgement"]="Jugement sanctifié",
["Savage Fury"]="Furie sauvage",
["Savage Strikes"]="Frappes sauvages",
["Scatter Shot"]="Flèche de dispersion",
["Seal Fate"]="Scelle le destin",
["Seal of Command"]="Sceau d'autorité",
["Searing Light"]="Lumière incendiaire",
["Serrated Blades"]="Lames dentelées",
["Setup"]="Préparatifs",
["Shadow Focus"]="Focalisation de l'ombre",
["Shadow Magic"]="Magie de l'ombre",
["Shadow Mastery"]="Maîtrise de l'ombre",
["Shadow Reach"]="Allonge de l'Ombre",
["Shadow Weaving"]="Tissage de l'ombre",
["Shadow and Flame"]="Ombre et flammes",
["Shadowburn"]="Brûlure de l'ombre",
["Shadowform"]="Forme d'Ombre",
["Shamanistic Focus"]="Focalisation chamanique",
["Sharpened Claws"]="Griffes aiguisées",
["Shatter"]="Fracasser",
["Shield Slam"]="Heurt de bouclier",
["Shield Specialization"]="Spécialisation Bouclier",
["Shieldsworn"]="Serment du bouclier",
["Shifting Power"]="Puissance fluctuante",
["Shredding Attacks"]="Attaques lacérantes",
["Silent Resolve"]="Résolution silencieuse",
["Siphon Life"]="Siphon de vie",
["Sniper Shot"]="Tir de précision",
["Soul Harvest"]="Récolte d’âmes",
["Soul Link"]="Lien spirituel",
["Soul Siphon"]="Siphon d’âme",
["Soul Warding"]="Protection de l’âme",
["Spearing Strike"]="Frappe transperçante",
["Spell Warding"]="Protection contre les sorts",
["Spirit Bond"]="Engagement spirituel",
["Spirit Tap"]="Connexion spirituelle",
["Spirit Weapons"]="Armes spirituelles",
["Spirit of Redemption"]="Esprit de rédemption",
["Spiritual Focus"]="Focalisation spirituelle",
["Spiritual Guidance"]="Direction spirituelle",
["Spiritual Healing"]="Soins spirituels",
["Stoicism"]="Stoïcisme",
["Stormstrike"]="Courroux naturel",
["Strider Kick"]="Coup de trotteur",
["Subtlety"]="Finesse",
["Summon Hawk"]="Invocation de faucon",
["Surefooted"]="Pied sûr",
["Survival"]="Survie",
["Survival Tactics"]="Tactique de survie",
["Survivalist"]="Survivant",
["Survivalist's Discipline"]="Discipline de survivaliste",
["Sweeping Strikes"]="Attaques circulaires",
["Swift Judgement"]="Jugement rapide",
["Swiftmend"]="Prompte guérison",
["Templar's Bulwark"]="Rempart de templier",
["Thick Hide"]="Peau épaisse",
["Thundering Strikes"]="Frappe foudroyante",
["Tidal Focus"]="Focalisation des flots",
["Tidal Mastery"]="Maîtrise des flots",
["Totemic Focus"]="Focalisation totémique",
["Toughness"]="Résistance",
["Tranquil Spirit"]="Tranquillité de l'esprit",
["Trial by Fire"]="Épreuve du feu",
["Trueshot Aura"]="Aura de précision",
["Twilight Focus"]="Concentration crépusculaire",
["Twin Disciplines"]="Disciplines jumelles",
["Two-Handed Weapon Specialization"]="Spécialisation Arme 2M",
["Unbridled Wrath"]="Colère déchaînée",
["Unholy Power"]="Puissance impie",
["Unleashed Fury"]="Fureur libérée",
["Unsealed Wrath"]="Courroux descellé",
["Unyielding Faith"]="Foi inflexible",
["Vampiric Embrace"]="Etreinte vampirique",
["Vanguard"]="Avant-garde",
["Venom"]="Toxine",
["Vigor"]="Vigueur",
["Vile Poisons"]="Poisons abominables",
["Vindication"]="Justification",
["Wand Specialization"]="Spécialisation Baguette",
["Water Shield"]="Bouclier d’eau",
["Weapon Expertise"]="Expertise en armes",
["Weaponmaster"]="Maître d’armes",
["Wild Growth"]="Croissance sauvage",
["Winter's Chill"]="Froid hivernal",
["Wrack"]="Calvaire",
}]],
esES = [[return {
["Accelerant"]="Acelerante",
["Adrenaline Rush"]="Subidón de adrenalina",
["Affliction"]="Aflicción",
["Aftermath"]="Secuelas",
["Aggression"]="Agresión",
["Agonizing Flames"]="Llamas agonizantes",
["Amplify Curse"]="Amplificar maldición",
["Ancestral Healing"]="Curación ancestral",
["Ancestral Knowledge"]="Conocimiento ancestral",
["Anger Management"]="Control de furia",
["Anticipation"]="Anticipación",
["Arcane"]="Arcano",
["Arcane Blast"]="Explosión Arcana",
["Arcane Concentration"]="Concentración Arcana",
["Arcane Geometry"]="Geometría Arcana",
["Arcane Impact"]="Impacto Arcano",
["Arcane Instability"]="Inestabilidad Arcana",
["Arcane Meditation"]="Meditación Arcana",
["Arcane Mind"]="Mente Arcana",
["Arcane Power"]="Poder Arcano",
["Arcane Resilience"]="Recuperación Arcana",
["Arcane Shielding"]="Protección Arcana",
["Arcane Subtlety"]="Sutileza Arcana",
["Arcane Wrath"]="Cólera Arcana",
["Arctic Reach"]="Alcance ártico",
["Arms"]="Armas",
["Assassination"]="Asesinato",
["Balance"]="Equilibrio",
["Bane"]="Aterrar",
["Bane of Havoc"]="Terror de caos",
["Barrage"]="Aluvión",
["Bastion"]="Bastión",
["Beast Mastery"]="Dominio de bestias",
["Benediction"]="Oración",
["Bestial Discipline"]="Disciplina de bestias",
["Bestial Swiftness"]="Rapidez de bestias",
["Bestial Wrath"]="Ira de bestias",
["Blackout"]="Desmayo",
["Blade Flurry"]="Ráfaga con espada",
["Blast Wave"]="Ola explosiva",
["Blessed Recovery"]="Recuperación bendita",
["Blood Craze"]="Manía sangrienta",
["Blood Frenzy"]="Frenesí sangriento",
["Bloodthirst"]="Sed de sangre",
["Bloodthrill"]="Fragor de la sangre",
["Booming Voice"]="Voz retumbante",
["Boundless Light"]="Luz sin límites",
["Brutal Impact"]="Impacto brutal",
["Burning Soul"]="Alma ardiente",
["Call of Flame"]="Llamada de la llama",
["Call of Thunder"]="Llamada del trueno",
["Camouflage"]="Camuflaje",
["Careful Aim"]="Afinar la puntería",
["Cataclysm"]="Cataclismo",
["Champion of the Light"]="Campeón de la Luz",
["Clever Traps"]="Trampas inteligentes",
["Cold Blood"]="Sangre fría",
["Cold Snap"]="Mordedura helada",
["Combat"]="Combate",
["Combustion"]="Combustión",
["Composure"]="Compostura",
["Concussion"]="Concusión",
["Concussion Blow"]="Golpe de concusión",
["Conflagrate"]="Conflagrar",
["Consecrated Ground"]="Suelo consagrado",
["Convection"]="Convección",
["Conviction"]="Convicción",
["Counterattack"]="Contraataque",
["Coup de Grace"]="Golpe de gracia",
["Critical Mass"]="Masa crítica",
["Cruelty"]="Crueldad",
["Curse of Exhaustion"]="Maldición de agotamiento",
["Dark Inspiration"]="Inspiración macabra",
["Darkness"]="Oscuridad",
["Deadly Aspects"]="Aspectos letales",
["Death Mark"]="Marca de muerte",
["Death Wish"]="Deseo de la Muerte",
["Decimation"]="Exterminio",
["Deep Wounds"]="Heridas profundas",
["Defiance"]="Desafío",
["Deflection"]="Desvío",
["Demonic Aegis"]="Égida demoníaca",
["Demonic Brand"]="Marca demoníaca",
["Demonic Embrace"]="Abrazo demoníaco",
["Demonic Energies"]="Energías demoníacas",
["Demonic Knowledge"]="Conocimiento demoníaco",
["Demonic Pact"]="Pacto demoníaco",
["Demonic Sacrifice"]="Sacrificio demoníaco",
["Demonology"]="Demonología",
["Destruction"]="Destrucción",
["Destructive Reach"]="Alcance destructivo",
["Deterrence"]="Disuasión",
["Devouring Contagion"]="Contagio devorador",
["Dirty Deeds"]="Trabajos sucios",
["Dirty Tricks"]="Jugarretas",
["Discipline"]="Disciplina",
["Divine Aegis"]="Égida divina",
["Divine Favor"]="Favor divino",
["Divine Fury"]="Furia divina",
["Divine Intellect"]="Intelecto divino",
["Divine Precision"]="Precisión divina",
["Divine Strength"]="Fuerza divina",
["Dual Wield Specialization"]="Especialización en doble empuñadura",
["Early Demise"]="Muerte prematura",
["Earth's Grasp"]="Garra de la Tierra",
["Earthbound"]="Vinculado a la tierra",
["Efficiency"]="Eficacia",
["Efficient Strikes"]="Golpes eficientes",
["Elemental Alacrity"]="Prontitud elemental",
["Elemental Combat"]="Combate elemental",
["Elemental Devastation"]="Devastación elemental",
["Elemental Focus"]="Enfoque elemental",
["Elemental Fury"]="Furia elemental",
["Elemental Reach"]="Alcance elemental",
["Elemental Warding"]="Custodia elemental",
["Elemental Weapons"]="Armas elementales",
["Elusiveness"]="Elusión",
["Endurance"]="Robustez",
["Endurance Training"]="Entrenamiento en aguante",
["Enhancement"]="Mejora",
["Enrage"]="Enfurecer",
["Entrapment"]="Atrapamiento",
["Expose Prey"]="Exponer presa",
["Eye for an Eye"]="Ojo por ojo",
["Eye of the Storm"]="Ojo de la tormenta",
["Fel Concentration"]="Concentración vil",
["Fel Domination"]="Dominio de lo maldito",
["Fel Vitality"]="Vitalidad vil",
["Feral Charge"]="Carga feral",
["Feral Combat"]="Combate feral",
["Feral Instinct"]="Instinto feral",
["Feral Swiftness"]="Presteza feral",
["Ferocity"]="Ferocidad",
["Fingers of Frost"]="Dedos de Escarcha",
["Fire"]="Fuego",
["Fire Power"]="Poder de Fuego",
["Fire and Brimstone"]="Fuego y azufre",
["Flame Throwing"]="Lanzallamas",
["Flawless Execution"]="Ejecución impecable",
["Flurry"]="Aluvión",
["Focused Fire"]="Fuego enfocado",
["Focused Rage"]="Ira enfocada",
["Frenzy"]="Frenesí",
["Frost"]="Escarcha",
["Frost Channeling"]="Canalización de Escarcha",
["Frost Warding"]="Custodia de Escarcha",
["Frostbite"]="Mordiescarcha",
["Furious Precision"]="Precisión furiosa",
["Fury"]="Furia",
["Genesis"]="Génesis",
["Ghostly Strike"]="Golpe fantasmal",
["Gift of Nature"]="Regalo de la Naturaleza",
["Gore Drinker"]="Bebedor de entrañas",
["Grim Reach"]="Alcance macabro",
["Guardian Totems"]="Tótems del Guardián",
["Guardian's Favor"]="Favor del Guardián",
["Hack and Slash"]="Cortar y rebanar",
["Hawk Eye"]="Ojo de águila",
["Healing Focus"]="Enfoque curativo",
["Healing Light"]="Luz curativa",
["Healing Way"]="Forma curativa",
["Heart of the Wild"]="Corazón de lo Salvaje",
["Heating Up"]="Calentamiento",
["Heightened Senses"]="Sentidos agudizados",
["Hemorrhage"]="Hemorragia",
["Holy"]="Sagrado",
["Holy Conduit"]="Conducto Sagrado",
["Holy Nova"]="Nova Sagrada",
["Holy Power"]="Poder Sagrado",
["Holy Precision"]="Precisión Sagrada",
["Holy Reach"]="Alcance Sagrado",
["Holy Shield"]="Escudo Sagrado",
["Holy Shock"]="Choque Sagrado",
["Holy Specialization"]="Especialización Sagrada",
["Ice Barrier"]="Barrera de hielo",
["Ice Block"]="Bloqueo de hielo",
["Ice Lance"]="Lanza de hielo",
["Ice Shards"]="Fragmentos de hielo",
["Ignite"]="Ignición",
["Illumination"]="Iluminación",
["Impact"]="Impacto",
["Impale"]="Clavar",
["Improved Ambush"]="Emboscada mejorada",
["Improved Arcane Shot"]="Disparo Arcano mejorado",
["Improved Aspect of the Monkey"]="Aspecto del Mono mejorado",
["Improved Bane of Agony"]="Terror de agonía mejorado",
["Improved Berserker Rage"]="Ira rabiosa mejorada",
["Improved Blizzard"]="Ventisca mejorada",
["Improved Bloodrage"]="Sanguinario mejorado",
["Improved Channeling"]="Canalización mejorada",
["Improved Charge"]="Embestir mejorado",
["Improved Concussive Shot"]="Disparo de concusión mejorado",
["Improved Cone of Cold"]="Cono de frío mejorado",
["Improved Corruption"]="Corrupción mejorado",
["Improved Counterspell"]="Contrahechizo mejorado",
["Improved Disarm"]="Desarmar mejorado",
["Improved Drains"]="Drenajes mejorados",
["Improved Entangling Roots"]="Enredaderas",
["Improved Execute"]="Ejecutar mejorado",
["Improved Expose Armor"]="Exponer armadura mejorado",
["Improved Felhunter"]="Manáfago mejorado",
["Improved Fire Blast"]="Explosión de Fuego mejorada",
["Improved Fire Ward"]="Custodia de Fuego mejorada",
["Improved Flamestrike"]="Fogonazo mejorado",
["Improved Frost Nova"]="Nova de Escarcha mejorada",
["Improved Frostbolt"]="Descarga de Escarcha mejorada",
["Improved Ghost Wolf"]="Lobo fantasmal mejorado",
["Improved Gouge"]="Incapacitación mejorada",
["Improved Hammer of Justice"]="Martillo de justicia mejorado",
["Improved Hamstring"]="Seccionar mejorado",
["Improved Healing"]="Curación mejorada",
["Improved Healing Wave"]="Onda de curación mejorada",
["Improved Health Funnel"]="Cauce de salud mejorado",
["Improved Heroic Strike"]="Golpe heroico mejorado",
["Improved Imp"]="Diablillo mejorado",
["Improved Inner Fire"]="Fuego interno mejorado",
["Improved Intercept"]="Intercepción mejorada",
["Improved Judgement"]="Sentencia mejorada",
["Improved Kick"]="Patada mejorada",
["Improved Kidney Shot"]="Golpe a los riñones mejorado",
["Improved Life Tap"]="Transfusión de vida mejorada",
["Improved Lightning Shield"]="Escudo de relámpagos mejorado",
["Improved Mana Burn"]="Quemar maná mejorado",
["Improved Mend Pet"]="Sanar mascota mejorado",
["Improved Mind Blast"]="Explosión mental mejorada",
["Improved Mind Flay"]="Tortura mental mejorada",
["Improved Moonfire"]="Fuegolunar mejorado",
["Improved Overpower"]="Abrumar mejorado",
["Improved Poisons"]="Venenos mejorados",
["Improved Power Word: Shield"]="Poder de la palabra mejorado: escudo",
["Improved Psychic Scream"]="Alarido psíquico mejorado",
["Improved Regrowth"]="Recrecimiento mejorado",
["Improved Reincarnation"]="Reencarnación mejorada",
["Improved Rejuvenation"]="Rejuvenecimiento mejorado",
["Improved Rend"]="Desgarrar mejorado",
["Improved Renew"]="Renovar mejorado",
["Improved Revenge"]="Revancha mejorada",
["Improved Revive Pet"]="Revivir mascota mejorado",
["Improved Righteous Fury"]="Furia justa mejorada",
["Improved Sayaad"]="Sayaad mejorado",
["Improved Scorch"]="Chamuscar mejorado",
["Improved Seals"]="Sellos mejorados",
["Improved Shadow Bolt"]="Descarga de Sombras mejorada",
["Improved Shadow Word: Pain"]="Palabra de las Sombras: dolor mejorada",
["Improved Shield Bash"]="Azote de escudo mejorado",
["Improved Shield Wall"]="Muro de escudo mejorado",
["Improved Slam"]="Embate mejorado",
["Improved Slice and Dice"]="Hacer picadillo mejorado",
["Improved Sprint"]="Correr mejorado",
["Improved Starfire"]="Fuego estelar mejorado",
["Improved Stings"]="Picaduras mejoradas",
["Improved Stormstrike"]="Golpe de tormenta mejorado",
["Improved Sunder Armor"]="Hender armadura mejorado",
["Improved Tactical Mastery"]="Maestría táctica mejorada",
["Improved Thunder Clap"]="Trueno mejorado",
["Improved Tracking"]="Rastreo mejorado",
["Improved Tranquility"]="Tranquilidad mejorada",
["Improved Voidwalker"]="Abisario mejorado",
["Improved Whirlwind"]="Torbellino mejorado",
["Improved Wing Clip"]="Cortar alas mejorado",
["Improved Wrath"]="Cólera mejorada",
["Incinerate"]="Incinerar",
["Incineration"]="Incineración",
["Infusion of Light"]="Infusión de Luz",
["Initiative"]="Iniciativa",
["Inner Focus"]="Enfoque interno",
["Insect Swarm"]="Enjambre de insectos",
["Inspiration"]="Inspiración",
["Intensity"]="Intensidad",
["Intimidation"]="Intimidación",
["Iron Creed"]="Credo férreo",
["Iron Will"]="Voluntad férrea",
["Lacerate"]="Lacerar",
["Lacerating Strikes"]="Golpes lacerantes",
["Last Stand"]="Última posición",
["Leader of the Pack"]="Líder de la manada",
["Lethal Attacks"]="Ataques letales",
["Lethality"]="Letalidad",
["Light's Vigil"]="Vigilia de la Luz",
["Lightning Mastery"]="Maestría de Relámpago",
["Lightning Overload"]="Sobrecarga de relámpagos",
["Lightning Reflexes"]="Reflejos de relámpago",
["Lingering Rage"]="Ira persistente",
["Litany of Light"]="Letanía de la Luz",
["Living Spirit"]="Espíritu vivo",
["Lone Wolf"]="Lobo solitario",
["Maelstrom Weapon"]="Arma vorágine",
["Magic Absorption"]="Absorción mágica",
["Malevolence"]="Malevolencia",
["Malice"]="Maldad",
["Mana Tide Totem"]="Tótem de marea de maná",
["Marksmanship"]="Puntería",
["Martyrdom"]="Martirio",
["Master Demonologist"]="Maestro demonogista",
["Master Summoner"]="Maestro invocador",
["Master of Deception"]="Maestro de la decepción",
["Master of Defense"]="Maestro de defensa",
["Master of Elements"]="Maestro de los elementos",
["Meditation"]="Meditación",
["Mental Agility"]="Agilidad mental",
["Mental Dexterity"]="Maña mental",
["Mental Quickness"]="Presura mental",
["Mental Strength"]="Fuerza mental",
["Mind Flay"]="Despelleje mental",
["Mindfulness"]="Conciencia",
["Missile Barrage"]="Tromba de misiles",
["Molten Skin"]="Piel de arrabio",
["Moonfury"]="Furia de luna",
["Moonglow"]="Brillo lunar",
["Moonkin Form"]="Forma de lechúcico lunar",
["Mortal Shots"]="Disparos mortales",
["Mortal Strike"]="Golpe mortal",
["Mutilate"]="Mutilar",
["Natural Grace"]="Gracia natural",
["Natural Instinct"]="Instinto natural",
["Natural Reaction"]="Reacción natural",
["Natural Shapeshifter"]="Metamorfosis natural",
["Naturalist"]="Naturalista",
["Nature's Focus"]="Enfoque de la naturaleza",
["Nature's Grace"]="Gracia de la naturaleza",
["Nature's Majesty"]="Majestuosidad de la naturaleza",
["Nature's Reach"]="Alcance de la naturaleza",
["Nature's Splendor"]="Esplendor de la naturaleza",
["Nature's Swiftness"]="Rapidez de la Naturaleza",
["Nightfall"]="Ocaso",
["Oath of Light"]="Juramento de luz",
["Opportunity"]="Oportunidad",
["Overgrowth"]="Sobrecrecimiento",
["Pandemic"]="Pandemia",
["Pathfinding"]="Encontrar camino",
["Penance"]="Penitencia",
["Permafrost"]="Escarcha permanente",
["Piercing Howl"]="Aullido penetrante",
["Power Infusion"]="Infusión de poder",
["Power in Light"]="Poder en la Luz",
["Prayer of Mending"]="Rezo de alivio",
["Precision"]="Precisión",
["Predator's Edge"]="Filo de depredador",
["Predatory Strikes"]="Golpes depredadores",
["Premeditation"]="Premeditación",
["Preparation"]="Preparación",
["Presence of Mind"]="Presencia mental",
["Primal Bite"]="Mordisco primigenio",
["Protection"]="Protección",
["Puncturing Wounds"]="Heridas punzantes",
["Purification"]="Purificación",
["Purifying Power"]="Poder purificador",
["Pursuit of Justice"]="Búsqueda de justicia",
["Pyroblast"]="Piroexplosión",
["Pyroclasm"]="Piroclasma",
["Quick Getaway"]="Evasión rápida",
["Rage of the Farseer"]="Ira del clarividente",
["Ranged Weapon Specialization"]="Especialización en armas a distancia",
["Rapid Killing"]="Matanza rápida",
["Rapid Recuperation"]="Recuperación rápida",
["Reckless Swings"]="Golpes temerarios",
["Reckoning"]="La hora de la verdad",
["Redoubt"]="Baluarte",
["Reflection"]="Refracción",
["Relentless Strikes"]="Golpes despiadados",
["Remorseless Attacks"]="Ataques implacables",
["Rend and Tear"]="Desgarrar y rasgar",
["Renewed Hope"]="Esperanza renovada",
["Repentance"]="Arrepentimiento",
["Resourcefulness"]="Ingenio",
["Restoration"]="Recuperación",
["Restorative Totems"]="Tótens restauradores",
["Retribution"]="Reprensión",
["Reverberation"]="Reverberación",
["Reverence"]="Reverencia",
["Riposte"]="Estocada",
["Riptide"]="Mareas vivas",
["Ruin"]="Ruina",
["Ruthlessness"]="Crueldad",
["Sacred Arbiter"]="Enjuiciador Sagrado",
["Sacred Duty"]="Deber sagrado",
["Sanctified Judgement"]="Sentencia santificada",
["Savage Fury"]="Furia salvaje",
["Savage Strikes"]="Golpes salvajes",
["Scatter Shot"]="Disparo disperso",
["Seal Fate"]="Sello del destino",
["Seal of Command"]="Sello de orden",
["Searing Light"]="Luz abrasadora",
["Serrated Blades"]="Espadas dentadas",
["Setup"]="Establecer",
["Shadow Focus"]="Enfoque de las Sombras",
["Shadow Magic"]="Magia sombría",
["Shadow Mastery"]="Maestría de las Sombras",
["Shadow Reach"]="Alcance de las Sombras",
["Shadow Weaving"]="Tejido de las Sombras",
["Shadow and Flame"]="Sombras y llamas",
["Shadowburn"]="Quemadura de las Sombras",
["Shadowform"]="Forma de las Sombras",
["Shamanistic Focus"]="Enfoque chamanístico",
["Sharpened Claws"]="Garras afiladas",
["Shatter"]="Trizar",
["Shield Slam"]="Embate con escudo",
["Shield Specialization"]="Especialización en escudos",
["Shieldsworn"]="Juramento de escudo",
["Shifting Power"]="Poder cambiante",
["Shredding Attacks"]="Ataques trituradores",
["Silence"]="Silencio",
["Silent Resolve"]="Resolución silenciosa",
["Siphon Life"]="Succionar vida",
["Sniper Shot"]="Disparo de francotirador",
["Soul Harvest"]="Cosecha de almas",
["Soul Link"]="Vínculo de alma",
["Soul Siphon"]="Succión de alma",
["Soul Warding"]="Amparo de alma",
["Spearing Strike"]="Lanzazo",
["Spell Warding"]="Custodia de hechizos",
["Spirit Bond"]="Vínculo de espíritu",
["Spirit Tap"]="Transfusión de espíritu",
["Spirit Weapons"]="Armas de espíritu",
["Spirit of Redemption"]="Espíritu de redencción",
["Spiritual Focus"]="Enfoque espiritual",
["Spiritual Guidance"]="Guía espiritual",
["Spiritual Healing"]="Curación espiritual",
["Stoicism"]="Estoicismo",
["Stormstrike"]="Golpe de tormenta",
["Strider Kick"]="Patada de zancudo",
["Subtlety"]="Sutileza",
["Summon Hawk"]="Invocar halcón",
["Suppression"]="Supresión",
["Surefooted"]="Pies de plomo",
["Survival"]="Supervivencia",
["Survival Tactics"]="Tácticas de supervivencia",
["Survivalist"]="Sobrevividor",
["Survivalist's Discipline"]="Disciplina de superviviente",
["Sweeping Strikes"]="Golpes de barrido",
["Swift Judgement"]="Juicio presto",
["Swiftmend"]="Arreglo rápido",
["Templar's Bulwark"]="Baluarte de templario",
["Thick Hide"]="Pellejo grueso",
["Thundering Strikes"]="Golpes de trueno",
["Tidal Focus"]="Enfoque de las mareas",
["Tidal Mastery"]="Maestría de las mareas",
["Totemic Focus"]="Enfoque totémico",
["Toughness"]="Dureza",
["Tranquil Spirit"]="Espíritu sosegado",
["Trial by Fire"]="Prueba de fuego",
["Trueshot Aura"]="Aura de disparo certero",
["Twilight Focus"]="Enfoque crepuscular",
["Twin Disciplines"]="Disciplinas gemelas",
["Two-Handed Weapon Specialization"]="Especialización en armas de dos manos",
["Unbridled Wrath"]="Cólera desbocada",
["Unholy Power"]="Poder profano",
["Unleashed Fury"]="Furia desatada",
["Unsealed Wrath"]="Cólera desellada",
["Unyielding Faith"]="Fe implacable",
["Vampiric Embrace"]="Unirse a vampírica",
["Vanguard"]="Vanguardia",
["Vengeance"]="Venganza",
["Venom"]="Veneno",
["Vile Poisons"]="Venenos inmundos",
["Vindication"]="Reivindicación",
["Wand Specialization"]="Especialización en varitas",
["Water Shield"]="Escudo de agua",
["Weapon Expertise"]="Experiencia con armas",
["Weaponmaster"]="Maestro de armas",
["Wild Growth"]="Crecimiento salvaje",
["Winter's Chill"]="Escalofrío del invierno",
["Wrack"]="Arruinar",
}]],
esMX = [[return {
["Accelerant"]="Acelerante",
["Adrenaline Rush"]="Subidón de adrenalina",
["Affliction"]="Aflicción",
["Aftermath"]="Secuelas",
["Aggression"]="Agresión",
["Agonizing Flames"]="Llamas agonizantes",
["Amplify Curse"]="Amplificar maldición",
["Ancestral Healing"]="Sanación ancestral",
["Ancestral Knowledge"]="Conocimiento ancestral",
["Anger Management"]="Control de inquina",
["Anticipation"]="Anticipación",
["Arcane"]="Arcano",
["Arcane Blast"]="Explosión Arcana",
["Arcane Concentration"]="Concentración Arcana",
["Arcane Geometry"]="Geometría Arcana",
["Arcane Impact"]="Explosión arcana mejorada",
["Arcane Instability"]="Inestabilidad Arcana",
["Arcane Meditation"]="Meditación Arcana",
["Arcane Mind"]="Mente Arcana",
["Arcane Power"]="Poder Arcano",
["Arcane Resilience"]="Temple Arcano",
["Arcane Shielding"]="Protección Arcana",
["Arcane Subtlety"]="Sutileza Arcana",
["Arcane Wrath"]="Cólera arcana",
["Arctic Reach"]="Alcance ártico",
["Arms"]="Armas",
["Assassination"]="Asesinato",
["Balance"]="Equilibrio",
["Bane"]="Aterrar",
["Bane of Havoc"]="Terror de caos",
["Barrage"]="Tromba",
["Bastion"]="Bastión",
["Beast Mastery"]="Maestría de bestias",
["Benediction"]="Oración",
["Bestial Discipline"]="Disciplina de las bestias",
["Bestial Swiftness"]="Presteza bestial",
["Bestial Wrath"]="Cólera de las bestias",
["Blackout"]="Desmayo",
["Blade Flurry"]="Aluvión de acero",
["Blast Wave"]="Ola explosiva",
["Blessed Recovery"]="Recuperación bendita",
["Blood Craze"]="Manía sangrienta",
["Blood Frenzy"]="Frenesí sangriento",
["Bloodthirst"]="Sed de sangre",
["Bloodthrill"]="Gusto por la sangre",
["Booming Voice"]="Voz retumbante",
["Boundless Light"]="Luz infinita",
["Brutal Impact"]="Impacto brutal",
["Burning Soul"]="Alma ardiente",
["Call of Flame"]="Llamada de las llamas",
["Call of Thunder"]="Llamada del trueno",
["Camouflage"]="Camuflaje",
["Careful Aim"]="Afinar la puntería",
["Cataclysm"]="Cataclismo",
["Champion of the Light"]="Campeón de la Luz",
["Clever Traps"]="Trampas inteligentes",
["Cold Blood"]="Sangre fría",
["Cold Snap"]="Mordedura de frío",
["Combat"]="Combate",
["Combustion"]="Combustión",
["Composure"]="Compostura",
["Concussion"]="Conmoción",
["Concussion Blow"]="Arremetida de conmoción",
["Conflagrate"]="Conflagrar",
["Consecrated Ground"]="Terreno consagrado",
["Convection"]="Convección",
["Conviction"]="Convicción",
["Counterattack"]="Contraataque",
["Coup de Grace"]="Golpe de gracia",
["Critical Mass"]="Masa crítica",
["Cruelty"]="Crueldad",
["Curse of Exhaustion"]="Maldición de agotamiento",
["Dark Inspiration"]="Inspiración oscura",
["Darkness"]="Oscuridad",
["Deadly Aspects"]="Aspectos mortales",
["Death Mark"]="Marca mortal",
["Death Wish"]="Deseo de muerte",
["Decimation"]="Exterminación",
["Deep Wounds"]="Heridas profundas",
["Defiance"]="Desafío",
["Deflection"]="Desvío",
["Demonic Aegis"]="Égida demoníaca",
["Demonic Brand"]="Marca demoníaca",
["Demonic Embrace"]="Abrazo demoníaco",
["Demonic Energies"]="Energías demoníacas",
["Demonic Knowledge"]="Conocimiento demoníaco",
["Demonic Pact"]="Pacto demoníaco",
["Demonic Sacrifice"]="Sacrificio demoníaco",
["Demonology"]="Demonología",
["Destruction"]="Destrucción",
["Destructive Reach"]="Alcance destructivo",
["Deterrence"]="Disuasión",
["Devouring Contagion"]="Contagio devorador",
["Dirty Deeds"]="Actos reprobables",
["Dirty Tricks"]="Jugarreta",
["Discipline"]="Disciplina",
["Divine Aegis"]="Égida divina",
["Divine Favor"]="Favor divino",
["Divine Fury"]="Furia divina",
["Divine Intellect"]="Intelecto divino",
["Divine Precision"]="Precisión divina",
["Divine Strength"]="Fuerza divina",
["Dual Wield Specialization"]="Especialización en doble empuñadura",
["Early Demise"]="Muerte temprana",
["Earth's Grasp"]="Trabazón con la Tierra",
["Earthbound"]="Vinculado a la tierra",
["Efficiency"]="Eficacia",
["Efficient Strikes"]="Golpes eficientes",
["Elemental Alacrity"]="Prontitud elemental",
["Elemental Combat"]="Combate elemental",
["Elemental Devastation"]="Devastación elemental",
["Elemental Focus"]="Enfoque elemental",
["Elemental Fury"]="Furia elemental",
["Elemental Reach"]="Alcance elemental",
["Elemental Warding"]="Amparo elemental",
["Elemental Weapons"]="Armas elementales",
["Elusiveness"]="Elusión",
["Endurance"]="Robustez",
["Endurance Training"]="Entrenamiento de robustez",
["Enhancement"]="Mejora",
["Enrage"]="Enfurecer",
["Entrapment"]="Atrapar",
["Expose Prey"]="Exponer presa",
["Eye for an Eye"]="Ojo por ojo",
["Eye of the Storm"]="Ojo de la tormenta",
["Fel Concentration"]="Concentración vil",
["Fel Domination"]="Dominación vil",
["Fel Vitality"]="Vitalidad vil",
["Feral Charge"]="Carga feral",
["Feral Combat"]="Combate feral",
["Feral Instinct"]="Instinto feral",
["Feral Swiftness"]="Presteza feral",
["Ferocity"]="Ferocidad",
["Fingers of Frost"]="Dedos de Escarcha",
["Fire"]="Fuego",
["Fire Power"]="Poder de fuego",
["Fire and Brimstone"]="Fuego y azufre",
["Flame Throwing"]="Lanzamiento de llamas",
["Flawless Execution"]="Ejecución impecable",
["Flurry"]="Aluvión",
["Focused Fire"]="Fuego enfocado",
["Focused Rage"]="Ira concentrada",
["Frenzy"]="Frenesí",
["Frost"]="Escarcha",
["Frost Channeling"]="Canalización de Escarcha",
["Frost Warding"]="Amparo de Escarcha",
["Frostbite"]="Congelamiento",
["Furious Precision"]="Precisión furiosa",
["Fury"]="Furia",
["Genesis"]="Génesis",
["Ghostly Strike"]="Golpe fantasmal",
["Gift of Nature"]="Don de la naturaleza",
["Gore Drinker"]="Bebesangre",
["Grim Reach"]="Alcance macabro",
["Guardian Totems"]="Tótems de guardián",
["Guardian's Favor"]="Favor del Guardián",
["Hack and Slash"]="Cortar y rebanar",
["Hawk Eye"]="Ojo de halcón",
["Healing Focus"]="Enfoque de sanación",
["Healing Light"]="Luz sanadora",
["Healing Way"]="Camino de sanación",
["Heart of the Wild"]="Corazón de lo Salvaje",
["Heating Up"]="Calentamiento",
["Heightened Senses"]="Sentidos agudizados",
["Hemorrhage"]="Hemorragia",
["Holy"]="Sagrado",
["Holy Conduit"]="Conducto Sagrado",
["Holy Nova"]="Nova Sagrada",
["Holy Power"]="Poder sagrado",
["Holy Precision"]="Precisión Sagrada",
["Holy Reach"]="Alcance Sagrado",
["Holy Shield"]="Escudo Sagrado",
["Holy Shock"]="Choque sagrado",
["Holy Specialization"]="Especialización Sagrada",
["Ice Barrier"]="Barrera de hielo",
["Ice Block"]="Bloque de hielo",
["Ice Lance"]="Lanza de hielo",
["Ice Shards"]="Fragmentos de hielo",
["Ignite"]="Ignición",
["Illumination"]="Iluminación",
["Impact"]="Impacto",
["Impale"]="Empalar",
["Improved Ambush"]="Emboscada mejorada",
["Improved Arcane Shot"]="Disparo arcano mejorado",
["Improved Aspect of the Monkey"]="Aspecto del mono mejorado",
["Improved Bane of Agony"]="Terror de agonía mejorado",
["Improved Berserker Rage"]="Ira rabiosa mejorada",
["Improved Blizzard"]="Ventisca mejorada",
["Improved Bloodrage"]="Ira sangrienta mejorada",
["Improved Channeling"]="Canalización mejorada",
["Improved Charge"]="Cargar mejorado",
["Improved Concussive Shot"]="Disparo de conmoción mejorado",
["Improved Cone of Cold"]="Cono de frío mejorado",
["Improved Corruption"]="Corrupción mejorada",
["Improved Counterspell"]="Contrahechizo mejorado",
["Improved Disarm"]="Desarmar mejorado",
["Improved Drains"]="Drenajes mejorados",
["Improved Entangling Roots"]="Raíces enredadoras mejorado",
["Improved Execute"]="Ejecutar mejorado",
["Improved Expose Armor"]="Exponer armadura mejorado",
["Improved Felhunter"]="Manáfago mejorado",
["Improved Fire Blast"]="Explosión de fuego mejorada",
["Improved Fire Ward"]="Resguardo contra el fuego mejorado",
["Improved Flamestrike"]="Fogonazo mejorado",
["Improved Frost Nova"]="Nova de Escarcha mejorada",
["Improved Frostbolt"]="Descarga de Escarcha mejorada",
["Improved Ghost Wolf"]="Lobo fantasmal mejorado",
["Improved Gouge"]="Gubia mejorada",
["Improved Hammer of Justice"]="Martillo de Justicia mejorado",
["Improved Hamstring"]="Seccionar mejorado",
["Improved Healing"]="Sanación mejorada",
["Improved Healing Wave"]="Ola de sanación mejorada",
["Improved Health Funnel"]="Cauce de salud mejorado",
["Improved Heroic Strike"]="Golpe heroico mejorado",
["Improved Imp"]="Diablillo mejorado",
["Improved Inner Fire"]="Fuego interno mejorado",
["Improved Intercept"]="Interceptar mejorado",
["Improved Judgement"]="Sentencia mejorada",
["Improved Kick"]="Patada mejorada",
["Improved Kidney Shot"]="Golpe en los riñones mejorado",
["Improved Life Tap"]="Transfusión de vida mejorada",
["Improved Lightning Shield"]="Escudo de relámpagos mejorado",
["Improved Mana Burn"]="Quemadura de maná mejorada",
["Improved Mend Pet"]="Aliviar mascota mejorado",
["Improved Mind Blast"]="Explosión mental mejorada",
["Improved Mind Flay"]="Tortura mental mejorada",
["Improved Moonfire"]="Fuego lunar mejorado",
["Improved Overpower"]="Abrumar mejorado",
["Improved Poisons"]="Venenos mejorados",
["Improved Power Word: Shield"]="Palabra de poder mejorada: escudo",
["Improved Psychic Scream"]="Alarido psíquico mejorado",
["Improved Regrowth"]="Recrecimiento mejorado",
["Improved Reincarnation"]="Reencarnación mejorada",
["Improved Rejuvenation"]="Rejuvenecimiento mejorado",
["Improved Rend"]="Desgarrar mejorado",
["Improved Renew"]="Renovar mejorado",
["Improved Revenge"]="Revancha mejorada",
["Improved Revive Pet"]="Revivir mascota mejorado",
["Improved Righteous Fury"]="Furia recta mejorada",
["Improved Sayaad"]="Sayaad con mejora",
["Improved Scorch"]="Agostar mejorado",
["Improved Seals"]="Sellos mejorados",
["Improved Shadow Bolt"]="Descarga de las sombras mejorada",
["Improved Shadow Word: Pain"]="Palabra de las Sombras: dolor mejorada",
["Improved Shield Bash"]="Azote de escudo mejorado",
["Improved Shield Wall"]="Muro de escudo mejorado",
["Improved Slam"]="Embate mejorado",
["Improved Slice and Dice"]="Hacer picadillo mejorado",
["Improved Sprint"]="Sprint mejorado",
["Improved Starfire"]="Fuego estelar mejorado",
["Improved Stings"]="Picaduras mejoradas",
["Improved Stormstrike"]="Golpe de tormenta mejorado",
["Improved Sunder Armor"]="Hender armadura mejorado",
["Improved Tactical Mastery"]="Maestría táctica mejorada",
["Improved Thunder Clap"]="Atronar mejorado",
["Improved Tracking"]="Rastreo mejorado",
["Improved Tranquility"]="Tranquilidad mejorada",
["Improved Voidwalker"]="Abisario mejorado",
["Improved Whirlwind"]="Torbellino mejorado",
["Improved Wing Clip"]="Cortar alas mejorado",
["Improved Wrath"]="Cólera mejorada",
["Incinerate"]="Incinerar",
["Incineration"]="Incinerar",
["Infusion of Light"]="Infusión de Luz",
["Initiative"]="Iniciativa",
["Inner Focus"]="Enfoque interno",
["Insect Swarm"]="Enjambre de insectos",
["Inspiration"]="Inspiración",
["Intensity"]="Intensidad",
["Intimidation"]="Intimidación",
["Iron Creed"]="Credo de hierro",
["Iron Will"]="Voluntad de hierro",
["Lacerate"]="Lacerar",
["Lacerating Strikes"]="Golpes cortantes",
["Last Stand"]="Última carga",
["Leader of the Pack"]="Líder de la manada",
["Lethal Attacks"]="Ataques letales",
["Lethality"]="Letalidad",
["Light's Vigil"]="Vigilia de la Luz",
["Lightning Mastery"]="Maestría en relámpagos",
["Lightning Overload"]="Sobrecarga eléctrica",
["Lightning Reflexes"]="Reflejos de relámpago",
["Lingering Rage"]="Ira persistente",
["Litany of Light"]="Letanía de la Luz",
["Living Spirit"]="Espíritu vivo",
["Lone Wolf"]="Lobo solitario",
["Maelstrom Weapon"]="Arma vorágine",
["Magic Absorption"]="Amortiguación mágica",
["Malevolence"]="Malevolencia",
["Malice"]="Malicia",
["Mana Tide Totem"]="Tótem Marea de maná",
["Marksmanship"]="Puntería",
["Martyrdom"]="Martirio",
["Master Demonologist"]="Maestro demonólogo",
["Master Summoner"]="Maestro invocador",
["Master of Deception"]="Maestro del engaño",
["Master of Defense"]="Maestría en defensa",
["Master of Elements"]="Maestro de los elementos",
["Meditation"]="Meditación",
["Mental Agility"]="Agilidad mental",
["Mental Dexterity"]="Maña mental",
["Mental Quickness"]="Presura mental",
["Mental Strength"]="Fuerza mental",
["Mind Flay"]="Tortura mental",
["Mindfulness"]="Conciencia plena",
["Missile Barrage"]="Tromba de misiles",
["Molten Skin"]="Piel de arrabio",
["Moonfury"]="Furia de luna",
["Moonglow"]="Resplandor lunar",
["Moonkin Form"]="Forma de lechúcico lunar",
["Mortal Shots"]="Disparos mortales",
["Mortal Strike"]="Golpe mortal",
["Mutilate"]="Mutilar",
["Natural Grace"]="Gracia natural",
["Natural Instinct"]="Instinto natural",
["Natural Reaction"]="Reacción natural",
["Natural Shapeshifter"]="Cambio de forma natural",
["Naturalist"]="Naturalista",
["Nature's Focus"]="Enfoque de la Naturaleza",
["Nature's Grace"]="Gracia de la Naturaleza",
["Nature's Majesty"]="Majestad de la Naturaleza",
["Nature's Reach"]="Alcance de la naturaleza",
["Nature's Splendor"]="Esplendor de la Naturaleza",
["Nature's Swiftness"]="Presteza de la Naturaleza",
["Nightfall"]="Ocaso",
["Oath of Light"]="Juramento de Luz",
["Opportunity"]="Oportunidad",
["Overgrowth"]="Sobrecrecimiento",
["Pandemic"]="Pandemia",
["Pathfinding"]="Encontrar camino",
["Penance"]="Penitencia",
["Permafrost"]="Escarcha permanente",
["Piercing Howl"]="Aullido perforador",
["Power Infusion"]="Infusión de poder",
["Power in Light"]="Poder de la Luz",
["Prayer of Mending"]="Rezo de alivio",
["Precision"]="Precisión",
["Predator's Edge"]="Filo de depredador",
["Predatory Strikes"]="Golpes depredadores",
["Premeditation"]="Premeditación",
["Preparation"]="Preparación",
["Presence of Mind"]="Presencia mental",
["Primal Bite"]="Mordedura primigenia",
["Protection"]="Protección",
["Puncturing Wounds"]="Heridas perforantes",
["Purification"]="Purificación",
["Purifying Power"]="Poder purificador",
["Pursuit of Justice"]="Búsqueda de justicia",
["Pyroblast"]="Piroexplosión",
["Pyroclasm"]="Piroestruendo",
["Quick Getaway"]="Escape rápido",
["Rage of the Farseer"]="Ira del clarividente",
["Ranged Weapon Specialization"]="Especialización en armas a distancia",
["Rapid Killing"]="Matanza rápida",
["Rapid Recuperation"]="Recuperación rápida",
["Reckless Swings"]="Golpes temerarios",
["Reckoning"]="Expiación",
["Redoubt"]="Baluarte",
["Reflection"]="Reflejo",
["Relentless Strikes"]="Golpes despiadados",
["Remorseless Attacks"]="Ataques sin remordimientos",
["Rend and Tear"]="Desgarrar y romper",
["Renewed Hope"]="Esperanza renovada",
["Repentance"]="Arrepentimiento",
["Resourcefulness"]="Inventiva",
["Restoration"]="Restauración",
["Restorative Totems"]="Tótems restauradores",
["Retribution"]="Reprensión",
["Reverberation"]="Reverberación",
["Reverence"]="Reverencia",
["Riposte"]="Contestación",
["Riptide"]="Mareas Vivas",
["Ruin"]="Ruina",
["Ruthlessness"]="Crueldad",
["Sacred Arbiter"]="Árbitro sagrado",
["Sacred Duty"]="Deber sagrado",
["Sanctified Judgement"]="Sentencia santificada",
["Savage Fury"]="Furia salvaje",
["Savage Strikes"]="Golpes salvajes",
["Scatter Shot"]="Disparo de dispersión",
["Seal Fate"]="Sellar destino",
["Seal of Command"]="Sello de orden",
["Searing Light"]="Luz abrasadora",
["Serrated Blades"]="Espadas dentadas",
["Setup"]="Establecer",
["Shadow Focus"]="Enfoque de las Sombras",
["Shadow Magic"]="Magia sombría",
["Shadow Mastery"]="Maestría de las Sombras",
["Shadow Reach"]="Alcance de las sombras",
["Shadow Weaving"]="Tejido de las Sombras",
["Shadow and Flame"]="Sombras y llamas",
["Shadowburn"]="Quemadura de las Sombras",
["Shadowform"]="Forma de las Sombras",
["Shamanistic Focus"]="Enfoque chamanístico",
["Sharpened Claws"]="Garras afiladas",
["Shatter"]="Trizar",
["Shield Slam"]="Embate con escudo",
["Shield Specialization"]="Especialización en escudos",
["Shieldsworn"]="Escudo juramentado",
["Shifting Power"]="Poder cambiante",
["Shredding Attacks"]="Triturar mejorado",
["Silence"]="Silencio",
["Silent Resolve"]="Resolución silenciosa",
["Siphon Life"]="Succionar vida",
["Sniper Shot"]="Disparo de francotirador",
["Soul Harvest"]="Cosecha de almas",
["Soul Link"]="Enlace de alma",
["Soul Siphon"]="Succión de alma",
["Soul Warding"]="Amparo de alma",
["Spearing Strike"]="Golpe de lanza",
["Spell Warding"]="Amparo de hechizos",
["Spirit Bond"]="Vínculo de espíritu",
["Spirit Tap"]="Transfusión de espíritu",
["Spirit Weapons"]="Parar",
["Spirit of Redemption"]="Espíritu redentor",
["Spiritual Focus"]="Enfoque espiritual",
["Spiritual Guidance"]="Guía espiritual",
["Spiritual Healing"]="Sanación espiritual",
["Stoicism"]="Estoicismo",
["Stormstrike"]="Golpe de tormenta",
["Strider Kick"]="Patada de zancudo",
["Subtlety"]="Sutileza",
["Summon Hawk"]="Invocar halcón",
["Suppression"]="Supresión",
["Surefooted"]="Pies de plomo",
["Survival"]="Supervivencia",
["Survival Tactics"]="Tácticas de supervivencia",
["Survivalist"]="Superviviente",
["Survivalist's Discipline"]="Disciplina de superviviente",
["Sweeping Strikes"]="Golpes de barrido",
["Swift Judgement"]="Sentencia veloz",
["Swiftmend"]="Alivio presto",
["Templar's Bulwark"]="Baluarte del templario",
["Thick Hide"]="Pellejo grueso",
["Thundering Strikes"]="Golpes atronadores",
["Tidal Focus"]="Enfoque de las mareas",
["Tidal Mastery"]="Dominio de las mareas",
["Totemic Focus"]="Enfoque totémico",
["Toughness"]="Consistencia",
["Tranquil Spirit"]="Espíritu tranquilo",
["Trial by Fire"]="Prueba de fuego",
["Trueshot Aura"]="Aura de disparo certero",
["Twilight Focus"]="Enfoque crepuscular",
["Twin Disciplines"]="Disciplinas gemelas",
["Two-Handed Weapon Specialization"]="Especialización en armas de dos manos",
["Unbridled Wrath"]="Cólera desbocada",
["Unholy Power"]="Poder profano",
["Unleashed Fury"]="Furia desatada",
["Unsealed Wrath"]="Furia desatada",
["Unyielding Faith"]="Fe implacable",
["Vampiric Embrace"]="Abrazo vampírico",
["Vanguard"]="Vanguardia",
["Vengeance"]="Venganza",
["Venom"]="Veneno",
["Vile Poisons"]="Venenos inmundos",
["Vindication"]="Vindicación",
["Wand Specialization"]="Especialización en varitas",
["Water Shield"]="Escudo de agua",
["Weapon Expertise"]="Pericia con arma",
["Weaponmaster"]="Maestro de armas",
["Wild Growth"]="Crecimiento salvaje",
["Winter's Chill"]="Escalofrío invernal",
["Wrack"]="Arruinar",
}]],
})
