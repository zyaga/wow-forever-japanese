-- Core/ChatWords.lua: the words a chat line can show a card for, and where they sit in the line
-- (docs/systems/chat-tools.md). Three layers, looked up in this order: the player's own words (the saved table
-- given to load), the chat list written for chat (Data chatword / chatwordEn), and the general lists generated
-- from the shipped readings (Data chatja / chaten). Pure: no globals, no frames. The display is UI/ChatCards.
--   ChatWords.japaneseAt(text, i) → { first, last, word, reading, card } | nil
--   ChatWords.japaneseIn(text, first, last) → every such word of one stretch of Japanese
--   ChatWords.englishAt(text, i)  → { first, last, word, reading, card } | nil
--   ChatWords.version()           → moves each time the player's own words change
--   ChatWords.plain(text)         → the line without escape sequences (a link keeps its label)
--   ChatWords.typedPart(text)     → what a player typed, out of a typed chat line | nil
--   ChatWords.runs(text)          → { { first, last }, … }: the stretches drawn as typed
--   ChatWords.onChange            called after the player's own words change (set by UI/ChatCards)
-- `i` is a byte of `text` as FontString:FindCharacterIndexAtCoordinate gives it; the text is a chat line as the
-- chat frame holds it, escape sequences included. A link's label (a player, an item) never takes a card.
local _, WFJ = ...
local ChatWords = {}
WFJ.ChatWords = ChatWords

local MAX_CHARS = 12 -- the longest Japanese word tried, in characters

-- ── The player's own words ────────────────────────────────────────────────────
local own = { ja = {}, en = {} }

-- The cuts of the lines last asked about (japaneseIn, below): text → { [place] = words }. Thrown away whenever a
-- list they were made from changes.
local cuts, cutsCount, cutsRows = {}, 0, 0
local version = 0 -- counts the changes of the player's own words

local function changed()
  cuts, cutsCount, version = {}, 0, version + 1
  if ChatWords.onChange then ChatWords.onChange() end
end

function ChatWords.version() return version end

-- `saved`: the account's own table, or nil before it exists. → the table now in use (to be saved)
function ChatWords.load(saved)
  if type(saved) ~= "table" then saved = {} end
  if type(saved.ja) ~= "table" then saved.ja = {} end
  if type(saved.en) ~= "table" then saved.en = {} end
  -- a saved entry that is not a word with its fields would raise on every look at a chat line: it is dropped
  for word, e in pairs(saved.ja) do
    if not (type(word) == "string" and type(e) == "table" and type(e.reading) == "string") then saved.ja[word] = nil end
  end
  for word, e in pairs(saved.en) do
    if not (type(word) == "string" and type(e) == "table" and type(e.ja) == "string") then saved.en[word] = nil end
  end
  own = saved
  cuts, cutsCount = {}, 0
  return saved
end

-- Whether a chat line could ever give this word: an English word is one run of letters, digits and apostrophes; a
-- Japanese word holds no ASCII and is no longer than the longest word tried.
function ChatWords.findable(lang, word)
  if type(word) ~= "string" or word == "" then return false end
  if lang == "en" then return word:find("^[%w']+$") ~= nil and word:find("%a") ~= nil end
  if word:find("[%z\1-\127]") then return false end
  local _, chars = word:gsub("[^\128-\191]", "")
  return chars <= MAX_CHARS
end

-- Japanese: word, reading, meaning. English: word, its Japanese, that Japanese's reading. → true when kept; a word
-- no chat line could give is refused
function ChatWords.add(lang, word, a, b)
  if type(a) ~= "string" or a == "" or not ChatWords.findable(lang, word) then return false end
  if lang == "en" then
    own.en[word:lower()] = { ja = a, reading = (type(b) == "string" and b ~= "") and b or a }
  else
    own.ja[word] = { reading = a, meaning = type(b) == "string" and b or "" }
  end
  changed()
  return true
end

-- → true when the word was one of the player's
function ChatWords.remove(word)
  if type(word) ~= "string" then return false end
  local lower = word:lower()
  local had = own.ja[word] ~= nil or own.en[lower] ~= nil
  own.ja[word], own.en[lower] = nil, nil
  if had then changed() end
  return had
