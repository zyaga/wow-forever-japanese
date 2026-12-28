-- Core/Voice.lua: the voice packs' registry and the decision whether a shown line is voiced (ADR-061, ADR-062).
-- Pure: no frames, no sound API; UI/VoicePlayer plays what `decide` returns.
-- The audio lives in separate addons whose folders start with WoWForeverJapanese_Voice; each hands its table to the
-- global WoWForeverJapanese_RegisterVoice (Main.lua) when its Register.lua loads, and the packs merge. Each entry is
-- keyed like the Japanese it speaks ("<questID>-<field>", "g-<gossip key>", "b-<book page key>") and carries the
-- hash of the Japanese it was made from: a line whose shipped Japanese changed since stays silent, never voices
-- other words. A line several differently cast creatures say has a file per voice; the speaker on screen picks it.
local _, WFJ = ...
local Voice = {}
WFJ.Voice = Voice

-- The kinds a "first time only" setting covers: the kind's own setting → the setting that keeps it to its first
-- showing. Books are read once anyway.
Voice.ONCE = {
  ["voice.offer"] = "voice.questOnce", ["voice.progress"] = "voice.questOnce", ["voice.turnin"] = "voice.questOnce",
  ["voice.greeting"] = "voice.greetingOnce",
}

-- every pack's addon folder starts with this; its files are read from its Sound folder
Voice.FOLDER = "WoWForeverJapanese_Voice"
-- the Register.lua table shapes this file reads (ADR-061, ADR-062, ADR-090)
Voice.FORMATS = { [1] = true, [2] = true, [3] = true }
Voice.CURRENT = 3 -- the shape packs are built in now (ADR-090): a pack in an older one is out of date
-- Format 3 adds, per line (and per voice variant), the line cut into one file per sentence and the start of each of
-- its parts:  s = { { "<file>.mp3", seconds }, ... }  cut in the middle of the pause between two sentences, played
-- one after another; m = "3:48 1:104 2:- ..."  the shipped Japanese in order as parts of n characters, each with the
-- hundredths of a second since the part before it started ("-": never read aloud, a stage direction). A line's first
-- field may be false when the pack ships only its sentences: the line then lives in another pack, matched by its
-- Japanese hash.

-- The lines a pack may voice: surface → record key → the setting that turns that kind off. Objectives, titles and
-- option rows are never voiced.
Voice.KINDS = {
  ["questframe.detail"] = { description = "voice.offer" },
  ["questframe.progress"] = { progress = "voice.progress" },
  ["questframe.reward"] = { completion = "voice.turnin" },
  ["questframe.greeting"] = { greeting = "voice.greeting" },
  gossip = { greeting = "voice.greeting" },
  itemtext = { page = "voice.books" },
  -- the same lines in Dialogue UI's windows (UI/DialogueUI, UI/DialogueUIBook); its book shows every page at once,
  -- so each page is its own record ("page1", "page2", …: a record key's trailing number is its page)
  ["dialogueui.detail"] = { description = "voice.offer" },
  ["dialogueui.progress"] = { progress = "voice.progress" },
  ["dialogueui.reward"] = { completion = "voice.turnin" },
  ["dialogueui.greeting"] = { greeting = "voice.greeting" },
  ["dialogueui.gossip"] = { greeting = "voice.greeting" },
  ["dialogueui.book"] = { page = "voice.books" },
}

-- pack key → { file, jaHash, seconds, folder, v = { [voice] = { file, seconds } } }; nil until a pack registers
local lines
local creatures = {} -- creature id → voice id, or { male voice, female voice } (the speakers of lines with variants)
local creatureBy = {} -- creature id → { [pack folder] = its voice }: several packs may carry one creature
local packs = {} -- pack folder → the number of its lines registered
local formats = {} -- pack folder → the Register.lua format it was built in
local expected = {} -- the pack folders the voice entry installs (its Packs.lua), in its order
-- the character's own spoken error lines: the game's voice id → kind, and per "<race>-<f|m>" the kind's file
local errorKinds, errorFiles = {}, {}
local deps = {}

local function zero()
  return { registered = 0, invalid = 0, matched = 0, missing = 0, stale = 0 }
end
Voice.counts = zero()

-- deps: lookup(kind, id) → { ja } | nil (the shipped Japanese, tokens unfilled), hash(text) → 16 hex,
-- setting(id) → value, revealed() → bool (English showing: the reveal key held), enabled() → bool (translation on)
-- heard() → the account's record of lines already heard, pack key → the Japanese hash they were heard with (saved
-- variables; keys and hashes only), or nil; meta(folder, field) → an addon's TOC field (its Version), or nil
function Voice.init(d)
  deps = d or {}
