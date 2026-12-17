# Anki add-on

> A small add-on for desktop Anki (23.10 or later) that reads the game's saved file and turns every saved word into an Anki card by itself, with its screenshot and its sentence's audio. Two halves: the addon writes a ready-made copy of the word list at logout and `/reload` (`Core/AnkiExport.lua`, the `ankiexport` step in `Main.lua`), and the add-on in `anki-addon/wfj_anki/` reads it and writes notes. Decisions: [ADR-110](../adr/110-a-ready-made-export-for-the-anki-add-on.md), [ADR-117](../adr/117-a-chosen-note-types-notes-are-known-by-a-tag.md) (notes on a note type the player chose), [ADR-118](../adr/118-the-anki-add-ons-decks-are-kept-by-id.md) (decks and the note type kept by id).

## Purpose
The [word list](word-list.md)'s export window makes a player copy text, import it and then copy every screenshot and sound file into Anki's media folder by hand, again for each new word. The add-on does all of that: after the player installs it (and points it at the World of Warcraft folder if it is not found), saved words show up in Anki as finished cards, with furigana on the back, the screenshot and the sentence in its NPC's voice. Words saved before the add-on are filled in too. By default the cards are the add-on's own note type in its own deck; a player may instead send new words into a deck of their own and onto a note type of their own (Lapis, for example), choosing what goes in each field. It only ever changes notes it made, keeps a field the player edited, and never touches a card's schedule or review history.

## How it works
```mermaid
sequenceDiagram
  participant U as Player
  participant G as Game (Main.lua)
  participant E as Core/AnkiExport
  participant F as WoWForeverJapanese.lua
  participant A as Anki add-on (ui, sync)
  participant C as Anki collection
  U->>G: save words, then /reload or log out
  G->>E: save(WFJ_Anki, Words.entries(), time(), deps)
  E-->>G: { schema, written, voice, rows }
  G->>F: the client writes the saved variables
  U->>A: open a profile, bring Anki to the front, or Sync now
  A->>A: discover the saved files; skip if none changed
  A->>F: read WFJ_Anki (every client, every account)
  A->>C: prepare the note type and the deck
  A->>A: plan: new notes, fields to write, media to bring
  A->>C: add notes, write fields, add media (one undo step)
  A->>U: tooltip: N new, M updated
```

### The game's side: `WFJ_Anki`
At `PLAYER_LOGOUT` (which the client fires at `/reload` too) the last step of `Main.lua`'s logout branch sets `WFJ_Anki` from `AnkiExport.save`. The step is guarded, so a fault in it costs none of the tables saved before it; a fault while building keeps the table that was loaded and records `ankiexport` in the problem log ([Diagnostics](diagnostics.md)). The step runs only when the word data folder loaded in that session ([ADR-119](../adr/119-the-word-data-loads-on-demand.md)): without it the furigana would be missing, so the last export is kept, and nothing in such a session can have changed the word list. The table is account-wide and listed in the TOC's `## SavedVariables`.

```lua
WFJ_Anki = {
  schema = 1,
  written = <time() at the logout>,
  voice = <true when a voice pack is loaded>,
  rows = { <row>, … },   -- one per word list entry, in saved order
}
```

| row field | holds |
|---|---|
| `key`, `lang` | the entry's key and `"en"` for an English entry (empty for a Japanese one) |
| `word`, `reading`, `lemma`, `lemmaReading`, `meaning` | as in the entry |
| `sentence` | the sentence with the word in `<b>`, by its byte offsets (`Words.bold`) |
| `wordFurigana`, `sentenceFurigana` | Anki's furigana format, as the export's columns (`Words.furigana`, `Words.sentenceFurigana`); an English entry's word as it is |
| `jaSentence` | an English entry's Japanese sentence |
| `source`, `questId`, `questTitle`, `saved`, `shot` | as in the entry |
| `audio` | the sentence's sound files, `<pack folder>/Sound/<file>`, in play order (from `StudyVoice.find`); empty with no pack or no voiced sentence |

