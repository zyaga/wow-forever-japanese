-- Core/WordFrequency.lua: how often each word of the game's text is used (docs/systems/word-status.md), the read
-- path over WFJ.Data.freqJa, freqEn and grammar. Pure: no globals, no frames.
--   Frequency.count(lang)        → how many words the list holds
--   Frequency.rank(lang, key)    → the word's place, most used first (1 = the most used) | nil
--   Frequency.uses(lang, key)    → { n, … } per kind of text, in Frequency.KINDS order | nil
--   Frequency.grammar(key)       → true for a Japanese grammar word (it starts as Ignored)
--   Frequency.has(lang, key)     → whether the list has the word (its row; a row may carry no rank)
--   Frequency.walk(lang, cursor, over, fn) → the cursor to go on from | nil at the end of the list
--   Frequency.ordered(lang)      → whether a walk has reached the end, so `at` answers
--   Frequency.at(lang, rank)     → the word key at that place | nil (also before the list is ordered)
--   Frequency.index(over)        → true while the Japanese indexes still have work left
--   Frequency.forms(word)        → the keys of a Japanese dictionary form, one per reading | nil
--   Frequency.read(reading)      → the keys of the Japanese words read that way | nil
--   Frequency.reset()            → forget what was worked out (the word data loaded late)
--   Frequency.generation()       → a number that moves with every reset
-- `lang` is "ja" or "en". A Japanese key is "dictionary form<TAB>reading"; an English key is the lower-cased
-- word. Rows (generated, Data/Freq/): [key] = "q,g,b,u,i,s,r", one count per kind of text and then the word's
-- rank, worked out by the build. A word's rank, uses and the count are read from the rows, so asking for them
-- costs one lookup. Only the things that need every word go through `walk`, which a caller runs a slice at a time
-- (Core/Slices): the order by rank (`at`) and the two Japanese indexes.
local _, WFJ = ...
local Frequency = {}
WFJ.WordFrequency = Frequency

Frequency.KINDS = { "quest", "gossip", "book", "ui", "item", "spell" }
-- rows between two readings of the clock: few enough that a slice ends within a fraction of a millisecond of
-- its time with the client's interpreter (a row costs about 20 microseconds there)
Frequency.CHECK_EVERY = 16

local TYPE = { ja = "freqJa", en = "freqEn" }
local USES = "^(%d+),(%d+),(%d+),(%d+),(%d+),(%d+)"
local RANK = "^%d+,%d+,%d+,%d+,%d+,%d+,(%d+)$"
-- lang → { list = { [rank] = key }, done = bool }. One list of strings per language and no table per word: tens
-- of thousands of small tables are what made a 2 MB list take 30 MB, and every one is walked by each collection.
local orders = {}
local indexes -- the Japanese { forms = { [word] = { key, … } }, read = { [reading] = { key, … } }, done, cursor }
local generation = 0

local function rows(lang) return WFJ.Data[TYPE[lang]] or {} end

local function never() return false end

-- The word data arrived after something read the list (it loads on demand): everything is worked out again.
function Frequency.reset()
  orders, indexes = {}, nil
  generation = generation + 1
end

function Frequency.generation() return generation end

function Frequency.count(lang) return WFJ.Data.count(TYPE[lang]) end

-- nil for a word the list does not hold, and for a row with no rank (a word data folder older than the addon)
-- Whether the list has the word. Asked for by the row, never by its rank: an older word data folder's rows
-- carry none.
function Frequency.has(lang, key) return rows(lang)[key] ~= nil end

function Frequency.rank(lang, key)
  local row = rows(lang)[key]
  return row and tonumber(row:match(RANK)) or nil
end

-- → { n, … } per kind of text, a new table each call | nil
function Frequency.uses(lang, key)
  local row = rows(lang)[key]
  if not row then return nil end
  local q, g, b, u, i, s = row:match(USES)
  if not q then return nil end
  return { tonumber(q), tonumber(g), tonumber(b), tonumber(u), tonumber(i), tonumber(s) }
end

function Frequency.grammar(key) return WFJ.Data.grammar[key] ~= nil end

-- Calls fn(key, rank, q, g, b, u, i, s) for the rows after `cursor` (nil: from the start) until `over()` says the
-- slice's time is up, asked every CHECK_EVERY rows. → the cursor for the next slice, or nil when the last row
-- was handed over. The rows must not change between two slices of one walk (see `generation`).
function Frequency.walk(lang, cursor, over, fn)
  local t = rows(lang)
  local order = orders[lang]
  if not order then
    order = { list = {}, done = false }
    orders[lang] = order
  end
  local list, filled, n = order.list, order.done, 0
  local key, row = next(t, cursor)
  while key ~= nil do
    local q, g, b, u, i, s = row:match(USES)
    local rank = tonumber(row:match(RANK))
    if rank and not filled then list[rank] = key end
    fn(key, rank, tonumber(q) or 0, tonumber(g) or 0, tonumber(b) or 0, tonumber(u) or 0, tonumber(i) or 0,
      tonumber(s) or 0)
    n = n + 1
    if n % Frequency.CHECK_EVERY == 0 and over() then return key end
    key, row = next(t, key)
  end
  order.done = true
  return nil
end

function Frequency.ordered(lang)
  local order = orders[lang]
  return order ~= nil and order.done
end

function Frequency.at(lang, rank)
  local order = orders[lang]
  return order and order.done and order.list[rank] or nil
end

-- The Japanese dictionary forms and readings, each with the keys that hold them, a slice at a time.
-- → true while work is left
function Frequency.index(over)
  if not indexes then indexes = { forms = {}, read = {}, done = false } end
  local ix = indexes
  if ix.done then return false end
  local t, n = rows("ja"), 0
  local key = next(t, ix.cursor)
  while key ~= nil do
    local word, reading = key:match("^([^\t]+)\t([^\t]+)$")
    if word then
      local f = ix.forms[word]
      if not f then f = {}; ix.forms[word] = f end
      f[#f + 1] = key
      local r = ix.read[reading]
      if not r then r = {}; ix.read[reading] = r end
      r[#r + 1] = key
    end
    ix.cursor = key
    n = n + 1
    if n % Frequency.CHECK_EVERY == 0 and over() then return true end
    key = next(t, key)
  end
  ix.done, ix.cursor = true, nil
  return false
end

-- A caller that did not run `index` in slices first gets the indexes worked out here, in one go.
local function indexed()
  while Frequency.index(never) do end
  return indexes
end

function Frequency.forms(word) return indexed().forms[word] end
function Frequency.read(reading) return indexed().read[reading] end
