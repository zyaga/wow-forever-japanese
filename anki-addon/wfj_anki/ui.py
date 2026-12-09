"""The add-on inside Anki: when a sync runs, the menu lines, the browser's reset action and the settings
window.
The only module, with `__init__`, that touches Anki's windows."""

from __future__ import annotations

import platform
from collections.abc import Callable
from pathlib import Path
from typing import Any, NamedTuple

import anki.lang
import aqt
from anki.consts import MODEL_CLOZE
from aqt import gui_hooks, mw
from aqt.operations import QueryOp, on_op_finished
from aqt.qt import (
    QAction,
    QComboBox,
    QDialog,
    QDialogButtonBox,
    QFileDialog,
    QFormLayout,
    QHBoxLayout,
    QLabel,
    QLineEdit,
    QMenu,
    QPushButton,
    QScrollArea,
    Qt,
    QVBoxLayout,
    QWidget,
    qconnect,
)
from aqt.utils import showWarning, tooltip

from . import collection, discover, fieldmap, media, notetype, plan, sync, text
from .collection import AnkiNotes
from .settings import AUDIOS, FRONTS, Settings, from_config, to_config

MODULE = __name__.split(".")[0]
# what the add-on last wrote to notes of a note type the player chose, per profile; Anki keeps an add-on's
# user_files folder when it updates the add-on
RECORDS = Path(__file__).resolve().parent / "user_files" / "notes"
RETRIES = 3  # looks for media that was missing, while no saved file changes
PROFILE_WAIT_MS = 3000
NOTICE_MS = 9000  # long enough to read two lines
FIELD_ROWS_HEIGHT = 240  # a note type like Lapis has twenty fields: they scroll, the window stays on screen


def japanese() -> bool:
    return anki.lang.current_lang.startswith("ja")


def t(key: str, **values: object) -> str:
    return text.get(key, japanese(), **values)


# ── When a sync runs ────────────────────────────────────────────────────────


def _sync(
    col: Any, settings: Settings, files: list[discover.SavedFile], reset_ids: list[Any] | None, again: bool
) -> tuple[sync.Result, Any, bool, list[tuple[str, str]]]:
    """One sync, on Anki's background thread. → its result, Anki's record of what changed, whether the note
    type was made or changed, and why a chosen deck or note type was not used."""
    records = RECORDS / f"{plan.fingerprint(str(col.path))}.json"
    notes = AnkiNotes(col, settings, shrink=media.qt_shrink, records=records)
    prepared = notes.prepare()
    reset = notes.keys_of(reset_ids) if reset_ids is not None else None
    notes.reset = reset is not None
    try:
        result = sync.apply(notes, sync.read(files), reset=reset, again=again)
    except Exception:
        # what was written so far keeps its undo step and its records
        notes.finish()
        raise
    return result, notes.finish(), prepared, notes.fallback


