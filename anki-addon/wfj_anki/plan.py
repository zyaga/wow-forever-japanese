"""What one saved word becomes in Anki, and which of a note's fields a sync may write.

The rule for a note the add-on made: a field is written only while it still holds what the add-on last wrote
there.
The note's `Sync` field keeps a fingerprint of each field's last written text, so a field the player changed
by hand
is told apart from one the game changed, and the record travels with the collection. Nothing here touches
Anki.
"""

from __future__ import annotations

import hashlib
import html
import json
import time
import unicodedata
from collections.abc import Callable
from dataclasses import dataclass
from pathlib import Path
from typing import Any

from .discover import game as client_game

SCHEMA = 1  # the newest shape of the game's table this version reads

FIELDS = [
    "Key",
    "Word",
    "Reading",
    "Dictionary form",
    "Its reading",
    "Meaning",
    "Sentence",
    "Word (furigana)",
    "Japanese sentence",
    "Image",
    "Audio",
    "Source",
    "Quest",
    "Quest ID",
    "Game",
    "Saved",
    "Lang",
    "Sync",
]

# a value only a note type the player chose can take: such types often keep a sentence without readings beside
# one with them, and the add-on's own note type has no field for it
PLAIN_SENTENCE = "Sentence (no readings)"

# each field that is plain text, and the row value it shows
_TEXT = {
    "Word": "word",
    "Reading": "reading",
    "Dictionary form": "lemma",
    "Its reading": "lemmaReading",
    "Meaning": "meaning",
    "Sentence": "sentenceFurigana",
    "Word (furigana)": "wordFurigana",
    "Japanese sentence": "jaSentence",
    "Source": "source",
    "Quest": "questTitle",
    "Quest ID": "questId",
    "Lang": "lang",
}


_GAMES = {"forever": "Forever", "retail": "Retail", "classic-era": "Classic Era", "classic": "Classic"}


def game_label(game: str) -> str:
    """The game's name as a note shows it."""
    return _GAMES.get(game) or game.replace("-", " ").title()


def game_tag(game: str) -> str:
    return f"wow::{game}"


@dataclass(frozen=True)
class Row:
    key: str
    client: Path  # the client folder the word was saved in: its media is there
    values: dict[str, Any]
    shot: str
    audio: tuple[str, ...]
    source: str = ""  # the client and account it was saved on, the same on every machine: "_forever_/NAME"
    saved: float = 0  # when it was saved in the game
    game: str = ""  # which game it was saved in ("forever", "retail"), from the client folder's name

    @property
    def identity(self) -> tuple[str, str]:
        """What tells this word's note from every other: two games can save the same word under one key."""
        return (game_label(self.game), self.key)


def rows(tables: list[tuple[Any, Any]]) -> tuple[list[Row], bool]:
    """The words of every saved file, one per game and key (the newest file's when two of a game hold the
    same key), in saved order.
    Also whether a table from a newer addon version was seen: it is passed over, never half read."""
    newer = False
    by_key: dict[tuple[str, str], tuple[float, Row]] = {}
    for saved, table in tables:
        game = client_game(saved.client)
        if not isinstance(table, dict):
            continue
        schema = table.get("schema")
        if not isinstance(schema, int) or isinstance(schema, bool):
            continue
        if schema > SCHEMA:
            newer = True
            continue
        written = table.get("written")
        written = written if isinstance(written, (int, float)) and not isinstance(written, bool) else 0
        entries = table.get("rows")
        for entry in entries if isinstance(entries, list) else []:
            if not isinstance(entry, dict):
                continue
            key = entry.get("key")
            if not isinstance(key, str) or not key:
                continue
            if (game, key) in by_key and by_key[game, key][0] >= written:
                continue
            audio = entry.get("audio")
            when = entry.get("saved")
            by_key[game, key] = (
                written,
                Row(
                    key=key,
                    client=saved.client,
                    values=entry,
                    shot=_text(entry.get("shot")),
                    audio=tuple(a for a in audio if isinstance(a, str)) if isinstance(audio, list) else (),
                    source=f"{saved.client.name}/{saved.path.parent.parent.name}",
                    saved=when if isinstance(when, (int, float)) and not isinstance(when, bool) else 0,
                    game=game,
                ),
            )
    return [row for _, row in by_key.values()], newer


def _text(value: Any) -> str:
    if value is None or isinstance(value, (dict, list)):
        return ""
    if isinstance(value, bool):
        return ""
    return str(value)


