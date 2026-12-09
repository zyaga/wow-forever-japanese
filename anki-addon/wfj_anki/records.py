"""What the add-on last wrote to each note of a note type the player chose: the same record its own notes
keep in their Sync field, which another note type has no field for. Kept in a file of the add-on, not in the
collection: Anki sends a collection's settings on every sync and asks add-ons to keep them to a few kilobytes.

A machine without the file (another computer, a new install) has no record for those notes: their filled
fields then count as the player's own, so they are never overwritten, and only empty fields are filled."""

from __future__ import annotations

import json
from pathlib import Path


class Records:
    def __init__(self, path: Path | None):
        self.path = path
        self.dirty = False
        self.by_mark: dict[str, str] = {}
        try:
            loaded = json.loads(path.read_text(encoding="utf-8")) if path and path.is_file() else {}
        except (OSError, ValueError):
            loaded = {}
        if isinstance(loaded, dict):
            self.by_mark = {k: v for k, v in loaded.items() if isinstance(k, str) and isinstance(v, str)}

    def get(self, mark: str) -> str:
        return self.by_mark.get(mark, "")

    def put(self, mark: str, record: str) -> None:
        if self.by_mark.get(mark) != record:
            self.by_mark[mark] = record
            self.dirty = True

    def keep_only(self, marks: set[str]) -> None:
        """Forget the notes that are gone: a deleted note stays deleted."""
        gone = set(self.by_mark) - marks
        for mark in gone:
            del self.by_mark[mark]
        self.dirty = self.dirty or bool(gone)

    def save(self) -> None:
        if not self.dirty or self.path is None:
            return
        self.path.parent.mkdir(parents=True, exist_ok=True)
        part = self.path.with_suffix(".part")
        part.write_text(json.dumps(self.by_mark, sort_keys=True), encoding="utf-8")
        part.replace(self.path)
        self.dirty = False
