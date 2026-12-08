-- guide.me: the quests on the world map.
-- On a zone or city map, a mark where each quest giver stands, for the quests this character
-- can do (race, class, faction; quests closed by another choice are left out):
--   yellow !     you can pick one up now
--   gray !       only low ones are left (gray: little XP)
--   yellow ?     a quest in your log is ready to hand in here
--   gray ?       a quest in your log ends here, not done yet
--   a number     its quests open at that level
--   dim !        its quests open after another quest (or more reputation)
-- Givers whose quests are all done get no mark. Under the mouse, the giver's quests and what
-- each one needs ("Opens at level 24", "after Crushridge Bounty"). In the map's bottom-left
-- corner, how many quests the map has for you; under the mouse, all of them.
-- Data: Data/QuestMap.lua, the same quest data as the guides.

local _, ns = ...
local L, Api = ns.L, ns.Api
local C, MEDIA = ns.COLORS, ns.MEDIA

local TICK = 0.1
local PIN_SIZE = 20 -- screen pixels, at any zoom
local GLYPH_SIZE = 13
local HOVER_SCALE = 1.2
local DISC_ALPHA = 0.9
local MAX_TOOLTIP_QUESTS = 30
-- Under guide.me's own dot, line and places, and under the player's arrow. Three bands, so
-- the marks you can act on are drawn over the others where givers stand close together.
local LAYER_LEVEL = 2200
local BAND = { ready = 2, available = 2, active = 1, trivial = 1, level = 0, locked = 0 }

local EMPTY = {}

-- What a mark shows, best first: an NPC with a quest to hand in and one to pick up shows the ?.
local ORDER = { ready = 1, available = 2, active = 3, trivial = 4, level = 5, locked = 6 }
local GIVER_STATES = { available = true, trivial = true, level = true, locked = true }

local function Data()
  return ns.questMapData
end

-- Quest state for this character --------------------------------------------------------

local ctx -- worked out again on every rebuild

local function NewContext()
  local classID = Api.GetPlayerClassID()
  local level = Api.GetPlayerLevel() or 1
  return {
    level = level,
    raceBit = ns.RACE_MASK[Api.GetPlayerRaceID() or 0],
    classBit = classID and 2 ^ (classID - 1),
    greenRange = Api.GetQuestGreenRange(level),
    notOffered = ns.charDB and ns.charDB.notOffered or EMPTY,
    learned = ns.db and ns.db.learnedPre or EMPTY,
    possible = {},
    rep = {},
    onQuest = {},
  }
end

local function IsDone(id)
  return ns.IsQuestDone(id)
end

local function OnQuest(id)
  local known = ctx.onQuest[id]
  if known == nil then
    known = Api.IsOnQuest(id)
    ctx.onQuest[id] = known
  end
  return known
end

local function Reputation(faction)
  if ctx.rep[faction] == nil then ctx.rep[faction] = Api.GetReputation(faction) or false end
  return ctx.rep[faction] or nil
end

local function Allowed(q)
  if q.r and ctx.raceBit and not ns.HasFlag(q.r, ctx.raceBit) then return false end
  if q.c and ctx.classBit and not ns.HasFlag(q.c, ctx.classBit) then return false end
  return true
end

-- Closed for good: another quest of a pair was chosen, the breadcrumb's quest is already
-- taken, you are past its level, or your reputation or spells rule it out.
local function Closed(q)
  for _, other in ipairs(q.x or EMPTY) do
    if IsDone(other) or OnQuest(other) then return true end
  end
  if q.b and (IsDone(q.b) or OnQuest(q.b)) then return true end
  if q.M and ctx.level > q.M then return true end
  if q.repMax then
    local value = Reputation(q.repMax[1])
    if value and value >= q.repMax[2] then return true end
  end
  if q.spell then
    local known = Api.IsSpellKnown(math.abs(q.spell))
    if known ~= nil and known ~= (q.spell > 0) then return true end
  end
  return false
