"""Measuring a frame, and comparing a value the client may keep secret.

A region anchored, directly or through others, to a region that holds secret text answers the measuring calls
below with secret values ("SecretWhenAnchoringSecret" in the client's API docs, blizzard_apidocumentationgenerated),
and comparing or doing arithmetic on a secret raises. A chat line holding secret text makes every line stacked on it
measure secret, and a tooltip holding a secret line measures secret as a whole. So every measuring call goes through
Compat.measure, which answers nil for a secret. Only the addon's own windows, which hold no client text and are
anchored to nothing that can, measure directly; each is listed with its reason in pipeline/measure_own_frames.txt.

The second test holds the order of a check on one line: the secret check comes before any comparison or string
method, since comparing a secret raises before the check that follows it is ever reached.
"""

import re

MEASURING = (
    "CalculateScreenAreaFromCharacterSpan", "FindCharacterIndexAtCoordinate", "GetBottom", "GetCenter", "GetHeight",
    "GetLeft", "GetNumLines", "GetPoint", "GetPointByName", "GetRect", "GetRight", "GetScaledRect", "GetSize",
    "GetStringHeight", "GetStringWidth", "GetTop", "GetUnboundedStringWidth", "GetUnboundedStringWidthForText",
    "GetWidth", "GetWrappedWidth", "Intersects", "IsMouseOver", "IsTruncated",
)
# any use of the method (a call, a pcall(fs.GetWidth, fs), a method taken into a local to call later), checked
# after a test that the method exists (type(fs.GetWidth) == "function") is taken out: that measures nothing
_NAMES = "(?:" + "|".join(MEASURING) + ")"
MEASURE = re.compile(r"[:.]" + _NAMES + r"\b")
TYPE_OF = re.compile(r"\btype\([^()]*\)")
HELPER = "Core/Compat.lua"

# a secret check: Compat.secret(, secret(, issecretvalue(, anySecretOf(, ...
CHECK = re.compile(r"(?<![\w.])(?:[A-Za-z_]\w*\.)*(?:secret|issecretvalue|anySecretOf|anySecret)\s*\(")
TYPE_TEST = re.compile(r'type\([^()]*\)\s*[=~]=\s*"[a-z]+"')
QUOTED = re.compile(r'"[^"]*"|\'[^\']*\'')
COMPARE = re.compile(r"==|~=|<=|>=|<|>|:(?:find|match|gmatch|gsub|sub|len|lower|upper|byte)\s*\(")


def _code(line):
    """The line without its trailing Lua comment (no string in the addon holds '--' before a call)."""
    return line.split("--", 1)[0]


def _lua(root):
    addon = root / "addon" / "WoWForeverJapanese"
    for path in sorted(addon.rglob("*.lua")):
        rel = path.relative_to(addon).as_posix()
        if rel.startswith("Data/"):
            continue
        yield rel, path.read_text(encoding="utf-8").splitlines()


def _own_frames(root):
    out = {}
    for raw in (root / "pipeline" / "measure_own_frames.txt").read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        name, _, reason = line.partition("\t")
        out[name.strip()] = reason.strip()
    return out


def test_every_measuring_call_goes_through_compat_measure(root):
    own = _own_frames(root)
    hits, measured = [], set()
    for rel, lines in _lua(root):
        if rel == HELPER:
            continue
        for n, line in enumerate(lines, 1):
            if MEASURE.search(TYPE_OF.sub("", _code(line))):
                measured.add(rel)
                if rel not in own:
                    hits.append(f"{rel}:{n}: {line.strip()}")
    assert hits == []
    assert [name for name, reason in own.items() if not reason] == []
    # a listed file that is gone or measures nothing any more is a stale line
    assert sorted(set(own) - measured) == []


def test_a_secret_check_comes_before_any_comparison_on_its_line(root):
    hits = []
    for rel, lines in _lua(root):
        for n, line in enumerate(lines, 1):
            code = _code(line)
            m = CHECK.search(code)
            if not m:
                continue
            before = QUOTED.sub('""', TYPE_TEST.sub("", code[: m.start()]))
            if COMPARE.search(before):
                hits.append(f"{rel}:{n}: {line.strip()}")
    assert hits == []


def test_the_rules_catch_what_they_are_for():
    assert MEASURE.search("local w = line:GetWidth()")
    assert MEASURE.search("local ok, areas = pcall(fs.CalculateScreenAreaFromCharacterSpan, fs, a, b)")
    assert not MEASURE.search('local w = Compat.measure(line, "GetWidth")')
    assert MEASURE.search("local measure = text.GetStringHeight or text.GetHeight")
    assert not MEASURE.search(TYPE_OF.sub("", 'if type(fs.GetWidth) ~= "function" then return end'))
    line = 'if type(text) == "string" and text ~= "" and not WFJ.ChatLines.secret(text) then'
    m = CHECK.search(line)
    assert m and COMPARE.search(QUOTED.sub('""', TYPE_TEST.sub("", line[: m.start()])))
    good = 'if type(text) == "string" and not secret(text) and text ~= "" then'
    m = CHECK.search(good)
    assert m and not COMPARE.search(QUOTED.sub('""', TYPE_TEST.sub("", good[: m.start()])))
