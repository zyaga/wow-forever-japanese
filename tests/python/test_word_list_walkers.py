"""Nothing the addon ships walks the whole word frequency list in one script run.

The list holds every word of the game (tens of thousands of rows per language). The client ends a script that runs
too long, so the list is walked in slices over frames, and only by the modules built for that. A new caller that
loops over it in one go would bring the error back on the first big enough list.
"""
import re

ADDON = "addon/WoWForeverJapanese"

# the modules that may walk the list: the list itself, the counts (in slices) and the import (in slices)
WALKERS = {"Core/WordFrequency.lua", "Core/WordTally.lua", "Core/WordImport.lua"}

# a walk of the list, the index over all of it, or the rows themselves
WHOLE_LIST = re.compile(r"""
    (?:WordFrequency|Frequency|\bF)\.(?:walk|index|forms|read)\s*\(   # the walk, and the index built over every row
    | Data\.tables\.freq(?:Ja|En) | Data\.freq(?:Ja|En)             # the rows
    | ["']freq(?:Ja|En)["']
""", re.X)

# where the two tables are declared and loaded, which walks nothing
DECLARED = {"Core/Data.lua", "Core/WordData.lua"}


def _code(path):
    """The file's lines without their comments."""
    return [line.split("--", 1)[0] for line in path.read_text(encoding="utf-8").splitlines()]


def test_only_the_modules_built_for_it_walk_the_word_frequency_list(root):
    addon = root / ADDON
    hits = []
    for path in sorted(addon.rglob("*.lua")):
        rel = path.relative_to(addon).as_posix()
        if rel.startswith("Data/") or rel in WALKERS or rel in DECLARED:
            continue
        hits += [f"{rel}:{n}: {line.strip()}" for n, line in enumerate(_code(path), 1) if WHOLE_LIST.search(line)]
    assert hits == []


def test_the_walkers_hand_the_walk_a_time_limit(root):
    # a walk with no limit is a walk in one run: every call passes the slice's `over`
    for rel in ("Core/WordTally.lua",):
        calls = [line.strip() for line in _code(root / ADDON / rel) if "F.walk(" in line]
        assert calls and all(", over," in call for call in calls), calls
    lines = "\n".join(_code(root / ADDON / "Core/WordImport.lua"))
    assert "WordFrequency.index(over)" in lines
