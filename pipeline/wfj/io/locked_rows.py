"""The rows of a client's tables that the install holds encrypted, and where their text came from.

Blizzard ships some rows of a build under keys the archive reader does not have. The server sends the keys
to a player's client, so those items and spells are on players' screens while `make tables-extract` cannot
read them. wago.tools publishes the same build's tables with them. `wfj.dev.client_tables --fill` adds
wago's row for every id ours lacks, and writes `locked-rows.tsv` next to the CSVs: one line per table with
locked rows, `<table> <locked> <keys added>`, the last column `-` when no copy of the same build was there
to read.

A table left at `-` means text players see that nobody has listed. The imports refuse it (`check`)."""

from __future__ import annotations

from collections.abc import Iterable
from pathlib import Path

FILE = "locked-rows.tsv"
HEADER = (
    "# table\trecords locked in the install (their copies not counted)"
    "\tids added from wago.tools (- = not read)\n"
)
UNREAD = "-"
FIX = "make tables-locked WOW_DIR=<client folder> reads them from wago.tools"

Rows = dict[str, tuple[int, list[str] | None]]  # table → (rows locked, the keys added; None = not read)


def read(folder: Path) -> Rows:
    """{} when the folder has no record (its tables came whole from wago.tools)."""
    path = Path(folder) / FILE
    if not path.is_file():
        return {}
    out: Rows = {}
    for raw in path.read_text(encoding="utf-8").splitlines():
        if not raw.strip() or raw.startswith("#"):
            continue
        table, locked, keys = raw.split("\t")
        out[table] = (int(locked), None if keys == UNREAD else keys.split())
    return out


def write(folder: Path, rows: Rows, replaced: Iterable[str]) -> None:
    """Record `rows`; a table in `replaced` that has none now loses its old line. No file for a folder that
    never had any."""
    if not rows and not (Path(folder) / FILE).is_file():
        return
    kept = {t: r for t, r in read(folder).items() if t not in set(replaced)}
    body = "".join(
        f"{t}\t{n}\t{UNREAD if keys is None else ' '.join(keys)}\n"
        for t, (n, keys) in sorted({**kept, **rows}.items())
    )
    (Path(folder) / FILE).write_text(HEADER + body, encoding="utf-8")


def unread(folder: Path) -> list[str]:
    return [t for t, (_, keys) in sorted(read(folder).items()) if keys is None]


def check(folder: Path) -> None:
    """ValueError naming every table whose locked rows nobody read."""
    left = unread(folder)
    if left:
        raise ValueError(f"{folder}: rows of {', '.join(left)} are encrypted and were not read; {FIX}")