class Syncer:
    """A sync runs when a profile opens, when Anki becomes the active application and when the player asks. It
    is
    passed over while nothing changed since the last one, and waits while a card is being studied: adding
    notes
    then would redraw the card under the player."""

    def __init__(self) -> None:
        self.running = False
        self.waiting = False
        self.seen: tuple[Any, ...] | None = None  # the saved files and the settings of the last sync
        self.last: sync.Result | None = None
        self.problem = ""
        self.told = ""  # the notice an unasked sync last showed: each is shown once while Anki is open
        self.retries = 0
        self.web_sync = False  # Anki's own sync with AnkiWeb is running
        self.found: tuple[str, list[discover.SavedFile]] | None = None  # the folder setting and what it gave
        self.fallback: list[tuple[str, str]] = []  # a chosen deck or note type the last sync could not use

    def profile_opened(self) -> None:
        """Another profile is another collection: nothing a sync learned about the last one holds for it."""
        self.seen, self.last, self.problem, self.fallback = None, None, "", []
        # Anki starts its own sync right after a profile opens: this one waits to see whether it does
        mw.progress.single_shot(PROFILE_WAIT_MS, self.request)

    def settings(self) -> Settings:
        return from_config(mw.addonManager.getConfig(MODULE))

    def files(self, settings: Settings, look: bool = False) -> list[discover.SavedFile]:
        """The saved files to read. Looking for the game walks every drive, which can wait on a sleeping one,
        and this runs each time Anki comes to the front: so the files found once are used while they are still
        there, and the search runs again only when the player asks or the folder setting changes."""
        kept = self.found
        usable = not look and kept is not None and kept[0] == settings.folder and bool(kept[1])
        if usable and all(f.path.is_file() for f in kept[1]):
            return kept[1]
        files = discover.find(settings.folder, platform.system(), Path.home())
        self.found = (settings.folder, files)
        return files

    def request(
        self, asked: bool = False, done: Callable[[], None] | None = None, again: bool = False
    ) -> None:
        """`done` is called whether or not a sync ran, so a window waiting on it never waits for good."""
        if not self._start(asked, done, again) and done:
            done()

    def _start(self, asked: bool, done: Callable[[], None] | None, again: bool) -> bool:
        # never beside Anki's own sync with AnkiWeb: it may be replacing the collection
        if mw.col is None or self.running or self.web_sync:
            return False
        if mw.state == "review" and not asked:
            self.waiting = True
            return False
        self.waiting = False
        settings = self.settings()
        files = self.files(settings, look=asked)
        seen = (discover.signature(files), settings, mw.pm.name)
        if seen != self.seen:
            self.retries = 0
        elif not asked and self.last and self.last.pending:
            # a file that is gone for good is looked for a few times, not every time Anki comes to the front
            if self.retries >= RETRIES:
                return False
            self.retries += 1
        if not sync.due(seen, self.seen, self.last, asked):
            return False
        self._run(settings, files, seen, None, asked, done, again)
        return True

    def reset(self, note_ids: list[Any]) -> None:
        if mw.col is None or self.running or self.web_sync:
            return
        settings = self.settings()
        self._run(settings, self.files(settings), None, note_ids, True, None, False)

    def web_sync_started(self) -> None:
        self.web_sync = True

    def web_sync_finished(self) -> None:
        """Anki's sync may have brought another device's collection: look again."""
        self.web_sync = False
        self.seen = None
        self.request()

    def _run(
        self,
        settings: Settings,
        files: list[discover.SavedFile],
        seen: tuple[Any, ...] | None,
        reset_ids: list[Any] | None,
        asked: bool,
        done: Callable[[], None] | None,
        again: bool,
    ) -> None:
        self.running = True

        def work(col: Any) -> tuple[sync.Result, Any, bool, list[tuple[str, str]]]:
            return _sync(col, settings, files, reset_ids, again)

        def finished(outcome: tuple[sync.Result, Any, bool, list[tuple[str, str]]]) -> None:
            result, changes, prepared, fallback = outcome
            self.fallback = fallback
            self.running = False
            self.problem = ""
            if reset_ids is None:
                self.last, self.seen = result, seen
            if changes is not None:
                on_op_finished(mw, changes, self)
            elif prepared:
                mw.reset()
            if reset_ids is not None:
                tooltip(t("tip_reset", updated=result.updated))
            elif result.added or result.updated:
                tooltip(t("tip_added", added=result.added, updated=result.updated))
            elif asked and done is None:
                tooltip(text.summary(result, japanese()))
            elif not asked:
                note = text.notice(result, japanese())
                if note and note != self.told:
                    self.told = note
                    tooltip(note, period=NOTICE_MS)
            if done:
                done()

        def failed(error: Exception) -> None:
            self.running = False
            self.problem = t("failed", error=str(error))
            if asked:
                showWarning(self.problem)
            if done:
                done()

        QueryOp(parent=mw, op=work, success=finished).failure(failed).run_in_background()

    def summary(self) -> str:
        if self.problem:
            return self.problem
        return "\n".join([text.summary(self.last, japanese())] + text.fallbacks(self.fallback, japanese()))


syncer = Syncer()


# ── The settings window ─────────────────────────────────────────────────────


