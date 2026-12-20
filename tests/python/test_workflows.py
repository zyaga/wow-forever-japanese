"""The GitHub workflows are safe in a public repo and the release is one run (docs/operations/release.md).

Checked as text (stdlib only, no YAML parser), over every file in .github/workflows/, so a new workflow meets the
same bar: read-only token by default, the release job alone may write, the CurseForge token reaches one step,
every third-party action is pinned to a commit, and no event data is spliced into a script.
"""

import re
import subprocess
from pathlib import Path

import pytest

WORKFLOWS = ".github/workflows"
PINNED = re.compile(r"^[\w.-]+/[\w./-]+@[0-9a-f]{40} # v\d+(\.\d+)*$")


def _workflows(root: Path) -> dict[str, str]:
    files = sorted((root / WORKFLOWS).glob("*.y*ml"))
    assert files
    return {f.name: f.read_text(encoding="utf-8") for f in files}


def _block(text: str, key: str, indent: int = 0) -> str:
    """The lines under `key:` at `indent`, up to the next key at that indent."""
    pad = " " * indent
    m = re.search(rf"(?m)^{pad}{re.escape(key)}:.*\n((?:(?:{pad} .*)?\n)*)", text)
    assert m, key
    return m.group(1)


def _keys(block: str, indent: int) -> list[str]:
    return re.findall(rf"(?m)^ {{{indent}}}([\w-]+):", block)


def _run_scripts(text: str) -> list[str]:
    scripts = []
    for m in re.finditer(r"(?m)^( +)(?:- )?run: (.*)\n", text):
        indent, first = len(m.group(1)), m.group(2)
        if first.startswith(("|", ">")):
            body = re.match(rf"((?:(?: {{{indent + 1},}}.*)?\n)*)", text[m.end():]).group(1)
            scripts.append(body)
        else:
            scripts.append(first)
    return scripts


def _steps(job: str) -> list[str]:
    body = job.split("    steps:\n", 1)[1]
    return ["      - " + s for s in re.split(r"(?m)^      - ", body) if s.strip()]


def _step_named(job: str, name: str) -> tuple[int, str]:
    found = [(i, s) for i, s in enumerate(_steps(job)) if f"name: {name}\n" in s]
    assert len(found) == 1, name
    return found[0]


# ── every workflow ────────────────────────────────────────────────────────────


def test_every_workflow_defaults_to_a_read_only_token(root):
    for name, text in _workflows(root).items():
        assert re.search(r"(?m)^permissions:\n  contents: read\n(?!  )", text), name
        assert "write-all" not in text and "read-all" not in text, name


# workflow → its one job that may write issues
ISSUE_WRITERS = {"report-check.yml": "check", "collector-check.yml": "check", "labels.yml": "sync"}


def test_only_the_release_job_can_write(root):
    for name, text in _workflows(root).items():
        writes = re.findall(r"(?m)^ +[\w-]+: write\b.*$", text)
        if name == "release.yml":
            # the addon release (commit, tag, GitHub release) and the voice release (its GitHub release)
            jobs = [_block(text, "release", 2), _block(text, "voice", 2)]
            assert writes == [w for job in jobs for w in re.findall(r"(?m)^ +[\w-]+: write\b.*$", job)], name
            assert [w.split("#")[0].strip() for w in writes] == ["contents: write", "contents: write"]
        elif name in ISSUE_WRITERS:
            # the fix-report check (ADR-045) and the collector-send check (ADR-056) comment on and label the issue
            # they read; the labels sync (ADR-070) creates the listed labels. Their one job may write issues, and
            # nothing else
            job = _block(text, ISSUE_WRITERS[name], 2)
            assert writes == [w for w in re.findall(r"(?m)^ +[\w-]+: write\b.*$", job)], name
            assert [w.split("#")[0].strip() for w in writes] == ["issues: write"]
        else:
            assert writes == [], name


def test_every_job_that_runs_on_a_runner_has_a_time_limit(root):
    for name, text in _workflows(root).items():
        for job in re.findall(r"(?m)^  ([\w-]+):\n((?:    .*\n|\n)+)", text.split("\njobs:\n", 1)[1]):
            if "runs-on:" in job[1]:  # a job that calls another workflow has that workflow's limit
                assert re.search(r"(?m)^    timeout-minutes: \d+$", job[1]), f"{name}: {job[0]}"