end

local function validFile(f)
  return type(f) == "string" and f:match("^[%w%-_]+%.mp3$") ~= nil
end

local function validClips(s)
  if s == nil then return true end
  if type(s) ~= "table" or #s < 1 then return false end
  for _, c in ipairs(s) do
    if type(c) ~= "table" or not validFile(c[1]) or type(c[2]) ~= "number" or c[2] <= 0 then return false end
  end
  return true
end

local function validMarks(m)
  return m == nil or (type(m) == "string" and m:match("^[%d:%- ]*$") ~= nil)
end

local function validEntry(e)
  if not (type(e) == "table" and (validFile(e[1]) or (e[1] == false and e.s ~= nil)) and type(e[2]) == "string"
    and e[2]:match("^%x+$") ~= nil and #e[2] == 16 and (e[3] == nil or type(e[3]) == "number")
    and validClips(e.s) and validMarks(e.m)) then
    return false
  end
  if e.v == nil then return true end
  if type(e.v) ~= "table" then return false end
  for vid, f in pairs(e.v) do
    if type(vid) ~= "string" or type(f) ~= "table" or not (validFile(f[1]) or (f[1] == false and f.s ~= nil))
      or not validClips(f.s) or not validMarks(f.m) then
      return false
    end
  end
  return true
end

-- An entry (or a voice variant) as the addon keeps it: its files in order, each { file, seconds }, and its timing.
-- A whole file is a line of one file (formats 1 and 2).
local function clipsOf(f)
  return f[1] and { { f[1], f[2] } } or f.s, f.m
end

local function validVoice(v)
  if type(v) == "string" then return true end
  return type(v) == "table" and type(v[1]) == "string" and type(v[2]) == "string"
end

local function recount()
  local n = 0
  for _ in pairs(lines or {}) do n = n + 1 end
  Voice.counts.registered = n
end

