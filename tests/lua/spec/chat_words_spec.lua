-- Core/ChatWords: where a word sits in a chat line and the card it takes. Pure: loaded with no WoW globals.
local H = require("tests.lua.spec.helpers")

local GUILD = "|Hchannel:GUILD|h[ギルド]|h |Hplayer:Taro:12:GUILD|h[Taro]|h: 今日はダンジョンに行きませんか"
local SAY = "|Hplayer:Bob:3:SAY|h[Bob]|h says: LFM deadmines need healer"

local function load()
  local WFJ = {}
  H.loadPure("Core/Data.lua", "WoWForeverJapanese", WFJ)
  H.loadPure("Core/Glosses.lua", "WoWForeverJapanese", WFJ)
  H.loadPure("Core/Readings.lua", "WoWForeverJapanese", WFJ)
  H.loadPure("Core/ChatWords.lua", "WoWForeverJapanese", WFJ)
  WFJ.Data.add("gloss", { [1] = "今日\tきょう\ttoday", [2] = "ダンジョン\tダンジョン\tdungeon",
    [3] = "行く\tいく\tto go", [4] = "必要\tひつよう\tneed" })
  WFJ.Data.add("chatja", { ["今日"] = "きょう=1", ["ダンジョン"] = "ダンジョン=2", ["行き"] = "いき=3",
    ["せん"] = "せん=1" })
  WFJ.Data.add("chaten", { need = "必要=ひつよう=4" })
  WFJ.Data.add("chatword", { ["よろ"] = "よろ\tshort for よろしく" })
  WFJ.Data.add("chatwordEn", { lfm = "メンバー募集中", healer = "ヒーラー（回復役）" })
  WFJ.Data.add("pron", { need = "niːd" })
  WFJ.ChatWords.load(nil)
  return WFJ
end

-- every distinct word the line gives, by walking each byte: { word = span }
local function wordsOf(find, text)
  local out = {}
  for i = 1, #text do
    local w = find(text, i)
    if w then
      assert.is_true(i >= w.first and i <= w.last)
      out[text:sub(w.first, w.last)] = w
    end
  end
  return out
end

