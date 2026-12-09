"""The go for a run on Modal's paid cards.

Every Modal run costs money, so none starts on its own: a command that would read or time voice lines on
Modal (`qwen_modal.py`, `align_modal.py`, `wfj voice generate --remote`) first asks `refusal()`, and stops
when it returns a message. The go is `WFJ_MODAL_GO=1` in the environment, which the Makefile sets only when
the command line says `VOICE_GO=1` (and clears otherwise). Stdlib only: the Modal scripts import it on this
machine, never on the cards.
"""

from __future__ import annotations

import os

ENV = "WFJ_MODAL_GO"


def has_go(environ: dict[str, str] | None = None) -> bool:
    """Whether the run was started with the go."""
    return (os.environ if environ is None else environ).get(ENV) == "1"


def refusal(what: str, lines: int, environ: dict[str, str] | None = None) -> str | None:
    """None when the run may start; otherwise the message to print, saying what was not started and how to
    start it once its cost is agreed."""
    if lines <= 0 or has_go(environ):
        return None
    return (
        f"{what}: {lines} line(s) would run on Modal's paid cards; not started. State the lines, characters "
        f"and cost, wait for the maintainer's go, then run the command again with VOICE_GO=1 "
        f"({ENV}=1 when calling the script directly)."
    )
