-- Main.lua: composition root. The only non-UI file allowed to create a frame. Wires the modules together on
-- ADDON_LOADED; no policy lives here (docs/architecture/addon-modules.md).
local ADDON, WFJ = ...

-- Global entry point for Bindings.xml (a binding body runs as a global chunk and cannot see the addon namespace).
function WFJ_ToggleTranslation()
  local S = WFJ.Settings
  S.set("enabled", not S.get("enabled"))
  print(("WFJ: translation %s"):format(S.get("enabled") and "on" or "off"))
end

-- Global entry point for the hidden WFJ_REVEAL binding (runOnUp: keystate "down" / "up"), which UI/RevealBinding
-- puts on a `bound` modifier key (ADR-018). The edge only invalidates; Modifier's poll is the truth.
function WFJ_RevealKey(keystate)
  local down = keystate == "down"
  WFJ.Modifier.bindingEdge(down)
  WFJ.RevealBinding.watch(down and WFJ.State.modifierHeld)
end

-- The TOC's AddonCompartmentFunc entries. Blizzard's addon dropdown on the minimap calls these globals by
-- name with (addonName, buttonName) on a click and (addonName, frame) on hover [verified: Blizzard_Minimap/Mainline/
-- AddonCompartment.lua:102–142]. Left-click opens the fix window, right-click the minimap button's menu.
function WFJ_OnAddonCompartmentClick(_, buttonName)
  WFJ.MinimapButton.click(nil, buttonName)
end

function WFJ_OnAddonCompartmentEnter(_, frame)
  WFJ.MinimapButton.showTooltip(frame)
end

function WFJ_OnAddonCompartmentLeave()
  WFJ.MinimapButton.hideTooltip()
end

-- Global entry point for the word data folder (WoWForeverJapanese_Words, ADR-119): its files run in that addon's
-- chunk and hand their rows in through this. Only the word data's types are taken.
WFJ_WordData = { add = function(type_, rows) WFJ.WordData.add(type_, rows) end }

-- A client addon call by name, through C_AddOns where the client has it. → the call's values, or nil
local function addOnCall(fn, ...)
  local f = type(C_AddOns) == "table" and C_AddOns[fn] or _G[fn]
  if type(f) ~= "function" then return nil end
  local ok, a, b = pcall(f, ...) -- an addon name the client does not know may raise; it reads as no answer
  if not ok then return nil end
  return a, b
end

-- Global entry point for the voice pack (ADR-061): its Register.lua runs in its own addon's chunk and cannot see this
-- namespace. The pack loads after this addon (it lists it as a dependency), so the settings pages may already be
-- built: its page is added then.
function WoWForeverJapanese_RegisterVoice(tbl)
  local n, invalid = WFJ.Voice.register(tbl)
  -- a pack loads after this addon: the character's error lines can only take over once it has registered
  if WFJ.loaded and WFJ.VoiceErrors then pcall(WFJ.VoiceErrors.refresh) end
  if WFJ.loaded and WFJ.Options and WFJ.Voice.hasPack() then
    local ok, err = pcall(WFJ.Options.addPage, "voice")
    if not ok then WFJ.initErrors[#WFJ.initErrors + 1] = { surface = "options.voice", err = tostring(err) } end
  end
  return n, invalid
end

-- Global entry point for the voice entry addon: its Packs.lua names the packs it installs, so a pack that did not
-- load can be named to the player.
function WoWForeverJapanese_ExpectVoicePacks(list)
  WFJ.Voice.expect(list)
end

-- The voice entry addon also names the lines that ship Japanese and have no voice yet, so their window can say so.
function WoWForeverJapanese_VoiceNotMade(list)
  WFJ.Voice.notMade(list)
  if WFJ.loaded and WFJ.State then pcall(WFJ.State.fire, "voice") end
end

-- The one reader of the player's own name / class / race / sex, shared by Core/Placeholders (the corpus tokens)
-- and Core/Collector (English normalization). Read at call time rather than cached at load. Each API
-- is guarded: a client without one leaves that token literal and makes the collector refuse (no_player) instead of
-- raising from every surface hook. A name equal to the client's UNKNOWNOBJECT string ("Unknown", when the global
-- exists) is treated as unavailable [unverified that "player" ever returns it once a quest window can be open].
local function call(fn, ...)
  if type(fn) ~= "function" then return nil end
  return fn(...)
end

-- A value the client keeps secret counts as unavailable: every reader of these compares or matches them.
local function unlocked(v)
  if WFJ.Compat and WFJ.Compat.secret(v) then return nil end
  return v
end

local function player()
  local className, classFile = call(UnitClass, "player")
  local raceName, raceFile = call(UnitRace, "player")
  className, classFile = unlocked(className), unlocked(classFile)
  raceName, raceFile = unlocked(raceName), unlocked(raceFile)
  local name = unlocked(call(UnitName, "player"))
  if name ~= nil and name == _G.UNKNOWNOBJECT then name = nil end
  return {
    name = name, className = className, classFile = classFile,
    raceName = raceName, raceFile = raceFile,
    raceWord = WFJ.Collector and WFJ.Collector.raceWord(raceName, raceFile) or nil,
    sex = unlocked(call(UnitSex, "player")),
  }
end
WFJ.player = player -- the voice panel fills a line's tokens part by part, as the window filled the whole line

-- The player as the Collector normalizes English with: the name and the localized class / race, and the shorter
-- word the client prints for the race where it has one.
local function collectorPlayer()
  local p = player()
  return { name = p.name, class = p.className, race = p.raceName, raceWord = p.raceWord }
end

