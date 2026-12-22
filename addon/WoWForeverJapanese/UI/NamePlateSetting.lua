-- UI/NamePlateSetting.lua: the client's own nameplate settings, kept in step with the names choice.
-- A name over a creature's head is drawn by the client in the game world, where no addon can write. A unit with a
-- nameplate shows its name there instead, and a nameplate's name is a widget (UI/UnitFrames writes it). So Japanese
-- names over heads need a nameplate on every creature that has a name: the client's settings for enemy units
-- (neutral ones among them), their minions and minor units, friendly NPCs, and the one that shows nameplates out
-- of combat too [verified: forever-ui-1.60.1.71037 blizzard_settingsdefinitions_frame/nameplates.lua:461-520, the
-- settings and their CVars; without the last one the client shows nameplates only in combat, :461 and its tooltip].
-- A player's nameplate is not asked for: a player's name is never changed.
-- A nameplate shows only within the client's nameplate range while the name over a head shows from farther, so
-- Japanese names also widen that range as far as the client takes it (it holds a larger value to its own limit)
-- and turn off the client's English names over NPC heads, the four settings its NPC names option writes
-- [verified: forever-ui-1.60.1.71037 blizzard_settingsdefinitions_frame/nameplates.lua:362-412]. A player's and a
-- pet's name over a head stay.
-- When the player chooses Japanese names each setting not at the value it wants is set to it and its value before
-- that is kept in the saved settings; choosing English names puts those values back. A value the player sets by
-- hand afterwards is left alone: with Japanese names on and one of the main settings off, one chat line says names
-- over heads are English, when it happens and once at each login.
-- Nameplate settings are refused in combat [likely; the in-game check is in docs/testing/strategy.md], so a write
-- asked for in combat waits for PLAYER_REGEN_ENABLED (Main routes it to flush). It waits in the saved settings
-- (namePlatesPending), so a reload during the fight does not lose it and a setting found at its earlier value at
-- login is known to be the player's own doing.
-- The client keeps the range for each character and the other settings for the account [likely: the CVar list
-- players publish from the client], while the saved settings are the account's. So the range is noted under the
-- character it belongs to (slot), and each character's own login sets it or puts it back.
--   NamePlateSetting.start(db)   after the saved settings applied: follows the names choice from here on, and says
--                                the login line when it is owed
--   NamePlateSetting.flush()     combat ended
local _, WFJ = ...
local NamePlateSetting = {}
WFJ.NamePlateSetting = NamePlateSetting

local Compat = WFJ.Compat
local NAMESPACE = "nameplatesetting"
NamePlateSetting.SURFACE = NAMESPACE -- a Compat namespace, not a translated surface
-- Every setting Japanese names change. The first three decide whether a creature has a nameplate at all; the line
-- about names in English is said for those. The next two only widen the enemy setting; then the range, and the
-- English names over NPC heads.
NamePlateSetting.CVARS = { "nameplateShowFriendlyNpcs", "nameplateShowEnemies", "nameplateShowAll",
  "nameplateShowEnemyMinions", "nameplateShowEnemyMinus", "nameplateMaxDistance", "UnitNameNPC",
  "UnitNameHostleNPC", "UnitNameInteractiveNPC", "UnitNameFriendlySpecialNPCName" }
NamePlateSetting.MAIN = 3
NamePlateSetting.CVAR = NamePlateSetting.CVARS[1]
-- the value each setting is set to; any other is turned on
NamePlateSetting.WANT = { nameplateMaxDistance = "60", UnitNameNPC = "0", UnitNameHostleNPC = "0",
  UnitNameInteractiveNPC = "0", UnitNameFriendlySpecialNPCName = "0" }
local function want(cvar) return NamePlateSetting.WANT[cvar] or "1" end
local PER_CHARACTER = { nameplateMaxDistance = true }
local API = { inCombat = { "InCombatLockdown" }, cvars = { "C_CVar" }, guid = { "UnitGUID" } }
for key, cands in pairs(API) do Compat.declare(NAMESPACE, key, cands) end
NamePlateSetting.API = API

local db, watcher
local wasOn -- whether every main setting was on at the last look, so the line is said when one goes off, once

local function cvars()
  local C = Compat.resolve("C_CVar")
  if type(C) == "table" and type(C.GetCVar) == "function" and type(C.SetCVar) == "function" then return C end
  return nil
end

local function inCombat()
  local fn = Compat.resolve("InCombatLockdown")
  return type(fn) == "function" and fn() and true or false
end

-- → true / false, or nil when the client has no such setting
local function isOn(cvar)
  local C = cvars()
  if not C then return nil end
  local v = C.GetCVar(cvar or NamePlateSetting.CVAR)
  if v == nil then return nil end
  return v == "1"
end
NamePlateSetting.isOn = isOn

-- → whether every main setting this client has is on, or nil when it has none of them
local function allOn()
  local any, on = false, true
  for i = 1, NamePlateSetting.MAIN do
    local state = isOn(NamePlateSetting.CVARS[i])
    if state ~= nil then
      any = true
      on = on and state
    end
  end
  if not any then return nil end
  return on
end

