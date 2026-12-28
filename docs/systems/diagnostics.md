# Diagnostics log

> The addon's own record of problems seen in game, kept so they can be read after a reload or a crash.

## Purpose
Some failures only show in a long play session: a hooked method that stops working, a surface whose setup failed, a pass that takes long enough to feel. The log keeps them so they can be read after a reload.

## What is recorded
| Kind | When | Fields |
|---|---|---|
| `session` | each load (login or `/reload`) | client build, addon version, the surfaces whose setup failed |
| `init` | each surface whose setup failed, at load or later (a load-on-demand window) | the surface, the error (300 characters at most) |
| `spellbooknames` | the first time in a session the spellbook shows Japanese on the addon's own labels (`UI/SpellBookNames`, an experiment, [ADR-058](../adr/058-text-blizzard-measures-on-a-protected-path-stays-untouched.md)) | `labels` (how many showed), and of those `names`, `subtexts`, `levels`, `headers`, `pages`; `property` (`alpha`: what was changed on the game's text), `combat` |
| `hook` | a method the addon post-hooked on one frame (`Diag.watch`) no longer reads as a function, or is another function than the hook the addon left there (`seen = replaced`) | frame, method, what it reads as, its type on the frame's own table and on what the frame inherits |
| `font` | message `dialogueui tag face`: the frame after a Dialogue UI quest tag got its Japanese, the tag no longer wears the bundled face (its Japanese would show as empty boxes); the face goes back on | the face's path, size and flags, and the font object it follows |
| `speech` | an NPC's chat line (`CHAT_MSG_MONSTER*`, `CHAT_MSG_RAID_BOSS*`) that ships Japanese was left English, or its English could not be read | the reason (the message, below), `event`, the chat frame (`frame`), the line's gossip key (`key`, 16 hex characters; absent when the English could not be read) |
| `chatsystem` | a chat line holding the client's death recap link stayed English, or a chat line arrived secret (chat messaging lockdown) | the message names the reason and the chat type id: `death link stays English: no row (type 1)` (no trusted `DEATH_RECAP_TEXT` row), `: client English` (the client's death recap words are not the English the row was checked against), `: link shape` (no `death:` link with that label in the line), `: remember refused` (past the limit of remembered lines); `secret line (type 1)` for a line whose text cannot be read (so a death link inside it cannot be seen). `chatType` (absent for a line with none). One entry per message per session, repeats counted; never the text |
| `speechline` | every NPC chat line (`CHAT_MSG_MONSTER*`, `CHAT_MSG_RAID_BOSS*`), translated or not, so one sighting in play says why a line stayed English | the outcome and the key as the message (`translated`, `no Japanese` when no Japanese ships under the key, or the first `speech` reason), `event`, `frame`, `key`, `shipped` (Japanese ships under that key), `translated` (the line was rewritten with its Japanese), `hasToken` (the English still has the speaker's `%s`), `speakerInText` (the speaker's name is written into the English; `none` or `secret` when there is no readable speaker), `speakerKey` and `speakerKeyShipped` (the key with the name put back as `%s`, and whether Japanese ships under it); `target` (who the line is said to: `none`, `me`, `other` or `secret`), with `targetSep`, `targetSpace` and `targetStartsMe` (whether the target name holds the surname separator or a space, and whether it starts with this character's name), `meSep` and `meSurname` (whether `UnitName("player")` holds the separator or returns a surname: Forever characters have one), `collector` (what the English collector answered for the line, with its reason, or `not asked` when the line was said to someone else, names a party member, or is in an unknown language), and `other` (`target` or `party` when the line's Japanese was found under another player's name, from the line's target (its first name or the whole target) or from a party member named in it; the line's `key` is then the shipped row's, which holds no name; a line that names another player with no row found has no `key` or `speakerKey`, since both would be hashes of English holding that name); flags only, never a name; `english` (`none`, `secret` or a type) when the English cannot be read. One entry per outcome and key per session |
| `slow` | one of the addon's timed passes took 8 ms or more in one frame, all its calls in that frame added up ([Timing the addon's own work](#timing-the-addons-own-work)) | the label as the message (one of the labels in the table below), `ms` (the frame total, to a tenth), `kb` (the Lua memory allocated in that frame), `calls` (how many calls in that frame). A repeat raises `n` and keeps the largest `ms` with its `kb` and `calls` |
| `perf` | at logout (so also on `/reload`), message `session totals` | `rows`: every timed or counted label of the session, one `label calls ms max kb` part each (total ms and longest call in ms to a tenth, KB allocated), most total time first, joined by ` \| ` |
| `memory` | every 5 minutes | the Lua memory |
| `worddata` | the word data folder (`WoWForeverJapanese_Words`, [ADR-119](../adr/119-the-word-data-loads-on-demand.md)) could not load when a word feature asked for it, or loaded from another version, once per session | the reason as the message: `WoWForeverJapanese_Words is missing`, `WoWForeverJapanese_Words is <its version>, the addon is <version>: loaded anyway`, `WoWForeverJapanese_Words did not load: <the client's reason>`; or `after the word data loaded: <error>` when the refresh after a load raised |
| `slices` | work done a little each frame ([Word status → Counting in slices](word-status.md#counting-in-slices)) | a job that raised and was dropped: `<job> stopped: <error>` |

Every entry also carries the local time (`at`), seconds since the client started (`up`) and the Lua memory in KB (`memKB`). The same kind and message again in one session adds to that entry's count (`n`) and last time (`last`) instead of a new entry, so something repeating every few seconds never pushes the rest out. The log keeps 500 entries: over that, the oldest memory sample goes first, then the oldest `slow` or `perf` entry (a session adds one per slow label and one set of totals), then the oldest `speechline` while there are more than 100 (one per NPC line, so the most numerous), then the oldest problem, then the oldest `speechline`, then the oldest session (so a log full of problems still keeps the latest NPC lines), and it never keeps more than 50 sessions.

A `speech` entry's message is one reason per exit of the chat hook (`Speech.onAddMessage`):

| Reason | What happened |
|---|---|
| `not hooked` | logged once at load, not per line: the speech hook was not set up, so no NPC line is translated or traced; `missing` names what was not ready (`frames`, `chat types`, `key` or `ChatSystem`) |
| `unknown chat type` | the line's chat type id is not one the addon knows |
| `no line` | no chat frame or no line text was passed |
| `no eventArgs` | the client passed no event arguments |
| `no formatter` | the client passed no function to rebuild the line |
| `no TransformMessages` | the chat frame has no `TransformMessages` |
| `no English` | the event's English is missing or empty |
| `secret text` | the English or the line is a secret value |
| `NPC talk off` | the player turned NPC talk off |
| `translation refused` | the line ships Japanese but `Speech.translate` refused it (for example its `%s` count differs from the English); the prefix ("says:") is still translated |
| `formatter error` | the client's formatter failed on the Japanese; the prefix is still translated |
| `line unchanged` | the line came out the same as the English |
| `remember refused` | the chat history store refused the line |
| `no line matched` | the history filter matched no line; the line still counts as handled |

An entry is written only when the line's English has a shipped gossip row (status `.`, non-empty Japanese), or when the English cannot be read at all. A line with no translation is never logged. With the usual dedup, each reason is one entry per session, with its count in `n`. Boss emotes in the middle of the screen and chat bubbles are not logged. A chat frame whose `AddMessage` was never hooked logs nothing here; a hook that was lost is already a `hook` entry.

A `hook` entry also prints one chat line, once per session, ending in "/wfj log shows it".

## The addon's own Lua errors
Forever hides Lua errors by default, so a player never sees an error in this addon's code. `Core/ErrorLog.lua` keeps them in the same table, under `WFJ_Log.errors`, for a bug report ([fix reports](fix-reports.md), "Bug and idea reports"; [ADR-057](../adr/057-catching-the-addons-own-lua-errors.md)).

- **How it catches them.** `Core/ErrorLog.lua` is the first file in the TOC, so it catches load errors in every other file. At load it reads the client's current error handler (`geterrorhandler`) and sets a wrapper (`seterrorhandler`). The wrapper records the error inside `pcall` and then always calls the previous handler with the same arguments, so the game's Lua error window, BugSack and other addons see every error as before. An error raised while recording is never recorded again.
- **Errors a setup step catches.** A setup step in `Main.lua` runs inside its own `pcall` (the step guard), so its error never reaches the handler. The guard hands it to `ErrorLog.recordCaught`, which keeps it the same way, from the message alone (no stack is left to read).
- **The stack.** `ErrorLog.stack` reads it the way the client's own handler (`Blizzard_ScriptErrors.lua`) does: the current callstack height less the error's. Because that level comes from the error's own height, the extra wrapper frame does not change what the client prints. A handler called directly, outside an error, has no error height and uses offset 0, as the client does. On a client without the height functions there is no stack, and the message alone decides. The wrapper's own `Core/ErrorLog.lua` frames are left out of the stored stack.
- **Only errors raised in this addon's files.** An error is kept only when it was raised in a file under `WoWForeverJapanese/`. The file that decides is the one the message names at its start (`path:line:` or `[string "..."]:line:`). For a message without one, it is the top Lua frame of the stack, skipping `[C]` frames, `(tail call)` and the wrapper's own frames. A path counts as ours when `ForeverJapanese/` (or `\`) follows `WoW` after a `/`, `\`, `@` or the start, or follows the client's front-truncated form, as in `...rface/AddOns/WoWForeverJapanese/UI/MinimapButton.lua:144:`. An error whose message names another addon's or Blizzard's file is not ours, even when this addon's code is lower in the stack. A `/run error("x")` typed in chat names `[string "..."]` and is not kept. A value the client marks as secret (`canaccessvalue`) is not read.
- **What is stored.** Each entry holds `msg` (500 bytes at most, cut on a UTF-8 boundary), `stack` (12 lines and 1,000 bytes at most), `n` (how often), `first` and `last` (local time) and `sent`. No local variables. The same error again adds to `n` and moves `last`. For matching, table, function, userdata and thread addresses in the message are blanked, so the same error raised on another table is one entry. A repeat of an error already sent starts over as a new one: `sent` is cleared, `n` is 1 and `first` restarts.
- **Cap.** 30 errors. Over that, the oldest sent error goes first. With none sent, the newest is dropped, so the first errors (most often the cause of the rest) are kept.
- **The player's name.** Written as `<name>` wherever it appears as a whole word in a message or stack, before the message is cut to length. A name that is a file name in a path (`/Main.lua`) is left alone, since the report needs the file. The scrub runs again at `PLAYER_ENTERING_WORLD` for an error caught before the name was known.
- **Before the log loads.** Errors caught before `WFJ_Log` loads are held in memory and merged when it loads: a repeat adds its count and keeps the later time, and an entry caught before the clock was set up gets the load time (the clock reads the time once the `compat` step has run; a time it still cannot read shows as `?` in a bug report). A saved entry that is not a table with a string message is dropped at load.
- **Chat line.** The first error stored in a session prints one line: `WFJ: the addon hit a Lua error. /wfj bug reports it.`
- **No setting.** Nothing turns capture on or off.

**Another error addon.** BugGrabber (the part of BugSack that catches errors) sets its own handler, never calls the one before it, and then makes `seterrorhandler` do nothing. `!BugGrabber` loads before this addon. With it present this addon's wrapper sees no errors. At `PLAYER_ENTERING_WORLD`, once every addon has loaded, `ErrorLog.checkOurs` compares the active handler with the wrapper. When they differ (and none of this addon's errors reached the wrapper this session), the report window's bug summary says another addon catches Lua errors and asks the player to paste this addon's errors from it. The addon never reads BugGrabber's store: that would be a dependency on another addon.

## No taint watcher in the addon
The addon carries no watcher for values written in its name, and does not listen for the game's refused-action events: it does not log them, and it prints nothing about them ([ADR-114](../adr/114-no-taint-watcher-in-the-addon.md)). None of the other addons studied for it does either; they keep clean by never doing the risky write, and catching errors is BugGrabber's job. The reading lives in the test addon instead, which only the maintainer runs ([Testing → the window test](../testing/strategy.md)).

## Timing the addon's own work
`Core/Perf.lua`, on unless switched off for the session (`/wfj perf off`). It is pure: `Main` injects the clock (`debugprofilestop`, milliseconds), the Lua memory (`collectgarbage("count")`, KB) and the frame stamp (`GetTime`, the same all through one frame). It times the addon's central write paths and the work that runs with no window open, each under a label. `Perf.call(label, fn, ...)` times one call and returns `fn`'s first result; `Perf.wrap(label, fn)` gives a timed copy of `fn` for a script handler or a ticker; `Perf.count(label)` counts an event, at next to no time of its own.

| Label | What it times |
|---|---|
| the surface name the call carries | `Render.show` and `Labels.show`: every line the addon writes into a window |
| `help` | `HelpTooltip.walk`, `walkAs` and `appended`: the tooltip walks that match lines to the client's own strings |
| `refresh` | `Render.refresh`: every open line again when the reveal key, a setting or the master switch changes |
| `tooltip.<kind>` | a tooltip pass that runs (`item`, `spell`, `aura`, `compare`: only when the tooltip is one of the addon's; `currency`, `mount`, `pet`, `set`, `lock`, `totem`, `party`, `flyout`: each `TooltipData` post-call) |
| `tooltip.item.read`, `.collector`, `.sets`, `.structural` | the parts of a full item pass: reading the tooltip's lines, recording the English, the set bonuses, the lines matched to the client's own strings |
| `tooltip.item.reused`, `tooltip.item.full` | counts: an item pass that only put the Japanese back on a rebuild with the same lines, and one that ran in full ([Tooltip rebuilds](../architecture/addon-modules.md#tooltip-rebuilds)) |
| `tooltip.compare.reused`, `.unchanged`, `.full` | counts: a comparison pass that put the Japanese back, one that found the tooltip shown again with nothing new, and one that ran in full |
| `tooltip.refit` | the two `Show()` calls that redraw a tooltip after its lines changed: the client's own tooltip code runs again inside them |
| `tooltip.release` | a tooltip's `OnHide` cleanup: its records restored and dropped |
| `idle.main.event`, `idle.diag.tick` | `Main`'s event handler and the log's own timer (the hook checks and the memory sample) |
| `idle.study.tick`, `idle.textwatch`, `idle.dialogueui.event`, `idle.voicepanel.event`, `idle.voiceplayer.event` | the study tab's timer, the text watch's per-frame check, and the Dialogue UI, voice panel and voice player event handlers |

The `idle.*` labels are the work that runs whether or not any window is open, so a stutter with nothing on screen can be traced too.

- Each call's time and the Lua memory it allocated (0 when the collector ran during the call) are added to its label's total for the current frame and for the session. A count adds one call and next to no time. Only the outermost call of a label counts, so a walk inside a walk is counted once. A call that raised and never closed is set aside at the label's next call in a later frame.
- Nothing runs on its own. When the first timed call of a later frame ends, the frame before is looked at: each label whose total reached `Perf.SLOW_MS` (8 ms, half of a 60 fps frame) is one `slow` entry. A label under it logs nothing.
- The `slow` log is guarded: a failure there never reaches the write that was timed. On logout the last frame is looked at too, and then the session's totals are one `perf` entry (`session totals`, every label), so a `/reload` is all it takes to keep them.
- The timed functions return exactly what they returned before. They call `WFJ.Perf` directly: it loads before every surface (the specs load it first too), and without its clock it does nothing. Nothing is allocated per call.
- `/wfj perf off` takes the clock away for the rest of the session: every timed call is a plain call, nothing is logged, so the addon can be measured with no timing at all. `/wfj perf on` brings it back. It is not saved: a `/reload` turns timing on again.

`/wfj perf` prints the session's 10 labels with the most total time (`/wfj perf <n>`: the top n), one line each: label, calls, total ms, longest single call in ms, KB allocated (`perf: nothing timed yet` before any call). `/wfj perf reset` clears the session totals and prints `perf: totals cleared`; `slow` entries already in the log stay.

**Tracing lag.** `/reload` after the stutter and read the `slow` entries and the `perf` entry (`/wfj log 30`): a `slow` label names the surface, tooltip pass or idle handler, `ms` how long it took in its worst frame, and `calls` whether that was one slow call or many cheap ones; the `perf` rows give the whole session, counts included (how often the client rebuilt a tooltip, how often the addon reused its last pass). `/wfj perf` gives the session's totals so far.

## Tracing a blocked action
1. **Reproduce it with the window test.** `/wfjtest touch` lists every field written in the addon's name; `/wfjtest isolate` takes one finding apart one write at a time, opened by the maintainer ([Testing](../testing/strategy.md)). BugGrabber's file holds the refused call with its stack.
2. **Find the write.** The isolated test names the write after which a value takes the addon's name. The fix removes that write; it never excuses the value.
3. **Prove the fix in game** with the same section, before and after.

Never turn on the client's `taintLog` on Forever: it makes every post-hooked method fail when Blizzard calls it ([Client limits](../architecture/client-limits.md)).

## Adding to it
`WFJ.Diag.log(kind, message, fields)` from any module. `fields` holds strings, numbers and booleans; anything else is stored as its type name. `WFJ.Diag.watch(frame, method, label)` after a `hooksecurefunc` on a single frame adds that hook to the checks (every 5 seconds).

Watched now: chat frames' `AddMessage` (`UI/Speech`), chat edit boxes' `UpdateHeader` (`UI/ChatTabs`), the XP bars' `UpdateCurrentText` (`UI/MicroMenu`), gamepad prompts' `SetPromptText` (`UI/Gamepad`).

## Reading it
- In game: `/wfj log` prints the last 10 entries, `/wfj log 30` the last 30 (at most 50), then one line with the Lua errors: `errors: N recorded, M not sent (/wfj bug)`.. `/wfj perf [n]` prints the slowest timed passes this session; `/wfj perf reset` clears them; `/wfj perf off` and `/wfj perf on` switch timing off and on until the next reload.
- After the session: `WTF/Account/<ACCOUNT>/SavedVariables/WoWForeverJapanese.lua`, the `WFJ_Log` table. The client writes it on logout, `/reload` and exit, not on a crash.

## Privacy
No game text, no character, realm or account name, no chat, no location. Frame and function names, counts and times only. A `speech` or `speechline` entry names the line by its gossip key, a hash of its English ([ADR-005](../adr/005-gossip-key-fingerprint.md)), never by its text or the speaker's name. A `slow` entry and the `perf` entry keep labels, counts, times and memory only: they name a surface, a tooltip pass or an idle handler, never a tooltip's or a window's text. The tooltip pass keeps its last lines' English in memory to tell a rebuild with the same lines; that is never written to the log or saved. A stored Lua error holds the error's own message and stack, with the player's name written as `<name>`; stack paths start at `Interface/AddOns/`, never the account folder.

## Key files
`addon/WoWForeverJapanese/Core/Diag.lua` · `Core/ErrorLog.lua` · `Core/Perf.lua` · `Main.lua` (load, session, start, the error, stack and timing deps) · `UI/Speech.lua` (`speech` and `speechline` entries) · `tests/lua/spec/speech_spec.lua` · `UI/Slash.lua` (`log`, `taint`, `perf`) · `tests/lua/spec/diag_spec.lua` · `tests/lua/spec/perf_spec.lua` · `tests/lua/spec/errorlog_spec.lua` · `tests/lua/spec/taintwatch_spec.lua`