def test_pull_request_checks_keep_no_token_and_cancel_only_their_own_older_run(root):
    text = _workflows(root)["pr.yml"]
    # every job checks the code out and none keeps the token
    assert text.count("persist-credentials: false") == text.count("uses: actions/checkout@") == 8
    # a push to main or a release has no pull request number: its group is its own run, never cancelled
    assert "group: pr-${{ github.event.pull_request.number || github.run_id }}\n  cancel-in-progress: true" in text


def test_an_edit_of_the_pull_request_text_runs_nothing(root):
    """A run started by editing a title or body skipped the code checks, and on the pull request page those
    skipped checks stood in front of the failed run of the last push. Only a push (or opening the pull
    request) runs the checks, so the result shown is always the code's."""
    text = _workflows(root)["pr.yml"]
    validate, lua, job = _block(text, "validate", 2), _block(text, "lua", 2), _block(text, "text", 2)
    assert "    types: [opened, synchronize, reopened]\n" in text
    assert "edited" not in text
    assert "github.event.action" not in validate + lua
    assert "if: github.event_name == 'pull_request'" in job
    assert "python -m wfj public-check pr" in job and "public-check pr" not in validate + lua
    assert "pip install" not in job and "pip install" not in lua


def test_each_check_runs_in_a_job_of_its_own_and_each_suite_on_several_machines(root):
    """The wait for a pull request is the slowest single job, not the sum: the data check, lint and the two
    suites run beside each other, each suite's test files are dealt out over several machines, and the
    coverage floor of a suite is checked once, over the counts of all its machines."""
    text = _workflows(root)["pr.yml"]
    names = ["validate", "lint", "python", "anki-oldest", "python-coverage", "lua", "lua-coverage", "text"]
    assert _keys(_block(text, "jobs"), 2) == names
    job = {name: _block(text, name, 2) for name in names}
    # the Anki add-on's real-collection tests, which the suite skips without Anki, on the oldest Anki it allows
    assert '"aqt[qt6]==23.10.1"' in job["anki-oldest"] and "uv venv --python 3.9" in job["anki-oldest"]
    assert "test_anki_real.py" in job["anki-oldest"] and "ANKI_PYTHON:" in job["anki-oldest"]
    assert "make validate" in job["validate"] and "make lint" not in job["validate"]
    assert "run: make lint LUA=lua\n" in job["lint"]
    for suite, run, report in (("python", "make coverage-py-run", "make coverage-py-report"),
                               ("lua", "make coverage-lua-run", "make coverage-lua-report LUA=lua")):
        tests, floor = job[suite], job[f"{suite}-coverage"]
        assert "shard: [1, 2, 3, 4]" in tests and "fail-fast: false" in tests and run in tests
        assert "actions/upload-artifact@" in tests and "report" not in tests
        assert f"needs: {suite}\n" in floor and "actions/download-artifact@" in floor
        assert f"run: {report}\n" in floor and run not in floor
    # the share a machine runs is the whole suite split by its matrix value, the same count on both sides
    assert "WFJ_SHARD: ${{ matrix.shard }}/4" in job["python"] and 'SHARD="$SHARD/4"' in job["lua"]


def test_workflows_agree_on_one_python_version(root):
    versions = set()
    for text in _workflows(root).values():
        versions |= set(re.findall(r'(?m)^ +python-version: "([\d.]+)"$', text))
    assert versions == {"3.14"}


def test_no_workflow_runs_untrusted_code_with_secrets(root):
    for name, text in _workflows(root).items():
        assert "pull_request_target" not in text, name
        assert "workflow_run" not in text, name


def _actions(root: Path) -> dict[str, str]:
    """The repository's own composite actions, held to the same pins as the workflows."""
    return {str(f.relative_to(root)): f.read_text(encoding="utf-8")
            for f in sorted((root / ".github/actions").glob("*/action.yml"))}


def test_every_third_party_action_is_pinned_to_a_commit(root):
    uses = []
    for name, text in {**_workflows(root), **_actions(root)}.items():
        for ref in re.findall(r"(?m)^ +(?:- )?uses: (.*)$", text):
            uses.append(ref)
            if not ref.startswith("./"):
                assert PINNED.match(ref), f"{name}: {ref}"
    assert len(uses) >= 10
    assert any(ref.startswith("./.github/actions/") for ref in uses)


