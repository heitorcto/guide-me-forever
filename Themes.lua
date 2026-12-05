-- guide.me: themes (14/11/2026, the user picked these eleven from a preview: "a pessoa
-- escolher o tema"). Grafite, the guide's own palette, stays the default.
--
-- How a theme reaches the windows: the guide's code paints with ns.COLORS (UI.lua) when it
-- builds its frames, which is before the game hands the addon its saved settings, and when it
-- updates them. Instead of teaching every one of those places about themes, this file watches
-- the colour calls on guide.me's own windows (SetVertexColor, SetColorTexture, SetTextColor,
-- SetShadowColor, and the |cff colour codes inside SetText): each colour of the default palette
-- is swapped for the theme's colour of the same role (the window's grey for the theme's
-- background, the silver for its primary...), and the call is remembered, so a change of theme
-- repaints everything at once, without a /reload. The game's own frames, tooltips, the maps and
-- the text under the arrow (it floats on the world) keep their colours; the arrow, the map's dot
-- and the flight map's ring ask for the theme's colours themselves (ns.ThemeColor).
--
-- Each theme has seven colours: base-100 is the
-- window, base-200 its title bar, base-content the text, primary the accent, success what is
-- done, warning and error the warnings and danger. Each is checked against the background
-- (WCAG contrast) and made lighter or darker until it reads well: 4.5 for the quieter text, 3
-- for the accent; on a light theme the game's quest yellow gets darker too.

local _, ns = ...

-- base-100, base-200, base-content, primary, success, warning, error.
local THEME_PALETTES = {
  dark = { "1D232A", "191E24", "ECF9FF", "605DFF", "00D390", "FCB700", "FF637D" },
  night = { "0F172A", "0C1425", "C9CBD0", "3ABDF8", "2ED4BF", "F4BF51", "FB7085" },
  dracula = { "282A36", "232530", "F8F8F3", "FF79C6", "51FA7B", "F1FA8C", "FF5555" },
  dim = { "2A303C", "242933", "B2CCD6", "9FE88D", "62EFBD", "EFD057", "FFAE9B" },
  sunset = { "121C22", "0E171E", "9FB9D0", "FF865B", "ADDFAD", "F1C892", "FEBBBD" },
  forest = { "1B1717", "161212", "CAC9C9", "1FB854", "00A96E", "FFBE00", "FF5861" },
  light = { "FFFFFF", "F8F8F8", "18181B", "422AD5", "00D390", "FCB700", "FF637D", light = true },
  nord = { "ECEFF4", "E5E9F0", "2E3440", "5E81AC", "A3BE8D", "EBCB8B", "BF616A", light = true },
  winter = { "FFFFFF", "F2F7FE", "394E6A", "0069FF", "81CFD1", "EFD7BC", "E58B8B", light = true },
  corporate = { "FFFFFF", "E8E8E8", "181A2A", "0082CE", "00A43B", "FDC700", "FF6266", light = true },
}
-- In the order the options show them: Grafite, the dark ones, the light ones.
ns.THEMES = { "grafite", "dark", "night", "dracula", "dim", "sunset", "forest", "light", "nord", "winter", "corporate" }
local DEFAULT = "grafite"

-- Colours -----------------------------------------------------------------------------------

local floor, find, gsub, format = math.floor, string.find, string.gsub, string.format

local function FromHex(hex)
  return { tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255, 1 }
end
local function Mix(a, b, t)
  return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t, 1 }
end
local function Linear(v)
  if v <= 0.03928 then return v / 12.92 end
  return ((v + 0.055) / 1.055) ^ 2.4
end
local function Luminance(c)
  return 0.2126 * Linear(c[1]) + 0.7152 * Linear(c[2]) + 0.0722 * Linear(c[3])
end
local function Contrast(a, b)
  local x, y = Luminance(a), Luminance(b)
  if x < y then x, y = y, x end
  return (x + 0.05) / (y + 0.05)
