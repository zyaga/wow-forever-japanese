local H = require("tests.lua.spec.helpers")
local Stub = require("tests.lua.spec.wow_stub")

local CORE = { "Core/Const.lua", "Core/Compat.lua", "Core/Normalize.lua", "Core/Hash.lua", "Core/Data.lua",
  "Core/Names.lua", "Core/State.lua", "Core/Settings.lua", "Core/Modifier.lua", "Core/Words.lua" }
local IDS = { "enabled", "direction", "names.japanese",
  "modifier", "area.quests", "area.gossip", "area.itemTooltips", "area.spellTooltips",
  "area.interface", "area.books", "marker.stale", "marker.missing", "readings.enabled", "readings.glosses",
  "minimapButton", "voice.enabled", "voice.offer", "voice.progress", "voice.turnin", "voice.greeting", "voice.books",
  "voice.errors", "voice.study", "voice.questOnce", "voice.greetingOnce",
  "voice.muteDialog", "voice.button", "voice.mark",
  "voice.panel.size", "voice.panel.style", "voice.panel.keep", "voice.panel.head",
  "voice.panel.hoverButtons", "voice.panel.fade", "voice.panel.lock",
  "words.saveClick", "words.screenshot",
  "marks.enabled", "marks.underline", "marks.learning", "marks.highlight", "marks.score", "marks.quest",
  "marks.book", "marks.voicepanel",
  "marks.tooltip", "marks.chat",
  "study.tab", "study.flight", "study.newPerDay", "study.combatHide", "study.sound",
  "chat.cards", "chat.copy", "chat.phraseButton", "chat.phrases" }
local DEFAULTS = { enabled = true, modifier = "alt",
  ["names.japanese"] = false, -- English until the player picks
  ["area.quests"] = true, ["area.gossip"] = true,
  ["area.itemTooltips"] = true, ["area.spellTooltips"] = true, ["area.interface"] = true, ["area.books"] = true,
  ["marker.stale"] = true,
  ["marker.missing"] = true, -- on by default
  ["readings.enabled"] = true, -- on by default
  ["readings.glosses"] = true, -- on by default
  minimapButton = true, -- on by default
  ["voice.enabled"] = true, ["voice.offer"] = true, ["voice.progress"] = true, ["voice.turnin"] = true,
  ["voice.greeting"] = true, ["voice.books"] = true, ["voice.errors"] = true, ["voice.study"] = true,
  ["voice.muteDialog"] = true,
  ["voice.questOnce"] = false, ["voice.greetingOnce"] = true, -- quest lines every time, a greeting the first time
  ["voice.button"] = true, -- on, but listed only while a voice pack is installed
  ["voice.mark"] = true, -- the "no voice yet" message: on, and listed only while a voice pack is installed
  -- the voice panel: Full, Parchment, keep reading, head, controls on mouse-over, fade, dim in combat
  ["voice.panel.size"] = "full", ["voice.panel.style"] = "parchment", ["voice.panel.keep"] = true,
  ["voice.panel.head"] = true, ["voice.panel.hoverButtons"] = true, ["voice.panel.fade"] = true,
  ["voice.panel.lock"] = false,
  ["words.saveClick"] = "ctrl", ["words.screenshot"] = false, -- the word list: Ctrl+click, no screenshot
  -- the word status marks: underlines, the common-word highlight and the score tag on, every place but chat
  ["marks.enabled"] = true, ["marks.learning"] = true,
  ["marks.underline"] = true, ["marks.highlight"] = "common", ["marks.score"] = true, ["marks.quest"] = true,
  ["marks.book"] = true, ["marks.voicepanel"] = true, ["marks.tooltip"] = true, ["marks.chat"] = false,
  -- studying it
  ["study.tab"] = true, ["study.flight"] = true, ["study.newPerDay"] = "20", ["study.combatHide"] = true,
  ["study.sound"] = true,
  -- the chat tools
  ["chat.cards"] = true, ["chat.copy"] = true, ["chat.phraseButton"] = true, ["chat.phrases"] = true }

