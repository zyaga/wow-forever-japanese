-- Core/WordData: when the word data folder (WoWForeverJapanese_Words, load on demand) is loaded. Pure: the client
-- calls come in through init, so every case runs with no WoW globals.
local H = require("tests.lua.spec.helpers")

local WORDS = "WoWForeverJapanese_Words"

local function setup(opts)
  opts = opts or {}
  local WFJ = {}
  H.loadPure("Core/Data.lua", "WoWForeverJapanese", WFJ)
  H.loadPure("Core/WordData.lua", "WoWForeverJapanese", WFJ)
  local env = {
    settings = opts.settings or { ["readings.enabled"] = true, ["chat.cards"] = true, ["marks.enabled"] = true },
    combat = opts.combat or false,
    exists = opts.exists ~= false,
    versions = opts.versions or { WoWForeverJapanese = "v1.0.0", [WORDS] = "v1.0.0" },
    loadResult = opts.loadResult or { true },
    disabled = opts.disabled or false, enables = 0,
    loads = 0, logs = {}, loadedCalls = 0, isLoaded = false,
  }
  WFJ.WordData.init({
    setting = function(id) return env.settings[id] end,
    inCombat = function() return env.combat end,
    exists = function(name) return name == WORDS and env.exists end,
    version = function(name) return env.versions[name] end,
    isLoaded = function(name) return name == WORDS and env.isLoaded end,
    load = function(name)
      assert.are.equal(WORDS, name)
      env.loads = env.loads + 1
      if env.disabled then return false, "DISABLED" end
      if env.loadResult[1] then env.isLoaded = true end
      return unpack(env.loadResult)
    end,
    enable = function(name)
      assert.are.equal(WORDS, name)
      env.enables, env.disabled = env.enables + 1, false
    end,
    log = function(msg) env.logs[#env.logs + 1] = msg end,
    loaded = function(atLogin) env.loadedCalls, env.atLogin = env.loadedCalls + 1, atLogin end,
  })
  return WFJ, env
end

describe("Core/WordData", function()
  it("loads the word data at login while any word feature is on", function()
    for _, id in ipairs({ "readings.enabled", "chat.cards", "marks.enabled" }) do
      local WFJ, env = setup({ settings = { [id] = true } })
      assert.is_true(WFJ.WordData.atLogin())
      assert.are.equal(1, env.loads)
      assert.is_true(WFJ.WordData.loaded())
      assert.are.equal(1, env.loadedCalls)
    end
  end)

  it("tells the loaded callback whether the load came at login", function()
    local WFJ, env = setup()
    WFJ.WordData.atLogin()
    assert.is_true(env.atLogin)
    local late, lateEnv = setup({ settings = {} })
    late.WordData.ask()
    assert.is_false(lateEnv.atLogin)
  end)

  it("loads at login even in combat: the loading screen is up, nothing stutters", function()
    local WFJ, env = setup({ combat = true })
    assert.is_true(WFJ.WordData.atLogin())
    assert.are.equal(1, env.loads)
  end)

  it("leaves the word data unloaded at login while every word feature is off", function()
    local WFJ, env = setup({ settings = {} })
    assert.is_false(WFJ.WordData.atLogin())
    assert.are.equal(0, env.loads)
    assert.is_false(WFJ.WordData.loaded())
  end)

  it("loads it when a word feature is turned on later", function()
    local WFJ, env = setup({ settings = {} })
    WFJ.WordData.atLogin()
    WFJ.WordData.settingChanged()
    assert.are.equal(0, env.loads) -- still all off
    env.settings["chat.cards"] = true
    WFJ.WordData.settingChanged()
    assert.are.equal(1, env.loads)
    assert.is_true(WFJ.WordData.loaded())
  end)

  it("loads it when a word window opens, and only once", function()
    local WFJ, env = setup({ settings = {} })
    assert.is_true(WFJ.WordData.ensure())
    assert.is_true(WFJ.WordData.ensure())
    assert.are.equal(1, env.loads)
    assert.are.equal(1, env.loadedCalls)
  end)

  it("takes the client's word that it is already loaded", function()
    local WFJ, env = setup()
    env.isLoaded = true
    assert.is_true(WFJ.WordData.ensure())
    assert.are.equal(0, env.loads)
    assert.are.equal(1, env.loadedCalls)
  end)

  it("waits for the end of combat before a load a window asked for", function()
    local WFJ, env = setup({ settings = {}, combat = true })
    assert.is_false(WFJ.WordData.ask())
    assert.is_false(WFJ.WordData.ask()) -- asked again in the same fight: still one wait
    assert.are.equal(0, env.loads)
    assert.is_false(WFJ.WordData.loaded())
    env.combat = false
    WFJ.WordData.combatEnded()
    assert.are.equal(1, env.loads)
    assert.is_true(WFJ.WordData.loaded())
    WFJ.WordData.combatEnded() -- a later fight's end loads nothing again
    assert.are.equal(1, env.loads)
  end)

  it("loads nothing after a fight in which a word feature was turned on and off again", function()
    local WFJ, env = setup({ settings = {}, combat = true })
    env.settings["chat.cards"] = true
    WFJ.WordData.settingChanged()
    env.settings["chat.cards"] = false
    env.combat = false
    WFJ.WordData.combatEnded()
    assert.are.equal(0, env.loads)
    assert.is_false(WFJ.WordData.loaded())
    -- turned on again later: it loads then
    env.settings["chat.cards"] = true
    WFJ.WordData.settingChanged()
    assert.are.equal(1, env.loads)
  end)

  it("a combat end with nothing waiting loads nothing", function()
    local WFJ, env = setup({ settings = {} })
    WFJ.WordData.combatEnded()
    assert.are.equal(0, env.loads)
  end)

  it("shows no word data, raises nothing and logs once when the folder is missing", function()
    local WFJ, env = setup({ exists = false })
    assert.is_false(WFJ.WordData.atLogin())
    assert.is_false(WFJ.WordData.ensure())
    assert.are.equal(0, env.loads)
    assert.are.equal(1, #env.logs)
    assert.truthy(env.logs[1]:find("missing", 1, true))
    assert.are.equal(0, env.loadedCalls)
  end)

  it("loads a folder from another version anyway, and notes it in the log once", function()
    local WFJ, env = setup({ versions = { WoWForeverJapanese = "v1.1.0", [WORDS] = "v1.0.0" } })
    assert.is_true(WFJ.WordData.atLogin())
    assert.is_true(WFJ.WordData.ensure())
    assert.are.equal(1, env.loads)
    assert.is_true(WFJ.WordData.loaded())
    assert.are.equal(1, #env.logs)
    assert.truthy(env.logs[1]:find("v1.0.0", 1, true))
  end)

  it("turns the folder back on when it was unticked in the addon list, then loads it", function()
    local WFJ, env = setup({ disabled = true })
    assert.is_true(WFJ.WordData.atLogin())
    assert.are.equal(1, env.enables)
    assert.is_true(WFJ.WordData.loaded())
    assert.are.equal(0, #env.logs)
  end)

  it("logs the client's reason once when the folder will not load", function()
    local WFJ, env = setup({ loadResult = { false, "CORRUPT" } })
    assert.is_false(WFJ.WordData.atLogin())
    assert.is_false(WFJ.WordData.ensure())
    assert.are.equal(1, env.loads)
    assert.are.equal(1, #env.logs)
    assert.truthy(env.logs[1]:find("CORRUPT", 1, true))
    assert.is_false(WFJ.WordData.loaded())
  end)

  it("takes only the word data's rows from the folder", function()
    local WFJ = setup()
    WFJ.WordData.add("reading", { ["quest:1"] = { title = "x=x" } })
    assert.is_table(WFJ.Data.reading["quest:1"])
    assert.has_error(function() WFJ.WordData.add("quest", { [1] = {} }) end)
  end)
end)
