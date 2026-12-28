# ADR-121: Word ranks ship, and the counts run in slices

- **Status:** Accepted
- **Date:** 2026-12-28

## Context
The word status marks need to know how common each word of the game is, how many words the player knows, and which words to learn next ([ADR-111](111-word-status-marks-frequency-and-score.md)). The frequency files shipped counts only, and the addon sorted each list on first use, then walked all of it for the counts and again for the score. The Japanese list has grown to 31,175 words.

A player opened the Words settings page and the client ended the script: "script ran too long", inside the first walk. The page asks for the counts as it shows, and that one call sorted the list and walked it twice. Measured outside the game (LuaJIT with its compiler off) the sort takes about 0.21 s, the counts 0.05 s and the score 0.09 s. Because the run was ended, nothing it had built was kept, so every later opening of the page failed the same way. The first word card of a session ran the same sort, and every status click threw the counts away and worked them out again.

The client's limit is not documented and was not measured. The addon's own rule is stricter anyway: about 2 ms of work per frame.

## Decision
1. **The rank ships.** `wfj generate` already orders the words (most used first, equal totals by key). It writes each word's place as the last part of its row: `"q,g,b,u,i,s,r"`. The addon reads a word's rank and counts from its row and never sorts. This replaces point 4 of ADR-111, which kept ranks out of the files so that a new word changed one file.
2. **Long work runs in slices.** `Core/Slices` runs queued jobs on a timer with no delay, each for at most 2 ms of a frame, one after another. Nothing runs in combat. A job that raises is dropped, and its error goes to the problem log and the error record.
3. **One walk gives every figure.** `Core/WordTally` walks the list once per language and takes the counts and the score from the same pass. The words to learn next are found by a second walk down the ranks, which stops at the 300th unknown word.
4. **Until the walk is done the answer is "not yet".** The counts and the score are nil and the lines that show them say the words are being counted. No word is highlighted as one to learn next. When the walk ends the State event `wordTally` draws those places again.
5. **A status change moves the figures.** After the first count the tally is told which word went from which status to which, and adjusts the counts and the score by that word's uses. The words to learn next are found again in slices, and the old set answers meanwhile, less the words that are no longer unknown.
6. **The import runs the same way.** It builds the dictionary-form index in slices, then reads the pasted words in slices. The statuses are announced once, when it ends.
8. **Every listener hears an event.** `State.fire` and the settings pages' refresh run each listener and each row under `pcall` and raise the first error after the last one, so one broken row or listener cannot leave the others on the old state. With the error above, a settings page on screen raised on every event it heard, and the listeners registered after it (the phrase book's among them) never heard those events.
7. **Nothing else may walk the list.** A static test fails on a walk of the list, a loop down its ranks, or a build of its indexes, outside the three modules made for it. The window test shows each settings page and fails one that takes over 50 ms to show.

## Consequences
- Opening the Words settings page, the first word card and a status click no longer work anything long out. The counts line fills a moment after the page shows.
- A new word changes the rank of every word after it, so a round that adds words can rewrite all the frequency files of its language (four Japanese files, two English). They are generated, and the diff is one number per row.
- The frequency files grow from about 2.1 MB to 2.4 MB on disk. The 3 MB test limit stands.
- An older word data folder may load beside a newer addon ([ADR-119](119-the-word-data-loads-on-demand.md)). Its rows have no rank: the counts, the score, the import and the English word keys still work (a word is looked up by its row, `Frequency.has`), and no word has a rank or is highlighted as one to learn next until both folders are the same version. Every release ships both.
- In combat the counts wait. A page opened in combat says the words are being counted until combat ends.
- The export still runs in one go. It walks only the words the player set a status on (about 15 ms for 10,000 words outside the game).
- Without a timer (the specs) a job runs to its end where it was queued, so the pure modules answer at once there.

## Alternatives considered
- **Sort in slices in the game.** A sort cannot be stopped halfway without writing one by hand, and the pipeline already has the order.
- **Keep the counts in the saved variables.** They would go stale with every release's new words, and the first count after each release would still need the walk.
- **Count at login.** It would cost every player the walk, also those who never open the page or use the marks, at the moment the client is busiest.
- **A coroutine per job.** The work is three loops with a cursor each; a cursor is easier to test and to restart when the word data loads late.
