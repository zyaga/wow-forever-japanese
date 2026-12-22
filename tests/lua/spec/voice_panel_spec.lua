-- The voice panel (ADR-063): the queue and the player with the panel on, the panel itself, its text, the remembered
-- speaker and the quest log's button. The player with the panel Off is voice_spec.lua.
local H = require("tests.lua.spec.helpers")
local Stub = require("tests.lua.spec.wow_stub")

local FILES = { "Core/Const.lua", "Core/Compat.lua", "Core/Data.lua", "Core/State.lua", "Core/Settings.lua",
  "Core/Voice.lua", "Core/Modifier.lua", "Core/Translator.lua", "Core/SurfaceState.lua", "Core/Normalize.lua",
  "Core/Hash.lua", "Core/Names.lua", "Core/Collector.lua", "Core/UIStringKeys.lua", "Core/UIStrings.lua",
  "Core/Readings.lua",
  "Core/VoiceQueue.lua", "Core/Diag.lua", "UI/Font.lua", "UI/Frames.lua",
  "UI/Render.lua", "UI/VoicePlayer.lua", "UI/VoicePanelLooks.lua",
  "UI/VoicePanelHead.lua", "UI/VoicePanelText.lua", "UI/VoicePanel.lua", "UI/VoiceQuestLog.lua", "UI/ButtonText.lua",
  "UI/Labels.lua", "Core/Perf.lua", "UI/NameLabels.lua",
  "UI/QuestFrame.lua" }

local DATA = {
  ["quest.title"] = { [2] = { ja = "Sharptalonの鉤爪", status = "." }, [3] = { ja = "別のクエスト", status = "." } },
  ["quest.description"] = { [2] = { ja = "御機嫌よう、{name}。Silverwind Refugeへ行け。", status = "." },
    [3] = { ja = "二つ目の依頼", status = "." },
    [4] = { ja = "これは最初のとても長い文で、話はまだまだ続いていきます。二つ目の文もかなり長く書いてあるので次のページになります。"
      .. "三つ目の文はさらに長くて、ここまで来ると最後のページに入るはずです。", status = "." } },
  ["quest.objectives"] = { [2] = { ja = "Sharptalonを倒せ", status = "." } },
  ["quest.completion"] = { [2] = { ja = "よくやった", status = "." } },
  ["quest.progress"] = { [2] = { ja = "まだか？", status = "." } },
}
local EN = "Kill Sharptalon at Silverwind Refuge."
local SOUND = "Interface\\AddOns\\WoWForeverJapanese_Voice\\Sound\\%s.mp3"