def test_no_expression_is_spliced_into_a_run_script(root):
    for name, text in {**_workflows(root), **_actions(root)}.items():
        scripts = _run_scripts(text)
        assert scripts, name
        for script in scripts:
            assert "${{" not in script, f"{name}: {script}"


def test_the_curseforge_token_reaches_the_publish_step_only(root):
    for name, text in _workflows(root).items():
        if name != "release.yml":
            assert "CF_API_KEY" not in text, name
    text = _workflows(root)["release.yml"]
    uses = re.findall(r"secrets\.CF_API_KEY[^}]*}}", text)
    assert uses == ["secrets.CF_API_KEY != '' }}", "secrets.CF_API_KEY }}", "secrets.CF_API_KEY }}"]
    _, publish = _step_named(_block(text, "release", 2), "Publish to CurseForge and GitHub")
    assert "CF_API_KEY: ${{ secrets.CF_API_KEY }}" in publish
    _, voice = _step_named(_block(text, "voice", 2), "Release the changed voice packs")
    assert "CF_API_KEY: ${{ secrets.CF_API_KEY }}" in voice
    assert "CF_TOKEN_SET: ${{ secrets.CF_API_KEY != '' }}" in _block(text, "plan", 2)


def test_no_workflow_releases_on_a_tag_push(root):
    for name, text in _workflows(root).items():
        on = _block(text, "on")
        assert "tags" not in on, name


# ── the release: one run ──────────────────────────────────────────────────────


@pytest.fixture
def release(root) -> str:
    return _workflows(root)["release.yml"]


def test_release_has_one_trigger_with_two_optional_inputs(release):
    on = _block(release, "on")
    assert _keys(on, 2) == ["workflow_dispatch"]
    inputs = _block(on, "inputs", 4)
    assert _keys(inputs, 6) == ["version", "voice_packs"]
    assert inputs.count("required: false") == 2 and inputs.count('default: ""') == 2


def test_voice_packs_only_uploads_those_packs_to_curseforge_and_skips_the_addon(release):
    """A new pack's first file: CurseForge reviews a project only once a file is up."""
    addon = _block(release, "release", 2)
    assert "if: needs.plan.outputs.addon == 'true' && inputs.voice_packs == ''\n" in addon
    voice = _block(release, "voice", 2)
    _, inputs = _step_named(voice, "Did the voice inputs change")
    assert 'if [ -n "$PACKS" ]; then echo "changed=true"' in inputs and "PACKS: ${{ inputs.voice_packs }}" in inputs
    _, run = _step_named(voice, "Release the changed voice packs")
    assert '${PACKS:+--curseforge-only --only "$PACKS"}' in run and "PACKS: ${{ inputs.voice_packs }}" in run


def test_release_runs_one_at_a_time(release):
    assert "concurrency:\n  group: release\n  cancel-in-progress: false\n" in release


def test_release_jobs_plan_then_validate_then_release_then_voice(release):
    jobs = _block(release, "jobs")
    assert _keys(jobs, 2) == ["plan", "validate", "release", "voice"]
    validate = _block(release, "validate", 2)
    assert "uses: ./.github/workflows/pr.yml\n" in validate and "needs: plan\n" in validate
    addon = _block(release, "release", 2)
    assert "needs: [plan, validate]\n" in addon
    assert "if: needs.plan.outputs.addon == 'true' && inputs.voice_packs == ''\n" in addon  # nothing under Unreleased
    assert "wfj release next-version --allow-empty" in _block(release, "plan", 2)
    voice = _block(release, "voice", 2)
    assert "needs: [plan, validate, release]\n" in voice
    # after the checks pass, and after the addon or when there was none; never when the addon release failed
    assert ("if: always() && needs.plan.result == 'success' && needs.validate.result == 'success' && "
            "(needs.release.result == 'success' || needs.release.result == 'skipped')\n") in voice


