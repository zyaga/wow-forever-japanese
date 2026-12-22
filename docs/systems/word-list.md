# Word list

> The player's saved words: the save click on a highlighted word keeps it, with its reading, meaning and sentence, in an account-wide list that an export window turns into tab-separated text for a text file, a spreadsheet or Anki. Code: `Core/Words.lua`, `UI/Readings.lua` (reads the save click), `UI/WordSave.lua` (saves), `UI/ReadingPopup.lua` (the card's hint), `UI/WordsWindow.lua`, `UI/StudyVoice.lua` (the export's audio), `Core/AnkiExport.lua` (the copy for the Anki add-on), the Words page in `UI/Options.lua`, `UI/OptionsText.lua`, `UI/MinimapButton.lua`, `UI/Slash.lua`, the `words.saveClick` and `words.screenshot` settings in `Core/Settings.lua`, the `words` load step and the `ankiexport` logout step in `Main.lua`. Decisions: [ADR-069](../adr/069-saved-word-list.md), [ADR-081](../adr/081-english-first-and-english-word-cards.md) (English entries), [ADR-092](../adr/092-a-saved-words-sentence-audio-is-found-not-stored.md) (the sentence's audio), [ADR-110](../adr/110-a-ready-made-export-for-the-anki-add-on.md) (the copy for the Anki add-on).