def text_fields(row: Row, extra: bool = False) -> dict[str, str]:
    """The note's text fields as the game gives them: the game writes them ready for a field, as HTML. `extra`
    adds the values only another note type takes."""
    out = {field: _text(row.values.get(name)) for field, name in _TEXT.items()}
    if extra:
        out[PLAIN_SENTENCE] = _text(row.values.get("sentence"))
    # the day in UTC, so a player who travels does not get every card rewritten
    out["Saved"] = time.strftime("%Y-%m-%d", time.gmtime(row.saved)) if row.saved else ""
    return out


def fingerprint(text: str) -> str:
    """A short mark of a field's text. Anki may store the same text in another Unicode form, so the form is
    fixed
    first."""
    return hashlib.sha1(unicodedata.normalize("NFC", text).encode("utf-8")).hexdigest()[:12]


def _record(text: str) -> tuple[dict[str, str], dict[str, str]]:
    try:
        record = json.loads(text) if text else {}
    except ValueError:
        record = {}
    if not isinstance(record, dict):
        record = {}
    wrote, sources = record.get("f"), record.get("src")
    return (
        dict(wrote) if isinstance(wrote, dict) else {},
        dict(sources) if isinstance(sources, dict) else {},
    )


def image_field(name: str) -> str:
    return f'<img src="{html.escape(name, quote=True)}">'


def audio_field(names: list[str]) -> str:
    return "".join(f"[sound:{name}]" for name in names)


class _Note:
    """One note's fields as they stand, what the add-on last wrote to each, and what a sync will write."""

    def __init__(self, current: dict[str, str] | None, force: bool):
        self.new = current is None
        self.now = current or {}
        self.force = force
        self.wrote, self.sources = _record(self.now.get("Sync", ""))
        self.writes: dict[str, str] = {}

    def edited(self, field: str) -> bool:
        if self.new or self.force:
            return False
        last = self.wrote.get(field)
        if last is None:  # a field this note never had a value written to: empty means untouched
            return self.now.get(field, "") != ""
        return fingerprint(self.now.get(field, "")) != last

    def put(self, field: str, value: str) -> None:
        if self.new or self.now.get(field, "") != value:
            self.writes[field] = value
        self.wrote[field] = fingerprint(value)

    def media(self, field: str, named: object, state: object, fetch: Callable[[], str | None]) -> bool:
        """Fill a media field from the files the game names; `state` tells one version of those files from the
        next. → whether a file the note needs was missing."""
        if not named:
            # the game names no file (no screenshot taken, the voice pack off): what the note holds stays
            if self.new:
                self.put(field, "")
            return False
        if self.edited(field):
            return False
        mark = fingerprint(json.dumps(state))
        same = self.sources.get(field) == mark and self.now.get(field, "") != ""
        if same and not self.new and not self.force:
            return False  # the same files as last time, and the field still holds them
        value = fetch()
        if value is None:
            if self.new:
                self.put(field, "")
            # a field that holds something keeps it, so a file gone from the game is no loss to report
            return self.now.get(field, "") == ""
        self.put(field, value)
        self.sources[field] = mark
        return False


def note_changes(
    row: Row,
    current: dict[str, str] | None,
    fetch: Callable[[str, Row], str | None],
    force: bool = False,
    state: Callable[[str, Row], object] | None = None,
    only: frozenset[str] | None = None,
) -> tuple[dict[str, str], bool, bool]:
    """The fields to write for `row`: every field of a new note (`current` is None), else only the fields
    whose value changed and that the player has not edited. `fetch("image" | "audio", row)` brings the row's
    media into the collection and gives the field's text, or None when a file is missing. `force` writes
    edited fields too; `state("audio", row)` tells one version of the row's sound files from the next.
    `only`: the note is of another note type, which shows these values and no others. A value it does not
    show is neither written nor recorded, so a field mapped to it later counts as empty, not as edited.
    → the fields to write, whether the image is missing, whether the audio is."""
    note = _Note(current, force)
    for field, value in text_fields(row, only is not None).items():
        if only is not None and field not in only:
            note.wrote.pop(field, None)
            continue
        if not note.edited(field):
            note.put(field, value)
    sounds = list(row.audio)
    no_image = note.media("Image", row.shot, row.shot, lambda: fetch("image", row))
    # a line voiced again keeps its file names, so the files' own state is asked for where it is known
    version = state("audio", row) if state else sounds
    no_audio = note.media("Audio", sounds, version, lambda: fetch("audio", row))
    record = json.dumps({"f": note.wrote, "src": note.sources}, sort_keys=True)
    if note.new:
        note.writes["Key"] = html.escape(row.key, quote=False)
    # the game is part of which note a word is, like the key: written once, then left as it stands
    if row.game and not note.now.get("Game", ""):
        note.writes["Game"] = game_label(row.game)
    if record != note.now.get("Sync", ""):
        note.writes["Sync"] = record
    return note.writes, no_image, no_audio
