# Runbook: validate, package, release

> How every pull request is checked, and how a release reaches CurseForge and GitHub in one action. Decision: [ADR-046](../adr/046-one-action-release.md) (with [ADR-006](../adr/006-git-repo-is-the-database.md), [ADR-008](../adr/008-generated-data-layout.md) and [ADR-034](../adr/034-forever-is-the-only-target.md)).

## Goal

A release is one action: start the **Release** workflow on `main`. The run checks everything, then releases what changed. The addon, when `## Unreleased` has lines: it writes the changelog, tags, builds and checks the zip, and publishes it to CurseForge and to a GitHub release. Then the voice packs whose audio changed, to their CurseForge projects and one voice GitHub release ([Voice over → Releasing the voice](voice.md#releasing-the-voice)). An addon release also announces itself in Discord, with its pictures and clip ([Release media and the Discord post](#release-media-and-the-discord-post)). No local tools, no hand-made tags, no second pull request.

## One-time setup

Done once by the maintainer, in this order.

| # | Step | Notes |
|---|---|---|
| 1 | Create the CurseForge project for the addon. | On the CurseForge website, as a World of Warcraft addon. Listing text: [CurseForge description](../curseforge.md). |
| 2 | Put the project's numeric id in the TOC: `## X-Curse-Project-ID:` in `addon/WoWForeverJapanese/WoWForeverJapanese.toc`. | A normal pull request. It touches `addon/`, so it adds a changelog line, e.g. under `### Changed`: `- Linked the addon to its CurseForge project.` Until the id is filled, every release stops at the package check, before anything is pushed. |
| 3 | Create a CurseForge API token and add it as the repository secret **`CF_API_KEY`**. | The token is made on the CurseForge author site, under your account's API tokens (the packager's README links the current page). Add it in GitHub under **Settings → Secrets and variables → Actions → New repository secret**. It is never written into the repo. Without it the run stops in its first job. |
| 4 | Once the repo is public: protect `main`, and allow the release's push. | In **Settings → Rules → Rulesets**, the ruleset that protects `main` needs a bypass that lets the Release workflow (GitHub Actions, pushing with the workflow's own token) push its changelog commit and tag to `main`. The exact bypass entry has to be confirmed when the repo goes public. Without it, the release fails at the push step, and nothing is published. |
| 4b | Once the repo is public: the settings that keep the checks meaningful. | In **Settings → Rules**, the `main` ruleset requires the `validate`, `lua` and `text` checks of `pr.yml` before a merge, so a red check blocks it. In **Settings → Actions**, require approval before workflows run on pull requests from forks. In **Settings → Code security**, turn on private vulnerability reporting, which `SECURITY.md` and the issue form's contact link point at; on a private repository that setting does not exist, so the links only work once the repo is public. |
| 4c | Give the release read access to the voice audio store: a read-only deploy key on `zyaga/wow-forever-japanese-voice-2`, its private half as the repository secret **`VOICE_REPO_2_KEY`**. | Only the voice job's audio checkout sees it. Without it the voice job fails at that checkout; the addon part of the run is already done by then. GitHub refuses one deploy key on two repositories, so the old store, `zyaga/wow-forever-japanese-voice` (read-only), keeps its own key in **`VOICE_REPO_KEY`**; leave it in place so reverting the switch still works ([ADR-091](../adr/091-voice-at-64-kbps-pack-parts-and-a-new-audio-store.md)). |
| 4d | Let the release announce itself: a Discord webhook of the announcements channel, its URL as the repository secret **`DISCORD_WEBHOOK_URL`**. | In Discord: **Server Settings → Integrations → Webhooks → New Webhook**, pick the announcements channel, copy its URL. Only the announce step sees it, and that step checks for itself whether it is set. Without it the release prints a notice and posts nothing; everything else releases as before ([Release media and the Discord post](#release-media-and-the-discord-post)). |
| 4e | A second webhook, of a private channel, as the repository secret **`DISCORD_TEST_WEBHOOK_URL`**. | Made the same way, on a channel only the maintainer reads. The **Discord preview** workflow posts there; the release never does. Without it the preview fails before checking anything out and nothing else is affected. |
| 5 | Optional: decide who can release. | Anyone with write access to the repo can run a workflow, so write access is the release permission. Keep it to the people who should publish. |

## Cutting a release

1. Check `CHANGELOG.md` on `main`: the lines under `## Unreleased` are what players will read. With none, the run releases no addon, only the voice packs that changed.
2. Start the run, either way:
   - GitHub: **Actions → Release → Run workflow**, branch `main`. Leave **Version** empty to use the [version rule](#versioning), or type one.
   - Terminal: `make release` (or `make release VERSION=x.y.z`). This needs the GitHub CLI (`gh`), signed in, with write access. It starts the same workflow on `main` and follows it until it ends.
   - **Voice packs only:** fill **Voice packs** with pack folders, comma-separated (or `make release PACKS=WoWForeverJapanese_VoiceLevels1to10Part2`). The run uploads only those packs to CurseForge, from GitHub's fast connection: no addon release, no GitHub release, nothing recorded, so the next full release uploads them again. Use it for a new pack's first file: CurseForge reviews a new project only once a file is up, and a pack this size times out from a home connection.
3. When it is green, the job summary shows the version, the zip's file count and SHA-256, the GitHub release link and the notes. The CurseForge file appears after CurseForge processes it.

Only one Release run happens at a time: a second one waits until the first ends (if a third is started meanwhile, GitHub cancels the waiting one). A run that waited checks out `main` as it was when it was started; if the first release moved `main`, it fails at the push, before publishing. Start releases one by one.

To run a release again, always start a **new** run (Run workflow, or `make release`). GitHub's **Re-run** buttons repeat the old run's commit and inputs: they fail safely, but never finish a release.

## What the run does

Four jobs, in order. Nothing leaves the runner until the zip has passed the package check.

| Job | Steps |
|---|---|
| **plan** | Fails unless it runs on `main`. Fails if the `CF_API_KEY` secret is not set (this job only learns whether it is set, never its value). Picks the version with `wfj release next-version --allow-empty`: with `## Unreleased` empty it reports no addon release (`addon=false`) and the release job is skipped; otherwise it fails if `CHANGELOG.md` is out of shape (below), if a released section differs from the one at the latest release tag, if a typed version is malformed, if it is not higher than the latest release, or if `docs/releases/next/en.md` or `docs/releases/next/ja.md` (the release post's short summary in each language) is missing or empty. When re-running a release whose publish failed, refuses if its GitHub release already holds the zip (CurseForge never replaces a file, so publishing again would upload a duplicate). |
| **validate** | Every pull-request check (`pr.yml`, reused), on `main`. |
| **release** | 1. On the runner only: `wfj release changelog` moves the `## Unreleased` lines under `## X.Y.Z - YYYY-MM-DD`, leaves an empty `## Unreleased`, writes this version's notes to `.release-notes.md`, and renames `docs/releases/next/` to `docs/releases/X.Y.Z/` when that folder exists (the release's media, below); commits `CHANGELOG.md` and `docs/releases/` as `github-actions[bot]`; makes the annotated tag `vX.Y.Z`. 2. Builds the zip with the BigWigsMods packager (build only), from `.pkgmeta` and the TOC; `## Version: @project-version@` becomes `vX.Y.Z`. 3. `wfj package-check` checks the zip (below). Then it makes the zip a second time, the way the publish step will (the packager again on the same folder, no fresh copy, no upload), and checks that one too: the packager adds the word data folder to a zip only in the pass that moves it, so before each pass after the first `.github/scripts/restage-package.sh` puts that folder back where `.pkgmeta` moves it from. Without that, the second zip holds the main folder alone (0.18.0 went out that way). 4. Pushes the commit and the tag together (`git push --atomic`): if `main` moved since the run started, the push fails and nothing is published. 5. Puts the word data folder back once more and runs the packager again on the folder it just checked (no fresh copy: the same files, byte for byte, zipped again as the second zip was), which zips it and uploads it to CurseForge (an alpha, beta or release file, from the tag name) and creates the GitHub release with the same zip and the version's notes (a pre-release for alpha and beta). This is the only step that sees the CurseForge token; the write token is only given to the push, this step and the Anki add-on step after it. 6. **Add the Anki add-on to the GitHub release**: `anki-addon/tools/package.py` builds `WoWForeverJapanese.ankiaddon` from the tagged tree with this version in its manifest, and `gh release upload` adds it to the release `vX.Y.Z` ([Anki add-on](#the-anki-add-on)). The zip is already live, so this step is `continue-on-error`. 7. **Announce in Discord**, only when the `DISCORD_WEBHOOK_URL` secret is set: `wfj announce` posts the version, the notes and the media of `docs/releases/X.Y.Z/` to the webhook. The zip is already live, so this step is `continue-on-error`: a Discord problem is a warning in the run, never a failed release. Without the secret a notice says the release was not announced. A resumed release posts too, since its first run never got this far. 8. Checks the zip once more and writes the job summary. A failure here fails the run: the file is already live, so the fix is a new version, and a re-run uploads nothing twice (the plan job refuses it). |
| **voice** | Runs after the release job, or when it was skipped; never when the checks or the addon release failed. First it compares a fingerprint of everything the packs are built from (the audio pin, the pack table, the voice data and the Japanese it speaks, the pack code, the addon's interface) with the one the last voice release recorded; when they match, as on a release of the addon alone, it stops there, without the audio checkout or the deploy key. Otherwise it reads the audio commit the text pins (`pipeline/voice-audio-commit.txt`), checks out that commit of `zyaga/wow-forever-japanese-voice-2` into `build/voice` with the read-only deploy key (`VOICE_REPO_2_KEY`), and runs `wfj voice release`: it builds every pack, uploads to CurseForge only the packs whose content changed since the latest voice GitHub release (and the Voice entry when the set of packs changed), and makes one voice GitHub release, a draft until every upload is recorded on it, so re-running a failed run uploads nothing twice. Nothing is uploaded to CurseForge when no pack changed; when only the pack code changed, the new fingerprint is recorded on the last voice release so the next addon release skips again. It may write only the voice GitHub release; the CurseForge token reaches its release step alone. |

The zip is `WoWForeverJapanese-vX.Y.Z-forever.zip`. Inside are two folders: `WoWForeverJapanese/`, the files of `addon/WoWForeverJapanese/` plus `LICENSE` and `ATTRIBUTION.md`; and `WoWForeverJapanese_Words/`, the files of `addon/WoWForeverJapanese_Words/`, the word data the addon loads on demand ([ADR-119](../adr/119-the-word-data-loads-on-demand.md)). `.pkgmeta` lifts both to the top of the package with two `move-folders` entries, and the packager stamps the version into both TOCs. A player installs both folders; the addon still works without the second, with no word cards. The packager uploads it under the Forever game version, which it reads from the TOC's `## Interface`. The addon targets Forever only and is never published under another game version.

**The package check** (`wfj package-check <zip> --version X.Y.Z`) fails, naming the path or field, when:
- the zip has a top-level entry other than `WoWForeverJapanese/` and `WoWForeverJapanese_Words/`;
- it holds a file that is not a tracked file of `addon/WoWForeverJapanese/` or `addon/WoWForeverJapanese_Words/` (dotfiles such as `.gitkeep` never ship), `LICENSE` or `ATTRIBUTION.md`, or lacks one of them;
- a file either TOC lists is missing, or either TOC is missing;
- either TOC's `## Version` is not `vX.Y.Z`;
- `## X-Curse-Project-ID` is not a number;
- the main TOC has a `## Dependencies`, `## RequiredDeps`, `## OptionalDeps` or other `## Dep…` line;
- the word data TOC lacks `## LoadOnDemand: 1`, or has any dependency line but its one `## Dependencies: WoWForeverJapanese`.

The release commit is pushed with the workflow's token, so it does not start the other workflows again.

## Versioning

Versions follow [Semantic Versioning](https://semver.org/). Allowed forms: `X.Y.Z`, `X.Y.Z-alpha.N`, `X.Y.Z-beta.N`. With the Version field empty, the next version is:

| Latest release tag | Next version |
|---|---|
| none | `0.1.0-alpha.1` |
| a pre-release, e.g. `0.1.0-alpha.3` | the same base, N + 1: `0.1.0-alpha.4` |
| a release, and `## Unreleased` has a `### Breaking` line | next major: `2.0.0` after `1.4.2` |
| a release, and `## Unreleased` has an `### Added` line | next minor: `1.5.0` after `1.4.2` |
| a release, otherwise | next patch: `1.4.3` after `1.4.2` |

The addon ships as **alpha** until the maintainer decides otherwise. Leaving alpha (to beta, or to a full release) is done by typing the version, e.g. `0.1.0-beta.1` or `1.0.0`; after that the rule counts on from it. A typed version must be higher than the latest release.

What the groups mean for players: **Breaking** is a change that resets their settings or stops an old setting or saved data from working; **Added** is something new; **Changed**, **Fixed** and **Removed** are the rest.

## Writing changelog lines

`CHANGELOG.md` is the only source of release notes: the run publishes a version's section as the CurseForge changelog and the GitHub release text.

- Every pull request that changes `addon/` or `data/` (moving a file out of them counts) adds at least one line under `## Unreleased`, in the right group (`### Added`, `### Changed`, `### Fixed`, `### Removed`, `### Breaking`). Add the group heading if it is not there yet.
- Each line is a `- ` entry under a group heading; a long entry may continue on indented lines. Released sections are headed `## X.Y.Z - YYYY-MM-DD` (a hyphen), written by the release run.
- Write for players: what they will see in the game, in plain words. Not how it was built.
- No local file paths, and nothing the private rules of `wfj public-check` name.
- Never edit a released section.

The **Changelog** check on every pull request (`wfj release changelog-gate`) enforces the shape, the line for `addon/` and `data/` changes, released sections staying as they were (compared at the point the pull request branched from), and no ticket ids or local paths. Writing for players is up to the author and the reviewer. Pull requests that only change docs, CI, tests or the pipeline need no line.

A pull request that branched before a release can still merge its line into the section that release wrote (git merges it without a conflict). The next release run catches it: it compares the released sections with those at the latest release tag and stops, naming the tag. Move the line back under `## Unreleased` in a pull request.

## Dry run

`make package` rehearses the next release on your machine. It clones the committed `HEAD` into `build/package-src`, cuts the changelog and tags there, runs the same pinned packager (downloaded once into `build/`), runs the package check, makes the publish step's second zip the same way the workflow does and checks that one too, and copies the zip to `build/`. Nothing is pushed or uploaded. Uncommitted changes are not included. It needs bash 4 or later (macOS: `brew install bash`) and takes a few minutes. It stops with "nothing to release" when `## Unreleased` is empty, when `docs/releases/next/ja.md` is missing, and at the package check while the TOC has no CurseForge project id. Details: [Local setup](local-setup.md).

## Release media and the Discord post

Every addon release posts itself to the project's Discord server, from the run that published the zip, with the same notes players read on CurseForge and GitHub. Decision: [ADR-072](../adr/072-the-release-announces-itself-in-discord.md).

**The post.** Two messages, one after the other. The first opens with one line of content, "WoW Forever Japanese X.Y.Z is out.", so the notification reads well. Then the media as Discord's own tiles at the top of the post, the clips first (each with its player) and the pictures after them. Under the tiles the English card, in the addon's gold: the title `WoW Forever Japanese X.Y.Z`, linked to the CurseForge files page, the short summary in `en.md` from the media folder as written, and a link to the full notes on the GitHub release. The second message is the Japanese card, `WoW Forever Japanese X.Y.Z（日本語）`, with the summary in `ja.md` and the same link. The post is the highlights, the most important first; the full changelog is what CurseForge and GitHub show. Each card has its own message because Discord allows 6000 characters of cards in one message and a card may hold 4096. A release with no pictures posts the cards alone. The release refuses to start without `en.md` and `ja.md` (the plan job), so both summaries are always there. The preview still runs without them and says so: with no `en.md` the English card shows the changelog lines as Discord markdown (cut at an entry with a link when they pass 4096 characters), and with no `ja.md` there is no Japanese card. A preview's link goes to the changelog on `main`, since its version has no release page yet.

**The media folder.** `docs/releases/next/` ([Release media](../releases/README.md)) holds what the next post carries. A feature worth showing off (decided when the work is planned; most changes are not) also adds its CurseForge gallery card here, and a short clip when it has one, in the same pull request; data, fixes and wording changes add no picture. Images may be `jpg`, `jpeg`, `png`, `webp` or `gif`; videos `mp4`, `webm` or `mov`. At most ten files, each under 20 MiB and 25 MiB together, with plain file names; the announce command refuses anything else, naming the file, before it sends. Beside them, `en.md` and `ja.md`: the post's summary in English and in Japanese, kept current by every pull request that adds a changelog line (the Changelog check fails a pull request that adds one without changing both files), as Discord markdown, four to six `- ` entries with the most important first, each at most 1500 characters (the announce command refuses a longer one). The two say the same things. The public text rule holds here as everywhere: the post is both languages. The release run renames `next/` to the version it cuts, in the same commit as the changelog, so each release's media stays in the repo under its number; the run refuses when a folder for that version already exists. Nothing in `docs/releases/` ships in the addon.

**The preview.** Before the first real post, and whenever the media or the wording is in doubt: **Actions → Discord preview → Run workflow**, branch `main`. It posts what the next release would look like (the version by the [version rule](#versioning), the lines under `## Unreleased`, the files in `next/`), with "Preview of the next release post." in front of the content line, to the private channel behind `DISCORD_TEST_WEBHOOK_URL`. Nothing is released, committed or changed. With `## Unreleased` empty the preview is headed `next` and has no notes.

**A local look.** `wfj announce --version X.Y.Z --notes PATH --media DIR --dry-run` prints the files it would attach and the payload as JSON, and sends nothing; `wfj announce --preview --media docs/releases/next --dry-run` does the same for the next release. The webhook URL is read from the `DISCORD_WEBHOOK_URL` environment variable and nowhere else: never an argument, never printed, never part of an error. An error carries Discord's status code and the start of its answer only.

## Every pull request

`.github/workflows/pr.yml` runs on every pull request, on pushes to `main`, by hand, and inside the Release run. Its token is read-only, and every third-party action is pinned to a full commit SHA (the version is in a comment next to it). Each check is a job of its own, and they all run beside each other ([ADR-099](../adr/099-the-checks-are-spread-over-several-machines.md)): `validate` (the data gate, steps 1 to 4), `lint`, `python` and `lua` (each test suite on four machines, with `python-coverage` and `lua-coverage` after them, step 5) and `text` (the pull request's wording; [Pull-request gates](../testing/strategy.md#continuous-integration)). The wait is the longest chain, not the jobs in a row.

1. Check out with full history (the base branch is needed), set up Python 3.14 with a pip cache keyed on `pipeline/pyproject.toml`, `pip install -e "pipeline[dev]"`.
2. Pull requests only: **Changelog** (`wfj release changelog-gate --base origin/<base>`, above), and **Data delta**: when the pull request changes `data/`, `wfj stats --delta origin/<base>` (what the English gained, lost or changed, and which lines moved status) is written to the run's job summary. A summary needs no write permission; a pull-request comment would, and pull requests from forks never get one.
3. The Lua toolchain, from the local composite action `.github/actions/lua-toolchain/action.yml` (every job but `python-coverage` and `text` runs the same action): PUC Lua 5.1 and luarocks with the rocks pinned in `.github/lua-rocks.txt`, restored from one cache whose key covers the runner image, the Lua and luarocks versions (the action's inputs, with defaults), the pin file, `.github/scripts/lua-rocks.sh` and the action file itself. A run with nothing changed downloads no toolchain; a pin bump or an edit of the action rebuilds it once in each job that runs the action (they save the same key, and a later save is refused without failing). On a miss the toolchain is built from a clean slate, each install action gets one retry after cleaning up, the rocks are installed by `lua-rocks.sh install`, and the cache is saved. `lua-rocks.sh verify` then checks the installed tree equals the pins. The build has no time limit of its own; the job's limit bounds it. A broken cache is removed with `gh cache delete` ([Local setup → Bumping a Lua rock](local-setup.md#bumping-a-lua-rock)).
4. `make luac LUA=lua` → `make toc-check` → `make validate LUA=lua VALIDATE_FLAGS="${BASE_REF:+--base origin/$BASE_REF}"`. On pull requests the base branch arrives through the step's `env`, never as an expression inside the script. `make validate` runs `wfj validate` (schema; the provenance rule: no line that was `human` at the base may be `machine` now; no English hash collisions; every shipped line's references; a regenerate-and-diff of `addon/WoWForeverJapanese/Data/` and the TOC's generated block), then `luac` over every addon file ([Pipeline → Generate + validate](../systems/pipeline.md)). Outside pull requests there is no base, and the provenance rule is skipped with a note.
5. The other jobs. `lint`: `make lint LUA=lua`. `python`, on four machines: `make coverage-py-run` with `WFJ_SHARD=k/4`, a quarter of the test files each, then its coverage data is uploaded; `python-coverage` combines the four and runs `make coverage-py-report`, which holds the floor. `lua`, on four machines, sets up no Python: `make coverage-lua-run LUA=lua SHARD=k/4`, then its counts are uploaded; `lua-coverage` adds the four up and runs `make coverage-lua-report`. A failed machine fails its coverage job too, and the Release run stops on any failed job.

## Forever patch day

A new Forever client build: a pull request that updates `pipeline/clients.toml` and the `## Interface` of both TOCs (the addon's and the word data folder's; `make toc-check` checks both) → re-import the English from the new client ([Local setup](local-setup.md)) → `make data` → review `wfj check --report` (new stale or rejected lines) → `make letter-pages` (which book pages are letters) → `make coverage` (also rewrites the counts in the README and the CurseForge description) → the pull request, with its changelog line → a release run.

## Verify

- The run is green and its summary shows the version, file count and SHA-256.
- The GitHub release `vX.Y.Z` has the zip, `WoWForeverJapanese.ankiaddon` and the notes (marked pre-release for alpha and beta).
- The file is on the CurseForge project under the Forever game version, and the CurseForge app updates a test install.
- `main` has the `Release X.Y.Z` commit and the tag `vX.Y.Z`; `CHANGELOG.md` has an empty `## Unreleased` on top.
- If the counts in the README changed since the last release: the site's chips follow with `npm run counts` in the site repo (its test fails until they do), and the CurseForge description is pasted again from [CurseForge description](../curseforge.md).

## The Anki add-on

The Anki add-on ([Anki add-on](../systems/anki-add-on.md)) ships with each addon release as one more file of the GitHub release, `WoWForeverJapanese.ankiaddon`, with the release's version. Players install it from AnkiWeb with the code `612475471`, or by opening that file with Anki. Either way it lands in the folder AnkiWeb uses (the package is named by that number), so Anki offers every player the next version. `make anki-package` builds the same file locally into `build/anki/` (the next release's version, or `ANKI_VERSION=X.Y.Z`).

**AnkiWeb** is by hand: only the maintainer's AnkiWeb account can upload there. After every release that changes the add-on, download the file from the GitHub release and upload it on [the add-on's AnkiWeb page](https://ankiweb.net/shared/info/612475471) (Update, then the file under its branch), and raise the branch's second version number when the tests have run on a newer Anki. Anki offers the new file to players within a day. The page's text is [docs/ankiweb.md](../ankiweb.md).

## Rollback

Releases always ship the tip of `main`; there is no rebuilding an old commit.

1. Revert the bad change in a pull request. It touches `addon/` or `data/`, so it adds its own changelog line saying what was undone (e.g. under `### Fixed`).
2. Merge it, then run a release. The next version ships the fix.
3. Optional: on the CurseForge project page, archive the bad file so it is no longer offered.

## Rotating the CurseForge token

Create a new token on the CurseForge author site, replace the value of the `CF_API_KEY` secret (**Settings → Secrets and variables → Actions**), then revoke the old token on CurseForge. The next release run uses the new one; nothing in the repo changes.

## Troubleshooting

| Symptom | Cause and fix |
|---|---|
| `release: HEAD is already released as vX: to finish that release, run again with version X …` | Nothing was merged since the last release. If that release's publish failed, run again typing its version; otherwise merge a change first. |
| `release: released sections of CHANGELOG.md differ from vX …` | A change merged across a release put its line inside a released section. Move it back under `## Unreleased` in a pull request, then release. |
| `release: … needs exactly one '## Unreleased' section`, `… is not '## Unreleased' or '## X.Y.Z - YYYY-MM-DD'`, `… is not a changelog group`, `… not a '- ' entry` | `CHANGELOG.md` is out of shape ([Writing changelog lines](#writing-changelog-lines)). Fix it in a pull request. |
| `release: nothing to release: '## Unreleased' in CHANGELOG.md has no entries` | No change since the last release added a changelog line. Nothing to do, or merge the pending changes first. |
| `release: docs/releases/next/en.md is missing or empty …` (or `ja.md`) | The release post's summary is not written. Write `en.md` and `ja.md` in a pull request ([Release media](#release-media-and-the-discord-post)), then release. |
| `release: version X is not higher than the latest release Y` | A typed version is at or below the latest tag. Type a higher one, or leave the field empty. |
| `release: 'X' is not a version …` | Use `X.Y.Z`, `X.Y.Z-alpha.N` or `X.Y.Z-beta.N`, with no leading `v`. |
| `The CF_API_KEY repository secret is not set` | Add it ([One-time setup](#one-time-setup), step 3). |
| `Run the Release workflow on the main branch.` | The run was started on another branch. Start it on `main`. |
| `DISCORD_WEBHOOK_URL is not set, so this release is not announced in Discord` | A notice, not a failure: the release is complete. Add the secret ([One-time setup](#one-time-setup), step 4d) and the next release posts. |
| The **Announce in Discord** step is red, the run green | Discord refused or could not be reached after the zip went live; the step's log has the status code. Post by hand if it matters, or fix the webhook; nothing needs re-running. `announce: … Discord does not show … inline`, `… over Discord's 20 MiB`, `… Discord takes at most 10` name a file in the media folder that breaks a limit ([Release media and the Discord post](#release-media-and-the-discord-post)). |
| `The DISCORD_TEST_WEBHOOK_URL repository secret is not set` / `Run the Discord preview on the main branch.` | The preview needs its own secret (step 4e) and runs on `main` only. |
| `package-check: ## X-Curse-Project-ID is '': fill in the CurseForge project id` | Step 2 of the one-time setup is not done. |
| `package-check: not a shipped file: …` / `missing from the zip: …` / `the TOC lists a file the zip lacks: …` / `WoWForeverJapanese_Words's TOC lists a file the zip lacks: …` | The zip does not match the addon folders. Check `.pkgmeta` (both `move-folders` entries, `ignore`) and the TOCs' file lists; rehearse with `make package`. |
| `package-check: WoWForeverJapanese_Words: ## LoadOnDemand must be 1 …` / `… its one dependency is ## Dependencies: WoWForeverJapanese …` | The word data TOC was edited. Put back `## LoadOnDemand: 1` and the one dependency line ([ADR-119](../adr/119-the-word-data-loads-on-demand.md)). |
| `package-check: ## Dependencies: the addon never depends on another addon` | Remove the dependency line from the main TOC. The addon has no dependencies; only its own word data folder depends on it. |
| The push step fails (rejected, not a fast-forward) | `main` moved while the run was going. Nothing was published and nothing was pushed. Run the release again. |
| The push step fails on a rule of the `main` ruleset | The release's bypass is missing ([One-time setup](#one-time-setup), step 4). Nothing was published. |
| The publish step fails after the push (CurseForge down, a token problem, or CurseForge has no Forever game version yet) | The commit and tag are on `main`, but the zip may not be published. First look at the CurseForge project's files and the GitHub release `vX.Y.Z`. If CurseForge already has the file (the packager uploads there first), do not run again: attach the zip to the GitHub release by hand if it is missing. Otherwise fix the cause, then start a new run, **typing the same version**: it sees the tag on `main`'s tip, skips the changelog, commit, tag and push, rebuilds from the tagged commit and publishes. It refuses if the GitHub release already holds the zip. This only works while the release commit is still the tip of `main`; if other changes were merged since, the next release (a higher version) ships them all, and its notes cover only its own `## Unreleased` lines. |
| `Changelog` fails on a pull request: `this change touches addon/ or data/: add a line for players …` | Add a line under `## Unreleased` ([Writing changelog lines](#writing-changelog-lines)). |
| `Changelog` fails: `released sections of CHANGELOG.md changed` or `changelog line names a local path or something private` | Only `## Unreleased` may change, and its lines are for players. |
| The **Add the Anki add-on to the GitHub release** step is red, the run green | The addon is live; only the `.ankiaddon` file is missing from the release. Check out the tag, run `make anki-package ANKI_VERSION=X.Y.Z` and add `build/anki/WoWForeverJapanese.ankiaddon` to the GitHub release `vX.Y.Z` by hand (`gh release upload vX.Y.Z build/anki/WoWForeverJapanese.ankiaddon`). |
| `v… is already published on GitHub. If CurseForge lacks it, upload that zip there by hand` | The release finished (or finished on GitHub): there is nothing to re-run. If CurseForge lacks the file, download the zip from the GitHub release and upload it on the CurseForge project page. |
| `validate` drift on a contributor pull request (`regenerate: … differs from a regeneration`, a missing or extra shard, or a TOC-block difference) | Run `make generate` and commit the regenerated `Data/` folders and both TOCs with the `data/` change. Never hand-edit `Data/` or the lines between the TOC's generated markers. (`make data` is the full re-import; see [Local setup](local-setup.md).) |
| `validate` fails the provenance rule (`… <type> <id>/<field> was human at origin/main, now machine`) | A human translation was overwritten by machine output. Restore the human line, or record a `correction`: machine output never replaces a human line silently. |

## Related

- [ADR-046: one-action release](../adr/046-one-action-release.md)
- [ADR-072: the release announces itself in Discord](../adr/072-the-release-announces-itself-in-discord.md)
- [Release media](../releases/README.md) (the `docs/releases/next/` folder)
- [Local setup](local-setup.md) (`make package`, `make release`)
- [Testing strategy](../testing/strategy.md) (what CI and the release gates check)
- [Pipeline](../systems/pipeline.md) (`wfj release`, `wfj package-check`)
- [`CHANGELOG.md`](../../CHANGELOG.md)
- [Voice over → Releasing the voice](voice.md#releasing-the-voice) (the voice packs, released from the maintainer's computer)
