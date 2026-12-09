"""Runs the add-on against a real Anki collection in a throwaway folder and prints what it saw, as JSON.

Run with the Python that Anki itself runs on, so `anki` (and Qt) are the real ones:

    <Anki's python> anki-addon/tests/real_collection.py <empty folder>

The test suite starts it (tests/python/test_anki_real.py) and checks the answers. Nothing here touches a
profile.
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

ADDON = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ADDON))

from anki.collection import Collection  # noqa: E402
from wfj_anki import collection, discover, fieldmap, media, notetype, sync  # noqa: E402
from wfj_anki.collection import AnkiNotes  # noqa: E402
from wfj_anki.settings import Settings  # noqa: E402

sys.path.insert(0, str(Path(__file__).resolve().parent))
from lapis import LAPIS, LAPIS_MAP  # noqa: E402

KEY = "quest.description:456:生き物"
NAMED = ("Forever", KEY)  # the note of that word saved in Forever
SHOT = "WoWScrnShot_112526_101500.jpg"
AUDIO = ["WoWForeverJapanese_VoiceA/Sound/a-1.mp3", "WoWForeverJapanese_VoiceA/Sound/a-2.mp3"]


def row(**over):
    base = {
        "key": KEY,
        "lang": "",
        "word": "生き物",
        "reading": "いきもの",
        "lemma": "生き物",
        "lemmaReading": "いきもの",
        "meaning": "living thing",
        "sentence": "少しの<b>生き物</b>たちを狩れ。",
        "wordFurigana": "生[い]き 物[もの]",
        "sentenceFurigana": "少しの<b>生[い]き 物[もの]</b>たちを狩れ。",
        "jaSentence": "",
        "source": "quest",
        "questId": 456,
        "questTitle": "生き物を減らせ",
        "saved": 1790000000,
        "shot": SHOT,
        "audio": AUDIO,
    }
    base.update(over)
    return base


def table(*rows, written=1790000000):
    return {"schema": 1, "written": written, "voice": True, "rows": list(rows)}


def game(folder: Path) -> discover.SavedFile:
    """A game folder with one big screenshot and two sound files."""
    from aqt.qt import QColor, QImage

    client = folder / "World of Warcraft" / "_forever_"
    (client / "Screenshots").mkdir(parents=True)
    image = QImage(3840, 2160, QImage.Format.Format_RGB32)
    image.fill(QColor(40, 30, 80))
    image.save(str(client / "Screenshots" / SHOT), "JPG", 95)
    sounds = client / "Interface" / "AddOns" / "WoWForeverJapanese_VoiceA" / "Sound"
    sounds.mkdir(parents=True)
    (sounds / "a-1.mp3").write_bytes(b"ID3 one")
    (sounds / "a-2.mp3").write_bytes(b"ID3 two")
    saved = client / "WTF" / "Account" / "ONE" / "SavedVariables"
    saved.mkdir(parents=True)
    (saved / discover.SAVED_NAME).write_text("WFJ_Anki = {}\n", encoding="utf-8")
    return discover.saved_files(folder / "World of Warcraft")[0]


def card_state(col, note_id):
    return col.db.all(
        "select type, queue, due, ivl, factor, reps, lapses, left, odue, did from cards "
        "where nid = ? order by ord",
        note_id,
    )


MINING = "Japanese::Mining"


def lapis(col):
    """A note type with Lapis's fields, and a card that shows the first."""
    model = col.models.new("Lapis")
    for name in LAPIS:
        col.models.add_field(model, col.models.new_field(name))
    template = col.models.new_template("Mining Card")
    template["qfmt"], template["afmt"] = "{{Expression}}", "{{FrontSide}}<hr>{{MainDefinition}}"
    col.models.add_template(model, template)
    col.models.add_dict(model)
    return col.models.by_name("Lapis")


