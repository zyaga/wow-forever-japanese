"""The Anki add-on against a real Anki collection, in a throwaway folder: what it adds and rewrites, and that a
card's schedule and review history are the same before and after.

It needs Anki's own Python (the one Anki runs on), named by ANKI_PYTHON or found where Anki's launcher keeps it.
Where Anki is not installed the tests are skipped: the same rules run against a stand-in in test_anki_plan.py.
"""

import json
import os
import subprocess
import sys
from pathlib import Path

import pytest
from anki_addon import ADDON
from wfj_anki import notetype


def anki_python() -> str | None:
    named = os.environ.get("ANKI_PYTHON")
    if named:
        return named if Path(named).is_file() else None
    home = Path.home()
    places = {
        "darwin": home / "Library/Application Support/AnkiProgramFiles/.venv/bin/python",
        "win32": home / "AppData/Local/AnkiProgramFiles/.venv/Scripts/python.exe",
    }
    found = places.get(sys.platform, home / ".local/share/AnkiProgramFiles/.venv/bin/python")
    return str(found) if found.is_file() else None


@pytest.fixture(scope="module")
def seen(tmp_path_factory):
    python = anki_python()
    if python is None:
        pytest.skip("Anki is not installed here")
    folder = tmp_path_factory.mktemp("anki")
    run = subprocess.run(
        [python, str(ADDON / "tests" / "real_collection.py"), str(folder)],
        capture_output=True,
        text=True,
        timeout=300,
        check=False,
    )
    assert run.returncode == 0, run.stderr[-3000:]
    return json.loads(run.stdout.strip().splitlines()[-1])


def counts(result):
    return result["added"], result["updated"]


def test_the_note_type_the_note_and_its_one_card(seen):
    assert seen["prepared"] is True
    assert seen["fields"] == notetype.FIELDS
    assert counts(seen["first"]) == (1, 0)
    assert seen["deck"] == notetype.DECK
    assert seen["cards"] == 1
    note = seen["note"]
    assert note["Sentence"] == "少しの<b>生[い]き 物[もの]</b>たちを狩れ。"
    assert note["Meaning"] == "living thing"
    assert note["Game"] == "Forever" and seen["tags"] == ["wow::forever"]


def test_the_media_is_in_the_collection_and_the_picture_is_made_smaller(seen):
    assert seen["media"] == ["wfj-WoWScrnShot_112526_101500.jpg", "wfj-a-1.mp3", "wfj-a-2.mp3"]
    assert seen["note"]["Image"] == '<img src="wfj-WoWScrnShot_112526_101500.jpg">'
    assert seen["note"]["Audio"] == "[sound:wfj-a-1.mp3][sound:wfj-a-2.mp3]"
    assert seen["picture_width"] == 1600
    assert 0 < seen["picture_bytes"] < seen["source_bytes"]
    assert (seen["first"]["missing_images"], seen["first"]["missing_audio"]) == (0, 0)


def test_the_same_data_again_touches_nothing(seen):
    assert counts(seen["second"]) == (0, 0)
    assert seen["second_untouched"] is True


def test_a_changed_value_rewrites_one_field_and_keeps_the_schedule_and_the_reviews(seen):
    assert seen["studied"] is True and seen["reviews"] == 1
    assert counts(seen["third"]) == (0, 1)
    assert seen["changed_fields"] == ["Meaning", "Sync"]
    assert seen["meaning"] == "a living thing"
    assert seen["schedule_kept"] is True
    assert seen["reviews_kept"] is True


def test_a_hand_edit_is_kept_and_reset_puts_the_games_value_back(seen):
    assert seen["edit_kept"] == ["my own words", "イキモノ"]
    assert counts(seen["reset"]) == (0, 1)
    assert seen["after_reset"] == "again"
    assert seen["schedule_kept_after_reset"] is True
    assert seen["reviews_kept_after_reset"] is True


def test_a_note_of_the_players_own_with_the_same_key_is_never_touched(seen):
    assert seen["other_untouched"] is True
    assert (seen["own_notes"], seen["all_notes"]) == (1, 2)


def test_a_note_deleted_in_anki_is_not_made_again_until_asked(seen):
    assert (seen["deleted_stays"]["added"], seen["deleted_stays"]["deleted"]) == (0, 1)
    assert (seen["deleted_back"]["added"], seen["deleted_back"]["deleted"]) == (1, 0)


def test_a_word_gone_from_the_game_keeps_its_note(seen):
    assert counts(seen["gone"]) == (0, 0)
    assert seen["still_there"] is True


