"""Draws the add-on's settings window to a picture, with Anki's own Qt and no Anki window, and prints what its
controls hold as JSON.

    <Anki's python> anki-addon/tests/settings_window.py <out folder> [<an older add-on folder>]

With an older add-on folder (the one on main), its window is drawn too, into <out folder>/before.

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

sys.path.insert(0, str(Path(__file__).resolve().parent))
from lapis import LAPIS, LAPIS_MAP  # noqa: E402

MINING = 1700000000002
DECKS = [("Default", 1), ("Japanese::Mining", MINING), ("Kaishi 1.5k", 1700000000003)]
NOTE_TYPES = [("Basic", ["Front", "Back"]), ("Lapis", LAPIS)]


def fits(dialog: object) -> list[str]:
    """The controls that reach past the window, and the one-line labels cut off at their width."""
    from aqt.qt import QLabel, QWidget

    bad = []
    window = dialog.rect()
    for widget in dialog.findChildren(QWidget):
        if not widget.isVisibleTo(dialog) or widget.window() is not dialog:
            continue
        place = widget.mapTo(dialog, widget.rect().topLeft())
        if place.x() < 0 or place.y() < 0 or place.x() + widget.width() > window.width() + 1:
            bad.append(f"outside: {type(widget).__name__} {getattr(widget, 'text', lambda: '')()}")
        if (
            isinstance(widget, QLabel)
            and not widget.wordWrap()
            and widget.sizeHint().width() > widget.width() + 1
        ):
            bad.append(f"cut: {widget.text()}")
    return bad


def states(app: object, out: Path) -> dict[str, object]:
    seen: dict[str, object] = {}
    for ja in (False, True):
        lang = "ja" if ja else "en"
        for state in ("defaults", "mapped", "unmapped"):
            dialog = ui.SettingsDialog(
                None,
                Settings(folder="D:/Games/World of Warcraft"),
                lambda ja=ja: text.summary(sync.Result(added=3, updated=1, words=42, files=1, tables=1), ja),
                lambda _folder, ja=ja: text.found([("forever", 102, True)], ja),
                lambda _settings, _deck, _type: None,
                lambda done: done(),
                ja,
                profile=ui.Choices(DECKS, NOTE_TYPES),
            )
            if state != "defaults":
                dialog.deck.setCurrentIndex(dialog.deck.findData(MINING))
                dialog.note_type.setCurrentIndex(dialog.note_type.findData("Lapis"))
                prefilled = dialog.mapping()
                for field, combo in dialog.field_combos.items():
                    combo.setCurrentIndex(max(combo.findData(LAPIS_MAP.get(field, "")), 0))
                if state == "unmapped":
                    dialog.field_combos["Expression"].setCurrentIndex(0)
            dialog.show()
            app.processEvents()
            name = f"settings-{state}-{lang}.png"
            dialog.grab().save(str(out / name))
            seen[name] = {
                "first_deck": dialog.deck.itemText(0),
                "first_note_type": dialog.note_type.itemText(0),
                "rows": list(dialog.field_combos),
                "prefilled": prefilled if state != "defaults" else {},
                "fits": fits(dialog),
                "deck": dialog.deck.currentData(),
                "note_type": dialog.foreign(),
                "fields": dialog.mapping(),
                "save": dialog.save_button.isEnabled(),
                "reason": dialog.reason.text(),
            }
            saved: list[dict[str, object]] = []
            dialog._save = lambda settings, deck, note_type, saved=saved: saved.append(
                {**vars(settings), "deck_id": deck, "note_type_chosen": note_type}
            )
            if dialog.save_button.isEnabled():
                dialog._accept()
            seen[name]["saved"] = saved
            dialog.close()
        # a deck and a note type chosen in this profile that are gone
        dialog = ui.SettingsDialog(
            None,
            Settings(deck="Older name", note_type="Older type", fields={"Old type": {"A": "Word"}}),
            lambda: "",
            lambda _folder: "",
            lambda _settings, _deck, _type: None,
            lambda done: done(),
            ja,
            profile=ui.Choices(DECKS, NOTE_TYPES, (424242, "Old deck"), (434343, "Old type", False)),
        )
        dialog.show()
        app.processEvents()
        name = f"settings-gone-{lang}.png"
        dialog.grab().save(str(out / name))
        seen[f"gone-{lang}"] = {
            "text": dialog.gone.text(),
            "shown": dialog.gone.isVisible(),
            "kept": vars(dialog.chosen()),
            "deck": dialog.chosen_deck(),
            "note_type": dialog.foreign(),
            "fits": fits(dialog),
        }
        dialog.close()
        # the profile's chosen deck and note type, by id, shown as chosen, with the map this profile keeps
        dialog = ui.SettingsDialog(
            None,
            Settings(),
            lambda: "",
            lambda _folder: "",
            lambda _settings, _deck, _type: None,
            lambda done: done(),
            ja,
            profile=ui.Choices(
                DECKS,
                NOTE_TYPES,
                (MINING, "Japanese::Mining"),
                (1700000000010, "Lapis", True),
                {"Lapis": {"Sentence": "Sentence (no readings)"}},
            ),
        )
        seen[f"chosen-{lang}"] = {
            "deck": dialog.chosen_deck(),
            "shown": dialog.deck.currentText(),
            "note_type": dialog.foreign(),
            "map": dialog.mapping(),
        }
        dialog.close()
    return seen


def before(older: Path, out: Path) -> None:
    """The window as the older add-on draws it, run apart so its modules never meet this one's."""
    import subprocess

    script = older / "tests" / "settings_window.py"
    subprocess.run([sys.executable, str(script), str(out / "before")], check=True, capture_output=True)


def main() -> None:
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    app = QApplication.instance() or QApplication(sys.argv[:1])
    seen: dict[str, object] = {}
    for ja in (False, True):
        saved: list[dict[str, object]] = []
        result = sync.Result(added=3, updated=1, words=42, files=1, tables=1, missing_images=2)
        dialog = ui.SettingsDialog(
            None,
            Settings(folder="D:/Games/World of Warcraft", front="word"),
            lambda result=result, ja=ja: text.summary(result, ja),
            lambda folder, ja=ja: text.found(
                [("forever", 102, True), ("retail", 0, False)] if folder else [], ja
            ),
            lambda settings, deck, note_type, saved=saved: saved.append(
                {**vars(settings), "deck_id": deck, "note_type_chosen": note_type}
            ),
            lambda done: done(),
            ja,
        )
        dialog.show()
        app.processEvents()
        name = f"settings-{'ja' if ja else 'en'}.png"
        dialog.grab().save(str(out / name))
        dialog._accept()
        seen[name] = {
            "saved": saved,
            "found": dialog.found.text(),
            "status": dialog.status.text(),
            "title": dialog.windowTitle(),
        }
        dialog.folder.setText("")
        dialog._look()
        seen[name]["empty"] = dialog.found.text()
    seen["states"] = states(app, out)
    seen["lapis_map"] = LAPIS_MAP
    if len(sys.argv) > 2:
        before(Path(sys.argv[2]), out)
    print(json.dumps(seen, ensure_ascii=False))


if __name__ == "__main__":
    main()