end
local BLACK, WHITE = { 0, 0, 0, 1 }, { 1, 1, 1, 1 }
-- `color` pulled towards black (on a light background) or white until it has `least` contrast.
local function Ensure(color, background, least)
  local towards = Luminance(background) > 0.4 and BLACK or WHITE
  for step = 0, 25 do
    local tried = Mix(color, towards, step * 0.04)
    if Contrast(tried, background) >= least then return tried end
  end
  return { towards[1], towards[2], towards[3], 1 }
end

local QUEST = FromHex("FFD100") -- the game's quest yellow
local REPEATABLE = FromHex("5EB8FF") -- the game's blue for repeatable quests

local function Derive(t)
  local background, content = FromHex(t[1]), FromHex(t[3])
  local light = t.light and true or false
  local warning, error, success = FromHex(t[6]), FromHex(t[7]), FromHex(t[5])
  return {
    light = light,
    window = background,
    header = FromHex(t[2]),
    card = Mix(background, content, light and 0.06 or 0.08),
    text = content,
    dim = Ensure(Mix(content, background, 0.25), background, 4.5),
    muted = Ensure(Mix(content, background, 0.5), background, 2.6),
    accent = Ensure(FromHex(t[4]), background, 3),
    done = Ensure(success, background, 3),
    mob = Ensure(error, background, 3.6),
    warning = Ensure(warning, background, 3),
    danger = Ensure(error, background, 3),
    quest = light and Ensure(QUEST, background, 3.4) or QUEST,
    repeatable = Ensure(REPEATABLE, background, 3.2),
    -- (the arrow is on the world, not on the window: its side and behind colours as they come)
    side = warning,
    behind = error,
    landed = success,
  }
end

local palettes = {}
-- The palette of a theme: { window, header, card, text, dim, muted, accent, done, mob, warning,
-- danger, quest, repeatable, side, behind, landed, light }. Grafite's is ns.COLORS itself.
function ns.ThemePaletteOf(key)
  if palettes[key] then return palettes[key] end
  local palette
  if THEME_PALETTES[key] then
    palette = Derive(THEME_PALETTES[key])
  else
    local C = ns.COLORS
    palette = {}
    for role, color in pairs(C) do palette[role] = color end
    palette.light, palette.side, palette.behind, palette.landed = false, C.quest, C.danger, C.done
    -- The arrow green when you are going the right way, in the usual look (05/12/2026, the user);
    -- the other themes keep their accent there.
    palette.ahead = C.done
  end
  palettes[key] = palette
  return palette
end

function ns.ThemeName(key)
  return ns.L["THEME_" .. key:upper()] or key
end

local current = DEFAULT
local active -- the palette in use, or nil for Grafite (the colours just as the code sets them)

function ns.CurrentTheme() return current end
function ns.ThemePalette() return ns.ThemePaletteOf(current) end
-- One colour of the theme in use, as { r, g, b, a } (for what is drawn outside the windows).
function ns.ThemeColor(role) return ns.ThemePaletteOf(current)[role] end

