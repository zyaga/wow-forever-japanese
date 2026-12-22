-- Core/Intro + UI/IntroWindow: the welcome window, shown once to a first install at its first login and once to a
-- player who already had the addon, the first time a version that asks its question loads.
local H = require("tests.lua.spec.helpers")
local Stub = require("tests.lua.spec.wow_stub")
local Loader = require("tests.lua.spec.loader")
local F = require("tests.lua.spec.stub_fixwindow")

-- The whole addon through ADDON_LOADED, with the tool window templates, from `saved` as WFJ_DB.
local function boot(saved)
  Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
  F.install()
  Stub.installQuestAPI(); Stub.installTooltipAPI(); Stub.installGossipAPI()
  _G.WFJ_DB = saved
  local WFJ = Loader.load("WoWForeverJapanese")
  Stub.fireAll("ADDON_LOADED", "WoWForeverJapanese")
  return WFJ
end

describe("Core/Intro", function()
  local I
  setup(function()
    H.coreStub()
    local ns = H.loadChunks({ "Core/Const.lua" })
    H.loadPure("Core/Intro.lua", nil, ns)
    I = ns.Intro
  end)

  it("a fresh install owes the window; a table that never had the key counts as seen", function()
    local db = {}
    I.prepare(db, true)
    assert.is_false(db.intro)
    db = { settings = {} }
    I.prepare(db, false)
    assert.is_true(db.intro)
  end)

  it("leaves an owed or a seen window as it is on a later load", function()
    local db = { intro = false }
    I.prepare(db, false) -- a reload before the first login finished
    assert.is_false(db.intro)
    db = { intro = true }
    I.prepare(db, true)
    assert.is_true(db.intro)
  end)

  it("runs show once when owed and marks it seen", function()
    local db, shown = { intro = false }, 0
    local function show() shown = shown + 1 end
    assert.is_true(I.run(db, show))
    assert.is_true(db.intro)
    assert.is_false(I.run(db, show))
    assert.are.equal(1, shown)
  end)

  it("shows nothing when seen, never prepared, or with no table", function()
    local shown = 0
    local function show() shown = shown + 1 end
    assert.is_false(I.run({ intro = true }, show))
    assert.is_false(I.run({}, show))
    assert.is_false(I.run(nil, show))
    assert.is_nil(I.prepare(nil, true))
    assert.are.equal(0, shown)
  end)

  it("owes the names question once to a player who answered the first one before it existed", function()
    local db, shown = { settings = {}, intro = true, asked = true }, 0
    local function show() shown = shown + 1 end
    I.prepare(db, false)
    assert.is_false(db.askedNames)
    assert.is_true(I.run(db, show))
    assert.is_true(db.askedNames)
    I.prepare(db, false) -- the next login
    assert.is_false(I.run(db, show))
    assert.are.equal(1, shown)
  end)

  it("a first install is asked both questions in its one window", function()
    local db, shown = {}, 0
    I.prepare(db, true)
    assert.is_false(db.askedNames)
    assert.is_true(I.run(db, function() shown = shown + 1 end))
    assert.is_true(db.intro and db.asked and db.askedNames)
    assert.are.equal(1, shown)
  end)

  it("owes the question once to a player who already had the addon, and never again", function()
    local db, shown = { settings = {} }, 0
    local function show() shown = shown + 1 end
    I.prepare(db, false)
    assert.is_true(db.intro)
    assert.is_false(db.asked)
    assert.is_true(I.run(db, show))
    assert.is_true(db.asked)
    I.prepare(db, false) -- the next login
    assert.is_false(I.run(db, show))
    assert.are.equal(1, shown)
  end)

  it("asks a fresh install once, not twice, for the window and the question", function()
    local db, shown = {}, 0
    I.prepare(db, true)
    assert.is_true(I.run(db, function() shown = shown + 1 end))
    assert.is_true(db.intro)
    assert.is_true(db.asked)
    assert.is_false(I.run(db, function() shown = shown + 1 end))
    assert.are.equal(1, shown)
  end)

  it("marks it seen before showing, so a window that fails never comes back at every login", function()
    local db = { intro = false }
    local ok = pcall(I.run, db, function() error("broken window") end)
    assert.is_false(ok)
    assert.is_true(db.intro)
    assert.is_false(I.run(db, function() error("must not run") end))
  end)
end)

