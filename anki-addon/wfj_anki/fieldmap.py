"""What the game can put in the fields of a note type the player chose instead of the add-on's own, and the map
from their fields to those values. Pure: no Anki."""

from __future__ import annotations

PLAIN_SENTENCE = "Sentence (no readings)"

# the game's values, by the add-on's own field names, in the order the settings window offers them
VALUES = (
    "Word",
    "Reading",
    "Dictionary form",
    "Its reading",
    "Meaning",
    "Sentence",
    PLAIN_SENTENCE,
    "Word (furigana)",
    "Japanese sentence",
    "Image",
    "Audio",
    "Source",
    "Quest",
    "Quest ID",
)


def prefill(fields: list[str]) -> dict[str, str]:
    """A first map for a note type: each field whose name is one of the game's values, letter case aside."""
    by_name = {value.casefold(): value for value in VALUES}
    return {field: by_name[field.casefold()] for field in fields if field.casefold() in by_name}
