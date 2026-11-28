# ADR-115: Japanese names on the nameplates and unit frames other addons draw

- **Status:** Accepted
- **Date:** 2026-11-28
- **Deciders:** the maintainer
- **Related:** [ADR-106](106-names-shown-in-japanese-on-screen.md) (names shown in Japanese, nameplates turned on) · [ADR-004](004-zero-runtime-dependencies.md) (zero runtime dependencies, narrowed here) · [ADR-073](073-dialogue-ui-windows-get-our-japanese.md) (Dialogue UI's windows) · [ADR-080](080-our-font-in-the-shared-font-registry.md) (our font in the shared font registry) · [ADR-009](009-surfaces-post-hook-the-writer.md) (post-hook the writer) · [Addon modules](../architecture/addon-modules.md) · [App capabilities → Ellesmere UI](../app-capabilities.md#ellesmere-ui)

## Context

With Japanese names chosen ([ADR-106](106-names-shown-in-japanese-on-screen.md)), `UI/UnitFrames` writes a
creature's katakana name into the client's own nameplates (after `CompactUnitFrame_UpdateName`) and unit frames
(after `UnitFrame_Update`). A nameplate addon such as Ellesmere UI hides the client's nameplate and draws its own
plate under it, with its own text. A unit frame addon draws its own target, focus and boss frames. The names the
addon writes on the client's frames are then never seen: the player sees the other addon's English.

Ellesmere UI also shows no nameplate on a friendly NPC unless its "Show Friendly NPC Nameplates" option is on. It is
off by default, and Ellesmere sets the client's friendly NPC nameplate settings from it at every login and zone change
(`EllesmereUINameplatesFriendly.lua`, `EUI_Nameplates_CastState.lua`), over what `UI/NamePlateSetting` turned on for
Japanese names. With no plate, the client draws the NPC's English name over its head, where no addon can write.

Reaching into another addon's frames and writing one of its saved options needs a written exception to the
no-dependencies principle ([ADR-004](004-zero-runtime-dependencies.md)), as Dialogue UI's windows
([ADR-073](073-dialogue-ui-windows-get-our-japanese.md)) and the font registry
([ADR-080](080-our-font-in-the-shared-font-registry.md)) did. The maintainer approved it on 2026-11-28, after a trial
in game on Forever showed NPC names and titles in katakana over their heads and on Ellesmere UI's target frame.

## Decision

1. **Nameplates are followed generically.** `UI/OtherAddonNames` looks at a nameplate after `NAME_PLATE_UNIT_ADDED`
   and `UNIT_NAME_UPDATE` (a name the server sends late), and at the target's and the pointed-at unit's plate after
   `PLAYER_TARGET_CHANGED` and `UPDATE_MOUSEOVER_UNIT` (an addon may draw a friendly NPC's name only then). The looks
   are queued for the next frame, each once, at most four per frame, so a crowd of plates is spread over frames. Every
   shown FontString under the client's nameplate frame, outside the client's own `UnitFrame` (which `UI/UnitFrames`
   writes), down to six frames deep, that holds the unit's English name as a whole word, or that is a title from the
   name list in angle brackets, is followed. Only shown texts: the client releases a plate's `UnitFrame` hidden, still
   a child of the plate, with the last name in it. With names off nothing is followed; choosing Japanese names looks
   at every plate again. No addon is named: any addon that draws its plate under the client's nameplate should be
   covered the same way (seen in game with Ellesmere UI).
2. **Unit frames are a list per addon.** `OtherAddonNames.FRAMES` names Ellesmere UI's nine unit frames (target,
   focus, target-of-target, focus-target, boss 1 to 5). The unit is read from the frame's secure `unit` attribute,
   which every unit button built on the client's secure template carries. They are looked at after
   `PLAYER_TARGET_CHANGED`, `PLAYER_FOCUS_CHANGED`, `INSTANCE_ENCOUNTER_ENGAGE_UNIT` and `UNIT_TARGET` for the target
   and the focus (their target-of-target frames show someone else then).
3. **Following a text is a post-hook on that widget.** `SetText` and `SetFormattedText` are hooked with
   `hooksecurefunc` on that one FontString, so the other addon's code runs first and untouched
   ([ADR-009](009-surfaces-post-hook-the-writer.md)). After each of its writes, the name inside the text shows its
   Japanese through `UI/NameLabels` (`NameLabels.around` for a text that holds the name, `NameLabels.bracketed` for a
   title). A text is written only as what it was followed as, so another lone name on the plate (its target-of-target
   line, which may be a player's) is never taken for a title. What the other addon wrote around it (a level, colour codes, brackets) kept byte for byte. The unit is
   found again at each write, from the nearest frame above the text that names one, so a pooled plate follows the
   unit it now shows. The addon's own write, and the English `UI/Render` puts back for the reveal key, do not fire it
   again.
4. **What is never written.** A player's name, a pet's, a name the client keeps secret, a frame the client keeps from
   addons (forbidden), and a unit whose name has no Japanese. The reveal key, the direction, the names choice and
   translation off give the other addon's English back exactly as it wrote it, as for every other name.
5. **Ellesmere UI's friendly NPC option is turned on once.** `UI/EllesmereFriendlyPlates` turns Ellesmere's
   `showFriendlyNPCs` on when the player chooses Japanese names, the way Ellesmere's own options page does it: the
   profile value, the client's `nameplateShowFriendlyNPCs` and `nameplateShowFriendlyNpcs`, then the module's
   `UpdateFriendlyNameplateSystem`. Once per Ellesmere profile (a character may use any of its named
   profiles): the player's earlier value is kept in `WFJ_DB.euiFriendly[<profile name>].was`, and that record says the
   profile was asked. A player who turns the option off again keeps it off: there is
   no second write while Japanese names stay on. Choosing English names puts the active profile's kept value back and
   removes its record; another profile's is put back the next time that profile is active.
   The client refuses settings in a fight, so a write asked for in one waits for `PLAYER_REGEN_ENABLED`. It looks
   again a frame after each `PLAYER_ENTERING_WORLD`, after Ellesmere's own pass.
6. **Nothing of the other addon is shipped, embedded or copied.** No dependency field names it. Ellesmere's members
   (`EllesmereUI._ModuleNS.EllesmereUINameplates.db.profile`, `UpdateFriendlyNameplateSystem`) are read behind type
   checks and called through `pcall`. Without the other addon, or with one whose members changed, nothing is written.

## Rationale

- Following text under the client's nameplate needs no knowledge of the other addon: the unit token is on the
  client's nameplate, and the name is a string the text either holds or does not. One generic follower covers every
  nameplate addon that draws there, including ones nobody has reported.
- Unit frames have no common parent the way nameplates do, so they are listed by name. A plain table with one addon's
  frames is enough until a second addon is reported.
- Going through `UI/NameLabels` keeps the reveal key, the records, the font and the secret checks the same as on every
  other name, with no copy of that logic.
- The friendly NPC option is the only way a friendly NPC gets a widget whose name can be Japanese under Ellesmere UI.
  Japanese names already turn on the client's own nameplate settings for the same reason
  ([ADR-106](106-names-shown-in-japanese-on-screen.md)), so this does the same thing through the option Ellesmere
  reads.

## Consequences

- With Japanese names chosen, creature names and titles on Ellesmere UI's nameplates and on its target, focus and boss
  frames show in katakana, with Ellesmere's level and colours kept. Other nameplate addons that draw under the
  client's nameplate should get the same; only Ellesmere UI has been seen in game.
- Friendly NPCs get Ellesmere's plate, so their names over their heads are Japanese too. The option stays on after the
  player goes back to English names only if it was on before.
- A name another addon shortens itself (Ellesmere's Name Format: initials, the first word, a character count) stays
  English: the whole name is not in the text, so there is nothing to look up.
- Another nameplate addon's own friendly NPC switch is not touched. If names over friendly NPCs stay English with such
  an addon, the player turns that addon's friendly NPC nameplates on. The README and the CurseForge page say so.
- A unit frame addon other than Ellesmere UI shows English names until its frames are added to the list.
- If Ellesmere renames its internals, the option switch does nothing. The window test's names part fails on friendly
  NPC plates being off with Ellesmere loaded and Japanese names on, so it is seen before a release.
- A rollback release cannot put back an Ellesmere option this addon turned on. Its changelog says where the switch is
  (Ellesmere UI's nameplate options, Show Friendly NPC Nameplates).
- The no-dependencies principle has a third written exception: reading another addon's text after its own writes, and
  one of Ellesmere's saved options, written once.
- Each look walks one plate or one unit frame, a few dozen frames, a frame after the event. Nothing runs every frame.

## Alternatives considered
- **An adapter per nameplate addon.** Not needed: following text under the client's nameplate works for any addon
  that draws there, and an adapter per addon would need code for each one and break with each of their releases.
- **Set the client's friendly NPC nameplate setting and keep it set.** Rejected: Ellesmere sets it again from its
  profile at every login and zone change, so the two addons would keep writing over each other.
- **Only a FAQ line telling players to turn Ellesmere's option on.** Rejected: most players never read it, and Japanese
  names already change the client's own nameplate settings the same way, with the player's value kept and put back.
