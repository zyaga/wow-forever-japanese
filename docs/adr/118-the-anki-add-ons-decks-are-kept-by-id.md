# ADR-118: The Anki add-on keeps its decks and note types by id, per collection

- **Status:** Accepted
- **Date:** 2026-12-09

## Context
The Anki add-on ([ADR-110](110-a-ready-made-export-for-the-anki-add-on.md)) put new cards in the deck named `WoW Forever Japanese`, made if missing. Anki names a deck by its full path, so a player who moved that deck under one of their own decks (`1. Japanese::WoW Forever Japanese`) got a second, top-level deck at the next sync, with the new words in it. The deck a player chooses ([ADR-117](117-a-chosen-note-types-notes-are-known-by-a-tag.md)) was kept as a name in the add-on's config, so renaming or moving it sent new words back to the add-on's own deck. The add-on's own note type was found by name too: renaming it made a second one, and the notes of the first stopped updating.

Anki keeps a deck's and a note type's id through a rename and a move. An id means something only in the collection it came from: the default deck is id 1 in every profile. The add-on's config is shared by every profile.

## Decision
1. **By id, in the collection.** The add-on keeps three entries in each collection's config: its own deck id (`wowForeverJapaneseDeck`), its own note type id (`wowForeverJapaneseNoteType`), and the chosen deck (`wowForeverJapaneseChosenDeck`: the id, 0 for the add-on's own, and the name it last had, for the notice when it is gone). The deck choice is made and kept per profile; the other settings stay shared.
2. **The add-on's own deck** is the stored id while that deck takes cards. Without one: a deck named `WoW Forever Japanese` at any level, the one holding most of the add-on's cards, then the top-level one; its id is stored at the first sync that finds it, whether or not a card goes there. Only when a new card has nowhere to go is that deck made. So a player who moved the deck before this version, or renames it right after upgrading, gets no second deck either.
3. **The chosen deck** is the stored id while it exists and is not filtered; otherwise the add-on's own, with the notice. While it takes cards, the add-on's own deck is neither looked up nor made.
4. **An earlier version's choice** (a deck name in the config) is taken over once per profile: that profile's deck of that name; or the add-on's own when it has none, when the name is the add-on's own deck, or when that deck takes no new cards. The config keeps the name for profiles not yet opened.

5. **The chosen note type** is kept the same way (`wowForeverJapaneseChosenNoteType`), taken over once from the name in the config, and used while it exists; otherwise the add-on's own, with the notice. **Field maps** stay in the config by note type name, as the settings window saves them, and each collection keeps a copy by note type id (`wowForeverJapaneseFieldMaps`), refreshed from the names it has at each sync, so a renamed note type keeps its map.
6. **The oldest Anki** the add-on supports, 23.10, runs these checks on every pull request (`anki-oldest`), so the by-id code is tested on its Python 3.9 as well as on Anki 25.

## Consequences
- Renaming or moving the add-on's deck, its note type, the chosen deck or the chosen note type changes nothing for new words, and a renamed note type's notes keep updating.
- The deck and note type choices travel with the collection through AnkiWeb, so the same collection on another computer keeps it. A different profile makes its own choice.
- Five small entries in the collection's config, written only when they change.
- A second `WoW Forever Japanese` deck an earlier version made stays as an ordinary deck; the add-on uses the one holding its cards.
- An older add-on ignores the entries and goes back to names.

## Alternatives considered
- **Deck ids in the add-on's config.** Rejected: shared by every profile, where the same id can be another deck or none.
- **Find the add-on's deck by its last name part only.** Kept as the fallback when no id is stored, not as the rule: a rename to any other name would still make a second deck.
- **Take the deck holding the add-on's cards, whatever its name.** Rejected: after a player chose another deck and then went back to the add-on's own, new words would go to the deck they had left.