def test_the_voice_job_builds_from_the_pinned_audio_with_a_read_only_key(root, release):
    voice = _block(release, "voice", 2)
    _, pin = _step_named(voice, "The audio commit the text pins")
    assert "pipeline/voice-audio-commit.txt" in pin
    i, audio = _step_named(voice, "Check out the pinned audio")
    assert "repository: zyaga/wow-forever-japanese-voice-2" in audio and "ref: ${{ steps.pin.outputs.sha }}" in audio
    assert "path: build/voice" in audio and "persist-credentials: false" in audio
    assert "persist-credentials: false" in _steps(voice)[0]
    # the deploy key reaches the audio checkout alone
    assert re.findall(r"secrets\.VOICE_REPO\w*[^}]*}}", release) == ["secrets.VOICE_REPO_2_KEY }}"]
    assert "ssh-key: ${{ secrets.VOICE_REPO_2_KEY }}" in audio
    for name, text in _workflows(root).items():
        if name != "release.yml":
            assert "VOICE_REPO" not in text, name
    j, run = _step_named(voice, "Release the changed voice packs")
    assert j > i and "run: wfj voice release --store ../build/voice" in run
    assert "GH_TOKEN: ${{ github.token }}" in run


def test_the_voice_job_skips_when_no_voice_input_changed(release):
    """An addon-only release neither checks out the audio nor needs the deploy key."""
    voice = _block(release, "voice", 2)
    k, inputs = _step_named(voice, "Did the voice inputs change")
    assert "wfj voice inputs" in inputs and "$GITHUB_OUTPUT" in inputs
    assert "secrets." not in inputs
    for name in ("The audio commit the text pins", "Check out the pinned audio", "Release the changed voice packs"):
        i, step = _step_named(voice, name)
        assert i > k and "if: steps.inputs.outputs.changed == 'true'" in step, name


def test_release_refuses_before_anything_else(release):
    plan = _steps(_block(release, "plan", 2))
    assert "if: github.ref != 'refs/heads/main'" in plan[0] and "exit 1" in plan[0]
    assert "if: env.CF_TOKEN_SET != 'true'" in plan[1] and "exit 1" in plan[1]
    nxt = next(i for i, s in enumerate(plan) if "wfj release next-version" in s)
    assert "$GITHUB_OUTPUT" in plan[nxt] and nxt == len(plan) - 2  # then only the resume guard


def test_release_pushes_only_after_the_zip_is_checked(release):
    job = _block(release, "release", 2)
    order = [_step_named(job, n)[0] for n in (
        "Changelog, commit and tag", "Build", "Check the zip", "Put the word data folder back for the second pass",
        "Zip again as the publish step does", "Check the second zip", "Push the changelog commit and tag",
        "Put the word data folder back for the publish pass", "Publish to CurseForge and GitHub", "Summary")]
    assert order == sorted(order)
    _, build = _step_named(job, "Build")
    _, publish = _step_named(job, "Publish to CurseForge and GitHub")
    assert "args: -d # build only" in build
    assert "args: -c -o\n" in publish  # zips the checked package folder, no fresh copy
    _, check = _step_named(job, "Check the zip")
    assert "wfj package-check" in check
    _, push = _step_named(job, "Push the changelog commit and tag")
    assert 'push --atomic origin "HEAD:refs/heads/main" "refs/tags/v$VERSION"' in push
    # everything before the push happens on the runner only
    steps = _steps(job)
    for step in steps[: steps.index(push)]:
        assert "git push" not in step and "secrets." not in step


def test_the_zip_that_goes_up_is_made_the_way_the_checked_one_was(release):
    """The packager zips a moved folder only in the pass that moves it, so each pass after the first starts with the
    word data folder back at its source, and the publish pass is rehearsed and checked before the push."""
    job = _block(release, "release", 2)
    steps = _steps(job)
    restage = "run: .github/scripts/restage-package.sh .release\n"
    passes = (("Put the word data folder back for the second pass", "Zip again as the publish step does"),
              ("Put the word data folder back for the publish pass", "Publish to CurseForge and GitHub"))
    for put_back, packager in passes:
        i, step = _step_named(job, put_back)
        assert restage in step
        assert f"name: {packager}\n" in steps[i + 1]  # nothing between the folder going back and the pass
    _, second = _step_named(job, "Zip again as the publish step does")
    _, publish = _step_named(job, "Publish to CurseForge and GitHub")
    assert "args: -c -o -d # no fresh copy, no upload\n" in second and "args: -c -o\n" in publish
    assert "wfj package-check" in _step_named(job, "Check the second zip")[1]
    # a published zip that fails the check fails the run
    _, summary = _step_named(job, "Summary")
    assert "|| published=bad" in summary and "exit 1" in summary


