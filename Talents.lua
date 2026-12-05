-- guide.me: talent advisor. Follows a leveling build (Data/Talents.lua) and says where the next point goes: a line in the guide window
-- while you have points to spend, and in the game's talent window the build itself: a silver
-- number on the top right corner of each of its talents (the points it gets), a silver frame around the
-- next one and, beside the window, the build as a list with a line per level ("32 Supressão
-- 5/5"), the ones done ticked and the next one on the silver strip. Nothing in the chat.
--
-- Forever's talent window is the newer one (PlayerSpellsFrame), with the three trees side by
-- side and each talent a trait node (C_Traits). Classic's (TalentFrame, a tab per tree,
-- GetTalentInfo) still works, for other clients.
--
-- Nothing is remembered about where you are in the build: each time it compares the talents
-- you have with the build's order and takes the first point you don't have yet that the game
-- lets you take now. Points you put somewhere else are left as they are. Forever's "Talented"
-- account perk gives points before level 10, so it goes by points, not by level.
-- It only points the way; you click the talent yourself.

local _, ns = ...
local L, Api = ns.L, ns.Api

local POINTS_PER_TIER = 5
local FIRST_TALENT_LEVEL = 10
local MAX_TALENTED = 5 -- ranks of Forever's Talented perk; each one gives the points a level earlier
local MAX_LEVEL = 60

-- Builds ------------------------------------------------------------------------------

local function ClassData()
  return ns.talentBuilds and ns.talentBuilds[Api.GetPlayerClassToken() or ""]
end

-- "affliction/dps/41/7/3": stays the same when the data is rebuilt.
function ns.TalentBuildKey(build)
  return ("%s/%s/%s"):format(build.spec, build.role, build.variant or build.split)
end

-- The build you imported from a link (ImportTalentLink), kept for this character.
local function ImportedBuild()
  local import = ns.charDB and ns.charDB.talentImport
  return import and import.build or nil
end

