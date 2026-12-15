-- Core/WordFrequency.lua: how often each word of the game's text is used (docs/systems/word-status.md), the read
-- path over WFJ.Data.freqJa, freqEn and grammar. Pure: no globals, no frames.
--   Frequency.count(lang)        → how many words the list holds
--   Frequency.rank(lang, key)    → the word's place, most used first (1 = the most used) | nil
--   Frequency.at(lang, rank)     → the word key at that place | nil
--   Frequency.uses(lang, key)    → { n, … } per kind of text, in Frequency.KINDS order | nil
--   Frequency.usesAt(lang, r, k) → the count of the word at rank r for kind k, with no table made | nil
--   Frequency.reset()            → work everything out again on next use (the word data loaded late)
--   Frequency.grammar(key)       → true for a Japanese grammar word (it starts as Ignored)
--   Frequency.forms(word)        → the keys of a Japanese dictionary form, one per reading | nil
--   Frequency.read(reading)      → the keys of the Japanese words read that way | nil
-- `lang` is "ja" or "en". A Japanese key is "dictionary form<TAB>its reading"; an English key is the lower-cased
-- word. Rows (generated, Data/Freq/): [key] = "q,g,b,u,i,s", one count per kind of text. The order is worked out
-- here, once per language and on first use: most used first, equal totals by key, so a new word changes one data
-- file.
local _, WFJ = ...
local Frequency = {}
WFJ.WordFrequency = Frequency

Frequency.KINDS = { "quest", "gossip", "book", "ui", "item", "spell" }

local TYPE = { ja = "freqJa", en = "freqEn" }
local KIND_COUNT = #Frequency.KINDS
-- lang → { order = { key, … } most used first, rankOf = { [key] = rank }, uses = { [kind] = { [rank] = n } } }
-- Plain lists of strings and numbers, no table per word: tens of thousands of small tables are what made a 2 MB
-- list take 30 MB, and every one of them is walked by each garbage collection.
local lists = {}
local indexes -- the Japanese { forms = { [word] = { key, … } }, read = { [reading] = { key, … } } }, on first use

local function build(lang)
  local list = lists[lang]
  if list then return list end
  local rows = WFJ.Data[TYPE[lang]] or {}
  local order, totals = {}, {}
  for key, row in pairs(rows) do
    local total = 0
    for digits in row:gmatch("%d+") do total = total + tonumber(digits) end
    order[#order + 1], totals[key] = key, total
  end
  table.sort(order, function(a, b)
    if totals[a] ~= totals[b] then return totals[a] > totals[b] end
    return a < b
  end)
  local rankOf, uses = {}, {}
  for kind = 1, KIND_COUNT do uses[kind] = {} end
  for rank, key in ipairs(order) do
    rankOf[key] = rank
    local kind = 0
    for digits in rows[key]:gmatch("%d+") do
      kind = kind + 1
      if kind > KIND_COUNT then break end
      uses[kind][rank] = tonumber(digits)
    end
    for k = kind + 1, KIND_COUNT do uses[k][rank] = 0 end
  end
  list = { order = order, rankOf = rankOf, uses = uses }
  lists[lang] = list
  return list
end

-- the Japanese dictionary forms and readings, each with the keys that hold them
local function index()
  if indexes then return indexes end
  local forms, read = {}, {}
  for _, key in ipairs(build("ja").order) do
    local word, reading = key:match("^([^\t]+)\t([^\t]+)$")
    if word then
      local f = forms[word]
      if not f then f = {}; forms[word] = f end
      f[#f + 1] = key
      local r = read[reading]
      if not r then r = {}; read[reading] = r end
      r[#r + 1] = key
    end
  end
  indexes = { forms = forms, read = read }
  return indexes
end

-- The word data arrived after something read the list empty (it loads on demand): work it out again on next use.
function Frequency.reset()
  lists, indexes = {}, nil
end

function Frequency.count(lang) return #build(lang).order end
function Frequency.rank(lang, key) return build(lang).rankOf[key] end
function Frequency.at(lang, rank) return build(lang).order[rank] end
-- → { n, … } per kind of text, a new table each call | nil
function Frequency.uses(lang, key)
  local list = build(lang)
  local rank = list.rankOf[key]
  if not rank then return nil end
  local out = {}
  for kind = 1, KIND_COUNT do out[kind] = list.uses[kind][rank] end
  return out
end
-- → how often the word at `rank` is used in the kind of text at `kind` (Frequency.KINDS) | nil past the end
function Frequency.usesAt(lang, rank, kind)
  local at = build(lang).uses[kind]
  return at and at[rank]
end
function Frequency.grammar(key) return WFJ.Data.grammar[key] ~= nil end
function Frequency.forms(word) return index().forms[word] end
function Frequency.read(reading) return index().read[reading] end
