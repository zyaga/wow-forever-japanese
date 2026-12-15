-- Core/WordData.lua: when the word data is loaded. The rows behind the word cards, the chat word cards, the word
-- marks and the word windows (readings, meanings, English word maps, chat words, frequency) ship in a second folder,
-- WoWForeverJapanese_Words, that the client loads only on demand (ADR-119). They are most of the addon's memory and
-- most of what each garbage collection walks, so a player with every word feature off never carries them.
--   WordData.atLogin()        → loads it inside the loading screen while any word feature is on
--   WordData.ensure()         → loads it now (a word window opened, a feature turned on); in combat after the fight
--   WordData.settingChanged() → a word feature's setting changed: loads it when one is on
--   WordData.combatEnded()    → the fight is over: a load that waited for it runs
--   WordData.loaded()         → true once the rows are in WFJ.Data
--   WordData.add(type, rows)  → the folder's files hand their rows in through this (only the word data's types)
-- A client addon cannot be unloaded: turning every feature off frees the memory at the next /reload.
-- The folder is turned back on before each load, so unticking it in the addon list never costs the cards, and one
-- from another version still loads (its rows are keyed by the text's hash, so an older one only has fewer words).
-- Only a folder that is not there leaves the rows empty, which every reader takes as "no card"; it is logged once.
-- Pure: the client calls come in through init.
local _, WFJ = ...
local WordData = {}
WFJ.WordData = WordData

WordData.ADDON = "WoWForeverJapanese_Words"
local MAIN = "WoWForeverJapanese"

-- the settings that read the word data: the word cards (both directions), the chat word cards, the word marks
WordData.FEATURES = { "readings.enabled", "chat.cards", "marks.enabled" }

local TYPES = { reading = true, gloss = true, english = true, pron = true, common = true, chatja = true,
  chaten = true, freqJa = true, freqEn = true, grammar = true }
WordData.TYPES = TYPES

-- setting(id), inCombat(), exists(addon), version(addon), isLoaded(addon), enable(addon), load(addon) → loaded,
-- reason, log(message), loaded(atLogin): the rows are in (the caches over them are worked out again)
local deps = {}
local state = "idle" -- idle | waiting (for the end of a fight) | loaded | failed
local asked = false -- a word window or a voiced line asked for it

function WordData.init(d)
  deps, state = d or {}, "idle"
end

function WordData.loaded() return state == "loaded" end

function WordData.wanted()
  for _, id in ipairs(WordData.FEATURES) do
    if deps.setting(id) then return true end
  end
  return false
end

function WordData.add(type_, rows)
  if not TYPES[type_] then error("WordData.add: not a word data type: " .. tostring(type_), 2) end
  WFJ.Data.add(type_, rows)
end

local function fail(why)
  state = "failed"
  deps.log(why)
  return false
end

-- `atLogin`: loaded inside the loading screen, before anything was shown
local function done(atLogin)
  state = "loaded"
  local ok, err = pcall(deps.loaded, atLogin == true)
  if not ok then deps.log("after the word data loaded: " .. tostring(err)) end
  return true
end

local function load(atLogin)
  if deps.isLoaded(WordData.ADDON) then return done(atLogin) end
  if not deps.exists(WordData.ADDON) then return fail(WordData.ADDON .. " is missing") end
  local mine, theirs = deps.version(MAIN), deps.version(WordData.ADDON)
  if mine ~= theirs then
    deps.log(("%s is %s, the addon is %s: loaded anyway"):format(WordData.ADDON, tostring(theirs), tostring(mine)))
  end
  deps.enable(WordData.ADDON) -- unticked in the addon list: the client refuses to load it until it is turned on
  local ok, reason = deps.load(WordData.ADDON)
  if not ok then return fail(("%s did not load: %s"):format(WordData.ADDON, tostring(reason))) end
  return done(atLogin)
end

-- `atLogin`: inside the loading screen, where a fight cannot stutter
function WordData.ensure(atLogin)
  if state == "loaded" then return true end
  if state == "failed" then return false end
  if not atLogin and deps.inCombat() then
    state = "waiting" -- a second ask in the same fight waits with the first
    return false
  end
  return load(atLogin)
end

function WordData.atLogin()
  if not WordData.wanted() then return false end
  return WordData.ensure(true)
end

function WordData.settingChanged()
  if WordData.wanted() then WordData.ensure() end
end

-- A word window or a voiced line asks: loaded now, or once the fight is over. Its ask outlives a setting turned
-- off in the meantime.
function WordData.ask()
  asked = true
  return WordData.ensure()
end

-- A load put off by a fight runs only if something still wants it: a setting turned on and off again in the same
-- fight loads nothing.
function WordData.combatEnded()
  if state ~= "waiting" then return end
  state = "idle"
  if asked or WordData.wanted() then load() end
end