def chosen_types(folder: Path, saved: discover.SavedFile, out: dict[str, object]) -> None:
    """The deck and note type the player chooses, on a collection of its own."""
    records = folder / "records.json"
    col = Collection(str(folder / "theirs.anki2"))
    try:
        model = lapis(col)
        shape = (model["flds"], model["tmpls"], model["css"])
        col.decks.id(MINING)
        hand = col.new_note(model)
        hand["Expression"], hand["MainDefinition"] = "生き物", "made by hand"
        col.add_note(hand, col.decks.id("Default"))
        hand_before = (
            list(hand.fields),
            list(hand.tags),
            col.db.scalar("select mod from notes where id = ?", hand.id),
        )

        def deck_of(note_id):
            return col.decks.name(col.db.scalar("select did from cards where nid = ?", note_id))

        def run(settings, *rows, **kw):
            notes = AnkiNotes(col, settings, shrink=media.qt_shrink, records=records)
            notes.prepare()
            result = sync.apply(notes, [(saved, table(*rows))], **kw)
            notes.finish()
            return notes, result

        a, b, c, d = KEY, KEY + "a", "quest.description:456:数", "quest.description:456:狩る"
        rows = {
            a: row(),
            b: row(key=b, saved=1790000010),
            c: row(key=c, word="数", reading="かず", meaning="number", saved=1790000020),
            d: row(key=d, word="狩る", reading="かる", saved=1790000030),
        }

        # a deck chosen in an earlier version, by name: carried over, and kept once carried over
        notes, _ = run(Settings(deck=MINING), rows[a])
        out["deck_chosen"] = deck_of(notes.notes()[NAMED][0])
        notes, _ = run(Settings(deck="Gone"), rows[a], rows[b])
        out["deck_carried"] = deck_of(notes.notes()[("Forever", b)][0])
        out["deck_kept"] = deck_of(notes.notes()[NAMED][0])
        out["fallback_deck"] = notes.fallback

        # their note type, chosen in the settings window of this profile
        chosen = Settings(deck=MINING, note_type="Lapis", fields={"Lapis": LAPIS_MAP})
        collection.choose_note_type(col, model["id"])
        notes, result = run(chosen, rows[a], rows[b], rows[c])
        out["theirs_first"] = vars(result)
        ids = col.find_notes(f"note:Lapis tag:{fieldmap.OWNER_TAG}*")
        out["theirs_count"] = len(ids)
        mine = col.get_note(ids[0]) if ids else None
        out["lapis_fields"] = dict(mine.items()) if mine else {}
        out["theirs_tags"] = sorted(mine.tags) if mine else []
        out["theirs_deck"] = deck_of(mine.id) if mine else ""
        out["theirs_owner_tag"] = fieldmap.owner_tag(("Forever", c))
        after = col.models.by_name("Lapis")
        out["theirs_shape_kept"] = (after["flds"], after["tmpls"], after["css"]) == shape
        out["records_kept"] = (
            records.is_file() and fieldmap.owned(out["theirs_owner_tag"]) in records.read_text()
        )

        # the player's own Lapis note, holding the same word
        out["hand_untouched"] = (
            list(col.get_note(hand.id).fields),
            list(col.get_note(hand.id).tags),
            col.db.scalar("select mod from notes where id = ?", hand.id),
        ) == hand_before
        out["hand_not_counted"] = hand.id not in [i for i, _ in notes.notes().values()]
        out["hand_not_reset"] = notes.keys_of([hand.id]) == set()

        # study it, then the game changes, a field is edited, a reset, and a change no field shows
        if mine:
            col.decks.select(col.decks.id(MINING))
            card = col.sched.getCard()
            while card is not None and card.nid != mine.id:
                col.sched.answerCard(card, 3)
                card = col.sched.getCard()
            if card is not None:
                col.sched.answerCard(card, 3)
            state = card_state(col, mine.id)
            reviews = col.db.all("select * from revlog order by id")
            rows[c] = row(key=c, word="数", reading="かず", meaning="a number", saved=1790000020)
            _, result = run(chosen, rows[a], rows[b], rows[c])
            changed = col.get_note(mine.id)
            out["theirs_update"] = vars(result)
            out["theirs_changed"] = sorted(f for f, v in changed.items() if v != out["lapis_fields"][f])
            changed["ExpressionReading"] = "my reading"
            col.update_note(changed)
            rows[c] = row(key=c, word="数", reading="スウ", meaning="a number", saved=1790000020)
            run(chosen, rows[a], rows[b], rows[c])
            out["theirs_edit_kept"] = col.get_note(mine.id)["ExpressionReading"]
            notes = AnkiNotes(col, chosen, shrink=media.qt_shrink, records=records)
            notes.prepare()
            reset = notes.keys_of([mine.id])
            notes.reset = True
            sync.apply(notes, [(saved, table(rows[a], rows[b], rows[c]))], reset=reset)
            notes.finish()
            out["theirs_reset"] = col.get_note(mine.id)["ExpressionReading"]
            mod = col.db.scalar("select mod from notes where id = ?", mine.id)
            rows[c] = row(
                key=c, word="数", reading="スウ", meaning="a number", questTitle="別の題", saved=1790000020
            )
            _, result = run(chosen, rows[a], rows[b], rows[c])
            out["unshown_counted"] = result.updated
            out["unshown_untouched"] = col.db.scalar("select mod from notes where id = ?", mine.id) == mod
            out["theirs_schedule_kept"] = card_state(col, mine.id) == state
            out["theirs_reviews_kept"] = col.db.all("select * from revlog order by id") == reviews

            # back to the add-on's own: nothing moves, the Lapis note still takes the game's changes
            rows[c] = row(
                key=c, word="数", reading="スウ", meaning="many", questTitle="別の題", saved=1790000020
            )
            # the settings keep the map of every note type that has notes
            collection.choose_deck(col, 0)
            collection.choose_note_type(col, 0)
            notes, result = run(Settings(fields={"Lapis": LAPIS_MAP}), rows[a], rows[b], rows[c], rows[d])
            out["switched_back"] = vars(result)
            out["switched_kept"] = (
                col.get_note(mine.id).mid == after["id"],
                deck_of(mine.id),
                col.get_note(mine.id)["MainDefinition"],
            )
            out["switched_new"] = (
                col.get_note(notes.notes()[("Forever", d)][0]).note_type()["name"],
                deck_of(notes.notes()[("Forever", d)][0]),
            )
            out["notes_total"] = col.db.scalar("select count() from notes")

            collection.choose_deck(col, col.decks.id_for_name(MINING))
            collection.choose_note_type(col, model["id"])
            # a device without the add-on's record of what it wrote: a filled field is never overwritten
            records.rename(folder / "records-elsewhere.json")
            rows[c] = row(
                key=c, word="数", reading="スウ", meaning="lots", questTitle="別の題", saved=1790000020
            )
            run(chosen, rows[a], rows[b], rows[c], rows[d])
            out["no_record_kept"] = col.get_note(mine.id)["MainDefinition"]
            (folder / "records-elsewhere.json").rename(records)

            # a value in two fields: the second keeps a hand edit; a value mapped later fills its empty field
            more = Settings(
                deck=MINING,
                note_type="Lapis",
                fields={"Lapis": {**LAPIS_MAP, "Glossary": "Meaning", "Hint": "Quest"}},
            )
            rows[c] = row(
                key=c, word="数", reading="スウ", meaning="much", questTitle="別の題", saved=1790000020
            )
            run(more, rows[a], rows[b], rows[c], rows[d])
            filled = col.get_note(mine.id)
            out["second_field_filled"] = (filled["Glossary"], filled["Hint"])
            filled["Glossary"] = "my gloss"
            col.update_note(filled)
            rows[c] = row(
                key=c, word="数", reading="スウ", meaning="more", questTitle="別の題", saved=1790000020
            )
            run(more, rows[a], rows[b], rows[c], rows[d])
            kept = col.get_note(mine.id)
            out["second_field_kept"] = (kept["MainDefinition"], kept["Glossary"])

            # a copy of the add-on's note keeps its tags: the older note stays the add-on's
            copy = col.new_note(col.models.by_name("Lapis"))
            for name, value in kept.items():
                copy[name] = value
            for tag in kept.tags:
                copy.add_tag(tag)
            col.add_note(copy, col.decks.id(MINING))
            rows[c] = row(
                key=c, word="数", reading="スウ", meaning="most", questTitle="別の題", saved=1790000020
            )
            run(more, rows[a], rows[b], rows[c], rows[d])
            out["copy_left_alone"] = (
                col.get_note(mine.id)["MainDefinition"],
                col.get_note(copy.id)["MainDefinition"],
            )
            col.remove_notes([copy.id])

            # a word whose first-field value is empty goes on the add-on's own note type, never a blank card
            e = "quest.description:456:空"
            rows[e] = row(key=e, word="", lemma="", saved=1790000040)
            first_dict = Settings(
                deck=MINING,
                note_type="Lapis",
                fields={"Lapis": {**LAPIS_MAP, "Expression": "Dictionary form"}},
            )
            notes, _ = run(first_dict, rows[a], rows[b], rows[c], rows[d], rows[e])
            made = notes.notes().get(("Forever", e))
            out["empty_first_field"] = (
                col.get_note(made[0]).note_type()["name"] if made else "",
                notes.fallback,
            )
            if made:
                col.remove_notes([made[0]])
            del rows[e]

            # a records file that cannot be written: the sync still ends, and says so
            records.rename(folder / "records-kept.json")
            records.mkdir()
            notes, result = run(chosen, rows[a], rows[b], rows[c], rows[d])
            out["records_unsaved"] = notes.fallback
            records.rmdir()
            (folder / "records-kept.json").rename(records)

            # deleted stays deleted, until the player asks
            col.remove_notes([mine.id])
            notes, result = run(chosen, rows[a], rows[b], rows[c], rows[d])
            out["theirs_deleted"] = vars(result)
            out["records_pruned"] = fieldmap.owned(out["theirs_owner_tag"]) not in records.read_text()
            _, result = run(chosen, rows[a], rows[b], rows[c], rows[d], again=True)
            out["theirs_back"] = (result.added, len(col.find_notes(f"note:Lapis tag:{fieldmap.OWNER_TAG}*")))

        # a chosen note type that cannot be used
        gone = col.models.copy(col.models.by_name("Basic"))
        gone["name"] = "Gone"
        col.models.update_dict(gone)
        gone = col.models.by_name("Gone")
        collection.choose_note_type(col, gone["id"])
        col.models.remove(gone["id"])
        for name, settings, chosen_type in (
            ("fallback_missing", Settings(fields={"Gone": {"A": "Word"}}), None),
            ("fallback_unmapped", Settings(fields={"Lapis": {"Sentence": "Word"}}), model["id"]),
            (
                "fallback_cloze",
                Settings(fields={"Cloze": {"Text": "Word"}}),
                col.models.by_name("Cloze")["id"],
            ),
        ):
            if chosen_type:
                collection.choose_note_type(col, chosen_type)
            notes = AnkiNotes(col, settings, shrink=media.qt_shrink, records=records)
            notes.prepare()
            out[name] = notes.fallback
            out[name + "_fills"] = notes.fills(None)
    finally:
        col.close()


