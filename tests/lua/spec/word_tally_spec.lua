-- Core/WordTally: the counts, the score and the words to learn next, worked out in slices and kept right by each
-- change. Pure: loaded with no WoW globals.
local H = require("tests.lua.spec.helpers")

local FILES = { "Core/Data.lua", "Core/Glosses.lua", "Core/State.lua", "Core/Slices.lua", "Core/WordFrequency.lua",
  "Core/WordStatus.lua", "Core/WordTally.lua", "Core/WordScore.lua", "Core/WordImport.lua" }

-- → the modules over `rows` (counts alone; ranked here), with a timer the spec runs by hand when `sliced`
local function world(rows, sliced, saved)
  local WFJ = {}
  for _, file in ipairs(FILES) do H.loadPure(file, "WoWForeverJapanese", WFJ) end
  WFJ.Data.add("freqJa", rows or { ["倒す\tたおす"] = "9,1,0,0,0,0", ["敵\tてき"] = "8,0,0,0,0,2",
    ["だろう\tだろう"] = "7,0,0,0,0,0", ["増加\tぞうか"] = "0,0,0,0,0,6", ["増加する\tぞうかする"] = "0,0,0,0,0,5",
    ["谷\tたに"] = "4,0,0,0,0,0" })
  WFJ.Data.add("freqEn", { enemy = "7,0,0,0,0,0", you = "5,0,0,0,0,0" })
  WFJ.Data.add("grammar", { ["だろう\tだろう"] = "1" })
  H.rankFreq(WFJ)
  local w = { WFJ = WFJ, timers = {}, fired = {}, slices = 0 }
  if sliced then
    -- no clock: a slice ends at its second ask, so the walk stops every two CHECK_EVERY rows
    WFJ.Slices.setDeps({ after = function(_, fn) w.timers[#w.timers + 1] = fn end })
  else
    WFJ.Slices.setDeps({})
  end
  WFJ.State.on("wordTally", function(lang) w.fired[#w.fired + 1] = lang end)
  function w.frame()
    local due = w.timers
    w.timers = {}
    for _, fn in ipairs(due) do fn() end
    w.slices = w.slices + #due
    return #due
  end
  function w.finish()
    for _ = 1, 10000 do if w.frame() == 0 then return end end
    error("the work never ended")
  end
  WFJ.WordStatus.load(saved)
  return w, WFJ.WordTally, WFJ.WordStatus, WFJ.WordScore
end

-- what the counts and the score were before they were kept by change: one walk of every word
local function reference(WFJ, lang)
  local F, Status = WFJ.WordFrequency, WFJ.WordStatus
  local c = { known = 0, learning = 0, ignored = 0, unknown = 0 }
  local score = { known = 0, counted = 0, kinds = {} }
  for _, kind in ipairs(F.KINDS) do score.kinds[kind] = { known = 0, counted = 0 } end
  for key in pairs(WFJ.Data[lang == "ja" and "freqJa" or "freqEn"]) do
    local status = Status.get(lang, key)
    c[status] = c[status] + 1
    if status ~= "ignored" then
      for at, kind in ipairs(F.KINDS) do
        local n, k = F.uses(lang, key)[at], score.kinds[kind]
        k.counted, score.counted = k.counted + n, score.counted + n
        if status == "known" then k.known, score.known = k.known + n, score.known + n end
      end
    end
  end
  return { c.known, c.learning, c.ignored }, score
end

local function learnNextReference(WFJ, lang)
  local F, Status = WFJ.WordFrequency, WFJ.WordStatus
  local keys = {}
  for key in pairs(WFJ.Data[lang == "ja" and "freqJa" or "freqEn"]) do keys[#keys + 1] = key end
  table.sort(keys, function(a, b) return F.rank(lang, a) < F.rank(lang, b) end)
  local set, found = {}, 0
  for _, key in ipairs(keys) do
    if found >= Status.LEARN_NEXT then break end
    if Status.get(lang, key) == "unknown" then
      set[key] = true
      found = found + 1
    end
  end
  return set
end

local function manyRows(n)
  local rows = {}
  for i = 1, n do rows["語" .. i .. "\tご"] = (i % 7) .. "," .. (i % 3) .. ",0," .. (i % 2) .. ",0," .. (i % 5) end
  -- する verbs of some of the nouns, and nothing else special
  for i = 1, n, 10 do rows["語" .. i .. "する\tごする"] = "1,0,0,0,0,2" end
  return rows
end

describe("Core/WordTally", function()
  it("counts the words and scores the game's text as one walk of every word did", function()
    local w, Tally, Status, Score = world()
    Status.set("ja", "敵\tてき", "known")
    Status.set("ja", "増加\tぞうか", "known") -- 増加する follows it
    Status.set("ja", "谷\tたに", "learning")
    local counts, score = reference(w.WFJ, "ja")
    assert.are.same({ 3, 1, 1 }, counts)
    assert.are.same(counts, { Tally.counts("ja") })
    assert.are.same(counts, { Status.counts("ja") })
    assert.are.same(score, Tally.score("ja"))
    assert.are.equal(Tally.score("ja"), Score.game("ja"))
    assert.are.equal(8 + 2 + 6 + 5, score.known)
    assert.are.same({ 0, 0, 0 }, { Tally.counts("en") })
  end)

  it("says nothing until the count is done when the work is sliced, then fires wordTally once", function()
    local w, Tally, Status, Score = world(manyRows(300), true)
    assert.is_nil(Tally.counts("ja"))
    assert.is_nil(Score.game("ja"))
    assert.is_nil(Status.counts("ja"))
    assert.are.equal(1, #w.timers) -- asked three times, queued once
    w.frame()
    assert.is_nil(Tally.counts("ja")) -- 330 rows are more than one slice
    w.finish()
    assert.is_true(w.slices >= 3) -- with no clock a slice ends at its second ask
    assert.are.same({ "ja" }, w.fired)
    local counts, score = reference(w.WFJ, "ja")
    assert.are.same(counts, { Tally.counts("ja") })
    assert.are.same(score, Tally.score("ja"))
    assert.are.equal(0, #w.timers) -- reading the counts again queues nothing
  end)

  it("calls back when the counts are there: at once when they already are", function()
    local w, Tally = world(manyRows(300), true)
    local calls = 0
    Tally.whenDone("ja", function() calls = calls + 1 end)
    assert.are.equal(0, calls)
    w.finish()
    assert.are.equal(1, calls)
    Tally.whenDone("ja", function() calls = calls + 1 end)
    assert.are.equal(2, calls)
  end)

  it("keeps the counts and the score right through every kind of change, without counting again", function()
    local w, Tally, Status = world(manyRows(400), true)
    Tally.counts("ja")
    w.finish()
    local walks = 0
    local walk = w.WFJ.WordFrequency.walk
    w.WFJ.WordFrequency.walk = function(...)
      walks = walks + 1
      return walk(...)
    end
    local seed = 20261228
    local function random(n)
      seed = (seed * 1103515245 + 12345) % 2147483648
      return seed % n + 1
    end
    local statuses = { "known", "learning", "ignored", "unknown" }
    for round = 1, 600 do
      local i = random(400)
      local key = "語" .. i .. "\tご"
      local pick = random(8)
      if pick <= 4 then
        Status.set("ja", key, statuses[pick])
      elseif pick == 5 then
        Status.step("ja", key)
      elseif pick == 6 then
        Status.ignore("ja", key)
      elseif pick == 7 then
        Status.set("ja", "語" .. i .. "する\tごする", statuses[random(4)]) -- a verb's own status, in the list or not
      else
        Status.sync({ { key = "e" .. i, word = "語" .. i, reading = "ご" } },
          function() return random(2) == 1 and { s = 30 } or nil end)
      end
      if round % 50 == 0 then
        local counts, score = reference(w.WFJ, "ja")
        assert.are.same(counts, { Tally.counts("ja") })
        assert.are.same(score, Tally.score("ja"))
      end
    end
    -- an import moves many words at once
    local job = w.WFJ.WordImport.job("ja", "語1 語2 語3 語4 語5 語6 語7 語8 語9", "ignored")
    while job.step(function() return false end) do end
    local afterImport, importScore = reference(w.WFJ, "ja")
    assert.are.same(afterImport, { Tally.counts("ja") })
    assert.are.same(importScore, Tally.score("ja"))
    Status.set("ja", "だろう\tだろう", "unknown") -- a grammar word taken out of ignored
    Status.set("ja", "ない語\tないご", "known") -- a word the game's list does not hold is in no sum
    local counts, score = reference(w.WFJ, "ja")
    assert.are.same(counts, { Tally.counts("ja") })
    assert.are.same(score, Tally.score("ja"))
    assert.are.equal(0, walks)
  end)

  it("begins the count again when a status changes while it is under way", function()
    local w, Tally, Status = world(manyRows(300), true)
    Tally.counts("ja")
    w.frame()
    Status.set("ja", "語5\tご", "known")
    Status.set("ja", "語250\tご", "ignored")
    w.finish()
    local counts, score = reference(w.WFJ, "ja")
    assert.are.same(counts, { Tally.counts("ja") })
    assert.are.same(score, Tally.score("ja"))
  end)

  it("counts again after a load and after the word data arrives late", function()
    local w, Tally, Status = world(nil, true)
    Tally.counts("ja")
    w.finish()
    assert.are.same({ 0, 0, 1 }, { Tally.counts("ja") })
    Status.load({ schema = 1, ja = { ["敵\tてき"] = "k" }, en = {} })
    assert.is_nil(Tally.counts("ja"))
    w.finish()
    assert.are.same({ 1, 0, 1 }, { Tally.counts("ja") })
    -- more rows, then the reset Main runs when the word data loads
    w.WFJ.Data.add("freqJa", { ["新語\tしんご"] = "1,0,0,0,0,0,7" })
    w.WFJ.WordFrequency.reset()
    Status.set("ja", "新語\tしんご", "learning")
    assert.is_nil(Tally.counts("ja"))
    w.finish()
    assert.are.same({ 1, 1, 1 }, { Tally.counts("ja") })
  end)

  it("finds the words to learn next in slices, and fires wordTally when the set is there", function()
    local w, Tally, Status = world(manyRows(300), true)
    Status.LEARN_NEXT = 40
    assert.is_false(Tally.learnNext("ja", "語6\tご")) -- not worked out yet: nothing is one, and the work is queued
    w.finish()
    assert.are.same({ "ja" }, w.fired)
    local set = learnNextReference(w.WFJ, "ja")
    for key in pairs(w.WFJ.Data.freqJa) do
      assert.are.equal(set[key] == true, Tally.learnNext("ja", key), key)
    end
    assert.are.equal(0, #w.timers) -- asking again queues nothing
  end)

  it("lets a word that stopped being unknown out at once, and the next one in after a slice", function()
    local w, Tally, Status = world(nil, true)
    Status.LEARN_NEXT = 2
    Tally.learnNext("ja", "倒す\tたおす")
    w.finish()
    assert.is_true(Tally.learnNext("ja", "倒す\tたおす"))
    assert.is_true(Tally.learnNext("ja", "敵\tてき"))
    assert.is_false(Tally.learnNext("ja", "増加\tぞうか"))
    w.fired = {}
    Status.set("ja", "倒す\tたおす", "learning")
    assert.is_false(Tally.learnNext("ja", "倒す\tたおす"))
    assert.is_false(Tally.learnNext("ja", "増加\tぞうか")) -- the set is being found again
    w.finish()
    assert.is_true(Tally.learnNext("ja", "増加\tぞうか"))
    assert.are.same({ "ja" }, w.fired) -- the set changed
    -- a change that leaves the set as it was fires nothing
    w.fired = {}
    Status.set("ja", "谷\tたに", "known")
    Tally.learnNext("ja", "敵\tてき")
    w.finish()
    assert.are.same({}, w.fired)
  end)

  it("works everything out where it is asked for, and fires nothing, when there is no timer", function()
    local w, Tally, Status = world()
    Status.LEARN_NEXT = 2
    assert.are.same({ 0, 0, 1 }, { Tally.counts("ja") })
    assert.is_true(Tally.learnNext("ja", "倒す\tたおす"))
    Status.set("ja", "倒す\tたおす", "known")
    assert.is_true(Tally.learnNext("ja", "増加\tぞうか"))
    assert.are.same({ 1, 0, 1 }, { Tally.counts("ja") })
    assert.are.same({}, w.fired)
  end)
end)
