"""Draws the add-on's settings window to a picture, with Anki's own Qt and no Anki window, and prints what its
controls hold as JSON.

    <Anki's python> anki-addon/tests/settings_window.py <out folder>

Besides the window as a player first sees it (settings-<lang>.png), it draws the deck and note type choices in
three states (settings-<state>-<lang>.png): the defaults, another note type with its fields mapped, and another
note type whose first field is mapped to nothing.
"""

from __future__ import annotations

import json
import os
import sys
from pathlib import Path

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
ADDON = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ADDON))

from aqt.qt import QApplication  # noqa: E402
from wfj_anki import sync, text, ui  # noqa: E402
from wfj_anki.settings import Settings  # noqa: E402


DECKS = ["Default", "Japanese::Mining", "Kaishi 1.5k"]
LAPIS = [
    "Expression",
    "ExpressionFurigana",
    "ExpressionReading",
    "ExpressionAudio",
    "SelectionText",
    "MainDefinition",
    "DefinitionPicture",
    "Sentence",
    "SentenceFurigana",
    "SentenceAudio",
    "Picture",
    "Glossary",
    "Hint",
    "IsWordAndSentenceCard",
    "IsClickCard",
    "IsSentenceCard",
    "PitchPosition",
    "PitchCategories",
    "Frequency",
    "FreqSort",
    "MiscInfo",
]
NOTE_TYPES = [("Basic", ["Front", "Back"]), ("Lapis", LAPIS)]
LAPIS_MAP = {
    "Expression": "Word",
    "ExpressionFurigana": "Word (furigana)",
    "ExpressionReading": "Reading",
    "MainDefinition": "Meaning",
    "Sentence": "Sentence (no readings)",
    "SentenceFurigana": "Sentence",
    "SentenceAudio": "Audio",
    "Picture": "Image",
    "MiscInfo": "Source",
}


def states(app: object, out: Path) -> dict[str, object]:
    seen: dict[str, object] = {}
    for ja in (False, True):
        lang = "ja" if ja else "en"
        for state in ("defaults", "mapped", "unmapped"):
            dialog = ui.SettingsDialog(
                None,
                Settings(folder="D:/Games/World of Warcraft"),
                lambda ja=ja: text.summary(sync.Result(added=3, updated=1, words=42, files=1, tables=1), ja),
                lambda folder, ja=ja: text.found([("forever", 102, True)], ja),
                lambda settings: None,
                lambda done: done(),
                ja,
                decks=DECKS,
                note_types=NOTE_TYPES,
            )
            if state != "defaults":
                dialog.deck.setCurrentIndex(dialog.deck.findData("Japanese::Mining"))
                dialog.note_type.setCurrentIndex(dialog.note_type.findData("Lapis"))
                for field, combo in dialog.field_combos.items():
                    combo.setCurrentIndex(max(combo.findData(LAPIS_MAP.get(field, "")), 0))
                if state == "unmapped":
                    dialog.field_combos["Expression"].setCurrentIndex(0)
            dialog.show()
            app.processEvents()
            name = f"settings-{state}-{lang}.png"
            dialog.grab().save(str(out / name))
            seen[name] = {
                "deck": dialog.deck.currentData(),
                "note_type": dialog.foreign(),
                "fields": dialog.mapping(),
                "save": dialog.save_button.isEnabled(),
                "reason": dialog.reason.text(),
            }
            dialog.close()
    return seen


def main() -> None:
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    app = QApplication.instance() or QApplication(sys.argv[:1])
    seen: dict[str, object] = {}
    for ja in (False, True):
        saved: list[Settings] = []
        result = sync.Result(added=3, updated=1, words=42, files=1, tables=1, missing_images=2)
        dialog = ui.SettingsDialog(
            None,
            Settings(folder="D:/Games/World of Warcraft", front="word"),
            lambda result=result, ja=ja: text.summary(result, ja),
            lambda folder, ja=ja: text.found(
                [("forever", 102, True), ("retail", 0, False)] if folder else [], ja
            ),
            saved.append,
            lambda done: done(),
            ja,
        )
        dialog.show()
        app.processEvents()
        name = f"settings-{'ja' if ja else 'en'}.png"
        dialog.grab().save(str(out / name))
        dialog._accept()
        seen[name] = {
            "saved": [vars(s) for s in saved],
            "found": dialog.found.text(),
            "status": dialog.status.text(),
            "title": dialog.windowTitle(),
        }
        dialog.folder.setText("")
        dialog._look()
        seen[name]["empty"] = dialog.found.text()
    seen["states"] = states(app, out)
    print(json.dumps(seen, ensure_ascii=False))


if __name__ == "__main__":
    main()