class Choices(NamedTuple):
    """The open profile's decks a new card can go into, each with its id, and its note types a new word can be
    made of, each with its fields in order. The add-on's own are left out (the window offers them first), and
    so are filtered decks and cloze note types (a cloze card needs markup the game does not write). `deck` is
    the profile's deck choice: its id (0: the add-on's own) and the name it last had. `note_type` is its
    note type choice the same way, and whether that note type is still there. `maps` holds the field map this
    profile keeps for each of its note types, by the note type's name now."""

    decks: list[tuple[str, int]]
    note_types: list[tuple[str, list[str]]]
    deck: tuple[int, str] = (0, "")
    note_type: tuple[int, str, bool] = (0, "", True)
    maps: dict[str, dict[str, str]] | None = None


class SettingsDialog(QDialog):
    def __init__(
        self,
        parent: QWidget | None,
        settings: Settings,
        summary: Callable[[], str],
        look: Callable[[str], str],
        save: Callable[[Settings, int, str], None],
        sync_now: Callable[[Callable[[], None]], None],
        ja: bool,
        profile: Choices | None = None,
    ):
        """`save` gets the settings, the deck id chosen here and the name of the note type chosen here."""
        super().__init__(parent)
        profile = profile or Choices([], [])
        self._legacy_deck, self._legacy_note_type = settings.deck, settings.note_type
        self._fields_of = dict(profile.note_types)
        # this profile's map of a note type wins: the shared settings still hold it under a name it had before
        self._maps: dict[str, dict[str, str]] = {
            name: dict(m) for name, m in {**settings.fields, **(profile.maps or {})}.items()
        }
        self._shown = ""  # the note type whose fields are on screen
        self._syncing = False
        self._summary, self._found, self._save, self._sync_now, self._ja = summary, look, save, sync_now, ja
        say = lambda key, **values: text.get(key, ja, **values)  # noqa: E731
        self._say = say
        self.setWindowTitle(say("title"))
        self.setMinimumWidth(560)
        box = QVBoxLayout(self)
        box.setSpacing(10)

        intro = QLabel(say("intro"))
        intro.setWordWrap(True)
        box.addWidget(intro)

        box.addWidget(self._heading(say("folder")))
        row = QHBoxLayout()
        self.folder = QLineEdit(settings.folder)
        self.folder.setPlaceholderText(say("folder_hint"))
        browse = QPushButton(say("browse"))
        qconnect(browse.clicked, self._browse)
        qconnect(self.folder.editingFinished, self._look)
        row.addWidget(self.folder)
        row.addWidget(browse)
        box.addLayout(row)
        self.found = QLabel("")
        self.found.setWordWrap(True)
        box.addWidget(self.found)

        self._targets(box, profile)

        box.addWidget(self._heading(say("front")))
        self.front = self._choices(box, FRONTS, ("front_sentence", "front_word"), settings.front)
        box.addWidget(self._heading(say("audio")))
        self.audio = self._choices(box, AUDIOS, ("audio_back", "audio_front"), settings.audio)
        self.choices_hint = QLabel(say("choices_hint"))
        self.choices_hint.setWordWrap(True)
        self.choices_hint.setEnabled(False)
        box.addWidget(self.choices_hint)

        self.status = QLabel("")
        self.status.setWordWrap(True)
        self.status.setTextInteractionFlags(Qt.TextInteractionFlag.TextSelectableByMouse)
        box.addWidget(self._heading(say("last")))
        box.addWidget(self.status)

        buttons = QDialogButtonBox()
        self.sync_button = buttons.addButton(say("sync"), QDialogButtonBox.ButtonRole.ActionRole)
        self.save_button = buttons.addButton(say("save"), QDialogButtonBox.ButtonRole.AcceptRole)
        close = buttons.addButton(say("close"), QDialogButtonBox.ButtonRole.RejectRole)
        qconnect(self.sync_button.clicked, self._sync)
        qconnect(self.save_button.clicked, self._accept)
        qconnect(close.clicked, self.reject)
        box.addWidget(buttons)
        qconnect(self.note_type.currentIndexChanged, self._note_type_changed)
        self._look()
        self._note_type_changed()
        self.refresh()

    def _targets(self, box: QVBoxLayout, profile: Choices) -> None:
        """The deck and note type new words go to, and the chosen note type's field map."""
        say = self._say
        box.addWidget(self._heading(say("deck")))
        self.deck = self._names(box, profile.decks)
        deck = profile.deck
        self.deck.setCurrentIndex(max(self.deck.findData(deck[0]), 0))
        deck_hint = QLabel(say("deck_hint"))
        deck_hint.setWordWrap(True)
        deck_hint.setEnabled(False)
        box.addWidget(deck_hint)

        box.addWidget(self._heading(say("note_type")))
        self.note_type = self._names(box, [(name, name) for name, _ in profile.note_types])
        type_id, type_name, there = profile.note_type
        if type_id and there:
            self.note_type.setCurrentIndex(max(self.note_type.findData(type_name), 0))
        # a deck or note type chosen in this profile that is gone: say so, and show the add-on's own, which
        # Save keeps
        self._gone_deck = deck[1] if deck[0] and self.deck.findData(deck[0]) < 0 else ""
        self._gone_note_type = type_name if type_id and not there else ""
        gone = []
        if self._gone_deck:
            gone.append(say("gone_deck", name=self._gone_deck))
        if self._gone_note_type:
            gone.append(say("gone_note_type", name=self._gone_note_type))
        self.gone = QLabel("\n".join(gone))
        self.gone.setWordWrap(True)
        self.gone.setVisible(bool(self.gone.text()))
        box.addWidget(self.gone)
        self.field_block = QWidget(self)
        block = QVBoxLayout(self.field_block)
        block.setContentsMargins(0, 0, 0, 0)
        self.fields_intro = QLabel("")
        self.fields_intro.setWordWrap(True)
        block.addWidget(self.fields_intro)
        self.field_rows = QWidget()
        self.field_form = QFormLayout(self.field_rows)
        self.field_form.setFieldGrowthPolicy(QFormLayout.FieldGrowthPolicy.FieldsStayAtSizeHint)
        self.field_scroll = QScrollArea(self.field_block)
        self.field_scroll.setWidget(self.field_rows)
        self.field_scroll.setWidgetResizable(True)
        block.addWidget(self.field_scroll)
        self.reason = QLabel("")
        self.reason.setWordWrap(True)
        block.addWidget(self.reason)
        box.addWidget(self.field_block)
        self.field_combos: dict[str, QComboBox] = {}

    def _heading(self, words: str) -> QLabel:
        label = QLabel(f"<b>{words}</b>")
        label.setContentsMargins(0, 8, 0, 0)
        return label

    def _choices(
        self, box: QVBoxLayout, values: tuple[str, ...], keys: tuple[str, ...], chosen: str
    ) -> QComboBox:
        # a dropdown, not radio buttons: Anki on macOS draws a radio button's mark cut off at its edge
        combo = QComboBox(self)
        for key in keys:
            combo.addItem(self._say(key))
        combo.setCurrentIndex(values.index(chosen) if chosen in values else 0)
        box.addWidget(combo, 0, Qt.AlignmentFlag.AlignLeft)
        return combo

    def _names(self, box: QVBoxLayout, names: list[tuple[str, Any]]) -> QComboBox:
        """A dropdown with the add-on's own first (no data), then the profile's names, each with its data."""
        combo = QComboBox(self)
        combo.addItem(self._say("own"), "")
        for name, data in names:
            combo.addItem(name, data)
        box.addWidget(combo, 0, Qt.AlignmentFlag.AlignLeft)
        return combo

    def foreign(self) -> str:
        """The chosen note type's name; empty for the add-on's own."""
        return str(self.note_type.currentData() or "")

    def _note_type_changed(self) -> None:
        self._keep_map()
        name = self.foreign()
        while self.field_form.rowCount():
            self.field_form.removeRow(0)
        self.field_combos = {}
        self.field_block.setVisible(bool(name))
        if name:
            fields = self._fields_of.get(name, [])
            mapping = self._maps.get(name) or fieldmap.prefill(fields)
            self.fields_intro.setText(self._say("fields_intro", name=name))
            for field in fields:
                combo = QComboBox()
                combo.addItem(self._say("field_none"), "")
                for value in fieldmap.VALUES:
                    combo.addItem(value, value)
                combo.setCurrentIndex(max(combo.findData(mapping.get(field, "")), 0))
                qconnect(combo.currentIndexChanged, self._map_changed)
                self.field_form.addRow(field, combo)
                self.field_combos[field] = combo
            frame = 2 * self.field_scroll.frameWidth()
            rows = self.field_rows.sizeHint().height() + frame
            self.field_scroll.setFixedHeight(min(rows, FIELD_ROWS_HEIGHT))
            self.choices_hint.setText(self._say("choices_own", name=name))
        else:
            self.choices_hint.setText(self._say("choices_hint"))
        self._map_changed()
        self._fit()

    def showEvent(self, event: Any) -> None:
        super().showEvent(event)
        self._fit()

    def _fit(self) -> None:
        """Tall enough for what the window holds at its width: the field rows and the reason come and go, and
        wrapped lines are taller the narrower they are."""
        box = self.layout()
        box.activate()
        # before it is first shown the window holds Qt's default size, not one the player chose
        width = max(self.width(), self.minimumWidth()) if self.isVisible() else self.minimumWidth()
        height = box.totalHeightForWidth(width) if box.hasHeightForWidth() else box.totalSizeHint().height()
        self.setMinimumHeight(height)
        self.resize(width, height)

    def mapping(self) -> dict[str, str]:
        """The chosen note type's fields that the game fills, and with what."""
        return {field: str(c.currentData()) for field, c in self.field_combos.items() if c.currentData()}

    def _keep_map(self) -> None:
        # the map of a note type left for another comes back when the player picks it again
        if self._shown:
            self._maps[self._shown] = self.mapping()
        self._shown = self.foreign()

    def _map_changed(self) -> None:
        name = self.foreign()
        fields = self._fields_of.get(name, [])
        usable = not name or fieldmap.usable(fields, self.mapping())
        first = fields[0] if fields else name
        self.reason.setText("" if usable else self._say("first_unmapped", field=first))
        if self.reason.isVisibleTo(self) == usable:
            self.reason.setVisible(not usable)
            self._fit()
        self.save_button.setEnabled(usable)
        self.sync_button.setEnabled(usable and not self._syncing)

    def chosen(self) -> Settings:
        self._keep_map()
        return Settings(
            folder=self.folder.text().strip(),
            front=FRONTS[max(self.front.currentIndex(), 0)],
            audio=AUDIOS[max(self.audio.currentIndex(), 0)],
            # the names an earlier version kept, passed on for the profiles that have not taken them over yet
            deck=self._legacy_deck,
            note_type=self._legacy_note_type,
            fields={name: m for name, m in self._maps.items() if m},
        )

    def chosen_deck(self) -> int:
        """The deck id chosen here; 0 for the add-on's own."""
        data = self.deck.currentData()
        return data if isinstance(data, int) else 0

    def _browse(self) -> None:
        start = self.folder.text().strip() or str(Path.home())
        picked = QFileDialog.getExistingDirectory(self, self._say("choose"), start)
        if picked:
            self.folder.setText(picked)
            self._look()

    def _look(self) -> None:
        self.found.setText(self._found(self.folder.text().strip()))
        self._fit()

    def refresh(self) -> None:
        self._syncing = False
        self.status.setText(self._summary())
        self._map_changed()
        self._fit()

    def _sync(self) -> None:
        self._save(self.chosen(), self.chosen_deck(), self.foreign())
        self._syncing = True
        self.sync_button.setEnabled(False)
        self._sync_now(self.refresh)

    def _accept(self) -> None:
        self._save(self.chosen(), self.chosen_deck(), self.foreign())
        self.accept()