end

function ChatWords.own() return own end

-- ── Where a card may sit ───────────────────────────────────────────────────────

-- The stretches of `text` drawn as typed: outside every escape sequence and every link's label. Kept for the
-- lines last asked about: the mouse rests on one line for many looks.
local KEPT = 300
local cached, cachedCount = {}, 0
function ChatWords.runs(text)
  local hit = cached[text]
  if hit then return hit end
  local out, i, n, start = {}, 1, #text, nil
  local function close(at)
    if start and at >= start then out[#out + 1] = { first = start, last = at } end
    start = nil
  end
  while i <= n do
    if text:byte(i) == 124 then -- "|"
      close(i - 1)
      local c = text:sub(i + 1, i + 1)
      if c == "c" then
        if text:sub(i + 2, i + 2) == "n" then -- |cn<colour name>:
          local e = text:find(":", i + 3, true)
          i = (e or n) + 1
        else
          i = i + 10 -- |cAARRGGBB
        end
      elseif c == "H" then -- |H<data>|h<label>|h: the label is skipped too
        local dataEnd = text:find("|h", i + 2, true)
        local labelEnd = dataEnd and text:find("|h", dataEnd + 2, true)
        i = (labelEnd and labelEnd + 2) or (dataEnd and dataEnd + 2) or (n + 1)
      elseif c == "T" or c == "A" or c == "K" then
        local e = text:find("|" .. c:lower(), i + 2, true)
        i = (e and e + 2) or (n + 1)
      else
        i = i + 2
      end
    else
      start = start or i
      i = i + 1
    end
  end
  close(n)
  if cachedCount >= KEPT then cached, cachedCount = {}, 0 end
  cached[text], cachedCount = out, cachedCount + 1
  return out
end

local function runAt(text, i)
  for _, r in ipairs(ChatWords.runs(text)) do
    if i >= r.first and i <= r.last then return r end
  end
  return nil
end

function ChatWords.plain(text)
  if type(text) ~= "string" then return "" end
  local s = text
  -- a bar the player typed arrives doubled: it is set aside first, so what follows it is not read as a code
  s = s:gsub("||", "\1")
  s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:]*:", ""):gsub("|r", "")
  s = s:gsub("|H.-|h(.-)|h", "%1")
  s = s:gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|K.-|k", "")
  s = s:gsub("|n", "\n"):gsub("\1", "|")
  return s
end

-- What a player typed, out of a typed line: everything after the sender's link and the ": " that closes the line's
-- opening words ("[Name] says: ", "[ギルド] [Name]: "). The opening words after the name are short and hold no link
-- of their own; an icon the client draws beside the name is not counted among them. The sender's link is a player
-- link of any kind (player, BNplayer, playerCommunity, BNplayerCommunity).
-- → that text, or nil when the line is not shaped so (it is then copied whole)
local OPENING = 40
function ChatWords.typedPart(text)
  if type(text) ~= "string" then return nil end
  local _, linkEnd = text:find("|H%a*[Pp]layer%a*:.-|h.-|h")
  if not linkEnd then return nil end
  local colon = text:find(": ", linkEnd + 1, true)
  if not colon then return nil end
  local opening = text:sub(linkEnd + 1, colon)
  if opening:find("|H", 1, true) then return nil end
  if #opening:gsub("|A.-|a", ""):gsub("|T.-|t", "") > OPENING then return nil end
  local rest = text:sub(colon + 2)
  return rest ~= "" and rest or nil
end

-- ── Japanese ─────────────────────────────────────────────────────────────────

local function meaningCard(word, reading, n)
  local g = n and WFJ.Glosses and WFJ.Glosses.get(n)
  if g then return g end
  return { lemma = word, lemmaReading = reading, meaning = "" }
end