The rows are rebuilt from the whole list each time, so a word saved before this version gets its furigana and audio too. Nothing in the game reads the table back, so there is no migration: a missing or older table is replaced. It holds nothing the word list and its export do not already hold, plus pack folder and file names ([Word list → The Anki add-on](word-list.md#the-anki-add-on)).

### Finding the game
`discover.py`, paths in and paths out:
- **A folder the player picked** (the settings window's Browse) is used alone. It may be the World of Warcraft folder or one client folder.
- **With no folder set**, the usual places are tried in order and the first that holds a saved file wins: on a Mac `/Applications`, `~/Applications` and the top and `Games` folder of each drive under `/Volumes`; on Windows `Program Files (x86)`, `Program Files`, the drive's top and `Games` on drives C to Z; elsewhere the two usual Wine prefixes.
- Under that folder, every client folder (`_forever_`, `_retail_`, a folder named `_…_` with a `WTF` folder) and every account under `WTF/Account/` that holds `SavedVariables/WoWForeverJapanese.lua` is read.
- A screenshot is looked for in `<client>/Screenshots/<file>`, a sound file in `<client>/Interface/AddOns/<pack folder>/Sound/<file>`. A name that is not a plain file name, or a sound path that is not `<WoWForeverJapanese…>/Sound/<file>`, is refused, so a saved file can never name a file elsewhere on the machine.

### Reading the saved file
`savedvars.py` reads only what a SavedVariables file holds (strings with escapes, numbers, booleans, nested tables, `["key"] =` and the client's `-- [n]` comments) and returns `WFJ_Anki` as Python values. A missing file, a file without the table or a damaged one gives nothing, never an error. A table with a higher `schema` than the add-on reads is passed over, never half read, and the settings window says the add-on needs an update. When two saved files hold the same key, the newer table's row wins.

### The note type
One note type, `WoW Forever Japanese`, one card (`Card`), notes in the deck `WoW Forever Japanese` (made if missing) unless the player chose another deck ([Your own deck and note type](#your-own-deck-and-note-type)). The add-on keeps its note type and its deck by Anki's id ([Kept by id](#kept-by-id)), so the player may rename either or move the deck under another deck. Its fields, in order:

| field | holds |
|---|---|
| `Key` | the word list key. First, so Anki's own duplicate check sees it |
| `Word`, `Reading`, `Dictionary form`, `Its reading`, `Meaning` | the word card's values |
| `Sentence` | the sentence in furigana format, the word in bold |
| `Word (furigana)` | the word in furigana format |
| `Japanese sentence` | an English word's Japanese sentence |
| `Image` | an HTML image tag naming the stored screenshot (its name starts with `wfj-`) |
| `Audio` | `[sound:wfj-…]`, one per file, in play order |
| `Game` | the game the word was saved in (`Forever`, `Retail`, `Classic Era`), from the client folder's name (`_forever_`); empty for a folder not named that way. Written once, with the tag `wow::forever` (or the game's own), and shown in the back's foot line. A tag the player removes is not added again |
| `Source`, `Quest`, `Quest ID`, `Saved`, `Lang` | where it was shown, the Japanese quest title, the quest's number (shown after the source on the back: "quest 456"), the save date (UTC, `YYYY-MM-DD`), `en` or empty |
| `Sync` | the add-on's record, as JSON: a short hash of what it last wrote to each field, and of the files behind `Image` and `Audio` |

The first sync makes the note type. A note type the add-on made earlier with fewer fields gains the new ones without losing a note. A note type of the same name without a `Sync` field is the player's own and is left alone; the add-on then uses `WoW Forever Japanese (add-on)`.

### The card
- **Japanese word.** Front: the Japanese quest title when there is one, and the sentence with the word marked and no readings (`{{kanji:Sentence}}`), or the word alone. Back: the sentence with furigana, the word with its reading, the dictionary form and its reading, the meaning, the audio, the image, and a foot line with the source and the date.
- **English word** (saved in English first). Front: the English sentence with the word marked, or the word alone. Back: the word, its pronunciation, the Japanese word the line uses for it, the Japanese sentence, the audio and the image.
- **Two card choices** in the settings window: the front shows the whole sentence (default) or the word alone; the sentence's audio plays with the answer (default) or with the question too. `notetype.card` keeps one of the marked blocks in `templates/front.html` for each choice. A choice rewrites the note type's template and styling, so every card follows at once, old ones too, and no note changes. Playing audio only from a button is Anki's own deck option, so it is not a third choice.
- `templates/style.css` styles the card in light and dark, at desktop and phone width.
- The collection keeps a mark of the card the add-on last wrote. The add-on rewrites the template and styling only when its own card changes (a card choice, a new version of the add-on). A player who restyles the note type by hand keeps that until then.

### Your own deck and note type
Two choices in the settings window, both the add-on's own by default, which means exactly the behaviour above.

- **Deck for new words**, chosen per profile and kept by the deck's id ([Kept by id](#kept-by-id)). New notes, of either note type, go into that deck, whatever it is renamed to or moved under. A chosen deck that is deleted, or a filtered deck (Anki puts no new cards there), means the add-on's own deck. While the chosen deck takes cards, the add-on's own deck is never looked up or made.
- **Note type for new words**, chosen per profile and kept by the note type's id ([Kept by id](#kept-by-id)), so renaming it in Anki keeps it. With another note type chosen and its first field mapped, a new word becomes a note of that type. The settings window then shows one row per field of it, each with a dropdown of the game's values (`fieldmap.VALUES`), `(nothing)` first:

| game value | holds |
|---|---|
| `Word`, `Reading`, `Dictionary form`, `Its reading`, `Meaning` | as in the add-on's own fields |
| `Sentence` | the sentence in furigana format, the word in bold |
| `Sentence (no readings)` | the row's `sentence`: the word in bold, no furigana. Offered only for another note type, since such types often keep a plain sentence beside one with readings |
| `Word (furigana)`, `Japanese sentence`, `Image`, `Audio`, `Source`, `Quest`, `Quest ID` | as in the add-on's own fields |

- **Prefill by name only.** A field whose name is one of the game's values, letter case aside, starts mapped to it (`fieldmap.prefill`). There are no presets for known note types. Lapis's `Sentence` field holds a plain sentence, so prefill maps it to the furigana `Sentence` and the player changes it to `Sentence (no readings)`.
- **The first field must be mapped.** Anki sorts and finds duplicates by a note type's first field. While nothing fills it, the window shows why on one line and Save and Sync now stay disabled.
- **The settings** are `fields`: for each note type name, `{their field: game value}`. Each profile also keeps every note type's map by the note type's id, so a note type renamed in Anki keeps its map. One game value may fill two fields; a field left at `(nothing)` stays empty. The first field mapped to a value carries its record. A later field mapped to the same value is written only while it is empty or holds the same text as that first field; one that differs is the player's and is kept. Reset to the game's data writes all of them. The map of every note type used is kept, so notes made with an earlier choice keep updating.
- **What a new note gets.** Each mapped field holds the game's value (the same text the add-on's own fields get), unmapped fields stay empty, and the game tag goes on as on the add-on's own notes. The note type is never changed: no field added, no template or styling written. Cloze note types are not offered.
- **Ownership** ([ADR-117](../adr/117-a-chosen-note-types-notes-are-known-by-a-tag.md)). Each note the add-on makes on another note type carries a tag `wfj::note::<12 hex>`, a fingerprint of the word's game and key (a key can hold spaces, which a tag cannot). A sync reads only notes of another note type that carry that tag; a note the player made never has it. The tag travels with the note through AnkiWeb. Anki's **Create Copy** keeps a note's tags, so two notes can carry the same tag: the oldest (the lowest note id) is the add-on's, and the copy is the player's and is never read or changed. What the add-on last wrote to each such note (the record its own notes keep in `Sync`) is kept in a local file, `user_files/notes/<fingerprint of the collection's path>.json` in the add-on's folder (`records.py`), because Anki keeps an add-on's `user_files` across updates and asks add-ons to keep the collection's own config small.
- **Same rules.** `plan.py` and `sync.py` work in the add-on's own field names; `fieldmap.py` reads a note's fields into them (each game value from the first field mapped to it) and turns a sync's writes back into the note's fields. Updates, hand-edit keeping, **Reset to the game's data**, the media rules and "never emptied" work the same on mapped fields. A game value no field shows is neither written nor recorded, so a change to it writes nothing and is not counted as an update, and a field mapped to it later counts as empty and is filled at the next sync. A screenshot or sound file no field shows is not copied into the collection.
- **Changing the choice later moves nothing.** Notes already made keep their deck and note type and keep updating. Only a word with no note yet takes the new choice, and no word gets a second note.
- **The two card choices** (front, audio) change only the add-on's own note type. With another note type chosen, the window's hint says that its cards look the way its own template says.
- **Fallbacks.** A chosen note type that is missing, a cloze type, or has its first field unmapped, and a chosen deck that is missing or filtered, make a sync use the add-on's own. A word whose value for the chosen type's first field is empty goes on the add-on's own note type, since Anki would make a card with an empty front. The last sync's result in the settings window says which and why (`text.fallbacks`). A chosen deck that is gone or takes no new cards, and a chosen note type that is gone, each get their own line in the window, by the name they last had.
- **The record file cannot be written** (a full disk, a folder without write access): the sync still succeeds and keeps its notes and its undo step, and its result says the record was not saved. Until it can be, filled fields of those notes are kept as they are, as on a machine without the file.

### Kept by id
[ADR-118](../adr/118-the-anki-add-ons-decks-are-kept-by-id.md). Anki keeps a deck's id through a rename and through a move under another deck (which renames it to `Parent::Name`); a name survives neither. So the add-on keeps three small entries in each collection's config, beside its `wowForeverJapaneseSeen` and `wowForeverJapaneseCard` marks (`collection.py`):

| Entry | Holds |
|---|---|
| `wowForeverJapaneseDeck` | the add-on's own deck id |
| `wowForeverJapaneseNoteType` | the add-on's own note type id |
| `wowForeverJapaneseChosenDeck` | the chosen deck: `{"id": …, "name": …}`, id 0 for the add-on's own; the name is the one it last had, for the fallback notice |
| `wowForeverJapaneseChosenNoteType` | the chosen note type, the same way |
| `wowForeverJapaneseFieldMaps` | each note type's field map, by its id: `{"<id>": {field: game value}}` |

- **Per collection.** A deck id means something only in the collection it came from (the default deck is id 1 in every profile), so the choice is the open profile's, and it travels with the collection through AnkiWeb. The other settings stay in the add-on's config, shared by every profile.
- **The add-on's own deck:** the stored id while that deck exists and is not filtered. Else a deck named `WoW Forever Japanese` at any level (one moved before the add-on kept its id): the one holding most of the add-on's cards, then the top-level one. Each sync stores the id of such a deck as soon as it finds one, so a rename right after an upgrade is safe; a deck is made by that name only when a new card has nowhere to go. A deck the player chose earlier is never taken for it, since its name differs.
- **The add-on's own note type:** the stored id while that note type exists and has the `Sync` field; else by name, as before.
- **Field maps.** The window saves them by note type name in the shared config, as before; each sync copies the map of every note type this profile has by that name to its id. A note type renamed since keeps the map it had, and the window shows it under the new name.
- **Taking over an earlier version's choice.** Earlier versions kept the chosen deck and note type as names in the add-on's config. A profile with no `…ChosenNoteType` entry takes the note type name once, the same way as the deck below (the add-on's own note type, or one that is missing, means the add-on's own). A profile with no `…ChosenDeck` entry takes that name once: the deck of that name in this profile; or the add-on's own when it has none, when the name is the add-on's own deck, or when that deck takes no new cards (no notice: that profile never had a usable choice). The config keeps the name, so profiles not yet opened still take it.
### A sync
`sync.apply` runs `plan.py`'s rules against what the add-on's notes hold now, and `collection.py` writes the result:
- **Adds.** A word is told from every other by its game and its key, so the same quest and word saved in two games are two notes. A game's key with no add-on note gets one, every field filled. A note made before notes named their game is taken as the word's note for the first game that has the word, and is named and tagged then.
- **Updates.** A field of an existing note is written only when the game's value changed **and** the field still holds what the add-on last wrote (its text hashes to the `Sync` entry, Unicode form fixed first). A field with no `Sync` entry, added by a later version, counts as untouched while it is empty. After a write the new hash is stored.
- **Keeps hand edits.** A field the player changed no longer matches its hash and is skipped; the note's other fields still update. **WoW Forever Japanese: reset to the game's data**, in the card browser's right-click menu, rewrites every field of the selected add-on notes from the game.
- **Media.** A row's screenshot is made no wider than 1600 pixels and stored as a JPEG (by Anki's own Qt; without it a JPEG or PNG goes as it is); sound files go as they are. Both are stored in Anki's media with a `wfj-` prefix, apart from the player's own files. The same files as last time are not stored again. A file that is missing leaves the field as it was and is tried at the next sync, even when no saved file changed. An `Image` or `Audio` field that holds something is never emptied by a row that names no file (no screenshot taken, a pack turned off).
- **One undo step.** Everything a sync writes is one entry in Anki's undo list, named `WoW Forever Japanese`.
- The result shows as a short tooltip (`N new, M updated`), nothing when nothing changed. Under the folder, the settings window lists each game found there with how many words it holds for Anki, or that its addon has not written its list for Anki yet. It also shows the last sync's result: words found, missing screenshots and sound files with their counts, a folder with no saved file, a table too new to read, or a saved file from an addon that has not written `WFJ_Anki` yet.

- **Deleted cards stay deleted.** The collection keeps, for each client and account, the newest saved word a sync has seen. A word no newer than that with no note was deleted in Anki by the player, so it is not added again. **Tools → WoW Forever Japanese → Add deleted cards again** makes a note for every word of the game's list once more, and the settings window says how many words were left out.
- **Markup.** The game writes each row's text ready for a field: `&`, `<`, `>`, `[` and `]` are escaped, so a stage direction in angle brackets, a link's label in square brackets, or text another player typed in chat shows as text and never as a tag or a reading. The only markup is the game's own: the saved word in bold and the readings. The key is escaped when it is written to the note and read back the same way.
- **A line voiced again.** A re-voiced line keeps its file names, so the mark of a note's audio holds each file's size too: when a file changes, the card gets the new recording.

### When a sync runs
- When a profile opens, when Anki becomes the active application again, and from **Tools → WoW Forever Japanese → Sync now** (or the settings window's Sync now).
- It is skipped when no saved file changed since the last sync (same paths, sizes and modified times) and the settings are the same, unless media was missing last time or the player asked.
- It waits while a card is being studied (adding notes then would redraw the card under the player) and runs when the player leaves the review. A Sync now runs at once.
- It never runs while no collection is open, and one sync runs at a time, in the background.
- It never runs beside Anki's own sync with AnkiWeb: it waits for that to finish, then looks again, since the collection may have come from another device. After a profile opens it waits a moment for the same reason.
- Media that is missing is looked for on the next three checks, then left until a saved file changes or the player asks.
- Opening another profile starts over: that profile gets its own first sync and its own last result.
- The game's folders are searched once and remembered while the saved files are still there. A Sync now, or a changed folder setting, searches again.
- A word saved in game reaches Anki only after the next `/reload` or logout, because that is when the client writes the file.

### The settings window
**Tools → WoW Forever Japanese → Settings…** (also Anki's Config button for the add-on): the World of Warcraft folder with Browse (empty looks in the usual places) and how many saved word lists it finds there, the **Deck for new words** and **Note type for new words** dropdowns (the add-on's own first, then the profile's decks and every note type that is not a cloze type), the field map block for a chosen note type (one row per field, in a list that scrolls), the two card choices, Sync now, and the last sync's result. In English or Japanese, by Anki's language (`text.py`). Anki keeps the settings as the add-on's config (`config.json`: `folder`, `front`, `audio`, `deck`, `note_type`, `fields`; `config.md` explains them in Anki's config editor); a value that is not one of the choices counts as not set, so a hand-edited config never stops a sync. These settings are shared by every profile; the deck and note type choices are not, they are kept in the open profile's collection by id ([Kept by id](#kept-by-id)), and `deck` and `note_type` in the config are only the names an earlier version kept. The dropdowns leave out the add-on's own deck and note type by their ids, whatever they are called now. When the chosen deck or note type is gone, the window shows the add-on's own and says so; Save then keeps the add-on's own. The window fits its height to its content at its width, so the field rows and the reason line never clip.

## Key files
- `addon/WoWForeverJapanese/Core/AnkiExport.lua`: the rows of `WFJ_Anki` (pure); `Main.lua`: the `ankiexport` logout step; `WoWForeverJapanese.toc`: `WFJ_Anki` in `## SavedVariables`
- `addon/WoWForeverJapanese/UI/WordsWindow.lua`, `UI/OptionsText.lua` (`words.addon`): the line in the word list window with the add-on's address
- `anki-addon/wfj_anki/__init__.py`: starts the add-on inside Anki, nothing outside it
- `anki-addon/wfj_anki/savedvars.py`: reads a SavedVariables file (pure)
- `anki-addon/wfj_anki/discover.py`: the game folder, client folders, saved files, media paths (pure)
- `anki-addon/wfj_anki/plan.py`: rows from the tables, the fields, what a note's fields become, the hand-edit rule (pure)
- `anki-addon/wfj_anki/fieldmap.py`: the game values a chosen note type can take, the prefill by name, the first-field check, the owner tag, and the map between a note's fields and the game's values (pure)
- `anki-addon/wfj_anki/records.py`: the local file of what the add-on last wrote to each note of a chosen note type
- `anki-addon/wfj_anki/notetype.py`: the note type's name, deck, fields and the template for the chosen choices (pure)
- `anki-addon/wfj_anki/settings.py`: the config and its defaults (pure)
- `anki-addon/wfj_anki/sync.py`: one sync against any collection handed in, and when one is due
- `anki-addon/wfj_anki/media.py`: a file ready for Anki's media, the screenshot made smaller
- `anki-addon/wfj_anki/collection.py`: the only module that calls Anki's collection (note type, deck, notes, media, undo); also picks the chosen deck and note type or the fallback, and finds the tagged notes of a chosen note type
- `anki-addon/wfj_anki/ui.py`: the menu, the browser action, the hooks (`profile_did_open`, `state_did_change`, Qt's `applicationStateChanged`) and the settings window; with `__init__.py`, the only code that knows Qt
- `anki-addon/wfj_anki/text.py`: the add-on's words in English and Japanese
- `anki-addon/wfj_anki/templates/`: `front.html`, `back.html`, `style.css`
- `anki-addon/wfj_anki/manifest.json` (its AnkiWeb number as the package name, and the oldest Anki it runs on: 23.10), `config.json`, `config.md`
- `anki-addon/tools/package.py`: the `.ankiaddon` file; `anki-addon/tools/render_cards.py`: the card pictures

## Packaging and release
- `make anki-package` writes `build/anki/WoWForeverJapanese.ankiaddon`: a zip of the add-on's own files at its root (Python, JSON, Markdown, HTML, CSS; no cache or test file) and the repository's `LICENSE`, with the version written into `manifest.json` (the next release's unless `ANKI_VERSION=` is given). The same tree always gives the same file.
- The Release workflow builds it from the tagged tree and adds it to the GitHub release after the addon's zip is live. A problem there is a warning, not a failed release; the file is then added by hand ([Release](../operations/release.md)).
- The add-on is listed on AnkiWeb (code `612475471`). Uploading there is done by hand from the maintainer's AnkiWeb account.
- `make anki-cards` draws the card for each front choice, front and back, light and dark, at desktop and phone width, for a Japanese word (with image and audio) and an English word, into `build/anki/cards/` (`CARD_IMAGE=` picks the stand-in screenshot; needs Chrome). It fails when a picture is missing.

## Testing
- **Lua (busted):** `tests/lua/spec/anki_export_spec.lua` (rows equal the export's values, an old entry gets its furigana and audio, a frozen list is still copied, the guarded save that the logout step in `Main.lua` calls, no pack; the step itself is checked in the game, by reading the saved file after a `/reload`), `tests/lua/spec/words_window_spec.lua` (the add-on line).
- **Python (pytest), without Anki:** `test_anki_savedvars.py` (fixture `tests/fixtures/anki/WoWForeverJapanese.lua`), `test_anki_discover.py`, `test_anki_plan.py` (the sync rules against an in-memory stand-in for the collection: adds, updates, hand edits, reset, media, removed words; and the same rules for a note that shows only some of the game's values), `test_anki_fieldmap.py` (prefill, the first-field check, a note's fields to the game's values and back, one value in two fields, the owner tag, `Sentence (no readings)` only for another note type), `test_anki_text.py` (the add-on's words in both languages, when a sync is due, the hooks it is wired to), `test_anki_settings.py` (including `deck`, `note_type` and `fields`, a malformed entry dropped, the round trip), `test_anki_template.py` (the templates rendered for each choice and both languages), `test_anki_package.py`.
- **On a real Anki collection:** `test_anki_real.py` runs `anki-addon/tests/real_collection.py` with Anki's own Python (`ANKI_PYTHON`, or where Anki's launcher keeps it) against a throwaway collection, and checks that a card's type, queue, due, interval, ease, reps and lapses and the review log are the same before and after a sync and a reset. It also checks the decks and note type kept by id in throwaway collections: the add-on's deck moved under another deck and its note type renamed (no second deck or note type, old notes still updating), an upgrade with the deck already moved and a second deck an earlier version made beside it, the add-on's deck deleted and made again, a chosen deck renamed and moved, then deleted or filtered, no deck of the add-on's name made or used while a chosen deck takes cards, each profile keeping its own choice, an earlier version's deck name taken over once, and the settings window's lists leaving out the add-on's own under new names. It also makes a note type with Lapis's 22 fields in the throwaway collection and checks a chosen deck, a new word on that note type with its mapped fields filled and the rest empty and the note type unchanged, the player's own note of the same word left alone, updates, hand edits and reset on mapped fields, a change to an unmapped value writing nothing, switching back moving nothing, a deleted note staying deleted, the fallbacks, and a second machine with no record file filling only empty fields. `anki-addon/tests/settings_window.py` draws the settings window with Anki's Qt and no Anki window, in both languages, with the defaults, a chosen note type mapped and one with its first field unmapped, and with a chosen deck that is gone; it checks the dropdowns, the field rows and their prefill, Save disabled with its reason, what Save writes, and that every control fits the window. It also checks a chosen note type renamed in Anki (new words still go on it with its map, its notes keep updating, the window shows it under the new name), deleted (the add-on's own, with its last name), taken over once from an earlier version, and kept per profile. Both are skipped where Anki is not installed. The pull request's `anki-oldest` check runs them on Anki 23.10.1 (its `anki` and `aqt` packages on Python 3.9, named by `ANKI_PYTHON`), the oldest Anki the package allows; the add-on's code keeps to Python 3.9.
- **By hand:** the first run in Anki (install the file, the menu, the hooks, the window, a sync after `/reload`) is the maintainer's ([Testing → Anki add-on](../testing/strategy.md#anki-add-on-checklist)).

## Invariants
- The add-on writes only its own note type, note fields of its own notes, its deck (or the deck the player chose, for new cards) and media files. It never changes a card, a schedule, a due date or the review log, and never deletes or suspends a note, even when the word left the game's list.
- Notes of any other note type are never read for matching and never changed, even with the same key, unless they carry the add-on's owner tag (`wfj::note::…`). On another note type, only notes with that tag are the add-on's. A note type the player chose is never changed itself. One add-on note per word.
- A field the player edited is not rewritten until they reset it.
- A filled `Image` or `Audio` field is never emptied by a sync.
- The add-on never writes in the game's folder, and reads only the addon's saved file, screenshots and the addon's own pack folders.
- The game never reads `WFJ_Anki`; `WFJ_Words` keeps `schema = 1`.

## Edge cases
- **Several clients or accounts** hold words: every saved file is read; a key in two of them takes the newer table's row, with media from that row's client.
- **Notes imported by hand** from the export window are another note type, so they stay as they are and the add-on adds its own note beside them.
- **A pack turned off or a screenshot deleted:** the field keeps what it holds. A pack updated with new files for the sentence brings the new files.
- **The addon is older than the add-on's first version** (no `WFJ_Anki` in the file): the settings window says to update the addon and `/reload` once, and so does a tooltip, below.
- **A sync that could read no word list says why, once.** A sync the player did not ask for is otherwise silent when it changes nothing, so a player whose cards never come would see nothing at all. When it finds no saved file, only a file from an older addon, or a file newer than it reads, it shows a tooltip with what to do (`text.notice`). Each of the three is shown once while Anki is open.
- **A computer without the record file** (a second machine that gets the collection through AnkiWeb, a fresh install): the tagged notes of a chosen note type have no write record there, so every filled field counts as the player's own and is never overwritten. Only empty mapped fields are filled. Reset to the game's data rewrites the selected notes and starts a record on that machine.
- **A chosen deck that is gone or filtered:** new words go into the add-on's own deck, and the settings window says why, by the name the deck last had.
- **The add-on's deck or a chosen deck renamed, or moved under another deck:** new words keep going there; no second deck is made.
- **The add-on's note type renamed:** it stays the add-on's; no second note type is made and its notes keep updating.
- **A second `WoW Forever Japanese` deck an earlier version made** after the player moved the first: an ordinary deck the add-on does not use once it holds the id of the deck with its cards. The player can move its cards and delete it.
- **A chosen note type that is gone, a cloze type, or has nothing in its first field:** new words use the add-on's own note type, and the settings window says why. Cloze types are not offered in the dropdown; one can only come from a hand-edited config.
- **The player's own note of the chosen note type holds the same word:** it has no owner tag, so it is never read or changed, and the add-on makes its own note beside it.
- **The chosen note type is renamed in Anki:** it stays chosen, and its map is kept by its id, so new words still go on it and its tagged notes keep updating ([ADR-118](../adr/118-the-anki-add-ons-decks-are-kept-by-id.md)).
- **A sync undone, a full download from AnkiWeb, or a backup restored:** the notes go back but the local record file does not, so it can be out of step with what a field holds. Such a field counts as the player's and stops updating; nothing is overwritten. Reset to the game's data on those notes puts it right.
- **The profile renamed or Anki's folder moved:** the collection's path changes, so a new record file starts, as on a new machine.
- **A note copied in Anki** (Create Copy) keeps the owner tag: the oldest note of the tag stays the add-on's and the copy is the player's.
- **Changing the deck or note type later:** nothing moves. Notes already made keep their deck and note type and keep updating through the map kept for their note type.
- **A screenshot whose name the addon guessed wrong** ([Word list → Screenshots](word-list.md#screenshots)): counted as missing in the settings window, never blanks a field.

## Limits
- **A changed note type asks for a one-way sync.** Anki cannot merge a change to a note type's fields: after a version of the add-on adds a field, Anki's next sync with AnkiWeb asks the player to upload or download the whole collection. The player-facing text says to sync every device before installing or updating, and a field is added only when a feature needs one.
- A note whose `Sync` field was emptied or damaged by hand has every filled field counted as the player's own, so nothing in it is rewritten. Reset to the game's data puts it right.
- `Saved` is the day in UTC.
- Desktop Anki only: Anki's add-ons do not run in the phone apps. The cards reach the phone apps through AnkiWeb sync, and the template works there.
- New words arrive after a `/reload` or a logout in the game, not when they are saved.
- Anki and the game keep separate schedules; the add-on never reads or writes `WFJ_Study`.
- **Updates come from AnkiWeb, and the upload there is by hand.** The add-on is [listed on AnkiWeb](https://ankiweb.net/shared/info/612475471) (code `612475471`), and Anki checks there once a day for a newer file. The package is named by that number, so a copy installed from the release file lands in the same folder and is updated the same way. The manifest names the folder an earlier file used (`wow_forever_japanese`) as a conflict, so Anki switches that copy off; a manifest must never name its own folder there, or Anki switches the add-on off when it is updated. The maintainer uploads the file after each release ([Releasing](../operations/release.md)).

## Related
- [Word list](word-list.md) · [Study](study.md) · [Voice over](voice.md) · [ADR-110](../adr/110-a-ready-made-export-for-the-anki-add-on.md) · [ADR-117](../adr/117-a-chosen-note-types-notes-are-known-by-a-tag.md) · [ADR-118](../adr/118-the-anki-add-ons-decks-are-kept-by-id.md) · [ADR-092](../adr/092-a-saved-words-sentence-audio-is-found-not-stored.md) · [ADR-069](../adr/069-saved-word-list.md) · [Testing → Anki add-on](../testing/strategy.md#anki-add-on-checklist) · [Release](../operations/release.md) · [App capabilities → Word list](../app-capabilities.md#word-list) · [Glossary](../glossary.md)
