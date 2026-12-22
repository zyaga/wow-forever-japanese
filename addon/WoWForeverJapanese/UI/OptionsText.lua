-- UI/OptionsText.lua: the settings pages' own copy, English + Japanese. Setting labels live on their
-- definitions (`label` / `ja`); everything else the pages say lives here. Addon interface text, not game text: no
-- data/ entry, no provenance. `%s` placeholders appear the same number of times, in the same order, in both. Longer
-- help copy breaks between sentences with "\n" (the same break in both languages) rather than wrapping mid-sentence.
local _, WFJ = ...
local Text = {}
WFJ.OptionsText = Text

Text.T = {
  ["page.main"] = { en = "WoW Forever Japanese (日本語化)", ja = "WoW Forever Japanese (日本語化)" },
  ["page.collector"] = { en = "English Collector", ja = "英語テキスト収集" },
  ["page.about"] = { en = "About & Help", ja = "情報とヘルプ" },
  ["page.words"] = { en = "Words", ja = "単語帳" },
  ["page.voice"] = { en = "Voice", ja = "音声" },
  ["tagline"] = {
    en = "Japanese quest, NPC and tooltip text. Hold a key to switch between Japanese and English.",
    ja = "クエスト・NPC・ツールチップを日本語で。キーを押している間、日本語と英語が切り替わります。",
  },

  -- the word list (Core/Words): chat lines, the word card's hint
  ["words.hint"] = { en = "%s: save word", ja = "%sで単語を保存" },
  ["words.saved"] = { en = "Saved: %s (%s words)", ja = "保存しました：%s（%s語）" },
  ["words.exists"] = { en = "Already saved: %s", ja = "保存済み：%s" },
  ["words.refused"] = { en = "This word list was saved by a newer version of the addon and cannot be changed here.",
    ja = "この単語帳は新しいバージョンのアドオンで保存されたため、ここでは変更できません。" },
  ["words.moved"] = { en = "Saving a word now uses %s.", ja = "単語の保存は%sになりました。" },
  -- the word list window (UI/WordsWindow)
  ["words.title"] = { en = "Word list", ja = "単語帳" },
  ["words.summary"] = { en = "%s words saved. Paste the text into a text file, a spreadsheet or Anki.",
    ja = "%s語を保存しています。テキストファイル、表計算ソフト、Ankiに貼り付けられます。" },
  -- %s in the word list lines: the save click as set now (Text.withSaveClick)
  ["words.empty"] = { en = "No words yet. Point at a Japanese word and save it with %s.",
    ja = "まだ単語がありません。日本語の単語にカーソルを合わせ、%sで保存します。" },
  -- a line that names the save click has a second wording for when it is off
  ["words.empty.off"] = { en = "No words yet. To save words, turn on the save click in the Words settings.",
    ja = "まだ単語がありません。単語を保存するには、単語帳の設定で保存の操作をオンにします。" },
  ["words.copyHint"] = {
    en = "The text is selected: press Cmd+C (Mac) or Ctrl+C (Windows).\n"
      .. "In Anki, make Key the first field of the note type.",
    ja = "テキストは選択済みです。Cmd+C（Mac）またはCtrl+C（Windows）でコピーします。\nAnkiではKeyをノートタイプの最初のフィールドにしてください。",
  },
  ["words.removeLast"] = { en = "Remove last", ja = "最後を削除" },
  ["words.removed"] = { en = "Removed %s.", ja = "%sを削除しました。" },
  ["words.clear"] = { en = "Clear all", ja = "すべて削除" },
  ["words.clearArm"] = { en = "Click again to clear", ja = "もう一度クリックで削除" },
  ["words.cleared"] = { en = "Cleared %s words.", ja = "%s語を削除しました。" },
  ["words.images"] = { en = "Include images (screenshots taken when saving)", ja = "画像を含める（保存時のスクリーンショット）" },
  ["words.shotsPath"] = { en = "Your screenshots are in this folder:", ja = "スクリーンショットはこのフォルダにあります：" },
  ["words.ankiPath"] = { en = "Copy them into Anki's media folder (Mac, then Windows; User 1 is Anki's first profile):",
    ja = "Ankiのメディアフォルダにコピーしてください（上がMac、下がWindows。User 1はAnkiの最初のプロフィール）：" },
  ["words.audio"] = { en = "Include audio (each sentence in its NPC's voice)", ja = "音声を含める（各文をNPCの声で）" },
  ["words.audioHint"] = {
    en = "To hear the sentences in Anki, copy these %s sound files into Anki's media folder (the box below). Each line "
      .. "below is one file inside this folder of your game:\n"
      .. "|cffffd100World of Warcraft/_forever_/Interface/AddOns|r\n"
      .. "Find each file, copy it, and paste it into Anki's media folder. Then import the word list into Anki.",
    ja = "Ankiで文の音声を聞くには、この%s個の音声ファイルをAnkiのメディアフォルダ（下の欄）にコピーしてください。下の一行が、"
      .. "ゲームの次のフォルダの中のひとつのファイルです：\n|cffffd100World of Warcraft/_forever_/Interface/AddOns|r\n"
      .. "それぞれのファイルを探してコピーし、Ankiのメディアフォルダに貼り付けてください。最後に単語の一覧をAnkiに取り込んでください。",
  },
  ["words.addon"] = {
    en = "The Anki add-on does all of this by itself: cards, images and audio. "
      .. "New words reach Anki after /reload or logout. Get it here:",
    ja = "Ankiアドオンなら、カード作成・画像・音声まですべて自動です。新しい単語は /reload かログアウトのあと Anki に届きます。入手はこちら：",
  },
  ["words.audioNone"] = { en = "None of these words has a recording to copy.", ja = "コピーできる録音のある単語はありません。" },

  ["main.welcome"] = { en = "Studying Japanese, studying English or just playing? Choose again any time.",
    ja = "日本語の勉強、英語の勉強、ただ遊ぶ。使い方はいつでも選び直せます。" },
  ["section.keys"] = { en = "Keys", ja = "キー" },
  ["section.cards"] = { en = "Word cards", ja = "単語カード" },
  -- the word data loads only while a word feature is on (ADR-119); memory comes back only with a reload
  ["cards.memory"] = {
    en = "Word cards, word status marks and chat word cards share the same word data. It loads while any of them "
      .. "is on, or when you open a word window; turn all three off and /reload to free its memory.",
    ja = "単語カード、単語の習得状況の印、チャットの単語カードは同じ単語データを使います。どれかがオンの間、または単語の"
      .. "ウィンドウを開いたときに読み込まれ、三つともオフにして/reloadするとそのメモリが空きます。" },
  ["button.defaults"] = { en = "Defaults", ja = "初期設定に戻す" },
  ["defaults.confirm"] = { en = "Click again to reset this page", ja = "もう一度クリックでこのページを初期化" },
  ["about.intro"] = { en = "Show the welcome window again", ja = "ようこそ画面をもう一度表示" },
  -- the welcome window's names choice, under its three cards
  ["intro.names.ask"] = { en = "How should names show?", ja = "名前の表示は？" },
  ["intro.names.english"] = { en = "English names", ja = "英語の名前" },
  ["intro.names.japanese"] = { en = "Japanese names", ja = "日本語の名前" },
  -- a chat line: Japanese names are on and some of the client's nameplates for NPCs and creatures are off
  ["names.plates.off"] = { en = "WFJ: Some nameplates are off, so names over those heads show in English.",
    ja = "WFJ: 一部のネームプレートがオフのため、その頭上の名前は英語で表示されます。" },
  -- under the two answers while Japanese names is the selected one: what Confirm turns on, and why
  ["intro.names.note"] = { en = "Names over heads use nameplates. Confirm turns them on.",
    ja = "頭上の名前はネームプレートに表示されます。決定すると、ネームプレートをオンにします。" },
  ["section.about"] = { en = "This version", ja = "このバージョン" },
  ["section.report"] = { en = "Report something", ja = "報告する" },
  ["section.translation"] = { en = "Translation", ja = "翻訳" },
  ["section.areas"] = { en = "What to translate", ja = "翻訳する範囲" },
  ["section.markers"] = { en = "Markers", ja = "マーカー" },
  ["section.voice"] = { en = "Japanese voice", ja = "日本語の音声" },
  ["section.voiceKinds"] = { en = "What to read aloud", ja = "読み上げる内容" },
  ["section.voicePanel"] = { en = "Voice panel", ja = "音声パネル" },
  ["section.voicePanelMore"] = { en = "Panel behaviour", ja = "パネルの動作" },
  ["section.collector"] = { en = "Collector", ja = "収集" },
  ["section.files"] = { en = "Sending it in", ja = "送り方" },
  ["section.help"] = { en = "How it works", ja = "使い方" },
  ["section.words"] = { en = "Word list", ja = "単語帳" },
  ["words.explain"] = {
    en = "Point at a word and use the save click to keep it with its reading, meaning and sentence.",
    ja = "単語にカーソルを合わせ、保存の操作で読み方・意味・文と一緒に保存します。",
  },
  ["words.status"] = { en = "%s words saved", ja = "保存した単語：%s語" },
  ["words.export"] = { en = "Export the word list", ja = "単語帳を書き出す" },
  -- the word status marks (docs/systems/word-status.md): the settings section, the word card's lines, the chat
  -- line after a click, the score tag and the known words window
  ["section.marks"] = { en = "Word status", ja = "単語の習得状況" },
  ["marks.explain"] = {
    en = "Give any word a status: point at it and Shift+click to step Unknown, Learning, Known; Shift+right-click "
      .. "ignores it. Words you don't know yet are underlined, and the highlight picks out the ones to learn next.",
    ja = "単語にマウスを置いてShift+クリックで「未知・学習中・既知」を切り替え、Shift+右クリックで無視できます。"
      .. "まだ知らない単語には下線が付き、次に覚えたい単語がハイライトされます。" },
  ["marks.unknown"] = { en = "Unknown", ja = "未知" },
  ["marks.learning"] = { en = "Learning", ja = "学習中" },
  ["marks.known"] = { en = "Known", ja = "既知" },
  ["marks.ignored"] = { en = "Ignored", ja = "無視" },
  ["marks.common"] = { en = "Common", ja = "頻出" },
  ["marks.clickHint"] = { en = "Shift+click: status, Shift+right-click: ignore",
    ja = "Shift+クリック：状態を変更 ・ Shift+右クリック：無視" },
  ["marks.clickOff"] = { en = "Shift+click saves words now: pick another save click to set a status by click",
    ja = "Shift+クリックは単語の保存に使われています。状態を変えるには保存のクリックを変更してください" },
  ["marks.changed"] = { en = "%s → %s (%s known)", ja = "%s → %s（既知 %s語）" },
  ["marks.refused"] = { en = "These statuses were saved by a newer version of the addon and cannot be changed here.",
    ja = "この習得状況は新しいバージョンのアドオンで保存されたため、ここでは変更できません。" },
  ["marks.waiting"] = {
    en = "The word data is not loaded yet (it waits for the end of a fight). Try again in a moment.",
    ja = "単語データがまだ読み込まれていません（戦闘が終わるまで待ちます）。少ししてからもう一度お試しください。" },
  ["marks.scoreTag"] = { en = "Known %s%%", ja = "理解度 %s%%" },
  ["marks.status"] = { en = "Known: %s   Learning: %s   Ignored: %s   (of %s words in the game)",
    ja = "既知：%s   学習中：%s   無視：%s   （ゲームの単語 %s語のうち）" },
  ["marks.game"] = { en = "You know %s%% of the game's text", ja = "ゲーム全体の理解度：%s%%" },
  ["marks.open"] = { en = "Known words", ja = "既知の単語" },
  ["marks.kind.quest"] = { en = "Quests", ja = "クエスト" },
  ["marks.kind.gossip"] = { en = "NPC talk", ja = "NPCの会話" },
  ["marks.kind.book"] = { en = "Books", ja = "本" },
  ["marks.kind.ui"] = { en = "Windows", ja = "ウィンドウ" },
  ["marks.kind.item"] = { en = "Items", ja = "アイテム" },
  ["marks.kind.spell"] = { en = "Spells", ja = "呪文" },
  ["known.title"] = { en = "Known words", ja = "既知の単語" },
  ["known.explain"] = { en = "Paste words split by commas, spaces, tabs or new lines, then press Import.",
    ja = "単語をコンマ・スペース・タブ・改行で区切って貼り付け、「取り込む」を押してください。" },
  ["known.paste"] = { en = "Paste words here", ja = "ここに単語を貼り付け" },
  ["known.missing"] = { en = "Not found in the game's text", ja = "ゲームの文章に見つからなかった単語" },
  ["known.exported"] = { en = "Your statuses, to copy", ja = "あなたの習得状況（コピー用）" },
  ["known.import"] = { en = "Import", ja = "取り込む" },
  ["known.export"] = { en = "Export", ja = "書き出す" },
  ["known.language"] = { en = "Words in", ja = "単語の言語" },
  ["known.language.ja"] = { en = "Japanese", ja = "日本語" },
  ["known.language.en"] = { en = "English", ja = "英語" },
  ["known.as"] = { en = "Mark as", ja = "状態" },
  -- one line in the window: kept short enough never to wrap
  ["known.last"] = { en = "Last import: %s marked, %s already marked, %s left as set, %s not in the game.",
    ja = "前回の取り込み：追加 %s・済み %s・手動のまま %s・ゲームにない %s" },
  -- the chat tools (docs/systems/chat-tools.md): the settings section, the copy box, the phrase book and its
  -- topics, the player's own chat words
  ["section.chat"] = { en = "Chat", ja = "チャット" },
  ["chat.explain"] = {
    en = "Point at a word in chat for its card. Click the small icon on a chat line to copy it. The small "
      .. "button by the chat window opens the phrase book: a phrase is sent in English with a dot in front, and "
      .. "anyone with this addon reads it in their own language.",
    ja = "チャットの単語にマウスを置くと単語カードが出ます。行の小さなアイコンでその行をコピーできます。"
      .. "「文」ボタンで定型文を開きます。定型文は点を付けた英語で送られ、このアドオンを使う人には"
      .. "自分の言語で表示されます。" },
  ["chat.words.open"] = { en = "My chat words", ja = "自分のチャット単語" },
  ["chat.book.open"] = { en = "Open the phrase book", ja = "定型文を開く" },
  ["chat.copy.title"] = { en = "Copy", ja = "コピー" },
  ["chat.copy.tip"] = { en = "Copy this line", ja = "この行をコピー" },
  ["chat.copy.how"] = { en = "Press Ctrl+C (Mac: Cmd+C) to copy, Esc to close.",
    ja = "Ctrl+C（Mac は Cmd+C）でコピー、Esc で閉じます。" },
  ["chat.book.title"] = { en = "Phrase book", ja = "定型文" },
  ["chat.book.how"] = { en = "Click a phrase, then press Enter to send it.",
    ja = "定型文をクリックして、Enter で送信します。" },
  ["chat.topic.greetings"] = { en = "Greetings", ja = "挨拶" },
  ["chat.topic.group"] = { en = "Group", ja = "パーティ" },
  ["chat.topic.combat"] = { en = "Combat", ja = "戦闘" },
  ["chat.topic.dungeon"] = { en = "Dungeon", ja = "ダンジョン" },
  ["chat.topic.loot"] = { en = "Loot", ja = "戦利品" },
  ["chat.topic.trade"] = { en = "Trade", ja = "取引" },
  ["chat.topic.guild"] = { en = "Guild", ja = "ギルド" },
  ["chat.topic.travel"] = { en = "Travel", ja = "移動" },
  ["chat.topic.answers"] = { en = "Answers", ja = "返事" },
  ["chat.words.title"] = { en = "My chat words", ja = "自分のチャット単語" },
  ["chat.words.explain"] = {
    en = "Words you add here take a card in chat, before every word the addon ships. They stay on this account.",
    ja = "ここに追加した単語は、アドオンの単語より先にチャットでカードが出ます。このアカウントにだけ保存されます。" },
  ["chat.words.ja"] = { en = "A Japanese word", ja = "日本語の単語" },
  ["chat.words.en"] = { en = "An English word", ja = "英語の単語" },
  ["chat.words.word"] = { en = "Word", ja = "単語" },
  ["chat.words.reading"] = { en = "Reading", ja = "読み" },
  ["chat.words.meaning"] = { en = "Meaning", ja = "意味" },
  ["chat.words.japanese"] = { en = "Its Japanese", ja = "日本語" },
  ["chat.words.add"] = { en = "Add", ja = "追加" },
  ["chat.words.remove"] = { en = "Remove", ja = "削除" },
  ["chat.words.removeOne"] = { en = "Remove %s", ja = "%sを削除" },
  ["chat.words.empty"] = { en = "No words of your own yet.", ja = "自分の単語はまだありません。" },
  ["chat.words.refused"] = {
    en = "Not added. A Japanese word is Japanese only, up to 12 characters; an English word is one word.",
    ja = "追加できません。日本語の単語は日本語だけで12文字まで、英語の単語は1語だけです。" },
  -- studying the word list (UI/StudyWindow): the settings section, the tab, the card
  ["section.study"] = { en = "Study", ja = "学習" },
  ["study.explain"] = {
    en = "Study your saved words in game, one card at a time. Again or Good decides when a word comes back.",
    ja = "保存した単語をゲーム内で1枚ずつ学習します。「もう一度」か「正解」で次に出る時期が決まります。",
  },
  ["study.status"] = { en = "%s due, %s new words left today", ja = "復習：%s語、今日の新しい単語：あと%s語" },
  ["study.open"] = { en = "Open the study card", ja = "学習カードを開く" },
  ["study.title"] = { en = "Study", ja = "学習" },
  ["study.tab"] = { en = "%s due", ja = "%s語" },
  ["study.collapse"] = { en = "Collapse", ja = "たたむ" },
  ["study.sound"] = { en = "Card sounds: on / off", ja = "カードの音：オン／オフ" },
  ["study.footer"] = { en = "%s due, %s new", ja = "復習%s・新規%s" },
  ["study.show"] = { en = "Show answer", ja = "答えを見る" },
  ["study.voice"] = { en = "Play the sentence: play / stop", ja = "文を読み上げる：再生／停止" },
  ["study.voice.missing"] = { en = "The voice pack has no recording of this line.",
    ja = "ボイスパックにこの文の録音がありません。" },
  ["study.voice.stale"] = { en = "The recording is older than this line's Japanese. Update the voice packs.",
    ja = "録音がこの文の日本語より古いです。ボイスパックを更新してください。" },
  ["study.voice.notfound"] = { en = "This sentence is not found in its line's recording.",
    ja = "この文は元の文章の録音に見つかりません。" },
  ["study.voice.untimed"] = { en = "This voice pack cannot play this sentence on its own.",
    ja = "このボイスパックではこの文だけを再生できません。" },
  ["study.again"] = { en = "Again", ja = "もう一度" },
  ["study.good"] = { en = "Good", ja = "正解" },
  ["study.lemma"] = { en = "Dictionary form: %s", ja = "辞書形：%s" },
  ["study.done"] = { en = "Nothing due.", ja = "復習する単語はありません。" },
  ["study.nextIn"] = { en = "The next word comes in %s min.", ja = "次の単語まで%s分。" },
  ["study.nextAt"] = { en = "The next word comes at %s.", ja = "次の単語は%sに出ます。" },
  ["study.nextOn"] = { en = "The next word comes on %s.", ja = "次の単語は%sに出ます。" },
  ["study.tomorrow"] = { en = "Today's new words are done. Come back tomorrow.",
    ja = "今日の新しい単語は終わりました。また明日。" },
  ["study.empty"] = { en = "Save more words to study them here.", ja = "単語を保存すると、ここで学習できます。" },
  ["minimap.study"] = { en = "Study words (%s due)", ja = "単語を学習（%s）" },
  ["minimap.phrases"] = { en = "Phrase book", ja = "定型文" },
  ["section.slash"] = { en = "Slash commands", ja = "スラッシュコマンド" },

  ["toggleKey"] = { en = "Turn translation on / off", ja = "翻訳のオン・オフ切り替え" },
  ["key.notSet"] = { en = "Not set", ja = "未設定" },
  -- the names on the client's Keybindings page (UI/BindingNames)
  ["binding.toggle"] = { en = "Toggle translation", ja = "翻訳のオン／オフ" },
  -- hidden (Bindings.xml hidden="true"); the name explains itself if a client lists it anyway (ADR-018)
  ["binding.reveal"] = { en = "Hold to show the other language (set in WoW Forever Japanese settings)",
    ja = "押している間、もう一方の言語を表示（WoW Forever Japaneseの設定で変更）" },
  ["binding.study"] = { en = "Study words: open / collapse the card", ja = "単語学習：カードを開く／たたむ" },
  ["binding.voicePause"] = { en = "Voice: pause / resume / play again", ja = "音声：一時停止／再開／もう一度再生" },
  ["binding.voiceReplay"] = { en = "Voice: play the line again", ja = "音声：もう一度再生" },
  ["binding.freezeTooltip"] = { en = "Freeze the tooltip (word cards)", ja = "ツールチップを固定（単語カード）" },

  ["button.capture"] = { en = "Change", ja = "変更" },
  ["button.capturing"] = { en = "Press a key", ja = "キーを押す" },
  ["button.setKey"] = { en = "Set key", ja = "キーを設定" },
  ["button.unbind"] = { en = "Unbind", ja = "解除" },
  ["button.replace"] = { en = "Replace", ja = "置き換える" },
  ["button.settings"] = { en = "Settings", ja = "設定" },

  ["warn.takeover"] = {
    en = "%s is used for \"%s\". While this addon is loaded, %s shows English instead.",
    ja = "%s は「%s」に割り当てられています。このアドオンが有効な間は、%s で英語が表示されます。",
  },
  ["warn.takeover.en"] = {
    en = "%s is used for \"%s\". While this addon is loaded, %s shows Japanese instead.",
    ja = "%s は「%s」に割り当てられています。このアドオンが有効な間は、%s で日本語が表示されます。",
  },
  ["warn.toggleConflict"] = {
    en = "%s is already the key for turning translation on / off.",
    ja = "%s はすでに翻訳のオン・オフ切り替えに使われています。",
  },
  ["warn.revealConflict"] = {
    en = "%s is already the key for showing English.",
    ja = "%s はすでに英語表示のキーに使われています。",
  },
  ["warn.revealConflict.en"] = {
    en = "%s is already the key for showing Japanese.",
    ja = "%s はすでに日本語表示のキーに使われています。",
  },
  ["warn.bindReplace"] = { en = "%s is used for \"%s\". Replace it?", ja = "%s は「%s」に割り当てられています。置き換えますか？" },
  ["warn.combat"] = { en = "Keys can't be changed in combat.", ja = "戦闘中はキーを変更できません。" },
  ["warn.afterCombat"] = { en = "%s takes effect after combat.", ja = "%s は戦闘終了後に有効になります。" },
  ["warn.addonChanges"] = {
    en = "Apply or cancel your AddOn changes first.",
    ja = "先にアドオンの変更を適用またはキャンセルしてください。",
  },

  ["collector.explain"] = {
    en = "The addon notes English it has no translation for. Nothing leaves your computer unless you send it.",
    ja = "翻訳がない英語テキストを記録します。自分で送らない限り、どこにも送信されません。",
  },
  ["collector.status"] = { en = "Status", ja = "状態" },
  -- the status line in the page's language (the slash command keeps Collector.describe's English)
  ["collector.statusLine"] = { en = "%s · %s entries · %s of %s", ja = "%s・%s件・%s / %s" },
  ["collector.on"] = { en = "on", ja = "オン" },
  ["collector.off"] = { en = "off", ja = "オフ" },
  ["collector.full"] = { en = "full", ja = "上限に達しました" },
  ["collector.paused"] = { en = "paused (file from a newer version)", ja = "一時停止（新しいバージョンのファイル）" },
  ["collector.errors"] = { en = "%s errors", ja = "エラー%s件" },
  ["collector.path"] = {
    en = "Too long to paste? Zip this file and attach it to the same issue:",
    ja = "貼り付けられない長さなら、このファイルを zip にして同じ Issue に添付：",
  },
  ["collector.steps"] = {
    en = "Click Send English. The window that opens walks you through it.",
    ja = "「英語を送る」をクリックすると、開いたウィンドウに手順が出ます。",
  },
  ["collector.send"] = { en = "Send English", ja = "英語を送る" },
  ["send.title"] = { en = "Send collected English", ja = "記録した英語を送る" },
  ["send.summary.empty"] = {
    en = "Nothing new to send. /wfj collector send all sends every line again.",
    ja = "新しく送るものはありません。/wfj collector send all ですべての行をもう一度送れます。",
  },
  ["send.summary.unavailable"] = {
    en = "This game client cannot pack the text, so the saved file goes with the issue instead.",
    ja = "このゲームクライアントでは文字列にまとめられないため、代わりに保存ファイルを Issue に添付します。",
  },
  ["send.summary.readonly"] = {
    en = "The saved file is from a newer version of the addon. Update the addon to send it.",
    ja = "保存ファイルは新しいバージョンのアドオンのものです。送るにはアドオンを更新してください。",
  },
  ["send.summary"] = {
    en = "%s lines to send in one issue (%s already in Japanese, left out).",
    ja = "1つの Issue で %s 行を送ります（日本語訳がある %s 行は除きます）。",
  },
  ["send.step1"] = {
    en = "1. Copy this link (click it, then Ctrl+C) and open it in your web browser:",
    ja = "1. このリンクをコピーして（クリックして Ctrl+C）、ブラウザで開きます：",
  },
  ["send.step2.link"] = { en = "2. The form opens filled in.", ja = "2. 入力済みのフォームが開きます。" },
  ["send.step2.paste"] = {
    en = "2. Copy this text too (click it, then Ctrl+C) and paste it into the form:",
    ja = "2. この文字列もコピーして（クリックして Ctrl+C）、フォームに貼り付けます：",
  },
  ["send.step2.file"] = {
    en = "2. Zip this file and drag it into the form (/reload first saves it):",
    ja = "2. このファイルを zip にしてフォームにドラッグします（先に /reload で保存）：",
  },
  ["send.step3"] = { en = "3. Submit the issue on GitHub.", ja = "3. GitHub で Issue を送信します。" },
  ["send.step4"] = { en = "4. Then click:", ja = "4. 送信したらクリック：" },
  ["send.sent"] = { en = "I sent it", ja = "送信しました" },
  ["send.later"] = {
    en = "%s new lines are not in the file yet: /reload, then open this again.",
    ja = "新しい %s 行はまだファイルにありません。/reload してから開き直してください。",
  },
  ["send.markedFull"] = {
    en = "%s lines marked as sent. Full: Clear collected English makes room.",
    ja = "%s 行を送信済みにしました。上限です。「記録した英語を消去」で空きを作れます。",
  },
  ["send.marked"] = {
    en = "%s lines marked as sent. The next send holds only new lines.",
    ja = "%s 行を送信済みにしました。次回は新しい行だけを送ります。",
  },
  -- the report window (UI/ReportWindow): a bug or an idea; its link and I sent it reuse send.step1 / step4 / sent
  ["report.title"] = { en = "Report a bug or an idea", ja = "不具合・提案を送る" },
  ["report.bug"] = { en = "Bug", ja = "不具合" },
  ["report.idea"] = { en = "Idea", ja = "提案" },
  ["report.summary.errors"] = {
    en = "%s new Lua errors from this addon go with the report.",
    ja = "このアドオンの新しい Lua エラー %s 件を報告に含めます。",
  },
  ["report.summary.none"] = {
    en = "No new Lua errors from this addon. Build and version go with it.",
    ja = "新しい Lua エラーはありません。ビルドとバージョンを送ります。",
  },
  ["report.summary.other"] = {
    en = "Another addon (BugSack or similar) catches Lua errors: paste ours from it.",
    ja = "別のアドオン（BugSack など）がエラーを取得中。そこから貼り付けてください。",
  },
  ["report.summary.idea"] = {
    en = "Ideas and code changes go to GitHub.",
    ja = "提案やコードの変更は GitHub に送ります。",
  },
  ["report.step2.link"] = {
    en = "2. The form opens with build, version and errors filled in.",
    ja = "2. ビルド・バージョン・エラーが入力済みのフォームが開きます。",
  },
  ["report.step2.paste"] = {
    en = "2. Copy this text (click, Ctrl+C) into the form's Lua errors box:",
    ja = "2. この文字列をコピーして、フォームの Lua エラー欄に貼り付けます：",
  },
  ["report.step3"] = {
    en = "3. Write what happened, then submit the issue on GitHub.",
    ja = "3. 起きたことを書いて、GitHub で Issue を送信します。",
  },
  ["report.idea.step2"] = {
    en = "2. Write your idea, then submit the issue on GitHub.",
    ja = "2. 提案を書いて、GitHub で Issue を送信します。",
  },
  ["report.marked"] = {
    en = "%s errors marked as sent. The next report holds only new ones.",
    ja = "%s 件を送信済みにしました。次回は新しいエラーだけを送ります。",
  },
  ["about.bug"] = {
    en = "Something broken, or an idea?",
    ja = "不具合や提案はこちらから。",
  },
  ["button.reportBug"] = { en = "Report a bug or idea", ja = "不具合・提案を報告" },
  ["collector.clear"] = { en = "Clear collected English", ja = "記録した英語を消去" },
  ["collector.confirm"] = { en = "Click again to clear %s entries", ja = "もう一度クリックで%s件を消去" },
  ["collector.cleared"] = { en = "Cleared %s entries", ja = "%s件を消去しました" },

  ["about.open"] = {
    en = "Open these settings any time with /wfj config.",
    ja = "この設定は /wfj config でいつでも開けます。",
  },
  -- %s: the reveal key's name ("Alt", "Mouse Button 4")
  ["about.hold"] = {
    en = "Hold %s to see the game's own English; let go to return to Japanese.",
    ja = "%sを押している間はゲーム本来の英語を表示し、離すと日本語に戻ります。",
  },
  ["about.hold.en"] = {
    en = "Hold %s to see the Japanese; let go to return to the game's own English.",
    ja = "%sを押している間は日本語を表示し、離すとゲーム本来の英語に戻ります。",
  },
  ["about.readings"] = {
    en = "Point at a word in a quest or NPC window to see its card. Save it with %s.",
    ja = "クエストやNPCの画面で単語にカーソルを合わせるとカードが出ます。%sで保存できます。",
  },
  ["about.readings.off"] = {
    en = "Point at a word in a quest or NPC window to see its card. To save words, turn on the save click under Words.",
    ja = "クエストやNPCの画面で単語にカーソルを合わせるとカードが出ます。保存するには単語帳の設定で保存の操作をオンにします。",
  },
  -- the About page's voice line (UI/Options aboutVoice); %s: the packs that loaded, in the line's language
  ["about.voice.none"] = {
    en = "Japanese voice: not installed. It is a free separate download:",
    ja = "日本語音声：未インストール。無料で別にダウンロードできます：",
  },
  ["about.voice.loaded"] = { en = "Japanese voice: %s", ja = "日本語音声：%s" },
  -- %s, %s: the two markers as they show (WFJ.MARKER.stale, .missing)
  ["about.markers"] = {
    en = "%s  the English changed after translation.\n%s  this line has no translation yet.",
    ja = "%s　翻訳後に英語が変わった行です。\n%s　まだ翻訳がない行です。",
  },
  -- the line under a page title: version, memory, how much data ships
  ["header.data"] = { en = "data: %s quests · %s items · %s spells · %s UI strings",
    ja = "データ：クエスト %s・アイテム %s・呪文 %s・UI文字列 %s" },
  ["header.noData"] = { en = "data: none", ja = "データ：なし" },
  ["header.noMemory"] = { en = "memory n/a", ja = "メモリ不明" },

  -- the fix window (UI/FixWindow) and the About page's way into it
  ["about.fix"] = {
    en = "A wrong or awkward translation?",
    ja = "翻訳の間違いや不自然な文はこちらから。",
  },
  ["button.reportLine"] = { en = "Report a line", ja = "翻訳を報告" },
  ["fix.title"] = { en = "Report a translation", ja = "翻訳の報告" },
  ["fix.tab.recent"] = { en = "Translations", ja = "翻訳" },
  ["fix.tab.pending"] = { en = "Pending (%s)", ja = "送信待ち（%s）" },
  ["fix.tab.copy"] = { en = "Send report", ja = "報告を送る" },
  ["fix.recent.explain"] = {
    en = "Lines shown this session, newest first. Click the one to report.",
    ja = "このセッションで表示された行（新しい順）。報告する行をクリックしてください。",
  },
  ["fix.filter.story"] = { en = "Quests & NPCs", ja = "クエスト・会話" },
  ["fix.filter.tooltips"] = { en = "Tooltips", ja = "ツールチップ" },
  ["fix.filter.windows"] = { en = "Windows", ja = "画面の文字" },
  ["fix.filter.all"] = { en = "All", ja = "すべて" },
  ["fix.recent.empty"] = {
    en = "Nothing yet. Read some quest or NPC text, then open this again.",
    ja = "まだありません。クエストやNPCの文章を読んでから、もう一度開いてください。",
  },
  ["fix.edit.reason"] = { en = "What is wrong?", ja = "どこがおかしいですか？" },
  ["fix.edit.note"] = { en = "Note (optional)", ja = "メモ（任意）" },
  ["fix.edit.ja"] = { en = "The line. Rewrite it if you like (optional)", ja = "この文です。直せる場合は書き換えてください（任意）" },
  ["reason.wrong"] = { en = "Wrong meaning", ja = "意味が違う" },
  ["reason.awkward"] = { en = "Awkward / unnatural", ja = "不自然な日本語" },
  ["reason.typo"] = { en = "Typo / broken text", ja = "誤字・表示の崩れ" },
  ["reason.name"] = { en = "A name was changed", ja = "名前が変えられている" },
  ["reason.other"] = { en = "Other", ja = "その他" },
  ["button.saveFix"] = { en = "Save", ja = "保存" },
  ["button.back"] = { en = "Back", ja = "戻る" },
  ["button.delete"] = { en = "Delete", ja = "削除" },
  ["button.clearSent"] = { en = "Clear sent reports", ja = "送信済みの報告を消去" },
  ["fix.saved"] = { en = "Saved. Send it from Send report.", ja = "保存しました。「報告を送る」から送れます。" },
  ["fix.unavailable"] = {
    en = "Saving is unavailable: the addon's saved settings did not load. Try /reload.",
    ja = "保存できません：アドオンの保存設定が読み込まれていません。/reload をお試しください。",
  },
  ["fix.noReason"] = { en = "Pick what is wrong first.", ja = "先に、どこがおかしいかを選んでください。" },
  ["fix.exists"] = {
    en = "This line is already saved. Click again to replace it.",
    ja = "この行は保存済みです。もう一度クリックすると置き換えます。",
  },
  ["fix.full"] = {
    en = "%s reports are waiting. Send them and clear them first.",
    ja = "%s件の報告が送信待ちです。先に送って消去してください。",
  },
  ["fix.tooLong"] = { en = "The note or your version is too long.", ja = "メモまたは書き換えた文が長すぎます。" },
  ["fix.deleted"] = { en = "Deleted.", ja = "削除しました。" },
  ["fix.pending.explain"] = {
    en = "Saved reports, kept until you clear them. Click one to change or delete it.",
    ja = "保存した報告（消去するまで残ります）。クリックすると変更・削除できます。",
  },
  ["fix.pending.empty"] = { en = "Nothing saved yet.", ja = "保存された報告はありません。" },
  ["fix.copy.step1"] = {
    en = "1. Open the report form: click the address, Ctrl+C, paste it into your browser.",
    ja = "1. 報告フォームを開く：アドレスをクリックしてCtrl+C、ブラウザに貼り付けます。",
  },
  ["fix.copy.step2"] = {
    en = "2. Copy the report: click it (it selects itself), then Ctrl+C.",
    ja = "2. 報告をコピー：クリックすると全体が選択されます。Ctrl+Cでコピーします。",
  },
  ["fix.copy.step3"] = {
    en = "3. Paste the report into the form's Report box and submit it.",
    ja = "3. フォームの「Report」欄に貼り付けて送信します。",
  },
  ["fix.copy.step4"] = {
    en = "4. Sent? Clear the reports you sent:",
    ja = "4. 送信したら、送った報告を消去します：",
  },
  ["fix.copy.empty"] = {
    en = "Nothing to send yet. In Translations, click a line, choose what is wrong and click Save.",
    ja = "まだ送る報告がありません。「翻訳」で行をクリックし、どこがおかしいかを選んで「保存」を押してください。",
  },
  ["fix.clear.confirm"] = { en = "Click again to clear %s reports", ja = "もう一度クリックで%s件を消去" },
  ["fix.cleared"] = { en = "Cleared %s reports", ja = "%s件を消去しました" },
  ["type.quest"] = { en = "Quest", ja = "クエスト" },
  ["type.gossip"] = { en = "NPC talk", ja = "NPCの会話" },
  ["type.item"] = { en = "Item", ja = "アイテム" },
  ["type.spell"] = { en = "Spell", ja = "呪文" },
  ["type.book"] = { en = "Book", ja = "本" },
  ["type.ui"] = { en = "Window text", ja = "画面の文字" },
  ["type.objective"] = { en = "Objective", ja = "目標" },
  ["type.area"] = { en = "Area objective", ja = "地域の目標" },
  ["minimap.tip"] = {
    en = "Left-click: report a line · Right-click: menu",
    ja = "左クリック：翻訳を報告 ・ 右クリック：メニュー",
  },
  ["minimap.enabled"] = { en = "Translation on", ja = "翻訳オン" },
  ["minimap.hide"] = { en = "Hide this button", ja = "このボタンを隠す" },
  ["reminder.title"] = { en = "Untranslated English", ja = "未翻訳の英語" },
  ["reminder.saved"] = { en = "While you played, the addon collected %s English lines it has no translation for.",
    ja = "プレイ中に、まだ翻訳のない英語を%s行集めました。" },
  ["reminder.ask"] = { en = "Send them in and they will be translated in a future update.",
    ja = "送っていただければ、今後のアップデートで翻訳されます。" },
  ["reminder.send"] = { en = "Send English", ja = "英語を送る" },
  ["reminder.later"] = { en = "Later", ja = "あとで" },
  ["reminder.stop"] = { en = "Don't remind me again", ja = "今後は知らせない" },
  -- the intro window a first install shows once (UI/IntroWindow): a Japanese block above an English one, each point
  -- short enough for one line in its block; %s in intro.hold is the reveal key's name
  ["intro.lead"] = { en = "Quest text, NPC talk and tooltips now show in Japanese.",
    ja = "クエスト、NPCの会話、ツールチップを日本語で表示します。" },
  ["intro.hold"] = { en = "Hold %s to see the game's English.", ja = "%sを押している間は、ゲームの英語を表示します。" },
  ["intro.readings"] = { en = "Point at a Japanese word to see its reading.",
    ja = "日本語の単語にカーソルを合わせると、読み方が出ます。" },
  ["intro.words"] = { en = "Save a highlighted word to your word list with %s; /wfj study quizzes you on it.",
    ja = "ハイライトした単語は%sで単語帳に保存でき、/wfj study で学習できます。" },
  -- %s is the key bound to the frozen tooltip; the second wording stands in while the binding has no key
  ["intro.freeze"] = { en = "Press %s on a tooltip to freeze it, then point at its words.",
    ja = "ツールチップが出ているときに%sを押すと固定され、中の単語も指せます。" },
  ["intro.freeze.unset"] = { en = "Set the Freeze the tooltip key under Keybindings to read a tooltip's words.",
    ja = "「キー割り当て」でツールチップ固定のキーを決めると、ツールチップの単語も読めます。" },
  ["intro.minimap"] = { en = "Minimap button: left-click to report a line, right-click for the menu.",
    ja = "ミニマップのボタン：左クリックで翻訳の報告、右クリックでメニュー。" },
  -- the voice section under both blocks, shown only while no voice pack has loaded
  ["intro.voiceTitle"] = { en = "Japanese voice", ja = "日本語音声" },
  ["intro.voice"] = { en = "Get WoW Forever Japanese Voice free to hear the Japanese read aloud.",
    ja = "無料の「WoW Forever Japanese Voice」で、日本語を読み上げます。" },
  ["intro.close"] = { en = "Start", ja = "始める" },
  -- the tour after the question: Next, each page's heading (the first page's is worded for the direction), and
  -- the points of the pages on saved words, word status, the frozen tooltip, chat and the rest
  ["intro.next"] = { en = "Next", ja = "次へ" },
  ["intro.tour.start"] = { en = "Reading the game in Japanese", ja = "ゲームを日本語で読む" },
  ["intro.tour.start.en"] = { en = "The game in English, Japanese one key away", ja = "英語のまま、キー1つで日本語" },
  ["intro.tour.cards"] = { en = "Word cards and your word list", ja = "単語カードと単語帳" },
  ["intro.tour.status"] = { en = "Know your words", ja = "知っている単語が分かる" },
  ["intro.tour.freeze"] = { en = "Read a tooltip", ja = "ツールチップを読む" },
  ["intro.tour.chat"] = { en = "Chat tools", ja = "チャットの補助" },
  ["intro.tour.more"] = { en = "More", ja = "そのほか" },
  ["intro.export"] = { en = "The Words settings page exports your list for Anki or a spreadsheet.",
    ja = "設定の「単語帳」ページから、Ankiや表計算ソフト用に書き出せます。" },
  -- each point is short enough to stay on one line in the window
  ["intro.status.click"] = { en = "Shift+click a word to mark it Unknown, Learning or Known.",
    ja = "Shift+クリックで、単語を「未知・学習中・既知」に切り替えます。" },
  ["intro.status.marks"] = {
    en = "Unknown words are underlined; common ones worth learning next are highlighted green.",
    ja = "知らない単語には下線、次に覚えたい頻出の単語には緑のハイライトが付きます。" },
  ["intro.status.import"] = { en = "Type /wfj known to paste a word list from Anki or another tool.",
    ja = "/wfj known で、Ankiなどの単語リストを取り込めます。" },
  ["intro.freeze.close"] = { en = "Esc or the same key closes the copy.", ja = "Escか同じキーで閉じます。" },
  ["intro.chat.cards"] = { en = "Point at a word in chat for its card.",
    ja = "チャットの単語にカーソルを合わせると、単語カードが出ます。" },
  ["intro.chat.copy"] = { en = "The small icon on a chat line copies it, ready to paste into a translator.",
    ja = "行の小さなアイコンでコピーして、翻訳サービスに貼り付けられます。" },
  ["intro.chat.phrases"] = {
    en = "The phrase button by the chat window opens phrases that players with this addon read in their language.",
    ja = "「文」ボタンの定型文は、このアドオンを使う相手には相手の言語で表示されます。" },
  ["intro.more.names"] = { en = "Names can show in Japanese: a choice on the first page and in the settings.",
    ja = "名前を日本語で表示できます。最初のページか設定で選べます。" },
  ["intro.more.report"] = { en = "Found wrong or odd Japanese? Report the line from the minimap button.",
    ja = "おかしな日本語を見つけたら、ミニマップのボタンからその行を報告できます。" },
  -- the purpose question the intro opens with, and the lines that change with the answer
  ["intro.ask"] = { en = "What are you here for?", ja = "どのように使いますか？" },
  ["intro.pick.ja"] = { en = "Study Japanese", ja = "日本語を学ぶ" },
  ["intro.pick.en"] = { en = "Study English", ja = "英語を学ぶ" },
  ["intro.pick.play"] = { en = "Just play", ja = "日本語で遊ぶ" },
  ["intro.back"] = { en = "Back", ja = "戻る" },
  ["intro.confirm"] = { en = "Confirm", ja = "決定" },
  -- under the three choices: what the one selected does, before it is confirmed. One point per line ("\n"): the
  -- window shows them as two lists side by side, Japanese and English
  ["intro.about.ja"] = {
    en = "Game text in Japanese\nHold the key for English\nWord cards and study: on",
    ja = "ゲームを日本語で表示\nキーを押している間は英語\n単語カードと学習：あり",
  },
  ["intro.about.en"] = {
    en = "Game text stays in English\nHold the key for Japanese\nEnglish word cards and study: on",
    ja = "ゲームは英語のまま\nキーを押している間は日本語\n英単語のカードと学習：あり",
  },
  ["intro.about.play"] = {
    en = "Game text in Japanese\nHold the key for English\nWord cards and study: off",
    ja = "ゲームを日本語で表示\nキーを押している間は英語\n単語カードと学習：なし",
  },
  ["intro.later"] = { en = "You can change this later in the settings.", ja = "あとで設定から変更できます。" },
  ["intro.lead.en"] = { en = "The game stays in English, with Japanese one key away.",
    ja = "ゲームは英語のまま、キーひとつで日本語を表示します。" },
  ["intro.hold.en"] = { en = "Hold %s to see the Japanese.", ja = "%sを押している間は、日本語を表示します。" },
  ["intro.readings.en"] = { en = "Point at an English word to see its Japanese word and how to say it.",
    ja = "英語の単語にカーソルを合わせると、日本語の意味と発音が出ます。" },
  ["minimap.words"] = { en = "Export words (%s)", ja = "単語帳を書き出す（%s）" },
  ["minimap.sendEnglish"] = { en = "Send collected English (%s)", ja = "集めた英語を送る（%s）" },
  ["minimap.version"] = { en = "Version %s", ja = "バージョン %s" },
  ["minimap.collected"] = { en = "The collector has %s lines we need. Right-click to send them.",
    ja = "収集した英語のうち%s行が翻訳に必要です。右クリックで送れます。" },
}

