# ADR-117: A chosen note type's notes are known by a tag

- **Status:** Accepted
- **Date:** 2026-12-08

## Context
The Anki add-on ([ADR-110](110-a-ready-made-export-for-the-anki-add-on.md)) makes notes of its own note type. Every one of them carries two things in its fields: the word it belongs to (`Key`, with `Game`) and a record of what the add-on last wrote to each field (`Sync`). The first tells a sync which note is which word. The second keeps the player's hand edits: a field is rewritten only while it still holds what the add-on wrote.

Players who already study with a note type of their own (Lapis, for example) asked for new words to go onto that note type and into a deck they choose. Such a note type has no `Key` and no `Sync` field, and the add-on may not change it. The player's own notes of that type, which may hold the same words, must never be read as the add-on's or changed.

So the add-on needs, for each note it makes on another note type, a way to know the note is its own and which word it is, and a place for the write record. Both have to work on a second computer that gets the collection through AnkiWeb.

The plan first put both in one collection config entry (note id to game, key and record), like the existing `wowForeverJapaneseSeen` mark. Anki's own `set_config` documentation says a collection's config is sent on every sync and asks add-ons to keep it to a few kilobytes. A record per note runs to hundreds of kilobytes for a long word list.

## Decision
1. **A tag says which notes are the add-on's.** Each note the add-on makes on another note type gets a tag `wfj::note::<12 hex>`, a fingerprint of the word's game and key. A key can hold spaces, which a tag cannot, so the tag holds the fingerprint and not the key. A sync reads only notes of another note type that carry such a tag. A note the player made never has it, so it is never read or changed. The tag travels with the note through AnkiWeb.
2. **The write record stays on the machine.** What the add-on last wrote to each tagged note is kept in a JSON file in the add-on's `user_files` folder, one file per collection: `user_files/notes/<fingerprint of the collection's path>.json` (`records.py`). Anki keeps an add-on's `user_files` folder when it updates the add-on. The record is the same JSON the add-on's own notes keep in `Sync`.
3. **Without the file, filled fields are the player's.** On a machine that has no record for a tagged note (another computer, a new install), every filled field counts as edited by the player and is never overwritten. Only empty mapped fields are filled.
4. **A deleted note's record is dropped** at the next sync. The word is not made again, the same as for the add-on's own notes, until **Add deleted cards again**.
5. The chosen note type is never changed: no field added, no template or styling written.

## Consequences
- The player's note type keeps its fields, so choosing it asks for no one-way sync with AnkiWeb.
- The collection's config stays small: the tags are part of the notes, and the records never leave the machine.
- On a second computer, game changes to fields that already hold text do not reach those notes. Empty mapped fields still fill. **Reset to the game's data** on that computer rewrites the selected notes and starts a record there.
- A player who removes the tag from a note makes it their own: the add-on no longer reads or changes it.
- Anki's **Create Copy** keeps the tags, so a copy carries the same tag as its note. The oldest note of a tag (the lowest note id) is the add-on's; the copy is the player's and is never read or changed.
- Undoing a sync, a full download from AnkiWeb or a restored backup puts the notes back but not the local record, so a field can stop updating. This is safe (it counts as the player's, so nothing is overwritten); **Reset to the game's data** puts it right.
- A player who adds such a tag to a note by hand makes the add-on read it as the word whose fingerprint the tag holds. The tag's form makes this unlikely by accident.
- The add-on's own notes are unchanged: they keep `Key`, `Game` and `Sync`, byte for byte.

## Alternatives considered
- **A hidden field on the player's note type.** Rejected: it changes the player's note type, which makes Anki ask for a one-way sync of the whole collection with AnkiWeb, and the player did not ask for a field.
- **The collection's config** (note id to game, key and record). Rejected: it is sent on every sync, and Anki asks add-ons to keep it to a few kilobytes; the records outgrow that.
- **A tag holding the key itself.** Rejected: a key can hold spaces, and a tag cannot.
- **Matching the player's notes by the word in their first field.** Rejected: it cannot tell the player's own note from the add-on's, so a sync could change a note the player made.
