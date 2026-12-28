# Runbook: translation batches

> How machine-drafted Japanese enters `data/`: cut a batch of untranslated English, have a model draft it, lint the draft, expand it into import files, import, check and regenerate. The same flow covers quest text (title, objectives, description, progress, completion), NPC gossip and speech, book pages, objective and area text, item and spell tooltips, and, with small differences, the UI dictionary. Tools: [Pipeline → Translation batches](../systems/pipeline.md#translation-batches).

## Goal

One batch goes from untranslated English to imported, checked, generated `machine` lines, with their word lists where the type takes them. The pipeline never calls a model: a drafting model writes the Japanese between `cut` and `translate_lint`, and everything else is deterministic tooling.

## Prerequisites

- A checkout where `make check` passes on the current `data/` ([Local setup](local-setup.md)).
- The [Translation style guide](../content/translation-style-guide.md) (its `version: sg<N>` line is the current style version) and `pipeline/translation_glossary.tsv`.
- A drafting model, given one batch at a time. Its model id goes into every line's provenance, so read it from the model you actually used; never type it from memory.
- **Where batch files live.** All tool commands below run from `pipeline/` and write to `pipeline/batches/`, a scratch folder ignored by git. `make` targets run from the repository root. A batch's files (the cut, the draft, the lint-passed rows, the expanded import files) are working files: what ships is the result in `data/`, with provenance on every line.

## What `cut` selects

- **Kinds.** `progress`, `completion` (quest progress and turn-in text), `gossip` (NPC greetings and speech), `book` (a book, letter, note or plaque page), the client's quest text `quest_title` / `quest_objectives` / `quest_description`, `objective` (a quest objective's own text, keyed by QuestObjective id), `area` (a quest's exploration or event objective, keyed by quest id), and the tooltip kinds `item_description`, `spell_description`, `spell_aura`. A book page written as HTML (`<HTML>…`) reaches the row with its tags and line breaks unchanged. The addon finds area and objective text in one index, so an area and an objective line with the same English must be drafted to the same Japanese (`validate` refuses otherwise).
- **Tooltip English is a template** (`Restores $o1 health over $d.`): the client fills the values per item, rank, level and talent, so a draft never writes a number the client supplies. It writes `$N<k>` for the k-th value of the line the player sees and `$D<k>` for the k-th duration, whose unit the client chooses ([ADR-028](../adr/028-a-duration-is-copied-not-named.md)). A number the English writes before a unit word (`every 5 sec`) is a duration too. Quest title, objectives and description rows take `$N<k>` for a count the server fills in (`Collect $1oa Lady's Tear Moss.`). In tooltip English, `$n` / `$c` / `$r` are values (`within $r yards`), not player tokens, and a `$b<k>` is a value; only a `$b` with no digit is a break. Quest text keeps every `$B` run as a paragraph break.
- **`--src PREFIX`** keeps only English whose `src` starts with the prefix (`--src db2@`, or one build: `--src db2@1.60.1.70170`), so tooltip lines are drafted from the Forever client's own English. Spell kinds take every served spell: the scope is what the client serves, and the coverage gaps list what is left ([ADR-052](../adr/052-coverage-by-served-data.md)).
- **Quest text from Classic Era English.** Quest title, objectives and description that the Forever server has not answered yet are drafted from the Classic Era English the import carries (no `--src`). Forever changed the English of about 2 % of the quests both clients hold; a later Forever rewording shows the stale marker ([ADR-003](../adr/003-ship-stale-with-marker.md)) until the line is redrafted.
- **Skipped.** A bare label: English with no lower-case word, no `{name}` / `{class}` / `{race}` token and no `.` `?` `!` `…` (`Stratholme`, `Auction House`). It ships as the English. The title-case kinds (`quest_title`, `objective`, `area`) are never skipped this way, because title case makes a real title look like a label. Nor are the tooltip kinds: item flavour text is written in title case too (`Made With Love`, `Soft Like Pudding`), so a tooltip row with no prose is cut, marked `title_case` and checked by its `names` like a quest title. One whose whole English is an item, spell or creature name (`Lightning Shield`, `Warlord`) is also marked `name_only`; its draft may be exactly that English, and an item or spell **description** kept in English letters ships only with `ruling: accept` on the line (the aura field takes it as it is). An objective or area line that is only a name is listed in `pipeline/objective_names.txt` / `pipeline/area_names.txt` instead of being drafted; a quest title that is only a name is drafted and ships that name in English letters. Also skipped: every field of a placeholder quest (`<UNUSED>`, `<NYI>`, `REUSE`; `io/wdb.PLACEHOLDER_TITLE`), a line already `trusted`, a line that already has a `machine` variant, and a line with any `human` or `correction` variant (machine output never competes with hand-written text; see [Principles §6](../architecture/principles.md#6-provenance-on-every-line-people-over-machines)) unless `--held-back` applies.
- **Grouped by unique English.** Lines whose English is identical after the token mapping become one row, `{"ref", "kind", "en", "targets": [[id, field], …]}`, so each text is drafted once and fans out to every target at `expand`. Quest `progress` / `completion` rows also carry `"items"`: the item names found in the quest's objectives, so the drafter can tell which lower-case words are items. Rows of the slot kinds (tooltips and the three quest kinds) carry `"slots"` (the `$N<k>` range) and, when the English prints any, `"durations"` (the `$D<k>` range). `quest_title`, `objective` and `area` rows carry `"names"`: the words the Japanese must keep in English letters. Book rows are grouped by the English hash (the addon's key for a page, [ADR-022](../adr/022-book-and-trainer-greeting-surfaces.md)). The same store always gives a byte-identical batch.
- **Token mapping** (the English as the drafter sees it): `$N`/`$n` → `{name}`, `$C`/`$c` → `{class}`, `$R`/`$r` → `{race}` (the tokens the addon fills in); a run of `$B` → a blank line; space runs collapsed. `$G<male>:<female>;` stays literal, and the drafter writes one gender-neutral wording instead.
- **Style version.** Bumping the guide's `version:` does not re-queue lines drafted under an older version. `cut --redraft-older` selects them again, including `trusted` machine lines. A redraft under a new name is imported as a second machine variant; when both pass the rules, the variant covering more English paragraphs wins, then the higher style version (`-sg<N>`), then the newer `imported` date. Two drafts of the same version imported the same day under different names tie, and the line becomes a duplicate conflict until a ruling picks one ([Local setup → Ruling on conflicts](local-setup.md#ruling-on-conflicts)).
- **Fix a drafted line in place.** `cut --ids FILE --redraft` selects the listed lines, and only those, even when they already have a machine draft (never a line with a hand-written variant). A book page brings every page with the same English hash along, because the addon shows those pages one Japanese. Import the redraft under the same draft name as the line's current machine variant, so the import replaces that variant instead of adding a second one.

## Steps

1. **Cut the batch** (from `pipeline/`):
   ```sh
   python3 -m wfj.dev.translate_batch cut --kind progress --size 100 --out batches/progress-01.jsonl
   # --ids FILE            one id per line, `#` comments (integers for quest and book, 16-hex keys for gossip)
   # --redraft-older       also lines whose drafts are all from an older style version
   # --ids FILE --redraft  the listed lines even when drafted: fix them in place, same draft name
   # --held-back           also the lines whose hand-written variants are all ruled reject (below)
   # --src PREFIX          only English from one source, e.g. db2@1.60.1.70170
   ```
   It prints `in scope (<kind>, sg<N>): L lines · U unique · C English chars` (everything still to draft) and the same for the batch. With `--ids`, a further line lists the ids it could not take and why (a hand-written variant without `--held-back`, no English, or no prose); nothing listed is dropped silently. A slot kind may also print `left out (<kind>): N rows whose value count the template cannot give`.
2. **Draft.** Give the drafting model the style guide, the glossary and the batch file, with the [drafting prompt](#drafting-prompt). It writes `batches/<batch>.draft.jsonl`. For a quest, gossip, UI, plain-text book, item or spell batch it also writes the lines' `words` ([Readings for a batch](#readings-for-a-batch)).
3. **Lint** the draft:
   ```sh
   python3 -m wfj.dev.translate_lint batches/progress-01.jsonl batches/progress-01.draft.jsonl
   ```
   Each failing row prints as `<ref>: <reason>; <reason>` ([Lint reasons](#lint-reasons)), then any `warn <ref>: no words; its readings are still owed`, then `lint: N ok · M failed · K without words → <draft stem>.ok.jsonl` (exit 1 when a row failed). The passing rows are always written to `<batch>.draft.ok.jsonl`. Have the model redraft the failing refs once, in the same draft file, and lint again; rows that still fail are left out. A left-out line gets no machine variant, so a later batch can take it.
4. **Expand** the passing rows into import files:
   ```sh
   python3 -m wfj.dev.translate_batch expand batches/progress-01.draft.ok.jsonl --name progress-sg11 --out batches
   ```
   It writes one `{id, field, ja}` row per target into `<name>.quest.jsonl`, `.item.jsonl`, `.spell.jsonl`, `.gossip.jsonl`, `.book.jsonl`, `.objective.jsonl` or `.area.jsonl`, and `<name>.words.jsonl` when rows carried `words`. The name must end in `-sg<N>` for the current style version and may use lower-case letters, digits and `-` (31 characters at most). Later batches of the same kind can reuse a name, but the file is overwritten, so import it before expanding the next batch.
5. **Import and rebuild** (repository root):
   ```sh
   make import-draft DRAFT=pipeline/batches/progress-sg11.quest.jsonl TYPE=quest NAME=progress-sg11 MODEL=<model id> DATE=<YYYY-MM-DD>
   make generate
   make validate
   ```
   `make import-draft` runs `make check`, the tooltip words and `make names`, and lists the voice files owed; it never makes audio. Readings are imported after it, since a line ships only after the check. A draft name is at most 31 characters of a-z, 0-9 and '-'. `TYPE` is `quest`, `gossip`, `book`, `objective`, `area`, `item` or `spell`. For quest, gossip, book, objective and area text the name must end in the style guide's current `-sg<N>`, and the import refuses to run without a style guide; an item, spell or interface name is not checked (`style.STYLED_FIELDS`), so write the version there by hand. It prints `added · unchanged · replaced · appended`. Provenance becomes `{class: machine, model, source: draft-<name>@<date>, imported}`. Pass `CRITIC=<model id>` only when a second model actually reviewed the draft.
6. **Import the readings**, when the batch wrote `words` ([Readings for a batch](#readings-for-a-batch)), then `make generate` and `make validate` again.
7. **Coverage.** `make coverage` rewrites [Coverage](coverage.md); a test fails while the committed file is out of date.
8. **Voice.** The import made no audio. The voice is the round's last step, after every batch, readings and names: count the lines, characters and cost, wait for the maintainer's yes, then `make voice-generate VOICE_GO=1` ([Voice for a batch](#voice-for-a-batch)); commit the audio record and the pin with the round.
9. **Look in the game.** Copy the addon into the Forever client's `Interface/AddOns/WoWForeverJapanese/`, and its word data folder into `Interface/AddOns/WoWForeverJapanese_Words/`, and read the lines ([Testing strategy](../testing/strategy.md)).
9. **The pull request** states, under its Data table:
   - lines added / changed / removed by provenance class (`human` / `correction` / `machine`), and that no hand-written line was overwritten by machine output;
   - that the generated Lua was regenerated in the same PR, never hand-patched;
   - that `make validate VALIDATE_FLAGS="--base origin/main"` passes (the human-never-overwritten check).

## Held-back lines (`--held-back`)

Some lines carry hand-written Japanese that ships nothing, or ships something wrong. By default a machine draft never touches a line with a hand-written variant. `--held-back` lets `cut` take a line when **every** hand-written variant on it carries a `reject` ruling. The ruling is a logged human decision in the [ADR-012](../adr/012-human-decisions-survive-regeneration.md) shape (`ruling: {ruling: reject, by, date, note}`); it is carried across `make data`, and the rejected text stays in `conflicts`. `--held-back` takes `completion`, the three quest client kinds and the three tooltip kinds (`HELD_BACK_KINDS`).

The cases that have been ruled so far, each with its tool:

| Case | What is wrong | How the ruling is written |
|---|---|---|
| Hand-written completion text rejected by the rules | Every hand-written variant fails (`truncated`, `alignment_failed`, `numbers_changed`, `duplicate_conflict`, `not_japanese`), so the addon shows English | `python3 -m wfj.dev.rule_held_back --date <YYYY-MM-DD> [--apply]` |
| Truncated quest descriptions and objectives | The older predecessor layer kept only the first paragraph ([ADR-011](../adr/011-provenance-layers-and-completeness.md)). The model translates the whole line; it never splices onto the hand-written first paragraph, which would mix two translators' voices ([ADR-023](../adr/023-server-only-text-drafted-in-measured-batches.md)) | `rule_held_back --field description` or `--field objectives`; only lines with a `truncated` reason are selected |
| Tooltip lines with a baked number | A hand-written tooltip holds a number the template cannot produce (`18秒間でhealthを61回復。` for `Restores $o1 health over $d.`): right for one rank, refused by the in-game check on the next | `python3 -m wfj.dev.rule_baked_numbers --date <YYYY-MM-DD> [--field description] [--match REGEX] [--apply]` |
| Tooltip lines that name a duration's unit | `$N3秒間`, `18秒`: wrong whenever the client prints minutes, and invisible to the in-game check | `rule_baked_numbers --durations` |
| Lines found wrong by review | Values on the wrong words, another quest's text, garbled Japanese | A reviewer's decision list applied with `dev/apply_review` (below) |

`rule_held_back` and `rule_baked_numbers` print a count and three real examples without `--apply`. `--date` is required: it is the date of the ruling on this set of lines. A line whose hand-written text already carries a ruling is skipped and reported, so an earlier decision is never overwritten. Writing rulings changes no status: run `make check` afterwards and expect `git status` to show only the `ruling` keys.

Then cut with the flag, adding `--ids` to limit the batch to the ruled lines:
```sh
python3 -m wfj.dev.translate_batch cut --kind quest_description --size 100 --held-back --ids batches/ruled.ids --out batches/held-01.jsonl
```

Draft, lint, expand and import as usual. At `check` the machine draft wins because no unruled hand-written variant is left. **Replacing a line that shipped** also needs `ruling: accept` on the machine winner; `validate --base` enforces it. `rule_baked_numbers --accept [--apply]` writes it for the baked-number lines once the redraft has landed (`make check` first, so the winner is known). The data PR states the change as `human` → `machine` on the ruling, with 0 shipping hand-written lines touched otherwise.

A line whose English branches in words (Tiger's Fury: "Requires Cat Form" turns white or red by form) cannot be drafted as one Japanese text, and a ruling there ships the English.

## Reviewing hand-written lines

The rules catch a changed number, a missing name, a cut-off paragraph, never a wrong meaning. A review reads shipped hand-written lines against their English and decides each one. The shipped hand-written quest, item and spell lines with English have all been read this way once.

### The audit of the hand-written lines

1. **Cut** the lines to read, in parts:
   ```sh
   python -m wfj.dev.audit_batch cut --type quest --size 250 --out-dir batches/audit --prefix q [--words <existing .words.jsonl>]
   ```
   It takes every shipped line (`trusted` / `stale` / `unaligned`) whose winner is hand-written and that has English, as `{type, id, field, class, ja, ja_hash, en}` rows. An item or spell English that includes another spell's text carries that text in `included`, so the line is judged whole. `--words` reuses a word list already written for the same Japanese.
2. **Read.** A reviewing model writes `<part>.verdicts.jsonl`, one row per part row, in order, and checks it with `python -m wfj.dev.audit_batch check batches/audit/<part>.jsonl`:

   | verdict | when | the row carries |
   |---|---|---|
   | **match** | the Japanese says what the English says (a free rendering is fine) | quest, item, spell: `words` for that Japanese |
   | **correct** | a small defect (a typo, a wrong particle or kanji, a mangled or translated name, a wrong number), fixed by the smallest edit to the translator's text | `kind`, `problem`, the corrected `ja`; quest, item, spell: `words` for it |
   | **redraft** | the meaning is wrong, garbled, another quest's text, or cut off | `kind`, `problem`; no `ja`, no `words` |

   Names stay English: a translated name is a `correct`.
3. **Report.** `python -m wfj.dev.audit_batch report batches/audit --out <report.md>` checks every part (a missing, extra, duplicate or re-ordered row, a changed `ja_hash`, an unknown verdict, a `correct` with no new `ja`, words missing or refused) and, with no problem, writes `audit.decisions.jsonl` (the `correct` / `redraft` rows), `audit.words.jsonl` (the `match` rows' words) and `audit.correct-words.jsonl`. With any problem it writes nothing. `--partial` gives a progress view over finished parts. Nothing in `data/` is written.
4. **Approval.** Nothing is applied until the maintainer approves the decision list. Machine output never replaces a human translation without a logged decision ([Principles §6](../architecture/principles.md#6-provenance-on-every-line-people-over-machines)).
5. **Apply**, dry run first, then `make check`:
   ```sh
   python -m wfj.dev.apply_review batches/audit/audit.decisions.jsonl --scope audit --date <YYYY-MM-DD> --by maintainer --model <model id> --dry-run
   python -m wfj.dev.apply_review batches/audit/audit.decisions.jsonl --scope audit --date <YYYY-MM-DD> --by maintainer --model <model id>
   make check
   ```
   A `correct` becomes a `correction` variant (`translator` = the corrected variant's translator, `source: correction@<date>`, `corrects` = its source, a note saying the model drafted the edit and the maintainer ruled it); an earlier correction on the line is ruled `reject` as superseded. A `redraft` puts `ruling: reject` on every hand-written variant of the line, so it ships nothing until the redraft lands.
6. **Word lists.** `wfj readings import` of `audit.words.jsonl`, and, once the corrections are applied and generated, `audit.correct-words.jsonl`, dry run first each time.
7. **Redrafts.** Cut the ruled lines per kind with `--held-back --ids`, draft (quest, item and spell rows with `words`), lint, expand, import.
8. **Accept rulings** on each machine winner that replaced a shipping hand-written line; `validate --base` requires them.

`apply_review` has three more scopes. `--scope stale` (the default) reviews stale hand-written lines after a client build moved their English: `keep` re-stamps the English baseline and leaves the Japanese alone; `correct` edits the person's Japanese as little as the new English needs, never retranslating it. `--scope templates` rewrites a hand-written tooltip line with `$N` / `$D` / `$I` placeholders (and the branch skeleton where the English has one) as a correction. `--scope stat-words` takes the rows `draft_stat_words --corrections` writes (below).

Most item and spell lines remember only the item's or spell's name, so a changed description or aura does not make them stale. After every import of English, list the ones whose English changed: `cd pipeline && python -m wfj.dev.tooltip_english_changed --base origin/main` prints each line with its English before and after and who wrote its Japanese. Draft a machine line again from the new English (`translate_batch cut --ids --redraft`, then import with `--reverify`); give a hand-written one the same keep, correct or reject-and-redraft review. Items whose stats come from a random roll change English with each send that shows another roll, so expect them here.

## Included text and branches

Some tooltip English includes another spell's text (`$@spelldesc<id>`, `$@spelltooltip<id>`, `$@spellaura<id>`, `$@spellname<id>`, `$@spellicon<id>`; the id bare or in angle brackets) or branches on a condition (`$?<cond>[A][B]`) ([ADR-043](../adr/043-included-text-icons-and-branch-variants.md), [ADR-064](../adr/064-aura-inclusions-list-tails-and-variant-keys.md); the style guide's **Included text and inline icons**, **Branches** and **Name-list tails** sections).

- **Cut** splices each included spell's English into the row's `en`, so the drafter translates the line the client shows. `$@null` is spliced away (a line left with no text is not cut: nothing to translate), and `$@expandkey[A]` becomes the branch `$?expandkey[A][]`. It writes `$I<k>` where an inline icon goes (the row carries `"icons"`) and keeps a branch row with `"branches"` (its variant count) and the whole-template `"slots"` / `"durations"`. Every line it cannot take is written with its reason to `<batch>.dropped.jsonl`: `missing_included_spell:<id>`, `unsupported_code:<code>` (only `$@auracaster` and a bare `$@spellaura` with no id), `inclusion_cycle:<id>`, `inclusion_depth` (a chain deeper than four), `too_many_variants` (more than 16), `unclosed_branch`, `branch_slots_unclear`, `branches_indistinguishable` (every variant shadowed and no variant key could tell them apart) or `uncountable`. `make coverage` turns each reason into one plain row per reason class.
- **Tail rows after a multi-line head.** A `"tail": true` row's English ends in a list of spell names (Languages, Armor Proficiency, the Riding skills, the Shaman totem lists, the Paladin and Hunter ability lists); the row shows the head only. The Japanese translates the head, keeps the English head's line breaks (one break in the Japanese per break in the English head: `tail_breaks` refuses any other count) and ends in `$T`; the addon copies the live list after those breaks.
- **An expandkey row** keeps the skeleton `$?expandkey[…][]`: the first branch is the rows the client adds when the tooltip is expanded, the else is empty. A row whose English writes a blank line between a branch and its else (`[A]`, a blank line, `[B]`) keeps that blank line in the Japanese.
- **Keyed branch rows.** Branches that differ only in their words, not their numbers (`$?s436895[Increases all damage you deal by $s1%.][Increases the damage you deal with physical attacks in all forms by $s1%.]`), are drafted since this change: translate each branch faithfully to its own wording, and where the branches differ only in a plural (`$lsecond:seconds;` against a bare word) write the same Japanese in both brackets. The pipeline tells the branches apart by a hash of each wording; the drafter does nothing else.
- **Draft** with `words` ([Readings for a batch](#readings-for-a-batch)): tooltip text takes readings, shown on a frozen tooltip ([ADR-108](../adr/108-the-frozen-tooltip-and-word-cards-on-tooltip-text.md)). A row's words are checked against the whole line as it ships (a hand-written line's manual breaks joined). Then have a second model read a random 100 lines against the English before import.
- **Lint** checks a branch row per variant, an icon row for its `$I<k>` and a tail row for its `$T` and its head's line breaks.

A lint pass does not prove the addon will show a branch line: it shows a variant only when exactly one variant passes on the live line (`Align.checkVariants`). A variant that another variant also passes on its line shows English there; it still ships, because dropping it would let the other variant pass alone on the wrong line. Inline icons rest on an unverified claim (that `$@spellicon` prints as a `|T…|t` escape in the tooltip line), so until the in-game check in [Testing](../testing/strategy.md) passes, an icon line may show English; it never shows wrong text.

## Re-verifying reworded lines (`REVERIFY=1`)

When a client build rewords a string, `make check` marks its line `stale` (the English moved) or `rejected` (for UI, `specifiers_changed` / `markup_changed`; for a quest, `numbers_changed`). Stale is sticky: the line keeps the English hash it was checked against ([ADR-003](../adr/003-ship-stale-with-marker.md)), and a machine variant records no hash of its own, so a redraft alone does not clear it. `REVERIFY=1` takes `TYPE=ui`, `quest`, `objective`, `area`, `item` and `spell`. Gossip is keyed by its English hash, so a reworded greeting is a new key; book pages do not move with a client build.

- **Quest, objective, area, item and spell lines** are cut and drafted from the current English (`cut --ids <file> --redraft`), then imported with `REVERIFY=1` added, then `make check`.
- **UI lines** are not cut: write `{"id", "field": "text", "ja"}` rows against the current English in `data/english/ui`. If the Japanese still fits (only punctuation or casing changed), keep it unchanged in the draft; otherwise write a new one. Keep one Japanese per shared English.
   ```sh
   make import-draft DRAFT=pipeline/batches/<batch>.ui.jsonl TYPE=ui NAME=<draft name> MODEL=<model id> DATE=<YYYY-MM-DD> REVERIFY=1
   make check && make generate && make validate VALIDATE_FLAGS="--base origin/main"
   ```

`--reverify` records on every line the draft names exactly the baseline a fresh `make check` would record for the current English, because the draft was written against it. A redraft whose Japanese equals a variant the line already holds imports as `unchanged`: that older variant keeps its own date and can still lose the machine-versus-machine tiebreak to the stale winner, which then ships re-stamped. Check the winner after `make check`; if the stale text still wins, rule it `reject` (a ruling on the variant, as for a hand-written line) and check again. The summary ends `re-verified N`. It refuses, writing nothing, a row with no English, a line with a hand-written variant not ruled `reject` (that needs a ruling first), and a row whose Japanese loses to a variant ruled `accept` (move the ruling to the redraft first). `make test-py` includes a test that fails while any shipped UI line is mismatched or ambiguous against Forever's English.

## Scripted redraft (a word swap)

When a style rule changes only which word the Japanese uses (a stat word in tooltips: `health` → 体力), the lines already drafted are not sent back to a model. A tool swaps the words, and each line keeps the model that wrote the rest of it. The stat-word tool is `dev/draft_stat_words.py` ([ADR-048](../adr/048-stat-words-in-tooltips.md)). It takes every shipped machine item and spell line that keeps a stat word in English letters on its own.

1. **Draft** (from `pipeline/`):
   ```sh
   python -m wfj.dev.draft_stat_words ../batches/<folder> --tag <model id>=<tag> [--tag …] [--skip <file>]
   ```
   `--tag` gives each drafting model a short tag for its file and draft name. It writes one draft file per drafting model and type (`<tag>.item.jsonl`, `<tag>.spell.jsonl`), `contexts.txt` (every distinct stretch of text around a swapped word, with its count) and `lint.txt` (lines where the swap brought a lint problem the old line did not have; exit 1 when there is one). It stops if a line's model has no draft tag, or if a row differs from its line by more than the swapped words.
2. **Read `contexts.txt`** for a stat word that is really part of a name. List any such line in the skip file (`<type> <id> <field>` per line, `#` comments) and run step 1 again.
3. **Read `lint.txt`.** Review each new problem by hand. Keep the swap only when the Japanese is right (a new `name_missing:Mana` on `マナコスト` for "Mana cost" is right).
4. **Import each file under its own model**, one draft name per model, ending in the current style version (repository root):
   ```sh
   make import-draft DRAFT=batches/<folder>/<tag>.item.jsonl TYPE=item NAME=stat-words-<tag>-sg<N> MODEL=<model id> DATE=<YYYY-MM-DD>
   ```
   The old variants stay in `conflicts`. The new ones win on the style-version tiebreak.
5. **Move the accept rulings.** A machine line the maintainer accepted in place of rejected hand-written text keeps winning over its redraft, because an accept beats every tiebreak. This moves each accept onto the redraft of the same text. The ruling keeps who made it, its date and its reason, and its note adds the move (the hand-written variants stay ruled `reject`):
   ```sh
   cd pipeline && python -m wfj.dev.draft_stat_words --move-accepts <YYYY-MM-DD>
   ```
6. **Hand-written lines, on the maintainer's ruling.** The swap never touches a `human` or `correction` line. When the maintainer rules that the settled words apply to them too, write one correction row per shipped hand-written line that keeps a stat word (or ヘルス), read `corrections.contexts.txt` the same way, and apply them (the translator's text stays beside each correction; an earlier correction is ruled superseded):
   ```sh
   cd pipeline && python -m wfj.dev.draft_stat_words --corrections ../batches/<folder>/corrections.jsonl [--skip <file>]
   python -m wfj.dev.apply_review ../batches/<folder>/corrections.jsonl --scope stat-words --date <YYYY-MM-DD> --by maintainer --model "the stat-word script"
   ```
7. **Check**: `make check`, `make generate`, `make validate VALIDATE_FLAGS="--base origin/main"`, `make coverage`. No line should change status, and no translator's text should be lost. `test_style_guide.py` fails while any shipped tooltip line keeps a stat word in English letters.

## Drafting prompt

```text
Translate a batch of World of Warcraft text into Japanese.

Read, in this order:
- docs/content/translation-style-guide.md  (the rules and examples; follow them exactly)
- pipeline/translation_glossary.tsv       (recurring words and their Japanese)
- pipeline/batches/<batch>.jsonl          (the rows: {"ref", "kind", "en", "targets"}; quest rows also "items", the quest's objective item names; tooltip and quest title / objectives / description rows also "slots" (write $N1..$N<slots> for the values the game fills in, never the number) and, when present, "durations" (write $D1..$D<durations> for each duration, never a unit); quest_title, objective and area rows also "names", which stay in English letters; book rows are one page each, HTML pages keep every tag)

Task: translate every row's "en" per the style guide and the glossary.
A capitalised word in "en" that is no game name and sits where the player is addressed is a player's name a Collector send left in (the game glued it to other letters: "Take it from me, Elmargieama"). Write {name} there, never the word.
Write pipeline/batches/<batch>.draft.jsonl: one JSON object per line, {"ref": "<the row's ref>", "ja": "<Japanese>"}.
Every ref exactly once. Nothing else in the file. Do not print the translations back; reply only with the row count written.
```

For a quest, gossip, UI, plain-text book, item or spell batch, add the word-list rules ([Readings for a batch](#readings-for-a-batch)) and ask for `{"ref", "ja", "words"}` rows. For a redraft after lint, give the failing refs with their reasons and ask for only those rows to be replaced in the same draft file.

## Lint reasons

A draft row fails with one reason per problem (`translate_lint.py`; the name rules are in `lint_names.py`, the glossary reader in `glossary.py`):

- `missing` / `duplicate` / `unknown_ref`: the draft does not cover the batch one to one.
- `not_japanese`: no kana or kanji, or a simplified-only character. An English line that is only dots (`...`) may stay only dots (`……`).
- `tokens:<english>→<japanese>`: the `{name}` / `{class}` / `{race}` tokens differ in kind or count.
- `leftover:<token>`: a `$` code, an unknown `{word}` or any `<a/b>` pair (drafts are gender-neutral).
- `paragraphs:<ja>/<en>`: a different number of paragraphs.
- `alignment_failed:<word>`: a Latin word in the Japanese that the English does not have. The words of a `$G<male>:<female>;` code do not count as English: the draft writes one neutral form (`閣下`, `お前`), so `Sir` kept in the Japanese fails.
- `numbers_changed:<n>`: a number in the Japanese that the English does not have.
- `name_missing:<word>`: a capitalised word inside an English sentence (a name) that the Japanese does not keep in English letters. Glossary terms (titles and common nouns such as `the Captain`, races, classes), their plurals and hyphenated words led by one are translated, except directly before a capitalised name (`Captain Althea`, `King Magni`) or directly after one (`Dark Lady`, `Lion's Pride Inn`), where the title is part of the name. A profession name (`Skinning`) stays in English letters but does not make the title after it a name: `Skinning Trainer` → `Skinningのトレーナー`. A place or group word (`Temple`, `Bank`, `Council`, `Brotherhood`, …: `PLACES` in `lint_names.py`) joined to a capitalised word by `of` / `of the` makes one name (`Temple of the Moon`); a person title with `of` stays translatable (`the King of Stormwind` → `Stormwindの王`). A word after a quote, a dash, `<`, `>`, `)` or a line break starts a sentence and is not read as a name, unless it is a glossary word or a profession. A capitalised common noun used for emphasis (`for the Love of the Light`) cannot be told from a name: the row fails and ships English unless the word is reviewed onto the [not-names list](#not-names-list). Do not keep the word in English letters just to pass.
- `name_missing:<word>` on a title-case row: a word from the row's `names` that the Japanese does not keep in English letters. It also covers a glossary title word directly before a listed name (`Baron Aquanis`): `男爵Aquanis` fails `name_missing:Baron`. The title used on its own ("The Baron's Demise" → `男爵の最期`) is still translated.
- `markup_changed:<difference>`: an HTML book page whose Japanese does not carry the English's tags, with their attributes, in the same order.
- `stat_word:<word>`: on an item or spell row, a stat word (`health`, `Stamina`, …) kept in English letters on its own, or another spelling (`ヘルス`). Tooltips use the interface's Japanese (体力, スタミナ, …; the style guide's settled interface terms, `core/stat_words.py`). A stat word inside a name (`Mana Shield`, `Elixir of Agility`) is not read. On these rows a stat word the English uses on its own (`Increases Stamina by $s1`) is no name to keep, while one inside a name in the English still is.
- `slash:<a>/<b>`: a `/` between two Japanese words (`師匠/主人`): two renderings where one must be chosen.
- `counters:<english>→<japanese>`: the server counters (`$1997w`) differ.
- `placeholder_run:<text>`: a `$N<k>`, `$D<k>` or `$I<k>` with letters glued to its end (`$N1c1`).
- `value_index:<k>><slots>` / `duration_index:<k>><n>`: a `$N<k>` or `$D<k>` past the row's count.
- `slot_missing:N<k>`: the k-th value comes from a code the client fills in (`$s1`, `$1oa`, `${…}`) and the Japanese has no `$N<k>` for it.
- `duration_as_value:N<k>`: `$N<k>` on a duration (a bare number whose unit the Japanese would have to name).
- `duration_missing:D<j>`: a duration whose `$D<j>` is absent.
- `icon_missing:<k>` / `icon_index:<k>`: an inline icon `$I<k>` of the English is absent from the Japanese, or the Japanese has one the English does not (or writes it twice).
- Branch rows: `branch_skeleton` (the Japanese does not keep the English's `$?<cond>[…][…]` conditionals), `branch_index:<N|D><k>` (a placeholder in a branch that does not print that value), `v<i>:<reason>` (variant i fails a reason above against its own English), `branches_indistinguishable` (no variant could ever show, and no variant key tells the wordings apart).
- Tail rows: `tail_missing` (the English ends in a name list and the Japanese does not end in `$T`), `tail_unexpected` (a `$T` with no list), `tail_misplaced` (a `$T` that is not the one last token), `tail_chain` (the Japanese writes a `$?` or `$@` itself), `tail_breaks` (the Japanese head has a different number of line breaks than the English head).
- `speaker:<english>→<japanese>`: on NPC speech, the count of `%s` (the speaker's name, filled in by the client) differs, or the Japanese carries a `%` the English does not.
- `words:<problem>` / `words_unexpected`: the row's `words` fail the readings import's rules, or `words` sit on a kind that takes no readings (objective or area text).
- `glossary:<term>`: the English has a `required` glossary term (a race or class word) and the Japanese neither uses the glossary's rendering nor keeps the word in English letters as part of a name (`Murloc Warrior`).

## Not-names list

`pipeline/translation_not_names.tsv`. Book headings, letter greetings and title-case lines capitalise ordinary words (`An Overdue Package`), which `name_missing` reads as names. The list exempts a word on one batch row only:
```text
<ref>\t<word>\t<the English around it, for the reader>
0465fa9e36	Package	An Overdue Package -
```
The ref is the batch row's ref (the first 10 hex of the hash of the English as the drafter sees it), so an entry holds only while that English does. `#` lines are comments; a malformed line stops the lint.

How entries are made: after a lint pass, a reviewing model classifies each flagged word as a name or not, and when in doubt, a name, so the line ships English ([Principles §2](../architecture/principles.md#2-names-stay-in-english)). Only words classified as not a name are listed, one row and word at a time; then the failing rows are redrafted once and linted again. A word that recurs on many rows belongs in the glossary instead.

An entry whose word is a `required` glossary term, listed exactly as the lower-case term, also exempts that term from `glossary:<term>` on that row, for a word used in another sense ("a rogue apothecary" is a renegade, not the class). When in doubt, the class word.

## UI dictionary batches

Interface strings (`ui` type) are not a `cut` kind. The keys come from the curated `pipeline/ui_keys.txt`, their English from `make import-english` (while `forever_QUEST_BUILD` is set it refuses, [ADR-068](../adr/068-quest-cache-pinned-apart-from-the-tables.md): run `make import-tables CLIENT=forever`), and the draft is `{id, field, ja}` rows imported with `make import-draft TYPE=ui` ([ADR-014](../adr/014-machine-drafted-text-and-ui-dictionary.md)). How the Japanese should read (meaning in context, length, register, consistency, format, names) is the style guide's [Interface text](../content/translation-style-guide.md#interface-text-ui-strings) section; give it to the drafting model. Rules for a UI draft:
- one model per draft batch (a test lists each UI draft source and checks it);
- keep every format specifier (`%s`, `%d`, positional `%1$s` when the word order moves), colour code, `|A` atlas, `|cn` named colour and line break;
- one English, one Japanese: a key whose English another key already ships takes that Japanese, unless the key owns its Japanese on one screen (`UIStrings.OWN`, [ADR-037](../adr/037-staticpopup-dialogs-and-owned-keys.md));
- a word in a restricted family (a barber shop option, an auction category) gets the Japanese it means on its own screen;
- no human line is replaced.

Before the import, check the draft with `ui_lint` (from `pipeline/`):

```sh
python -m wfj.dev.ui_lint batches/<batch>.ui.jsonl
```

It fails a row whose key has no English, a key drafted twice, a line that is not Japanese, a line whose specifiers or markup differ from the English, and a key that would ship a different Japanese from another key the addon finds by the same English (`ambiguous:`; the rules `make check` and `make validate` apply, run early so the row is fixed in the draft). On a short label it also warns `too_wide:<width>/<limit>` and `register:<ending>`; a warning does not fail, it asks for a second look against the style guide. `python -m wfj.dev.ui_lint --shipped` runs the same checks over every shipped UI line.

**Reviewing UI lines.** To read the shipped interface text against the style guide (a quality pass, not a redraft):

1. `python -m wfj.dev.audit_batch cut --type ui --size 400 --out-dir batches/<dir> --prefix u` writes one row per (English, Japanese) pair with its keys, windows, widths, `ui_lint` warnings and `siblings`.
2. A reviewing model writes `<part>.verdicts.jsonl` per part (`match`, `correct`, `redraft`, `split`; `context` `screen` or `key`) and checks it with `audit_batch check`. Run one part first and read its corrections before the rest.
3. `audit_batch report batches/<dir> --out <report>` writes `audit.ui-draft.jsonl`, `audit.ui-base.jsonl`, `audit.ui-redraft.ids` and `audit.ui-split.jsonl`. Settle any term the parts spelled two ways (the style guide's settled-terms table), bring every line to it, and draft the redraft keys into the same batch.
4. A split key needs `UIStrings.OWN` and a widget that asks for it by name ([ADR-037](../adr/037-staticpopup-dialogs-and-owned-keys.md)) before its Japanese can differ.
5. `ui_lint` the batch with `--base batches/<dir>/audit.ui-base.jsonl` (it fails a key changed since the cut), `make import-draft … TYPE=ui REVERIFY=1`, `make check generate validate`, then the changed lines' word lists (below) and `make coverage`.

Counts from the first full pass: [the interface text audit](../research/2026-09-30-ui-string-audit.md).

## NPC speech

NPC speech (says, yells, whispers, emotes and boss emotes) is gossip-kind text keyed by the hash of its English ([ADR-035](../adr/035-ui-errors-frame-surface.md)). It is cut, drafted, linted and imported like any gossip batch, following the style guide's NPC speech section: keep every `%s` (the speaker's name) and no other `%`.

## Readings for a batch

Every batch that adds or changes shipped quest, gossip, UI, plain-text book, item or spell Japanese also writes those lines' word lists with meanings: the word card a player sees when pointing at a word ([Readings](../systems/readings.md), [ADR-036](../adr/036-readings-hover-word-lists.md), [ADR-039](../adr/039-word-meanings-written-in-context.md), [ADR-041](../adr/041-word-cards-on-window-labels.md), [ADR-044](../adr/044-area-text-and-book-word-cards.md), [ADR-108](../adr/108-the-frozen-tooltip-and-word-cards-on-tooltip-text.md)). Item and spell text shows its cards on a frozen tooltip. Objective and area text take none, and neither does an HTML book page (it keeps the client's layout).

**The entry.** Each word is a 5-item entry: `[word as written, its reading, dictionary form, reading of the dictionary form, meaning in this sentence]`. A word is the whole inflected unit; kana words that carry meaning are listed too; names are English and get nothing; no ASCII in a word; a kanji numeral and its counter are one word; a `$N<k>` inside a name is a placeholder. The meaning uses the game's own word where the Japanese translates it (倒して for "Kill …" → "kill (defeat)"), but never repeats the whole English line of two or more words ([Principles §4](../architecture/principles.md#4-the-addon-never-ships-stored-english)); a test checks this across the store. The import still accepts a 2-item entry (word, reading); `validate` then counts a word without a meaning.

**Something to annotate.** A line needs a word list when its Japanese holds a kanji, or kana beyond a bare particle or copula (は が を に で と の へ も や か よ ね な から まで だ です ー; `readings.annotatable`). A line holding a `|` escape (a colour code, `|n`) takes none; the reading box refuses such text.

**Readings in the draft row** (the default). The drafting model writes `words` beside `ja`: `{"ref", "ja", "words": [["少し", "すこし", "少し", "すこし", "a little"], …]}`.

1. **Lint** checks the `words` with the import's own rules: `words:<problem>` (a word not found after the previous one, no kanji, an ASCII character, a non-kana reading) and `words_unexpected` fail the row. A row with something to annotate and no `words` passes with a warning. `"words": []` on a row with nothing to annotate counts as no `words`.
2. **Expand** also writes `<name>.words.jsonl`, one `{type, id, field, ja_hash, words}` row per target.
3. **Import the lines first** (`make import-draft`, `make check`, `make generate`): readings are pinned to the Japanese as it ships.
4. **Import the readings.** `wfj readings import batches/<name>.words.jsonl --model <model id> --batch <name> --dry-run` lists every rejected row with its reason (for example `written for Japanese that has since changed; export it again`, or `written for a variant that does not ship`, when a hand-written line still wins). Fix the rows, then run it without `--dry-run`. A `correction` reading is never replaced.
5. **Generate and validate.** A word the line uses more than once needs no second entry: the import copies its entry to each further place. `make validate` fails on a reading that still misses a repeat (`wfj readings fill-repeats` fills them). It checks every reading, prints stale ones, the lines still owed one (`validate: readings: N <type> lines with words to annotate have none: …`) and, per type, the words without a meaning.

**The meaning numbers file.** `make generate` gives each new meaning the next free number and appends it to `data/reading/meaning-numbers.tsv` (`generate: N meanings numbered for the first time`). Commit that file with the batch, beside the generated Lua. A meaning keeps its number, so a batch changes only the Reading files that use its words and the last Gloss file ([ADR-060](../adr/060-stable-meaning-numbers.md)). `make validate` fails when the file is missing or is not what `generate` would write; run `make generate`, never edit it by hand.

**Lines that got Japanese without words** (a line whose Japanese changed, a row lint warned about) take a separate flow after the lines are imported and generated:

1. **Ids**: one per line (quest ids, 16-hex gossip keys, UI string keys, book page ids, or item or spell ids).
2. **Export**: `wfj readings export --type quest|gossip|ui|book|item|spell --ids <file> --out <file>`, one row `{type, id, field, ja, ja_hash, en}` per shipped line with something to annotate and no current reading (a line holding a `|` escape is left out: it takes no readings). `--all` takes every such line; `--class machine|human|correction` keeps only lines whose shipped variant has that class. `en` is batch input only: the import ignores it and it is never stored or shipped.
3. **Words**: the model adds 5-item `words` to each row, keeping `ja_hash`, and saves `<name>.words.jsonl`.
4. **Import, generate, validate** as above. For a large pass, have a second model check a random 100 words per round against a pass bar before importing.

**Tooltip lines** (item and spell text) are written a sentence at a time. Tooltip lines repeat each other by the sentence, apart from an English name or which number a placeholder stands for, so each sentence is written once and every line is built from its sentences.

1. **Reuse first**: `make tooltip-words` builds every line that is made of sentences already written (`wfj readings spread`) and lists the sentences still to draft in `build/tooltip-words-owed.jsonl`. `make import-draft` and `make report-apply` run it, so a new or changed tooltip line that says nothing new gets its word list with no drafting.
2. **Export**: `wfj readings export-tooltips --out batches/<name>.jsonl`, one row for each sentence nobody has written yet (`--all`: every sentence). A row is `{type: "piece", id, field: "text", ja, ja_hash, line, en?}`: `ja` is the sentence, `line` the first line that holds it, `en` that whole line's English for context. A line holding an escape sequence is left out and listed (`left out spell <id>/description: holds an escape sequence`).
3. **Words**: the model adds 5-item `words` to each row, as above. A row is one sentence; its `en` is the whole line's English, there for context only.
4. **Import**: `wfj readings import-tooltips BATCH --model MODEL --batch NAME` (try `--dry-run` first). A bad row is rejected with its reason and its lines wait; of two rows for the same sentence the first stands (one with other words prints `duplicate`); a sentence no shipped line holds prints `unused`; every line whose sentences are all written is built, except a line whose sentences all hold no word and one where a meaning carries the line's whole English (each printed `not built`). A line built over a correction written for older Japanese prints `replaced`. Join the parts of a round into one batch file before importing.
5. **Spread** alone: `wfj readings spread --dry-run`, then without `--dry-run`, builds a line added or changed later from sentences already written. A line with a current reading of its own, a correction among them, is left alone.
6. **Generate and validate** as above. The words are checked against the line as it ships (a hand-written line with its manual breaks joined).

**Fixing a wrong reading: `--correction`.** Write the line's whole fixed `words` list with its current `ja_hash` and import it as a correction:
```sh
wfj readings import batches/fixes/<name>.words.jsonl --correction --by <who wrote the fix> --date YYYY-MM-DD [--note "<what was fixed>"] --dry-run
```
Each row becomes a `correction` record (`translator` = `--by`, source `correction@<date>`, `corrects` = the record it replaces). A line with no reading yet is rejected (`no reading to correct`) and takes the normal import. A later machine import never replaces a correction; a translation change still makes it stale.

**A translation change makes its reading stale.** `validate` prints it and `generate` stops shipping it; export the line again and re-import.

### Resolving a readings merge conflict

Two branches that both import readings conflict only in generated or reading files: `data/reading/*.jsonl`, `data/reading/meaning-numbers.tsv` (both branches added meanings at its end), the addon's `Data/Reading/*.lua` and `Data/Gloss/*.lua` (most often the last Gloss file), `Data/Meta.lua` and the TOC's generated block. Never hand-merge them:

1. Take `origin/main`'s side of those files.
2. Re-run `wfj readings import` on this branch's `.words.jsonl` files. A row written for Japanese that has since changed, or for a variant that does not ship, is rejected: export that line again and write its words anew.
3. `make generate`, then `make validate`. `generate` numbers this branch's new meanings after main's, so they take new numbers.

## English word cards for a batch

The English word cards ([Readings → English word cards](../systems/readings.md#english-word-cards), [ADR-081](../adr/081-english-first-and-english-word-cards.md)) are generated from the readings and each line's English, so a batch needs no drafting for them. One table does not follow by itself: the pronunciation table holds only the words a card can show, and new English or new readings bring new words.

After a batch or a re-pull that changes English or readings, once the readings are imported:

```
make pronunciation
make generate
```

`make pronunciation` fetches the CMU Pronouncing Dictionary at its pinned commit into `build/cmudict/` (once; the file is not committed) and rewrites `data/english/pronunciation.tsv`. It prints how many card words have a pronunciation. `make generate` then writes the `Data/English/` files. Commit `data/english/pronunciation.tsv` and the generated `Data/English/` files with the change. A word the dictionary does not have shows its card without the pronunciation part; nothing fails for it.

`make english-cards` prints, per surface, how many of the words that can take a card get one, and the words that most often get none. `make coverage` writes the same numbers into [Coverage](coverage.md). A common word that shows up high in that list and has one plain Japanese word can be added to `data/english/common-words.jsonl`, one line with `word`, `ja`, `reading` and `provenance`.

## Voice for a batch

Every batch that changes shipped Japanese the voice reads (quest offers, progress and turn-ins, greetings, gossip, plain-text book pages) also remakes that audio, the way it writes readings ([Voice over](voice.md), ADR-062). `make import-draft` never makes audio: it ends with `make check`, the tooltip words, `make names` and `make voice-owed`, which lists the files the batch now owes. The audio is the round's last step, after every batch, readings and names are in: count the lines, characters and cost, wait for the maintainer's yes, then `make voice-generate VOICE_GO=1`. It makes exactly the files whose Japanese changed or that are missing, then commits and pushes them to the audio repository and writes the audio pin. Commit `data/voice/audio.jsonl` and `pipeline/voice-audio-commit.txt` with the round. It needs a way to read the cloned voices (the Modal client and login set up by `make voice-modal-setup`, or `VOICE_LOCAL=1` with the engine environment from `make voice-qwen-setup` to read them on this machine) and the audio store (`build/voice`, a checkout of the voice audio repository) on its `main` branch; without either it stops and says what is missing. Without `VOICE_GO=1` nothing is sent to Modal ([Voice over](voice.md), "Estimating time and money"). `test_audio_in_step` fails a pull request whose voiced lines have no audio, or audio made from other Japanese.

## Names for a batch

Every name the game shows has a line in `data/name/` with its Japanese and reading ([Data model](../architecture/data-model.md), [ADR-078](../adr/078-japanese-names-keyed-by-english-and-kana-voice-lines.md), [ADR-082](../adr/082-names-spelled-from-the-english-and-the-voice-reads-its-own-text.md)). The Japanese is for the voice (its [engine text](voice.md#what-the-engine-reads) and [kana lines](voice.md#kana-lines)) and for the names setting, which shows names in Japanese on screen when the player chooses it ([ADR-106](../adr/106-names-shown-in-japanese-on-screen.md)); by default names stay English. A batch never puts a Japanese name into prose: names in translated text stay in English letters, as the style guide says.

A name's Japanese is never drafted or translated. It is the katakana spelling of its English, put together in code (`wfj.core.respell`) from the one spelling each English word has in `data/name/words.jsonl`: Black Dragonflight is ブラック・ドラゴンフライト, Hallow's End is ハロウズ・エンド, The Argent Dawn is アージェント・ドーン. A leading "The" is left out, a possessive follows the sound its word ends in (Light's is ライツ, Marduk's is マルドゥクス, Bingles's is ビングルゼズ, the rest take ズ; a word ending in ス has its possessive as a line of its own in `words.jsonl`, `death's`), words are joined with `・`, a tag in brackets is left out, a roman numeral after the first word becomes a digit, a single letter is read by its letter name (2P is 2ピー), digits stay digits and `&` is アンド. Only a word is ever drafted, and only once.

**`make names` after every data flow.** `make names` runs, in order:

| Step | What it does |
|---|---|
| `wfj names collect` | Every English name from `data/english`, the VMaNGOS database when `VMANGOS_DB` is there, item name suffixes and flight points from Forever's pinned client tables, the creature names of the scan's creature pass when `SCAN_CREATURES` is there (`make scan-names-copy WOW_DIR=…` copies the scan's saved file), and the Latin runs in shipped quest, gossip, book, objective, area, item and spell Japanese and the voiced error lines. A new name comes in `missing`. |
| `wfj names learn-spellings` | A word with no spelling takes it from a katakana name that has as many parts as words. |
| `wfj names respell` | Every name a person did not write is written again from the spellings of its words, its reading with it. A new name whose words all have a spelling is finished here, with no drafting. A player's own fix (`correction`) is kept. A name with a word nobody has spelled is left and counted. |
| `wfj voice kana` | Every voiced line's kana line, from the readings and the names. |

`make import-english`, `make import-collector`, `make collector-intake`, `make import-draft` and `make report-apply` run it. While a name has a word with no spelling, `tests/python/test_names.py` fails, and so does `tests/python/test_voice.py::test_no_voiced_line_hands_the_engine_latin_letters` when a voiced line says that name; a translation that adds an English name to prose brings a new name too. CI checks the names from `data/english` and prose; the VMaNGOS names (creatures, objects, areas, factions, maps, NPC titles) and the client-table names (suffixes, flight points, item sets) are only gathered when `make names` runs on a machine with those inputs, so run it there after a database update or a re-pull.

**After a readings import, `make names` again.** A kana line is built from the readings too, so a batch whose readings are imported after `make import-draft` (the usual order) leaves its changed voiced lines without kana until `make names` runs once more; `tests/python/test_kana.py` fails until it does. Run the names and kana commands one at a time: each loads the whole store, changes it and writes it back.

**The round for new words.** When `names respell` reports names with a word with no spelling, from `pipeline/`:

1. **Export the words.**
   ```bash
   python3 -m wfj names export-respell --out batches/names-respell --size 1000
   ```
   Rows `{"en", "count", "examples"}`: each word with no katakana spelling that a name is built from, once, in lower case, with how many names carry it and up to five of them. A row whose `en` ends in `'s` (`death's`) is a word ending in ス that a name uses as a possessive: its `ja` is the whole possessive as it is said (デスズ for a th, ノービセズ for an s, x or ce), and the import writes it as a line of its own, like any word.
2. **Draft.** The model writes `ja` on each row: the word's katakana, spelled from how the English sounds, never a translation (Tiger is タイガー, not トラ), and the singular for a plural (Raptors is ラプター). Small words are spelled too (of is オブ, and is アンド).
3. **Import.**
   ```bash
   python3 -m wfj names import-respell batches/names-respell/respell-000.jsonl --model <model id> --batch <name>
   ```
   Each word gets one checked line with source `draft-names-<name>@<date>`. A row is rejected (exit 1) when its `en` is not one word, its `ja` is not katakana, or the word already has a different katakana spelling. `--replace` (a fix round) lets a row change a word's spelling, never one a person wrote. `--dry-run` writes nothing.
4. **Finish.** `make names` again (`respell` now writes every name that waited on those words, and the kana lines pick them up), then `python3 -m wfj names check` (it must print 0 problems: it reports a name that is not the spelling of its words, a word whose spelling is not katakana, a name with a word with no spelling, and the shape, case and reading problems; `validate` runs the same), `make generate` (it writes `Data/Names/`, which the TOC does not list) and `make validate`. Commit `data/name/`, `data/voice/kana.jsonl` and the generated files with the batch.

**Fixing a spelling.** A spelling is one line in `data/name/words.jsonl`. Change it with `import-respell --replace`, then `make names`: every name that holds the word is written again, and the voice remakes the lines that say those names.

**The older commands.** `names export` / `import` (whole names), `names export-words` / `import-words` and `make hearthstone` (Hearthstone's card names, ADR-078) are still in the pipeline, but `respell` writes every name a person did not write from its words, so a drafted or Hearthstone name does not last, and `names check` reports a word whose spelling is not katakana. They are not part of a round.

## Fix-report batches

A player's fix report is a small batch of its own: `make report-intake ISSUE=N` writes the triage, a drafting model writes the decisions (the style guide and the readings rules above apply to every line it writes), and `make report-apply ISSUE=N MODEL=…` imports them. Apply runs the status rules (`check_type`: Japanese, names, numbers, tokens) on each changed line and refuses one that would not ship; `translate_lint` is not run. Runbook: [Fix reports](fix-reports.md).

## Verify

- `translate_lint` ends `lint: N ok · 0 failed`, or the failures left out are the ones listed.
- `make import-draft` prints `added` + `appended` equal to the expanded line count (`replaced` when re-importing lines under the same name).
- `make check`, `make generate` and `make validate` pass; `make stats` shows `shipped by provenance: … machine N` higher by the lines that passed `check`.
- `make validate` lists no line owed a reading from this batch.
- After `make pronunciation` and `make generate`, `git status` shows no further change under `data/english/pronunciation.tsv` or `Data/English/` on a second run.

## Rollback / troubleshooting

- **Undo an uncommitted batch:** discard the working-tree changes under `data/` and `addon/WoWForeverJapanese/` (`git restore`, and remove new files there). After a merge, revert the PR and regenerate.
- **`draft: --name must be lowercase letters, digits and dashes`**: also raised for a name over 31 characters; shorten it.
- **`draft name '…' must end in -sg<N>`**: the name's version differs from the style guide's `version:`; use the current one, or re-cut if the guide was bumped after the batch was cut.
- **`no 'version: sg<N>' line`**: the style guide lost its version line; restore it (a test guards it).
- **`ref collision`**: two different English texts share a ref prefix. Stop and report it; do not edit the batch file.
- **`cannot find data/SCHEMA`**: run the tool from inside the repository (`pipeline/`).
- **`make import-draft` refuses** (unknown type, bad name, non-integer id, duplicate or invalid row): nothing was written; fix the import file and rerun.
- **`draft: --reverify: no English for N row(s)`**: the row names an (id, field) with no English. For UI, add the key to `pipeline/ui_keys.txt` and run `make import-english` first, or drop the row.
- **`draft: --reverify: N row(s) have a hand-written variant not ruled reject`**: the line needs a ruling before a redraft can take it over, or drop the row.
- **`draft: --reverify: N row(s) rank below another variant`**: another variant would keep shipping over the drafted text (an older draft under a higher `-sg<N>`). Rule that variant reject or redraft under its style version. A draft that writes again the text an older machine draft holds (the English went back to an earlier wording) is not refused: that variant takes this draft's provenance, so it is the newest import and ships.
- **`draft: --reverify: N row(s) lose to a variant ruled accept`**: move the `accept` ruling onto the redraft, then re-verify.
- **`--reverify is for ui, quest, objective, area, item, spell only`**: the flag was passed with another `TYPE`.

## Re-pull records

What each Forever build changed in the shipped text, measured by `make import-english` and `make check` against the
previous build, with what was drafted for it. The round's batches follow the steps above.

### 1.60.1.70938 → 1.60.1.70959, with nine players' sends (2026-11-18)

Read from the caches the client saved at its exit on 2026-11-18, after the WFJScan sweep and its slow recheck. A first
pass ran earlier that day on the caches a `/reload` had saved while the game was open; the exit's quest cache held the
same quests, and its hotfix cache moved one stat line on three items and a spell and added one spell.
Quest cache: 5,530 records (5,421 quests and 109 placeholders), read with 70938's layout, pinned again for 70959 (four
records carry 96 after their string lengths); 318 quest ids it holds that 70938's cache did not, and 3 that 70938's
held and this one did not answer (859, 7939, 99234). Client tables: 63, with the hotfix cache of that exit (5,755 rows
replaced, 5,577 added, 6 removed). The wago.tools cross-check: no value differs; the rows wago has and ours lacks are
the same encrypted sections as on 70938 (ItemSparse 26, Spell and SpellName 357, ItemEffect 24, QuestV2 12,
GlobalStrings 1, SpellItemEnchantment 1); QuestV2's highest id 99,670. The UI extract: 4,496 files, 14 differ from
70938 (the mail window's cash-on-delivery button gains a tooltip while that service is off, the micro menu's alert
order, the bags' controller navigation, the addon list's name format, a link colour, the tutorials' load list); none
moves a window the addon hooks. The mail tooltip's string is not in this build's string table and is not listed. The
creature cache: 978 records, read with 70938's layout, pinned for 70959. Served text: no new column. Client-table rows:
six new NPC lines, shipped by the gossip surface.

The import order of 70888 again (`make import-shared-english`, `make import-client CLIENT=forever`, `make
import-served`): no line fell back to Classic Era's English.

The English Collector: the maintainer's file (2 gossip lines and 5 quest texts added) and nine players' sends, issues
#162, #165 to #168, #170, #172, #173 and #176, read with `make collector-intake ISSUE=N`: 79 gossip lines, 43 quest
texts, 1 item and 64 NPC names added, 12 quest texts replaced, nothing rejected. Five quest texts that a send recorded
with the player's race or the character's gender form written out ("skyborne" for `$r`, "lass" for "lad", "sister" for
"brother") keep the wording they had: the turn-ins of quests 153, 1638, 91282 and 94947 and the progress of 92551.

| Type | Reworded (shipped line now stale) | English the build no longer serves (stays stale, listed) | Drafted |
|---|---|---|---|
| quest | 8 machine lines redrafted (4 turn-ins, 3 progress, 1 objectives); 2 lines that failed the rules before were redrafted too (92551 progress, which held a written-out race, and 91282's turn-in, which named another keep) | none | 83 titles, 67 objectives, 66 descriptions, 21 progress, 27 turn-ins; word lists for all, and for 98 lines of quests that started shipping |
| gossip | 0 | none | 81, with word lists |
| item | 4 machine lines redrafted (3 of them replacing a wording ruled accepted before, now ruled `reject` as superseded), 3 re-verified unchanged ("Increases" became "Increased"); 2 hand-written lines whose effect the build replaced (22345, 22401) ruled for a redraft and redrafted | 51 hand-written stat lines (49 of the translators' and 2 corrections: critical strike, hit, haste, dodge, parry, attack power): the build draws those stats itself and the items carry no such effect text | 9 descriptions |
| spell | 8 machine lines redrafted (1 replacing a wording ruled accepted before), 1 re-verified unchanged | none | 9 descriptions, 3 auras |
| ui | 0 | none | 5 rank titles of the challenges page and the icon picker's 3 filter words, in the Japanese the same English already ships |
| objective, area, book | 0 | none | 5 objectives (18 that are only a mount's name listed in `pipeline/objective_names.txt`), 4 areas; the 11 book pages are pictures or a name with dates, nothing to translate |

Names: 19 words in new names had no katakana spelling and were spelled; `wfj names check` is 0. Voice: speakers, voice
sets, display ids and casting were matched to Spoken's newest corpus; it named a set for 9 new speakers and moved no
voice. 14 new speakers were given a casting profile.

### Fourteen players' sends on 1.60.1.70959 (2026-11-21)

Issues #178 to #181 and #183 to #192, read with `make collector-intake ISSUE=N` after the change that reads each
quest line in its own NPC's voice was merged. The sends also carry, for each quest window, the NPC's id, sex and
display id. The new lines were drafted with their word lists; three turn-in texts and one objectives text that the
merge had dropped were drafted again. A creature pass in game answered 428 of 428 NPCs the voice had no model for;
their displays, races and sexes come from the client's creature cache.

### 1.60.1.71542 → 1.60.1.71619, with twenty-seven players' sends (2026-12-28)

The sends (#362 to #365 and #367 to #389) carry 1,533 entries from five builds, 1.60.1.71309 to 1.60.1.71619, most
of them from 71619 and 71542. They were imported first; one send had two `label_only` lines refused, the other 26 nothing.
Two NPC lines were put right by hand: a send writes `$C` wherever its recorder's class word stands, and "a rogue arcane
anomaly" (recorded by a rogue) and "had a mage working for them" (recorded by a mage) both arrived as a second key
beside the line that already ships with the plain word. The new keys were dropped and their NPCs added to the lines
that ship. Sends also undid earlier hand fixes: a woman's game records "thank you miss!" where the stored line holds
`$Gmister:miss;`. The intake now keeps a stored line that holds both forms when a send records the woman's form.
A woman priest's send also wrote "priestess" where the turn-ins of 5650 and 5658 hold `$C`; those two keep the
English and Japanese they had. Two interface strings seen in chat were added: the line for
dismissing a pet and the refusal after entering too many instances.

Quest cache: 5,893 records, 142 of them placeholders, read by the layout of 69913 with a second padding width (8
records carry 96 bits after the string lengths). Against 71542: 14 new quests, no changed record, and 31 quests this
cache did not answer, which keep their English. Creature cache: 10,396 records, a new layout pin. Client tables: the
wago.tools cross-check compares 19 tables and finds no value that differs; every row wago has and the install lacks is
an encrypted one (ItemSparse 89, Spell and SpellName 930, QuestV2 92, ItemEffect 55, the same sections as on 71542),
filled from wago.tools by `make tables-locked`. Against 71542 the tables hold 10 more items, 8 more spells, 17 new and
62 fewer broadcast texts and two new interface strings, the Prefer TCP option and its tooltip. The UI extract: one
file differs (the network settings, for that option). Served text: no new column. Client-table rows: 15 new NPC lines,
listed as `gossip`; 10 of them were not in the store yet.

The import order of 70888: no line fell back to an older source, and no line that shipped stopped shipping. The
maintainer's Collector file added nothing new.

| Type | Reworded and drafted again | Stays as it was, listed | Drafted |
|---|---|---|---|
| quest | 4 turn-ins, 2 progress, and the turn-in of 5513, where a woman was called 兄弟 | the descriptions of 7795, 7800, 7805, 7811, 7818, 7823, 7824 and 7836 stay stale: the build serves no English for them | 13 titles, 11 objectives, 11 descriptions, 24 progress, 46 turn-ins |
| gossip | none | 6 lines in in-game languages (one of them new) and two that only call out the name Umbrinoth, in `pipeline/gossip_left_english.txt` | 81 |
| item | 11 lines (two came out as they were) | 277519 and 279976, as before | 4 |
| spell | 3 descriptions (one came out as it was) | the 44 descriptions and 11 auras that cannot be drafted, as before | 8 descriptions, 6 auras |
| ui | none | none | 4 (Prefer TCP and its tooltip, two chat lines) |
| objective, area, book | none | the 11 book pages (pictures, or a name) | 3 objectives |

Nine of the eleven reworded item lines are on items with a random property (11965 to 12042, 15222, 250524): a send
records the tooltip of the one copy its player held, so each round's English for them is another property's line.
Two of this round's redrafts were word for word what an older draft had written for the same English, which the
import refused as ranking below the newer draft; such a redraft now takes the new draft's provenance and ships.
Quest 94877's turn-in has two texts in the game: sends recorded "You do your Alliance proud, $R" on 70888 and on
71619, and "You do your people proud, $N" on 71427. The store holds one English per line, so it follows the newest
send.

Names: 8 words spelled (Doomwarden, Groverunner, Warhide, Al'aro, Bathel'daelune, Bruisers, Moonstones, Nazjatar).
Word lists: 195 quest, NPC and interface lines (2,988 words) and 2 tooltip sentences. Speakers: 14 new; they and one older speaker were given an age; the newer Spoken commit changes no voice
set, and 13 lines take the speaker a player's quest window showed.

Voice: 126 files made from 114 lines of text (8,865 characters), last, on the maintainer's yes, in two runs. The first read 30 lines; then both reader cards went silent after the last model call of their second batch, with no error, and the run was stopped after 30 minutes (about $0.75 billed). A card call was allowed an hour then; it is 900 seconds now, and a card prints a line when a batch starts, is written and is committed to the volume. The second run read the other 84 lines from the same run folder in 334 seconds with none failed.

### 1.60.1.71346 → 1.60.1.71542, with fifty-two players' sends (2026-12-22)

The sends (#299 to #307, #310 to #319, #321 to #326, #329, #330, #333 to #349 and #351 to #358) carry lines from six
builds, 1.60.1.71091 to 1.60.1.71542, most of them from 71346, 71427 and 71542. They were imported first, none refused. Two lines were put right
by hand. A send recorded an item line before the client had filled it in, so its whole text was `Use:`; the intake now
refuses such a line (`label_only`). And a second key for one greeting ("forest $R population", recorded by a troll
beside the "forest troll population" that already ships) was dropped. Quest 7790's turn-in, recorded by a Skyborne
player, had `$R` where the quest speaks of two Skyborne elves; its English is back to the word. The intake can only put
such a word back when it has an earlier line to compare with, and here there was none.

Quest cache: 5,911 records, 143 of them placeholders; 202 quests with earlier English that this build did not answer
keep it. Client tables: the wago.tools cross-check finds no value that differs. The rows wago has and ours lacks are the
encrypted sections (ItemSparse 89, Spell and SpellName 930, ItemEffect 55, QuestV2 92, GlobalStrings 1,
SpellItemEnchantment 1). Every round before this one listed them and went on. Players see those items and spells, so
they are now added from wago.tools (`make tables-locked`, 18 tables; the ids are in `pipeline/locked_rows.tsv`), and the
import stops when they are missing. QuestV2's highest id is 100,489. The UI extract: 3 files differ from 71346 (the language list,
the shared XML's file list and a new shop file); none is a window the addon hooks. Served text: no new column.
Client-table rows: 49 new NPC lines, listed as `gossip`. Eight of them no send had carried, and 19 older rows were in the
same state, although the table holds their whole English and an NPC line's key is only the hash of that English. The
tables import now adds such a row itself (`--gossip-rows`), so the 27 ship from this round on. The table names no
speaker, so they get no voice until a send shows who says them.

The import order of 70888: no line fell back to an older source. The maintainer's Collector file added 2 quest texts and
3 quest NPC records. The build empties 24 old placeholder quests, whose stand-in English (48 lines) is gone; only one of
them shipped Japanese (5659, three lines).

| Type | Reworded and drafted again | Stays as it was, listed | Drafted |
|---|---|---|---|
| quest | 14 turn-ins, 5 progress (five came out as they were) | the descriptions of 7795, 7800, 7805, 7811, 7818, 7823, 7824 and 7836 stay stale: the build serves no English for them; three hand-written turn-ins (5922, 5928, 5930) were read again and kept | 121 titles, 109 objectives, 109 descriptions, 49 progress, 62 turn-ins |
| gossip | none | one line in an in-game language | 94 from the sends, 27 from the tables |
| item | 22 lines | 279976 (too many forms of one line); 277519 (a branch the cutter cannot place); 20221's only English was the bare label `Use:`, so it stopped shipping | 105, and 65 more from the encrypted rows, among them 266147 and 266153, which two players had sent |
| spell | 47 descriptions and auras | 1454, hand-written, kept; 44 descriptions and 11 auras that cannot be drafted (below) | 43 descriptions, 24 auras, and 670 lines from the encrypted rows |
| ui | 3 (the Health tooltips) | none | 6 (three PvP flag lines, two in-game mails, one cast error from the encrypted rows) |
| objective, area, book | none | 11 book pages (pictures, or a name) | 22 objectives |

57 tooltips stay English, each with its reason in [Coverage](coverage.md): 35 include a spell that
is not in the build or has no text (Feral Charge, 1238122, among them: it includes the buff text of a spell that has
only a description), 9 hold a code the tables cannot fill, 9 have too many forms of one line, 2 have branches the cutter
cannot place, one counts something the tooltip does not print, and one includes itself. 63 rows of the encrypted achievement, map and group
finder tables are names or developer rows, listed in `pipeline/family_rows.txt`.

A finished translation that does not ship now needs a written reason (`pipeline/held_lines.tsv`, checked by
`make validate`). Writing the list found four lines that only needed redrafting: the turn-in of 8391, the progress text
of 90, and the objectives and description of 6606. The other 22 are listed: one is a place name alone, and the rest
have no English on this build.

Item 17067 has a row again on this build. Its hand-written line, held back until now because the item had no English,
wrote the duration and a cooldown as numbers, so it was ruled out (a baked number) and ships the Japanese of item 13353,
which has the same English. Two quest objectives with the same English (478948 and 478949) must share one Japanese
text; the new one takes the shipped one's.

Four hand-written lines carry a new reject ruling, none of which had shipped: 17064 (another item's set bonus) and 18204,
18205 and 18813 (no English on this build). A review of the drafts then changed 20 quest and NPC lines (a wrong noun, a
woman's line in a man's speech) and gave five Collector lines both forms of the word for the player (`$Glad:lass;`): a
send records only the form its player saw.

Names: 263 words spelled. A game typo is kept as the game's ("fromRime Slam", "snowlder") and the Japanese says what is
meant.

Voice: 259 files (226 new, 33 changed) read from 235 lines, 22,852 characters, and timed last, none failed. The 98
speakers with no known race or gender still get no voice.

### 1.60.1.71139 → 1.60.1.71346, with thirty-nine players' sends (2026-12-09)

The sends showed two builds since 71139: 1.60.1.71309 and 1.60.1.71346. They were imported first, while the scan
ran: issues #255 to #258, #260 to #289, #291 to #293, #295 and #297, none rejected. Then the tables, first from the archive
alone (the hotfix cache on disk was 71139's and is refused), with `forever_QUEST_BUILD` set to 71139, and again with
the hotfix cache the scan's exit wrote.

Quest cache: 5,578 records, the WFJScan sweep without the slow recheck; read with 71139's layout and pinned again for
71346 (eight records carry 96 after their string lengths). 35 quest ids it holds that 71139's cache did not (5063,
5067, 5068, 5524, 7907, 7927 to 7929, 7939, 7941 to 7943, 8115, 8122, 8223, 8484, 8999 to 9002, 9004 to 9006, 82016,
82081, 82093, 82094, 93314, 95751, 96916, 96917, 100360 to 100363), and 171 that 71139's held and this scan did not
answer (the slow recheck was skipped); their English stays at the build that last answered them. The creature cache:
26 records (no creature pass), all read with 71139's layout, pinned again for 71346; for the 20 creatures VMaNGOS also
has, 19 first displays agree. Client tables: the wago.tools cross-check finds no value that differs; the rows wago has
and ours lacks are the encrypted sections again (ItemSparse 26, Spell and SpellName 356, ItemEffect 24, QuestV2 12,
GlobalStrings 1, SpellItemEnchantment 1); QuestV2's highest id 100,363 with the hotfixes (99,670 in wago). The UI
extract: 8 files differ from 71139 (Edit Mode's raid size options, a nil guard on the navigation distance text,
generated API docs); none is a window the addon hooks. One new interface string, `SPELL_FAILED_CUSTOM_ERROR_6017`.
Served text: no new column. Client-table rows: 89 NPC lines only 71139's hotfix cache carried are gone from the
family list (their English stays).

The import order of 70888: no line fell back to Classic Era's English. The maintainer's Collector file held nothing
newer than 71139 (214 entries). The quest cache itself was imported last, once the checks showed it had only been read:
it stamped every quest text it answers with 71346 and brought English for seven quests no other source had (82016,
82093, 82094, 93314, 96917, 100360 to 100363). Against main, English added: 200 NPC lines, 414 quest texts (324 from
the sends, 37 from the quest cache, 39 from pfQuest, 14 from VMaNGOS), 9 objectives, 15 item and 42 spell tooltips, 22
interface lines (21 of them lines the client writes into chat that the sends found: `/chathelp`, the duel countdown,
a game pad joining, a pet added to the journal, a raid icon set, an instance reset notice) and 173 creature names; changed: 15 quest texts, 14 item and 39 spell tooltips (the Tier 1 set bonuses reworked,
stat lines worded "Increases Spirit by $s1."). 1,627 quest NPC records were added.

Stale: quest 153's hand-written turn-in kept (the English is back to `$R`); 43 machine lines redrafted. Two
hand-written item lines whose English changed without going stale were rejected and drafted again (13392, 12967), found
by `wfj.dev.tooltip_english_changed`, added in this round, which also listed 13 machine tooltip lines (ten random-roll rings among them) that were drafted again. Quest 257's turn-in held a player's name ("Elmargieama"): the
template glues the name to "ama" (`$nama`), so the Collector left it in; its English is back to the template and the
intake now keeps a template a send only fills (`fills_name_slot`). The hand-written description and objectives of
quests 5063, 5067 and 5068 were cut short (their item lists end part way), so they were ruled reject and drafted
again. Three lines that shipped on main and stopped shipping were caught only by the checks: quest 6602's turn-in
(Rexxar's line is rewritten on Forever; the hand-written line and its correction ruled reject, drafted again) and quest
8193's progress text (now every Sunday, the first 250 people; drafted again) changed English; quest 93161's turn-in
came back from a Skyborne player's send with "the $R Isles" for the Skyborne Isles, because the intake did not know
the word a Skyborne character prints for `$R`. The intake now does (`_printed_race`), and 93161 and 94947 keep the
English and Japanese they had. New Japanese: 631 lines and 19 tooltip sentences' words; 16 lines stay as the game writes them (4 gossip lines in
in-game languages, listed in `pipeline/gossip_left_english.txt`, the place name "Auberdine" said alone, 11 image-only
book pages). Names: 28 words spelled (16 of them the `/chathelp` commands, spelled as earlier rounds spelled slash
commands); the voice's kana lines rebuilt; 20 new speakers given an age. Voice: 703 files made and timed last, on the maintainer's yes (DonData moved to f3de78e on the way, which cast no line differently).

### 1.60.1.71037 → 1.60.1.71139, with thirty-seven players' sends (2026-11-30)

Read from the caches the client saved at its exit on 2026-11-29, after the WFJScan sweep and its slow recheck
(finished 2026-11-26) and the creature pass. The tables were extracted with that exit's hotfix cache.

Quest cache: 5,714 records, read with 71037's layout and pinned again for 71139 (four records carry 96 after their
string lengths); 23 quest ids it holds that 71037's cache did not (820, 988, 5521, 6003, 7508, 8379, 8381, 8382, 8869,
9007 to 9014, 9031, 96601, 96915, 97267, 98917, 100282), and 36 that 71037's held and this build did not answer (534,
612, 856, 1662 to 1664, 3023, 3401, 3404, 3405, 3581, 5520, 5523, 5686, 5687, 5691 to 5693, 5704 to 5706, 8484, 8999
to 9002, 9004 to 9006, 9362, 82060, 82081, 84550, 93173, 93733, 96020); their English stays at the build that last
answered them. Client tables: the wago.tools cross-check finds no value that differs; the rows wago has and ours lacks
are the encrypted sections again (ItemSparse 26, Spell and SpellName 356, ItemEffect 24, QuestV2 12, GlobalStrings 1,
SpellItemEnchantment 1); QuestV2's highest id 99,670. The UI extract: 9 files differ from 71037 (the mail window
enables Cash on Delivery in a nested check, controller support on the world map footer and the PvP ready dialog, the
profession recipe list's craftable count, the shop's product cards, the character copy and account reactivation
screens); none moves a window the addon hooks and none adds text. The creature cache: 15,588 records, a new layout
pinned for 71139 (two creatures carry 18 and 76 looks, so a creature may now hold up to 128). Served text: no new
column. Client-table rows: 67 new NPC lines (shipped by the gossip surface) and two achievement criteria the
developers use.

The import order of 70888 (`make import-shared-english`, `make import-client CLIENT=forever`, `make import-served`):
no line fell back to Classic Era's English.

The English Collector: the maintainer's file and thirty-seven players' sends, issues #201 to #206, #208, #210 to
#214, #221, #224, #226 to #231, #233, #234, #236, #237, #239 to #243, #245 and #247 to #253. Against main, English
added: 172 NPC lines, 291 quest texts (266 from the sends, 13 from the quest cache, 12 from pfQuest), 2 objectives, 29
item and 23 spell tooltips, 23 interface lines and 213 creature names; changed: 25 quest texts, 5 item and 14 spell
tooltips and 1 interface line. No send was rejected. 1,603 quest NPC records were added (who speaks a quest line).

The sends named 22 interface strings the game wrote into chat untranslated (the `/help` lines, the `/who` results, a
reputation standing reached, a pet fed, a report sent). Each is listed in `pipeline/ui_keys.txt`; the ones with
values (`FEEDPET_LOG_*`, `FACTION_STANDING_CHANGED*`, `WHO_LIST_FORMAT`, `WHO_LIST_GUILD_FORMAT`, `WHO_NUM_RESULTS`)
joined `UIStrings.CHAT_FAMILIES` with their argument kinds, and so did the three found in the 71037 round that had
been listed but never matched in chat (`FEEDPET_LOG_THIRDPERSON`, `SPELLDISMISSPETOTHER`, `GUILD_NEWS_FORMAT2`).
`tests/python/test_ui_keys_seen_in_chat.py` now fails while a listed chat string that takes values is in no chat
family.

What was drafted (`draft-r71139-q-sg12` and `-qrd-` for quest text, `-npc-` for NPC lines, `-tip-`, `-tiprd-` and
`-rev-` for tooltips, `-ui-` for interface lines): 171 NPC lines, 107 progress and 157 turn-in texts, 6 quest titles
with 5 objectives and 5 descriptions, 2 objectives, 11 item and 10 spell tooltips and 23 interface lines, each with
its word list; and redrafts of 18 progress and turn-in texts (five of them because a send replaced their English), 6 item and 17 spell tooltips and 1 interface line whose
English changed. Ordinary "warriors" (fighters, not the class) on four turn-ins are 戦士, each with a not-names line.

The stale review of the 56 hand-written lines whose English moved (3 from this build, 53 left stale by earlier
builds): 4 kept (quests 2951, 5921, 5929, 6621), 5 corrected (items 12548, 17772, 18500; quests 153 and 8229), 47
ruled `reject`. Of those 47, 33 items have no description on Forever any more and now ship nothing; the other 14
describe another stat and were redrafted (`-rev-`), each machine winner with an accept ruling. Five earlier accept
rulings (items 5525 to 5527 and 16766, spell 24858) moved to their redrafts.

Left English, with the reason: two NPC lines written wholly in an in-game language (one already listed, the other added to `pipeline/gossip_left_english.txt`), ten
book pages that hold only a picture and a memorial page of a name and two years (nothing to translate); tooltip lines
`cut` drops (an included spell the client has no text for, more than 16 variants, `$@auracaster`), listed on the
coverage page.

Names: 18 new name words spelled. Voice: speakers matched to the newest Spoken, and the 37 new speakers and 4 that gained a race on this build given an age (82 creatures with no known race or gender stay silent); the 417 voice
files the round changed or added were remade in the same change, 34 of them for lines whose speaker DonData's newest
quest files name (8 new speakers profiled, one of them with a known race and so a voice), and nothing is owed.

### 1.60.1.70959 → 1.60.1.71037, with five players' sends (2026-11-22)

Read from the caches the client saved at its exit on 2026-11-22, after the WFJScan sweep and its slow recheck. The
tables were imported first, while the scan ran, from the hotfix cache of the exit before; they were read again after
the exit with no change to a shipped line.
Quest cache: 5,727 records, read with 70959's layout, pinned again for 71037 (four records carry 96 after their string
lengths); 197 quest ids it holds that 70959's cache did not, and none that 70959's held and this one did not answer.
26 quests that no earlier build answered are now answered with an empty record, so the 46 stand-in lines held for them
are gone; none had Japanese. Client tables: 63. The wago.tools cross-check: one value differs (spell 1289451's name,
"Wrath" in the client's cache and "Lightning Bolt" on wago; the client's value is kept), and the rows wago has and ours
lacks are the same sections as on 70959 (ItemSparse 26, Spell and SpellName 357, ItemEffect 24, QuestV2 12,
GlobalStrings 1, SpellItemEnchantment 1); QuestV2's highest id 99,670. The UI extract: 4,497 files, 8 differ from
70959 (the friends list reads whether a friend is on the same realm another way, the target frame hides the level
beside a skull, controller navigation, one new file that turns the talent tutorial off); none moves a window the addon
hooks and none adds text. The creature cache: read with 70959's layout, pinned for 71037. Served text: no new column.
Client-table rows: new NPC lines only, shipped by the gossip surface.

The import order of 70888 again (`make import-shared-english`, `make import-client CLIENT=forever`, `make
import-served`): a first run of `make import-english` put Classic Era's English on 935 item and 19 spell lines only an
earlier hotfix cache carried, and was put back; in this order no line fell back.

The English Collector: the maintainer's file (22 gossip lines and 73 quest texts added, 4 quest texts replaced, 57
quest NPC records) and five players' sends, issues #195 and #197 to #200.

What was drafted, in two passes (`draft-r71037-h-sg12` for the sends and the tables, `draft-r71037-q-sg12` for the
quest cache): 139 NPC lines, 73 progress and 158 turn-in texts, 46 quest titles, 43 objectives and 43 descriptions, 11
item and 7 spell tooltips, and 7 spell tooltips the build reworded, each quest and NPC line with its word list. Nineteen
quests of one family (a writ, its work order and its delivery) follow the wording of the ones that already ship. One
hand-corrected item line (item 3663) is kept as written: the build points it at another text with the same wording.

One interface line is new in the build: the mail window's tooltip for a disabled Cash on Delivery button
(`COD_DISABLED`). It was found when the window inventory was regenerated (`make ui-inventory`), which the round had not
run; it is listed in `pipeline/ui_keys.txt` and drafted with its word list under `draft-r71037-q-sg12`.

Hand-written lines that start shipping: the 197 newly answered quests bring 45 hand-written lines out of `rejected`.
On three of them (quest 5201's description and turn-in, quest 5981's description) a garbled word-for-word variant won
over a clean hand-written variant of the same line; the garbled variant is ruled `reject`. Quest 5981's clean
description wrote the number 4000 where the English writes 4,000 and failed the numbers rule, so it ships as a
correction with the number written as the English writes it. Each of the 50 hand-written and earlier machine lines
that started shipping got its word list.

Names: 20 new name words spelled. Voice: 129 speakers given an age and cast; four ghosts moved to the ghost voice.

### 1.60.1.70888 → 1.60.1.70938, with twenty-three players' sends (2026-11-16)

Read from the caches the client saved at its exit on 2026-11-16, after the WFJScan sweep and its slow recheck.
Quest cache: 5,215 records (5,125 quests and 90 placeholders), read with 70888's layout, pinned again for 70938 (one record
again carries 96 after its string lengths); 65 quest ids it holds that 70888's cache did not, and 78 that 70888's
held and this one did not answer. Client tables: 63, with the hotfix cache of that exit (5,657 rows replaced,
5,487 added, 3 removed). The wago.tools cross-check: no value differs; the rows wago has and ours lacks are the
same encrypted sections as on 70888 (ItemSparse 26, Spell and SpellName 357, ItemEffect 24, QuestV2 12,
GlobalStrings 1, SpellItemEnchantment 1); QuestV2's highest id 99,670. The UI extract: 4,496 files, 13 differ from
70888 (the professions window's reagent check and recipe counts, transmog's linked slots, collection filters, the
inspect PvP frame, the character copy popup, API docs); none renames a method the addon hooks, moves a frame it
writes or adds text. The served-text inventory: no column added or gone. `make family-rows`: 43 new BroadcastText
rows, all NPC lines, given `gossip`. The creature cache: 1,764 records, every display list adds up; one creature
lists eleven displays, so the reader's cap went from 8 to 16.

The import followed the 70888 order (`make import-shared-english`, `make import-client CLIENT=forever`, `make
import-served`): the full `make import-english` would have put Classic Era's English back on 812 lines (798 items,
14 spells). The English Collector: the maintainer's file (16 gossip lines, 25 quest texts, 27 units, 26 items and 3
spells that differ) and twenty-three players' sends, issues #122, #127, #128, #132, #136, #138, #140, #141, #142,
#145 to #150, #153 to #157 and #159 to #161: 399 lines added, 9 replaced, nothing rejected, with #161 (taken last)
adding four NPC lines. Six quest texts that a
send recorded with the player's race or name written out ("skyborne" for `$r`, a name for `$n`) keep the token
wording, and one gossip line with its `$R` form in the store already was dropped.

The last sends' 13 item lines were drafted, and three gossip labels that are only a place name ship as the English. Four
quest fields whose English this build rewrote (the objectives of 3505, 3842 and 8961, and 8961's description, where
Executor Asharell replaces the Duke of Cynders) had stopped shipping; the hand-written ones were ruled for redraft and
all four redrafted with their word cards.

| Type | Reworded (shipped line now stale) | English the build no longer serves (stays stale, listed) | Drafted |
|---|---|---|---|
| quest | 7 machine turn-ins (231, 276, 295, 299, 1324, 91900, 92474) and 1 description (3842) redrafted; 2 hand-written lines reviewed: quest 5624's turn-in kept, quest 3505's description, which Forever replaced with another text, ruled for a redraft | none | 7 titles, 6 objectives, 6 descriptions, 53 progress, 75 turn-ins; word lists for all, and for 9 lines of quests that started shipping (2586, 5892, 8383) |
| gossip | 0 | none | 120, with word lists; 2 lines in a made-up language kept as the English (ruled `accept`, as on 2026-11-05) |
| item | 2 machine lines redrafted (250725, 867); item 14557's hand-written line, which wrote one rank's numbers into what is now a template, ruled for a redraft | 9 hand-written items whose description text the build does not have (862, 18382, 18535, 18673, 22326, 22329, 22330, 22331, 22334) | 20 descriptions (1 left out: too many variants) |
| spell | 17 descriptions and 3 auras (one text) redrafted | none | none |
| objective | 1 re-verified unchanged (381321, a case change) | none | 1 (and one that is only a name listed in `pipeline/objective_names.txt`) |
| ui, book | none | none | the 11 new book pages are images or a name with dates, nothing to translate |

Names: 45 new words spelled. Voice: 25 new speakers profiled and cast; the run that makes the new lines' audio also
makes the character's error lines in each NPC voice of the cast ([ADR-093](../adr/093-a-voice-the-player-chooses-for-the-error-lines.md)).

### 1.60.1.70862 → 1.60.1.70888, with twenty players' sends (2026-11-12)

Read from the caches the client saved at its exit on 2026-11-12, after the WFJScan sweep and its slow recheck and a
play session. Quest cache: 5,239 records; 1,712 quest ids it holds that 70862's cache did not, and none that 70862's
held and this one does not answer. One record (quest 96076) carries 96 after its string lengths where every other
carries 32; its strings still end on the payload's last byte, so the layout pinned for 70888 takes both values and
refuses any other. Client tables: 63, with the hotfix cache of that exit. The wago.tools cross-check (product
`wowf`): no value differs; the rows wago has and ours lacks are in sections the client cannot decrypt yet (ItemSparse
26, Spell and SpellName 357, ItemEffect 24, QuestV2 12, GlobalStrings 1, SpellItemEnchantment 1); QuestV2's highest id
99,670. The UI extract (fresh community listfile, every `interface/addons` path): 4,496 files, 14 differ from 70862.
The group invite now picks its line with `GetPartyInviteString` and has a string of its own for a cross-shard
invite, `INVITATION_XSHARD`; the popup takes it like the cross-realm one, and `INVITATION` is the one-line text
again. The other changes (the legacy tree's reset button, nameplate crowd-control anchors, the target frame's battle
pet check, the emptied new-settings list, character select) touch nothing the addon reads. The served-text
inventory: no column added or gone, row counts only. `make family-rows`: 32 new BroadcastText rows, all NPC lines,
given `gossip`.

**The import order.** The full `make import-english` put Classic Era's English back on 1,086 lines whose Forever
text an earlier hotfix cache carried. Forever's own import alone (`make import-client CLIENT=forever`, then `make
import-served`) leaves the quests the new build serves again without their progress and turn-in English, because the
shared sources are not read. The order that gives both is `make import-shared-english` (pfQuest, VMaNGOS,
forever-vo), then `make import-client CLIENT=forever`, then `make import-served`: no line fell back to Classic Era,
and 173 progress and turn-in lines that had been checked against their quest's description are checked against
their own English again. Their Japanese was drafted from that same English, so they were re-verified unchanged.

The English Collector: the maintainer's file (14 gossip lines, 14 quest texts, 1 item) and twenty players' sends,
issues #88, #90, #92 to #100, #102 to #105, #108, #113, #118, #119 and #120, read with `make collector-intake
ISSUE=N`: 72 gossip lines, 45 quest texts and 3 items added, 15 quest texts replaced, nothing rejected. Six quest
texts and four gossip lines that a send had recorded with the player's race, class or name written out ("skyborne"
for `$r`, a name inside `$nama`) keep the token wording; the four gossip lines have their `$R` form in the store
already and were dropped.

| Type | Reworded (shipped line now stale) | English the build no longer serves (stays stale, listed) | Drafted |
|---|---|---|---|
| quest | 30 machine lines redrafted (3 titles, 8 objectives, 11 descriptions, 2 progress, 6 turn-ins); 173 re-verified unchanged (above); 27 hand-written lines reviewed (`apply_review`): 24 turn-ins and 1 title kept, 3 turn-ins corrected (6395, 7898, 7939); quest 4970's hand-written description, which started shipping and was garbled, ruled for a redraft | none | 573 titles, 442 objectives, 446 descriptions, 28 progress, 31 turn-ins; word lists for all, and for 414 lines of quests that started shipping |
| gossip | 0 | none | 96, with word lists |
| item | 9 machine lines redrafted (the pet items' tooltip is now one line; the old accepted wording ruled `reject`); 37 hand-written items reviewed: 3 kept, 34 corrected | 36 hand-written items whose description text the build no longer has | 152 descriptions |
| spell | 12 machine lines redrafted (11 descriptions, 1 aura); 1 corrected line kept | none | 3 descriptions, 2 auras |
| ui | `INVITATION` re-verified as the one-line text (the two-paragraph variant ruled `reject`) | none | `INVITATION_XSHARD` |
| objective, area, book | 3 objectives redrafted | none | 134 objectives (43 that are only a name listed in `pipeline/objective_names.txt`), 14 areas; the 11 book pages are images, nothing to translate |

Names: 493 new words spelled in two rounds, and the possessive rule of this round (a possessive follows the sound its
word ends in; 76 words ending in ス carry their own). Eleven word lists missed a word and were completed so every
voiced line has its kana line.

### 1.60.1.70790 → 1.60.1.70862 (2026-11-08)

The build the WFJScan sweep and its slow recheck ran on, read from the caches the client saved at its last exit
(2026-11-07). One pin, `forever_BUILD`, covers the tables and the quest cache. Quest cache: 3,527 records, read with
the 69913 payload layout, pinned again for 70862; 1,395 quest ids it holds that 70790's cache did not, and 10 that
70790's held and this one does not answer (not answered on this build, their English and Japanese kept,
[ADR-050](../adr/050-english-is-additive.md)). Client tables: 62, with the hotfix cache of that exit. The wago.tools
cross-check (product `wowf`): no value differs; the rows wago has and ours lacks are in sections the client cannot
decrypt yet (ItemSparse 26, Spell and SpellName 359, ItemEffect 24, QuestV2 12, GlobalStrings 1, SpellItemEnchantment
1); QuestV2's highest id 99,670. The UI extract (fresh community listfile, every `interface/addons` path): 4,494 files,
8 changed from 70790 (gamepad navigation and login-screen handling in the barber shop, the subscription panel, the
social toast and the character select screen), none renamed a frame the addon uses; two modules' source line
citations follow the moved lines. The served-text inventory: no column added or gone, row counts only. `make
family-rows`: 58 new BroadcastText rows, all NPC lines, given `gossip`.

The English came from Forever's own import (`make import-client CLIENT=forever`, then `make import-served`): the full
`make import-english` put Classic Era's English back on 1,130 lines whose Forever text an earlier hotfix cache
carried. The English Collector file: 11 gossip lines, quest 92753's progress and the game's newer wording of quest
141's turn-in; its three lines recorded with "skyborne" written out before the race-word fix were dropped again.

| Type | Reworded (shipped line now stale) | English the build no longer serves (stays stale, listed) | Drafted |
|---|---|---|---|
| quest | 4 machine lines (1425 title; 17, 2202, 6134 descriptions) redrafted; 6134's old accepted variant ruled `reject` (the game now speaks of centaur ghosts); 1425's description and 7724's description and objectives, whose old Japanese stopped passing the name check (the game now names the Lost Ones and Searing Lava Spiders), edited to the new names and shipping again; 141 turn-in (hand-written) kept | 18: the turn-ins and progress texts of quests Forever now serves under these ids whose turn-in the cache has not seen (8384, 8386, 8389, 8390, 8431, 8432, 1191, 1878, 841, 2882, and the Darkmoon Faire turn-ins 7882, 7890, 7895, 7899, 7900) | 240 quests' descriptions, 240 objectives, 226 titles, 1 progress; word lists for all, and for 25 lines of those quests that started shipping |
| gossip | 0 | none | 24, with word lists; 2 place names kept as written (ruled accept) |
| item | 4 machine items redrafted; 15 hand-written items reviewed (`apply_review`): 1 kept, 14 corrected (four describe a different effect now: 13213, 13966, 1490, 13243) | 8 hand-written items | 287 descriptions |
| spell | 14 machine lines redrafted; 7 re-verified unchanged (only a number placeholder changed: 467, 782, 1075, 5487, 8914, 9756, 9910) | none | 6 descriptions, 14 auras |
| ui | 1: the group invitation (`INVITATION`) gained a second line with an alert icon; the Japanese follows it | none | none |
| objective, area, book | 1 objective redrafted | none | 40 objectives (20 mount names listed in `pipeline/objective_names.txt`), 10 areas; the 11 book pages are images or a name and dates, nothing to translate |

Voice: `make voice-speakers` (speakers for the new quests), `wfj voice profiles build` on the 70862 tables, `make
voice-sets` and `wfj voice cast`, then 279 new or changed lines (52,122 characters) read on rented GPUs and the rest on
the maintainer's Mac. 269 of the new quest lines are read by the narrator: VMaNGOS has no quest giver for quests new to
Forever, and the quest cache does not name one.

### 1.60.1.70425 to 1.60.1.70862, a player's send (2026-11-08)

Not a re-pull: one player's collector send, issue #86 (36 entries from builds 1.60.1.70425, 1.60.1.70450 and 1.60.1.70862,
`collector-ok`), read with `make collector-intake ISSUE=86`. Nothing was rejected. 3 gossip lines added (drafted, with word
lists), 13 NPC names (names stay English), 1 gossip line gained an NPC ("The transmogrifier", NPC 1423, so it gets that
NPC's voice too). Quest 1638's turn-in: the game says "lad" where the old English had `$N`; the machine Japanese now says
お前さん instead of the name and was re-verified.

### 1.60.1.70790 to 1.60.1.70862, six players' sends (2026-11-08)

Not a re-pull: six players' collector sends, issues #78, #80, #81, #82, #83 and #84, all checked `collector-ok` and
read with `make collector-intake ISSUE=N`. The English comes from builds 1.60.1.70790, 1.60.1.70840 and 1.60.1.70862.
Nothing was rejected. Issue #74 still cannot be read.

Drafted:

| What | Result |
|---|---|
| gossip | 42 lines, with word lists; 1 line in a made-up language with a name ("Lok-tar, Walton.") kept as written (ruled accept) |
| quest progress and turn-in | 9 new texts, with word lists |
| machine quest lines whose English the game replaced | 7 redrafted from the game's wording and re-verified; 486's Japanese kept and re-verified (only capitals and a comma changed) |
| hand-written 429 and 430 turn-ins | corrected as little as the new English needs (`apply_review`): 429 lost its recipe sentence, 430's second half is now a narrated pause; new word lists |

"the Lord Admiral" (Daelin Proudmoore's title, without his name) stays in English letters, as the one shipped line
about him already has it.

Voice: the new speakers were cast after `make voice-speakers`, `wfj voice profiles build` and `make voice-sets` (each
NPC takes the game voice set Spoken gives it; 13 new creatures). The same round remakes the voice lines that ran on
(75), see [Voice](voice.md). 747 lines remade the same day because their takes ended before the last syllable faded
were put back to their earlier takes: the remakes ended the same way (a known Qwen3-TTS fault, see [Voice](voice.md)).

### 1.60.1.70790 and 1.60.1.70862, the maintainer's collector file and three players' sends (2026-11-07)

Not a re-pull: the maintainer's own collector file and three players' collector sends, issues #73, #75 and #76, the
sends read with `make collector-intake ISSUE=N`. The English comes from builds 1.60.1.70790 and
1.60.1.70862. Issue #74 could not be read: its send string is incomplete, and the player is sending it again.

| Source | gossip added | quest added | quest replaced | unit (NPC names) added |
|---|---|---|---|---|
| the maintainer's file | 54 | 12 | 11 | 12 |
| #73 | 10 | 1 | 2 (5622, 937) | 16 |
| #75 | 9 | 1 | 2 (311, 98326) | 17 |
| #76 | 5 | 2 | 1 (91904) | 4 |

Drafted:

| What | Result |
|---|---|
| gossip | 76 lines, with word lists; 1 line in a made-up language kept as written (ruled accept) |
| quest progress and turn-in | 16 new texts, with word lists |
| machine quest lines whose English the game replaced | 12 redrafted from the game's wording and re-verified: 9 kept as they were, 3 changed |
| quest 937 turn-in | redrafted: the game's text is about the harpy belts the quest collects; the old accepted Japanese followed another quest's English and was ruled reject, the redraft ruled accept |
| hand-written 5622 and 311 | kept; only wording details in the game's English changed |
| unit (NPC names) | none (names stay English) |

Race word: a Skyborne character's collector had stored four lines with "skyborne" written out where the game printed
`$R` (the client names the race "High Order Skyborne" but prints "Skyborne"; the collector now treats that word as the
race, see [Collector](../systems/collector.md)). They were put back to the token: the turn-ins of quests 153 and
94947 now carry `$R`; "Greetings, $R." and "You're just the $R I'm looking for!" already shipped, so their literal
copies were dropped; "I am an orc of medicine, $R." already existed too.

Voice: made with the next round's (2026-11-08): `make voice-speakers`, the creatures' game voice sets as Spoken gives them, then the new and changed lines read with Qwen3-TTS; every voiced line is in step.

### 1.60.1.70790, a player's collector send (2026-11-06)

Not a re-pull: one player's collector send, issue #70 (97 entries from build 1.60.1.70790, addon 0.9.0), with the
Permission box ticked and checked `collector-ok` by the `collector-check` workflow, read with
`make collector-intake ISSUE=70`. Nothing was rejected. A second intake run printed every line as unchanged. Item (8)
and spell (1) lines that differ from the client's files kept the client's English.

| Type | Added | Replaced | Unchanged | Drafted |
|---|---|---|---|---|
| gossip | 18 (the Durotar Supply and Logistics quartermaster on contracts, lost orders, Waylaid Supply Crates and Craftsman's Writs, 7 lines, 4 of them the player's choices; Cairne Bloodhoof welcoming the Windshapers to Mulgore, 2 lines, one the player's greeting; the transmogrifier's two choices; three Orgrimmar shopkeepers; a trainer; a short line with no NPC id) | 0 | 0 | 18, with word lists |
| quest | 9 (79095 and 79096 progress and completion, with the same English as their sister library quests, so they take that Japanese; 97242 and 97275 progress and completion; 97907 completion) | 2 completion texts: forever-vo's wording replaced by the game's (96604, 97249) | 0 | 9 new, with word lists; the 2 machine lines redrafted and re-verified with `REVERIFY=1`: 97249 kept unchanged (only line breaks and a hyphen moved), 96604 rewritten ("why don't you go and learn" became "go learn") |
| item | 1 (274021, a "Use:" line for an appearance) | 1 (20221: Classic Era's English replaced by the game's, which shows "Use:" alone) | 0 | 2, in the `使用：` form. The row for 274021 is on the not-names list for "Account" (the account collection, an interface word, not a name): `pipeline/translation_not_names.tsv` |
| unit (NPC names) | 41 | 0 | 16 | none (names stay English) |

Voice: made in the same pull request, with the 2026-11-08 rounds (speakers cast from Spoken's voice sets; every voiced
line in step).

### 1.60.1.70790, two players' collector sends (2026-11-06)

Not a re-pull: two players' collector sends, issues #63 (46 entries, addon 0.7.1) and #64 (87 entries, addon 0.8.0),
both from build 1.60.1.70790, both with the Permission box ticked and checked `collector-ok` by the `collector-check`
workflow, read with `make collector-intake ISSUE=63` then `ISSUE=64`. Nothing was rejected. Item (7) and spell (6)
lines that differ from the client's files kept the client's English.

One gossip line from #64 was left out of `data/english/` after the intake: the client had printed the player's own
character name in capitals inside it ("The earth calls to you, …"), the collector's exact-case replacement did not
recognise it, so the stored text and its key carried the name and could match no other player's screen. The addon
now treats that form as the name too ([the collector](../systems/collector.md), step 8): the greeting's `$N` form
already ships with Japanese, so a player who sees it gets that Japanese and nothing is recorded. Should an older
addon still send such a line, the intake leaves it out (`left out … player_name`). It is not counted below.

| Type | Added | Replaced | Unchanged | Drafted |
|---|---|---|---|---|
| gossip | 20 (4 from #63: the arcane trainer, an elder Magister of the High Order, and two townsfolk on Zephras Isle; 16 from #64: the talk between Leonid Barthalomew and Danitha at Bandarion Keep, a Deathguard's report line, the kodo seller, the barbershop sign and four short NPC calls) | 0 | 17 | 20, with word lists; two reuse the Japanese of lines already shipped with almost the same English |
| quest | 2 (92465 progress, 96605 progress) | 6 progress and completion texts: forever-vo's or VMaNGOS's wording replaced by the game's (94414 progress; 367, 96898, 96899, 99144, 99152 completion) | 0 | 2 new, with word lists; the 5 machine lines re-verified with `REVERIFY=1`: 3 kept unchanged (94414, 96898, 96899), 2 rewritten for the new English (99144 no longer addresses the player by name, 99152 lost its first paragraph and now addresses the player's class); 367 completion is a hand-written line and was ruled `keep` with `apply_review --scope stale` (the game only moved a comma) |
| unit (NPC names) | 43 | 0 | 31 | none (names stay English) |

Voice: `make voice-speakers` (9 new speaker rows; every speaking creature already had a profile and a cast voice, so
no casting draft), then `make voice-generate`: 14 files (2 for the rewritten quest texts, 12 for the new lines whose
speaker is known). The nine dialogue lines between two NPCs and the four short calls that no NPC id was recorded for
have no speaker and are not voiced.

### 1.60.1.70790, a player's collector send (2026-11-05)

Not a re-pull: one player's collector send, issue #56, read with `make collector-intake ISSUE=56`. The send held 298
entries from build 1.60.1.70790, addon 0.7.1, with the Permission box ticked. It was never checked on the issue: the
repository had lost its `collector-send` label, so the form's label was dropped and `collector-check` never ran
([ADR-070](../adr/070-issue-labels-come-from-a-list-in-the-repo.md)). A second intake run printed every line as
unchanged. Item (7) and spell (1) lines that differ from the client's files kept the client's English. Nothing was
rejected.

| Type | Added | Replaced | Unchanged | Drafted |
|---|---|---|---|---|
| gossip | 196 (the shen'dorei starting area on Zephras Isle: the Windshapers and the High Order) | 0 | 9 | 193, with word lists. 3 ship as the English they are, ruled `accept` by the maintainer with no missing marker: two are spoken in an elven language, one is a name alone. They are not voiced. |
| quest | 1 (93172 progress) | 13 progress and completion texts: forever-vo's wording replaced by the game's (93165, 93317, 93735, 93736, 94484, 94487, 94489, 94490, 94491, 95350, 97244, 97245, 97485) | 2 | 14, with word lists, redrafted with `REVERIFY=1`: 9 re-verified unchanged, 4 rewritten (one replacing a rejected earlier draft), 1 new |
| unit (NPC names) | 46 | 0 | 22 | none (names stay English) |

Voice: `make voice-speakers` (70 new speaker rows; the 7 new speaking NPCs cast), then `make voice-generate`: 76
files.

### 1.60.1.70532 → 1.60.1.70790, quests (2026-11-05)

The quest half of the launch build, the day after launch. The tables half shipped first, read from the archive alone;
this round reads the quest cache of the first play sessions and pulls the tables again with that session's hotfix
cache, so one pin, `forever_BUILD`, covers both again (the `forever_QUEST_BUILD` line is gone). The scan was stopped
early by the maintainer's call: the fast sweep finished, but the slow recheck started over at every login (the scan
now keeps its pass and place across logins), so the cache holds 2,142 records against 70532's 3,081. A quest an
earlier build answered that this cache lacks is unconfirmed, not gone, and keeps its English and Japanese
([ADR-050](../adr/050-english-is-additive.md)). Quest cache: read with the 69913 payload layout, pinned again for
70790. Client tables: 62, with the play-session hotfix cache; against the archive-only pull, ItemSparse, ItemEffect,
ItemXItemEffect, Spell, SpellName, BroadcastText and CreatureDisplayInfo changed. The wago.tools cross-check (product
`wowf`): no value differs; the rows wago has and ours lacks are the encrypted store items, as on 70755 (ItemSparse 26,
Spell and SpellName 24, ItemEffect 17, QuestV2 90930 and 99470); QuestV2's highest id 99,670. The served-text
inventory: the hotfix-only table is back (9 rows, each its own id, no strings, `internal`). `make family-rows`: 63 new
BroadcastText rows, all NPC lines, given `gossip`. The UI extract is the tables half's; regenerated from it, the
interface inventory drops 4 keys the build no longer names.

The English came from Forever's own import only (`make import-client CLIENT=forever`, then `make import-served`), not
the full `make import-english`: the full import put Classic Era's English back on 178 item descriptions and 5 spell
lines whose Forever text an earlier build's hotfix cache carried and this session's cache does not. Each import step
merges under `union`, so a Forever-only import keeps those lines as the earlier Forever build wrote them. The English
Collector file: 33 gossip lines, 3 quest lines (2 of them replacing forever-vo's wording of the same completion) and 6
NPC names added; nothing rejected.

| Type | Reworded (shipped line now stale) | New English lines | Not served on this build (English kept) | Drafted |
|---|---|---|---|---|
| quest | 1 description (116: the Thunderbrew pickup moved to the Dagger Hills), 2 completions (93926, 93927: punctuation and paragraph breaks from the collector); 3 hand-written Darkmoon Faire turn-ins (7889, 7894, 7899) whose English the cache does not carry stay stale | 7 quests: 93161, the two Camping 101 quests (97964, 97970; their other lines already had Japanese) and four Darkmoon Faire turn-ins (7881, 7889, 7894, 7899; titles only) | 47 ids | 1 title (an item name, kept in English), 1 objectives, 1 description, 2 progress, 1 completion; 116 redrafted, 93926 and 93927 re-verified unchanged; word lists for all, and for the 7 hand-written Darkmoon Faire lines that started shipping |
| gossip | 0 | 33 (the shen'dorei starting area on Zephras Isle, from the collector) | none | 33, with word lists |
| item | 0 | 5 items (2 descriptions) | 2,062 ids | 2 |
| spell | 2 (1325975 and 1327245: their English went back to the 70532 wording; the 70532 variants ship again, the 70685 ones ruled `reject`) | 18 spells | 124 ids | 6 descriptions and 5 auras new; the 2 lines re-verified |
| ui | 0 | 0 | 275 ids | none |
| objective, area, book | 0 | 0 | none | none |

Voice: `make voice-speakers` (speakers for the new quest lines and the Darkmoon Faire turn-ins), then
`make voice-generate`: 17 files.

### 1.60.1.70707 → 1.60.1.70755, tables (2026-11-03)

A Forever build installed the day before launch, two days after 0.6.0 shipped the 70707 tables. The scan has not run,
so this round pins the tables only and the quest text stays on the 70532 cache (`forever_QUEST_BUILD`,
[ADR-068](../adr/068-quest-cache-pinned-apart-from-the-tables.md)). The client was opened to the character screen
before the pull, so the tables were read once, with the build's own login hotfix cache (457 Spell, 19 SpellName and
15 ItemSparse rows replaced; `dbcache.read_for` accepted it). Client tables: 62, read with the pinned column maps; no
layout hash changed. Against the 70707 pull: ItemSparse 3 added; Spell and SpellName 37 added, 4 removed (three Mutilate
ranks and a Coup de Grace rank), 38 descriptions, 5 auras, 9 subtexts and 7 names changed; GlobalStrings 8 changed;
ItemEffect and ItemXItemEffect 2 added each; QuestV2 equal. The wago.tools cross-check (product `wowf`): no value
differs; the rows wago has and ours lacks (ItemSparse 26, Spell and SpellName 24, ItemEffect 17, QuestV2 2) are the
encrypted store sections, as on 70707; QuestV2's highest id 99,670. The UI extract: 4,494 files, 62 modified and 1 added
(the action bar's camelot overrides), none removed; nothing the addon hooks or reads moved or changed shape, and no new
interface text (the contacts menu's Broadcast entry and the Social settings' broadcast checkbox are gone from their
windows; their keys stay listed); about 80 line citations were refreshed. The served-text inventory: no column new or
gone; row counts moved. No English Collector file exists for `_forever_`. Measured against `main` after the import: item
1 new; spell 37 new, 38 descriptions and 5 auras changed, 7 renamed; ui 5 changed; nothing removed.

| Type | Reworded (shipped line now stale) | New English lines | Not served on this build (English kept) | Drafted |
|---|---|---|---|---|
| item | 0 | 1 (Pouch of Violet Dust) | 4,467 ids an earlier build served keep their English | 1 new |
| spell | 45 descriptions and 4 auras (Sap, Rupture, Hemorrhage, Ghostly Strike, Death Mark, Venom, the renamed Rogue and Shaman talents, Stormstrike, Riptide and its rune, Missile Barrage and its rune, Slam, Boiling Scream, among others) | 37 spells (Camping, Throw Violet Dust, Violet Flames, Emerald Stasis, Poised, Shank, Boiling Water, Boiling Scream; 19 descriptions and 11 auras drafted, the rest have no text) | 165 | 44 descriptions and 4 auras redrafted with `REVERIFY=1` (6 of them re-verified unchanged); 19 descriptions and 11 auras new |
| ui | 5 (two Edit Mode labels lose their `[PH]` prefix, the spell damage and spell healing tooltips drop a clause, the subscription bullet is shorter) | 0 | 279 | 5 re-verified, the three labels with word lists (tooltips take none) |

One stale line had a hand-written winner: Rupture rank 1's correction reads every number as a value slot, fifteen in
both the old and the new English, and was kept. Four machine lines carried an `accept` ruling from the round that
replaced rejected hand-written text (Sap 6770, Lightning Mastery 16166, Hemorrhage 16511, Stormstrike 17364); each now
carries `reject`, superseded by the redraft written against the new English, so the redraft ships. The Edit Mode "Buffs On Top"
label shares its English with a key the window already had, so it ships that key's Japanese, and the "Buffs On Right"
label was written to match. Two Shank rows
needed not-name entries (Combo Points, Chance, Miss), and Sap's talent line two more for the spell name's verb forms; the
Sap lines say 行動不能 for "sapped", never the name as a Japanese verb. The new-line cut first took 23 spell lines Forever
carries no text for (their English is still Classic Era's); those drafts were dropped before the PR, and the lines stay
on the coverage list as before. 48 template rows with 70755 English are not drafted and stay on
the coverage list (as on 70707). No reading is owed. The quest half (the scan's cache, the full import, quest and
objective drafts, and voice) follows in the scan's re-pull after launch; 191 quest ids wait for it. Items, spells and
interface lines are not voiced.

### 1.60.1.70755 → 1.60.1.70790, tables (2026-11-04)

A Forever build installed on launch day, before the servers opened, the day after 0.7.0 shipped the 70755 tables. The
scan has not run, so this round pins the tables only and the quest text stays on the 70532 cache (`forever_QUEST_BUILD`,
[ADR-068](../adr/068-quest-cache-pinned-apart-from-the-tables.md)). The client had not been opened on the build, so its
hotfix cache was still 70755's (the pull refuses it); the tables were read from the local archive alone
(`make tables-extract … HOTFIXES=`), as 70707's first pull was. Client tables: 62, read with the pinned column maps; no
layout hash changed. Against the 70755 pull: Spell and SpellName 1 added (a developer test row with no text), 9
descriptions and 2 auras changed, no name changed; ItemSparse 471 rows absent, the rows only a login's hotfixes carry
(their English stays, [ADR-050](../adr/050-english-is-additive.md)); GlobalStrings and QuestV2 equal. The wago.tools
cross-check (product `wowf`): no value differs; the rows wago has and ours lacks (ItemSparse 26, Spell and SpellName 24,
ItemEffect 17, QuestV2 2) are the encrypted store sections, as on 70755; QuestV2's highest id 99,670. The UI extract:
4,494 files, 4 modified (Battle.net title-friend whisper routing in the chat edit box, the chat utilities, the unit popup
buttons and the generated Battle.net API documentation), none added or removed; nothing the addon hooks or reads moved
or changed shape, and no new interface text; the line citations under the three shifted files were refreshed. The
served-text inventory: one hotfix-only table's column is absent without a cache (its disposition goes with it until the
scan's pull); row counts moved. No English Collector file exists for `_forever_`. Measured against `main` after the
import: spell 1 new (no text), 9 descriptions and 2 auras changed; nothing else.

| Type | Reworded (shipped line now stale) | New English lines | Not served on this build (English kept) | Drafted |
|---|---|---|---|---|
| item | 0 | 0 | 4,938 ids an earlier build served keep their English (471 of them the hotfix-only rows) | 0 |
| spell | 9 descriptions and 2 auras (Improved Frostbolt, Winter's Chill and Arctic Reach no longer name Frost Blast; the six Ferocious Bite ranks carry new damage tables; the two Poised auras are reworded) | 1 (a developer test row, no text) | 165 | 8 descriptions and 2 auras redrafted with `REVERIFY=1` (the five Ferocious Bite machine lines re-verified unchanged: every number is a value slot) |
| ui | 0 | 0 | 279 | 0 |

One stale line had a hand-written winner: Ferocious Bite rank 1's correction reads every number as a value slot, sixteen
in both the old and the new English, and was kept. The baked-numbers rule had nothing to rule in either mode. No reading
is owed. The quest half (the scan's cache, the full import, quest and objective drafts, and voice) follows in the scan's
re-pull after the first login; 191 quest ids wait for it. Items, spells and interface lines are not voiced.

### 1.60.1.70685 → 1.60.1.70707, tables (2026-11-01)

A Forever build installed three days before launch. The scan has not run, so this round again pins the tables only and
the quest text stays on the 70532 cache (`forever_QUEST_BUILD`,
[ADR-068](../adr/068-quest-cache-pinned-apart-from-the-tables.md)). The tables were read twice. First from the local
archive alone (`make tables-extract … HOTFIXES=`), because the client had not been opened on the build and its hotfix
cache was still 70685's: against the 70685 pull that gave GlobalStrings 4 changed and 1 removed, the six Revenge
descriptions reworded (`$s1 damage` became a damage range), and 468 ItemSparse rows fewer. Then, once the client had
been opened to the character screen, with the build's own hotfix cache, the pull that ships: ItemSparse 169 replaced and
508 added; Spell and SpellName 692 replaced, 31 added, 9 removed; GlobalStrings 128 replaced, 1 added; QuestV2 457
replaced; ItemEffect and ItemXItemEffect 16 and 12 replaced, 3 added each; CriteriaTree 22 replaced; SpellItemEnchantment
1 and 1. Client tables: 62, read with the pinned column maps; no layout hash changed. The wago.tools cross-check (product
`wowf`): no value differs; the rows wago has and ours lacks (ItemSparse 26, Spell and SpellName 23, ItemEffect 17,
QuestV2 2) are the encrypted store sections, as on 70685. The UI extract: 4,493 files, 30 modified and 1 added (the
gamepad smart-navigation helper), none removed; nothing the addon hooks or reads moved or changed shape, and no new
interface text; about 70 line citations were refreshed ([Addon modules](../architecture/addon-modules.md)). The
served-text inventory: no column new or gone; row counts moved. `make served-columns` now reads an empty `HOTFIXES=` as
no cache, as `tables-extract` already did, and the table pull, the inventory and the table counts all refuse a cache of
another build (`dbcache.read_for`). No English Collector file exists for `_forever_` (the client was never logged in
there). Measured against `main` after the import: item 39 new, 2 changed; spell 31 new, 37 descriptions and 16 auras
changed, 4 renamed; ui 1 changed; nothing removed.

| Type | Reworded (shipped line now stale) | New English lines | Not served on this build (English kept) | Drafted |
|---|---|---|---|---|
| item | 2 descriptions (the chest and boots enchants print their values) | 39 items (38 recipe lines, the Enchant Boots - Speed scroll) | 4,469 ids an earlier build served keep their English | 38 new; 2 redrafted with `REVERIFY=1` (one unchanged) |
| spell | 35 descriptions and 13 auras (Paladin Seals and Vigils, the Leyline and Skysight lines, Moonkin and Leader of the Pack, the SoD runes, Revenge) | 31 spells (Holy Shield, Turn Evil, Shieldsworn, Oath of Light, Boundless Light, Holy Binding, Predatory Discipline, Lacerate, Ferocious Bite, Bloom, Enrage, Love Crazed, the Seal echoes, Command, Enchant Boots - Speed; 25 descriptions and 18 auras drafted, the rest have no description) | 161 | 32 descriptions and 11 auras redrafted with `REVERIFY=1` (4 more re-verified unchanged); 25 descriptions and 18 auras new |
| ui | 1 (`TALENT_SPEC_LOCKED`: "Locked" became "Unlock at your class trainer") | 0 | 275 | 1, with its word list |

Two stale lines had hand-written winners: Swiftmend's correction still says what the new English says and was kept;
the boots enchant's human line gained the value slot the English now prints (a correction, nothing else moved). Four
machine lines carried an `accept` ruling from the round that replaced rejected hand-written text (Revenge 6572, Total
Health 20550, Moonkin Form 24858, Righteous Fury 25780); each now carries `reject`, superseded by the redraft written
against the new English, so the redraft ships. Command rank 1's hand-written line bakes the 5% its template now prints as a value, so it carries a `reject` ruling
(the baked-numbers rule) and the machine draft covers all three ranks. 48 template rows with 70707 English are not drafted and stay on the
coverage list (an included spell the tables do not carry, more variants than the addon takes, `$@auracaster` and
`$@spellaura` codes). No reading is owed. The quest half (the scan's cache, the full import, quest and objective drafts,
and voice) follows in the scan's re-pull after launch; 191 quest ids wait for it. Items, spells and interface lines are
not voiced.

### 1.60.1.70532 → 1.60.1.70685, tables (2026-10-29)

A pre-launch Forever build, installed before launch. The launcher moved Forever to its own folder, `_forever_`, under the
product `wowf`. The scan could not run before launch, so this round pins the tables
only and the quest text stays on the 70532 cache (`forever_QUEST_BUILD`,
[ADR-068](../adr/068-quest-cache-pinned-apart-from-the-tables.md)). Client tables: 62, with the hotfix cache the client
wrote at the login screen; no layout hash changed. Only Forever's table steps ran (`wago-ids`, `client-text`,
`wago-ui`), measured against `main`: a full `make import-english` runs Classic Era's import first, and the login-screen
hotfix cache lacks the rows only 70532's play-session hotfixes held, so Classic Era English replaced the Forever
English of 185 item descriptions and 182 shipped lines went stale. That run was not kept. The wago.tools cross-check
(product `wowf`): no value differs. The UI extract: 4,492 files, 90 modified and 6 added (the Options window's Preset
page, Forever's own PvP match results and scoreboard, the spellbook search hint; [Addon
modules](../architecture/addon-modules.md)). The served-text inventory: one new column, `hotfixes.f0` (table names,
`internal`). The English Collector file held nothing new (0 added, 0 replaced, none rejected).

| Type | Reworded (shipped line now stale) | New English lines | Not served on this build (English kept) | Drafted |
|---|---|---|---|---|
| item | 3 descriptions (punctuation; the Japanese already fit), plus 16 renamed signets, which are names | 0 | 4,439 rows only 70532's play-session hotfixes held keep their English | none needed (the 3 re-verified) |
| spell | 4 descriptions and 1 aura (Accelerant, Precision, Meathook, Thunderclap) | 1 (Ancestral Spirit rank 5) | 41 | 5 redrafted with `REVERIFY=1`, 1 new |
| ui | 3 (the gamepad's "Alpha" became "Beta"; the warlock pet's health per Stamina went from 7.5 to 2) | 14 (the Preset page, the PvP outcome lines, the honor column) | 22: the 20 keys taken off the curated list, which no Forever window shows now, and 2 these tables no longer give (`PROMPT_TOGGLE_TOOLTIPS`, one broadcast line) | 17, with word lists for 14 (3 hold colour codes) |

The served record (`pipeline/served/`) was taken with these tables and the 70532 quest cache, so its quest column waits for the scan. Meathook's redraft came out the same as an older hand-written variant, so the newer variant, written for a damage
clause this build dropped, was ruled `reject`. The quest half (the scan's cache, the full import, quest and objective
drafts, and voice) follows in the scan's re-pull; items, spells and interface lines are not voiced.

### 1.60.1.70450 → 1.60.1.70532 (2026-10-23)

The first build scanned with the full sweep as the automatic scan: WFJScan asked all 71,149 ids (1 to 9999 and
50000 to 105000, 4 passes) and ran its slow recheck. Quest cache: 3,081 records, 3,000 quests, read with the 69913
payload layout, pinned again for 70532. 44 quests are answered that the 70450 cache lacked; 35 of them no earlier
Forever build had answered (807, 820, 1005, 1006, 1423, 1714, 2953, 3567, 3644, 4603, 4604, 5421, 5691 to 5693, 6701,
7901, 8353 to 8360, 8409, 8848, 8853, 79090, 79482, 79637, 92811, 92812, 98888, 98896), the earlier known-list scans
never having asked their ids. 25 of the 35 already had hand-written Japanese, which now ships; 5 (807, 820, 5691 to
5693) are placeholder records with nothing to translate. 41 quests 70450
answered are not answered now; their 109 Japanese lines keep shipping unchanged
([ADR-050](../adr/050-english-is-additive.md)). Quest 497 is answered as a placeholder now, so its pfQuest stand-in
lines go; 1460, 1461, 1659, 1660, 4323 and 8458, placeholders on 70450 and not answered now, get theirs back. None of
the seven has Japanese. Client tables: 62, with the build's own hotfixes; no layout hash changed. The hotfix cache
held the first hotfix row of CreatureDisplayInfoExtra, which the reader refused until its `Flags` field was read as 4
bytes. Against 70450: ItemSparse gained 141 rows, SpellName and Spell 102, ItemEffect and ItemXItemEffect 30 each,
CreatureDisplayInfo 3; BroadcastText gained 3 NPC lines (given the `gossip` reason) and reworded one troll opening
cinematic line ("viscious" became "vicious"; its Japanese still fits and was re-verified), and lost the 66 other intro
rows because the patch emptied the hotfix cache (they keep their English and Japanese). The wago.tools cross-check: no
value differs; the rows wago has and ours lacks are the same store items as on 70450; QuestV2's highest id is 99,670.
The UI extract: 4,486 files, 18 modified, none with new text ([Addon modules](../architecture/addon-modules.md)). The
served-text inventory: one hotfix-only table the listfile does not name, with no strings (`internal`), and row counts
only otherwise. `make family-rows`: 5 new rows, 3 given `gossip` and 2 value placeholders (`%1777w`) given `curated`.
The English Collector file held nothing new (97 entries, none rejected, nothing added).

| Type | Reworded (shipped line now stale) | New English lines | Not served on this build (English kept) | Drafted |
|---|---|---|---|---|
| quest | 2 hand-written descriptions (8356, 8359: the baseline moved from Classic Era to Forever; kept) | 31 quests (the new ids above with English) | 41 not answered in the cache (above) | 14 lines (10 titles, 2 objectives, 2 descriptions), with word lists; 2 titles are item names and stay English; word lists for the 71 hand-written lines that started shipping |
| objective | 0 | 8 | none | 6 (2 had Japanese already) |
| item | 1 (249479) | 141 items (34 descriptions) | 31 ids | 34 new, 1 redrafted |
| spell | 33 (18 descriptions, 15 auras) | 102 spells | 111 ids | 73 descriptions and 47 auras new; the 33 redrafted with `REVERIFY=1` (6 redrafts came out the same as the shipped Japanese, so 27 lines changed) |
| ui | 1 (the troll intro line) | 0 | 253 ids | 1 re-verified unchanged |
| gossip, book, area | 0 | 0 | none | none |

Hand-written lines the new English brought in: quest 8358's description named the Gnomeregan Gumdrop where its
English (Kali Remik, the Darkspear Gumdrop) has another name, so it was rejected; a correction swaps in the right name.
Quest 4604's completion, shipping for the first time, would have taken a garbled wiki variant over Tammy's translation
of the same text (the one 2953 and 4603 ship); a correction of Tammy's variant, with its paragraph break restored, wins.
Quest 3644's completion, a machine line shipping for the first time, wrote "2金貨" for "two gold pieces"; it was
redrafted to 金貨2枚. Item 1979's hand-written
description wrote the template's numbers as 20 and 150 (`rule_baked_numbers`, both modes), so it was ruled `reject`
and redrafted with placeholders. Spell 11426 (Ice Barrier, rewritten on this build) took its redraft with the
`accept` ruling moved onto it. "Healer" in one zombie event aura is the healer role, listed on the not-names list for
that row.

Voice: `make voice-speakers` (speakers for the quests that now ship, and the conditional descriptions re-stamped at 70532 with the same speakers; the quest level table gained 7 quests), then `make voice-generate`: 52 files for 21 quests (1423, 1714, 2953, 3567, 3644, 4603, 4604, 5421, 6701, 7901, 79482, 8353 to 8360, 8848, 8853), audio commit c4af1d81ddae pinned. Left out with a reason: the same item descriptions still in Classic Era English (listed in [Coverage](coverage.md)).

### 1.60.1.70425 → 1.60.1.70450 (2026-10-16, 2026-10-17)

Two pulls of the same build. The second came after the maintainer watched every race's opening cinematic on a new
character (the Skyborne one on both factions) and the WFJScan scan ran again, then Exit Game; its numbers replace
the first pull's below.

Quest cache: 3,078 records, 2,991 quests (two finished WFJScan scans: 4 passes each, 17,457 ids asked), read with the
69913 payload layout, pinned again for 70450. 50 quests are answered that the 70425 cache lacked (four are new:
79483, 79492 and 79495, Forever's copies of the Winter Veil quests 6963, 8762 and 8746 with the same English, and
97420; two new titles, 98914 and 98915; the rest had English from an earlier build). 6 quests 70425 answered are not
answered now (210, 616, 4737, 6963, 7042, 8150; they keep their English and Japanese,
[ADR-050](../adr/050-english-is-additive.md)). 15 pfQuest stand-in lines of placeholder quests (`<UNUSED>`, `<NYI>`,
`[PH]`: 548, 1460, 1461, 1659, 1660, 2971, 4323, 8458) were dropped because the server now answers those ids as
placeholders (the cache owns an answered quest's fields, so pfQuest's stand-in goes; this is the quest-cache
import's rule, not the served-text rule of [ADR-050](../adr/050-english-is-additive.md)); none had Japanese. Client tables: 62, with the build's own hotfixes; no layout hash changed. Against
70425: BroadcastText gained 70 rows: 67 opening cinematic subtitle lines (gnome 10, dwarf 8, human 9, night elf
10, orc 7, tauren 8, troll 6, undead 9; the client receives them as hotfixes only while a cinematic plays; 4 of the
gnome lines were listed already) and three NPC lines given the `gossip` reason (7057 and 7588 ship Japanese through
the gossip surface; 299703, a Dalaran line, has no gossip English yet); ItemSparse gained 3 rows (250952, translated from an
earlier build; 284587 Ankle Slicers; 17007, a name); Spell and SpellName gained new spells (1326990 Mind Blast, an
encounter aura) and 3 reworded descriptions. Watching the Skyborne intro on the second faction added no row, so both
factions see the same 12 lines. The wago.tools cross-check (first pull): no value differs; wago has rows ours lacks (26
ItemSparse, 23 SpellName and Spell, 17 ItemEffect, and QuestV2 90930 and 99470), all store cosmetics (pets, mounts,
ensembles, the Gilded Blademaster set, the Adventurer's Tent) in sections the client cannot decrypt yet; QuestV2's
highest id is 99,670. The UI extract: 4,486 files, none modified from 70425. Three were added only because the
community listfile now names them: Forever's action button overrides (a cooldown alpha, no text), its PvP match table
overrides and an API documentation file. The PvP match override was on 70425 too: it makes the scoreboard's honor
level cell show the PvP rank and title (`PVP_RANK_NUMBER_AND_TITLE`, "Rank %d - %s") instead of "Honor Level %d", and
the addon now translates that tooltip too (the rank title stays English). The served-text inventory: no column new or
gone (row counts only). `make family-rows` found 66 new rows: 63 listed (the intro subtitles) and 3 given the `gossip` reason. The English
Collector file held nothing new (97 entries, none rejected, nothing added).

| Type | Reworded (shipped line now stale) | New English lines (to draft) | Not served on this build (English kept) | Drafted |
|---|---|---|---|---|
| quest | 0 (2 descriptions differ only in `$N` / `$n`, same hash) | 14 (4 quests: titles, descriptions, objectives; 2 titles) | 6 not answered in the cache (above) | 14: the 3 Winter Veil copies take their originals' Japanese and word lists ("Metzen the Reindeer" kept in English letters); 97420 new; the 2 care package titles are item names and stay English |
| objective | 0 | 2 | none | 2 (the Japanese of their originals) |
| item | 0 | 1 (the description of item 284587) | not recorded | 1 |
| spell | 1 (1225435) | 4 descriptions (1326990, 16191, 18425, and 1324485 through `$@spelldesc18425`) | not recorded | 1 redrafted, 3 drafted (4 lines) |
| ui | 0 | 63 (the intro subtitle lines) | none | 63, with word lists |
| gossip, book, area | 0 | 0 | none | none |

Voice: `make voice-speakers` then `make voice-generate`: 14 files made, for the new quests, for 8 quests and 1 gossip
line the 1.60.1.70425 pull added without a speaker (92516, 92521, 92867, 92872, 93689, 95384, 95787, 95788;
`g-3eb533b13f93cd8e`), and for one gossip line whose captured speaker is now a single NPC (`g-9a487814cd7816d6`, voiced
again in that NPC's voice). One gossip line lost its speaker row (`g-e3e274734e188ac5`, the Dark Iron map text)
and keeps its audio. The quest level bands were recomputed (`pipeline/voice_quest_levels.txt`, about 70 quests moved
a few levels), which can move a quest's audio between level packs. The three Winter Veil copies are read by the
narrator: the speaker source does not know their Forever ids, and giving a copy its original's speaker would be a new
casting rule. On the maintainer's ruling, the hand-written titles and descriptions of the original Metzen
quests (8762, 8746) now keep "Metzen the Reindeer" in English letters too (4 corrections; 2 voice files remade).
Left out with a reason: the same 1,532 item descriptions still in Classic Era
English (listed in [Coverage](coverage.md)).

### 1.60.1.70338 → 1.60.1.70425 (2026-10-16)

Quest cache: 3,020 records, 2,947 quests (the finished WFJScan scan: 4 passes, 8,921 ids asked, 3,020 answered);
57 quests are answered that the 70338 cache lacked (most of them answered by an earlier build), and 26 quests 70338
answered are not answered on 70425 (they keep their English and Japanese, [ADR-050](../adr/050-english-is-additive.md)).
Client tables: 62, with the build's own hotfixes (ItemSparse 15 replaced, 4,773 added; SpellName and Spell 113
replaced, 2 added; GlobalStrings 9 replaced; QuestV2 88 replaced; BroadcastText 27 added; PlayerCondition 3 added);
no layout hash changed. The wago.tools cross-check: nothing differs except the same five rows as on 70338 that wago
has and ours lacks; QuestV2's highest id is 99,670. GlobalStrings: 17 keys new, 1 gone (`AADC_SOCIAL_TAB`), 9 values
changed (the subscription level 20 is now 10, the upgrade bullets say 60 instead of 70, the communities lines lost
cross-faction and any-realm, the character services ruleset). The UI extract: 4,483 files, 296 modified and 47 added
or removed from 70338. Forever now loads the new player tutorial (the addon translates it, surface `npe`), no longer
makes the minimap instance difficulty banner, and rebuilt the stable, the pet stats, the combat text options and the
minimap; the addon was changed to follow them. Two files are missing from the extract because the community listfile
does not name them yet (Forever's own action button and PvP match table overrides). The served-text inventory: one new
column (`uiexpansiondisplayinfoicon.f0`, not shown in the game world); `make family-rows` found 59 new rows: 28 listed
(5 statistics as title, description and criteria, 12 PvP scoreboard columns and tooltips, `MailBody:403`), 2 curated
(the Leylines respelling), 7 developer and 22 gossip. The English Collector file held nothing newer than 70338 (97
entries, none rejected, nothing added). The level 1 spell list went from 156 to 153. The build respelled one quest title
("Reading the Ley Lines" became "Reading the Leylines"), and the forever-vo import, which compared each capture's
title with ours, dropped that quest's progress English; it now also takes a renamed quest's capture from an English submission
([ADR-055](../adr/055-forever-vo-captures-as-an-english-source.md)), which keeps the line and adds one turn-in line
(quest 92516) now drafted. Item 9404 (Olaf's All Purpose Shield) got its first Forever tooltip
on this build; its hand-written line wrote the duration and a cooldown the English does not have, so it was ruled
out (a baked number) and redrafted with the Japanese its two siblings with the same English ship.

| Type | Reworded (shipped line now stale) | New English lines (to draft) | Not served on this build (English kept) | Drafted |
|---|---|---|---|---|
| quest | 28: 21 stale (13 descriptions, 7 objectives, 1 title) and 7 rejected because a number or a name moved | 23 | 26 not answered in the cache (above) | 28 redrafted and 23 new, all with word lists |
| objective | 2 | 2 | not recorded | 4, with word lists |
| gossip | 0 | 3 | not recorded | 3, with word lists |
| item | 66 (65 machine-drafted, 1 hand-written) of 96 changed lines (60 descriptions, 36 names) | 73 new items (names); their descriptions as the client serves them | not recorded | 65 redrafted, 18 new; the hand-written line of item 8051 corrected (a condition added); 16 `accept` rulings moved onto the redrafts |
| spell | 229 (184 descriptions, 45 auras; 228 machine-drafted, 1 correction) of 238 changed lines | 82 new spells (names, descriptions, auras) | not recorded | 228 redrafted descriptions and auras, 65 new; the correction of spell 20015 now uses the template's number instead of a fixed 70; 7 `accept` rulings moved onto the redrafts |
| ui | 8 (5 reworded, 3 whose markup changed) | 94 keys (the new player tutorial, the stable, pet stats, combat text options, statistics, scoreboard columns, popups and chat) | `AADC_SOCIAL_TAB` gone | 94 new and 8 reworded keys, with word lists |
| book, area | 0 | 0 | none | none |

Voice: 14 files remade, for the quest text that changed. Left out with a reason: the item descriptions still in
Classic Era English (1,532, listed in [Coverage](coverage.md)), the 11 picture-only book pages, and 38 spell
descriptions and 10 auras whose template uses a code drafting cannot place yet (each with its reason in
[Coverage](coverage.md)).

### 1.60.1.70291 → 1.60.1.70338 (2026-10-10)

Quest cache: 2,986 records, 2,916 quests (the finished WFJScan scan: 4 passes, 8,957 ids asked, 2,986 answered);
4 quests have new text (81570, 95817, 95818 and the title of 79096); three `<UNUSED>` placeholder quests (810, 814,
7904) are no longer answered, so their pfQuest stand-in English is back, untranslated (placeholder quests are never
drafted), and quest 137 is now answered as a placeholder and its pfQuest stand-in dropped; 7 quests an earlier build
answered are not answered on 70338 (they keep their English and Japanese, [ADR-050](../adr/050-english-is-additive.md)). Client tables: 62, with the build's own
hotfixes (ItemSparse 17 replaced, 4,706 added; SpellName and Spell 1 replaced; QuestV2 25 replaced; BroadcastText 1
added); no layout hash changed. The wago.tools cross-check: nothing differs except five rows wago has and ours lacks
(ItemSparse 285352 to 285354, SpellName and Spell 1318286, ItemEffect 237926 and 237927: a tabard, a backpack and a
companion with its summon spell). The UI extract: 4,434 files, none changed. The served-text inventory: 10 columns
changed (row counts only), none added or dropped; `make family-rows` found no new row. The gnome intro subtitles
(BroadcastText 329279 to 329282) left the archive and keep their 70291 English and Japanese. The English Collector
file held nothing newer than 70291 (364 entries, none rejected, nothing added).

| Type | Reworded (shipped line now stale) | New English lines (to draft) | Not served on this build (English kept) | Drafted |
|---|---|---|---|---|
| quest | 0 | 10 (3 titles, 3 objectives, 3 descriptions, and the title of 79096) | 7 | 10, all with word lists where there is something to annotate (79096's title and 95817's title are names and ship in English letters) |
| item | 0 | 9 items (names); 4 descriptions still Classic Era English | 12 | 1: item 6723 gained a Forever tooltip, and its hand-written line (a different stat with a fixed number) was ruled out and redrafted |
| spell | 0 | 0 | 108 | none |
| ui, gossip, book, objective, area | 0 | 0 | ui 168 | none |

Voice: 3 files made, for the three new quest descriptions (read by the narrator: no quest giver in the open database
yet). `make voice-levels` now keeps the level of a quest the new cache does not answer, so its audio stays in its
level band's pack (92480, 94559 and 98471 on this build).

### 1.60.1.70245 → 1.60.1.70291 (2026-10-09)

Quest cache: 2,880 records, 2,809 quests (the finished WFJScan scan: 4 passes, 9,421 ids asked, 2,880 answered);
5 quests are answered for the first time, and 123 quests an earlier build answered are not answered on 70291 (they
keep their English and Japanese, [ADR-050](../adr/050-english-is-additive.md)). Client tables: 62, with the build's
own hotfixes (ItemSparse 15 replaced, 4,697 added; SpellName and Spell 1 replaced; QuestV2 25 replaced;
BroadcastText 9 added); no layout hash changed, and one table is new to the pipeline, PVPStat (the scoreboard's stat
names, read as the `PvpStat` family). The wago.tools cross-check: 0 rows differ on all eight tables; ours has only the
hotfix rows. The UI extract: 4,434 files, 206 changed from 70245 (179 modified, 21 added, 6 removed); the addon was
changed for the inspect window (its talents button is gone, a PvP pane is new), the pet level line, the tracker's
quest tags and the new voice chat (Discord) strings. The served-text inventory: 40 columns changed, none added or
dropped. The English Collector file was imported with the build (364 entries, none rejected); the 181 lines that
looked reworded were the collector's filled-in numbers set against the client's templates, and the client's text was
kept.

| Type | Reworded (shipped line now stale) | New English lines (to draft) | Not served on this build (English kept) | Drafted |
|---|---|---|---|---|
| quest | 18 (15 descriptions, 3 objectives) | 5 | 123 not answered in the cache (above) | 1 new title, 18 redrafted (among them quest 922's line, held back before), all with word lists |
| item | 25 | 52 | not recorded | 21 new, 20 redrafted; one hand-written line (9397) ruled out for a number the template fills in and redrafted; the collected item 248008 |
| spell | 104 (descriptions and auras) | 118 (names, descriptions, auras) | not recorded | 112 new and 36 redrafted descriptions; 19 new and 22 redrafted auras |
| objective, area | 1 objective, 1 area | 1 objective | not recorded | 1 new and 1 redrafted objective, 1 area |
| gossip | 0 | 1 | not recorded | 1, with a word list |
| ui | 18 | 54 (with the beta Legacy achievement, its criteria, the gnome race intro subtitles and 9 PvpStat rows) | not recorded | 73 keys, new and reworded, with word lists; `AchievementReward:684` brought to the settled word レガシーポイント; `HUNTER_AGILITY_TOOLTIP` now has the same English as `ROGUE_AGILITY_TOOLTIP` and shares its Japanese |
| book | 0 | the 11 picture-only pages left over from earlier builds | not recorded | none |

Voice: 17 files remade, 15 for quest text that changed and 2 for speakers recast by `make voice-speakers`. Left out
with a reason: the two item tooltips whose template the pipeline cannot render yet (279976 `too_many_variants`, 286405
`branches_indistinguishable`), 59 new spell lines whose template uses a code drafting cannot place yet (mostly the
`$@spellaura` auras of the new spells; each with its reason in [Coverage](coverage.md)) and the picture-only book
pages. The quests the 70291 cache did not answer keep the English an earlier Forever build served: the Classic Era
cache, imported first, now leaves a quest alone when it holds a newer client's English ([Pipeline](../systems/pipeline.md)). A new step,
`make family-rows` ([pipeline](../systems/pipeline.md)), now lists every client-table row no key ships;
nothing had slipped through before this build.

### 1.60.1.70170 → 1.60.1.70245 (2026-10-07)

Quest cache: 3,003 records, 2,927 quests (the WFJScan known-list scan of 15,850 ids and its slow recheck); 605
quests are answered for the first time, most of them vanilla quests already carried from Classic Era, and 12 quests
70170 answered are not answered on 70245 (they keep their English and Japanese,
[ADR-050](../adr/050-english-is-additive.md)). Client tables: 58, with the build's own hotfixes (ItemSparse 4,666
rows added; SpellName and Spell 14 replaced, 7 added, 1 removed; QuestV2 477 replaced; BroadcastText 12 added). The
wago.tools cross-check: 0 rows differ on all eight tables; ours has only the hotfix rows, and the one ItemEffect row
wago has and ours lacks (234068) is a row the hotfix cache removes. QuestV2's highest id is 99,411. The UI extract:
4,419 files; two changed from 70170 (the whisper target pattern in the chat edit box, a closure in the talent
tooltip), both in paths the addon uses (the edit box header, the talent tooltip event), neither needing a change. The served-text inventory: no column added or dropped.

| Type | Reworded (shipped line now stale) | New English lines (to draft) | Not served on this build (English kept) | Drafted |
|---|---|---|---|---|
| quest | 12 machine (4 titles, 5 objectives, 3 descriptions); 5 more machine lines rejected because a name in the English changed (Proudmore, Dragonmaws, Potion, Magus Voidglare); 4 hand-written | 120 titles, 113 objectives, 113 descriptions | 6 (the served record: it compares with every earlier build and counts a quest the build's QuestV2 still lists as served, so it differs from the 12 the cache comparison gives) | 120 titles, 113 objectives, 113 descriptions, the 17 machine lines redrafted, all with word lists; the 4 hand-written lines reviewed: 2 kept (a full stop, `WANTED:`), 2 corrected (`Incendia Powder` now capitalised) |
| item | 0 | 29 tooltips; 8 hand-written lines that start shipping because the item is served now | 12 | 29 new; of the 8 hand-written lines, 6 ruled out and redrafted (3 with numbers the template fills in, one fixed value, and 2 that named the wrong stat: parry for a shield block chance, critical strike for bonus healing), 2 (10769, 10770) held back: no tooltip English names their stat yet, so they ship nothing until a build gives it; one redraft from the 1.60.1.70170 round (7747) also got its `accept` ruling |
| spell | 0 | 0 | 108 | none |
| objective, area | 0 | 18 objectives, 5 areas | 0 | 17 objectives (one is only an item name, listed in `objective_names.txt`), 5 areas |
| gossip | 0 | 5 (a quest's other wordings and completion log lines) | 0 | 5, with word lists |
| ui | 0 | 0 | 160 keys no longer used | none |
| book | 0 | 24 pages (11 unique), left over from earlier builds | 0 | none: picture-only pages and one name-and-dates page |

Left out with a reason: two item tooltips whose template the pipeline cannot render yet (279976 `too_many_variants`,
286405 `branches_indistinguishable`), the spell templates already listed for a follow-up, and the two riding skills.
Not-names entries were added for ordinary capitalised words the name check flagged (`Attack Power`, `Neutral` as a
reputation standing, the title words `On the Lam`, `Highway Robbery`, `Sentiments`, and `rogue` for stray elementals).

### 1.60.1.70124 → 1.60.1.70170 (2026-10-02)

Quest cache: 2,406 records (the all-ids sweep, cut by a logout near the top of the range, a catch-up scan of
10,156 ids, then a slow recheck of 26 quests an earlier build answered, 3 passes at 2 s, which got 2); 24 quests an earlier build answered are not answered on 70170; they keep their English and Japanese ([ADR-050](../adr/050-english-is-additive.md)). Client tables: 31, with
the build's own hotfixes (4,496 ItemSparse rows added). The wago.tools cross-check: 0 rows differ on all eight
tables; every row count difference is a hotfix wago's export does not carry (ItemSparse 4,496, SpellName 8, Spell
16, GlobalStrings 1), and wago has no row ours lacks. The UI extract: 4,412 files, 121 changed from 70124.

| Type | Reworded (shipped line now stale) | New English lines (to draft) | Not served on this build (English kept) | Drafted |
|---|---|---|---|---|
| quest | 111 machine (87 descriptions, 23 objectives, 1 title); 14 more machine lines rejected because a name or number in the English changed | 70 titles, 63 objectives, 67 descriptions | 2 (titles of 1005, 1006, not answered on 70170) | 71 titles, 96 objectives, 154 descriptions (the 125 reworded or rejected lines redrafted), all with word lists |
| item | 255 tooltips (213 machine, 42 hand corrections) | 41 tooltips (26 flavour lines the bare-label rule used to skip) | 3 | 41 new (6 lines that are only a name ship it, ruled `accept`); 213 redrafted; 11 hand-written lines ruled out earlier redrafted; the 42 hand corrections reviewed: the buff's duration moved from `$D2` to `$D3` because the English now writes "10 sec", a duration the client reads |
| spell | 383 (324 descriptions, 58 auras machine, 1 description hand correction) | 16 descriptions, 17 auras (visible spells; 19 flavour lines) | 16 | 24 new descriptions (5 only a name), 324 redrafted; 23 new auras, 58 redrafted; the hand correction kept (a typo fix in the English) |
| objective, area | 8 objectives | 10 objectives | 0 | 10 new, 8 redrafted |
| ui | 34 machine; 2 rejected (`STAT_SPELLHEALING_TOOLTIP`, `STAT_SPELLPOWER_TOOLTIP`: the English gained line breaks) | 32 keys the 70170 windows newly use (combat text options, free bag slots, quest fading, tip of the day, group finder playstyle, stable buttons) | 1 key no longer used | 42 new keys (with the titles tab and pane keys, which the 70170 window now shows); 36 reworded keys (27 kept as they were, 9 new Japanese); word lists for every changed UI line |
| book | 0 | 24 pages (11 unique), left over from earlier builds | 0 | none: picture-only pages and one name-and-dates page |
| gossip | 0 | 0 | 0 | none |

Left out with a reason: placeholder or test quest text (four descriptions: `[PH] Collect …`, `$Tpunk;! …`), a spell
description that is only `???`, three spell descriptions whose branches differ only in prose
(`branches_indistinguishable`), and 171 tooltip lines whose template the pipeline cannot render yet (included
`$@spellaura`, `$@spelldesc` and `$@expandkey` text, an included spell this build does not have, branches that differ
only in prose, too many variants), listed for a follow-up. The two riding skills (33388, 33391) are among them: their
English lists every riding ability the character knows. Not-names entries were added for ordinary capitalised words
the name check flagged (flavour text, `Right Click`, `Maximum Health`, terrain words).

### 1.60.1.70009 → 1.60.1.70124 (2026-10-01)

| Type | Reworded | New English lines | Gone | Drafted |
|---|---|---|---|---|
| quest | 2 (5638: Laurena → Rohan) | 84 on 36 quests (22 quests new to Forever; 13 found only by the all-ids sweep) | 18 (7 `<UNUSED>` stubs the placeholder filter now drops) | 23 titles, 13 objectives, 12 descriptions; 2 redrafts; 1 hand-written line ruled and redrafted (7945) |
| item | 0 | 66 (11 tooltip texts) | 0 | 13 tooltips; 4 range rows redrafted to one slot (1447, 5631, 5633, 16252) |
| spell | 1 (1309410 aura) | 0 | 0 | the earlier variant that matches the new English promoted |
| objective, area | 0 | 3, 1 | 0 | 4 |
| ui, gossip, book, unit | 0 | 0 | 0 | none |

Left out with a reason: test or stub English (quests 1, 9065, 7682, 94559, 94901, 94902; the title markers of 93173,
94898, 97583; spell 457021), name-only text (items 14625, 278051), picture-only or name-and-dates book pages (11), and
three belt-tinker / expertise tooltips whose branches differ only by prose (1226210, 1226211, 1234040 / 1234805:
`branches_indistinguishable`). Readings and meanings were written for every drafted quest line and for the 25
holiday and reputation quest lines that started shipping on this build.

## Related

- [Pipeline → Translation batches](../systems/pipeline.md#translation-batches) · [Translation style guide](../content/translation-style-guide.md) · [Readings](../systems/readings.md) · [Fix reports](fix-reports.md) · [Coverage](coverage.md) · [Voice: kana lines](voice.md#kana-lines)
- [Local setup → Machine drafts](local-setup.md#machine-drafts) · [Testing strategy](../testing/strategy.md) · [Release](release.md) · [Glossary](../glossary.md)
- [ADR-014](../adr/014-machine-drafted-text-and-ui-dictionary.md) · [ADR-023](../adr/023-server-only-text-drafted-in-measured-batches.md) · [ADR-028](../adr/028-a-duration-is-copied-not-named.md) · [ADR-043](../adr/043-included-text-icons-and-branch-variants.md) · [ADR-048](../adr/048-stat-words-in-tooltips.md) · [ADR-078](../adr/078-japanese-names-keyed-by-english-and-kana-voice-lines.md)
