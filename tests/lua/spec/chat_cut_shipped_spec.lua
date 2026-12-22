-- How chat cuts Japanese into words, held against every shipped line whose words are listed (its reading row). It
-- walks the whole data set, so under coverage it runs without the line hook (tests/lua/whole-data-specs.txt).
local H = require("tests.lua.spec.helpers")
local Loader = require("tests.lua.spec.loader")
local Stub = require("tests.lua.spec.wow_stub")

-- the most stretches, in a hundred, that may hold a wrong cut
local ALLOWED = 1

local function load()
  Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
  local ns = H.loadChunks({ "Core/Const.lua", "Core/Compat.lua", "Core/Data.lua", "Core/Lookup.lua",
    "Core/Glosses.lua", "Core/Readings.lua", "Core/ChatWords.lua" })
  for _, f in ipairs(Loader.tocFiles(H.ADDON_DIR .. "/WoWForeverJapanese.toc")) do
    if f:find("^Data/%u%l+/") or f:find("^Data/UI/") or f == "Data/Meta.lua" then
      if not f:find("^Data/Names/") then H.loadChunk(f, nil, ns) end
    end
  end
  for _, f in ipairs(Loader.tocFiles(H.WORDS_DIR .. "/" .. H.WORDS_ADDON .. ".toc")) do
    -- the meanings too: a word's dictionary form says whether it takes a verb's endings
    if f:find("^Data/Reading/") or f:find("^Data/Chat/") or f:find("^Data/Gloss/") then
      H.loadChunk(f, H.WORDS_ADDON, ns)
    end
  end
  ns.ChatWords.load(nil)
  return ns
end

-- the Japanese a reading row was written for, and the kind its words are asked for by; nil for a line kept in parts
local function lineOf(ns, type_, id, field)
  if type_ == "ui" then
    local row = ns.Data.ui[id]
    return row and row[1], "ui"
  end
  local whole = type_ == "gossip" or type_ == "book"
  local kind = whole and type_ or (type_ .. "." .. field)
  local row
  if type_ == "book" then
    row = ns.Lookup.keyed("book", id)
  else
    row = ns.Lookup.get(kind, whole and id or tonumber(id))
  end
  return row and row.ja, kind
end

describe("chat lines cut with the shipped word lists", function()
  local ns, W
  setup(function()
    ns = load()
    W = ns.ChatWords
  end)

  local function cut(text)
    local out = {}
    for _, w in ipairs(W.japaneseIn(text, 1, #text)) do out[#out + 1] = w.word end
    return out
  end

  it("finds あなた after は, and ささやき after の and への", function()
    assert.same({ "あなた", "感謝した" }, cut("はあなたに感謝した。"))
    for _, line in ipairs({ "のささやき", "へのささやき" }) do
      local words = cut(line)
      assert.equals("ささやき", words[#words], line)
      for _, w in ipairs(words) do assert.is_false(w == "のさ" or w == "さや", line .. ": " .. w) end
    end
  end)

  it("keeps what players type whole: a verb with its endings, のに and ので", function()
    for line, word in pairs({
      ["一緒に狩りましょう"] = "狩りましょう", ["ダンジョンで遊びませんか"] = "遊びませんか",
      ["頑張りましょう"] = "頑張りましょう", ["戦いましょう"] = "戦いましょう", ["動きました"] = "動きました",
      ["助けました"] = "助けました", ["帰りました"] = "帰りました", ["集まりましたか"] = "集まりましたか",
      ["手伝いましょうか"] = "手伝いましょうか", ["行きませんから"] = "行きません",
      ["手伝ってくださいませんか"] = "手伝ってくださいませんか", ["くださいませんか"] = "くださいませんか",
      ["だれかいませんか"] = "いませんか", ["勝てるのに"] = "のに", ["寒いので帰ります"] = "ので",
      ["これ使いたくない"] = "使いたくない", ["まだ倒したくない"] = "倒したくない", ["戦いたくない"] = "戦いたくない",
      ["答えてください"] = "答えてください", ["ギルドに誘ってください"] = "誘ってください", ["まだ始めないで"] = "始めない",
      ["歌いますか"] = "歌いますか",
      ["彼のところへ戻って"] = "ところ", ["今すぐください"] = "今すぐ", ["何かない"] = "ない", ["必ずたおす"] = "必ず", ["遊びたかった"] = "遊びたかった",
      ["今から行きます"] = "今から", ["私たちはあなたを待っています"] = "私たち",
    }) do
      local found = false
      for _, w in ipairs(cut(line)) do found = found or w == word end
      assert.is_true(found, line .. " gave " .. table.concat(cut(line), " | "))
    end
  end)

  it("finds every word of the hand-written chat list when it stands alone", function()
    for word in pairs(ns.Data.chatword) do
      if word:find("^[\224-\239]") then assert.same({ word }, cut(word)) end
    end
  end)

  it("cuts across a listed word's edge in no more than one stretch of Japanese in a hundred", function()
    local stretches, wrong, sample = 0, 0, {}
    for key, fields in pairs(ns.Data.reading) do
      local type_, id = key:match("^(%a+):(.+)$")
      for field in pairs(fields) do
        local text, kind = lineOf(ns, type_, id, field)
        text = text or "" -- a line kept in parts: nothing to cut here
        local words = ns.Readings.words(kind, id)
        local listed = words and ns.Readings.locate(words, text) or {}
        local at = 1
        while true do
          local first, last = text:find("[\128-\255]+", at)
          if not first then break end
          at = last + 1
          stretches = stretches + 1
          local crossed = false
          for _, w in ipairs(W.japaneseIn(text, first, last)) do
            for _, l in ipairs(listed) do
              if l.first > w.last then break end
              -- they share characters, and neither holds the other
              if l.last >= w.first and ((l.first < w.first and l.last < w.last)
                or (l.first > w.first and l.last > w.last)) then crossed = w.word end
            end
          end
          if crossed then
            wrong = wrong + 1
            if #sample < 5 then sample[#sample + 1] = crossed .. " in " .. text:sub(first, last) end
          end
        end
      end
    end
    assert.is_true(stretches > 100000, "only " .. stretches .. " stretches read")
    assert.is_true(wrong * 100 <= stretches * ALLOWED,
      ("%d of %d stretches cut wrong: %s"):format(wrong, stretches, table.concat(sample, " / ")))
  end)
end)