end

-- Can this character still do the quest some day?
local function Possible(id)
  if ctx.possible[id] ~= nil then return ctx.possible[id] end
  ctx.possible[id] = true -- guards against loops in the data
  local q = Data().quests[id]
  local result = true
  if q and not (IsDone(id) or OnQuest(id)) then
    if not Allowed(q) or Closed(q) then
      result = false
    else
      for _, pre in ipairs(q.p or EMPTY) do
        if not (IsDone(pre) or Possible(pre)) then result = false end
      end
      if result and q.pa and #q.pa > 0 then
        result = false
        for _, pre in ipairs(q.pa) do
          if IsDone(pre) or Possible(pre) then
            result = true
            break
          end
        end
      end
    end
  end
  ctx.possible[id] = result
  return result
end

-- The first quest still to turn in before this one, nil when none, false when it can't open.
local function MissingBefore(id, q)
  local first
  for _, pre in ipairs(q.p or EMPTY) do
    if not IsDone(pre) then
      if not Possible(pre) then return false end
      first = first or pre
    end
  end
  if q.pa and #q.pa > 0 then
    local any, candidate = false, nil
    for _, pre in ipairs(q.pa) do
      if IsDone(pre) then
        any = true
        break
      end
      if not candidate and Possible(pre) then candidate = pre end
    end
    if not any then
      if not candidate then return false end
      first = first or candidate
    end
  end
  -- Learned in the game: the NPC only offered it after this one (Offers.lua).
  local learned = ctx.learned[id]
  if not first and learned and not IsDone(learned) then first = learned end
  return first
end

-- Returns the state and what it waits for:
--   nil (not for you), "done", "ready", "active", "available", "trivial",
--   "level" (+ the level), "locked" (+ "before" and the quest, "rep" or "offer").
local function QuestState(id)
  local q = Data().quests[id]
  if not (q and Allowed(q)) then return nil end
  if IsDone(id) then return "done" end
  if OnQuest(id) then
    if Api.IsQuestReady(id) then return "ready" end
    return "active"
  end
  if Closed(q) then return nil end
  local before = MissingBefore(id, q)
  if before == false then return nil end
  if before then return "locked", "before", before end
  if q.m and ctx.level < q.m then return "level", q.m end
  if q.rep then
    local value = Reputation(q.rep[1])
    if value and value < q.rep[2] then return "locked", "rep" end
  end
  if ctx.notOffered[id] then return "locked", "offer" end
  if q.l and q.l > 0 and ctx.level - q.l > ctx.greenRange then return "trivial" end
  return "available"
end

-- Names ----------------------------------------------------------------------------------

local function QuestName(id)
  local name = ns.GameQuestName and ns.GameQuestName(id) or Api.GetQuestName(id)
  if name then return name end
  local q = Data().quests[id]
  return ns.Localized(q and q[1]) or ("#" .. id)
end

local function PlaceName(kind, id)
  local book = kind == "npc" and Data().npcs or Data().objects
  local entry = book[id]
  -- (an NPC: the name the game showed first, Guide.lua)
  local learned = kind == "npc" and ns.LearnedNames and ns.LearnedNames("npcNames")
  return (learned and learned[id]) or ns.Localized(entry and entry[1]) or ("#" .. id)
end

-- Who gives and takes back what (made once) ----------------------------------------------

local index

local function Index()
  if index then return index end
  index = { give = { npc = {}, object = {} }, take = { npc = {}, object = {} } }
  local function add(book, list, id)
    for _, who in ipairs(list or EMPTY) do
      book[who] = book[who] or {}
      table.insert(book[who], id)
    end
  end
  for id, q in pairs(Data().quests) do
    add(index.give.npc, q.g, id)
    add(index.give.object, q.go, id)
    add(index.take.npc, q.t, id)
    add(index.take.object, q.to, id)
  end
  return index
end

