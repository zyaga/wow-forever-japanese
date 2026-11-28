-- UI/OtherAddonNames.lua: a creature's name and title on a nameplate or unit frame another addon draws itself
-- (ADR-115). A nameplate addon hides the client's nameplate and draws its own under it with its own text, and a unit
-- frame addon draws its own target frame, so the names UI/UnitFrames writes on the client's frames never show there.
-- Nothing of the other addon is read or called:
--   nameplates   when a nameplate gets a unit, and for the target's and the pointed-at unit's nameplate (an addon
--                may draw a friendly NPC's name only then), every text under the client's nameplate frame, outside
--                the client's own UnitFrame (UI/UnitFrames writes that one), that holds the unit's English name or
--                is a title from the name list is followed. Any addon that draws under the client's nameplate is
--                covered the same way.
--   unit frames  the frames named in FRAMES; the unit is the frame's "unit" attribute, which every unit button built
--                on the client's secure template carries.
-- Following a text: SetText and SetFormattedText are hooked on that one widget, so the other addon's own code runs
-- first and untouched, and after each of its writes the name inside the text shows its Japanese through
-- UI/NameLabels, what the other addon wrote around it kept byte for byte. The reveal key, the direction, the names
-- choice and translation off give the English back as for every other name. The unit is found again at each write
-- (the nearest frame above the text that names one), so a pooled plate follows the unit it now shows. A player's
-- name, a pet's, a name the client hides and a frame the client keeps from addons are never written.
local _, WFJ = ...
local OtherAddonNames = {}
WFJ.OtherAddonNames = OtherAddonNames

local SURFACE = "unitframes" -- the records join the client's unit frames' (UI/UnitFrames)
local Compat = WFJ.Compat
local key = WFJ.Labels.keyer("other.")
local followed = setmetatable({}, { __mode = "k" }) -- a followed text → true
-- Our own write fires the hooks again, and so does the English UI/Render puts back for the reveal key: those are
-- ours, never the other addon's.
local busy = false

-- Unit frames by addon (Ellesmere UI: EllesmereUIUnitFrames, EUI_UnitFrames_Init.lua's SpawnUnitFrame names).
OtherAddonNames.FRAMES = {
  "EllesmereUIUnitFrames_Target", "EllesmereUIUnitFrames_Focus", "EllesmereUIUnitFrames_TargetTarget",
  "EllesmereUIUnitFrames_FocusTarget", "EllesmereUIUnitFrames_Boss1", "EllesmereUIUnitFrames_Boss2",
  "EllesmereUIUnitFrames_Boss3", "EllesmereUIUnitFrames_Boss4", "EllesmereUIUnitFrames_Boss5",
}
local DEPTH = 6 -- frames below a nameplate or unit frame the walk goes; a plate's name sits one or two down

local function secret(v) return Compat.secret(v) end

-- → the unit's English name when it is a creature's, else nil. Anything but a plain false for player or controlled
-- (a secret among them) leaves the name as written.
local function call(name, ...)
  local f = Compat.resolve(name)
  if type(f) ~= "function" then return nil end
  return f(...)
end

local function creatureName(unit)
  if type(unit) ~= "string" or secret(unit) then return nil end
  local exists = call("UnitExists", unit)
  if secret(exists) or not exists then return nil end
  local player, controlled = call("UnitIsPlayer", unit), call("UnitPlayerControlled", unit)
  if secret(player) or player ~= false or secret(controlled) or controlled ~= false then return nil end
  local name = UnitName(unit)
  if secret(name) or type(name) ~= "string" or name == "" then return nil end
  return name
end

-- A frame the client keeps from addons raises when looked into: asked first, through pcall.
local function forbidden(frame)
  local ok, no = pcall(function() return frame.IsForbidden ~= nil and frame:IsForbidden() end)
  return not ok or no == true
end

-- → the unit `frame` names, or nil: many addons' plates keep it in `unit`, the client's nameplate in
-- namePlateUnitToken, a secure unit button in its "unit" attribute
local function unitIn(frame)
  local token = rawget(frame, "unit") or rawget(frame, "namePlateUnitToken")
  if type(token) ~= "string" and type(frame.GetAttribute) == "function" then
    local ok, attr = pcall(frame.GetAttribute, frame, "unit")
    if ok then token = attr end
  end
  if type(token) == "string" and not secret(token) then return token end
  return nil
end

-- → the unit a text shows: the nearest frame above it that names one
local function unitOf(fs)
  local p = fs:GetParent()
  for _ = 1, DEPTH + 2 do
    if type(p) ~= "table" or forbidden(p) then return nil end
    local token = unitIn(p)
    if token then return token end
    p = p:GetParent()
  end
  return nil
end

local function apply(fs)
  if busy then return end
  local rk = key(fs)
  local rec = WFJ.SurfaceState.get(SURFACE, rk)
  -- the English UI/Render left there (the reveal key): ours, nothing to do
  if rec and rec.fs == fs and rec.applied == nil and fs:GetText() == rec.en then return end
  busy = true
  local name = creatureName(unitOf(fs))
  -- a text with no name the unit has (or no creature behind it) is dropped by NameLabels itself
  local ok, n = pcall(WFJ.NameLabels.around, SURFACE, rk, fs, name)
  if ok and n == 0 and name then ok = pcall(WFJ.NameLabels.bracketed, SURFACE, rk, fs) end
  if not ok then WFJ.SurfaceState.drop(SURFACE, rk) end
  busy = false
end

local function follow(fs)
  if not followed[fs] then
    followed[fs] = true
    local function after() apply(fs) end
    for _, method in ipairs({ "SetText", "SetFormattedText" }) do
      if type(fs[method]) == "function" then hooksecurefunc(fs, method, after) end
    end
  end
  apply(fs)
end

-- → whether a text is worth following: it holds `name`, or it is a title from the name list
local function holdsName(text, name)
  if secret(text) or type(text) ~= "string" or text == "" then return false end
  if text:find(name, 1, true) then return WFJ.Names.item(name) ~= nil end
  local inner = text:match("^<(.+)>$") or text
  return not inner:find("[|<>]") and WFJ.Names.item(inner) ~= nil
end

-- Every text under `frame` (DEPTH levels down) that holds `name` or a title, outside `skip`. → texts followed
local function scan(frame, name, skip, depth)
  if depth > DEPTH or frame == skip or forbidden(frame) then return 0 end
  local n = 0
  for _, region in ipairs({ frame:GetRegions() }) do
    if type(region.GetObjectType) == "function" and region:GetObjectType() == "FontString"
      and holdsName(region:GetText(), name) then
      follow(region)
      n = n + 1
    end
  end
  for _, child in ipairs({ frame:GetChildren() }) do n = n + scan(child, name, skip, depth + 1) end
  return n
end

-- The nameplate showing `unit` (a nameplate token, "target", "mouseover"). → texts followed
function OtherAddonNames.onPlate(unit)
  local plates = Compat.resolve("C_NamePlate")
  if type(plates) ~= "table" or type(plates.GetNamePlateForUnit) ~= "function" then return 0 end
  local plate = plates.GetNamePlateForUnit(unit)
  if type(plate) ~= "table" or forbidden(plate) then return 0 end
  local name = creatureName(unit)
  if not name or not WFJ.Names.item(name) then return 0 end
  return scan(plate, name, rawget(plate, "UnitFrame"), 0)
end

-- The listed unit frames that exist. → texts followed
function OtherAddonNames.onFrames()
  local n = 0
  for _, frameName in ipairs(OtherAddonNames.FRAMES) do
    local frame = rawget(_G, frameName)
    if type(frame) == "table" and not forbidden(frame) then
      local name = creatureName(unitIn(frame))
      if name and WFJ.Names.item(name) then n = n + scan(frame, name, nil, 0) end
    end
  end
  return n
end

local started = false

-- Called by Main. The other addon fills its frames on the same events, so each look is a frame later.
function OtherAddonNames.init()
  if started then return true end
  started = true
  local events = CreateFrame("Frame")
  for _, event in ipairs({ "NAME_PLATE_UNIT_ADDED", "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED",
    "INSTANCE_ENCOUNTER_ENGAGE_UNIT", "UPDATE_MOUSEOVER_UNIT" }) do
    events:RegisterEvent(event)
  end
  events:SetScript("OnEvent", function(_, event, token)
    C_Timer.After(0, function()
      if event == "NAME_PLATE_UNIT_ADDED" then
        WFJ.Perf.call(SURFACE, OtherAddonNames.onPlate, token)
      elseif event == "UPDATE_MOUSEOVER_UNIT" then
        WFJ.Perf.call(SURFACE, OtherAddonNames.onPlate, "mouseover")
      else
        WFJ.Perf.call(SURFACE, OtherAddonNames.onFrames)
        if event == "PLAYER_TARGET_CHANGED" then WFJ.Perf.call(SURFACE, OtherAddonNames.onPlate, "target") end
      end
    end)
  end)
  return true
end
