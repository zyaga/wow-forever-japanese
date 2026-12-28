-- UI/WordsWindow: the word list as copyable text, the Copy button, the images box, Remove last and Clear all.
local H = require("tests.lua.spec.helpers")
local Stub = require("tests.lua.spec.wow_stub")
local F = require("tests.lua.spec.stub_fixwindow")

local FILES = { "Core/Const.lua", "Core/Compat.lua", "Core/State.lua", "Core/Settings.lua", "Core/Modifier.lua",
  "Core/Words.lua", "Core/Fsrs.lua", "Core/Study.lua", "Core/Hash.lua", "Core/Voice.lua", "Core/Placeholders.lua",
  "UI/Font.lua", "UI/OptionsText.lua", "UI/OptionsWidgets.lua", "UI/VoicePanelText.lua", "UI/StudyVoice.lua",
  "UI/WordsWindow.lua" }

local function add(W, word, shot)
  local text = word .. "がある。"
  local _, e = W.add({ kind = "quest.description", id = 456, surface = "questframe.detail", text = text, first = 1,
    last = #word, word = word, reading = "よみ", lemma = word, lemmaReading = "よみ", meaning = "a meaning",
    questTitle = "題" }, 1790000000)
  if shot then W.setShot(e, shot) end
  return e
end

