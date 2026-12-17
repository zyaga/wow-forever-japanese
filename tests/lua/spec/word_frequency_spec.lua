-- Core/WordFrequency: the order of the game's words and what each row says. Pure: loaded with no WoW globals.
local H = require("tests.lua.spec.helpers")

local function load()
  local WFJ = {}
  H.loadPure("Core/Data.lua", "WoWForeverJapanese", WFJ)
  H.loadPure("Core/WordFrequency.lua", "WoWForeverJapanese", WFJ)
  WFJ.Data.add("freqJa", { ["倒す\tたおす"] = "5,1,0,0,0,0", ["敵\tてき"] = "3,0,0,0,0,9", ["開く\tあく"] = "1,0,0,0,0,0",
    ["開く\tひらく"] = "1,0,0,0,0,0", ["悪\tあく"] = "0,2,0,0,0,0", ["だろう\tだろう"] = "4,0,0,0,0,0" })
  WFJ.Data.add("freqEn", { enemy = "7,0,0,0,0,0", defeat = "2,0,0,0,0,0", hello = "0,0,0,0,0,0" })
  WFJ.Data.add("grammar", { ["だろう\tだろう"] = "1" })
  return WFJ.WordFrequency
end

describe("Core/WordFrequency", function()
  it("ranks the words most used first, equal totals by key", function()
    local F = load()
    assert.are.equal(6, F.count("ja"))
    assert.are.equal("敵\tてき", F.at("ja", 1))
    assert.are.equal(2, F.rank("ja", "倒す\tたおす"))
    assert.are.equal(3, F.rank("ja", "だろう\tだろう"))
    assert.are.equal("悪\tあく", F.at("ja", 4))
    assert.are.equal(5, F.rank("ja", "開く\tあく")) -- before 開く ひらく: the same total, the smaller key
    assert.is_nil(F.rank("ja", "無い\tない"))
    assert.are.equal("enemy", F.at("en", 1))
    assert.are.equal(3, F.rank("en", "hello"))
  end)

  it("gives a word's uses per kind of text", function()
    local F = load()
    assert.are.same({ 3, 0, 0, 0, 0, 9 }, F.uses("ja", "敵\tてき"))
    assert.are.equal(6, #F.KINDS)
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

  -- the built list's own tables, counted through the module's upvalue: a table per word is what made a 2 MB list
  -- take 30 MB in game
  local function tablesIn(F)
    local roots = {}
    local function collect(fn, depth)
      for i = 1, 30 do
        local name, value = debug.getupvalue(fn, i)
        if name == nil then break end
        if (name == "lists" or name == "indexes") and type(value) == "table" then roots[#roots + 1] = value end
        if type(value) == "function" and depth < 2 then collect(value, depth + 1) end
      end
    end
    collect(F.count, 0)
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
    F.count("ja")
    local few = tablesIn(F)
    local WFJ = {}
    H.loadPure("Core/Data.lua", "WoWForeverJapanese", WFJ)
    H.loadPure("Core/WordFrequency.lua", "WoWForeverJapanese", WFJ)
    local rows = {}
    for i = 1, 6000 do rows["語" .. i .. "\tご"] = i .. ",1,0,0,0,0" end
    WFJ.Data.add("freqJa", rows)
    WFJ.WordFrequency.count("ja")
    assert.are.equal(few, tablesIn(WFJ.WordFrequency))
  end)

  it("builds the dictionary-form and reading indexes only when they are asked for", function()
    local F = load()
    F.count("ja")
    local before = tablesIn(F)
    F.forms("開く")
    assert.is_true(tablesIn(F) > before)
  end)

  it("gives the uses of the word at a rank without making a table", function()
    local F = load()
    assert.are.equal(9, F.usesAt("ja", 1, 6)) -- 敵 てき: 9 in spells
    assert.are.equal(3, F.usesAt("ja", 1, 1))
    assert.are.equal(0, F.usesAt("ja", 6, 2))
    assert.is_nil(F.usesAt("ja", 99, 1))
  end)

  it("works the list out again after a reset, from the rows loaded since", function()
    local WFJ = {}
    H.loadPure("Core/Data.lua", "WoWForeverJapanese", WFJ)
    H.loadPure("Core/WordFrequency.lua", "WoWForeverJapanese", WFJ)
    local F = WFJ.WordFrequency
    assert.are.equal(0, F.count("ja")) -- read before the word data was loaded
    WFJ.Data.add("freqJa", { ["敵\tてき"] = "3,0,0,0,0,9" })
    assert.are.equal(0, F.count("ja")) -- kept until reset
    F.reset()
    assert.are.equal(1, F.count("ja"))
    assert.are.equal("敵\tてき", F.forms("敵")[1])
  end)
end)