-- → reading, card for a Japanese word, or nil
local function japanese(word)
  local o = own.ja[word]
  if o then return o.reading, { lemma = word, lemmaReading = o.reading, meaning = o.meaning or "" } end
  local listed = WFJ.Data.chatword[word]
  if type(listed) == "string" then
    local reading, meaning = listed:match("^([^\t]*)\t(.*)$")
    if reading then return reading, { lemma = word, lemmaReading = reading, meaning = meaning } end
  end
  local row = WFJ.Data.chatja[word]
  if type(row) == "string" then
    local reading, n = row:match("^([^=]+)=?(%d*)=?%d*$") -- a row with no reading takes no card
    if reading then return reading, meaningCard(word, reading, tonumber(n)) end
  end
  return nil
end

-- The endings a verb or an adjective takes in chat, longest first. A run of them right after a listed word that
-- ends in hiragana (a stem: 行き, 食べ, 倒し) may be part of that word: 行きませんか is one word with 行き's card. A
-- word that ends in a kanji or katakana takes none, and a word that is no stem takes only か, よ and ね: かい is not a
-- verb, so だれかいませんか never gives かいませんか. か is an ending of its own and never the end of another: in
-- 行きませんから it belongs to から.
local ENDINGS = { "たくなかった", "たくない", "ませんでした", "ましょう", "ている", "ていた", "てます", "ました",
  "ません", "なかった", "たかった", "ください", "ます", "たい", "ない", "てる", "て", "た", "か", "よ", "ね" }
local AFTER_ANY = { ["か"] = true, ["よ"] = true, ["ね"] = true }
-- the ones a word listed as a noun takes: ない, た and ください after one are words of their own, or start one (何かない)
local AFTER_NOUN = { ["たくなかった"] = true, ["たくない"] = true, ["ませんでした"] = true, ["ましょう"] = true,
  ["ました"] = true, ["ません"] = true, ["たかった"] = true, ["ます"] = true, ["たい"] = true }
-- unless it ends in one of these: a verb whose stem or て form does takes them all (答え, 始め, 誘って)
local VERB_LIKE = { ["え"] = true, ["け"] = true, ["げ"] = true, ["せ"] = true, ["ぜ"] = true, ["て"] = true,
  ["で"] = true, ["ね"] = true, ["べ"] = true, ["め"] = true, ["れ"] = true }

-- What each step of a cut costs. A word's own cost is the last number of its row: the natural logarithm of how
-- rare it is in the shipped lines (1 to about 14). The rest are on that scale, and were set by cutting every
-- shipped line whose words are known (docs/adr/120-chat-lines-are-cut-the-most-likely-way.md).
-- A character of no listed word costs more than any word. Hiragana after hiragana costs less: a word nobody listed
-- (ねむい) is then passed over whole, and its start is not lent to the particle before it (はね).
local UNLISTED, UNLISTED_NEXT = 16, 8
local ENDING = 3 -- one ending joined to the word before it
local NOUN_ENDING = 3 -- and this much more after a word listed as a noun
local OWN = 4 -- a word of the player's own: no more than two particles
local CHAT = 10 -- the most a word of the chat list costs: the shipped lines seldom use one, players do
local OLD_ROW = 10 -- a row of an older word data folder, which does not say

-- → what a listed string costs as one piece of a cut, and whether it only joins words (a particle: it takes no card)
local function costOf(mine, row, chat)
  if mine then return OWN, false end
  local rare = type(row) == "string" and (tonumber(row:match("=%d*=(%d+)$")) or OLD_ROW) or CHAT
  if chat then return math.min(rare, CHAT), false end
  return rare, row:byte(1) == 61 -- "="
end

-- → what a verb ending costs on top after a listed word that may be a stem (nil for a word that is none), and
-- whether it takes every ending. A stem's dictionary form is another word (行き: 行く). Many stems are nouns too, and
-- are listed as the noun (狩り, 遊び, 戦い): any word with a kanji may be one, at a cost, so 手伝い + ましょう gives way
-- to 手伝いましょう when that is listed. The player's own words have no dictionary form, so any of them may be one.
local function stemCost(word)
  if own.ja[word] then return 0, true end
  local _, card = japanese(word)
  if card and card.lemma ~= word then return 0, true end
  if word ~= "ください" and not word:find("[\228-\233]") then return nil, false end
  return NOUN_ENDING, VERB_LIKE[word:sub(-3)] == true