def kept_by_id(folder: Path, saved: discover.SavedFile, out: dict[str, object]) -> None:
    """The add-on's deck, the chosen deck and the add-on's note type are found by id, in each collection,
    whatever the player renames or moves."""
    keys = [f"quest.description:789:w{i}" for i in range(8)]
    rows = [row(key=key, saved=1790000000 + i) for i, key in enumerate(keys)]
    nested = "1. Japanese::" + notetype.DECK

    def run(col, settings, *picked):
        notes = AnkiNotes(col, settings, shrink=media.qt_shrink)
        notes.prepare()
        sync.apply(notes, [(saved, table(*picked))])
        notes.finish()
        return notes

    def deck_of(col, notes, i):
        made = notes.notes().get(("Forever", keys[i]))
        return col.decks.name(col.db.scalar("select did from cards where nid = ?", made[0])) if made else ""

    def top_level_own(col):
        return col.decks.id_for_name(notetype.DECK) is not None

    # the add-on's deck moved under another deck, then its note type renamed
    col = Collection(str(folder / "moved.anki2"))
    try:
        run(col, Settings(), rows[0])
        col.decks.rename(col.decks.id_for_name(notetype.DECK), nested)
        notes = run(col, Settings(), rows[0], rows[1])
        out["moved_own"] = [deck_of(col, notes, 1), top_level_own(col)]
        model = notes.model
        model["name"] = "My WoW words"
        col.models.update_dict(model)
        notes = run(col, Settings(), row(key=keys[0], meaning="changed", saved=1790000000), rows[1], rows[2])
        owned = [
            m.name
            for m in col.models.all_names_and_ids()
            if any(f["name"] == notetype.OWN_FIELD for f in col.models.get(m.id)["flds"])
        ]
        found = notes.notes()
        first, third = found.get(("Forever", keys[0])), found.get(("Forever", keys[2]))
        out["renamed_note_type"] = [
            owned,
            first[1]["Meaning"] if first else "",
            col.get_note(third[0]).note_type()["name"] if third else "",
        ]

        # the settings window offers neither of them as the player's own, under their new names
        from wfj_anki import ui

        offered = ui.choices(col, Settings())
        out["choices_leave_out_own"] = [
            [name for name, _ in offered.decks],
            [name for name, _ in offered.note_types],
        ]

        # the add-on's deck deleted with its cards: made again by its name
        col.decks.remove([col.decks.id_for_name(nested)])
        notes = run(col, Settings(), rows[3])
        stored = col.get_config(collection.OWN_DECK_MARK, None)
        out["own_deleted"] = [deck_of(col, notes, 3), stored == col.decks.id_for_name(notetype.DECK)]

    finally:
        col.close()

    # upgrading from a version that kept no id, with the deck already moved
    col = Collection(str(folder / "upgrade.anki2"))
    try:
        run(col, Settings(), rows[0])
        col.remove_config(collection.OWN_DECK_MARK)
        col.remove_config(collection.NOTE_TYPE_MARK)
        col.decks.rename(col.decks.id_for_name(notetype.DECK), nested)
        notes = run(col, Settings(), rows[0], rows[1])
        out["upgraded_moved"] = [
            deck_of(col, notes, 1),
            top_level_own(col),
            col.get_config(collection.OWN_DECK_MARK, None) == col.decks.id_for_name(nested),
        ]

        # and with the second deck an earlier version made beside it: the one holding the add-on's cards
        col.decks.id(notetype.DECK)
        col.remove_config(collection.OWN_DECK_MARK)
        notes = run(col, Settings(), rows[0], rows[1], rows[2])
        out["upgraded_with_stray"] = deck_of(col, notes, 2)
    finally:
        col.close()

    # upgrading, then renaming the deck before any new word goes there: the first sync already kept its id
    col = Collection(str(folder / "upgrade-rename.anki2"))
    try:
        run(col, Settings(), rows[0])
        col.remove_config(collection.OWN_DECK_MARK)
        AnkiNotes(col, Settings()).prepare()
        col.decks.rename(col.decks.id_for_name(notetype.DECK), "1. Japanese::WoW words")
        notes = run(col, Settings(), rows[0], rows[1])
        out["upgraded_then_renamed"] = [deck_of(col, notes, 1), top_level_own(col)]

        # an earlier version's setting that named the add-on's own deck: no choice, so no "gone" line
        col.remove_config(collection.CHOSEN_DECK_MARK)
        notes = run(col, Settings(deck="1. Japanese::WoW words"), rows[0], rows[1], rows[2])
        out["carried_own_name"] = [collection.chosen_deck(col, ""), notes.fallback, deck_of(col, notes, 2)]
    finally:
        col.close()

    # a chosen deck renamed and moved, then deleted; a filtered deck
    col = Collection(str(folder / "chosen.anki2"))
    other = Collection(str(folder / "other.anki2"))
    try:
        theirs = other.decks.id("Other's deck")
        collection.choose_deck(other, theirs)
        mining = col.decks.id(MINING)
        collection.choose_deck(col, mining)
        notes = run(col, Settings(), rows[0])
        col.decks.rename(mining, "Study::Mined")
        notes = run(col, Settings(), rows[0], rows[1])
        out["chosen_moved"] = [
            deck_of(col, notes, 0),
            deck_of(col, notes, 1),
            notes.fallback,
            collection.chosen_deck(col, ""),
        ]
        out["chosen_made_no_own_deck"] = [
            d.name for d in col.decks.all_names_and_ids() if d.name.split("::")[-1] == notetype.DECK
        ]
        # a deck of the add-on's name beside the chosen one, and that name in the shared settings: neither
        # draws new cards away from the chosen deck
        col.decks.id(notetype.DECK)
        notes = run(col, Settings(deck=notetype.DECK), rows[0], rows[1], rows[4])
        out["chosen_beside_own_name"] = [deck_of(col, notes, 4), notes.fallback]
        col.decks.remove([mining])
        notes = run(col, Settings(), rows[5])
        out["chosen_deleted"] = [deck_of(col, notes, 5), notes.fallback]
        collection.choose_deck(col, col.decks.new_filtered("Filtered"))
        notes = run(col, Settings(), rows[6])
        out["chosen_filtered"] = [deck_of(col, notes, 6), notes.fallback]

        # another profile: its own choice, untouched by every change in the first
        notes = run(other, Settings(), rows[0])
        out["other_profile"] = [deck_of(other, notes, 0), collection.chosen_deck(other, "")[1]]
    finally:
        col.close()
        other.close()

    # a deck name saved by an earlier version: carried over once, or the add-on's own when not here
    col = Collection(str(folder / "carried.anki2"))
    other = Collection(str(folder / "carried-other.anki2"))
    try:
        mining = col.decks.id(MINING)
        notes = run(col, Settings(deck=MINING), rows[0])
        out["carried"] = [deck_of(col, notes, 0), collection.chosen_deck(col, MINING)[0] == mining]
        notes = run(other, Settings(deck=MINING), rows[0])
        out["carried_missing"] = [
            deck_of(other, notes, 0),
            notes.fallback,
            collection.chosen_deck(other, MINING),
        ]
    finally:
        col.close()
        other.close()


