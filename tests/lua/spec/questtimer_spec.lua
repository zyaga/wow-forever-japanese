-- The quest timers panel on the Forever (camelot) client: UI/QuestTimer.lua over a QuestTimerFrame
-- replayed from blizzard_questtimer/mainline/blizzard_questtimer.xml (Header: DialogHeaderTemplate, textString
-- QUEST_TIMERS) and blizzard_sharedxml/shared/dialog/dialogtemplates.lua (Setup → Text:SetText, UpdateWidth).
local H = require("tests.lua.spec.helpers")
local Stub = require("tests.lua.spec.wow_stub")

local FILES = {}
for i, f in ipairs(H.UI_FILES) do FILES[i] = f end
FILES[#FILES + 1] = "UI/QuestMap.lua"
FILES[#FILES + 1] = "UI/QuestTimer.lua"

local UI = { QUEST_TIMERS = { "Quest Timers", "クエストタイマー" }, SEARCH = { "Search", "検索" } }

describe("the quest timers panel on the Forever client", function()
  local WFJ, SS, widths

  local function install(shape, titlesOff)
    Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
    Stub.installTooltipAPI()
    WFJ = H.loadChunks(FILES)
    SS = WFJ.SurfaceState
    H.uiSetup(WFJ, UI, { titlesOff = titlesOff, lookup = function(kind, id)
      if kind == "quest.title" and id == 6381 then return { ja = "新しい命の芽生え", status = "." } end
    end })
    _G.C_QuestLog = _G.C_QuestLog or {}
    _G.C_QuestLog.GetTitleForQuestID = function(id) return id == 6381 and "New Life" or "Another Quest" end
    WFJ.QuestMap.init() -- declares the quest log API the title helper reads (Main runs it at load)
    widths = 0
    local frame = CreateFrame("Frame", "QuestTimerFrame")
    frame.Header = CreateFrame("Frame", nil, frame)
    frame.Header.Text = Stub.fontString(_G.QUEST_TIMERS)
    function frame.Header.UpdateWidth() widths = widths + 1 end
    frame.row = { Text = Stub.fontString("Search") } -- a timer row (never ours), holding a dictionary word
    if shape then shape(frame) end
    return WFJ.QuestTimer.init()
  end

  after_each(function()
    H.uiTeardown()
    Stub.keys.alt = false
    _G.QuestTimerFrame = nil
  end)

  it("the header renders when the panel shows, the header is measured again, and hiding restores English", function()
    assert.is_true(install())
    local text = _G.QuestTimerFrame.Header.Text
    assert.are.equal("Quest Timers", text:GetText()) -- hidden: untouched
    _G.QuestTimerFrame:Show()
    assert.are.equal("クエストタイマー", text:GetText())
    assert.are.equal(WFJ.Font.PATH, (text:GetFont()))
    assert.is_true(widths >= 1)
    Stub.keys.alt = true; WFJ.Modifier.refresh()
    assert.are.equal("Quest Timers", text:GetText())
    Stub.keys.alt = false; WFJ.Modifier.refresh()
    _G.QuestTimerFrame:Hide()
    assert.are.equal("Quest Timers", text:GetText())
    assert.are.equal(0, SS.count("questtimer"))
    assert.are.equal("Search", _G.QuestTimerFrame.row.Text:GetText()) -- a row is never walked
    assert.is_false(WFJ.QuestTimer.init()) -- once
  end)

  it("a header that holds anything else stays English, even a dictionary word", function()
    install(function(frame) frame.Header.Text.text = "Search" end)
    _G.QuestTimerFrame:Show()
    assert.are.equal("Search", _G.QuestTimerFrame.Header.Text:GetText())
  end)

  it("a panel already shown at init is rendered at once", function()
    install(function(frame) frame.shown = true end)
    assert.are.equal("クエストタイマー", _G.QuestTimerFrame.Header.Text:GetText())
  end)

  it("client names bound to the wrong type degrade to untouched English with no error", function()
    assert.has_no.errors(function()
      assert.is_false(install(function(frame) frame.Header.Text = "moved" end))
      _G.QuestTimerFrame:Show()
    end)
    assert.has_no.errors(function()
      assert.is_true(install(function(frame) frame.Header.UpdateWidth = "moved" end))
      _G.QuestTimerFrame:Show()
    end)
    assert.are.equal("クエストタイマー", _G.QuestTimerFrame.Header.Text:GetText())
  end)

  -- a row's OnEnter: SetOwner(row), SetText(title, 1, 1, 1), Show (mainline/blizzard_questtimeroverrides.lua:9–17)
  local function hover(row, title)
    local tt = _G.GameTooltip
    tt:SetOwner(row)
    tt:SetText(title)
    tt:Show()
    return _G.GameTooltipTextLeft1:GetText()
  end
  local function row(questID)
    local r = CreateFrame("Button", nil, _G.QuestTimerFrame)
    r.questID = questID
    r.GetParent = function() return _G.QuestTimerFrame end
    return r
  end

  it("a row's hover shows the quest's Japanese title while names are on; the reveal key shows English", function()
    install()
    WFJ.State.setNames(true)
    local r = row(6381)
    assert.are.equal("新しい命の芽生え", hover(r, "New Life"))
    Stub.keys.alt = true; WFJ.Modifier.refresh()
    assert.are.equal("New Life", _G.GameTooltipTextLeft1:GetText())
    Stub.keys.alt = false; WFJ.Modifier.refresh()
    assert.are.equal("新しい命の芽生え", hover(r, "New Life")) -- hovered again
    assert.are.equal("Another Quest", hover(row(5), "Another Quest")) -- no translation
    -- a quest titled like a word of the dictionary is never read as that word
    assert.are.equal("Search", hover(row(5), "Search"))
  end)

  it("with names in English a row's hover keeps the client's title", function()
    install(nil, true)
    assert.are.equal("New Life", hover(row(6381), "New Life"))
  end)

  it("another frame that carries a quest id is not a timer row", function()
    install()
    local other = CreateFrame("Button")
    other.questID = 6381
    other.GetParent = function() return nil end
    assert.are.equal("New Life", hover(other, "New Life"))
  end)

  it("without the mainline header init returns false and touches nothing", function()
    assert.is_false(install(function(frame) frame.Header = nil end))
    _G.QuestTimerFrame = nil
    assert.is_false(WFJ.QuestTimer.init())
    assert.are.equal(0, SS.count("questtimer"))
  end)
end)
