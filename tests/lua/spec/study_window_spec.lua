-- UI/StudyWindow: the tab, the card's front and back, the mark, the grades, collapse / close / reopen, the saved
-- spot, combat, the ticker.
local H = require("tests.lua.spec.helpers")
local Stub = require("tests.lua.spec.wow_stub")

local FILES = { "Core/Const.lua", "Core/Compat.lua", "Core/Data.lua", "Core/Readings.lua", "Core/Glosses.lua",
  "Core/State.lua", "Core/Settings.lua", "Core/Modifier.lua", "Core/Words.lua", "Core/Fsrs.lua", "Core/Study.lua",
  "Core/Hash.lua", "Core/Voice.lua", "Core/Placeholders.lua", "UI/Font.lua", "UI/OptionsText.lua",
  "UI/OptionsWidgets.lua", "UI/WordSave.lua", "UI/VoicePanelText.lua", "UI/StudyVoice.lua", "UI/StudyWindow.lua" }

local JA = "少しの生き物たちを狩り、数を減らしてほしい。"
local PACKED = "少し=すこし 生き物=いきもの=7 狩り=かり=8 数=かず"
local DAY = 86400
local NOW = 1790000000 -- a fixed moment; TODAY is its UTC date
local TODAY = "2026-09-21"

-- Unknown frame methods are harmless no-ops (SetMovable, StartMoving, SetBackdrop …); the ones the specs read
-- are real.
local NOOP = function() end
local function relax(t)
  return setmetatable(t, { __index = function(_, k)
    if type(k) == "string" and k:match("^%u") then return NOOP end
  end })
end
local function extendFrames()
  local create = _G.CreateFrame
  _G.CreateFrame = function(kind, name, parent, template)
    local f = create(kind, name, parent, template)
    function f:SetShown(v) if v then self:Show() else self:Hide() end end
    function f:ClearAllPoints() self.point = nil end
    function f.GetPoint() return "BOTTOM", nil, "BOTTOM", 10, 20 end
    function f:SetFrameStrata(s) self.strata = s end
    function f:SetHeight(h) self.height = h end
    local createTexture = f.CreateTexture
    function f:CreateTexture(...) return relax(createTexture(self, ...)) end
    local createFontString = f.CreateFontString
    function f:CreateFontString(...)
      local fs = createFontString(self, ...)
      function fs.GetStringWidth(x) return #(x.text or "") * 6 end
      function fs.GetStringHeight(x) return x:GetHeight() end -- the stub's line model: text, font and width
      return relax(fs)
    end
    return relax(f)
  end
end

