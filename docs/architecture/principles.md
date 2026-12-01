# Principles

These are the rules the addon and the pipeline never break. Tests and CI gates enforce most of them; the rest are
checked in review. A change that needs to bend one of them is a decision, recorded in an [ADR](../adr/).

## 1. Blizzard API only

The addon depends on no other addon and embeds no library (no Ace3, LibStub, LibDataBroker and so on). When it
needs a helper, it has its own. The pipeline uses the Python standard library; a new dependency needs an ADR.
See [ADR-004](../adr/004-zero-runtime-dependencies.md). One addon's windows get the Japanese when the player
already has that addon: Dialogue UI's ([ADR-073](../adr/073-dialogue-ui-windows-get-our-japanese.md)). Nothing of it
is shipped or required, and without it that code does nothing. And when another addon has loaded the shared font
registry (LibSharedMedia-3.0), the addon offers its Japanese font to it, so a player can pick that font in an addon
that restyles the game's windows ([ADR-080](../adr/080-our-font-in-the-shared-font-registry.md)). Nothing of the
registry is shipped or required either, and nothing is read back from it. With Japanese names chosen, names on
another addon's nameplates and on Ellesmere UI's unit frames show their Japanese after that addon writes them, and
Ellesmere UI's Show Friendly NPC Nameplates is turned on once
([ADR-115](../adr/115-names-on-other-addons-frames.md)). Nothing of those addons is shipped or required either.

## 2. Names stay in English

Names stay in English until the player chooses Japanese names. Japanese is for prose; a name is what a player
searches a guide for, links in chat and says to a party member, so by default the English names of people,
places, creatures, items, spells, zones, factions and skills are never replaced, hidden or transliterated, and
neither is a quest's title ([ADR-083](../adr/083-quest-titles-are-names.md)).

One setting, **names in Japanese**, changes that, and only the player turns it on: in the welcome window's names
question or on the settings pages. With it on, every name the addon can write shows in katakana, spelled from the
English word by word (never translated), on every surface the addon translates: inside quest, NPC, book, item and
spell text, inside interface lines, on window labels, tooltips, nameplates and unit frames, and in quest titles.
The names come from the same list the voice reads, so what the screen shows is what the voice says
([ADR-106](../adr/106-names-shown-in-japanese-on-screen.md), [ADR-082](../adr/082-names-spelled-from-the-english-and-the-voice-reads-its-own-text.md)).
With it off, no name on screen changes.

Whatever the setting says:

- a name with no Japanese stays the client's live English;
- a player's, guild's or pet's name never changes, and neither does a name the player typed;
- abbreviations and the game's and company's own names (`AFK`, `PvP`, `XP`, `World of Warcraft`, `Blizzard`) are
  kept as written (`pipeline/names_kept_as_written.txt`);
- holding the reveal key shows the client's English, as for prose;
- a name the client draws itself, or writes where a change would taint a protected path, stays English
  ([Client limits](client-limits.md)).

Showing names over heads in Japanese takes the client's nameplates. When the player chooses Japanese names, the
addon turns on the client's own settings that show nameplates for NPCs and creatures (friendly NPCs, enemies and
neutral creatures, out of combat too), keeps the values it found, and puts those values back when the player chooses
English names. A player's nameplate is not turned on. These writes to client settings were approved by the
maintainer on 2026-11-22. A value the player sets by hand afterwards is left as they set it.

Race and class words are written in katakana inside translated prose whatever the setting says
(`Druid` → ドルイド, `Night Elf` → ナイトエルフ), as the [translation style guide](../content/translation-style-guide.md) describes, because
they are ordinary words in the sentence. On interface labels and a player's tooltip they follow the setting.

## 3. Japanese by default, English one key away

A translated line shows in Japanese. Holding the reveal key (Alt by default, any key can be set) shows the game's
English instead. One switch turns the whole addon off. There is no "show both" mode for game text; the one window
that shows both languages is the welcome window below, which holds only the addon's own words.

The contract has a **direction**, one setting ([ADR-081](../adr/081-english-first-and-english-word-cards.md)).
**Japanese first** is the default and is the paragraph above. **English first** is its exact mirror, for a Japanese
player studying English: the client's English stays untouched on every surface the addon translates, and holding
the reveal key shows the Japanese. It is still one language at a time and the same key. One predicate decides which
language shows (the direction crossed with the held key), and every surface asks it; no code but the key's own
modules reads the key.

The only other things the addon adds to the screen, each of which a player can turn off or which shows only once:

- the **stale marker**, on a line whose English changed since it was translated;
- the **missing-translation marker**, on a line with no Japanese yet (not on compact rows such as the quest
  tracker);
- the **no-voice marker**, only with a voice pack installed, on a line that shows its Japanese and has no voice
  yet (its speaker is not known, or its audio is not made);
- the **word card**: pointing at a Japanese word in quest or NPC prose, a plain-text window label, a plain-text
  book page or a frozen tooltip shows its reading and, where there is one, its dictionary form and a short English meaning. Nothing is
  drawn until the pointer is on a word, and never while English is showing. In English first its mirror is the
  **English word card**: pointing at an English word in the same places shows how it is said and the Japanese word
  the translation uses for it in that line, with its reading;
