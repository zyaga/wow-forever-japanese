-- UI/TooltipFreeze.lua: the frozen tooltip (ADR-108). A key press while a tooltip shows draws a copy of it in the
-- same place (same size, lines, fonts and colours), with the comparison tooltips beside it. The copy stays after
-- the game hides its own tooltip, so the mouse can go onto it, and its Japanese lines take word cards
-- (UI/Readings). The key again, or Esc, closes it; the key over another tooltip makes the copy that one's.
--
-- The game's own tooltip is never held open: whatever the mouse was on hides it on leave, and standing in the way
-- of that would run addon code inside the action buttons' own handlers.
--
-- Which words a line takes comes from the record the addon kept when it wrote that line's Japanese
-- (Core/SurfaceState: the line's kind, id and the exact text written). With Japanese names on, a name line takes
-- its name card and every name written into a line in Japanese takes one too, from the same record (the reading
-- and the English name). The records go when the game's tooltip hides, so they are read at the key press. A line
-- the client has rewritten since, a line written in combat (no record is kept there) and a line the addon never
-- wrote take no cards.
--
-- A line coloured in parts holds colour codes, and how the client counts bytes around an escape sequence is not
-- verified (UI/Readings refuses such text). So the words are measured on a twin line: the same text without the
-- colour codes, same font and width, drawn at the same place with no opacity. Colour codes take no room, so both
-- wrap alike. A line holding any other escape (a texture, a link) takes cards on the words before it only, when the
-- line is left-aligned (a sell price: 売値 before its coins); any other such line takes none.
local _, WFJ = ...
local Freeze = {}
WFJ.TooltipFreeze = Freeze

local Compat = WFJ.Compat
local SURFACE = "tooltip.frozen"
local FIRST_KEY = "CTRL-F"

-- GameTooltip and the comparison tooltips it shows beside itself
-- [verified: forever blizzard_gametooltip/mainline/gametooltip.lua:955, self.shoppingTooltips]
local FRAMES = { "GameTooltip", "ShoppingTooltip1", "ShoppingTooltip2" }

Freeze.copies = {} -- the copies showing, GameTooltip's first: { frame, lines = { { fs, twin, rec } } }

local pool = {} -- [i] = { frame, strings = {}, used = n }: one per tooltip frame, made on first need
local signature -- what the tooltip the copy was made from belongs to, and its first line
local closing = false

-- The tooltip's place and size, or nil while any of them is secret: a tooltip holding a secret line (the minimap's
-- hover line, any line in combat) is sized from it, and measures secret as a whole (Core/Compat.measure).
local function rectOf(tip)
  local left, bottom = Compat.measure(tip, "GetLeft"), Compat.measure(tip, "GetBottom")
  local top = Compat.measure(tip, "GetTop")
  local width, height = Compat.measure(tip, "GetWidth"), Compat.measure(tip, "GetHeight")
  if not (left and bottom and top and width and height) then return nil end
  return { left = left, bottom = bottom, top = top, width = width, height = height }
end

-- → the tooltip's rect (rectOf) when it shows lines that may be measured, else nil
local function showing(tip)
  if type(tip) ~= "table" or not tip:IsShown() or (tip:NumLines() or 0) == 0 then return nil end
  return rectOf(tip)
end

-- In combat the client hands out a tooltip's texts, colours and sizes as values an addon may pass on but never
-- read, compare or join (docs/architecture/client-limits.md). Such a value goes straight into the copy.
local function secret(value) return WFJ.SurfaceState.secret(value) end

-- What tells one tooltip from another: what it belongs to and its first line, where that may be read. The other
-- lines are left out: the client rewrites a cooldown or a time left while the mouse rests on the tooltip.
local function identity(tip)
  local first = Compat.resolve(tip:GetName() .. "TextLeft1")
  local text = first and first:GetText()
  return { owner = tip.GetOwner and tip:GetOwner() or nil, first = not secret(text) and text or nil }
