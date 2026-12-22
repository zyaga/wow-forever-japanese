# ADR-120: Chat lines are cut the most likely way

- **Status:** Accepted
- **Date:** 2026-12-22

## Context
Japanese is written without spaces, and a chat line has no word list of its own ([ADR-109](109-chat-tools.md)). The addon cut it itself: from left to right, the longest listed word at each place. A one-character particle is in no list, so nothing spoke for it. When a particle and the start of the next word happened to spell a listed word, that word was taken and the real one was lost: はあなたに感謝した gave はあ ("huh") and no あなた, and のささやき gave のさ and さや. The word card and the word status marks both read the same cut, so both were wrong.

The shipped lines can say how often this happens. Each has a reading row that lists its words in order, and what lies between them is particles. Cut by the old rule, 12,552 of 107,616 distinct stretches of Japanese (11.7%) held a cut that ran across a listed word's edge.

## Decision
1. **Whole cuts are compared.** `Core/ChatWords` gives every piece of a cut a cost and takes the cut with the lowest total. It finds it in one pass over the characters, keeping the cheapest way to reach each one.
2. **A word's cost is how rare it is in the shipped lines:** the natural logarithm of all uses over the word's own, as a whole number. あなた costs 6 and はあ 12. `wfj generate` counts the uses and writes the number as the last part of the word's `chatja` row (`reading=n=rarity`).
3. **Particles are counted too.** Every run of hiragana around the listed words is counted the same way. One that holds no listed word and is used 100 times or more ships as a joining row: a cost and no reading (`==3`). It lets a cut end there and never takes a card, a mark or a status.
4. **The other costs are set on the same scale.** A character in no list costs 16, more than any word, and each further hiragana of the same run 8, so a word nobody listed is passed over whole and not lent to the particle before it. A word of the player's own costs 4, and a chat list word at most 10, since players use those more than the game text does.
5. **A listed word is no rarer than the particles it is made of.** のに costs what の and に cost together, and at the same total the longer piece is kept. Without this のに and ので would lose to their own parts in every line.
6. **Endings are joined where that is the cheapest cut, at 3 each.** か, よ and ね may follow any word that ends in hiragana, the verb endings only a stem. A stem is a word whose dictionary form is another word (行き: 行く), or a word of the player's own. A word with a kanji that is listed as a noun may be one too, for 3 more an ending: 狩り, 遊び and 戦い are nouns in the lists and verbs in 狩りましょう. It takes only ます, たい and their forms, because ない, た and ください after a noun or an adverb are other words or start one (何かない, 今すぐください, 必ずたおす). One that ends like the stem or the て form of a verb (答え, 始め, 誘って) takes them all.
7. **A row without the number still works.** An older word data folder may load beside a newer addon ([ADR-119](119-the-word-data-loads-on-demand.md)); its words cost 10 each.
8. **The result is held by a test.** `tests/lua/spec/chat_cut_shipped_spec.lua` cuts every shipped line whose words are listed and fails when more than one stretch in a hundred is cut across a word's edge. The shipped lines are not chat, so it also cuts a list of phrases players type (狩りましょう, 行きませんから, くださいませんか).
9. **Work per frame stays small.** The cuts of up to 300 lines are kept, and the chat marks stop starting lines after 2 ms and go on in the next frame.

## Consequences
- 794 of the same 107,616 stretches (0.74%) now hold a wrong cut. Counted from nine tenths of the lines and tried on the other tenth, the share falls from 11.8% to 0.8%, so the counts hold for lines they were not made from.
- Most of what is left is a choice between two fair readings, such as 必要がある as one word or two.
- The numbers are not delicate. Whole numbers do as well as exact ones, and the share hardly moves when joining words ship from 5 uses or from 150, or an unlisted character costs 12 or 22.
- The Japanese chat list grows by about 0.2 MB on disk, 4.7 MB for all chat files. A long line takes about a third longer to cut (0.19 ms against 0.14 ms in LuaJIT with its compiler off), which is why cuts are kept and the marks have a limit per frame.
- A word that starts with a listed word and a particle can still lose: ところで is cut as ところ and で, because ところ is common. A limit like the one in point 5 over every listed word was tried, and about 300 more words such as これは then took their particle in.
- A word in no list still has no card. That is a gap in the lists, not in the cut.
- An older addon cannot read the new rows, so with a newer word data folder it shows no Japanese chat cards until both folders are the same version. Every release ships both.

## Alternatives considered
- **A list of particles that never start a word.** は, の and に also start ordinary words (はい, のど, にもつ), so a fixed rule trades one wrong cut for another.
- **The shipped word list of a line the addon wrote itself** (a whisper's header, an emote). The line's key would have to be kept through the chat history and its names and numbers matched again. The new cut alone brings those interface lines from 762 wrong of 11,501 to 23, so a second way was not worth its weight.
- **A tokenizer with its own dictionary.** The addon ships no libraries, and a dictionary of that size would cost every player tens of megabytes.
- **Costs in a table of their own.** Another 67,000 entries in the client's memory for what fits at the end of a row already there.
