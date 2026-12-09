"""The add-on's settings, as Anki keeps them (a JSON object per add-on). A value that is not one of the
choices
counts as not set, so a hand-edited config can never stop a sync."""

from __future__ import annotations

from dataclasses import dataclass, field
from typing import Any

from . import fieldmap

FRONTS = ("sentence", "word")  # what the front of a card shows
AUDIOS = ("back", "front")  # the side the sentence's recording first plays on


@dataclass(frozen=True)
class Settings:
    folder: str = ""  # the World of Warcraft folder; empty: look in the usual places
    front: str = FRONTS[0]
    audio: str = AUDIOS[0]
    # the deck name an earlier version kept; each profile takes it over once, then keeps its choice by id
    deck: str = ""
    note_type: str = ""  # the note type new words are made of, by name; empty: the add-on's own
    # for each note type the player has chosen: its field → the game's value it holds. Every map is kept, so
    # notes made before the player chose another note type keep getting the game's changes
    fields: dict[str, dict[str, str]] = field(default_factory=dict, hash=False)


def from_config(conf: Any) -> Settings:
    conf = conf if isinstance(conf, dict) else {}
    folder, front, audio = conf.get("folder"), conf.get("front"), conf.get("audio")
    return Settings(
        folder=folder.strip() if isinstance(folder, str) else "",
        front=front if front in FRONTS else FRONTS[0],
        audio=audio if audio in AUDIOS else AUDIOS[0],
        deck=_name(conf.get("deck")),
        note_type=_name(conf.get("note_type")),
        fields=_maps(conf.get("fields")),
    )


def _name(value: Any) -> str:
    return value.strip() if isinstance(value, str) else ""


def _maps(value: Any) -> dict[str, dict[str, str]]:
    maps: dict[str, dict[str, str]] = {}
    for name, mapping in value.items() if isinstance(value, dict) else ():
        if not isinstance(name, str) or not name or not isinstance(mapping, dict):
            continue
        kept = {f: v for f, v in mapping.items() if isinstance(f, str) and f and v in fieldmap.VALUES}
        if kept:
            maps[name] = kept
    return maps


def to_config(settings: Settings) -> dict[str, Any]:
    return {
        "folder": settings.folder,
        "front": settings.front,
        "audio": settings.audio,
        "deck": settings.deck,
        "note_type": settings.note_type,
        "fields": {name: dict(mapping) for name, mapping in settings.fields.items()},
    }
