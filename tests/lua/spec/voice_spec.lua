local H = require("tests.lua.spec.helpers")
local Stub = require("tests.lua.spec.wow_stub")

local FILES = { "Core/Const.lua", "Core/Compat.lua", "Core/State.lua", "Core/Settings.lua", "Core/Voice.lua",
  "Core/Modifier.lua", "Core/Translator.lua", "Core/SurfaceState.lua", "Core/Normalize.lua", "Core/Hash.lua",
  "Core/Collector.lua", "Core/UIStringKeys.lua", "Core/UIStrings.lua", "UI/Font.lua", "UI/Frames.lua", "UI/Render.lua",
  "Core/VoiceQueue.lua", "UI/VoicePlayer.lua", "UI/ButtonText.lua", "UI/Labels.lua", "UI/NameLabels.lua",
  "UI/QuestFrame.lua" }

local DATA = {
  ["quest.title"] = { [2] = { ja = "Sharptalonの鉤爪", status = "." }, [3] = { ja = "別のクエスト", status = "." } },
  ["quest.description"] = { [2] = { ja = "御機嫌よう、{name}。Silverwind Refugeへ行け。", status = "." },
    [3] = { ja = "二つ目の依頼", status = "." } },
  ["quest.objectives"] = { [2] = { ja = "Sharptalonを倒せ", status = "." } },
  ["quest.completion"] = { [2] = { ja = "よくやった", status = "." } },
  ["quest.progress"] = { [2] = { ja = "まだか？", status = "." } },
}