- the **frozen tooltip**: a key press draws a copy of the tooltip showing, in place, that stays until the key again
  or Esc, so the mouse can rest on its Japanese and take word cards. The game's own tooltip is never held open or
  changed ([ADR-108](../adr/108-the-frozen-tooltip-and-word-cards-on-tooltip-text.md));
- the **minimap button** that opens the fix-report window;
- the **welcome window**, shown once to every player (a first install at its first login, a player who already had
  the addon the first time a version with the question loads): it asks what the player is here for (study Japanese,
  study English or just play) and how names should show (English or Japanese), writes those ordinary settings on
  Confirm and nothing before, and then names the
  reveal key, the word cards, the minimap button and, while the voice is not installed, where to get it. It is the
  one window in both languages, each Japanese line with its English, since the player has not learned the reveal
  key yet. It never shows by itself twice; the settings pages and `/wfj intro` open it again.

A line without a translation shows the untouched English the client wrote.

## 4. The addon never ships stored English

English on screen is always what the client is showing at that moment. The addon ships Japanese and hashes of the
English it was translated from, never the English text itself. The exceptions are the word card's short meaning
of a single word, which may use the game's own word where it matches, but never a whole line of the game's text,
and a link's label inside a Japanese interface line ("[Loot]", "[Click To Upgrade]"), kept byte for byte as part of
the link the client draws and the player clicks ([ADR-067](../adr/067-ui-lines-with-links-colour-wrapped-names-and-plural-groups.md)).
The English word card adds one more, with the same limit
([ADR-081](../adr/081-english-first-and-english-word-cards.md)): per line, the single English words that found a
Japanese word, lower-cased and sorted by word, each with the place of its Japanese word; a list of everyday words;
and how each such word is said. Never a sentence, never the words in their order, so the game's text cannot be read
back from the addon's files. An English word a player saves in English first is kept with the English sentence the
client showed them, in their own saved word list on their machine, which is never shipped. The names tables ship a
name's Japanese and reading under the hash of its English, never the English; the name card's English is the
English the client wrote on screen, held in memory while the card can show.
`lint-no-english-in-addon` and a data test check this. See [ADR-002](../adr/002-live-english-only.md).

## 5. Every translation is keyed by the game

A translation is addressed by a game ID (quest, item, spell, creature, objective) or, for text the server sends
without an ID of its own (NPC gossip, book pages as the client shows them), by a hash of the English text. Never
by array position, insertion order or a parallel index. Duplicate keys are reported and resolved by a stated rule,
never silently. See [ADR-001](../adr/001-id-keyed-data-with-per-field-provenance.md) and
[ADR-005](../adr/005-gossip-key-fingerprint.md).

## 6. Provenance on every line, people over machines

Every entry in `data/` records where it came from: its class (`human`, `correction`, `machine`), who or what
produced it, and which English it was made from. Machine output fills gaps and replaces machine output. It
replaces a human translation only through an explicit, recorded ruling on that line; `wfj validate --base` fails a
change that would do otherwise. See [ADR-011](../adr/011-provenance-layers-and-completeness.md) and
[ADR-012](../adr/012-human-decisions-survive-regeneration.md).

## 7. Generated files are never edited by hand

The Lua data under `addon/WoWForeverJapanese/Data/` is built from `data/` by `make generate`. Edit `data/` and
regenerate; `wfj validate` regenerates and fails on any difference. See
[ADR-008](../adr/008-generated-data-layout.md).

## 8. Rendering apart from data

`Core/` holds lookup, data and state and never touches a frame (`lint-core-gate`). `UI/` does the drawing and
reaches data only through a lookup call.

## 9. Claims about the client need a source

How a Blizzard API, event or frame behaves on the Forever client is stated only with a source: Blizzard's own UI
code from the client, its API documentation, or an in-game check. Code comments cite the file and line.

## 10. Nothing of the addon's is written where the client reads

The client marks every value an addon writes. When the client's own code reads such a value it runs in the addon's
name from then on, and the game refuses protected actions from code running in an addon's name: casting from the
action bars in combat, selling to a vendor, inviting to a guild. The player sees bars that stop working until a
reload. One field on one frame is enough, and it can sit far from where the damage shows: a field the layout code
read in the Professions window reached the bags, then the vendor, then the action bars.

The rules, each with what holds the addon to it:

