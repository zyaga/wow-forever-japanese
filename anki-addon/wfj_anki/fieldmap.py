"""What the game can put in the fields of a note type the player chose instead of the add-on's own, and the
map from their fields to those values. Pure: no Anki."""

from __future__ import annotations

from . import plan

PLAIN_SENTENCE = plan.PLAIN_SENTENCE
# the tag that marks a note of another note type as one the add-on made, and which word it is: the note has no
# field to say so, and a field added to the player's note type would force a one-way sync with AnkiWeb
OWNER_TAG = "wfj::note::"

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


def usable(fields: list[str], mapping: dict[str, str]) -> bool:
    """Anki sorts and finds duplicates by a note type's first field: a map that leaves it empty is not
    used."""
    return bool(fields) and fields[0] in mapping


def to_game(theirs: dict[str, str], mapping: dict[str, str]) -> dict[str, str]:
    """A note's fields as the game's values: each value from the first field, in the note's order, mapped to
    it. A value no field holds is absent."""
    out: dict[str, str] = {}
    for field, content in theirs.items():
        value = mapping.get(field)
        if value and value not in out:
            out[value] = content
    return out


def to_note(writes: dict[str, str], mapping: dict[str, str]) -> dict[str, str]:
    """A sync's writes, by the game's values, as the note's fields: every field mapped to a written value."""
    return {field: writes[value] for field, value in mapping.items() if value in writes}


def mark(identity: tuple[str, str]) -> str:
    """The mark of a word, by its game and key. A key can hold spaces, which a tag cannot."""
    game, key = identity
    return plan.fingerprint(game + "\0" + key)


def owner_tag(identity: tuple[str, str]) -> str:
    """The tag of the note of that word."""
    return OWNER_TAG + mark(identity)


def marks(tags: list[str]) -> list[str]:
    """The word marks a note's tags hold."""
    return [m for m in (owned(tag) for tag in tags) if m]


def owned(tag: str) -> str | None:
    """The word mark an owner tag holds, or None for any other tag. Anki keeps a tag's letter case as
    typed."""
    if tag.lower().startswith(OWNER_TAG) and len(tag) > len(OWNER_TAG):
        return tag[len(OWNER_TAG) :].lower()
    return None