-- Which frames follow the theme ---------------------------------------------------------------
-- guide.me's windows have names that start with GuideMe (the guide window, the options, the
-- step list, the buttons beside the window...); a window without a name joins with
-- ns.ThemeRoot. The arrow and the minimap button keep their colours, and so does what
-- ns.KeepColors marks (the theme cards in the options show each theme's own colours).
local SKIP_NAMES = { GuideMeArrow = true, GuideMeMinimapButton = true }
local roots, keep = {}, {}
local memberFrames = setmetatable({}, { __mode = "k" }) -- frame -> true / false, once worked out

function ns.ThemeRoot(frame)
  roots[frame] = true
  memberFrames[frame] = true
end
function ns.KeepColors(frame)
  keep[frame] = true
  memberFrames[frame] = false
end

local function Ours(frame)
  local f, depth = frame, 0
  while f and depth < 40 do
    if keep[f] then return false end
    if roots[f] then return true end
    local name = f.GetName and f:GetName()
    if name then
      if SKIP_NAMES[name] then return false end
      if find(name, "GuideMe", 1, true) == 1 then return true end
    end
    f = f.GetParent and f:GetParent()
    depth = depth + 1
  end
  return false
end

-- (from the object's parent: a texture's or a text's frame, an edit box's own parent; the
-- game's forbidden objects, like nameplates in an instance, can't even be asked)
local function Member(object)
  if object.IsForbidden and object:IsForbidden() then return false end
  local frame = object:GetParent()
  if not frame then return false end
  local known = memberFrames[frame]
  if known == nil then
    local ok, yes = pcall(Ours, frame)
    known = ok and yes or false
    memberFrames[frame] = known
  end
  return known
end

-- The swap -------------------------------------------------------------------------------------

local ROLES = { "window", "header", "card", "text", "dim", "muted", "quest", "repeatable", "mob", "accent", "done", "warning", "danger" }
-- Colours of the guide's that are not in ns.COLORS, as codes in its texts.
local EXTRA = { [0xEAD9B5] = "text", [0x5CD679] = "done", [0x999999] = "muted" }
local WHITE_KEY = 0xFFFFFF

local function Key(r, g, b)
  return floor(r * 255 + 0.5) * 65536 + floor(g * 255 + 0.5) * 256 + floor(b * 255 + 0.5)
end

local map = {} -- the default palette's colour (Key) -> the theme's colour
local readable = {} -- on a light theme, a text colour of the game's -> one that reads on it (or false)
local codes = {} -- "rrggbb" in a |c code -> the theme's, or false to keep it

local function BuildMap()
  wipe(map)
  wipe(readable)
  wipe(codes)
  if not active then return end
  local C = ns.COLORS
  for _, role in ipairs(ROLES) do
    local color = C[role]
    if color then
      local key = Key(color[1], color[2], color[3])
      if map[key] == nil then map[key] = active[role] end
    end
  end
  for key, role in pairs(EXTRA) do
    if map[key] == nil then map[key] = active[role] end
  end
end

-- The theme's colour for a call, or nothing to leave it as it is. `kind`: "fill"
-- (SetColorTexture), "tint" (SetVertexColor), "text" or "shadow".
local function MapColor(kind, r, g, b, a)
  if not active or type(r) ~= "number" then return end
  if kind == "shadow" then
    if active.light then return r, g, b, 0 end -- (dark letters need no shadow)
    return
  end
  local key = Key(r, g or 0, b or 0)
  local to = map[key]
  if to then return to[1], to[2], to[3], a end
  -- Faint white over the window (lines, hover strips, tracks): the theme's text colour, as faint.
  if key == WHITE_KEY and a and a < 1 then
    local text = active.text
    return text[1], text[2], text[3], a
  end
  -- On a light theme, any other text colour (an item's quality, a quest's difficulty) made dark
  -- enough to read.
  if kind == "text" and active.light then
    local fixed = readable[key]
    if fixed == nil then
      local color = { r, g, b, 1 }
      fixed = Contrast(color, active.window) < 3 and Ensure(color, active.window, 3.4) or false
      readable[key] = fixed
    end
    if fixed then return fixed[1], fixed[2], fixed[3], a end
  end
end

local function NewCode(alpha, hex)
  local fixed = codes[hex]
  if fixed == nil then
    fixed = false
    local r, g, b = tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
    local nr, ng, nb = MapColor("text", r, g, b, 1)
    if nr then fixed = format("%02x%02x%02x", floor(nr * 255 + 0.5), floor(ng * 255 + 0.5), floor(nb * 255 + 0.5)) end
    codes[hex] = fixed
  end
  return "|c" .. alpha .. (fixed or hex)
end
local CODE = "|c(%x%x)(%x%x%x%x%x%x)"

-- Watching the calls -------------------------------------------------------------------------
-- What each of guide.me's regions was last given (the default palette's colours, as the code
-- sets them), so a new theme can paint them again.
local WEAK = { __mode = "k" }
local fills, tints, textColors, shadows = setmetatable({}, WEAK), setmetatable({}, WEAK), setmetatable({}, WEAK), setmetatable({}, WEAK)
local texts = setmetatable({}, WEAK)
local loading = true -- the addon's files are running (the saved theme isn't known yet)
local everThemed = false -- a theme other than Grafite was used this session
local busy = false -- painting ourselves: the calls this makes are not watched