| Rule | Why | Held by |
| --- | --- | --- |
| No field on a client frame, and none on a frame of the addon's that sits inside a client frame. The addon's state lives in its own tables, keyed by the frame | The client's layout code reads fields off every child of a layout frame (`blizzard_sharedxml/layoutframe.lua`); a mixin reads its own fields | the window test's `touch` part; `tests/python/test_taint_rules.py` for the layout field names |
| A client function or a frame's method is followed with a post-hook (`hooksecurefunc`, `HookScript`), never replaced or wrapped | A replaced function is a value the addon wrote: every call of it runs in the addon's name | `test_taint_rules.py`; `touch` |
| A client font string that carries its own `SetText` is written with the widget's plain `SetText` | The mixin's `SetText` stores fields on the widget (`AutoScalingFontStringMixin`) | every label is written through `Core/SurfaceState.lua`; `touch` |
| The addon never calls a client function that opens, closes, lays out or scrolls a window (a scroll box's `FullUpdate` among them). The one such call is the phrase book's, which opens the chat box with the clicked phrase typed | The client's own state for that window is then written in the addon's name. For the chat box that is four values, measured in game, and a protected slash command typed afterwards still runs | `test_taint_rules.py` (the list of such calls, and the files allowed to name one, each with its reason); the window test's `send` part lists what the chat box open leaves |
| A frame's script is never called directly | The client's handler then runs in the addon's name | `test_taint_rules.py` |
| The global `_` is never written | The client's own code uses it as a throwaway | `test_taint_rules.py` |
| A value the client keeps secret is checked before it is compared | Comparing one raises | `Compat.secret` before every comparison of client text; the error log |
| A window the client opens itself is read after it opened: the window, the bags and the bars carry none of the addon's taint | A field can look harmless until the client's own open reads it | the window test's `craft` part |
| A workaround names the client code it works around, in a comment beside it | The next reader has to be able to check that the client still does that | review |

Nothing is excused. `TOUCH_ALLOWED` in `pipeline/wfj/dev/client_surface.py` is empty. A scroll box's and a scroll
bar's state were once listed there on the reasoning that only the client's scroll code reads them. An isolated test
in game showed the reasoning wrong: after writing a longer Japanese description the addon called the scroll box's
own `FullUpdate`, the box's and the bar's state took the addon's name, and the client's next values on that pane
(the reputation pane's filter menu, a button's faction) came out in the addon's name too, from the player's own
click. The scroll code runs inside whatever the client is doing when the box updates. So the rule above has no
exception for "a value nothing important reads": an entry in that list needs an isolated test that shows the value
is never read on the way to anything else. The price is that the box keeps the scroll range it measured for the
English, so `Labels.scrolling` draws a taller Japanese text smaller until it fits that range.

The addon carries no watcher for values written in its name and does not listen for the game's refused-action
events. None of the other addons studied for these rules does: they keep clean by never making the write, and
catching errors is BugGrabber's job. The reading is done by the window test, in the test addon only the maintainer
runs ([ADR-114](../adr/114-no-taint-watcher-in-the-addon.md)).

When a client window hides, the addon puts the client's text back from a `HookScript("OnHide", ...)` hook. That
hook runs after the client's own handler and apart from it, and it writes only through the widget's plain `SetText`,
so closing a window with Esc leaves nothing of the addon's on the window.

Rules other addons follow that do not apply here, checked against the code: the addon forwards no click to a client
handler, hides no client panel in combat, uses no bottom-managed frame template, adds no handler to the game menu's
Esc, reads no Edit Mode field, makes no item button, and embeds no library.

## 11. The player's saved key bindings are the player's

The game keeps one list of key bindings per account or per character and saves it to disk and to its servers. A
save writes the whole list as it stands at that moment. On a first load the addon's code runs before the client has
loaded that list: a save then is refused with a Lua error, or goes through and writes an empty list over the
player's own, and no key works (both seen in game, [ADR-113](../adr/113-the-freeze-key-is-lent-never-saved.md)).

| Rule | Why | Held by |
| --- | --- | --- |
| A key the addon gives itself is an override binding on its own frame, for the session. Only a key the player sets with a click is a saved binding | An override is never saved, so nothing of the player's can be lost, and disabling the addon gives the key back. The other addons that give themselves a key do the same | `UI/RevealBinding.lua`, `UI/TooltipFreeze.lua`; `tooltip_freeze_spec` checks that no `SetBinding` or `SaveBindings` is called |
| Nothing about bindings is read or written before the client has said its saved bindings are in (`BINDINGS_LOADED`) and the player is in the world | Before that every key reads as free and the binding set is not one the client can save to | `TooltipFreeze.applyKey`; the first-load step of the frozen tooltip checklist |
| A key is lent only while nothing of the player's is on it and the action has no key of the player's | The player's own binding always wins | `GetBindingAction` and `GetBindingKey`, which answer the saved bindings |
| Every bindings event looks again, and gives the key back the moment the player binds it or sets their own | An override wins over a saved binding: kept on, it would silently break the key the player just chose | `Main.lua` on `UPDATE_BINDINGS` |
| Nothing is written when the key wanted is the key already lent | The addon's own override write raises the same bindings event, so a blind rewrite would feed itself | `applyKey`; a test calls it three times and sees no write |
| No binding change in combat: it waits for `PLAYER_REGEN_ENABLED` | The client refuses binding changes in combat. The key already in place keeps working | `InCombatLockdown` before every write |
| A key the player sets is saved only into the set the client names (1, account, or 2, character), and only from a click | The client refuses any other set, and a save outside a click can land at a moment the list is not loaded | `KeyCapture.setToggle` |