end

local function same(a, b)
  return a ~= nil and a.owner == b.owner and a.first == b.first
end

-- ── The copy's frames and lines ───────────────────────────────────────────

local function slot(i)
  local s = pool[i]
  if s then return s end
  local name = "WFJFrozenTooltip" .. i
  local frame = CreateFrame("Frame", name, Compat.resolve("UIParent"), "TooltipBackdropTemplate")
  -- under the TOOLTIP strata, so the word card (drawn there) is never behind the copy
  frame:SetFrameStrata("FULLSCREEN_DIALOG")
  frame:EnableMouse(true) -- nothing under the copy answers the mouse while it shows
  frame:SetClampedToScreen(true)
  frame:Hide()
  frame:SetScript("OnHide", function() Freeze.close() end)
  if i == 1 then
    -- Esc hides every frame named here [verified: forever blizzard_uiparentpanelmanager/shared/
    -- uiparentpanelmanager.lua:21, :1108]; the first copy's hide closes the rest
    local special = Compat.resolve("UISpecialFrames")
    if type(special) == "table" then special[#special + 1] = name end
  end
  s = { frame = frame, strings = {}, used = 0 }
  pool[i] = s
  return s
end

local function fontString(s)
  s.used = s.used + 1
  local fs = s.strings[s.used]
  if not fs then
    fs = s.frame:CreateFontString(nil, "ARTWORK", "GameTooltipText")
    fs:SetJustifyV("TOP")
    s.strings[s.used] = fs
  end
  if fs.SetAlpha then fs:SetAlpha(1) end
  return fs
end

-- `fs` laid out as `src` is (`at`: its place, from placeOf), in the copy's own coordinates (`rect`: the tooltip's),
-- holding `text`
local function layLike(s, fs, rect, at, src, text)
  local path, size, flags = src:GetFont()
  if path and not secret(path) and not secret(size) and not secret(flags) then
    WFJ.Font.set(fs, path, WFJ.Font.size(size) or WFJ.Font.DEFAULT_SIZE, flags)
  end
  if src.GetJustifyH then fs:SetJustifyH(src:GetJustifyH()) end
  if fs.SetSpacing and src.GetSpacing then fs:SetSpacing(src:GetSpacing()) end
  if fs.SetNonSpaceWrap and src.CanNonSpaceWrap then fs:SetNonSpaceWrap(src:CanNonSpaceWrap()) end
  fs:SetWordWrap(true)
  fs:SetWidth(at.width)
  fs:ClearAllPoints()
  fs:SetPoint("TOPLEFT", s.frame, "TOPLEFT", at.left - rect.left, at.top - rect.top)
  fs:SetText(text)
  fs:Show()
end

-- A line's place and width, or nil when it has none or any of them is secret: such a line is left out of the copy.
local function placeOf(src)
  local left, top = Compat.measure(src, "GetLeft"), Compat.measure(src, "GetTop")
  local width = Compat.measure(src, "GetWidth")
  if not (left and top and width) then return nil end
  return { left = left, top = top, width = width }
end

-- → the line's text when `src` is a line the tooltip shows, else nil; whether the text may not be read; its place
local function shownText(src)
  if type(src) ~= "table" or not src:IsShown() then return nil end
  local at = placeOf(src)
  if not at then return nil end
  local text = src:GetText()
  if secret(text) then return text, true, at end
  if type(text) ~= "string" or text == "" then return nil end
  return text, false, at
end

-- ── Word cards ────────────────────────────────────────────────────────────

-- Whether a copy made now takes cards at all: Japanese is what shows, and the client is out of combat (a cover
-- cannot be made in combat, UI/Readings).
local function cardsNow()
  if WFJ.State.enabled == false or (WFJ.Modifier and WFJ.Modifier.english()) then return false end
  local inCombat = Compat.resolve("InCombatLockdown")
  return not (type(inCombat) == "function" and inCombat())
end