-- The key of a live English text for a keyed type (gossip: ADR-005 / ADR-017; book pages: ADR-022): the
-- first candidate key a translation of that type is shipped under, else the full key (for gossip, the value the
-- Collector stores as the line's hash). → function(text) → key | nil
local function keyOf(type_)
  return function(text)
    local keys = WFJ.Collector.keys(text, collectorPlayer())
    for _, k in ipairs(keys) do
      if WFJ.Lookup.keyed(type_, k) then return k end
    end
    return keys[1]
  end
end
local gossipKey = keyOf("gossip")

-- The shipped gossip key of an NPC line said to another player, keyed with that player's first name in place of
-- this character's (UI/Speech). → key | nil
local function gossipKeyAs(text, name)
  for _, k in ipairs(WFJ.Collector.keys(text, { name = name })) do
    if WFJ.Lookup.keyed("gossip", k) then return k end
  end
  return nil
end

-- Whether `text` is the English quest `id`'s `field` ships under: one of its fingerprints (as the live check reads
-- them) is the entry's h1 or female-variant h1. → boolean
function WFJ.IsQuestFieldEnglish(id, field, text)
  local entry = WFJ.Lookup.get("quest." .. field, id)
  if type(entry) ~= "table" or type(text) ~= "string" or (entry.h1 == nil and entry.h1f == nil) then return false end
  for _, h in ipairs(WFJ.Collector.fingerprints(text, collectorPlayer())) do
    if h == entry.h1 or h == entry.h1f then return true end
  end
  return false
end