def test_restage_puts_the_word_data_folder_back_at_its_source(root, tmp_path):
    script = root / ".github" / "scripts" / "restage-package.sh"
    release = tmp_path / ".release"
    (release / "WoWForeverJapanese").mkdir(parents=True)
    words = release / "WoWForeverJapanese_Words"
    (words / "Data").mkdir(parents=True)
    (words / "Data" / "a.lua").write_text("x", encoding="utf-8")
    command = ["bash", str(script), str(release)]
    assert subprocess.run(command, check=False, capture_output=True).returncode == 0
    assert not words.exists()
    back = release / "WoWForeverJapanese" / "addon" / "WoWForeverJapanese_Words"
    assert (back / "Data" / "a.lua").read_text(encoding="utf-8") == "x"
    # nothing to put back: refused, so a pass never zips the main folder alone unnoticed
    again = subprocess.run(command, check=False, capture_output=True, text=True)
    assert again.returncode == 1 and "is missing" in again.stderr


def test_the_local_rehearsal_makes_the_second_zip_too(root):
    makefile = (root / "Makefile").read_text(encoding="utf-8")
    recipe = re.search(r"(?m)^package:.*\n((?:\t.*\n)+)", makefile).group(1)
    i = recipe.index("restage-package.sh .release")
    assert "-c -o -d" in recipe[i:] and recipe.count("wfj package-check") == 2
    assert recipe.rindex("wfj package-check") > recipe.index("-c -o -d")


def test_a_resumed_release_skips_the_commit_tag_and_push(release):
    job = _block(release, "release", 2)
    for name in ("Changelog, commit and tag", "Push the changelog commit and tag"):
        assert "if: env.RESUME != 'true'" in _step_named(job, name)[1]
    assert "if: env.RESUME == 'true'" in _step_named(job, "Notes of the release being resumed")[1]


def test_release_workflow_and_makefile_share_the_packager_pin(root, release):
    shas = set(re.findall(r"BigWigsMods/packager@([0-9a-f]{40})", release))
    assert len(shas) == 1
    makefile = (root / "Makefile").read_text(encoding="utf-8")
    assert f"PACKAGER_SHA  := {shas.pop()}" in makefile


def test_make_release_starts_the_workflow_and_follows_it(root):
    makefile = (root / "Makefile").read_text(encoding="utf-8")
    recipe = re.search(r"(?m)^release:.*\n((?:\t.*\n)+)", makefile).group(1)
    assert "gh workflow run release.yml --ref main" in recipe
    assert "gh run watch" in recipe and "--exit-status" in recipe


# ── pull requests ─────────────────────────────────────────────────────────────


def test_pr_checks_are_reusable_by_the_release(root):
    on = _block(_workflows(root)["pr.yml"], "on")
    assert _keys(on, 2) == ["pull_request", "push", "workflow_dispatch", "workflow_call"]


def test_changelog_gate_and_data_delta_run_on_pull_requests_only(root):
    text = _workflows(root)["pr.yml"]
    _, gate = _step_named(text, "Changelog")
    assert "if: github.event_name == 'pull_request'" in gate
    assert 'wfj release changelog-gate --base "origin/$BASE_REF"' in gate
    _, delta = _step_named(text, "Data delta")
    assert "if: github.event_name == 'pull_request'" in delta
    assert 'changed=$(git diff --name-only "origin/$BASE_REF...HEAD" -- data/)' in delta
    assert 'if [ -n "$changed" ]; then' in delta and 'wfj stats --delta "origin/$BASE_REF" ||' in delta
    assert '>> "$GITHUB_STEP_SUMMARY"' in delta


def test_the_write_token_reaches_the_push_publish_and_add_on_steps_only(release):
    job = _block(release, "release", 2)
    assert "persist-credentials: false" in _steps(job)[0]
    holders = [s for s in _steps(job) if "secrets.GITHUB_TOKEN" in s]
    assert len(holders) == 3
    assert "name: Push the changelog commit and tag" in holders[0]
    assert "name: Publish to CurseForge and GitHub" in holders[1]
    # the third adds one more file to the release the step before made, and runs nothing but the repo's own
    # packer and the GitHub CLI
    assert "name: Add the Anki add-on to the GitHub release" in holders[2]
    ran = [line.strip() for line in holders[2].split("run: |")[1].split("env:")[0].splitlines() if line.strip()]
    assert [line.split()[0] for line in ran] == ["python", "gh"]