-- → the record the addon kept for the line and the text without its colour codes; nil when the line takes no cards.
-- Which kinds ship words is the lookup's to say (Core/Readings).
local function cardLine(src, text)
  local rec = WFJ.SurfaceState.of(src)
  local meta = rec and rec.meta
  if not meta or rec.applied ~= text or meta.id == nil then return nil end
  -- a line break written as its escape (a spell's reagents, "触媒: |n…") is a line break on the twin
  local plain = WFJ.UIStrings.stripColour(text):gsub("|n", "\n")
  local escape = plain:find("|", 1, true)
  if escape then
    -- a texture or a link after the words (a sell price's coins): the twin holds the words before it alone. A
    -- left-aligned line starts both at the same place, so those words stand where the copy shows them.
    if not (src.GetJustifyH and src:GetJustifyH() == "LEFT") then return nil end
    plain = plain:sub(1, escape - 1)
    if not plain:find("[\128-\255]") then return nil end -- no Japanese before it
  end
  return rec, plain
end

local function attachCards(s, entry, rect, at, src, text)
  local live, plain = cardLine(src, text)
  if not live then return end
  local kind, id = live.meta.kind, live.meta.id
  -- a name line takes its name card (UI/Readings lays it from `nameCard`); any other line its own word list and a
  -- name card on each name written into it in Japanese
  local nameCard = kind == "name" and type(live.nameCard) == "table" and live.nameCard or nil
  local names = type(live.names) == "table" and live.names[1] ~= nil and live.names or nil
  local words
  if kind ~= "name" then words = WFJ.Readings.lookup(kind, id, plain) end
  if not nameCard and not names and not (words and words[1]) then return end
  local twin = fontString(s)
  layLike(s, twin, rect, at, src, plain)
  if twin.SetAlpha then twin:SetAlpha(0) end
  local rec = { fs = twin, applied = plain, surface = SURFACE, spans = kind ~= "name" and (words or {}) or nil,
    names = names, nameCard = nameCard, meta = { kind = kind, id = id } }
  if WFJ.ReadingView.attach(rec) then
    entry.twin, entry.rec = twin, rec
  else
    twin:Hide()
  end
end

-- ── Copy, close, toggle ───────────────────────────────────────────────────

local function colours(tip, frame)
  -- [verified: forever blizzard_sharedxml/nineslice.lua:327, :345]
  local from, to = tip.NineSlice, frame.NineSlice
  if type(from) ~= "table" or type(to) ~= "table" then return end
  if from.GetCenterColor and to.SetCenterColor then pcall(function() to:SetCenterColor(from:GetCenterColor()) end) end
  if from.GetBorderColor and to.SetBorderColor then pcall(function() to:SetBorderColor(from:GetBorderColor()) end) end
end

local function copyOf(i, tip, rect, cards)
  local s = slot(i)
  local frame, ui = s.frame, Compat.resolve("UIParent")
  -- the copy takes the tooltip's own scale, so its lengths and positions carry over as they are
  local scale, uiScale = tip:GetEffectiveScale(), ui:GetEffectiveScale()
  if frame.SetScale and not Compat.anySecret(scale, uiScale) then frame:SetScale(scale / uiScale) end
  frame:SetSize(rect.width, rect.height)
  frame:ClearAllPoints()
  frame:SetPoint("BOTTOMLEFT", ui, "BOTTOMLEFT", rect.left, rect.bottom)
  colours(tip, frame)
  frame:Show()
  local copy = { frame = frame, lines = {} }
  local name = tip:GetName()
  for n = 1, tip:NumLines() or 0 do
    for _, side in ipairs({ "Left", "Right" }) do
      local src = Compat.resolve(name .. "Text" .. side .. n)
      local text, unreadable, at = shownText(src)
      if text then
        local fs = fontString(s)
        layLike(s, fs, rect, at, src, text)
        fs:SetTextColor(src:GetTextColor())
        local entry = { fs = fs }
        if cards and not unreadable then attachCards(s, entry, rect, at, src, text) end
        copy.lines[#copy.lines + 1] = entry
      end
    end
  end
  return copy
end

local function hideAll()
  for _, copy in ipairs(Freeze.copies) do
    for _, entry in ipairs(copy.lines) do
      if entry.rec then WFJ.ReadingView.detach(entry.rec) end
    end
  end
  for _, s in pairs(pool) do
    for i = 1, s.used do s.strings[i]:Hide() end
    s.used = 0
    s.frame:Hide()
  end
end

-- Hiding a copy's frame runs this again (OnHide); `closing` stops the loop, and is put back whatever happens, or
-- one error here would leave every later close doing nothing.
function Freeze.close()
  if closing then return end
  closing = true
  local ok, err = pcall(hideAll)
  Freeze.copies, signature = {}, nil
  closing = false
  if not ok then error(err, 0) end
end

-- Draws the copies of the tooltip showing now and of the comparison tooltips beside it.
function Freeze.show()
  Freeze.close()
  local cards = cardsNow()
  local copies = {}
  -- a copy half drawn is a frame that takes the mouse with nothing in it: an error takes the frames down again
  local ok, err = pcall(function()
    for _, name in ipairs(FRAMES) do
      local tip = Compat.resolve(name)
      local rect = showing(tip)
      if rect then copies[#copies + 1] = copyOf(#copies + 1, tip, rect, cards) end
    end
  end)
  Freeze.copies = copies
  if not ok then
    Freeze.close()
    error(err, 0)
  end
  signature = identity(Compat.resolve("GameTooltip"))
end

-- The key: freezes the tooltip showing now; with none showing (or the same one already frozen), closes the copy.
function Freeze.toggle()
  local tip = Compat.resolve("GameTooltip")
  local frozen = Freeze.copies[1] ~= nil
  if showing(tip) and not (frozen and same(signature, identity(tip))) then
    Freeze.show()
  elseif frozen then
    Freeze.close()
  end
end

-- The freeze key. The binding ships with no key, and the addon lends it Ctrl+F for the session as an override
-- binding: nothing is written to the player's saved bindings, so nothing of theirs can be lost, and disabling the
-- addon gives the key back. (It was first bound and saved, at the first UPDATE_BINDINGS of a first load. The client
-- had not loaded the saved bindings by then: the save was refused with a Lua error, and where it went through it
-- wrote the bindings as they stood, empty, over the player's own.)
--   When: only once the client has said its saved bindings are in (BINDINGS_LOADED) and the player is in the world,
--   the two events the client's own code waits for before it touches bindings at login [verified: forever
--   blizzard_rpe_turnstrafe/blizzard_rpe_turnstrafe.lua:106; blizzard_apidocumentationgenerated/
--   keybindingsdocumentation.lua:152-155]. Before that every key reads as free.
--   Which key: Ctrl+F, and only while nothing is in its way: the player has given the binding no key of their own,
--   Ctrl+F has no action of theirs (GetBindingAction without the override flag answers the saved bindings), and Ctrl
--   is not the reveal key (holding it would show the English, and a copy made then takes no cards).
--   Handing it back: every binding change is looked at again, so a player who binds Ctrl+F to something, or gives
--   the binding a key, has theirs at once. An override binding wins over a saved one, so this is not optional.
--   The addon's own override write raises UPDATE_BINDINGS too: nothing is written when the key wanted is the key
--   lent, which is what ends that loop.
--   Combat: override bindings cannot be set or cleared in combat; the change waits for PLAYER_REGEN_ENABLED, and
--   the key already lent keeps working until then.
local KEY_NAMESPACE = "freezekey"
local KEY_API = {
  inCombat = { "InCombatLockdown" },
  clearOverrides = { "ClearOverrideBindings" },
  setOverride = { "SetOverrideBinding" },
  bindingAction = { "GetBindingAction" },
  bindingKey = { "GetBindingKey" },
}
for key, cands in pairs(KEY_API) do Compat.declare(KEY_NAMESPACE, key, cands) end
Freeze.KEY_API = KEY_API

local function keyApi(key)
  for _, name in ipairs(KEY_API[key]) do
    local fn = Compat.resolve(name)
    if type(fn) == "function" then return fn end
  end
  return nil
end

local bindingsIn, inWorld = false, false
local keyOwner
Freeze.lent = nil -- the key lent now, or nil
Freeze.keyPending = false -- a change that waits for combat to end
-- "waiting" (the client has not loaded the bindings yet) | "lent" | "none" | "queued" | "unavailable"
Freeze.keyState = "waiting"

-- The key the binding should be lent now, or nil.
local function wanted()
  local action, key = keyApi("bindingAction"), keyApi("bindingKey")
  if key(WFJ.KeyCapture.FREEZE) then return nil end -- the player's own key
  local held = action(FIRST_KEY)
  if type(held) == "string" and held ~= "" then return nil end -- Ctrl+F is theirs
  local reveal = WFJ.Settings.get("modifier")
  if type(reveal) == "string" and reveal:lower():find("ctrl", 1, true) then return nil end
  return FIRST_KEY
end

-- Lends the key, takes it back, or leaves it, as things stand now. → Freeze.keyState
function Freeze.applyKey()
  if not (bindingsIn and inWorld) then return Freeze.keyState end
  local inCombat, clear, set = keyApi("inCombat"), keyApi("clearOverrides"), keyApi("setOverride")
  if not (inCombat and clear and set and keyApi("bindingAction") and keyApi("bindingKey")) then
    Freeze.keyPending, Freeze.keyState = false, "unavailable"
    return Freeze.keyState
  end
  local key = wanted()
  if key == Freeze.lent then
    Freeze.keyPending, Freeze.keyState = false, key and "lent" or "none"
    return Freeze.keyState
  end
  if inCombat() then
    Freeze.keyPending, Freeze.keyState = true, "queued"
    return Freeze.keyState
  end
  if not keyOwner then keyOwner = CreateFrame("Frame") end
  Freeze.keyPending = false
  Freeze.lent = key -- before the write: the write raises UPDATE_BINDINGS, which comes back here
  clear(keyOwner)
  if key then set(keyOwner, false, key, WFJ.KeyCapture.FREEZE) end
  Freeze.keyState = key and "lent" or "none"
  return Freeze.keyState
end

-- BINDINGS_LOADED: the client's saved bindings are in.
function Freeze.bindingsLoaded()
  bindingsIn = true
  return Freeze.applyKey()
end

-- PLAYER_ENTERING_WORLD at a login or a reload.
function Freeze.enteredWorld()
  inWorld = true
  return Freeze.applyKey()
end

-- PLAYER_REGEN_ENABLED: a change that waited for combat to end.
function Freeze.flushKey()
  if not Freeze.keyPending then return false end
  Freeze.applyKey()
  return true
end

-- The key that freezes a tooltip now: the player's own, else the one lent. → key | nil
function Freeze.key()
  return WFJ.KeyCapture.keyOf(WFJ.KeyCapture.FREEZE) or Freeze.lent
end

WFJ.State.on("revealKey", function() Freeze.applyKey() end)

-- A copy made while Japanese showed keeps its text, but its cards follow what the screen shows now: gone while
-- English shows or translation is off, back when the Japanese is.
local function followLanguage()
  local cards = cardsNow()
  for _, copy in ipairs(Freeze.copies) do
    for _, entry in ipairs(copy.lines) do
      if entry.rec then
        if cards then WFJ.ReadingView.attach(entry.rec) else WFJ.ReadingView.detach(entry.rec) end
      end
    end
  end
end
WFJ.State.on("language", followLanguage)
WFJ.State.on("enabled", followLanguage)

function WFJ_FreezeTooltip() Freeze.toggle() end