def test_a_card_choice_rewrites_the_template_and_no_note(seen):
    assert seen["choice_changed"] is True and seen["template_differs"] is True
    assert seen["choice_again"] is False
    assert seen["notes_untouched_by_choice"] is True
    assert seen["card_count_after_choice"] == 1
    # Anki's own rendering of the "word alone" front, with the audio on it
    question = seen["question"]
    assert 'class="wfj-word wfj-alone"' in question and 'class="wfj-sentence"' not in question
    assert "[anki:play:q:0][anki:play:q:1]" in question  # Anki's marks for the two sound files


def test_a_card_the_player_restyled_is_left_until_a_choice_changes(seen):
    assert seen["own_styling_left"] is True
    assert seen["choice_rewrites_styling"] is True


def test_an_older_note_type_gains_the_new_field_and_loses_nothing(seen):
    assert seen["upgraded"] is True
    assert seen["fields_after_upgrade"] is True
    assert seen["note_kept_through_upgrade"] is True
    assert seen["schedule_kept_through_upgrade"] is True


def test_a_note_type_of_the_same_name_that_is_the_players_is_left_alone(seen):
    assert seen["own_name_when_taken"] == notetype.NAME + " (add-on)"
    assert seen["theirs_fields"] == ["Key"]


def main_addon(folder):
    """main's add-on, for the window's before pictures; None where main is not at hand (a shallow checkout)."""
    import io
    import tarfile

    root = ADDON.parent
    got = subprocess.run(
        ["git", "-C", str(root), "archive", "main", "anki-addon"], capture_output=True, check=False
    )
    if got.returncode != 0:
        return None
    with tarfile.open(fileobj=io.BytesIO(got.stdout)) as archive:
        archive.extractall(folder / "main", filter="data")
    return folder / "main" / "anki-addon"


def test_the_settings_window_shows_and_saves_the_choices(tmp_path):
    python = anki_python()
    if python is None:
        pytest.skip("Anki is not installed here")
    older = main_addon(tmp_path)
    run = subprocess.run(
        [python, str(ADDON / "tests" / "settings_window.py"), str(tmp_path)]
        + ([str(older)] if older else []),
        capture_output=True,
        text=True,
        timeout=300,
        check=False,
    )
    assert run.returncode == 0, run.stderr[-3000:]
    seen = json.loads(run.stdout.strip().splitlines()[-1])
    for name, language in (
        ("settings-en.png", "Forever: 102 word(s) for Anki.\nRetail: nothing for Anki yet."),
        ("settings-ja.png", "Forever：Anki 用の単語 102 語。\nRetail：Anki 用のデータがまだありません。"),
    ):
        assert (tmp_path / name).stat().st_size > 0
        window = seen[name]
        assert window["found"].startswith(language)
        assert window["saved"] == [
            {
                "folder": "D:/Games/World of Warcraft",
                "front": "word",
                "audio": "back",
                "deck": "",
                "note_type": "",
                "fields": {},
                "deck_id": 0,
                "note_type_chosen": "",
            }
        ]
        assert window["status"].count("\n") == 1
        assert window["empty"] != window["found"]
    states = seen["states"]
    lapis = seen["lapis_map"]
    for lang, own in (
        ("en", "WoW Forever Japanese (the add-on's own)"),
        ("ja", "WoW Forever Japanese（このアドオン専用）"),
    ):
        for state in ("defaults", "mapped", "unmapped"):
            name = f"settings-{state}-{lang}.png"
            assert (tmp_path / name).stat().st_size > 0
            window = states[name]
            assert (window["first_deck"], window["first_note_type"]) == (own, own)
            assert window["fits"] == []
        assert states[f"settings-defaults-{lang}.png"]["rows"] == []
        assert states[f"settings-defaults-{lang}.png"]["saved"][0]["note_type"] == ""
        mapped = states[f"settings-mapped-{lang}.png"]
        assert len(mapped["rows"]) == 22 and mapped["rows"][0] == "Expression"
        assert mapped["prefilled"] == {"Sentence": "Sentence"}  # by name only: no presets
        assert mapped["save"] is True
        assert mapped["saved"] == [
            {
                "folder": "D:/Games/World of Warcraft",
                "front": "sentence",
                "audio": "back",
                # the deck and note type go to the profile's collection by id; the shared settings keep the
                # names an earlier version saved, and the field maps by note type name
                "deck": "",
                "note_type": "",
                "fields": {"Lapis": lapis},
                "deck_id": 1700000000002,
                "note_type_chosen": "Lapis",
            }
        ]
        unmapped = states[f"settings-unmapped-{lang}.png"]
        assert unmapped["save"] is False and "Expression" in unmapped["reason"]
        assert unmapped["saved"] == []
        gone = states[f"gone-{lang}"]
        assert gone["shown"] is True and "Old deck" in gone["text"] and "Old type" in gone["text"]
        assert (tmp_path / f"settings-gone-{lang}.png").stat().st_size > 0
        assert gone["fits"] == []
        # a gone deck or note type: Save keeps the add-on's own in this profile
        assert (gone["deck"], gone["note_type"]) == (0, "")
        # the shared settings pass on the older names and keep every field map
        assert (gone["kept"]["deck"], gone["kept"]["note_type"]) == ("Older name", "Older type")
        assert gone["kept"]["fields"] == {"Old type": {"A": "Word"}}
        assert states[f"chosen-{lang}"] == {
            "deck": 1700000000002,
            "shown": "Japanese::Mining",
            "note_type": "Lapis",
            "map": {"Sentence": "Sentence (no readings)"},
        }
    if older is not None:
        assert (tmp_path / "before" / "settings-en.png").stat().st_size > 0
        assert (tmp_path / "before" / "settings-ja.png").stat().st_size > 0


