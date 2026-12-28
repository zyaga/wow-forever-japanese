-- Core/WordFrequency: what each row says, the walk over all of them and what it leaves. Pure: loaded with no WoW
-- globals.
local H = require("tests.lua.spec.helpers")

local function never() return false end

local function load()
  local WFJ = {}
  H.loadPure("Core/Data.lua", "WoWForeverJapanese", WFJ)
  H.loadPure("Core/WordFrequency.lua", "WoWForeverJapanese", WFJ)
  WFJ.Data.add("freqJa", { ["倒す\tたおす"] = "5,1,0,0,0,0,2", ["敵\tてき"] = "3,0,0,0,0,9,1",
    ["開く\tあく"] = "1,0,0,0,0,0,5", ["開く\tひらく"] = "1,0,0,0,0,0,6", ["悪\tあく"] = "0,2,0,0,0,0,4",
    ["だろう\tだろう"] = "4,0,0,0,0,0,3" })
  WFJ.Data.add("freqEn", { enemy = "7,0,0,0,0,0,1", defeat = "2,0,0,0,0,0,2", hello = "0,0,0,0,0,0,3" })
  WFJ.Data.add("grammar", { ["だろう\tだろう"] = "1" })
  return WFJ.WordFrequency, WFJ
end

-- a walk run to its end in one go
local function walkAll(F, lang, fn)
  local cursor
  repeat cursor = F.walk(lang, cursor, never, fn or function() end) until cursor == nil
end