local function Recording()
  return loading or everThemed
end

-- The hooks see every call of the game's own frames too, and in combat or in an instance the
-- game hands some of them secret values (Api.Readable): an addon may pass one on, but comparing
-- it or reading inside it is an error.
local issecret = _G.issecretvalue
local function Secret(value)
  return issecret ~= nil and issecret(value)
end

local function ColorHook(store, method, kind)
  return function(self, r, g, b, a)
    if busy or not (loading or everThemed) or Secret(r) or type(r) ~= "number" then return end
    if not Member(self) then return end
    local record = store[self]
    if not record then
      record = {}
      store[self] = record
    end
    record[1], record[2], record[3], record[4] = r, g, b, a
    if active then
      local nr, ng, nb, na = MapColor(kind, r, g, b, a)
      if nr then
        busy = true
        self[method](self, nr, ng, nb, na)
        busy = false
      end
    end
  end
end

local function TextHook(self, text)
  if busy or not (loading or everThemed) then return end
  -- (a secret text is never ours: in combat the game gives the combat numbers on the player's
  -- portrait as secret values, and looking inside one is an error, 14/11/2026)
  if Secret(text) then return end
  if type(text) ~= "string" or not find(text, "|c", 1, true) then
    if texts[self] then texts[self] = nil end
    return
  end
  if not Member(self) then return end
  texts[self] = text
  if active then
    local new = gsub(text, CODE, NewCode)
    if new ~= text then
      busy = true
      self:SetText(new)
      busy = false
    end
  end
end

-- The method tables the game's objects share (in the game, the metatable's __index).
local function Methods(object)
  local meta = getmetatable(object)
  if not meta then return end
  local index = rawget(meta, "__index")
  if type(index) == "table" then return index end
  return meta
end

local hooked = {}
local function Hook(object, name, fn)
  local methods = object and Methods(object)
  if not methods or rawget(methods, name) == nil then return end -- (inherited: hooked with its parent)
  hooked[methods] = hooked[methods] or {}
  if hooked[methods][name] then return end
  hooked[methods][name] = true
  hooksecurefunc(methods, name, fn)
end

do
  local probe = CreateFrame("Frame")
  local texture = probe:CreateTexture()
  local fontString = probe:CreateFontString()
  local line = probe.CreateLine and probe:CreateLine()
  local editBox = CreateFrame("EditBox")
  editBox:SetAutoFocus(false)
  editBox:Hide()
  for _, object in ipairs({ texture, line }) do
    Hook(object, "SetColorTexture", ColorHook(fills, "SetColorTexture", "fill"))
    Hook(object, "SetVertexColor", ColorHook(tints, "SetVertexColor", "tint"))
  end
  for _, object in ipairs({ fontString, editBox }) do
    Hook(object, "SetTextColor", ColorHook(textColors, "SetTextColor", "text"))
    Hook(object, "SetShadowColor", ColorHook(shadows, "SetShadowColor", "shadow"))
  end
  Hook(fontString, "SetText", TextHook)
end

-- Painting everything again with the theme in use (or the default colours).
local function Pick(kind, record)
  local r, g, b, a = MapColor(kind, record[1], record[2], record[3], record[4])
  if r then return r, g, b, a end
  return record[1], record[2], record[3], record[4]
end

local function Repaint()
  busy = true
  for region, record in pairs(fills) do region:SetColorTexture(Pick("fill", record)) end
  for region, record in pairs(tints) do region:SetVertexColor(Pick("tint", record)) end
  for region, record in pairs(textColors) do region:SetTextColor(Pick("text", record)) end
  for region, record in pairs(shadows) do region:SetShadowColor(Pick("shadow", record)) end
  for region, text in pairs(texts) do region:SetText(active and gsub(text, CODE, NewCode) or text) end
  busy = false