-- The gossip key a translation of `text` is actually shipped under, or nil: quest text the client shows with no id
-- the addon can read (a quest's conditional description, its completion log line) is keyed like NPC dialogue.
-- Memoized per player and text (the minimap's quest block asks every frame; the keys depend on the player's name,
-- class and race); the memo is dropped at 256 entries. Nothing is memoized before the player is known, so an early
-- miss is asked again.
local shippedMemo, shippedCount, shippedWho = {}, 0, nil
function WFJ.ShippedGossipKey(text)
  if type(text) ~= "string" or text == "" then return nil end
  local p = collectorPlayer()
  local known = type(p.name) == "string" and type(p.class) == "string" and type(p.race) == "string"
  local who = known and (p.name .. "|" .. p.class .. "|" .. p.race) or nil
  if who ~= shippedWho then shippedMemo, shippedCount, shippedWho = {}, 0, who end
  local hit = shippedMemo[text]
  if hit ~= nil then return hit or nil end
  local found = false
  for _, k in ipairs(WFJ.Collector.keys(text, p)) do
    if WFJ.Lookup.keyed("gossip", k) then found = k; break end
  end
  if who then
    if shippedCount >= 256 then shippedMemo, shippedCount = {}, 0 end
    shippedMemo[text], shippedCount = found, shippedCount + 1
  end
  return found or nil
end

local function expand(ja)
  if not WFJ.Placeholders.mayHaveTokens(ja) then return ja end -- token-free text never touches the client
  return (WFJ.Placeholders.expand(ja, player()))
end
WFJ.expandTokens = expand -- UI/WordSave and UI/StudyVoice: a line's Japanese as the game shows it to this character

-- Japanese filled for another player (UI/Speech): their name and sex only; a {class} or {race} stays literal.
local function expandAs(ja, other)
  if not WFJ.Placeholders.mayHaveTokens(ja) then return ja end
  return (WFJ.Placeholders.expand(ja, { name = other.name, sex = other.sex }))
end

-- The client's live English for a UI string key (ADR-015): its global string. An item subclass has none the
-- tooltip uses (C_Item.GetItemSubClassInfo returns the long name "Staves" where the tooltip shows "Staff"),
-- so those rows are matched by the live line's fingerprint (Core/UIStrings). Never stored English: the
-- addon ships only the h1 of the English it was drafted against.
-- The renderer `$D<k>` copies a duration with: only the forms a spell's `$d` prints, with the unit the client
-- chose (ADR-028).
-- `words`: the phrases the client prints where it has no number ("until canceled"), each with its Japanese, set
-- when the UI index is built.
-- The cards of what the client's values bring into a line while the translator fills it (Translator `filled`): a
-- game name the names choice writes in Japanese, a duration's unit from its interface line's own words. Only
-- while a line is being filled; the frozen tooltip lays them on its copy like the line's own names.
local filledCards -- nil while no line is being filled
local function fillCards(start)
  if start then
    filledCards = {}
    return nil
  end
  local out = filledCards
  filledCards = nil
  return out
end
local function noteCard(ja, reading, english)
  if filledCards and type(ja) == "string" and ja ~= "" then
    filledCards[#filledCards + 1] = { ja = ja, reading = reading, english = english }
  end
end
-- the words of an interface line the client's values were written with (a duration's 秒), as cards
local function noteKeyWords(key)
  if not filledCards then return end
  for _, card in ipairs(WFJ.Readings.cards("ui", key)) do
    card.afterNumber = true -- a unit: its card goes on it after every number the line holds it after
    filledCards[#filledCards + 1] = card
  end
end

local spellDuration = {
  render = function(text) return WFJ.UIIndex and WFJ.UIIndex:duration(text, true) or nil end,
  words = {},
}

-- The Japanese the tooltip shows for a shipped item / spell entry against these live lines (Align.gate, with the
-- client's spell durations). → ok, text
-- The same, with the cards of what the gate filled in (a duration's 秒) for a line written outside the translator
-- (a set bonus line holding its spell's text). → ok, text, cards | nil
function WFJ.GateCards(entry, lines)
  local outer = filledCards
  fillCards(true)
  local ok, text = WFJ.Align.gate(entry, lines, spellDuration)
  local cards = fillCards()
  filledCards = outer
  return ok, text, cards
end

function WFJ.GateText(entry, lines)
  return WFJ.Align.gate(entry, lines, spellDuration)
end

local function uiEnglish(key)
  -- item subclasses and enchantment stat lines are fingerprint rows: no client string to read
  if WFJ.UIStrings.isFingerprintKey(key) then return nil end
  local v = _G[key]
  return type(v) == "string" and v or nil
end

local function uiHash(text)
  return (WFJ.Hash.h32x2(WFJ.Normalize.v1(text)))
end

-- Builds WFJ.UIIndex from the shipped UI strings; called once at load (Core/UIStrings).
function WFJ.BuildUIIndex()
  WFJ.UIIndex = WFJ.UIStrings.build({ rows = WFJ.Data.ui, english = uiEnglish, hash = uiHash })
  spellDuration.words = WFJ.UIIndex.spellDurationWords
  return WFJ.UIIndex
end

-- Builds WFJ.ObjectiveIndex from the shipped objective texts (Core/Objectives) and the quests' area texts,
-- found by the fingerprint of the live line's text, the same hash the UI index uses.
function WFJ.BuildObjectiveIndex()
  WFJ.ObjectiveIndex = WFJ.Objectives.build({
    sources = { { type = "objective", rows = WFJ.Data.objective }, { type = "area", rows = WFJ.Data.area } },
    hash = uiHash,
  })
  return WFJ.ObjectiveIndex
end

-- One step of OnLoad. Every call below runs through this: a step that raises is recorded with its name and error
-- and the load continues, so one broken surface costs that surface and nothing else (an unguarded raise would also
-- take `Slash.register`, hence `/wfj` itself, down with it). Steps run in the order written; the
-- order is load-bearing and the guard does not change it. Returns the step's first value, or nil when it failed.
-- `/wfj debug` prints WFJ.initErrors.
local function step(name, fn)
  WFJ.initErrors = WFJ.initErrors or {} -- also called from the ADDON_LOADED handler, after OnLoad has run
  local ok, value = pcall(fn)
  if ok then return value end
  WFJ.initErrors[#WFJ.initErrors + 1] = { surface = name, err = tostring(value) }
  if WFJ.Diag then WFJ.Diag.initFailed(name, value) end
  -- the pcall kept it from the error handler: the bug report gets it this way
  if WFJ.ErrorLog then pcall(WFJ.ErrorLog.recordCaught, value) end
  return nil
end
-- the same guard for work a module runs later than the event that asked for it (UI/IntroWindow)
WFJ.step = step

function WFJ.OnLoad()
  WFJ.initErrors = {}
  -- `or WFJ_Log` for the same reason as WFJ_DB below: a failed load never hands the client an empty global
  WFJ_Log = step("diag", function()
    WFJ.Diag.setDeps({ now = GetTime, mem = function() return collectgarbage("count") end,
      clock = function()
        local clock = WFJ.Compat.resolve("date")
        return type(clock) == "function" and clock("%Y-%m-%d %H:%M:%S") or ""
      end, print = print })
    return WFJ.Diag.load(WFJ_Log)
  end) or WFJ_Log
  step("compat", function() WFJ.Compat.init(function(name) return _G[name] end) end)
  -- the write paths' timing (Core/Perf)
  step("perf", function()
    WFJ.Perf.setDeps({ clock = debugprofilestop, mem = collectgarbage, frame = GetTime })
  end)
  -- long work a little each frame (Core/Slices): counting the game's words, an import
  step("slices", function()
    WFJ.Slices.setDeps({ clock = debugprofilestop, after = type(C_Timer) == "table" and C_Timer.After or nil,
      inCombat = function() return InCombatLockdown() end,
      -- a job that raised is dropped: its error goes where every other error of the addon goes
      log = function(message)
        WFJ.Diag.log("slices", message)
        WFJ.ErrorLog.recordCaught(message)
      end })
  end)
  -- the addon's own Lua errors (Core/ErrorLog wrapped the error handler when its file loaded), kept in WFJ_Log;
  -- after compat, which its clock reads `date` through
  step("errorlog", function()
    WFJ.ErrorLog.setDeps({
      clock = function()
        local clock = WFJ.Compat.resolve("date")
        return type(clock) == "function" and clock("%Y-%m-%d %H:%M:%S") or ""
      end,
      name = function() return (UnitName("player")) end,
      print = print,
      -- a secret value may not be read by addon code [verified: forever-ui Blizzard_APIDocumentationGenerated/
      -- FrameScriptDocumentation.lua:65 canaccessvalue]
      accessible = function(value)
        return type(canaccessvalue) ~= "function" or canaccessvalue(value) == true
      end,
      stack = function()
        return WFJ.ErrorLog.stack({ debugstack = debugstack, height = GetCallstackHeight,
          errorHeight = GetErrorCallstackHeight })
      end,
    })
    return WFJ.ErrorLog.load(WFJ_Log)
  end)

  -- `or WFJ_DB` / `or WFJ_Collector` is load-bearing, not defensive noise: these two ARE the SavedVariables
  -- globals (see the TOC). Assigning `step`'s nil would hand the client an empty global to write at logout,
  -- wiping the player's settings and the whole collected English corpus, which cannot be regenerated. A failed
  -- load keeps what was on disk and reports the failure instead.
  local fresh = type(WFJ_DB) ~= "table" -- a first install: read before the settings load creates the table
  WFJ_DB = step("settings", function()
    return WFJ.Settings.load(WFJ_DB, WFJ.SCHEMA, WFJ.Settings.MIGRATIONS)
  end) or WFJ_DB
  step("intro.prepare", function() WFJ.Intro.prepare(WFJ_DB, fresh) end)
  step("reports", function() WFJ.Reports.load(WFJ_DB) end) -- pending fixes live in WFJ_DB.reports
  step("forget", function() -- saved tables of mechanisms the addon no longer has
    if type(WFJ_DB) == "table" then WFJ_DB.buffIdentity, WFJ_DB.timeRule = nil, nil end
    -- the tooltip trace a reload saved (/wfj debug tooltip on) was read from the file; it is off after a load
    if type(WFJ_DB) == "table" then WFJ_DB.tooltipTrace = nil end
  end)
  WFJ_Collector = step("collector", function() return WFJ.Collector.load(WFJ_Collector, {
    enabled = function() return WFJ.Settings.get("collector.enabled") end,
    lookup = WFJ.Lookup.get,
    player = collectorPlayer, -- the collector reads the localized class / race names
    build = function()
      local version, build = GetBuildInfo()
      if type(version) ~= "string" or build == nil then return nil end
      return version .. "." .. tostring(build)
    end,
    print = print,
    -- the tooltip gate the Translator's align deps run, so an item / spell line counts as covered only when its
    -- Japanese would show for it
    -- a line recorded with the client's tail on it (an older version kept it) is gated as the tooltip gates it
    aligns = function(entry, lines)
      local index = WFJ.UIIndex
      if index then
        for i, line in ipairs(lines) do lines[i] = index:clientTail(line) or line end
      end
      return (WFJ.GateText(entry, lines)) == true
    end,
    statLine = function(text) return WFJ.UIIndex ~= nil and WFJ.UIIndex:statLine(text) ~= nil end,
    -- an interface string the addon ships Japanese for is no news to the collector
    uiKey = function(name) return WFJ.UIIndex ~= nil and WFJ.UIIndex.rows[name] ~= nil end,
  }) end) or WFJ_Collector
  -- the player's saved words: the same `or` guard, so a failed load never hands the client an empty list to write
  WFJ_Words = step("words", function() return WFJ.Words.load(WFJ_Words) end) or WFJ_Words
  -- the study cards of those words: the same guard; a word gone from the list loses its card here
  WFJ_Study = step("study", function()
    return WFJ.Study.load(WFJ_Study, WFJ.Words.entries(), WFJ.Words.readonly())
  end) or WFJ_Study
  -- the player's own chat words: the same guard
  WFJ_ChatWords = step("chatwords", function() return WFJ.ChatWords.load(WFJ_ChatWords) end) or WFJ_ChatWords
  -- what the player knows of each word: the same guard. A saved word and a studied card move a status up, now and
  -- whenever the list or a card changes.
  WFJ_Known = step("wordstatus", function() return WFJ.WordStatus.load(WFJ_Known) end) or WFJ_Known
  -- The word data (a second folder the client loads on demand, ADR-119): inside the loading screen while a word
  -- feature is on; otherwise when one is turned on or a word window opens. Its arrival works out again what was read
  -- before it (the frequency list, the status counts) and redraws what is on screen.
  step("worddata", function()
    WFJ.WordData.init({
      setting = WFJ.Settings.get,
      inCombat = function() return InCombatLockdown() end,
      -- [verified: forever-ui-1.60.1.71346 blizzard_apidocumentationgenerated/addonsdocumentation.lua:32, 322, 347;
      -- the add-on compartment loads a third-party addon on demand this way, blizzard_minimap/mainline/
      -- addoncompartment.lua:114–115]
      exists = function(name)
        local exists = addOnCall("DoesAddOnExist", name)
        return exists == nil or exists == true
      end,
      version = function(name) return addOnCall("GetAddOnMetadata", name, "Version") end,
      isLoaded = function(name) return addOnCall("IsAddOnLoaded", name) == true end,
      -- the client enables an addon the same way before loading it on demand [verified: forever-ui-1.60.1.71346
      -- blizzard_sharedxmlbase/addonutil.lua:28–31; addonsdocumentation.lua:62–70]
      enable = function(name) addOnCall("EnableAddOn", name) end,
      load = function(name) return addOnCall("LoadAddOn", name) end,
      log = function(message) WFJ.Diag.log("worddata", message) end,
      -- each guarded alone: a word status listener that raises must not keep the screen from redrawing. At login
      -- nothing is on screen yet: a list read too early is thrown away, and the rest is worked out when first read.
      loaded = function(atLogin)
        pcall(WFJ.WordFrequency.reset)
        if atLogin then return end
        pcall(WFJ.WordStatus.refresh)
        WFJ.State.fire("wordData")
      end,
    })
    WFJ.WordData.atLogin()
    for _, event in ipairs({ "readings", "chat", "wordMarks" }) do WFJ.State.on(event, WFJ.WordData.settingChanged) end
    -- a word window opened, or a voiced line is shown: the voice panel's word marks use the data only while a word
    -- feature is on, so a voiced line alone never loads it
    WFJ.State.on("wordsWanted", function(from)
      if from == "voice" and not WFJ.WordData.wanted() then return end
      WFJ.WordData.ask()
    end)
  end)
  -- a word's key needs the word data's rows (its frequency row, its meaning): nothing is worked out before they load
  local function followWords()
    if not WFJ.WordData.loaded() then return end
    step("wordstatus.sync", function() WFJ.WordStatus.sync(WFJ.Words.entries(), WFJ.Study.card) end)
  end
  followWords()
  WFJ.State.on("words", followWords)
  WFJ.State.on("studied", followWords)
  WFJ.State.on("wordData", followWords)
  -- the client's own encoder [verified: forever-ui Blizzard_APIDocumentationGenerated/EncodingUtilDocumentation.lua
  -- (Environment "All"; CompressionMethod.Zlib, Base64Variant.StandardUrlSafe), used the same way by
  -- Blizzard_CooldownViewer/CooldownViewerSettingsDataStoreSerialization.lua:277–281]. A client without it leaves
  -- the send window on the file fallback.
  step("collectorsend", function() WFJ.CollectorSend.init({
    version = function() return WFJ.VERSION end,
    encode = function(payload)
      local U, E = _G.C_EncodingUtil, _G.Enum
      if type(U) ~= "table" or type(E) ~= "table" or not E.CompressionMethod or not E.Base64Variant then return nil end
      if type(U.SerializeJSON) ~= "function" or type(U.CompressString) ~= "function"
        or type(U.EncodeBase64) ~= "function" then return nil end
      local json = U.SerializeJSON(payload)
      if type(json) ~= "string" then return nil end
      local packed = U.CompressString(json, E.CompressionMethod.Zlib)
      if type(packed) ~= "string" then return nil end
      return U.EncodeBase64(packed, E.Base64Variant.StandardUrlSafe)
    end,
  }) end)

  step("fontshare", WFJ.Font.share) -- the bundled face into the shared font registry, when one is loaded
  step("uiindex", WFJ.BuildUIIndex)
  -- lines a newer addon covers leave the collector file; the tooltip gate needs the UI index's duration strings
  step("collectorprune", function() WFJ.Collector.prune() end)
  step("objectiveindex", WFJ.BuildObjectiveIndex)
  -- voice over: the pack's lines are matched against the shipped Japanese (tokens unfilled) by its hash
  step("voice", function() WFJ.Voice.init({
    lookup = WFJ.Lookup.get,
    hash = WFJ.Hash.key,
    setting = WFJ.Settings.get,
    revealed = WFJ.Modifier.english,
    enabled = function() return WFJ.State.enabled end,
    heard = function() -- the lines already heard, for the first time only settings (keys and hashes, never text)
      if type(WFJ_DB) ~= "table" then return nil end
      if type(WFJ_DB.voiceHeard) ~= "table" then WFJ_DB.voiceHeard = {} end
      return WFJ_DB.voiceHeard
    end,
    -- a pack's Version, for the notices and the bug report (C_AddOns on newer clients, the global on older ones)
    meta = function(folder, field) return addOnCall("GetAddOnMetadata", folder, field) end,
  }) end)
  step("voicequeue", function() WFJ.VoiceQueue.init(WFJ_DB) end)
  step("voiceplayer", function() WFJ.VoicePlayer.init(WFJ_DB) end)
  step("voicepanel", function() WFJ.VoicePanel.init() end)
  step("studywindow", function() WFJ.StudyWindow.init(WFJ_DB) end) -- the tab and card for the saved words
  step("voicequestlog", function() WFJ.VoiceQuestLog.init(WFJ_DB) end)
  step("voiceerrors", function() WFJ.VoiceErrors.init(WFJ_DB) end)
  step("render", function() WFJ.Render.init(WFJ.Translator.new({
    enabled = function() return WFJ.State.enabled end,
    areaEnabled = WFJ.State.areaEnabled,
    showsEnglish = WFJ.Modifier.english,
    -- names are the client's English until the player picks Japanese names; a quest's title is a name
    kindOff = function(kind) return (kind == "quest.title" or kind == "name") and not WFJ.State.names end,
    -- the English names inside a shown line, in Japanese, interface lines included ("Fishingを習得"). A word the
    -- screen keeps as written (PvP, the game's own name) has no row in the name tables, so it stays. An HTML
    -- book page keeps its tags.
    names = function(ja, kind)
      if not WFJ.State.names or type(kind) ~= "string" then return ja end
      return WFJ.Names.inText(ja, kind == "book" and ja:find("^%s*<[Hh][Tt][Mm][Ll]") ~= nil)
    end,
    name = WFJ.Names.shown, -- a widget that holds only a name (an item's may carry a suffix) or a list of them
    filled = fillCards,
    lookup = WFJ.Lookup.get,
    marker = function(name) return WFJ.Settings.get("marker." .. name) end,
    -- the runtime gate for unaligned entries (ADR-007). The duration renderer is UIStrings',
    -- so a `$D<k>` in a tooltip translation copies the live line's duration with the unit the
    -- client chose instead of the Japanese naming one.
    align = function(ja, lines, nameScope, count)
      return WFJ.Align.check(ja, lines, nameScope, spellDuration, count)
    end,
    -- a branch line's variants (ADR-043), the one that fits the live line
    alignVariants = function(variants, shapes, lines, nameScope)
      return WFJ.Align.checkVariants(variants, shapes, lines, nameScope, spellDuration)
    end,
    -- a sectioned line's heading and paragraphs, each found by the words it begins with
    alignSections = function(sections, lines, nameScope)
      return WFJ.Align.sections(sections, lines, nameScope, spellDuration)
    end,
    expand = expand, -- {name}/{class}/{race} per player
    -- a trusted line's `$N<k>` / `$D<k>` filled from the live text, with no gate: a quest's
    -- count is in the line the player is shown, not in the text the server sent.
    fillValues = function(ja, live, count) return WFJ.Align.fillValues(ja, live, spellDuration, count) end,
    fill = function(ja, args) return WFJ.UIIndex:fill(ja, args) end, -- UI templates get the live values
    -- the quest live check: the stale marker follows the client's English (ADR-019)
    fingerprints = function(text, masked) return WFJ.Collector.fingerprints(text, collectorPlayer(), masked) end,
  })) end)
  -- a game name the client fills into an interface line, in Japanese while names are on
  WFJ.UIStrings.name = function(text)
    if not WFJ.State.names then return nil end
    local ja = WFJ.Names.value(text)
    if ja and filledCards then
      local plain, reading = WFJ.Names.item(text) -- a link's label keeps no card: its text is not the name alone
      if plain then noteCard(plain, reading, text) end
    end
    return ja
  end
  -- an interface line whose Japanese the client's values were written with (a duration): its words go on the line
  WFJ.UIStrings.filledKey = noteKeyWords
  -- a race or a class the client fills into a player's level line
  WFJ.UIStrings.word = function(text)
    if WFJ.State.names then return WFJ.Placeholders.wordFor(text) end
    return nil
  end
  -- the names inside an entry that fills another line's value (a holiday's description in its begins / ends line)
  WFJ.UIStrings.inText = function(ja)
    if WFJ.State.names then return (WFJ.Names.inText(ja)) end
    return ja
  end
  -- the word the client puts in brackets on a player's level line ("(Player)"): no row holds it, the name list does
  WFJ.UIStrings.playerWord = function(text)
    if WFJ.State.names and text == uiEnglish("PLAYER") then return WFJ.Names.value(text) end
    return nil
  end
  step("modifier", WFJ.Modifier.refresh)
  -- Tab fonts across PanelTemplates state changes, Lua-built help tooltips, and the readiness of
  -- load-on-demand Blizzard addons (their ADDON_LOADED is forwarded below; ADR-016). Before the surfaces.
  step("buttontext", WFJ.ButtonText.init)
  step("helptooltip", WFJ.HelpTooltip.init)
  step("tooltipdata", WFJ.TooltipData.init) -- tooltip-data kinds with no module of their own
  step("loadondemand", function()
    WFJ.LoadOnDemand.init(function(name)
      return type(C_AddOns) == "table" and addOnCall("IsAddOnLoaded", name)
    end)
  end)
  -- Surfaces: declare their client names and post-hook the client's writers (ADR-009); each feeds the API English
  -- to the Collector before rendering.
  step("questframe", function() WFJ.QuestFrame.init({ key = gossipKey }) end) -- the greeting prose is gossip
  step("questmap", WFJ.QuestMap.init) -- the quest map, popup, list and tracker
  step("tooltip", WFJ.Tooltip.init)
  step("tooltip.unit", WFJ.TooltipUnit.init) -- the unit mouseover lines the client composes
  step("gamemenu", WFJ.GameMenu.init) -- the Esc menu's buttons (quest labels ride their surfaces' hooks)
  step("gossip", function() WFJ.Gossip.init({ key = gossipKey }) end) -- the NPC talk window
  step("itemtext", function()
    WFJ.ItemText.init({ key = keyOf("book"), -- the book / letter / plaque window
      keys = function(text) return WFJ.Collector.keys(text, collectorPlayer()) end })
  end)
  -- Dialogue UI's own quest, gossip and book windows, when the player has that addon (ADR-073): nothing without it
  step("dialogueui", function() WFJ.DialogueUI.init({ key = gossipKey }) end)
  step("dialogueui.book", function() WFJ.DialogueUIBook.init({ key = keyOf("book") }) end)
  -- The always-visible windows (ADR-016). Each shows its load-time labels now (before the window's first
  -- show, so a tab measures its Japanese), hooks its writers, and registers its help-tooltip owners; the talent
  -- frame, trainer and raid roster set up when their Blizzard addon loads. The never-touch widgets are registered
  -- first (Labels refuses them on any surface); a load-on-demand window registers its own again when it sets up.
  local windows = { "Character", "Reputation", "Skills", "SpellBook", "Talents", "Trainer", "GossipChrome",
    "Merchant", "Bank", "Bags", "Mail", "Friends", "Raid", "MicroMenu", "ItemText", "PvPRank",
    "Communities", "CommunitiesFrame", "CommunitiesGuild", "ClubFinder", "ClubFinderApplicants", "CommunitiesDialogs" }
  for _, name in ipairs(windows) do
    step("forbid." .. name:lower(), function() WFJ.Labels.forbidNames(WFJ[name].NEVER_TOUCH) end)
  end
  -- Every other window the Forever client loads, one surface each (ADR-030)
  -- (pipeline/forever_addon_dispositions.txt). Its never-touch lists join this pass; its inits run after the
  -- windows below, each under its own guard.
  local forever = {
    "Professions", "Crafting", "CustomerOrders", "QuestTimer", "Trade", "Loot", "GroupLoot", "Taxi", "Tabard",
    "Petition", "GuildRegistrar", "DressUp", "CastingBar", "MapLegend", "WorldMap", "MapPins", "FlightMap",
    "BattlefieldMap", "Tracker", "AuctionHouse", "BarberShop", "BlackMarket", "Currency", "CurrencyTransfer",
    "GuildBank", "GuildControl", "GuildRename", "ItemInteraction", "ItemSocketing", "ItemUpgrade",
    "ObliterumForge", "ScrappingMachine", "Stable", "SubscriptionInterstitial", "Transmog", "Achievement",
    "Calendar", "ClickBinding", "Collections", "MountJournal", "PetJournal", "Wardrobe", "Inspect", "Legacy",
    "Statistics", "Widgets",
    "Macro", "SpellSearch", "TimeManager", "CombatText", "CooldownViewer", "DamageMeter", "DeathRecap",
    "GamepadEdit", "Gamepad", "HudLabels", "HudTips", "Minimap", "PvPMatch", "QueueStatus", "RaidManager", "UnitFrames",
    "GroupFinder", "Channels", "QuickJoin", "RecentAllies", "SocialUI", "RecruitAFriend", "ReportFrame", "HelpFrame",
    "StatusNotices", "BNetToast", "SettingsPanel", "SettingsTutorials", "QuickKeybind", "ColorPicker",
    "ChatConfig", "TextToSpeech", "ChatTabs", "CombatLog", "AddonList", "ScriptErrors", "Splash", "EventTrace",
    "ChromieTime", "Alerts", "Errors", "ChatSystem", "ChatInput", "BossBanner", "Cinematic", "Subtitles",
    "CoinPickup", "CombatFeedback", "EquipmentFlyout",
    "GhostFrame", "GuildInvite", "InstanceAbandon", "LootHistory", "LossOfControl",
    "MajorFactionToast", "PartyPose", "PetHappiness", "PlayerChoice", "ReadyCheck", "StackSplit", "StreamingIcon",
    "ZoneText",
    -- the tutorial popup and the new player experience's screen prompts
    "Tutorial", "NewPlayerTutorial",
    -- the StaticPopup dialogs (ADR-037)
    "Popups"
  }
  for _, name in ipairs(forever) do
    step("forbid." .. name:lower(), function() WFJ.Labels.forbidNames(WFJ[name].NEVER_TOUCH) end)
  end
  step("character", WFJ.Character.init)
  step("reputation", WFJ.Reputation.init)
  step("skills", WFJ.Skills.init)
  step("pvprank", WFJ.PvPRank.init) -- the character window's PvP rank panel
  step("spellbook", WFJ.SpellBook.init)
  step("spellbooknames", WFJ.SpellBookNames.init) -- Japanese over the game's own text (an experiment, ADR-058)
  step("talents", WFJ.Talents.init)
  step("trainer", WFJ.Trainer.init)
  step("gossipchrome", WFJ.GossipChrome.init)
  step("merchant", WFJ.Merchant.init)
  step("bank", WFJ.Bank.init)
  step("bags", WFJ.Bags.init)
  step("mail", WFJ.Mail.init)
  step("friends", WFJ.Friends.init)
  step("friends.tooltip", WFJ.FriendsTooltip.init) -- the friends list's own tooltip (zone / realm)
  step("communities", WFJ.Communities.init) -- the guild UI is the Communities window
  -- the rest of the Communities window (chrome, guild benefits, ClubFinder, applicants, dialogs)
  step("communities.frame", WFJ.CommunitiesFrame.init)
  step("communities.benefits", WFJ.CommunitiesGuild.init)
  step("communities.clubfinder", WFJ.ClubFinder.init)
  step("communities.applicants", WFJ.ClubFinderApplicants.init)
  step("communities.dialogs", WFJ.CommunitiesDialogs.init)
  step("raid", WFJ.Raid.init)
  step("micromenu", WFJ.MicroMenu.init)
  for _, name in ipairs(forever) do step(name:lower(), function() return WFJ[name].init() end) end
  -- NPC speech, after ChatSystem (in the list above): it rewrites lines through the chat side's Alt / switch
  step("speech", function() -- NPC speech
    WFJ.Speech.init({ key = gossipKey, expand = expand, keyAs = gossipKeyAs, expandAs = expandAs })
  end)
  -- the chat tools, after ChatSystem has hooked the chat frames: the phrase lines' pass over the visible lines
  -- runs after its own
  step("chatlines", WFJ.ChatLines.init)
  step("chatcards", WFJ.ChatCards.init)
  step("chatmarks", WFJ.ChatMarks.init) -- the word status marks on chat lines
  step("chatcopy", WFJ.ChatCopy.init)
  step("chatphraselines", WFJ.ChatPhraseLines.init)
  step("phrasebook", function() return WFJ.PhraseBook.init(WFJ_DB) end)
  -- menu entries (written once each menu is shown) and HelpTip callouts, for every window above
  step("menus", WFJ.Menus.init)
  step("menus.untagged", WFJ.MenusUntagged.init) -- the Options dropdowns and untagged context menus
  step("helptips", WFJ.HelpTips.init)
  step("scan", WFJ.Scan.init) -- /wfj debug ui scan
  step("slash", WFJ.Slash.register)
  step("minimapbutton", function() WFJ.MinimapButton.init(WFJ_DB) end) -- the fix-report minimap button
  step("diag.timer", function()
    if type(C_Timer) == "table" then
      C_Timer.NewTicker(WFJ.Diag.CHECK_INTERVAL, WFJ.Perf.wrap("idle.diag.tick", WFJ.Diag.tick))
    end
  end)

  -- The settings pages lean on client templates; a failure there must not take /wfj down with it (three
  -- pages, one AddOns category + two subcategories). The page error keeps its own field (the settings surface
  -- reads it) as well as being recorded by the guard.
  local ok, err = pcall(function()
    WFJ.Compat.registerOptions(WFJ.Options.build())
  end)
  if not ok then
    WFJ.Options.buildError = tostring(err)
    WFJ.initErrors[#WFJ.initErrors + 1] = { surface = "options", err = tostring(err) }
  end
  -- the AddOn List's "Settings" button; retried on Blizzard_AddOnList's ADDON_LOADED
  step("addonlistbutton", WFJ.AddonListButton.install)
  step("diag.session", function()
    local version, build = GetBuildInfo()
    WFJ.Diag.session({ build = tostring(version) .. "." .. tostring(build),
      version = WFJ.VERSION,
      initErrors = WFJ.initErrors })
  end)
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
local function onEvent(self, event, name, ...)
  if event == "ADDON_LOADED" then
    if name == ADDON then
      if WFJ.loaded then return end -- ADDON_LOADED stays registered for the load-on-demand addons
      WFJ.loaded = true
      local filesDone = WFJ.LOAD_START and debugprofilestop()
      WFJ.OnLoad()
      if filesDone and type(WFJ_Log) == "table" then
        WFJ_Log.load = { files = filesDone - WFJ.LOAD_START, setup = debugprofilestop() - filesDone }
      end
      self:RegisterEvent("MODIFIER_STATE_CHANGED")
      self:RegisterEvent("PLAYER_ENTERING_WORLD")
      self:RegisterEvent("PLAYER_REGEN_DISABLED")
      self:RegisterEvent("PLAYER_REGEN_ENABLED")
      self:RegisterEvent("PLAYER_CONTROL_LOST")
      self:RegisterEvent("UPDATE_BINDINGS")
      self:RegisterEvent("BINDINGS_LOADED")
      self:RegisterEvent("PLAYER_LOGOUT")
    else
      -- Guarded like the load sequence. These run the deferred setup for the talent frame, the trainer and the
      -- raid roster; a failure in the first must not stop the second from running for the same event.
      if name == "Blizzard_AddOnList" and WFJ.loaded then
        step("addonlistbutton", WFJ.AddonListButton.install) -- listed after us
      end
      if WFJ.LoadOnDemand then
        -- Blizzard_PlayerSpells / _TrainerUI / _RaidUI arrive later
        step("loadondemand." .. tostring(name), function() WFJ.LoadOnDemand.loaded(name) end)
      end
    end
  elseif event == "BINDINGS_LOADED" then
    step("freezekey", WFJ.TooltipFreeze.bindingsLoaded) -- the client's saved bindings are in
    WFJ.IntroWindow.bindingsChanged()
  elseif event == "UPDATE_BINDINGS" then
    step("freezekey", WFJ.TooltipFreeze.applyKey) -- the key lent to the frozen tooltip is the player's to take
    WFJ.IntroWindow.bindingsChanged() -- the welcome window names the freeze key as it is now
  elseif event == "PLAYER_REGEN_DISABLED" then
    WFJ.Options.setCombat(true)
    WFJ.StudyWindow.setCombat(true)
  elseif event == "PLAYER_REGEN_ENABLED" then
    WFJ.RevealBinding.flush() -- a modifier change made in combat
    WFJ.NamePlateSetting.flush() -- a nameplate setting asked for in combat
    WFJ.QuestMap.onCombatEnded() -- the map's quest list keeps the client's English in combat
    WFJ.ChatUnlisted.flush() -- chat lines that waited for combat to end
    WFJ.Slices.flush() -- work in slices that waited the same way
    WFJ.Options.setCombat(false)
    WFJ.StudyWindow.setCombat(false)
    step("worddata.combat", WFJ.WordData.combatEnded) -- a load asked for in combat
    -- a change of the lent freeze key that waited for combat to end; last and guarded
    step("freezekey", WFJ.TooltipFreeze.flushKey)
  elseif event == "PLAYER_CONTROL_LOST" then
    -- a flight takes control away; so do a stun and a fear, which StudyWindow tells apart
    step("studyflight", WFJ.StudyWindow.controlLost)
  elseif event == "PLAYER_LOGOUT" then
    WFJ.VoicePlayer.stop() -- the dialog channel is saved with the logout: put it back first
    WFJ.VoiceErrors.restore() -- and the error speech
    pcall(WFJ.Perf.flush) -- the last frame's timing into the log before it is saved
    -- and the session's totals (label calls ms max kb), so a /reload is all it takes to read them
    pcall(function()
      local rows = WFJ.Perf.summary(200) -- every label: the counters take no time and sort last
      if rows ~= "" then WFJ.Diag.log("perf", "session totals", { rows = rows }) end
    end)
    -- the word list ready-made for the Anki add-on, saved with this logout; last and guarded, so a fault in it
    -- costs none of the tables above. Without the word data its furigana would be missing: the last export stays,
    -- and nothing can have changed the word list in a session that never loaded it.
    if WFJ.WordData.loaded() then step("ankiexport", function()
      local W, SV = WFJ.Words, WFJ.StudyVoice
      WFJ_Anki = WFJ.AnkiExport.save(WFJ_Anki, W.entries(), time(), {
        furigana = W.furigana, sentenceFurigana = W.sentenceFurigana, bold = W.bold,
        isQuest = W.isQuestKind, audio = function(e) return (SV.find(e)) end, voice = WFJ.Voice.hasPack(),
      }, function(err) WFJ.Diag.initFailed("ankiexport", err) end)
    end) end
  elseif event == "MODIFIER_STATE_CHANGED" then
    WFJ.Modifier.refresh()
  elseif event == "PLAYER_ENTERING_WORLD" then
    local isLogin, isReload = name, ... -- PLAYER_ENTERING_WORLD(isInitialLogin, isReloadingUi)
    if isLogin or isReload then
      WFJ.RevealBinding.apply() -- again once bindings are loaded
      step("freezekey", WFJ.TooltipFreeze.enteredWorld)
    end
    WFJ.Modifier.refresh()
    local disclosed = WFJ.Collector.disclose() -- once per dump, after the chat frame is up
    -- never on a zone change; time() is the client's clock [verified: forever-ui-1.60.1.70170
    -- blizzard_friendsframe/camelot/friendsframe.lua:1456]
    if isLogin or isReload then
      local function remind()
        step("collectorremind", function()
          WFJ.CollectorRemind.run(WFJ_DB, time(), WFJ.CollectorReminder.open, disclosed)
        end)
      end
      local intro -- once, on a first install and once for each question a player has not been asked
      step("intro", function() intro = WFJ.Intro.run(WFJ_DB, WFJ.IntroWindow.request) end)
      -- the reminder would open under the welcome window: it waits until the player has closed that one
      if intro then WFJ.IntroWindow.afterClose(remind) else remind() end
      step("voicepacks", function() WFJ.VoicePlayer.announcePacks() end) -- every pack has registered by now
      -- from here on the names choice turns the client's nameplates for NPCs and creatures on and back
      step("nameplates", function() WFJ.NamePlateSetting.start(WFJ_DB) end)
    end
    -- every addon has loaded by now: another one (BugGrabber) may have replaced our error handler; and the player's
    -- name is known, so an error caught earlier loses it
    WFJ.ErrorLog.checkOurs(geterrorhandler)
    WFJ.ErrorLog.rescrub()
    -- Fonts the client refused before the bundled font file finished loading (a fresh launch): retry once a second
    -- until none is pending (the file can take 30 s or more to load), with a 10-minute safety stop.
    local function retry() return WFJ.Render.retryFonts() + WFJ.Font.retryPending() end
    local left = retry()
    if left > 0 then WFJ.Font.startProbe(WFJ.Compat.resolve("UIParent")) end -- make the client load the font file
    WFJ.fontRetry = WFJ.fontRetry or { at = GetTime(), tries = 0, left = left, timer = type(C_Timer) == "table" }
    if left > 0 and type(C_Timer) == "table" and not WFJ.fontTicker then
      WFJ.fontRetry.running = true
      WFJ.fontTicker = C_Timer.NewTicker(1, function(ticker)
        local state = WFJ.fontRetry
        state.tries = state.tries + 1
        state.left = retry()
        if state.left == 0 or state.tries >= 600 then
          WFJ.Font.stopProbe()
          ticker:Cancel()
          WFJ.fontTicker = nil
          state.running = false
        end
      end)
    end
  end
end
frame:SetScript("OnEvent", WFJ.Perf.wrap("idle.main.event", onEvent))
