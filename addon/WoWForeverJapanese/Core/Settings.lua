-- Core/Settings.lua: the settings registry and its persistence in WFJ_DB (docs/systems/settings.md).
-- Registry: define/get/set/list/find. Persistence: load(db, schema, migrations) → db.
-- Defaults live only in `define`. Panel (UI/Options) and slash (UI/Slash) iterate the registry, never their own lists.
local _, WFJ = ...
local Settings = {}
WFJ.Settings = Settings

local defs, order = {}, {}
local db -- the live WFJ_DB table, set by load()

-- Settings.MIGRATIONS[n](db) runs while db.schema < n, in order. Empty at schema 1.
Settings.MIGRATIONS = {}

-- ── Registry ────────────────────────────────────────────────────────────────

function Settings.define(d)
  assert(type(d) == "table" and type(d.id) == "string" and d.id ~= "", "Settings.define: id required")
  assert(defs[d.id] == nil, "Settings.define: duplicate id " .. d.id)
  assert(d.kind == "boolean" or d.kind == "choice" or d.kind == "key", "Settings.define: unknown kind for " .. d.id)
  if d.kind == "choice" then
    assert(type(d.choices) == "table" and #d.choices > 0, "Settings.define: choices required for " .. d.id)
  end
  if d.kind == "key" then
    assert(type(d.normalize) == "function", "Settings.define: normalize required for " .. d.id)
  end
  defs[d.id] = d
  order[#order + 1] = d.id
  return d
end

-- Case-insensitive lookup by id (slash input) → canonical id or nil.
function Settings.find(name)
  if type(name) ~= "string" then return nil end
  if defs[name] then return name end
  local lower = name:lower()
  for _, id in ipairs(order) do
    if id:lower() == lower then return id end
  end
  return nil
end

-- A definition's optional `hidden`: true, or a function asked each time (a setting that only exists while another
-- addon is installed). Hidden settings stay readable and settable; they are only left out of lists.
function Settings.isHidden(d)
  if type(d.hidden) == "function" then return d.hidden() and true or false end
  return d.hidden and true or false
end

function Settings.list()
  local out = {}
  for i, id in ipairs(order) do out[i] = defs[id] end
  return out
end

-- The definition of a setting (its labels, choices and choice texts), or nil.
function Settings.definition(id)
  return defs[id]
end

function Settings.get(id)
  local d = defs[id]
  assert(d, "Settings.get: unknown setting " .. tostring(id))
  if db and db.settings[id] ~= nil then return db.settings[id] end
  return d.default
end

-- Strings are matched case-insensitively (slash input: `/wfj area quests OFF`); a choice is stored as its definition
-- writes it (`commonNew`). A `key` value is canonicalized by
-- its definition's `normalize` (`/wfj modifier LAlt` → lalt, `q` → Q).
local function coerce(d, v)
  if d.kind == "key" then
    local n = d.normalize(v)
    if n == nil then return false, "expected a key (alt, lalt, button4, q, …)" end
    return true, n
  end
  if type(v) == "string" then v = v:lower() end
  if d.kind == "boolean" then
    if type(v) == "boolean" then return true, v end
    if v == "on" or v == "true" or v == "1" then return true, true end
    if v == "off" or v == "false" or v == "0" then return true, false end
    return false, "expected on|off"
  end
  for _, c in ipairs(d.choices) do
    if c:lower() == v then return true, c end
  end
  return false, "expected one of " .. table.concat(d.choices, "|")
end

-- Returns true, or false + reason. Invalid values leave the stored value untouched. A definition's optional
-- `check(value) → ok, reason` refuses a valid value that conflicts with live client state (the modifier
-- cannot be the toggle key); it runs on `set` only, since `load` never consults the client.
function Settings.set(id, v)
  local d = defs[id]
  if not d then return false, "unknown setting " .. tostring(id) end
  local ok, val = coerce(d, v)
  if not ok then return false, val end
  if d.check then
    local fine, why = d.check(val)
    if not fine then return false, why end
  end
  assert(db, "Settings.set before Settings.load")
  db.settings[id] = val
  if d.apply then d.apply(val) end
  return true
end

-- ── Persistence ─────────────────────────────────────────────────────────────

-- Takes the SavedVariables table (or nil on first run), returns the table to store back in WFJ_DB.
-- Upgrade: MIGRATIONS run in order. Downgrade (db.schema > schema): the whole table is kept under `backup`,
-- settings reset, one line printed. Unknown keys are preserved and never read. Every `apply` runs once.
function Settings.load(saved, schema, migrations)
  schema = schema or WFJ.SCHEMA
  migrations = migrations or Settings.MIGRATIONS
  local d = saved
  if type(d) ~= "table" then d = { schema = schema, settings = {} } end
  if type(d.settings) ~= "table" then d.settings = {} end
  -- A non-integer (or NaN) schema can only come from a hand edit; treat it as current rather than looping or
  -- flipping into a downgrade next session.
  if type(d.schema) ~= "number" or d.schema ~= math.floor(d.schema) then d.schema = schema end

  if d.schema > schema then
    local old = d
    old.backup = nil -- keep only the newest backup; never nest them
    d = { schema = schema, settings = {}, backup = old }
    print(("WFJ: settings from a newer version (schema %d > %d) were backed up and reset (downgrade)."):format(
      old.schema, schema))
  else
    while d.schema < schema do
      local n = d.schema + 1
      local m = migrations[n]
      if m then m(d) end
      d.schema = n
    end
  end

  -- Stored values are validated against the registry; anything a hand edit or another version left that no
  -- longer fits falls back to the default rather than reaching an `apply`.
  for _, id in ipairs(order) do
    local v = d.settings[id]
    if v ~= nil then
      local ok, val = coerce(defs[id], v)
      if ok then d.settings[id] = val else d.settings[id] = nil end
    end
  end

  d.build = { addon = WFJ.VERSION }
  db = d
  Settings.loading = true
  local ok, err = pcall(function()
    for _, id in ipairs(order) do
      local def = defs[id]
      if def.apply then def.apply(Settings.get(id)) end
    end
  end)
  Settings.loading = false -- also after an apply that failed: a later move of the save click must still say so
  if not ok then error(err, 0) end
  return d
end

-- ── Definitions ─────────────────────────────────────────────────────────────
-- `apply` closures resolve their modules at call time (load runs after every file is loaded).
-- Collector settings (`collector.enabled`, `collector.remind`) are defined by Core/Collector.lua.

local function area(id)
  return function(v) WFJ.State.setArea(id, v) end
end
local function markers()
  WFJ.State.fire("markers")
end

-- The modifier and the toggle binding may not share a key (either would swallow the other). The toggle key is
-- client state, read through Compat's injected env so Core stays frame-free.
local function notToggleKey(v)
  local getKey = WFJ.Compat and WFJ.Compat.resolve("GetBindingKey")
  if type(getKey) ~= "function" then return true end
  local keys = { getKey("WFJ_TOGGLE") }
  for _, k in ipairs(keys) do
    if type(k) == "string" and k:upper() == v:upper() then
      return false, v .. " is already the key for turning translation on / off"
    end
  end
  return true
end

-- `ja`: the settings page shows it under the English `label` (addon interface copy, not game text).
Settings.define{ id = "enabled", kind = "boolean", default = true, label = "Enable translation",
  ja = "翻訳を有効にする", apply = function(v) WFJ.State.setEnabled(v) end }
-- The word list's save click may not be the reveal key's modifier (holding it shows English, so no word is
-- highlighted), and Cmd exists only on a Mac. The reveal key moving onto it moves the save click on; at load this
-- also fixes a stored clash. Read through Compat so Core stays frame-free.
local function isMac()
  return WFJ.Compat ~= nil and WFJ.Compat.call("IsMacClient") == true
end
local function saveHidden(c)
  return WFJ.Words ~= nil and WFJ.Words.hidden(c, WFJ.Modifier and WFJ.Modifier.key() or "alt", isMac())
end
WFJ.State.on("revealKey", function(revealKey)
  if not WFJ.Words or not db or not defs["words.saveClick"] then return end
  local cur = Settings.get("words.saveClick")
  local nxt = WFJ.Words.nextFree(cur, revealKey, isMac())
  if nxt == cur then return end
  db.settings["words.saveClick"] = nxt
  WFJ.State.fire("saveClick", nxt)
  if not Settings.loading then WFJ.State.fire("saveClickMoved", nxt) end
end)

-- Which language the screen shows first. English first leaves the client's English untouched and shows the Japanese
-- while the reveal key is held: the mirror of Japanese first, on every surface.
Settings.define{ id = "direction", kind = "choice", choices = { "ja", "en" }, default = "ja",
  label = "Game text", ja = "ゲームの文字",
  choiceText = { ja = "Japanese first", en = "English first" },
  apply = function(v) WFJ.State.setDirection(v) end }
-- Names of people, places, creatures, items and spells in Japanese instead of the client's English. English until
-- the player picks Japanese. The name tables are always in memory, so it switches at once both ways.
Settings.define{ id = "names.japanese", kind = "boolean", default = false,
  label = "Show names in Japanese", ja = "名前を日本語で表示",
  apply = function(v) WFJ.State.setNames(v) end }
Settings.define{ id = "modifier", kind = "key", default = "alt", label = "Hold to show the other language",
  ja = "押している間はもう一方の言語を表示", normalize = function(v) return WFJ.Modifier.normalize(v) end,
  check = notToggleKey, apply = function(v) WFJ.Modifier.setKey(v) end } -- ADR-018
Settings.define{ id = "area.quests", kind = "boolean", default = true, group = "areas",
  label = "Quest windows & log", ja = "クエストウィンドウとログ", apply = area("quests") }
Settings.define{ id = "area.gossip", kind = "boolean", default = true, group = "areas",
  label = "NPC talk", ja = "NPCの会話", apply = area("gossip") }
Settings.define{ id = "area.itemTooltips", kind = "boolean", default = true, group = "areas",
  label = "Item tooltips", ja = "アイテムのツールチップ", apply = area("items") }
Settings.define{ id = "area.spellTooltips", kind = "boolean", default = true, group = "areas",
  label = "Spell tooltips", ja = "呪文のツールチップ", apply = area("spells") }
Settings.define{ id = "area.interface", kind = "boolean", default = true, group = "areas",
  label = "Interface text (buttons, headers, tooltip lines)",
  ja = "インターフェースの文字（ボタン・見出し・ツールチップの行）", apply = area("ui") }
Settings.define{ id = "area.books", kind = "boolean", default = true, group = "areas",
  label = "Books & letters", ja = "本と手紙", apply = area("books") } -- the item text window
Settings.define{ id = "marker.stale", kind = "boolean", default = true,
  label = "Mark translations whose English changed", ja = "英語の原文が変わった翻訳に印を付ける", apply = markers }
-- On by default: a refused or absent translation says so instead of passing as untouched English.
Settings.define{ id = "marker.missing", kind = "boolean", default = true,
  label = "Mark untranslated text", ja = "未翻訳のテキストに印を付ける", apply = markers }
-- On by default: nothing is drawn until the mouse is on a word. UI/Readings listens for the State event.
Settings.define{ id = "readings.enabled", kind = "boolean", default = true,
  label = "Show readings when hovering a word", ja = "単語にカーソルを合わせると読み方を表示",
  apply = function(v) WFJ.State.fire("readings", v) end }
-- The word popup shows the word's dictionary form and its meaning in the sentence under the reading; off →
-- the reading-only box. An Options row beside the readings checkbox; `/wfj glosses on|off` also sets it.
Settings.define{ id = "readings.glosses", kind = "boolean", default = true,
  label = "Show word meanings in the reading box", ja = "読み方の枠に単語の意味を表示",
  apply = function(v) WFJ.State.fire("glosses", v) end }
-- The fix-report minimap button, on by default. UI/MinimapButton
-- listens for the State event; its right-click menu's "Hide this button" turns this off.
Settings.define{ id = "minimapButton", kind = "boolean", default = true,
  label = "Show the minimap button (report a line)", ja = "ミニマップにボタンを表示（翻訳の報告）",
  apply = function(v) WFJ.State.fire("minimapButton", v) end }
-- Voice over (ADR-061): shown only when the voice pack has registered (Core/Voice), so a player without the pack
-- never sees a setting that does nothing. UI/VoicePlayer listens for the State event and stops a line switched off.
local function voiceHidden() return not (WFJ.Voice and WFJ.Voice.hasPack()) end
local function voiceChanged() WFJ.State.fire("voice") end
Settings.define{ id = "voice.enabled", kind = "boolean", default = true, hidden = voiceHidden,
  label = "Read lines aloud in Japanese", ja = "日本語で読み上げる", apply = voiceChanged }
Settings.define{ id = "voice.offer", kind = "boolean", default = true, hidden = voiceHidden,
  label = "Quest offers", ja = "クエストの依頼", apply = voiceChanged }
Settings.define{ id = "voice.progress", kind = "boolean", default = true, hidden = voiceHidden,
  label = "Quest progress", ja = "クエストの途中経過", apply = voiceChanged }
Settings.define{ id = "voice.turnin", kind = "boolean", default = true, hidden = voiceHidden,
  label = "Quest turn-ins", ja = "クエストの完了", apply = voiceChanged }
Settings.define{ id = "voice.greeting", kind = "boolean", default = true, hidden = voiceHidden,
  label = "NPC greetings", ja = "NPCのあいさつ", apply = voiceChanged }
Settings.define{ id = "voice.books", kind = "boolean", default = true, hidden = voiceHidden,
  label = "Books and letters", ja = "本と手紙", apply = voiceChanged }
Settings.define{ id = "voice.errors", kind = "boolean", default = true, hidden = voiceHidden,
  label = "Your character's error lines (\"out of range\")", ja = "自分のキャラクターのエラー音声（「遠すぎる」など）",
  apply = voiceChanged }
-- the study card's sentence in its NPC's voice, played as the answer shows (UI/StudyVoice); its button plays it
-- whatever this says
Settings.define{ id = "voice.study", kind = "boolean", default = true, hidden = voiceHidden, apply = voiceChanged,
  label = "Study card (as the answer shows)", ja = "学習カード（答えの表示時）" }
-- First time only (Core/Voice): a line already heard is not read aloud again when its window shows; its play button
-- still reads it. Greetings repeat at every vendor and trainer visit, so they are heard once by default; quest lines
-- play every time unless the player asks otherwise.
Settings.define{ id = "voice.questOnce", kind = "boolean", default = false, hidden = voiceHidden,
  label = "Quest lines: only the first time", ja = "クエストの音声は初回だけ", apply = voiceChanged }
Settings.define{ id = "voice.greetingOnce", kind = "boolean", default = true, hidden = voiceHidden,
  label = "NPC greetings: only the first time", ja = "NPCのあいさつは初回だけ", apply = voiceChanged }
-- While a line plays the game's own English voice is turned off, and put back afterwards (UI/VoicePlayer).
Settings.define{ id = "voice.muteDialog", kind = "boolean", default = true, hidden = voiceHidden,
  label = "Silence the game's English voices while a line plays",
  ja = "読み上げ中はゲームの英語音声を消す", apply = voiceChanged }
-- The play / pause button on the quest, gossip and book windows and the quest log's details: shown while the voice
-- panel is not on screen (the panel has its own controls).
Settings.define{ id = "voice.button", kind = "boolean", default = true, hidden = voiceHidden,
  label = "Show the play / pause button on the window when the voice panel is not showing",
  ja = "音声パネルが出ていないとき、ウィンドウに再生／一時停止ボタンを表示", apply = voiceChanged }
-- A line that shows its Japanese and has no voice yet (its speaker is not known, or its audio is not made) says so
-- on its window's banner, like the other markers (Core/Voice.silent, UI/Render).
Settings.define{ id = "voice.mark", kind = "boolean", default = true, hidden = voiceHidden,
  label = "Mark lines with no voice yet", ja = "音声がまだない行に印を付ける", apply = voiceChanged }
-- The voice panel (UI/VoicePanel). Core/VoiceQueue.opt reads these; a change redraws the panel (State "voicePanel")
-- and never stops the line playing, except switching the panel off.
local function panelChanged() WFJ.State.fire("voicePanel") end
local function panelSetting(id, default, label, ja)
  Settings.define{ id = id, kind = "boolean", default = default, hidden = voiceHidden, label = label, ja = ja,
    apply = panelChanged }
end
-- Two dropdowns: the panel's size (off switches it off) and its style. `choiceText` is what each choice reads as.
Settings.define{ id = "voice.panel.size", kind = "choice", choices = { "off", "full", "strip" }, default = "full",
  hidden = voiceHidden, apply = panelChanged,
  label = "Panel size", ja = "パネルの大きさ",
  choiceText = { off = "Off", full = "Full", strip = "Compact strip" } }
Settings.define{ id = "voice.panel.style", kind = "choice", choices = { "dark", "parchment" }, default = "parchment",
  hidden = voiceHidden, apply = panelChanged, label = "Panel style", ja = "パネルのスタイル",
  choiceText = { dark = "Dark", parchment = "Parchment" } }
panelSetting("voice.panel.keep", true, "Keep reading after the window closes", "ウィンドウを閉じても読み上げを続ける")
panelSetting("voice.panel.head", true, "Show the speaker's head", "話し手の顔を表示")
panelSetting("voice.panel.hoverButtons", true, "Show the controls only while the mouse is on the panel",
  "マウスを乗せたときだけ操作ボタンを表示")
panelSetting("voice.panel.fade", true, "Fade out after the last line", "最後の文のあと消える")
panelSetting("voice.panel.lock", false, "Lock the panel where it is", "パネルの位置を固定")

-- The word list (Core/Words, ADR-069). The save click is read when the mouse button is released over a highlighted
-- word (UI/Readings); the dropdown's choices are English (its font has no Japanese glyphs).
Settings.define{ id = "words.saveClick", kind = "choice", choices = { "ctrl", "shift", "meta", "click", "off" },
  default = "ctrl", label = "Save a word with", ja = "単語を保存する操作",
  choiceText = { ctrl = "Ctrl+click", shift = "Shift+click", meta = "Cmd+click", click = "Click", off = "Off" },
  -- the dropdown leaves out a hidden choice (UI/Options) and setting one is refused
  choiceHidden = saveHidden,
  check = function(c)
    if saveHidden(c) then return false, c .. " is not offered with the current keys" end
    return true
  end,
  apply = function(v) WFJ.State.fire("saveClick", v) end }
Settings.define{ id = "words.screenshot", kind = "boolean", default = false,
  label = "Take a screenshot when saving a word", ja = "単語を保存するときにスクリーンショットを撮る" }

-- The word status marks (Core/WordStatus, UI/WordMarks, docs/systems/word-status.md): one switch for all of it
-- (off: no mark, no tag, no status on the word card, no status click), the underline under unknown words and the
-- one under learning words, the highlight that picks out words to stop for, the score tag, and one switch per
-- place. A change redraws the marks on screen (State "wordMarks").
local function marksChanged() WFJ.State.fire("wordMarks") end
Settings.define{ id = "marks.enabled", kind = "boolean", default = true, apply = marksChanged,
  label = "Word status marks", ja = "単語の習得状況の印" }
Settings.define{ id = "marks.underline", kind = "boolean", default = true, apply = marksChanged,
  label = "Underline words I don't know yet", ja = "まだ知らない単語に下線を引く" }
Settings.define{ id = "marks.learning", kind = "boolean", default = true, apply = marksChanged,
  label = "Underline words I'm learning", ja = "学習中の単語に下線を引く" }
Settings.define{ id = "marks.highlight", kind = "choice", choices = { "off", "common", "commonNew", "new" },
  default = "common", apply = marksChanged,
  label = "Highlight", ja = "ハイライト",
  choiceText = { off = "Off", common = "Common words", commonNew = "Common words that are the only new word",
    new = "The only new word in a sentence" },
  choiceTextJa = { off = "オフ", common = "よく出る単語", commonNew = "よく出る単語で、文中ただ1つの新しい単語",
    new = "文中ただ1つの新しい単語" } }
Settings.define{ id = "marks.score", kind = "boolean", default = true, apply = marksChanged,
  label = "Show how much of a text I know", ja = "文章の理解度を表示" }
Settings.define{ id = "marks.quest", kind = "boolean", default = true, apply = marksChanged,
  label = "Marks on quests and NPC talk", ja = "クエストとNPCの会話に印を付ける" }
Settings.define{ id = "marks.book", kind = "boolean", default = true, apply = marksChanged,
  label = "Marks on books and letters", ja = "本と手紙に印を付ける" }
Settings.define{ id = "marks.voicepanel", kind = "boolean", default = true, apply = marksChanged,
  label = "Marks on the voice panel", ja = "ボイスパネルに印を付ける" }
Settings.define{ id = "marks.tooltip", kind = "boolean", default = true, apply = marksChanged,
  label = "Marks on the frozen tooltip", ja = "固定したツールチップに印を付ける" }
Settings.define{ id = "marks.chat", kind = "boolean", default = false, apply = marksChanged,
  label = "Marks on chat", ja = "チャットに印を付ける" }

-- Studying the word list (Core/Study, UI/StudyWindow, ADR-071). A change redraws the window (State "study"); the
-- daily cap is a choice because the registry has no number kind, and four steps are enough to pick from.
local function studyChanged() WFJ.State.fire("study") end
Settings.define{ id = "study.tab", kind = "boolean", default = true, apply = studyChanged,
  label = "Show the study tab when words are due", ja = "復習する単語があるとき学習タブを表示" }
Settings.define{ id = "study.flight", kind = "boolean", default = true,
  label = "Open the study card when a flight starts", ja = "飛行ルートで飛び立つとき学習カードを開く" }
Settings.define{ id = "study.newPerDay", kind = "choice", choices = { "5", "10", "20", "50" }, default = "20",
  label = "New words per day", ja = "1日に始める新しい単語の数", apply = studyChanged }
Settings.define{ id = "study.combatHide", kind = "boolean", default = true, apply = studyChanged,
  label = "Hide the study window in combat", ja = "戦闘中は学習ウィンドウを隠す" }
Settings.define{ id = "study.sound", kind = "boolean", default = true, apply = studyChanged,
  label = "Play the study card's sounds", ja = "学習カードの音を鳴らす" }

-- The chat tools (docs/systems/chat-tools.md): word cards on chat lines (UI/ChatCards), the copy icon
-- (UI/ChatCopy), the phrase book's button (UI/PhraseBook) and a received phrase shown in the reader's language
-- (UI/ChatPhraseLines). A change is followed at once (State "chat").
local function chatChanged() WFJ.State.fire("chat") end
Settings.define{ id = "chat.cards", kind = "boolean", default = true, apply = chatChanged,
  label = "Word cards on chat lines", ja = "チャットの行で単語カードを表示" }
Settings.define{ id = "chat.copy", kind = "boolean", default = true, apply = chatChanged,
  label = "Copy icon on the chat line under the mouse", ja = "マウスを置いたチャットの行にコピーのアイコンを表示" }
Settings.define{ id = "chat.phraseButton", kind = "boolean", default = true, apply = chatChanged,
  label = "Phrase book button by the chat window", ja = "チャット欄の横に定型文のボタンを表示" }
Settings.define{ id = "chat.phrases", kind = "boolean", default = true, apply = chatChanged,
  label = "Show a phrase book phrase in my language", ja = "定型文を自分の言語で表示" }