def test_a_resume_refuses_an_already_published_version(release):
    _, guard = _step_named(_block(release, "plan", 2), "Not already published")
    assert "if: steps.next.outputs.resume == 'true'" in guard
    assert 'gh release view "v$VERSION"' in guard and "exit 1" in guard


def test_a_published_zip_that_fails_the_check_fails_the_run_after_the_summary(release):
    """A bad file that is live must not read as a good release. The summary is written first, and a re-run
    uploads nothing twice: the plan job refuses a version whose GitHub release holds the zip."""
    _, summary = _step_named(_block(release, "release", 2), "Summary")
    assert "shopt -s nullglob" in summary
    assert "|| published=bad" in summary and '|| echo "::warning::' not in summary
    assert summary.index('>> "$GITHUB_STEP_SUMMARY"') < summary.index("exit 1")


def test_dependabot_watches_every_composite_action(root):
    """Dependabot's root github-actions entry reads .github/workflows only; an action pinned inside a composite
    action is watched only through an entry for that action's folder."""
    config = (root / ".github/dependabot.yml").read_text(encoding="utf-8")
    watched = re.findall(r"(?m)^  - package-ecosystem: github-actions\n    directory: (\S+)$", config)
    assert "/" in watched
    for folder in sorted(p.parent for p in (root / ".github/actions").glob("*/action.yml")):
        assert f"/{folder.relative_to(root)}" in watched, folder


# ── labels ────────────────────────────────────────────────────────────────────


def test_labels_sync_applies_the_list_on_every_push_to_main_and_on_demand(root):
    """A label the repository lacks silently stops a check: GitHub drops it from the form's issue. The sync puts
    every label in .github/labels.tsv back on each merge, and never deletes one."""
    text = _workflows(root)["labels.yml"]
    on = _block(text, "on")
    assert _keys(on, 2) == ["push", "workflow_dispatch"]
    assert "    branches: [main]\n" in on and "paths" not in on
    job = _block(text, "sync", 2)
    assert "group: labels\n  cancel-in-progress: false" in text
    assert "persist-credentials: false" in job
    script = "\n".join(_run_scripts(job))
    assert "done < .github/labels.tsv" in script
    assert 'gh label create "$name" --color "$color" --description "$description" --force' in script
    assert "gh label delete" not in text and "gh label edit" not in text and "--name" not in script


# ── the Discord post ──────────────────────────────────────────────────────────


def test_release_posts_to_discord_after_publish(root, release):
    job = _block(release, "release", 2)
    order = [_step_named(job, n)[0] for n in ("Publish to CurseForge and GitHub", "Announce in Discord", "Summary")]
    assert order == sorted(order)
    _, announce = _step_named(job, "Announce in Discord")
    assert "continue-on-error: true" in announce  # the zip is live by then: Discord never fails a release
    assert "DISCORD_WEBHOOK_URL: ${{ secrets.DISCORD_WEBHOOK_URL }}" in announce
    assert 'wfj announce --version "$VERSION" --notes .release-notes.md --media "docs/releases/$VERSION"' in announce
    assert '[ -z "$DISCORD_WEBHOOK_URL" ]' in announce and "::notice::" in announce  # no secret: a notice, no post
    _, changelog = _step_named(job, "Changelog, commit and tag")
    assert "--media docs/releases" in changelog and "-- CHANGELOG.md docs/releases" in changelog
    assert "DISCORD" not in _block(release, "plan", 2)
    for name, text in _workflows(root).items():
        if name not in ("release.yml", "discord-preview.yml"):
            assert "DISCORD" not in text, name


def test_preview_workflow_posts_the_next_release_to_the_test_webhook(root):
    text = _workflows(root)["discord-preview.yml"]
    assert _keys(_block(text, "on"), 2) == ["workflow_dispatch"]
    assert "permissions:\n  contents: read\n" in text
    jobs = _block(text, "jobs")
    assert _keys(jobs, 2) == ["preview"]
    (step,) = [s for s in _steps(_block(text, "preview", 2)) if "wfj announce" in s]
    assert "wfj announce --preview --media docs/releases/next" in step
    assert "DISCORD_WEBHOOK_URL: ${{ secrets.DISCORD_TEST_WEBHOOK_URL }}" in step
    assert "secrets.DISCORD_WEBHOOK_URL" not in text  # the live channel never gets a preview
    assert "if: github.ref != 'refs/heads/main'" in text
