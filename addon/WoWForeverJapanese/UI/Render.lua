-- UI/Render.lua: binds SurfaceState to real FontStrings and owns the "desired text" rule:
--   apply → ja in the bundled font · none → the client's English, untouched.
--   leave / none → restore if something is applied. Zero writes when nothing changes.
--   Markers: a surface that registered a BANNER FontString (Render.setBanner) shows its marker messages there, one
--   line outside the text (quest window: the stone band under the NPC name); a surface without a banner gets the
--   message inline (on its own line above prose, before a single-line title), and that widget takes the bundled
--   font so the kanji render (one font per widget).
-- Surfaces call show() on their event and release() on close; refresh() runs on State events.
-- Readings: after an apply the record is offered to UI/Readings (the word-reading box; it takes only the
-- quest / gossip prose surfaces it lists); every restore, release, forget and stale drop detaches it first.
local _, WFJ = ...
local Render = {}
WFJ.Render = Render

local SS = WFJ.SurfaceState
local translator
Render.fontFailures = 0 -- SetFont returned false (bad path / unsupported face / font file not loaded yet); /wfj debug
-- Where they happen, for /wfj debug: surface → { n, key, size, flags } (the first failing record's arguments).
Render.fontFailureSurfaces = {}
-- Records whose font was refused and not applied since (weak keys: a dropped record is forgotten).
local pendingFonts = setmetatable({}, { __mode = "k" })
Render.BLANK = " " -- what a companion line shows while its primary is applied

-- The client's secret test, for the record machine (which reads no global itself).
SS.secret = function(v)
  return WFJ.Compat and WFJ.Compat.secret(v) or false
end

function Render.init(T)
  translator = T
end

local function sameFont(a, b)
  if a == nil or b == nil then return a == b end
  return a.path == b.path and a.size == b.size and a.flags == b.flags
end

local banners = {} -- surface → the FontString its marker messages are shown on (may be shared by surfaces)

-- The marker banner widget (markers are legible messages at the top): one FontString of ours on a
-- small frame parented to `frame` and raised `LIFT` levels above it (the client's child panels paint background art
-- over a string drawn on the frame itself), anchored TOP at (x, y), `width` wide, in the bundled font at 14 px, gold
-- WFJ.MARKER_COLOR, hidden until a marker needs it. Used by the quest window and the gossip window.
Render.BANNER_SIZE = 14
Render.BANNER_LIFT = 10
function Render.createBanner(frame, x, y, width)
  local holder = CreateFrame("Frame", nil, frame)
  holder:SetSize(width, Render.BANNER_SIZE + 6)
  holder:SetPoint("TOP", frame, "TOP", x, y)
  holder:SetFrameLevel(frame:GetFrameLevel() + Render.BANNER_LIFT)
  local fs = holder:CreateFontString(nil, "OVERLAY")
  fs:SetPoint("TOP", holder, "TOP", 0, 0)
  fs:SetWidth(width)
  fs:SetJustifyH("CENTER")
  WFJ.Font.set(fs, WFJ.Font.PATH, Render.BANNER_SIZE, "")
  local c = WFJ.MARKER_COLOR
  fs:SetTextColor(c.r, c.g, c.b)
  fs:Hide()
  return fs, holder
end

-- The same banner beside `anchor` (a button the window keeps in place): LEFT of ours to its RIGHT, `gap` px away,
-- left-justified, `width` wide, one marker per line (centred on the button, so two still fit the strip). Ours is
-- anchored to it; nothing is written to it.
function Render.createBannerBeside(anchor, gap, width)
  local frame = anchor:GetParent()
  local holder = CreateFrame("Frame", nil, frame)
  holder:SetSize(width, Render.BANNER_SIZE + 6)
  holder:SetPoint("LEFT", anchor, "RIGHT", gap, 0)
  holder:SetFrameLevel(frame:GetFrameLevel() + Render.BANNER_LIFT)
  local fs = holder:CreateFontString(nil, "OVERLAY")
  fs:SetPoint("LEFT", holder, "LEFT", 0, 0)
  fs:SetWidth(width)
  fs:SetJustifyH("LEFT")
  fs.markerSep = "\n" -- one marker per line: both together are wider than the space beside the button
  WFJ.Font.set(fs, WFJ.Font.PATH, Render.BANNER_SIZE - 2, "")
  local c = WFJ.MARKER_COLOR
  fs:SetTextColor(c.r, c.g, c.b)
  fs:Hide()
  return fs, holder
end

-- Registers the FontString a surface shows its markers on. Several surfaces may share one (the three quest
-- panels share the quest window's band); the banner then reflects every record on all of them.
function Render.setBanner(surface, fs)
  banners[surface] = fs
end

-- Inline form for surfaces without a banner: the message on its own line above prose, before a title.
local function inlineMarker(rec, name)
  local kind = rec.meta and rec.meta.kind or ""
  local sep = kind:sub(-6) == ".title" and " " or "\n"
  return WFJ.MARKER_INLINE_COLOR .. WFJ.MARKER[name] .. "|r" .. sep
end
Render.inlineMarker = inlineMarker

-- → text, font (font nil = original) or nil when the element should show what the client wrote; then the
-- Translator action and the marker this element contributes ("stale" / "missing" / nil), for the banner.
-- A companion record (ctx.follow = <key of the primary on the same surface>) shows BLANK (one space, never "":
-- a line the client has cleared reads "", so SurfaceState.drop can never mistake it for ours) in its original font
-- only while the primary *applies* a translation: a tooltip's description run collapses into its first line,
-- and its own English otherwise (including when the primary shows English + the missing marker:
-- a missing translation never touches the other lines). It never resolves the policy itself.
local desired
-- A run of lines shown as one (a tooltip's description and its flavour text): `colors[i]` is the colour of the
-- i-th non-empty English part (a line, or a piece of one between line breaks) when it differs from the first
-- line's ("ffRRGGBB"), and the Japanese has one non-empty part per English part, split at its line breaks;
-- blank lines and empty parts count on neither side. Each such part is wrapped in its colour; a Japanese whose
-- parts do not line up is left as it is. → text
local function colourParts(ja, colors)
  local parts, filled = {}, {}
  for part in (ja .. "\n"):gmatch("(.-)\n") do
    parts[#parts + 1] = part
    if part ~= "" then filled[#filled + 1] = #parts end
  end
  if #filled ~= colors.n then return ja end
  for i, at in ipairs(filled) do
    if colors[i] then parts[at] = "|c" .. colors[i] .. parts[at] .. "|r" end
  end
  return table.concat(parts, "\n")
end
Render.colourParts = colourParts

-- Coloured runs of the English no argument carried ({ run, code }, from Tooltip.matchColoured): each run the
-- Japanese holds exactly once as a whole (no digit, "." or "," right before or after it, so "+1" is never part of
-- "+10") is wrapped in its colour; any other run is left as it is. Every place is found in the Japanese as written,
-- then the colours go in from the right, so one never lands inside another's code. → text
local function standsAlone(ja, at, stop)
  local before, after = ja:sub(at - 1, at - 1), ja:sub(stop + 1, stop + 1)
  return not before:find("[%d%.,]") and not after:find("[%d%.,]")
end
local function colourRuns(ja, runs)
  local places = {}
  for _, r in ipairs(runs) do
    local found, from = nil, 1
    while true do
      local at, stop = ja:find(r.run, from, true)
      if not at then break end
      if standsAlone(ja, at, stop) then
        if found then found = false break end
        found = { at = at, stop = stop, code = r.code }
      end
      from = at + 1
    end
    if found then places[#places + 1] = found end
  end
  table.sort(places, function(a, b) return a.at > b.at end)
  for i, p in ipairs(places) do
    local nextPlace = places[i - 1] -- the one to the right, already in
    if not nextPlace or p.stop < nextPlace.at then
      ja = ja:sub(1, p.at - 1) .. p.code .. ja:sub(p.at, p.stop) .. "|r" .. ja:sub(p.stop + 1)
    end
  end
  return ja
end
Render.colourRuns = colourRuns

-- Whether a record that shows its Japanese is a line a voice pack would read and that has no voice yet: its window
-- says so, on its banner or, where it has none, on a line above the text.
local function noVoice(rec)
  local voice = WFJ.Voice
  local m = rec.meta
  return voice ~= nil and type(voice.silent) == "function" and m ~= nil
    and voice.silent(rec.surface, rec.key, m.kind, m.id) == true
end

-- A run whose lines stand apart (an item's use line, its durability line, then its flavour text): the primary keeps
-- its Japanese's first `ctx.parts` paragraphs, and a companion with `ctx.from` shows the paragraphs from that one
-- on, on its own line. Empty paragraphs count on neither side. → the paragraphs from `from` to `to` (to the end
-- when nil), joined by line breaks
local function paragraphs(ja, from, to)
  local out, n = {}, 0
  for part in (ja .. "\n"):gmatch("(.-)\n") do
    if part ~= "" then
      n = n + 1
      if n >= from and (to == nil or n <= to) then out[#out + 1] = part end
    end
  end
  return table.concat(out, "\n")
end
Render.paragraphs = paragraphs

local function desiredOf(rec)
  local m = rec.meta or {}
  local action, payload = translator.resolve(m.area, m.kind, m.id, m.ctx)
  local inline = banners[rec.surface] == nil
  -- the names the policy layer wrote into this line in Japanese, and a name widget's own name: UI/Readings lays a
  -- name card on each. Kept on the record only while the Japanese shows.
  rec.names, rec.nameCard = nil, nil
  if action == "apply" then
    rec.names, rec.nameCard = payload.names, payload.name
    local prefix = (inline and payload.marker) and inlineMarker(rec, payload.marker) or ""
    if inline and noVoice(rec) then prefix = prefix .. inlineMarker(rec, "novoice") end
    local ja = payload.ja
    if m.ctx and m.ctx.parts then ja = paragraphs(ja, 1, m.ctx.parts) end
    if m.ctx and m.ctx.partColors then ja = colourParts(ja, m.ctx.partColors) end
    if m.ctx and m.ctx.runColours then ja = colourRuns(ja, m.ctx.runColours) end
    if m.ctx and m.ctx.tail then ja = ja .. m.ctx.tail end
    if m.ctx and m.ctx.head then ja = m.ctx.head .. ja end
    return prefix .. ja, WFJ.Font.bundled(rec.font), action, payload.marker
  elseif action == "none" and payload and payload.marker then
    -- A compact row (a quest list title, a tracker header or objective) never carries the missing marker:
    -- markers are messages at the top of a window, not a tag on every row; its window says it
    if payload.marker == "missing" and m.ctx and m.ctx.compact then return nil, nil, action, nil end
    if not inline then return nil, nil, action, payload.marker end
    return inlineMarker(rec, payload.marker) .. (rec.en or ""), WFJ.Font.bundled(rec.font), action, payload.marker
  end
  -- "leave" because English is what shows now (not because translation or the area is off): the fifth value
  return nil, nil, action, nil, action == "leave" and payload ~= nil and payload.english == true
end

-- → text, font, and the record's own action: "apply" only for a primary record that shows its Japanese
-- (a companion's BLANK is not a line of its own).
desired = function(rec)
  local ctx = rec.meta and rec.meta.ctx
  local follow = ctx and ctx.follow
  if follow then
    local primary = SS.get(rec.surface, follow)
    if primary and ctx.from then
      -- a line of its own in the run: the primary's paragraphs from `from` on, between its own head and tail
      local pm = primary.meta or {}
      local action, payload = translator.resolve(pm.area, pm.kind, pm.id, pm.ctx)
      local part = action == "apply" and paragraphs(payload.ja, ctx.from) or ""
      if part ~= "" then return (ctx.head or "") .. part .. (ctx.tail or ""), WFJ.Font.bundled(rec.font), "follow" end
    elseif primary then
      local _, _, action = desiredOf(primary)
      if action == "apply" then return Render.BLANK, nil, "follow" end
    end
    return nil
  end
  local text, font, action, _, english = desiredOf(rec)
  return text, font, action, english
end

-- The text and font the policy would show for an element that has no record: a widget the client only measures
-- with (the gossip ScrollBox's measure widgets) → text, font | nil (show the English as is). Writes nothing.
-- `ctx` (optional): as Render.show's (a UI template's `args`).
function Render.preview(surface, en, font, area, kind, id, ctx)
  if not translator or SS.secret(en) then return nil end
  local text, f, action = desired({ surface = surface, en = en, font = font,
    meta = { area = area, kind = kind, id = id, ctx = ctx } })
  return text, f, action
end

-- Refreshes the banner `surface` shares: the messages of every marker any primary record on those surfaces
-- resolves to ("missing" before "stale"), or hidden when there is none.
local function updateBanner(surface)
  local fs = banners[surface]
  if not fs then return end
  local seen, names = {}, {}
  for s, b in pairs(banners) do
    if b == fs then
      for _, rec in pairs(SS.records(s)) do
        local ctx = rec.meta and rec.meta.ctx
        if not (ctx and ctx.follow) then
          local _, _, action, marker = desiredOf(rec)
          if marker and not seen[marker] then seen[marker] = true; names[#names + 1] = marker end
          -- a line that shows its Japanese and that a voice pack would read, but has no voice yet
          if action == "apply" and not seen.novoice and noVoice(rec) then
            seen.novoice = true
            names[#names + 1] = "novoice"
          end
        end
      end
    end
  end
  if #names == 0 then
    fs:SetText("")
    fs:Hide()
    return
  end
  table.sort(names)
  for i, name in ipairs(names) do names[i] = WFJ.MARKER[name] end
  fs:SetText(table.concat(names, fs.markerSep or "  "))
  fs:Show()
end
Render.updateBanner = updateBanner

-- The word-reading box is an optional display on the hot path of seven surfaces: an error in it is counted
-- (/wfj debug) and never stops a surface from rendering.
Render.readingErrors = 0
local function readings(fn, rec)
  local V = WFJ.ReadingView
  if not V then return end
  local ok = pcall(V[fn], rec)
  if not ok then Render.readingErrors = Render.readingErrors + 1 end
end

-- Every Japanese line written is offered to Core/RecentLines (the fix window's list). Like the readings
-- above, a failure there is counted and never stops a surface from rendering.
Render.recentErrors = 0
-- Only a write the client asked for (Render.show) records the line; a refresh (the reveal key released, a setting
-- switched) re-writes every applied record in no particular order and would reorder the list and bring back lines
-- of windows closed long ago. A refresh records a record only the first time it applies it.
-- The same line written again with the same text within a second (a comparison tooltip the client rebuilds a few times
-- each refresh) is noted once: the note walks the fix window's list, and in game it was a fifth of a tooltip's time.
local NOTE_AGAIN = 1 -- seconds
local notedText, notedAt = {}, {} -- surface → { key → the text last noted, and when }
local function noteRecent(rec, text, fromShow)
  local R = WFJ.RecentLines
  if not R then return end
  if not fromShow and rec.recentNoted then return end
  rec.recentNoted = true
  local now = type(GetTime) == "function" and GetTime() or nil
  local texts, ats = notedText[rec.surface], notedAt[rec.surface]
  if not texts then
    texts, ats = {}, {}
    notedText[rec.surface], notedAt[rec.surface] = texts, ats
  end
  local m = rec.meta or {}
  -- the same line of the same entry: an equal Japanese of another item on the same row is a line of its own
  local noted = tostring(m.id) .. "\0" .. text
  if now ~= nil and texts[rec.key] == noted and ats[rec.key] and now - ats[rec.key] < NOTE_AGAIN then return end
  texts[rec.key], ats[rec.key] = noted, now
  local ok = pcall(R.note, m.kind, m.id, rec.surface, text, now)
  if not ok then Render.recentErrors = Render.recentErrors + 1 end
end

-- Brings one record in line with the policy. → whether a write happened, and the record's action when it did
local function sync(rec, fromShow)
  local text, font, action, english = desired(rec)
  if text == nil then
    pendingFonts[rec] = nil
    readings("detach", rec)
    local restored = SS.restore(rec.surface, rec.key)
    -- English first: the client's own line takes the English word cards (the Japanese ones come with the key)
    if english and WFJ.State.direction == "en" then readings("attachEnglish", rec) end
    return restored
  end
  if rec.applied == text and sameFont(rec.appliedFont, font) then
    pendingFonts[rec] = nil
    return false
  end
  local _, fontOk = SS.apply(rec.surface, rec.key, text, font)
  if action == "apply" then noteRecent(rec, text, fromShow) end
  -- a refused font lays the text out in another face: word rectangles wait for the font (retryFonts attaches)
  if fontOk ~= false then readings("attach", rec) end
  if fontOk == false then
    pendingFonts[rec] = font
  else
    pendingFonts[rec] = nil
  end
  if fontOk == false then
    Render.fontFailures = Render.fontFailures + 1
    local by = Render.fontFailureSurfaces[rec.surface]
    if not by then
      by = { n = 0, key = rec.key, size = font and font.size, flags = font and font.flags }
      Render.fontFailureSurfaces[rec.surface] = by
    end
    by.n = by.n + 1
  end
  return true, action
end

-- A record whose widget no longer shows what we last left there (our text when applied, the captured English when
-- not) was rewritten by the client without the surface hook firing, e.g. ItemRefTooltip reused for another link.
-- Refreshing it would write stale text back; it is dropped instead.
local function stale(rec)
  if not rec.fs or not rec.fs.GetText then return false end
  local current = rec.fs:GetText()
  if SS.secret(current) then return true end -- the client rewrote the widget with text the addon may not read
  if rec.applied ~= nil then return current ~= rec.applied end
  return current ~= rec.en
end

local function refit(rec)
  local ctx = rec.meta and rec.meta.ctx
  if ctx and ctx.refit then ctx.refit() end
end

-- Called by a surface with the API-returned English for one logical element.
-- ctx: { lines = {...} (tooltip align gate), nameScope = <the name line>, refit = function() tooltip:Show() end,
--        follow = <primary key>, live = <the API English> (quest surfaces: the live check),
--        args, compact = true for a row or fixed-size widget that never carries the missing marker,
--        tail = text the client wrote after a name (" 135/150", a coloured level range), put after the Japanese
--        byte for byte, head = the colour code the client wrote before a name, put before it byte for byte,
--        parts = how many paragraphs of its Japanese a primary keeps, from = the paragraph a companion shows its
--        own line from (with `follow`; see `paragraphs`) }
--        (all optional)
local function show(surface, key, fs, en, area, kind, id, ctx)
  -- Main guards each init step, so surfaces install their hooks even when Render.init failed. Asserting here would
  -- turn one load failure into an error on every hover and window open; nothing to render against renders nothing.
  if not translator then return false end
  -- a secret English (a unit tooltip line in combat) can be neither compared nor matched: the client's line stays
  if SS.secret(en) then
    SS.drop(surface, key)
    return false
  end
  -- a font the client keeps secret (seen on chat lines in a busy trade channel and on combat text): SetFont with it
  -- raises from addon code, so the line keeps its English
  local path, size, flags = fs:GetFont()
  if SS.secret(path) or SS.secret(size) or SS.secret(flags) then
    SS.drop(surface, key)
    return false
  end
  local rec = SS.capture(surface, key, fs, en, { area = area, kind = kind, id = id, ctx = ctx })
  if not rec then return false end
  local changed, action = sync(rec, true)
  if changed then refit(rec) end
  updateBanner(surface)
  -- Only a line the client just wrote and we now show in Japanese: a refresh (the reveal key released, a setting
  -- switched) goes through Render.refresh and never reaches here, so a listener such as UI/VoicePlayer never
  -- restarts a line the player already heard. Fired after the write and the banner, so a failing listener cannot
  -- leave the window half translated.
  if changed and action == "apply" then
    local m = rec.meta or {}
    pcall(WFJ.State.fire, "lineShown", surface, key, m.kind, m.id)
  end
  return changed
end

-- A record still showing our text whose font the client put back: a menu refresh sets each FontString to its default
-- font object and runs the initializers again with the text left as it was (blizzard_menu/menu.lua ReinitializeFrame,
-- compositor.lua:66-74), so the Japanese would sit in a face without its letters. → true when our face went back on
function Render.keepFont(surface, key)
  local rec = SS.get(surface, key)
  if not rec or rec.applied == nil or not rec.appliedFont or type(rec.fs.GetFont) ~= "function" then return false end
  local path = rec.fs:GetFont()
  if SS.secret(path) or path == nil or path == rec.appliedFont.path then return false end
  rec.appliedFont = nil
  return (sync(rec)) == true
end

-- The public entry: `show`, timed under its surface (Core/Perf).
function Render.show(surface, key, fs, en, area, kind, id, ctx)
  return WFJ.Perf.call(surface, show, surface, key, fs, en, area, kind, id, ctx)
end

-- Re-resolves every live record (one surface, or all). Returns the number of writes.
-- Records are snapshotted before syncing and each distinct `ctx.refit` runs ONCE after the surface's loop
-- (a surface may span several frames, e.g. the six tooltip frames): a refit (tooltip:Show()) may re-enter the
-- surface hook and add records, which must not happen mid-walk. The re-entrancy guard only stops our own echo;
-- if Show() makes the client rewrite lines in English, the surface's refit must carry an in-refit flag.
-- → the number of records whose font is refused and not yet applied (read-only, for /wfj debug)
function Render.pendingFonts()
  local n = 0
  for _ in pairs(pendingFonts) do n = n + 1 end
  return n
end

-- One pending record, for /wfj debug fonts (read-only) → rec | nil
function Render.pendingFontSample()
  return (next(pendingFonts))
end

-- Tries the refused fonts again (the bundled font file can load after the load-time labels are shown on a
-- fresh launch). A record the client has since rewritten is dropped, as refresh does. → the number still pending
function Render.retryFonts()
  -- Only the font is tried again: no policy resolve and no text write per try. A record whose text changed since (a
  -- State refresh re-synced it, or the client rewrote the widget) is no longer this retry's business.
  local n = 0
  for rec, font in pairs(pendingFonts) do
    local result = SS.get(rec.surface, rec.key) == rec and SS.applyFont(rec.surface, rec.key, font)
    if result == false then
      n = n + 1
    else
      pendingFonts[rec] = nil -- applied, or nothing left to retry (clearing a key during pairs is allowed)
      if result == true then readings("attach", rec) end -- the text is laid out in its font now
    end
  end
  return n
end

local function refresh(surface)
  if not translator then return 0 end
  local n = 0
  local function walk(s)
    local list = {}
    for _, rec in pairs(SS.records(s)) do list[#list + 1] = rec end
    local refits, seen = {}, {}
    -- One record at a time, each on its own: a widget the client refuses a write on (a font it will not take back)
    -- must not leave every line after it in the other language until a reload. The error is kept for the report.
    local function one(rec)
      if stale(rec) then
        readings("detach", rec)
        return SS.drop(rec.surface, rec.key) and true or false
      end
      if not sync(rec) then return false end
      local ctx = rec.meta and rec.meta.ctx
      local fn = ctx and ctx.refit
      if fn and not seen[fn] then seen[fn] = true; refits[#refits + 1] = fn end
      return true
    end
    for _, rec in ipairs(list) do
      local ok, wrote = pcall(one, rec)
      if not ok then
        if WFJ.ErrorLog then WFJ.ErrorLog.recordCaught(wrote) end
      elseif wrote then
        n = n + 1
      end
    end
    for _, fn in ipairs(refits) do
      local ok, err = pcall(fn)
      if not ok and WFJ.ErrorLog then WFJ.ErrorLog.recordCaught(err) end
    end
    updateBanner(s)
  end
  if surface then
    walk(surface)
  else
    local names = {}
    for s in pairs(SS.surfaces()) do names[#names + 1] = s end
    for _, s in ipairs(names) do walk(s) end
  end
  return n
end
-- Every open record again (the reveal key, a setting, the master switch), timed as "refresh" (Core/Perf).
function Render.refresh(surface)
  return WFJ.Perf.call("refresh", refresh, surface)
end

local function detachAll(surface)
  for _, rec in pairs(SS.records(surface)) do readings("detach", rec) end
end

-- A surface the client rebuilt with the same English it had before (a comparison tooltip is rebuilt a few times per
-- refresh): each record whose widget shows its English again gets its Japanese back, with no lookup and no match.
-- → lines written
function Render.reapply(surface)
  local n = 0
  for _, rec in pairs(SS.records(surface)) do
    if SS.rewrite(rec) then n = n + 1 end
  end
  return n
end

function Render.release(surface)
  detachAll(surface)
  notedText[surface], notedAt[surface] = nil, nil -- the window closed: its lines are noted afresh next time
  local n = SS.release(surface)
  updateBanner(surface)
  return n
end

-- Forgets a surface whose widgets the client may have rewritten since we captured them (see SurfaceState.drop).
function Render.forget(surface)
  detachAll(surface)
  local n = SS.dropAll(surface)
  updateBanner(surface)
  return n
end

-- Forgets a surface whose widgets now hold text the addon may not read (see SurfaceState.discard). Nothing is written.
function Render.discard(surface)
  detachAll(surface)
  local n = SS.discard(surface)
  updateBanner(surface)
  return n
end

WFJ.State.on("enabled", function() Render.refresh() end)
WFJ.State.on("area", function() Render.refresh() end)
WFJ.State.on("language", function() Render.refresh() end)
WFJ.State.on("names", function() Render.refresh() end) -- names switched between English and Japanese
WFJ.State.on("markers", function() Render.refresh() end)
WFJ.State.on("wordData", function() Render.refresh() end) -- the word data loaded: the words take their cards
-- a voice setting changed, or a voice pack loaded: the banners' "no voice yet" message may come or go
WFJ.State.on("voice", function() Render.refresh() end)