def note_type_by_id(folder: Path, saved: discover.SavedFile, out: dict[str, object]) -> None:
    """The note type the player chose, and its field map, are kept by id in each collection: a rename keeps
    both, a deleted one means the add-on's own, with its last name."""
    from wfj_anki import ui

    keys = [f"quest.description:790:n{i}" for i in range(4)]
    rows = [row(key=key, saved=1790000100 + i) for i, key in enumerate(keys)]
    legacy = Settings(note_type="Lapis", fields={"Lapis": LAPIS_MAP})

    def run(col, settings, *picked):
        # with the add-on's record of what it wrote, which lets a game change reach a field it filled
        notes = AnkiNotes(col, settings, shrink=media.qt_shrink, records=folder / f"records-{id(col)}.json")
        notes.prepare()
        sync.apply(notes, [(saved, table(*picked))])
        notes.finish()
        return notes

    def theirs(col):
        return [col.get_note(i) for i in sorted(col.find_notes(f"tag:{fieldmap.OWNER_TAG}*"))]

    def type_of(col, notes, i):
        made = notes.notes().get(("Forever", keys[i]))
        return col.get_note(made[0]).note_type()["name"] if made else ""

    col = Collection(str(folder / "type.anki2"))
    other = Collection(str(folder / "type-other.anki2"))
    try:
        # an earlier version's choice, by name: taken over once, as the note type's id
        model = lapis(col)
        run(col, legacy, rows[0])
        out["type_carried"] = [
            [n.note_type()["name"] for n in theirs(col)],
            collection.chosen_note_type(col, "")[0] == model["id"],
        ]

        # renamed in Anki: new words still go on it, with its map, and a game change still reaches its notes
        renamed = col.models.get(model["id"])
        renamed["name"] = "My Lapis"
        col.models.update_dict(renamed)
        rows[0] = row(key=keys[0], meaning="changed", saved=1790000100)
        notes = run(col, legacy, rows[0], rows[1])
        out["type_renamed"] = [
            [n.note_type()["name"] for n in theirs(col)],
            notes.fallback,
            [n["MainDefinition"] for n in theirs(col)],
            [n["Expression"] for n in theirs(col)],
        ]
        offered = ui.choices(col, legacy)
        out["type_window"] = [
            list(offered.note_type[1:]),
            (offered.maps or {}).get("My Lapis") == LAPIS_MAP,
            "My Lapis" in [name for name, _ in offered.note_types],
        ]

        # another profile: its own choice
        lapis(other)
        notes = run(other, Settings(), rows[0])
        out["type_other"] = [type_of(other, notes, 0), collection.chosen_note_type(other, "Lapis")[0]]

        # deleted in Anki: new words go on the add-on's own, and the notice and the window give its last name
        col.models.remove(model["id"])
        notes = run(col, legacy, rows[0], rows[1], rows[2])
        out["type_deleted"] = [
            type_of(col, notes, 2),
            notes.fallback,
            list(ui.choices(col, legacy).note_type[1:]),
        ]
    finally:
        col.close()
        other.close()


