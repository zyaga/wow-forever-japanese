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
        self.deck: Any = None
        self.fallback: list[tuple[str, str]] = []  # why a chosen deck or note type is not used, and its name
        self.records = Records(records)
        self.reset = False  # a reset writes every field from the game, hand edits too
        self._theirs: dict[Any, tuple[str, dict[str, str]]] = {}  # note id → its owner mark and field map
        self._undo: int | None = None  # the sync's one step in Anki's undo list, started by its first write

    # ── the note type and the deck ───────────────────────────────────────────

    def _own(self) -> dict[str, Any] | None:
        """The add-on's note type. One of the same name that lacks the add-on's own field is the player's, and
        is
        left alone: the add-on's then takes a second name."""
        for name in (notetype.NAME, notetype.NAME + " (add-on)"):
            model = self.col.models.by_name(name)
            if model is None:
                self._name = name
                return None
            if any(f["name"] == notetype.OWN_FIELD for f in model["flds"]):
                return model
        raise RuntimeError("two note types use the add-on's names")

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
        self._choose()
        return changed

    def _choose(self) -> None:
        """The deck and note type new words go to: the player's choice when it can be used, else the add-on's
        own, with the reason. Neither the chosen deck nor the chosen note type is ever changed."""
        self.fallback, self.target, self.deck = [], None, None
        name = self.settings.note_type
        if name:
            model = self.col.models.by_name(name)
            fields = [f["name"] for f in model["flds"]] if model else []
            if model is None or (self.model and model["id"] == self.model["id"]):
                self.fallback.append(("note_type_missing", name))
            elif model.get("type") == MODEL_CLOZE:
                self.fallback.append(("note_type_cloze", name))
            elif not fieldmap.usable(fields, self.settings.fields.get(name, {})):
                self.fallback.append(("note_type_unmapped", name))
            else:
                self.target = model
        deck = self.settings.deck
        if deck:
            found = self.col.decks.id_for_name(deck)
            if found and not self.col.decks.is_filtered(found):
                self.deck = found
            else:
                self.fallback.append(("deck_missing", deck))

    def _fall_back(self, reason: str, name: str) -> None:
        if (reason, name) not in self.fallback:
            self.fallback.append((reason, name))

    def _deck(self) -> Any:
        # a deck Anki cannot put new cards in (filtered), or one gone since the setting was saved: the
        # add-on's own
        return self.deck or self.col.decks.id(notetype.DECK)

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
            mapping = self.settings.fields.get(note.note_type()["name"], {})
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
            return frozenset(self.settings.fields.get(self.target["name"], {}).values())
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
            mapping = self.settings.fields[target["name"]]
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

OWN_DECK_MARK = "wowForeverJapaneseDeck"
CHOSEN_DECK_MARK = "wowForeverJapaneseChosenDeck"
NOTE_TYPE_MARK = "wowForeverJapaneseNoteType"


def chosen_deck(col: Any, legacy: str) -> tuple[int, str]:
    return (0, "")


def choose_deck(col: Any, deck_id: int) -> None:
    col.set_config(CHOSEN_DECK_MARK, {"id": deck_id, "name": ""})
