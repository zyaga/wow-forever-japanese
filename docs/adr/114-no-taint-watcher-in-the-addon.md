# ADR-114: No taint watcher in the addon

- **Status:** Accepted
- **Date:** 2026-11-28

## Context
Since ADR-058 the addon carried a taint watch (`UI/TaintWatch`): a check of the action bar fields every 2 seconds, a sweep of one bar every 10 seconds, post-hooks on the bar fields' writers, a ring of the last 200 game events, a scan of every global after a refused action, and the problem log's `blocked` entries with a chat line. The taint fix work added a walk of every global after login and a stack trace on calls of 37 game functions.

All of it ran on every player's machine, all session. Two of its pieces had not been measured on the final code: the walk's worst slice was last read at 3 ms, over its own 2 ms limit, and the caller trace took a stack trace on each of the first 2,000 calls of a session.

The maintainer asked how other addons do this. Every addon installed on the maintainer's machine was read for it. None runs a watcher of this kind: no addon walks the globals, none traces callers, none checks fields on a timer. Ellesmere UI reads `issecurevariable` once, on demand, to tell whose frame something is; Baganator reads a stack inside three bag hooks to decide what to do, not to log. Only BugGrabber listens for the refused-action events, because catching errors is its job. The others keep clean by never making the risky write, and write their rules down beside the code.

The causes found in the taint fix work were found by the window test in the test addon, with isolated runs, not by the watch's log.

## Decision
1. The addon carries no taint watcher: no field checks, no bar sweep, no writer hooks, no event ring, no walk, no caller trace, no `/wfj taint`.
2. The addon does not listen for `ADDON_ACTION_BLOCKED` or `ADDON_ACTION_FORBIDDEN`: it logs nothing and prints nothing about them.
3. The reading lives in the test addon: the window test's `touch`, `covers`, `open`, `watch` and `isolate` parts, run by the maintainer.
4. The problem log keeps what it is for apart from that: sessions, failed setups, lost hooks, slow passes and the addon's own Lua errors.

## Consequences
- Nothing of the addon runs on a timer or on every game event to look for taint, so it costs a player nothing.
- A player who hits a refused action gets no hint from the addon. BugGrabber, if installed, records the call; the bug form asks whether it happens with only this addon on.
- A new fault of this kind is found by the window test before a release, or reproduced from a report with an isolated run.
