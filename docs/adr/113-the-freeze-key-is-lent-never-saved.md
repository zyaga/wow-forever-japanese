# ADR-113: The freeze key is lent for the session, never saved

- **Status:** Accepted
- **Date:** 2026-11-28

## Context
The frozen tooltip's binding got Ctrl+F by itself, once per account (ADR-108, point 11): at the client's first bindings event the addon bound Ctrl+F and saved the player's bindings.

On a first load that event comes before the client has loaded the player's saved bindings. Two things followed, both seen in game on the released 0.15.0:

- The client answered no binding set the save could take, and refused it: `Usage: SaveBindings(1|2)`, a Lua error on every first install (reported by a player, and reproduced on a fresh settings file).
- Saving into the set the client named instead was tried as a fix, and it saved the bindings as they stood at that moment, empty, over the player's own: no movement key worked until the game was force quit.

Every other addon on the maintainer's machine that gives itself a key without a click from the player uses an override binding and writes nothing (Ellesmere UI's quick draw and quest item key, Baganator, Dialogue UI). One of them first wrote saved bindings, then replaced that with an override and shipped a repair, for the same reason: a saved write takes the key from the player for good.

## Decision
1. The binding ships with no key. Ctrl+F is lent to it for the session as an override binding on the addon's own frame. The player's saved bindings are never written.
2. It is lent only once the client has said its saved bindings are in (`BINDINGS_LOADED`) and the player is in the world, the two events the client's own code waits for before it changes bindings at login.
3. It is lent only while the binding has no key of the player's, nothing of the player's is on Ctrl+F, and the reveal key is not a Ctrl key.
4. Every bindings event looks again, so a key the player sets wins at once. An override wins over a saved binding, so this is required.
5. Override bindings cannot be changed in combat: a change waits for the end of combat.

The general rules are in [Principles → 11](../architecture/principles.md#11-the-players-saved-key-bindings-are-the-players).

## Consequences
- No first-load error, and nothing the addon does can empty or change the player's key bindings.
- The game's Keybindings page shows the freeze binding with no key, though Ctrl+F works. The welcome window names the key in use.
- A player who wants Ctrl+F for nothing at all binds it to another action or sets another key for the freeze; there is no setting to turn the lent key off.
