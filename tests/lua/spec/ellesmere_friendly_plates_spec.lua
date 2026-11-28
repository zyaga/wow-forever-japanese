-- UI/EllesmereFriendlyPlates.lua: Ellesmere UI shows no nameplate on a friendly NPC unless its own "Show Friendly
-- NPC Nameplates" option is on, so Japanese names turn it on once, the way its options page does
-- (EllesmereUIOptions/Nameplates_Options/FriendlyPage_Options.lua: the profile value, the client's two settings, then
-- ns.UpdateFriendlyNameplateSystem), and English names put the player's value back.
local H = require("tests.lua.spec.helpers")
local Stub = require("tests.lua.spec.wow_stub")

local FILES = {}
for i, f in ipairs(H.UI_FILES) do FILES[i] = f end
FILES[#FILES + 1] = "UI/EllesmereFriendlyPlates.lua"

local GLOBALS = { "EllesmereUI", "EllesmereUIDB", "WFJ_DB", "C_Timer", "C_CVar" }

describe("Ellesmere UI's friendly NPC nameplates", function()
  local WFJ, events, profile, cvars, refreshes

  local function install(showFriendlyNPCs)
    profile = { showFriendlyNPCs = showFriendlyNPCs }
    local ns = { db = { profile = profile } }
    function ns.UpdateFriendlyNameplateSystem() refreshes = refreshes + 1 end
    _G.EllesmereUI = { _ModuleNS = { EllesmereUINameplates = ns } }
  end

  local function fire(event, ...) events.scripts.OnEvent(events, event, ...) end

  before_each(function()
    H.uiTeardown()
    for _, n in ipairs(GLOBALS) do _G[n] = nil end
    Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
    WFJ = H.loadChunks(FILES)
    H.uiSetup(WFJ, {})
    cvars, refreshes = {}, 0
    _G.C_CVar = { GetCVar = function(k) return cvars[k] end, SetCVar = function(k, v) cvars[k] = v end }
    _G.C_Timer = { After = function(_, fn) fn() end }
    _G.WFJ_DB = {}
    Stub.combat = false
    WFJ.State.setNames(false) -- the setup leaves names on; each test chooses
    assert.is_true(WFJ.EllesmereFriendlyPlates.init())
    for _, f in ipairs(Stub.frames) do
      if f.events.PLAYER_ENTERING_WORLD and f.events.PLAYER_REGEN_ENABLED then events = f end
    end
  end)

  after_each(function()
    WFJ.State.setNames(false)
    Stub.combat = false
    H.uiTeardown()
    for _, n in ipairs(GLOBALS) do _G[n] = nil end
  end)

  it("Japanese names turn the option on once, the way its options page does, and keep the old value",
    function()
      install(false)
      WFJ.State.setNames(true)
      assert.is_true(profile.showFriendlyNPCs)
      assert.are.equal("1", cvars.nameplateShowFriendlyNPCs)
      assert.are.equal("1", cvars.nameplateShowFriendlyNpcs)
      assert.are.equal(1, refreshes)
      assert.are.same({ Default = { was = false } }, _G.WFJ_DB.euiFriendly)
    end)

  it("an option already on is left alone and nothing is kept", function()
    install(true)
    WFJ.State.setNames(true)
    assert.are.equal(0, refreshes)
    assert.is_nil(cvars.nameplateShowFriendlyNPCs)
    assert.are.same({ Default = { was = true } }, _G.WFJ_DB.euiFriendly)
    WFJ.State.setNames(false) -- the kept value is the one it already has: nothing written
    assert.are.equal(0, refreshes)
    assert.is_true(profile.showFriendlyNPCs)
  end)

  it("a player who turns it off again keeps it off; English names put the kept value back", function()
    install(false)
    WFJ.State.setNames(true)
    profile.showFriendlyNPCs = false -- the player, in Ellesmere's options
    fire("PLAYER_ENTERING_WORLD")
    assert.is_false(profile.showFriendlyNPCs)
    assert.are.equal(1, refreshes)
    profile.showFriendlyNPCs = true
    WFJ.State.setNames(false)
    assert.is_false(profile.showFriendlyNPCs)
    assert.are.equal("0", cvars.nameplateShowFriendlyNPCs)
    assert.are.equal(2, refreshes)
    assert.is_nil(_G.WFJ_DB.euiFriendly)
  end)

  it("each Ellesmere profile is asked once and put back on its own", function()
    install(false)
    _G.EllesmereUIDB = { activeProfile = "Healer" }
    WFJ.State.setNames(true)
    assert.is_true(profile.showFriendlyNPCs)
    local healer = profile
    install(false) -- another character, on another profile
    _G.EllesmereUIDB.activeProfile = "Tank"
    fire("PLAYER_ENTERING_WORLD")
    assert.is_true(profile.showFriendlyNPCs)
    assert.are.same({ Healer = { was = false }, Tank = { was = false } }, _G.WFJ_DB.euiFriendly)
    WFJ.State.setNames(false) -- only the active profile can be written: Tank now, Healer when it is active again
    assert.is_false(profile.showFriendlyNPCs)
    assert.is_true(healer.showFriendlyNPCs)
    assert.are.same({ Healer = { was = false } }, _G.WFJ_DB.euiFriendly)
  end)

  it("in a fight the write waits for the fight's end", function()
    install(false)
    Stub.combat = true
    WFJ.State.setNames(true)
    assert.is_false(profile.showFriendlyNPCs)
    assert.is_nil(_G.WFJ_DB.euiFriendly)
    Stub.combat = false
    fire("PLAYER_REGEN_ENABLED")
    assert.is_true(profile.showFriendlyNPCs)
    assert.are.equal(1, refreshes)
  end)

  it("a login with Japanese names already chosen asks once, after Ellesmere's own pass", function()
    WFJ.State.setNames(true) -- before Ellesmere's module was loaded: nothing to ask
    assert.is_nil(_G.WFJ_DB.euiFriendly)
    install(false)
    fire("PLAYER_ENTERING_WORLD")
    assert.is_true(profile.showFriendlyNPCs)
  end)

  it("without Ellesmere UI nothing is written", function()
    WFJ.State.setNames(true)
    fire("PLAYER_ENTERING_WORLD")
    WFJ.State.setNames(false)
    assert.are.same({}, cvars)
    assert.are.same({}, _G.WFJ_DB)
    _G.EllesmereUI = { _ModuleNS = { EllesmereUINameplates = { db = "not a table" } } }
    assert.has_no.errors(function() WFJ.State.setNames(true) end)
    assert.are.same({}, cvars)
  end)
end)