end

local function isHiragana(text, charStart)
  local a, b, c = text:byte(charStart, charStart + 2)
  if a ~= 0xE3 or not b or not c then return false end
  return (b == 0x81 and c >= 0x81) or (b == 0x82 and c <= 0x9F)
end

-- Whether the character is one words are written with: kana, a kanji, 々, ー. Anything else (a full stop, a bracket,
-- a middle dot, a wide letter) costs nothing to pass over.
local function isWritten(text, charStart)
  local a, b, c = text:byte(charStart, charStart + 2)
  if not b or not c then return false end
  if a == 0xE3 then return (b > 0x80 and not (b == 0x83 and c == 0xBB)) or (b == 0x80 and c == 0x85) end
  return a >= 0xE4 and a <= 0xE9
end

-- The Japanese stretch first..last of `text` cut into words. Many cuts are possible (はあなた is は + あなた, or はあ
-- and two characters left over): each piece has a cost, common ones the least, and the cheapest whole cut is taken.
-- It is found from left to right, keeping for each character the cheapest way to reach it.
-- → { { first, last, word, reading, card } … }: the listed words. Joining words and unlisted characters are left out.
local function segment(text, first, last)
  local starts, placeOf, hiragana, count, i = {}, {}, {}, 0, first
  while i <= last do
    local c = text:byte(i)
    count = count + 1
    starts[count], placeOf[i], hiragana[count] = i, count, isHiragana(text, i)
    i = i + ((c >= 0xF0 and 4) or (c >= 0xE0 and 3) or (c >= 0xC0 and 2) or 1)
  end
  starts[count + 1], placeOf[last + 1] = last + 1, count + 1

  local best = { 0 } -- place → the cost of the cheapest way there
  local from, listed = {}, {} -- place → where its last piece starts, and that piece's listed word (false: none)
  local function reach(place, cost, start, word)
    if not best[place] or cost < best[place] then best[place], from[place], listed[place] = cost, start, word end
  end
  local mine, rows, chat = own.ja, WFJ.Data.chatja, WFJ.Data.chatword

  for k = 1, count do
    local base, s = best[k], starts[k]
    reach(k + 1, base + (isWritten(text, s) and UNLISTED or 0), k, false)
    local passed = hiragana[k] and base + UNLISTED -- passing over the hiragana so far; false once it ends
    for len = 1, math.min(MAX_CHARS, count - k + 1) do
      local e = starts[k + len] - 1
      if passed and len > 1 then
        passed = hiragana[k + len - 1] and passed + UNLISTED_NEXT
        if passed then reach(k + len, passed, k, false) end
      end
      local word = text:sub(s, e)
      if rows[word] or mine[word] or chat[word] then
        local cost, joins = costOf(mine[word], rows[word], chat[word])
        cost = base + cost
        reach(k + len, cost, k, not joins and word)
        local more, extra, every = not joins and hiragana[k + len - 1], nil, false
        while more do
          more = false
          for _, ending in ipairs(ENDINGS) do
            if e + #ending <= last and text:sub(e + 1, e + #ending) == ending then
              if extra == nil then
                extra, every = stemCost(word)
                extra = extra or false
              end
              if AFTER_ANY[ending] or (extra and (every or AFTER_NOUN[ending])) then
                e, more = e + #ending, true
                cost = cost + ENDING + (AFTER_ANY[ending] and 0 or extra)
                reach(placeOf[e + 1], cost, k, word)
                break
              end
            end
          end
        end
      end
    end
  end

  local out, place = {}, count + 1
  while place > 1 do
    local start, word = from[place], listed[place]
    if word then
      local s, e = starts[start], starts[place] - 1
      local reading, card = japanese(word)
      out[#out + 1] = { first = s, last = e, word = text:sub(s, e), reading = reading, card = card }
    end
    place = start
  end
  for a = 1, math.floor(#out / 2) do out[a], out[#out + 1 - a] = out[#out + 1 - a], out[a] end
  return out
end

-- Every word of the Japanese stretch first..last of a chat line (UI/ChatMarks marks them all). A stretch is cut once
-- and kept: the marks and the mouse ask about the same lines over and over. The list is shared: never write to it.
function ChatWords.japaneseIn(text, first, last)
  local rows = WFJ.Data.count("chatja")
  if rows ~= cutsRows then cuts, cutsCount, cutsRows = {}, 0, rows end
  local line = cuts[text]
  if not line then
    if cutsCount >= KEPT then cuts, cutsCount = {}, 0 end
    line, cutsCount = {}, cutsCount + 1
    cuts[text] = line
  end
  local place = first .. ":" .. last
  local words = line[place]
  if not words then
    words = segment(text, first, last)
    line[place] = words
  end
  return words
end

function ChatWords.japaneseAt(text, i)
  if type(text) ~= "string" or type(i) ~= "number" then return nil end
  local b = text:byte(i)
  if not b or b < 0x80 then return nil end
  local r = runAt(text, i)
  if not r then return nil end
  local first, last = i, i
  while first > r.first and text:byte(first - 1) >= 0x80 do first = first - 1 end
  while last < r.last and text:byte(last + 1) >= 0x80 do last = last + 1 end
  -- never start inside a character
  while first <= last and text:byte(first) < 0xC0 do first = first + 1 end
  for _, w in ipairs(ChatWords.japaneseIn(text, first, last)) do
    if i >= w.first and i <= w.last then return w end
  end
  return nil
end

-- ── English ──────────────────────────────────────────────────────────────────

local function wordByte(b)
  return b ~= nil and ((b >= 48 and b <= 57) or (b >= 65 and b <= 90) or (b >= 97 and b <= 122) or b == 39)
end

-- → ja, jaReading, meaning number for a lower-cased English word, or nil
local function english(lower)
  local o = own.en[lower]
  if o then return o.ja, o.reading, nil end
  local listed = WFJ.Data.chatwordEn[lower]
  if type(listed) == "string" then return listed, listed, nil end
  local row = WFJ.Data.chaten[lower]
  if type(row) == "string" then
    local ja, reading, n = row:match("^([^=]+)=([^=]+)=?(%d*)$")
    if ja then return ja, reading, tonumber(n) end
  end
  local common = WFJ.Data.common[lower]
  if type(common) == "string" then return common:match("^([^=]+)=([^=]+)$") end
  return nil
end

function ChatWords.englishAt(text, i)
  if type(text) ~= "string" or type(i) ~= "number" or not wordByte(text:byte(i)) then return nil end
  local r = runAt(text, i)
  if not r then return nil end
  local first, last = i, i
  while first > r.first and wordByte(text:byte(first - 1)) do first = first - 1 end
  while last < r.last and wordByte(text:byte(last + 1)) do last = last + 1 end
  -- a quote mark around the word is not part of it
  while first < last and text:byte(first) == 39 do first = first + 1 end
  while last > first and text:byte(last) == 39 do last = last - 1 end
  if i < first or i > last then return nil end
  local token = text:sub(first, last)
  local lower = token:lower()
  local ja, jaReading, gloss = english(lower)
  local said = WFJ.Data.pron[lower]
  if not ja then
    -- a contraction takes its first word's card (you're → you; never a negative: can't is not can), as on every
    -- English word card; a plural with no row of its own takes its singular's (golds → gold). Only a singular of
    -- four letters or more: a shorter one is another word ("is" is not "i", "has" is not "ha")
    local base = WFJ.Readings.contractionHead(lower) or lower:match("^(%a%a%a+[^s])s$")
    if base then
      ja, jaReading, gloss = english(base)
      said = said or WFJ.Data.pron[base]
    end
  end
  if not ja then return nil end
  return { first = first, last = last, word = token,
    reading = ja == jaReading and ja or (ja .. "（" .. jaReading .. "）"),
    card = WFJ.Readings.englishCard(ja, jaReading, gloss, said) }
end
