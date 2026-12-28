-- Core/WordTally.lua: what is worked out from every word's status (docs/systems/word-status.md): how many of
-- the game's words are known, learning and ignored, how much of the game's text that is, and the words to learn
-- next. Pure: no globals, no frames.
--   Tally.counts(lang)          → known, learning, ignored | nil while they are being counted
--   Tally.score(lang)           → { known, counted, kinds = { [kind] = { known, counted } } } | nil the same way
--   Tally.learnNext(lang, key)  → true for one of the most used words that are still unknown
--   Tally.whenDone(lang, fn)    calls fn once the counts are there (now, when they already are)
--   Tally.moved(lang, key, from, to)  a word's status changed (Core/WordStatus says so after every write)
--   Tally.reset()               every status may have changed (a load, the word data arriving late)
-- Counting reads every word once, a slice at a time (Core/Slices, Frequency.walk). After that a change of one
-- word's status moves the sums by that word alone, so nothing is counted twice. The words to learn next are found
-- by going down the ranks until enough unknown words are found; a change marks the set stale and it is found
-- again in slices, the last set answering meanwhile (a word that stopped being unknown leaves it at once).
-- Fires the State event "wordTally"(lang) when the counts are done and when the set to learn next changed.
-- With no Core/Slices (or no timer) the work runs to its end where it is asked for, and no event is fired.
local _, WFJ = ...
local Tally = {}
WFJ.WordTally = Tally

local tallies = {} -- lang → { known, learning, ignored, unknown, c = { per kind }, k = { per kind }, done, cursor }
local nexts = {} -- lang → { set, ready, stale, wanted, at, found, building, cursor }
local waiting = {} -- lang → { fn, … } to call when the counts are done

local function never() return false end

local function deferred()
  return WFJ.Slices ~= nil and WFJ.Slices.deferred()
end

local function run(name, fn)
  if deferred() then
    WFJ.Slices.add(name, fn)
  else
    while fn(never) do end
  end
end

local function announce(lang)
  if deferred() and WFJ.State then WFJ.State.fire("wordTally", lang) end
end

local function fresh()
  return { known = 0, learning = 0, ignored = 0, unknown = 0, c = { 0, 0, 0, 0, 0, 0 }, k = { 0, 0, 0, 0, 0, 0 },
    done = false, generation = WFJ.WordFrequency.generation() }
end

-- one word in (sign 1) or out (sign -1) of the sums: an ignored word is in no score, a known one in both halves
local function add(t, status, sign, q, g, b, u, i, s)
  t[status] = t[status] + sign
  if status == "ignored" then return end
  local c = t.c
  c[1], c[2], c[3], c[4], c[5], c[6] = c[1] + sign * q, c[2] + sign * g, c[3] + sign * b, c[4] + sign * u,
    c[5] + sign * i, c[6] + sign * s
  if status ~= "known" then return end
  local k = t.k
  k[1], k[2], k[3], k[4], k[5], k[6] = k[1] + sign * q, k[2] + sign * g, k[3] + sign * b, k[4] + sign * u,
    k[5] + sign * i, k[6] + sign * s
end

local function count(lang, over)
  local t = tallies[lang]
  if not t or t.done then return false end
  local F, Status = WFJ.WordFrequency, WFJ.WordStatus
  if t.restart or t.generation ~= F.generation() then
    t = fresh()
    tallies[lang] = t
  end
  t.cursor = F.walk(lang, t.cursor, over, function(key, _, q, g, b, u, i, s)
    add(t, Status.get(lang, key), 1, q, g, b, u, i, s)
  end)
  if t.cursor ~= nil then return true end
  t.done = true
  local list = waiting[lang]
  waiting[lang] = nil
  for _, fn in ipairs(list or {}) do fn() end
  announce(lang)
  return false
end

