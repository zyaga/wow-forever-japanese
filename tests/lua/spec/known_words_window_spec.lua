-- UI/KnownWordsWindow: the import, the export, the counts and scores, one language at a time.
local Env = require("tests.lua.spec.chat_env")
local Stub = require("tests.lua.spec.wow_stub")

describe("the known words window", function()
  local WFJ, Window, Status, frame

  before_each(function()
    WFJ = Env.setup()
    WFJ.Placeholders = { CLASS = {}, RACE = {} }
    WFJ.Data.add("freqJa", { ["今日\tきょう"] = "6,0,0,0,0,0", ["行く\tいく"] = "3,1,0,0,0,0" })
    WFJ.Data.add("freqEn", { need = "4,0,0,0,0,0", help = "2,0,0,0,0,0" })
    require("tests.lua.spec.helpers").rankFreq(WFJ)
    Window, Status = WFJ.KnownWordsWindow, WFJ.WordStatus
    Status.load(nil)
    frame = Window.open()
  end)
  after_each(Env.teardown)

  local function paste(text) frame.text.box:SetText(text) end

  it("shows its text in Japanese, and in English while the reveal key is held", function()
    assert.equals("既知の単語", frame.title:GetText())
    assert.is_truthy(frame.counts:GetText():find("既知：0", 1, true))
    assert.is_truthy(frame.score:GetText():find("ゲーム全体の理解度", 1, true))
    assert.is_nil(frame.score:GetText():find("You know", 1, true))
    Stub.keys.alt = true
    WFJ.Modifier.refresh()
    assert.equals("Known words", frame.title:GetText())
    assert.is_truthy(frame.score:GetText():find("You know", 1, true))
    assert.is_nil(frame.score:GetText():find("ゲーム全体", 1, true))
    Stub.keys.alt = false
    WFJ.Modifier.refresh()
  end)

  it("marks the pasted words known, leaves the unmatched ones in the box and keeps the numbers", function()
    paste("今日, 行き ぜったいない")
    local result = Window.import()
    assert.same({ 2, 1 }, { result.marked, #result.missing })
    assert.equals("known", Status.get("ja", "今日\tきょう"))
    assert.equals("known", Status.get("ja", "行く\tいく"))
    assert.equals("ぜったいない", frame.text.getText())
    assert.is_truthy(frame.counts:GetText():find("既知：2", 1, true))
    assert.is_truthy(frame.score:GetText():find("100", 1, true))
    assert.is_truthy(frame.last:GetText():find("2", 1, true))
    -- opened again: the last import is still there
    frame:Hide()
    Window.open()
    assert.is_truthy(frame.last:GetText() ~= "" and frame.last:GetText():find("前回", 1, true))
  end)

  it("runs an import a slice at a time, says so, and does nothing on a second click meanwhile", function()
    local H = require("tests.lua.spec.helpers")
    H.loadChunk("Core/Slices.lua", "WoWForeverJapanese", WFJ)
    local timers = {}
    -- no clock: a slice ends at its second ask, two words a frame
    WFJ.Slices.setDeps({ after = function(_, fn) timers[#timers + 1] = fn end })
    local function frames(n)
      for _ = 1, n do
        local due = timers
        timers = {}
        for _, fn in ipairs(due) do fn() end
      end
    end
    local fired = 0
    WFJ.State.on("wordStatus", function() fired = fired + 1 end)
    paste("今日, 行き ぜったいない あ い う え お")
    assert.is_nil(Window.import()) -- not done in the click's own run
    assert.is_nil(Window.import()) -- a second click
    assert.equals(1, #timers)
    -- waiting for its first slice, the line already says so
    assert.equals("取り込み中…（0語を処理済み）", frame.last:GetText())
    frames(2)
    assert.is_truthy(frame.last:GetText():find("^取り込み中…（%d+語を処理済み）$"))
    assert.equals(12, select(2, frame.last:GetFont()))
    assert.equals(0, fired) -- the changes are announced once, at the end
    assert.is_truthy(frame.text.getText():find("今日", 1, true)) -- the pasted words stay until it is done
    frames(40)
    assert.equals(1, fired)
    assert.equals("known", Status.get("ja", "今日\tきょう"))
    assert.equals("known", Status.get("ja", "行く\tいく"))
    assert.equals("ぜったいない\nあ\nい\nう\nえ\nお", frame.text.getText())
    assert.is_truthy(frame.last:GetText():find("前回", 1, true))
    assert.is_truthy(frame.counts:GetText():find("既知：2", 1, true))
    -- done: the button works again; words typed into the box while an import runs are left alone
    paste("今日")
    assert.is_nil(Window.import())
    paste("あとで")
    frames(40)
    assert.equals("あとで", frame.text.getText())
    assert.is_nil(Window.import())
    frames(40)
    assert.equals("あとで", frame.text.getText()) -- not a word of the game: left in the box as not found
  end)

  it("says the words are being counted until they are, then shows the counts and the score", function()
    local H = require("tests.lua.spec.helpers")
    H.loadChunk("Core/Slices.lua", "WoWForeverJapanese", WFJ)
    local timers = {}
    WFJ.Slices.setDeps({ after = function(_, fn) timers[#timers + 1] = fn end })
    Status.load({ schema = 1, ja = { ["今日\tきょう"] = "k" }, en = {} })
    frame:Hide()
    Window.open()
    assert.is_truthy(frame.counts:GetText():find("集計中", 1, true))
    assert.equals("", frame.score:GetText())
    for _ = 1, 10 do
      local due = timers
      timers = {}
      for _, fn in ipairs(due) do fn() end
    end
    assert.is_truthy(frame.counts:GetText():find("既知：1", 1, true))
    assert.is_truthy(frame.score:GetText():find("ゲーム全体の理解度", 1, true))
  end)

  it("marks its matches ignored when that is chosen", function()
    frame.as:GetScript("OnClick")(frame.as)
    paste("今日")
    Window.import()
    assert.equals("ignored", Status.get("ja", "今日\tきょう"))
  end)

  it("imports English words when English is chosen, into the English list", function()
    frame.language:GetScript("OnClick")(frame.language)
    paste("Need, help zebra")
    local result = Window.import()
    assert.same({ 2, 1 }, { result.marked, #result.missing })
    assert.equals("known", Status.get("en", "need"))
    assert.same({}, Status.entries("ja"))
  end)

  it("exports the player's statuses into the box", function()
    Status.set("ja", "今日\tきょう", "known")
    Status.set("ja", "行く\tいく", "learning")
    Window.export()
    assert.equals("今日\tきょう\tknown\n行く\tいく\tlearning", frame.text.getText())
  end)

  it("leaves the pasted words in the box when the statuses cannot be changed here", function()
    Status.load({ schema = 99 })
    paste("今日")
    assert.is_nil(Window.import())
    assert.equals("今日", frame.text.getText())
    assert.is_truthy(frame.last:GetText() ~= "")
  end)

  it("starts on the language being studied", function()
    assert.equals("ja", Window.studied())
    WFJ.Settings.set("direction", "en")
    assert.equals("en", Window.studied())
  end)
end)