def choices(col: Any, settings: Settings) -> Choices:
    """The profile's lists and choices for the settings window (see `Choices`). The deck and note type names
    an earlier version kept in `settings` are taken over when this profile has no choice yet."""
    if col is None:
        return Choices([], [])
    own = {notetype.NAME, notetype.NAME + " (add-on)"}
    # the add-on's own deck and note type by the ids it keeps, whatever the player renamed them to
    own_deck, own_type = collection.own_ids(col)
    decks = [
        (d.name, int(d.id))
        for d in col.decks.all_names_and_ids(include_filtered=False)
        if d.id != own_deck and (own_deck or d.name != notetype.DECK)
    ]
    note_types = []
    for entry in col.models.all_names_and_ids():
        model = col.models.get(entry.id)
        if model is None or model.get("type") == MODEL_CLOZE:
            continue
        if model["id"] == own_type or (not own_type and model["name"] in own):
            continue
        note_types.append((model["name"], [f["name"] for f in model["flds"]]))
    type_id, type_name = collection.chosen_note_type(col, settings.note_type)
    chosen = col.models.get(type_id) if type_id else None
    if chosen is not None:
        type_name = chosen["name"]
    names = {int(e.id): e.name for e in col.models.all_names_and_ids()}
    maps = {names[i]: m for i, m in collection.field_maps(col, settings.fields).items() if i in names}
    return Choices(
        decks,
        note_types,
        collection.chosen_deck(col, settings.deck),
        (type_id, type_name, chosen is not None),
        maps,
    )


