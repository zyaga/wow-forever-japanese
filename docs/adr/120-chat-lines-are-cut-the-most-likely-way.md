# ADR-120: Chat lines are cut the most likely way

- **Status:** Accepted
- **Date:** 2026-12-22

## Context
Japanese is written without spaces, and a chat line has no word list of its own ([ADR-109](109-chat-tools.md)). The addon cut it itself: from left to right, the longest listed word at each place. A particle is in no list, so nothing spoke for it. When a particle and the start of the next word happened to spell a listed word, that word was taken and the real one was lost: はあなたに感謝した gave はあ ("huh") and no あなた, and のささやき gave のさ and さや. The word card and the word status marks both read the same cut, so both were wrong.

The shipped lines can say how often this happens. Each has a reading row that lists its words in order, and what lies between them is particles. Cut by the old rule, 12,552 of 107,616 distinct stretches of Japanese (11.7%) held a cut that ran across a listed word's edge.

## Decision
1. **Whole cuts are compared.** `Core/ChatWords` gives every piece of a cut a cost and takes the cut with the lowest total. It finds it in one pass over the characters, keeping the cheapest way to reach each one.
2. **A word's cost is how rare it is in the shipped lines:** the natural logarithm of all uses over the word's own, as a whole number. あなた costs 6 and はあ 12. `wfj generate` counts the uses and writes the number as the last part of the word's `chatja` row (`reading=n=rarity`).
3. **Particles are counted too.** Every run of hiragana between two listed words is counted the same way. One that no list holds and that is used 100 times or more ships as a joining row: a cost and no reading (`==3`). It lets a cut end there and never takes a card, a mark or a status.
4. **The other costs are set on the same scale.** A character in no list costs 16, more than any word, and each further hiragana of the same run 8, so a word nobody listed is passed over whole and not lent to the particle before it. An ending joined to a word costs 3 (か, よ and ね may follow any word that ends in hiragana, the verb endings only a stem, a word whose dictionary form is another word, or one of the player's own), a word of the player's own 6, a chat list word the shipped lines never use 12.
5. **A row without the number still works.** An older word data folder may load beside a newer addon ([ADR-119](119-the-word-data-loads-on-demand.md)); its words cost 10 each.
6. **The result is held by a test.** `tests/lua/spec/chat_cut_shipped_spec.lua` cuts every shipped line whose words are listed and fails when more than one stretch in a hundred is cut across a word's edge.
7. **Work per frame stays small.** The cuts of up to 300 lines are kept, and the chat marks stop starting lines after 2 ms and go on in the next frame.

## Consequences
- 782 of the same 107,616 stretches (0.73%) now hold a wrong cut. Counted from nine tenths of the lines and tried on the other tenth, the share falls from 11.8% to 0.8%, so the counts hold for lines they were not made from.
- Most of what is left is a choice between two fair readings, such as 必要がある as one word or two.
- The numbers are not delicate. Whole numbers do as well as exact ones, and the share hardly moves when joining words ship from 5 uses or from 150, or an unlisted character costs 12 or 22.
- The Japanese chat list grows by about 0.2 MB on disk, 4.7 MB for all chat files. A long line takes about as long to cut as before.
- A word in no list still has no card. That is a gap in the lists, not in the cut.
- An older addon cannot read the new rows, so with a newer word data folder it shows no Japanese chat cards until both folders are the same version. Every release ships both.

## Alternatives considered
- **A list of particles that never start a word.** は, の and に also start ordinary words (はい, のど, にもつ), so a fixed rule trades one wrong cut for another.
- **The shipped word list of a line the addon wrote itself** (a whisper's header, an emote). The line's key would have to be kept through the chat history and its names and numbers matched again. The new cut alone brings those interface lines from 762 wrong of 11,501 to 23, so a second way was not worth its weight.
- **A tokenizer with its own dictionary.** The addon ships no libraries, and a dictionary of that size would cost every player tens of megabytes.
- **Costs in a table of their own.** Another 67,000 entries in the client's memory for what fits at the end of a row already there.