-- Slash reference on the About page (English: it is the literal grammar, like the chat output).
-- Every top-level verb of UI/Slash and every debug sub-verb (optionstext_spec checks the list against it).
Text.SLASH = {
  "/wfj  (status)  ·  /wfj on | off | toggle  ·  /wfj version",
  "/wfj modifier <key>  (alt, lalt, button4, q …)",
  "/wfj togglekey [<key> | none]  (f5, ctrl-j …)",
  "/wfj area quests off  ·  /wfj marker missing on",
  "/wfj readings [on | off]  ·  /wfj glosses [on | off]",
  "/wfj config [words | voice | collector | about]  ·  /wfj fix  (report a line)",
  "/wfj bug  (report a bug or an idea)  ·  /wfj words  (the saved word list)",
  "/wfj known  (the words you know)  ·  /wfj panel reset  (the voice panel back in place)",
  "/wfj study [reset]  (study your saved words; reset puts the card back)",
  "/wfj phrases  (the phrase book)  ·  /wfj chatwords  (your own chat words)",
  "/wfj collector [on | off | status | path | clear | send [all]]",
  "/wfj intro  (the welcome window)",
}
-- The diagnostic verbs: part of the grammar, left off the About page.
Text.SLASH_DEBUG = {
  "/wfj log [<n>]  (the problem log)",
  "/wfj perf [<n> | reset | off | on]  (the addon's slowest passes)",
  "/wfj debug [hash | quest <id> | item <id> | spell <id>]",
  "/wfj debug [gossip | book | objective | fonts | ui [scan]]",
  "/wfj debug tooltip [on | off]  (record spell / item tooltip passes)",
}

-- the translation-report issue form the fix window's report is pasted into
Text.FIX_URL = "https://github.com/zyaga/wow-forever-japanese/issues/new?template=translation-report.yml"

-- A line naming the save click as set now ("Ctrl+click"), in both languages; its ".off" wording when it is off.
function Text.withSaveClick(key)
  local c = WFJ.Settings and WFJ.Settings.get("words.saveClick") or "ctrl"
  if c == "off" then return Text.get(key .. ".off") end
  local d = WFJ.Settings and WFJ.Settings.definition("words.saveClick")
  return Text.get(key, d and d.choiceText and d.choiceText[c] or "Ctrl+click")
end

-- The key of a line that says what the held key shows: its ".en" wording while English shows first.
function Text.directed(key)
  local other = key .. ".en"
  return WFJ.State.direction == "en" and Text.T[other] and other or key
end

-- → en, ja; a missing key raises (a typo must fail the spec, not ship a blank).
function Text.get(key, ...)
  local t = Text.T[key]
  assert(t, "OptionsText: no copy for " .. tostring(key))
  if select("#", ...) == 0 then return t.en, t.ja end
  return t.en:format(...), t.ja:format(...)
end