describe("the intro at ADDON_LOADED and PLAYER_ENTERING_WORLD", function()
  after_each(function() F.clear() end)

  local opened
  local function start(saved)
    local WFJ = boot(saved)
    opened = 0
    local open = WFJ.IntroWindow.open
    WFJ.IntroWindow.open = function() opened = opened + 1; return open() end
    return WFJ
  end

  it("a fresh install shows it at the first login, not on a zone change, and never again", function()
    local WFJ = start(nil)
    assert.is_false(_G.WFJ_DB.intro)
    Stub.fireAll("PLAYER_ENTERING_WORLD", false, false) -- a zone change
    assert.are.equal(0, opened)
    Stub.fireAll("PLAYER_ENTERING_WORLD", true, false) -- login
    assert.are.equal(1, opened)
    assert.is_true(WFJ.IntroWindow.frame:IsShown())
    assert.is_true(_G.WFJ_DB.intro)
    assert.are.same({}, WFJ.initErrors)
    Stub.fireAll("PLAYER_ENTERING_WORLD", false, true) -- a reload
    assert.are.equal(1, opened)
    local saved = _G.WFJ_DB
    F.clear()
    start(saved) -- the next session
    Stub.fireAll("PLAYER_ENTERING_WORLD", true, false)
    assert.are.equal(0, opened)
  end)

  it("a fresh install that reloads first shows it at that reload", function()
    start(nil)
    Stub.fireAll("PLAYER_ENTERING_WORLD", false, true)
    assert.are.equal(1, opened)
  end)

  it("a player who already had the addon is asked once after updating, with every setting kept", function()
    start({ schema = 1, settings = { ["readings.enabled"] = false, modifier = "ctrl" } })
    assert.is_true(_G.WFJ_DB.intro)
    assert.is_false(_G.WFJ_DB.asked)
    Stub.fireAll("PLAYER_ENTERING_WORLD", true, false)
    assert.are.equal(1, opened)
    assert.is_true(_G.WFJ_DB.asked)
    assert.is_false(_G.WFJ_DB.settings["readings.enabled"]) -- showing the question changes nothing
    assert.are.equal("ctrl", _G.WFJ_DB.settings.modifier)
    local saved = _G.WFJ_DB
    F.clear()
    start(saved) -- the next session
    Stub.fireAll("PLAYER_ENTERING_WORLD", true, false)
    assert.are.equal(0, opened)
  end)

  it("settings reset by a downgrade are asked once, like any table that was never asked", function()
    start({ schema = 999, settings = {} })
    assert.is_true(_G.WFJ_DB.intro)
    Stub.fireAll("PLAYER_ENTERING_WORLD", true, false)
    assert.are.equal(1, opened)
  end)

  it("the reminder owed at the same login waits until the player closes the window", function()
    local WFJ = start(nil)
    local reminded = 0
    WFJ.CollectorRemind.run = function() reminded = reminded + 1 end
    Stub.fireAll("PLAYER_ENTERING_WORLD", true, false)
    assert.is_true(WFJ.IntroWindow.frame:IsShown())
    assert.are.equal(0, reminded) -- it would open under the window
    WFJ.IntroWindow.close()
    assert.are.equal(1, reminded)
    WFJ.IntroWindow.open() -- opened again by hand and closed: nothing waits any more
    WFJ.IntroWindow.close()
    assert.are.equal(1, reminded)
  end)

  it("with no window owed the reminder runs at login", function()
    local WFJ = start({ schema = 1, settings = {}, intro = true, asked = true, askedNames = true })
    local reminded = 0
    WFJ.CollectorRemind.run = function() reminded = reminded + 1 end
    Stub.fireAll("PLAYER_ENTERING_WORLD", true, false)
    assert.are.equal(0, opened)
    assert.are.equal(1, reminded)
  end)

  it("a window that fails to open is caught, marked seen, and the reminder still runs", function()
    local WFJ = start(nil)
    WFJ.IntroWindow.open = function() error("broken window") end
    local reminded = 0
    WFJ.CollectorRemind.run = function() reminded = reminded + 1 end
    Stub.fireAll("PLAYER_ENTERING_WORLD", true, false)
    assert.are.equal(1, reminded)
    assert.is_true(_G.WFJ_DB.intro)
    local surfaces = {}
    for _, e in ipairs(WFJ.initErrors) do surfaces[#surfaces + 1] = e.surface end
    assert.are.same({ "intro" }, surfaces)
  end)
end)

describe("UI/IntroWindow, the window", function()
  after_each(function() F.clear() end)
  local WFJ, IW, T

  before_each(function()
    WFJ = boot({ schema = 1, settings = {} })
    IW, T = WFJ.IntroWindow, WFJ.OptionsText.T
  end)

  -- the second page's points for a choice, as { line, Japanese, English }
  local function points(f, english)
    local key = ("|cffffd200%s|r"):format(WFJ.Options.keyName()) -- the key's name in gold
    local lead, hold, readings = "intro.lead", "intro.hold", "intro.readings"
    if english then lead, hold, readings = "intro.lead.en", "intro.hold.en", "intro.readings.en" end
    return {
      { f.tour.start.lead, T[lead].ja, T[lead].en },
      { f.hold, T[hold].ja:format(key), T[hold].en:format(key) },
      { f.tour.cards.readings, T[readings].ja, T[readings].en },
      { f.tour.start.minimap, T["intro.minimap"].ja, T["intro.minimap"].en },
    }
  end
  local function assertBoth(f, english)
    for _, row in ipairs(points(f, english)) do
      assert.is_table(row[1].ja.point, row[2]) -- placed by the layout, so it is drawn
      assert.is_table(row[1].en.point, row[3])
      assert.are.equal(row[2], row[1].ja:GetText())
      assert.are.equal(row[3], row[1].en:GetText())
      assert.is_true(row[1].ja:IsShown())
      assert.is_true(row[1].en:IsShown())
    end
  end
  local function settings()
    local S = WFJ.Settings
    return { S.get("direction"), S.get("readings.enabled"), S.get("study.tab") }
  end

  it("opens on the question: three cards in both languages, the one the settings match lit and described",
  function()
    local f = IW.open()
    assert.is_true(f:IsShown())
    assert.are.equal("WoW Forever Japanese", f.title:GetText())
    assert.are.same({ "TOP", 0, -135 }, f.point) -- where the client's own popups open
    assert.is_true(f.pickPage:IsShown())
    assert.is_false(f.tour.start.frame:IsShown())
    assert.are.same({ T["intro.ask"].ja, T["intro.ask"].en }, { f.ask.ja:GetText(), f.ask.en:GetText() })
    for _, purpose in ipairs({ "ja", "en", "play" }) do
      local c = f.cards[purpose]
      assert.are.same({ T["intro.pick." .. purpose].en, T["intro.pick." .. purpose].ja },
        { c.en:GetText(), c.ja:GetText() })
      assert.is_string(c.icon.texture)
    end
    assert.are.equal("ja", IW.selected) -- a fresh table's settings are the Japanese learner's
    assert.is_true(f.cards.ja.picked)
    assert.is_falsy(f.cards.en.picked)
    assert.is_truthy(f.about.ja:GetText():find("・", 1, true)) -- a list, one point per line
    assert.are.equal(2, select(2, f.about.en:GetText():gsub("\n", "")))
  end)

  it("a key change refused in combat says so in place of the hold point, until the fight ends", function()
    local f = IW.open()
    f.confirm.scripts.OnClick(f.confirm)
    local held = f.hold.ja:GetText()
    Stub.combat = true
    f.capture.button.scripts.OnClick(f.capture.button)
    Stub.combat = false
    assert.are.same({ T["warn.combat"].ja, T["warn.combat"].en }, { f.hold.ja:GetText(), f.hold.en:GetText() })
    Stub.fireAll("PLAYER_REGEN_ENABLED")
    assert.are.equal(held, f.hold.ja:GetText())
  end)

  it("a fight that starts while the window listens for a key stops the listening and says so", function()
    local f = IW.open()
    f.confirm.scripts.OnClick(f.confirm)
    f.capture.button.scripts.OnClick(f.capture.button)
    assert.is_true(f.capture.active)
    Stub.fireAll("PLAYER_REGEN_DISABLED")
    assert.is_false(f.capture.active)
    assert.are.equal(T["warn.combat"].ja, f.hold.ja:GetText())
    Stub.fireAll("PLAYER_REGEN_ENABLED")
  end)

  it("in English first with the word cards off the tour still says the key shows Japanese", function()
    WFJ.Settings.set("direction", "en")
    WFJ.Settings.set("readings.enabled", false)
    local f = IW.open()
    local key = ("|cffffd200%s|r"):format(WFJ.Options.keyName())
    assert.are.equal(T["intro.hold.en"].en:format(key), f.hold.en:GetText())
    assert.are.equal(T["intro.lead.en"].en, f.tour.start.lead.en:GetText())
  end)

  describe("the frozen tooltip point", function()
    local saved
    before_each(function() saved = _G.GetBindingKey end)
    after_each(function() _G.GetBindingKey = saved end)

    local function info(purpose)
      local f = IW.open()
      f.cards[purpose].scripts.OnClick(f.cards[purpose])
      f.confirm.scripts.OnClick(f.confirm)
      return f
    end

    it("names the binding's key for a player studying Japanese", function()
      _G.GetBindingKey = function(action) return action == "WFJ_FREEZE_TOOLTIP" and "CTRL-F" or nil end
      local f = info("ja")
      local key = ("|cffffd200%s|r"):format(WFJ.KeyCapture.keyText("CTRL-F"))
      assert.are.equal(T["intro.freeze"].ja:format(key), f.tour.freeze.freeze.ja:GetText())
      assert.are.equal(T["intro.freeze"].en:format(key), f.tour.freeze.freeze.en:GetText())
      assert.is_true(f.tour.freeze.freeze.ja:IsShown())
      assert.is_table(f.tour.freeze.freeze.ja.point)
    end)

    it("points at Keybindings while the binding has no key", function()
      _G.GetBindingKey = function() return nil end
      local f = info("ja")
      assert.are.equal(T["intro.freeze.unset"].ja, f.tour.freeze.freeze.ja:GetText())
      assert.are.equal(T["intro.freeze.unset"].en, f.tour.freeze.freeze.en:GetText())
      assert.is_true(f.tour.freeze.freeze.en:IsShown())
    end)

    it("names the new key when the binding changes while the window shows", function()
      _G.GetBindingKey = function() return nil end
      local f = info("ja")
      assert.are.equal(T["intro.freeze.unset"].ja, f.tour.freeze.freeze.ja:GetText())
      _G.GetBindingKey = function(action) return action == "WFJ_FREEZE_TOOLTIP" and "CTRL-G" or nil end
      Stub.fireAll("UPDATE_BINDINGS")
      local key = ("|cffffd200%s|r"):format(WFJ.KeyCapture.keyText("CTRL-G"))
      assert.are.equal(T["intro.freeze"].ja:format(key), f.tour.freeze.freeze.ja:GetText())
    end)

    it("is left out where a frozen tooltip has no word cards", function()
      _G.GetBindingKey = function() return "CTRL-F" end
      for _, purpose in ipairs({ "en", "play" }) do
        local f = info(purpose)
        for _, page in ipairs(IW.pages()) do assert.are_not.equal("freeze", page.id) end
        f.back.scripts.OnClick(f.back)
      end
    end)
  end)

  it("Just play turns off every word feature, so the word data never loads; a study choice turns them on",
  function()
    local S = WFJ.Settings
    local function confirm(purpose)
      local f = IW.open()
      f.cards[purpose].scripts.OnClick(f.cards[purpose])
      f.confirm.scripts.OnClick(f.confirm)
    end
    confirm("play")
    assert.are.same({ false, false, false },
      { S.get("readings.enabled"), S.get("chat.cards"), S.get("marks.enabled") })
    assert.is_false(WFJ.WordData.wanted())
    confirm("ja")
    assert.are.same({ true, true, true },
      { S.get("readings.enabled"), S.get("chat.cards"), S.get("marks.enabled") })
    S.set("chat.cards", false) -- a learner's own choice, kept by a confirm that changes nothing
    confirm("ja")
    assert.is_false(S.get("chat.cards"))
  end)

  it("a click on a card only selects and describes it; nothing is written until Confirm", function()
    local f = IW.open()
    local before = settings()
    f.cards.en.scripts.OnClick(f.cards.en)
    assert.are.equal("en", IW.selected)
    assert.is_true(f.cards.en.picked)
    assert.is_false(f.cards.ja.picked)
    assert.is_truthy(f.about.en:GetText():find("stays in English", 1, true))
    assert.are.same(before, settings())
    assert.is_true(f.pickPage:IsShown())
  end)

  describe("the names choice under the cards", function()
    it("shows English names and Japanese names in both languages, each with the example as it will look",
    function()
      local f = IW.open()
      local english, japanese = f.nameCards[false], f.nameCards[true]
      assert.are.equal(T["intro.names.ask"].ja, f.namesAsk.ja:GetText())
      assert.are.equal(T["intro.names.ask"].en, f.namesAsk.en:GetText())
      assert.are.equal(T["intro.names.english"].ja .. " / " .. T["intro.names.english"].en, english.label:GetText())
      assert.are.equal(T["intro.names.japanese"].ja .. " / " .. T["intro.names.japanese"].en,
        japanese.label:GetText())
      assert.are.equal("Marshal McBride", english.example:GetText())
      assert.are.equal("マーシャル・マクブライド", japanese.example:GetText())
      for _, region in ipairs({ f.namesAsk.ja, english, japanese }) do assert.is_table(region.point) end
      -- names are English until the player picks Japanese
      assert.is_false(IW.names)
      assert.is_true(english.picked)
      assert.is_false(japanese.picked)
    end)

    it("a click only selects; Confirm writes it with the mode's settings and names show at once", function()
      local f = IW.open()
      f.nameCards[true].scripts.OnClick(f.nameCards[true])
      assert.is_true(IW.names)
      assert.is_true(f.nameCards[true].picked)
      assert.is_false(f.nameCards[false].picked)
      assert.is_false(WFJ.Settings.get("names.japanese"))
      assert.is_false(WFJ.State.names)
      f.cards.en.scripts.OnClick(f.cards.en) -- picking a mode keeps the names pick
      assert.is_true(IW.names)
      f.confirm.scripts.OnClick(f.confirm)
      assert.are.same({ "en", true, true }, settings())
      assert.is_true(WFJ.Settings.get("names.japanese"))
      assert.is_true(WFJ.State.names) -- at once: the name tables are always in memory
      assert.is_true(f.tour.start.frame:IsShown())
      -- back to English names, by the same two clicks
      f.back.scripts.OnClick(f.back)
      f.nameCards[false].scripts.OnClick(f.nameCards[false])
      f.confirm.scripts.OnClick(f.confirm)
      assert.is_false(WFJ.Settings.get("names.japanese"))
      assert.is_false(WFJ.State.names)
    end)

    it("closing without Confirm leaves names English; opened again it starts on what the setting is", function()
      local f = IW.open()
      f.nameCards[true].scripts.OnClick(f.nameCards[true])
      IW.close()
      assert.is_false(WFJ.Settings.get("names.japanese"))
      IW.open()
      assert.is_false(IW.names)
      assert.is_true(f.nameCards[false].picked)
      WFJ.Settings.set("names.japanese", true)
      IW.open()
      assert.is_true(IW.names)
      assert.is_true(f.nameCards[true].picked)
    end)
  end)

  it("Confirm writes exactly the choice's settings and moves to the second page, worded for it", function()
    local f = IW.open()
    WFJ.Settings.set("modifier", "ctrl")
    WFJ.Settings.set("marker.missing", false)
    f.cards.en.scripts.OnClick(f.cards.en)
    f.confirm.scripts.OnClick(f.confirm)
    assert.are.same({ "en", true, true }, settings())
    assert.is_true(f.tour.start.frame:IsShown())
    assert.is_false(f.pickPage:IsShown())
    assertBoth(f, true)
    assert.is_truthy(f.hold.en:GetText():find("Ctrl", 1, true))
    -- nothing else moved
    assert.are.same({ "ctrl", false }, { WFJ.Settings.get("modifier"), WFJ.Settings.get("marker.missing") })
    -- Back returns to the cards; playing only turns the cards and the study tab off and drops the card point
    f.back.scripts.OnClick(f.back)
    assert.is_true(f.pickPage:IsShown())
    f.cards.play.scripts.OnClick(f.cards.play)
    f.confirm.scripts.OnClick(f.confirm)
    assert.are.same({ "ja", false, false }, settings())
    assert.is_false(WFJ.Settings.get("study.flight")) -- no study card on a flight either
    for _, page in ipairs(IW.pages()) do assert.are_not.equal("cards", page.id) end
    f.back.scripts.OnClick(f.back)
    f.cards.ja.scripts.OnClick(f.cards.ja)
    f.confirm.scripts.OnClick(f.confirm)
    assert.are.same({ "ja", true, true }, settings())
    assert.is_true(WFJ.Settings.get("study.flight"))
    assertBoth(f, false)
  end)

  it("confirming the choice the settings already match keeps a study tab the player hid", function()
    WFJ.Settings.set("study.tab", false)
    local f = IW.open()
    assert.are.equal("ja", IW.selected)
    f.confirm.scripts.OnClick(f.confirm)
    assert.are.same({ "ja", true, false }, settings())
    -- a real change of choice writes the tab with the rest
    f.back.scripts.OnClick(f.back)
    f.cards.en.scripts.OnClick(f.cards.en)
    f.confirm.scripts.OnClick(f.confirm)
    assert.are.same({ "en", true, true }, settings())
  end)

  it("closing without Confirm changes nothing, and it opens again on the cards with the settings' choice lit",
  function()
    WFJ.Settings.set("readings.enabled", false)
    local f = IW.open()
    assert.are.equal("play", IW.selected)
    f.cards.en.scripts.OnClick(f.cards.en)
    IW.close()
    assert.are.same({ "ja", false, true }, settings())
    IW.open()
    assert.are.equal("play", IW.selected)
    assert.is_true(f.pickPage:IsShown())
  end)

  it("the one time it asks, it starts on studying Japanese whatever the settings; by hand, on what they match",
  function()
    WFJ.Settings.set("readings.enabled", false)
    IW.request() -- the stub has no timer: it opens at once
    assert.are.equal("ja", IW.selected)
    assert.are.same({ "ja", false, true }, settings()) -- shown, not written
    IW.close()
    IW.open()
    assert.are.equal("play", IW.selected)
  end)

  it("the second page keeps both languages while the reveal key is held and with translation off", function()
    local f = IW.open()
    f.confirm.scripts.OnClick(f.confirm)
    Stub.keys.alt = true
    WFJ.Modifier.refresh()
    assertBoth(f, false)
    assert.are.equal("WoW Forever Japanese", f.title:GetText())
    Stub.keys.alt = false
    WFJ.Modifier.refresh()
    WFJ.State.setEnabled(false)
    assertBoth(f, false)
    WFJ.State.setEnabled(true)
  end)

  it("the second page shows the voice section while no voice pack has loaded, and not with one", function()
    local f = IW.open()
    f.confirm.scripts.OnClick(f.confirm)
    assert.is_true(f.voice.ja:IsShown())
    assert.is_true(f.voice.en:IsShown())
    assert.are.equal(T["intro.voice"].ja, f.voice.ja:GetText())
    assert.are.equal(T["intro.voice"].en, f.voice.en:GetText())
    assert.is_true(f.voiceTitle:IsShown())
    assert.are.equal("日本語音声 / Japanese voice", f.voiceTitle:GetText())
    assert.is_true(f.box:IsShown())
    assert.are.equal(WFJ.Options.VOICE_URL, f.box:GetText())
    local tall = f.size[2]
    IW.close()
    WFJ.Voice.register({ format = 1, folder = "WoWForeverJapanese_Voice", lines = {} })
    IW.open()
    f.confirm.scripts.OnClick(f.confirm)
    assert.is_false(f.voice.ja:IsShown())
    assert.is_false(f.voice.en:IsShown())
    assert.is_false(f.box:IsShown())
    assert.is_false(f.voiceTitle:IsShown())
    assert.are.equal(tall, f.size[2]) -- the window is one size on every page, with the voice section or without
  end)

  it("/wfj intro opens it again for anyone, any number of times, and never touches the asked flag", function()
    local asked = _G.WFJ_DB.asked
    WFJ.Slash.handle("intro")
    assert.is_true(IW.frame:IsShown())
    IW.close()
    WFJ.Slash.handle("intro")
    assert.is_true(IW.frame:IsShown())
    assert.are.equal(asked, _G.WFJ_DB.asked)
  end)

  it("on a fresh launch, lays the lines out again once the bundled face is applied", function()
    local ticks = {}
    _G.C_Timer = { NewTicker = function(_, fn)
      local t = { cancelled = false }
      function t.Cancel() t.cancelled = true end
      ticks[#ticks + 1] = { fn = fn, t = t }
      return t
    end }
    Stub.fontSetFails = true -- the client refuses the bundled face until its file loads
    local f = IW.open()
    assert.are.equal(1, #ticks)
    -- the window keeps its size, so the layout shows in where the cards sit under the question above them
    local function confirmAt() return f.cards.ja.point[5] end
    local before = confirmAt()
    function f.ask.ja.GetStringHeight() return 40 end -- the face that lands wraps the line to more rows
    ticks[1].fn(ticks[1].t)
    assert.are.equal(before, confirmAt()) -- still refused: nothing measured again yet
    assert.is_false(ticks[1].t.cancelled)
    Stub.fontSetFails = false
    WFJ.Font.retryPending()
    ticks[1].fn(ticks[1].t)
    assert.is_true(confirmAt() < before) -- pushed down by the taller line
    assert.is_true(ticks[1].t.cancelled)
    IW.open() -- nothing refused now: no second ticker
    assert.are.equal(1, #ticks)
    _G.C_Timer = nil
  end)

  -- C_Timer.After queued instead of run, and InCinematic() as the test sets it
  local function timers()
    local q = {}
    _G.C_Timer = { After = function(_, fn) q[#q + 1] = fn end }
    local function run() local now = q; q = {}; for _, fn in ipairs(now) do fn() end end
    return run, function() return #q end
  end
  local cinematic = false
  before_each(function() cinematic = false; _G.InCinematic = function() return cinematic end end)
  after_each(function() _G.C_Timer, _G.InCinematic = nil, nil end)

  it("opens a moment after it is asked for, never in the same event", function()
    local run = timers()
    IW.request()
    assert.is_falsy(IW.frame and IW.frame:IsShown())
    run()
    assert.is_true(IW.frame:IsShown())
  end)

  it("waits out a cinematic that is playing, and opens after it", function()
    local run = timers()
    cinematic = true
    IW.request()
    run()
    assert.is_falsy(IW.frame and IW.frame:IsShown())
    cinematic = false
    Stub.fireAll("CINEMATIC_STOP")
    run()
    assert.is_true(IW.frame:IsShown())
  end)

  it("comes back after a cinematic hid it, but stays closed once the player closed it", function()
    local run = timers()
    IW.request()
    run()
    local f = IW.frame
    cinematic = true -- a race intro starts: the client closes the special windows
    Stub.fireAll("CINEMATIC_START")
    f:Hide()
    run()
    cinematic = false
    Stub.fireAll("CINEMATIC_STOP")
    run()
    assert.is_true(f:IsShown())
    IW.close()
    run()
    assert.is_false(f:IsShown())
    cinematic = true
    Stub.fireAll("CINEMATIC_START")
    cinematic = false
    Stub.fireAll("CINEMATIC_STOP")
    run()
    assert.is_false(f:IsShown())
  end)

  it("a sweep that hides it before the cinematic's start is heard still brings it back", function()
    local run = timers()
    IW.request()
    run()
    local f = IW.frame
    cinematic = true
    f:Hide() -- the client's sweep runs first
    Stub.fireAll("CINEMATIC_START") -- then the event reaches this addon
    run()
    cinematic = false
    Stub.fireAll("CINEMATIC_STOP")
    run()
    assert.is_true(f:IsShown())
  end)

  it("a cinematic the player skips within a second still brings it back", function()
    local run = timers()
    IW.request()
    run()
    local f = IW.frame
    cinematic = true
    f:Hide()
    Stub.fireAll("CINEMATIC_START")
    cinematic = false
    Stub.fireAll("CINEMATIC_STOP") -- skipped before the hide's check ran
    run() -- the hide's check and the reopen
    run()
    assert.is_true(f:IsShown())
  end)

  it("a window that fails to open a moment later is still recorded as the intro step", function()
    local run = timers()
    WFJ.initErrors = {}
    IW.open = function() error("broken window") end
    IW.request()
    run()
    local surfaces = {}
    for _, e in ipairs(WFJ.initErrors) do surfaces[#surfaces + 1] = e.surface end
    assert.are.same({ "intro" }, surfaces)
  end)

  it("a hide outside a cinematic is the player's: Esc keeps it closed too", function()
    local run = timers()
    IW.request()
    run()
    IW.frame:Hide() -- Esc closes the special windows
    run()
    Stub.fireAll("CINEMATIC_STOP")
    run()
    assert.is_false(IW.frame:IsShown())
  end)

  it("/wfj debug intro opens it, and novoice draws the voice line even with a pack loaded", function()
    WFJ.Voice.register({ format = 1, folder = "WoWForeverJapanese_Voice", lines = {} })
    SlashCmdList.WFJ("debug intro")
    assert.is_true(IW.frame:IsShown())
    assert.is_false(IW.frame.voice.ja:IsShown())
    SlashCmdList.WFJ("debug intro novoice")
    assert.is_true(IW.frame.voice.ja:IsShown())
    assert.is_true(IW.frame.box:IsShown())
  end)

  describe("the tour after the question", function()
    local function ids()
      local out = {}
      for i, page in ipairs(IW.pages()) do out[i] = page.id end
      return out
    end
    local function confirm(purpose)
      local f = IW.open()
      f.cards[purpose].scripts.OnClick(f.cards[purpose])
      f.confirm.scripts.OnClick(f.confirm)
      return f
    end
    local function shownPage(f)
      local shown
      for _, def in ipairs(IW.PAGES) do
        if f.tour[def.id].frame:IsShown() then
          assert.is_nil(shown, "two pages show at once")
          shown = def.id
        end
      end
      return shown
    end

    it("has the pages its choice calls for, in the list's order", function()
      confirm("ja")
      assert.are.same({ "start", "cards", "status", "freeze", "chat", "more" }, ids())
      confirm("en")
      assert.are.same({ "start", "cards", "status", "chat", "more" }, ids())
      confirm("play")
      assert.are.same({ "start", "chat", "more" }, ids())
    end)

    it("goes forward with Next and back with Back, one page showing, with its number and the count", function()
      local f = confirm("ja")
      assert.are.equal("start", shownPage(f))
      assert.are.equal("1 / 6", f.count:GetText())
      assert.is_truthy(f.next.caption:GetText():find("次へ", 1, true) and f.next.caption:GetText():find("Next", 1, true))
      f.next.scripts.OnClick(f.next)
      assert.are.equal("cards", shownPage(f))
      assert.are.equal("2 / 6", f.count:GetText())
      f.next.scripts.OnClick(f.next)
      assert.are.equal("status", shownPage(f))
      f.back.scripts.OnClick(f.back)
      assert.are.equal("cards", shownPage(f))
      f.back.scripts.OnClick(f.back)
      f.back.scripts.OnClick(f.back) -- from the first tour page: the question
      assert.is_true(f.pickPage:IsShown())
      assert.is_nil(shownPage(f))
      assert.is_false(f.foot:IsShown())
      assert.is_true(f:IsShown())
    end)

    it("heads every page and words every point in both languages, with the keys named as set", function()
      local f = confirm("ja")
      WFJ.Settings.set("words.saveClick", "ctrl")
      IW.refill()
      for _, def in ipairs(IW.PAGES) do
        local t = f.tour[def.id]
        assert.is_truthy(t.head.ja:GetText() ~= "" and t.head.en:GetText() ~= "", def.id)
        assert.are_not.equal(t.head.ja:GetText(), t.head.en:GetText())
        for i, key in ipairs(def.points) do
          local r = t.points[i]
          assert.is_truthy(r.ja:GetText() ~= "" and r.en:GetText() ~= "", def.id .. " " .. key)
          assert.is_nil(r.ja:GetText():find("\226\128\148", 1, true), key) -- no em dash
        end
      end
      assert.is_truthy(f.tour.cards.words.en:GetText():find("Ctrl+click", 1, true))
      assert.is_truthy(f.tour.status["status.import"].en:GetText():find("/wfj known", 1, true))
      assert.is_truthy(f.tour.chat["chat.copy"].en:GetText():find("translator", 1, true))
      -- the save click off: the point that names it is left out, the rest of its page stays
      WFJ.Settings.set("words.saveClick", "off")
      IW.refill()
      assert.is_false(f.tour.cards.words.ja:IsShown())
      assert.is_true(f.tour.cards.readings.ja:IsShown())
    end)

    it("leaves the chat word card point out for playing only", function()
      local f = confirm("play")
      assert.is_false(f.tour.chat["chat.cards"].ja:IsShown())
      assert.is_true(f.tour.chat["chat.copy"].ja:IsShown())
      assert.is_true(f.tour.chat["chat.phrases"].ja:IsShown())
    end)

    it("shows each page's picture from the tour's own files", function()
      local f = confirm("ja")
      for _, def in ipairs(IW.PAGES) do
        assert.are.equal("Interface\\AddOns\\WoWForeverJapanese\\Media\\Tour\\" .. def.picture,
          f.tour[def.id].picture.texture)
        assert.is_table(f.tour[def.id].picture.point, def.id) -- placed by the layout
      end
    end)

    it("keeps one height over all of its pages", function()
      local f = confirm("ja")
      local heights = {}
      local set = f.SetHeight
      function f:SetHeight(h)
        heights[#heights + 1] = h
        return set(self, h)
      end
      for _ = 2, #IW.pages() do f.next.scripts.OnClick(f.next) end
      assert.is_true(#heights >= #IW.pages() - 1)
      for _, h in ipairs(heights) do assert.are.equal(heights[1], h) end
    end)

    it("puts the heading, the picture and the first point at the same height on every page", function()
      local f = confirm("ja")
      local function at(def)
        local t = f.tour[def.id]
        local first
        for _, r in ipairs(t.points) do
          if not r.off then first = r break end
        end
        return { t.head.ja.point[5], t.picture.point[5], first.ja.point[5] }
      end
      local want = at(IW.PAGES[1])
      for _, def in ipairs(IW.pages()) do
        f.next.scripts.OnClick(f.next)
        assert.are.same(want, at(def), def.id) -- whatever the page holds: two points or three, a voice section
      end
      -- and the heading sits where the question's does, so it does not move on Confirm either
      assert.are.equal(f.ask.ja.point[5], want[1])
    end)

    it("opened again, starts on the question", function()
      local f = confirm("ja")
      f.next.scripts.OnClick(f.next)
      IW.close()
      IW.open()
      assert.is_true(f.pickPage:IsShown())
      f.confirm.scripts.OnClick(f.confirm)
      assert.are.equal("1 / 6", f.count:GetText())
    end)
  end)

  it("the Start button, labelled in both languages, closes it, and Esc closes it", function()
    local f = IW.open()
    f.confirm.scripts.OnClick(f.confirm)
    for _ = 2, #IW.pages() do f.next.scripts.OnClick(f.next) end -- to the last page, where Next is Start
    local caption = f.next.caption:GetText()
    assert.is_truthy(caption:find("始める", 1, true))
    assert.is_truthy(caption:find("Start", 1, true))
    Stub.keys.alt = true
    WFJ.Modifier.refresh()
    assert.are.equal(caption, f.next.caption:GetText())
    Stub.keys.alt = false
    WFJ.Modifier.refresh()
    f.next.scripts.OnClick(f.next, "LeftButton")
    assert.is_false(f:IsShown())
    local special = false
    for _, name in ipairs(_G.UISpecialFrames) do if name == "WFJIntro" then special = true end end
    assert.is_true(special)
  end)

end)

describe("UI/OptionsText, the intro window's copy", function()
  local T
  setup(function() T = H.loadChunks({ "UI/OptionsText.lua" }).OptionsText.T end)

  it("every line is the addon's own copy in both languages, with no em dash", function()
    for _, k in ipairs({ "intro.lead", "intro.hold", "intro.readings", "intro.words", "intro.minimap",
        "intro.freeze", "intro.freeze.unset",
        "intro.voiceTitle", "intro.voice", "intro.close", "intro.names.ask", "intro.names.english",
        "intro.names.japanese" }) do
      assert.is_string(T[k].en)
      assert.is_string(T[k].ja)
      assert.is_truthy(T[k].ja:find("[\227-\233]"))
      assert.is_falsy(T[k].en:find("\226\128\148", 1, true))
      assert.is_falsy(T[k].ja:find("\226\128\148", 1, true))
    end
  end)
end)