function ns.GetTalentBuilds()
  local data = ClassData()
  local builds = data and data.builds or {}
  local imported = ImportedBuild()
  if not imported then return builds end
  local list = {}
  for i, build in ipairs(builds) do list[i] = build end
  list[#list + 1] = imported
  return list
end

local function Localized(names)
  return ns.Localized(names) or "?"
end

-- The build you follow: the one you picked for this character, else the recommended one.
function ns.GetTalentBuild()
  local chosen = ns.charDB and ns.charDB.talentBuild
  local fallback
  for _, build in ipairs(ns.GetTalentBuilds()) do
    if chosen and ns.TalentBuildKey(build) == chosen then return build end
    if build.recommended and not fallback then fallback = build end
  end
  return fallback or ns.GetTalentBuilds()[1]
end

function ns.SetTalentBuild(build)
  if not ns.charDB then return end
  ns.charDB.talentBuild = build and ns.TalentBuildKey(build) or nil
  ns.RefreshTalents()
end

-- "Affliction, damage" ("Suplício, dano"), with the guide's variant when it has one.
function ns.TalentBuildName(build)
  local data = ClassData()
  local tree = data and data.trees[build.tab]
  if build.imported then return L.TALENT_IMPORTED_NAME:format(Localized(tree and tree.name)) end
  local name = L.TALENT_BUILD_NAME:format(Localized(tree and tree.name), L["TALENT_ROLE_" .. build.role:upper()])
  if build.variant then name = name .. ": " .. build.variant end
  return name
end

-- Importing a build from a link --------------------------------------------------------
-- A link of the WoW Forever talent calculator (".../talent-calc/warlock/vkndmh2550...-03_t0/0Cbbb..."), pasted in the Talents tab or after /gm talents:
-- the digits give each talent's ranks, tree by tree ("-" between trees), and the letters after
-- the slash the order the points go in (a digit picks the tree, a lower-case letter adds a point
-- to the talent at that place, an upper-case one fills it). Each point is checked like the
-- builds of the data: one that comes too early waits until it is
-- allowed; without an order, the build's main tree first, then the lowest tier.
local ORDER_ADD = "abcdefghjkmnpqrstvwzxyilou468-~!"
local ORDER_FILL = "ABCDEFGHJKMNPQRSTVWZXYILOU579_^."

local function Legal(trees, ranks, t, i)
  local talent = trees[t].talents[i]
  if ranks[t][i] >= talent.max then return false end
  local spent = 0
  for _, rank in ipairs(ranks[t]) do spent = spent + rank end
  if spent < (talent.tier - 1) * POINTS_PER_TIER then return false end
  if talent.req and ranks[t][talent.req] < (talent.reqRank or 1) then return false end
  return true
end

local function Zeros(trees)
  local ranks = {}
  for t, tree in ipairs(trees) do
    ranks[t] = {}
    for i in ipairs(tree.talents) do ranks[t][i] = 0 end
  end
  return ranks
end

-- The points in order, { tree, talent } each, or nil when the build can't be reached.
local function CompleteOrder(trees, target, picks, mainTree)
  local ranks = Zeros(trees)
  local order, waiting = {}, {}
  local function Take(t, i)
    ranks[t][i] = ranks[t][i] + 1
    order[#order + 1] = { t, i }
  end
  local function Planned(t, i)
    local n = 0
    for _, w in ipairs(waiting) do
      if w[1] == t and w[2] == i then n = n + 1 end
    end
    return n
  end
  local function Flush()
    local k = 1
    while k <= #waiting do
      local w = waiting[k]
      if Legal(trees, ranks, w[1], w[2]) then
        table.remove(waiting, k)
        Take(w[1], w[2])
        k = 1
      else
        k = k + 1
      end
    end
  end
  for _, pick in ipairs(picks) do
    local t, i = pick[1], pick[2]
    if ranks[t][i] + Planned(t, i) < target[t][i] then
      if Legal(trees, ranks, t, i) then
        Take(t, i)
        Flush()
      else
        waiting[#waiting + 1] = { t, i }
      end
    end
  end
  local total = 0
  for t in ipairs(trees) do
    for i in ipairs(trees[t].talents) do total = total + target[t][i] end
  end
  local treeOrder = { mainTree }
  for t in ipairs(trees) do
    if t ~= mainTree then treeOrder[#treeOrder + 1] = t end
  end
  for _ = 1, total + #waiting + 1 do
    Flush()
    if #order >= total then break end
    local pick
    for _, t in ipairs(treeOrder) do
      local best
      for i, talent in ipairs(trees[t].talents) do
        if ranks[t][i] + Planned(t, i) < target[t][i] and Legal(trees, ranks, t, i)
          and (not best or talent.tier < trees[t].talents[best].tier) then
          best = i
        end
      end
      if best then
        pick = { t, best }
        break
      end
    end
    if not pick then break end
    Take(pick[1], pick[2])
  end
  if #order < total then return nil end
  return order
end

-- A link -> a build like the data's, or nil and what is wrong (a text to show).
function ns.DecodeTalentLink(text, classToken, data)
  data = data or ClassData()
  if not (type(text) == "string" and data) then return nil, L.TALENT_IMPORT_BAD end
  local class, points, orderText = text:match("(%a+)/(v[%w%-_]+)/?([^%s%?#&]*)")
  if not class then return nil, L.TALENT_IMPORT_BAD end
  if class:upper() ~= classToken then return nil, L.TALENT_IMPORT_CLASS end
  points = points:match("^([^_]+)")
  local version = ns.TALENT_HASH or "vkndmh"
  if points:sub(1, #version) ~= version then return nil, L.TALENT_IMPORT_OLD end
  local trees = data.trees
  local target = Zeros(trees)
  local t = 1
  for part in (points:sub(#version + 1) .. "-"):gmatch("([^%-]*)%-") do
    if t > #trees then return nil, L.TALENT_IMPORT_BAD end
    for k = 1, #part do
      local rank = tonumber(part:sub(k, k))
      local talent = trees[t].talents[k]
      if not rank or (rank > 0 and not talent) or (talent and rank > talent.max) then return nil, L.TALENT_IMPORT_BAD end
      if talent then target[t][k] = rank end
    end
    t = t + 1
  end
  -- The order of the points, as written.
  local picks, ranks, tree = {}, Zeros(trees), nil
  for k = 1, #(orderText or "") do
    local ch = orderText:sub(k, k)
    local digit = tonumber(ch)
    if digit and digit < #trees then
      tree = digit + 1
    elseif tree then
      local fill = ORDER_FILL:find(ch, 1, true)
      local pos = fill or ORDER_ADD:find(ch, 1, true)
      local talent = pos and trees[tree].talents[pos]
      if talent then
        local count = fill and (talent.max - ranks[tree][pos]) or 1
        for _ = 1, count do
          picks[#picks + 1] = { tree, pos }
          ranks[tree][pos] = ranks[tree][pos] + 1
        end
      end
    end
  end
  -- The main tree: the one with the most points.
  local spent, mainTree, most = {}, 1, -1
  for i in ipairs(trees) do
    spent[i] = 0
    for _, rank in ipairs(target[i]) do spent[i] = spent[i] + rank end
    if spent[i] > most then mainTree, most = i, spent[i] end
  end
  if most <= 0 then return nil, L.TALENT_IMPORT_EMPTY end
  local order = CompleteOrder(trees, target, picks, mainTree)
  if not order then return nil, L.TALENT_IMPORT_BAD end
  -- Runs of the same talent, like the data's builds.
  local runs = {}
  for _, point in ipairs(order) do
    local last = runs[#runs]
    if last and last[1] == point[1] and last[2] == point[2] then
      last[3] = last[3] + 1
    else
      runs[#runs + 1] = { point[1], point[2], 1 }
    end
  end
  -- The spec and role of that tree, from a build of the data (for the item weights).
  local spec, role = "import", "dps"
  for _, build in ipairs(data.builds or {}) do
    if build.tab == mainTree then
      spec, role = build.spec, build.role
      break
    end
  end
  local split = {}
  for i in ipairs(trees) do split[i] = spent[i] end
  return {
    spec = spec, tab = mainTree, role = role, split = table.concat(split, "/"), variant = "import",
    imported = true, madeOrder = #picks == 0 or nil, source = { url = text:sub(1, 400) }, order = runs,
  }
end

-- Imports a link and follows it; returns true and what was imported, or false and why.
function ns.ImportTalentLink(text)
  if not ns.charDB then return false, L.TALENT_IMPORT_BAD end
  local build, why = ns.DecodeTalentLink(text, Api.GetPlayerClassToken())
  if not build then return false, why end
  ns.charDB.talentImport = { build = build }
  ns.SetTalentBuild(build)
  return true, L.TALENT_IMPORT_DONE:format(ns.TalentBuildName(build), build.split)
end

function ns.TalentTreeName(tree)
  local data = ClassData()
  return Localized(data and data.trees[tree] and data.trees[tree].name)
end

-- Your talents ------------------------------------------------------------------------
-- game[tree] = { tab (Classic only), byPlace = { [place] = talent }, spent }, a talent being
-- { rank, max, name, and index (Classic: the window's button) or node (Forever) }.

local function Place(tier, column)
  return tier * 10 + column
end

-- Forever: the trait nodes. Each of our talents by its node; if that node now holds another
-- spell (a hotfix can move a talent to another node), by its spell.
local function ReadTraits(data)
  -- The tree is found by one of its nodes: the first talent of each tree, in case one moved.
  local traits
  for _, tree in ipairs(data.trees) do
    local sample = tree.talents[1] and tree.talents[1].node
    traits = sample and Api.ReadTalentTraits(sample)
    if traits then break end
  end
  if not traits then return nil end
  local game = {}
  for tree, ours in ipairs(data.trees) do
    local byPlace, spent = {}, 0
    for _, talent in ipairs(ours.talents) do
      local nodeID = talent.node
      local node = nodeID and traits.nodes[nodeID]
      if node and talent.spell and node.spell and node.spell ~= talent.spell then node = nil end
      if not node and talent.spell and traits.bySpell[talent.spell] then
        nodeID = traits.bySpell[talent.spell]
        node = traits.nodes[nodeID]
      end
      if node then
        byPlace[Place(talent.tier, talent.column)] = {
          node = nodeID, name = Localized(talent.name), rank = node.rank, max = node.max,
        }
        spent = spent + node.rank
      end
    end
    if next(byPlace) then game[tree] = { byPlace = byPlace, spent = spent } end
  end
  return game, { source = "C_Traits", unspent = traits.unspent, spent = traits.spent,
    config = traits.config, tree = traits.tree }
end

-- Classic: GetTalentInfo, a tab per tree. Which tab holds each of our trees is matched by
-- where the talents sit and their ranks, so another tab order or a changed talent doesn't
-- throw it off.
local function ReadTabs(data)
  local game, taken = {}, {}
  for tab = 1, Api.GetNumTalentTabs() do
    local byPlace, spent = {}, 0
    for _, talent in ipairs(Api.GetTalents(tab)) do
      byPlace[Place(talent.tier, talent.column)] = talent
      spent = spent + talent.rank
    end
    local best, bestScore = nil, 0
    for tree, ours in ipairs(data.trees) do
      local score = 0
      for _, talent in ipairs(ours.talents) do
        local theirs = byPlace[Place(talent.tier, talent.column)]
        if theirs and theirs.max == talent.max then score = score + 1 end
      end
      if not taken[tree] and score > bestScore then best, bestScore = tree, score end
    end
    if best and bestScore * 2 > #data.trees[best].talents then
      taken[best] = true
      game[best] = { tab = tab, byPlace = byPlace, spent = spent }
    end
  end
  return game, { source = "GetTalentInfo" }
end

-- The game's talents by our trees, and what else it told: { source, unspent, spent }.
local function ReadGame(data)
  local game, info = ReadTraits(data)
  if game and next(game) then return game, info end
  return ReadTabs(data)
end

local function GameTalent(game, data, tree, index)
  local talent = data.trees[tree].talents[index]
  local inGame = game[tree] and talent and game[tree].byPlace[Place(talent.tier, talent.column)]
  return inGame, talent
end

-- The game lets you take this point now: not at its last rank, its tier open (5 points per
-- tier in that tree) and the talent it needs (the arrow in the window) full.
local function CanTake(game, data, tree, talent, inGame)
  if inGame.rank >= inGame.max then return false end
  if game[tree].spent < (talent.tier - 1) * POINTS_PER_TIER then return false end
  if talent.req then
    local needed = GameTalent(game, data, tree, talent.req)
    if not needed or needed.rank < talent.reqRank then return false end
  end
  return true
end

-- Points you can spend now, the ones in your talents, and who told the first. Without the
-- game's count: your level's points (from level 10; the Talented perk only gives more) minus
-- the ones you spent.
local function Points(game, info)
  local spent = 0
  for _, tree in pairs(game) do spent = spent + tree.spent end
  if info.unspent then return info.unspent, spent, info.source end
  local unspent, source = Api.GetUnspentTalentPoints()
  if unspent then return unspent, spent, source end
  return math.max(0, Api.GetPlayerLevel() - FIRST_TALENT_LEVEL + 1 - spent), spent, "level"
end

-- With no point to spend, the level of the next one: a point a level from level 10, earlier
-- with the Talented perk (its ranks are the points you have beyond your level's). nil at the
-- last point.
local function NextPointLevel(unspent, spent)
  local level = Api.GetPlayerLevel()
  if unspent > 0 or spent >= (ns.TALENT_POINTS or 51) or level >= MAX_LEVEL then return nil end
  local talented = math.min(MAX_TALENTED, math.max(0, spent - (level - FIRST_TALENT_LEVEL + 1)))
  return math.max(level + 1, spent + FIRST_TALENT_LEVEL - talented)
end

-- The next point of the build you follow:
--   { tree, talent (its place in our tree), tab, index or node (where the window shows it),
--     name (in your language), rank (after taking it), max, point (its place in the build) }
-- or { done = true } when your talents hold the whole build, or { stuck = true } when points
-- are missing but none of them can be taken now (your talents went another way). Both with
-- unspent, spent, nextLevel (when no point is free), read (C_Traits or GetTalentInfo),
-- pointsSource (who told the unspent points) and targets: every talent of the build
-- { tree, talent, target (the build's ranks), rank (yours), tab, index or node }.
-- nil when there is no build or the game doesn't tell the talents.
function ns.TalentAdvice()
  local data, build = ClassData(), ns.GetTalentBuild()
  if not (data and build) then return nil end
  local game, info = ReadGame(data)
  if not next(game) then return nil end
  local planned, point, advice, missing = {}, 0, nil, false
  for _, run in ipairs(build.order) do
    local tree, index, count = run[1], run[2], run[3]
    planned[tree] = planned[tree] or {}
    for _ = 1, count do
      point = point + 1
      planned[tree][index] = (planned[tree][index] or 0) + 1
      local inGame, talent = GameTalent(game, data, tree, index)
      if not advice and inGame and inGame.rank < planned[tree][index] then
        if CanTake(game, data, tree, talent, inGame) then
          advice = {
            -- (the node from our data when the game's talents came from GetTalentInfo: Forever's
            -- window still finds its buttons by node)
            tree = tree, talent = index, tab = game[tree].tab, index = inGame.index, node = inGame.node or talent.node,
            name = inGame.name, rank = inGame.rank + 1, max = inGame.max, point = point,
          }
        else
          missing = true
        end
      end
    end
  end
  advice = advice or { done = not missing, stuck = missing }
  advice.unspent, advice.spent, advice.pointsSource = Points(game, info)
  advice.read = info.source
  -- Points in each of our trees, for the spec ItemScore.lua weighs items by.
  advice.spentByTree = {}
  for tree, inGame in pairs(game) do advice.spentByTree[tree] = inGame.spent end
  advice.nextLevel = NextPointLevel(advice.unspent, advice.spent)
  advice.targets = {}
  for tree, talents in pairs(planned) do
    for index, target in pairs(talents) do
      local inGame, talent = GameTalent(game, data, tree, index)
      advice.targets[#advice.targets + 1] = {
        tree = tree, talent = index, target = target, rank = inGame and inGame.rank or 0,
        tab = game[tree] and game[tree].tab, index = inGame and inGame.index,
        node = (inGame and inGame.node) or (talent and talent.node),
      }
    end
  end
  return advice
end

-- The talent window ------------------------------------------------------------------
-- The list hangs from UIParent, beside the window. The numbers and the frame go on the
-- talent buttons themselves (OnButton).

local marks -- { outline, tabMark, badges, panel, toggle }
local PULSE = 1.6 -- seconds for one pulse of the frame
local PANEL_WIDTH = 280
local ROW_HEIGHT = 20
local PANEL_TOP = 64 -- title bar, the build's name and the column names
local GAP = 8 -- between the talent window and the list
local TOGGLE_HEIGHT = 22
local TOGGLE_MARGIN = 14 -- between the switch and the window's right edge

-- The talents on screen now: (what shows them, Forever's window or not, the whole window).
local function OpenWindow()
  local talents = Api.GetTalentsTab()
  if talents and talents:IsVisible() then return talents, true, _G.PlayerSpellsFrame or talents end
  local frame = Api.GetTalentFrame()
  if frame and frame:IsVisible() then return frame, false, frame end
  return nil
end

-- Classic's button for talent `index` of the tab it shows: TalentFrameTalent<n>, id n; if a
-- client numbers them otherwise, look for the id.
local function TalentButton(index)
  local button = Api.GetTalentButton(index)
  if button and button.GetID and button:GetID() == index then return button end
  for n = 1, 40 do
    local other = Api.GetTalentButton(n)
    if other and other.GetID and other:GetID() == index and other:IsShown() then return other end
  end
  return button
end

-- The window's button of a talent (a target or the advice), while the window shows it.
local function ButtonOf(entry, modern)
  local button
  if modern then
    button = Api.GetTalentButtonByNode(entry.node)
  elseif entry.index and entry.tab == Api.GetSelectedTalentTab() then
    button = TalentButton(entry.index)
  end
  return button and button:IsVisible() and button or nil
end

-- Our frame just above `button` (or `window`), though it hangs from UIParent.
local function Above(frame, other, levels)
  frame:SetFrameStrata(other:GetFrameStrata())
  frame:SetFrameLevel(math.min(9000, other:GetFrameLevel() + levels))
end

-- The number and the frame go on the talent's own button: they move and hide with it, and
-- sit far above the window's frames. Hanging from UIParent one level above the button, they
-- stay behind the window's art.
-- Plain frames, without mouse or scripts: the gamepad navigation looks for buttons.
local ON_BUTTON_LEVEL = 1900
local function OnButton(frame, button, extra)
  frame:SetParent(button)
  frame:SetFrameStrata(button:GetFrameStrata())
  frame:SetFrameLevel(math.min(9000, math.max(ON_BUTTON_LEVEL, button:GetFrameLevel() + 50) + extra))
end

local function Mark(width, height)
  local frame = CreateFrame("Frame", nil, UIParent)
  frame:SetSize(width, height)
  frame:EnableMouse(false)
  frame:Hide()
  return frame
end

local UpdatePanel -- below; the list's mouse wheel redraws it

-- The list beside the talent window: a title bar with "Change build", the build's name, the
-- column names and a row per level (MakeRow), scrolled with the mouse wheel.
local function MakePanel()
  local C = ns.COLORS
  local panel = CreateFrame("Frame", nil, UIParent)
  ns.ThemeRoot(panel) -- (guide.me's own: in the theme's colours, Themes.lua)
  panel:SetWidth(PANEL_WIDTH)
  panel:EnableMouse(true) -- clicks on it don't fall through to the world
  panel:Hide()
  ns.EdgedRect(panel, 8, C.window)
  ns.TopBand(panel, 28, 8, C.header, 1)

  panel.title = ns.Text(panel, 12, C.text, nil, ns.DISPLAY_FONT)
  panel.title:SetPoint("TOPLEFT", 12, -8)
  panel.title:SetText(L.TALENT_PANEL_TITLE)

  -- "Change build": the Talents tab of the options.
  local link = CreateFrame("Button", nil, panel)
  link:SetSize(110, 18)
  link:SetPoint("TOPRIGHT", -10, -5)
  link.text = ns.Text(link, 11, C.accent)
  link.text:SetJustifyH("RIGHT")
  link.text:SetJustifyV("MIDDLE")
  link.text:SetPoint("RIGHT", 0, 0)
  link.text:SetText(L.TALENT_BAR_CHANGE)
  ns.LinkStyle(link, link.text)
  link:SetScript("OnClick", function() ns.OpenSettings("talents") end)

  panel.build = ns.Text(panel, 11, C.dim)
  panel.build:SetPoint("TOPLEFT", 12, -36)
  panel.build:SetPoint("RIGHT", panel, "RIGHT", -12, 0)
  panel.build:SetWordWrap(false)

  panel.levelHead = ns.Text(panel, 10, C.muted)
  panel.levelHead:SetPoint("TOPLEFT", 30, -52)
  panel.levelHead:SetText(L.TALENT_LIST_LEVEL)
  panel.talentHead = ns.Text(panel, 10, C.muted)
  panel.talentHead:SetPoint("TOPLEFT", 80, -52)
  panel.talentHead:SetText(L.TALENT_LIST_TALENT)

  -- Under the rows: why there is nothing to do (no data, done, stuck).
  panel.note = ns.Text(panel, 11, C.dim)
  panel.note:SetWidth(PANEL_WIDTH - 24)
  panel.note:SetSpacing(2)

  panel.thumb = panel:CreateTexture(nil, "ARTWORK")
  panel.thumb:SetWidth(2)
  panel.thumb:SetColorTexture(unpack(C.track))
  panel:EnableMouseWheel(true)
  panel:SetScript("OnMouseWheel", function(self, delta)
    self.offset = (self.offset or 1) - delta * 3
    if self.window then UpdatePanel(self.window, ns.talentAdvice) end
  end)

  panel.rows = {}
  return panel
end

local function MakeRow(panel, i)
  local C = ns.COLORS
  local row = {
    strip = panel:CreateTexture(nil, "BORDER"),
    edge = panel:CreateTexture(nil, "ARTWORK"),
    mark = panel:CreateTexture(nil, "ARTWORK"),
    level = ns.Text(panel, 11, C.dim),
    text = ns.Text(panel, 12, C.text),
  }
  local top = -PANEL_TOP - (i - 1) * ROW_HEIGHT
  row.strip:SetColorTexture(unpack(C.current))
  row.strip:SetPoint("TOPLEFT", 4, top)
  row.strip:SetPoint("TOPRIGHT", -4, top)
  row.strip:SetHeight(ROW_HEIGHT)
  row.edge:SetColorTexture(unpack(C.accent))
  row.edge:SetPoint("TOPLEFT", 4, top)
  row.edge:SetSize(2, ROW_HEIGHT)
  row.mark:SetSize(12, 12)
  row.mark:SetPoint("TOPLEFT", 12, top - 4)
  row.level:SetPoint("TOPLEFT", 30, top - 4)
  row.level:SetWidth(48)
  row.level:SetWordWrap(false)
  row.text:SetPoint("TOPLEFT", 80, top - 3)
  row.text:SetPoint("RIGHT", panel, "RIGHT", -10, 0)
  row.text:SetWordWrap(false)
  panel.rows[i] = row
  return row
end

local function ShowRow(row, shown)
  for _, part in pairs(row) do part:SetShown(shown) end
end

-- The switch that shows and hides the list (setting talentList): on the window's bottom bar,
-- at the right. A box with the silver tick, like the options, and the
-- list's own title, on a small dark plate so it reads as guide.me's and not the game's.
local function MakeToggle()
  local C = ns.COLORS
  local toggle = CreateFrame("Button", nil, UIParent)
  ns.ThemeRoot(toggle)
  toggle:SetHeight(TOGGLE_HEIGHT)
  toggle:Hide()
  local background = ns.RoundedRect(toggle, 4, C.window)

  local box = CreateFrame("Frame", nil, toggle)
  box:SetSize(14, 14)
  box:SetPoint("LEFT", 8, 0)
  ns.RoundedRect(box, 3, { C.text[1], C.text[2], C.text[3], 0.12 })
  local tick = box:CreateTexture(nil, "ARTWORK")
  tick:SetTexture(ns.MEDIA .. "check")
  tick:SetSize(13, 13)
  tick:SetPoint("CENTER", 1, 0)
  tick:SetVertexColor(unpack(C.accent))

  local text = ns.Text(toggle, 11, C.text)
  text:SetJustifyV("MIDDLE")
  text:SetWordWrap(false)
  text:SetPoint("LEFT", box, "RIGHT", 6, 0)
  text:SetText(L.TALENT_PANEL_TITLE)
  toggle:SetWidth(math.ceil(8 + 14 + 6 + text:GetStringWidth() + 10))

  function toggle.Update()
    local on = ns.GetSetting("talentList") and true or false
    tick:SetShown(on)
    text:SetTextColor(unpack(on and C.text or C.dim))
  end
  toggle:SetScript("OnEnter", function()
    background:SetColor(unpack(C.card))
    text:SetTextColor(unpack(C.text))
  end)
  toggle:SetScript("OnLeave", function()
    background:SetColor(unpack(C.window))
    toggle.Update()
  end)
  toggle:SetScript("OnClick", function() ns.SetSetting("talentList", not ns.GetSetting("talentList")) end)
  return toggle
end

-- Right under the window, at its right corner: outside it, nothing of the window's art can cover
-- it (on its bottom bar, Forever's window hid it even far above its level). Without room under
-- the window: at the right end of its bottom bar, level with "Apply changes" (Classic's window
-- has no such bar: its bottom right corner). Returns which ("below", "apply" or "window").
local function PlaceToggle(toggle, talents, window)
  local apply = talents and talents.ApplyButton
  if not (type(apply) == "table" and apply.GetRight) then apply = nil end
  local level = math.max(window:GetFrameLevel() + 50, ON_BUTTON_LEVEL + 100)
  if apply then level = math.max(level, apply:GetFrameLevel() + 20) end
  toggle:SetFrameStrata(window:GetFrameStrata())
  toggle:SetFrameLevel(math.min(9000, level))
  toggle:ClearAllPoints()
  local scale = window:GetEffectiveScale() / UIParent:GetEffectiveScale()
  if (window:GetBottom() or 0) * scale >= TOGGLE_HEIGHT + 8 then
    toggle:SetPoint("TOPRIGHT", window, "BOTTOMRIGHT", 0, -4)
    return "below"
  end
  local right, applyRight = talents:GetRight(), apply and apply:GetRight()
  if right and applyRight then
    -- From the button's right edge to the window's, in the switch's own scale.
    local dx = (right * talents:GetEffectiveScale() - applyRight * apply:GetEffectiveScale())
      / toggle:GetEffectiveScale()
    toggle:SetPoint("RIGHT", apply, "RIGHT", dx - TOGGLE_MARGIN, 0)
    return "apply"
  end
  toggle:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -TOGGLE_MARGIN, TOGGLE_MARGIN)
  return "window"
end

local function MakeMarks()
  marks = { badges = {} }

  local outline = Mark(48, 48)
  local texture = outline:CreateTexture(nil, "OVERLAY")
  texture:SetTexture(ns.MEDIA .. "outline")
  texture:SetAllPoints()
  texture:SetVertexColor(unpack(ns.COLORS.accent))
  outline.elapsed = 0
  -- It pulses while you have a point to spend; otherwise it just shows the way.
  outline:SetScript("OnUpdate", function(self, delta)
    if not (self.pulse and ns.GetSetting("animations")) then
      self:SetAlpha(self.pulse and 1 or 0.7)
      return
    end
    self.elapsed = self.elapsed + delta
    self:SetAlpha(0.7 + 0.3 * math.cos(self.elapsed * 2 * math.pi / PULSE))
  end)
  marks.outline = outline

  local tabMark = Mark(8, 8)
  local dot = tabMark:CreateTexture(nil, "OVERLAY")
  dot:SetTexture(ns.MEDIA .. "circle")
  dot:SetAllPoints()
  dot:SetVertexColor(unpack(ns.COLORS.accent))
  marks.tabMark = tabMark

  marks.panel = MakePanel()
  marks.toggle = MakeToggle()
end

-- The silver number of a talent of the build (the points it gets): on the icon's top right
-- corner (other addons use the top left; the game has your rank at the bottom right).
local function Badge(i)
  local badge = marks.badges[i]
  if badge then return badge end
  badge = Mark(16, 16)
  ns.RoundedRect(badge, 4, ns.COLORS.header)
  badge.text = ns.Text(badge, 11, ns.COLORS.accent, nil, ns.DISPLAY_FONT)
  badge.text:SetJustifyH("CENTER")
  badge.text:SetJustifyV("MIDDLE")
  badge.text:SetPoint("CENTER", 0, 0)
  marks.badges[i] = badge
  return badge
end

local function HideMarks()
  if not marks then return end
  marks.outline:Hide()
  marks.tabMark:Hide()
  marks.panel:Hide()
  marks.toggle:Hide()
  for _, badge in ipairs(marks.badges) do badge:Hide() end
end

-- The build as a list, a row per point (per level) in the build's order:
-- { point, level (when it comes), tree, name, rank (the talent's rank with this point), max,
--   state = "done" | "next" | "later" }.
-- A point's level: one a level from level 10, earlier with the Talented perk (the points
-- you have beyond your level's say how many ranks of it you have).
function ns.TalentPlan(build, advice)
  local data = ClassData()
  if not (data and build) then return {} end
  local talented = 0
  if advice then
    local byLevel = math.max(0, Api.GetPlayerLevel() - FIRST_TALENT_LEVEL + 1)
    talented = math.min(MAX_TALENTED, math.max(0, advice.spent + advice.unspent - byLevel))
  end
  local ranks = {}
  for _, target in ipairs(advice and advice.targets or {}) do ranks[target.tree * 100 + target.talent] = target.rank end
  local rows, planned, point = {}, {}, 0
  for _, run in ipairs(build.order) do
    local tree, index, count = run[1], run[2], run[3]
    local key = tree * 100 + index
    local talent = data.trees[tree].talents[index]
    for _ = 1, count do
      point = point + 1
      planned[key] = (planned[key] or 0) + 1
      local row = {
        point = point, level = math.max(1, point + FIRST_TALENT_LEVEL - 1 - talented),
        tree = tree, name = Localized(talent.name), rank = planned[key], max = talent.max,
      }
      if (ranks[key] or 0) >= row.rank then
        row.state = "done"
      elseif advice and advice.point == point then
        row.state = "next"
      else
        row.state = "later"
      end
      rows[#rows + 1] = row
    end
  end
  return rows
end

-- Beside the window: on its right, or on its left when the screen has no room there.
local function PlacePanel(panel, window)
  Above(panel, window, 50)
  panel:ClearAllPoints()
  local scale = window:GetEffectiveScale() / UIParent:GetEffectiveScale()
  local right = UIParent:GetWidth() - (window:GetRight() or 0) * scale
  if right >= PANEL_WIDTH + GAP then
    panel:SetPoint("TOPLEFT", window, "TOPRIGHT", GAP, 0)
  elseif (window:GetLeft() or 0) * scale >= PANEL_WIDTH + GAP then
    panel:SetPoint("TOPRIGHT", window, "TOPLEFT", -GAP, 0)
  else
    panel:SetPoint("TOPRIGHT", window, "TOPRIGHT", -GAP, -GAP)
  end
end

function UpdatePanel(window, advice)
  local C, panel, build = ns.COLORS, marks.panel, ns.GetTalentBuild()
  if not build then
    panel:Hide()
    return
  end
  local data = ClassData()
  panel.build:SetText(("%s (%s)"):format(ns.TalentBuildName(build), build.split))

  -- As many rows as the window is tall, starting a little above the next point; the mouse
  -- wheel scrolls (panel.offset, cleared when the window opens or the next point changes).
  local rows = ns.TalentPlan(build, advice)
  local scale = window:GetEffectiveScale() / UIParent:GetEffectiveScale()
  local room = math.max(8, math.floor(((window:GetHeight() or 400) * scale - PANEL_TOP - 12) / ROW_HEIGHT))
  local nextPoint = advice and advice.point
  if panel.nextPoint ~= nextPoint then
    panel.nextPoint, panel.offset = nextPoint, nil
  end
  local last = math.max(1, #rows - room + 1)
  if not panel.offset then
    local nextRow = #rows
    for i, row in ipairs(rows) do
      if row.state ~= "done" then
        nextRow = i
        break
      end
    end
    panel.offset = nextRow - 3
  end
  panel.offset = math.max(1, math.min(panel.offset, last))
  local first = panel.offset
  panel.window = window

  -- Where the rows are in the whole list: a thin bar on the right edge.
  if #rows > room then
    local track = room * ROW_HEIGHT
    panel.thumb:SetHeight(math.max(12, track * room / #rows))
    panel.thumb:ClearAllPoints()
    panel.thumb:SetPoint("TOPRIGHT", -3, -PANEL_TOP - (track - panel.thumb:GetHeight()) * (first - 1) / (last - 1))
    panel.thumb:Show()
  else
    panel.thumb:Hide()
  end

  local used = 0
  for i = first, math.min(#rows, first + room - 1) do
    local row = rows[i]
    used = used + 1
    local line = panel.rows[used] or MakeRow(panel, used)
    ShowRow(line, true)
    line.level:SetText(row.level)
    local text = ("%s %d/%d"):format(row.name, row.rank, row.max)
    if row.tree ~= build.tab and data then
      text = ("%s  |cffbbbbc2%s|r"):format(text, Localized(data.trees[row.tree].name))
    end
    line.text:SetText(text)
    local done, now = row.state == "done", row.state == "next"
    line.text:SetTextColor(unpack(done and C.muted or C.text))
    line.level:SetTextColor(unpack(done and C.muted or (now and C.accent) or C.dim))
    line.strip:SetShown(now)
    line.edge:SetShown(now)
    if done then
      line.mark:SetTexture(ns.MEDIA .. "check")
      line.mark:SetVertexColor(unpack(C.done))
    elseif now then
      line.mark:SetTexture(ns.MEDIA .. "chevron")
      line.mark:SetVertexColor(unpack(C.accent))
    else
      line.mark:Hide()
    end
  end
  for i = used + 1, #panel.rows do ShowRow(panel.rows[i], false) end

  -- Nothing to do: why, under the rows.
  local note = (not advice and L.TALENT_NO_DATA) or (advice.done and L.TALENT_DONE) or (advice.stuck and L.TALENT_STUCK)
  local height = PANEL_TOP + used * ROW_HEIGHT + 10
  panel.note:ClearAllPoints()
  panel.note:SetPoint("TOPLEFT", 12, -height)
  panel.note:SetText(note or "")
  panel.note:SetShown(note ~= nil)
  if note then height = height + panel.note:GetStringHeight() + 10 end
  panel:SetHeight(math.floor(height + 0.5))
  PlacePanel(panel, window)
  panel:Show()
end

local function UpdateTalentFrame()
  local talents, modern, window = OpenWindow()
  if not (window and ns.GetSetting("talentAdvisor") and ClassData()) then
    HideMarks()
    return
  end
  if not marks then MakeMarks() end
  local advice = ns.talentAdvice

  -- The build's points on its talents.
  local shown = 0
  for _, entry in ipairs(advice and advice.targets or {}) do
    local button = ButtonOf(entry, modern)
    if button then
      shown = shown + 1
      local badge = Badge(shown)
      OnButton(badge, button, 2)
      badge:ClearAllPoints()
      badge:SetPoint("TOPRIGHT", button, "TOPRIGHT", 4, 4)
      badge.text:SetText(entry.target)
      badge.text:SetTextColor(unpack(entry.rank < entry.target and ns.COLORS.accent or ns.COLORS.muted))
      badge:Show()
    end
  end
  for i = shown + 1, #marks.badges do marks.badges[i]:Hide() end

  -- The next point.
  local outline = marks.outline
  local button = advice and advice.talent and ButtonOf(advice, modern)
  if button then
    OnButton(outline, button, 1)
    outline:ClearAllPoints()
    outline:SetPoint("TOPLEFT", button, "TOPLEFT", -5, 5)
    outline:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 5, -5)
    outline.pulse = advice.unspent > 0
    outline:Show()
  else
    outline:Hide()
  end

  -- Classic: a dot on the tab of the next point's tree, when the window shows another.
  local tab = not modern and advice and advice.talent and advice.tab ~= Api.GetSelectedTalentTab()
    and Api.GetTalentTabButton(advice.tab)
  if tab then
    Above(marks.tabMark, tab, 5)
    marks.tabMark:ClearAllPoints()
    marks.tabMark:SetPoint("CENTER", tab, "TOPRIGHT", -12, -8)
    marks.tabMark:Show()
  else
    marks.tabMark:Hide()
  end

  -- The list, and the switch that hides it (shown whenever there is a build to list).
  local toggle = marks.toggle
  if ns.GetTalentBuild() then
    toggle.placed = PlaceToggle(toggle, talents, window)
    toggle.Update()
    toggle:Show()
  else
    toggle:Hide()
  end
  if ns.GetSetting("talentList") then
    UpdatePanel(window, advice)
  else
    marks.panel:Hide()
  end
end

-- The window places its buttons as it opens: draw now and again a moment later. Read the
-- talents again first: when the game started they may not have been loaded yet.
local function WindowShown()
  if marks then marks.panel.offset = nil end -- the list starts at the next point again
  if ns.charDB then ns.RefreshTalents() else UpdateTalentFrame() end
  Api.After(0.2, UpdateTalentFrame)
  Api.After(0.8, UpdateTalentFrame)
end

local hookedTraits, hookedClassic = false, false
local function HookTalentFrame()
  local talents = Api.GetTalentsTab()
  if talents and not hookedTraits then
    hookedTraits = true
    talents:HookScript("OnShow", WindowShown)
    talents:HookScript("OnHide", HideMarks)
    local window = _G.PlayerSpellsFrame
    if window and window ~= talents and window.HookScript then window:HookScript("OnHide", HideMarks) end
    if talents:IsVisible() then WindowShown() end
  end

  local frame = Api.GetTalentFrame()
  if frame and not hookedClassic then
    hookedClassic = true
    frame:HookScript("OnShow", UpdateTalentFrame)
    frame:HookScript("OnHide", HideMarks)
    for _, name in ipairs({ "TalentFrame_Update", "PlayerTalentFrame_Update" }) do
      if Api.Lookup(name) then hooksecurefunc(name, UpdateTalentFrame) end
    end
    for tab = 1, 3 do
      local button = Api.GetTalentTabButton(tab)
      if button then button:HookScript("OnClick", UpdateTalentFrame) end
    end
  end
end

-- Opens the talent window (on the tree of the next point, where the window has a tab per tree).
function ns.OpenTalentAdvice()
  local advice = ns.talentAdvice
  if Api.OpenTalentFrame(advice and advice.tab) then
    HookTalentFrame()
    WindowShown()
  end
end

-- Keeping it current -------------------------------------------------------------------

-- "Corrupção Aprimorada 3/5"
function ns.TalentAdviceText(advice)
  return ("%s %d/%d"):format(advice.name, advice.rank, advice.max)
end

-- Nothing goes to the chat: the talent window has the list.
function ns.RefreshTalents()
  ns.talentAdvice = ns.TalentAdvice()
  UpdateTalentFrame()
  if ns.UpdateWindow then ns.UpdateWindow() end
  if ns.OnTalentsRefreshed then ns.OnTalentsRefreshed() end
  if ns.RefreshItemMarks then ns.RefreshItemMarks() end
end

-- /gm talents: the build and the next point.
function ns.PrintTalentAdvice()
  local build = ns.GetTalentBuild()
  if not build then
    ns.Print(L.TALENT_NO_BUILD)
    return
  end
  ns.Print(L.TALENT_SOURCE:format(ns.TalentBuildName(build)))
  local advice = ns.TalentAdvice()
  local total = ns.TALENT_POINTS or 51
  if not advice then
    ns.Print(L.TALENT_NO_DATA)
  elseif advice.done then
    ns.Print(L.TALENT_DONE)
  elseif advice.stuck then
    ns.Print(L.TALENT_STUCK)
  elseif advice.nextLevel then
    ns.Print(L.TALENT_NEXT_LEVEL:format(advice.nextLevel, ns.TalentAdviceText(advice),
      ns.TalentTreeName(advice.tree), advice.point, total))
  else
    ns.Print(L.TALENT_NEXT:format(ns.TalentAdviceText(advice), ns.TalentTreeName(advice.tree), advice.point, total))
  end
end

-- For /gm debug: what the game tells about talents and how it matched the data.
-- matched: talents of each of our trees found in the game ("17/17 18/18 17/17"), with the
-- game's tab where it has tabs ("17/17@1").
function ns.TalentDebugInfo()
  local _, modern, window = OpenWindow()
  local talentsTab, classic = Api.GetTalentsTab(), Api.GetTalentFrame()
  local info = {
    tabs = Api.GetNumTalentTabs(), matched = "-", source = "-",
    frame = (talentsTab and "PlayerSpellsFrame.TalentsFrame") or (classic and classic:GetName()) or "no window yet",
    open = window and (modern and "new" or "classic") or "closed",
  }
  local data, build = ClassData(), ns.GetTalentBuild()
  if data then
    local game, gameInfo = ReadGame(data)
    info.source, info.config, info.tree = gameInfo.source, gameInfo.config, gameInfo.tree
    local parts = {}
    for tree, ours in ipairs(data.trees) do
      local found = 0
      for _, talent in ipairs(ours.talents) do
        if game[tree] and game[tree].byPlace[Place(talent.tier, talent.column)] then found = found + 1 end
      end
      local tab = game[tree] and game[tree].tab
      parts[#parts + 1] = ("%d/%d%s"):format(found, #ours.talents, tab and ("@" .. tab) or "")
    end
    info.matched = table.concat(parts, " ")
  end
  info.build = build and ns.TalentBuildKey(build)
  local advice = ns.TalentAdvice()
  if advice then
    info.unspent, info.spent, info.unspentSource, info.nextLevel = advice.unspent, advice.spent, advice.pointsSource, advice.nextLevel
    info.advice = advice.talent and ("%s (%d)"):format(ns.TalentAdviceText(advice), advice.point)
      or (advice.done and "done") or "stuck"
    if window and advice.talent then info.button = ButtonOf(advice, modern) and "found" or "not found" end
  end
  -- The list's switch: where it went (beside "Apply changes" or the window's corner).
  info.list = ns.GetSetting("talentList") and "on" or "off"
  if window then info.listToggle = marks and marks.toggle:IsShown() and marks.toggle.placed or "hidden" end
  return info
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_LEVEL_UP")
events:RegisterEvent("ADDON_LOADED")
-- Talent changes: Classic's events and the trait system's (Forever).
-- TRAIT_CONFIG_LIST_UPDATED: the trait configs are loaded (a moment after you log in).
for _, event in ipairs({ "CHARACTER_POINTS_CHANGED", "PLAYER_TALENT_UPDATE", "TRAIT_CONFIG_UPDATED",
  "TRAIT_NODE_CHANGED", "TRAIT_TREE_CURRENCY_INFO_UPDATED", "TRAIT_CONFIG_LIST_UPDATED",
  "ACTIVE_COMBAT_CONFIG_CHANGED" }) do
  pcall(events.RegisterEvent, events, event)
end

-- Many talent events come at once (one per node): one refresh for them all.
local pending = false
local function RefreshSoon()
  if pending then return end
  pending = true
  Api.After(0.1, function()
    pending = false
    ns.RefreshTalents()
  end)
end

events:SetScript("OnEvent", function(_, event, arg1)
  if event == "ADDON_LOADED" then
    if arg1 == "Blizzard_PlayerSpells" or arg1 == "Blizzard_TalentUI" then
      HookTalentFrame()
      Api.After(0.5, HookTalentFrame) -- in case the window's parts come a moment after
    end
    return
  end
  if not ns.charDB then return end
  if event == "PLAYER_ENTERING_WORLD" then
    HookTalentFrame()
    -- The talents may come a few seconds after the loading screen, with no event of their own.
    Api.After(3, RefreshSoon)
  end
  RefreshSoon()
  -- Right after a level-up the game may not count the new point yet.
  if event == "PLAYER_LEVEL_UP" then Api.After(1, ns.RefreshTalents) end
end)

ns.OnSettingChanged(function(key)
  if key == "talentAdvisor" then ns.RefreshTalents() end
  if key == "talentList" then
    if marks then marks.panel.offset = nil end -- shown again: from the next point
    UpdateTalentFrame()
  end
end)