-- The marks of one map: { kind, id, x, y, entries = { { id, state, detail, extra } }, done,
-- best }, and the map's own list of quests for the corner.
local function Collect(mapID)
  local pins, list, seen = {}, {}, {}
  local idx = Index()
  local function scan(kind, book)
    for id, entry in pairs(book) do
      local places = entry[2][mapID]
      local gives, takes = idx.give[kind][id], idx.take[kind][id]
      if places and (gives or takes) then
        local entries, done = {}, 0
        -- (a quest taken here and still in your log counts where it is handed in)
        for _, questID in ipairs(gives or EMPTY) do
          local state, detail, extra = QuestState(questID)
          if state == "done" then done = done + 1 end
          if GIVER_STATES[state] then
            entries[#entries + 1] = { id = questID, state = state, detail = detail, extra = extra }
          end
          if (GIVER_STATES[state] or state == "done") and not seen[questID] then
            seen[questID] = true
            list[#list + 1] = { id = questID, state = state, detail = detail, extra = extra }
          end
        end
        for _, questID in ipairs(takes or EMPTY) do
          local state = QuestState(questID)
          if state == "ready" or state == "active" then
            entries[#entries + 1] = { id = questID, state = state }
            if not seen[questID] then
              seen[questID] = true
              list[#list + 1] = { id = questID, state = state }
            end
          end
        end
        if #entries > 0 then
          local best
          for _, e in ipairs(entries) do
            if not best or ORDER[e.state] < ORDER[best] then best = e.state end
          end
          for i = 1, #places, 2 do
            pins[#pins + 1] = { kind = kind, id = id, x = places[i] / 100, y = places[i + 1] / 100,
              entries = entries, done = done, best = best }
          end
        end
      end
    end
  end
  scan("npc", Data().npcs)
  scan("object", Data().objects)
  return pins, list
end

-- Tooltip --------------------------------------------------------------------------------

local function Byte(value)
  return math.floor(value * 255 + 0.5)
end

local function Mark(texture, color)
  return ("|T%s%s:14:14:0:0:64:64:0:64:0:64:%d:%d:%d|t"):format(MEDIA, texture,
    Byte(color[1]), Byte(color[2]), Byte(color[3]))
end

local LOOK = {
  ready = { "query", C.quest, C.quest },
  available = { "bang", C.quest, C.quest },
  active = { "query", C.dim, C.dim },
  trivial = { "bang", C.dim, C.dim },
  level = { "bang", C.muted, C.dim },
  locked = { "bang", C.muted, C.dim },
}

local function Sorted(entries)
  local out = {}
  for i, e in ipairs(entries) do out[i] = e end
  table.sort(out, function(a, b)
    if ORDER[a.state] ~= ORDER[b.state] then return ORDER[a.state] < ORDER[b.state] end
    local qa, qb = Data().quests[a.id], Data().quests[b.id]
    local la, lb = qa and (qa.m or qa.l) or 0, qb and (qb.m or qb.l) or 0
    if la ~= lb then return la < lb end
    return a.id < b.id
  end)
  return out
end

-- The right-hand side of a quest's line: its level, or what it waits for.
local function Detail(e)
  local q = Data().quests[e.id] or EMPTY
  if e.state == "available" or e.state == "trivial" then
    if not (q.l and q.l > 0) then return "", C.dim end
    local r, g, b = Api.GetQuestDifficultyColor(q.l)
    return L.QMAP_LEVEL:format(q.l), r and { r, g, b } or C.dim
  end
  if e.state == "ready" then return L.QMAP_READY, C.text end
  if e.state == "active" then return L.QMAP_ACTIVE, C.dim end
  if e.state == "level" then return L.REASON_LEVEL:format(e.detail), C.dim end
  if e.detail == "before" then return L.QMAP_AFTER:format(QuestName(e.extra)), C.dim end
  if e.detail == "rep" then return L.QMAP_REPUTATION, C.dim end
  return L.REASON_NOT_OFFERED, C.dim
end

local function AddQuestLines(tooltip, entries)
  local shown = 0
  for _, e in ipairs(Sorted(entries)) do
    local look = LOOK[e.state]
    if look then
      if shown >= MAX_TOOLTIP_QUESTS then
        tooltip:AddLine(L.QMAP_MORE:format(#entries - shown), C.dim[1], C.dim[2], C.dim[3])
        return
      end
      shown = shown + 1
      local text, color = Detail(e)
      tooltip:AddDoubleLine(Mark(look[1], look[2]) .. " " .. QuestName(e.id), text,
        look[3][1], look[3][2], look[3][3], color[1], color[2], color[3])
    end
  end
end

local function AddDone(tooltip, done)
  if done <= 0 then return end
  local text = (done == 1 and L.QMAP_DONE_HERE_ONE or L.QMAP_DONE_HERE):format(done)
  tooltip:AddLine(Mark("check", C.done) .. " " .. text, C.done[1], C.done[2], C.done[3])
end

local function ShowPinTooltip(button)
  local pin = button.pin
  if not (pin and GameTooltip) then return end
  GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
  GameTooltip:AddLine(PlaceName(pin.kind, pin.id), C.text[1], C.text[2], C.text[3])
  AddQuestLines(GameTooltip, pin.entries)
  AddDone(GameTooltip, pin.done)
  GameTooltip:Show()
end

local function HideTooltip(owner)
  if GameTooltip and GameTooltip:GetOwner() == owner then GameTooltip:Hide() end
end

-- Marks on the map -----------------------------------------------------------------------

local layer, pool, used = nil, {}, 0
local corner
local built = {} -- what the marks were made for: map, canvas size, zoom
local dirty = true
local mapList = {} -- the quests of the map shown, for the corner

local function NewPin()
  local anchor = CreateFrame("Frame", nil, layer)
  anchor:SetSize(1, 1)
  local button = CreateFrame("Frame", nil, anchor)
  button:SetSize(PIN_SIZE, PIN_SIZE)
  button:SetPoint("CENTER", anchor, "CENTER", 0, 0)
  Api.SetHoverOnly(button)

  button.disc = button:CreateTexture(nil, "BACKGROUND")
  button.disc:SetTexture(MEDIA .. "circle")
  button.disc:SetAllPoints()
  button.disc:SetVertexColor(C.header[1], C.header[2], C.header[3], DISC_ALPHA)

  button.glyph = button:CreateTexture(nil, "ARTWORK")
  button.glyph:SetSize(GLYPH_SIZE, GLYPH_SIZE)
  button.glyph:SetPoint("CENTER", 0, 0)

  button.level = button:CreateFontString(nil, "ARTWORK")
  ns.SetFont(button.level, ns.DISPLAY_FONT, 9, "")
  button.level:SetPoint("CENTER", 0, 0)
  button.level:SetTextColor(C.dim[1], C.dim[2], C.dim[3])

  button:SetScript("OnEnter", function(self)
    self.hover = true
    self:SetScale(self.baseScale * HOVER_SCALE)
    ShowPinTooltip(self)
  end)
  button:SetScript("OnLeave", function(self)
    self.hover = false
    self:SetScale(self.baseScale)
    HideTooltip(self)
  end)
  button.baseScale = 1
  return { anchor = anchor, button = button }
end

local function Paint(button, pin)
  local look = LOOK[pin.best]
  local lowest
  if pin.best == "level" then
    for _, e in ipairs(pin.entries) do
      if e.state == "level" and (not lowest or e.detail < lowest) then lowest = e.detail end
    end
  end
  button.level:SetShown(lowest ~= nil)
  button.glyph:SetShown(lowest == nil)
  if lowest then
    button.level:SetText(lowest)
  else
    button.glyph:SetTexture(MEDIA .. look[1])
    button.glyph:SetVertexColor(look[2][1], look[2][2], look[2][3])
  end
end

local function HidePins()
  for i = 1, #pool do pool[i].anchor:Hide() end
  used = 0
end

-- The layer goes under the player's arrow on the map, like guide.me's line.
local function LayerLevel()
  local playerLevel = Api.GetWorldMapPlayerLevel()
  if playerLevel then return math.max(1, math.min(LAYER_LEVEL, playerLevel - 8)) end
  return LAYER_LEVEL
end

local function Rebuild(canvas, mapID)
  ctx = NewContext()
  local pins, list = Collect(mapID)
  mapList = list
  local base = LayerLevel()
  layer:SetFrameLevel(base)
  local width, height = canvas:GetWidth(), canvas:GetHeight()
  HidePins()
  for i, pin in ipairs(pins) do
    local p = pool[i]
    if not p then
      p = NewPin()
      pool[i] = p
    end
    p.button.pin = pin
    Paint(p.button, pin)
    p.anchor:ClearAllPoints()
    p.anchor:SetPoint("CENTER", canvas, "TOPLEFT", pin.x * width, -pin.y * height)
    p.anchor:SetFrameLevel(base + 1 + 2 * BAND[pin.best])
    p.button:SetFrameLevel(base + 2 + 2 * BAND[pin.best])
    p.anchor:Show()
    if p.button.hover then ShowPinTooltip(p.button) end
  end
  used = #pins
  built.map, built.width, built.height, built.scale = mapID, width, height, nil
  dirty = false
end

local function ApplyScale(scale)
  if built.scale == scale then return end
  built.scale = scale
  for i = 1, used do
    local button = pool[i].button
    button.baseScale = 1 / scale
    button:SetScale(button.baseScale * (button.hover and HOVER_SCALE or 1))
  end
end

-- The corner: how many quests this map has for you -----------------------------------------

local function Counts()
  local take, handIn, later, done = 0, 0, 0, 0
  for _, e in ipairs(mapList) do
    if e.state == "available" or e.state == "trivial" then
      take = take + 1
    elseif e.state == "ready" then
      handIn = handIn + 1
    elseif e.state == "level" or e.state == "locked" then
      later = later + 1
    elseif e.state == "done" then
      done = done + 1
    end
  end
  return take, handIn, later, done
end

local function CornerText()
  local take, handIn, later, done = Counts()
  if take + handIn + later + done == 0 then return nil end
  local parts = { L.QMAP_TAKE:format(take) }
  if handIn > 0 then parts[#parts + 1] = L.QMAP_HAND_IN:format(handIn) end
  if later > 0 then parts[#parts + 1] = (later == 1 and L.QMAP_LATER_ONE or L.QMAP_LATER):format(later) end
  if done > 0 then parts[#parts + 1] = (done == 1 and L.QMAP_DONE_ONE or L.QMAP_DONE):format(done) end
  return L.QMAP_SUMMARY:format(table.concat(parts, ", "))
end

local function ShowCornerTooltip(self)
  if not GameTooltip then return end
  GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
  GameTooltip:AddLine(ns.ZoneName(built.map), C.text[1], C.text[2], C.text[3])
  local open = {}
  for _, e in ipairs(mapList) do
    if e.state ~= "done" then open[#open + 1] = e end
  end
  AddQuestLines(GameTooltip, open)
  local _, _, _, done = Counts()
  AddDone(GameTooltip, done)
  GameTooltip:Show()
end

local function EnsureCorner(container)
  if corner then return corner end
  corner = CreateFrame("Frame", nil, container)
  corner:SetPoint("BOTTOMLEFT", container, "BOTTOMLEFT", 8, 8)
  corner:SetFrameLevel(container:GetFrameLevel() + 2600)
  corner.background = ns.RoundedRect(corner, 4, { C.header[1], C.header[2], C.header[3], DISC_ALPHA })
  corner.mark = corner:CreateTexture(nil, "ARTWORK")
  corner.mark:SetTexture(MEDIA .. "bang")
  corner.mark:SetVertexColor(C.quest[1], C.quest[2], C.quest[3])
  corner.mark:SetSize(12, 12)
  corner.mark:SetPoint("LEFT", 6, 0)
  corner.text = corner:CreateFontString(nil, "ARTWORK")
  ns.SetFont(corner.text, ns.FONT, 11, "")
  corner.text:SetShadowOffset(1, -1)
  corner.text:SetShadowColor(0, 0, 0, 0.8)
  corner.text:SetTextColor(C.text[1], C.text[2], C.text[3])
  corner.text:SetPoint("LEFT", corner.mark, "RIGHT", 4, 0)
  Api.SetHoverOnly(corner)
  corner:SetScript("OnEnter", ShowCornerTooltip)
  corner:SetScript("OnLeave", HideTooltip)
  return corner
end

local function UpdateCorner(container)
  local text = container and CornerText()
  if not text then
    if corner then corner:Hide() end
    return
  end
  EnsureCorner(container)
  corner.text:SetText(text)
  corner:SetSize(corner.text:GetStringWidth() + 28, 22)
  corner:Show()
end

-- Updates --------------------------------------------------------------------------------

local function Enabled()
  return ns.GetSetting("questMap") and not ns.IsAllHidden() and Data() ~= nil
end

local function HideAll()
  if layer then layer:Hide() end
  if corner then corner:Hide() end
  built.map = nil
end

local function Update()
  local canvas, mapID, scale = Api.GetWorldMapCanvas()
  if not (canvas and mapID and Enabled()) then
    if built.map or (corner and corner:IsShown()) then HideAll() end
    return
  end
  if not layer then
    layer = CreateFrame("Frame", nil, canvas)
    layer:SetAllPoints(canvas)
    layer:SetFrameLevel(LAYER_LEVEL)
  end
  layer:Show()
  if dirty or built.map ~= mapID or built.width ~= canvas:GetWidth() or built.height ~= canvas:GetHeight() then
    Rebuild(canvas, mapID)
    UpdateCorner(canvas:GetParent())
  end
  ApplyScale(scale)
end

local ticker = CreateFrame("Frame", nil, UIParent)
local elapsed = 0
ticker:SetScript("OnUpdate", function(_, delta)
  elapsed = elapsed + delta
  if elapsed < TICK then return end
  elapsed = 0
  Update()
end)

-- Quests taken, done or handed in, a new level: the guide refreshes, the marks too.
ns.OnGuideUpdate(function() dirty = true end)
ns.OnSettingChanged(function() dirty = true end)

-- For /gm debug: the marks of the map shown (or the last one).
function ns.QuestMapDebugInfo()
  local take, handIn, later, done = Counts()
  return {
    enabled = Enabled() and true or false,
    mapID = built.map,
    pins = used,
    take = take, handIn = handIn, later = later, done = done,
    greenRange = ctx and ctx.greenRange,
    clickThrough = pool[1] and pool[1].button.SetMouseClickEnabled ~= nil or nil,
  }
end

-- True when a quest asks for more reputation than you have: its NPC doesn't offer it yet.
-- False when it asks for none or the game can't tell.
function ns.QuestNeedsReputation(questID)
  local data = Data()
  local q = data and data.quests[questID]
  if not (q and q.rep) then return false end
  local value = Api.GetReputation(q.rep[1])
  return value ~= nil and value < q.rep[2]
end

-- For the Gear tab (Gear.lua): what a quest is for this character now (QuestState: nil when not
-- for you, "done", "ready", "active", "available", "trivial", "level", "locked") and its name, in
-- a context made now. A quest gives gear while it isn't done and could still be yours.
function ns.QuestMapLookup()
  if not Data() then return nil end
  ctx = NewContext()
  return QuestState, QuestName
end
