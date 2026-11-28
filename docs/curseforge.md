# CurseForge description

The text of the addon's CurseForge project page. It is the README condensed; when one changes, change the other.
Paste everything under "Description" into the project's description with the editor set to Markdown. The
`<span style="color:…">` tags are the editor's own colour syntax. The page has no pictures (the maintainer
prefers it as text), apart from the Ko-fi button, which is Ko-fi's own image and links to the support page.

- **Project name:** WoW Forever Japanese (日本語化)
- **Summary:** Play WoW Forever in Japanese: quests, NPC dialogue, tooltips and menus, with the English one
  key away.
- **Categories:** Quests & Leveling; also Tooltip, Chat & Communication, Miscellaneous.

## Description

<span style="color:#E8C77E;">**日本語の説明は下にあります。**</span>

**WoW Forever Japanese** shows World of Warcraft: Forever in Japanese. The game's own <span style="color:#8CB8E8;">English</span> is always one key away: hold <span style="color:#E0605A;">**Alt**</span> and it comes back, let go and the Japanese returns. It is for players who read Japanese, and for learners who want to play in it.

<span style="color:#E8C77E;">**New: Japanese voice.**</span> With the free voice download it also reads its Japanese aloud: over 14,000 quest texts, NPC lines and book pages, each NPC in a voice modelled on its own voice in the game.

**Website:** https://foreverjapanese.com (screenshots and a short guide to how it works).

**Discord:** https://foreverjapanese.com/discord (help, bug reports, translation fixes and chat, in English or Japanese).