-- → the name a setting is noted under in the saved tables: its own, and for a setting of each character also a
-- hash of the character's id (the id itself is not saved)
local function slot(cvar)
  if not PER_CHARACTER[cvar] then return cvar end
  local fn = Compat.resolve("UnitGUID")
  local guid = type(fn) == "function" and fn("player") or nil
  return type(guid) == "string" and cvar .. "@" .. WFJ.Hash.key(guid) or cvar
end

-- → whether a write for this character waits for combat to end
local function isWaiting()
  local waiting = db.namePlatesPending
  if not waiting then return false end
  for _, cvar in ipairs(NamePlateSetting.CVARS) do
    if waiting[slot(cvar)] ~= nil then return true end
  end
  return false
end

local function write(cvar, value)
  local C = cvars()
  if not C then return end
  local waiting = db.namePlatesPending
  if inCombat() then
    waiting = waiting or {}
    waiting[slot(cvar)] = value
    db.namePlatesPending = waiting
    return
  end
  if waiting then
    waiting[slot(cvar)] = nil
    if next(waiting) == nil then db.namePlatesPending = nil end
  end
  pcall(C.SetCVar, cvar, value) -- a value past the client's limit is never worth an error
end

local function current(cvar)
  local waiting = db.namePlatesPending
  local key = slot(cvar)
  if waiting and waiting[key] ~= nil then return waiting[key] end -- a waiting write is what the setting will be
  local C = cvars()
  return C and C.GetCVar(cvar)
end

local function warn()
  local W, T = WFJ.OptionsWidgets, WFJ.OptionsText
  if not (W and T) then return end
  print(W.pick(T.get("names.plates.off")))
end

-- The values kept from before Japanese names turned a setting on, by setting. Saved settings of a version that
-- knew one setting hold its value alone.
local function kept()
  if type(db.namePlatesWas) == "string" then db.namePlatesWas = { [NamePlateSetting.CVAR] = db.namePlatesWas } end
  return db.namePlatesWas
end

-- Sets every setting not at its value and that Japanese names has not set before, keeping its value.
-- A setting already asked for is the player's from then on.
local function turnOn()
  local was = kept() or {}
  local asked = type(db.namePlatesAsked) == "table" and db.namePlatesAsked or {}
  for _, cvar in ipairs(NamePlateSetting.CVARS) do
    local value, key = current(cvar), slot(cvar)
    if value ~= nil and not asked[key] then
      asked[key] = true
      -- a range an earlier version noted for the whole account: a character it was not set on still has that value
      local shared = key ~= cvar and was[cvar] or nil
      if shared ~= nil and value ~= shared then
        was[key] = shared
      elseif value ~= want(cvar) then
        -- what choosing English names puts back; a value kept from a choice reversed in the same fight stays
        if was[key] == nil then was[key] = value end
        write(cvar, want(cvar))
      end
    end
  end
  db.namePlatesAsked = asked
  db.namePlatesWas = next(was) and was or nil
end

-- Puts back what was kept. Another character's range stays noted until that character logs in.
local function putBack()
  local was = kept() or {}
  db.namePlatesAsked = nil
  for _, cvar in ipairs(NamePlateSetting.CVARS) do
    local key = slot(cvar)
    local value = was[key]
    if value == nil then value = was[cvar] end
    was[key], was[cvar] = nil, nil
    if value ~= nil then write(cvar, value) end
  end
  db.namePlatesWas = next(was) and was or nil
end

-- The names choice changed, by the welcome window's Confirm or the settings page.
local function onNames(japanese)
  if type(db) ~= "table" or allOn() == nil then return end
  if japanese then turnOn() else putBack() end
  if not isWaiting() then wasOn = allOn() end
end

-- The client's setting may have changed under us (its own options page, another addon, a slash command).
local function onChanged()
  local on = allOn()
  if on == nil then return end
  if wasOn and not on and WFJ.State.names and not isWaiting() then warn() end
  wasOn = on
end

function NamePlateSetting.flush()
  if type(db) ~= "table" or inCombat() then return end
  for _, cvar in ipairs(NamePlateSetting.CVARS) do
    local waiting = db.namePlatesPending
    local value = waiting and waiting[slot(cvar)]
    if value ~= nil then write(cvar, value) end
  end
  wasOn = allOn()
end

function NamePlateSetting.start(saved)
  db = saved
  wasOn = allOn()
  if wasOn == nil then return false end -- no such setting on this client: nothing to follow
  if not watcher then
    watcher = CreateFrame("Frame")
    watcher:RegisterEvent("CVAR_UPDATE")
    watcher:SetScript("OnEvent", onChanged)
    WFJ.State.on("names", onNames)
  end
  NamePlateSetting.flush() -- a choice made in a fight that a reload cut off, either way
  if WFJ.State.names then
    -- a setting never asked for yet (one this version added) is turned on here. Any other setting that is off is
    -- the player's, and they are told what it means.
    if type(db.namePlatesAsked) ~= "table" then
      -- settings saved before the list of asked settings existed: Japanese names asked for the first setting
      -- then, so off now is the player's own choice
      db.namePlatesAsked = { [NamePlateSetting.CVAR] = true }
    end
    turnOn()
    if not isWaiting() then
      wasOn = allOn()
      if not wasOn then warn() end
    end
  elseif kept() then
    putBack() -- English names were chosen on another character: this one's range is still to put back
  end
  return true
end
