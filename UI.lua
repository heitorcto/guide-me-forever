-- guide.me: the guide window.
-- Flat and quiet: a neutral dark panel, crisp text, one silver accent (the same as the arrow
-- and the map's dot and line), quest names in the game's gold. Where you are going on top, then a line for each
-- thing to do there, with its mark (! pick up, ? hand in, a diamond for objectives) and the
-- current one on a lighter strip; the next stops below, then your level and the zone.
-- All art is drawn from scratch (media/ is drawn by our own scripts).

local _, ns = ...
local L, Api = ns.L, ns.Api

local MEDIA = "Interface\\AddOns\\GuideMe\\media\\"
-- Open Sans (Apache 2.0, media/fonts/): a normal-width sans made for screens.
local BODY = MEDIA .. "fonts\\OpenSans-Regular.ttf"
local DISPLAY = MEDIA .. "fonts\\OpenSans-Bold.ttf" -- titles

-- The letters to choose from (22/11/2026, the user's call: fonts made for easy reading),
-- in Window > Letters: each one's body face and titles' face (the ones without a bold use the
-- regular for titles), all under the SIL Open Font License 1.1 (media/fonts/LICENSE-*.txt).
-- Atkinson Hyperlegible was drawn for low vision; Lexend, to read faster.
local FONT_DIR = MEDIA .. "fonts\\"
ns.FONT_CHOICES = { "opensans", "atkinson", "lexend", "noto", "roboto", "fira" }
ns.FONT_FACES = {
  opensans = { name = "Open Sans", body = BODY, display = DISPLAY },
  atkinson = { name = "Atkinson Hyperlegible", body = FONT_DIR .. "AtkinsonHyperlegible-Regular.ttf",
    display = FONT_DIR .. "AtkinsonHyperlegible-Bold.ttf" },
  lexend = { name = "Lexend", body = FONT_DIR .. "Lexend-Regular.ttf" },
  noto = { name = "Noto Sans", body = FONT_DIR .. "NotoSans-Regular.ttf" },
  roboto = { name = "Roboto", body = FONT_DIR .. "Roboto-Regular.ttf" },
  fira = { name = "Fira Sans", body = FONT_DIR .. "FiraSans-Regular.ttf" },
}
-- An outline round the letters, for busy backgrounds: the game's flags.
ns.FONT_OUTLINE_CHOICES = { "none", "thin", "thick" }
ns.FONT_OUTLINES = { none = "", thin = "OUTLINE", thick = "THICKOUTLINE" }

-- Every text and edit box of the guide.me in one of our faces, with what it was given: a new
-- choice changes them all at once, without /reload (weak keys: a text gone is forgotten).
local fontRegions = setmetatable({}, { __mode = "k" })
local function FontFace(font)
  local face = ns.FONT_FACES[ns.GetSetting("font")] or ns.FONT_FACES.opensans
  if font == DISPLAY then return face.display or face.body end
  if font == BODY then return face.body end
  return font
end
local function FontFlags(flags)
  local outline = ns.FONT_OUTLINES[ns.GetSetting("fontOutline")] or ""
  if outline == "" or (flags or ""):find("OUTLINE") then return flags or "" end
  return (flags and flags ~= "") and (flags .. "," .. outline) or outline
end
-- Sets a font on a text or an edit box: ours (BODY, DISPLAY) in the letters and outline chosen
-- in the options, any other as it is.
function ns.SetFont(region, font, size, flags)
  font = font or BODY
  local kept = fontRegions[region]
  if not kept then
    kept = { text = region:GetObjectType() == "FontString" } -- (not the edit boxes)
    fontRegions[region] = kept
  end
  kept.font, kept.size, kept.flags = font, size, flags
  return region:SetFont(FontFace(font), size, FontFlags(flags))
end
-- A font that stays whatever is chosen (the cards of the letters in the options, each in its own).
function ns.FixFont(region, font, size, flags)
  fontRegions[region] = nil
  return region:SetFont(font, size, flags or "")
end
local function ApplyFonts()
  for region, kept in pairs(fontRegions) do
    region:SetFont(FontFace(kept.font), kept.size, FontFlags(kept.flags))
  end
end

-- Texts the game stops drawing (27/11/2026, prints of the user in Tanaris: three of the four
-- rows of the "reach level N" choice blank, their marks still there; and now and then the
-- window's x). Not seen outside the game: the texts were right. The likely cause is the game's
-- own drawing of the letters: a text keeps the letters laid out when it was set, the same words
-- set again aren't laid out again, and the letters drawn can be lost (the game's store of them is
-- shared by every addon, face and size), so a text that doesn't change stays blank. So the
-- guide.me's texts on screen are laid out again every few seconds (set to nothing and back:
-- the game draws after the code runs, so the eye never sees it), and all of them, with their
-- face, after a loading screen and a new choice of letters. The ones found measuring nothing
-- go to GuideMeDB.textRedraw (and /gm debug), to learn whether that is how a blank text shows.
local REDRAW_EVERY = 3
local REDRAW_SAMPLES = 12
local function NoteBlank(region, kept, text)
  local db = ns.db
  if not (db and text:find("%S")) then return end
  local log = db.textRedraw
  if type(log) ~= "table" then
    log = { blank = 0, samples = {} }
    db.textRedraw = log
  end
  log.blank = (log.blank or 0) + 1
  local font, size = region:GetFont()
  local samples = log.samples
  local sample = ("%s %s %s: %s"):format(date("%Y-%m-%d %H:%M:%S"), tostring(font and font:match("[^\\/]+$")),
    tostring(size or kept.size), text:sub(1, 60))
  if #samples >= REDRAW_SAMPLES then table.remove(samples, 1) end
  samples[#samples + 1] = sample
end
local function Redraw(withFont, onScreen)
  for region, kept in pairs(fontRegions) do
    if kept.text and (not onScreen or region:IsVisible()) then
      if withFont then region:SetFont(FontFace(kept.font), kept.size, FontFlags(kept.flags)) end
      local text = region:GetText()
      if text and text ~= "" then
        if onScreen and (region:GetStringWidth() or 0) < 0.5 then NoteBlank(region, kept, text) end
        region:SetText("")
        region:SetText(text)
      end
    end
  end
end
-- `all`: every text of the guide.me, with its face again; otherwise only those on screen.
function ns.RedrawTexts(all)
  if ns.ThemeQuiet then ns.ThemeQuiet(Redraw, all, not all) else Redraw(all, not all) end
end
-- For /gm debug: how many texts, how many on screen, those on screen measuring nothing now
-- (with their face and what the game says it uses), and what the redraw saw before.
function ns.TextsReport()
  local report = { texts = 0, onScreen = 0, blankNow = {}, face = ns.GetSetting("font") }
  for region, kept in pairs(fontRegions) do
    if kept.text then
      report.texts = report.texts + 1
      if region:IsVisible() then
        report.onScreen = report.onScreen + 1
        local text = region:GetText()
        if text and text:find("%S") and (region:GetStringWidth() or 0) < 0.5 and #report.blankNow < 20 then
          local font, size = region:GetFont()
          report.blankNow[#report.blankNow + 1] = ("%s %s (%s): %s"):format(tostring(font), tostring(size),
            tostring(FontFace(kept.font)), text:sub(1, 60))
        end
      end
    end
  end
  local log = ns.db and ns.db.textRedraw -- (a copy: the same table twice in the saved file)
  report.redrawBlank = type(log) == "table" and log.blank or 0
  return report
end

do
  -- The texts made before the saved settings came (the window is built as the addon loads)
  -- take them at login; a new choice, at once, and the window lays itself out again.
  local login = CreateFrame("Frame")
  login:RegisterEvent("PLAYER_LOGIN")
  login:RegisterEvent("PLAYER_ENTERING_WORLD")
  login:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
      if ns.GetSetting("font") ~= "opensans" or ns.GetSetting("fontOutline") ~= "none" then ApplyFonts() end
      return
    end
    -- After each loading screen, everything again (the faces may load while the texts are set).
    Api.After(1, function() ns.RedrawTexts(true) end)
    Api.After(4, function() ns.RedrawTexts(true) end)
  end)
  ns.OnSettingChanged(function(key)
    if key ~= "font" and key ~= "fontOutline" then return end
    ApplyFonts()
    if ns.Refresh then ns.Refresh() end
    if ns.PreviewArrow then ns.PreviewArrow() end
    Api.After(0.5, function() ns.RedrawTexts(true) end)
  end)
  local wait = 0
  login:SetScript("OnUpdate", function(_, elapsed)
    wait = wait + elapsed
    if wait < REDRAW_EVERY then return end
    wait = 0
    ns.RedrawTexts(false)
  end)
end

local WIDTH = 316 -- to start with: the grip in the bottom-right corner makes it wider or narrower
local MIN_WIDTH, MAX_WIDTH = 260, 640
local PAD = 14
local HEADER_HEIGHT = 30
local MARK = 13 -- the marks in front of each line
local MARK_X = PAD + 6 -- centre of the marks
local TEXT_X = PAD + 20 -- where the text after a mark starts
local ROW_PAD = 8 -- above and below each line's text (the rows of the new look, 05/12/2026)
local TEXT_WIDTH = WIDTH - TEXT_X - PAD

local function RGB(hex, alpha)
  return {
    tonumber(hex:sub(1, 2), 16) / 255,
    tonumber(hex:sub(3, 4), 16) / 255,
    tonumber(hex:sub(5, 6), 16) / 255,
    alpha or 1,
  }
end

local C = {
  window = RGB("232327"), -- solid: nothing of the game shows through
  header = RGB("1A1A1D"), -- the title bar, a step darker
  card = RGB("2E2E33"), -- the selected row
  line = RGB("FFFFFF", 0.06),
  text = RGB("F2F2F2"),
  dim = RGB("BBBBC2"), -- secondary text, still easy to read
  muted = RGB("7C7C85"), -- done and skipped
  quest = RGB("FFD100"), -- the game's own quest yellow, for quest names only
  -- A repeatable quest's name and mark, blue like the game's (13/11/2026, a tester: "a
  -- interrogação azul" tells at a glance that it is one of those).
  repeatable = RGB("5EB8FF"),
  mob = RGB("FF6B6B"), -- the names of creatures to kill (or that drop what you need)
  -- The one colour: bars, the current line, selection, links, the arrow and the map's dot.
  -- It is almost the body text's white, so links also get a line under them (ns.LinkStyle).
  accent = RGB("ECECF1"),
  done = RGB("5CBF4A"), -- the tick of a done line
  warning = RGB("F0883E"),
  danger = RGB("E05555"),
  track = RGB("FFFFFF", 0.10),
  hover = RGB("FFFFFF", 0.06),
  badgeText = RGB("232327"),
  none = { 1, 1, 1, 0 },
}
C.xp, C.zone = C.accent, C.done -- (the zone's bar green, what is done of it: the new look, 05/12/2026)
C.current = { C.accent[1], C.accent[2], C.accent[3], 0.10 } -- behind the line to do now
C.doneStrip = { C.done[1], C.done[2], C.done[3], 0.15 } -- behind a line that is done
C.doneText = C.dim -- the text of a done line, readable on its green strip
C.accept, C.turnin, C.complete = C.quest, C.quest, C.accent
ns.COLORS = C
ns.MEDIA = MEDIA
ns.FONT = BODY
ns.DISPLAY_FONT = DISPLAY

-- (and the route plan's travel steps: fly, learn a flight path, home, hearth, boat, walk)
local ACTION_COLOR = { accept = C.quest, complete = C.accent, turnin = C.quest, level = C.accent,
  fly = C.accent, fp = C.accent, sethearth = C.accent, hearth = C.accent, ride = C.accent, ["goto"] = C.accent,
  buy = C.accent, prof = C.accent, task = C.accent }
local ACTION_MARK = { accept = "bang", complete = "objective", turnin = "query", level = "levelup",
  fly = "chevron", fp = "ring", sethearth = "hearth", hearth = "hearth", ride = "chevron", ["goto"] = "chevron",
  buy = "coins", prof = "objective", task = "objective" } -- (prof: a profession guide's step, ProfGuide.lua)
ns.ACTION_COLOR = ACTION_COLOR
ns.ACTION_MARK = ACTION_MARK

local QUEST_CODE = "|cffffd100"
local REPEATABLE_CODE = "|cff5eb8ff" -- C.repeatable
local DIM_CODE = "|cffbbbbc2"
local MOB_CODE = "|cffff6b6b" -- C.mob

-- Building blocks -------------------------------------------------------------

-- Rounded rectangle filling `frame`: four quarter circles for the corners and three
-- solid bands. Returns an object with :SetColor(r, g, b, a).
-- `inset` (optional): that many pixels inside the frame's edges; `sublevel`: the draw layer's
-- sublevel (an edge drawn under the fill: ns.EdgedRect).
function ns.RoundedRect(frame, radius, color, layer, inset, sublevel)
  local textures = {}
  local i = inset or 0
  local function New()
    local texture = frame:CreateTexture(nil, layer or "BACKGROUND", nil, sublevel)
    textures[#textures + 1] = texture
    return texture
  end

  local function Corner(point, left, right, top, bottom)
    local corner = New()
    corner:SetTexture(MEDIA .. "circle")
    corner:SetTexCoord(left, right, top, bottom)
    corner:SetSize(radius, radius)
    local x = point:find("LEFT") and i or -i
    local y = point:find("TOP") and -i or i
    corner:SetPoint(point, x, y)
  end
  Corner("TOPLEFT", 0, 0.5, 0, 0.5)
  Corner("TOPRIGHT", 0.5, 1, 0, 0.5)
  Corner("BOTTOMLEFT", 0, 0.5, 0.5, 1)
  Corner("BOTTOMRIGHT", 0.5, 1, 0.5, 1)

  local top = New()
  top:SetPoint("TOPLEFT", radius + i, -i)
  top:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", -radius - i, -radius - i)
  local bottom = New()
  bottom:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", radius + i, radius + i)
  bottom:SetPoint("BOTTOMRIGHT", -radius - i, i)
  local middle = New()
  middle:SetPoint("TOPLEFT", i, -radius - i)
  middle:SetPoint("BOTTOMRIGHT", -i, radius + i)

  local rect = {}
  function rect:SetColor(r, g, b, a)
    for i, texture in ipairs(textures) do
      if i <= 4 then
        texture:SetVertexColor(r, g, b, a or 1)
      else
        texture:SetColorTexture(r, g, b, a or 1)
      end
    end
  end
  rect:SetColor(unpack(color))
  return rect
end

-- A panel's background with a 1 px edge round it (05/12/2026, the new look): the edge a faint
-- line of the text colour (so every theme draws it), the fill one pixel inside. Returns the fill.
C.edge = { 1, 1, 1, 0.15 }
function ns.EdgedRect(frame, radius, color, edge)
  ns.RoundedRect(frame, radius + 1, edge or C.edge, "BACKGROUND", 0, -8)
  return ns.RoundedRect(frame, radius, color, "BACKGROUND", 1, -7)
end

-- A band across the top of `frame` (a title bar), `height` tall, rounded at the top like
-- the frame. Drawn on the frame itself, just above its background, so the frame's own
-- texts and icons stay on top of it.
function ns.TopBand(frame, height, radius, color, inset)
  local i = inset or 0
  local function New()
    return frame:CreateTexture(nil, "BACKGROUND", nil, 1)
  end
  local left, right = New(), New()
  left:SetTexture(MEDIA .. "circle")
  left:SetTexCoord(0, 0.5, 0, 0.5)
  left:SetSize(radius, radius)
  left:SetPoint("TOPLEFT", i, -i)
  right:SetTexture(MEDIA .. "circle")
  right:SetTexCoord(0.5, 1, 0, 0.5)
  right:SetSize(radius, radius)
  right:SetPoint("TOPRIGHT", -i, -i)
  left:SetVertexColor(unpack(color))
  right:SetVertexColor(unpack(color))
  local top, body = New(), New()
  top:SetPoint("TOPLEFT", radius + i, -i)
  top:SetPoint("TOPRIGHT", -radius - i, -i)
  top:SetHeight(radius)
  body:SetPoint("TOPLEFT", i, -radius - i)
  body:SetPoint("TOPRIGHT", -i, -radius - i)
  body:SetHeight(height - radius - i)
  top:SetColorTexture(unpack(color))
  body:SetColorTexture(unpack(color))
  -- a hairline under the band (the new look, 05/12/2026)
  local rule = frame:CreateTexture(nil, "BORDER")
  rule:SetColorTexture(unpack(C.line))
  rule:SetHeight(1)
  rule:SetPoint("TOPLEFT", i, -height)
  rule:SetPoint("TOPRIGHT", -i, -height)
  return rule
end

-- A text in the body face (or `font`, e.g. ns.DISPLAY_FONT).
function ns.Text(parent, size, color, flags, font)
  local text = parent:CreateFontString(nil, "OVERLAY")
  ns.SetFont(text, font or BODY, size, flags or "")
  text:SetTextColor(unpack(color))
  text:SetShadowColor(0, 0, 0, 0.8) -- like the game's own text: crisp over anything
  text:SetShadowOffset(1, -1)
  text:SetJustifyH("LEFT")
  text:SetJustifyV("TOP")
  return text
end
local Text = ns.Text

-- Text button with a quiet hover background.
function ns.FlatButton(parent, width, height, label, size, onClick)
  local button = CreateFrame("Button", nil, parent)
  button:SetSize(width, height)
  local background = ns.RoundedRect(button, math.min(5, height / 2), C.none)
  local text = Text(button, size, C.dim)
  text:SetJustifyH("CENTER")
  text:SetJustifyV("MIDDLE")
  text:SetPoint("CENTER", 0, 0)
  text:SetText(label)
  button.background, button.text = background, text
  button.restColor, button.textColor = C.none, C.dim
  button:SetScript("OnEnter", function()
    background:SetColor(unpack(C.hover))
    text:SetTextColor(unpack(C.text))
  end)
  button:SetScript("OnLeave", function()
    background:SetColor(unpack(button.restColor))
    text:SetTextColor(unpack(button.textColor))
  end)
  button:SetScript("OnClick", onClick)
  return button
end
local FlatButton = ns.FlatButton

-- Button with one of our icons (media/<icon>.tga); mirrored = flipped left-right.
function ns.IconButton(parent, size, icon, onClick, mirrored)
  local button = CreateFrame("Button", nil, parent)
  button:SetSize(size, size)
  local background = ns.RoundedRect(button, math.min(5, size / 2), C.none)
  local texture = button:CreateTexture(nil, "ARTWORK")
  texture:SetTexture(MEDIA .. icon)
  texture:SetSize(size - 8, size - 8)
  texture:SetPoint("CENTER", 0, 0)
  if mirrored then texture:SetTexCoord(1, 0, 0, 1) end
  texture:SetVertexColor(unpack(C.dim))
  button.icon = texture
  button:SetScript("OnEnter", function()
    background:SetColor(unpack(C.hover))
    texture:SetVertexColor(unpack(C.text))
  end)
  button:SetScript("OnLeave", function()
    background:SetColor(unpack(C.none))
    texture:SetVertexColor(unpack(C.dim))
  end)
  button:SetScript("OnClick", onClick)
  return button
end
local IconButton = ns.IconButton

-- Links: the text in the accent with a thin line under it, which turns solid on hover. The
-- silver accent is almost the body text's white, so the line is what says "you can click".
-- The text must not have a fixed width (the line follows the words).
-- Something you click, as a button (09/12/2026, the user: underlined words "are zero intuitive for
-- a button"): the words on a small card with a 1 px edge and a chevron at the end, lighter under
-- the mouse. The card hugs the words (padded round them), so a caller keeps anchoring the text
-- where it wants it: the text moves in by the padding on the side it is anchored to. The text is
-- re-parented to the card so it draws over the card's fill. Returns the card (hide it with the
-- text when there is nothing to click).
C.cardHover = RGB("3A3A40") -- (opaque: a see-through fill showed the edge under it, 09/12/2026)
local LINK_PAD_X, LINK_PAD_Y, LINK_CHEVRON = 9, 5, 12
ns.LINK_PAD = 2 * LINK_PAD_X + LINK_CHEVRON
function ns.LinkStyle(button, text)
  local card = CreateFrame("Frame", nil, button)
  card:SetFrameLevel(button:GetFrameLevel())
  card:SetPoint("TOPLEFT", text, "TOPLEFT", -LINK_PAD_X, LINK_PAD_Y)
  card:SetPoint("BOTTOMRIGHT", text, "BOTTOMRIGHT", LINK_PAD_X + LINK_CHEVRON, -LINK_PAD_Y)
  local edge = ns.RoundedRect(card, 5, C.edge, "BACKGROUND", 0, -8)
  local fill = ns.RoundedRect(card, 4, C.card, "BACKGROUND", 1, -7)
  local chevron = card:CreateTexture(nil, "ARTWORK")
  chevron:SetTexture(MEDIA .. "chevron")
  chevron:SetSize(10, 10)
  chevron:SetPoint("RIGHT", -LINK_PAD_X + 2, 0)
  text:SetParent(card)
  text:SetDrawLayer("OVERLAY")
  -- (in by the padding, on the side the text hangs from)
  if text:GetNumPoints() == 1 then
    local point, relative, relativePoint, x, y = text:GetPoint(1)
    x = (x or 0) + (point:find("RIGHT") and -(LINK_PAD_X + LINK_CHEVRON) or LINK_PAD_X)
    text:SetPoint(point, relative, relativePoint, x, y or 0)
  end
  if (button:GetHeight() or 0) < 22 then button:SetHeight(22) end
  local function Paint(over)
    fill:SetColor(unpack(over and C.cardHover or C.card))
    edge:SetColor(unpack(over and { 1, 1, 1, 0.3 } or C.edge))
    local color = over and C.text or C.accent
    text:SetTextColor(unpack(color))
    chevron:SetVertexColor(color[1], color[2], color[3], over and 1 or 0.7)
  end
  button:SetScript("OnEnter", function() Paint(true) end)
  button:SetScript("OnLeave", function() Paint(false) end)
  Paint(false)
  -- (no words, no card)
  hooksecurefunc(text, "SetText", function(_, value) card:SetShown(not card.off and value ~= nil and value ~= "") end)
  card:SetShown((text:GetText() or "") ~= "")
  return card
end

-- A line of text you can click (left aligned, as a small button: ns.LinkStyle).
local function LinkButton(parent, width, label, onClick)
  local button = CreateFrame("Button", nil, parent)
  button:SetSize(width, 18)
  local text = Text(button, 11, C.accent)
  text:SetJustifyV("MIDDLE")
  text:SetPoint("LEFT", 0, 0)
  text:SetText(label)
  button.text = text
  ns.LinkStyle(button, text)
  button:SetScript("OnClick", onClick)
  -- A label longer than the button ends in "..." (the underline follows the text).
  function button:SetLabel(label)
    text:SetWidth(0)
    text:SetWordWrap(false)
    text:SetText(label)
    local full = text.GetUnboundedStringWidth and text:GetUnboundedStringWidth() or text:GetStringWidth() or 0
    text:SetWidth(math.max(1, math.min(math.ceil(full) + 1, self:GetWidth() - ns.LINK_PAD)))
  end
  return button
end

-- A way to go on, as a button: a card with an icon, what it is in small letters ("Next segment,
-- level 54"), where to in bold, and a chevron. Under the mouse it lights up.
local function CardButton(parent, onClick)
  local button = CreateFrame("Button", nil, parent)
  button:SetSize(WIDTH - 2 * PAD, 44)
  local edge = ns.RoundedRect(button, 6, C.edge, "BACKGROUND", 0, -8)
  ns.RoundedRect(button, 5, C.card, "BACKGROUND", 1, -7)
  local shine = ns.RoundedRect(button, 5, C.none, "BACKGROUND", 1, -6)
  local icon = button:CreateTexture(nil, "ARTWORK")
  icon:SetSize(18, 18)
  icon:SetPoint("CENTER", button, "LEFT", 22, 0)
  icon:SetVertexColor(unpack(C.accent))
  local go = button:CreateTexture(nil, "ARTWORK")
  go:SetSize(14, 14)
  go:SetPoint("RIGHT", -10, 0)
  go:SetTexture(MEDIA .. "chevron")
  go:SetVertexColor(unpack(C.dim))
  local function Line(size, color, font, y)
    local text = Text(button, size, color, nil, font)
    text:SetWordWrap(false)
    text:SetPoint("TOPLEFT", 42, y)
    text:SetPoint("RIGHT", go, "LEFT", -8, 0)
    text:SetJustifyV("TOP")
    text:SetHeight(size + 4)
    return text
  end
  local caption = Line(10, C.dim, nil, -7)
  local title = Line(13, C.text, DISPLAY, -21)
  local function Rest()
    edge:SetColor(unpack(C.edge))
    shine:SetColor(unpack(C.none))
    go:SetVertexColor(unpack(C.dim))
  end
  button:SetScript("OnEnter", function()
    edge:SetColor(C.accent[1], C.accent[2], C.accent[3], 0.6)
    shine:SetColor(unpack(C.hover))
    go:SetVertexColor(unpack(C.accent))
  end)
  button:SetScript("OnLeave", Rest)
  button:SetScript("OnHide", Rest)
  button:SetScript("OnClick", onClick)
  function button:SetChoice(mark, what, where)
    icon:SetTexture(MEDIA .. mark)
    caption:SetText(what)
    title:SetText(where)
  end
  button:Hide()
  return button
end

-- Saved positions -----------------------------------------------------------------

function ns.UISettings(key)
  ns.db.ui = ns.db.ui or {}
  ns.db.ui[key] = ns.db.ui[key] or {}
  return ns.db.ui[key]
end

function ns.SavePosition(frame, key)
  local point, _, relativePoint, x, y = frame:GetPoint(1)
  local settings = ns.UISettings(key)
  settings.point, settings.relativePoint, settings.x, settings.y = point, relativePoint, x, y
end

function ns.RestorePosition(frame, key, point, relativePoint, x, y)
  local settings = ns.UISettings(key)
  frame:ClearAllPoints()
  if settings.point then
    frame:SetPoint(settings.point, UIParent, settings.relativePoint, settings.x, settings.y)
  else
    frame:SetPoint(point, UIParent, relativePoint, x, y)
  end
end

-- Dragging with the left button, unless "lock frames" is on.
function ns.MakeDraggable(frame, key)
  frame:SetMovable(true)
  frame:SetClampedToScreen(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", function(self)
    if not ns.GetSetting("lockFrames") then self:StartMoving() end
  end)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    ns.SavePosition(self, key)
  end)
end

-- Esc closes the frame.
function ns.CloseOnEscape(name)
  if type(UISpecialFrames) == "table" then
    table.insert(UISpecialFrames, name)
  end
end

-- Motion ------------------------------------------------------------------------------
-- Only where something changed: a line you just finished gets its tick with a short green
-- glow, an objective that moves on (3/9 to 4/9) blinks its mark, a finished stop stays a
-- moment with its ticks before the next one comes in from the side, and the bars fill up
-- instead of jumping. All of it can be turned off ("Animations" in the options).

local function Animated()
  return ns.GetSetting("animations")
end

local function OutCubic(t)
  return 1 - (1 - t) ^ 3
end

-- Overshoots a little, then settles (the tick "pops").
local function OutBack(t)
  local c1 = 2.2
  local c3 = c1 + 1
  return 1 + c3 * (t - 1) ^ 3 + c1 * (t - 1) ^ 2
end

local tweens = {}
local driver = CreateFrame("Frame")
driver:Hide()
driver:SetScript("OnUpdate", function()
  local now = Api.GetTime()
  for key, tween in pairs(tweens) do
    local t = math.min(1, (now - tween.start) / tween.duration)
    tween.fn(t)
    if t >= 1 then tweens[key] = nil end
  end
  if next(tweens) == nil then driver:Hide() end
end)

-- Runs fn(t) every frame for `duration` seconds, t from 0 to 1. One tween per key: a new one
-- replaces the old one.
local function Tween(key, duration, fn)
  tweens[key] = { start = Api.GetTime(), duration = duration, fn = fn }
  fn(0)
  driver:Show()
end

local function StopTween(key)
  tweens[key] = nil
end

local function Mix(a, b, k)
  return a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k
end

-- Progress bar ----------------------------------------------------------------------
-- A label on the left, a value on the right, a thin bar, and a quiet note under it.

local function ProgressBar(parent, color)
  local bar = {}
  -- One line: a long label ends in "..." before the value on the right (a wider window shows
  -- all of it).
  bar.label = Text(parent, 11, C.text)
  bar.label:SetWordWrap(false)
  bar.value = Text(parent, 11, C.dim)
  bar.value:SetJustifyH("RIGHT")
  bar.value:SetWordWrap(false)
  bar.note = Text(parent, 10, C.dim)

  bar.track = CreateFrame("Frame", nil, parent)
  bar.track:SetSize(WIDTH - 2 * PAD, 4)
  ns.RoundedRect(bar.track, 2, C.track)
  -- Ahead of the fill, fainter: how far the bar would get with something extra (your rested
  -- XP on the level bar), as the game's own XP bar shows it.
  bar.extra = CreateFrame("Frame", nil, bar.track)
  bar.extra:SetPoint("TOPLEFT")
  bar.extra:SetPoint("BOTTOMLEFT")
  bar.extra:SetFrameLevel(bar.track:GetFrameLevel() + 1)
  ns.RoundedRect(bar.extra, 2, { color[1], color[2], color[3], 0.3 })
  bar.extra:Hide()
  bar.fill = CreateFrame("Frame", nil, bar.track)
  bar.fill:SetPoint("TOPLEFT")
  bar.fill:SetPoint("BOTTOMLEFT")
  bar.fill:SetFrameLevel(bar.track:GetFrameLevel() + 2)
  ns.RoundedRect(bar.fill, 2, color)

  local function Draw(fraction)
    if fraction <= 0 then
      bar.fill:Hide()
    else
      bar.fill:Show()
      bar.fill:SetWidth(math.max(4, bar.track:GetWidth() * fraction))
    end
  end

  local function DrawExtra()
    local to = bar.extraTo
    if not to or to <= (bar.fraction or 0) then
      bar.extra:Hide()
    else
      bar.extra:Show()
      bar.extra:SetWidth(math.max(4, bar.track:GetWidth() * math.min(1, to)))
    end
  end

  -- How far the fainter part ahead of the fill goes (0..1), or nil for none.
  function bar:SetExtra(to)
    self.extraTo = to
    DrawExtra()
  end

  -- A new window width: the bar follows (unless it is filling up, which reads the width itself).
  function bar:SetWidth(w)
    self.track:SetWidth(w)
    self.note:SetWidth(w)
    if self.fraction and not tweens[self] then Draw(self.fraction) end
    DrawExtra()
  end

  -- key: what the bar measures (the guide, your level). It fills up smoothly while that
  -- stays the same; a new guide or a new level starts right away.
  function bar:Set(fraction, label, value, note, key)
    fraction = math.max(0, math.min(1, fraction or 0))
    local from = self.fraction
    local same = self.key == key
    self.fraction, self.key = fraction, key
    if Animated() and same and from and fraction > from and self.track:IsVisible() then
      Tween(self, 0.6, function(t) Draw(from + (fraction - from) * OutCubic(t)) end)
    elseif from ~= fraction or not same then
      StopTween(self)
      Draw(fraction)
    end
    self.label:SetText(label)
    self.value:SetText(value)
    self.note:SetText(note or "")
  end

  -- How wide the value on the right is (0 without one).
  function bar:ValueWidth()
    return (self.value:GetText() or "") ~= "" and (self.value:GetStringWidth() or 0) or 0
  end

  -- Places the bar with its top at y (negative, from the window's top); returns the new y.
  -- self.middle: the middle of the label row (for a button on it, beside the value).
  function bar:Place(y)
    local valueWidth = self:ValueWidth()
    self.middle = y - math.max(11, self.value:GetStringHeight() or 0) / 2
    self.label:SetWidth(math.max(40, self.track:GetWidth() - valueWidth - (valueWidth > 0 and 10 or 0)))
    self.label:ClearAllPoints()
    self.label:SetPoint("TOPLEFT", parent, "TOPLEFT", PAD, y)
    self.value:ClearAllPoints()
    self.value:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -PAD, y)
    self.track:ClearAllPoints()
    self.track:SetPoint("TOPLEFT", parent, "TOPLEFT", PAD, y - 16)
    y = y - 16 - 4
    local hasNote = (self.note:GetText() or "") ~= ""
    self.note:SetShown(hasNote)
    if hasNote then
      self.note:ClearAllPoints()
      self.note:SetPoint("TOPLEFT", parent, "TOPLEFT", PAD, y - 4)
      y = y - 4 - self.note:GetStringHeight()
    end
    return y
  end

  function bar:SetShown(shown)
    self.label:SetShown(shown)
    self.value:SetShown(shown)
    self.track:SetShown(shown)
    self.note:SetShown(shown and (self.note:GetText() or "") ~= "")
  end

  return bar
end

-- Window ------------------------------------------------------------------------

local window = CreateFrame("Frame", "GuideMeWindow", UIParent)
window:SetSize(WIDTH, 120)
window:SetFrameStrata("MEDIUM")
window:Hide()
ns.MakeDraggable(window, "window")
ns.EdgedRect(window, 8, C.window)
local width = WIDTH -- now: the corner grip changes it (ApplyWidth), saved in ui.window.width

-- The window hangs from its top-left corner: a stop with more lines makes it longer at the
-- bottom, and back / forward stay under the mouse while you click through the stops. The
-- game anchors a dragged frame by the side nearest the screen's edge, and the first place was
-- the middle of its right side: with those, every stop moved the top up or down.
local function PinTop()
  if window.moving then return end -- being dragged: the game has it until the drop
  local point, relativeTo, relativePoint = window:GetPoint(1)
  if point == "TOPLEFT" and relativePoint == "TOPLEFT" and (relativeTo == nil or relativeTo == UIParent) then
    return
  end
  local left, top = window:GetLeft(), window:GetTop()
  local parentLeft, parentTop = UIParent:GetLeft(), UIParent:GetTop()
  if not (left and top and parentLeft and parentTop) then return end
  local k = UIParent:GetEffectiveScale() / window:GetEffectiveScale() -- the same, unless scaled
  window:ClearAllPoints()
  window:SetPoint("TOPLEFT", UIParent, "TOPLEFT", left - parentLeft * k, top - parentTop * k)
  ns.SavePosition(window, "window")
end

window:SetScript("OnDragStart", function(self)
  if ns.GetSetting("lockFrames") then return end
  self.moving = true
  self:StartMoving()
end)
window:SetScript("OnDragStop", function(self)
  self:StopMovingOrSizing()
  self.moving = false
  PinTop()
  ns.SavePosition(self, "window")
end)

ns.TopBand(window, HEADER_HEIGHT - 2, 8, C.header, 1) -- the title bar, a step darker

-- Under the arrow's band, when the arrow sits in the window (Layout).
local dockLine = window:CreateTexture(nil, "ARTWORK")
dockLine:SetColorTexture(1, 1, 1, 0.08)
dockLine:SetHeight(1)
dockLine:Hide()
ns.GuideWindow = window -- (Arrow.lua puts the arrow in it)

local logo = window:CreateTexture(nil, "ARTWORK")
logo:SetTexture(MEDIA .. "icon")
logo:SetSize(14, 14)
logo:SetPoint("TOPLEFT", PAD - 2, -9)


-- The x minimizes the window to its title bar (05/12/2026, the user: "quero que o x seja o
-- minimizar mas com o ícone de x"); again, it opens. /gm hides the window altogether.
local collapseButton = IconButton(window, 18, "close", function()
  ns.ToggleCollapsed()
end)
collapseButton:SetPoint("TOPRIGHT", -8, -6)

local settingsButton = IconButton(window, 18, "gear", function()
  ns.ToggleSettings()
end)
settingsButton:SetPoint("RIGHT", collapseButton, "LEFT", -1, 0)
ns.settingsButton = settingsButton -- (WhatsNew.lua puts a dot on it while there is news unread)

-- All the guide's steps (StepList.lua).
local listButton = IconButton(window, 18, "list", function()
  ns.ToggleStepList()
end)
listButton:SetPoint("RIGHT", settingsButton, "LEFT", -1, 0)
listButton:HookScript("OnEnter", function(self)
  GameTooltip:SetOwner(self, "ANCHOR_TOP")
  GameTooltip:AddLine(L.LIST_BUTTON_TIP, C.text[1], C.text[2], C.text[3])
  GameTooltip:Show()
end)
listButton:HookScript("OnLeave", function() GameTooltip:Hide() end)
ns.listButton = listButton -- (for the tests)

-- The guide's name with a small down arrow: opens the guide picker.
local zoneButton = CreateFrame("Button", nil, window)
zoneButton:SetHeight(18)
zoneButton:SetPoint("LEFT", logo, "RIGHT", 4, 0)
zoneButton:SetPoint("RIGHT", listButton, "LEFT", -2, 0)
local zoneBackground = ns.RoundedRect(zoneButton, 5, C.none)
local zoneText = Text(zoneButton, 12, C.text, nil, DISPLAY)
zoneText:SetJustifyH("LEFT")
zoneText:SetJustifyV("MIDDLE")
zoneText:SetWordWrap(false)
zoneText:SetPoint("LEFT", 4, 0)
zoneText:SetPoint("RIGHT", zoneButton, "RIGHT", -4, 0)
zoneButton:SetScript("OnEnter", function()
  zoneBackground:SetColor(unpack(C.hover))
end)
zoneButton:SetScript("OnLeave", function()
  zoneBackground:SetColor(unpack(C.none))
end)
zoneButton:SetScript("OnClick", function()
  ns.OpenSettings("guides")
end)

-- The whole title bar drags the window (02/12/2026, the user: players grab the guide's name and
-- the buttons, not only the logo): the buttons on it pass a drag on to the window, and the click
-- that ends a drag does nothing.
for _, button in ipairs({ zoneButton, listButton, settingsButton, collapseButton }) do
  button:RegisterForDrag("LeftButton")
  button:SetScript("OnDragStart", function(self)
    self.dragging = true
    local start = window:GetScript("OnDragStart")
    if start then start(window) end
  end)
  button:SetScript("OnDragStop", function(self)
    self.dragging, self.droppedAt = nil, GetTime()
    local stop = window:GetScript("OnDragStop")
    if stop then stop(window) end
  end)
  -- (the game may send the click right after the drop, or not at all: a click within a moment
  -- of a drop is the drop's)
  local click = button:GetScript("OnClick")
  button:SetScript("OnClick", function(self, ...)
    if self.dragging or (self.droppedAt and GetTime() - self.droppedAt < 0.2) then return end
    if click then return click(self, ...) end
  end)
end

-- The stop's texts and lines sit on `body`, the window's size, so a new stop can come in
-- from the side as one piece (it doesn't take the mouse: dragging and the wheel still work).
local body = CreateFrame("Frame", nil, window)
body:SetPoint("TOPLEFT")
body:SetPoint("BOTTOMRIGHT")

-- What to do now: the stop's title (with back and forward), a line under it, the
-- lines, and the reward.
-- Where you are going, as a quiet one-line label next to back / forward (the lines below are
-- what matters, like in any step-by-step guide).
-- (05/12/2026, the new look: the stop's title stands out, in bold, with a hairline under it)
local stopTitle = Text(body, 13, C.text, nil, DISPLAY)
stopTitle:SetWordWrap(false)
local titleRule = body:CreateTexture(nil, "BORDER")
titleRule:SetColorTexture(unpack(C.line))
titleRule:SetHeight(1)

local forwardButton = IconButton(window, 18, "chevron", function() ns.StepForward() end)
local counter = Text(window, 10, C.dim)
counter:SetJustifyH("CENTER")
counter:SetJustifyV("MIDDLE")
counter:SetWordWrap(false)
local backButton = IconButton(window, 18, "chevron", function() ns.StepBack() end, true)
-- (what they do, and the wheel with Shift: the window doesn't take the wheel without it)
for _, b in ipairs({ { backButton, "UI_STEP_BACK_TIP" }, { forwardButton, "UI_STEP_NEXT_TIP" } }) do
  b[1]:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(L[b[2]], C.text[1], C.text[2], C.text[3])
    GameTooltip:AddLine(L.UI_STEP_WHEEL_TIP, C.dim[1], C.dim[2], C.dim[3], true)
    GameTooltip:AddLine(L.UI_STEP_MENU_TIP, C.dim[1], C.dim[2], C.dim[3], true)
    GameTooltip:Show()
  end)
  b[1]:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

-- "3 of 21", as wide as its longest text in this guide ("21 of 21"), so the back button
-- doesn't move a few pixels when the number goes from 9 to 10.
local function SetCounter(text, total)
  counter:SetText(L.UI_COUNTER:format(total, total))
  local longest = counter:GetStringWidth() or 0
  counter:SetText(text)
  longest = math.max(longest, counter:GetStringWidth() or 0)
  counter:SetWidth(longest > 0 and math.ceil(longest) + 6 or 0) -- 0: not measured yet, as wide as it needs
end

local detail = Text(body, 11, C.dim)
detail:SetWidth(WIDTH - 2 * PAD)
detail:SetSpacing(2)

-- Loading (13/11/2026, the user: "um loadingzinho em bola rodando, com o carregando embaixo e
-- centralizado"): from logging in or a /reload until the guide's first update, eight dots in a
-- ring, one lit going round, and "Loading the guide..." under them, in the middle.
local LOADING_HEIGHT = 74
local LOADING_DOTS, LOADING_RADIUS, LOADING_TURN = 8, 11, 0.9 -- seconds a turn
local loading = CreateFrame("Frame", nil, body)
loading:SetHeight(LOADING_HEIGHT)
loading:Hide()
loading.dots = {}
for i = 1, LOADING_DOTS do
  local dot = loading:CreateTexture(nil, "ARTWORK")
  dot:SetTexture(MEDIA .. "dot")
  dot:SetSize(6, 6)
  local a = (i - 1) / LOADING_DOTS * 2 * math.pi
  dot:SetPoint("CENTER", loading, "TOP", math.sin(a) * LOADING_RADIUS, -20 - math.cos(a) * LOADING_RADIUS)
  dot:SetVertexColor(unpack(C.accent))
  loading.dots[i] = dot
end
loading.text = Text(loading, 11, C.dim)
loading.text:SetJustifyH("CENTER")
loading.text:SetPoint("TOP", loading, "TOP", 0, -46)
loading.phase = 0
loading:SetScript("OnUpdate", function(self, elapsed)
  self.phase = (self.phase + elapsed / LOADING_TURN) % 1
  local lit = self.phase * LOADING_DOTS
  for i, dot in ipairs(self.dots) do
    -- the lit one bright, the ones behind it fading (a tail)
    local behind = (lit - (i - 1)) % LOADING_DOTS
    dot:SetAlpha(0.15 + 0.85 * math.max(0, 1 - behind / (LOADING_DOTS * 0.6)))
  end
end)

local rewardText = Text(body, 11, C.dim)
rewardText:SetWidth(TEXT_WIDTH)


-- The mouse wheel over the window goes back and forward through the stops, with Shift held
-- (22/11/2026, the user: a friend's guide jumped from step 43 to 63 "out of nowhere"; the wheel over
-- the window turned the steps instead of zooming the camera out, 17 turns for 20 steps). Without
-- Shift the window lets the wheel through to the camera: a frame that takes the wheel keeps it from
-- the game, so it takes it only while Shift is down (MODIFIER_STATE_CHANGED).
window:EnableMouseWheel(false)
window:SetScript("OnMouseWheel", function(_, delta)
  if not Api.IsShiftKeyDown() then return end
  if delta > 0 then ns.StepBack() else ns.StepForward() end
end)
local shiftWatch = CreateFrame("Frame")
pcall(shiftWatch.RegisterEvent, shiftWatch, "MODIFIER_STATE_CHANGED")
shiftWatch:SetScript("OnEvent", function(_, _, key)
  if type(key) ~= "string" or not key:find("SHIFT") then return end
  window:EnableMouseWheel(Api.IsShiftKeyDown() and true or false)
end)

local jumpButton = LinkButton(window, TEXT_WIDTH, L.UI_GO_TO_OPEN, function()
  ns.ResetCursor()
end)

-- Ends the side trip on: the class trainer's, a vendor's (Vendor.lua), the Professions tab's or
-- one of "Onde fica" (Where.lua). `trip`: state.trainer.
local function StopSideTrip(trip)
  if trip.whereTrip then
    ns.StopWhereTrip()
  elseif trip.profTrip then
    ns.StopProfessionTrip()
  elseif trip.vendorTrip then
    ns.StopVendorTrip(false)
  else
    ns.StopTrainerTrip(false)
  end
end

-- On a side trip, back to the guide's quests: a link right under the trip's line (Layout).
-- 19/11/2026: the user couldn't find how to give up a trip to a vendor; the way back was a row
-- at the window's bottom, below the screen's edge, and it said "Train: on the way to Jutak".
-- The same link under a class trainer or a vendor on the way skips it until the next level
-- (01/12/2026, a player in the Wetlands: nothing at the trainer he wanted or could pay for).
local tripBack = LinkButton(body, TEXT_WIDTH, L.UI_TRIP_BACK, function()
  local state = ns.current
  local target = state and state.trainer
  if not target then return end
  if state.trainerTrip then
    StopSideTrip(target)
  elseif target.onWay == "trainer" then
    ns.StopTrainerTrip(true)
  elseif target.onWay == "vendor" then
    ns.StopVendorTrip(true)
  end
end)
tripBack:Hide()
ns.tripBackButton = tripBack -- (for the tests)

-- After a finished zone segment: go to the next one in the route.
local nextButton = CardButton(window, function()
  local nextGuide = ns.current.nextGuide
  if nextGuide then ns.ChooseGuide(nextGuide.id) end
end)
-- ...or the dungeon of your level, as a choice (the route doesn't send you there).
local dungeonButton = CardButton(window, function()
  local dungeon = ns.current.nextDungeon
  if dungeon then ns.ChooseGuide(dungeon.id) end
end)

-- "Reach level N" with a long way to go: the better ways there, one row each (Guide.lua,
-- ns.LevelOptions: quests of your level elsewhere in the route, a dungeon), and killing mobs
-- last. A click on a way opens its guide; on the mobs, the way to their spot.
local LEVEL_ROWS = 4
local LEVEL_MARKS = {
  behind = { "bang", C.quest }, ahead = { "bang", C.quest },
  dungeon = { "objective", C.accent }, mobs = { "levelup", C.accent },
}
local levelRows = {}
for i = 1, LEVEL_ROWS do
  local row = CreateFrame("Button", nil, window)
  row:SetSize(WIDTH - 2 * PAD + 8, 22)
  row.background = ns.RoundedRect(row, 5, C.none)
  row.mark = row:CreateTexture(nil, "ARTWORK")
  row.mark:SetSize(MARK - 2, MARK - 2)
  row.mark:SetPoint("CENTER", row, "LEFT", MARK_X - (PAD - 4), 0)
  row.text = Text(row, 12, C.text)
  row.text:SetJustifyV("MIDDLE")
  row.text:SetWordWrap(false)
  row.text:SetWidth(TEXT_WIDTH)
  row.text:SetPoint("LEFT", TEXT_X - (PAD - 4), 0)
  row:SetScript("OnEnter", function(self)
    self.background:SetColor(unpack(C.hover))
    if self.tip then
      GameTooltip:SetOwner(self, "ANCHOR_LEFT")
      GameTooltip:AddLine(self.tip, C.text[1], C.text[2], C.text[3], true)
      GameTooltip:Show()
    end
  end)
  row:SetScript("OnLeave", function(self)
    self.background:SetColor(unpack(C.none))
    GameTooltip:Hide()
  end)
  row:SetScript("OnClick", function(self)
    GameTooltip:Hide()
    if self.guideID then ns.ChooseGuide(self.guideID) else ns.ChooseLevelGrind() end
  end)
  row:Hide()
  levelRows[i] = row
end

-- The lines of the stop.
local lines = {}
local linesUsed = 0

local function Line(i)
  local line = lines[i]
  if not line then
    line = { mark = body:CreateTexture(nil, "ARTWORK"), text = Text(body, 12, C.text),
      strip = body:CreateTexture(nil, "BORDER"), edge = body:CreateTexture(nil, "ARTWORK"),
      flash = body:CreateTexture(nil, "BORDER", nil, 1), -- the glow when it changes
      rule = body:CreateTexture(nil, "BORDER") } -- the hairline under the row
    line.rule:SetColorTexture(unpack(C.line))
    line.rule:SetHeight(1)
    line.strip:SetColorTexture(unpack(C.current))
    line.edge:SetColorTexture(unpack(C.accent))
    line.edge:SetWidth(2)
    line.flash:SetColorTexture(1, 1, 1, 1)
    line.flash:SetAlpha(0)
    line.mark:SetSize(MARK, MARK)
    line.text:SetWidth(width - TEXT_X - PAD)
    line.text:SetSpacing(2)
    -- A right click on a step's line opens its menu (StepMenu.lua); a left drag moves the window,
    -- as anywhere on it. A left click on one of the stop's lines to do picks it as the one to follow
    -- (ns.PickLine: the arrow and the strip go to it; 12/12/2026, the user at The Ectoplasmic
    -- Distiller: "queria ir atrás da essência eterna maior, não posso clicar no que eu quero seguir").
    line.hover = body:CreateTexture(nil, "BORDER", nil, 2)
    line.hover:SetColorTexture(unpack(C.hover))
    line.hover:SetAllPoints(line.strip)
    line.hover:Hide()
    line.hit = CreateFrame("Button", nil, body)
    line.hit:SetAllPoints(line.strip)
    line.hit:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    line.hit:RegisterForDrag("LeftButton")
    line.hit:SetScript("OnDragStart", function(self)
      self.dragged = GetTime()
      local start = window:GetScript("OnDragStart")
      if start then start(window) end
    end)
    line.hit:SetScript("OnDragStop", function(self)
      self.dragged = GetTime()
      local stop = window:GetScript("OnDragStop")
      if stop then stop(window) end
    end)
    line.hit:SetScript("OnEnter", function(self)
      local pick = line.pick
      if not pick then return end
      line.hover:SetShown(not line.current)
      GameTooltip:SetOwner(self, "ANCHOR_LEFT")
      GameTooltip:AddLine(line.picked and L.UI_LINE_PICKED_TIP or L.UI_LINE_PICK_TIP, C.text[1], C.text[2], C.text[3], true)
      GameTooltip:AddLine(L.UI_STEP_MENU_TIP, C.dim[1], C.dim[2], C.dim[3], true)
      GameTooltip:Show()
    end)
    line.hit:SetScript("OnLeave", function()
      line.hover:Hide()
      GameTooltip:Hide()
    end)
    line.hit:SetScript("OnClick", function(self, button)
      local state = ns.current
      if not (state and state.guide) then return end
      if button == "RightButton" then
        local index = type(self.index) == "number" and self.index or (line.pick and line.pick.index)
        if ns.OpenStepMenu and index then ns.OpenStepMenu(state.guide, index) end
        return
      end
      -- (not the end of a drag of the window)
      if self.dragged and GetTime() - self.dragged < 0.3 then return end
      if line.pick and ns.PickLine then
        line.hover:Hide()
        GameTooltip:Hide()
        ns.PickLine(line.pick.index, line.pick.obj)
      end
    end)
    lines[i] = line
  end
  return line
end

-- The same colours with never more than one colour code open at a time (20/11/2026, the user's
-- print in Arathi: "Cai de Mandingueiro Cascasseca" not red under a step with three objectives).
-- The game keeps colour codes on a stack ("|r" goes back to the colour before) and stops taking
-- new ones a few levels deep, around eight: a step's objectives go in one text, each creature's
-- name opened the red and then the grey again without closing anything, and the first objective
-- already used eight (its three drop names). The texts were written and checked outside the game,
-- reading every colour code as "this colour from here" and "|r" as "back to the line's
-- colour"; here each new colour closes the one open first, so the game shows the same with one
-- level at most. Links (|H...|h) and icons go as they are.
local function FlatColors(text)
  if type(text) ~= "string" or not text:find("|c", 1, true) then return text end
  local out, open = {}, false
  local i, n = 1, #text
  while i <= n do
    local p = text:find("|", i, true)
    if not p then
      out[#out + 1] = text:sub(i)
      break
    end
    if p > i then out[#out + 1] = text:sub(i, p - 1) end
    local code = text:sub(p + 1, p + 1)
    if code == "c" and text:sub(p + 2, p + 9):match("^%x%x%x%x%x%x%x%x$") then
      if open then out[#out + 1] = "|r" end
      out[#out + 1] = text:sub(p, p + 9)
      open = true
      i = p + 10
    elseif code == "r" then
      if open then out[#out + 1] = "|r" end
      open = false
      i = p + 2
    else
      out[#out + 1] = text:sub(p, p + 1) -- "||", "|n", "|T", "|H"...: the rest follows as text
      i = p + 2
    end
  end
  if open then out[#out + 1] = "|r" end
  return table.concat(out)
end
ns.FlatColors = FlatColors

-- current: the line to do now, on a lighter strip. mark nil: a note, without a mark.
-- key: what the line is about (a step, an objective), to tell when it changes.
local function AddLine(mark, markColor, text, textColor, current, key)
  linesUsed = linesUsed + 1
  local line = Line(linesUsed)
  if line.key ~= key then
    -- Something else in this place now: no leftover motion from the old line.
    StopTween(line)
    line.mark:SetSize(MARK, MARK)
    line.mark:SetAlpha(1)
    line.flash:SetAlpha(0)
    line.strip:SetAlpha(1)
    line.edge:SetAlpha(1)
  end
  line.key = key
  line.done = mark == "check"
  line.current = current
  line.hasMark = mark ~= nil
  line.pick, line.picked = nil, nil -- (a line to do you can click to follow: set by the caller)
  if mark then
    line.mark:SetTexture(MEDIA .. mark)
    line.mark:SetVertexColor(unpack(markColor))
  end
  line.text:SetText(FlatColors(text))
  line.text:SetTextColor(unpack(textColor))
  return line
end

-- Just done: the tick pops in, the line glows green and settles into its green strip, and
-- its text into the quieter grey.
local function Pop(line)
  local from = C.text
  line.flash:SetColorTexture(C.done[1], C.done[2], C.done[3], 1)
  Tween(line, 0.9, function(t)
    local s = 0.35 + 0.65 * OutBack(math.min(1, t / 0.4))
    line.mark:SetSize(MARK * s, MARK * s)
    line.mark:SetAlpha(math.min(1, t / 0.12))
    line.flash:SetAlpha(0.24 * (1 - t))
    line.strip:SetAlpha(math.min(1, t / 0.3))
    line.edge:SetAlpha(math.min(1, t / 0.3))
    line.text:SetTextColor(Mix(from, C.doneText, math.min(1, t / 0.6)))
  end)
end

-- An objective moved on (3/9 to 4/9): its mark blinks, the line glows silver for a moment.
local function Nudge(line)
  line.flash:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 1)
  Tween(line, 0.5, function(t)
    local s = 1 + 0.4 * math.sin(math.pi * math.min(1, t / 0.35))
    line.mark:SetSize(MARK * s, MARK * s)
    line.flash:SetAlpha(0.2 * (1 - t))
  end)
end

-- A new stop comes in from the side (dx > 0: from the right), or just fades in (dx = 0).
local function SlideIn(dx)
  Tween(body, 0.26, function(t)
    local k = OutCubic(t)
    local x = dx * (1 - k)
    body:ClearAllPoints()
    body:SetPoint("TOPLEFT", window, "TOPLEFT", x, 0)
    body:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", x, 0)
    body:SetAlpha(k)
  end)
end

-- Suggestions: a dungeon at your level and your class quests; one click switches guide.
local SUGGESTION_ROWS = 2
local suggestRows = {}
for i = 1, SUGGESTION_ROWS do
  suggestRows[i] = CardButton(window, function(self)
    if self.guideID then ns.ChooseGuide(self.guideID) end
  end)
end

-- The next talent point, while you have points to spend (Talents.lua). A click opens the
-- game's talent window on that tree, with the talent framed in silver.
local talentRow = CreateFrame("Button", nil, window)
talentRow:SetSize(WIDTH - 2 * PAD + 8, 22)
talentRow.background = ns.RoundedRect(talentRow, 5, C.none)
talentRow.mark = talentRow:CreateTexture(nil, "ARTWORK")
talentRow.mark:SetTexture(MEDIA .. "plus")
talentRow.mark:SetSize(MARK - 2, MARK - 2)
talentRow.mark:SetPoint("CENTER", talentRow, "LEFT", MARK_X - (PAD - 4), 0)
talentRow.mark:SetVertexColor(unpack(C.accent))
talentRow.text = Text(talentRow, 12, C.text)
talentRow.text:SetJustifyV("MIDDLE")
talentRow.text:SetWordWrap(false)
talentRow.text:SetWidth(TEXT_WIDTH)
talentRow.text:SetPoint("LEFT", TEXT_X - (PAD - 4), 0)
talentRow:SetScript("OnEnter", function(self)
  self.background:SetColor(unpack(C.hover))
  local build = ns.GetTalentBuild and ns.GetTalentBuild()
  GameTooltip:SetOwner(self, "ANCHOR_LEFT")
  if build then GameTooltip:AddLine(ns.TalentBuildName(build), C.text[1], C.text[2], C.text[3]) end
  GameTooltip:AddLine(L.TALENT_TOOLTIP_CLICK, C.dim[1], C.dim[2], C.dim[3])
  GameTooltip:Show()
end)
talentRow:SetScript("OnLeave", function(self)
  self.background:SetColor(unpack(C.none))
  GameTooltip:Hide()
end)
talentRow:SetScript("OnClick", function() ns.OpenTalentAdvice() end)
talentRow:Hide()

-- Something new to learn at your class trainer, a few levels now, and no trainer on the way
-- (Trainer.lua). A click goes to the nearest one now; a right click waits for the next level.
-- On that trip the row is gone: the link under the trip's line goes back (tripBack).
local trainerRow = CreateFrame("Button", nil, window)
trainerRow:SetSize(WIDTH - 2 * PAD + 8, 22)
trainerRow:RegisterForClicks("LeftButtonUp", "RightButtonUp")
trainerRow.background = ns.RoundedRect(trainerRow, 5, C.none)
trainerRow.mark = trainerRow:CreateTexture(nil, "ARTWORK")
trainerRow.mark:SetTexture(MEDIA .. "plus")
trainerRow.mark:SetSize(MARK - 2, MARK - 2)
trainerRow.mark:SetPoint("CENTER", trainerRow, "LEFT", MARK_X - (PAD - 4), 0)
trainerRow.mark:SetVertexColor(unpack(C.accent))
trainerRow.text = Text(trainerRow, 12, C.text)
trainerRow.text:SetJustifyV("MIDDLE")
trainerRow.text:SetWordWrap(false)
trainerRow.text:SetWidth(TEXT_WIDTH)
trainerRow.text:SetPoint("LEFT", TEXT_X - (PAD - 4), 0)
trainerRow:SetScript("OnEnter", function(self)
  self.background:SetColor(unpack(C.hover))
  GameTooltip:SetOwner(self, "ANCHOR_LEFT")
  if self.vendor then
    -- (worn gear or full bags, Vendor.lua)
    GameTooltip:AddLine(L.VENDOR_TOOLTIP_GO, C.text[1], C.text[2], C.text[3])
    GameTooltip:AddLine(L.TRAINER_TOOLTIP_WAIT, C.dim[1], C.dim[2], C.dim[3])
    GameTooltip:AddLine(L.VENDOR_TOOLTIP_ON_WAY, C.dim[1], C.dim[2], C.dim[3], true)
  else
    GameTooltip:AddLine(L.TRAINER_TOOLTIP_GO, C.text[1], C.text[2], C.text[3])
    GameTooltip:AddLine(L.TRAINER_TOOLTIP_WAIT, C.dim[1], C.dim[2], C.dim[3])
    GameTooltip:AddLine(L.TRAINER_TOOLTIP_ON_WAY, C.dim[1], C.dim[2], C.dim[3], true)
  end
  GameTooltip:Show()
end)
trainerRow:SetScript("OnLeave", function(self)
  self.background:SetColor(unpack(C.none))
  GameTooltip:Hide()
end)
trainerRow:SetScript("OnClick", function(self, button)
  GameTooltip:Hide()
  if self.vendor then
    if button == "RightButton" then ns.StopVendorTrip(true) else ns.StartVendorTrip() end
  elseif button == "RightButton" then
    ns.StopTrainerTrip(true)
  else
    ns.StartTrainerTrip()
  end
end)
trainerRow:Hide()

-- The quest log's care (QuestCare.lua): a failed quest to abandon, the log almost full, a quest to
-- share with the party. One row each, like the trainer's: the mark, a dim label, what to do; the
-- tooltip says what the click does (abandoning always asks in the game's own box first).
local CARE_ROWS = 6 -- (and the missed chain, Guide.lua ns.ChainCare, riding, Riding.lua, and the spec, Gear.lua)
local CARE_COLORS = { failed = C.danger, full = C.warning, share = C.accent, chain = C.warning, chainTrip = C.accent, riding = C.accent }
local careRows = {}
for i = 1, CARE_ROWS do
  local row = CreateFrame("Button", nil, window)
  row:SetSize(WIDTH - 2 * PAD + 8, 22)
  -- A row you go somewhere with (care.button: the missed chain, Guide.lua ns.ChainCare) looks like
  -- a button: a card with an edge and a chevron at the right end (09/12/2026, a guild member
  -- through the user: nobody noticed the chain's row could be clicked). Under the mouse the edge
  -- and the chevron light up, like the cards at a guide's end.
  row.edge = ns.RoundedRect(row, 6, C.none, "BACKGROUND", 0, -8)
  row.fill = ns.RoundedRect(row, 5, C.none, "BACKGROUND", 1, -7)
  row.go = row:CreateTexture(nil, "ARTWORK")
  row.go:SetSize(12, 12)
  row.go:SetPoint("RIGHT", -8, 0)
  row.go:SetTexture(MEDIA .. "chevron")
  row.go:Hide()
  function row:Look(lit)
    local button = self.care and self.care.button
    local edge = C.none
    if button then edge = lit and { C.accent[1], C.accent[2], C.accent[3], 0.6 } or C.edge end
    self.edge:SetColor(unpack(edge))
    self.fill:SetColor(unpack(button and C.card or C.none))
    self.go:SetShown(button and true or false)
    self.go:SetVertexColor(unpack(lit and C.accent or C.dim))
  end
  row.background = ns.RoundedRect(row, 5, C.none)
  row.mark = row:CreateTexture(nil, "ARTWORK")
  row.mark:SetSize(MARK - 2, MARK - 2)
  row.mark:SetPoint("CENTER", row, "LEFT", MARK_X - (PAD - 4), 0)
  row.text = Text(row, 12, C.text)
  row.text:SetJustifyV("MIDDLE")
  -- (two lines at most, the row as tall as them: Layout; 22/11/2026, the chain's row was cut)
  row.text:SetWordWrap(true)
  if row.text.SetMaxLines then row.text:SetMaxLines(2) end
  row.text:SetWidth(TEXT_WIDTH)
  row.text:SetPoint("LEFT", TEXT_X - (PAD - 4), 0)
  row:SetScript("OnEnter", function(self)
    self.background:SetColor(unpack(C.hover))
    self:Look(true)
    if not self.care then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    for n, tip in ipairs(self.care.tip or {}) do
      local color = n == 1 and C.text or C.dim
      GameTooltip:AddLine(tip, color[1], color[2], color[3], true)
    end
    GameTooltip:Show()
  end)
  row:SetScript("OnLeave", function(self)
    self.background:SetColor(unpack(C.none))
    self:Look(false)
    GameTooltip:Hide()
  end)
  -- (a right click too: the Gear tab's spec line keeps the recommended spec, Gear.lua)
  row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  row:SetScript("OnClick", function(self, button)
    GameTooltip:Hide()
    if not self.care then return end
    if button == "RightButton" then
      if self.care.rightClick then self.care.rightClick() end
    elseif self.care.click then
      self.care.click()
    end
  end)
  -- An "x" at the right end, on the rows you can stop seeing (care.dismiss: the riding row,
  -- Riding.lua; 28/11/2026, the user: "um botãozinho aí para parar de traquear").
  row.dismiss = FlatButton(row, 18, 18, "x", 12, function(self)
    GameTooltip:Hide()
    local care = self:GetParent().care
    if care and care.dismiss then care.dismiss() end
  end)
  row.dismiss:SetPoint("RIGHT", row, "RIGHT", -4, 0)
  row.dismiss:HookScript("OnEnter", function(self)
    local care = self:GetParent().care
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine(L.CARE_DISMISS, C.text[1], C.text[2], C.text[3], true)
    if care and care.dismissTip then GameTooltip:AddLine(care.dismissTip, C.dim[1], C.dim[2], C.dim[3], true) end
    GameTooltip:Show()
  end)
  row.dismiss:HookScript("OnLeave", function() GameTooltip:Hide() end)
  row.dismiss:Hide()
  row:Hide()
  careRows[i] = row
end

-- Progress
-- The footer's band (Layout): a darker fill from its top to the window's bottom, rounded there like
-- the window, with a hairline along its top. Drawn on the window, under its texts and bars.
local footer = {}
do
  local R, I = 8, 1
  local parts = {}
  local function New(layer, sub)
    local t = window:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 1)
    parts[#parts + 1] = t
    return t
  end
  local fill = New()
  fill:SetColorTexture(unpack(C.header))
  local bottom = New()
  bottom:SetColorTexture(unpack(C.header))
  bottom:SetPoint("BOTTOMLEFT", R + I, I)
  bottom:SetPoint("BOTTOMRIGHT", -R - I, I)
  bottom:SetHeight(R)
  for _, side in ipairs({ { "BOTTOMLEFT", 0, 0.5 }, { "BOTTOMRIGHT", 0.5, 1 } }) do
    local corner = New()
    corner:SetTexture(MEDIA .. "circle")
    corner:SetTexCoord(side[2], side[3], 0.5, 1)
    corner:SetVertexColor(unpack(C.header))
    corner:SetSize(R, R)
    corner:SetPoint(side[1], side[1] == "BOTTOMLEFT" and I or -I, I)
  end
  local rule = New("BORDER", 0)
  rule:SetColorTexture(unpack(C.line))
  rule:SetHeight(1)
  function footer:SetTop(y)
    fill:ClearAllPoints()
    fill:SetPoint("TOPLEFT", window, "TOPLEFT", I, y)
    fill:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -I, R + I)
    rule:ClearAllPoints()
    rule:SetPoint("TOPLEFT", window, "TOPLEFT", I, y)
    rule:SetPoint("TOPRIGHT", window, "TOPRIGHT", -I, y)
  end
  function footer:SetShown(shown)
    for _, t in ipairs(parts) do t:SetShown(shown) end
  end
  footer:SetShown(false)
end

local levelBar = ProgressBar(window, C.xp)
local zoneBar = ProgressBar(window, C.zone)

-- "Skip quest"; on a step you skipped it turns into "Do this quest again" (undo). With a profession
-- guide on (ProfGuide.lua), "Back to leveling".
local skipButton
skipButton = FlatButton(window, 104, 18, L.UI_SKIP, 11, function()
  local guide = ns.current and ns.current.guide
  if guide and guide.kind == "profession" then
    ns.StopProfessionGuide()
  elseif skipButton.undo then
    ns.UnskipCurrentQuest()
  else
    ns.SkipCurrentQuest()
  end
end)
ns.skipButton = skipButton -- (for the tests)

-- A new width for the window and everything that wraps or fills inside it. Returns false when
-- it stays the same (after keeping it between MIN_WIDTH and MAX_WIDTH).
local function ApplyWidth(w)
  w = math.floor(math.max(MIN_WIDTH, math.min(MAX_WIDTH, w)) + 0.5)
  if w == width and window:GetWidth() == w then return false end
  width = w
  local textWidth = width - TEXT_X - PAD
  window:SetWidth(width)
  detail:SetWidth(width - 2 * PAD)
  rewardText:SetWidth(textWidth)
  jumpButton:SetWidth(width - 2 * PAD)
  nextButton:SetWidth(width - 2 * PAD)
  dungeonButton:SetWidth(width - 2 * PAD)
  tripBack:SetWidth(width - 2 * PAD)
  for _, row in ipairs(levelRows) do
    row:SetWidth(width - 2 * PAD + 8)
    row.text:SetWidth(textWidth)
  end
  for _, line in ipairs(lines) do line.text:SetWidth(textWidth) end
  for _, row in ipairs(suggestRows) do row:SetWidth(width - 2 * PAD) end
  talentRow:SetWidth(width - 2 * PAD + 8)
  talentRow.text:SetWidth(textWidth)
  trainerRow:SetWidth(width - 2 * PAD + 8)
  trainerRow.text:SetWidth(textWidth)
  for _, row in ipairs(careRows) do
    row:SetWidth(width - 2 * PAD + 8)
    row.text:SetWidth(textWidth - (((row.care and row.care.dismiss) or (row.care and row.care.button)) and 20 or 0))
  end
  levelBar:SetWidth(width - 2 * PAD)
  zoneBar:SetWidth(width - 2 * PAD)
  return true
end

local grip -- the corner to drag for a wider or narrower window (below)

-- Layout ------------------------------------------------------------------------

local function Collapsed()
  return ns.db and ns.UISettings("window").collapsed
end

-- Puts a text at (x, y) when it has something; returns the new y.
local function Place(text, x, y, gap)
  if (text:GetText() or "") == "" then
    text:Hide()
    return y
  end
  text:Show()
  text:ClearAllPoints()
  local parent = text:GetParent() -- the window, or the body (same place when at rest)
  text:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y - gap)
  return y - gap - text:GetStringHeight()
end

local relayoutPending = false
local shownState -- what the window shows: ns.current, or a stop just finished, for a moment

local function Layout()
  local state = shownState or ns.current
  local collapsed = Collapsed()

  -- The arrow, when it sits in the window (Arrow.lua, "arrowDocked"): its own band under the
  -- title bar, with a hairline under it, before the stop.
  local y = -HEADER_HEIGHT - 6
  local docked = ns.PlaceDockedArrow and ns.PlaceDockedArrow(window, PAD, y - 2, width - 2 * PAD)
  dockLine:SetShown(docked and true or false)
  if docked then
    y = y - 2 - docked - 6
    dockLine:ClearAllPoints()
    dockLine:SetPoint("TOPLEFT", window, "TOPLEFT", PAD, y)
    dockLine:SetPoint("TOPRIGHT", window, "TOPRIGHT", -PAD, y)
    y = y - 7
  end

  -- Title row, with back / counter / forward on the right.
  forwardButton:ClearAllPoints()
  forwardButton:SetPoint("TOPRIGHT", window, "TOPRIGHT", -PAD + 5, y + 1)
  counter:ClearAllPoints()
  counter:SetPoint("RIGHT", forwardButton, "LEFT", 0, 0)
  backButton:ClearAllPoints()
  backButton:SetPoint("RIGHT", counter, "LEFT", 0, 0)
  -- The title ends in "..." before back / counter / forward (all the width without a guide).
  local navigation = backButton:IsShown() and 36 + math.max(30, counter:GetWidth() or 0) or 0
  stopTitle:SetWidth(width - 2 * PAD - navigation)
  y = Place(stopTitle, PAD, y, 0)
  y = Place(detail, PAD, y, 3)
  -- The hairline under the title, when rows follow (the new look, 05/12/2026).
  titleRule:SetShown(linesUsed > 0)
  if linesUsed > 0 then
    y = y - 8
    titleRule:ClearAllPoints()
    titleRule:SetPoint("TOPLEFT", body, "TOPLEFT", 1, y)
    titleRule:SetPoint("TOPRIGHT", body, "TOPRIGHT", -1, y)
  end
  if loading:IsShown() then
    loading:ClearAllPoints()
    loading:SetPoint("TOPLEFT", body, "TOPLEFT", PAD, y - 6)
    loading:SetWidth(width - 2 * PAD)
    loading.text:SetWidth(width - 2 * PAD)
    y = y - 6 - LOADING_HEIGHT
  end

  -- The lines, each with its mark; the current one on a silver strip, the done ones on green.
  -- Each strip reaches 3 px above and below its text: one pixel apart from the next line's.
  -- On a side trip, the link back to the quests right under the trip's line.
  -- (not the profession guide's own place: ProfGuide.lua; "Back to leveling" is in the footer)
  local onTrip = state and state.trainerTrip and state.trainer and not state.trainer.profGuide and true or false
  local onWay = not onTrip and state and state.trainer and state.trainer.onWay or nil
  local tripBackShown = false
  -- Each line is a row from edge to edge (the new look, 05/12/2026): ROW_PAD above and below its
  -- text and a hairline between rows; the current one on a silver strip, the done ones on green.
  for i, line in ipairs(lines) do
    local shown = i <= linesUsed
    local band = shown and (line.current or line.done) or false
    line.mark:SetShown(shown and line.hasMark or false)
    line.text:SetShown(shown)
    line.strip:SetShown(band)
    line.edge:SetShown(band)
    line.flash:SetShown(shown)
    line.rule:SetShown(shown and i < linesUsed)
    line.hit.index = shown and line.key or nil
    line.hit:SetShown(shown and (type(line.key) == "number" or line.pick ~= nil))
    if not shown or line.current then line.hover:Hide() end
    if shown then
      local height = math.max(MARK, line.text:GetStringHeight())
      local top = y - (i == 1 and 0 or 1) -- (under the hairline of the row above)
      line.text:ClearAllPoints()
      line.text:SetPoint("TOPLEFT", body, "TOPLEFT", TEXT_X, top - ROW_PAD)
      line.mark:ClearAllPoints()
      line.mark:SetPoint("CENTER", body, "TOPLEFT", MARK_X, top - ROW_PAD - 7)
      line.strip:ClearAllPoints()
      line.strip:SetPoint("TOPLEFT", body, "TOPLEFT", 1, top)
      line.strip:SetPoint("BOTTOMRIGHT", body, "TOPRIGHT", -1, top - ROW_PAD - height - ROW_PAD)
      line.flash:ClearAllPoints()
      line.flash:SetAllPoints(line.strip)
      if band then
        line.strip:SetColorTexture(unpack(line.done and C.doneStrip or C.current))
        line.edge:SetColorTexture(unpack(line.done and C.done or C.accent))
        -- (a little in from the window's edge and shorter than the row: right on the 1 px edge
        -- it looked like the edge grew thicker there, 05/12/2026, the user: "parece torta")
        line.edge:ClearAllPoints()
        line.edge:SetPoint("TOPLEFT", line.strip, "TOPLEFT", 4, -6)
        line.edge:SetPoint("BOTTOMLEFT", line.strip, "BOTTOMLEFT", 4, 6)
      end
      y = top - ROW_PAD - height - ROW_PAD
      line.rule:ClearAllPoints()
      line.rule:SetPoint("TOPLEFT", body, "TOPLEFT", 1, y)
      line.rule:SetPoint("TOPRIGHT", body, "TOPRIGHT", -1, y)
      if (onTrip or onWay) and line.key == "trainer" and not tripBackShown then
        -- (in a profession guide the trip goes back to its step, not to the quests: ProfGuide.lua)
        tripBack.text:SetText(onWay == "trainer" and L.UI_SKIP_TRAINER or onWay == "vendor" and L.UI_SKIP_VENDOR
          or state.guide and state.guide.kind == "profession" and L.UI_TRIP_BACK_GUIDE or L.UI_TRIP_BACK)
        tripBack:ClearAllPoints()
        -- (the button's edge on the marks' line, PAD, like the rows: ns.LinkStyle)
        tripBack:SetPoint("TOPLEFT", body, "TOPLEFT", PAD, y - 6)
        y = y - 6 - 22 - 2
        tripBackShown = true
      end
    end
  end
  tripBack:SetShown(tripBackShown)
  local rowsEnd = linesUsed > 0 and y or nil -- (the footer right under the last row: below)

  y = Place(rewardText, TEXT_X, y, 6)

  local showJump = state.firstPendingStop ~= nil and state.stopIndex ~= state.firstPendingStop
    and not state.holding
  jumpButton:SetShown(showJump)
  if showJump then
    jumpButton:ClearAllPoints()
    jumpButton:SetPoint("TOPLEFT", window, "TOPLEFT", PAD, y - 8)
    y = y - 8 - 22 - 2
  end

  local showNextGuide = state.step == nil and state.nextGuide ~= nil
  nextButton:SetShown(showNextGuide)
  if showNextGuide then
    nextButton:ClearAllPoints()
    nextButton:SetPoint("TOPLEFT", window, "TOPLEFT", PAD, y - 10)
    y = y - 10 - nextButton:GetHeight()
  end
  local showDungeon = state.step == nil and state.nextDungeon ~= nil
  dungeonButton:SetShown(showDungeon)
  if showDungeon then
    dungeonButton:ClearAllPoints()
    dungeonButton:SetPoint("TOPLEFT", window, "TOPLEFT", PAD, y - (showNextGuide and 6 or 10))
    y = y - (showNextGuide and 6 or 10) - dungeonButton:GetHeight()
  end

  -- "Reach level N": the ways there, under the title (the step itself, so also collapsed).
  local levelShown = 0
  for _, row in ipairs(levelRows) do
    local shown = row.active and state.levelChoice and not state.holding or false
    row:SetShown(shown)
    if shown then
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", window, "TOPLEFT", PAD - 4, y - (levelShown == 0 and 8 or 1))
      y = y - (levelShown == 0 and 8 or 1) - 22
      levelShown = levelShown + 1
    end
  end

  -- A talent point to spend: shown even when the window is collapsed, like the step itself.
  talentRow:SetShown(talentRow.active or false)
  if talentRow.active then
    talentRow:ClearAllPoints()
    talentRow:SetPoint("TOPLEFT", window, "TOPLEFT", PAD - 4, y - 8)
    y = y - 8 - 22
  end
  -- Something new at the trainer: the same, under it.
  trainerRow:SetShown(trainerRow.active or false)
  if trainerRow.active then
    trainerRow:ClearAllPoints()
    trainerRow:SetPoint("TOPLEFT", window, "TOPLEFT", PAD - 4, y - (talentRow.active and 2 or 8))
    y = y - (talentRow.active and 2 or 8) - 22
  end
  -- The quest log's care: the same, under them (also collapsed: a failed quest is the step now).
  local rowAbove = talentRow.active or trainerRow.active
  for _, row in ipairs(careRows) do
    local shown = row.care ~= nil and not state.holding
    row:SetShown(shown)
    if shown then
      row:ClearAllPoints()
      -- (a button row stands a little apart, and a little taller)
      local button = row.care.button
      local gap = (rowAbove and 2 or 8) + (button and 4 or 0)
      row:SetPoint("TOPLEFT", window, "TOPLEFT", PAD - 4, y - gap)
      -- (two lines at most: a long chain or quest name isn't cut at the window's edge)
      local height = math.max(button and 28 or 22, math.ceil(row.text:GetStringHeight() or 14) + (button and 12 or 8))
      row:SetHeight(height)
      y = y - gap - height
      rowAbove = true
    end
  end

  local suggestionsShown = 0
  for _, row in ipairs(suggestRows) do
    local shown = not collapsed and row.guideID ~= nil and state.step == nil
      and not (state.nextDungeon and row.guideID == state.nextDungeon.id)
    row:SetShown(shown)
    if shown then
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", window, "TOPLEFT", PAD, y - 6)
      y = y - 6 - row:GetHeight()
      suggestionsShown = suggestionsShown + 1
    end
  end

  local showLevel = not collapsed and ns.GetSetting("showLevelBar")
  local showZone = not collapsed and ns.GetSetting("showZoneBar")
  local profession = state.guide ~= nil and state.guide.kind == "profession"
  local showSkip = not collapsed and (profession or (state.step ~= nil and state.stepStatus ~= ns.DONE)) and not state.holding
  -- The footer, a darker band to the bottom with a hairline over it (the new look, 05/12/2026):
  -- the bars and "Skip quest".
  local footerShown = showLevel or showZone or showSkip
  footer:SetShown(footerShown)
  if footerShown then
    if y ~= rowsEnd then y = y - 10 end
    footer:SetTop(y)
    y = y - 4
  end
  levelBar:SetShown(showLevel)
  zoneBar:SetShown(showZone)
  if showLevel then y = levelBar:Place(y - 8) end
  if showZone then y = zoneBar:Place(y - (showLevel and 10 or 8)) end

  skipButton:SetShown(showSkip)
  skipButton.undo = not profession and (state.stepReason == "skippedByYou" or state.stepReason == "notOffered")
  -- ("Reach level N" and the plan's travel steps: "Go on anyway", and "Show it again" to undo.)
  local isLevel = state.step ~= nil and (state.step.action == "level" or state.step.action == "rep"
    or (ns.IsTravelStep and ns.IsTravelStep(state.step)))
  if profession then
    skipButton.text:SetText(L.UI_BACK_TO_LEVELING)
  elseif isLevel then
    skipButton.text:SetText(skipButton.undo and L.UI_UNSKIP_LEVEL or L.UI_SKIP_LEVEL)
  else
    skipButton.text:SetText(skipButton.undo and L.UI_UNSKIP or L.UI_SKIP)
  end
  skipButton.textColor = (skipButton.undo or profession) and C.accent or C.dim
  skipButton.text:SetTextColor(unpack(skipButton.textColor))
  -- As wide as its text (the text's left edge on the window's margin, like the lines above).
  local skipTextWidth = skipButton.text:GetStringWidth() or 0
  skipButton:SetWidth(skipTextWidth > 0 and math.ceil(skipTextWidth) + 12
    or (skipButton.undo and not isLevel) and 190 or isLevel and 140 or 104)
  if showSkip then
    skipButton:ClearAllPoints()
    -- On the step bar's row, left of "Step 35 of 49" (that side was empty): one row less under the
    -- stop (14/11/2026, the user's print: an empty band, the step count alone on a row and "Skip
    -- quest" alone on another). On its own row when the bar is off or the text doesn't fit beside.
    local room = showZone and width - 2 * PAD - zoneBar:ValueWidth() - 12 or 0
    if showZone and skipTextWidth > 0 and skipTextWidth <= room then
      skipButton:SetPoint("LEFT", window, "TOPLEFT", PAD - 6, zoneBar.middle)
    else
      skipButton:SetPoint("TOPLEFT", window, "TOPLEFT", PAD - 6, y - 6)
      y = y - 6 - 18
    end
  end

  if grip then grip:SetShown(not ns.GetSetting("lockFrames")) end
  PinTop() -- so the new height moves only the bottom
  -- While the corner grip is dragged, the height doesn't shrink (10/12/2026, the user: "o ponto de
  -- arraste dele some... ele solta do meu cursor"): a wider window takes fewer lines, the bottom
  -- rose and the grip went out from under the cursor. It shrinks on the drop.
  local height = -y + PAD - 2
  if grip and grip.sizing and grip.startHeight then height = math.max(height, grip.startHeight) end
  window:SetHeight(height)

  local unmeasured = (linesUsed > 0 and lines[1].text:GetStringHeight() == 0)
    or ((detail:GetText() or "") ~= "" and detail:GetStringHeight() == 0)
    or (showSkip and skipTextWidth == 0)
  if unmeasured and not relayoutPending then
    relayoutPending = true
    Api.After(0.2, function()
      relayoutPending = false
      Layout()
    end)
  end
end

-- The grip in the bottom-right corner, six dots: drag it sideways for a wider or narrower
-- window. The height always follows what the stop shows; a wider window shows long names
-- whole that a narrow one ends in "...". Hidden while "lock frames" is on.
grip = CreateFrame("Button", nil, window)
grip:SetSize(14, 14)
grip:SetPoint("BOTTOMRIGHT", 0, 0)
grip:SetHitRectInsets(-6, 0, -6, 0) -- (a bit more to grab than the dots)
grip:SetFrameLevel(window:GetFrameLevel() + 20)
grip.dots = {}
for column = 0, 2 do
  for row = 0, 2 - column do
    local dot = grip:CreateTexture(nil, "OVERLAY")
    dot:SetSize(2, 2)
    dot:SetPoint("BOTTOMRIGHT", -3 - 4 * column, 3 + 4 * row)
    grip.dots[#grip.dots + 1] = dot
  end
end

local function GripColor(color, alpha)
  for _, dot in ipairs(grip.dots) do dot:SetColorTexture(color[1], color[2], color[3], alpha) end
end
GripColor(C.dim, 0.45)

local function StopSizing()
  if not grip.sizing then return end
  grip.sizing = false
  grip:SetScript("OnUpdate", nil)
  ns.UISettings("window").width = width
  Layout() -- (the height held while dragging follows the stop again)
  if not grip:IsMouseOver() then GripColor(C.dim, 0.45) end
end

grip:SetScript("OnEnter", function() GripColor(C.text, 0.9) end)
grip:SetScript("OnLeave", function(self)
  if not self.sizing then GripColor(C.dim, 0.45) end
end)
grip:SetScript("OnMouseDown", function(self, button)
  if button ~= "LeftButton" or ns.GetSetting("lockFrames") then return end
  PinTop() -- the left side stays where it is
  local scale = window:GetEffectiveScale()
  local startX, startWidth = Api.GetCursorPosition() / scale, width
  self.sizing, self.startHeight = true, window:GetHeight()
  self:SetScript("OnUpdate", function()
    -- (the button let go somewhere the game didn't tell the grip: the sizing ends)
    if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then return StopSizing() end
    if ApplyWidth(startWidth + Api.GetCursorPosition() / scale - startX) then Layout() end
  end)
end)
grip:SetScript("OnMouseUp", StopSizing)
grip:SetScript("OnHide", StopSizing)

-- Opacity (24/11/2026, the user: "uma opção de opacidade no guia... quando eu passar o mouse por
-- cima, ele voltar com a cor normal", like the action bars of their own interface). Only the guide
-- window, the arrow when it sits inside it (Arrow.lua) and the buttons beside it (Buttons.lua: "o
-- botãozinho também precisa acompanhar a opacidade"): windowAlpha in percent. With the mouse over
-- any of them (windowAlphaHover), while the window is dragged or sized, all whole: a quick fade in
-- and, a moment after the mouse leaves, a slower fade out (at once with animations off). A new
-- value in the options shows at once, the mouse being on the options.
do
  local FADE_IN, FADE_OUT, LEAVE_DELAY = 0.12, 0.4, 0.5
  local shown = 1 -- the window's alpha now
  local leftAt -- when the mouse left the window (the fade out waits LEAVE_DELAY)
  local fader = CreateFrame("Frame", nil, window)
  local beside = {} -- frames of the screen's that go with the window (the buttons beside it)

  -- (SetAlpha is allowed on the game's secure buttons during a fight)
  local function Apply(alpha)
    window:SetAlpha(alpha)
    for _, frame in ipairs(beside) do frame:SetAlpha(alpha) end
  end

  local function Rest()
    local percent = tonumber(ns.GetSetting("windowAlpha")) or 100
    return math.max(ns.WINDOW_ALPHA_MIN, math.min(100, percent)) / 100
  end

  local function Over()
    if not ns.GetSetting("windowAlphaHover") then return false end
    if window:IsMouseOver() or window.moving or grip.sizing then return true end
    for _, frame in ipairs(beside) do
      if frame:IsVisible() and frame:IsMouseOver() then return true end
    end
    return false
  end

  fader:SetScript("OnUpdate", function(self, delta)
    local rest = Rest()
    local want = rest
    if rest >= 1 or Over() then
      want, leftAt = 1, nil
    elseif shown > rest then
      local now = Api.GetTime()
      leftAt = leftAt or now
      if now - leftAt < LEAVE_DELAY then want = shown end
    end
    if want ~= shown then
      if Animated() then
        local span = math.max(1 - rest, 0.05)
        local move = delta * span / (want > shown and FADE_IN or FADE_OUT)
        shown = want > shown and math.min(want, shown + move) or math.max(want, shown - move)
      else
        shown = want
      end
      Apply(shown)
    elseif rest >= 1 then
      self:Hide() -- whole and meant to be: nothing to watch until the option changes
    end
  end)

  local function Wake(now)
    if now then
      leftAt = -math.huge -- no waiting: the new value shows at once
      if not Over() then
        shown = Rest()
        Apply(shown)
      end
    end
    fader:Show()
  end
  ns.OnSettingChanged(function(key)
    if key == "windowAlpha" or key == "windowAlphaHover" then Wake(true) end
  end)
  local login = CreateFrame("Frame")
  login:RegisterEvent("PLAYER_LOGIN")
  login:SetScript("OnEvent", function() Wake(true) end)
  -- A frame on the screen (not in the window) that fades with it and, with the mouse over it,
  -- brings it back whole too.
  function ns.FadeWithWindow(frame)
    beside[#beside + 1] = frame
    frame:SetAlpha(shown)
  end
  -- For /gm debug and the tests: the alpha now and the one at rest.
  function ns.WindowAlphaInfo() return shown, Rest(), Over() end
end

-- Content -------------------------------------------------------------------------

-- Your pace: XP gained (level-ups included) over the time played since the session began.
-- It survives /reload: a session only starts over after PACE_BREAK seconds away.
local PACE_BREAK = 15 * 60
local PACE_MIN_SECONDS = 5 * 60 -- before this there isn't enough to tell

local function Pace()
  ns.charDB.pace = ns.charDB.pace or {}
  return ns.charDB.pace
end

local function TrackXP()
  if not ns.charDB then return end
  local xp, xpMax = Api.GetPlayerXP()
  if not (xp and xpMax and xpMax > 0) then return end
  local pace, now = Pace(), Api.Now()
  if not pace.start or not pace.seen or now - pace.seen > PACE_BREAK then
    pace.start, pace.gained, pace.xp, pace.max = now, 0, xp, xpMax
  elseif xp >= pace.xp then
    pace.gained = pace.gained + (xp - pace.xp)
  else -- a level-up: the rest of the old level, plus what you have of the new one
    pace.gained = pace.gained + (pace.max - pace.xp) + xp
  end
  pace.xp, pace.max, pace.seen = xp, xpMax, now
end

local function XPPerHour()
  local pace = ns.charDB and ns.charDB.pace
  if not (pace and pace.start) then return nil end
  local seconds = Api.Now() - pace.start
  if seconds < PACE_MIN_SECONDS or pace.gained <= 0 then return nil end
  return pace.gained / seconds * 3600
end

-- 14200 -> "14.2k" ("14,2k" in the languages that write a decimal comma).
local function ShortNumber(n)
  local text = n >= 1000 and ("%.1fk"):format(n / 1000) or tostring(math.floor(n))
  if L.DECIMAL_SEPARATOR ~= "." then text = text:gsub("%.", L.DECIMAL_SEPARATOR) end
  return text
end

local function Duration(seconds)
  local minutes = math.max(1, math.floor(seconds / 60 + 0.5))
  if minutes < 60 then return L.UI_MINUTES:format(minutes) end
  return L.UI_HOURS:format(math.floor(minutes / 60), minutes % 60)
end

local function UpdateBars(state)
  local level = Api.GetPlayerLevel() or 0
  local xp, xpMax = Api.GetPlayerXP()
  local fraction = (xpMax and xpMax > 0) and (xp / xpMax) or 1
  local perHour = ns.GetSetting("showPace") and XPPerHour()
  local pace
  if perHour and xpMax and xpMax > 0 then
    pace = L.UI_PACE:format(ShortNumber(perHour), Duration((xpMax - xp) / perHour * 3600))
  end
  -- Rested XP (kills give double until it runs out): the fainter part ahead of the fill, and
  -- a line under the bar saying how far it goes.
  local rested = Api.GetRestedXP()
  local restedTo = (rested and rested > 0 and xpMax and xpMax > 0) and (xp + rested) / xpMax or nil
  if restedTo then
    local restedText = restedTo >= 1 and L.UI_RESTED_FULL or L.UI_RESTED:format(math.floor(restedTo * 100))
    pace = pace and (pace .. "\n" .. restedText) or restedText
  end
  levelBar:Set(fraction, L.UI_LEVEL:format(level), ("%d%%"):format(math.floor(fraction * 100)), pace, level)
  levelBar:SetExtra(restedTo)

  -- The guide's name is in the title bar already: the bar says only the step you are on, "Step 23
  -- of 49" (14/11/2026, the user: "Leveling 33" twice, at the top and over the bar). Counted in
  -- stops, as the counter at the top: the window calls a stop a step ("Passo 6 de 11"; 20/11/2026,
  -- the user: "parada não faz muito sentido, seria passo"); before, the bar counted the guide's
  -- lines ("Passo 4 de 13" under "6 de 11").
  -- A profession guide (ProfGuide.lua): the bar is the profession's skill, "Alchemy 87/150".
  local rank = state.guide and state.guide.kind == "profession" and ns.ProfessionGuideRank(state.guide)
  if rank then
    zoneBar:Set(math.min(1, (rank.rank or 0) / 300), "", L.PROF_TITLE:format(rank.name, rank.rank or 0, rank.max or 0), nil,
      state.guide.id)
  elseif state.guide then
    local total = #state.guide.steps
    local at, stops = ns.StopNumber(state, state.firstPendingStop or #(state.stops or {}))
    if stops > 0 then
      zoneBar:Set(state.done / total, "", L.UI_STEP_OF:format(math.max(at, 1), stops), nil, state.guide.id)
    else
      zoneBar:Set(state.done / total, "", L.UI_STEP_OF:format(math.min(state.done + 1, total), total), nil,
        state.guide.id)
    end
  else
    zoneBar:Set(0, "", "")
  end
end


-- The objectives of a step, each with whether it is done: the game's own lines when the
-- quest is in your log ("Crude Flint: 3/9"), else the guide's text. A creature to kill is
-- named in red while the objective is open, then restCode (the line's colour) goes on.
-- A done line says the whole count: a quest handed in is no longer in your log, but the game
-- still gives its objectives, at zero, and a ticked "0/10 Murloc Head" read as nothing done
-- (14/11/2026, the user's print: "tem que ficar o total do solicitado, 10/10").
local function FullCount(objective)
  local text = objective.text:gsub("(%d+)(%s*/%s*)(%d+)", "%3%2%3", 1)
  return { text = text, type = objective.type, finished = true }
end

local function Objectives(guide, step, stepDone, restCode)
  local all = Api.GetQuestObjectives(step.quest)
  local out = {}
  if all and #all > 0 then
    local wanted
    if step.objectives then
      wanted = {}
      for _, index in ipairs(step.objectives) do wanted[index] = true end
    end
    for index, objective in ipairs(all) do
      if (not wanted or wanted[index]) and objective.text and objective.text ~= "" then
        local done = stepDone or objective.finished
        if done then objective = FullCount(objective) end
        out[#out + 1] = { text = ns.ObjectiveLine(guide, step.quest, index, objective, not done and MOB_CODE or nil, restCode),
          done = done, index = index }
      end
    end
    return out
  end
  for _, text in ipairs(ns.ObjectivesLeft(guide, step.quest, step.objectives)) do
    out[#out + 1] = { text = text, done = stepDone }
  end
  return out
end

-- An objective's line, with where its item comes from (the names a step brighter, the
-- creatures that drop it in red) or that it has no fixed spot, quieter, under it.
local NAME_CODE = "|cfff2f2f2"
local function ObjectiveText(guide, step, objective, dimAll)
  -- (no "no fixed spot" when the window already says so, or when the game marks the quest)
  local quietSpot = not step.x or ns.GameMarkFor(step.quest) ~= nil
  local source = not objective.done and objective.index
    and ns.ObjectiveSource(guide, step.quest, objective.index, NAME_CODE, DIM_CODE, quietSpot, MOB_CODE, ns.Underground(step) or step.now)
  local text = dimAll and (DIM_CODE .. objective.text) or objective.text
  if source then text = text .. "\n" .. DIM_CODE .. source end
  if dimAll or source then text = text .. "|r" end
  return text
end

-- "Pick up <quest>", "Hand in <quest>", "Do <quest>"; a travel step of the plan says itself
-- ("Fly to Menethil Harbor").
local function Sentence(step, quest, guide)
  if step.action == "level" then return L.LEVEL_TITLE:format(step.level) end
  if step.action == "rep" and guide then return ns.RepStepTitle(guide, step) end
  if guide and ns.IsTravelStep and ns.IsTravelStep(step) then return ns.TravelStepText(guide, step) end
  -- A library book: picked up at the book, handed in to the librarian (Guide.lua).
  local book = guide and ns.BookQuest(guide, step)
  if book and ns.IsBookPickup(guide, step) then return L.SHORT_BOOK_GET:format(quest) end
  if book and step.action == "turnin" then return L.SHORT_BOOK_TURNIN:format(quest) end
  if step.action == "accept" then return L.SHORT_ACCEPT:format(quest) end
  if step.action == "turnin" then return L.SHORT_TURNIN:format(quest) end
  return L.SHORT_COMPLETE:format(quest)
end

-- One checklist line for a step: a tick when done, its mark while open, a faint ring with
-- the reason when it can't be done now. `withObjectives` adds what is left to kill or get.
-- A quest above your level: its level, orange (1-2 above) or red (3 or more), after the name.
-- The guides keep quests at or below your level; this shows when you are behind the plan.
local function Hex(color)
  return ("|cff%02x%02x%02x"):format(color[1] * 255, color[2] * 255, color[3] * 255)
end
local function AboveYou(guide, questID)
  local quest = guide.quests[questID]
  local level = Api.GetPlayerLevel()
  -- (a library book's level means nothing: anyone can pick it up and hand it in)
  if not (quest and quest.level and level and quest.level > level) or quest.book then return "" end
  local color = quest.level - level >= 3 and C.danger or C.warning
  return " " .. Hex(color) .. L.QUEST_ABOVE_YOU:format(quest.level) .. "|r"
end

-- An elite quest for a group (shown with the groupQuests option), or a repeatable one: said
-- after the name.
local function GroupTag(guide, questID)
  local quest = questID and guide.quests[questID]
  if quest and quest.repeatable then return " " .. REPEATABLE_CODE .. L.QUEST_REPEATABLE_TAG .. "|r" end
  -- (a quest for a profession, which you have: which one; without it the line is muted, Guide.lua)
  local profession = quest and quest.skill and ns.ProfessionName and ns.ProfessionName(quest.skill)
  if profession then return " " .. DIM_CODE .. "(" .. profession .. ")|r" end
  if not (quest and quest.group) then return "" end
  return " " .. Hex(C.warning) .. L.QUEST_GROUP_TAG .. "|r"
end

local function IsRepeatableStep(guide, step)
  local quest = step.quest and guide.quests[step.quest]
  return quest ~= nil and quest.repeatable == true
end

-- An elite close to where the stop's quests are done (the guide's `danger`, from the data), when it
-- is about your level or above: the strongest one's step, or nil.
local function StopDanger(guide, state)
  local level = Api.GetPlayerLevel() or 1
  local danger
  for index = state.stop.first, state.stop.last do
    local s = guide.steps[index]
    if s and s.danger and state.status[index] == ns.PENDING and (s.dangerLevel or 0) >= level - 1
      and (not danger or s.dangerLevel > danger.dangerLevel) then
      danger = s
    end
  end
  return danger
end

-- How hard a quest is (14/11/2026): the guide's grade, reason and minutes (diff, why, mins, worked
-- out when the guides are made, at the quest's own level), at yours: one grade up when the quest is
-- above you (the reason stays, or none when that is all), one down for the reasons that come from
-- levels when you are 3 or more levels above it. Returns the grade (1 easy, 2 tough, 3 dangerous),
-- the reason and the minutes.
local LEVEL_REASONS = { elite = true, above = true, area = true, danger = true }
function ns.QuestDifficulty(guide, questID)
  local quest = questID and guide.quests and guide.quests[questID]
  if not quest then return 1 end
  local grade, why = quest.diff or 1, quest.why
  local level, questLevel = Api.GetPlayerLevel(), quest.level
  -- (a library book's level means nothing, and a quest of only talking is easy at any level)
  if level and questLevel and questLevel > 0 and not quest.book and (quest.mins or grade > 1) then
    if questLevel > level then
      if grade == 1 then why = nil end
      grade = math.min(3, grade + 1)
    elseif level >= questLevel + 3 and why and LEVEL_REASONS[why] then
      grade = grade - 1
    end
  end
  return grade, why, quest.mins
end

-- The line under a quest to pick up or to do, when it is not easy: "Tough: a rare drop, 15 min" in
-- grey, the grade in the body text's white, or in orange when dangerous (the orange of a
-- quest above you; red is for the names of mobs). Option questDifficulty. An easy one says nothing:
-- most are, and a line under each would only make the window taller. Not when the reason is an
-- elite close by and the stop already warns of it by name.
local DIFF_LABELS = { "", "DIFF_TOUGH", "DIFF_DANGEROUS" }
local function RoundMinutes(minutes)
  if minutes < 10 then return math.max(1, minutes) end
  return math.floor(minutes / 5 + 0.5) * 5
end
local function DifficultyText(guide, state, step)
  if not (step.quest and (step.action == "accept" or step.action == "complete")) then return nil end
  if not ns.GetSetting("questDifficulty") then return nil end
  -- (a quest that failed is to be abandoned: how hard it is comes back when you take it again)
  if state.failed and state.failed.quest == step.quest then return nil end
  local grade, why, minutes = ns.QuestDifficulty(guide, step.quest)
  if grade < 2 or (why == "danger" and StopDanger(guide, state)) then return nil end
  local label = Hex(grade == 3 and C.warning or C.text) .. L[DIFF_LABELS[grade]] .. "|r" .. DIM_CODE
  local reason = why and L["DIFF_WHY_" .. why:upper()]
  -- (an escort has its own line, EscortText)
  local quest = guide.quests and guide.quests[step.quest]
  if why == "escort" and quest and quest.escort then reason = nil end
  local text
  if reason then
    text = minutes and L.DIFF_LINE:format(label, reason, RoundMinutes(minutes)) or L.DIFF_LINE_NO_TIME:format(label, reason)
  else
    -- (only your level: the quest's name already says it is above you)
    text = minutes and L.DIFF_LINE_LEVEL:format(label, RoundMinutes(minutes)) or label
  end
  return DIM_CODE .. text .. "|r"
end

-- An escort (the guides' `escort`, made by the data generator; 19/11/2026, the user lost
-- several not knowing it was one): at the pick-up, that it starts at once; while you do it, to
-- stay close, since the quest fails if who you go with dies. Always shown, like the elite warning.
local function EscortText(guide, step)
  if not (step.quest and (step.action == "accept" or step.action == "complete")) then return nil end
  local quest = guide.quests and guide.quests[step.quest]
  if not (quest and quest.escort) then return nil end
  return Hex(C.warning) .. L.ESCORT_LABEL .. "|r" .. DIM_CODE .. ": "
    .. (step.action == "accept" and L.ESCORT_ACCEPT or L.ESCORT_DO) .. "|r"
end

-- A quest the NPC offers only after a conversation (the guides' `talkFirst`;
-- 12/12/2026, the user at Eva Sarkhoff with no "!" over her): at the pick-up, to pick her line
-- and go on to the end of the talk. Always shown, like an escort.
local function TalkFirstText(guide, step)
  if not (step.quest and step.action == "accept") then return nil end
  local quest = guide.quests and guide.quests[step.quest]
  if not (quest and quest.talkFirst) then return nil end
  return Hex(C.warning) .. L.TALK_FIRST_LABEL .. "|r" .. DIM_CODE .. ": " .. L.TALK_FIRST_ACCEPT .. "|r"
end

-- Tips about the step's quest (ns.StepTips: the guides' `tips`, in our words; 22/11/2026): one
-- line each under the step, "Dica" in the accent colour and the tip in the secondary text.
-- A tip's sentences, one per line (10/12/2026, the user: a long tip in one block was "péssimo pra
-- ler"): split after ". " and "! " (not "? ": the answer follows) and before a numbered "2) ", not inside a number ("2.5").
local function TipSentences(tip)
  local marked = tip:gsub("([%.!])%s+(%S)", function(stop, next)
    if next:match("[%l%d]") and not next:match("%d%)") then return stop .. " " .. next end
    return stop .. "\1" .. next
  end)
  marked = marked:gsub("%s+(%d+%)%s)", "\1%1")
  local out = {}
  for part in marked:gmatch("[^\1]+") do
    part = part:gsub("^%s+", ""):gsub("%s+$", "")
    if part ~= "" then out[#out + 1] = part end
  end
  return out
end

local function TipText(step)
  local tips = ns.StepTips(step)
  if not tips then return nil end
  -- (all the step's tips under one "Tip": one sentence stays on the label's line)
  local parts, how, alerts = {}, {}, {}
  for _, tip in ipairs(tips) do
    if tip.how then
      how[#how + 1] = tip.text
    elseif tip.alert then
      -- (what must not be missed, or the step fails: the tier 0.5's Baron in 45 minutes, the item
      -- that makes a ghost appear; in the warning colour, before the tips)
      alerts[#alerts + 1] = Hex(C.warning) .. L.ALERT_LABEL .. "|r" .. DIM_CODE .. ": " .. tip.text .. "|r"
    else
      for _, part in ipairs(TipSentences(tip.text)) do parts[#parts + 1] = part end
    end
  end
  -- (what the step asks: plain lines, before any tip)
  local lines = {}
  for _, text in ipairs(how) do lines[#lines + 1] = text end
  for _, text in ipairs(alerts) do lines[#lines + 1] = text end
  if #parts == 1 then
    lines[#lines + 1] = Hex(C.accent) .. L.TIP_LABEL .. "|r" .. DIM_CODE .. ": " .. parts[1] .. "|r"
  elseif #parts > 1 then
    lines[#lines + 1] = Hex(C.accent) .. L.TIP_LABEL .. "|r"
    for _, part in ipairs(parts) do
      -- (a numbered item keeps its number; the rest get a bullet)
      lines[#lines + 1] = DIM_CODE .. (part:match("^%d+%)") and part or ("• " .. part)) .. "|r"
    end
  end
  if #lines == 0 then return nil end
  return table.concat(lines, "\n")
end

-- The stop shown starts with a way in or out (ShowStop): that is the line to do now.
local viaShown = false

-- What an objective is done by: "kill" (killing a creature, or an item only creatures drop),
-- "talk", "mark" (a tower to mark with an item), or nil (anything else: an object to click, a vendor, a place).
local function ObjectiveKind(where)
  if not where then return nil end
  if where.slay then return "kill" end -- (killing first, then talking)
  if where.kind == "kill" or where.kind == "talk" or where.kind == "mark" then return where.kind end
  if where.kind == "item" and (where.npcs or where.many) and not where.objects and not where.vendors
    and not where.pack and not where.parts then
    return "kill"
  end
  return nil
end
local KIND_MARK = { kill = "sword", talk = "talk", mark = "target" }

-- The mark of one objective's line (the stop of one quest's objectives).
local function ObjectiveMark(guide, questID, index)
  local quest = questID and guide.quests and guide.quests[questID]
  local kind = quest and quest.where and ObjectiveKind(quest.where[index])
  return KIND_MARK[kind] or ACTION_MARK.complete
end

-- The mark of a step: a sword when what is left is killing (also for what only creatures drop),
-- a speech balloon when it is talking to someone (05/12/2026, the user), the diamond for anything
-- else to do.
local function StepMark(guide, step)
  if step.action ~= "complete" then return ACTION_MARK[step.action] end
  local quest = step.quest and guide.quests and guide.quests[step.quest]
  local where = quest and quest.where
  if not where then return ACTION_MARK.complete end
  local kind
  local list = step.objectives
  if not list or #list == 0 then
    list = {}
    for n in pairs(where) do list[#list + 1] = n end
  end
  for _, n in ipairs(list) do
    local k = ObjectiveKind(where[n])
    if not k or (kind and k ~= kind) then return ACTION_MARK.complete end
    kind = k
  end
  return KIND_MARK[kind] or ACTION_MARK.complete
end
ns.StepMark = StepMark

local function StepLine(guide, state, index, withObjectives)
  local step = guide.steps[index]
  local status = state.status[index]
  local title = ns.QuestTitle(guide, step.quest)

  -- In a group: who still doesn't have a quest to pick up (Group.lua).
  local missing = step.action == "accept" and not ns.BookQuest(guide, step) and ns.GroupMissing and ns.GroupMissing(step.quest)
  local groupText = missing and ("\n" .. DIM_CODE .. L.GROUP_MISSING:format(missing) .. "|r") or ""
  if status == ns.DONE then
    AddLine("check", C.done, Sentence(step, title, guide) .. groupText, C.doneText, false, index)
  elseif status == ns.PENDING then
    local repeatable = IsRepeatableStep(guide, step)
    local text = Sentence(step, (repeatable and REPEATABLE_CODE or QUEST_CODE) .. title .. "|r", guide)
      .. AboveYou(guide, step.quest) .. GroupTag(guide, step.quest) .. groupText
    -- A quest that starts from an item: use it, or where to get it.
    local itemText = ns.ItemStartText(guide, step, nil, DIM_CODE, MOB_CODE) or ns.BookText(guide, step)
    if itemText then text = text .. "\n" .. DIM_CODE .. itemText .. "|r" end
    -- (picked up inside a dungeon, in a stop that is the whole run: from whom)
    if step.action == "accept" and step.npc and state.stop and ns.IsDungeonRun(guide, state.stop) then
      text = text .. "\n" .. DIM_CODE .. L.STOP_TALK:format(ns.NpcName(guide, step.npc) or "?") .. "|r"
    end
    if withObjectives then
      local left = {}
      for _, objective in ipairs(Objectives(guide, step, false, DIM_CODE)) do
        if not objective.done then left[#left + 1] = ObjectiveText(guide, step, objective, true) end
      end
      if #left > 0 then text = text .. "\n" .. table.concat(left, "\n") end
    end
    -- An escort, then how hard it is, when it is not easy.
    local escort = EscortText(guide, step)
    if escort then text = text .. "\n" .. escort end
    local talkFirst = TalkFirstText(guide, step)
    if talkFirst then text = text .. "\n" .. talkFirst end
    local hard = DifficultyText(guide, state, step)
    if hard then text = text .. "\n" .. hard end
    local tips = TipText(step)
    if tips then text = text .. "\n" .. tips end
    -- (the line to do now: the quest whose place the arrow points at, else the first left)
    -- (a line you picked, ns.PickLine: that one)
    local focus = not state.picked and ns.FocusStep and ns.FocusStep(state)
    local markColor = repeatable and step.action ~= "complete" and C.repeatable or ACTION_COLOR[step.action]
    local row = AddLine(StepMark(guide, step), markColor, text, C.text,
      index == (focus or state.index) and not state.detour and not viaShown, index)
    row.pick, row.picked = { index = index }, state.picked and index == state.index or nil
  else
    local reason, key = ns.StatusText(guide, step, status, state.reason[index])
    local text = Sentence(step, title, guide)
    if reason then
      local quest = step.quest and guide.quests and guide.quests[step.quest]
      local note = ("(%s)"):format((reason:gsub("^%u", string.lower)))
      -- (what opens a quest kept without its chain is a warning: in its colour, 19/11/2026)
      if key == "warning" and quest and quest.warn then note = Hex(C.warning) .. note .. "|r" end
      text = text .. " " .. note
    end
    AddLine("ring", { C.muted[1], C.muted[2], C.muted[3], 0.7 }, text, C.muted, false, index)
  end
end

-- "Reach level N" with a long way to go: one row per way there (state.levelOptions), the
-- most XP per hour first, and killing mobs at the step's spot last.
local LEVEL_TIPS = { behind = "LEVEL_TIP_BEHIND", ahead = "LEVEL_TIP_AHEAD", dungeon = "LEVEL_TIP_DUNGEON" }
local function FillLevelRows(guide, state)
  local n = 0
  local function Row(kind, text, tip, guideID)
    n = n + 1
    local row = levelRows[n]
    if not row then return end
    row.active, row.guideID, row.tip = true, guideID, tip
    row.mark:SetTexture(MEDIA .. LEVEL_MARKS[kind][1])
    row.mark:SetVertexColor(unpack(LEVEL_MARKS[kind][2]))
    row.text:SetText(text)
  end
  for _, option in ipairs(state.levelChoice and state.levelOptions or {}) do
    if n >= LEVEL_ROWS - 1 then break end
    local g = option.guide
    local text
    if option.kind == "dungeon" then
      text = L.LEVEL_OPTION_DUNGEON:format(ns.GuideTitle(g), option.quests, ns.Thousands(option.xp), option.minutes)
    else
      text = L.LEVEL_OPTION_QUESTS:format(ns.ZoneName(g.mapID), option.quests,
        ns.Thousands(option.xp), option.minutes)
    end
    Row(option.kind, text, L[LEVEL_TIPS[option.kind]], g.id)
  end
  if state.levelChoice then
    local level = Api.GetPlayerLevel() or state.step.level
    local mob = state.step.mob and ns.NpcName(guide, state.step.mob)
    Row("mobs", DIM_CODE .. L.LEVEL_OPTION_MOBS:format(ns.ZoneName(ns.StepMap(guide, state.step)),
      ns.GrindMinutes(state.levelNeed or 0, level)) .. "|r", mob and L.LEVEL_TIP_MOBS:format(mob) or nil)
  end
  for i = n + 1, LEVEL_ROWS do
    levelRows[i].active, levelRows[i].guideID, levelRows[i].tip = false, nil, nil
  end
end

-- The line for a door or a floor in the way (Passages.lua): "It's inside", "It's on the floor
-- above: go up the stairs", "It's outside, on this floor"...
local function PassageText(passage)
  if passage.kind == "enter" then return L.STOP_ENTER end
  if passage.kind == "up" then return L.STOP_UP end
  if passage.kind == "down" then return L.STOP_DOWN end
  if passage.kind == "here" then return passage.inside and L.STOP_IN_HERE or L.STOP_OUT_HERE end
  return L.STOP_LEAVE
end

-- In the air (22/11/2026, the user's call): "Lands at Southshore in 1:23",
-- the time left counting down once a second on the line itself (no redraw of the window).
local flightLine
local function FlightETAText()
  local left, place = ns.FlightTimeLeft()
  if not left then return nil end
  if left <= 3 then return L.ROUTE_ON_TAXI_LANDING:format(place or "?") end
  return L.ROUTE_ON_TAXI_ETA:format(place or "?", ns.Clock(left))
end
do
  local ticker = CreateFrame("Frame")
  local elapsed = 0
  ticker:SetScript("OnUpdate", function(_, delta)
    elapsed = elapsed + delta
    if elapsed < 1 or not flightLine then return end
    elapsed = 0
    local text = Api.IsOnTaxi() and FlightETAText()
    if text then flightLine.text:SetText(text) else flightLine = nil end
  end)
end

-- The stop: a title saying where (or the quest, for one quest's objectives), then a line per
-- thing to do there.
-- A hand-in right by you that the guide leaves for the way back, because the stop then gives a
-- timed quest (Guide.lua's HandInOnTheWay: Nami at Everlook, before the flight to Moonglade).
local function TimedLaterLine(guide, state)
  local later = state.timedLater
  local step = later and guide and guide.steps[later.step]
  if not (step and step.quest) then return end
  AddLine(nil, nil, L.STOP_TIMED_LATER:format(QUEST_CODE .. ns.QuestTitle(guide, step.quest) .. "|r",
    QUEST_CODE .. ns.QuestTitle(guide, later.quest) .. "|r"), C.dim)
end

local function ShowStop(guide, state)
  -- You died as the route said: the spirit healer brings you back by the stop.
  local skip = Api.IsGhost() and ns.DeathSkipTarget and ns.DeathSkipTarget()
  if skip then
    AddLine("chevron", C.accent, L.STOP_SPIRIT_HEALER, C.text, true)
  -- A stop you picked in another zone: the way there first, as the thing to do now.
  elseif state.routeHint and state.route then
    AddLine("chevron", C.accent, state.route.title, C.text, true)
    -- In the air: where you land and the time left, counting down (FlightTicker below).
    local eta = state.route.onTaxi and ns.FlightTimeLeft and FlightETAText()
    if eta then
      flightLine = AddLine(nil, nil, eta, C.dim)
    elseif state.route.detail then
      AddLine(nil, nil, state.route.detail, C.dim)
    end
    if state.route.maybeFlight then AddLine(nil, nil, L.ROUTE_LEARN_FLIGHTS, C.dim) end
  end
  -- The route's way in or out first ("Go down the stairs", "Jump down the hole": Arrow.lua
  -- ns.ViaPoint), as the thing to do now; it says more than a door the guide learned. Else the
  -- target is indoors, or you are inside and the target is not, or it is close by on another
  -- floor (Heights.lua). Just where it is: the arrow already points at the door or the stairs.
  local via = not skip and not (state.routeHint and state.route) and ns.ViaPoint and ns.ViaPoint(state)
  viaShown = via and true or false
  if via then
    AddLine("chevron", C.accent, ns.ViaText(via.kind), C.text, true, "via:" .. via.index)
  elseif not skip and not state.travel and ns.WayText and ns.WayText() then
    AddLine("chevron", C.accent, ns.WayText(), C.text, true, "way")
  elseif state.passage then
    AddLine("chevron", C.accent, PassageText(state.passage), C.text, true)
  end
  -- A quest of the stop failed (an escort that died, a timer that ran out): abandon it and take it
  -- again, as the thing to do now (QuestCare.lua; the row under the stop abandons it).
  local failed = state.failed
  if failed then
    local how = failed.giver and L.STOP_FAILED_GIVER:format(failed.giver) or L.STOP_FAILED_PLAIN
    AddLine("bang", C.danger, L.STOP_FAILED:format(QUEST_CODE .. failed.title .. "|r") .. "\n" .. DIM_CODE .. how .. "|r",
      C.text, true, "failed:" .. failed.quest)
  end
  -- Faster than walking back: the hearthstone first, as the thing to do now.
  if state.hearth then
    AddLine("hearth", C.accent, L.STOP_HEARTH:format(state.hearth.place), C.text, true)
  end
  -- Something new to learn: your class trainer, before the stop (Trainer.lua).
  if state.trainer then
    local first = not (state.route or state.passage or state.hearth)
    AddLine(state.trainer.mark or "plus", C[state.trainer.markColor or "accent"] or C.accent, (state.trainer.title or L.STOP_TRAINER:format(state.trainer.name)) .. "\n" .. DIM_CODE
      .. (state.trainer.detail or L.STOP_TRAINER_SINCE:format(state.trainer.since)) .. "|r", C.text, first, "trainer")
  end
  -- A profession guide's step (ProfGuide.lua): its own checklist, nothing of the quests.
  if guide.kind == "profession" then
    local view = ns.ProfessionStopView(guide, state)
    stopTitle:SetText(view.title or "")
    detail:SetText(view.detail or "")
    local current = not state.detour and not viaShown
    for i, line in ipairs(view.lines) do
      local text = line.sub and (line.text .. "\n" .. DIM_CODE .. line.sub .. "|r") or line.text
      local key = "prof:" .. tostring(line.key or i)
      if line.done then
        AddLine("check", C.done, text, C.doneText, false, key)
      elseif line.note then
        AddLine(line.mark, line.warn and C.warning or C.accent, text, line.warn and C.text or C.dim, false, key)
      else
        AddLine(line.mark or "objective", C.accent, text, C.text, current and line.main or false, key)
        if line.main then current = false end
      end
    end
    return
  end
  local stop = state.stop
  local first = guide.steps[stop.first]
  local parts = ns.StepParts(guide, state.step)
  local single = stop.first == stop.last

  if first.action == "level" then
    -- "Reach level N" (the end of a segment, when you are short of its level): with a long
    -- way to go, the ways there (the rows under the title); else kill mobs around here.
    stopTitle:SetText(L.LEVEL_TITLE:format(first.level))
    detail:SetText("")
    if state.levelChoice then
      local ready = state.fat and state.fat.readyCount or 0
      detail:SetText(ready > 0 and L.LEVEL_CHOOSE_READY:format(ns.Thousands(state.levelNeed or 0), ready)
        or L.LEVEL_CHOOSE:format(ns.Thousands(state.levelNeed or 0)))
    elseif state.stepStatus == ns.PENDING then
      AddLine("levelup", C.accent, ns.LevelText(guide, first, DIM_CODE, false, MOB_CODE), C.text, not state.detour and not viaShown, stop.first)
    else
      StepLine(guide, state, stop.first, false)
    end
  elseif first.action == "rep" then
    -- A reputation guide's "Reach Honored with ..." (Reputation.lua): what to do, where you are
    -- now and, for a repeatable quest, the items left to hand in.
    stopTitle:SetText(ns.RepStepTitle(guide, first))
    detail:SetText(first.dungeon and L.STEP_IN_DUNGEON:format(ns.DungeonName(guide, first.dungeon)) or "")
    if state.stepStatus == ns.PENDING then
      local text = ns.RepStepDoes(guide, first)
      local lines = ns.RepStepLines(guide, first)
      if #lines > 0 then text = text .. "\n" .. DIM_CODE .. table.concat(lines, "\n") .. "|r" end
      AddLine("objective", C.accent, text, C.text, not state.detour and not viaShown, stop.first)
      local tips = TipText(first)
      if tips then AddLine(nil, nil, tips, C.dim) end
    else
      StepLine(guide, state, stop.first, false)
    end
  elseif first.action == "complete" and single then
    -- One quest's objectives: the quest is the title, each objective a line.
    local isDone = state.stepStatus == ns.DONE
    stopTitle:SetText(parts.title .. AboveYou(guide, first.quest))
    detail:SetText(parts.place or "")
    local objectives = Objectives(guide, first, isDone, "|r")
    if state.stepStatus == ns.SKIPPED then
      StepLine(guide, state, stop.first, false)
    elseif #objectives == 0 then
      AddLine(isDone and "check" or "objective", isDone and C.done or C.accent, L.UI_OBJECTIVES_HERE,
        isDone and C.doneText or C.text, not isDone and not state.detour and not viaShown, stop.first)
    else
      local current = not isDone and not state.detour and not viaShown
      -- (an objective you picked, ns.PickLine: that one is the line to do now)
      local pickObj = state.picked and state.index == stop.first and state.pickObj or nil
      for n, objective in ipairs(objectives) do
        local key = stop.first .. ":" .. n
        if objective.done then
          AddLine("check", C.done, objective.text, C.doneText, false, key)
        else
          local row = AddLine(ObjectiveMark(guide, first.quest, objective.index), C.accent,
            ObjectiveText(guide, first, objective, false), C.text, current and (not pickObj or objective.index == pickObj), key)
          row.pick, row.picked = { index = stop.first, obj = objective.index }, pickObj == objective.index or nil
          if not pickObj or objective.index == pickObj then current = false end
        end
      end
    end
    -- An escort, then how hard it is, when it is not easy (the quest is the title: lines of their own).
    local escort = state.stepStatus == ns.PENDING and EscortText(guide, first)
    if escort then AddLine(nil, nil, escort, C.dim) end
    local talkFirst = state.stepStatus == ns.PENDING and TalkFirstText(guide, first)
    if talkFirst then AddLine(nil, nil, talkFirst, C.dim) end
    local hard = state.stepStatus == ns.PENDING and DifficultyText(guide, state, first)
    if hard then AddLine(nil, nil, hard, C.dim) end
    local tips = state.stepStatus == ns.PENDING and TipText(first)
    if tips then AddLine(nil, nil, tips, C.dim) end
  else
    stopTitle:SetText(ns.StopTitle(guide, stop))
    detail:SetText(first.action ~= "complete" and not ns.IsDungeonRun(guide, stop) and parts.place or "")
    -- (the lines waiting for a chain you missed: out, when the stop has something else; the row under
    -- the stop says which chain opens them)
    local others = false
    for index = stop.first, stop.last do
      if not (state.status[index] == ns.SKIPPED and state.reason[index] == "blocked") then others = true end
    end
    for index = stop.first, stop.last do
      if not (others and state.status[index] == ns.SKIPPED and state.reason[index] == "blocked") then
        StepLine(guide, state, index, guide.steps[index].action == "complete")
      end
    end
  end

  -- No place in the data for what to do here, nor a mark of the game's own on the map: say
  -- so (the arrow has nothing to point at) and show the quest's own words from your log,
  -- which usually say where. With the game's mark, the arrow and the maps follow it.
  local step = state.step
  if step.action == "complete" and not step.x and not step.dungeon and state.stepStatus == ns.PENDING
    and not state.holding and not ns.GameMarkFor(step.quest) and not ns.PackToOpen(guide, step)
    -- (a tip says where instead: the materials of the dreadsteed, from the auction house)
    and not (ns.StepTips and #(ns.StepTips(step) or {}) > 0) then
    local said = Api.GetQuestLogText(step.quest)
    AddLine(nil, nil, said and L.UI_NO_SPOT:format(said) or L.UI_NO_SPOT_PLAIN, C.dim)
  end

  -- Where the target is, as the route says (`hint`: in a building, upstairs, in a cave, moves
  -- around...; 14/11/2026): fixed, so it still helps where the door and floor line above has
  -- nothing (new Forever NPCs, a door not walked through yet). Not when that line says the same.
  -- A pin of its own in the warning colour and the body text (14/11/2026, the user: "precisamos
  -- de um destaque para ela"; as a grey note it read like the rest). The arrow says it too.
  local hint = ns.StopHint(guide, state)
  if hint and state.stepStatus == ns.PENDING then
    AddLine("pin", C.warning, L["HINT_" .. hint:upper()], C.text)
  end
  -- In more than one place (step.alts, the arrow goes from one to the next: Arrow.lua's AltPlace),
  -- with another hint already said (14/11/2026, Henrig Lonebrow's Journal: in a dead dwarf's hand,
  -- and the user found it 110 yards from the data's spot).
  if state.step.alts and hint and hint ~= "multi" and state.stepStatus == ns.PENDING then
    AddLine("pin", C.warning, L.HINT_MULTI, C.text)
  end

  -- A quest of this visit put off because you are below the level it is safe from (Guide.lua's
  -- EarlyHold).
  if state.earlyLater then
    AddLine(nil, nil, L.STOP_EARLY_LATER:format(ns.QuestTitle(guide, guide.steps[state.earlyLater].quest)), C.dim)
  end
  -- A loremaster guide (every quest of a zone) goes on past your level: from 3 levels above you,
  -- a warning that it may be too hard and you can go elsewhere and come back.
  if guide.kind == "loremaster" and state.step.quest and state.stepStatus == ns.PENDING then
    local quest, level = guide.quests[state.step.quest], Api.GetPlayerLevel()
    if quest and quest.level and level and quest.level - level >= 3 then
      AddLine("pin", C.warning, L.LORE_ABOVE:format(quest.level - level), C.text)
    end
  end
  -- A dungeon's tour: a place right by you first, out of the guide's order (Guide.lua's
  -- NearestInTour); then the guide goes back to its first step still to do.
  if state.tourBack and state.stopOf and state.stopOf[state.tourBack] then
    AddLine(nil, nil, L.STOP_TOUR_HERE:format((ns.StopNumber(state, state.stopOf[state.tourBack]))), C.dim)
  end

  -- Inside a dungeon: it is made for a group of five (a step of a group of ten, as Upper
  -- Blackrock Spire, says so in its own warning).
  local ten = false
  for i = stop.first, stop.last do
    if guide.steps[i] and guide.steps[i].ten then ten = true end
  end
  if ns.IsDungeonRun(guide, stop) and not ten then
    AddLine(nil, nil, L.UI_GROUP_DUNGEON, C.dim)
  end
  -- A flight master right here whose flight path you don't have yet.
  if state.flight then
    AddLine("ring", C.accent, L.STOP_FLIGHT:format(state.flight.place), C.text)
  end
  -- The stone would save some now, but it is kept for a longer walk back to the same inn later in
  -- the guide, before it recharges (Guide.lua's HearthKeep; 14/11/2026, the user in Desolace).
  if state.hearthLater then
    AddLine(nil, nil, L.STOP_HEARTH_LATER:format(state.hearthLater.place), C.dim)
  end
  TimedLaterLine(guide, state)
  -- An inn you will come back to: make it your home.
  if state.home then
    AddLine("hearth", C.accent, L.STOP_HOME, C.text)
  end
  -- Bags almost full: quest items can't be looted into full bags (Vendor.lua).
  local freeSlots = ns.BagWarning and ns.BagWarning()
  if freeSlots then
    AddLine("bang", C.warning, L.STOP_BAGS_FULL:format(freeSlots), C.text)
  end
  -- A grey item deleted to make room for a loot worth it, for a while (Bags.lua).
  local deletedLink, deletedCount, deletedFor
  if ns.BagsDeleted then deletedLink, deletedCount, deletedFor = ns.BagsDeleted() end
  if deletedLink then
    local what = deletedCount and deletedCount > 1 and (deletedLink .. " x" .. deletedCount) or deletedLink
    AddLine(nil, nil, deletedFor and L.STOP_BAGS_DELETED_FOR:format(what, deletedFor) or L.STOP_BAGS_DELETED:format(what), C.dim)
  end
  -- In a group: where the others are (Group.lua).
  local groupLine = ns.GroupLine and ns.GroupLine(state)
  if groupLine then
    AddLine(nil, nil, groupLine, C.dim)
  end
  -- Quest items left over from quests you have done (Vendor.lua): to destroy.
  local leftover = ns.LeftoverText and ns.LeftoverText()
  if leftover then
    AddLine(nil, nil, L.STOP_LEFTOVER:format(leftover), C.dim)
  end
  -- An elite close to where the stop's quests are done, when it is about your level or above.
  local danger = StopDanger(guide, state)
  if danger then
    local name = ns.NpcName(guide, danger.danger) or "?"
    AddLine("bang", C.danger, (danger.dangerPatrol and L.STOP_DANGER_PATROL or L.STOP_DANGER):format(name, danger.dangerLevel), C.text)
  end
end

local function Render(state)
  shownState = state
  local guide, step = state.guide, state.step
  linesUsed = 0
  flightLine = nil
  viaShown = false
  loading:Hide()
  detail:SetTextColor(unpack(C.dim))

  zoneText:SetText(guide and ns.GuideTitle(guide) or ns.ZoneName(state.mapID))
  backButton:SetShown(guide ~= nil)
  forwardButton:SetShown(guide ~= nil)
  counter:SetShown(guide ~= nil)

  -- (none at a library book: it is the librarian who gives anything)
  local reward = step and step.action ~= "complete" and step.action ~= "prof" and state.stepStatus ~= ns.DONE and ns.RewardText
    and not (guide and ns.IsBookPickup(guide, step)) and ns.RewardText(guide, step.quest)
  -- Reputation it gives (Professions.lua), after the item.
  local rep = step and step.action == "turnin" and state.stepStatus ~= ns.DONE and ns.RepText and ns.RepText(guide, step.quest)
  if rep then reward = reward and (reward .. "  " .. DIM_CODE .. rep .. "|r") or (DIM_CODE .. rep .. "|r") end
  rewardText:SetText(reward or "")

  if step and state.travel then
    -- The guide's next stop is in another zone: first take the player there.
    SetCounter(L.UI_COUNTER:format(ns.StopNumber(state, state.stopIndex or 0)), select(2, ns.StopNumber(state)))
    local route = state.route
    local stepShown = false -- ("Once there, ..." with the quest: its reward under it)
    if route then
      -- Flights, tram, boat or hearthstone: the current leg, then the rest and the time.
      stopTitle:SetText(ns.TravelTitle(guide, step))
      AddLine("chevron", C.accent, route.title, C.text, true)
      detail:SetText("")
      if route.detail then AddLine(nil, nil, route.detail, C.dim) end
      TimedLaterLine(guide, state)
    else
      local zone = ns.ZoneName(ns.StepMap(guide, step))
      stopTitle:SetText(ns.TravelTitle(guide, step))
      AddLine("chevron", C.accent, ns.TravelTitle(guide, step), C.text, true)
      if step.action == "level" then
        -- (said below)
      elseif state.sameContinent then
        AddLine(StepMark(guide, step), ACTION_COLOR[step.action],
          L.TRAVEL_FIRST_STEP:format(Sentence(step, QUEST_CODE .. ns.QuestTitle(guide, step.quest) .. "|r", guide)), C.dim)
        stepShown = true
      else
        local _, continent = ns.ContinentOf(ns.StepMap(guide, step))
        AddLine(nil, nil, L.TRAVEL_OTHER_CONTINENT:format(zone, continent or "?"), C.dim)
      end
    end
    -- "Reach level N" over there (you chose to kill mobs, or only a little is left): say
    -- what for, with the XP left.
    if step.action == "level" then
      stopTitle:SetText(L.LEVEL_TITLE:format(step.level))
      AddLine("levelup", C.accent, ns.LevelText(guide, step, DIM_CODE, true, MOB_CODE), C.dim)
    end
    -- Until a flight master's map has been opened, the guide doesn't know your flights (or, on
    -- this continent, flies you to one it only thinks you have).
    if (ns.HasLearnedFlights and not ns.HasLearnedFlights()) or (route and route.maybeFlight) then
      AddLine(nil, nil, L.ROUTE_LEARN_FLIGHTS, C.dim)
    end
    -- A reward with no quest in sight (only the way there) says nothing (14/11/2026, the user's
    -- print: "Flying" and, under it, "Reward: nothing for your class").
    if not stepShown then rewardText:SetText("") end
  elseif step then
    SetCounter(L.UI_COUNTER:format(ns.StopNumber(state, state.stopIndex or 0)), select(2, ns.StopNumber(state)))
    ShowStop(guide, state)
    -- (a line to pick only when there is more than one to do: one alone is the guide's already)
    local picks = 0
    for i = 1, linesUsed do
      if lines[i].pick then picks = picks + 1 end
    end
    if picks < 2 then
      for i = 1, linesUsed do lines[i].pick, lines[i].picked = nil, nil end
    end
  else
    SetCounter(guide and L.UI_COUNTER_DONE:format(select(2, ns.StopNumber(state))) or "", select(2, ns.StopNumber(state)))
    detail:SetTextColor(unpack(C.text))
    if guide then
      stopTitle:SetText(ns.GuideTitle(guide))
      local text = Hex(C.done) .. ns.FinishedText(guide) .. "|r"
      local nextGuide = state.nextGuide
      local dungeon = state.nextDungeon
      if nextGuide and dungeon then
        text = text .. "\n\n" .. L.NEXT_CHOOSE
      end
      if nextGuide then
        nextButton:SetChoice(nextGuide.kind == "dungeon" and "dungeon" or "levelup",
          L.UI_GO_TO_NEXT_NAMED:format(ns.GuideLevels(nextGuide)), ns.GuideTitle(nextGuide))
      end
      if dungeon and (dungeon.mount or dungeon.armor) then
        -- (the class's level 60 mount, a guide of its own)
        text = text .. "\n\n" .. (dungeon.armor and L.CLASS_ARMOR_NEXT or L.CLASS_MOUNT_NEXT)
        dungeonButton:SetChoice("shield", L.UI_CLASS_MOUNT_CARD:format(state.classDungeonCount or 0), ns.GuideTitle(dungeon))
      elseif dungeon and guide.kind == "class" then
        -- (a finished class guide: your class's quests that go through a dungeon, like the
        -- warlock's dreadsteed, are in that dungeon's guide)
        text = text .. "\n\n" .. L.CLASS_MORE_IN_DUNGEON
        dungeonButton:SetChoice("dungeon", L.UI_CLASS_IN_DUNGEON:format(state.classDungeonCount or 0), ns.GuideTitle(dungeon))
      elseif dungeon then
        dungeonButton:SetChoice("dungeon", L.UI_GO_TO_DUNGEON:format(ns.GuideLevels(dungeon)), ns.GuideTitle(dungeon))
      end
      detail:SetText(text)
    elseif state.mapID then
      stopTitle:SetText(ns.ZoneName(state.mapID))
      detail:SetText(L.GUIDE_NONE_FOR_ZONE:format(ns.ZoneName(state.mapID)) .. "\n" .. L.UI_PICK_HINT)
    else
      stopTitle:SetText("")
      detail:SetText("")
      loading.text:SetText(L.UI_LOADING)
      loading:Show()
    end
  end

  -- "Reach level N": the ways there.
  FillLevelRows(guide, state)

  -- "Dungeon, level 28-31, 3 open" / "Excavation Site: Wetlands"
  for i, row in ipairs(suggestRows) do
    local suggestion = state.suggestions and state.suggestions[i]
    row.guideID = suggestion and suggestion.guide.id
    if suggestion then
      local g = suggestion.guide
      local inDungeon = suggestion.kind == "dungeon"
      row:SetChoice(inDungeon and "dungeon" or "shield",
        L.SUGGEST_ROW:format(inDungeon and L.SUGGEST_DUNGEON or L.SUGGEST_CLASS, ns.GuideLevels(g),
          L.SUGGEST_OPEN:format(suggestion.open)), ns.GuideTitle(g))
    end
  end

  -- "Talent: Improved Corruption 3/5"
  -- (a profession guide sets the leveling aside: no talent nor class trainer rows, ProfGuide.lua)
  local professionGuide = guide ~= nil and guide.kind == "profession"
  local advice = ns.talentAdvice
  talentRow.active = ns.GetSetting("talentAdvisor") and advice ~= nil and advice.talent ~= nil
    and advice.unspent > 0 and not professionGuide
  if talentRow.active then
    talentRow.text:SetText(DIM_CODE .. L.TALENT_LABEL .. "|r " .. ns.TalentAdviceText(advice))
  end
  local reminder = ns.TrainerReminder and ns.TrainerReminder(state)
  -- (on a trip, the link under the trip's line goes back: tripBack)
  if reminder and (reminder.trip or professionGuide) then reminder = nil end
  trainerRow.active = reminder ~= nil
  trainerRow.vendor = reminder and reminder.vendor or nil
  if reminder then
    trainerRow.text:SetText(DIM_CODE .. (reminder.label or L.TRAINER_LABEL) .. "|r " .. reminder.text)
  end
  -- "Abandon: Protecting the Shipment", "Quest log 39/40: abandon ...", "Party: share ... with Ana"
  for i, row in ipairs(careRows) do
    local care = state.care and state.care[i]
    row.care = care
    if care then
      row.mark:SetTexture(MEDIA .. care.mark)
      row.mark:SetVertexColor(unpack(CARE_COLORS[care.kind] or C.accent))
      row.text:SetText(DIM_CODE .. care.label .. "|r " .. care.text)
    end
    -- (the "x" takes the text's right end)
    row.dismiss:SetShown(care ~= nil and care.dismiss ~= nil)
    row:Look(false)
    row.text:SetWidth(width - TEXT_X - PAD - (((care and care.dismiss) or (care and care.button)) and 20 or 0))
  end

  UpdateBars(state)
  Layout()
end

-- What the window showed last, to tell what changed: the guide, the stop, and for each
-- line (by key) whether it was done and its text.
local previous

local function Snapshot(state)
  local snap = { guideID = state.guide and state.guide.id, stopIndex = state.stopIndex,
    travel = state.travel and true or false, lines = {} }
  for i = 1, linesUsed do
    local line = lines[i]
    if line.key then snap.lines[line.key] = { done = line.done, text = line.text:GetText() } end
  end
  return snap
end

-- Pops the lines just done and nudges the ones that moved on, in the same stop as before.
-- Returns how many lines were just done.
local function AnimateLines(snap)
  if not (previous and previous.guideID == snap.guideID and previous.stopIndex == snap.stopIndex
    and previous.travel == snap.travel) then
    return 0
  end
  local popped = 0
  for i = 1, linesUsed do
    local line = lines[i]
    local before = line.key and previous.lines[line.key]
    if before and not before.done and line.done then
      Pop(line)
      popped = popped + 1
    elseif before and not line.done and before.text ~= snap.lines[line.key].text then
      Nudge(line)
    end
  end
  return popped
end

-- The stop just finished, everything ticked, for the moment before the next one comes in.
local function FinishedStop(state, number)
  local stop = state.stops[number]
  local upcoming = {}
  if state.stopIndex then upcoming[1] = state.stopIndex end
  for _, n in ipairs(state.upcomingStops) do upcoming[#upcoming + 1] = n end
  return setmetatable({
    stop = stop, stopIndex = number, index = stop.first, step = state.guide.steps[stop.first],
    stepStatus = state.status[stop.first], stepReason = state.reason[stop.first],
    upcomingStops = upcoming, travel = false, hearth = false, flight = false, home = false,
    route = false, routeHint = false, passage = false, detour = false, trainer = false, trainerTrip = false,
    failed = false, holding = true,
  }, { __index = state })
end

local HOLD = 0.9 -- seconds a finished stop stays, ticked, before the next one
local holding -- { guideID } while it does
local holdToken = 0

local function Show(state)
  local before = previous
  Render(state)
  local snap = Snapshot(state)
  if Animated() then
    AnimateLines(snap)
    -- A new stop (or the way there, or the end of the guide) comes in from the side:
    -- from the right going forward, from the left going back. A new guide just fades in.
    if before and before.guideID ~= snap.guideID then
      SlideIn(0)
    elseif before and (before.stopIndex ~= snap.stopIndex or before.travel ~= snap.travel) then
      local forward = (snap.stopIndex or math.huge) >= (before.stopIndex or 0)
      SlideIn(forward and 14 or -14)
    end
  end
  previous = snap
end

function ns.UpdateWindow(state)
  state = state or ns.current
  if not window:IsShown() then
    previous, holding, shownState = nil, nil, nil
    return
  end

  -- A finished stop is on screen for a moment: keep it, unless you moved on yourself.
  if holding then
    if not state.manual and state.guide and state.guide.id == holding.guideID then
      UpdateBars(state)
      return
    end
    holding = nil
  end

  -- The stop you were at is done and the guide moved on by itself: first show it with its
  -- ticks popping in, then the next one.
  local before = previous
  if Animated() and before and state.guide and before.guideID == state.guide.id and before.stopIndex
    and not before.travel and not state.travel and not state.manual and state.stops[before.stopIndex]
    and (state.stopIndex == nil or state.stopIndex > before.stopIndex) then
    local finished = FinishedStop(state, before.stopIndex)
    Render(finished)
    local snap = Snapshot(finished)
    if AnimateLines(snap) > 0 then
      previous = snap
      holdToken = holdToken + 1
      local token = holdToken
      holding = { guideID = state.guide.id }
      Api.After(HOLD, function()
        if holding and token == holdToken then
          holding = nil
          if window:IsShown() then Show(ns.current) end
        end
      end)
      return
    end
  end

  Show(state)
end

-- Showing and hiding ----------------------------------------------------------------

-- Two switches: the window's own (x button, /gm) and "hide everything"
-- (minimap button: window, arrow and step list together).

function ns.IsAllHidden()
  return ns.db and ns.db.ui and ns.db.ui.allHidden or false
end

local function ApplyWindowVisibility()
  window:SetShown(ns.UISettings("window").shown ~= false and not ns.IsAllHidden())
  previous = nil -- nothing to compare with: no motion when it opens
  if window:IsShown() then ns.UpdateWindow() end
end

function ns.IsWindowShown()
  return window:IsShown()
end

function ns.SetAllHidden(hidden)
  ns.db.ui = ns.db.ui or {}
  ns.db.ui.allHidden = hidden or nil
  if not hidden then ns.UISettings("window").shown = true end
  ApplyWindowVisibility()
  ns.Refresh() -- the arrow and the list follow
end

function ns.ToggleAll()
  ns.SetAllHidden(not ns.IsAllHidden())
end

function ns.SetWindowShown(shown)
  if shown and ns.IsAllHidden() then
    ns.SetAllHidden(false)
    return
  end
  ns.UISettings("window").shown = shown
  ApplyWindowVisibility()
end

function ns.ToggleWindow()
  ns.SetWindowShown(not window:IsShown())
end

function ns.ToggleCollapsed()
  local settings = ns.UISettings("window")
  settings.collapsed = not settings.collapsed
  Layout()
end

-- The window laid out again as it is (the arrow inside it came or went, or its texts grew).
function ns.RelayoutWindow()
  if window:IsShown() then Layout() end
end

ns.OnGuideUpdate(ns.UpdateWindow)


local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_XP_UPDATE")
events:RegisterEvent("PLAYER_LEVEL_UP")

-- Once a minute: you are still playing (a long flight doesn't end the session), and the
-- "ding in" time moves on.
local PACE_TICK = 60
local paceElapsed = 0
events:SetScript("OnUpdate", function(_, delta)
  paceElapsed = paceElapsed + delta
  if paceElapsed < PACE_TICK then return end
  paceElapsed = 0
  local pace = ns.charDB and ns.charDB.pace
  if pace and pace.start then pace.seen = Api.Now() end
  if window:IsShown() then UpdateBars(ns.current) end
end)

events:SetScript("OnEvent", function(_, event)
  TrackXP()
  if event == "PLAYER_LOGIN" then
    ns.RestorePosition(window, "window", "RIGHT", "RIGHT", -60, 80)
    ApplyWidth(ns.UISettings("window").width or WIDTH)
    ApplyWindowVisibility()
    -- Until the guide's first update (it waits for the quest log, a few seconds after logging
    -- in or a /reload): "Loading the guide..." instead of an empty window.
    if not (ns.current.guide or ns.current.mapID) then ns.UpdateWindow(ns.current) end
  elseif window:IsShown() then
    UpdateBars(ns.current)
  end
end)
