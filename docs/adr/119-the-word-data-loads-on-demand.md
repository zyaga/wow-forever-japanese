# ADR-119: The word data ships in a second folder the addon loads on demand

- **Status:** Accepted
- **Date:** 2026-12-15

## Context
Every generated file shipped in one folder and loaded at login, whatever the player's settings. A player reported that the client's Lua memory after login rose from 345 MB to 431 MB between v0.15.1 and v0.17.0, saw short frame hitches, and suspected the garbage collector walking a bigger heap. [ADR-008](008-generated-data-layout.md) kept load-on-demand open as a later lever, and the memory review after [ADR-036](036-readings-hover-word-lists.md) and [ADR-041](041-word-cards-on-window-labels.md) was meant to wait until translation was done. A real report brought it forward, and it was measured before anything was built.

A test-only probe on Forever 1.60.1.71427 (main build) freed each group of data at logout, with a full collection between each:

| Group | Held in memory | On disk | Login load |
|---|---|---|---|
| Reading | 38.5 MB | 29.2 MB | 618 ms |
| Freq (rows and the lists built from them) | 29.9 MB | 2.2 MB | 71 ms |
| Gloss | 17.9 MB | 9.7 MB | 349 ms |
| Chat words | 15.9 MB | 4.4 MB | 211 ms |
| English word maps | 15.5 MB | 7.4 MB | 251 ms |
| **Word data total** | **117.8 MB** | 53 MB | 1,500 ms |
| Names | 28.1 MB | 8.1 MB | 364 ms |
| Translation groups | 27.3 MB | about 18 MB | about 600 ms |
| The rest (code, built indexes) | 26.5 MB | | |

- The addon held 200.3 MB of a 422.7 MB client Lua heap. The player's 431 MB is the whole heap, every addon and the client's own UI together.
- A full garbage collection took 263 ms with everything loaded, 184 ms without the word data, and 131 ms with none of the addon's data. The word data is about 30% of each collection's work.
- The frequency data held 30 MB from 2.2 MB of rows. The lists `Core/WordFrequency` built kept one small table per word, tens of thousands of them, and every collection walks each one.

The word data is read only by the word cards (both directions), the chat word cards, the word status marks and the word windows (word list, study, known words, chat words). A player with all of those off still carried it.