## Purpose
A learner who meets a word worth keeping can save it without leaving the game, and later study it elsewhere. The list holds what the [word card](readings.md) already shows (the word, its reading, its dictionary form and meaning) plus the sentence it came from, so a card made from it has context. The addon keeps the list and shows it as text. It never talks to another program and cannot write a file of its own: everything it keeps is in its saved variables, which the client writes. At logout and `/reload` it also saves a ready-made copy of the whole list there, `WFJ_Anki`, which the [Anki add-on](anki-add-on.md) reads to make cards by itself ([below](#the-anki-add-on)).

## How it works
```mermaid
sequenceDiagram
  participant U as Player
  participant V as UI/Readings (cover)
  participant SV as UI/WordSave
  participant W as Core/Words
  participant S as WFJ_Words
  participant X as UI/WordsWindow
  U->>V: point at a word (tint, card)
  U->>V: Ctrl+click (press and release on the same word)
  V->>SV: release(cover, word)
  SV->>SV: modifiers match words.saveClick?
  SV->>W: add({ kind, id, surface, text, first, last, word, reading, lemma, lemmaReading, meaning, questTitle }, time())
  W->>S: new entry (or "exists" / "refused")
  SV->>V: flash (hideCard / reshow around a screenshot)
  SV->>U: chat line (after the screenshot when one is taken)
  U->>X: /wfj words, the Words page, the minimap menu
  X->>W: export({ images, audio }, date)
  X->>U: tab-separated text, selected for Cmd+C / Ctrl+C
```

### Saving
The save click is read by `UI/Readings` while the mouse is over a covered word and handed to `UI/WordSave`, which checks the modifiers and saves; the cover never takes the click ([Readings → Saving a word](readings.md#saving-a-word)). The setting `words.saveClick` picks it: `ctrl` (default), `shift`, `meta` (Cmd, Mac client only), `click` (no modifier) or `off`. It is never the reveal key's own modifier; changing the reveal key onto it moves it to the next free choice ([Settings → The save click and the reveal key](settings.md#the-save-click-and-the-reveal-key)).

`Words.add(input, now)` returns:
- `added`: a new entry. The tint flashes and chat prints `WFJ: Saved: <word> (N words) ・ 保存しました：<word>（N語）`, both languages on one line.
- `exists`: an entry with the same key is already in the list; nothing changes. Chat prints `Already saved: <word>`.
- `refused`: the list was saved by a newer addon version (below), or the input is incomplete. Chat prints that the list cannot be changed here.

**A chat word.** The save click works on a word card on a chat line too ([Chat tools → Word cards on chat lines](chat-tools.md#word-cards-on-chat-lines)). `UI/ChatCards` reads the click by its own poll, the same way, and hands `UI/WordSave` a cover of its own whose kind and id are both `chat`. The text it saves from is the stretch of the line the word sits in; on a line a player typed that stretch starts where the message starts, so the sentence is what the player typed, without the sender and the line's opening words ("[Name] says: "). The key is `chat:chat:<dictionary form or word>`, so a word saved once from chat is not added again from another chat line.

### The key
An entry's key is `<kind>:<id>:<dictionary form>`, or `<kind>:<id>:<word>` when the word has no dictionary form (a word with no meaning, or a class / race word). `kind` and `id` are the reading row's: `quest.description:456`, `gossip:<16-hex English hash>`, `ui:<string key>`, `book:<English hash>`, and `chat:chat` for every word saved from a chat line. So:
- the same word saved again from the same text is not added twice, even as another inflection (倒して and 倒した in one quest description share 倒す);
- the same word from another quest, NPC line, page or label is a new entry, with its own sentence (chat is one source: a chat word is saved once);
- a reworded translation keeps its key, because the key holds no Japanese line text.

The key index is rebuilt from the entries on load and kept in memory only; it is never saved.

### An entry
| field | holds |
|---|---|
| `key` | the key above |
| `word`, `reading` | the word as shown and its whole reading |
| `lemma`, `lemmaReading` | the dictionary form and its reading (empty when the word has none) |
| `meaning` | the word card's meaning, whether or not meanings are shown; empty when none. A class or race word's meaning is its English name, as its card shows ("Druid (a class)") |
| `sentence` | the Japanese sentence around the word, as shown |
| `wf`, `wl` | the word's first and last byte inside `sentence` |
| `kind`, `id` | the reading row's kind and id |
| `source` | where it was shown: `quest`, `gossip`, `book`, `window`, `item`, `spell` or `chat` |
| `questId`, `questTitle` | for a `quest.*` kind only: the quest id and the shipped Japanese quest title |
| `saved` | `time()` at the save |
| `shot` | the screenshot's file name, when one was taken |

- **The sentence** is cut at 。！？!? or a line break on each side of the word and kept whole, however long it is (a quest paragraph with no full stop is kept up to its line breaks), so the study card and Anki show the sentence the voice reads. It is the Japanese the player saw, so where the line names the character it holds the character's name: the player's own data, on the player's own machine.
- **The source** comes from the surface the word was shown on: `questframe.*` and `questmap.*` are `quest` (a quest-window line keyed by its English, such as a conditional description, is still quest text, with no quest id); `gossip` is `gossip`; `itemtext` is `book`; on the voice panel a `quest.*` kind is `quest`, `book` is `book` and anything else `gossip`; every other surface is `window`. On a [frozen tooltip](readings.md#tooltip-text-and-the-frozen-tooltip) the line's kind decides: `item.*` is `item`, `spell.*` is `spell`, `ui` is `window` and `quest.title` is `quest`. A word saved from a chat message has the kind and the source `chat`.
- Tabs and line breaks inside any field become spaces, so a field never breaks the export's columns.

### English entries
In English first the save click on an English word saves that word ([Readings → English word cards](readings.md#english-word-cards), [ADR-081](../adr/081-english-first-and-english-word-cards.md)). It is an entry like any other, with `lang = "en"`; an entry without `lang` is a Japanese word and behaves as before.

| field | holds, for an English entry |
|---|---|
| `key` | `<kind>:<id>:en:<word lower-cased>` |
| `lang` | `"en"` |
| `word` | the English word as the line wrote it |
| `reading` | how it is said (its pronunciation), or empty when the table has none |
| `lemma`, `lemmaReading` | empty: an English entry has no dictionary form |
| `meaning` | the Japanese word the shipped translation uses for it in that line, with its reading in brackets when the reading differs |
| `sentence`, `wf`, `wl` | the English sentence the client showed, cut at . ! ? and line breaks, and the word's place in it |
| `jaSentence` | the sentence of the line's shipped Japanese that holds the Japanese word (`WordSave.japaneseSentence`), with the player's name and class filled in as the game shows them; empty when the line or the word is not found, and always empty for a chat word (no shipped line stands behind what a player typed) |

The other fields (`kind`, `id`, `source`, `questId`, `questTitle`, `saved`, `shot`) are as above. The same English word saved again from the same text is not added twice, whatever its capitals; the same word from another line is a new entry. The English sentence is what the client showed this player, kept in the player's own `WFJ_Words` on their machine and never shipped, like the names and lines the voice panel keeps.

In the export an English entry fills the same columns. **Meaning** holds the Japanese word, then `<br>` and the Japanese sentence. **Word (furigana)** is the English word as it is and **Sentence (furigana)** is the English sentence with the word in bold: English takes no furigana brackets. **Dictionary form** and **Its reading** are empty.

### Persistence
The list is the SavedVariables table `WFJ_Words`, account-wide (every character shares one list):

```lua
WFJ_Words = { schema = 1, entries = { <entry>, … }, everSaved = true | nil }
```

- `Main.lua` loads it with `WFJ_Words = step("words", function() return WFJ.Words.load(WFJ_Words) end) or WFJ_Words`: a load that fails keeps the saved table, so the client never writes an empty list over it. The failure is listed in `WFJ.initErrors` under `words`.
- `Words.load` keeps entries in their saved order, drops anything that is not an entry with a string key, and keeps the first of two entries with the same key. A missing or garbled table starts an empty list without an error.
- `everSaved` is set by the first save and kept through Clear all. The word card's hint shows until it is set.
- The client writes SavedVariables on `/reload`, logout and a normal exit. A crash loses the words saved since the last of those.

**Versions.** A list saved by a newer addon version (a higher `schema`) is kept exactly as it is: saving, Remove last and Clear all are refused with a chat line, and it is never written in this version's shape. Export still works; every field goes through the same cleaning, so a missing field is an empty column. An older addon version does not list `WFJ_Words` in its TOC, so the client drops the table at that version's first logout. A player going back to an older version exports the list first.

### Screenshots
With `words.screenshot` on (off by default), a save also takes a game screenshot:

1. The word card (or the reading box) hides; the gold tint stays, so the image shows which word was saved.
2. `Screenshot()` runs, and the save waits for the client's answer.
3. On `SCREENSHOT_SUCCEEDED` the entry's `shot` is set to `WoWScrnShot_<MMDDYY>_<HHMMSS>.<ext>`, from the local time at the event and the screenshot format setting (`GetCVar("screenshotFormat")`: `jpeg` / `jpg` → `jpg`, `png`, `tga`; anything else `jpg`). On `SCREENSHOT_FAILED` `shot` stays empty.
4. Then the chat line prints, so it is not in the image, and the card shows again.

The file name pattern and the CVar name are not verified yet; the [in-game check](../testing/strategy.md#word-list-checklist) settles them. The client writes the image into the Forever client's `Screenshots` folder; the addon never reads that folder. A screenshot the player takes by hand is not linked to any word.

### Export
`/wfj words`, the Words page's **Export the word list** button and **Export words (N)** in the minimap button's menu all call `WordsWindow.open()`: one tool window (Esc closes it) with the whole list as text in a read-only scrolling box, selected when the window opens.

```
#separator:Tab
#html:true
#columns:Key	Word	Reading	Dictionary form	Its reading	Meaning	Sentence	Source	Quest ID	Quest	Saved	Word (furigana)	Sentence (furigana)
quest.description:456:少し	少し	すこし	少し	すこし	a little	…<b>少し</b>…	quest	456	<Japanese quest title>	YYYY-MM-DD HH:MM	少[すこ]し	…<b>少[すこ]し</b>…
```

- The three header lines are Anki's text import headers (Anki 2.1.54 or later): tab separator, fields hold HTML, and the column names. A spreadsheet shows them as three extra rows.
- **Word (furigana)** and **Sentence (furigana)** are in Anki's furigana format, for a card that shows them with `{{furigana:Field}}`: `用心[ようじん]しろ`, a space before a kanji run that follows other text. A word's reading is split around the kana the word is written with (they appear unchanged in the reading), so kana stays outside the brackets: `引[ひ]き 出[だ]し`. When the kana cannot be placed, or could be placed two ways, the whole word takes one bracket. The sentence gets a reading on every word the line's reading list holds, looked up again by the entry's source when the list is exported (so words saved earlier get it too), with the saved word in bold; a line no longer shipped gets only the saved word's reading.
- One line per entry, in saved order. The sentence wraps the word in `<b>…</b>` by its byte offsets, never by searching for the word, so the right one of two equal words is bold. The date is local time, `%Y-%m-%d %H:%M`.
- **Include images** adds an `Image` column: an HTML image tag whose source is the entry's screenshot file name, or empty, and shows two copy boxes: the Screenshots folder of the Forever client, and Anki's media folder (`collection.media` of Anki's first profile, on a Mac and on Windows). The player copies the images there for Anki to find them.
- **Include audio** (shown only while a voice pack is loaded) adds an `Audio` column after `Image`: each sentence in its NPC's recorded voice, as Anki sound tags, `[sound:<file>]` for each of the sentence's files in order, with the pack's own file name, or empty when the sentence has none. `UI/StudyVoice` finds the files the same way the study card does ([Study → The sentence's voice](study.md#the-card), [ADR-092](../adr/092-a-saved-words-sentence-audio-is-found-not-stored.md)); `Core/Words` takes the cell as a callback (`opts.audio(entry)`) and stays pure. Ticked, the window also shows, under the box:
  - the steps in both languages, with the count: copy these N sound files into Anki's media folder (the box below); each line below is one file inside the game's folder `World of Warcraft/_forever_/Interface/AddOns`, which stands on a line of its own in gold; find each file, copy it, paste it into Anki's media folder, then import the word list into Anki;
  - a copy box with Anki's media folder for the player's system, picked by `IsMacClient`: `~/Library/Application Support/Anki2/User 1/collection.media` on a Mac, `%APPDATA%\Anki2\User 1\collection.media` on Windows (User 1 is Anki's first profile; the line tells players who renamed it to use their own profile's name);
  - the file list (`StudyVoice.fileList`): each file once, one a line as `<pack folder>/Sound/<file>` (the AddOns folder is said once above, so a line does not wrap), sorted so one folder's files sit together.

  An addon cannot copy files or learn where the game is installed, so the folders are named from the World of Warcraft folder the player knows, and the player copies the files by hand in Finder or Explorer, as for the screenshots. The files keep the packs' names, so the sound tags find them. A list with no recording to copy says so in the box. Anki cannot stop a file partway, so a sentence that shares its last file with the next sentence plays the whole file there (the study card stops at the sentence's end). Unticked, the export is exactly what it was without the box.
- The window says to press Cmd+C (Mac) or Ctrl+C (Windows), and to make Key the first field of the Anki note type: Anki matches duplicates on the first field, so importing the list again updates those notes instead of adding them twice.
- There is no Copy button: the Forever client blocks `CopyToClipboard` for addons (an addon's call raises `ADDON_ACTION_FORBIDDEN`, seen in game), so the selected text and Cmd+C / Ctrl+C are the way to copy. The game's font has no symbol for a tab, so the tabs between columns show as small boxes; the copied text holds real tabs.
- **Remove last** removes the newest entry. **Clear all** clears only on a second click within 5 seconds (as the collector's Clear does). Both are refused for a list from a newer version.
- With no words, the window says how to save one. A word saved while the window is open shows in the text at once.
- Under everything else, one line in both languages says the Anki add-on does all of this by itself (cards, images and audio) and that new words reach Anki after `/reload` or logout, with the add-on's address (`WordsWindow.ADDON_URL`, the Anki section of the site) in a copy box. The line moves down with the rows above it (`layAddon`), so the window's other rows stay where they were.

The export holds the addon's own Japanese, readings and meanings, the player's own data (sentences, dates, file names) and, with Include audio, voice pack folder and file names. For a Japanese word it holds no English game text. An [English entry](#english-entries) holds the English word and the English sentence the client showed the player.

### The Anki add-on
The [Anki add-on](anki-add-on.md) turns the list into Anki cards with no copying by hand. The addon's part is one table, written at logout and `/reload` (the `ankiexport` step, last in the `PLAYER_LOGOUT` branch of `Main.lua`, so a fault in it costs none of the tables before it):

```lua
WFJ_Anki = { schema = 1, written = <time()>, voice = <a voice pack is loaded>, rows = { <row>, … } }
```

- `Core/AnkiExport.build(entries, now, deps)` makes one row per entry, in saved order, from the same helpers the export uses: `Words.bold` for the sentence, `Words.furigana` and `Words.sentenceFurigana` for the furigana, and `StudyVoice.find` (handed in by `Main.lua`, so Core stays free of UI) for the sound files, written `<pack folder>/Sound/<file>` in play order.
- It is rebuilt from the whole list each time, so a word saved before this version gets its furigana and audio too. A list from a newer addon version is still copied, as the export window still exports it.
- A fault while building keeps the table that was loaded and records `ankiexport` in the problem log. With no voice pack loaded, `voice` is false and every row's audio list is empty.
- Nothing in the game reads `WFJ_Anki`; it holds nothing `WFJ_Words` and the export do not already hold, plus pack folder and file names. An older addon version does not list it in its TOC, so the client drops it at that version's first logout.

The table shape and the add-on's side are in [Anki add-on](anki-add-on.md); the decision is [ADR-110](../adr/110-a-ready-made-export-for-the-anki-add-on.md). The export window stays for spreadsheets, text files and players without the add-on.

### Studying it
The list can also be studied in game, one card at a time, on an FSRS-6 schedule ([Study](study.md), [ADR-071](../adr/071-study-the-word-list-in-game.md)). The study state lives beside the list in its own SavedVariables table, `WFJ_Study`, keyed by the same key and holding numbers only; it is pruned to the list at load and after **Remove last** and **Clear all**, so a word removed and saved again starts as new. The export is unchanged by it: no study column, no change to any line. A word's sentence audio is never stored in the list: the study card and Include audio find it each time from the shipped line and the loaded packs, so the list keeps `schema = 1` and words saved earlier get audio too. Studying in game and studying in Anki keep separate schedules; neither the addon nor the Anki add-on reads or writes the other's.

### Word status
Saving a word moves its [word status](word-status.md) up: a saved word with no status becomes Learning, and a word that is already Learning, Known or Ignored keeps its status. `Core/WordStatus.sync` runs at load and on the list's change event, `words`, and never moves a status down. A word whose study card grows stable becomes Known ([Study → Word status](study.md#word-status)).

### Where to find it
- **The word card** shows a grey hint, `Ctrl+click: save word ・ Ctrl+clickで単語を保存` (naming the chosen click), until the first save ever; nothing while the save click is `off`.
- **The About page line and the word list window's empty state** say how to save a word, naming the save click as set. With the save click off, the empty window has its own sentence, which says to turn it on in the Words settings.
- **The About page**'s readings line names the save click (or, with it off, only the word cards) and `/wfj study`; its command list names `/wfj words`.
- **The Words settings page** (単語帳): what the list is, the save click, the screenshot setting, how many words are saved, and the export button ([Settings → Settings pages](settings.md#settings-pages)).
- **The minimap button**'s right-click menu: **Export words (N)**.

## Key files
- `addon/WoWForeverJapanese/Core/Words.lua`: load, key, source, sentence cut, add, remove last, clear, export, screenshot name, the save-click choices (`matches`, `hidden`, `nextFree`) (pure: no frames, no globals)
- `addon/WoWForeverJapanese/UI/Readings.lua`: the poll, and the flash / hide card / reshow hooks
- `addon/WoWForeverJapanese/UI/WordSave.lua`: the save: the modifiers, the entry, the screenshot sequence, the chat lines, the hint text
- `addon/WoWForeverJapanese/UI/ChatCards.lua`: the save click on a chat word and its sentence (`ChatCards.sentence`)
- `addon/WoWForeverJapanese/UI/ReadingPopup.lua`: the hint line on the card
- `addon/WoWForeverJapanese/UI/WordsWindow.lua`: the export window (it follows the `words` event, as the study queue does), Include images and Include audio
- `addon/WoWForeverJapanese/UI/StudyVoice.lua`: `cell` (an entry's Anki sound tags) and `fileList` (the files to copy, one `<pack folder>/Sound/<file>` a line, sorted)
- `addon/WoWForeverJapanese/Core/Study.lua`, `Core/Fsrs.lua`, `UI/StudyWindow.lua`: studying the list ([Study](study.md))
- `addon/WoWForeverJapanese/UI/Options.lua`, `UI/OptionsText.lua`: the Words page and every string, in English and Japanese
- `addon/WoWForeverJapanese/UI/MinimapButton.lua`, `UI/Slash.lua`, `UI/IntroWindow.lua`: the other ways in
- `addon/WoWForeverJapanese/Core/Settings.lua`: `words.saveClick` (its `choiceHidden` and `check`), `words.screenshot`, the move on a reveal key change (a `revealKey` listener)
- `addon/WoWForeverJapanese/Core/AnkiExport.lua`: the rows of `WFJ_Anki` (pure)
- `addon/WoWForeverJapanese/Main.lua`: the `words` load step and the `ankiexport` logout step; `WoWForeverJapanese.toc`: `WFJ_Words` and `WFJ_Anki` in `## SavedVariables`
- `tests/lua/spec/words_spec.lua`, `tests/lua/spec/words_window_spec.lua`, `tests/lua/spec/words_click_spec.lua`, `tests/lua/spec/settings_spec.lua`, `tests/lua/spec/anki_export_spec.lua`

## Invariants
- For a Japanese word, no English game text is stored or shown. An English entry keeps the English word and sentence the client showed this player, in the player's own saved variables, never shipped. Otherwise the list holds the shipped Japanese, readings, meanings (a class or race card's English name is the meaning its card already shows), Japanese quest titles and source keys (a gossip or book key is a hash, not text). [Principle 3](../architecture/principles.md#3-japanese-by-default-english-one-key-away).
- Entries are keyed by source and dictionary form, never by position. [Principle 5](../architecture/principles.md#5-every-translation-is-keyed-by-the-game).
- The cover never takes clicks (its clicks are off and passed on to its parent, the frame the text sits in): the save click is read by polling, so every click, drag and wheel scroll reaches the frame it reached before. A press that ends after the cover moved (a window dragged by its text, the voice panel) is a drag, not a save.
- One screenshot at a time: a save while one is still waiting for the client's answer takes none and prints at once. The file is named after the time of the capture, not of the answer. A wait the client never answers ends after 5 seconds: the card comes back, the line prints, and the next save can take a screenshot again.
- A failed load never replaces the saved list, and a list from a newer version is never written.
- The addon never reads the Screenshots folder and never writes a file of its own. With the export window the player moves the text, the images and the sound files; with the Anki add-on, the add-on reads them from the game's folder.

## Edge cases
- **Meanings off.** A kanji word still saves with its dictionary form and meaning (they come from the meaning table, not from the card on screen). A kana word is not a hover target with meanings off, so it cannot be saved then.
- **A word with no meaning** saves with empty dictionary form and meaning, keyed by the word itself.
- **Combat.** Saving works in combat: nothing in the poll, the save or the screenshot is a protected call.
- **The voice panel.** A Ctrl+click on its sentence saves the word, and the click also reaches the panel as any click there does (an unlocked panel takes it; a locked one passes it to the world).
- **A very short click** (press and release within one frame) is missed: the poll never sees the button down.
- **A long list** makes long text; the box has no letter limit.
- **The reveal key moved onto the save click.** The save click moves to the next free choice with a chat line; at load the move is silent.

## Related
- [Readings](readings.md) · [Anki add-on](anki-add-on.md) · [Study](study.md) · [Chat tools](chat-tools.md) · [Word status](word-status.md) · [Settings](settings.md) · [ADR-069](../adr/069-saved-word-list.md) · [ADR-071](../adr/071-study-the-word-list-in-game.md) · [ADR-092](../adr/092-a-saved-words-sentence-audio-is-found-not-stored.md) · [ADR-110](../adr/110-a-ready-made-export-for-the-anki-add-on.md) · [ADR-039](../adr/039-word-meanings-written-in-context.md) · [Testing → Word list checklist](../testing/strategy.md#word-list-checklist) · [App capabilities → Word list](../app-capabilities.md#word-list) · [Glossary](../glossary.md)
