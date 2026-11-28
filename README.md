<img src="docs/images/logo.png" alt="The 字 medallion, the addon's icon" width="96" align="right">

# WoW Forever Japanese (日本語化)

An addon that shows World of Warcraft: Forever in Japanese: quests, NPC dialogue, books, item and spell tooltips,
and the game's interface. Hold **Alt** and the game's own English comes back; let go and the Japanese returns. Alt
is only the default: any key can be chosen. Names of people, places, creatures, items and spells, and quest
titles, show the way you choose: in English, or in Japanese katakana.

It works the other way round too, for Japanese players studying English: choose **English first** and the game
stays in English, with the Japanese one key away and a popup that shows how each English word is said and its
Japanese word.

With the free voice download it also reads its Japanese aloud: over 14,000 quest texts, NPC lines and book pages,
each NPC in a voice modelled on its own voice in the game, with a panel that shows who is speaking and what they say.

It is made for **World of Warcraft: Forever** only. It is not for WoW Classic or for the modern game.

Website: [foreverjapanese.com](https://foreverjapanese.com)

Discord: [foreverjapanese.com/discord](https://foreverjapanese.com/discord) (help, bug reports, translation fixes and chat, in English
or Japanese)

**日本語の説明は[下にあります](#日本語)。**

![The quest window in Japanese: a quest from Shadowglen, with names such as Conservator Ilthalaine left in English](docs/images/hero.jpg)

## What it translates

| | In Japanese |
|---|---|
| Quests | 5,850 |
| NPC dialogue lines | 11,872 |
| Book pages | 923 |
| Letter pages | 209 |
| Item tooltips | 11,259 |
| Spell tooltips | 20,360 |
| UI | 16,232 |

## Install

### With the CurseForge app

1. Open the CurseForge app, choose **World of Warcraft**, and search for **WoW Forever Japanese**.
2. Make sure your **Forever** install is the one selected at the top of the game page.
3. Click **Install**.

### By hand

1. Download the zip of the latest release from the
   [releases page](https://github.com/zyaga/wow-forever-japanese/releases).
2. Find your Forever client's folder: open the Battle.net app, choose World of Warcraft, pick the Forever version,
   and use **Show in Explorer** (Windows) or **Show in Finder** (macOS) from the gear menu next to the Play button.
   Inside it, open `Interface`, then `AddOns` (create `AddOns` if it is not there yet).
   - Windows: `<World of Warcraft>\<Forever folder>\Interface\AddOns`
   - macOS: `<World of Warcraft>/<Forever folder>/Interface/AddOns`
3. Unzip the download into that `AddOns` folder.
4. Check the folder name: `AddOns` must hold a folder called exactly `WoWForeverJapanese` (not a folder inside
   another folder).

### Turn it on in the game

At the character select screen, click **AddOns**, make sure **WoW Forever Japanese** is ticked, and log in.

The first time you log in, a welcome window asks what you are here for: **Study Japanese**, **Study English** or
**Just play**. Pick one and press **Confirm**; nothing changes before that. A short tour follows: a page for each
feature that fits your choice, with a picture and how to use it, and **Next** and **Back** to move through it. You
can open it again from the settings or with `/wfj intro`.

![The AddOns list at character select with WoW Forever Japanese ticked](docs/images/addon-list.jpg)

### Add the Japanese voice

The voice is a separate, free download of about 2.8 GB, so installing the addon never pulls it in. It needs the
addon: installing it from the CurseForge app brings the addon too, and the game never loads the voice without it.
It comes as ten voice packs: Levels 1-10 and Levels 1-10 (part 2), Levels 11-20, 21-30, 31-40 and 41-50, Levels
51-60 with (part 2) and (part 3), and Other (books, letters and your character's own lines). The files are MP3 at
64 kbps, which keeps the voices clear.

- **With the CurseForge app:** install the addon first, then search for **WoW Forever Japanese Voice** and click
  **Install**. The app installs every voice pack with it and keeps them up to date. In the game, the packs show as
  extra rows under the addon in the AddOns list; leave them ticked. The voice packs update separately from the
  addon: use **Update All** in the app so they all stay current together. The addon names a pack at login when it
  is out of date, or when it did not load (not installed, or turned off in the AddOns list).
- **By hand:** on the [releases page](https://github.com/zyaga/wow-forever-japanese/releases), open the latest
  release whose name starts with **Voice**, download every zip whose name has `-all-` and a date in it (one, or
  several numbered parts), and unzip each into the same `AddOns` folder. Together they hold `WoWForeverJapanese_Voice`
  and one folder per voice pack.

The addon's **About & Help** page says whether the voice is installed and which packs loaded. One setting on its
**Voice** page turns the voice off; removing the voice folders removes it, and the addon keeps working. The voices
were made with Qwen3-TTS, each modelled on one of the game's own NPC voices; which NPC has which voice follows the
Spoken addon. Credits are in [`ATTRIBUTION.md`](ATTRIBUTION.md).

## Using it

**Hold Alt to read the English.** Wherever Japanese is showing, holding Alt shows the game's own English until you
let go. Alt is the default. Any key can take its place: Ctrl, Shift, one side of either, a letter or a mouse button.

| Japanese | Holding Alt |
|---|---|
| ![A quest window in Japanese](docs/images/hero.jpg) | ![The same quest window in English while Alt is held](docs/images/quest-english.jpg) |

**Popup dictionary.** Point at a Japanese word in quest text, NPC dialogue, a book page or a window label, and a
small popup shows how to read it, its dictionary form, and a short English meaning of the word as the sentence uses it.

![The popup dictionary above a word in a quest text, showing its reading and meaning](docs/images/word-card.jpg)

**Freeze a tooltip to read it.** A tooltip goes away when the mouse leaves what it belongs to, so you cannot point at
a word in it. While a tooltip shows, press Ctrl+F: a copy stays in the same place, and the popup dictionary and the
save click work on its Japanese, including item and spell descriptions. Press the key again or Esc to close it.
Ctrl+F is set once, only when nothing else uses that key; change it under **Keybindings**, in the WoW Forever
Japanese section.

**Save words.** While the popup dictionary shows a word, Ctrl+click it to save it to your word list, with its
reading, meaning and the sentence it came from. The list stays from one session to the next and is shared by all your
characters. Type `/wfj words`, or use the **Words** settings page or the minimap button's menu, to see the whole list
as text you can copy into a text file, a spreadsheet or Anki. The click can be Shift+click, Cmd+click on a Mac or a
plain click instead, and each save can also take a screenshot. The word and its sentence also come with furigana, ready
for Anki cards. Going back to an older version of the addon loses the list, so copy it out first.

| In the game | In Anki |
|---|---|
| ![The word list window, with the saved words as text to copy](docs/images/word-list.jpg) | ![An Anki card made from a saved word: the word and sentence with furigana, the meaning and the in-game screenshot](docs/images/anki-card.jpg) |

**Anki add-on.** A small add-on for desktop Anki (23.10 or later) makes the cards for you: every word you save shows
up in Anki as a finished card, with the sentence, furigana on the back, the screenshot and the sentence in its NPC's
voice. Nothing to copy by hand. To install it, open **Tools → Add-ons → Get Add-ons** in Anki,
paste the code `612475471` and restart Anki ([its page on AnkiWeb](https://ankiweb.net/shared/info/612475471)). Anki then offers each new version
by itself. The same add-on is also a file, `WoWForeverJapanese.ankiaddon`, on the latest addon release on the
[releases page](https://github.com/zyaga/wow-forever-japanese/releases) (named with a version number, not a **Voice**
release): open it with Anki. It finds the World of Warcraft folder in the usual places; if it does not, choose
the folder under **Tools → WoW Forever Japanese → Settings**. New words reach Anki after a `/reload` or a logout in
the game. Cards go into the deck **WoW Forever Japanese**. A card you edit by hand keeps your edit, a card you delete stays
deleted, your study progress is never changed, and your other cards are never touched. Sync Anki on all your devices before you install or update the add-on: a new version can change the card's fields, and Anki then asks you to pick one side to keep. The Anki add-on runs on the computer only; the
cards reach the phone apps through AnkiWeb as usual.

**Study them in game.** A small tab at the right edge of the screen says how many saved words are due. Click it for one
card at a time: the word in the sentence it came from, then its reading and meaning, and **Again** or **Good** to say
how it went; the same FSRS schedule Anki uses decides when the word comes back, and when nothing is due you are done.
With the voice installed, the answer also speaks the saved sentence in its NPC's voice, and the word list can export
those recordings for Anki.
The card collapses to the tab, moves anywhere, hides in combat, and comes back with `/wfj study`, from the minimap
button's menu or from the **Words** settings page, where you also choose how many new words to start per day.

**Study English instead.** Set **Game text** to **English first** on the settings page, or choose **Study English**
in the welcome window. The game then stays in its own English, and holding Alt shows the Japanese: the same key,
turned around. Point at an English word in quest text, NPC dialogue, a book page or a window label, and a popup shows
how it is said, the Japanese word the translation uses for it there with its reading, and that word's dictionary
form. Names and small words such as *the*, *is* and *of* have no popup. Ctrl+click saves the English word with its
sentence and the Japanese sentence, and the study card then asks it English first. The Japanese voice plays only
while the key is held.

**Know your words.** Give any word a status: **Unknown**, **Learning**, **Known** or **Ignored**. Point at a word
and Shift+click to step it; Shift+right-click ignores it. Words you do not know yet are underlined in quest text,
NPC dialogue, books, the voice panel and a frozen tooltip (and in chat, if you switch that on), and a soft green
highlight picks out the ones worth learning next: the most common words in the game's own text that you do not know.
A small tag on a quest, an NPC line or a book page says how much of it you already know, and the **Words** settings
page shows the same for the whole game. To start from what you know, open `/wfj known` and paste a word list from
Anki or any other tool: commas, spaces, tabs and new lines all work, and each word the game uses is marked Known.
Saving a word makes it Learning, and a word you have studied in game for long enough becomes Known by itself. The
**Words** settings page has a switch for the whole feature, for each underline, for the highlight and for each place. In English first it all works on English words.

**Chat tools.** Point at a word in a chat line and the popup dictionary shows it too: Japanese words, or English words
when the game shows English first. A small icon on the line under the mouse opens it in a box, selected, so you can
copy it into a dictionary or a translator. The 文 button by the chat window opens a phrase book: click a phrase and
it goes into the chat box as English with a small dot in front, ready to send. Players without the addon read plain
English; players with it see the phrase in their own language. Nothing else anyone types is changed. You can add
your own chat words with `/wfj chatwords`, and the **Words** settings page has a switch for each part.

**Japanese voice.** With the voice installed ([see below](#add-the-japanese-voice)), quest offers, progress and
turn-ins, NPC greetings and talk, and book and letter pages are read aloud in Japanese: over 14,000 lines. Each NPC
speaks in a voice modelled on its own voice in the game, so it sounds like the NPC you know. Your character says its
own error lines, such as being out of range, in Japanese too, in a voice modelled on its race's own error lines. A
narrator reads books and letters and the quests an object or an item gives, and every line plays at the same
loudness. A line that has no voice yet stays silent and says so on its window: `[音声なし / No Voice Yet]`.

**Voice panel.** While a line plays, a panel at the bottom of the screen shows who is speaking: their face, their
name and title, and the Japanese a sentence at a time, with the popup dictionary on every word. The panel follows the
voice word by word: the page turns as each sentence starts, and a soft tint marks the words as they are spoken. Close the window and
the line keeps playing, so you can walk on while the NPC finishes. A line that starts meanwhile waits its turn in a
list above the panel; click it to hear it now. Hold Alt and the panel shows the line's English while the voice goes
on. Point at the panel for pause, play again, the whole text and close; two small arrows beside pause play the line
from the sentence before or the next one. The quest log has a play button too, for a quest you already took. The panel can be moved, shrunk to a small strip, switched to a dark style or turned off.

**Markers.** A line with no translation yet shows **[未翻訳 / Not Translated]** and stays in the game's English. A
line whose English has changed since it was translated shows **[要更新 / English Changed]**. Either marker can be
turned off.

**Why some text is still in English.** Some English is not in the game's files at all: NPC dialogue, a quest's text
when you check its progress or hand it in, and what NPCs say in chat come from the server only when a player sees
them. A line nobody has recorded yet has no Japanese, so it stays in English with the **[未翻訳 / Not Translated]**
marker. The addon notes such lines as you play (see below), and once someone sends them in, a later update
translates them.

**Settings.** Open **Esc > Options > AddOns > WoW Forever Japanese**, or type `/wfj config`. You can turn the whole
translation on or off, choose Japanese first or English first, turn each area on or off (quests, NPC talk, tooltips,
the interface, books), change the key you hold for the other language, set a key that switches translation on and
off, and turn the markers, the popup dictionary and the minimap button on or off. With the voice installed, the
**Voice** page sets what is read aloud and how the voice panel looks. Each page but About has a **Defaults** button that resets
that page only.

![The addon's settings page](docs/images/settings.jpg)

**English it has no Japanese for.** When the game shows English the addon has no translation for (quest text, NPC
dialogue with the id of the NPC who said it, item and spell descriptions, NPC names), the addon notes that English
in its saved settings file, so it can be translated later. It saves your class and race, because some game lines change depending on them. For every quest window you open it also keeps three numbers about the NPC that shows it (its id, its sex and its model id), also for quests already in Japanese, so each line can be read in that NPC's own voice. It never saves your character's name, account, realm or location. Nothing is sent anywhere unless you send it yourself. It is on by
default, the addon says so in chat the first time, and you can turn it off under **English Collector** in the
settings.

**Sending the English it noted.** On the **English Collector** settings page, click **Send English** (or type
`/wfj collector send`). A window packs the lines you have not sent yet into one link: copy it (click it, then
Ctrl+C), open it in your web browser, and a GitHub issue form opens already filled in. If the window shows a second
box, the text was too long for the link: copy it into the form's box too. Submit the issue, then click **I sent it**
in the game, so the next send holds only new lines. Lines that have a translation by then are left out. When the
window says the text is too long even to paste, it asks you to zip the saved file and drag it into the same form
(type `/reload` first if you played since logging in).

**A reminder to send it.** When 10 or more lines are waiting to be sent, a small window opens at login or reload with
how many, a **Send English** button and **Later**, at most once a day. To stop it, tick **Don't remind me again** in that
window, type `/wfj collector remind off`, or turn off **Remind me when collected English is waiting to be sent** on the
**English Collector** page. While any line is waiting, the minimap button's right-click
menu also has **Send collected English**, with the count.

![The English Collector settings page, with the steps and the Send English button](docs/images/collector.jpg)

## Reporting a bad translation

1. Click the **字** button on the minimap (or type `/wfj fix`).

   ![The 字 button on the minimap](docs/images/report-minimap.jpg)

2. Pick the line from the ones you just read, choose what is wrong, and, if you like, write a better Japanese
   line. Then open **Send report** and copy the report.

   ![The report window with a line picked](docs/images/report-window.jpg)

3. Open a [translation report](https://github.com/zyaga/wow-forever-japanese/issues/new?template=translation-report.yml)
   and paste it. A check reads it within a minute. If your Japanese is used, you are credited by the name you
   choose. The issue and the credit are public.

   ![The translation report form on GitHub](docs/images/report-issue.jpg)

No GitHub account? Post the line, or a screenshot of it, in **#translation-fixes** on the [Discord](https://foreverjapanese.com/discord).

## Reporting a bug or an idea

Type `/wfj bug` (or right-click the **字** button and choose **Report a bug or idea**, or use the button on the
About page of the settings). A window opens with a link: copy it (click it, then Ctrl+C) and open it in your web
browser. The bug report form opens with the game build, the addon version and any Lua errors raised in the addon's own
files already filled in. Write what happened and submit the issue, then click **I sent it** in the game, so the next report holds
only new errors. If the window shows a second box, copy that text into the form's Lua errors field. Choose
**Idea** at the top of the window for a link to the idea form instead. You need a GitHub account, and the issue is
public. If you use BugSack or a similar addon, it catches Lua errors first: the window says so, and you can paste
this addon's errors from it.

No GitHub account? Post the bug in **#bug-reports** on the [Discord](https://foreverjapanese.com/discord): what happened, the addon version (type
`/wfj version`) and the Lua errors from BugSack if you have them.

## FAQ

**Why is a buff's tooltip sometimes in English?** There are two cases.

- **In combat.** The game hides from addons which buff an icon under the minimap is, so its tooltip stays in the
  game's English until the fight ends. Then it is Japanese again.
- **On the target frame.** Buffs and debuffs there always stay English: the game draws their tooltip in a window no
  addon is allowed to touch.

Your own buffs under the minimap and those on party frames are Japanese out of combat. Spell tooltips on your action
bar stay Japanese in combat, the cooldown countdown too.

**Are names in English or Japanese?** You choose how names show. The welcome window asks, with an example of each: **English names**, so what you read matches what other players say and what guides call things, or **Japanese names**, which shows the names of people, places, creatures, items, spells, skills and factions in katakana, on tooltips, nameplates, the map, chat and inside quest text. With Japanese names, holding Alt shows the English name, and pointing at a name shows its reading and its English name. Quest titles follow the same choice, and you can change it on the settings page.

**What do the markers mean?** **[未翻訳 / Not Translated]** means the line has no translation yet and is shown in
the game's English. **[要更新 / English Changed]** means the English changed after the line was translated.

Both can be turned off in the settings.

**Which game does it work with?** World of Warcraft: Forever only.

**Does it work with Dialogue UI?** Yes. When you have Dialogue UI installed, its quest, NPC talk and book windows show
the Japanese, with the same key to see the English, word cards and voice. Its buttons, headings and item tooltips
use the game's Japanese words; a few words of its own stay English. Dialogue UI is not needed and not included.

![A Dialogue UI quest window in Japanese, with the quest's names such as Defias Pillager left in English](docs/images/dialogue-ui.jpg)

**Does it work with Ellesmere UI?** Partly. Ellesmere UI draws much of the game's interface itself, and this addon
does not translate Ellesmere UI: its bars, options, chat window and most of its frames stay English. What the addon does is keep its
Japanese readable in the game windows Ellesmere UI restyles (the character window, settings, the mailbox, NPC and
quest windows). Ellesmere UI's fonts have no Japanese letters, so in its options (`/eui`), on the Fonts page, set
Global Font to "WoW Forever Japanese". English text in those windows then uses the same font. With Japanese names
chosen, names also show in Japanese on Ellesmere UI's nameplates and on its target, focus and boss frames. The
addon turns on Ellesmere UI's Show Friendly NPC Nameplates once, so friendly NPCs get Japanese names over their
heads. You can turn it back off in Ellesmere UI's options, and choosing English names puts your old setting back.
For Japanese chat, turn Ellesmere UI's Chat module (EllesmereUI Chat) off in the addon list. Ellesmere UI is not
needed and not included.

**Does it work with other nameplate addons?** Other addons that draw their own nameplates should get Japanese names too,
when you choose Japanese names. If names over friendly NPCs stay English, turn on that addon's friendly NPC
nameplates.

## Credits

The hand-written translations are the work of the Japanese translators of **WoWJapanizer**, **QuestJapanizer** and
**CraftJapanizer_Quest**, who are listed by name in [`ATTRIBUTION.md`](ATTRIBUTION.md). Lines those projects did
not cover are machine-drafted and marked as such in the data. Players whose
fixes ship are credited in the same file.

The bundled Japanese font is IPA UI Gothic, under the IPA Font License v1.0.

## License

GPL-2.0-or-later ([`LICENSE`](LICENSE)). Where the text comes from and what is not ours:
[licensing](docs/legal/licensing.md).

This addon is made by fans. It is not affiliated with or endorsed by Blizzard Entertainment. Game screenshots: ©2004
Blizzard Entertainment, Inc. All rights reserved. World of Warcraft, Warcraft and Blizzard Entertainment are
trademarks or registered trademarks of Blizzard Entertainment, Inc. in the U.S. and/or other countries.

## Contributing

Translation fixes, bug reports and code are welcome: see [`CONTRIBUTING.md`](CONTRIBUTING.md). How it works
and why: [docs](docs/overview.md). What changed in each release: [`CHANGELOG.md`](CHANGELOG.md).

---

## 日本語

World of Warcraft: Forever を日本語で遊べるようにするアドオンです。クエスト、NPC の会話、本、アイテムと呪文のツールチップ、ゲームのインターフェースを日本語で表示します。**Alt** キーを押している間はゲーム本来の英語が表示され、離すと日本語に戻ります。Alt は初期設定のキーで、好きなキーに変更できます。人物・地名・モンスター・アイテム・呪文の名前とクエストのタイトルは、英語か日本語（カタカナ）かを選べます。

逆向きにも使えます。英語を学びたい方は **英語優先**（English first）を選ぶと、ゲームは英語のまま、キーひとつで日本語を表示でき、英語の単語にマウスを合わせると発音と日本語の単語が表示されます。

無料の音声を追加すると、日本語を読み上げることもできます。クエスト、NPC の会話、本のページなど 14,000 行以上を、NPC ごとにゲームでのその NPC 自身の声をもとにした声で読み上げ、誰が何を話しているかをパネルに表示します。

対応しているのは **World of Warcraft: Forever** のみです。WoW Classic や現行の World of Warcraft 用ではありません。

ウェブサイト: [foreverjapanese.com](https://foreverjapanese.com)

Discord: [foreverjapanese.com/discord](https://foreverjapanese.com/discord)（質問、不具合の報告、翻訳の修正、雑談。英語でも日本語でも）

![日本語のクエストウィンドウ。Shadowglen のクエストで、Conservator Ilthalaine などの名前は英語のまま](docs/images/hero.jpg)

### 翻訳の量

| | 日本語化済み |
|---|---|
| クエスト | 5,850 |
| NPC の会話 | 11,872 行 |
| 本 | 923 ページ |
| 手紙 | 209 ページ |
| アイテムのツールチップ | 11,259 |
| 呪文のツールチップ | 20,360 |
| UI | 16,232 |

### インストール

#### CurseForge アプリで

1. CurseForge アプリで **World of Warcraft** を選び、**WoW Forever Japanese** を検索します。
2. ゲームのページ上部で **Forever** のインストール先が選ばれていることを確認します。
3. **Install** を押します。

#### 手動で

1. [リリースページ](https://github.com/zyaga/wow-forever-japanese/releases)から最新版の zip をダウンロードします。
2. Battle.net アプリで World of Warcraft を選び、Forever のバージョンを選んで、「プレイ」ボタン横の歯車メニューから **エクスプローラーで表示**（Windows）または **Finder で表示**（macOS）を開きます。その中の `Interface`、`AddOns` の順にフォルダを開きます（`AddOns` がなければ作成）。
   - Windows: `<World of Warcraft>\<Forever のフォルダ>\Interface\AddOns`
   - macOS: `<World of Warcraft>/<Forever のフォルダ>/Interface/AddOns`
3. ダウンロードした zip をその `AddOns` フォルダに展開します。
4. `AddOns` の中に `WoWForeverJapanese` という名前のフォルダがあることを確認します（フォルダの中にさらにフォルダが入っていないこと）。

#### ゲーム内で有効にする

キャラクター選択画面で **AddOns** を押し、**WoW Forever Japanese** にチェックが入っていることを確認してからログインします。

初めてログインすると、ようこそ画面が開き、使い方を選べます。**日本語を学ぶ**（Study Japanese）、**英語を学ぶ**（Study English）、**日本語で遊ぶ**（Just play）の3つです。1つ選んで **決定** を押すまで、設定は何も変わりません。そのあと、選んだ使い方に合った機能を1ページずつ、画像と使い方つきで紹介します。**次へ** と **戻る** で進めます。設定画面か `/wfj intro` でいつでも開き直せます。

![キャラクター選択画面の AddOns 一覧で WoW Forever Japanese にチェックが入っている画面](docs/images/addon-list.jpg)

#### 日本語音声を追加する

音声は約 2.8 GB の無料の別ダウンロードで、アドオンをインストールしても音声は入りません。音声にはアドオンが必要です。CurseForge アプリで音声を入れるとアドオンも一緒に入り、ゲームもアドオンなしで音声を読み込むことはありません。音声は 10 個の音声パックに分かれています：Levels 1-10 と Levels 1-10 (part 2)、Levels 11-20、21-30、31-40、41-50、Levels 51-60 と (part 2)、(part 3)、Other（本、手紙、自分のキャラクターのセリフ）。ファイルは 64 kbps の MP3 で、声がはっきり聞こえます。

- **CurseForge アプリで:** 先にアドオンを入れてから、**WoW Forever Japanese Voice** を検索して **Install** を押します。すべての音声パックが一緒に入り、更新もアプリが行います。ゲーム内の AddOns 一覧では、アドオンの下に音声パックの行が並びます。チェックは入れたままにしてください。音声パックはアドオンとは別に更新されます。アプリの **Update All** で、すべてまとめて最新にしてください。古いパックや、読み込まれなかったパック（未インストール、または AddOns 一覧でオフ）があると、ログイン時にアドオンがそのパック名を表示します。
- **手動で:** [リリースページ](https://github.com/zyaga/wow-forever-japanese/releases)で名前が **Voice** で始まる最新のリリースを開き、名前に `-all-` と日付が入った zip をすべてダウンロードし（1 つ、または番号付きの複数のパート）、それぞれを同じ `AddOns` フォルダに展開します。全部で `WoWForeverJapanese_Voice` と音声パックごとのフォルダになります。

アドオンの **情報とヘルプ** ページに、音声が入っているか、どのパックが読み込まれたかが表示されます。**音声** ページの設定ひとつで音声をオフにできます。音声のフォルダを削除すれば音声はなくなり、アドオンはそのまま動きます。音声は Qwen3-TTS で作り、それぞれゲームの NPC の声をもとにしています。どの NPC がどの声かは Spoken アドオンに合わせています。クレジットは [`ATTRIBUTION.md`](ATTRIBUTION.md) にあります。

### 使い方

**Alt で英語を表示。** 日本語が表示されているところでは、Alt を押している間だけゲームの英語が表示されます。Alt は初期設定です。Ctrl、Shift、左右どちらかの修飾キー、文字キー、マウスボタンなど、好きなキーに変更できます。

| 日本語 | Alt を押している間 |
|---|---|
| ![日本語のクエストウィンドウ](docs/images/hero.jpg) | ![Alt を押している間の英語のクエストウィンドウ](docs/images/quest-english.jpg) |

**ポップアップ辞書。** クエスト本文、NPC の会話、本のページ、ウィンドウのラベルで日本語の単語にマウスを合わせると、読み方・辞書形・その文脈での短い英語の意味が表示されます。

![クエスト本文の単語の上に読み方と意味が表示されたポップアップ辞書](docs/images/word-card.jpg)

**ツールチップを固定して読む。** ツールチップは、マウスが対象から離れると消えるので、中の単語を指すことができません。ツールチップが出ているときに Ctrl+F を押すと、その場に写しが残り、アイテムやスペルの説明文を含む日本語の単語でポップアップ辞書と単語の保存が使えます。もう一度キーを押すか Esc で閉じます。Ctrl+F は、そのキーがほかに使われていないときに一度だけ設定されます。**キー割り当て** の WoW Forever Japanese 欄で変更できます。

**単語の保存。** ポップアップ辞書が出ている単語を Ctrl+クリックすると、読み方・意味・その文と一緒に単語帳に保存されます。単語帳は次回以降も残り、すべてのキャラクターで共通です。`/wfj words` と入力するか、設定の **単語帳** ページかミニマップボタンのメニューから開くと、単語帳全体がテキストで表示され、テキストファイル、表計算ソフト、Anki にコピーできます。保存の操作は Shift+クリック、Mac の Cmd+クリック、普通のクリックにも変えられ、保存のたびにスクリーンショットを撮ることもできます。単語と文にはふりがなも付くので、そのまま Anki のカードに使えます。古いバージョンのアドオンに戻すと単語帳は消えるので、先にコピーしておいてください。

| ゲーム内 | Anki で |
|---|---|
| ![コピー用のテキストで保存した単語が表示された単語帳ウィンドウ](docs/images/word-list.jpg) | ![保存した単語から作った Anki のカード。ふりがな付きの単語と文、意味、ゲーム内のスクリーンショット](docs/images/anki-card.jpg) |

**Anki アドオン。** パソコン版 Anki（23.10 以降）用の小さなアドオンを入れると、カードを自動で作ります。保存した単語はすべて、文、裏面のふりがな、スクリーンショット、NPC の声による文の音声が付いたカードとして Anki に届きます。手でコピーする必要はありません。インストールは、Anki の **ツール → アドオン → 新たにアドオンを取得** を開き、コード `612475471` を貼り付けて、Anki を再起動します（[AnkiWeb のページ](https://ankiweb.net/shared/info/612475471)）。新しいバージョンは Anki が自動で知らせます。同じアドオンは、[リリースページ](https://github.com/zyaga/wow-forever-japanese/releases)の最新のアドオンのリリース（名前がバージョン番号のもの。**Voice** のリリースではありません）にも `WoWForeverJapanese.ankiaddon` というファイルで置いてあります。Anki で開いてください。World of Warcraft のフォルダは通常の場所から自動で探します。見つからないときは **ツール → WoW Forever Japanese → 設定** でフォルダを選んでください。新しい単語は、ゲームで `/reload` かログアウトをしたあとに Anki に届きます。カードは **WoW Forever Japanese** というデッキに入ります。手で編集したカードはその内容が残り、削除したカードは削除されたままで、学習の進み具合は変わらず、ほかのカードには一切触れません。アドオンを入れる前や更新する前に、すべての端末で Anki を同期しておいてください。新しいバージョンでカードのフィールドが変わると、Anki はどちらか一方のデータを選ぶよう求めます。Anki アドオンはパソコンでのみ動きます。カードはいつもどおり AnkiWeb を通してスマートフォンのアプリにも届きます。

**ゲーム内で学習。** 画面右端の小さなタブに、復習する単語の数が表示されます。クリックすると単語が1枚ずつカードで出ます。保存したときの文の中に単語が示され、答えを見ると読み方と意味が表示されるので、「もう一度」か「正解」で答えます。次に出る時期は Anki と同じ FSRS の方式で決まり、復習する単語がなくなればその日はおしまいです。音声を入れていれば、答えを見たときに保存した文がNPCの声で読み上げられ、単語帳からその録音を Anki 用に書き出すこともできます。カードはタブにたたんだり好きな場所に動かしたりでき、戦闘中は隠れます。`/wfj study`、ミニマップボタンのメニュー、設定の **単語帳** ページからいつでも開き直せ、1日に始める新しい単語の数もそこで決められます。

**英語を学ぶ場合。** 設定ページの **ゲームの文字**（Game text）を **English first** にするか、ようこそ画面で **英語を学ぶ** を選びます。ゲームは本来の英語のまま表示され、Alt を押している間だけ日本語が表示されます。同じキーで、向きが逆になります。クエスト本文、NPC の会話、本のページ、ウィンドウのラベルで英語の単語にマウスを合わせると、発音、その行の翻訳で使われている日本語の単語と読み方、その辞書形が表示されます。名前や *the*、*is*、*of* のような短い語には表示されません。Ctrl+クリックで英語の単語を英語の文と日本語の文と一緒に保存でき、学習カードは英語から出題します。日本語音声は、キーを押している間だけ再生されます。

**単語の習得状況。** どの単語にも **未知**、**学習中**、**既知**、**無視** のいずれかの状態を付けられます。単語にマウスを合わせて Shift+クリックで状態が切り替わり、Shift+右クリックで無視になります。まだ知らない単語には、クエスト本文、NPC の会話、本、ボイスパネル、固定したツールチップで下線が付き（チャットは設定でオンにできます）、次に覚えるとよい単語は薄い緑でハイライトされます。ゲームの文章によく出てくる、まだ知らない単語です。クエスト、NPC のセリフ、本のページには、その文章をどのくらい知っているかが小さく表示され、**単語帳** の設定ページにはゲーム全体の数字が出ます。すでに知っている単語から始めるには、`/wfj known` を開いて、Anki などの単語リストを貼り付けます。コンマ、スペース、タブ、改行のどれで区切ってあっても読み取り、ゲームに出てくる単語を既知にします。単語を保存すると学習中になり、ゲーム内の学習で十分に定着した単語は自動で既知になります。設定の **単語帳** ページで、機能全体、それぞれの下線、ハイライト、表示する場所ごとにオン・オフを選べます。英語優先のときは、英語の単語で同じように使えます。

**チャットの補助。** チャットの行で単語にマウスを合わせると、そこでもポップアップ辞書が出ます。日本語優先なら日本語の単語、英語優先なら英語の単語です。マウスを置いた行の小さなアイコンを押すと、その行が選択された状態で枠に表示されるので、辞書や翻訳サービスにコピーできます。チャット欄の横の「文」ボタンで定型文を開きます。定型文をクリックすると、先頭に小さな点の付いた英語がチャットの入力欄に入り、そのまま送れます。アドオンのない人には普通の英語として届き、アドオンのある人には自分の言語で表示されます。それ以外にだれかが入力した文は変わりません。`/wfj chatwords` で自分のチャット単語を追加でき、設定の **単語帳** ページで機能ごとにオン・オフできます。

**日本語音声。** 音声を入れると（[下記](#日本語音声を追加する)）、クエストの受注・進行・完了の文、NPC のあいさつや会話、本や手紙のページを日本語で読み上げます。合わせて 14,000 行以上です。NPC はそれぞれ、ゲームでのその NPC 自身の声をもとにした声で話すので、英語で聞き慣れた NPC と同じように聞こえます。自分のキャラクターも、射程外などのエラーの一言を、その種族のエラーの声をもとにした声で日本語で話します。本や手紙、物やアイテムから受けるクエストはナレーターが読み、どの行も同じ音量で再生されます。まだ音声のない行は読み上げず、ウィンドウに `[音声なし / No Voice Yet]` と表示されます。

**音声パネル。** 読み上げ中は、画面下のパネルに話している NPC の顔、名前と肩書き、読み上げ中の日本語が 1 文ずつ表示されます。どの単語にもポップアップ辞書が使えます。パネルは声に合わせて単語ごとに進み、文が始まるとページが切り替わり、話している単語に淡い色が付きます。ウィンドウを閉じても読み上げは続くので、NPC の話を聞きながら先へ進めます。その間に始まった行はパネルの上の一覧で順番を待ち、クリックするとすぐに再生できます。Alt を押している間は、声はそのままでパネルにその行の英語が表示されます。パネルにマウスを合わせると、一時停止・もう一度再生・全文表示・閉じるのボタンが出ます。一時停止の両側にある小さな矢印で、前の文や次の文から再生できます。クエストログにも再生ボタンがあり、受けたあとのクエストの文も聞けます。パネルは移動でき、小さな帯の表示、暗い背景、オフに切り替えられます。

**マーカー。** まだ翻訳のない行は **[未翻訳 / Not Translated]** と表示され、英語のままになります。翻訳後に英語が変わった行には **[要更新 / English Changed]** が付きます。どちらも非表示にできます。

**英語のまま残るテキスト。** NPC の会話、クエストの進行中や報告時の文章、チャットに出る NPC のセリフなど、一部の英語はゲームのファイルに入っておらず、プレイヤーが目にしたときにだけサーバーから届きます。まだ誰も記録していない行には日本語訳がないため、**[未翻訳 / Not Translated]** マーカー付きの英語のまま表示されます。アドオンはこうした行をプレイ中に記録します（下記）。誰かが送ってくれれば、以降の更新で翻訳されます。

**設定。** **Esc > オプション > AddOns > WoW Forever Japanese**、または `/wfj config` で開きます。翻訳全体や項目ごとのオン・オフ、日本語優先と英語優先の切り替え、もう一方の言語を表示するキーの変更、翻訳を切り替えるキーの設定、マーカー・ポップアップ辞書・ミニマップボタンの表示を切り替えられます。音声を入れている場合は、**音声** ページで読み上げる内容と音声パネルの見た目を設定できます。各ページの **初期設定に戻す** ボタンは、そのページの設定だけを元に戻します。

![アドオンの設定画面](docs/images/settings.jpg)

**まだ翻訳のない英語の記録。** ゲームに表示された英語のうち、アドオンに日本語訳がないもの（クエスト本文、NPC のセリフとその NPC の ID、アイテムと呪文の説明、NPC の名前）は、あとで翻訳できるようにアドオンの設定ファイルに記録されます。クラスと種族は保存されます。ゲームの文章の一部がそれによって変わるためです。クエストウィンドウを開くたびに、表示した NPC の数値 3 つ（ID、性別、モデル ID）も記録されます。すでに日本語になっているクエストでも記録され、その行をその NPC 自身の声で読み上げるために使われます。キャラクター名、アカウント、レルム、位置は保存されません。自分で送らない限り、どこにも送信されません。初期設定ではオンで、最初にチャットでお知らせします。設定の **英語テキスト収集** でオフにできます。

**記録した英語の送り方。** 設定の **英語テキスト収集** ページで **英語を送る** をクリックします（`/wfj collector send` と入力しても同じです）。まだ送っていない行が 1 つのリンクにまとめられたウィンドウが開きます。リンクをコピーして（クリックして Ctrl+C）ブラウザで開くと、入力済みの GitHub の Issue フォームが開きます。ウィンドウに 2 つ目の欄があるときは、リンクに入りきらない長さです。その文字列もフォームの欄に貼り付けてください。Issue を送信したら、ゲーム内で **送信しました** をクリックします。次回は新しい行だけを送ります。その時点で翻訳がある行は除かれます。貼り付けられないほど長いとウィンドウに表示されたときは、保存ファイルを zip にして同じフォームにドラッグするよう案内されます（ログイン後に遊んだ場合は先に `/reload` してください）。

**送信待ちのお知らせ。** まだ送っていない行が 10 以上あると、ログイン時と /reload 時に小さなウィンドウが開き、その数と **英語を送る**・**あとで** ボタンが表示されます（1 日 1 回まで）。止めるには、そのウィンドウの **今後は知らせない** にチェックを入れるか、`/wfj collector remind off` と入力するか、**英語テキスト収集** ページの **集めた英語が送信待ちのときに知らせる** をオフにします。送っていない行があるあいだは、ミニマップボタンの右クリックメニューにも件数付きの **集めた英語を送る** が表示されます。

![英語テキスト収集の設定画面。手順と「英語を送る」ボタンがある](docs/images/collector-ja.jpg)

### 翻訳の問題を報告する

1. ミニマップの **字** ボタン（または `/wfj fix`）を押します。

   ![ミニマップの字ボタンとそのツールチップ](docs/images/report-minimap.jpg)

2. 直前に読んだ行から選び、何が問題かを選びます。よりよい日本語を書くこともできます。**報告を送る** を開いて報告文をコピーします。

   ![行を選んで理由を選ぶ報告ウィンドウ](docs/images/report-window.jpg)

3. [翻訳の報告フォーム](https://github.com/zyaga/wow-forever-japanese/issues/new?template=translation-report.yml)に貼り付けます。1 分以内に自動チェックの結果がコメントされます。あなたの日本語が採用された場合は、指定した名前でクレジットに載ります（Issue とクレジットは公開されます）。

   ![GitHub の翻訳の報告フォーム](docs/images/report-issue.jpg)

GitHub アカウントがなければ、[Discord](https://foreverjapanese.com/discord) の **#translation-fixes** にその行かスクリーンショットを投稿してください。

### 不具合や提案を送る

`/wfj bug` と入力します（**字** ボタンを右クリックして **不具合・提案を報告** を選ぶか、設定の About ページのボタンでも開けます）。リンクが入ったウィンドウが開きます。リンクをコピーして（クリックして Ctrl+C）ブラウザで開くと、ゲームのビルド、アドオンのバージョン、アドオン自身のファイルで起きた Lua エラーが入力済みの不具合報告フォームが開きます。起きたことを書いて Issue を送信したら、ゲーム内で **送信しました** をクリックします。次回は新しいエラーだけを送ります。ウィンドウに 2 つ目の欄があるときは、その文字列をフォームの Lua エラー欄に貼り付けてください。ウィンドウ上部で **提案** を選ぶと、提案フォームへのリンクになります。GitHub アカウントが必要で、Issue は公開されます。BugSack などのアドオンを使っている場合は、そちらが先に Lua エラーを取得します。ウィンドウにその旨が表示されるので、そこからこのアドオンのエラーを貼り付けてください。

GitHub アカウントがなければ、[Discord](https://foreverjapanese.com/discord) の **#bug-reports** に投稿してください。起きたこと、アドオンのバージョン（`/wfj version` で表示）、BugSack の Lua エラーがあればそれも書いてください。

### よくある質問

**バフのツールチップが英語になることがあるのはなぜ？** 理由は二つあります。

- **戦闘中。** ゲームはミニマップの下のアイコンがどのバフなのかをアドオンに隠すため、そのツールチップは戦闘が終わるまでゲームの英語のままです。戦闘が終わると日本語に戻ります。
- **ターゲットフレーム。** ここに表示されるバフとデバフは常に英語です。ゲームがそのツールチップを、アドオンが触れることのできないウィンドウに表示するためです。

ミニマップの下の自分のバフとパーティーフレームのバフは、戦闘外なら日本語で表示されます。アクションバーの呪文のツールチップは戦闘中も日本語で、クールダウンの残り時間も表示されます。

**名前は英語ですか、日本語ですか？** 名前の表示は選べます。ようこそ画面で、それぞれの例を見て選びます。**英語の名前** は、ほかのプレイヤーの会話や攻略情報と同じ名前のまま読めます。**日本語の名前** は、人物・地名・モンスター・アイテム・呪文・スキル・勢力の名前を、ツールチップ、ネームプレート、マップ、チャット、クエスト本文の中でカタカナで表示します。日本語の名前では、Alt を押している間は英語の名前に戻り、名前にマウスを合わせると読み方と英語の名前が表示されます。クエストのタイトルも同じ選択に従い、設定ページであとから変更できます。

**マーカーは何を表している？** **[未翻訳 / Not Translated]** はまだ翻訳がなく、ゲームの英語のまま表示されている行です。**[要更新 / English Changed]** は翻訳のあとで英語の原文が変わった行です。

どちらも設定で非表示にできます。

**どのゲームで使える？** World of Warcraft: Forever 専用です。

**Dialogue UI と一緒に使える？** 使えます。Dialogue UI を入れている場合、そのクエスト、NPCとの会話、本のウィンドウにも日本語が表示され、英語を見るキー、単語カード、音声もそのまま使えます。ボタン、見出し、アイテムのツールチップにはゲームの日本語が使われます。Dialogue UI 独自の言葉の一部は英語のままです。Dialogue UI は必須ではなく、このアドオンには含まれていません。

![日本語で表示された Dialogue UI のクエストウィンドウ。Defias Pillager などの名前は英語のまま](docs/images/dialogue-ui.jpg)

**Ellesmere UI と一緒に使える？** 一部だけです。Ellesmere UI はゲームのインターフェースの多くを自分で描きますが、このアドオンは Ellesmere UI 自体を翻訳しません。Ellesmere UI のバー、設定、チャットウィンドウ、ほとんどのフレームは英語のままです。このアドオンの日本語が表示されるのは、Ellesmere UI が描き直すゲームのウィンドウ（キャラクター、設定、メールボックス、NPC やクエストのウィンドウ）です。Ellesmere UI のフォントには日本語の文字がないため、設定（`/eui`）の Fonts ページで Global Font を「WoW Forever Japanese」にしてください。そのウィンドウの英語も同じフォントで表示されます。名前を日本語で表示する設定にすると、Ellesmere UI のネームプレートと、ターゲット、フォーカス、ボスのフレームでも名前が日本語になります。友好的な NPC の頭上にも日本語の名前が出るように、このアドオンは Ellesmere UI の「Show Friendly NPC Nameplates」を一度だけオンにします。Ellesmere UI の設定でオフに戻すこともでき、英語の名前を選ぶと元の設定に戻ります。チャットを日本語にするには、アドオン一覧で Ellesmere UI の Chat モジュール（EllesmereUI Chat）をオフにしてください。Ellesmere UI は必須ではなく、このアドオンには含まれていません。

**ほかのネームプレートのアドオンと一緒に使える？** 名前を日本語で表示する設定にすると、独自のネームプレートを描くほかのアドオンでも名前が日本語になるはずです。友好的な NPC の頭上の名前が英語のままなら、そのアドオンで友好的な NPC のネームプレートをオンにしてください。

### クレジット

手書きの翻訳は、**WoWJapanizer**、**QuestJapanizer**、**CraftJapanizer_Quest** の翻訳者の皆さんによるものです。翻訳者の名前は [`ATTRIBUTION.md`](ATTRIBUTION.md) に記載しています。これらのプロジェクトが扱っていない行は機械で下訳したもので、データ上でその旨を記録しています。報告から採用された修正の提供者も同じファイルに記載します。同梱のフォントは IPA UI ゴシック（IPA フォントライセンス v1.0）です。

### ライセンス

GPL-2.0-or-later（[`LICENSE`](LICENSE)）。翻訳の出典などは[ライセンスの説明](docs/legal/licensing.md)（英語）を参照してください。

このアドオンはファンが制作したものです。Blizzard Entertainment とは関係がなく、承認も受けていません。ゲーム画面: ©2004 Blizzard Entertainment, Inc. All rights reserved. World of Warcraft、Warcraft、Blizzard Entertainment は、米国およびその他の国における Blizzard Entertainment, Inc. の商標または登録商標です。

### 開発に参加する

翻訳の修正、不具合の報告、コードの変更を歓迎します。詳しくは [`CONTRIBUTING.md`](CONTRIBUTING.md)（英語）をご覧ください。仕組みと設計の理由は[ドキュメント](docs/overview.md)（英語）、各リリースの変更点は [`CHANGELOG.md`](CHANGELOG.md) にあります。