## Decision
1. **Two folders, one download.** The generated word data (`Data/Reading`, `Data/Gloss`, `Data/English`, `Data/Freq`, and `Data/Chat` except `Data/Chat/Chat_list.lua`, the hand-written chat words and the phrase book's phrases) ships in `WoWForeverJapanese_Words`, beside `WoWForeverJapanese`. Its TOC has `## LoadOnDemand: 1` and one dependency, `WoWForeverJapanese`. Names, the translation data, the code and `Chat_list.lua` stay in the main folder; the phrase book reads it with every word feature off. `schema.is_word_file` decides which folder a generated file goes to; `wfj generate` writes both folders and rewrites both TOC blocks, and `wfj validate` checks both.
2. **The rows come in through one door.** The folder's `Words.lua` points its namespace's `Data` at the global `WFJ_WordData`, which the main addon defines. It hands rows to `WFJ.WordData.add`, which accepts only the word data's types (`reading`, `gloss`, `english`, `pron`, `common`, `chatja`, `chaten`, `freqJa`, `freqEn`, `grammar`) and raises on any other.
3. **When it loads.** `Core/WordData.lua` calls `C_AddOns.LoadAddOn` once:
   - at login, inside the loading screen, when any of `readings.enabled`, `chat.cards` or `marks.enabled` is on. All three are on by default, so a default player loads it at login as before;
   - when one of those settings is turned on later;
   - when a word window opens (the State event `wordsWanted`);
   - when a voiced line is shown in the voice panel, only while one of those settings is on: the panel marks the spoken word whole from the word data, and with every word feature off it marks the recording's parts instead, as it does for a word with no card.
   After login, a load asked for in combat waits until `PLAYER_REGEN_ENABLED`. When the fight ends it loads only if a word feature is still on or a word window asked; a setting turned on and off again in the same fight loads nothing. Each late load is one call that runs the folder's files in one frame, outside combat.
4. **After a late load** the frequency lists are thrown away and rebuilt on next use (`WordFrequency.reset`), the status counts are worked out again (`WordStatus.refresh`), and the State event `wordData` redraws the open text (`Render.refresh`) and syncs the word statuses with the word list. (Since [ADR-121](121-word-ranks-ship-and-the-counts-run-in-slices.md) the counts are dropped at a late load and counted again in slices on their next read.)
5. **The folder always loads when it is there.** A player must never lose the word cards to a setting or a half-done update. Before each load the addon turns the folder on (`C_AddOns.EnableAddOn`, the call the client's own `EnableAndLoadAddOnHelper` makes before `LoadAddOn`, `blizzard_sharedxmlbase/addonutil.lua`), so unticking it in the addon list changes nothing. A folder whose version differs from the main addon's loads anyway: its rows are keyed by the text's hash, so an older folder only has fewer words; the difference is logged once. Only a folder that is not on disk (a hand install that copied one folder) leaves the rows empty, logged once (kind `worddata`); every reader takes an empty row as "no card", so nothing raises. The CurseForge app installs both folders together.
6. **No table per word in the frequency list.** `Core/WordFrequency` keeps, per language, the sorted key list, the rank of each key, and one number list per kind of text indexed by rank. The dictionary-form and reading indexes are built on first use. `Frequency.usesAt(lang, rank, kind)` reads one count without making a table, and `Core/WordScore` reads by rank. (Replaced by [ADR-121](121-word-ranks-ship-and-the-counts-run-in-slices.md): the rank ships in each row, `usesAt` is gone, and the one list kept is the keys by rank.)
7. **Packaging.** `.pkgmeta` has a second `move-folders` entry, so the release zip has two top-level folders. `wfj package-check` refuses a zip with any other top-level entry, checks both folders against the tracked files, checks that both TOCs carry the release's version, and checks that the word data TOC has `LoadOnDemand: 1` and its one dependency, the addon. The packager adds a moved folder to a zip only in the pass that moves it, and the release zips twice (build, then publish), so the word data folder is put back at its source before every pass after the first and the second zip is checked before anything is pushed ([release](../operations/release.md)).
8. **The window test reads it.** The load read records whether the word data folder is loaded, whether a word feature that needs it is on, and its memory. A run where the two disagree fails.

## Consequences
- A player with word cards, chat word cards and word marks all off never loads the word data folder, which held 64 MB in game after the change (118 MB before it), so each garbage collection has that much less to walk. A default player sees no change in what loads or when.
- The frequency list no longer holds a table per word, so it costs every player far less than the 30 MB measured before.
- A client addon cannot be unloaded. Turning the features off frees the memory only at the next `/reload`. The settings say so, in English and Japanese, under Word cards on the main page (`cards.memory`).
- With every word feature off, opening a word window in combat shows the window without word data until the fight ends.
- The release zip has two folders. A player who installs by hand and copies only the main folder gets no word data and one `worddata` line in the problem log; the rest of the addon works.
- The logout export for the Anki add-on is skipped when the word data never loaded in that session, so the last export is kept rather than written without furigana. Nothing in such a session can have changed the word list.
- `Compat.memoryKB()` with no name counts both folders, so `/wfj debug` and the settings header show what the player's choices cost.
- Rollback is a revert and a new release. A word data folder left behind is never loaded by an older addon, since it is load-on-demand and nothing asks for it.
- Measured after the change by the window test on build 1.60.1.71427: the word data folder held 64.4 MB and the main folder 150.8 MB, 215 MB together. The test reads this partway through its run, after it has opened every window and read thousands of tooltips, so it is not a login figure and is not compared with the 200.3 MB above. Read straight after login with `/wfjtest memory` on the same client build, with every word feature on, the addon from just before this change against this one: the addon held 189.5 MB before and 162.5 MB after (27 MB less), and the whole client Lua heap 416.7 MB before and 384.9 MB after (32 MB less). With every word feature off, the welcome window's Just play choice, which turns all three off: the addon held 71.5 MB (118 MB less than before, 62%), and the whole client Lua heap was 298.1 MB (119 MB less).
- The welcome window's Just play choice turns off word cards, chat word cards and word marks together, so a player who only plays never loads the word data.

## Alternatives considered
- **Leaner rows or compression.** [ADR-008](008-generated-data-layout.md) keeps these as separate levers. They shrink every player's cost a little but still load everything for a player who uses none of it. Not chosen here; still available.
- **One load-on-demand folder per data type** (readings, meanings, English, chat, frequency). The features overlap: a word card reads readings, meanings and English; word marks read frequency and readings; chat cards read chat words and meanings. Splitting them would add many load paths for little saving. One folder, loaded when any word feature wants it, is simpler.
- **Unload the folder when the features are turned off.** Not possible: the client has no way to unload an addon. The reload note is the answer.
- **Names in the same folder.** [ADR-106](106-names-shown-in-japanese-on-screen.md) keeps names in the main folder so the names setting switches with no reload. Not reopened.
