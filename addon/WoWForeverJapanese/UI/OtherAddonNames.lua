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
-- a followed text → why: NAME (it held its unit's name) or TITLE (it was a list name in angle brackets). A text is
-- only ever written as what it was followed as, so another lone name on the plate (its target-of-target line, a
-- player's name) is never taken for a title.
local followed = setmetatable({}, { __mode = "k" })
local NAME, TITLE = "name", "title"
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
local function isForbidden(frame) return frame.IsForbidden ~= nil and frame:IsForbidden() end
local function forbidden(frame)
  local ok, no = pcall(isForbidden, frame)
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

local function applyNow(fs, rk)
  local rec = WFJ.SurfaceState.get(SURFACE, rk)
  if rec and rec.fs == fs and rec.applied == nil then
    -- the English UI/Render left there (the reveal key): ours, nothing to do. A secret is never compared.
    local text = fs:GetText()
    if not secret(text) and text == rec.en then return end
  end
  -- a text with no name the unit has (or no creature behind it) is dropped by NameLabels itself
  if followed[fs] == TITLE then
    local text = fs:GetText()
    if not secret(text) and WFJ.NameLabels.bracketedName(text) and creatureName(unitOf(fs)) then
      WFJ.NameLabels.bracketed(SURFACE, rk, fs)
    else
      WFJ.SurfaceState.drop(SURFACE, rk)
    end
    return
  end
  WFJ.NameLabels.around(SURFACE, rk, fs, creatureName(unitOf(fs)))
end

-- Runs inside the other addon's own write: whatever fails here leaves its English and never reaches its code.
local function apply(fs)
  if busy then return end
  busy = true
  local rk = key(fs)
  local ok = pcall(applyNow, fs, rk)
  busy = false
  if not ok then WFJ.SurfaceState.drop(SURFACE, rk) end
end

local WRITERS = { "SetText", "SetFormattedText" }

local function follow(fs, why)
  if not followed[fs] then
    local function after() apply(fs) end
    for _, method in ipairs(WRITERS) do
      if type(fs[method]) == "function" then hooksecurefunc(fs, method, after) end
    end
  end
  followed[fs] = why
  apply(fs)
end

-- → why a text is worth following, or nil: it holds `name` (a name with Japanese, checked by the caller), or it is a
-- list name in angle brackets (a title)
local function reason(text, name)
  if secret(text) or type(text) ~= "string" or text == "" then return nil end
  if WFJ.NameLabels.contains(text, name) then return NAME end
  if WFJ.NameLabels.bracketedName(text) then return TITLE end
  return nil
end

-- Every shown text under `frame` (DEPTH levels down) that holds `name` or a title, outside `skip`. Only shown
-- texts: the client releases a nameplate's UnitFrame to a pool hidden, still a child of the plate, with the last
-- unit's English in its name [verified: blizzard_nameplates/blizzard_nameplates.lua:163-180]. → texts followed
local function scan(frame, name, skip, depth)
  if depth > DEPTH or frame == skip or forbidden(frame) then return 0 end
  local n = 0
  for _, region in ipairs(WFJ.Frames.regions(frame)) do
    if type(region.GetObjectType) == "function" and region:GetObjectType() == "FontString" and region:IsVisible() then
      local why = reason(region:GetText(), name)
      if why then
        follow(region, why)
        n = n + 1
      end
    end
  end
  for _, child in ipairs(WFJ.Frames.children(frame)) do n = n + scan(child, name, skip, depth + 1) end
  return n
end

-- The nameplate showing `unit` (a nameplate token, "target", "mouseover"). → texts followed
function OtherAddonNames.onPlate(unit)
  if not WFJ.State.names then return 0 end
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
  if not WFJ.State.names then return 0 end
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

-- The looks waiting for the next frame: a nameplate's unit, or FRAMES_JOB for the listed unit frames. Each is
-- queued once, and a frame takes at most PER_FRAME of them, so a crowd of nameplates appearing at once (a zone-in,
-- a city) is spread over frames instead of walked in one.
local FRAMES_JOB = "frames"
-- nameplate tokens run nameplate1..nameplate40 [unverified on Forever: the highest token the client hands out; a
-- plate past it is still looked at on its own NAME_PLATE_UNIT_ADDED, only not when names are chosen]
local MAX_PLATES = 40
local PER_FRAME = 4
local queued, order, scheduled = {}, {}, false
local drain

-- The next frame's drain, once. Without the client's timer (a stand-in client) the queue drains now.
local function schedule()
  if scheduled then return end
  local timer = Compat.resolve("C_Timer")
  if type(timer) == "table" and type(timer.After) == "function" then
    scheduled = true
    timer.After(0, drain)
  else
    drain()
  end
end

local function queue(job)
  if type(job) ~= "string" or queued[job] then return end
  queued[job] = true
  order[#order + 1] = job
  schedule()
end

drain = function()
  scheduled = false
  for _ = 1, PER_FRAME do
    local job = table.remove(order, 1)
    if not job then break end
    queued[job] = nil
    -- one look that fails never holds up the rest of the queue
    if job == FRAMES_JOB then
      pcall(WFJ.Perf.call, SURFACE, OtherAddonNames.onFrames)
    else
      pcall(WFJ.Perf.call, SURFACE, OtherAddonNames.onPlate, job)
    end
  end
  if #order > 0 then schedule() end
end

local started = false

-- Called by Main. The other addon fills its frames on the same events, so each look is a frame later.
function OtherAddonNames.init()
  if started then return true end
  started = true
  local events = CreateFrame("Frame")
  for _, event in ipairs({ "NAME_PLATE_UNIT_ADDED", "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED",
    "INSTANCE_ENCOUNTER_ENGAGE_UNIT", "UPDATE_MOUSEOVER_UNIT", "UNIT_NAME_UPDATE" }) do
    events:RegisterEvent(event)
  end
  -- only the target's and the focus's: every nameplate's unit fires it too, all fight long
  events:RegisterUnitEvent("UNIT_TARGET", "target", "focus")
  -- names chosen while plates are up: every plate and frame is looked at again (with names off nothing is followed)
  WFJ.State.on("names", function(on)
    if not on then return end
    for i = 1, MAX_PLATES do queue("nameplate" .. i) end
    queue(FRAMES_JOB)
  end)
  events:SetScript("OnEvent", function(_, event, unit)
    if event == "NAME_PLATE_UNIT_ADDED" then
      queue(unit)
    elseif event == "UPDATE_MOUSEOVER_UNIT" then
      queue("mouseover")
    elseif event == "UNIT_NAME_UPDATE" then
      -- the server sent a name after the plate came up ("Unknown" until then): the plate is looked at again
      if type(unit) == "string" and unit:sub(1, 9) == "nameplate" then queue(unit) end
    elseif event == "UNIT_TARGET" then
      -- the target's or the focus's target changed: their target frames show someone else now
      if unit == "target" or unit == "focus" then queue(FRAMES_JOB) end
    else
      queue(FRAMES_JOB)
      if event == "PLAYER_TARGET_CHANGED" then queue("target") end
    end
  end)
  return true
end