def test_a_deck_name_from_an_earlier_version_is_carried_over_once(seen):
    assert seen["deck_chosen"] == "Japanese::Mining"
    # once carried over, the profile keeps its own choice: the shared config's name no longer moves it
    assert seen["deck_carried"] == "Japanese::Mining"
    assert seen["deck_kept"] == "Japanese::Mining"
    assert seen["fallback_deck"] == []
    assert seen["carried"] == ["Japanese::Mining", True]
    # a name this profile does not have means the add-on's own, with no notice: it was never chosen here
    assert seen["carried_missing"] == [notetype.DECK, [], [0, ""]]


def test_moving_the_add_ons_deck_makes_no_second_deck(seen):
    assert seen["moved_own"] == ["1. Japanese::" + notetype.DECK, False]


def test_an_upgrade_finds_the_add_ons_deck_where_its_cards_are(seen):
    assert seen["upgraded_moved"] == ["1. Japanese::" + notetype.DECK, False, True]
    assert seen["upgraded_with_stray"] == "1. Japanese::" + notetype.DECK
    assert seen["upgraded_then_renamed"] == ["1. Japanese::WoW words", False]
    assert seen["carried_own_name"] == [[0, ""], [], "1. Japanese::WoW words"]


def test_a_deleted_add_on_deck_is_made_again(seen):
    assert seen["own_deleted"] == [notetype.DECK, True]


def test_renaming_the_add_ons_note_type_makes_no_second_one(seen):
    assert seen["renamed_note_type"] == [["My WoW words"], "changed", "My WoW words"]


def test_the_window_never_offers_the_add_ons_own_under_a_new_name(seen):
    decks, note_types = seen["choices_leave_out_own"]
    assert "1. Japanese::" + notetype.DECK not in decks and "1. Japanese" in decks
    assert "My WoW words" not in note_types and "Basic" in note_types


def test_a_chosen_deck_is_kept_through_a_rename_and_a_move(seen):
    first, second, fallback, (deck_id, name) = seen["chosen_moved"]
    assert (first, second, fallback) == ("Study::Mined", "Study::Mined", [])
    assert deck_id > 1 and name == "Study::Mined"


def test_a_chosen_deck_never_relies_on_a_deck_of_the_add_ons_name(seen):
    # no deck of that name is made while the chosen deck takes the cards
    assert seen["chosen_made_no_own_deck"] == []
    # and one that exists, or that name in the shared settings, draws no card away from the chosen deck
    assert seen["chosen_beside_own_name"] == ["Study::Mined", []]


def test_a_chosen_deck_that_is_gone_or_filtered_means_the_add_ons_own(seen):
    assert seen["chosen_deleted"] == [notetype.DECK, [["deck_missing", "Study::Mined"]]]
    assert seen["chosen_filtered"] == [notetype.DECK, [["deck_missing", "Filtered"]]]


def test_each_profile_keeps_its_own_deck_choice(seen):
    assert seen["other_profile"] == ["Other's deck", "Other's deck"]