def open_settings() -> None:
    def save(settings: Settings, deck_id: int, note_type: str) -> None:
        mw.addonManager.writeConfig(MODULE, to_config(settings))
        # the deck and note type are kept in the open profile's collection: an id means nothing in another one
        if mw.col is not None:
            collection.choose_deck(mw.col, deck_id)
            model = mw.col.models.by_name(note_type) if note_type else None
            collection.choose_note_type(mw.col, model["id"] if model else 0)
            collection.field_maps(mw.col, settings.fields)

    def look(folder: str) -> str:
        files = discover.find(folder, platform.system(), Path.home())
        return text.found(sync.games(sync.read(files)), japanese())

    def sync_now(done: Callable[[], None]) -> None:
        syncer.request(asked=True, done=done)

    settings = syncer.settings()
    dialog = SettingsDialog(
        mw,
        settings,
        syncer.summary,
        look,
        save,
        sync_now,
        japanese(),
        profile=choices(mw.col, settings),
    )
    if dialog.exec():
        # a saved card choice reaches the cards with the next sync
        syncer.request(asked=True, done=lambda: None)


# ── Wiring ──────────────────────────────────────────────────────────────────


def _browser_menu(browser: aqt.browser.Browser, menu: QMenu) -> None:
    action = menu.addAction(t("reset"))
    qconnect(action.triggered, lambda: syncer.reset(list(browser.selected_notes())))