describe("the word list window", function()
  local WFJ, WW, copied

  before_each(function()
    Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
    F.install()
    copied = {}
    _G.CopyToClipboard = function(text, removeMarkup)
      copied[#copied + 1] = { text = text, removeMarkup = removeMarkup }
      return #text
    end
    _G.date = function(p, t) return os.date("!" .. p, t) end
    WFJ = H.loadChunks(FILES)
    WFJ.Compat.init(function(name) return _G[name] end)
    WFJ.Settings.load(nil, 1, {})
    WFJ.Words.load(nil)
    WFJ.Study.load(nil, {})
    WW = WFJ.WordsWindow
  end)
  after_each(function()
    F.clear()
    _G.CopyToClipboard, _G.date = nil, nil
  end)

  local function ja(key, ...) return select(2, WFJ.OptionsText.get(key, ...)) end
  local function jaClick(key) return select(2, WFJ.OptionsText.withSaveClick(key)) end
  local function shown(w) return (w.frame or w):IsShown() end

  it("opens with the whole list as the export text, selected, and the copy instructions", function()
    add(WFJ.Words, "生き物")
    add(WFJ.Words, "数")
    local f = WW.open()
    assert.is_true(f:IsShown())
    assert.are.equal(ja("words.title"), f.title:GetText())
    assert.are.equal(ja("words.summary", 2), f.summary.en:GetText())
    assert.is_truthy(jaClick("words.empty"):find("Ctrl+click", 1, true))
    assert.are.equal(WFJ.Words.export({}, _G.date), f.text.value)
    assert.is_true(f.text.box.focused)
    assert.are.equal(ja("words.copyHint"), f.copyHint.en:GetText())
    for _, name in ipairs(_G.UISpecialFrames) do if name == "WFJWordsWindow" then return end end
    error("the window does not close on Esc")
  end)

  it("has no Copy button and never calls CopyToClipboard (the client blocks it for addons)", function()
    add(WFJ.Words, "生き物")
    local f = WW.open()
    assert.is_nil(f.copy)
    f.removeLast.scripts.OnClick(f.removeLast, "LeftButton")
    assert.are.same({}, copied)
  end)

  it("Include images adds the image column and shows where the screenshots are and where Anki wants them", function()
    add(WFJ.Words, "生き物", "WoWScrnShot_092126_165320.jpg")
    local f = WW.open()
    assert.is_false(shown(f.shotsPath))
    assert.is_false(shown(f.ankiMac))
    f.images:SetChecked(true)
    f.images.scripts.OnClick(f.images)
    assert.are.equal(WFJ.Words.export({ images = true }, _G.date), f.text.value)
    assert.is_truthy(f.text.value:find('<img src="WoWScrnShot_092126_165320.jpg">', 1, true))
    assert.is_true(shown(f.shotsPath))
    assert.are.equal(588, f.size[2]) -- taller, so the two folder paths and the add-on line fit inside the frame
    f.images:SetChecked(false)
    f.images.scripts.OnClick(f.images)
    assert.are.equal(520, f.size[2])
    assert.is_truthy(f.shotsPath:GetText():find("Screenshots", 1, true))
    assert.is_truthy(f.ankiMac:GetText():find("collection.media", 1, true))
    assert.is_truthy(f.ankiWin:GetText():find("collection.media", 1, true))
  end)

  it("Include audio shows only with a voice pack; ticked, the export names each sentence's files and the window "
    .. "gives the lines that copy them into Anki, for this system", function()
    local FOLDER = "WoWForeverJapanese_VoiceLevels1to10"
    local text = "生き物がある。"
    WFJ.Voice.init({ hash = WFJ.Hash.key, lookup = function(kind, id)
      if kind == "quest.description" and id == 456 then return { ja = text } end
    end })
    add(WFJ.Words, "生き物")
    add(WFJ.Words, "数") -- its sentence is not in the line: no audio
    local f = WW.open()
    assert.is_false(shown(f.audio))
    WFJ.Voice.register({ format = 3, folder = FOLDER, lines = {
      ["456-description"] = { false, WFJ.Hash.key(text), s = { { "456-description-1.mp3", 2.0 } } } } })
    f = WW.open()
    assert.is_true(shown(f.audio))
    assert.is_false(shown(f.audioLines))
    local height = f.size[2]
    _G.IsMacClient = function() return true end
    f.audio:SetChecked(true)
    f.audio.scripts.OnClick(f.audio)
    local found = WFJ.StudyVoice.findAll(WFJ.Words.entries())
    assert.are.equal(WFJ.Words.export({ audio = function(e) return WFJ.StudyVoice.cell(found[e]) end }, _G.date),
      f.text.value)
    assert.is_truthy(f.text.value:find("\t[sound:456-description-1.mp3]\n", 1, true))
    assert.is_true(shown(f.audioLines))
    assert.are.equal(table.concat(WFJ.StudyVoice.fileList(WFJ.Words.entries(), found), "\n"), f.audioLines.value)
    assert.are.equal(FOLDER .. "/Sound/456-description-1.mp3", f.audioLines.value)
    assert.are.equal(ja("words.audioHint", 1), f.audioHint.en:GetText())
    assert.are.equal(WW.ANKI_MAC, f.ankiFolder.value) -- the Anki folder for the player's own system
    assert.is_true(f.size[2] > height) -- taller, so the file list fits inside the frame
    _G.IsMacClient = function() return false end
    f.audio.scripts.OnClick(f.audio)
    assert.are.equal(WW.ANKI_WIN, f.ankiFolder.value)
    f.audio:SetChecked(false)
    f.audio.scripts.OnClick(f.audio)
    assert.are.equal(WFJ.Words.export({}, _G.date), f.text.value)
    assert.is_false(shown(f.audioLines))
    _G.IsMacClient = nil
  end)

  it("names the Anki add-on, with its address to copy, under whatever rows show above it", function()
    add(WFJ.Words, "生き物")
    local f = WW.open()
    assert.are.equal(WW.ADDON_URL, f.addonBox:GetText())
    assert.is_truthy(WW.ADDON_URL:find("^https://foreverjapanese%.com/"))
    assert.are.equal(ja("words.addon"), f.addon.en:GetText())
    local en = WFJ.OptionsText.T["words.addon"].en
    assert.is_truthy(en:find("Anki add-on", 1, true))
    assert.is_truthy(en:find("/reload", 1, true))
    -- under the Include images box, which is the last row of the plain window
    local plain = f.addon.en.point[3]
    assert.is_true(plain < -346 - 28)
    assert.are.equal(520, f.size[2])
    -- and under the folder paths once they show
    f.images:SetChecked(true)
    f.images.scripts.OnClick(f.images)
    assert.is_true(f.addon.en.point[3] < -460 - 20)
    assert.is_true(f.addon.en.point[3] < plain)
    assert.is_true(-f.addonBox.point[3] + 20 < f.size[2] - 32) -- inside the frame
  end)

  it("Include audio says so when no saved word has a recording", function()
    WFJ.Voice.init({ hash = WFJ.Hash.key, lookup = function() return nil end })
    WFJ.Voice.register({ format = 3, folder = "WoWForeverJapanese_VoiceOther", lines = {} })
    add(WFJ.Words, "生き物")
    local f = WW.open()
    f.audio:SetChecked(true)
    f.audio.scripts.OnClick(f.audio)
    assert.are.equal(ja("words.audioNone"), f.audioLines.value)
  end)

  it("Remove last removes the newest word; Clear all needs a second click", function()
    add(WFJ.Words, "生き物")
    add(WFJ.Words, "数")
    local f = WW.open()
    f.removeLast.scripts.OnClick(f.removeLast, "LeftButton")
    assert.are.equal(1, WFJ.Words.count())
    assert.are.equal(ja("words.removed", "数"), f.message.en:GetText())
    assert.are.equal(ja("words.summary", 1), f.summary.en:GetText())
    f.clear.scripts.OnClick(f.clear, "LeftButton")
    assert.are.equal(1, WFJ.Words.count())
    assert.are.equal(ja("words.clearArm"), f.clear.caption:GetText())
    f.clear.scripts.OnClick(f.clear, "LeftButton")
    assert.are.equal(0, WFJ.Words.count())
    assert.are.equal(ja("words.cleared", 1), f.message.en:GetText())
    assert.are.equal(jaClick("words.empty"), f.summary.en:GetText())
  end)

  it("Remove last and Clear all drop the removed words' study cards too", function()
    local a = add(WFJ.Words, "生き物")
    local b = add(WFJ.Words, "数")
    WFJ.Study.load(nil, WFJ.Words.entries())
    WFJ.Study.answer(a.key, WFJ.Study.GOOD, 1790000000, "2026-09-21")
    WFJ.Study.answer(b.key, WFJ.Study.GOOD, 1790000000, "2026-09-21")
    local f = WW.open()
    f.removeLast.scripts.OnClick(f.removeLast, "LeftButton")
    assert.is_nil(WFJ.Study.card(b.key))
    assert.is_truthy(WFJ.Study.card(a.key))
    f.clear.scripts.OnClick(f.clear, "LeftButton")
    f.clear.scripts.OnClick(f.clear, "LeftButton")
    assert.is_nil(WFJ.Study.card(a.key))
  end)

  it("Clear all disarms after 5 seconds", function()
    add(WFJ.Words, "生き物")
    local f = WW.open()
    local now = 0
    _G.GetTime = function() return now end
    f.clear.scripts.OnClick(f.clear, "LeftButton")
    now = 6
    f.clear.scripts.OnClick(f.clear, "LeftButton")
    assert.are.equal(1, WFJ.Words.count())
  end)

  it("with no words it says how to save one", function()
    local f = WW.open()
    assert.are.equal(jaClick("words.empty"), f.summary.en:GetText())
  end)

  it("a list from a newer version can be copied but not changed", function()
    WFJ.Words.load({ schema = 99, entries = { { key = "k", word = "w" } } })
    local f = WW.open()
    f.removeLast.scripts.OnClick(f.removeLast, "LeftButton")
    assert.are.equal(ja("words.refused"), f.message.en:GetText())
    f.clear.scripts.OnClick(f.clear, "LeftButton")
    f.clear.scripts.OnClick(f.clear, "LeftButton")
    assert.are.equal(1, #WFJ.Words.entries())
  end)
end)

describe("the lines that name the save click", function()
  it("follow the setting: Shift+click, or the off wording", function()
    Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
    F.install()
    _G.IsMacClient = function() return false end
    local WFJ = H.loadChunks(FILES)
    WFJ.Compat.init(function(name) return _G[name] end)
    WFJ.Settings.load(nil, 1, {})
    WFJ.Words.load(nil)
    local T = WFJ.OptionsText
    WFJ.Settings.set("words.saveClick", "shift")
    local en, ja = T.withSaveClick("intro.words")
    assert.is_truthy(en:find("Shift+click", 1, true)); assert.is_truthy(ja:find("Shift+click", 1, true))
    local f = WFJ.WordsWindow.open()
    assert.is_truthy(f.summary.en:GetText():find("Shift+click", 1, true))
    WFJ.Settings.set("words.saveClick", "off")
    en, ja = T.withSaveClick("about.readings")
    assert.are.same({ T.T["about.readings.off"].en, T.T["about.readings.off"].ja }, { en, ja })
    -- a sentence of its own, never "save it with <a sentence>"
    en, ja = T.withSaveClick("words.empty")
    assert.are.same({ T.T["words.empty.off"].en, T.T["words.empty.off"].ja }, { en, ja })
    for _, line in ipairs({ en, ja }) do
      assert.is_nil(line:find("%s", 1, true))
      assert.is_nil(line:find("Ctrl+click", 1, true))
    end
    _G.IsMacClient = nil
    F.clear()
  end)
end)