-- Frame, texture and FontString methods the panel uses that the shared stub does not carry: the ones a spec reads
-- are recorded, every other one is accepted and does nothing (what the client draws is the in-game checklist's).
local NOOP = function() end
-- only a method (the client's are capitalised) is accepted; a missing field stays nil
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
    function f:IsMouseOver() return Stub.mouseOn == self end
    function f:ClearAllPoints() self.point = nil end
    function f.GetPoint() return "BOTTOM", nil, "BOTTOM", 10, 20 end
    function f:SetMouseClickEnabled(v) self.clicks = v end
    if kind == "PlayerModel" then
      function f:SetUnit(u) self.unit, self.creature, self.display = u, nil, nil end
      function f:SetCreature(id) self.creature, self.unit, self.display = id, nil, nil end
      function f:SetDisplayInfo(id) self.display, self.unit, self.creature = id, nil, nil end
      function f:ClearModel() self.unit, self.creature, self.display = nil, nil, nil end
      function f:GetModelFileID() return (self.unit or self.creature or self.display) and Stub.modelFile or 0 end
      function f.GetDisplayInfo() return Stub.displayInfo end
    end
    local createTexture = f.CreateTexture
    function f:CreateTexture(...)
      local t = createTexture(self, ...)
      function t.SetShown(tx, v) tx.shown = v and true or false end
      function t.SetTexCoord(tx, ...) tx.coords = { ... } end
      return relax(t)
    end
    local createFontString = f.CreateFontString
    function f:CreateFontString(...)
      local fs = createFontString(self, ...)
      function fs.GetStringWidth(x) return #(x.text or "") * 6 end
      function fs.GetStringHeight() return 14 end
      return relax(fs)
    end
    return relax(f)
  end
end

local WFJ, S, db, diag, sounds, stopped, timers, newTimers, cvars, clock

local function pack(lines)
  WFJ.Voice.register({ format = 1, folder = "WoWForeverJapanese_Voice", lines = lines })
end

local function packLines()
  local lines = {}
  for _, k in ipairs({ { 2, "description" }, { 2, "progress" }, { 2, "completion" }, { 3, "description" },
    { 4, "description" } }) do
    local ja = DATA["quest." .. k[2]][k[1]].ja
    lines[k[1] .. "-" .. k[2]] = { k[1] .. "-" .. k[2] .. ".mp3", WFJ.Hash.key(ja), 3.0 }
  end
  return lines
end

local function setQuest(id)
  Stub.quest = { id = id, title = "Sharptalon's Claw", description = EN,
    objectives = "Bring Sharptalon's Claw to Senani Thunderheart.", progress = "Did you get it?",
    completion = "Well done." }
end

local function runTimers()
  local due = timers
  timers = {}
  for _, t in ipairs(due) do t.fn() end
end

local function settle()
  local due = newTimers
  newTimers = {}
  for _, t in ipairs(due) do if not t.cancelled then t.fn() end end
end

local function panel() return _G.WFJVoicePanel end
local function tick(f, at)
  clock = at or clock
  f.scripts.OnUpdate(f, 0.2)
end
local function frameWith(event, parent)
  for _, fr in ipairs(Stub.frames) do
    if fr.events[event] and (parent == nil or fr.parent == parent) then return fr end
  end
end

local function setup(withPack)
  Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
  extendFrames()
  Stub.installQuestAPI(); Stub.installTooltipAPI()
  _G.UIParent = CreateFrame("Frame", "UIParent")
  sounds, stopped, timers, newTimers, cvars, clock = {}, {}, {}, {}, { Sound_EnableDialog = "1" }, 0
  Stub.mouseOn, Stub.modelFile, Stub.displayInfo = nil, 118355, 4864
  _G.PlaySoundFile = function(path, channel)
    sounds[#sounds + 1] = { path = path, channel = channel }
    return true, #sounds
  end
  _G.StopSound = function(handle) stopped[#stopped + 1] = handle end
  _G.C_CVar = {
    GetCVar = function(name) return cvars[name] end,
    SetCVar = function(name, value) cvars[name] = tostring(value) end,
  }
  _G.C_Timer = {
    After = function(delay, fn) timers[#timers + 1] = { delay = delay, fn = fn } end,
    NewTimer = function(delay, fn)
      local t = { delay = delay, fn = fn }
      function t.Cancel(timer) timer.cancelled = true end
      newTimers[#newTimers + 1] = t
      return t
    end,
  }
  _G.GetTime = function() return clock end
  _G.UnitFactionGroup = function() return "Alliance" end
  _G.C_Texture = {
    GetAtlasExists = function() return true end,
    GetAtlasInfo = function() return { file = "kit", leftTexCoord = 0, rightTexCoord = 1, topTexCoord = 0,
      bottomTexCoord = 1 } end,
  }
  _G.C_TooltipInfo = {
    GetUnit = function() return { lines = { { leftText = "Senani" }, { leftText = "Trainer" } } } end,
  }
  -- the quest log's details pane, for its button (VoicePlayer hooks QuestMapFrame_ShowQuestDetails at init)
  local map = CreateFrame("Frame", "QuestMapFrame")
  map.DetailsFrame = CreateFrame("Frame", nil, map)
  map.DetailsFrame.BackFrame = CreateFrame("Frame", nil, map.DetailsFrame)
  _G.QuestMapFrame_ShowQuestDetails = function(id) map.DetailsFrame.questID = id end
  WFJ = H.loadChunks(FILES)
  S = WFJ.Settings
  WFJ.Compat.init(function(name) return _G[name] end)
  db = S.load(nil, 1, {})
  diag = WFJ.Diag.load(nil)
  WFJ.VoiceQueue.init(db)
  WFJ.Render.init(WFJ.Translator.new({
    enabled = function() return WFJ.State.enabled end,
    areaEnabled = WFJ.State.areaEnabled,
    showsEnglish = WFJ.Modifier.english,
    lookup = function(kind, id) return DATA[kind] and DATA[kind][id] end,
    marker = function(n) return S.get("marker." .. n) end,
    expand = function(ja) return (ja:gsub("{name}", "Reyn")) end, -- Main's player tokens (Placeholders.expand)
  }))
  WFJ.Voice.init({
    lookup = function(kind, id) return DATA[kind] and DATA[kind][id] end,
    hash = WFJ.Hash.key,
    setting = S.get,
    revealed = WFJ.Modifier.isDown,
    enabled = function() return WFJ.State.enabled end,
    heard = function()
      db.voiceHeard = db.voiceHeard or {}
      return db.voiceHeard
    end,
  })
  assert.is_true(WFJ.QuestFrame.init())
  assert.is_true(WFJ.VoicePlayer.init(db))
  assert.is_true(WFJ.VoicePanel.init())
  assert.is_true(WFJ.VoiceQuestLog.init(db))
  if withPack then pack(packLines()) end
  setQuest(2)
end

local function teardown()
  _G.PlaySoundFile, _G.StopSound, _G.C_CVar, _G.C_Timer, _G.C_Texture, _G.C_TooltipInfo = nil, nil, nil, nil, nil, nil
  _G.UnitFactionGroup, _G.QuestMapFrame, _G.QuestMapFrame_ShowQuestDetails, _G.WFJVoicePanel = nil, nil, nil, nil
  _G.InCombatLockdown, _G.WFJVoicePanelTip = nil, nil
  _G.WFJVoicePanelText, _G.C_QuestLog, _G.QuestMapFrame_OpenToQuestDetails = nil, nil, nil
  Stub.units.questnpc = nil
  _G.issecretvalue = nil
end

describe("the voice panel without a voice pack", function()
  before_each(function() setup(false) end)
  after_each(teardown)

  it("builds no frame and lists no panel setting", function()
    Stub.showDetail()
    assert.is_nil(panel())
    for _, d in ipairs(S.list()) do
      if d.id:find("^voice%.panel") then assert.is_true(S.isHidden(d), d.id) end
    end
  end)
end)

describe("the voice player with the voice panel on", function()
  local P
  before_each(function()
    setup(true)
    P = WFJ.VoicePlayer
  end)
  after_each(teardown)

  it("a voiced line builds and shows the panel with its Japanese", function()
    assert.is_nil(panel())
    Stub.showDetail()
    local f = panel()
    assert.is_true(f:IsShown())
    assert.are.equal("御機嫌よう、Reyn。Silverwind Refugeへ行け。", f.text:GetText()) -- one page: a short first sentence
    assert.are.equal(SOUND:format("2-description"), sounds[1].path)
  end)

  it("a line shown while one plays waits its turn, once, and plays when that one ends", function()
    Stub.showDetail()
    Stub.showDetail() -- the same line again: not queued twice
    setQuest(3)
    Stub.showDetail()
    assert.are.equal(1, #sounds)
    assert.are.equal(1, #P.state().waiting)
    assert.is_true(panel().box:IsShown())
    assert.are.equal("3-description", panel().box.rows[1].key)
    runTimers()
    assert.are.equal(SOUND:format("3-description"), sounds[2].path)
    assert.are.equal(0, #P.state().waiting)
    assert.is_false(panel().box:IsShown())
  end)

  it("first time only: a waiting line is recorded once it starts; one cleared or refused first stays new", function()
    S.set("voice.questOnce", true)
    Stub.showDetail()
    setQuest(3)
    Stub.showDetail() -- waits behind the offer of quest 2
    assert.is_string(db.voiceHeard["2-description"])
    assert.is_nil(db.voiceHeard["3-description"])
    runTimers() -- the first line ends: the waiting one starts
    assert.is_string(db.voiceHeard["3-description"])
    db.voiceHeard = {}
    setQuest(2)
    Stub.showDetail()
    setQuest(3)
    Stub.showDetail()
    P.clear() -- the panel's close: the waiting line never played
    assert.is_nil(db.voiceHeard["3-description"])
    db.voiceHeard = {}
    _G.PlaySoundFile = function() return false end -- the client refuses the file
    Stub.showDetail()
    assert.is_nil(db.voiceHeard["3-description"])
  end)

  it("a click on a waiting line plays it now and drops the line it interrupts", function()
    Stub.showDetail()
    setQuest(3)
    Stub.showDetail()
    local row = panel().box.rows[1]
    row.scripts.OnClick(row)
    assert.are.equal(SOUND:format("3-description"), sounds[2].path)
    assert.are.same({ 1 }, stopped)
    assert.are.equal("3-description", P.current())
    assert.are.equal("2-description", P.state().last.key)
    runTimers()
    assert.are.equal(2, #sounds) -- the interrupted line does not come back
  end)

  it("holding the reveal key keeps the voice and shows the line's English; letting go shows the Japanese", function()
    Stub.showDetail()
    local f = panel()
    Stub.keys.alt = true
    WFJ.Modifier.refresh()
    tick(f, 0.5)
    assert.are.same({}, stopped)
    assert.are.equal("2-description", P.current())
    assert.are.equal(EN, f.text:GetText())
    Stub.keys.alt = false
    WFJ.Modifier.refresh()
    tick(f, 0.7)
    assert.are.equal("御機嫌よう、Reyn。Silverwind Refugeへ行け。", f.text:GetText())
  end)

  it("keeps reading after the window closes; with the setting off the window's line stops", function()
    Stub.showDetail()
    QuestFrame:Hide()
    assert.are.same({}, stopped)
    assert.are.equal("2-description", P.current())
    S.set("voice.panel.keep", false)
    Stub.showProgress()
    runTimers() -- the description ends; the progress line plays next
    QuestFrame:Hide()
    assert.is_nil(P.current())
  end)

  it("a loading screen ends the line and empties the queue", function()
    Stub.showDetail()
    setQuest(3)
    Stub.showDetail()
    local ev = frameWith("PLAYER_ENTERING_WORLD")
    ev:fire("PLAYER_ENTERING_WORLD")
    assert.is_nil(P.current())
    assert.are.equal(0, #P.state().waiting)
    assert.is_false(panel():IsShown())
  end)

  it("pause, resume, play again and close", function()
    Stub.showDetail()
    local f = panel()
    f.pause.scripts.OnClick(f.pause)
    assert.are.same({ 1 }, stopped)
    assert.is_true(P.state().paused)
    assert.are.equal("Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up", f.pause.textures.normal)
    f.pause.scripts.OnClick(f.pause)
    assert.are.equal(2, #sounds) -- from the start: the client cannot resume a file
    f.replay.scripts.OnClick(f.replay)
    assert.are.equal(3, #sounds)
    f.close.scripts.OnClick(f.close)
    assert.is_nil(P.current())
    assert.is_false(f:IsShown())
  end)

  it("with no picture for the player's faction a parchment look takes the neutral one", function()
    _G.UnitFactionGroup = function() return nil end -- a character with no faction yet
    S.set("voice.panel.size", "strip")
    Stub.showDetail()
    assert.are.equal("TalkingHeads-Neutral-TextBackground", panel().lookNow.bg.atlas)
    assert.are.equal(62, panel().lookNow.height)
  end)

  it("on a client with no parchment at all the panel turns dark and keeps the size chosen", function()
    _G.C_Texture.GetAtlasExists = function() return false end
    S.set("voice.panel.size", "strip")
    Stub.showDetail()
    assert.are.equal(WFJ.VoicePanelLooks[3], panel().lookNow)
    S.set("voice.panel.size", "full")
    assert.are.equal(WFJ.VoicePanelLooks[1], panel().lookNow)
  end)

  it("once the last line has ended the pause button plays it again, and says so", function()
    Stub.showDetail()
    local f = panel()
    runTimers() -- the line ends; the panel still shows it
    assert.is_nil(P.current())
    assert.is_true(f:IsShown())
    local tip
    f.pause.scripts.OnEnter(f.pause) -- makes the panel's own tooltip
    _G.WFJVoicePanelTip.SetText = function(_, text) tip = text end
    f.pause.scripts.OnEnter(f.pause)
    assert.are.equal("最初から再生", tip)
    assert.are.equal("Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up", f.pause.textures.normal)
    local before = #sounds
    f.pause.scripts.OnClick(f.pause)
    assert.are.equal(before + 1, #sounds)
    assert.are.equal("2-description", P.current())
  end)

  it("a pause keeps the page the voice was on, so its words can be read; it never jumps back to the first", function()
    setQuest(4)
    Stub.showDetail()
    local f = panel()
    local first = f.text:GetText()
    tick(f, (clock or 0) + 2.9) -- near the end of the line: a later page
    local later = f.text:GetText()
    assert.are_not.equal(first, later)
    f.pause.scripts.OnClick(f.pause)
    assert.is_true(P.state().paused)
    tick(f, clock + 1)
    assert.are.equal(later, f.text:GetText())
    WFJ.State.fire("voiceQueue")
    tick(f, clock + 1)
    assert.are.equal(later, f.text:GetText())
  end)

  it("a line played from a chosen sentence shows that sentence's page at once, never the one before", function()
    setQuest(4)
    local ja = DATA["quest.description"][4].ja
    WFJ.Lookup = { get = function(kind, id) return DATA[kind] and DATA[kind][id] end } -- the timing reads the line
    WFJ.Voice.register({ format = 3, folder = "WoWForeverJapanese_VoiceLevels1to10", lines = {
      ["4-description"] = { false, WFJ.Hash.key(ja), m = "28:50 29:300 34:300",
        s = { { "4-description-1.mp3", 3.0 }, { "4-description-2.mp3", 3.0 }, { "4-description-3.mp3", 3.0 } } } } })
    Stub.showDetail()
    local f = panel()
    local second = "二つ目の文もかなり長く書いてあるので次のページになります。"
    local third = "三つ目の文はさらに長くて、ここまで来ると最後のページに入るはずです。"
    tick(f, (clock or 0) + 0.1)
    assert.is_false(f.back:IsShown()) -- the first sentence: nothing before it
    assert.is_true(f.on:IsShown())
    f.on.scripts.OnClick(f.on)
    tick(f, clock + 0.1)
    assert.is_true(f.back:IsShown())
    assert.is_true(f.on:IsShown())
    f.on.scripts.OnClick(f.on) -- on to the third sentence
    tick(f, clock + 0.1)
    assert.are.equal(third, f.text:GetText())
    assert.is_true(f.back:IsShown())
    assert.is_false(f.on:IsShown()) -- the last sentence: nothing after it
    assert.are.equal(f.on, f.pause.point[2]) -- its room is kept: pause stays where it was
    f.back.scripts.OnClick(f.back) -- back one: the second sentence's file starts in the pause before its first word
    tick(f, clock + 0.1)
    assert.are.equal(second, f.text:GetText())
    f.pause.scripts.OnClick(f.pause)
    f.pause.scripts.OnClick(f.pause) -- resume: that sentence again, from the start of its file
    tick(f, clock + 0.1)
    assert.are.equal(second, f.text:GetText())
  end)

  it("translation off or Panel size Off stops the line and hides the panel", function()
    Stub.showDetail()
    S.set("voice.panel.size", "off")
    assert.is_nil(P.current())
    assert.is_false(panel():IsShown())
    S.set("voice.panel.size", "full")
    Stub.showDetail()
    S.set("enabled", false)
    assert.is_nil(P.current())
    assert.is_false(panel():IsShown())
  end)

  it("the window's own button is hidden while the panel shows, and back once it fades", function()
    Stub.showDetail()
    local b = P.button("QuestFrame")
    assert.is_false(b:IsShown())
    runTimers() -- the line ends
    local f = panel()
    tick(f, 3.1)
    tick(f, 3.8) -- faded and hidden
    assert.is_false(f:IsShown())
    assert.is_true(b:IsShown())
  end)

  it("fades after the last line unless the mouse is on it; a paused line never fades", function()
    Stub.showDetail()
    runTimers()
    local f = panel()
    Stub.mouseOn = f
    tick(f, 5)
    tick(f, 9)
    assert.is_true(f:IsShown()) -- held while the mouse is on it
    Stub.mouseOn = nil
    tick(f, 12.1)
    tick(f, 12.8)
    assert.is_false(f:IsShown())
    -- a paused line: it stays, whole, however long it waits
    Stub.showDetail()
    f.pause.scripts.OnClick(f.pause)
    tick(f, 16)
    tick(f, 30)
    assert.is_true(f:IsShown())
    assert.are.equal(1, f.alpha)
    WFJ.Modifier.refresh()
    WFJ.State.fire("voice")
    assert.is_true(f:IsShown())
  end)

  it("controls show only with the mouse on the panel, unless that setting is off; combat never dims it", function()
    Stub.showDetail()
    local f = panel()
    tick(f, 0.2)
    assert.are.equal(0, f.pause.alpha)
    Stub.mouseOn = f
    tick(f, 0.4)
    assert.are.equal(1, f.pause.alpha)
    Stub.mouseOn = nil
    S.set("voice.panel.hoverButtons", false)
    tick(f, 0.6)
    assert.are.equal(1, f.pause.alpha)
    assert.is_nil(frameWith("PLAYER_REGEN_DISABLED", f)) -- nothing on the panel listens for combat
    tick(f, 0.8)
    assert.are.equal(1, f.alpha)
  end)

  it("the head comes from the NPC on screen; the window's NPC is remembered for each quest line", function()
    Stub.units.questnpc = { name = "Senani Thunderheart", guid = "Creature-0-1-0-1-1992-0000ABCD" }
    Stub.showDetail()
    settle()
    assert.are.equal("questnpc", panel().head.model.unit)
    assert.are.same({ c = 1992, s = 2, n = "Senani Thunderheart", t = "Trainer" }, db.voiceSpeakers["2-description"])
    assert.are.equal("Senani Thunderheart", panel().name:GetText())
    assert.are.equal("<Trainer>", panel().title:GetText())
    S.set("enabled", false) -- remembered with translation off too
    Stub.showProgress()
    assert.are.equal(1992, db.voiceSpeakers["2-progress"].c)
  end)

  it("with Japanese names on, the NPC's name and title show their Japanese; the reveal key and names off give "
    .. "them back",
    function()
      WFJ.Data.add("name", {
        [WFJ.Names.key("Senani Thunderheart")] = "セナニ・サンダーハート\tせなに・さんだーはーと",
        [WFJ.Names.key("Trainer")] = "トレーナー\tとれーなー",
      })
      WFJ.State.setNames(true)
      Stub.units.questnpc = { name = "Senani Thunderheart", guid = "Creature-0-1-0-1-1992-0000ABCD" }
      Stub.showDetail()
      local f = panel()
      assert.are.equal("セナニ・サンダーハート", f.name:GetText())
      assert.are.equal("<トレーナー>", f.title:GetText())
      assert.are.equal(WFJ.Font.PATH, (f.name:GetFont()))
      Stub.keys.alt = true
      WFJ.Modifier.refresh()
      tick(f, 0.5)
      assert.are.equal("Senani Thunderheart", f.name:GetText())
      assert.are.equal("<Trainer>", f.title:GetText())
      Stub.keys.alt = false
      WFJ.Modifier.refresh()
      tick(f, 0.7)
      assert.are.equal("セナニ・サンダーハート", f.name:GetText())
      WFJ.State.setNames(false)
      assert.are.equal("Senani Thunderheart", f.name:GetText())
      assert.are.equal("<Trainer>", f.title:GetText())
    end)

  it("a quest a player offers keeps the player's name, even one an NPC shares", function()
    WFJ.Data.add("name", { [WFJ.Names.key("Reyn")] = "レイン\tれいん" })
    WFJ.State.setNames(true)
    Stub.units.questnpc = { name = "Reyn", guid = "Player-4372-0ABCDEF1" }
    Stub.showDetail()
    assert.are.equal("Reyn", panel().name:GetText())
  end)

  it("a quest NPC whose GUID the client keeps secret: the line plays with no head and is not remembered", function()
    local secret = "Creature-0-1-0-1-1992-0000ABCD"
    Stub.units.questnpc = { name = "Senani Thunderheart", guid = secret }
    _G.issecretvalue = function(v) return v == secret end
    Stub.showDetail()
    settle()
    assert.are.equal(SOUND:format("2-description"), sounds[1].path)
    assert.is_nil(db.voiceSpeakers)
    assert.is_nil(panel().head.model.unit)
    assert.is_false(panel().head.shown)
  end)

  it("a speaker whose unit GUID turns secret loads by creature id, never comparing the secret", function()
    local guid = "Creature-0-1-0-1-1992-0000ABCD"
    Stub.units.questnpc = { name = "Senani Thunderheart", guid = guid }
    _G.issecretvalue = function(v) return v == guid end
    local Head = WFJ.VoicePanelHead
    local h = Head.build(CreateFrame("Frame"))
    local shown
    Head.load(h, { speaker = { creature = 1992, unit = "questnpc", guid = guid } }, true, function(s) shown = s end)
    assert.is_true(shown)
    assert.is_nil(h.model.unit)
    assert.are.equal(1992, h.model.creature)
  end)

  it("a quest offered by a player is not remembered", function()
    Stub.units.questnpc = { name = "Reyn", guid = "Player-4372-0ABCDEF1" }
    Stub.showDetail()
    assert.is_nil(db.voiceSpeakers)
  end)

  it("the quest log's button plays the quest's offer with the NPC who offered it, then pauses and resumes",
    function()
    -- the details pane shows quest 2 (UI/QuestMap's records)
    local fs = Stub.fontString(EN)
    WFJ.Render.show("questmap.info", "description", fs, EN, "quests", "quest.description", 2, { live = EN })
    local title = Stub.fontString("Sharptalon's Claw")
    WFJ.Render.show("questmap.info", "title", title, "Sharptalon's Claw", "quests", "quest.title", 2)
    db.voiceSpeakers = { ["2-description"] = { c = 1992, s = 2, n = "Senani Thunderheart", t = "Trainer" } }
    _G.QuestMapFrame_ShowQuestDetails(2)
    local b = WFJ.VoiceQuestLog.button()
    assert.are.equal(_G.QuestMapFrame.DetailsFrame.BackFrame, b.parent)
    assert.is_true(b:IsShown())
    b.scripts.OnClick(b)
    assert.is_false(b:IsShown()) -- the panel is up: its own controls stand in
    assert.are.equal(SOUND:format("2-description"), sounds[1].path)
    assert.are.equal(1992, panel().head.model.creature) -- no NPC on screen: by creature id
    assert.are.equal("Senani Thunderheart", panel().name:GetText())
    b.scripts.OnClick(b)
    assert.is_true(P.state().paused)
    b.scripts.OnClick(b)
    assert.are.equal(2, #sounds)
    -- nothing remembered: the quest's title and no head
    db.voiceSpeakers = nil
    P.clear()
    b.scripts.OnClick(b)
    assert.are.equal("Sharptalonの鉤爪", panel().name:GetText())
    assert.is_false(panel().head.shown)
    -- a title left as the client's English is the name then
    WFJ.SurfaceState.get("questmap.info", "title").applied = nil
    P.clear()
    b.scripts.OnClick(b)
    assert.are.equal("Sharptalon's Claw", panel().name:GetText())
  end)

  it("the whole-text button opens the addon's own window, never Blizzard's quest log, and prints nothing", function()
    -- the quest log opened from addon code taints the map's quest fields and the tracker until a reload, and the next
    -- world map open in combat is blocked
    local opened
    _G.C_QuestLog = { GetLogIndexForQuestID = function(id) return id == 2 and 1 or nil end } -- the quest is in the log
    _G.QuestMapFrame_OpenToQuestDetails = function(id) opened = id end
    Stub.showDetail()
    local f = panel()
    f.textButton.scripts.OnClick(f.textButton)
    assert.is_nil(opened)
    assert.is_true(_G.WFJVoicePanelText:IsShown())
    assert.are.equal("御機嫌よう、Reyn。Silverwind Refugeへ行け。", _G.WFJVoicePanelText.text:GetText())
    f.textButton.scripts.OnClick(f.textButton) -- a second press closes it
    assert.is_false(_G.WFJVoicePanelText:IsShown())
    assert.are.same({}, Stub.prints)
  end)

  it("a saved value of the old quest log setting is dropped at load", function()
    db.settings["voice.panel.questLog"] = true
    WFJ.VoiceQueue.init(db)
    assert.is_nil(db.settings["voice.panel.questLog"])
  end)

  it("a waiting line does not start while the reveal key is held; letting go starts it", function()
    Stub.showDetail()
    setQuest(3)
    Stub.showDetail()
    Stub.keys.alt = true
    WFJ.Modifier.refresh()
    runTimers() -- the first line ends with English showing
    assert.are.equal(1, #sounds)
    assert.is_nil(P.current())
    Stub.keys.alt = false
    WFJ.Modifier.refresh()
    assert.are.equal(SOUND:format("3-description"), sounds[2].path)
  end)

  it("the whole-text window shows the line's English while the reveal key is held, with no word cards", function()
    Stub.showDetail()
    local f = panel()
    f.textButton.scripts.OnClick(f.textButton)
    Stub.keys.alt = true
    WFJ.Modifier.refresh()
    tick(f, 0.5)
    assert.are.equal(EN, _G.WFJVoicePanelText.text:GetText())
    Stub.keys.alt = false
    WFJ.Modifier.refresh()
    tick(f, 0.7)
    assert.are.equal("御機嫌よう、Reyn。Silverwind Refugeへ行け。", _G.WFJVoicePanelText.text:GetText())
  end)

  it("a new line takes over from a paused one and plays at once; the lines waiting stay waiting", function()
    Stub.showDetail()
    setQuest(3)
    Stub.showDetail() -- 3 waits
    panel().pause.scripts.OnClick(panel().pause) -- 2 paused
    setQuest(2)
    Stub.showProgress() -- a new line
    assert.are.equal(SOUND:format("2-progress"), sounds[#sounds].path)
    assert.is_false(P.state().paused)
    assert.are.equal("3-description", P.state().waiting[1].key)
  end)

  it("play again never plays a line whose kind was switched off since", function()
    Stub.showDetail()
    runTimers()
    S.set("voice.offer", false)
    assert.is_false(P.replay())
    assert.are.equal(1, #sounds)
  end)

  it("an error in the panel never stops the other listeners of an event", function()
    Stub.showDetail()
    WFJ.VoicePanel.update = function() error("broken") end
    assert.has_no.errors(function() WFJ.State.fire("modifier", true) end)
    assert.has_no.errors(function() WFJ.State.fire("enabled", true) end)
  end)

  it("the waiting list shows six rows and counts the rest; its words follow the language", function()
    Stub.showDetail()
    for i = 1, 8 do
      WFJ.VoiceQueue.push({ key = "x" .. i, name = "NPC " .. i, surface = "gossip", window = "GossipFrame" })
    end
    WFJ.State.fire("voiceQueue")
    local box = panel().box
    local shown = 0
    for _, row in ipairs(box.rows) do if row:IsShown() then shown = shown + 1 end end
    assert.are.equal(6, shown)
    assert.are.equal("次に読む（クリックで再生）ほか2件", box.header:GetText())
    assert.are.equal("NPC 1  ·  あいさつ", box.rows[1].text:GetText())
    Stub.keys.alt = true
    WFJ.Modifier.refresh()
    assert.are.equal("Up next (click to play), 2 more", box.header:GetText())
    Stub.keys.alt = false
    WFJ.Modifier.refresh()
  end)

  it("built in combat it shows whole; locked, it lets clicks through", function()
    _G.InCombatLockdown = function() return true end
    Stub.showDetail()
    assert.are.equal(1, panel().alpha)
    assert.is_true(panel().clicks)
    S.set("voice.panel.lock", true)
    assert.is_false(panel().clicks)
  end)

  it("look 5 draws the parchment's plain middle and frames the head", function()
    S.set("voice.panel.size", "strip")
    Stub.units.questnpc = { name = "Senani Thunderheart", guid = "Creature-0-1-0-1-1992-0000ABCD" }
    Stub.showDetail()
    assert.are.same({ 0.06, 0.78, 0.3, 0.7 }, panel().bg.coords)
    assert.is_true(panel().head.frame:IsShown())
  end)

  it("the reward panel's NPC is remembered too, and the quest window says which panel showed", function()
    local seen = {}
    WFJ.State.on("questShown", function(id, panelName) seen[#seen + 1] = id .. ":" .. panelName end)
    Stub.units.questnpc = { name = "Senani Thunderheart", guid = "Creature-0-1-0-1-1992-0000ABCD" }
    Stub.showReward()
    assert.are.equal(1992, db.voiceSpeakers["2-completion"].c)
    assert.are.same({ "2:reward" }, seen)
  end)

  it("with Panel size Off: a panel setting or a loading screen leaves the line playing; switched on mid-line, the "
    .. "window button still stops it", function()
    S.set("voice.panel.size", "off")
    Stub.showDetail()
    assert.are.equal("2-description", P.current())
    S.set("voice.panel.lock", true)
    assert.are.equal("2-description", P.current())
    frameWith("PLAYER_ENTERING_WORLD"):fire("PLAYER_ENTERING_WORLD")
    assert.are.equal("2-description", P.current())
    S.set("voice.panel.size", "full")
    local b = P.button("QuestFrame")
    b.scripts.OnClick(b)
    assert.is_nil(P.current())
  end)

  it("/wfj panel reset puts it back at the bottom centre; nothing else is a panel command", function()
    local said = {}
    local function say(fmt, ...) said[#said + 1] = fmt:format(...) end
    WFJ.VoiceQueue.opt.point = { "TOP", "TOP", 0, -50 }
    WFJ.VoicePanel.command({ "reset" }, say)
    assert.is_nil(WFJ.VoiceQueue.opt.point)
    WFJ.VoicePanel.command({ "look", "2" }, say)
    assert.are.equal("panel: /wfj panel reset puts the voice panel back at the bottom centre", said[#said])
  end)
end)

describe("Core/VoiceQueue", function()
  local Q
  before_each(function()
    Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
    WFJ = H.loadChunks({ "Core/Const.lua", "Core/State.lua", "Core/Settings.lua", "Core/Modifier.lua",
      "Core/VoiceQueue.lua" })
    S, Q = WFJ.Settings, WFJ.VoiceQueue
  end)

  it("keeps order, never holds a key twice, puts a line in front, drops a window's lines", function()
    S.load(nil, 1, {})
    Q.init({})
    assert.is_true(Q.push({ key = "a", window = "QuestFrame" }))
    assert.is_false(Q.push({ key = "a", window = "QuestFrame" }))
    Q.push({ key = "b", window = "GossipFrame" })
    Q.push({ key = "c", window = "QuestFrame" })
    Q.front({ key = "c", window = "QuestFrame" })
    assert.are.same({ "c", "a", "b" }, { Q.items[1].key, Q.items[2].key, Q.items[3].key })
    assert.is_true(Q.dropWindow("QuestFrame"))
    assert.are.same({ "b" }, { Q.items[1].key })
    Q.clear()
    assert.are.equal(0, Q.size())
  end)

  it("maps Panel size and style to the four looks and Off to the panel off; keeps only the position itself",
    function()
    local saved = S.load(nil, 1, {})
    Q.init(saved)
    assert.are.equal(4, Q.opt.look) -- Full, Parchment by default
    S.set("voice.panel.size", "strip")
    assert.are.equal(5, Q.opt.look)
    S.set("voice.panel.style", "dark")
    assert.are.equal(3, Q.opt.look)
    S.set("voice.panel.size", "full")
    assert.are.equal(1, Q.opt.look)
    S.set("voice.panel.size", "off")
    assert.is_false(Q.opt.on)
    assert.has_error(function() Q.opt.on = true end) -- a setting, never written through `opt`
    Q.opt.point = nil -- nothing to clear: no saved table appears
    assert.is_nil(saved.voicePanel)
    Q.opt.point = { "TOP", "TOP", 0, -20 }
    assert.are.same({ "TOP", "TOP", 0, -20 }, saved.voicePanel.point)
  end)

  it("an earlier build's switches carry into the dropdowns once and are dropped with the retired values", function()
    local saved = S.load({ schema = 1, settings = { ["voice.panel.strip"] = true, ["voice.panel.parchment"] = false,
      ["voice.panel.queueBox"] = true, ["voice.panel.ruby"] = true } }, 1, {})
    saved.voicePanel = { zoom = 1.2, queue = "box", point = { "TOP", "TOP", 0, -40 } }
    Q.init(saved)
    assert.are.equal("strip", S.get("voice.panel.size"))
    assert.are.equal("dark", S.get("voice.panel.style"))
    for _, id in ipairs({ "voice.panel.strip", "voice.panel.parchment", "voice.panel.queueBox", "voice.panel.ruby" }) do
      assert.is_nil(saved.settings[id], id)
    end
    assert.is_nil(saved.voicePanel.zoom)
    assert.is_nil(saved.voicePanel.queue)
    assert.are.same({ "TOP", "TOP", 0, -40 }, Q.opt.point)
  end)
end)

describe("UI/VoicePanelText: pages and their words", function()
  local T
  before_each(function()
    Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
    WFJ = H.loadChunks({ "Core/Const.lua", "Core/Compat.lua", "Core/Data.lua", "Core/Readings.lua", "UI/Font.lua",
      "UI/VoicePanelText.lua" })
    T = WFJ.VoicePanelText
  end)

  it("splits after 。！？ and line breaks, joins a short sentence to the next, and gives each page its share", function()
    local ja = "これは最初のとても長い文です。短い。これは三つ目の文で、少し長いです！"
    local pages, starts, segs = T.paginate(ja)
    assert.are.same({ "これは最初のとても長い文です。", "短い。これは三つ目の文で、少し長いです！" }, pages)
    assert.are.equal(0, starts[1])
    assert.is_true(starts[2] > 0.3 and starts[2] < 0.6)
    assert.are.equal(1, segs[1][1].from)
    assert.are.equal(#pages[1] + 1, segs[2][1].from)
    assert.are.same({ "" }, (T.paginate("")))
    -- a run of marks stays together: the next page never starts with one
    local runs = T.paginate("これは本当のことなのか！？そうだ、間違いなく本当のことだ。")
    assert.are.equal("これは本当のことなのか！？", runs[1])
    assert.are.equal("そうだ、間違いなく本当のことだ。", runs[2])
  end)

  it("an emote in angle brackets keeps its closing bracket: no page is only a mark", function()
    local ja = "<Constable Aondaは険しい表情を浮かべ、明らかに深く考え込んでいる。>"
    local pages, _, segs = T.paginate(ja)
    assert.are.same({ ja }, pages)
    assert.are.equal(1, segs[1][1].from)
    local wide = T.paginate("＜彼は静かに頷き、遠くの山をじっと見つめている。＞それから話し始めた。")
    assert.are.equal("＜彼は静かに頷き、遠くの山をじっと見つめている。＞", wide[1])
  end)

  it("a sentence longer than the look's lines is split after 、, and each piece keeps its bytes", function()
    local ja = "長い長い文章の始まりで、それから真ん中があって、最後にここで終わる。"
    local pages, _, segs = T.paginate(ja, 12)
    assert.are.same({ "長い長い文章の始まりで、", "それから真ん中があって、", "最後にここで終わる。" }, pages)
    for i, page in ipairs(pages) do assert.are.equal(page, ja:sub(segs[i][1].from, segs[i][1].from + #page - 1)) end
  end)

  it("a page's words are found in the whole line: an earlier sentence's word never steals the cursor", function()
    WFJ.Data.add("reading", { ["gossip:k"] = { text = "光=ひかり=1 あなた=あなた=2 共=とも=3 あります=あります=4 "
      .. "ように=ように=5 今日=きょう=6 何か=なにか=7 お手伝い=おてつだい=8 できる=できる=9 こと=こと=10 "
      .. "あります=あります=11" } })
    local item = { kind = "gossip", id = "k",
      ja = "光があなたと共にありますように、Padinnann。今日は何かお手伝いできることはありますか？" }
    local pages, _, segs = T.paginate(item.ja)
    local words = {}
    for _, sp in ipairs(T.pageSpans(item, segs[2], pages[2])) do words[#words + 1] = sp.word end
    assert.are.same({ "今日", "何か", "お手伝い", "できる", "こと", "あります" }, words)
    assert.are.equal(6, #WFJ.Readings.lookup("gossip", "k", pages[2])) -- on its own too: a later start finds all six
  end)

  it("a short sentence joined across a paragraph break keeps its words in the right place", function()
    WFJ.Data.add("reading", { ["gossip:p"] = { text = "来た=きた=1 今日=きょう=2 天気=てんき=3" } })
    local item = { kind = "gossip", id = "p", ja = "よく来た。\n\n今日は良い天気だ。" }
    local pages, _, segs = T.paginate(item.ja)
    assert.are.same({ "よく来た。今日は良い天気だ。" }, pages)
    local spans = T.pageSpans(item, segs[1], pages[1])
    local words = {}
    for _, sp in ipairs(spans) do
      words[#words + 1] = sp.word
      assert.are.equal(sp.word, pages[1]:sub(sp.first, sp.last)) -- each word where the page has it
    end
    assert.are.same({ "来た", "今日", "天気" }, words)
  end)
end)

describe("the head of a speaker who is not on screen", function()
  local Head, h, shown
  before_each(function()
    setup(true)
    Head = WFJ.VoicePanelHead
    h = Head.build(CreateFrame("Frame"))
    shown = nil
  end)
  after_each(function()
    WFJ.Data.displays = nil
    teardown()
  end)
  local function load(speaker, wanted)
    Head.load(h, { speaker = speaker }, wanted ~= false, function(s) shown = s end)
  end
  local function headEntries()
    local out = {}
    for _, e in ipairs(diag.entries) do if e.kind == "voicehead" then out[#out + 1] = e end end
    return out
  end

  it("the NPC on screen: once its model loads, its display id is remembered for that creature", function()
    Stub.units.questnpc = { name = "Senani Thunderheart", guid = "Creature-0-1-0-1-1992-0000ABCD" }
    Stub.showDetail()
    local m = panel().head.model
    assert.are.equal("questnpc", m.unit)
    m.scripts.OnModelLoaded(m)
    assert.are.same({ [1992] = 4864 }, db.voiceDisplays)
  end)

  it("never reads the display before the unit's model has loaded: the frame still answers the one before", function()
    WFJ.Data.displays = { [6119] = 4864 }
    load({ creature = 6119 }) -- the previous speaker, drawn from its display
    Stub.displayInfo = 4864 -- what the frame answers until the new model has loaded
    Stub.units.questnpc = { name = "Senani Thunderheart", guid = "Creature-0-1-0-1-1992-0000ABCD" }
    load({ creature = 1992, unit = "questnpc", guid = "Creature-0-1-0-1-1992-0000ABCD" })
    assert.are.equal("questnpc", h.model.unit)
    settle()
    assert.is_nil(db.voiceDisplays)
    Stub.displayInfo = 0 -- a load event that has no display yet is asked again on the next one
    h.model.scripts.OnModelLoaded(h.model)
    assert.is_nil(db.voiceDisplays)
    Stub.displayInfo = 5000
    h.model.scripts.OnModelLoaded(h.model)
    assert.are.same({ [1992] = 5000 }, db.voiceDisplays)
  end)

  it("a secret, missing or zero display id is never remembered", function()
    Stub.units.questnpc = { name = "Senani Thunderheart", guid = "Creature-0-1-0-1-1992-0000ABCD" }
    local secret = 4864
    _G.issecretvalue = function(v) return v == secret end
    Stub.showDetail()
    local m = panel().head.model
    m.scripts.OnModelLoaded(m)
    assert.is_nil(db.voiceDisplays)
    _G.issecretvalue = nil
    for _, d in ipairs({ 0, false }) do
      Stub.displayInfo = d or nil
      local fresh = Head.build(CreateFrame("Frame"))
      Head.load(fresh, { speaker = { creature = 1992, unit = "questnpc", guid = "Creature-0-1-0-1-1992-0000ABCD" } },
        true, function() end)
      fresh.model.scripts.OnModelLoaded(fresh.model)
      assert.are.equal("questnpc", fresh.model.unit)
      assert.is_nil(db.voiceDisplays)
    end
  end)

  it("draws the remembered display, else the shipped one, else asks by creature id", function()
    WFJ.Data.displays = { [6119] = 4864, [1992] = 111 }
    db.voiceDisplays = { [1992] = 555 }
    load({ creature = 1992 })
    assert.are.equal(555, h.model.display)
    load({ creature = 6119 })
    assert.are.equal(4864, h.model.display)
    load({ creature = 7 })
    assert.are.equal(7, h.model.creature)
    assert.is_nil(h.model.display)
    assert.is_true(shown)
  end)

  it("the quest log's replay draws the display remembered for the NPC who offered the quest", function()
    local fs = Stub.fontString(EN)
    WFJ.Render.show("questmap.info", "description", fs, EN, "quests", "quest.description", 2, { live = EN })
    db.voiceSpeakers = { ["2-description"] = { c = 1992, s = 2, n = "Senani Thunderheart", t = "Trainer" } }
    db.voiceDisplays = { [1992] = 555 }
    _G.QuestMapFrame_ShowQuestDetails(2)
    local b = WFJ.VoiceQuestLog.button()
    b.scripts.OnClick(b)
    assert.are.equal(555, panel().head.model.display)
  end)

  it("a model that loads after the settle is shown when it loads", function()
    Stub.modelFile = 0
    load({ creature = 7 })
    settle()
    assert.is_false(shown)
    assert.are.equal(0, h.model.alpha)
    Stub.modelFile = 118355
    h.model.scripts.OnModelLoaded(h.model)
    assert.is_true(shown)
    assert.are.equal(1, h.model.alpha)
  end)

  it("a late model is shown for the speaker the head is on now, not one it moved on from", function()
    Stub.modelFile = 0
    load({ creature = 7 })
    settle()
    WFJ.Data.displays = { [6119] = 4864 }
    Stub.modelFile = 118355
    load({ creature = 6119 }) -- moved on: shown at once, the earlier wait is gone
    shown = nil
    h.model.scripts.OnModelLoaded(h.model)
    assert.is_nil(shown)
    assert.are.equal(4864, h.model.display)
  end)

  it("a late model shows nothing once the head is turned off", function()
    Stub.modelFile = 0
    load({ creature = 7 })
    settle()
    load({ creature = 7 }, false)
    shown = nil
    Stub.modelFile = 118355
    h.model.scripts.OnModelLoaded(h.model)
    assert.is_nil(shown)
    assert.are.equal(0, h.model.alpha)
  end)

  it("each head drawn without the NPC on screen leaves one log entry naming its source", function()
    WFJ.Data.displays = { [6119] = 4864 }
    db.voiceDisplays = { [1992] = 555 }
    load({ creature = 1992 })
    settle()
    load({ creature = 6119 })
    settle()
    Stub.modelFile = 0
    load({ creature = 7 })
    settle()
    Stub.modelFile = 118355
    h.model.scripts.OnModelLoaded(h.model)
    local got = {}
    for _, e in ipairs(headEntries()) do got[#got + 1] = { e.msg, e.display } end
    assert.are.same({
      { "saved 1992 model", 555 },
      { "shipped 6119 model", 4864 },
      { "creature 7 no model" },
      { "late creature 7" },
    }, got)
  end)
end)
