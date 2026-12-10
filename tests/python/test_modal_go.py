"""No Modal run starts without an explicit go (pipeline/wfj/io/modal_go.py)."""

from __future__ import annotations

import re
import subprocess
from pathlib import Path

from wfj.io import modal_go

ROOT = Path(__file__).resolve().parents[2]


def test_a_run_without_the_go_is_refused():
    msg = modal_go.refusal("voice generate", 310, environ={})
    assert msg is not None and "310 line(s)" in msg and "VOICE_GO=1" in msg


def test_any_other_value_is_no_go():
    for value in ("", "0", "yes", "true", " 1"):
        assert modal_go.refusal("align_modal", 5, environ={modal_go.ENV: value}) is not None, value


def test_the_go_lets_a_run_start():
    assert modal_go.refusal("qwen_modal", 310, environ={modal_go.ENV: "1"}) is None


def test_nothing_to_run_needs_no_go():
    assert modal_go.refusal("qwen_modal", 0, environ={}) is None


def _exported(*args: str, env: dict[str, str] | None = None) -> str:
    r = subprocess.run(
        ["make", "-s", "-C", str(ROOT), "-f", "Makefile", "-f", "-", "show-go", *args],
        input="show-go:\n\t@printf '%s' \"$$WFJ_MODAL_GO\"\n",
        capture_output=True, text=True, check=True, env=env,
    )
    return r.stdout


def test_the_makefile_gives_the_go_only_from_voice_go():
    import os

    assert _exported("VOICE_GO=1") == "1"
    assert _exported() == ""
    assert _exported("VOICE_GO=yes") == ""
    # a variable left in the shell opens nothing
    assert _exported(env={**os.environ, "WFJ_MODAL_GO": "1"}) == ""
    assert _exported(env={**os.environ, "VOICE_GO": "1"}) == ""
    assert _exported("WFJ_MODAL_GO=1") == ""


def test_both_modal_scripts_ask_before_any_run():
    for name, first_send in (("qwen_modal.py", "_read_and_time(a"), ("align_modal.py", "upload(jobs")):
        text = (ROOT / "pipeline/wfj/io" / name).read_text(encoding="utf-8")
        main = text[text.index("def main("):]
        assert main.index("_no_go(" if "align" in name else "modal_go.refusal(") < main.index(first_send), name


def test_voice_time_asks_before_the_modal_script():
    text = (ROOT / "pipeline/wfj/cmd/voice_time.py").read_text(encoding="utf-8")
    models = text[text.index("def run_models("):]
    assert models.index('modal_go.refusal("voice time"') < models.index("align_modal.py")


def _recipe(target: str) -> str:
    lines = (ROOT / "Makefile").read_text(encoding="utf-8").splitlines()
    start = next(i for i, line in enumerate(lines) if line.startswith(f"{target}:"))
    body = [lines[start]]
    for line in lines[start + 1:]:
        if not line.startswith("\t"):
            break
        body.append(line)
    return "\n".join(body)


def test_no_import_or_report_step_runs_the_voice_step():
    targets = [line.split(":", 1)[0] for line in (ROOT / "Makefile").read_text(encoding="utf-8").splitlines()
               if line.startswith(("import", "report-", "collector-")) and ":" in line and "=" not in line.split(":", 1)[0]]
    assert "import-draft" in targets and "report-apply" in targets
    for target in targets:
        recipe = _recipe(target)
        for reaches_modal in ("voice-generate", "voice generate", "voice-run", "voice-time", "qwen_modal", "align_modal",
                              "--modal"):
            assert reaches_modal not in recipe, (target, reaches_modal)
        # the bare `voice` target chains the voice step too
        assert not re.search(r"\$\(MAKE\)[^\n]*\svoice(\s|$)", recipe), target
