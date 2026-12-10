"""Item and spell lines whose English changed since a git revision.

A quest or gossip line remembers the English it was written for, so `make check` marks it stale when that
English changes. An item or spell line remembers only the item's or spell's name, so a changed description or
aura never makes it stale: a re-pull or a Collector send can change what the tooltip says while a translator's
Japanese still describes the old effect. This report lists each such line whose winning Japanese is not
ruled reject, with who wrote it: a machine line is drafted again from the new English, a hand-written one is
reviewed (keep, correct, or reject and redraft). Items whose stats come from a random roll change English
with each send, so they show up here often.

    python -m wfj.dev.tooltip_english_changed --base origin/main
"""

from __future__ import annotations

import argparse
import json
import subprocess
import sys
from pathlib import Path
from typing import Any

from wfj.core import decisions
from wfj.io.jsonl_store import Store
from wfj.paths import data_root

TYPES = ("item", "spell")
FIELDS = ("description", "aura")


def english_at(repo: Path, rev: str, type_: str) -> dict[tuple[Any, str], str]:
    """(id, field) → English of one type's English files at a git revision."""
    folder = f"data/english/{type_}"
    names = subprocess.run(["git", "-C", str(repo), "ls-tree", "-r", "--name-only", rev, folder],
                           capture_output=True, text=True, check=True).stdout.split()
    out: dict[tuple[Any, str], str] = {}
    for name in names:
        if not name.endswith(".jsonl"):
            continue
        text = subprocess.run(["git", "-C", str(repo), "show", f"{rev}:{name}"],
                              capture_output=True, text=True, check=True).stdout
        for raw in text.splitlines():
            if raw.startswith("{"):
                row = json.loads(raw)
                out[(row["id"], row["field"])] = row["en"]
    return out


def changed(before: dict[tuple[Any, str], str], now: list[dict[str, Any]],
            lines: list[dict[str, Any]]) -> list[tuple[Any, str, str, str, str]]:
    """(id, field, English before, English now, winner's source) for each line whose English changed and whose
    winning Japanese is not ruled reject (an accept given for the old English says nothing about the new)."""
    current = {(r["id"], r["field"]): r["en"] for r in now}
    out = []
    for line in lines:
        k = (line["id"], line["field"])
        if line["field"] not in FIELDS or k not in before or k not in current or before[k] == current[k]:
            continue
        if not decisions.is_rejected(line):
            out.append((*k, before[k], current[k], line["provenance"].get("source", "")))
    return out


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(prog="wfj.dev.tooltip_english_changed", description=__doc__.split("\n\n")[0])
    ap.add_argument("--base", default="origin/main", help="the revision to compare the English with")
    a = ap.parse_args(argv)
    root = data_root()
    found = 0
    for type_ in TYPES:
        try:
            base = english_at(root.parent, a.base, type_)
        except subprocess.CalledProcessError as e:
            print(f"tooltip_english_changed: cannot read {a.base}: {e.stderr.strip()}", file=sys.stderr)
            return 1
        rows = changed(base, Store(root, english=True).load(type_), Store(root).load(type_))
        for id_, field, was, now, source in rows:
            print(f"{type_} {id_} {field} ({source})\n  was: {was}\n  now: {now}")
        found += len(rows)
    print(f"item and spell lines whose English changed since {a.base}: {found}"
          " (machine: draft again; hand-written: review)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
