"""The add-on's side of an Anki collection: its note type, its deck, its notes and the media. The only module
that
calls Anki's collection, and it writes nothing but note types, notes' fields and media files: never a card, a
review or a schedule."""

from __future__ import annotations

import html
from pathlib import Path
from typing import Any

from anki.consts import MODEL_CLOZE

from . import fieldmap, media, notetype, plan, sync
from .records import Records
from .settings import Settings

# where the collection keeps a mark of the card the add-on last wrote: the card is rewritten when the add-on's
# own card changes (a card choice, a new version), never because the player changed the note type's template
CARD_MARK = "wowForeverJapaneseCard"
# and, for each place words are saved, the newest word a sync has seen: a word no newer than that with no note
# was deleted by the player, and stays deleted
SEEN_MARK = "wowForeverJapaneseSeen"
# the add-on's own deck and note type, and the deck the player chose, by id: Anki keeps an id through a rename
# or a move under another deck, and a name does not survive either. They are kept in each collection, since
# an id means something only in the collection it came from.
OWN_DECK_MARK = "wowForeverJapaneseDeck"
NOTE_TYPE_MARK = "wowForeverJapaneseNoteType"
CHOSEN_DECK_MARK = "wowForeverJapaneseChosenDeck"  # {"id": deck id, 0 for the add-on's own; "name": its name}
# the note type the player chose, the same way; and each note type's field map by its id, so a rename keeps it
CHOSEN_NOTE_TYPE_MARK = "wowForeverJapaneseChosenNoteType"
FIELD_MAPS_MARK = "wowForeverJapaneseFieldMaps"  # {"<note type id>": {field: game value}}


def _id(value: Any) -> int:
    """A stored id, or 0 for anything else a hand-edited config may hold (a bool is not an id)."""
    return value if type(value) is int and value > 0 else 0


def _usable(col: Any, deck_id: int) -> dict[str, Any] | None:
    """The deck, when it exists and new cards can go into it (a filtered deck only borrows cards)."""
    deck = col.decks.get(deck_id, default=False) if deck_id else None
    return deck if deck and not deck["dyn"] else None


def own_ids(col: Any) -> tuple[int, int]:
    """The ids of the add-on's own deck and note type in this collection; 0 for one not kept yet."""
    return _id(col.get_config(OWN_DECK_MARK, None)), _id(col.get_config(NOTE_TYPE_MARK, None))


def chosen_deck(col: Any, legacy: str) -> tuple[int, str]:
    """The deck the player chose in this collection, as its id (0: the add-on's own) and the name it last had.
    A collection with no choice yet takes the deck name an earlier version kept in the shared settings, once:
    a name this collection does not have, the add-on's own deck or a deck that takes no new cards means the
    add-on's own."""
    kept = col.get_config(CHOSEN_DECK_MARK, None)
    if isinstance(kept, dict) and type(kept.get("id")) is int and kept["id"] >= 0:
        name = kept.get("name")
        return kept["id"], name if isinstance(name, str) else ""
    found = col.decks.id_for_name(legacy) if legacy else None
    own = own_ids(col)[0] or col.decks.id_for_name(notetype.DECK)
    return choose_deck(col, found if found != own and _usable(col, found) else 0)


def choose_deck(col: Any, deck_id: int) -> tuple[int, str]:
    name = (col.decks.name_if_exists(deck_id) if deck_id else None) or ""
    # written only when it changed: every write marks the collection as changed for AnkiWeb
    if col.get_config(CHOSEN_DECK_MARK, None) != {"id": deck_id, "name": name}:
        col.set_config(CHOSEN_DECK_MARK, {"id": deck_id, "name": name})
    return deck_id, name


def chosen_note_type(col: Any, legacy: str) -> tuple[int, str]:
    """The note type the player chose in this collection, as its id (0: the add-on's own) and the name it
    last had. A collection with no choice yet takes the name an earlier version kept in the shared settings,
    once."""
    kept = col.get_config(CHOSEN_NOTE_TYPE_MARK, None)
    if isinstance(kept, dict) and type(kept.get("id")) is int and kept["id"] >= 0:
        name = kept.get("name")
        return kept["id"], name if isinstance(name, str) else ""
    model = col.models.by_name(legacy) if legacy else None
    own = own_ids(col)[1]
    return choose_note_type(col, model["id"] if model and model["id"] != own and not _is_own(model) else 0)


def choose_note_type(col: Any, type_id: int) -> tuple[int, str]:
    model = col.models.get(type_id) if type_id else None
    name = model["name"] if model else ""
    if col.get_config(CHOSEN_NOTE_TYPE_MARK, None) != {"id": type_id, "name": name}:
        col.set_config(CHOSEN_NOTE_TYPE_MARK, {"id": type_id, "name": name})
    return type_id, name