end

local listeners = {}
-- fn(key) runs after the theme changes (to draw again what isn't painted by itself).
function ns.OnThemeChanged(fn)
  listeners[#listeners + 1] = fn
end

local function Use(key)
  if key ~= DEFAULT and not THEME_PALETTES[key] then key = DEFAULT end
  current = key
  active = key ~= DEFAULT and ns.ThemePaletteOf(key) or nil
  if not active and not everThemed then return end -- (Grafite from the start: as painted)
  everThemed = true
  BuildMap()
  Repaint()
end

function ns.ApplyTheme(key)
  local before = current
  Use(key)
  if current == before then return end
  for _, fn in ipairs(listeners) do fn(current) end
end

ns.OnSettingChanged(function(key, value)
  if key == "theme" then ns.ApplyTheme(value) end
end)

-- When the files have run, the saved theme: everything built so far is painted with it.
local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(self, _, name)
  if name ~= "GuideMe" then return end
  self:UnregisterEvent("ADDON_LOADED")
  loading = false
  local saved = GuideMeDB and GuideMeDB.settings and GuideMeDB.settings.theme
  Use(saved or DEFAULT)
  -- With Grafite nothing is watched from now on (until a theme is picked): the texts aren't
  -- kept, and the colours stay as they were for a theme picked later.
  if not everThemed then wipe(texts) end
end)

-- Arrow styles ---------------------------------------------------------------------------------
-- (14/11/2026, with the themes; Navigation tab, setting arrowStyle.) A small 3D renderer of ours draws
-- them. A flat one is one picture pointing up that the game turns, with its shadow under it; a 3D
-- one is 64 pictures in an 8 x 8 sheet, picture k = the target k/64 of a turn clockwise from
-- ahead, lying on the ground with its shadow drawn in.
ns.ARROW_STYLES = { "triangle", "shaft", "dart", "triangle3d", "gps3d", "dart3d" }
ns.ARROW_STYLE = {
  triangle = { texture = "arrow", shadow = "arrowshadow" },
  shaft = { texture = "arrow-shaft", shadow = "arrow-shaft-shadow" },
  dart = { texture = "arrow-dart", shadow = "arrow-dart-shadow" },
  triangle3d = { texture = "arrow-triangle3d", frames = 64 },
  gps3d = { texture = "arrow-gps3d", frames = 64 },
  dart3d = { texture = "arrow-dart3d", frames = 64 },
}

function ns.ArrowStyle()
  local key = ns.GetSetting("arrowStyle")
  local style = ns.ARROW_STYLE[key]
  if not style then key, style = "triangle", ns.ARROW_STYLE.triangle end
  return style, key
end

-- A 3D style's picture for `angle` (radians, counterclockwise from ahead, as SetRotation turns).
function ns.ArrowPictureFor(angle)
  return math.floor((-angle / (2 * math.pi)) * 64 + 0.5) % 64
end

-- Shows picture `index` of a 3D sheet on `texture`.
function ns.ShowArrowPicture(texture, index)
  local column, row = index % 8, math.floor(index / 8)
  texture:SetTexCoord(column / 8, (column + 1) / 8, row / 8, (row + 1) / 8)
end

-- Runs fn(a, b) without watching the calls it makes: guide.me setting a text again as it is
-- (UI.lua, ns.RedrawTexts) mustn't be taken as a new text with the default colours.
function ns.ThemeQuiet(fn, a, b)
  local was = busy
  busy = true
  local ok, err = pcall(fn, a, b)
  busy = was
  if not ok then error(err, 0) end
end

-- For /gm debug and the tests.
function ns.ThemeStats()
  local count = function(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end
  return { theme = current, fills = count(fills), tints = count(tints), texts = count(textColors),
    shadows = count(shadows), codes = count(texts), watching = Recording() }
end