describe("Core/ChatWords", function()
  it("finds a Japanese word at any of its bytes, and none in a link or an escape sequence", function()
    local W = load().ChatWords
    local found = wordsOf(W.japaneseAt, GUILD)
    assert.is_table(found["今日"])
    assert.equals("きょう", found["今日"].reading)
    assert.equals("today", found["今日"].card.meaning)
    assert.is_table(found["ダンジョン"])
    assert.is_nil(found["ギルド"]) -- a link's label
    local labelFirst = GUILD:find("ギルド", 1, true)
    for i = 1, GUILD:find("今日", 1, true) - 1 do
      assert.is_nil(W.japaneseAt(GUILD, i), "byte " .. i .. (i >= labelFirst and " (label)" or ""))
    end
  end)

  it("joins a verb's endings to the word before them, with that word's card", function()
    local W = load().ChatWords
    local first = GUILD:find("行き", 1, true)
    local last = first + #"行きませんか" - 1
    for i = first, last do
      local w = W.japaneseAt(GUILD, i)
      assert.is_table(w, "byte " .. i)
      assert.equals(first, w.first)
      assert.equals(last, w.last)
      assert.equals("行きませんか", w.word)
      assert.equals("行く", w.card.lemma)
    end
  end)

  it("joins no ending to a word that ends in a kanji", function()
    local WFJ = load()
    WFJ.Data.add("chatja", { ["私"] = "わたし=1" })
    local w = WFJ.ChatWords.japaneseAt("私たち", 1)
    assert.equals("私", w.word)
  end)

  -- every word of a line, in order
  local function cut(W, text)
    local out = {}
    for _, w in ipairs(W.japaneseIn(text, 1, #text)) do out[#out + 1] = w.word end
    return out
  end

  -- a small game: a word's last number is how rare it is, and a row with no reading joins words
  local function cutGame()
    local WFJ = load()
    WFJ.Data.add("chatja", { ["はあ"] = "はあ=1=12", ["あなた"] = "あなた=1=5", ["感謝した"] = "かんしゃした=1=11",
      ["のさ"] = "のさ=1=11", ["さや"] = "さや=1=13", ["は"] = "==3", ["に"] = "==3", ["の"] = "==2", ["のは"] = "==6",
      ["へ"] = "==5", ["持って"] = "もって=1=9", ["持っている"] = "もっている=1=8" })
    WFJ.Data.add("chatword", { ["ささやき"] = "ささやき\ta whisper" })
    return WFJ
  end

  it("cuts a particle from the word after it, where the two start another word", function()
    local W = cutGame().ChatWords
    assert.same({ "あなた", "感謝した" }, cut(W, "はあなたに感謝した。"))
    assert.same({ "ささやき" }, cut(W, "のささやき"))
    assert.same({ "ささやき" }, cut(W, "へのささやき"))
    assert.equals("あなた", W.japaneseAt("はあなたに感謝した。", 4).word)
    assert.same({ "はあ" }, cut(W, "はあ。")) -- the word itself still has its card
    -- あぶない is in no list: no part of it is lent to はあ
    assert.same({}, cut(W, "はあぶ"))
  end)

  it("gives a joining word no card, and passes over what is in no list", function()
    local W = cutGame().ChatWords
    assert.same({}, cut(W, "のは"))
    assert.is_nil(W.japaneseAt("のは", 1))
    assert.same({ "あなた" }, cut(W, "ぬぬあなた"))
    assert.same({}, cut(W, "ぬ"))
    assert.same({}, cut(W, ""))
  end)

  it("takes the whole word before a shorter one with endings, and lets no word cross a full stop", function()
    local W = cutGame().ChatWords
    assert.same({ "持っている" }, cut(W, "持っている"))
    assert.same({ "あなた" }, cut(W, "は。あなた"))
  end)

  it("joins a verb's endings to a stem only, and か, よ and ね to any word", function()
    local WFJ = cutGame()
    local W = WFJ.ChatWords
    WFJ.Data.add("gloss", { [5] = "かい\tかい\t(question)" })
    WFJ.Data.add("chatja", { ["かい"] = "かい=5=8", ["いません"] = "いません=3=10" })
    assert.same({ "いませんか" }, cut(W, "だれかいませんか"))
    assert.same({ "かいよ" }, cut(W, "かいよ"))
    assert.same({ "行きました" }, cut(W, "行きました"))
    assert.is_true(W.add("ja", "ばふり", "ばふり", "to buff")) -- an own word may be a stem
    assert.same({ "ばふります" }, cut(W, "ばふります"))
  end)

  it("joins them to a noun with a kanji too, and lets the verb's own row have the word", function()
    local WFJ = cutGame()
    local W = WFJ.ChatWords
    WFJ.Data.add("gloss", { [6] = "狩り\tかり\ta hunt", [7] = "手伝い\tてつだい\thelp", [8] = "手伝う\tてつだう\tto help" })
    WFJ.Data.add("gloss", { [9] = "答え\tこたえ\tan answer" })
    WFJ.Data.add("chatja", { ["答え"] = "こたえ=9=9", ["したくない"] = "したくない=3=9",
      ["倒し"] = "たおし=3=9" })
    WFJ.Data.add("chatja", { ["狩り"] = "かり=6=8", ["手伝い"] = "てつだい=7=8", ["手伝いましょう"] = "てつだいましょう=8=13" })
    assert.same({ "狩りましょう" }, cut(W, "狩りましょう"))
    assert.same({ "狩り" }, cut(W, "狩りた")) -- た starts the next word
    assert.same({ "答えてください" }, cut(W, "答えてください"))
    assert.same({ "倒したくない" }, cut(W, "倒したくない"))
    assert.equals("to help", W.japaneseAt("手伝いましょうか", 1).card.meaning)
  end)

  it("leaves か to から after an ending", function()
    local WFJ = cutGame()
    WFJ.Data.add("chatja", { ["から"] = "から=1=5" })
    assert.same({ "行きません", "から" }, cut(WFJ.ChatWords, "行きませんから"))
    assert.same({ "行きませんか" }, cut(WFJ.ChatWords, "行きませんか"))
  end)

  it("keeps the longer word where its parts cost the same", function()
    local WFJ = cutGame()
    WFJ.Data.add("chatja", { ["のに"] = "のに=1=5" })
    assert.same({ "あなた", "のに" }, cut(WFJ.ChatWords, "あなたのに"))
  end)

  it("cuts an own word out of a line whatever the lists hold", function()
    local W = cutGame().ChatWords
    assert.is_true(W.add("ja", "なたに", "なたに", "mine"))
    assert.same({ "なたに", "感謝した" }, cut(W, "なたに感謝した"))
    assert.is_true(W.add("ja", "のに", "のに", "even though"))
    assert.same({ "あなた", "のに" }, cut(W, "あなたのに")) -- the two commonest particles
  end)

  it("reads the rows of an older word data folder, which say nothing of how common a word is", function()
    local WFJ = load()
    WFJ.Data.add("chatja", { ["あなた"] = "あなた=1", ["はあ"] = "はあ=1", ["森"] = "もり" })
    assert.same({ "あなた", "森" }, cut(WFJ.ChatWords, "はあなた森"))
    assert.equals("today", WFJ.ChatWords.japaneseAt("あなた", 1).card.meaning)
    assert.equals("もり", WFJ.ChatWords.japaneseAt("森", 1).reading)
  end)

  it("keeps a line's cut until the own words change or the word data arrives", function()
    local WFJ = load()
    local W = WFJ.ChatWords
    local line = "今日はぬるぽ"
    local first = W.japaneseIn(line, 1, #line)
    assert.equals(first, W.japaneseIn(line, 1, #line)) -- the very same table: not cut again
    W.add("ja", "ぬるぽ", "ぬるぽ", "a joke")
    assert.same({ "今日", "ぬるぽ" }, cut(W, line))
    W.remove("ぬるぽ")
    assert.same({ "今日" }, cut(W, line))
    WFJ.Data.add("chatja", { ["ぬるぽ"] = "ぬるぽ=1=9" })
    assert.same({ "今日", "ぬるぽ" }, cut(W, line))
  end)

  it("finds an English word with its Japanese and how it is said, and none in a link", function()
    local W = load().ChatWords
    local found = wordsOf(W.englishAt, SAY)
    assert.equals("メンバー募集中", found["LFM"].card.ja)
    assert.equals("必要", found["need"].card.ja)
    assert.equals("ひつよう", found["need"].card.jaReading)
    assert.equals("niːd", found["need"].card.ipa)
    assert.is_true(found["need"].card.english)
    assert.is_table(found["healer"])
    assert.is_nil(found["Bob"])
    assert.is_nil(found["deadmines"])
  end)

  it("gives a contraction its first word's card, and a negative none", function()
    local WFJ = load()
    WFJ.Data.add("chaten", { you = "あなた=あなた=1", can = "できる=できる=3" })
    assert.equals("あなた", WFJ.ChatWords.englishAt("you're late", 2).card.ja)
    assert.is_nil(WFJ.ChatWords.englishAt("can't go", 2))
  end)

  it("gives a plural its singular's card, and never a short word another word's", function()
    local WFJ = load()
    WFJ.Data.add("chaten", { i = "私=わたし=1", ha = "ハッ=ハッ=1", doe = "雌鹿=めじか=1", gold = "ゴールド=ゴールド=2",
      boss = "ボス=ボス=2" })
    local W = WFJ.ChatWords
    assert.is_nil(W.englishAt("is", 1))
    assert.is_nil(W.englishAt("has", 1))
    assert.is_nil(W.englishAt("does", 1))
    assert.equals("ゴールド", W.englishAt("golds", 1).card.ja)
    assert.equals("ボス", W.englishAt("boss", 1).card.ja)
  end)

  it("refuses an own word no chat line could give, and drops a saved entry that is not a word", function()
    local W = load().ChatWords
    assert.is_false(W.add("en", "two words", "二語"))
    assert.is_false(W.add("en", "a=b", "x"))
    assert.is_false(W.add("ja", "abcぬるぽ", "ぬるぽ"))
    assert.is_false(W.add("ja", ("あ"):rep(13), "あ"))
    assert.is_true(W.add("ja", ("あ"):rep(12), "あ"))
    assert.is_true(W.add("en", "don't", "しないで"))
    local saved = W.load({ ja = { ["ぬるぽ"] = 5, ["よろ"] = { reading = "よろ" }, [7] = { reading = "x" } },
      en = { pog = "すごい", gg = { ja = "おつかれ" } } })
    assert.same({ ["よろ"] = { reading = "よろ" } }, saved.ja)
    assert.same({ gg = { ja = "おつかれ" } }, saved.en)
  end)

  it("says when the player's own words change", function()
    local W = load().ChatWords
    local n = 0
    W.onChange = function() n = n + 1 end
    W.add("ja", "ぬるぽ", "ぬるぽ", "a joke")
    W.remove("ぬるぽ")
    W.remove("ぬるぽ") -- no longer there: nothing changed
    assert.equals(2, n)
  end)

  it("takes an own word before the chat list, and the chat list before the generated list", function()
    local WFJ = load()
    local W = WFJ.ChatWords
    WFJ.Data.add("chatja", { ["よろ"] = "よろ=2" })
    assert.equals("short for よろしく", W.japaneseAt("よろ", 1).card.meaning)
    assert.is_true(W.add("ja", "よろ", "よろ", "mine"))
    assert.equals("mine", W.japaneseAt("よろ", 1).card.meaning)
    assert.is_true(W.remove("よろ"))
    assert.equals("short for よろしく", W.japaneseAt("よろ", 1).card.meaning)

    assert.equals("必要", W.englishAt("need", 1).card.ja)
    WFJ.Data.add("chatwordEn", { need = "いる" })
    assert.equals("いる", W.englishAt("need", 1).card.ja)
    assert.is_true(W.add("en", "Need", "ほしい"))
    assert.equals("ほしい", W.englishAt("need", 1).card.ja)
  end)

  it("keeps the saved own words in the table it was given", function()
    local W = load().ChatWords
    local saved = W.load({ ja = { ["ぬるぽ"] = { reading = "ぬるぽ", meaning = "a joke" } } })
    assert.equals("a joke", W.japaneseAt("ぬるぽ", 1).card.meaning)
    W.add("en", "pog", "すごい")
    assert.equals("すごい", saved.en.pog.ja)
  end)

  it("gives the line without its escape sequences, a link keeping its label", function()
    local W = load().ChatWords
    assert.equals("[Guild] [Hana]: おつ  ok",
      W.plain("|cff40ff40[Guild] |Hplayer:Hana|h[Hana]|h: おつ|r |TInterface\\x:0|t ok"))
    -- a bar the player typed (the client doubles it) is a bar, not the start of a code
    assert.equals("type |n or |cff00ff00", W.plain("type ||n or ||cff00ff00"))
  end)

  it("gives what a player typed out of a typed line, or nothing when the line is not shaped so", function()
    local W = load().ChatWords
    assert.equals("今日はダンジョンに行きませんか", W.typedPart(GUILD))
    assert.equals("help: now", W.typedPart("|Hplayer:Bob|h[Bob]|h yells: help: now"))
    assert.equals("hello there", W.typedPart("To |Hplayer:Hana|h[Hana]|h: hello there"))
    assert.equals("hi all", W.typedPart("|HplayerCommunity:Bob:1:2|h[Bob]|h: hi all"))
    assert.equals("hi all", W.typedPart("|HBNplayerCommunity:x:1:2|h[Bob]|h: hi all"))
    -- an icon the client draws after the name is not part of the opening words
    local icon = "|A:recentally-icon-with-a-long-name:12:12:0:0|a"
    assert.equals("hello", W.typedPart("|Hplayer:Bob|h[Bob]|h" .. icon .. " says: hello"))
    assert.is_nil(W.typedPart("|Hplayer:Bob|h[Bob]|h has come online."))
    assert.is_nil(W.typedPart("You receive loot: |Hitem:1|h[Thing]|h."))
  end)
end)
