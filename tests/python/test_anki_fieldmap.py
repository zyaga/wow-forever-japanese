"""The map from the fields of a note type the player chose to the game's values, without Anki."""

from anki_addon import FIXTURES  # noqa: F401  (puts the add-on on the path)
from wfj_anki import fieldmap, plan

LAPIS_MAP = {
    "Expression": "Word",
    "ExpressionReading": "Reading",
    "Sentence": "Sentence (no readings)",
    "SentenceFurigana": "Sentence",
    "Hint": "Sentence",
}


def test_a_note_s_fields_read_as_the_game_s_values_from_the_first_field_mapped_to_each():
    theirs = {
        "Expression": "生き物",
        "ExpressionReading": "いきもの",
        "SentenceFurigana": "a",
        "Hint": "b",
        "Glossary": "x",
    }
    assert fieldmap.to_game(theirs, LAPIS_MAP) == {
        "Word": "生き物",
        "Reading": "いきもの",
        "Sentence": "a",
    }


def test_a_sync_s_writes_go_to_every_field_mapped_to_them_and_the_rest_are_dropped():
    writes = {"Word": "生き物", "Sentence": "s", "Meaning": "living thing", "Sync": "{}", "Key": "k"}
    assert fieldmap.to_note(writes, LAPIS_MAP) == {
        "Expression": "生き物",
        "SentenceFurigana": "s",
        "Hint": "s",
    }


def test_a_note_type_is_usable_only_with_its_first_field_mapped():
    assert fieldmap.usable(["Expression", "Sentence"], {"Expression": "Word"})
    assert not fieldmap.usable(["Expression", "Sentence"], {"Sentence": "Word"})
    assert not fieldmap.usable([], {"Expression": "Word"})


def test_prefill_matches_names_letter_case_aside():
    assert fieldmap.prefill(["word", "Meaning", "Expression", "AUDIO"]) == {
        "word": "Word",
        "Meaning": "Meaning",
        "AUDIO": "Audio",
    }


def test_the_plain_sentence_is_offered_only_for_another_note_type():
    assert plan.PLAIN_SENTENCE in fieldmap.VALUES
    assert plan.PLAIN_SENTENCE not in plan.FIELDS
    row = plan.Row(
        key="k", client=None, values={"sentence": "少しの<b>生き物</b>", "word": "生き物"}, shot="", audio=()
    )
    assert plan.PLAIN_SENTENCE not in plan.text_fields(row)
    assert plan.text_fields(row, extra=True)[plan.PLAIN_SENTENCE] == "少しの<b>生き物</b>"


def test_a_note_s_owner_tag_names_its_game_and_key_and_nothing_else():
    tag = fieldmap.owner_tag(("Forever", "quest.description:456:生き物"))
    assert tag.startswith(fieldmap.OWNER_TAG) and " " not in tag
    assert tag == fieldmap.owner_tag(("Forever", "quest.description:456:生き物"))
    assert tag != fieldmap.owner_tag(("Retail", "quest.description:456:生き物"))
    assert fieldmap.owned(tag) == tag[len(fieldmap.OWNER_TAG) :]
    assert fieldmap.owned("wow::forever") is None