[![Support me on Ko-fi](https://ko-fi.com/img/githubbutton_sm.svg)](https://foreverjapanese.com/support)

### <span style="color:#E8C77E;">What it translates</span>

- **Quests:** the quest window, the quest log and the objective lines in the tracker.
- **NPC dialogue:** the talk window, speech bubbles, NPC lines in chat and boss emotes.
- **Books, letters and plaques.**
- **Item and spell tooltips**, and buff and debuff text, with the game's live numbers filled in.
- **The interface:** windows, labels, menus, popups and messages.

In numbers: **5,850** quests, **11,872** NPC dialogue lines, **923** book pages, **209** letter pages, **11,259** item tooltips, **20,360** spell tooltips, **16,232** UI.

Names of people, places, creatures, items and spells, and quest titles, show the way you choose. The welcome window asks: **English names**, so you can still talk with other players, read guides and search by name, or **Japanese names**, which shows them in katakana. You can change it in the settings.

### <span style="color:#E8C77E;">Popup dictionary</span>

Point at a Japanese word in quest text, NPC dialogue, a book page or a window label, and a small popup shows its reading, its dictionary form and a short English meaning of the word as that sentence uses it. Nothing is drawn until the pointer is on a word.

**Tooltips too.** While a tooltip shows, press **Ctrl+F** and a copy stays in the same place. Move the mouse onto it and point at any Japanese word: item and spell descriptions have their words' readings and meanings. The key again or Esc closes it. Ctrl+F is set once, only when nothing else uses that key, and can be changed under Keybindings.

### <span style="color:#E8C77E;">Word list</span>

While the popup shows a word, **Ctrl+click** it to save it with its reading, meaning and the sentence it came from. The list stays from one session to the next and is shared by your characters. Type `/wfj words` to copy the whole list as text for Anki, a spreadsheet or a text file: the word and its sentence come with furigana for your cards, and a screenshot taken when you saved the word can come along. With the voice installed, the study card speaks each saved sentence in its NPC's voice, and the export can bring those recordings to Anki too. Choose the click on the **Words** settings page.

**Anki add-on.** A small add-on for desktop Anki makes the cards for you, with furigana, the screenshot and the sentence's audio, and nothing to copy by hand. In Anki, open **Tools → Add-ons → Get Add-ons** and paste the code `612475471` ([its page on AnkiWeb](https://ankiweb.net/shared/info/612475471)). New words reach Anki after a `/reload` or a logout; cards you edit and your other cards are left as they are. Sync Anki on all your devices before you install or update the add-on: a new version can change the card's fields, and Anki then asks you to pick one side to keep.

### <span style="color:#E8C77E;">Study whichever you want</span>

The first time you log in, a welcome window asks what you are here for: **Study Japanese**, **Study English** or **Just play**. Pick one and press **Confirm**. A short tour follows: a page for each feature that fits your choice, with a picture and how to use it, and **Next** and **Back** to move through it. You can change your choice later in the settings or with `/wfj intro`.

**Study English** turns the addon around for Japanese players learning English. The game stays in its own <span style="color:#8CB8E8;">English</span>, and holding <span style="color:#E0605A;">**Alt**</span> shows the Japanese. Point at an English word in quest text, NPC dialogue, a book page or a window label, and a popup shows how it is said, the Japanese word the translation uses for it there with its reading, and that word's dictionary form. **Ctrl+click** saves the English word with its sentence and the Japanese sentence, and the study card asks it English first. Names and small words such as *the*, *is* and *of* have no popup. The Japanese voice plays only while the key is held.

### <span style="color:#E8C77E;">Know your words</span>

Give any word a status: **Unknown**, **Learning**, **Known** or **Ignored**. Point at a word and Shift+click to step it; Shift+right-click ignores it. Words you do not know yet are underlined in quest text, NPC dialogue, books, the voice panel and a frozen tooltip (and in chat, if you switch that on), and a soft green highlight picks out the ones worth learning next: the most common words in the game's own text that you do not know. A small tag on a quest, an NPC line or a book page says how much of it you already know, and the **Words** settings page shows the same for the whole game. To start from what you know, open `/wfj known` and paste a word list from Anki or any other tool: commas, spaces, tabs and new lines all work, and each word the game uses is marked Known. Saving a word makes it Learning, and a word you have studied in game for long enough becomes Known by itself. The **Words** settings page has a switch for the whole feature, for each underline, for the highlight and for each place. In English first it all works on English words.

### <span style="color:#E8C77E;">Chat tools</span>

Point at a word in a chat line and the popup dictionary shows it there too: Japanese words, or English words when the game shows English first. A small icon on the line under the mouse opens it in a box, selected, to copy into a dictionary or a translator. The **文** button by the chat window opens a phrase book: click a phrase and it goes into the chat box as English with a small dot in front, ready to send. Players without the addon read plain English; players with it see the phrase in their own language. Nothing else anyone types is changed. Add your own chat words with `/wfj chatwords`, and turn each part on or off on the **Words** settings page.

### <span style="color:#E8C77E;">Japanese voice</span>

With **WoW Forever Japanese Voice** installed (a free, separate download), quest offers, progress and turn-ins, NPC greetings and talk, and book and letter pages are read aloud in Japanese: over 14,000 lines. Each NPC speaks in a voice modelled on its own voice in the game, so it sounds like the NPC you know, and your character says its own error lines, such as being out of range, in Japanese too, in a voice modelled on its race's own. Whichever names you chose for the screen, the voice says them in Japanese sounds that match their English. Every line plays at the same loudness. The NPC's English voice is silenced as the window opens, so it does not start under the Japanese. An NPC's greeting is read aloud only the first time you hear it, and a setting does the same for quest lines; the window's play button reads a line again. A line that has no voice yet stays silent and says so on its window: `[音声なし / No Voice Yet]`.

While a line plays, a **voice panel** at the bottom of the screen shows the speaker's face, their name and title, and the Japanese a sentence at a time, with the popup dictionary on every word. The panel follows the voice word by word: the page turns as each sentence starts, and a soft tint marks the words as they are spoken. Close the window and the line keeps playing, so you can walk on while the NPC finishes; lines that start meanwhile wait their turn in a list above the panel. Hold <span style="color:#E0605A;">**Alt**</span> and the panel shows the line's English while the voice goes on. Point at the panel for pause and play again, with two small arrows that play the line from the sentence before or the next one. The quest log has a play button too. The panel can be moved, shrunk to a small strip, switched to a dark style or turned off.

### <span style="color:#E8C77E;">Settings</span>

**Esc > Options > AddOns**, or type **/wfj config**. Turn translation on or off, for everything or per area; choose Japanese first or English first; change the key you hold for the other language; set a key that switches translation on and off; turn the markers (<span style="color:#FFD100;">**[未翻訳 / Not Translated]**</span>, <span style="color:#FFD100;">**[要更新 / English Changed]**</span>), the popup dictionary and the minimap button on or off. With the voice installed, the **Voice** page sets what is read aloud and how the voice panel looks.

### <span style="color:#E8C77E;">What the addon records</span>

When the game shows English the addon has no translation for, the addon notes that English in its saved settings file, so it can be translated later. It saves your class and race, because some game lines change depending on them. For every quest window you open it also keeps three numbers about the NPC that shows it (its id, its sex and its model id), also for quests already in Japanese, so each line can be read in that NPC's own voice. It never saves your character's name, account, realm or location. Nothing is sent anywhere unless you send it yourself. You can turn it off under **English Collector** in the settings.

To send what it noted, click **Send English** on that page (or type **/wfj collector send**). Copy the link the window shows, open it in your web browser and submit the GitHub issue form it opens, already filled in; then click **I sent it** in the game. If the window shows a second box, paste that text into the form too. When the window says the text is too long even to paste, it asks you to zip the saved file and drag it into the same form (type **/reload** first if you played since logging in).

When 10 or more lines are waiting, a small window at login or reload says how many, with **Send English** and **Later**, at most once a day (**Don't remind me again** in that window, or **/wfj collector remind off**, stops it). While any line is waiting, the minimap button's menu has **Send collected English** too.

### <span style="color:#E8C77E;">Install</span>

Install it with the CurseForge app (make sure your **Forever** install is selected), or unzip the download into your Forever client's `Interface/AddOns` folder. World of Warcraft: Forever only; no other addons or libraries needed.

**Japanese voice:** a separate download of about 2.8 GB, in ten voice packs, as MP3 at 64 kbps so the voices sound clear. After the addon, install **WoW Forever Japanese Voice** with the CurseForge app; it brings every voice pack. The voice packs update separately from the addon, so use **Update All** to keep them all current together; the addon names a pack at login when it is out of date or did not load. The addon's About & Help page says whether the voice is installed.

### <span style="color:#E8C77E;">Report a translation problem</span>

Click the <span style="color:#E0605A;">**字**</span> minimap button (or type **/wfj fix**), pick the line you just read, choose what is wrong, and paste the report into the form on GitHub: https://github.com/zyaga/wow-forever-japanese/issues

No GitHub account? Post the line in **#translation-fixes** on the Discord: https://foreverjapanese.com/discord. Found a bug? Type **/wfj bug** for a filled-in GitHub report, or post it in **#bug-reports** on the Discord with your BugSack errors.

### <span style="color:#E8C77E;">FAQ</span>

**Why is a buff's tooltip sometimes in English?** There are two cases.

- **In combat.** The game hides from addons which buff an icon under the minimap is, so its tooltip stays in the game's English until the fight ends. Then it is Japanese again.
- **On the target frame.** Buffs and debuffs there always stay English: the game draws their tooltip in a window no addon is allowed to touch.

Your own buffs under the minimap and those on party frames are Japanese out of combat. Spell tooltips on your action bar stay Japanese in combat, the cooldown countdown too.

**Are names in English or Japanese?** You choose how names show. The welcome window asks, with an example of each: **English names**, so what you read matches what other players say and what guides call things, or **Japanese names**, which shows the names of people, places, creatures, items, spells, skills and factions in katakana, on tooltips, nameplates, the map, chat and inside quest text. With Japanese names, holding Alt shows the English name, and pointing at a name shows its reading and its English name. Quest titles follow the same choice, and you can change it on the settings page.

**What do the markers mean?** <span style="color:#E8C77E;">[未翻訳 / Not Translated]</span> means the line has no translation yet and is shown in the game's English. <span style="color:#E8C77E;">[要更新 / English Changed]</span> means the English changed after the line was translated.

Both can be turned off in the settings.

**Which game does it work with?** World of Warcraft: Forever only.

**Does it work with Dialogue UI?** Yes. When you have Dialogue UI installed, its quest, NPC talk and book windows show the Japanese, with the same key to see the English, word cards and voice. Its buttons, headings and item tooltips use the game's Japanese words; a few words of its own stay English. Dialogue UI is not needed and not included.

**Does it work with Ellesmere UI?** Partly. Ellesmere UI draws much of the game's interface itself, and this addon does not translate Ellesmere UI: its bars, options, chat window and most of its frames stay English. What the addon does is keep its Japanese readable in the game windows Ellesmere UI restyles (the character window, settings, the mailbox, NPC and quest windows). Ellesmere UI's fonts have no Japanese letters, so in its options (**/eui**), on the Fonts page, set Global Font to "WoW Forever Japanese". English text in those windows then uses the same font. With Japanese names chosen, names also show in Japanese on Ellesmere UI's nameplates and on its target, focus and boss frames. The addon turns on Ellesmere UI's Show Friendly NPC Nameplates once, so friendly NPCs get Japanese names over their heads. You can turn it back off in Ellesmere UI's options, and choosing English names puts your old setting back. For Japanese chat, turn Ellesmere UI's Chat module (EllesmereUI Chat) off in the addon list. Ellesmere UI is not needed and not included.

**Does it work with other nameplate addons?** Other addons that draw their own nameplates should get Japanese names too, when you choose Japanese names. If names over friendly NPCs stay English, turn on that addon's friendly NPC nameplates.

### <span style="color:#E8C77E;">Credits</span>

The hand-written translations are the work of the Japanese translators of WoWJapanizer, QuestJapanizer and CraftJapanizer_Quest, listed by name in `ATTRIBUTION.md`, which ships inside the addon. Lines those projects did not cover are machine-drafted and marked as such in the project's data. The Japanese voice was made with Qwen3-TTS, each voice modelled on one of the game's own NPC voices, with which NPC has which voice following the Spoken addon; credits are in `ATTRIBUTION.md`.

### <span style="color:#E8C77E;">License</span>

GPL-2.0-or-later. Website: https://foreverjapanese.com. Source and translation data: https://github.com/zyaga/wow-forever-japanese. The bundled font is IPA UI Gothic, under the IPA Font License v1.0.

This addon is made by fans. It is not affiliated with or endorsed by Blizzard Entertainment. Game screenshots: ©2004 Blizzard Entertainment, Inc. All rights reserved. World of Warcraft, Warcraft and Blizzard Entertainment are trademarks or registered trademarks of Blizzard Entertainment, Inc. in the U.S. and/or other countries.

---

## <span style="color:#E8C77E;">日本語</span>

**WoW Forever Japanese** は、World of Warcraft: Forever を日本語で遊べるようにするアドオンです。<span style="color:#E0605A;">**Alt**</span> キーを押している間だけゲーム本来の<span style="color:#8CB8E8;">英語</span>が表示され、離すと日本語に戻ります。日本語で遊びたい方にも、日本語を勉強中の方にもおすすめです。

<span style="color:#E8C77E;">**新機能：日本語音声。**</span>無料の音声を追加すると、日本語を読み上げることもできます。クエスト、NPC の会話、本のページなど 14,000 行以上を、NPC ごとに、ゲームでのその NPC 自身の声をもとにした声で読み上げます。

**ウェブサイト:** https://foreverjapanese.com （スクリーンショットと使い方の紹介）

**Discord:** https://foreverjapanese.com/discord （質問、不具合の報告、翻訳の修正、雑談。英語でも日本語でも）

[![Support me on Ko-fi](https://ko-fi.com/img/githubbutton_sm.svg)](https://foreverjapanese.com/support)

### <span style="color:#E8C77E;">翻訳される内容</span>

- **クエスト:** クエストウィンドウ、クエストログ、トラッカーの目標
- **NPC の会話:** 会話ウィンドウ、吹き出し、チャットに流れる NPC のセリフ、ボスのエモート
- **本・手紙・銘板**
- **アイテムと呪文のツールチップ**、バフ・デバフの説明（数値はゲームの実際の値が入ります）
- **インターフェース:** ウィンドウ、ラベル、メニュー、ポップアップ、メッセージ

数で見ると: クエスト **5,850**、NPC の会話 **11,872** 行、本 **923** ページ、手紙 **209** ページ、アイテムのツールチップ **11,259**、呪文のツールチップ **20,360**、UI **16,232**。

人物・地名・モンスター・アイテム・呪文の名前とクエストのタイトルは、表示を選べます。ようこそ画面で、ほかのプレイヤーとの会話や攻略情報の検索にそのまま使える **英語の名前** か、カタカナで表示する **日本語の名前** を選びます。設定であとから変更できます。

### <span style="color:#E8C77E;">ポップアップ辞書</span>

クエスト本文、NPC の会話、本のページ、ウィンドウのラベルで日本語の単語にマウスを合わせると、読み方・辞書形・その文脈での短い英語の意味が小さなポップアップに表示されます。マウスを合わせるまでは何も表示されません。

**ツールチップでも使えます。** ツールチップが出ているときに **Ctrl+F** を押すと、その場に写しが残ります。マウスを乗せて日本語の単語を指すと、アイテムとスペルの説明文でも読み方と意味が表示されます。もう一度キーを押すか Esc で閉じます。Ctrl+F は、そのキーがほかに使われていないときに一度だけ設定され、キー割り当てで変更できます。

### <span style="color:#E8C77E;">単語帳</span>

ポップアップが出ている単語を **Ctrl+クリック** すると、読み方・意味・その文と一緒に保存されます。単語帳は次回以降も残り、すべてのキャラクターで共通です。`/wfj words` で単語帳全体を Anki・表計算ソフト・テキストファイル用のテキストとしてコピーできます。単語と文にはカード用のふりがなが付き、保存したときのスクリーンショットも添えられます。音声を入れていれば、学習カードが保存した文をNPCの声で読み上げ、その録音も書き出してAnkiで使えます。保存の操作は設定の **単語帳** ページで選べます。

**Anki アドオン。** パソコン版 Anki 用の小さなアドオンが、ふりがな・スクリーンショット・文の音声付きのカードを自動で作ります。手でコピーする必要はありません。Anki の **ツール → アドオン → 新たにアドオンを取得** を開き、コード `612475471` を貼り付けてください（[AnkiWeb のページ](https://ankiweb.net/shared/info/612475471)）。新しい単語は `/reload` かログアウトのあとに Anki に届きます。手で編集したカードやほかのカードはそのまま残ります。アドオンを入れる前や更新する前に、すべての端末で Anki を同期しておいてください。新しいバージョンでカードのフィールドが変わると、Anki はどちらか一方のデータを選ぶよう求めます。

### <span style="color:#E8C77E;">学びたい言語を選べます</span>

初めてログインすると、ようこそ画面が開き、使い方を選べます。**日本語を学ぶ**、**英語を学ぶ**、**日本語で遊ぶ** の3つです。1つ選んで **決定** を押します。そのあと、選んだ使い方に合った機能を1ページずつ、画像と使い方つきで紹介します。**次へ** と **戻る** で進めます。あとで設定か `/wfj intro` で変えられます。

**英語を学ぶ** を選ぶと、英語を勉強中の方のために向きが逆になります。ゲームは本来の<span style="color:#8CB8E8;">英語</span>のまま表示され、<span style="color:#E0605A;">**Alt**</span> を押している間だけ日本語が表示されます。クエスト本文、NPC の会話、本のページ、ウィンドウのラベルで英語の単語にマウスを合わせると、発音、その行の翻訳で使われている日本語の単語と読み方、その辞書形がポップアップに表示されます。**Ctrl+クリック** で英語の単語を英語の文と日本語の文と一緒に保存でき、学習カードは英語から出題します。名前や *the*、*is*、*of* のような短い語にはポップアップは出ません。日本語音声は、キーを押している間だけ再生されます。

### <span style="color:#E8C77E;">単語の習得状況</span>

どの単語にも **未知**、**学習中**、**既知**、**無視** のいずれかの状態を付けられます。単語にマウスを合わせて Shift+クリックで状態が切り替わり、Shift+右クリックで無視になります。まだ知らない単語には、クエスト本文、NPC の会話、本、ボイスパネル、固定したツールチップで下線が付き（チャットは設定でオンにできます）、次に覚えるとよい単語は薄い緑でハイライトされます。ゲームの文章によく出てくる、まだ知らない単語です。クエスト、NPC のセリフ、本のページには、その文章をどのくらい知っているかが小さく表示され、**単語帳** の設定ページにはゲーム全体の数字が出ます。すでに知っている単語から始めるには、`/wfj known` を開いて、Anki などの単語リストを貼り付けます。コンマ、スペース、タブ、改行のどれで区切ってあっても読み取り、ゲームに出てくる単語を既知にします。単語を保存すると学習中になり、ゲーム内の学習で十分に定着した単語は自動で既知になります。設定の **単語帳** ページで、機能全体、それぞれの下線、ハイライト、表示する場所ごとにオン・オフを選べます。英語優先のときは、英語の単語で同じように使えます。

### <span style="color:#E8C77E;">チャットの補助</span>

チャットの行で単語にマウスを合わせると、そこでもポップアップ辞書が出ます。日本語優先なら日本語の単語、英語優先なら英語の単語です。マウスを置いた行の小さなアイコンを押すと、その行が選択された状態で枠に表示され、辞書や翻訳サービスにコピーできます。チャット欄の横の **文** ボタンで定型文を開きます。定型文をクリックすると、先頭に小さな点の付いた英語がチャットの入力欄に入り、そのまま送れます。アドオンのない人には普通の英語として届き、アドオンのある人には自分の言語で表示されます。それ以外にだれかが入力した文は変わりません。`/wfj chatwords` で自分のチャット単語を追加でき、設定の **単語帳** ページで機能ごとにオン・オフできます。

### <span style="color:#E8C77E;">日本語音声</span>

**WoW Forever Japanese Voice**（無料の別ダウンロード）を入れると、クエストの受注・進行・完了の文、NPC のあいさつや会話、本や手紙のページを日本語で読み上げます。合わせて 14,000 行以上です。NPC はそれぞれ、ゲームでのその NPC 自身の声をもとにした声で話すので、英語で聞き慣れた NPC と同じように聞こえます。自分のキャラクターも、射程外などのエラーの一言を、その種族のエラーの声をもとにした声で日本語で話します。画面の名前がどちらでも、音声では英語の名前に合わせたカタカナの音で読み上げます。どの行も同じ音量で再生されます。日本語で読み上げる行では、ウィンドウが開いた時点で NPC の英語の声を止めるので、日本語に英語が重なりません。NPC のあいさつは初めて聞くときだけ読み上げます。クエストの音声も設定で同じようにできます。ウィンドウの再生ボタンでもう一度聞けます。まだ音声のない行は読み上げず、ウィンドウに `[音声なし / No Voice Yet]` と表示されます。

読み上げ中は、画面下の **音声パネル** に話している NPC の顔、名前と肩書き、読み上げ中の日本語が 1 文ずつ表示されます。どの単語にもポップアップ辞書が使えます。パネルは声に合わせて単語ごとに進み、文が始まるとページが切り替わり、話している単語に淡い色が付きます。ウィンドウを閉じても読み上げは続くので、NPC の話を聞きながら先へ進めます。その間に始まった行はパネルの上の一覧で順番を待ちます。<span style="color:#E0605A;">**Alt**</span> を押している間は、声はそのままでパネルにその行の英語が表示されます。パネルにマウスを合わせると一時停止ともう一度再生のボタンが出て、両側の小さな矢印で前の文や次の文から再生できます。クエストログにも再生ボタンがあります。パネルは移動でき、小さな帯の表示、暗い背景、オフに切り替えられます。

### <span style="color:#E8C77E;">設定</span>

**Esc > オプション > AddOns**、または **/wfj config** で開きます。翻訳のオン・オフ（全体または項目ごと）、日本語優先と英語優先の切り替え、もう一方の言語を表示するキーの変更、翻訳を切り替えるキーの設定、マーカー（<span style="color:#FFD100;">**[未翻訳 / Not Translated]**</span>、<span style="color:#FFD100;">**[要更新 / English Changed]**</span>）・ポップアップ辞書・ミニマップボタンの表示を切り替えられます。音声を入れている場合は、**音声** ページで読み上げる内容と音声パネルの見た目を設定できます。

### <span style="color:#E8C77E;">アドオンが記録するもの</span>

ゲームに表示された英語のうち、アドオンに日本語訳がないものは、あとで翻訳できるようにアドオンの設定ファイルに記録されます。クラスと種族は保存されます。ゲームの文章の一部がそれによって変わるためです。クエストウィンドウを開くたびに、表示した NPC の数値 3 つ（ID、性別、モデル ID）も記録されます。すでに日本語になっているクエストでも記録され、その行をその NPC 自身の声で読み上げるために使われます。キャラクター名、アカウント、レルム、位置は保存されません。自分で送らない限り、どこにも送信されません。設定の **英語テキスト収集** でオフにできます。

記録した英語を送るには、そのページの **英語を送る** をクリックします（**/wfj collector send** でも同じです）。ウィンドウに表示されたリンクをコピーしてブラウザで開き、入力済みで開く GitHub の Issue フォームを送信してから、ゲーム内で **送信しました** をクリックします。ウィンドウに 2 つ目の欄があるときは、その文字列もフォームに貼り付けてください。貼り付けられないほど長いとウィンドウに表示されたときは、保存ファイルを zip にして同じフォームにドラッグするよう案内されます（ログイン後に遊んだ場合は先に **/reload** してください）。

送っていない行が 10 以上あると、ログイン時と /reload 時に小さなウィンドウでその数をお知らせし、**英語を送る** と **あとで** を表示します（1 日 1 回まで、ウィンドウの **今後は知らせない** か **/wfj collector remind off** で止められます）。送っていない行があるあいだは、ミニマップボタンのメニューにも **集めた英語を送る** が表示されます。

### <span style="color:#E8C77E;">インストール</span>

CurseForge アプリでインストールしてください（**Forever** のインストール先が選ばれていることを確認）。手動の場合は、ダウンロードした zip を Forever クライアントの `Interface/AddOns` フォルダに展開します。World of Warcraft: Forever 専用です。ほかのアドオンやライブラリは不要です。

**日本語音声:** 約 2.8 GB の別ダウンロードで、10 個の音声パックに分かれています。ファイルは 64 kbps の MP3 で、声がはっきり聞こえます。アドオンのあとに、CurseForge アプリで **WoW Forever Japanese Voice** をインストールしてください。すべての音声パックが一緒に入ります。音声パックはアドオンとは別に更新されるので、**Update All** ですべてまとめて最新にしてください。古いパックや読み込まれなかったパックがあると、ログイン時にアドオンがそのパック名を表示します。音声が入っているかどうかは、アドオンの「情報とヘルプ」ページに表示されます。

### <span style="color:#E8C77E;">翻訳の問題を報告する</span>

ミニマップの <span style="color:#E0605A;">**字**</span> ボタン（または **/wfj fix**）を押し、直前に読んだ行を選んで何が問題かを選び、表示された報告文を GitHub のフォームに貼り付けてください: https://github.com/zyaga/wow-forever-japanese/issues

GitHub アカウントがなければ、Discord の **#translation-fixes** にその行を投稿してください: https://foreverjapanese.com/discord 。不具合は **/wfj bug** で入力済みの GitHub の報告を作るか、Discord の **#bug-reports** に BugSack のエラーと一緒に投稿してください。

### <span style="color:#E8C77E;">よくある質問</span>

**バフのツールチップが英語になることがあるのはなぜ？** 理由は二つあります。

- **戦闘中。** ゲームはミニマップの下のアイコンがどのバフなのかをアドオンに隠すため、そのツールチップは戦闘が終わるまでゲームの英語のままです。戦闘が終わると日本語に戻ります。
- **ターゲットフレーム。** ここに表示されるバフとデバフは常に英語です。ゲームがそのツールチップを、アドオンが触れることのできないウィンドウに表示するためです。

ミニマップの下の自分のバフとパーティーフレームのバフは、戦闘外なら日本語で表示されます。アクションバーの呪文のツールチップは戦闘中も日本語で、クールダウンの残り時間も表示されます。

**名前は英語ですか、日本語ですか？** 名前の表示は選べます。ようこそ画面で、それぞれの例を見て選びます。**英語の名前** は、ほかのプレイヤーの会話や攻略情報と同じ名前のまま読めます。**日本語の名前** は、人物・地名・モンスター・アイテム・呪文・スキル・勢力の名前を、ツールチップ、ネームプレート、マップ、チャット、クエスト本文の中でカタカナで表示します。日本語の名前では、Alt を押している間は英語の名前に戻り、名前にマウスを合わせると読み方と英語の名前が表示されます。クエストのタイトルも同じ選択に従い、設定ページであとから変更できます。

**マーカーは何を表している？** <span style="color:#E8C77E;">[未翻訳 / Not Translated]</span> はまだ翻訳がなく、ゲームの英語のまま表示されている行です。<span style="color:#E8C77E;">[要更新 / English Changed]</span> は翻訳のあとで英語の原文が変わった行です。

どちらも設定で非表示にできます。

**どのゲームで使える？** World of Warcraft: Forever 専用です。

**Dialogue UI と一緒に使える？** 使えます。Dialogue UI を入れている場合、そのクエスト、NPCとの会話、本のウィンドウにも日本語が表示され、英語を見るキー、単語カード、音声もそのまま使えます。ボタン、見出し、アイテムのツールチップにはゲームの日本語が使われます。Dialogue UI 独自の言葉の一部は英語のままです。Dialogue UI は必須ではなく、このアドオンには含まれていません。

**Ellesmere UI と一緒に使える？** 一部だけです。Ellesmere UI はゲームのインターフェースの多くを自分で描きますが、このアドオンは Ellesmere UI 自体を翻訳しません。Ellesmere UI のバー、設定、チャットウィンドウ、ほとんどのフレームは英語のままです。このアドオンの日本語が表示されるのは、Ellesmere UI が描き直すゲームのウィンドウ（キャラクター、設定、メールボックス、NPC やクエストのウィンドウ）です。Ellesmere UI のフォントには日本語の文字がないため、設定（**/eui**）の Fonts ページで Global Font を「WoW Forever Japanese」にしてください。そのウィンドウの英語も同じフォントで表示されます。名前を日本語で表示する設定にすると、Ellesmere UI のネームプレートと、ターゲット、フォーカス、ボスのフレームでも名前が日本語になります。友好的な NPC の頭上にも日本語の名前が出るように、このアドオンは Ellesmere UI の「Show Friendly NPC Nameplates」を一度だけオンにします。Ellesmere UI の設定でオフに戻すこともでき、英語の名前を選ぶと元の設定に戻ります。チャットを日本語にするには、アドオン一覧で Ellesmere UI の Chat モジュール（EllesmereUI Chat）をオフにしてください。Ellesmere UI は必須ではなく、このアドオンには含まれていません。

**ほかのネームプレートのアドオンと一緒に使える？** 名前を日本語で表示する設定にすると、独自のネームプレートを描くほかのアドオンでも名前が日本語になるはずです。友好的な NPC の頭上の名前が英語のままなら、そのアドオンで友好的な NPC のネームプレートをオンにしてください。

### <span style="color:#E8C77E;">クレジット</span>

手書きの翻訳は、WoWJapanizer、QuestJapanizer、CraftJapanizer_Quest の翻訳者の皆さんによるものです。翻訳者の名前はアドオンに同梱の `ATTRIBUTION.md` に記載しています。これらのプロジェクトが扱っていない行は機械で下訳したもので、データ上でその旨を記録しています。日本語音声は Qwen3-TTS で作り、それぞれゲームの NPC の声をもとにしています。どの NPC がどの声かは Spoken アドオンに合わせています。クレジットは `ATTRIBUTION.md` にあります。

### <span style="color:#E8C77E;">ライセンス</span>

GPL-2.0-or-later。ウェブサイト: https://foreverjapanese.com 。ソースコードと翻訳データ: https://github.com/zyaga/wow-forever-japanese 。同梱のフォントは IPA UI ゴシック（IPA フォントライセンス v1.0）です。

このアドオンはファンが制作したものです。Blizzard Entertainment とは関係がなく、承認も受けていません。ゲーム画面: ©2004 Blizzard Entertainment, Inc. All rights reserved. World of Warcraft、Warcraft、Blizzard Entertainment は、米国およびその他の国における Blizzard Entertainment, Inc. の商標または登録商標です。