def main() -> None:
    folder = Path(sys.argv[1])
    out: dict[str, object] = {}
    saved = game(folder)
    col = Collection(str(folder / "collection.anki2"))
    try:
        # a note of the player's own, in another note type, that holds the same key in its first field
        basic = col.models.by_name("Basic")
        other = col.new_note(basic)
        other["Front"], other["Back"] = KEY, "made by hand"
        col.add_note(other, col.decks.id("Default"))
        other_before = (list(other.fields), col.db.scalar("select mod from notes where id = ?", other.id))

        notes = AnkiNotes(col, Settings(), shrink=media.qt_shrink)
        out["prepared"] = notes.prepare()
        out["fields"] = [f["name"] for f in notes.model["flds"]]
        out["first"] = vars(sync.apply(notes, [(saved, table(row()))]))
        mine = notes.notes()
        note_id, fields = mine[NAMED]
        out["note"] = fields
        out["tags"] = list(col.get_note(note_id).tags)
        out["deck"] = col.decks.name(col.db.scalar("select did from cards where nid = ?", note_id))
        out["cards"] = col.db.scalar("select count() from cards where nid = ?", note_id)
        media_dir = Path(col.media.dir())
        out["media"] = sorted(p.name for p in media_dir.iterdir() if p.name.startswith(media.PREFIX))
        picture = media_dir / f"{media.PREFIX}{Path(SHOT).stem}.jpg"
        out["picture_bytes"] = picture.stat().st_size if picture.is_file() else 0
        out["source_bytes"] = (saved.client / "Screenshots" / SHOT).stat().st_size
        from aqt.qt import QImage

        out["picture_width"] = QImage(str(picture)).width()

        # the same data again
        mod = col.db.scalar("select mod from notes where id = ?", note_id)
        out["second"] = vars(sync.apply(notes, [(saved, table(row()))]))
        out["second_untouched"] = col.db.scalar("select mod from notes where id = ?", note_id) == mod

        # study the card, so it has a schedule and a review on record
        col.decks.select(col.decks.id(notetype.DECK))
        card = col.sched.getCard()
        out["studied"] = card is not None and card.nid == note_id
        if card is not None:
            col.sched.answerCard(card, 3)
        state = card_state(col, note_id)
        reviews = col.db.all("select * from revlog order by id")
        out["reviews"] = len(reviews)

        # the game's value changes
        out["third"] = vars(sync.apply(notes, [(saved, table(row(meaning="a living thing")))]))
        after = notes.notes()[NAMED][1]
        out["changed_fields"] = sorted(f for f in fields if fields[f] != after[f])
        out["meaning"] = after["Meaning"]
        out["schedule_kept"] = card_state(col, note_id) == state
        out["reviews_kept"] = col.db.all("select * from revlog order by id") == reviews

        # a field edited by hand, then a reset
        note = col.get_note(note_id)
        note["Meaning"] = "my own words"
        col.update_note(note)
        sync.apply(notes, [(saved, table(row(meaning="again", reading="イキモノ")))])
        kept = notes.notes()[NAMED][1]
        out["edit_kept"] = (kept["Meaning"], kept["Reading"])
        out["reset"] = vars(
            sync.apply(
                notes,
                [(saved, table(row(meaning="again", reading="イキモノ")))],
                reset=notes.keys_of([note_id, other.id]),
            )
        )
        out["after_reset"] = notes.notes()[NAMED][1]["Meaning"]
        out["schedule_kept_after_reset"] = card_state(col, note_id) == state
        out["reviews_kept_after_reset"] = col.db.all("select * from revlog order by id") == reviews

        # the player's own note
        other = col.get_note(other.id)
        out["other_untouched"] = (
            list(other.fields),
            col.db.scalar("select mod from notes where id = ?", other.id),
        ) == other_before
        out["own_notes"] = len(notes.notes())
        out["all_notes"] = col.db.scalar("select count() from notes")

        # a note the player deletes in Anki is not made again, until the player asks for it
        extra = "quest.description:456:数"
        both = table(row(meaning="again", reading="イキモノ"), row(key=extra, word="数", saved=1790000100))
        sync.apply(notes, [(saved, both)])
        col.remove_notes([notes.notes()[("Forever", extra)][0]])
        out["deleted_stays"] = vars(sync.apply(notes, [(saved, both)]))
        out["deleted_back"] = vars(sync.apply(notes, [(saved, both)], again=True))
        col.remove_notes([notes.notes()[("Forever", extra)][0]])

        # a word gone from the game
        out["gone"] = vars(sync.apply(notes, [(saved, table())]))
        out["still_there"] = NAMED in notes.notes()

        # another card choice: the template changes, no note does
        mods = col.db.all("select id, mod from notes order by id")
        before = (notes.model["tmpls"][0]["qfmt"], notes.model["tmpls"][0]["afmt"])
        chosen = AnkiNotes(col, Settings(front="word", audio="front"), shrink=media.qt_shrink)
        out["choice_changed"] = chosen.prepare()
        out["template_differs"] = (
            chosen.model["tmpls"][0]["qfmt"],
            chosen.model["tmpls"][0]["afmt"],
        ) != before
        out["choice_again"] = chosen.prepare()
        out["notes_untouched_by_choice"] = col.db.all("select id, mod from notes order by id") == mods
        out["card_count_after_choice"] = col.db.scalar("select count() from cards where nid = ?", note_id)
        out["question"] = col.get_note(note_id).cards()[0].question()

        # the player restyles the card by hand: kept, until a card choice changes
        model = chosen.model
        model["css"] += "\n.card { letter-spacing: 9px; }"
        col.models.update_dict(model)
        again = AnkiNotes(col, Settings(front="word", audio="front"), shrink=media.qt_shrink)
        out["own_styling_left"] = again.prepare() is False and again.model["css"].endswith(
            "letter-spacing: 9px; }"
        )
        back = AnkiNotes(col, Settings(), shrink=media.qt_shrink)
        out["choice_rewrites_styling"] = (
            back.prepare() is True and "letter-spacing: 9px" not in back.model["css"]
        )
        chosen = AnkiNotes(col, Settings(front="word", audio="front"), shrink=media.qt_shrink)
        chosen.prepare()

        # a note type the add-on made in an earlier version, with one field fewer
        model = chosen.model
        col.models.remove_field(model, next(f for f in model["flds"] if f["name"] == "Japanese sentence"))
        col.models.update_dict(model)
        older = AnkiNotes(col, Settings(), shrink=media.qt_shrink)
        out["upgraded"] = older.prepare()
        out["fields_after_upgrade"] = sorted(f["name"] for f in older.model["flds"]) == sorted(
            notetype.FIELDS
        )
        out["note_kept_through_upgrade"] = older.notes()[NAMED][1]["Word"] == "生き物"
        out["schedule_kept_through_upgrade"] = card_state(col, note_id) == state

        # a note type of the same name that is the player's own
        col2 = Collection(str(folder / "second.anki2"))
        try:
            theirs = col2.models.new(notetype.NAME)
            col2.models.add_field(theirs, col2.models.new_field("Key"))
            template = col2.models.new_template("Card")
            template["qfmt"], template["afmt"] = "{{Key}}", "{{Key}}"
            col2.models.add_template(theirs, template)
            col2.models.add_dict(theirs)
            apart = AnkiNotes(col2, Settings())
            apart.prepare()
            out["own_name_when_taken"] = apart.model["name"]
            out["theirs_fields"] = [f["name"] for f in col2.models.by_name(notetype.NAME)["flds"]]
        finally:
            col2.close()
    finally:
        col.close()
    chosen_types(folder, saved, out)
    kept_by_id(folder, saved, out)
    note_type_by_id(folder, saved, out)
    print(json.dumps(out, ensure_ascii=False, default=str))


if __name__ == "__main__":
    main()