-- A pack's table → registered, invalid. Packs merge: each line remembers the folder it came from, and a pack that
-- registers again replaces only its own lines. Where two packs carry one line, the one in the newer format keeps it
-- (a pack in sentences over an older whole-file one), else the last to register. Entries that do not match the
-- shape are dropped and counted, never guessed at: a file name outside the pack's Sound folder would play another
-- addon's file.
function Voice.register(tbl)
  if type(tbl) ~= "table" or not Voice.FORMATS[tbl.format] or type(tbl.folder) ~= "string"
    or tbl.folder:sub(1, #Voice.FOLDER) ~= Voice.FOLDER or not tbl.folder:match("^[%w_]+$")
    or type(tbl.lines) ~= "table" then
    Voice.counts.invalid = Voice.counts.invalid + 1
    return 0, 1
  end
  lines = lines or {}
  for key, e in pairs(lines) do
    if e.folder == tbl.folder then lines[key] = nil end
  end
  for c, by in pairs(creatureBy) do -- a pack registering again replaces all it brought, not only lines
    if by[tbl.folder] ~= nil then
      by[tbl.folder] = nil
      local _, other = next(by) -- kept while another pack still carries the creature
      creatures[c] = other
      if other == nil then creatureBy[c] = nil end
    end
  end
  for _, files in pairs(errorFiles) do
    for kind, f in pairs(files) do
      if f.folder == tbl.folder then files[kind] = nil end
    end
  end
  local n, bad = 0, 0
  for key, e in pairs(tbl.lines) do
    if type(key) == "string" and validEntry(e) then
      local old = lines[key]
      if not (old and old.format > tbl.format) then
        local clips, marks = clipsOf({ e[1], e[3], s = e.s, m = e.m })
        local rec = { jaHash = e[2]:lower(), folder = tbl.folder, format = tbl.format, clips = clips, marks = marks }
        if e.v then
          rec.v = {}
          for vid, f in pairs(e.v) do
            local vc, vm = clipsOf(f)
            rec.v[vid] = { clips = vc, marks = vm }
          end
        end
        lines[key] = rec
      end
      n = n + 1
    else
      bad = bad + 1
    end
  end
  for c, v in pairs(type(tbl.creatures) == "table" and tbl.creatures or {}) do
    if type(c) == "number" and validVoice(v) then
      creatureBy[c] = creatureBy[c] or {}
      creatureBy[c][tbl.folder], creatures[c] = v, v
    else
      bad = bad + 1
    end
  end
  local errors = type(tbl.errors) == "table" and tbl.errors or {}
  for id, kind in pairs(type(errors.kinds) == "table" and errors.kinds or {}) do
    if type(id) == "number" and type(kind) == "string" then errorKinds[id] = kind else bad = bad + 1 end
  end
  for who, files in pairs(type(errors.voices) == "table" and errors.voices or {}) do
    if type(who) == "string" and type(files) == "table" then
      errorFiles[who] = errorFiles[who] or {}
      for kind, f in pairs(files) do
        if type(kind) == "string" and type(f) == "table" and validFile(f[1]) then
          errorFiles[who][kind] = { file = f[1], seconds = f[2], folder = tbl.folder }
        else
          bad = bad + 1
        end
      end
    else
      bad = bad + 1
    end
  end
  packs[tbl.folder] = n
  formats[tbl.folder] = tbl.format
  Voice.counts.invalid = Voice.counts.invalid + bad
  recount()
  return n, bad
end

-- → { [folder] = lines } of every registered pack (for the settings page and /wfj debug)
function Voice.packs()
  return packs
end

local function versionOf(folder)
  local v = type(deps.meta) == "function" and deps.meta(folder, "Version") or nil
  return type(v) == "string" and v ~= "" and v or "?"
end

-- A pack folder as a player reads it, the way the packs are titled on CurseForge: …VoiceLevels1to10Part2 →
-- "Levels 1-10 (part 2)", …VoiceOther → "Other". → en, ja, and a level pack's first and last level
function Voice.packTitle(folder)
  local rest = folder:sub(#Voice.FOLDER + 1)
  local lo, hi, tail = rest:match("^Levels(%d+)to(%d+)(.*)$")
  local part = tail and (tail == "" and "" or tail:match("^Part(%d+)$"))
  if part then
    local en, ja = ("Levels %s-%s"):format(lo, hi), ("レベル%s-%s"):format(lo, hi)
    if part ~= "" then en, ja = ("%s (part %s)"):format(en, part), ("%s（パート%s）"):format(ja, part) end
    return en, ja, tonumber(lo), tonumber(hi)
  end
  if rest == "Other" then return "Other", "その他" end
  if rest == "" then return "Voice", "音声" end
  return rest, rest
end

-- A pack's build as a notice names it: its title and its version.
function Voice.buildName(folder)
  return (Voice.packTitle(folder)) .. " " .. versionOf(folder)
end

-- A pack folder for the log: its name after the common prefix, and its version.
function Voice.packName(folder)
  local short = type(folder) == "string" and folder:gsub("^" .. Voice.FOLDER, "") or "?"
  return (short == "" and folder or short) .. " " .. versionOf(folder)
end

-- → every registered pack, sorted, as "Levels1to10 2026.11.12-36d91beb (format 3, 3432 lines)"
function Voice.packList()
  local out = {}
  for folder, n in pairs(packs) do
    out[#out + 1] = ("%s (format %s, %d lines)"):format(Voice.packName(folder), tostring(formats[folder]), n)
  end
  table.sort(out)
  return out
end

-- → the registered packs built in an older format than this addon reads best, sorted ("Levels 1-10 2026.10.11-…")
function Voice.outdated()
  local out = {}
  for folder, n in pairs(packs) do
    if n > 0 and type(formats[folder]) == "number" and formats[folder] < Voice.CURRENT then
      out[#out + 1] = Voice.buildName(folder)
    end
  end
  table.sort(out)
  return out
end

-- The voice entry names the packs it installs. Only well-formed pack folder names are kept.
function Voice.expect(list)
  expected = {}
  for _, folder in ipairs(type(list) == "table" and list or {}) do
    if type(folder) == "string" and folder:sub(1, #Voice.FOLDER) == Voice.FOLDER and folder:match("^[%w_]+$") then
      expected[#expected + 1] = folder
    end
  end
end

-- → the packs the entry installs that did not register (not installed, or turned off), titles, in its order
function Voice.missing()
  local out = {}
  for _, folder in ipairs(expected) do
    if not packs[folder] then out[#out + 1] = (Voice.packTitle(folder)) end
  end
  return out
end

function Voice.hasPack()
  return lines ~= nil
end

-- The pack key of a rendered line (its Translator kind and id): a quest field by quest id, gossip by its key.
function Voice.packKey(kind, id)
  if kind == "gossip" and type(id) == "string" then return "g-" .. id end
  if kind == "book" and type(id) == "string" then return "b-" .. id end
  local field = type(kind) == "string" and kind:match("^quest%.(%a+)$")
  if field and type(id) == "number" then return ("%d-%s"):format(id, field) end
  return nil
end

local function setting(id)
  return type(deps.setting) == "function" and deps.setting(id)
end

-- The file of a line for the speaker on screen: its voice's own file when the line has one for it, else the line's
-- main file. `who`: { creature = id, sex = UnitSex value (3 female) } or nil.
local function fileFor(entry, who)
  local voice = who and creatures[who.creature]
  if type(voice) == "table" then voice = who.sex == 3 and voice[2] or voice[1] end
  return voice and entry.v and entry.v[voice] or entry
end

local function pathOf(folder, file)
  return "Interface\\AddOns\\" .. folder .. "\\Sound\\" .. file
end
Voice.soundPath = pathOf

-- The Translator kinds a pack may voice (Voice.KINDS by surface): quest offer, progress and turn-in, NPC greetings
-- and gossip (a quest window's greeting is gossip too), book and letter pages.
local VOICED = { ["quest.description"] = true, ["quest.progress"] = true, ["quest.completion"] = true,
  gossip = true, book = true }

-- The pack keys the voice entry lists as having no voice yet (Voice.notMade), or nil when it lists none. A
-- listed line is never played, even from a loaded pack: a pack built before its speaker was known still holds
-- its recording in another voice.
local notMade

-- A shipped line's main recording, whatever the settings say, for the study card and the word list's export
-- (UI/StudyVoice). → the registry's record (files in order as { file, seconds }, marks, folder; not to be changed)
-- and the shipped Japanese, or nil and why: "kind" (never voiced) · "nopack" · "missing" · "stale"
function Voice.line(kind, id)
  local key = VOICED[kind] and Voice.packKey(kind, id)
  if not key then return nil, "kind" end
  if not lines then return nil, "nopack" end
  local entry = not (notMade and notMade[key]) and lines[key] or nil
  local shipped = entry and type(deps.lookup) == "function" and deps.lookup(kind, id) or nil
  if type(shipped) ~= "table" or type(shipped.ja) ~= "string" then return nil, "missing" end
  if type(deps.hash) ~= "function" or deps.hash(shipped.ja) ~= entry.jaHash then return nil, "stale" end
  return entry, shipped.ja
end

-- A record's files for the player → path of the first, the line's length (nil when a file has none), and the
-- sentences { { path, seconds }, ..., marks } when there are several files or a timing, else nil (one whole file)
local function playable(f, folder)
  local seconds = 0
  for _, c in ipairs(f.clips) do seconds = c[2] and seconds and seconds + c[2] or nil end
  if #f.clips == 1 and not f.marks then return pathOf(folder, f.clips[1][1]), seconds, nil end
  local out = { marks = f.marks }
  for i, c in ipairs(f.clips) do out[i] = { path = pathOf(folder, c[1]), seconds = c[2] or 0 } end
  return out[1].path, seconds, out
end

-- → the setting that turns a surface's record key off (a record key's trailing page number is its kind's), or nil
local function kindSettingOf(surface, recKey)
  local byKey = Voice.KINDS[surface]
  return byKey and (byKey[recKey] or (type(recKey) == "string" and byKey[(recKey:gsub("%d+$", ""))])) or nil
end

-- A window that shows a voiced line and reads it only when asked: the quest log's details pane, whose play button
-- reads the quest's offer (the log's own voice module under UI/). It is no surface of KINDS, since nothing there
-- plays by itself, but its banner says when that offer has no voice, as the quest window's does.
Voice.SHOWN_ONLY = { ["questmap.info"] = { description = "voice.offer" } }

-- The entry names the lines that ship Japanese and have no voice: a line whose speaker nobody could name, one
-- whose speaker has no voice yet, one whose audio is still to be made. Only well-formed pack keys are kept. An
-- entry built before the list existed names none.
function Voice.notMade(list)
  notMade = nil
  if type(list) ~= "table" then return end
  notMade = {}
  for _, key in ipairs(list) do
    if type(key) == "string" and (key:match("^%d+%-%a+$") or key:match("^[gb]%-%x+$")) then notMade[key] = true end
  end
end

-- Whether the window should say that the line shown on `surface` under record key `recKey`, rendered as
-- (kind, id), has no voice yet: the entry lists it, and it would be read aloud if it had one (voice and its
-- kind on, a pack loaded, Japanese showing). The message has a setting of its own.
function Voice.silent(surface, recKey, kind, id)
  local kindSetting = kindSettingOf(surface, recKey) or (Voice.SHOWN_ONLY[surface] or {})[recKey]
  if not kindSetting or not VOICED[kind] or not lines or not notMade then return false end
  if not (setting("voice.enabled") and setting(kindSetting) and setting("voice.mark")) then return false end
  if (type(deps.enabled) == "function" and not deps.enabled())
    or (type(deps.revealed) == "function" and deps.revealed()) then
    return false
  end
  local key = Voice.packKey(kind, id)
  return key ~= nil and notMade[key] == true
end

-- → the account's record of lines heard, when the kind is kept to its first hearing, else nil
local function heardRecord(kindSetting)
  local once = Voice.ONCE[kindSetting]
  local seen = once and setting(once) and type(deps.heard) == "function" and deps.heard() or nil
  return type(seen) == "table" and seen or nil
end

-- A line just shown in Japanese on `surface` under record key `recKey`, rendered as (kind, id), said by `who`.
-- → the file's path, its length in seconds and its sentences (or nil), or nil and why ("kind" · "off" · "english" ·
-- "nopack" · "missing" · "stale" · "notext" · "heard"); for "stale", the folder of the pack whose audio is older.
-- `peek`: only asking (the replay button), so /wfj debug's counts are left as they are;
-- "ahead": only asking whether the line will play when its window opens (a line heard before will not).
function Voice.decide(surface, recKey, kind, id, who, peek)
  local kindSetting = kindSettingOf(surface, recKey)
  if not kindSetting then return nil, "kind" end
  if not setting("voice.enabled") or not setting(kindSetting) then return nil, "off" end
  if (type(deps.enabled) == "function" and not deps.enabled())
    or (type(deps.revealed) == "function" and deps.revealed()) then
    return nil, "english"
  end
  if not lines then return nil, "nopack" end
  local key = Voice.packKey(kind, id)
  local entry = key and not (notMade and notMade[key]) and lines[key]
  if not entry then
    if not peek then Voice.counts.missing = Voice.counts.missing + 1 end
    return nil, "missing"
  end
  local shipped = type(deps.lookup) == "function" and deps.lookup(kind, id) or nil
  if type(shipped) ~= "table" or type(shipped.ja) ~= "string" then return nil, "notext" end
  if type(deps.hash) ~= "function" or deps.hash(shipped.ja) ~= entry.jaHash then
    if not peek then Voice.counts.stale = Voice.counts.stale + 1 end
    return nil, "stale", entry.folder
  end
  -- first time only: a line heard with this Japanese stays quiet; one rewritten since counts as new. The play button
  -- and the queue's re-check (peek true) are never stopped by it. The record is written by markHeard, once the line
  -- has started: a line decided but never played (refused, cleared from the queue) stays new.
  local seen = peek ~= true and heardRecord(kindSetting) or nil
  if seen and seen[key] == entry.jaHash then return nil, "heard" end
  if not peek then Voice.counts.matched = Voice.counts.matched + 1 end
  return playable(fileFor(entry, who), entry.folder)
end

-- A line has started playing: when its kind is kept to its first hearing, it is recorded as heard with the hash of
-- the Japanese it was made from. → true when recorded
function Voice.markHeard(surface, recKey, kind, id)
  local seen = heardRecord(kindSettingOf(surface, recKey))
  local key = seen and Voice.packKey(kind, id)
  local entry = key and lines and lines[key]
  if not entry then return false end
  seen[key] = entry.jaHash
  return true
end

-- The pack key of a character's own error voice: "tauren-f" for ("Tauren", 3 = female)
local function errorKey(race, sex)
  return type(race) == "string" and (race:lower() .. "-" .. (sex == 3 and "f" or "m")) or nil
end

-- → whether a pack carries error lines in this voice (a race-sex key or an NPC voice id, Core/ErrorVoices)
function Voice.hasErrorVoice(who)
  return type(who) == "string" and errorFiles[who] ~= nil and next(errorFiles[who]) ~= nil
end

-- → whether a pack carries the character's error lines for this race and sex ("tauren", 3 = female)
function Voice.hasErrors(race, sex)
  return Voice.hasErrorVoice(errorKey(race, sex))
end

-- The character's spoken error line for the game's voice id: the recording of the message on screen (`message`, its
-- global string name, "ERR_OUT_OF_RANGE") when the pack has it, so the voice says what the frame shows, else the
-- line for the voice id's kind. It speaks in the voice the player chose (`voice.errorVoice`), else, and for a line
-- the chosen voice lacks, in the voice of the character's race and sex. The character's own lines must be there:
-- only they mute the English recordings the game plays (UI/VoiceErrors).
-- → path and seconds, or nil and why ("off" · "english" · "nopack" · "kind" · "missing")
function Voice.errorFile(voiceID, race, sex, message)
  if not setting("voice.enabled") or not setting("voice.errors") then return nil, "off" end
  if (type(deps.enabled) == "function" and not deps.enabled())
    or (type(deps.revealed) == "function" and deps.revealed()) then
    return nil, "english"
  end
  if not Voice.hasErrors(race, sex) then return nil, "nopack" end
  local kind = errorKinds[voiceID]
  local function find(files)
    if not files then return nil end
    return (type(message) == "string" and files[message]) or (kind and files[kind]) or nil
  end
  local chosen = setting("voice.errorVoice")
  local f = (chosen ~= "auto" and find(errorFiles[chosen])) or find(errorFiles[errorKey(race, sex)])
  if not f then return nil, kind and "missing" or "kind" end
  return "Interface\\AddOns\\" .. f.folder .. "\\Sound\\" .. f.file, f.seconds
end
