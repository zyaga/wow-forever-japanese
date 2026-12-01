-- UI/Speech.lua: what NPCs say, yell, whisper and emote (surface "speech", area "gossip", the NPC talk setting,
-- ADR-035 §10): in the chat window, in speech bubbles and, for boss emotes, in the middle of the screen. The
-- text is the server's (VMaNGOS broadcast_text, imported as gossip lines keyed by the hash of their English), found
-- by the same key the NPC talk window uses (Main's gossip key).
-- Writers [verified: Forever 1.60.1.69913]:
--   chat: ChatFrameMixin:MessageEventHandler formats CHAT_MSG_MONSTER_* / RAID_BOSS_* with a MessageFormatter
--     closure: format(CHAT_<TYPE>_GET .. message, pflag .. speaker, speaker), the message's `%s` left for the speaker's
--     name (blizzard_chatframebase/mainline/chatframeoverrides.lua:554–644), then self:AddMessage(line, r, g, b,
--     typeId, accessID, typeID, event, eventArgs, MessageFormatter) (:676–683). The post-hook on each chat frame's
--     AddMessage reads the server's English from eventArgs[1], and the line is rewritten in the history with
--     TransformMessages to MessageFormatter(<the Japanese>), Blizzard's own pattern for a changed line
--     (chatframeutil.lua:868–892). Alt / the switch: UI/ChatSystem's visible-line swap (the pair is remembered there).
--   bubbles: C_ChatBubbles.GetAllChatBubbles(false) (chatbubblesdocumentation.lua:11–24): a bubble's `.String`
--     (blizzard_chatbubble/chatbubbletemplates.xml:3–24) is looked for over the next frames after a say / yell and
--     rewritten with the bundled face. [unverified: bubble timing and wrap width; forbidden (instance) bubbles are
--     never touched]
--   boss emotes: RaidWarningFrame's OnEvent adds format(message, playerName, playerName) as the newest line
--     (blizzard_raidwarning/raidwarning.lua:83–119, 205–227); a HookScript OnEvent finds that FontString by its
--     messageOrder and sets the Japanese. Its layout is never re-run from here (it re-anchors Edit Mode frames).
--     A secret speaker name leaves the line English: it would be formatted into the text compared there.
-- Names, while Japanese names are on: a bubble's and a boss emote's Japanese takes the names step (Names.inText), as
-- UI/ChatSystem gives the chat window's lines. The player's own name, the line's target and the party members a line
-- was filled with are players and stay as written, even when an NPC shares one: each is hidden behind a token the
-- names step skips and put back after. The boss's name filled into a boss emote is an NPC's and takes its Japanese.
-- A line said to another player (an escort NPC thanking the party member who owns the quest) has that player's
-- first name where the stored English has `$n` (Forever names carry a surname the server leaves out): when the line
-- ships nothing under this character's name, the target's name, or with no target each party member's name that
-- stands in the line, is put back instead, and the Japanese is filled with that name. Such a line is never given to
-- the Collector.
-- Speech.translateLine serves UI/ChatSystem's system lines that are an NPC line's text (battleground announcements).
-- Secret text (chat messaging lockdown: dungeons, raids, encounters; chatinfodocumentation.lua) is never touched: the
-- line stays English. A stale row, a missing one, or a `%s` count that differs leaves the English.
local _, WFJ = ...
local Speech = {}
WFJ.Speech = Speech

local SURFACE = "speech"
local AREA = "gossip" -- the NPC talk setting
Speech.SURFACE = SURFACE
local Compat = WFJ.Compat

Speech.NEVER_TOUCH = {}

local CANDIDATES = { frames = { "CHAT_FRAMES" }, typeInfo = { "ChatTypeInfo" }, bubbles = { "C_ChatBubbles" },
  raidWarning = { "RaidWarningFrame" }, openTemporary = { "FCF_OpenTemporaryWindow" },
  timer = { "C_Timer" } }

Speech.TYPES = { "MONSTER_SAY", "MONSTER_YELL", "MONSTER_WHISPER", "MONSTER_EMOTE", "MONSTER_PARTY",
  "RAID_BOSS_EMOTE", "RAID_BOSS_WHISPER" }
local BUBBLE_TYPES = { MONSTER_SAY = true, MONSTER_YELL = true, MONSTER_PARTY = true }
Speech.BUBBLE_SCANS, Speech.BUBBLE_INTERVAL = 8, 0.1 -- a bubble is looked for 8 times, 0.1 s apart

local deps = {}
local hooked = setmetatable({}, { __mode = "k" })
local ready = false

local function get(key) return Compat.get(SURFACE, key) end

local function secret(value) return Compat.secret(value) end
-- equal, where neither side is secret: a history entry from chat messaging lockdown is never compared
local function same(a, b) return not secret(a) and not secret(b) and a == b end

local ids -- { [chat type id] = type name }
local function typeIds()
  if ids then return ids end
  local info = get("typeInfo")
  if type(info) ~= "table" then return nil end
  ids = {}
  for _, name in ipairs(Speech.TYPES) do
    local t = info[name]
    if type(t) == "table" and t.id ~= nil then ids[t.id] = name end
  end
  return ids
end

local function count(s, pattern)
  local _, n = s:gsub(pattern, "")
  return n
end

-- The shipped Japanese under `key`, its tokens not filled yet. → ja | nil
local function shippedJa(key)
  if key == nil then return nil end
  local entry = WFJ.Lookup.keyed("gossip", key)
  if type(entry) ~= "table" or entry.status ~= "." or type(entry.ja) ~= "string" or entry.ja == "" then return nil end
  return entry.ja
end

-- The Japanese for the server's English (with its `%s`, before the speaker is filled in). key: its gossip key when
-- the caller already has it. → ja | nil
function Speech.translate(en, key)
  -- the secret test first: a line another window repeats (Dialogue UI's chat panel) may be a secret
  if type(en) ~= "string" or secret(en) or en == "" or not deps.key then return nil end
  local raw = shippedJa(key or deps.key(en))
  if not raw then return nil end
  local ja = deps.expand and deps.expand(raw) or raw
  if type(ja) ~= "string" or ja == "" or count(ja, "%%s") ~= count(en, "%%s") then return nil end
  return ja
end

-- The Japanese for English that names another player (other = { name, sex }), filled with that name. A token
-- their name cannot fill ({class}, {race}), or a male / female pair while their sex is unknown, leaves the English:
-- this character's own class, race or sex would be wrong for them. The key is the shipped row's (a hash of the
-- English with `$n`, so it holds no name), also for a refused line. → ja | nil, key | nil
function Speech.translateAs(en, other)
  if type(deps.keyAs) ~= "function" or type(deps.expandAs) ~= "function" then return nil end
  local key = deps.keyAs(en, other.name)
  local raw = shippedJa(key)
  if not raw then return nil end
  if raw:find("<[A-Za-z]+/[A-Za-z]+>") and not other.sex then return nil, key end
  local ja = deps.expandAs(raw, other)
  if type(ja) ~= "string" or ja == "" or ja:find("{[A-Za-z]+}") or count(ja, "%%s") ~= count(en, "%%s") then
    return nil, key
  end
  return ja, key
end

-- Whether `word` stands in `text` as a word of its own: no letter, digit or byte of a multi-byte letter beside it.
local function wholeWord(text, word)
  local from = 1
  while true do
    local s, e = text:find(word, from, true)
    if not s then return false end
    if not text:sub(s - 1, s - 1):find("[%w\128-\255]") and not text:sub(e + 1, e + 1):find("[%w\128-\255]") then
      return true
    end
    from = s + 1
  end
end

-- Whether a player's name stands in `text`, as written or in capitals (a yell).
local function named(text, name)
  return wholeWord(text, name) or wholeWord(text, name:upper())
end

-- A first name from a full one ("Sky Zero", "Sky-Zero"): the server writes only this into `$n`.
local function firstName(name) return name:match("^[^%s%-]+") end

-- The party's first names and sexes (UnitSex: 2 male, 3 female, else unknown), this character left out, and whether
-- a party member's name cannot be read (a secret, or the client's "Unknown" while it loads). → list, unreadable
local function partyMembers(me)
  local out, unreadable = {}, false
  local unitName, unitSex = Compat.resolve("UnitName"), Compat.resolve("UnitSex")
  if type(unitName) ~= "function" then return out, false end
  local unknown = Compat.resolve("UNKNOWNOBJECT")
  for i = 1, 4 do
    local unit = "party" .. i
    local name = unitName(unit)
    if secret(name) or (name ~= nil and name == unknown) then
      unreadable = true
      name = nil
    end
    name = type(name) == "string" and firstName(name) or nil
    if name and name ~= me then
      local sex = type(unitSex) == "function" and unitSex(unit) or nil
      out[#out + 1] = { name = name, sex = not secret(sex) and (sex == 2 or sex == 3) and sex or nil }
    end
  end
  return out, unreadable
end

-- The other players a line may name, in the order they are tried ({ name, sex, via }): for a line to another player,
-- the target's first name, then the whole target (via "target"); then each party member whose first name stands in
-- the line (via "party"), which also finds a target whose surname is joined in a way the split does not know. Only
-- names that stand in the line as words are tried. namesParty: a party member's name stands in the line, or one
-- cannot be read, so the line may hold it. → list, namesParty
local function otherNames(en, target, me)
  local party, unreadable = partyMembers(me)
  local out, seen = {}, {}
  local function add(name, sex, via)
    if name and name ~= me and not seen[name] and named(en, name) then
      seen[name] = true
      out[#out + 1] = { name = name, sex = sex, via = via }
    end
  end
  if target then
    local first = firstName(target)
    local sex
    for _, p in ipairs(party) do
      if p.name == first then sex = p.sex end
    end
    add(first, sex, "target")
    add(target, sex, "target")
  end
  local namesParty = unreadable
  for _, p in ipairs(party) do
    if named(en, p.name) then
      namesParty = true
      add(p.name, p.sex, "party")
    end
  end
  return out, namesParty
end

-- The first of `others` whose name gives the line shipped Japanese, with its key and how the name was found; with
-- none, the key of a shipped line that was refused. → ja, key, via | nil, key | nil
local function translateOthers(en, others)
  local refused
  for _, other in ipairs(others) do
    local ja, key = Speech.translateAs(en, other)
    if ja then return ja, key, other.via end
    refused = refused or key
  end
  return nil, refused
end

-- The Japanese as a format() string: every `%` but the speaker's `%s` escaped.
local function escaped(ja)
  return (ja:gsub("%%", "%%%%"):gsub("%%%%s", "%%s"))
end

-- Bubbles waiting for their frame: { en, ja, keep, frames left }.
local pending = {}
local bubbleText = setmetatable({}, { __mode = "k" }) -- fs → { en, ja, keep, shown }

-- `text` with every plain occurrence of `from` replaced by `to`. → text
local function replacePlain(text, from, to)
  local out, at = {}, 1
  while true do
    local s, e = text:find(from, at, true)
    if not s then break end
    out[#out + 1] = text:sub(at, s - 1)
    out[#out + 1] = to
    at = e + 1
  end
  out[#out + 1] = text:sub(at)
  return table.concat(out)
end

-- The Japanese with the names in it in Japanese while names are on; the players' names in `keep` stay as written.
-- → text
local function withNames(ja, keep)
  if not WFJ.State.names then return ja end
  local held = {}
  for _, name in ipairs(keep or {}) do
    if Compat.readable(name) and ja:find(name, 1, true) then
      local token = "{wfjkeep" .. string.char(97 + #held) .. "}"
      ja = replacePlain(ja, name, token)
      held[#held + 1] = { token, name }
    end
  end
  ja = WFJ.Names.inText(ja)
  for _, h in ipairs(held) do ja = replacePlain(ja, h[1], h[2]) end
  return ja
end

-- The bubble's FontString is the client's, pooled and reused for later lines, so the bundled face goes on with
-- Font.bundle and comes off with Font.restore (its own font, remembered) whenever it shows English again.
local function setBubble(fs, rec)
  local english = not WFJ.ChatSystem.wanted(AREA)
  rec.shown = english and rec.en or withNames(rec.ja, rec.keep)
  fs:SetText(rec.shown)
  if english then WFJ.Font.restore(fs) else WFJ.Font.bundle(fs) end
end

-- A line shown in several chat tabs reaches AddMessage once per tab: one bubble is waited for.
local function queued(lineID)
  if lineID == nil then return false end
  for _, p in ipairs(pending) do
    if p.id == lineID then return true end
  end
  return false
end

-- One pass over the bubbles: a waiting line is put on the bubble showing its English. → bubbles set
function Speech.scanBubbles()
  local api = get("bubbles")
  if #pending == 0 then return 0 end
  if type(api) ~= "table" or type(api.GetAllChatBubbles) ~= "function" then
    pending = {}
    return 0
  end
  local n = 0
  for _, bubble in ipairs(api.GetAllChatBubbles(false) or {}) do
    if type(bubble) == "table" and not (type(bubble.IsForbidden) == "function" and bubble:IsForbidden()) then
      for _, child in ipairs(WFJ.Frames.children(bubble)) do
        local fs = type(child) == "table" and child.String or nil
        local text = type(fs) == "table" and type(fs.GetText) == "function" and fs:GetText() or nil
        if type(text) == "string" and not secret(text) then
          for i = #pending, 1, -1 do
            if pending[i].en == text then
              bubbleText[fs] = { en = pending[i].en, ja = pending[i].ja, keep = pending[i].keep }
              setBubble(fs, bubbleText[fs])
              table.remove(pending, i)
              n = n + 1
              break
            end
          end
        end
      end
    end
  end
  for i = #pending, 1, -1 do
    pending[i].left = pending[i].left - 1
    if pending[i].left <= 0 then table.remove(pending, i) end
  end
  return n
end

-- The bubble scans run on a timer while a line waits for its bubble (the client makes it after the line).
local scanning = false
function Speech.scheduleScan()
  local timer = get("timer")
  if scanning or type(timer) ~= "table" or type(timer.After) ~= "function" then return end
  scanning = true
  local function tick()
    -- a pass that raises (an unexpected bubble) drops the waiting lines and never leaves the scan latched
    if not pcall(Speech.scanBubbles) then pending = {} end
    if #pending > 0 then timer.After(Speech.BUBBLE_INTERVAL, tick) else scanning = false end
  end
  timer.After(Speech.BUBBLE_INTERVAL, tick)
end

-- hooksecurefunc target (a chat frame's AddMessage). → 1 | 0
-- true for no language ("" or nil) or one of this character's languages; a secret, or no way to list them, → false
function Speech.knownLanguage(language)
  if secret(language) then return false end
  if language == nil or language == "" then return true end
  local numLanguages, byIndex = Compat.resolve("GetNumLanguages"), Compat.resolve("GetLanguageByIndex")
  if type(numLanguages) ~= "function" or type(byIndex) ~= "function" then return false end
  for i = 1, numLanguages() or 0 do
    local known = byIndex(i)
    if not secret(known) and known == language then return true end
  end
  return false
end

-- A speech line that ships Japanese but is left English says why in the problem log (docs/systems/diagnostics.md),
-- so a report names its cause from the log alone: the reason, the event, the chat frame and the line's gossip key,
-- never the line's text or a name. A line whose English cannot be read is logged without a key. One entry per
-- reason per session (Diag counts the repeats). Speech.trace, below, also records every NPC line, translated or not.
local function speechEvent(event)
  return type(event) == "string" and not secret(event)
    and (event:find("^CHAT_MSG_MONSTER") or event:find("^CHAT_MSG_RAID_BOSS")) and true or false
end

local readable = Compat.readable

local function shipped(key)
  local entry = WFJ.Lookup.keyed("gossip", key)
  return type(entry) == "table" and entry.status == "." and type(entry.ja) == "string" and entry.ja ~= ""
end

-- The Japanese for a whole chat line the server wrote from an NPC line's text with no speaker of its own (a
-- battleground announcement, CHAT_MSG_BG_SYSTEM_*, UI/ChatSystem): the line as it stands, else, with `findName`,
-- each run of one to three capitalised words in it taken as the player the line names ("Velkian Freecss has
-- assaulted the mine!": the server writes the whole name and sends no target with the line). The first run a
-- shipped row resolves fills its Japanese. → ja | nil
local NAME_WORD = "()[%u\192-\255][%w\128-\255%-]*()"
local MAX_NAME_WORDS = 3

function Speech.translateLine(en, findName)
  if not readable(en) or not deps.key then return nil end
  local key = deps.key(en)
  local ja = Speech.translate(en, key)
  -- a row under the line's own English owns it, shipped or not: no other row may answer it with a guessed name
  if ja or not findName or (key ~= nil and WFJ.Lookup.keyed("gossip", key) ~= nil) then return ja end
  local starts, ends, runs = {}, {}, {}
  for s, e in en:gmatch(NAME_WORD) do starts[#starts + 1], ends[#ends + 1] = s, e - 1 end
  for i = 1, #starts do
    for j = i, math.min(i + MAX_NAME_WORDS - 1, #starts) do
      if j > i and (starts[j] - ends[j - 1] ~= 2 or en:byte(ends[j - 1] + 1) ~= 32) then break end
      runs[#runs + 1] = { name = en:sub(starts[i], ends[j]) }
    end
  end
  return (translateOthers(en, runs))
end

-- the current line, for Speech.trace: its first exit reason, whether its own Japanese went in, its gossip key
local lastReason, lastJa, lastKey
-- What handle() saw of the line's target and what the Collector answered, for the trace (flags only, no names), and
-- how another player's name was found when the line's Japanese is in their name ("target" | "party")
-- lastNamed: the line names another player and no row resolved it, so its own key, a hash of English holding their
-- name, is left out of the trace
local lastTarget, lastCollect, lastOther, lastNamed

local function why(reason, frame, event, en, key) -- → 0
  lastReason = lastReason or reason
  if not speechEvent(event) or not WFJ.Diag then return 0 end
  if readable(en) then
    key = key or (deps.key and deps.key(en))
    if key == nil or not shipped(key) then return 0 end
  end
  WFJ.Diag.log("speech", reason, { event = event, frame = WFJ.Diag.nameOf(frame), key = key })
  return 0
end

-- The shape of a line's target (eventArgs[5]) against this character's name, for the trace: never the names
-- themselves. Forever characters carry a surname, which UnitName returns as a second value and full names join
-- with a separator [verified: blizzard_framexmlutil/camelot/nameutil.lua:4-12, 35-45]. → table of flags
function Speech.targetShape(target, me)
  local shape = { target = "none" }
  if secret(target) then
    shape.target = "secret"
  elseif type(target) == "string" and target ~= "" then
    shape.target = target == me and "me" or "other"
    shape.targetSep = target:find("-", 1, true) ~= nil
    shape.targetSpace = target:find(" ", 1, true) ~= nil
    shape.targetStartsMe = type(me) == "string" and me ~= "" and target:sub(1, #me) == me or false
  end
  local unitName = Compat.resolve("UnitName")
  if type(unitName) == "function" then
    local first, second = unitName("player")
    shape.meSep = type(first) == "string" and not secret(first) and first:find("-", 1, true) ~= nil or false
    shape.meSurname = Compat.readable(second) or false
  end
  return shape
end

local function handle(frame, line, typeId, event, eventArgs, formatter)
  local en = type(eventArgs) == "table" and eventArgs[1] or nil
  local byId = typeIds()
  local name = byId and byId[typeId]
  if not name then return why("unknown chat type", frame, event, en) end
  if type(frame) ~= "table" or type(line) ~= "string" then return why("no line", frame, event, en) end
  if type(eventArgs) ~= "table" then return why("no eventArgs", frame, event, en) end
  if type(formatter) ~= "function" then return why("no formatter", frame, event, en) end
  if type(frame.TransformMessages) ~= "function" then return why("no TransformMessages", frame, event, en) end
  local lineID = eventArgs[11]
  if type(en) ~= "string" then return why("no English", frame, event, en) end
  if secret(en) or secret(line) then return why("secret text", frame, event, en) end
  -- the line id is compared with each history entry's: a secret one may not be
  if secret(lineID) then return why("secret line id", frame, event, en) end
  -- what the NPC said goes to the Collector like a gossip line, keyed the same way, with the speaker's creature
  -- id from the event's GUID (eventArgs[12]); NPC speech is in no client file, so playing is how it is found. A
  -- line the NPC says to another player (eventArgs[5], the target) may hold that player's name, which would end
  -- up in public data: only lines to no one or to this player are recorded.
  -- A line in a language this character does not know (eventArgs[3], shown as "[Orcish] …") arrives scrambled,
  -- so only lines in no language or a known one are recorded [verified: chatframeoverrides.lua:592, the language
  -- header; chatframemenubutton.lua:120, the known languages].
  local guid, target, language = eventArgs[12], eventArgs[5], eventArgs[3]
  local me = Compat.resolve("UnitName")
  me = type(me) == "function" and me("player") or nil
  if secret(me) then me = nil end -- this character's name is compared with the target's and the party's
  local toOther = Compat.readable(target) and target ~= me
  lastTarget = Speech.targetShape(target, me)
  lastCollect = "not asked"
  local others, namesParty = {}, false
  if toOther or (not secret(target) and (target == nil or target == "")) then
    others, namesParty = otherNames(en, toOther and target or nil, me)
  end
  lastNamed = toOther or namesParty
  if WFJ.Collector and not secret(guid) and not secret(target) and not toOther and not namesParty
      and Speech.knownLanguage(language) then
    local result, reason = WFJ.Collector.recordGossip(en, guid)
    -- an error's message may quote the line, so only the result is kept for it
    lastCollect = tostring(result) .. ((reason and result ~= "error") and (" " .. tostring(reason)) or "")
  end
  local key = en ~= "" and deps.key and deps.key(en) or nil -- once per line: translate and every later exit use it
  lastKey = key
  if not WFJ.ChatSystem.on(AREA) then return why("NPC talk off", frame, event, en, key) end
  local ja = Speech.translate(en, key)
  if not ja and not (key ~= nil and shipped(key)) then
    local otherKey, via
    ja, otherKey, via = translateOthers(en, others)
    if otherKey then -- the row's key holds no name; the line's own key would
      key, lastKey, lastNamed = otherKey, otherKey, false
    end
    lastOther = ja and via or nil
  end
  local jaLine = line
  if ja then
    local ok, formatted = pcall(formatter, escaped(ja))
    if ok and type(formatted) == "string" then
      jaLine = formatted
    else
      ja, lastOther = nil, nil
      why("formatter error", frame, event, en, key)
    end
  elseif key ~= nil and shipped(key) then
    why("translation refused", frame, event, en, key)
  else
    lastReason = lastReason or "no Japanese"
  end
  -- the prefix's words ("%s says: ") too, also on a line with no Japanese of its own
  jaLine = WFJ.ChatSystem.prefixed(jaLine, name) or jaLine
  if jaLine == line then return why("line unchanged", frame, event, en, key) end
  if not WFJ.ChatSystem.remember(jaLine, line, AREA) then return why("remember refused", frame, event, en, key) end
  local matched = 0 -- the history is filtered synchronously [verified: scrollingmessageframe.lua:95–107]
  frame:TransformMessages(function(text, _, _, _, lineType, _, _, _, args)
    local hit = same(lineType, typeId) and same(text, line) and type(args) == "table" and same(args[11], lineID)
    if hit then matched = matched + 1 end
    return hit
  end, function(_, ...)
    return jaLine, ...
  end)
  if matched == 0 then why("no line matched", frame, event, en, key) end
  lastJa = ja ~= nil and matched > 0
  if ja and BUBBLE_TYPES[name] and count(en, "%%s") == 0 and not queued(lineID) then
    -- the players a line may name: this character, its target and the party members it was tried with
    local keep = { me, not secret(target) and target or nil }
    for _, other in ipairs(others) do keep[#keep + 1] = other.name end
    pending[#pending + 1] = { en = en, ja = ja, keep = keep, id = lineID, left = Speech.BUBBLE_SCANS }
    Speech.scheduleScan()
  end
  return 1
end

-- Speech.translate for a line whose target is not known (Dialogue UI's chat panel repeats the line without it):
-- when nothing ships under this character's name, each party member named in the line is tried. → ja | nil
function Speech.translateNamed(en)
  local ja = Speech.translate(en)
  if ja or not readable(en) or not deps.key then return ja end
  local key = deps.key(en)
  if key ~= nil and shipped(key) then return nil end
  local unitName = Compat.resolve("UnitName")
  local me = type(unitName) == "function" and unitName("player") or nil
  if secret(me) then me = nil end -- compared with each name the line holds
  return (translateOthers(en, (otherNames(en, nil, me))))
end

-- Every NPC line is traced, translated or not, so one sighting in play names why a line stayed English without a
-- rerun: one "speechline" entry per outcome and key per session (Diag counts the repeats). It holds hashes and
-- flags only, never the text or the speaker's name: whether the English still has the speaker's `%s`, whether the
-- speaker's name is written into it, and the key the line would have with that name put back as `%s`.
local function keyShipped(key) return key ~= nil and shipped(key) or false end

function Speech.trace(frame, event, eventArgs, outcome)
  if not speechEvent(event) or not WFJ.Diag then return end
  local en = type(eventArgs) == "table" and eventArgs[1] or nil
  local fields = { event = event, frame = WFJ.Diag.nameOf(frame), translated = lastJa == true,
    collector = lastCollect, other = lastOther }
  for k, v in pairs(lastTarget or {}) do fields[k] = v end
  local key
  if readable(en) then
    key = not lastNamed and (lastKey or (deps.key and deps.key(en))) or nil
    fields.key, fields.shipped, fields.hasToken = key, keyShipped(key), en:find("%s", 1, true) ~= nil
    local speaker = eventArgs[2]
    if Compat.readable(speaker) then
      local at = en:find(speaker, 1, true)
      fields.speakerInText = at ~= nil
      if at and not lastNamed then
        local parts, from = {}, 1
        while at do
          parts[#parts + 1] = en:sub(from, at - 1)
          from = at + #speaker
          at = en:find(speaker, from, true)
        end
        parts[#parts + 1] = en:sub(from)
        local swapped = deps.key and deps.key(table.concat(parts, "%s")) or nil
        fields.speakerKey, fields.speakerKeyShipped = swapped, keyShipped(swapped)
      end
    else
      fields.speakerInText = type(speaker) == "string" and secret(speaker) and "secret" or "none"
    end
  else
    fields.english = secret(en) and "secret" or (type(en) == "nil" and "none" or type(en))
  end
  WFJ.Diag.log("speechline", tostring(outcome) .. " " .. tostring(key or "-"), fields)
end

-- A line printed while another is handled (the Collector's chat notice) reaches this hook nested: the outer line's
-- state is put back afterwards.
function Speech.onAddMessage(frame, line, _, _, _, typeId, _, _, event, eventArgs, formatter)
  local outerReason, outerJa, outerKey = lastReason, lastJa, lastKey
  lastReason, lastJa, lastKey = nil, nil, nil
  local outerTarget, outerCollect, outerOther, outerNamed = lastTarget, lastCollect, lastOther, lastNamed
  lastTarget, lastCollect, lastOther, lastNamed = nil, nil, nil, nil
  local result = handle(frame, line, typeId, event, eventArgs, formatter)
  pcall(Speech.trace, frame, event, eventArgs, lastReason or "translated")
  lastReason, lastJa, lastKey = outerReason, outerJa, outerKey
  lastTarget, lastCollect, lastOther, lastNamed = outerTarget, outerCollect, outerOther, outerNamed
  return result
end

-- HookScript target (RaidWarningFrame OnEvent): a boss emote / whisper in the middle of the screen. → 1 | 0
local warnText = setmetatable({}, { __mode = "k" }) -- fs → { en, ja }
function Speech.onRaidWarning(frame, event, message, playerName)
  if (event ~= "RAID_BOSS_EMOTE" and event ~= "RAID_BOSS_WHISPER") or type(frame) ~= "table"
      or type(message) ~= "string" or secret(message) or secret(playerName) or not WFJ.ChatSystem.on(AREA) then
    return 0
  end
  local ja = Speech.translate(message)
  local pool = frame.fontStringPool
  if not ja or type(pool) ~= "table" or type(pool.EnumerateActive) ~= "function" then return 0 end
  local ok, jaBody = pcall(string.format, escaped(ja), playerName, playerName)
  local okEn, enBody = pcall(string.format, message, playerName, playerName)
  if not ok or not okEn then return 0 end
  for fs in pool:EnumerateActive() do
    local order, counter = fs.messageOrder, frame.messageCounter
    if not secret(order) and not secret(counter) and order == counter and not secret(fs:GetText())
        and fs:GetText() == enBody then
      local me = Compat.resolve("UnitName")
      warnText[fs] = { en = enBody, ja = jaBody, keep = { type(me) == "function" and me("player") or nil } }
      setBubble(fs, warnText[fs])
      return 1
    end
  end
  return 0
end

-- The modifier / the switch changed: the bubbles and the boss emote lines still showing our text follow.
function Speech.refresh()
  for _, map in ipairs({ bubbleText, warnText }) do
    for fs, rec in pairs(map) do
      local text = fs:GetText()
      if secret(text) then
        map[fs] = nil
        WFJ.Font.restore(fs)
      elseif text == rec.en or text == rec.ja or text == rec.shown then
        setBubble(fs, rec)
      else
        map[fs] = nil
        WFJ.Font.restore(fs) -- the pooled string shows another line now
      end
    end
  end
end

local function hookFrame(frame)
  if hooked[frame] or type(frame.AddMessage) ~= "function" then return 0 end
  hooked[frame] = true
  -- not Diag.watch'ed: another chat addon's later hooksecurefunc swaps the function and would read as our hook lost
  hooksecurefunc(frame, "AddMessage", Speech.onAddMessage)
  return 1
end

function Speech.hookAll()
  local n = 0
  local names = get("frames")
  for _, name in ipairs(type(names) == "table" and names or {}) do
    local frame = Compat.resolve(name)
    if type(frame) == "table" then n = n + hookFrame(frame) end
  end
  return n
end

-- deps: { key = function(text) → gossip key, expand = function(ja) → ja } (Main's, as UI/Gossip gets them), and
-- keyAs = function(text, name) → shipped gossip key | nil, expandAs = function(ja, { name, sex }) → ja: the same
-- with another player's name in place of this character's
function Speech.init(d)
  for key, names in pairs(CANDIDATES) do Compat.declare(SURFACE, key, names) end
  if ready then return false end
  deps = d or {}
  -- the chat side's Alt / switch and fonts are UI/ChatSystem's: without it a rewritten line could not go back
  local missing = type(get("frames")) ~= "table" and "frames" or not typeIds() and "chat types"
    or type(deps.key) ~= "function" and "key" or not WFJ.ChatSystem.isReady() and "ChatSystem" or nil
  if missing then
    -- left unhooked, no NPC line is translated or traced: the log says so
    if WFJ.Diag then WFJ.Diag.log("speech", "not hooked", { missing = missing }) end
    return false
  end
  ready = true
  Speech.hookAll()
  if type(get("openTemporary")) == "function" then hooksecurefunc("FCF_OpenTemporaryWindow", Speech.hookAll) end
  local warn = get("raidWarning")
  if type(warn) == "table" and type(warn.HookScript) == "function" then
    warn:HookScript("OnEvent", Speech.onRaidWarning)
  end
  return true
end

WFJ.State.on("enabled", Speech.refresh)
WFJ.State.on("area", Speech.refresh)
WFJ.State.on("language", Speech.refresh)
WFJ.State.on("names", Speech.refresh)