describe("Settings registry", function()
  local WFJ, S
  before_each(function()
    Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
    WFJ = H.loadChunks(CORE)
    S = WFJ.Settings
  end)

  -- every setting has an Options row, so none is hidden; the voice settings' row is on the page that exists only
  -- while a voice pack is installed, so they are hidden exactly when it is not
  it("defines exactly these ids, in order; only the voice settings may be hidden", function()
    local ids = {}
    for i, d in ipairs(S.list()) do
      ids[i] = d.id
      if d.id:find("^voice%.") then assert.is_function(d.hidden, d.id) else assert.is_nil(d.hidden, d.id) end
    end
    assert.are.same(IDS, ids)
  end)

  it("returns the documented defaults on an empty WFJ_DB", function()
    S.load(nil, 1, {})
    for id, v in pairs(DEFAULTS) do assert.are.equal(v, S.get(id), id) end
  end)

  it("names.japanese switches names at once both ways, and a saved on is on from the load", function()
    S.load(nil, 1, {})
    assert.is_false(WFJ.State.names)
    assert.is_true(S.set("names.japanese", true))
    assert.is_true(WFJ.State.names)
    assert.is_true(S.set("names.japanese", false))
    assert.is_false(WFJ.State.names)
    S.load({ schema = 1, settings = { ["names.japanese"] = true } }, 1, {})
    assert.is_true(WFJ.State.names)
    WFJ.State.setNames(false)
  end)

  it("rejects a wrong type / a choice outside choices and leaves the stored value", function()
    S.load(nil, 1, {})
    local ok, why = S.set("enabled", "maybe")
    assert.is_false(ok); assert.is_truthy(why:find("on|off", 1, true))
    assert.is_true(S.get("enabled"))
    ok, why = S.set("modifier", "meta")
    assert.is_false(ok); assert.is_truthy(why:find("expected a key", 1, true)) -- kind "key"
    assert.are.equal("alt", S.get("modifier"))
    ok, why = S.set("nope", true)
    assert.is_false(ok); assert.is_truthy(why:find("unknown setting", 1, true))
  end)

  it("coerces on/off strings and booleans, and persists into the db", function()
    local db = S.load(nil, 1, {})
    assert.is_true(S.set("enabled", "off"))
    assert.is_false(S.get("enabled")); assert.is_false(db.settings.enabled)
    assert.is_true(S.set("enabled", true))
    assert.is_true(db.settings.enabled)
    assert.is_true(S.set("modifier", "shift"))
    assert.are.equal("shift", db.settings.modifier)
  end)

  it("a choice written with capitals can be set and is kept by a load, in any capitals", function()
    local db = S.load(nil, 1, {})
    assert.is_true(S.set("marks.highlight", "commonNew"))
    assert.are.equal("commonNew", S.get("marks.highlight"))
    assert.is_true(S.set("marks.highlight", "off"))
    assert.is_true(S.set("marks.highlight", "COMMONNEW")) -- typed after /wfj
    assert.are.equal("commonNew", db.settings["marks.highlight"])
    S.load({ schema = 1, settings = { ["marks.highlight"] = "commonNew" } }, 1, {})
    assert.are.equal("commonNew", S.get("marks.highlight"))
  end)

  it("every choice of every setting can be set", function()
    S.load(nil, 1, {})
    for _, d in ipairs(S.list()) do
      if d.kind == "choice" and not d.check then
        for _, c in ipairs(d.choices) do
          assert.is_true(S.set(d.id, c), d.id .. " " .. c)
          assert.are.equal(c, S.get(d.id), d.id)
        end
      end
    end
  end)

  it("raises on a duplicate define", function()
    assert.has_error(function() S.define{ id = "enabled", kind = "boolean", default = true } end)
    assert.has_error(function() S.define{ id = "weird", kind = "number", default = 1 } end)
  end)

  it("find is case-insensitive", function()
    assert.are.equal("area.itemTooltips", S.find("area.itemtooltips"))
    assert.are.equal("enabled", S.find("ENABLED"))
    assert.is_nil(S.find("area.nothing"))
  end)

  it("set before load is a programming error", function()
    assert.has_error(function() S.set("enabled", false) end)
  end)

  it("apply runs on set and exactly once per setting on load, with the effective value", function()
    local seen = {}
    S.define{ id = "test.x", kind = "boolean", default = true, apply = function(v) seen[#seen + 1] = v end }
    S.load({ schema = 1, settings = { ["test.x"] = false } }, 1, {})
    assert.are.same({ false }, seen)
    S.set("test.x", true)
    assert.are.same({ false, true }, seen)
  end)

  it("matches string values case-insensitively", function()
    S.load(nil, 1, {})
    assert.is_true(S.set("modifier", "ALT"))
    assert.are.equal("alt", S.get("modifier"))
    assert.is_true(S.set("enabled", "OFF"))
    assert.is_false(S.get("enabled"))
  end)

  it("validates stored values on load and falls back to the default", function()
    local db = S.load({ schema = 1, settings = { modifier = "meta", enabled = "yes", ["marker.stale"] = "OFF" } },
      1, {})
    assert.are.equal("alt", S.get("modifier")); assert.is_nil(db.settings.modifier)
    assert.is_true(S.get("enabled")); assert.is_nil(db.settings.enabled)
    assert.is_false(S.get("marker.stale")); assert.is_false(db.settings["marker.stale"])
    assert.are.equal("alt", WFJ.Modifier.key())
  end)

  it("apply hooks mirror into State on load", function()
    S.load({ schema = 1, settings = { enabled = false, ["area.gossip"] = false } }, 1, {})
    assert.is_false(WFJ.State.enabled)
    assert.is_false(WFJ.State.areaEnabled("gossip"))
    assert.is_true(WFJ.State.areaEnabled("quests"))
    assert.is_true(WFJ.State.areaEnabled("items"))
    assert.is_true(WFJ.State.areaEnabled("spells"))
  end)
end)

describe("Settings kind \"key\" and the modifier's toggle check", function()
  local WFJ, S
  before_each(function()
    Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
    WFJ = H.loadChunks({ "Core/Const.lua", "Core/Compat.lua", "Core/State.lua", "Core/Settings.lua",
      "Core/Modifier.lua" })
    WFJ.Compat.init(function(name) return _G[name] end)
    S = WFJ.Settings
  end)

  it("an invalid key is refused with its reason and the stored value stays", function()
    S.load(nil, 1, {})
    local ok, why = S.set("modifier", "BUTTON1")
    assert.is_false(ok)
    assert.is_truthy(why:find("expected a key", 1, true))
    assert.are.equal("alt", S.get("modifier"))
    assert.has_error(function() S.define{ id = "x.key", kind = "key", default = "alt" } end)
  end)

  it("the modifier cannot be the toggle's key; only an exact key conflicts", function()
    S.load(nil, 1, {})
    Stub.bindings.J = "WFJ_TOGGLE"
    local ok, why = S.set("modifier", "j")
    assert.is_false(ok)
    assert.is_truthy(why:find("turning translation on / off", 1, true))
    assert.are.equal("alt", S.get("modifier"))
    assert.are.same({}, Stub.bindingCalls)
    Stub.bindings = { ["CTRL-J"] = "WFJ_TOGGLE" }
    assert.is_true((S.set("modifier", "j")))
    assert.are.equal("J", S.get("modifier"))
  end)

  it("every non-hidden setting carries its Japanese label", function()
    WFJ = H.loadChunks({ "Core/Collector.lua" }, WFJ)
    for _, d in ipairs(S.list()) do
      if not d.hidden then assert.is_true(type(d.ja) == "string" and #d.ja > 0, d.id) end
    end
  end)
end)

describe("Settings: the word list's save click", function()
  local WFJ, S, moved
  before_each(function()
    Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
    _G.IsMacClient = function() return false end
    WFJ = H.loadChunks(CORE)
    WFJ.Compat.init(function(name) return _G[name] end)
    S = WFJ.Settings
    moved = {}
    WFJ.State.on("saveClickMoved", function(v) moved[#moved + 1] = v end)
  end)
  after_each(function() _G.IsMacClient = nil end)

  it("never takes the reveal key's own modifier, and Cmd only on a Mac", function()
    S.load(nil, 1, {})
    assert.is_true(S.set("modifier", "lctrl"))
    local ok, why = S.set("words.saveClick", "ctrl")
    assert.is_false(ok); assert.is_string(why)
    assert.is_false((S.set("words.saveClick", "meta")))
    _G.IsMacClient = function() return true end
    assert.is_true(S.set("words.saveClick", "meta"))
    assert.is_true(S.set("words.saveClick", "click"))
    assert.is_true(S.set("words.saveClick", "off"))
  end)

  it("moves to the next free choice when the reveal key takes its modifier, and says so", function()
    S.load(nil, 1, {})
    assert.are.equal("ctrl", S.get("words.saveClick"))
    assert.is_true(S.set("modifier", "rctrl"))
    assert.are.equal("shift", S.get("words.saveClick"))
    assert.are.same({ "shift" }, moved)
    assert.is_true(S.set("modifier", "alt"))
    assert.are.equal("shift", S.get("words.saveClick"))
    assert.are.equal(1, #moved)
  end)

  it("a stored clash or a stored Cmd off a Mac is moved at load, silently", function()
    S.load({ schema = 1, settings = { modifier = "lctrl", ["words.saveClick"] = "ctrl" } }, 1, {})
    assert.are.equal("shift", S.get("words.saveClick"))
    S.load({ schema = 1, settings = { ["words.saveClick"] = "meta" } }, 1, {})
    assert.are.equal("ctrl", S.get("words.saveClick"))
    assert.are.same({}, moved)
  end)

  it("an apply that fails during load still ends the load state, so a later move says so", function()
    local real = WFJ.Modifier.setKey
    WFJ.Modifier.setKey = function() error("boom") end
    assert.has_error(function() S.load(nil, 1, {}) end)
    WFJ.Modifier.setKey = real
    assert.is_false(S.loading)
    S.load(nil, 1, {})
    S.set("modifier", "ctrl")
    assert.are.same({ "shift" }, moved)
  end)

  it("other choice settings are unaffected by the hook", function()
    S.load(nil, 1, {})
    assert.is_true(S.set("voice.panel.size", "strip"))
    assert.is_nil(S.list()[1].choiceHidden)
  end)
end)
