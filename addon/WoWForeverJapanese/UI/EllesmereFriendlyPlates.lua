-- UI/EllesmereFriendlyPlates.lua: Ellesmere UI's "Show Friendly NPC Nameplates", kept in step with the names choice
-- (ADR-115). Ellesmere shows no nameplate on a friendly NPC unless that option is on (off by default), and it sets the
-- client's friendly NPC nameplate settings from it at every login and zone change, over what UI/NamePlateSetting
-- turned on. With no nameplate the client draws an NPC's English name over its head, where no addon writes.
-- So when the player chooses Japanese names the option is turned on the way Ellesmere's own options page does it
-- (EllesmereUIOptions/Nameplates_Options/FriendlyPage_Options.lua: the profile's showFriendlyNPCs, the client's two
-- settings, then the module's UpdateFriendlyNameplateSystem), once per Ellesmere profile: Ellesmere keeps its settings
-- in named profiles and a character may use any of them (EllesmereUI_Lite.lua NewDB, EllesmereUIDB.activeProfile).
-- The saved settings hold, per profile name, the player's value from before (euiFriendly[<profile>] = { was = … }); a
-- profile with a record has been asked, so a player who turns the option off again keeps it off. Choosing English
-- names puts a profile's kept value back the next time that profile is active. The client refuses settings in a
-- fight, so a write asked for in one waits for its end.
-- Without Ellesmere's nameplates module, or with one whose members changed, nothing is written.
--   EllesmereFriendlyPlates.init()  follows the names choice; looks again a frame after each login and zone change
--   EllesmereFriendlyPlates.sync()  brings the option in step with the names choice now
local _, WFJ = ...
local EllesmereFriendlyPlates = {}
WFJ.EllesmereFriendlyPlates = EllesmereFriendlyPlates

local CVARS = { "nameplateShowFriendlyNPCs", "nameplateShowFriendlyNpcs" } -- the two spellings Ellesmere writes

-- → Ellesmere's nameplates module and its profile, or nil
local function module()
  local E = rawget(_G, "EllesmereUI")
  local mods = type(E) == "table" and rawget(E, "_ModuleNS") or nil
  local ns = type(mods) == "table" and mods.EllesmereUINameplates or nil
  local db = type(ns) == "table" and ns.db or nil
  local profile = type(db) == "table" and db.profile or nil
  if type(profile) ~= "table" then return nil end
  return ns, profile
end

local function setOption(ns, profile, on)
  profile.showFriendlyNPCs = on
  local C = WFJ.Compat.resolve("C_CVar")
  if type(C) == "table" and type(C.SetCVar) == "function" then
    for _, cvar in ipairs(CVARS) do pcall(C.SetCVar, cvar, on and "1" or "0") end
  end
  if type(ns.UpdateFriendlyNameplateSystem) == "function" then pcall(ns.UpdateFriendlyNameplateSystem) end
end

local waiting = false -- a write asked for in a fight

-- → the name of Ellesmere's active profile (its own default is "Default")
local function profileName()
  local central = rawget(_G, "EllesmereUIDB")
  local name = type(central) == "table" and rawget(central, "activeProfile") or nil
  return type(name) == "string" and name ~= "" and name or "Default"
end

function EllesmereFriendlyPlates.sync()
  local db = rawget(_G, "WFJ_DB")
  local ns, profile = module()
  if type(db) ~= "table" or not ns then return end
  if InCombatLockdown() then
    waiting = true
    return
  end
  waiting = false
  local kept = type(db.euiFriendly) == "table" and db.euiFriendly or {}
  local name = profileName()
  if WFJ.State.names then
    if kept[name] then return end -- asked once: the option is the player's from then on
    kept[name] = { was = profile.showFriendlyNPCs == true }
    db.euiFriendly = kept
    if profile.showFriendlyNPCs ~= true then setOption(ns, profile, true) end
    return
  end
  local record = kept[name]
  if not record then return end
  kept[name] = nil
  db.euiFriendly = next(kept) and kept or nil
  if profile.showFriendlyNPCs ~= record.was then setOption(ns, profile, record.was) end
end

local started = false

function EllesmereFriendlyPlates.init()
  if started then return true end
  started = true
  WFJ.State.on("names", function() EllesmereFriendlyPlates.sync() end)
  local events = CreateFrame("Frame")
  events:RegisterEvent("PLAYER_ENTERING_WORLD")
  events:RegisterEvent("PLAYER_REGEN_ENABLED")
  events:SetScript("OnEvent", function(_, event)
    -- Ellesmere sets the client's settings from its profile on PLAYER_ENTERING_WORLD too: a frame after it
    if event ~= "PLAYER_ENTERING_WORLD" and not waiting then return end
    local timer = WFJ.Compat.resolve("C_Timer")
    if type(timer) == "table" and type(timer.After) == "function" then
      timer.After(0, EllesmereFriendlyPlates.sync)
    else
      EllesmereFriendlyPlates.sync()
    end
  end)
  return true
end
