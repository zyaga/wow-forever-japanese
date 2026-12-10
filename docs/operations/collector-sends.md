# Runbook: take a player's collector send

## Goal

Turn a player's collector send (a GitHub issue labelled `collector-send`) into English in `data/english/` and a pull request. The send is the English the player's game recorded and the addon could not recognise, packed by the game into one string, or, when that is too long to paste, the player's SavedVariables file attached to the same issue. How it works: [Collector](../systems/collector.md#send-corecollectorsendlua-uicollectorsendwindowlua); decision: [ADR-056](../adr/056-collector-send-string.md).

## Prerequisites

- The GitHub CLI signed in to the repo (`gh issue view` reads the issue).
- The repo venv (`.venv`); `make` uses it when it exists, or pass `PY=<repo>/.venv/bin/python`.
- A branch for the import (`data/<slug>`); the pull request carries `Fixes #N`.
- Network access when the send is an attached file: intake downloads it from the issue.

## Labels

| Label | Set by | Meaning |
|---|---|---|
| `collector-send` | the issue form, or the maintainer | a player's collector send; the `collector-check` workflow runs on it when the issue is opened or edited, and when the label is added to it |
| `collector-ok` | `collector-check` | the send reads; the comment counts its entries by kind, its builds, the addon version, how it was sent and the entries left out by reason |
| `collector-broken` | `collector-check` | the send does not read (cut, edited, nothing found, a format the pipeline does not read, or no line that can be imported); the comment says why and asks the player to copy it again with `/wfj collector send all`. The check runs again when the player edits the issue. |

The labels are listed in `.github/labels.tsv`. The `labels` workflow creates any that are missing on every push to `main` and on demand, and never deletes one ([ADR-070](../adr/070-issue-labels-come-from-a-list-in-the-repo.md)). GitHub drops the form's label when the repository has no label of that name, and the check then never runs.

Take only issues labelled `collector-ok`. The comment never shows the English: read it in the diff after the import.

## Steps

1. **Intake.** `make collector-intake ISSUE=N`
   - Reads the issue with `gh issue view`, refuses it unless the form's **Permission** box is ticked, reads the send (the `WFJC1:` string, or the attached zip or `.lua`), and merges it into `data/english/` with the same rules as `make import-collector` ([Local setup → Collector dumps](local-setup.md#collector-dumps)).
   - Offline, from a saved issue body: `make collector-intake ISSUE=N BODY=<file>`.
   - It prints `english collector: issue #N · <entries> entries · builds …`, the per-type table (added, unchanged, replaced, differs), the rejected counts, then a `replaced:` list (`  <type> <id> <field> (was <src>)`) and the `differs` list.
   - A new gossip line that is an existing `$N` line with one word in capitals where the `$N` goes is left out (`left out (a player's name printed in capitals): gossip <key>`): an addon before 0.9.0 recorded the player's name when the client printed it in capitals, and such a line can match no other player's screen.
   - A line whose stored English has a `$N` and that differs from it only by a name in that place is the stored line, counted unchanged. The Collector writes `$N` back only for a whole word, so a template that glues the name to other letters (quest 257's turn-in, `$nama`) arrives with the sender's name in it; the intake keeps the template.
2. **Review, then check.** Read the `replaced:` list first: each line there is English the send put in place of another source's, and it is what the data diff should be checked against. Then `make check`. Collector quest and gossip English is consulted, so the import can move a quest line's hash and make it `stale`. Review the delta (`git diff data/`) before going on.
3. **Quest NPCs.** When the intake prints `quest NPCs: N added, M changed`, the send named who gave or took a quest (`data/voice/quest-npcs.jsonl`). Run `make voice-match`: it names those lines' speakers from the send ahead of every other source and casts them. A line whose speaker changed owes audio: remake it at the round's voice step (`make voice-generate VOICE_GO=1`, after the go), or, when the audio is remade in a later run, list it with `make voice-owed` ([Voice runbook](voice.md)). Commit `data/voice/` and `pipeline/voice-owed.txt` with the send.
   - **Interface strings seen in chat.** When the intake prints `interface strings seen in chat: N added`, the send named client interface strings the game wrote into chat untranslated; their names are now in `pipeline/ui_keys_seen_in_chat.txt`. For each new name: list it in `pipeline/ui_keys.txt` (and its family in `UIStrings.CHAT_FAMILIES`, so the chat line takes it) and translate it, or give it a line with its reason in `pipeline/ui_exclusions.txt`. `tests/python/test_ui_keys_seen_in_chat.py` fails until every name is in one of the two, and while a listed name whose English takes values (`%s`, `%d`) is in no chat family (chat finds a plain sentence by its English, a template only by its key) ([Collector](../systems/collector.md#interface-strings-seen-in-chat)).
4. **Generate and validate.** `make generate validate VALIDATE_FLAGS="--base origin/main"`.
5. **Coverage.** `make coverage`, committed in the same branch.
6. **Ship.** Open a pull request with `Fixes #N` in the body. Fill the Data table: the English lines added and replaced, by source (`collector@<build>`); no translation changes provenance.

## Verify

- Running `make collector-intake ISSUE=N` again prints every line as unchanged and leaves `git status` clean.
- `make validate` passes and `docs/operations/coverage.md` is regenerated in the branch.
- The quests the send newly made `stale` are the ones whose English Forever changed: they get translated in a later batch, with readings.

## Rollback / troubleshooting

| Problem | Fix |
|---|---|
| `collector-check` failed with no comment | An internal error (exit 3), not a broken send: read the run's log. Re-run the workflow, edit the issue, or remove the `collector-send` label and add it again. |
| A `collector-check` run shows as cancelled | A newer run for the same issue replaced it (the form's issue can start one run when it opens and one when its label is set). The newer run comments and labels; nothing to do. |
| An issue from the form has no `collector-send` label, or the check never ran | The label was missing from the repository when the issue opened. Run the labels workflow (**Actions → labels → Run workflow**), then add `collector-send` to the issue: that runs the check. |
| `collector intake: issue #N: the Permission box is not ticked; nothing imported` | Ask the player to tick it (editing the issue is enough). |
| `collector intake: could not read issue #N` | `gh` failed (not signed in, no network, no such issue); the message says which. |
| `collector intake: issue #N: the text is not complete …` | The string was cut or edited; the workflow will have labelled `collector-broken`. Wait for the player to edit the issue. |
| `the attachment could not be downloaded` or `… is not a zip file that opens` | No network, or GitHub refused; run intake again later. Only `github.com/user-attachments` links are ever downloaded. |
| `the text is in a format this pipeline does not read (v = …)` | A newer addon packed it; update the pipeline first. |
| Undo an import | Revert the pull request, or `git checkout -- data/english` before committing. |
| Stop the workflow | Disable `collector-check` from the Actions tab; no release needed. |

## Related
- [Collector (system)](../systems/collector.md) · [ADR-056](../adr/056-collector-send-string.md) · [ADR-070](../adr/070-issue-labels-come-from-a-list-in-the-repo.md) · [ADR-013](../adr/013-collector-english.md) · [Local setup → Collector dumps](local-setup.md#collector-dumps) · [Fix reports](fix-reports.md) · [Coverage](coverage.md)