describe("Core/WordFrequency", function()
  it("reads a word's rank, its uses and the count from the rows", function()
    local F = load()
    assert.are.equal(6, F.count("ja"))
    assert.are.equal(2, F.rank("ja", "倒す\tたおす"))
    assert.are.equal(3, F.rank("ja", "だろう\tだろう"))
    assert.are.equal(5, F.rank("ja", "開く\tあく"))
    assert.is_nil(F.rank("ja", "無い\tない"))
    assert.are.equal(3, F.rank("en", "hello"))
    assert.are.same({ 3, 0, 0, 0, 0, 9 }, F.uses("ja", "敵\tてき"))
    assert.is_nil(F.uses("ja", "無い\tない"))
    assert.are.equal(6, #F.KINDS)
  end)

  it("sorts nothing and walks nothing to answer for one word", function()
    local F = load()
    local sort = table.sort
    table.sort = function() error("a sort") end -- luacheck: ignore
    local ok, err = pcall(function()
      F.count("ja")
      F.rank("ja", "倒す\tたおす")
      F.uses("ja", "敵\tてき")
      F.grammar("だろう\tだろう")
      F.at("ja", 1)
    end)
    table.sort = sort -- luacheck: ignore
    assert.is_true(ok, err)
    assert.is_false(F.ordered("ja")) -- nothing above walked the list to its end
  end)

  it("gives no rank for a row that carries none, and never its last count", function()
    local WFJ = {}
    H.loadPure("Core/Data.lua", "WoWForeverJapanese", WFJ)
    H.loadPure("Core/WordFrequency.lua", "WoWForeverJapanese", WFJ)
    WFJ.Data.add("freqJa", { ["敵\tてき"] = "3,0,0,0,0,9" }) -- a word data folder older than the addon
    local F = WFJ.WordFrequency
    assert.is_nil(F.rank("ja", "敵\tてき"))
    assert.is_true(F.has("ja", "敵\tてき")) -- the list has the word all the same
    assert.is_false(F.has("ja", "谷\tたに"))
    assert.are.same({ 3, 0, 0, 0, 0, 9 }, F.uses("ja", "敵\tてき"))
    local seen
    walkAll(F, "ja", function(key, rank, q, _, _, _, _, s) seen = { key, rank, q, s } end)
    assert.are.same({ "敵\tてき", nil, 3, 9 }, seen)
    assert.is_nil(F.at("ja", 9))
  end)

  it("hands every row to a walk once, with its rank and its uses, and then knows the order", function()
    local F = load()
    assert.is_nil(F.at("ja", 1)) -- before a walk has reached the end
    local got = {}
    walkAll(F, "ja", function(key, rank, q, g, b, u, i, s) got[key] = { rank, q, g, b, u, i, s } end)
    assert.are.same({ 1, 3, 0, 0, 0, 0, 9 }, got["敵\tてき"])
    assert.are.same({ 4, 0, 2, 0, 0, 0, 0 }, got["悪\tあく"])
    local n = 0
    for _ in pairs(got) do n = n + 1 end
    assert.are.equal(6, n)
    assert.is_true(F.ordered("ja"))
    assert.are.equal("敵\tてき", F.at("ja", 1))
    assert.are.equal("悪\tあく", F.at("ja", 4))
    assert.are.equal("開く\tひらく", F.at("ja", 6))
    assert.is_nil(F.at("ja", 7))
    assert.is_false(F.ordered("en")) -- each language by itself
  end)

  it("stops a walk when the slice's time is up and goes on from the cursor it gave", function()
    local WFJ = {}
    H.loadPure("Core/Data.lua", "WoWForeverJapanese", WFJ)
    H.loadPure("Core/WordFrequency.lua", "WoWForeverJapanese", WFJ)
    local rows = {}
    for i = 1, 200 do rows["語" .. i .. "\tご"] = "1,0,0,0,0,0," .. i end
    WFJ.Data.add("freqJa", rows)
    local F = WFJ.WordFrequency
    assert.are.equal(16, F.CHECK_EVERY)
    local seen, slices, cursor = {}, 0, nil
    repeat
      slices = slices + 1
      cursor = F.walk("ja", cursor, function() return true end, function(key)
        assert.is_nil(seen[key]) -- no row twice
        seen[key] = true
      end)
      if cursor ~= nil then assert.is_false(F.ordered("ja")) end
    until cursor == nil
    assert.are.equal(13, slices) -- twelve times CHECK_EVERY rows, then the last 8
    local n = 0
    for _ in pairs(seen) do n = n + 1 end
    assert.are.equal(200, n)
    assert.are.equal("語200\tご", F.at("ja", 200))
  end)

  it("knows the grammar words, a dictionary form's readings and the words read one way", function()
    local F = load()
    assert.is_true(F.grammar("だろう\tだろう"))
    assert.is_false(F.grammar("敵\tてき"))
    local forms = F.forms("開く")
    table.sort(forms)
    assert.are.same({ "開く\tあく", "開く\tひらく" }, forms)
    local read = F.read("あく")
    table.sort(read)
    assert.are.same({ "悪\tあく", "開く\tあく" }, read)
    assert.is_nil(F.read("ない"))
  end)

  it("works the indexes out a slice at a time", function()
    local WFJ = {}
    H.loadPure("Core/Data.lua", "WoWForeverJapanese", WFJ)
    H.loadPure("Core/WordFrequency.lua", "WoWForeverJapanese", WFJ)
    local rows = {}
    for i = 1, 150 do rows["語" .. i .. "\tご" .. i] = "1,0,0,0,0,0," .. i end
    WFJ.Data.add("freqJa", rows)
    local F = WFJ.WordFrequency
    local slices = 0
    while F.index(function() return true end) do slices = slices + 1 end
    assert.are.equal(9, slices) -- nine times CHECK_EVERY rows, then the last 6 with nothing left
    assert.is_false(F.index(function() error("asked for time with no work left") end))
    assert.are.same({ "語150\tご150" }, F.forms("語150"))
    assert.are.same({ "語1\tご1" }, F.read("ご1"))
  end)

  -- the module's own tables, counted through its upvalues: a table per word is what made a 2 MB list take 30 MB
  -- in game
  local function tablesIn(F)
    local roots = {}
    local function collect(fn, depth)
      for i = 1, 30 do
        local name, value = debug.getupvalue(fn, i)
        if name == nil then break end
        if (name == "orders" or name == "indexes") and type(value) == "table" then roots[#roots + 1] = value end
        if type(value) == "function" and depth < 2 then collect(value, depth + 1) end
      end
    end
    collect(F.walk, 0)
    collect(F.at, 0)
    collect(F.forms, 0)
    assert.is_true(#roots > 0)
    local seen, count = {}, 0
    local function walk(t)
      if seen[t] then return end
      seen[t], count = true, count + 1
      for _, v in pairs(t) do if type(v) == "table" then walk(v) end end
    end
    for _, t in ipairs(roots) do walk(t) end
    return count
  end

  it("holds no table per word: the same few tables for six words or six thousand", function()
    local F = load()
    walkAll(F, "ja")
    local few = tablesIn(F)
    local WFJ = {}
    H.loadPure("Core/Data.lua", "WoWForeverJapanese", WFJ)
    H.loadPure("Core/WordFrequency.lua", "WoWForeverJapanese", WFJ)
    local rows = {}
    for i = 1, 6000 do rows["語" .. i .. "\tご"] = "1,1,0,0,0,0," .. i end
    WFJ.Data.add("freqJa", rows)
    walkAll(WFJ.WordFrequency, "ja")
    assert.are.equal(few, tablesIn(WFJ.WordFrequency))
  end)

  it("builds the dictionary-form and reading indexes only when they are asked for", function()
    local F = load()
    walkAll(F, "ja")
    local before = tablesIn(F)
    F.forms("開く")
    assert.is_true(tablesIn(F) > before)
  end)

  it("forgets the order and the indexes at a reset, and says the rows are new", function()
    local WFJ = {}
    H.loadPure("Core/Data.lua", "WoWForeverJapanese", WFJ)
    H.loadPure("Core/WordFrequency.lua", "WoWForeverJapanese", WFJ)
    local F = WFJ.WordFrequency
    assert.are.equal(0, F.count("ja")) -- read before the word data was loaded
    walkAll(F, "ja")
    assert.is_nil(F.forms("敵"))
    local was = F.generation()
    WFJ.Data.add("freqJa", { ["敵\tてき"] = "3,0,0,0,0,9,1" })
    assert.are.equal(1, F.count("ja")) -- the count is the rows'
    assert.is_nil(F.at("ja", 1)) -- the order was worked out over no rows
    F.reset()
    assert.is_true(F.generation() > was)
    assert.is_false(F.ordered("ja"))
    walkAll(F, "ja")
    assert.are.equal("敵\tてき", F.at("ja", 1))
    assert.are.equal("敵\tてき", F.forms("敵")[1])
  end)
end)
