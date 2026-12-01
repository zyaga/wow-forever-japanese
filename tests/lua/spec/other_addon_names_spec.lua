-- UI/OtherAddonNames.lua: a creature's name and title on a nameplate or unit frame another addon draws itself.
-- The frames are built the way Ellesmere UI builds them (EllesmereUINameplates: its plate parented to the client's
-- nameplate, its name a FontString of the plate, written with SetText or SetFormattedText; EllesmereUIUnitFrames: a
-- secure unit button whose unit is its "unit" attribute).
local H = require("tests.lua.spec.helpers")
local Stub = require("tests.lua.spec.wow_stub")

local FILES = {}
for i, f in ipairs(H.UI_FILES) do FILES[i] = f end
FILES[#FILES + 1] = "UI/OtherAddonNames.lua"

local SECRET = {} -- stands for a secret value: comparing or matching it would raise on the client
local GLOBALS = { "C_NamePlate", "C_Timer", "UnitExists", "UnitIsPlayer", "UnitPlayerControlled", "UnitName",
  "issecretvalue", "EllesmereUIUnitFrames_Target", "EllesmereUIUnitFrames_TargetTarget" }

-- A frame with what the follower asks of one: its parent, its regions and children, its attributes.
local function frame(parent, fields)
  local f = fields or {}
  f.regions, f.kids, f.parent = {}, {}, parent
  if parent then parent.kids[#parent.kids + 1] = f end
  function f:GetParent() return self.parent end
  function f:SetParent(p)
    if self.parent then
      for i, k in ipairs(self.parent.kids) do if k == self then table.remove(self.parent.kids, i) break end end
    end
    self.parent = p
    if p then p.kids[#p.kids + 1] = self end
  end
  function f:GetRegions() return unpack(self.regions) end
  function f:GetChildren() return unpack(self.kids) end
  function f:IsForbidden() return self.forbidden == true end
  function f:GetAttribute(k) return self.attrs and self.attrs[k] end
  return f
end

-- A FontString of `owner`, written by the other addon (SetText / SetFormattedText). As on the client, its writers
-- live on its metatable: a hook on the widget is a field of its own, and the addon's own writes
-- (SurfaceState.setText) call the native writer under it, so they never fire that hook.
local function text(owner, value)
  local fs = Stub.fontString(value)
  local native = {
    SetText = fs.SetText,
    SetFormattedText = function(self, pattern, ...) self:SetText(string.format(pattern, ...)) end,
  }
  fs.SetText = nil
  setmetatable(fs, { __index = native })
  function fs.GetParent() return owner end
  owner.regions[#owner.regions + 1] = fs
  return fs
end

describe("names on frames another addon draws", function()
  local WFJ, events, units, plates

  -- the client's nameplate for `token` with the other addon's plate under it
  local function nameplate(token, unit)
    local np = frame(nil, { namePlateUnitToken = token })
    np.UnitFrame = frame(np)
    np.UnitFrame.name = text(np.UnitFrame, units[token] and units[token].name or "")
    plates[token] = np
    local plate = frame(np, { unit = unit or token })
    return np, plate
  end

  local function fire(event, ...)
    events.scripts.OnEvent(events, event, ...)
  end

  local function hold(down)
    Stub.keys.alt = down
    WFJ.Modifier.refresh()
  end

  before_each(function()
    H.uiTeardown()
    for _, n in ipairs(GLOBALS) do _G[n] = nil end
    Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
    WFJ = H.loadChunks(FILES)
    H.uiSetup(WFJ, {})
    WFJ.Data.add("name", {
      [WFJ.Names.key("Kobold Vermin")] = "コボルド・バーミン\tこぼるど・ばーみん",
      [WFJ.Names.key("Hogger")] = "ホッガー\tほっがー",
      [WFJ.Names.key("Guild Master")] = "ギルド・マスター\tぎるど・ますたー",
    })
    units, plates = {}, {}
    _G.issecretvalue = function(v) return v == SECRET end
    _G.UnitExists = function(u) return units[u] ~= nil end
    _G.UnitIsPlayer = function(u) return units[u] ~= nil and units[u].player == true end
    _G.UnitPlayerControlled = function(u) return units[u] ~= nil and (units[u].player or units[u].pet) == true end
    _G.UnitName = function(u) return units[u] and units[u].name end
    _G.C_NamePlate = { GetNamePlateForUnit = function(u) return plates[u] end }
    _G.C_Timer = { After = function(_, fn) fn() end }
    WFJ.State.setNames(true)
    assert.is_true(WFJ.OtherAddonNames.init())
    for _, f in ipairs(Stub.frames) do
      if f.events.NAME_PLATE_UNIT_ADDED then events = f end
    end
  end)

  after_each(function()
    WFJ.State.setNames(false)
    Stub.keys.alt = false
    H.uiTeardown()
    for _, n in ipairs(GLOBALS) do _G[n] = nil end
  end)

  it("a creature's name on the other addon's plate shows its Japanese after each of its writes", function()
    units.nameplate1 = { name = "Kobold Vermin" }
    local _, plate = nameplate("nameplate1")
    local name = text(plate, "")
    name:SetFormattedText("%s | %s", "12", "Kobold Vermin")
    fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
    assert.are.equal("12 | コボルド・バーミン", name:GetText())
    name:SetText("Kobold Vermin") -- the other addon writes again (the server sent the name)
    assert.are.equal("コボルド・バーミン", name:GetText())
    name:SetFormattedText("%s | %s", "13", "Kobold Vermin")
    assert.are.equal("13 | コボルド・バーミン", name:GetText())
  end)

  it("the title line under it shows its Japanese with the brackets kept", function()
    units.nameplate1 = { name = "Kobold Vermin" }
    local _, plate = nameplate("nameplate1")
    local title = text(plate, "<Guild Master>")
    local other = text(plate, "100%")
    fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
    assert.are.equal("<ギルド・マスター>", title:GetText())
    assert.are.equal("100%", other:GetText())
    assert.are.equal(0, other.calls.addonSetText)
  end)

  it("a plate drawn only when the NPC is targeted or pointed at is found then", function()
    units.nameplate2 = { name = "Hogger" }
    units.target = units.nameplate2
    local np = nameplate("nameplate2")
    plates.target = np
    fire("NAME_PLATE_UNIT_ADDED", "nameplate2") -- nothing drawn yet
    local overlay = frame(np, { unit = "nameplate2" })
    local name = text(overlay, "Hogger")
    fire("PLAYER_TARGET_CHANGED")
    assert.are.equal("ホッガー", name:GetText())
    plates.mouseover, units.mouseover = np, units.nameplate2
    name:SetText("Hogger")
    assert.are.equal("ホッガー", name:GetText())
  end)

  it("a listed unit frame's name shows its Japanese, its unit read from the secure attribute", function()
    units.target = { name = "Kobold Vermin" }
    local uf = frame(nil, { attrs = { unit = "target" } })
    _G.EllesmereUIUnitFrames_Target = uf
    local name = text(frame(uf), "60 | Kobold Vermin")
    fire("PLAYER_TARGET_CHANGED")
    assert.are.equal("60 | コボルド・バーミン", name:GetText())
    units.target = { name = "Hogger" } -- a new target: the frame writes its name
    name:SetFormattedText("%s | %s", "11", "Hogger")
    assert.are.equal("11 | ホッガー", name:GetText())
  end)

  it("a plate reused for another unit follows its new unit", function()
    units.nameplate1 = { name = "Kobold Vermin" }
    units.nameplate4 = { name = "Hogger" }
    units.nameplate5 = { name = "Nobody Known" }
    local _, plate = nameplate("nameplate1")
    local name = text(plate, "Kobold Vermin")
    fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
    assert.are.equal("コボルド・バーミン", name:GetText())
    local np4 = nameplate("nameplate4")
    plate:SetParent(np4)
    plate.unit = "nameplate4"
    name:SetText("Hogger")
    assert.are.equal("ホッガー", name:GetText())
    local np5 = nameplate("nameplate5")
    plate:SetParent(np5)
    plate.unit = "nameplate5"
    name:SetText("Nobody Known")
    assert.are.equal("Nobody Known", name:GetText())
  end)

  it("a player's, a pet's, a hidden name, a forbidden plate and the client's own text are never written",
    function()
      units.nameplate1 = { name = "Kobold Vermin", player = true }
      units.nameplate2 = { name = "Kobold Vermin", pet = true }
      units.nameplate3 = { name = SECRET }
      units.nameplate6 = { name = "Kobold Vermin" }
      local written = {}
      for _, token in ipairs({ "nameplate1", "nameplate2", "nameplate3", "nameplate6" }) do
        local np, plate = nameplate(token)
        if token == "nameplate6" then np.forbidden = true end
        written[#written + 1] = text(plate, "Kobold Vermin")
        written[#written + 1] = np.UnitFrame.name
        fire("NAME_PLATE_UNIT_ADDED", token)
      end
      for _, fs in ipairs(written) do
        assert.are.equal(0, fs.calls.addonSetText)
      end
      units.nameplate7 = { name = "Kobold Vermin" }
      local np7 = nameplate("nameplate7")
      np7.UnitFrame.name.text = "Kobold Vermin"
      fire("NAME_PLATE_UNIT_ADDED", "nameplate7")
      assert.are.equal("Kobold Vermin", np7.UnitFrame.name:GetText()) -- UI/UnitFrames writes that one
    end)

  it("the reveal key, names off and translation off give the other addon's English back", function()
    units.nameplate1 = { name = "Kobold Vermin" }
    local _, plate = nameplate("nameplate1")
    local name = text(plate, "12 | Kobold Vermin")
    fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
    hold(true)
    assert.are.equal("12 | Kobold Vermin", name:GetText())
    hold(false)
    assert.are.equal("12 | コボルド・バーミン", name:GetText())
    WFJ.State.setNames(false)
    assert.are.equal("12 | Kobold Vermin", name:GetText())
    name:SetText("12 | Kobold Vermin")
    assert.are.equal("12 | Kobold Vermin", name:GetText())
    WFJ.State.setNames(true)
    name:SetText("12 | Kobold Vermin")
    assert.are.equal("12 | コボルド・バーミン", name:GetText())
    WFJ.State.setEnabled(false)
    assert.are.equal("12 | Kobold Vermin", name:GetText())
    WFJ.State.setEnabled(true)
  end)

  it("its own write and the English it puts back never set it off again", function()
    units.nameplate1 = { name = "Kobold Vermin" }
    local _, plate = nameplate("nameplate1")
    local name = text(plate, "Kobold Vermin")
    fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
    local before = name.calls.SetText
    name:SetText("Kobold Vermin")
    assert.are.equal(before + 2, name.calls.SetText) -- the other addon's write, then ours
    hold(true)
    hold(false)
    assert.are.equal(before + 4, name.calls.SetText) -- the English back, the Japanese again
  end)

  it("a secret the other addon writes while the English shows is left alone, with no error", function()
    units.nameplate1 = { name = "Kobold Vermin" }
    local _, plate = nameplate("nameplate1")
    local name = text(plate, "Kobold Vermin")
    fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
    hold(true)
    local written = name.calls.addonSetText
    assert.has_no.errors(function() name:SetText(SECRET) end)
    assert.has_no.errors(function() hold(false) end)
    assert.are.equal(SECRET, name:GetText())
    assert.are.equal(written, name.calls.addonSetText)
  end)

  it("a client UnitFrame the plate let go of, hidden with the last name in it, is never written", function()
    units.nameplate1 = { name = "Kobold Vermin" }
    local np = nameplate("nameplate1")
    local released = np.UnitFrame
    released.name.text = "Kobold Vermin"
    released.name.shown = false
    np.UnitFrame = nil -- the client's ReleaseUnitFrame: back to its pool, still a child of the plate
    fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
    assert.are.equal(0, released.name.calls.addonSetText)
  end)

  it("a title is only ever written as a title; another lone name on the plate is left", function()
    units.nameplate1 = { name = "Kobold Vermin" }
    local _, plate = nameplate("nameplate1")
    local title = text(plate, "<Guild Master>")
    local tot = text(plate, "Hogger") -- the plate's target-of-target line: someone else's name
    fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
    assert.are.equal("<ギルド・マスター>", title:GetText())
    assert.are.equal("Hogger", tot:GetText())
    assert.are.equal(0, tot.calls.addonSetText)
    title:SetText("Hogger") -- the title line reused for a lone name
    assert.are.equal("Hogger", title:GetText())
  end)

  it("with names off nothing is followed; choosing Japanese names looks at the plates again", function()
    WFJ.State.setNames(false)
    units.nameplate1 = { name = "Kobold Vermin" }
    local _, plate = nameplate("nameplate1")
    local name = text(plate, "Kobold Vermin")
    fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
    assert.are.equal(0, name.calls.addonSetText)
    WFJ.State.setNames(true)
    assert.are.equal("コボルド・バーミン", name:GetText())
  end)

  it("a name the server sends after the plate came up is followed then", function()
    units.nameplate1 = { name = "Unknown" }
    local _, plate = nameplate("nameplate1")
    local name = text(plate, "Unknown")
    fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
    units.nameplate1.name = "Kobold Vermin"
    name.text = "Kobold Vermin" -- the other addon's own UNIT_NAME_UPDATE write, before ours
    fire("UNIT_NAME_UPDATE", "nameplate1")
    assert.are.equal("コボルド・バーミン", name:GetText())
  end)

  it("a target-of-target frame that turns to a creature is followed when the target's target changes", function()
    local tot = frame(nil, { attrs = { unit = "targettarget" } })
    _G.EllesmereUIUnitFrames_TargetTarget = tot
    local name = text(frame(tot), "Thrall")
    units.targettarget = { name = "Thrall", player = true }
    fire("PLAYER_TARGET_CHANGED")
    assert.are.equal(0, name.calls.addonSetText)
    units.targettarget = { name = "Hogger" }
    name.text = "Hogger"
    fire("UNIT_TARGET", "target")
    assert.are.equal("ホッガー", name:GetText())
  end)

  it("a crowd of nameplates appearing at once is looked at a few per frame", function()
    local timers = {}
    _G.C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
    local names = {}
    for i = 1, 6 do
      units["nameplate" .. i] = { name = "Kobold Vermin" }
      local _, plate = nameplate("nameplate" .. i)
      names[i] = text(plate, "Kobold Vermin")
      fire("NAME_PLATE_UNIT_ADDED", "nameplate" .. i)
    end
    assert.are.equal(1, #timers) -- one look queued for the next frame, not six
    table.remove(timers, 1)()
    local done = 0
    for i = 1, 6 do if names[i]:GetText() ~= "Kobold Vermin" then done = done + 1 end end
    assert.are.equal(4, done)
    table.remove(timers, 1)()
    for i = 1, 6 do assert.are.equal("コボルド・バーミン", names[i]:GetText()) end
  end)
end)
