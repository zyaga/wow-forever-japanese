"""The report of hand-written item and spell lines whose English changed (pipeline/wfj/dev/hand_written_changed.py)."""

from __future__ import annotations

from wfj.dev.hand_written_changed import changed

HUMAN = {"class": "human", "source": "ctjt@1"}
MACHINE = {"class": "machine", "source": "draft-x-sg12@2026-01-01"}


def _line(id_, field="description", prov=HUMAN, **extra):
    return {"id": id_, "field": field, "ja": "x", "provenance": prov, **extra}


def test_a_hand_written_line_under_changed_english_is_listed():
    before = {(1, "description"): "Equip: Increased Defense +3 (+0.12% Crit Avoid, Avoid)."}
    now = [{"id": 1, "field": "description", "en": "Equip: Increased Defense +3."}]
    assert changed(before, now, [_line(1)]) == [
        (1, "description", before[(1, "description")], "Equip: Increased Defense +3.", "ctjt@1")
    ]


def test_unchanged_english_machine_lines_ruled_lines_and_names_are_left_out():
    before = {(1, "description"): "A.", (2, "description"): "B.", (3, "description"): "C.", (4, "name"): "D"}
    now = [{"id": 1, "field": "description", "en": "A."}, {"id": 2, "field": "description", "en": "B2."},
           {"id": 3, "field": "description", "en": "C2."}, {"id": 4, "field": "name", "en": "D2"}]
    lines = [_line(1), _line(2, prov=MACHINE), _line(3, ruling={"ruling": "reject"}), _line(4, field="name")]
    assert changed(before, now, lines) == []


def test_an_accept_given_for_the_old_english_still_lists_the_change():
    before = {(6, "description"): "Old."}
    now = [{"id": 6, "field": "description", "en": "New."}]
    lines = [_line(6, ruling={"ruling": "accept"})]
    assert [r[0] for r in changed(before, now, lines)] == [6]


def test_a_line_new_since_the_base_is_not_a_change():
    now = [{"id": 5, "field": "aura", "en": "New."}]
    assert changed({}, now, [_line(5, field="aura")]) == []