local function ensure(lang)
  local t = tallies[lang]
  -- counted over rows that have been replaced since (the word data loaded after the first count)
  if t and t.done and t.generation ~= WFJ.WordFrequency.generation() then t = nil end
  if not t then
    t = fresh()
    tallies[lang] = t
  end
  if not t.done then run("wordTally." .. lang, function(over) return count(lang, over) end) end
  return tallies[lang]
end

function Tally.counts(lang)
  local t = ensure(lang)
  if not t.done then return nil end
  return t.known, t.learning, t.ignored
end

function Tally.score(lang)
  local t = ensure(lang)
  if not t.done then return nil end
  if not t.score then
    local score = { known = 0, counted = 0, kinds = {} }
    for at, kind in ipairs(WFJ.WordFrequency.KINDS) do
      score.kinds[kind] = { known = t.k[at], counted = t.c[at] }
      score.known, score.counted = score.known + t.k[at], score.counted + t.c[at]
    end
    t.score = score
  end
  return t.score
end

function Tally.whenDone(lang, fn)
  local t = tallies[lang]
  if t and t.done then return fn() end
  local list = waiting[lang]
  if not list then list = {}; waiting[lang] = list end
  list[#list + 1] = fn
  ensure(lang)
end

-- ── The words to learn next ───────────────────────────────────────────────────

local function sameSet(a, b)
  for key in pairs(a) do if not b[key] then return false end end
  for key in pairs(b) do if not a[key] then return false end end
  return true
end

local function find(lang, over)
  local n = nexts[lang]
  if not n or not (n.stale or not n.ready) then return false end
  local F, Status = WFJ.WordFrequency, WFJ.WordStatus
  if n.generation ~= F.generation() then
    n.generation, n.cursor, n.building = F.generation(), nil, nil
  end
  -- the ranks' order comes from a whole walk of the rows: the count's, or this one when nothing counted yet
  if not F.ordered(lang) then
    n.cursor = F.walk(lang, n.cursor, over, never)
    if n.cursor ~= nil then return true end
  end
  if n.restart or not n.building then
    n.restart, n.building, n.at, n.found = false, {}, 1, 0
  end
  local total, want, checked = F.count(lang), Status.LEARN_NEXT, 0
  while n.at <= total and n.found < want do
    local key = F.at(lang, n.at)
    if key and Status.get(lang, key) == "unknown" then
      n.building[key] = true
      n.found = n.found + 1
    end
    n.at = n.at + 1
    checked = checked + 1
    if checked % F.CHECK_EVERY == 0 and over() then return true end
  end
  local changed = not n.ready or not sameSet(n.set, n.building)
  n.set, n.building, n.ready, n.stale = n.building, nil, true, false
  if changed then announce(lang) end
  return false
end

function Tally.learnNext(lang, key)
  local n = nexts[lang]
  if n and n.ready and n.generation ~= WFJ.WordFrequency.generation() then n = nil end
  if not n then
    n = { set = {}, ready = false, stale = false, generation = WFJ.WordFrequency.generation() }
    nexts[lang] = n
  end
  if not n.ready or n.stale then run("wordTally.next." .. lang, function(over) return find(lang, over) end) end
  return n.set[key] == true and WFJ.WordStatus.get(lang, key) == "unknown"
end

-- ── Changes ───────────────────────────────────────────────────────────────────

function Tally.moved(lang, key, from, to)
  if from == to then return end
  local t = tallies[lang]
  if t then
    if not t.done then
      t.restart = true -- the count is under way and may or may not have read this word yet: it begins again
    else
      local uses = WFJ.WordFrequency.uses(lang, key)
      if uses then -- a word outside the game's list is in no sum
        add(t, from, -1, uses[1], uses[2], uses[3], uses[4], uses[5], uses[6])
        add(t, to, 1, uses[1], uses[2], uses[3], uses[4], uses[5], uses[6])
        t.score = nil
      end
    end
  end
  local n = nexts[lang]
  if n then n.stale, n.restart = true, true end
end

function Tally.reset()
  tallies, nexts = {}, {}
  for lang in pairs(waiting) do ensure(lang) end
end
