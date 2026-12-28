-- The counts and the score of the shipped word list, worked out in slices: no slice may run long, and reading one
-- word's place must build nothing. It walks the whole word data, so under coverage it runs without the line hook
-- (tests/lua/whole-data-specs.txt).
local H = require("tests.lua.spec.helpers")
local Loader = require("tests.lua.spec.loader")

-- a slice asks the clock every few rows, so it ends a little after its time: the most one may take, in ms
local SLICE_MS = 4
-- reading one word's place, in ms: a lookup and a match, never a build of the list
local RANK_MS = 0.1

local function clock() return os.clock() * 1000 end

local function load()
  local WFJ = {}
  for _, file in ipairs({ "Core/Data.lua", "Core/Glosses.lua", "Core/Readings.lua", "Core/Slices.lua",
    "Core/WordFrequency.lua", "Core/WordStatus.lua", "Core/WordTally.lua", "Core/WordScore.lua" }) do
    H.loadPure(file, "WoWForeverJapanese", WFJ)
  end
  WFJ.Placeholders = { CLASS = {}, RACE = {} }
  for _, f in ipairs(Loader.tocFiles(H.WORDS_DIR .. "/" .. H.WORDS_ADDON .. ".toc")) do
    if f:find("^Data/Freq/") or f:find("^Data/Gloss/") then H.loadChunk(f, H.WORDS_ADDON, WFJ) end
  end
  WFJ.WordFrequency.reset()
  return WFJ
end

describe("the shipped word list, counted in slices", function()
  for _, lang in ipairs({ "ja", "en" }) do
    it("counts every " .. lang .. " word with no slice over " .. SLICE_MS .. " ms", function()
      local WFJ = load()
      local timers, longest, slices = {}, 0, 0
      WFJ.Slices.setDeps({ clock = clock, after = function(_, fn) timers[#timers + 1] = fn end })
      WFJ.WordStatus.load(nil)
      local total = WFJ.WordFrequency.count(lang)
      assert.is_true(total > 10000)
      -- a word's place is read before anything walked the list
      local key = next(WFJ.Data[lang == "ja" and "freqJa" or "freqEn"])
      local started = clock()
      local rank = WFJ.WordFrequency.rank(lang, key)
      assert.is_true(clock() - started < RANK_MS)
      assert.is_true(rank >= 1 and rank <= total)
      assert.is_nil(WFJ.WordStatus.counts(lang)) -- asked for: the count starts, in slices
      assert.is_nil(WFJ.WordScore.game(lang))
      while #timers > 0 do
        local due = timers
        timers = {}
        for _, fn in ipairs(due) do
          local t0 = clock()
          fn()
          longest = math.max(longest, clock() - t0)
          slices = slices + 1
        end
        assert.is_true(slices < 100000)
      end
      assert.is_true(slices > 1)
      assert.is_true(longest < SLICE_MS, ("the longest slice took %.2f ms"):format(longest))
      -- nothing saved: no word is known or being learned, and only the grammar words are ignored
      local known, learning, ignored = WFJ.WordStatus.counts(lang)
      assert.are.same({ 0, 0 }, { known, learning })
      assert.is_true(ignored < 1000)
      local score = WFJ.WordScore.game(lang)
      assert.are.equal(0, score.known)
      assert.is_true(score.counted > 0)
    end)
  end
end)