def field_maps(col: Any, by_name: dict[str, dict[str, str]]) -> dict[int, dict[str, str]]:
    """Each note type's field map in this collection, by the note type's id. The shared settings keep the
    maps by name, as the settings window saves them: a name this collection has updates that note type's map
    here, and a note type renamed since keeps the map it had."""
    kept = col.get_config(FIELD_MAPS_MARK, None)
    maps = {k: dict(v) for k, v in kept.items() if isinstance(v, dict)} if isinstance(kept, dict) else {}
    for name, mapping in by_name.items():
        model = col.models.by_name(name)
        if model is not None and not _is_own(model):
            maps[str(model["id"])] = dict(mapping)
    if maps != kept:
        col.set_config(FIELD_MAPS_MARK, maps)
    return {int(k): v for k, v in maps.items() if k.isdigit()}


def _is_own(model: dict[str, Any]) -> bool:
    return any(f["name"] == notetype.OWN_FIELD for f in model["flds"])


class AnkiNotes:
    def __init__(
        self,
        col: Any,
        settings: Settings,
        shrink: media.Shrink | None = None,
        records: Path | None = None,
    ):
        self.col = col
        self.settings = settings
        self.shrink = shrink
        self.model: dict[str, Any] | None = None
        self.target: dict[str, Any] | None = None  # the chosen note type new words are made of, when usable
        self.deck: Any = None  # where new cards go: the chosen deck, or the add-on's own once a card is made
        self.fallback: list[tuple[str, str]] = []  # why a chosen deck or note type is not used, and its name
        self.maps: dict[int, dict[str, str]] = {}  # each note type's field map, by its id
        self.records = Records(records)
        self.reset = False  # a reset writes every field from the game, hand edits too
        self._theirs: dict[Any, tuple[str, dict[str, str]]] = {}  # note id → its owner mark and field map
        self._undo: int | None = None  # the sync's one step in Anki's undo list, started by its first write

    # ── the note type and the deck ───────────────────────────────────────────

    def _own(self) -> dict[str, Any] | None:
        """The add-on's note type: the one it made, by id, whatever the player renamed it to; else by name.
        One of the same name that lacks the add-on's own field is the player's, and is left alone: the
        add-on's then takes a second name."""
        kept = own_ids(self.col)[1]
        model = self.col.models.get(kept) if kept else None
        if model is not None and _is_own(model):
            return model
        for name in (notetype.NAME, notetype.NAME + " (add-on)"):
            model = self.col.models.by_name(name)
            if model is None:
                self._name = name
                return None
            if _is_own(model):
                return model
        raise RuntimeError("two note types use the add-on's names")

    def _keep(self, key: str, value: Any) -> None:
        # written only when it changed: every write marks the collection as changed for AnkiWeb
        if self.col.get_config(key, None) != value:
            self.col.set_config(key, value)

    def prepare(self) -> bool:
        """Make the note type, or bring one made earlier up to date: missing fields added (no note loses one),
        the
        card's template and styling as the choices have them. → whether anything was written."""
        front, back, css = notetype.card(self.settings)
        mark = plan.fingerprint("\0".join((front, back, css)))
        models = self.col.models
        model = self._own()
        if model is None:
            model = models.new(self._name)
            for name in notetype.FIELDS:
                models.add_field(model, models.new_field(name))
            template = models.new_template(notetype.CARD)
            template["qfmt"], template["afmt"] = front, back
            models.add_template(model, template)
            model["css"] = css
            models.add_dict(model)
            self.col.set_config(CARD_MARK, mark)
            self.model = models.by_name(self._name)
            self._keep(NOTE_TYPE_MARK, self.model["id"])
            self._adopt_own_deck()
            self._choose()
            return True
        changed = False
        have = {f["name"] for f in model["flds"]}
        for name in notetype.FIELDS:
            if name not in have:
                models.add_field(model, models.new_field(name))
                changed = True
        template = model["tmpls"][0]
        rewrite = self.col.get_config(CARD_MARK, None) != mark
        if rewrite and (template["qfmt"], template["afmt"], model["css"]) != (front, back, css):
            template["qfmt"], template["afmt"], model["css"] = front, back, css
            changed = True
        if changed:
            models.update_dict(model)
            model = models.get(model["id"])
        if rewrite:
            self.col.set_config(CARD_MARK, mark)
        self.model = model
        self._keep(NOTE_TYPE_MARK, model["id"])
        self._adopt_own_deck()
        self._choose()
        return changed

    def _choose(self) -> None:
        """The deck and note type new words go to: the player's choice when it can be used, else the add-on's
        own, with the reason. Neither the chosen deck nor the chosen note type is ever changed."""
        self.fallback, self.target, self.deck = [], None, None
        self.maps = field_maps(self.col, self.settings.fields)
        type_id, name = chosen_note_type(self.col, self.settings.note_type)
        if type_id:
            model = self.col.models.get(type_id)
            fields = [f["name"] for f in model["flds"]] if model else []
            if model is None or (self.model and model["id"] == self.model["id"]):
                self.fallback.append(("note_type_missing", name))
            elif model.get("type") == MODEL_CLOZE:
                self.fallback.append(("note_type_cloze", model["name"]))
            elif not fieldmap.usable(fields, self.maps.get(type_id, {})):
                self.fallback.append(("note_type_unmapped", model["name"]))
            else:
                self.target = model
            if model is not None and model["name"] != name:
                # the name the notice gives, should the note type go later
                choose_note_type(self.col, type_id)
        deck_id, name = chosen_deck(self.col, self.settings.deck)
        deck = _usable(self.col, deck_id)
        if deck:
            self.deck = deck_id
            if deck["name"] != name:
                # the name the notice gives, should the deck go later
                choose_deck(self.col, deck_id)
        elif deck_id:
            self.fallback.append(("deck_missing", name))

    def _fall_back(self, reason: str, name: str) -> None:
        if (reason, name) not in self.fallback:
            self.fallback.append((reason, name))

    def _deck(self) -> Any:
        # a chosen deck that is gone or filtered: the add-on's own
        if not self.deck:
            self.deck = self._own_deck()
        return self.deck

    def _own_deck(self) -> Any:
        """The add-on's own deck (see `_find_own_deck`), made by its name when there is none."""
        kept = self._find_own_deck() or self.col.decks.id(notetype.DECK)
        self._keep(OWN_DECK_MARK, kept)
        return kept

    def _adopt_own_deck(self) -> None:
        # a collection from a version that kept no id: its deck is kept now, before the player can rename it
        # and before a chosen deck's name is taken over, whether or not a card goes there this time
        if not own_ids(self.col)[0]:
            found = self._find_own_deck()
            if found:
                self._keep(OWN_DECK_MARK, found)

    def _find_own_deck(self) -> int:
        """The add-on's own deck: the one it kept, by id. Else a deck named like it at any level (one moved
        under another deck before the add-on kept its id), the one holding most of its cards first, then the
        top-level one. 0 when there is none."""
        decks = self.col.decks
        kept = own_ids(self.col)[0]
        if _usable(self.col, kept):
            return kept
        named = [
            int(d.id)
            for d in decks.all_names_and_ids(include_filtered=False)
            if d.name.split("::")[-1] == notetype.DECK
        ]
        if not named:
            return 0
        assert self.model is not None
        # a card in a filtered deck still belongs to the deck it came from (odid)
        held = dict(
            self.col.db.all(
                "select case when c.odid then c.odid else c.did end as home, count() from cards c"
                " join notes n on c.nid = n.id where n.mid = ? group by home",
                self.model["id"],
            )
        )
        top = decks.id_for_name(notetype.DECK)
        return max(named, key=lambda d: (held.get(d, 0), d == top))

    # ── what a sync asks for ─────────────────────────────────────────────────

    def notes(self) -> dict[tuple[str, str], tuple[Any, dict[str, str]]]:
        assert self.model is not None
        names = [f["name"] for f in self.model["flds"]]
        found = {}
        for note_id, joined in self.col.db.all("select id, flds from notes where mid = ?", self.model["id"]):
            # Anki before 25.07 runs on Python 3.9, where zip() takes no `strict`
            fields = dict(zip(names, joined.split("\x1f")))
            named = (html.unescape(fields.get("Game", "")), html.unescape(fields.get("Key", "")))
            if named[1] and named not in found:
                found[named] = (note_id, fields)
        found.update(self._their_notes())
        return found

    def _their_notes(self) -> dict[tuple[str, str], tuple[Any, dict[str, str]]]:
        """The add-on's notes of the note types the player chose, known by their owner tag. A note is read
        through the map of its own note type, so a note made before the player chose another keeps its map."""
        assert self.model is not None
        found = {}
        self._theirs = {}
        # the oldest note of a mark is the add-on's: a copy made in Anki keeps the tags and is the player's
        for note_id in sorted(self.col.find_notes(f"tag:{fieldmap.OWNER_TAG}*")):
            note = self.col.get_note(note_id)
            if note.mid == self.model["id"]:
                continue
            marks = fieldmap.marks(note.tags)
            if not marks or (sync.OWNED, marks[0]) in found:
                continue
            mark = marks[0]
            mapping = self.maps.get(note.mid, {})
            self._theirs[note_id] = (mark, mapping)
            fields = fieldmap.to_game(dict(note.items()), mapping)
            fields["Sync"] = self.records.get(mark)
            # the game is in the owner tag: written once, like the add-on's own notes' Game field
            fields["Game"] = sync.OWNED
            found[(sync.OWNED, mark)] = (note_id, fields)
        self.records.keep_only({mark for mark, _ in self._theirs.values()})
        return found

    def fills(self, note_id: Any | None) -> frozenset[str] | None:
        if note_id is None:
            if self.target is None:
                return None
            return frozenset(self.maps.get(self.target["id"], {}).values())
        if note_id in self._theirs:
            return frozenset(self._theirs[note_id][1].values())
        return None

    def _writing(self) -> None:
        if self._undo is None:
            self._undo = self.col.add_custom_undo_entry(notetype.NAME)

    def finish(self) -> Any:
        """Close the sync's undo step. → Anki's record of what changed, or None when no note was written."""
        changes = None
        if self._undo is not None:
            changes = self.col.merge_undo_entries(self._undo)
            self._undo = None
        try:
            self.records.save()
        except OSError:
            # the notes are written; without their record a filled field counts as the player's, which is safe
            self._fall_back("records_unsaved", str(self.records.path))
        return changes

    def add(self, fields: dict[str, str], tags: list[str]) -> None:
        assert self.model is not None
        self._writing()
        target, mapping = self.target, {}
        if target is not None:
            mapping = self.maps[target["id"]]
            first = target["flds"][0]["name"]
            if not fieldmap.to_note(fields, mapping).get(first, ""):
                # Anki would make a card with an empty front
                self._fall_back("first_field_empty", target["name"])
                target = None
        if target is None:
            note = self.col.new_note(self.model)
            for name in notetype.FIELDS:
                note[name] = fields.get(name, "")
        else:
            note = self.col.new_note(target)
            have = set(note.keys())
            for name, value in fieldmap.to_note(fields, mapping).items():
                if name in have:
                    note[name] = value
            identity = (html.unescape(fields.get("Game", "")), html.unescape(fields.get("Key", "")))
            tag = fieldmap.owner_tag(identity)
            note.add_tag(tag)
            self.records.put(fieldmap.owned(tag) or "", fields.get("Sync", ""))
        for tag in tags:
            note.add_tag(tag)
        self.col.add_note(note, self._deck())

    def update(self, note_id: Any, writes: dict[str, str], tags: list[str]) -> bool:
        note = self.col.get_note(note_id)
        if note_id in self._theirs:
            mark, mapping = self._theirs[note_id]
            if "Sync" in writes:
                self.records.put(mark, writes["Sync"])
            have = dict(note.items())
            first = fieldmap.to_game(have, mapping)
            writes = {
                k: v
                for k, v in fieldmap.to_note(writes, mapping).items()
                # an empty field is untouched, like one the add-on never wrote
                if k in have and (self.reset or have[k] in ("", first.get(mapping[k], "")))
            }
            if not writes and not tags:
                return False
        self._writing()
        for name, value in writes.items():
            note[name] = value
        for tag in tags:
            note.add_tag(tag)
        self.col.update_note(note)
        return True

    def marks(self) -> dict[str, float]:
        marks = self.col.get_config(SEEN_MARK, None)
        return dict(marks) if isinstance(marks, dict) else {}

    def set_marks(self, marks: dict[str, float]) -> None:
        self.col.set_config(SEEN_MARK, marks)

    def store(self, kind: str, path: Path) -> str | None:
        ready = media.picture(path, self.shrink) if kind == "image" else media.sound(path)
        if ready is None:
            return None
        name, data = ready
        return self.col.media.write_data(name, data)

    def keys_of(self, note_ids: list[Any]) -> set[tuple[str, str]]:
        """The game and word key of those notes that are the add-on's."""
        assert self.model is not None
        keys = set()
        for note_id in note_ids:
            note = self.col.get_note(note_id)
            if note.mid == self.model["id"] and note["Key"]:
                keys.add((html.unescape(note["Game"]), html.unescape(note["Key"])))
                continue
            marks = fieldmap.marks(note.tags)
            if marks and note.mid != self.model["id"]:
                keys.add((sync.OWNED, marks[0]))
        return keys