def test_a_new_word_on_the_chosen_note_type_fills_the_mapped_fields_and_leaves_the_type_alone(seen):
    assert seen["theirs_first"]["added"] == 1
    assert seen["theirs_count"] == 1
    f = seen["lapis_fields"]
    assert (f["Expression"], f["ExpressionReading"], f["MainDefinition"]) == ("数", "かず", "number")
    assert f["Sentence"] == "少しの<b>生き物</b>たちを狩れ。"
    assert f["SentenceFurigana"] == "少しの<b>生[い]き 物[もの]</b>たちを狩れ。"
    assert f["ExpressionFurigana"] == "生[い]き 物[もの]"
    assert f["Picture"].startswith('<img src="wfj-')
    assert f["SentenceAudio"].count("[sound:") == 2
    assert f["MiscInfo"] == "quest"
    assert all(
        f[name] == "" for name in ("ExpressionAudio", "Glossary", "Hint", "IsSentenceCard", "Frequency")
    )
    assert seen["theirs_tags"] == sorted(["wow::forever", seen["theirs_owner_tag"]])
    assert seen["theirs_deck"] == "Japanese::Mining"
    assert seen["theirs_shape_kept"] is True
    assert seen["records_kept"] is True


def test_the_players_own_note_of_that_type_is_never_the_add_ons(seen):
    assert seen["hand_untouched"] is True
    assert seen["hand_not_counted"] is True
    assert seen["hand_not_reset"] is True


def test_mapped_fields_take_the_games_changes_keep_hand_edits_and_reset(seen):
    assert seen["theirs_update"]["updated"] == 1
    assert seen["theirs_changed"] == ["MainDefinition"]
    assert seen["theirs_edit_kept"] == "my reading"
    assert seen["theirs_reset"] == "スウ"
    assert seen["unshown_counted"] == 0
    assert seen["unshown_untouched"] is True
    assert seen["theirs_schedule_kept"] is True
    assert seen["theirs_reviews_kept"] is True


def test_changing_the_choice_back_moves_nothing(seen):
    assert seen["switched_back"]["added"] == 1
    assert seen["switched_kept"] == [True, "Japanese::Mining", "many"]
    # the chosen deck holds the add-on's cards: it is not taken for the add-on's own deck
    assert seen["switched_new"] == [notetype.NAME, notetype.DECK]
    assert seen["notes_total"] == 5  # the player's own, three words on the add-on's type, one on theirs


def test_a_device_without_the_record_never_overwrites_a_filled_field(seen):
    assert seen["no_record_kept"] == "many"


def test_a_deleted_note_of_their_type_stays_deleted_until_asked(seen):
    assert seen["theirs_deleted"]["deleted"] == 1
    assert seen["theirs_deleted"]["added"] == 0
    assert seen["records_pruned"] is True
    assert seen["theirs_back"] == [1, 1]


def test_a_note_type_that_cannot_be_used_means_the_add_ons_own_with_the_reason(seen):
    assert seen["fallback_missing"] == [["note_type_missing", "Gone"]]
    assert seen["fallback_unmapped"] == [["note_type_unmapped", "Lapis"]]
    assert seen["fallback_cloze"] == [["note_type_cloze", "Cloze"]]
    assert seen["fallback_missing_fills"] is None


def test_a_value_in_two_fields_keeps_a_hand_edit_and_a_value_mapped_later_fills(seen):
    assert seen["second_field_filled"] == ["much", "別の題"]
    assert seen["second_field_kept"] == ["more", "my gloss"]


def test_a_copy_of_the_add_ons_note_is_left_alone(seen):
    assert seen["copy_left_alone"] == ["most", "more"]


def test_a_word_with_an_empty_first_field_goes_on_the_add_ons_own_type(seen):
    assert seen["empty_first_field"] == [notetype.NAME, [["first_field_empty", "Lapis"]]]


def test_a_records_file_that_cannot_be_written_does_not_fail_the_sync(seen):
    assert [reason for reason, _ in seen["records_unsaved"]] == ["records_unsaved"]


def test_a_chosen_note_type_and_its_map_are_kept_by_id(seen):
    # an earlier version's name is taken over once, as the id
    assert seen["type_carried"] == [["Lapis"], True]
    # renamed in Anki: new words still go on it with its map, and a game change reaches its older notes
    names, fallback, meanings, words = seen["type_renamed"]
    assert names == ["My Lapis", "My Lapis"] and fallback == []
    assert meanings == ["changed", "living thing"] and words == ["生き物", "生き物"]
    # the window shows it chosen under its new name, with its map
    assert seen["type_window"] == [["My Lapis", True], True, True]


def test_each_profile_keeps_its_own_note_type_choice(seen):
    assert seen["type_other"] == [notetype.NAME, 0]


def test_a_chosen_note_type_that_is_gone_means_the_add_ons_own(seen):
    assert seen["type_deleted"] == [notetype.NAME, [["note_type_missing", "My Lapis"]], ["My Lapis", False]]