def _state_changed(new_state: str, _old_state: str) -> None:
    if syncer.waiting and new_state != "review":
        syncer.request()


def _application_state(state: Qt.ApplicationState) -> None:
    if state == Qt.ApplicationState.ApplicationActive:
        syncer.request()


def start() -> None:
    menu = QMenu(t("menu"), mw)
    sync_action = QAction(t("sync"), mw)
    qconnect(sync_action.triggered, lambda: syncer.request(asked=True))
    settings_action = QAction(t("settings"), mw)
    qconnect(settings_action.triggered, open_settings)
    again_action = QAction(t("again"), mw)
    qconnect(again_action.triggered, lambda: syncer.request(asked=True, again=True))
    menu.addAction(sync_action)
    menu.addAction(again_action)
    menu.addAction(settings_action)
    mw.form.menuTools.addMenu(menu)
    mw.addonManager.setConfigAction(MODULE, open_settings)

    gui_hooks.profile_did_open.append(syncer.profile_opened)
    gui_hooks.state_did_change.append(_state_changed)
    gui_hooks.sync_will_start.append(syncer.web_sync_started)
    gui_hooks.sync_did_finish.append(syncer.web_sync_finished)
    gui_hooks.browser_will_show_context_menu.append(_browser_menu)
    qconnect(mw.app.applicationStateChanged, _application_state)