describe("Core/Voice: the pack registry and the decision", function()
  local WFJ, V
  local settings, revealed, enabled

  before_each(function()
    WFJ = {}
    H.loadPure("Core/Hash.lua", nil, WFJ)
    H.loadPure("Core/Voice.lua", nil, WFJ) -- pure: no frame, no sound API, no global
    V = WFJ.Voice
    settings = { ["voice.enabled"] = true, ["voice.offer"] = true, ["voice.progress"] = true,
      ["voice.turnin"] = true, ["voice.greeting"] = true }
    revealed, enabled = false, true
    V.init({
      lookup = function(kind, id) return DATA[kind] and DATA[kind][id] end,
      hash = WFJ.Hash.key,
      setting = function(id) return settings[id] end,
      revealed = function() return revealed end,
      enabled = function() return enabled end,
    })
  end)

  local function pack(lines)
    return { format = 1, folder = "WoWForeverJapanese_Voice", lines = lines }
  end

  local function entry(file, ja, seconds) return { file, WFJ.Hash.key(ja), seconds } end

  it("registers a valid table and drops malformed entries, counting them", function()
    local n, bad = V.register(pack({
      ["2-description"] = entry("2-description.mp3", DATA["quest.description"][2].ja, 4.2),
      ["2-progress"] = { "../../Other/evil.mp3", WFJ.Hash.key("x"), 1 }, -- outside the Sound folder
      ["2-completion"] = { "2-completion.mp3", "nothex", 1 },
      ["g-0123456789abcdef"] = { "g-0123456789abcdef.mp3", "0123456789ABCDEF" }, -- no length is fine
    }))
    assert.are.equal(2, n)
    assert.are.equal(2, bad)
    assert.is_true(V.hasPack())
    assert.are.same({ registered = 2, invalid = 2, matched = 0, missing = 0, stale = 0 }, V.counts)
  end)

  it("refuses a table of another format or folder as a whole", function()
    assert.are.same({ 0, 1 }, { V.register({ format = 4, folder = "WoWForeverJapanese_Voice", lines = {} }) })
    assert.are.same({ 0, 1 }, { V.register({ format = 2, folder = "WoWForeverJapanese_Voice/../X", lines = {} }) })
    assert.are.same({ 0, 1 }, { V.register(pack(nil)) })
    assert.are.same({ 0, 1 }, { V.register({ format = 1, folder = "SomeOtherAddon", lines = {} }) })
    assert.is_false(V.hasPack())
  end)

  it("keys a quest field by quest id and gossip by its key, nothing else", function()
    assert.are.equal("456-description", V.packKey("quest.description", 456))
    assert.are.equal("g-0a044ece3562b58d", V.packKey("gossip", "0a044ece3562b58d"))
    assert.are.equal("b-0a044ece3562b58d", V.packKey("book", "0a044ece3562b58d"))
    assert.is_nil(V.packKey("quest.description", "456"))
    assert.is_nil(V.packKey("item.description", 4))
    assert.is_nil(V.packKey("ui", "QUEST_LOG"))
  end)

  it("voices only the offer, progress, turn-in and greeting lines", function()
    V.register(pack({ ["2-description"] = entry("2-description.mp3", DATA["quest.description"][2].ja, 4.2) }))
    local path, seconds = V.decide("questframe.detail", "description", "quest.description", 2)
    assert.are.equal("Interface\\AddOns\\WoWForeverJapanese_Voice\\Sound\\2-description.mp3", path)
    assert.are.equal(4.2, seconds)
    assert.are.same({ nil, "kind" }, { V.decide("questframe.detail", "objectives", "quest.objectives", 2) })
    assert.are.same({ nil, "kind" }, { V.decide("questframe.detail", "title", "quest.title", 2) })
    assert.are.same({ nil, "kind" }, { V.decide("gossip", "option1", "gossip", "0123456789abcdef") })
    assert.are.same({ nil, "kind" }, { V.decide("tooltip", "description", "quest.description", 2) })
  end)

  it("stays silent when switched off, when English is showing, and without a pack", function()
    assert.are.same({ nil, "nopack" }, { V.decide("questframe.detail", "description", "quest.description", 2) })
    V.register(pack({ ["2-description"] = entry("2-description.mp3", DATA["quest.description"][2].ja, 4.2) }))
    settings["voice.offer"] = false
    assert.are.same({ nil, "off" }, { V.decide("questframe.detail", "description", "quest.description", 2) })
    settings["voice.offer"], settings["voice.enabled"] = true, false
    assert.are.same({ nil, "off" }, { V.decide("questframe.detail", "description", "quest.description", 2) })
    settings["voice.enabled"] = true
    revealed = true
    assert.are.same({ nil, "english" }, { V.decide("questframe.detail", "description", "quest.description", 2) })
    revealed, enabled = false, false
    assert.are.same({ nil, "english" }, { V.decide("questframe.detail", "description", "quest.description", 2) })
  end)

  it("a line with no file, or whose Japanese changed since the file was made, plays nothing", function()
    V.register(pack({ ["2-description"] = entry("2-description.mp3", "an older Japanese", 4.2) }))
    assert.are.same({ nil, "stale", "WoWForeverJapanese_Voice" }, -- the pack whose audio is older
      { V.decide("questframe.detail", "description", "quest.description", 2) })
    assert.are.same({ nil, "missing" }, { V.decide("questframe.progress", "progress", "quest.progress", 2) })
    assert.are.equal(1, V.counts.stale)
    assert.are.equal(1, V.counts.missing)
    assert.are.equal(0, V.counts.matched)
  end)

  describe("first time only", function()
    local heard
    local G = "0a044ece3562b58d"
    before_each(function()
      heard = {}
      settings["voice.greetingOnce"], settings["voice.questOnce"] = true, false
      DATA.gossip = { [G] = { ja = "ようこそ、旅の方。", status = "." } }
      V.init({
        lookup = function(kind, id) return DATA[kind] and DATA[kind][id] end,
        hash = WFJ.Hash.key,
        setting = function(id) return settings[id] end,
        revealed = function() return revealed end,
        enabled = function() return enabled end,
        heard = function() return heard end,
      })
      V.register(pack({
        ["g-" .. G] = entry("g-" .. G .. ".mp3", DATA.gossip[G].ja, 2),
        ["2-description"] = entry("2-description.mp3", DATA["quest.description"][2].ja, 4.2),
      }))
    end)
    after_each(function() DATA.gossip = nil end)

    it("a greeting plays the first time, is remembered by key and Japanese hash, and stays quiet after", function()
      assert.is_string((V.decide("gossip", "greeting", "gossip", G)))
      assert.are.same({}, heard) -- deciding records nothing: the player marks a line once it has started
      V.markHeard("gossip", "greeting", "gossip", G)
      assert.are.same({ ["g-" .. G] = WFJ.Hash.key(DATA.gossip[G].ja) }, heard)
      assert.are.same({ nil, "heard" }, { V.decide("gossip", "greeting", "gossip", G) })
      assert.are.same({ nil, "heard" }, { V.decide("dialogueui.gossip", "greeting", "gossip", G) })
      -- the play button only asks: it still gets the file
      assert.is_string((V.decide("gossip", "greeting", "gossip", G, nil, true)))
    end)

    it("only asking never records a greeting as heard", function()
      assert.is_string((V.decide("gossip", "greeting", "gossip", G, nil, true)))
      assert.are.same({}, heard)
    end)

    it("a greeting whose Japanese changed plays once more and the record takes the new hash", function()
      heard["g-" .. G] = WFJ.Hash.key("an older Japanese")
      assert.is_string((V.decide("gossip", "greeting", "gossip", G)))
      V.markHeard("gossip", "greeting", "gossip", G)
      assert.are.equal(WFJ.Hash.key(DATA.gossip[G].ja), heard["g-" .. G])
    end)

    it("off: a greeting plays every time; quest lines play every time unless their own setting is on", function()
      settings["voice.greetingOnce"] = false
      for _ = 1, 2 do
        assert.is_string((V.decide("gossip", "greeting", "gossip", G)))
        V.markHeard("gossip", "greeting", "gossip", G)
      end
      assert.are.same({}, heard)
      for _ = 1, 2 do
        assert.is_string((V.decide("questframe.detail", "description", "quest.description", 2)))
        V.markHeard("questframe.detail", "description", "quest.description", 2)
      end
      settings["voice.questOnce"] = true
      assert.is_string((V.decide("questframe.detail", "description", "quest.description", 2)))
      V.markHeard("questframe.detail", "description", "quest.description", 2)
      assert.are.same({ nil, "heard" }, { V.decide("dialogueui.detail", "description", "quest.description", 2) })
    end)

    it("the greeting's own off switch is not changed by it", function()
      settings["voice.greeting"] = false
      assert.are.same({ nil, "off" }, { V.decide("gossip", "greeting", "gossip", G) })
      assert.are.same({}, heard)
    end)

    it("books play every time and are never recorded, whatever the first time only settings say", function()
      local B = "1122334455667788"
      DATA.book = { [B] = { ja = "古い本の一頁。", status = "." } }
      settings["voice.books"], settings["voice.questOnce"] = true, true
      V.register(pack({ ["b-" .. B] = entry("b-" .. B .. ".mp3", DATA.book[B].ja, 3) }))
      for _ = 1, 2 do
        assert.is_string((V.decide("itemtext", "page", "book", B)))
        V.markHeard("itemtext", "page", "book", B)
      end
      assert.are.same({}, heard)
      DATA.book = nil
    end)

    it("the record holds only pack keys and 16-hex hashes", function()
      V.markHeard("gossip", "greeting", "gossip", G)
      settings["voice.questOnce"] = true
      V.markHeard("questframe.detail", "description", "quest.description", 2)
      for k, v in pairs(heard) do
        assert.is_truthy(k:match("^g%-%x+$") or k:match("^%d+%-%a+$"), k)
        assert.is_truthy(type(v) == "string" and #v == 16 and v:match("^%x+$"), k)
      end
    end)
  end)

  it("hashes the shipped Japanese with its tokens unfilled", function()
    -- the pipeline speaks {name} as 冒険者 but hashes the text as shipped, so the match never depends on the player
    V.register(pack({ ["2-description"] = entry("2-description.mp3", "御機嫌よう、{name}。Silverwind Refugeへ行け。") }))
    assert.is_string((V.decide("questframe.detail", "description", "quest.description", 2)))
  end)

  local desc = DATA["quest.description"][2].ja
  local PATH = "Interface\\AddOns\\%s\\Sound\\%s"

  it("packs merge, and a pack registering again replaces only its own lines", function()
    V.register({ format = 2, folder = "WoWForeverJapanese_Voice_1",
      lines = { ["2-description"] = entry("a.mp3", desc, 1) } })
    V.register({ format = 2, folder = "WoWForeverJapanese_Voice_2",
      lines = { ["3-description"] = entry("b.mp3", "x", 1), ["2-progress"] = entry("c.mp3", "y", 1) } })
    assert.are.same({ WoWForeverJapanese_Voice_1 = 1, WoWForeverJapanese_Voice_2 = 2 }, V.packs())
    assert.are.equal(3, V.counts.registered)
    V.register({ format = 2, folder = "WoWForeverJapanese_Voice_2",
      lines = { ["3-description"] = entry("b.mp3", "x", 1) } })
    assert.are.equal(2, V.counts.registered)
    assert.are.equal(PATH:format("WoWForeverJapanese_Voice_1", "a.mp3"),
      (V.decide("questframe.detail", "description", "quest.description", 2)))
  end)

  it("a pack registering again also drops the creatures and error lines it brought before", function()
    local F = "WoWForeverJapanese_Voice_1"
    local line = { "2-description.mp3", WFJ.Hash.key(desc), 3, v = { deep = { "2-description_deep.mp3", 2 } } }
    V.register({ format = 2, folder = F, creatures = { [10] = "deep" }, lines = { ["2-description"] = line },
      errors = { kinds = { [10] = "outofrange" }, voices = { ["tauren-f"] = { outofrange = { "e-o.mp3", 1 } } } } })
    settings["voice.errors"] = true
    assert.are.same({ PATH:format(F, "2-description_deep.mp3"), 2 },
      { V.decide("questframe.detail", "description", "quest.description", 2, { creature = 10 }) })
    assert.is_true(V.hasErrors("Tauren", 3))
    V.register({ format = 2, folder = F, lines = { ["2-description"] = line } }) -- the same pack, rebuilt
    assert.are.same({ PATH:format(F, "2-description.mp3"), 3 },
      { V.decide("questframe.detail", "description", "quest.description", 2, { creature = 10 }) })
    assert.is_false(V.hasErrors("Tauren", 3))
  end)

  it("the character's error lines speak in the voice the player chose; a voice no pack carries plays their own",
  function()
    local F = "WoWForeverJapanese_Voice"
    settings["voice.errors"] = true
    V.register({ format = 2, folder = F, lines = {}, errors = { kinds = { [10] = "outofrange", [15] = "nomana" },
      voices = {
        ["tauren-f"] = { outofrange = { "e-o-tauren-f.mp3", 1 }, ERR_X = { "e-x-tauren-f.mp3", 1.1 },
          nomana = { "e-n-tauren-f.mp3", 1.2 } },
        ["dwarf-m"] = { outofrange = { "e-o-dwarf-m.mp3", 2 } },
        qdwarffemaleguard = { outofrange = { "e-o-qdwarffemaleguard.mp3", 3 },
          ERR_X = { "e-x-qdwarffemaleguard.mp3", 3.1 } } } } })
    local function file(id, message) return { V.errorFile(id, "Tauren", 3, message) } end
    settings["voice.errorVoice"] = "auto" -- the voice of the character's race and sex
    assert.are.same({ PATH:format(F, "e-o-tauren-f.mp3"), 1 }, file(10))
    settings["voice.errorVoice"] = "dwarf-m" -- a player voice
    assert.are.same({ PATH:format(F, "e-o-dwarf-m.mp3"), 2 }, file(10))
    settings["voice.errorVoice"] = "qdwarffemaleguard" -- an NPC voice: the message on screen, else the kind's line
    assert.are.same({ PATH:format(F, "e-x-qdwarffemaleguard.mp3"), 3.1 }, file(10, "ERR_X"))
    assert.are.same({ PATH:format(F, "e-o-qdwarffemaleguard.mp3"), 3 }, file(10))
    assert.are.same({ PATH:format(F, "e-n-tauren-f.mp3"), 1.2 }, file(15)) -- a line the chosen voice lacks
    settings["voice.errorVoice"] = "qorcmaleguard" -- carried by no pack
    assert.are.same({ PATH:format(F, "e-o-tauren-f.mp3"), 1 }, file(10))
    settings["voice.errorVoice"] = nil -- saved by a version without the setting
    assert.are.same({ PATH:format(F, "e-o-tauren-f.mp3"), 1 }, file(10))
    assert.are.same({ nil, "kind" }, file(99))
    -- the chosen voice never stands in for the character's own: without them nothing plays (the English is not muted)
    settings["voice.errorVoice"] = "qdwarffemaleguard"
    assert.are.same({ nil, "nopack" }, { V.errorFile(10, "Dwarf", 3) })
    assert.is_true(V.hasErrorVoice("qdwarffemaleguard"))
    assert.is_false(V.hasErrorVoice("qorcmaleguard"))
  end)

  it("a creature two packs carry keeps its voice when one of them registers again without it", function()
    local line = { "2-description.mp3", WFJ.Hash.key(desc), 3, v = { deep = { "2-description_deep.mp3", 2 } } }
    V.register({ format = 2, folder = "WoWForeverJapanese_VoiceA", creatures = { [10] = "deep" },
      lines = { ["2-description"] = line } })
    V.register({ format = 2, folder = "WoWForeverJapanese_VoiceB", creatures = { [10] = "deep" },
      lines = { ["3-description"] = entry("b.mp3", "x", 1) } })
    V.register({ format = 2, folder = "WoWForeverJapanese_VoiceB", lines = {} }) -- B rebuilt without creature 10
    assert.are.same({ PATH:format("WoWForeverJapanese_VoiceA", "2-description_deep.mp3"), 2 },
      { V.decide("questframe.detail", "description", "quest.description", 2, { creature = 10 }) })
    V.register({ format = 2, folder = "WoWForeverJapanese_VoiceA", lines = { ["2-description"] = line } })
    assert.are.same({ PATH:format("WoWForeverJapanese_VoiceA", "2-description.mp3"), 3 },
      { V.decide("questframe.detail", "description", "quest.description", 2, { creature = 10 }) })
  end)

  it("a line several creatures say plays the voice of the one on screen, else its main voice", function()
    V.register({ format = 2, folder = "WoWForeverJapanese_Voice",
      creatures = { [10] = "deep", [11] = { "deep", "soft" } },
      lines = { ["2-description"] = { "2-description.mp3", WFJ.Hash.key(desc), 3,
        v = { deep = { "2-description_deep.mp3", 2.5 }, soft = { "2-description_soft.mp3", 2 } } } } })
    local function play(who) return { V.decide("questframe.detail", "description", "quest.description", 2, who) } end
    local F = "WoWForeverJapanese_Voice"
    assert.are.same({ PATH:format(F, "2-description_deep.mp3"), 2.5 }, play({ creature = 10 }))
    assert.are.same({ PATH:format(F, "2-description_soft.mp3"), 2 }, play({ creature = 11, sex = 3 }))
    assert.are.same({ PATH:format(F, "2-description_deep.mp3"), 2.5 }, play({ creature = 11, sex = 2 }))
    assert.are.same({ PATH:format(F, "2-description.mp3"), 3 }, play({ creature = 99 }))
    assert.are.same({ PATH:format(F, "2-description.mp3"), 3 }, play(nil))
  end)

  it("a book page is voiced on the book window and switched off by its own setting", function()
    DATA.book = { ["0a044ece3562b58d"] = { ja = "ページ", status = "." } }
    settings["voice.books"] = true
    V.register(pack({ ["b-0a044ece3562b58d"] = entry("b-0a044ece3562b58d.mp3", "ページ", 2) }))
    assert.is_string((V.decide("itemtext", "page", "book", "0a044ece3562b58d")))
    settings["voice.books"] = false
    assert.are.same({ nil, "off" }, { V.decide("itemtext", "page", "book", "0a044ece3562b58d") })
    DATA.book = nil
  end)

  it("a sectioned or missing Japanese plays nothing", function()
    V.register(pack({ ["9-description"] = { "9-description.mp3", WFJ.Hash.key("x") } }))
    assert.are.same({ nil, "notext" }, { V.decide("questframe.detail", "description", "quest.description", 9) })
  end)
end)

-- With the voice panel Off: the player as it was before the panel (one line at a time, stopped by the reveal key
-- and the window closing). voice_panel_spec.lua covers it with the panel on.
describe("UI/VoicePlayer: playing the pack's line in the quest window (voice panel Off)", function()
  local WFJ, S, db, sounds, stopped, timers, cvars, willPlay

  local function setQuest(id)
    Stub.quest = { id = id, title = "Sharptalon's Claw", description = "Kill Sharptalon at Silverwind Refuge.",
      objectives = "Bring Sharptalon's Claw to Senani Thunderheart.", progress = "Did you get it?",
      completion = "Well done." }
  end

  local function packLines()
    local lines = {}
    for _, k in ipairs({ { 2, "description" }, { 2, "progress" }, { 2, "completion" }, { 3, "description" } }) do
      local ja = DATA["quest." .. k[2]][k[1]].ja
      lines[k[1] .. "-" .. k[2]] = { k[1] .. "-" .. k[2] .. ".mp3", WFJ.Hash.key(ja), 3.0 }
    end
    return lines
  end

  local function runTimers()
    local due = timers
    timers = {}
    for _, t in ipairs(due) do t.fn() end
  end

  before_each(function()
    Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
    Stub.installQuestAPI(); Stub.installTooltipAPI()
    sounds, stopped, timers, cvars, willPlay = {}, {}, {}, { Sound_EnableDialog = "1" }, true
    _G.PlaySoundFile = function(path, channel)
      sounds[#sounds + 1] = { path = path, channel = channel }
      if not willPlay then return false end
      return true, #sounds
    end
    _G.StopSound = function(handle) stopped[#stopped + 1] = handle end
    _G.C_CVar = {
      GetCVar = function(name) return cvars[name] end,
      SetCVar = function(name, value) cvars[name] = tostring(value) end,
    }
    _G.C_Timer = { After = function(delay, fn) timers[#timers + 1] = { delay = delay, fn = fn } end }
    WFJ = H.loadChunks(FILES)
    S = WFJ.Settings
    WFJ.Compat.init(function(name) return _G[name] end)
    db = S.load(nil, 1, {})
    WFJ.VoiceQueue.init(db)
    S.set("voice.panel.size", "off")
    WFJ.Render.init(WFJ.Translator.new({
      enabled = function() return WFJ.State.enabled end,
      areaEnabled = WFJ.State.areaEnabled,
      showsEnglish = WFJ.Modifier.english,
      lookup = function(kind, id) return DATA[kind] and DATA[kind][id] end,
      marker = function(n) return S.get("marker." .. n) end,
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
    WFJ.Voice.register({ format = 1, folder = "WoWForeverJapanese_Voice", lines = packLines() })
    setQuest(2)
  end)

  after_each(function()
    _G.PlaySoundFile, _G.StopSound, _G.C_CVar, _G.C_Timer = nil, nil, nil, nil
  end)

  it("plays the offer on the Master channel when the window shows its Japanese, and mutes the English voice", function()
    Stub.showDetail()
    assert.are.equal(1, #sounds)
    assert.are.equal("Interface\\AddOns\\WoWForeverJapanese_Voice\\Sound\\2-description.mp3", sounds[1].path)
    assert.are.equal("Master", sounds[1].channel)
    assert.are.equal("0", cvars.Sound_EnableDialog)
    assert.is_true(db.voiceDialogMuted)
    assert.are.equal("2-description", WFJ.VoicePlayer.current())
    assert.are.equal(3.5, timers[1].delay) -- the pack's length plus the margin
  end)

  it("puts the English voice back when the line ends", function()
    Stub.showDetail()
    runTimers()
    assert.are.equal("1", cvars.Sound_EnableDialog)
    assert.is_nil(db.voiceDialogMuted)
    assert.is_nil(WFJ.VoicePlayer.current())
  end)

  it("plays progress and turn-in on their panels", function()
    Stub.showProgress()
    assert.are.equal("Interface\\AddOns\\WoWForeverJapanese_Voice\\Sound\\2-progress.mp3", sounds[1].path)
    Stub.showReward()
    assert.are.equal("Interface\\AddOns\\WoWForeverJapanese_Voice\\Sound\\2-completion.mp3", sounds[2].path)
    assert.are.same({ 1 }, stopped) -- the turn-in stopped the progress line
  end)

  it("stops when the window closes", function()
    Stub.showDetail()
    QuestFrame:Hide()
    assert.are.same({ 1 }, stopped)
    assert.are.equal("1", cvars.Sound_EnableDialog)
    assert.is_nil(WFJ.VoicePlayer.current())
    runTimers() -- the old line's end timer finds nothing to do
    assert.are.equal("1", cvars.Sound_EnableDialog)
  end)

  it("stops when the reveal key goes down, and does not start again when it comes up", function()
    Stub.showDetail()
    Stub.keys.alt = true
    WFJ.Modifier.refresh()
    assert.are.same({ 1 }, stopped)
    Stub.keys.alt = false
    WFJ.Modifier.refresh() -- a refresh shows the Japanese again but never starts a line
    assert.are.equal(1, #sounds)
  end)

  it("never plays while the reveal key is held", function()
    Stub.keys.alt = true
    WFJ.Modifier.refresh()
    Stub.showDetail()
    assert.are.equal(0, #sounds)
    Stub.keys.alt = false
  end)

  it("stops when translation or voice is switched off", function()
    Stub.showDetail()
    S.set("enabled", false)
    assert.are.same({ 1 }, stopped)
    S.set("enabled", true)
    setQuest(3)
    Stub.showDetail()
    assert.are.equal(2, #sounds)
    S.set("voice.enabled", false)
    assert.are.same({ 1, 2 }, stopped)
    setQuest(2)
    Stub.showDetail()
    assert.are.equal(2, #sounds) -- off: nothing new
  end)

  it("a kind switched off is not voiced", function()
    S.set("voice.offer", false)
    Stub.showDetail()
    assert.are.equal(0, #sounds)
    Stub.showProgress()
    assert.are.equal(1, #sounds)
  end)

  it("a new quest's line replaces the one playing; the same line shown again is not restarted", function()
    Stub.showDetail()
    WFJ.VoicePlayer.onShown("questframe.detail", "description", "quest.description", 2)
    assert.are.equal(1, #sounds)
    setQuest(3)
    Stub.showDetail()
    assert.are.equal(2, #sounds)
    assert.are.same({ 1 }, stopped)
    assert.are.equal("3-description", WFJ.VoicePlayer.current())
  end)

  it("leaves the English voice alone when the player had it off, or when the setting says so", function()
    cvars.Sound_EnableDialog = "0"
    Stub.showDetail()
    assert.is_nil(db.voiceDialogMuted)
    QuestFrame:Hide()
    assert.are.equal("0", cvars.Sound_EnableDialog) -- never turned on by us
    cvars.Sound_EnableDialog = "1"
    S.set("voice.muteDialog", false)
    Stub.showDetail()
    assert.are.equal("1", cvars.Sound_EnableDialog)
    assert.is_nil(db.voiceDialogMuted)
  end)

  it("a line the client refuses to play puts the English voice back at once", function()
    willPlay = false
    Stub.showDetail()
    assert.are.equal(1, #sounds)
    assert.are.equal("1", cvars.Sound_EnableDialog)
    assert.are.equal(1, WFJ.VoicePlayer.counts.refused)
    assert.is_nil(WFJ.VoicePlayer.current())
  end)

  it("a reload or crash during a line: the next load puts the English voice back", function()
    db.voiceDialogMuted = true
    cvars.Sound_EnableDialog = "0"
    local P = WFJ.VoicePlayer
    P.init(db)
    assert.are.equal("1", cvars.Sound_EnableDialog)
    assert.is_nil(db.voiceDialogMuted)
  end)

  it("logout stops the line and puts the English voice back", function()
    Stub.showDetail()
    WFJ.VoicePlayer.stop() -- what Main runs on PLAYER_LOGOUT
    assert.are.equal("1", cvars.Sound_EnableDialog)
    assert.is_nil(db.voiceDialogMuted)
  end)

  it("the button shows pause while the line plays, the play arrow once it ends, gone once the window closes", function()
    local b = WFJ.VoicePlayer.button("QuestFrame")
    assert.is_false(b:IsShown()) -- nothing played yet
    assert.are.same({ "TOPRIGHT", QuestFrame, "TOPRIGHT", -8, -31 }, b.point)
    Stub.showDetail()
    assert.is_true(b:IsShown())
    assert.are.equal("Interface\\TimeManager\\PauseButton", b.textures.normal)
    runTimers()
    assert.is_true(b:IsShown())
    assert.are.equal("Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up", b.textures.normal)
    QuestFrame:Hide()
    assert.is_false(b:IsShown())
  end)

  it("a click stops the line; a second click plays it again from the start", function()
    Stub.showDetail()
    local b = WFJ.VoicePlayer.button("QuestFrame")
    b.scripts.OnClick(b)
    assert.are.same({ 1 }, stopped)
    assert.are.equal("Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up", b.textures.normal)
    assert.are.equal("1", cvars.Sound_EnableDialog)
    b.scripts.OnClick(b)
    assert.are.equal(2, #sounds)
    assert.are.equal(sounds[1].path, sounds[2].path)
    assert.are.equal("Interface\\TimeManager\\PauseButton", b.textures.normal)
    assert.are.equal("0", cvars.Sound_EnableDialog)
  end)

  it("a click never plays while English is showing or voice is off", function()
    Stub.showDetail()
    local b = WFJ.VoicePlayer.button("QuestFrame")
    b.scripts.OnClick(b) -- stop
    Stub.keys.alt = true
    WFJ.Modifier.refresh()
    b.scripts.OnClick(b)
    assert.are.equal(1, #sounds)
    Stub.keys.alt = false
    WFJ.Modifier.refresh()
    S.set("voice.enabled", false)
    b.scripts.OnClick(b)
    assert.are.equal(1, #sounds)
  end)

  it("a new line of the window with no file hides the button, so it never replays the previous line", function()
    Stub.showDetail()
    local b = WFJ.VoicePlayer.button("QuestFrame")
    WFJ.Voice.register({ format = 1, folder = "WoWForeverJapanese_Voice", lines = {} })
    Stub.showProgress()
    assert.is_false(b:IsShown())
    assert.is_nil(WFJ.VoicePlayer.current())
  end)

  it("a line heard before stays quiet but its play button plays it, never the previous line", function()
    S.set("voice.questOnce", true)
    Stub.showDetail()
    assert.are.equal(1, #sounds)
    runTimers() -- the line ends
    Stub.showProgress()
    assert.are.equal(2, #sounds)
    runTimers()
    Stub.showDetail() -- the offer again: heard
    assert.are.equal(2, #sounds)
    local b = WFJ.VoicePlayer.button("QuestFrame")
    assert.is_true(b:IsShown())
    b.scripts.OnClick(b)
    assert.are.equal(3, #sounds)
    assert.are.equal("Interface\\AddOns\\WoWForeverJapanese_Voice\\Sound\\2-description.mp3", sounds[3].path)
  end)

  describe("the English voice muted as the window opens", function()
    it("a window whose line will be read turns the English voice off at the event, before its text", function()
      Stub.fireAll("QUEST_DETAIL")
      assert.are.equal("0", cvars.Sound_EnableDialog) -- the NPC's greeting starts as the window opens
      assert.are.equal(0, #sounds)
      Stub.showDetail()
      assert.are.equal(1, #sounds)
      runTimers() -- the deadline and the line's end
      assert.are.equal("1", cvars.Sound_EnableDialog)
    end)

    it("the mute is given back after its deadline when no line started", function()
      Stub.fireAll("QUEST_PROGRESS")
      assert.are.equal("0", cvars.Sound_EnableDialog)
      for _, t in ipairs(timers) do assert.are.equal(1.5, t.delay) end
      runTimers()
      assert.are.equal("1", cvars.Sound_EnableDialog)
      assert.are.equal(0, #sounds)
    end)

    it("the mute is given back at once when the window's line turns out not to play", function()
      Stub.fireAll("QUEST_DETAIL")
      WFJ.Voice.register({ format = 1, folder = "WoWForeverJapanese_Voice", lines = {} }) -- the file is gone
      Stub.showDetail()
      assert.are.equal("1", cvars.Sound_EnableDialog)
    end)

    it("a window with no line, a line heard before, or a kind switched off keeps the NPC's English", function()
      setQuest(5) -- no Japanese and no file
      Stub.fireAll("QUEST_DETAIL")
      assert.are.equal("1", cvars.Sound_EnableDialog)
      setQuest(2)
      S.set("voice.offer", false)
      Stub.fireAll("QUEST_DETAIL")
      assert.are.equal("1", cvars.Sound_EnableDialog)
      S.set("voice.offer", true)
      S.set("voice.questOnce", true)
      Stub.showDetail()
      runTimers()
      Stub.fireAll("QUEST_DETAIL") -- heard: nothing will be read, so the NPC keeps its voice
      assert.are.equal("1", cvars.Sound_EnableDialog)
    end)

    it("leaves the English voice alone when the player had it off, or when the setting says so", function()
      cvars.Sound_EnableDialog = "0"
      Stub.fireAll("QUEST_DETAIL")
      runTimers()
      assert.are.equal("0", cvars.Sound_EnableDialog)
      cvars.Sound_EnableDialog = "1"
      S.set("voice.muteDialog", false)
      Stub.fireAll("QUEST_DETAIL")
      assert.are.equal("1", cvars.Sound_EnableDialog)
    end)

    it("another translated line (a tooltip, the window's title) does not give the mute back", function()
      Stub.fireAll("QUEST_DETAIL")
      WFJ.State.fire("lineShown", "tooltip", "1", "ui", "ITEM_LEVEL") -- a line no voice kind covers
      WFJ.State.fire("lineShown", "questframe.detail", "title", "quest.title", 2)
      assert.are.equal("0", cvars.Sound_EnableDialog)
      Stub.showDetail()
      assert.are.equal(1, #sounds)
    end)

    describe("NPC greetings", function()
      local G = "0a044ece3562b58d"
      local text
      before_each(function()
        text = "Greetings, traveller."
        DATA.gossip = { [G] = { ja = "ようこそ、旅の方。", status = "." } }
        _G.C_GossipInfo = { GetText = function() return text end }
        WFJ.ShippedGossipKey = function(t) return t == "Greetings, traveller." and G or nil end
        local lines = packLines()
        lines["g-" .. G] = { "g-" .. G .. ".mp3", WFJ.Hash.key(DATA.gossip[G].ja), 2 }
        WFJ.Voice.register({ format = 1, folder = "WoWForeverJapanese_Voice", lines = lines })
      end)
      after_each(function()
        DATA.gossip, _G.C_GossipInfo, WFJ.ShippedGossipKey = nil, nil, nil
      end)

      it("the gossip window and the quest greeting window mute the English as they open", function()
        Stub.fireAll("GOSSIP_SHOW")
        assert.are.equal("0", cvars.Sound_EnableDialog)
        runTimers()
        assert.are.equal("1", cvars.Sound_EnableDialog)
        Stub.greeting = "Greetings, traveller."
        Stub.fireAll("QUEST_GREETING")
        assert.are.equal("0", cvars.Sound_EnableDialog)
      end)

      it("each window event logs what the mute decided and why", function()
        local logged = {}
        WFJ.Diag = { log = function(kind, msg, fields) logged[#logged + 1] = { kind, msg, fields } end }
        text = "" -- a first talk: the window's text has not arrived yet
        Stub.fireAll("GOSSIP_SHOW")
        text = "Greetings, traveller."
        Stub.fireAll("GOSSIP_SHOW")
        WFJ.Diag = nil
        assert.are.equal("voicetime", logged[1][1])
        assert.are.equal("window - #0", logged[1][2])
        assert.are.same({ "GOSSIP_SHOW", "no text yet" }, { logged[1][3].event, logged[1][3].why })
        assert.are.equal("ahead g-" .. G .. " #1", logged[2][2])
      end)

      it("a greeting heard before, or one with no Japanese or no text yet, keeps the NPC's English", function()
        db.voiceHeard = { ["g-" .. G] = WFJ.Hash.key(DATA.gossip[G].ja) } -- greetings once is on by default
        Stub.fireAll("GOSSIP_SHOW")
        assert.are.equal("1", cvars.Sound_EnableDialog)
        db.voiceHeard = {}
        text = "Some other greeting."
        Stub.fireAll("GOSSIP_SHOW")
        assert.are.equal("1", cvars.Sound_EnableDialog)
        text = ""
        Stub.fireAll("GOSSIP_SHOW")
        assert.are.equal("1", cvars.Sound_EnableDialog)
      end)
    end)

    it("a line counts as heard only once it has started: a refused file stays new", function()
      S.set("voice.questOnce", true)
      willPlay = false
      Stub.showDetail()
      assert.is_nil(db.voiceHeard and db.voiceHeard["2-description"])
      willPlay = true
      Stub.showDetail()
      assert.is_string(db.voiceHeard["2-description"])
    end)

    it("a window whose text is not translated (its area switched off) keeps the NPC's English", function()
      WFJ.State.setArea("quests", false)
      Stub.fireAll("QUEST_DETAIL")
      assert.are.equal("1", cvars.Sound_EnableDialog)
      WFJ.State.setArea("quests", true)
    end)

    it("a line laid out again while it plays is not stopped by having been heard", function()
      S.set("voice.questOnce", true)
      Stub.showDetail()
      assert.are.equal("2-description", WFJ.VoicePlayer.current())
      -- the client lays it out again
      WFJ.VoicePlayer.onShown("questframe.detail", "description", "quest.description", 2)
      assert.are.equal("2-description", WFJ.VoicePlayer.current())
      assert.are.equal(1, #sounds)
    end)

    it("never mutes ahead while English is showing", function()
      Stub.keys.alt = true; WFJ.Modifier.refresh()
      Stub.fireAll("QUEST_DETAIL")
      assert.are.equal("1", cvars.Sound_EnableDialog)
      Stub.keys.alt = false; WFJ.Modifier.refresh()
    end)
  end)

  it("the button setting hides it", function()
    S.set("voice.button", false)
    Stub.showDetail()
    assert.are.equal(1, #sounds)
    assert.is_false(WFJ.VoicePlayer.button("QuestFrame"):IsShown())
  end)

  it("the button never replays a line whose kind was switched off since", function()
    Stub.showDetail()
    local b = WFJ.VoicePlayer.button("QuestFrame")
    S.set("voice.offer", false) -- stops the line; the offer is now off
    assert.is_false(b:IsShown())
    b.scripts.OnClick(b)
    assert.are.equal(1, #sounds)
    S.set("voice.offer", true)
    Stub.showDetail()
    b.scripts.OnClick(b) -- stop
    S.set("voice.progress", false) -- another kind: the offer can still be replayed
    b.scripts.OnClick(b)
    assert.are.equal(3, #sounds)
  end)

  it("a new line whose kind is off hides the button: progress never replays over the reward page", function()
    S.set("voice.turnin", false)
    Stub.showProgress()
    local b = WFJ.VoicePlayer.button("QuestFrame")
    assert.is_true(b:IsShown())
    Stub.showReward() -- the turn-in is off: the reward page's line will not play
    assert.is_false(b:IsShown())
    b.scripts.OnClick(b)
    assert.are.equal(1, #sounds) -- the progress line was not played again over the reward page
  end)

  it("asking whether the button can replay leaves /wfj debug's counts alone", function()
    Stub.showDetail()
    local b = WFJ.VoicePlayer.button("QuestFrame")
    local before = WFJ.Voice.counts.matched
    S.set("voice.progress", false) -- a setting change re-checks the window's line
    S.set("voice.progress", true)
    assert.are.equal(before, WFJ.Voice.counts.matched)
    b.scripts.OnClick(b) -- stop
    b.scripts.OnClick(b) -- replay: one more play; the check before it does not count
    assert.are.equal(2, #sounds)
    assert.are.equal(before, WFJ.Voice.counts.matched)
  end)

  it("passes the NPC on screen, so a line several creatures say plays that NPC's voice", function()
    Stub.units.questnpc = { name = "Tarindrella", guid = "Creature-0-1-0-1-1992-0000ABCD" }
    WFJ.Voice.register({ format = 2, folder = "WoWForeverJapanese_Voice", creatures = { [1992] = "soft" },
      lines = { ["2-description"] = { "2-description.mp3", WFJ.Hash.key(DATA["quest.description"][2].ja), 3,
        v = { soft = { "2-description_soft.mp3", 2 } } } } })
    Stub.showDetail()
    assert.are.equal("Interface\\AddOns\\WoWForeverJapanese_Voice\\Sound\\2-description_soft.mp3", sounds[1].path)
    Stub.units.questnpc = nil
  end)

  it("a stale file stays silent and is counted", function()
    WFJ.Voice.register({ format = 1, folder = "WoWForeverJapanese_Voice",
      lines = { ["2-description"] = { "2-description.mp3", WFJ.Hash.key("older"), 3 } } })
    Stub.showDetail()
    assert.are.equal(0, #sounds)
    assert.are.equal(1, WFJ.Voice.counts.stale)
  end)
end)

describe("voice settings: shown only with a pack", function()
  it("the voice settings are hidden from lists until a pack registers", function()
    Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
    local WFJ = H.loadChunks({ "Core/Const.lua", "Core/Compat.lua", "Core/State.lua", "Core/Settings.lua",
      "Core/Voice.lua", "Core/ErrorVoices.lua", "Core/Modifier.lua" })
    WFJ.Settings.load(nil, 1, {})
    local function hiddenVoice()
      local n = 0
      for _, d in ipairs(WFJ.Settings.list()) do
        if d.id:find("^voice%.") and WFJ.Settings.isHidden(d) then n = n + 1 end
      end
      return n
    end
    assert.are.equal(21, hiddenVoice()) -- the fourteen voice settings and the voice panel's seven
    WFJ.Voice.register({ format = 1, folder = "WoWForeverJapanese_Voice", lines = {} })
    assert.are.equal(0, hiddenVoice())
    assert.is_true(WFJ.Settings.get("voice.enabled")) -- on by default
    assert.is_true(WFJ.Settings.get("voice.muteDialog"))
  end)
end)

describe("UI/VoiceErrors: the character's own error lines in Japanese", function()
  local WFJ, db, sounds, cvars, timers, writes, muted, unmuted

  local function frames() -- the next frame: run what C_Timer.After(0) queued
    local due = timers
    timers = {}
    for _, f in ipairs(due) do f() end
  end

  before_each(function()
    Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
    sounds, cvars, timers = {}, { Sound_EnableErrorSpeech = "1" }, {}
    writes, muted, unmuted = 0, {}, {}
    _G.MuteSoundFile = function(id) muted[#muted + 1] = id end
    _G.UnmuteSoundFile = function(id) unmuted[#unmuted + 1] = id end
    _G.C_Timer = { After = function(_, f) timers[#timers + 1] = f end }
    _G.GetGameMessageInfo = function(t) if t == 51 then return "ERR_USE_TOO_FAR", nil, 10 end end
    _G.UIErrorsFrame = { TryDisplayMessage = function(_, t)
      local _, _, voiceID = _G.GetGameMessageInfo(t)
      if voiceID then _G.C_Sound.PlayVocalErrorSound(voiceID) end
    end }
    _G.PlaySoundFile = function(path, channel)
      sounds[#sounds + 1] = { path = path, channel = channel }
      return true, 7
    end
    _G.C_CVar = {
      GetCVar = function(n) return cvars[n] end,
      SetCVar = function(n, v)
        cvars[n] = v
        writes = writes + 1
      end,
    }
    _G.C_Sound = { PlayVocalErrorSound = function() end }
    _G.UnitRace = function() return "Tauren", "Tauren", 6 end
    _G.UnitSex = function() return 3 end
    _G.GetTime = function() return 100 end
    WFJ = H.loadChunks({ "Core/Const.lua", "Core/Compat.lua", "Core/State.lua", "Core/Settings.lua", "Core/Voice.lua",
      "Core/ErrorVoices.lua", "Core/Modifier.lua", "Core/Hash.lua", "UI/VoiceErrors.lua" })
    WFJ.Compat.init(function(name) return _G[name] end)
    -- the English recordings the game plays for a tauren (race id 6), as the generated data file gives them
    WFJ.Data = WFJ.Data or {}
    WFJ.Data.errorSounds = { [6] = { m = { 801 }, f = { 901, 902 } } }
    db = WFJ.Settings.load(nil, 1, {})
    WFJ.State.enabled = true
    WFJ.Voice.init({ setting = WFJ.Settings.get, revealed = function() return false end,
      enabled = function() return WFJ.State.enabled end })
    WFJ.Voice.register({ format = 2, folder = "WoWForeverJapanese_Voice", lines = {},
      errors = { kinds = { [10] = "outofrange", [15] = "nomana" },
        voices = { ["tauren-f"] = { outofrange = { "e-ERR_OUT_OF_RANGE-tauren-f.mp3", 1.2 },
          ERR_USE_TOO_FAR = { "e-ERR_USE_TOO_FAR-tauren-f.mp3", 0.8 } } } } })
  end)

  after_each(function()
    _G.PlaySoundFile, _G.C_CVar, _G.C_Sound, _G.GetTime, _G.C_Timer = nil, nil, nil, nil, nil
    _G.GetGameMessageInfo, _G.UIErrorsFrame = nil, nil
    _G.MuteSoundFile, _G.UnmuteSoundFile = nil, nil
  end)

  it("plays the Japanese line after the game's call and never writes the game's error speech setting", function()
    assert.is_true(WFJ.VoiceErrors.init(db))
    _G.C_Sound.PlayVocalErrorSound(10) -- from outside the error frame: the kind's line, on the next frame
    assert.are.equal(0, #sounds)
    frames()
    assert.are.same({ path = "Interface\\AddOns\\WoWForeverJapanese_Voice\\Sound\\e-ERR_OUT_OF_RANGE-tauren-f.mp3",
      channel = "Master" }, sounds[1])
    _G.C_Sound.PlayVocalErrorSound(10) -- spammed: not started again within two seconds
    frames()
    assert.are.equal(1, #sounds)
    _G.C_Sound.PlayVocalErrorSound(15) -- a kind the pack has no line for stays silent
    frames()
    assert.are.equal(1, #sounds)
    WFJ.VoiceErrors.refresh()
    WFJ.VoiceErrors.restore() -- the logout path
    assert.are.equal("1", cvars.Sound_EnableErrorSpeech)
    assert.are.equal(0, writes)
    assert.is_nil(db.voiceErrorSpeechMuted)
  end)

  it("stays silent while the game's error speech setting is off, and leaves the setting off", function()
    cvars.Sound_EnableErrorSpeech = "0"
    WFJ.VoiceErrors.init(db)
    _G.UIErrorsFrame:TryDisplayMessage(51, "You are too far away.")
    frames()
    assert.are.equal(0, #sounds)
    assert.are.equal("setting", WFJ.VoiceErrors.last.why)
    WFJ.Settings.set("voice.errors", false)
    WFJ.VoiceErrors.refresh()
    WFJ.VoiceErrors.restore()
    assert.are.equal("0", cvars.Sound_EnableErrorSpeech)
    assert.are.equal(0, writes)
  end)

  it("hooks the error frame once, however often it starts", function()
    local hooks = 0
    local real = _G.hooksecurefunc
    _G.hooksecurefunc = function(t, name, fn)
      if name == "TryDisplayMessage" then hooks = hooks + 1 end
      return real(t, name, fn)
    end
    WFJ.VoiceErrors.init(db)
    WFJ.VoiceErrors.init(db)
    _G.hooksecurefunc = real
    assert.are.equal(1, hooks)
    _G.UIErrorsFrame:TryDisplayMessage(51, "You are too far away.")
    frames()
    assert.are.equal(1, #sounds)
  end)

  it("speaks the message the error frame shows, once, not the kind's line", function()
    WFJ.VoiceErrors.init(db)
    _G.UIErrorsFrame:TryDisplayMessage(51, "You are too far away.")
    frames()
    assert.are.equal(1, #sounds)
    assert.are.equal("Interface\\AddOns\\WoWForeverJapanese_Voice\\Sound\\e-ERR_USE_TOO_FAR-tauren-f.mp3",
      sounds[1].path)
  end)

  it("mutes the English recordings of the character's race and sex while Japanese lines can play", function()
    WFJ.VoiceErrors.init(db)
    assert.are.same({ 901, 902 }, muted)
    WFJ.VoiceErrors.refresh() -- already muted: not walked again
    assert.are.same({ 901, 902 }, muted)
    WFJ.Settings.set("voice.errors", false)
    WFJ.VoiceErrors.refresh()
    assert.are.same({ 901, 902 }, unmuted)
    WFJ.Settings.set("voice.errors", true)
    WFJ.VoiceErrors.refresh()
    assert.are.same({ 901, 902, 901, 902 }, muted)
    WFJ.State.enabled = false -- translation off
    WFJ.VoiceErrors.refresh()
    assert.are.same({ 901, 902, 901, 902 }, unmuted)
    WFJ.State.enabled = true
    WFJ.VoiceErrors.refresh()
    WFJ.Settings.set("voice.enabled", false) -- the whole voice off
    WFJ.VoiceErrors.refresh()
    assert.are.same({ 901, 902, 901, 902, 901, 902 }, unmuted)
    WFJ.Settings.set("voice.enabled", true)
    WFJ.VoiceErrors.refresh()
    WFJ.VoiceErrors.restore() -- the logout path
    assert.are.same({ 901, 902, 901, 902, 901, 902, 901, 902 }, unmuted)
    assert.are.equal(0, writes)
  end)

  it("while English shows the English recordings are heard: the mute goes with the key and with the direction", function()
    WFJ.VoiceErrors.init(db)
    assert.are.same({ 901, 902 }, muted)
    WFJ.State.setModifierHeld(true) -- Japanese first, the key held: the screen shows English
    assert.are.same({ 901, 902 }, unmuted)
    WFJ.State.setModifierHeld(false)
    assert.are.same({ 901, 902, 901, 902 }, muted)
    WFJ.State.setDirection("en") -- English first: heard until the key shows Japanese
    assert.are.same({ 901, 902, 901, 902 }, unmuted)
    WFJ.State.setModifierHeld(true)
    assert.are.same({ 901, 902, 901, 902, 901, 902 }, muted)
    WFJ.State.setModifierHeld(false)
    WFJ.State.setDirection("ja")
  end)

  it("with another voice chosen, plays it and still mutes the character's own race and sex", function()
    WFJ.Voice.register({ format = 2, folder = "WoWForeverJapanese_VoiceOther", lines = {}, errors = { kinds = {},
      voices = { ["dwarf-m"] = { ERR_USE_TOO_FAR = { "e-ERR_USE_TOO_FAR-dwarf-m.mp3", 0.8 } } } } })
    WFJ.Settings.set("voice.errorVoice", "dwarf-m")
    WFJ.VoiceErrors.init(db)
    assert.are.same({ 901, 902 }, muted) -- the tauren woman's English recordings, as before
    _G.UIErrorsFrame:TryDisplayMessage(51, "You are too far away.")
    frames()
    assert.are.equal("Interface\\AddOns\\WoWForeverJapanese_VoiceOther\\Sound\\e-ERR_USE_TOO_FAR-dwarf-m.mp3",
      sounds[1].path)
  end)

  it("mutes nothing for a character the pack has no lines for", function()
    _G.UnitSex = function() return 2 end -- a tauren man: no lines in this pack
    WFJ.VoiceErrors.init(db)
    assert.are.same({}, muted)
    _G.C_Sound.PlayVocalErrorSound(10)
    frames()
    assert.are.equal(0, #sounds)
  end)

  it("plays no Japanese line when the English one could not be muted: the game's line plays alone", function()
    WFJ.Data.errorSounds = nil -- the data file not loaded (the addon updated while the game ran)
    WFJ.VoiceErrors.init(db)
    _G.UIErrorsFrame:TryDisplayMessage(51, "You are too far away.")
    frames()
    assert.are.equal(0, #sounds)
    assert.are.equal("nomute", WFJ.VoiceErrors.last.why)
    assert.are.same({}, muted)
  end)

  it("follows the character's sex when it changes: the list muted before is the one unmuted", function()
    -- a second pack, with a line for the tauren man too
    WFJ.Voice.register({ format = 2, folder = "WoWForeverJapanese_VoiceOther", lines = {}, errors = { kinds = {},
      voices = { ["tauren-m"] = { ERR_USE_TOO_FAR = { "e-ERR_USE_TOO_FAR-tauren-m.mp3", 0.8 } } } } })
    WFJ.VoiceErrors.init(db)
    assert.are.same({ 901, 902 }, muted)
    _G.UnitSex = function() return 2 end -- the barber: now a tauren man
    _G.UIErrorsFrame:TryDisplayMessage(51, "You are too far away.")
    frames()
    assert.are.same({ 901, 902 }, unmuted)
    assert.are.same({ 901, 902, 801 }, muted)
    assert.are.equal("Interface\\AddOns\\WoWForeverJapanese_VoiceOther\\Sound\\e-ERR_USE_TOO_FAR-tauren-m.mp3",
      sounds[1].path)
    WFJ.VoiceErrors.restore()
    assert.are.same({ 901, 902, 801 }, unmuted)
  end)

  it("lifts a mute left over from before a reload, and touches no sound when it left none", function()
    WFJ.Settings.set("voice.errors", false)
    WFJ.VoiceErrors.init(db)
    assert.are.same({}, unmuted) -- nothing of ours was muted: another addon's mute of these files is left alone
    db.voiceErrorFilesMuted = { 6, "f" }
    WFJ.VoiceErrors.init(db)
    assert.are.same({ 901, 902 }, unmuted)
    assert.is_nil(db.voiceErrorFilesMuted)
  end)

  it("notes the mute in the saved table while it holds, and clears the note when it is lifted", function()
    WFJ.VoiceErrors.init(db)
    assert.are.same({ 6, "f" }, db.voiceErrorFilesMuted)
    WFJ.VoiceErrors.restore()
    assert.is_nil(db.voiceErrorFilesMuted)
  end)

  it("gives back, once, a setting an earlier version of the addon turned off", function()
    cvars.Sound_EnableErrorSpeech = "0"
    db.voiceErrorSpeechMuted = true
    WFJ.VoiceErrors.init(db)
    assert.are.equal("1", cvars.Sound_EnableErrorSpeech)
    assert.is_nil(db.voiceErrorSpeechMuted)
    assert.are.equal(1, writes)
    WFJ.VoiceErrors.refresh()
    WFJ.VoiceErrors.restore()
    assert.are.equal(1, writes)
  end)
end)

-- The entry pack names the lines that ship Japanese and have no voice (a speaker nobody could name, a speaker
-- with no voice yet, audio still to be made). The banner says so for such a line while it shows its Japanese.
describe("Core/Voice: the lines with no voice yet", function()
  local WFJ, V
  local settings, revealed, enabled

  before_each(function()
    WFJ = {}
    H.loadPure("Core/Hash.lua", nil, WFJ)
    H.loadPure("Core/Voice.lua", nil, WFJ)
    V = WFJ.Voice
    settings = { ["voice.enabled"] = true, ["voice.offer"] = true, ["voice.progress"] = true,
      ["voice.turnin"] = true, ["voice.greeting"] = true, ["voice.books"] = true, ["voice.mark"] = true }
    revealed, enabled = false, true
    V.init({
      lookup = function(kind, id) return DATA[kind] and DATA[kind][id] end,
      hash = WFJ.Hash.key,
      setting = function(id) return settings[id] end,
      revealed = function() return revealed end,
      enabled = function() return enabled end,
    })
  end)

  local function loadPack()
    V.register({ format = 1, folder = "WoWForeverJapanese_Voice", lines = {
      ["2-progress"] = { "2-progress.mp3", WFJ.Hash.key(DATA["quest.progress"][2].ja), 1 } } })
  end

  local function silent(kind, id)
    return V.silent("questframe.detail", "description", kind or "quest.description", id or 2)
  end

  it("is silent for a listed line while a pack is loaded, voice is on and Japanese shows", function()
    loadPack()
    V.notMade({ "2-description", "g-0123456789abcdef" })
    assert.is_true(silent())
    assert.is_false(silent("quest.description", 3)) -- not listed
    assert.is_true(V.silent("gossip", "greeting", "gossip", "0123456789abcdef"))
  end)

  it("the quest log's pane says so for a quest's offer, and is still no surface that plays by itself", function()
    loadPack()
    V.notMade({ "2-description", "2-progress" })
    assert.is_true(V.silent("questmap.info", "description", "quest.description", 2))
    assert.is_false(V.silent("questmap.info", "progress", "quest.progress", 2)) -- the pane shows the offer only
    assert.is_false(V.silent("questmap.info", "description", "quest.description", 3)) -- not listed
    assert.is_nil(V.KINDS["questmap.info"])
    settings["voice.offer"] = false
    assert.is_false(V.silent("questmap.info", "description", "quest.description", 2))
    settings["voice.offer"] = true
  end)

  it("says nothing with no pack loaded, or with no list (an older entry pack)", function()
    V.notMade({ "2-description" })
    assert.is_false(silent())
    loadPack()
    V.notMade(nil)
    assert.is_false(silent())
  end)

  it("says nothing while voice, the line's kind or the message is off, or English is showing", function()
    loadPack()
    V.notMade({ "2-description" })
    for _, id in ipairs({ "voice.enabled", "voice.offer", "voice.mark" }) do
      settings[id] = false
      assert.is_false(silent(), id)
      settings[id] = true
    end
    revealed = true
    assert.is_false(silent())
    revealed, enabled = false, false
    assert.is_false(silent())
    enabled = true
    assert.is_true(silent())
  end)

  it("a listed line a loaded pack still carries is not played: the list wins over an older pack's recording",
    function()
      -- a pack built before the line's speaker was known still holds its recording in another voice
      loadPack()
      assert.is_string((V.decide("questframe.progress", "progress", "quest.progress", 2)))
      assert.is_table((V.line("quest.progress", 2)))
      V.notMade({ "2-progress" })
      assert.are.same({ nil, "missing" }, { V.decide("questframe.progress", "progress", "quest.progress", 2) })
      assert.are.same({ nil, "missing" }, { V.line("quest.progress", 2) })
      assert.is_true(V.silent("questframe.progress", "progress", "quest.progress", 2))
      V.notMade({}) -- the entry stops listing it once its audio is remade
      assert.is_string((V.decide("questframe.progress", "progress", "quest.progress", 2)))
    end)

  it("keeps only well-formed pack keys and says nothing for a kind that is never voiced", function()
    loadPack()
    V.notMade({ "2-description", 7, "../evil", "2-title", {} })
    assert.is_true(silent())
    assert.is_false(V.silent("questframe.detail", "title", "quest.title", 2))
  end)
end)
