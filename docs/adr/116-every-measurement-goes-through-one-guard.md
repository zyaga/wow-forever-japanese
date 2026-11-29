# ADR-116: Every measurement goes through one guard

- **Status:** Accepted
- **Date:** 2026-11-29

## Context
The client marks some values secret: an addon may hold one and pass it on, but comparing it or doing arithmetic with it raises. The addon's rule covered text that is itself secret ([Client limits](../architecture/client-limits.md)). It did not cover a frame whose own text is readable but whose size or place is secret.

The client's API docs (`blizzard_apidocumentationgenerated`, 1.60.1.71037 extract) flag 23 measuring calls `SecretWhenAnchoringSecret`, among them `GetWidth`, `GetHeight`, `GetLeft`, `GetTop`, `GetStringWidth`, `GetStringHeight`, `IsMouseOver` and `CalculateScreenAreaFromCharacterSpan`. A region anchored, directly or through others, to a region that holds secret text answers them with secret values. A chat line holding secret text makes the lines stacked on it measure secret. A tooltip holding a secret line (the minimap's hover tooltip at any time, a spell tooltip in combat) is sized from it and measures secret as a whole. A word card last shown on a chat line keeps that anchor while hidden, so the next card measured before it moves measures secret too.

GitHub issue #244 showed it: with the chat marks on in Alterac Valley, the chat marks threw about 2,250 times (a line's text compared before its secret check, and a secret line width compared), and an ordinary word card hover threw on a secret string width. A sweep over every call the docs flag found the same mechanism in the save click, the reading box, the word areas and the frozen tooltip.

Until then the guards were added file by file, after each report. Each fix covered the call in the report and left the same call elsewhere open.

## Decision
1. Every measurement of a frame goes through `Compat.measure(region, method, ...)` in `Core/Compat.lua`. It returns the method's results, or nil when the region has no such method or any result is secret. A table it returns (a span's screen areas) is not looked into; its caller checks the numbers.
2. A secret measurement skips that one thing and raises nothing: no chat marks on that line, no word card or reading box, no save or status click, no word area, no frozen copy of that tooltip, no copy of a tooltip line whose place is secret, no font fit. It shows again once the client answers readable numbers.
3. The word card and the reading box measure while standing on UIParent and are placed on the word afterwards.
4. Only the addon's own windows measure directly: frames that hold no client text and are anchored to nothing that can. Each is listed with its reason in `pipeline/measure_own_frames.txt`.
5. `tests/python/test_measure.py` fails on a bare measuring call in shipped Lua outside `Core/Compat.lua` and the listed files, on a listed file that measures nothing, and on a line where a comparison or a string method comes before the secret check.

## Alternatives considered
- **Guards file by file after each report.** What the addon did before. It fixed the reported line and nothing else, and a new file could measure bare with nothing to stop it.
- **A new `UI/Measure.lua` module.** Rejected: `Core/Compat.lua` already holds the secret check (`Compat.secret`), every spec loads it, and it stays pure because the measured region is passed in. A second module would add a load-order entry and a dependency for one function.

## Consequences
- Readable values behave as before at every converted call site. About 30 UI files changed how they measure, none what they do with the answer.
- A new measuring call outside the listed windows fails the PR until it goes through the guard or its file is listed with a reason.
- The test cannot see a measuring call through a method name held in a variable (`obj[method](obj)`), or a comparison on an earlier line than its check. The ones that existed were converted by hand; new ones are a review item.
- The window test's secret chat line try runs with every chat tool on and a readable line stacked under the secret one, and a new try freezes a tooltip that holds a secret line ([Testing → Window test](../testing/strategy.md)).