describe("the study window", function()
  local WFJ, SW, S, db, attached, timers, tickers, clock, sounds

  local function save(word, text, kind, id, surface)
    text = text or JA
    local first = text:find(word, 1, true)
    local _, e = WFJ.Words.add({ kind = kind or "quest.description", id = id or 456,
      surface = surface or "questframe.detail", text = text, first = first, last = first + #word - 1, word = word,
      reading = "いきもの", lemma = word, lemmaReading = "いきもの", meaning = "living thing", questTitle = "題" }, NOW)
    return e
  end
  local function runTimers()
    local due = timers
    timers = {}
    for _, t in ipairs(due) do t.fn() end
  end
  local function ja(key, ...) return select(2, WFJ.OptionsText.get(key, ...)) end

  before_each(function()
    Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
    extendFrames()
    _G.WFJStudyTab, _G.WFJStudyCard, _G.WFJStudyTip = nil, nil, nil -- the stub keeps named frames from an earlier test
    _G.UIParent = CreateFrame("Frame", "UIParent")
    clock = NOW
    _G.time = function() return clock end
    _G.date = function(p, t) return os.date("!" .. p, t or clock) end
    _G.InCombatLockdown = function() return false end
    _G.PlaySound = function(id) sounds[#sounds + 1] = id end
    timers, tickers, sounds = {}, {}, {}
    _G.C_Timer = {
      After = function(s, fn) timers[#timers + 1] = { s = s, fn = fn } end,
      NewTicker = function(s, fn)
        local t = { s = s, fn = fn }
        function t.Cancel() tickers.active = nil end
        tickers.active = t
        return t
      end,
    }
    attached = {}
    WFJ = H.loadChunks(FILES)
    WFJ.Compat.init(function(name) return _G[name] end)
    WFJ.Data.add("reading", { ["quest:456"] = { description = PACKED } })
    WFJ.Data.add("gloss", { [7] = "生き物\tいきもの\tliving thing", [8] = "狩る\tかる\tto hunt" })
    db = WFJ.Settings.load(nil, 1, {})
    WFJ.Words.load(nil)
    WFJ.Study.load(nil, WFJ.Words.entries())
    WFJ.ReadingView = {
      attach = function(r)
        local copy = {}
        for k, v in pairs(r) do copy[k] = v end
        attached[#attached + 1] = copy
        return true
      end,
      detach = function() end,
      -- one area per byte span, in the FontString's own coordinates (as UI/Readings' guarded call answers)
      spanAreas = function(_, _, first, last)
        return { { left = first, bottom = 0, width = last + 1 - first, height = 14 } }
      end,
      flash = function() end,
    }
    S, SW = WFJ.Settings, WFJ.StudyWindow
    SW.init(db)
  end)
  after_each(function()
    _G.time, _G.date, _G.InCombatLockdown, _G.C_Timer = nil, nil, nil, nil
  end)

  local function tab() return _G.WFJStudyTab or { IsShown = function() return false end } end
  local function card() return _G.WFJStudyCard end

  it("the tab shows how many words wait, and nothing when none do or the setting is off", function()
    assert.is_false(tab():IsShown())
    save("生き物") -- the list's change event refreshes the tab
    save("数")
    assert.is_true(tab():IsShown())
    assert.are.equal(ja("study.tab", 2), tab().text.text)
    S.set("study.tab", false)
    assert.is_false(tab():IsShown())
    S.set("study.tab", true)
    assert.is_true(tab():IsShown())
    WFJ.Study.answer("quest.description:456:生き物", WFJ.Study.GOOD, clock, TODAY)
    WFJ.Study.answer("quest.description:456:数", WFJ.Study.GOOD, clock, TODAY)
    SW.refresh()
    assert.is_false(tab():IsShown())
  end)

  it("a long word drops the title to the sentence's size on two lines; a short one keeps the big single line",
    function()
      save("生き物")
      save("持って帰らなくちゃいけなくなったんだけど", "それを持って帰らなくちゃいけなくなったんだけど、怖い。")
      SW.open()
      local f = card()
      assert.are.equal(20, select(2, f.word:GetFont()))
      SW.grade(WFJ.Study.GOOD)
      assert.are.equal("持って帰らなくちゃいけなくなったんだけど", f.word.text)
      assert.are.equal(14, select(2, f.word:GetFont()))
      assert.are.equal("BOTTOMLEFT", f.sentence.point[3]) -- the sentence hangs under the title
    end)

  it("the card keeps its height for a short card and grows for a tall stack of text", function()
    save("生き物")
    SW.open()
    local f = card()
    f.show.scripts.OnClick(f.show, "LeftButton")
    assert.are.equal(244, f.height)
    local long = "それをRazor Hillに持って帰らなくちゃいけなくなったんだけど、道中の獣どもが怖いのよ、本当に怖いのよ、" ..
      "おいらの代わりに持っていってくれない、助けて…"
    local e = save("持って帰らなくちゃいけなくなったんだけど", long)
    e.meaning = "now I have to take it back, but the beasts on the road frighten me, truly, so please help me " ..
      "and carry it for me, you are a hero and fear nothing, while I am only a peon with a load of food"
    SW.grade(WFJ.Study.GOOD)
    assert.are.equal(e.word, f.word.text)
    f.show.scripts.OnClick(f.show, "LeftButton")
    assert.is_true(f.height > 244)
  end)

  it("Show answer and each grade have a sound, the grades a blink (green Good, red Again); the speaker mutes all",
    function()
    save("生き物")
    save("数")
    SW.open()
    local f = card()
    assert.is_true(f.mute.on)
    f.show.scripts.OnClick(f.show, "LeftButton")
    assert.are.same({ 856 }, sounds)
    SW.grade(WFJ.Study.AGAIN)
    assert.are.same({ 856, 846 }, sounds)
    assert.is_true(f.glow:IsShown())
    assert.are.equal(0.9, f.glow.color[1]) -- red
    runTimers()
    assert.is_false(f.glow:IsShown())
    SW.grade(WFJ.Study.GOOD)
    assert.are.same({ 856, 846, 120 }, sounds)
    assert.is_true(f.glow:IsShown())
    assert.are.equal(0.8, f.glow.color[2]) -- green
    runTimers()
    assert.is_false(f.glow:IsShown())
    f.mute.scripts.OnClick(f.mute, "LeftButton") -- the setting flips, the card follows it
    assert.is_false(S.get("study.sound"))
    assert.is_false(f.mute.on)
    f.show.scripts.OnClick(f.show, "LeftButton")
    SW.grade(WFJ.Study.GOOD)
    SW.grade(WFJ.Study.AGAIN)
    assert.are.same({ 856, 846, 120 }, sounds)
  end)

  it("clicking the tab opens the card: the word, its sentence with the word marked, the other words hoverable",
    function()
      local e = save("生き物")
      tab().scripts.OnClick(tab())
      local f = card()
      assert.is_true(f:IsShown())
      assert.is_false(tab():IsShown())
      assert.are.equal("生き物", f.word.text)
      assert.are.equal(e.sentence, f.sentence.text)
      assert.is_true(f.show:IsShown())
      assert.is_false(f.again:IsShown())
      local r = attached[#attached]
      assert.are.equal("study", r.surface)
      assert.are.equal(f.sentence, r.fs)
      assert.are.equal(e.sentence, r.applied)
      assert.are.same({ kind = "quest.description", id = 456 }, r.meta)
      assert.are.same({ first = e.wf, last = e.wl }, r.exclude) -- a class / race word under test takes no card either
      local words = {}
      for i, sp in ipairs(r.spans) do words[i] = sp.word end
      assert.are.same({ "少し", "狩り", "数" }, words) -- never the tested word
      -- the tested word's mark: a gold tint over its span, measured now and again a frame later
      local m = f.marks[1]
      assert.is_true(m.shown)
      assert.are.equal(e.wf, m.point[4])
      assert.are.equal(e.wl + 1 - e.wf, m.size[1])
      assert.are.equal(0, timers[1].s)
      runTimers()
      assert.is_true(f.marks[1].shown)
      assert.is_nil(f.marks[2])
    end)

  it("a sentence with no other listed word takes no cover but still gets its mark", function()
    local e = save("単語", "単語。", "gossip", "g9")
    SW.open()
    local f = card()
    assert.are.same({}, attached)
    assert.is_true(f.marks[1].shown)
    assert.are.equal(e.wf, f.marks[1].point[4])
  end)

  it("Show answer reveals the reading, the dictionary form and the meaning, then Again and Good", function()
    local e = save("生き物たち")
    e.lemma, e.lemmaReading = "生き物", "いきもの"
    SW.open()
    local f = card()
    f.show.scripts.OnClick(f.show, "LeftButton")
    assert.is_false(f.show:IsShown())
    assert.is_true(f.again:IsShown())
    assert.is_true(f.good:IsShown())
    local text = f.answer.en.text
    assert.is_truthy(text:find("いきもの", 1, true))
    assert.is_truthy(text:find(ja("study.lemma", "生き物"), 1, true))
    assert.is_nil(text:find("living thing", 1, true))
    assert.are.equal("living thing", f.meaning.text) -- the English on its own line under the Japanese
    assert.is_true(f.meaning:IsShown())
    assert.are.equal(1, #attached) -- the sentence's readings stay attached on the back
    assert.is_true(f.marks[1].shown)
  end)

  it("an English word shows its English sentence, then how it is said, its Japanese word and Japanese sentence",
  function()
    local text = "Hunt a few creatures. Rest."
    local first = text:find("creatures", 1, true)
    WFJ.Words.add({ kind = "quest.description", id = 456, surface = "questframe.detail", text = text, first = first,
      last = first + 8, word = "creatures", reading = "ˈkriːtʃərz", meaning = "生き物（いきもの）", questTitle = "題",
      english = { jaSentence = "生き物を狩れ。" } }, NOW)
    SW.open()
    local f = card()
    assert.are.equal("creatures", f.word.text)
    assert.are.equal("Hunt a few creatures.", f.sentence.text)
    assert.is_false(f.meaning:IsShown())
    SW.showAnswer()
    assert.are.equal("/ˈkriːtʃərz/", f.answer.en.text)
    assert.are.equal("生き物（いきもの）\n生き物を狩れ。", f.meaning.text)
    assert.is_true(f.good:IsShown())
    SW.grade(WFJ.Study.GOOD)
    assert.are.equal(clock + 2 * DAY, WFJ.Study.card("quest.description:456:en:creatures").due)
  end)

  it("Good schedules the word and shows the next; Again brings it back after ten minutes", function()
    save("生き物")
    save("数")
    SW.open()
    local f = card()
    assert.are.equal("生き物", f.word.text)
    SW.showAnswer()
    f.good.scripts.OnClick(f.good, "LeftButton")
    assert.are.equal(clock + 2 * DAY, WFJ.Study.card("quest.description:456:生き物").due)
    assert.are.equal("数", f.word.text)
    SW.showAnswer()
    f.again.scripts.OnClick(f.again, "LeftButton")
    assert.are.equal(clock + 600, WFJ.Study.card("quest.description:456:数").due)
    -- nothing due now: the done state says when the next word comes, and the mark is gone
    assert.is_true(f.message.en:IsShown())
    assert.is_false(f.sentence:IsShown())
    assert.is_false(f.marks[1].shown)
    assert.is_truthy(f.message.en.text:find(ja("study.nextIn", 10), 1, true))
    clock = clock + 600
    SW.refresh()
    assert.are.equal("数", f.word.text)
    assert.is_true(f.show:IsShown())
  end)

  it("the done state says tomorrow when today's new words are used up, and to save words when there are none",
    function()
      SW.open()
      local f = card()
      assert.is_truthy(f.message.en.text:find(ja("study.empty"), 1, true))
      for _, w in ipairs({ "少し", "生き物", "狩り", "数", "減らして", "ほしい" }) do save(w) end
      S.set("study.newPerDay", "5")
      for _ = 1, 5 do SW.showAnswer(); SW.grade(WFJ.Study.GOOD) end
      assert.is_truthy(f.message.en.text:find(ja("study.tomorrow"), 1, true))
      assert.is_false(tab():IsShown())
      -- the cap raised: the sixth word is asked; then every word waits two days, named by the day
      S.set("study.newPerDay", "50")
      assert.are.equal("ほしい", f.word.text)
      SW.showAnswer(); SW.grade(WFJ.Study.GOOD)
      assert.is_truthy(f.message.en.text:find(ja("study.nextOn", os.date("!%Y-%m-%d", clock + 2 * DAY)), 1, true))
    end)

  it("a word coming back later today, more than an hour away, is named by its time", function()
    save("生き物")
    SW.open()
    local f = card()
    SW.showAnswer(); SW.grade(WFJ.Study.AGAIN)
    clock = clock + 600
    SW.refresh()
    SW.showAnswer(); SW.grade(WFJ.Study.GOOD) -- a relearned word waits one whole day
    local due = WFJ.Study.card("quest.description:456:生き物").due
    assert.are.equal(clock + DAY, due)
    clock = due - 5600
    SW.refresh()
    assert.is_truthy(f.message.en.text:find(ja("study.nextAt", os.date("!%H:%M", due)), 1, true))
  end)

  it("collapse goes back to the tab; either close hides both for the session; open and toggle bring the card back",
    function()
      save("生き物")
      SW.open()
      local f = card()
      f.collapse.scripts.OnClick(f.collapse, "LeftButton")
      assert.is_false(f:IsShown())
      assert.is_true(tab():IsShown())
      tab().close.scripts.OnClick(tab().close)
      assert.is_false(f:IsShown())
      assert.is_false(tab():IsShown())
      SW.refresh()
      assert.is_false(tab():IsShown()) -- closed stays closed this session
      S.set("study.tab", false)
      SW.open()
      assert.is_true(f:IsShown()) -- the setting never blocks an explicit open
      f.close.scripts.OnClick(f.close)
      assert.is_false(f:IsShown())
      _G.WFJ_StudyToggle()
      assert.is_true(f:IsShown())
      _G.WFJ_StudyToggle()
      assert.is_false(f:IsShown())
      SW.close()
      SW.toggle()
      assert.is_true(f:IsShown())
    end)

  it("a flight opens the card when words wait, collapsed, closed or never opened", function()
    save("生き物")
    assert.is_nil(card())
    SW.flightStarted()
    local f = card()
    assert.is_true(f:IsShown())
    SW.collapse()
    SW.flightStarted()
    assert.is_true(f:IsShown())
    SW.close()
    assert.is_false(f:IsShown())
    SW.flightStarted()
    assert.is_true(f:IsShown()) -- closed for the session does not keep a flight from opening it
  end)

  it("a flight leaves an open card and the answer it shows as they are", function()
    save("生き物")
    save("数")
    SW.open()
    local f = card()
    local word = f.word.text
    SW.showAnswer()
    SW.flightStarted()
    assert.are.equal(word, f.word.text)
    assert.is_true(f.good:IsShown()) -- still on the back
  end)

  it("a flight opens nothing with the setting off or nothing waiting", function()
    SW.flightStarted()
    assert.is_nil(card()) -- an empty list: no card is even built
    save("生き物")
    S.set("study.flight", false)
    SW.flightStarted()
    assert.is_nil(card())
    S.set("study.flight", true)
    SW.open()
    SW.showAnswer(); SW.grade(WFJ.Study.GOOD)
    SW.collapse()
    SW.flightStarted()
    assert.is_false(card():IsShown()) -- the one word was graded: nothing waits
  end)

  it("a loss of control opens the card once the client says the player is on a taxi, a moment later", function()
    save("生き物")
    local onTaxi = false
    _G.UnitOnTaxi = function(unit) return unit == "player" and onTaxi end
    SW.controlLost() -- the client says no taxi at the event itself
    assert.is_nil(card())
    onTaxi = true
    runTimers()
    assert.is_true(card():IsShown())
    _G.UnitOnTaxi = nil
  end)

  it("a loss of control that never becomes a taxi (a stun, a fear) opens nothing and stops asking", function()
    save("生き物")
    _G.UnitOnTaxi = function() return false end
    SW.controlLost()
    for _ = 1, 10 do runTimers() end
    assert.is_nil(card())
    assert.are.same({}, timers) -- gave up after its last try
    _G.UnitOnTaxi = nil
  end)

  it("a flight opens the card at the saved spot, or the right edge", function()
    save("生き物")
    db.study = { point = { "BOTTOM", "BOTTOM", 10, 20 } } -- a spot the player dragged it to earlier
    SW.flightStarted()
    assert.are.equal("BOTTOM", card().point[1])
    SW.resetPosition(function() end)
    SW.close()
    SW.flightStarted()
    assert.are.equal("RIGHT", card().point[1])
  end)

  it("the card and the tab share the spot they were dragged to; /wfj study reset puts them back", function()
    save("生き物")
    SW.open()
    local f = card()
    assert.are.equal("RIGHT", f.point[1])
    f.scripts.OnDragStop(f)
    assert.are.same({ "BOTTOM", "BOTTOM", 10, 20 }, db.study.point)
    assert.are.equal("BOTTOM", tab().point[1]) -- the tab followed at once
    SW.collapse()
    assert.are.equal("BOTTOM", tab().point[1])
    local said = {}
    SW.resetPosition(function(line) said[#said + 1] = line end)
    assert.is_nil(db.study.point)
    assert.are.equal("RIGHT", tab().point[1])
    assert.are.equal("RIGHT", f.point[1])
    assert.are.equal(1, #said)
  end)

  it("combat hides the tab and the card and brings back what was showing, unless the setting is off", function()
    save("生き物")
    SW.open()
    local f = card()
    SW.setCombat(true)
    assert.is_false(f:IsShown())
    assert.is_false(tab():IsShown())
    SW.setCombat(false)
    assert.is_true(f:IsShown())
    SW.collapse()
    SW.setCombat(true)
    assert.is_false(tab():IsShown())
    SW.setCombat(false)
    assert.is_true(tab():IsShown())
    S.set("study.combatHide", false)
    SW.setCombat(true)
    assert.is_true(tab():IsShown())
    SW.setCombat(false)
    -- toggling while hidden in combat still collapses the open card rather than re-opening it
    S.set("study.combatHide", true)
    SW.open()
    SW.setCombat(true)
    SW.toggle()
    SW.setCombat(false)
    assert.is_false(f:IsShown())
    assert.is_true(tab():IsShown())
  end)

  it("a study table saved by a newer version asks nothing, so there is nothing to grade and no chat line", function()
    save("生き物")
    WFJ.Study.load({ schema = 99, cards = {} }, WFJ.Words.entries())
    SW.open()
    local f = card()
    assert.is_truthy(f.message.en:IsShown()) -- nothing is asked from a table it may not write
    assert.is_nil(SW.grade(WFJ.Study.GOOD))
    assert.are.same({}, Stub.prints)
  end)

  it("a card opened while hidden in combat gets its cover and its mark when it shows again", function()
    local e = save("生き物")
    SW.setCombat(true)
    SW.open()
    local f = card()
    assert.is_false(f:IsShown())
    attached = {} -- whatever a hidden attach did does not count: the client refuses a cover in combat
    SW.setCombat(false)
    assert.is_true(f:IsShown())
    assert.are.equal(1, #attached)
    assert.are.equal(e.sentence, attached[1].applied)
    assert.is_true(f.marks[1].shown)
  end)

  it("a grade tells the settings page (State \"study\"), and a junk saved spot falls back to the edge", function()
    save("生き物")
    local fired = 0
    WFJ.State.on("study", function() fired = fired + 1 end)
    SW.open()
    SW.showAnswer(); SW.grade(WFJ.Study.GOOD)
    assert.are.equal(1, fired)
    db.study.point = { "BOTTOM", 7, "x", "y" }
    SW.resetPosition(function() end) -- clears it; then a junk spot written by hand
    db.study.point = { 1, 2, 3, 4 }
    SW.collapse(); SW.open()
    assert.are.equal("RIGHT", card().point[1])
  end)

  it("the language flip only re-labels what is on screen", function()
    save("生き物")
    local calls = 0
    local real = WFJ.Study.scan
    WFJ.Study.scan = function(...) calls = calls + 1; return real(...) end
    WFJ.State.fire("modifier", true)
    WFJ.State.fire("modifier", false)
    assert.are.equal(0, calls)
    assert.is_true(tab():IsShown())
    WFJ.Study.scan = real
  end)

  it("runs a ticker only while the tab or the card is on screen", function()
    assert.is_nil(tickers.active) -- no words: nothing shown, nothing ticking
    save("生き物")
    assert.is_truthy(tickers.active)
    assert.are.equal(SW.TICK, tickers.active.s)
    tickers.active.fn()
    assert.is_true(tab():IsShown())
    SW.close()
    assert.is_nil(tickers.active)
    SW.open()
    assert.is_truthy(tickers.active)
    SW.setCombat(true)
    assert.is_nil(tickers.active)
  end)

  it("a word removed from the list leaves the card", function()
    save("生き物")
    save("数")
    SW.open()
    local f = card()
    assert.are.equal("生き物", f.word.text)
    WFJ.Words.removeLast() -- 数
    WFJ.Words.removeLast() -- 生き物: the list's change event moves the card on
    assert.is_true(f.message.en:IsShown())
    assert.is_nil(WFJ.Study.card("quest.description:456:生き物"))
  end)

  describe("the sentence's voice", function()
    local played, stopped
    local FOLDER = "WoWForeverJapanese_VoiceLevels1to10"
    local function pack(madeFrom)
      WFJ.Voice.register({ format = 3, folder = FOLDER, lines = {
        ["456-description"] = { false, WFJ.Hash.key(madeFrom or JA), s = { { "456-description-1.mp3", 2.0 } } } } })
    end
    local function show(f) f.show.scripts.OnClick(f.show, "LeftButton") end
    local function click(f) f.voice.scripts.OnClick(f.voice, "LeftButton") end

    before_each(function()
      played, stopped = {}, {}
      _G.PlaySoundFile = function(path) played[#played + 1] = path; return true, #played end
      _G.StopSound = function(h) stopped[#stopped + 1] = h end
      WFJ.Voice.init({ hash = WFJ.Hash.key, lookup = function(kind, id)
        if kind == "quest.description" and id == 456 then return { ja = JA } end
      end })
      WFJ.VoicePlayer = { playing = function() return nil end, stop = function() end }
    end)
    after_each(function() _G.PlaySoundFile, _G.StopSound = nil, nil end)

    it("the play button is on the back only, with a pack and the voice on, greyed with why when it cannot play",
      function()
        save("生き物")
        S.set("voice.study", false)
        SW.open()
        local f = card()
        show(f)
        assert.is_false(f.voice:IsShown()) -- no pack
        pack()
        SW.close()
        SW.open()
        assert.are.equal("生き物", f.word.text)
        assert.is_false(f.voice:IsShown()) -- the front
        show(f)
        assert.is_true(f.voice:IsShown())
        assert.is_true(f.voice:IsEnabled())
        S.set("voice.enabled", false) -- a study tool: neither the voice switch nor translation hides it
        assert.is_true(f.voice:IsShown())
        WFJ.State.setEnabled(false)
        assert.is_true(f.voice:IsShown())
        S.set("voice.enabled", true)
        WFJ.State.setEnabled(true)
        pack("古い訳。") -- the pack's audio was made from other Japanese
        WFJ.State.fire("voice")
        assert.is_true(f.voice:IsShown())
        assert.is_false(f.voice:IsEnabled())
        assert.are.equal("stale", f.voice.why)
        click(f)
        assert.are.equal(0, #played)
        save("閉じる", "閉じる", "ui", 7, "options")
        SW.grade(WFJ.Study.GOOD) -- the window label's word comes next
        assert.are.equal("閉じる", f.word.text)
        show(f)
        assert.is_false(f.voice:IsShown()) -- never voiced
      end)

    it("Show answer plays the sentence; the button plays it again and stops it; the setting keeps it to the button",
      function()
        pack()
        save("生き物")
        save("数")
        SW.open()
        local f = card()
        show(f)
        assert.are.same({ "Interface\\AddOns\\" .. FOLDER .. "\\Sound\\456-description-1.mp3" }, played)
        assert.is_true(f.voice.isPlaying)
        click(f)
        assert.are.same({ 1 }, stopped)
        assert.is_false(f.voice.isPlaying)
        click(f)
        assert.are.equal(2, #played)
        S.set("voice.study", false)
        SW.grade(WFJ.Study.GOOD)
        show(f)
        assert.are.equal(2, #played)
        click(f)
        assert.are.equal(3, #played)
      end)

    it("the sentence stops on a grade, Collapse, Close and the combat hide", function()
      pack()
      save("生き物")
      save("数")
      SW.open()
      local f = card()
      show(f)
      SW.grade(WFJ.Study.AGAIN)
      assert.are.same({ 1 }, stopped)
      show(f)
      SW.collapse()
      assert.are.same({ 1, 2 }, stopped)
      SW.open()
      show(f)
      SW.close()
      assert.are.same({ 1, 2, 3 }, stopped)
      assert.is_false(f.voice.isPlaying) -- the icon followed, with no card on screen
      SW.open()
      show(f)
      SW.setCombat(true)
      assert.are.same({ 1, 2, 3, 4 }, stopped)
    end)

    it("the autoplay setting is hidden without a voice pack", function()
      assert.is_true(S.definition("voice.study").hidden())
      pack()
      assert.is_false(S.definition("voice.study").hidden())
      assert.is_true(S.get("voice.study"))
    end)
  end)
end)
