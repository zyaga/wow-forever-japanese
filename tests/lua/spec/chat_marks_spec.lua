-- UI/ChatMarks: the word status marks on visible chat lines, and the lines that take none.
local Env = require("tests.lua.spec.chat_env")

local SAID = "|Hplayer:Taro:12:SAY|h[Taro]|h says: 今日はダンジョンに行きませんか need help"

describe("word status marks on chat", function()
  local WFJ, ChatMarks, S, Status, frame, line

  before_each(function()
    WFJ = Env.setup()
    WFJ.Placeholders = { CLASS = {}, RACE = {} }
    WFJ.Data.add("freqJa", { ["今日\tきょう"] = "5,0,0,0,0,0", ["行く\tいく"] = "3,0,0,0,0,0" })
    WFJ.Data.add("freqEn", { need = "4,0,0,0,0,0" })
    require("tests.lua.spec.helpers").rankFreq(WFJ)
    ChatMarks, S, Status = WFJ.ChatMarks, WFJ.Settings, WFJ.WordStatus
    Status.load(nil)
    frame = Env.chatFrame({ { SAID, Env.SAY } })
    line = frame.visibleLines[1]
    ChatMarks.init()
    S.set("marks.chat", true)
  end)
  after_each(Env.teardown)

  local Stub = require("tests.lua.spec.wow_stub")
  local function overlay()
    for _, f in ipairs(Stub.frames) do
      if f.allPoints == line and f.markTex then return f end
    end
    return nil
  end
  local function marks()
    local o, n = overlay(), 0
    if not o or o.shown == false then return 0 end
    for _, t in ipairs(o.markTex) do if t.shown ~= false then n = n + 1 end end
    return n
  end

  it("finds every word of a line, and none inside a link's label", function()
    local words = {}
    for _, w in ipairs(ChatMarks.words(SAID, false)) do words[#words + 1] = w.word end
    assert.same({ "今日", "行きませんか" }, words)
    words = {}
    for _, w in ipairs(ChatMarks.words(SAID, true)) do words[#words + 1] = w.word end
    assert.same({ "need" }, words)
  end)

  it("underlines and highlights the unknown words of a visible line", function()
    assert.equals(1, ChatMarks.look())
    assert.equals(4, marks()) -- 今日 and 行く: an underline and the highlight each
    S.set("marks.highlight", "off")
    ChatMarks.look()
    assert.equals(2, marks())
    assert.equals(SAID, line:GetText()) -- the chat line is left as it is
  end)

  it("follows a change of the player's own words", function()
    ChatMarks.look()
    WFJ.ChatWords.add("ja", "ダンジョン", "ダンジョン", "dungeon")
    assert.equals(1, ChatMarks.look())
    assert.equals(0, ChatMarks.look())
  end)

  it("follows a status change, and draws nothing again while nothing changed", function()
    ChatMarks.look()
    assert.equals(0, ChatMarks.look())
    Status.set("ja", "今日\tきょう", "known")
    assert.equals(1, ChatMarks.look())
    assert.equals(2, marks())
  end)

  it("draws the lines again when the words to learn next are found", function()
    ChatMarks.look()
    assert.equals(0, ChatMarks.look())
    WFJ.State.fire("wordTally", "ja")
    assert.equals(1, ChatMarks.look())
  end)

  it("stops at its share of a frame, with no old marks on the lines left, and goes on in the next", function()
    ChatMarks.look()
    local clock, was = 0, _G.debugprofilestop
    _G.debugprofilestop = function() clock = clock + 1.5; return clock end -- each reading 1.5 ms later
    for i = 2, 4 do frame.visibleLines[i] = Env.line(SAID, Env.SAY) end
    line:SetText("|Hplayer:Taro:12:SAY|h[Taro]|h says: 今日は")
    line.messageInfo.message = line:GetText()
    local frames, total = 0, 0
    repeat
      local n, left = ChatMarks.look()
      frames, total = frames + 1, total + n
      if left then
        for _, f in ipairs(Stub.frames) do
          if f.markTex and f.shown ~= false then assert.equals(f.allPoints:GetText(), f.text) end
        end
      end
    until not left or frames > 10
    _G.debugprofilestop = was
    assert.equals(4, total)
    assert.is_true(frames > 1)
    assert.equals(0, (ChatMarks.look()))
  end)

  it("looks again on the very next frame while lines are left", function()
    ChatMarks.look()
    local looks, look = 0, ChatMarks.look
    ChatMarks.look = function() looks = looks + 1; return 1, looks == 1 end
    local tick = ChatMarks.driver:GetScript("OnUpdate")
    tick(ChatMarks.driver, ChatMarks.EVERY)
    tick(ChatMarks.driver, 0.01)
    tick(ChatMarks.driver, 0.01)
    ChatMarks.look = look
    assert.equals(2, looks)
  end)

  it("marks nothing with the chat place off, which is how it starts", function()
    assert.is_false(WFJ.Settings.definition("marks.chat").default)
    ChatMarks.look()
    S.set("marks.chat", false)
    assert.equals(0, marks())
    assert.equals(0, ChatMarks.look())
  end)

  it("marks nothing with the whole feature switched off", function()
    ChatMarks.look()
    S.set("marks.enabled", false)
    assert.equals(0, marks())
    assert.equals(0, ChatMarks.look())
  end)

  it("marks no line that has faded out and no line the client keeps secret", function()
    line.alpha = 0.1
    assert.equals(0, ChatMarks.look())
    assert.equals(0, marks())
    line.alpha = 1
    Env.secrets[SAID] = true
    assert.equals(0, ChatMarks.look())
    assert.equals(0, marks())
  end)

  it("marks no line that answers whether it shows or how faint it is with a secret", function()
    for _, method in ipairs({ "IsVisible", "GetAlpha" }) do
      local answer, was = {}, line[method]
      Env.secrets[answer] = true
      line[method] = function() return answer end
      assert.equals(0, ChatMarks.look(), method)
      assert.equals(0, marks(), method)
      line[method] = was
    end
    assert.equals(1, ChatMarks.look())
  end)

  it("draws nothing on and keeps no width for a line whose width is secret; the line beside it is marked", function()
    local H = require("tests.lua.spec.helpers")
    frame.visibleLines[2] = Env.line(SAID, Env.SAY)
    local other = frame.visibleLines[2]
    function line.GetWidth() return H.secret("number") end
    assert.has_no.errors(function() ChatMarks.look() end)
    assert.has_no.errors(function() ChatMarks.look() end) -- a second look compares what it kept
    assert.equals(0, marks())
    local o
    for _, f in ipairs(Stub.frames) do if f.allPoints == other and f.markTex then o = f end end
    assert.is_table(o)
    assert.is_number(o.width)
    function line.GetWidth() return 400 end
    assert.equals(1, ChatMarks.look()) -- readable again: marked again
    assert.equals(4, marks())
  end)

  it("marks nothing while the reveal key is held or with word cards off", function()
    Stub.keys.alt = true
    WFJ.Modifier.refresh()
    assert.equals(0, ChatMarks.look())
    Stub.keys.alt = false
    WFJ.Modifier.refresh()
    S.set("readings.enabled", false)
    assert.equals(0, ChatMarks.look())
    S.set("readings.enabled", true)
    assert.equals(1, ChatMarks.look())
  end)

  it("marks the English words in English first", function()
    S.set("direction", "en")
    assert.equals(1, ChatMarks.look())
    assert.equals(2, marks()) -- need: an underline and the highlight
  end)

  it("draws again for the other language's words when the direction changes, and fades with its line", function()
    ChatMarks.look()
    assert.equals(4, marks())
    S.set("direction", "en")
    assert.equals(1, ChatMarks.look())
    assert.equals(2, marks())
    line.alpha = 0.5
    ChatMarks.look()
    assert.equals(0.5, overlay().alpha)
  end)

  it("takes a line's marks down when the line shows other text", function()
    ChatMarks.look()
    line:SetText("|Hplayer:Taro:12:SAY|h[Taro]|h says: ok")
    line.messageInfo.message = line:GetText()
    ChatMarks.look()
    assert.equals(0, marks())
  end)
end)
