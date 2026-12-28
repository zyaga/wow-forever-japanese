-- UI/VoicePanel.lua: the voice panel (ADR-063). While a voiced line plays it shows the speaker's head
-- (UI/VoicePanelHead), the NPC's name and title as the client showed them, and the line's Japanese a sentence at a
-- time in step with the audio, with word cards (UI/VoicePanelText); the lines waiting their turn, each one clickable;
-- and previous / next sentence, pause / resume, play again, whole text and close.
--   * It draws only: UI/VoicePlayer decides what plays and fires State "voiceQueue" on every change; the panel reads
--     VoicePlayer.state().
--   * Its look is one of four (UI/VoicePanelLooks) from the Panel size and Panel style settings; Off hides it.
--   * Never while translation or voice is off. The reveal key does not hide it: it shows the line's English.
--   * Built on the first voiced line, so without a voice pack no frame exists.
--   * The NPC's name and title show their Japanese while names are on and Japanese is showing (Core/Names; the
--     panel is the addon's own frame, so they are written straight in, in the bundled face). Only a line with a
--     creature behind it (item.speaker): a player who offers a quest keeps the name they carry, and a book's name
--     stays as written.
--   * The panel follows forever-vo's talking-head panel in its design, and its faction parchment choice is adapted
--     from forever-vo's ForeverVO/UI/TalkingHead.lua (MIT License; see ATTRIBUTION.md).
local _, WFJ = ...
local Panel = {}
WFJ.VoicePanel = Panel

local Compat = WFJ.Compat
local Q = WFJ.VoiceQueue
local LOOKS = WFJ.VoicePanelLooks
local Head = WFJ.VoicePanelHead
local Text = WFJ.VoicePanelText

local FADE_DELAY = 3 -- seconds after the last line before the panel fades
local FADE_TIME = 0.6
local TICK = 0.1
local BUTTON = 28 -- the icons have wide transparent margins: smaller reads as a dot (the window button's size)
local ARROW = 20 -- the sentence arrows' gold arrow, drawn at this size in the middle of a button of the row's size
local CLOSE = 26 -- the client's close button at this size matches the row
local QUEUE_ROW = 15 -- a waiting-list row's height
local QUEUE_MAX = 6 -- rows the waiting list shows; the rest are counted in its header
local LABEL_SIZE = 11
-- the panel's own words, Japanese like the other tool windows, English while the reveal key is held or translation
-- is off (addon interface text, not game text)
local WORDS = {
  upNext = { "Up next (click to play)", "次に読む（クリックで再生）" },
  more = { "Up next (click to play), %d more", "次に読む（クリックで再生）ほか%d件" },
  pause = { "Pause", "一時停止" }, resume = { "Resume", "再開" },
  back = { "Play the sentence before", "前の文を再生" }, on = { "Play the next sentence", "次の文を再生" },
  replay = { "Play again from the start", "最初から再生" }, whole = { "Show the whole text", "全文を表示" },
  ["questframe.detail"] = { "Quest", "クエスト" }, ["questframe.progress"] = { "Progress", "途中経過" },
  ["questframe.reward"] = { "Turn-in", "完了" }, ["questframe.greeting"] = { "Greeting", "あいさつ" },
  gossip = { "Greeting", "あいさつ" }, itemtext = { "Book", "本" },
  ["dialogueui.detail"] = { "Quest", "クエスト" }, ["dialogueui.progress"] = { "Progress", "途中経過" },
  ["dialogueui.reward"] = { "Turn-in", "完了" }, ["dialogueui.greeting"] = { "Greeting", "あいさつ" },
  ["dialogueui.gossip"] = { "Greeting", "あいさつ" }, ["dialogueui.book"] = { "Book", "本" },
}
local ICON = {
  pause = "Interface\\TimeManager\\PauseButton",
  play = "Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up",
  replay = "Interface\\TimeManager\\ResetButton",
  back = "Interface\\MoneyFrame\\Arrow-Left-Up", -- the client's small gold arrows (MoneyFrame); the page arrow is play
  on = "Interface\\MoneyFrame\\Arrow-Right-Up",
  book = "Interface\\Spellbook\\Spellbook-Icon", -- the book icon of the client's book window (itemtextframe.xml)
  hilight = "Interface\\Buttons\\UI-Common-MouseHilight",
}

local f -- the panel frame
local displayed -- the queue item on screen
local pages, starts, segs = {}, {}, {} -- the displayed line's pages (UI/VoicePanelText.paginate)
local pageShown -- the page on screen
local english = false -- the panel shows the line's English (the reveal key is down)
local fadeAt, fadeFrom -- the idle fade: when it starts, and when it started
local fadeCount = 0 -- the timing trace numbers each fade it logs
local redraw = false -- a look changed: lay the displayed line out again

local function now()
  local t = Compat.resolve("GetTime")
  return type(t) == "function" and t() or 0
end

local function look() return f and f.lookNow or LOOKS[Q.opt.look] or LOOKS[1] end

local function hidden()
  return not Q.opt.on or not WFJ.State.enabled or not WFJ.Settings.get("voice.enabled")
end

local function revealed()
  return WFJ.State.showsEnglish() and true or false
end

-- The speaker's name and title as the panel shows them: the Japanese while names are on, Japanese is showing and an
-- NPC says the line; the client's English otherwise. A name with no Japanese stays as the client showed it.
local function showWho(item)
  local ja = WFJ.State.names and not revealed() and item.speaker ~= nil and WFJ.Names ~= nil
  local title = item.title
  local name, nameJa = WFJ.VoicePanelText.speakerName(item, revealed())
  if ja and type(title) == "string" then title = WFJ.Names.of(title) or title end
  f.name:SetText(name or "")
  f.title:SetText(title and ("<" .. title:gsub("^<", ""):gsub(">$", "") .. ">") or "")
  local L = look()
  for _, pair in ipairs({ { f.name, nameJa, L.nameFont }, { f.title, title ~= item.title, L.titleFont } }) do
    local object = Compat.resolve(pair[3])
    if pair[2] then WFJ.Font.bundle(pair[1], object) else WFJ.Font.restore(pair[1], object) end
  end
end

local function word(key, ...)
  local w = WORDS[key]
  if not w then return "" end
  local text = (WFJ.State.enabled and not revealed()) and w[2] or w[1]
  return select("#", ...) > 0 and text:format(...) or text
end

-- ── Text ─────────────────────────────────────────────────────────────────

-- ── Word marks ─────────────────────────────────────────────────────────────
-- A line whose pack carries its timing (Core/Voice format 3: every part of the shipped Japanese with the moment it is
-- spoken) turns its pages when their first word is spoken and marks what is being said with a soft tint (not the
-- gold of the word under the mouse). The mark takes a word card's whole word when what is said is part of one, so
-- what lights up is what pointing at it shows; particles, endings and names light as the parts the recording has.
-- The parts are found in the text as the window showed it, in order, so a filled-in name never shifts them.
local MARK = { 1, 0.95, 0.8, 0.16 } -- a look without its own markColor (UI/VoicePanelLooks)
local timed, cards, timedFor -- the displayed line's spoken parts { first, last, t } and its word-card words
local markTex = {}
local markOn -- the part marked now ("page:first:last"), so a frame with nothing new draws nothing

local function timedWords(item, marks)
  if timedFor == item then return timed end
  timedFor, timed, cards = item, nil, nil
  local shipped = type(marks) == "string" and type(item.ja) == "string" and WFJ.Lookup.get(item.kind, item.id)
  if not (shipped and type(shipped.ja) == "string") then return nil end
  local player = WFJ.player and WFJ.player() or {}
  timed = Text.timedParts(item.ja, shipped.ja, marks, function(piece)
    return (WFJ.Placeholders.expand(piece, player))
  end)
  if timed then
    -- the spoken words are marked whole from the word data: a voiced line asks for it while a word feature is on
    -- (ADR-119)
    if WFJ.State then WFJ.State.fire("wordsWanted", "voice") end
    cards = WFJ.Readings.lookup(item.kind, item.id, item.ja) or {}
  end
  return timed
end

local function pageOf(pos)
  for i, seg in ipairs(segs) do
    for _, sg in ipairs(seg) do
      if pos >= sg.from and pos <= sg.from + sg.len - 1 then return i, pos + sg.at - sg.from end
    end
  end
  return nil
end

-- → the line's timed parts and how far into it the voice is, when the displayed line is the one playing and has
-- timing
local function lineClock()
  if not (displayed and WFJ.VoicePlayer.playing() == displayed.key and Q.current() == displayed) then return nil end
  local t, marks, floor = WFJ.VoicePlayer.timing()
  local words = t and timedWords(displayed, marks)
  if not words then return nil end
  return words, t, floor
end

-- The part spoken now, or, when the line was played from a chosen sentence and its first word is still ahead, that
-- first word: the sentence chosen shows at once, never the one before it.
local function spokenNow(words, t, floor)
  local w = Text.spokenAt(words, t)
  if floor and (not w or w.t < floor) then
    for _, p in ipairs(words) do
      if p.t >= floor then return p end
    end
  end
  return w
end

local markPart -- the part the mark was last drawn for: a frame where it has not changed draws nothing

local function hideMark()
  if markOn == nil and markPart == nil then return end
  for _, t in ipairs(markTex) do t:Hide() end
  markOn, markPart = nil, nil
end

local function drawMark()
  local words, t, floor = lineClock()
  local w = words and not english and Text.spokenAt(words, t)
  if w and floor and w.t < floor then w = nil end -- before the chosen sentence's first word: nothing is marked yet
  if not w then return hideMark() end
  if w == markPart and markOn and markOn:match("^(%d+):") == tostring(pageShown) then return end
  markPart = w
  local uFirst, uLast = Text.unitOf(w, cards)
  local page, first = pageOf(uFirst)
  local lastPage, last = pageOf(uLast)
  if page ~= pageShown or lastPage ~= page or not first or not last then return hideMark() end
  local key = page .. ":" .. first .. ":" .. last
  if key == markOn then return end
  hideMark()
  markOn = key -- set before measuring: a span the guard refuses is not asked again every frame
  local areas = WFJ.ReadingView.spanAreas(f.text, pages[page], first, last, "voicepanel mark")
  for i, a in ipairs(areas or {}) do
    local tex = markTex[i]
    if not tex then
      tex = f:CreateTexture(nil, "BORDER")
      markTex[i] = tex
    end
    local c = look().markColor or MARK
    tex:SetColorTexture(c[1], c[2], c[3], c[4])
    tex:ClearAllPoints()
    tex:SetPoint("BOTTOMLEFT", f.text, "BOTTOMLEFT", a.left, a.bottom)
    tex:SetSize(math.max(a.width, 1), math.max(a.height, 1))
    tex:Show()
  end
end

local function showPage(i)
  if not displayed then return end
  pageShown = i
  hideMark()
  if revealed() then
    english = true
    return Text.showEnglish(f.text, displayed)
  end
  english = false
  local page = pages[i] or ""
  Text.showPage(f.text, displayed, page, Text.pageSpans(displayed, segs[i], page))
end

-- the page the audio is on now: the page of the word spoken last when the line has times, else the estimate
local function audioPage(st)
  local words, t, floor = lineClock()
  if words then
    local w = spokenNow(words, t, floor)
    if not w then return 1 end
    return pageOf(w.first) or pageShown or 1 -- a part on no page keeps the page shown
  end
  -- a line with its timing never guesses: until the timing reads, the page stays where it is
  if st.item and st.item.sentences and st.item.sentences.marks then return nil end
  if not (st.playing and st.startedAt and st.seconds and st.seconds > 0) then return nil end
  local share = (now() - st.startedAt) / st.seconds
  local want = 1
  for i = 1, #starts do if share >= starts[i] then want = i end end
  return want
end

-- ── Layout ───────────────────────────────────────────────────────────────

-- name, title and text start right of the head, or at the edge without one
local function placeText(withHead)
  local L = look()
  f.name:ClearAllPoints()
  f.name:SetPoint("TOPLEFT", f, "TOPLEFT", withHead and L.textLeft or L.textLeftNoHead, L.nameTop)
  f.title:ClearAllPoints()
  f.title:SetPoint("TOPLEFT", f.name, "BOTTOMLEFT", 1, -2)
  f.text:ClearAllPoints()
  local under = L.title and f.title or f.name
  -- width from two anchors, no bottom anchor: the box is as tall as its text. Word positions are measured from the
  -- bottom of the text (CalculateScreenAreaFromCharacterSpan), so a box stretched below the text put every word card
  -- and highlight under its word. The look's line limit keeps a long sentence inside the panel.
  f.text:SetPoint("TOPLEFT", under, "BOTTOMLEFT", L.title and -1 or 0, -5)
  f.text:SetPoint("RIGHT", f, "RIGHT", L.textRight, 0)
end

-- The player's faction kit (TalkingHeads-Alliance / -Horde), else Neutral. → kit, or nil when the client has none
local function factionKit()
  local T = Compat.resolve("C_Texture")
  local exists = type(T) == "table" and T.GetAtlasExists
  if type(exists) ~= "function" then return nil end
  local factionOf = Compat.resolve("UnitFactionGroup")
  local faction = type(factionOf) == "function" and factionOf("player") or nil
  for _, kit in ipairs({ "TalkingHeads-" .. (faction or "Neutral"), "TalkingHeads-Neutral" }) do
    if exists(kit .. "-TextBackground") then return kit end
  end
  return nil
end

-- The chosen look with its faction kit filled in; the dark look of the same size when the client has no kit.
local function resolveLook()
  local L = LOOKS[Q.opt.look] or LOOKS[1]
  if not L.kit then return L end
  local kit = factionKit()
  if not kit then return L.bg.crop and LOOKS[3] or LOOKS[1] end
  return setmetatable({
    bg = { atlas = L.bg.atlas:format(kit), atlasSize = L.bg.atlasSize, crop = L.bg.crop },
    ring = L.ring and { atlas = L.ring.atlas:format(kit), x = L.ring.x, y = L.ring.y } or nil,
    portraitBg = L.portraitBg and { atlas = L.portraitBg.atlas:format(kit) } or nil,
    nameColor = L.kitNameColor[kit] or L.nameColor,
  }, { __index = L })
end

-- An atlas's part only (`crop`: left, right, top, bottom as shares of the atlas), stretched to the panel: the strip
-- takes the parchment's plain middle so its decorated edges are not squashed. → true when cropped
local function cropAtlas(tex, atlas, crop)
  local T = Compat.resolve("C_Texture")
  local info = type(T) == "table" and type(T.GetAtlasInfo) == "function" and T.GetAtlasInfo(atlas) or nil
  local file = info and (info.file or info.filename)
  if not file then return false end
  local du, dv = info.rightTexCoord - info.leftTexCoord, info.bottomTexCoord - info.topTexCoord
  tex:SetTexture(file)
  tex:SetTexCoord(info.leftTexCoord + du * crop[1], info.leftTexCoord + du * crop[2],
    info.topTexCoord + dv * crop[3], info.topTexCoord + dv * crop[4])
  return true
end

local function applyLook()
  local L = resolveLook()
  f.lookNow = L
  f:SetSize(L.width, L.height)
  local bg = f.bg
  bg:ClearAllPoints()
  bg:SetTexCoord(0, 1, 0, 1)
  if L.bg.atlas and L.bg.crop and cropAtlas(bg, L.bg.atlas, L.bg.crop) then
    bg:SetAllPoints(f)
  elseif L.bg.atlas then
    bg:SetAtlas(L.bg.atlas, L.bg.atlasSize and true or false)
    if L.bg.atlasSize then bg:SetPoint("CENTER") else bg:SetAllPoints(f) end
  else
    bg:SetColorTexture(L.bg.color[1], L.bg.color[2], L.bg.color[3], L.bg.color[4])
    bg:SetAllPoints(f)
  end
  f.border:SetShown(L.bg.border and true or false)
  Head.applyLook(f.head, L, f)
  f.name:SetFontObject(L.nameFont)
  f.name:SetTextColor(L.nameColor[1], L.nameColor[2], L.nameColor[3])
  f.title:SetFontObject(L.titleFont)
  f.title:SetTextColor(L.titleColor[1], L.titleColor[2], L.titleColor[3])
  f.title:SetShown(L.title)
  WFJ.Font.set(f.text, WFJ.Font.PATH, L.textSize, "")
  f.text:SetTextColor(L.textColor[1], L.textColor[2], L.textColor[3])
  for _, fs in ipairs({ f.name, f.title, f.text }) do
    if L.shadow then fs:SetShadowColor(0, 0, 0, 1); fs:SetShadowOffset(1, -1) else fs:SetShadowOffset(0, 0) end
  end
  f.text:SetMaxLines(L.maxLines or 4)
  f.text:SetSpacing(2)
  placeText(f.head.shown ~= false and Q.opt.head)
end

-- bottom centre, where the client puts its own talking head, until the player drags it
local function place()
  f:ClearAllPoints()
  local p = Q.opt.point
  if type(p) == "table" and p[1] then
    f:SetPoint(p[1], Compat.resolve("UIParent"), p[2], p[3], p[4])
  else
    f:SetPoint("BOTTOM", Compat.resolve("UIParent"), "BOTTOM", 0, 96)
  end
end

-- ── Controls and the waiting list ────────────────────────────────────────

local tipFrame -- the panel's own tooltip, so its line can take the bundled face (the game's has no Japanese glyphs)
local function tip(owner, text)
  if not tipFrame then
    tipFrame = CreateFrame("GameTooltip", "WFJVoicePanelTip", Compat.resolve("UIParent"), "GameTooltipTemplate")
    Panel.relift() -- made while the panel is lifted: lifted with it
  end
  tipFrame:SetOwner(owner, "ANCHOR_TOP")
  tipFrame:SetText(text, 1, 1, 1)
  local line = Compat.resolve("WFJVoicePanelTipTextLeft1")
  if type(line) == "table" then WFJ.Font.set(line, WFJ.Font.PATH, 13, "") end
  tipFrame:Show()
end

local function hideTip()
  if tipFrame then tipFrame:Hide() end
end

local function control(texture, tooltip, onClick, size)
  local b = CreateFrame("Button", nil, f)
  b:SetSize(BUTTON, BUTTON)
  if size then -- a small icon stays its own size in the middle of the button, not stretched to it
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetTexture(texture)
    b.icon:SetSize(size, size)
    b.icon:SetPoint("CENTER")
    -- the mouse brightens the arrow itself: the square highlight around a small icon reads as a box
    local glow = b:CreateTexture(nil, "HIGHLIGHT")
    glow:SetTexture(texture)
    glow:SetBlendMode("ADD")
    glow:SetSize(size, size)
    glow:SetPoint("CENTER")
  else
    b:SetNormalTexture(texture)
    b:SetHighlightTexture(ICON.hilight, "ADD")
  end
  b:SetScript("OnClick", onClick)
  b:SetScript("OnEnter", function(self) tip(self, type(tooltip) == "function" and tooltip() or tooltip) end)
  b:SetScript("OnLeave", hideTip)
  return b
end

-- every control's alpha in one place (on show and on each tick), so no other call flashes a hidden button
local function applyControls()
  local a = (Q.opt.buttons == "always" or Compat.measure(f, "IsMouseOver")) and 1 or 0
  for _, b in ipairs(f.controls) do b:SetAlpha(a) end
end

-- a waiting line's speaker is named as the panel names the one speaking
local function lineLabel(item)
  local name = WFJ.VoicePanelText.speakerName(item, revealed())
  return ("%s  ·  %s"):format(name or "?", word(item.surface))
end

-- The lines waiting their turn, above the panel, while there are any: each row plays its line now.
local function updateQueue(st)
  local box, n = f.box, #st.waiting
  if n == 0 then
    box:Hide()
    return
  end
  box.header:SetText(n > QUEUE_MAX and word("more", n - QUEUE_MAX) or word("upNext"))
  local shown = math.min(n, QUEUE_MAX)
  local widest = Compat.measure(box.header, "GetStringWidth") or 0
  for i = 1, math.max(#box.rows, shown) do
    local row = box.rows[i]
    if not row and i <= shown then
      row = CreateFrame("Button", nil, box)
      row:SetHeight(QUEUE_ROW)
      row:SetPoint("TOPLEFT", box, "TOPLEFT", 6, -20 - (i - 1) * QUEUE_ROW)
      row:SetPoint("RIGHT", box, "RIGHT", -6, 0)
      row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      WFJ.Font.set(row.text, WFJ.Font.PATH, LABEL_SIZE, "")
      row.text:SetPoint("LEFT", row, "LEFT", 4, 0)
      row.text:SetJustifyH("LEFT")
      -- a faint gold band under the mouse, like the word cards' tint (the buttons' round glow smears across a row)
      local band = row:CreateTexture(nil, "HIGHLIGHT")
      band:SetAllPoints(row)
      band:SetColorTexture(1, 0.82, 0, 0.15)
      row:SetScript("OnClick", function(self) if self.key then WFJ.VoicePlayer.playWaiting(self.key) end end)
      box.rows[i] = row
    end
    if row then
      local it = i <= shown and st.waiting[i] or nil
      row.key = it and it.key or nil
      row.text:SetText(it and lineLabel(it) or "")
      row:SetShown(it ~= nil)
      if it then widest = math.max(widest, Compat.measure(row.text, "GetStringWidth") or 0) end
    end
  end
  box:SetSize(math.ceil(widest) + 22, 26 + shown * QUEUE_ROW)
  box:Show()
end

-- ── Show, hide, fade ─────────────────────────────────────────────────────

-- the window buttons follow the panel's visibility (UI/VoicePlayer shows them only while it is away)
local function buttonsFollow()
  local P = WFJ.VoicePlayer
  if P and P.refreshButtons then pcall(P.refreshButtons) end
end

local function hidePanel()
  if not f then return end
  Text.hideWhole()
  Text.detach()
  Head.setTalking(f.head, false)
  local was = f:IsShown()
  f:Hide()
  f.box:Hide()
  displayed, fadeAt, fadeFrom = nil, nil, nil
  if was then buttonsFollow() end
end

-- The sentence arrows, for a line in sentences: back only after its first sentence, on only before its last (the
-- voice moves on between queue changes, so each tick asks again)
local function showArrows(st)
  local shown = st.item or st.last
  local n = shown and shown.sentences and #shown.sentences or 0
  local at = st.sentence
  local back, on = n > 1 and at ~= nil and at > 1, n > 1 and at ~= nil and at < n
  local steps = n > 1
  if back == f.back:IsShown() and on == f.on:IsShown() and steps == f.stepsRoom then return end
  f.back:SetShown(back)
  f.on:SetShown(on)
  -- a line in sentences keeps the next arrow's room even while it is hidden, so pause and the arrows never move;
  -- a line with no sentences has pause straight beside play again
  f.stepsRoom = steps
  f.pause:ClearAllPoints()
  f.pause:SetPoint("RIGHT", steps and f.on or f.replay, "LEFT", -2, 0)
end

local function onTick(self, elapsed)
  if displayed then pcall(drawMark) end
  self.since = (self.since or 0) + elapsed
  if self.since < TICK then return end
  self.since = 0
  applyControls()
  local st = WFJ.VoicePlayer.state()
  showArrows(st)
  if revealed() ~= english then -- the reveal key went down or up: the panel and the whole text follow
    if displayed then showWho(displayed) end
    showPage(audioPage(st) or pageShown or 1)
    Text.refreshWhole(displayed, look(), english)
  end
  local want = not english and #pages > 1 and audioPage(st)
  if want and want ~= pageShown then showPage(want) end
  -- the mouse on the panel or its whole-text window open holds it: the fade waits until the player has left both
  -- for the delay, and coming back mid-fade brings it back whole
  if fadeAt and (Compat.measure(self, "IsMouseOver") or Text.wholeShown()) then
    fadeAt, fadeFrom = now() + FADE_DELAY, nil
  end
  if fadeAt and now() >= fadeAt then
    fadeFrom = fadeFrom or now()
    local left = 1 - (now() - fadeFrom) / FADE_TIME
    if left <= 0 then return hidePanel() end
    self:SetAlpha(left)
  end
end

-- Another addon's window that fades the whole interface (UIParent) out while it is open (Dialogue UI) has the panel
-- taken out from under UIParent for that time, at UIParent's scale, so it shows whole: under the faded UIParent only
-- its 3D head would still draw (a model ignores its parent's alpha). Its tooltip goes with it.
local lifted = false
local function placeLifted()
  local ui = Compat.resolve("UIParent")
  for _, frame in ipairs({ f, tipFrame }) do
    if frame then
      if lifted then
        frame:SetParent(nil)
        frame:SetScale(ui and ui.GetScale and ui:GetScale() or 1)
      else
        frame:SetParent(ui)
        frame:SetScale(1)
      end
    end
  end
  if f then f:SetFrameStrata("HIGH") end
  if tipFrame then tipFrame:SetFrameStrata("TOOLTIP") end
end

-- the panel and its tooltip placed again for the lift as it stands (a tooltip made while lifted)
function Panel.relift()
  if lifted then placeLifted() end
end

function Panel.lift(on)
  on = on and true or false
  if on == lifted then return end
  lifted = on
  placeLifted()
end

-- → whether the panel is on screen (UI/VoicePlayer shows the window's own button only while it is not): on screen,
-- not only shown, as another addon may hide the whole interface (UIParent) while its own window is open
function Panel.visible()
  return f ~= nil and f:IsVisible()
end

function Panel.update()
  if not f then return end
  local st = WFJ.VoicePlayer.state()
  local item = st.item or (displayed and st.last == displayed and displayed) or nil
  if hidden() or not item then return hidePanel() end
  if item ~= displayed or redraw then
    redraw = false
    displayed = item
    showWho(item)
    pages, starts, segs = Text.paginate(item.ja, look().pageChars)
    Head.load(f.head, item, Q.opt.head, placeText)
    showPage(1)
    Text.refreshWhole(item, look(), revealed())
  end
  if st.item then
    -- playing or paused: never faded (a paused line is there to be read)
    fadeAt, fadeFrom = nil, nil
  elseif not fadeAt and Q.opt.idle == "fade" then
    -- the line ended and nothing waits: the panel fades
    fadeAt = now() + FADE_DELAY
    if WFJ.Diag then
      fadeCount = fadeCount + 1
      pcall(WFJ.Diag.log, "voicetime", ("fade armed %s #%d"):format(tostring(item.key), fadeCount), { at = now() })
    end
    showPage(#pages) -- ended: its last sentence (paused, the page stays where the voice was)
  end
  Head.setTalking(f.head, st.playing)
  updateQueue(st)
  f.pause:SetNormalTexture(st.playing and ICON.pause or ICON.play)
  showArrows(st)
  if not fadeFrom then f:SetAlpha(1) end -- mid-fade, the tick owns the alpha
  applyControls()
  local was = f:IsShown()
  f:Show()
  if not was then buttonsFollow() end
end

-- Locked, the panel lets clicks through to the world under it (it still senses the mouse for its controls and the
-- fade); unlocked, a left-drag moves it. [verified: forever 1.60.1.70245 simplescriptregionapidocumentation.lua:631
-- (SetMouseClickEnabled)]
local function applyLock()
  if f.SetMouseClickEnabled then f:SetMouseClickEnabled(not Q.opt.locked) end
end

local function relayout()
  if not f then return end
  applyLook()
  applyLock()
  if displayed then
    Head.reset(f.head)
    redraw = true
    Panel.update()
  end
end

-- ── Build ────────────────────────────────────────────────────────────────

local function build()
  f = CreateFrame("Button", "WFJVoicePanel", Compat.resolve("UIParent"))
  f:SetFrameStrata("HIGH")
  if lifted then placeLifted() end
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self) if not Q.opt.locked then self:StartMoving() end end)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = Compat.measure(self, "GetPoint", 1)
    if p then Q.opt.point = { p, rp, x, y } end
  end)
  f:SetScript("OnUpdate", onTick)
  f:Hide()

  f.bg = f:CreateTexture(nil, "BACKGROUND")
  f.border = CreateFrame("Frame", nil, f, "BackdropTemplate")
  f.border:SetAllPoints(f)
  if f.border.SetBackdrop then
    f.border:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14 })
    f.border:SetBackdropBorderColor(0.45, 0.32, 0.18, 1)
  end
  f.head = Head.build(f)

  f.name = f:CreateFontString(nil, "ARTWORK")
  f.name:SetJustifyH("LEFT")
  f.name:SetMaxLines(1)
  f.title = f:CreateFontString(nil, "ARTWORK")
  f.title:SetJustifyH("LEFT")
  f.text = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight") -- a template font first, then the bundled face
  f.text:SetJustifyH("LEFT")
  f.text:SetJustifyV("TOP")
  f.text:SetWordWrap(true)
  if f.text.SetNonSpaceWrap then f.text:SetNonSpaceWrap(true) end -- Japanese has no spaces to wrap at

  f.box = CreateFrame("Frame", nil, f, "TooltipBackdropTemplate")
  f.box:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 0, 2)
  f.box.rows = {}
  f.box.header = f.box:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  WFJ.Font.set(f.box.header, WFJ.Font.PATH, LABEL_SIZE, "")
  f.box.header:SetPoint("TOPLEFT", f.box, "TOPLEFT", 10, -7)
  f.box:Hide()

  local P = WFJ.VoicePlayer
  f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  f.close:SetSize(CLOSE, CLOSE)
  f.close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -6, -6)
  f.close:SetScript("OnClick", function() P.clear() end)
  -- the book sits inside the replay button's gold frame (the frame's dark inside hides the icon's own black square
  -- and its centre dot), so it matches the other controls
  f.textButton = control(ICON.replay, function() return word("whole") end, function()
    Text.openWhole(f, displayed, look(), revealed())
  end)
  local book = f.textButton:CreateTexture(nil, "OVERLAY")
  book:SetTexture(ICON.book)
  book:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  book:SetSize(BUTTON * 0.5, BUTTON * 0.5)
  book:SetPoint("CENTER", f.textButton, "CENTER", 0, 0)
  f.textButton:SetPoint("RIGHT", f.close, "LEFT", -2, 0)
  f.replay = control(ICON.replay, function() return word("replay") end, function() P.replay() end)
  f.replay:SetPoint("RIGHT", f.textButton, "LEFT", -2, 0)
  f.on = control(ICON.on, function() return word("on") end, function() P.step(1) end, ARROW)
  f.on:SetPoint("RIGHT", f.replay, "LEFT", -2, 0)
  f.pause = control(ICON.pause, function()
    local st = P.state()
    return word(st.playing and "pause" or st.item and "resume" or "replay") -- ended: a click plays the line again
  end, function() P.togglePause() end)
  f.pause:SetPoint("RIGHT", f.on, "LEFT", -2, 0)
  f.back = control(ICON.back, function() return word("back") end, function() P.step(-1) end, ARROW)
  f.back:SetPoint("RIGHT", f.pause, "LEFT", -2, 0)
  f.controls = { f.back, f.pause, f.on, f.replay, f.textButton, f.close }

  applyLook()
  applyLock()
  place()
end

-- ── /wfj panel, key bindings, init ───────────────────────────────────────

-- `/wfj panel reset`: back to the bottom centre. `words`: the command's words after "panel"; `say(fmt, ...)` prints.
function Panel.command(words, say)
  local sub = words[1] and words[1]:lower()
  if sub ~= "reset" then return say("panel: /wfj panel reset puts the voice panel back at the bottom centre") end
  Q.opt.point = nil
  if f then place() end
  say("voice panel: back at the bottom centre")
end

function WFJ_VoicePause() WFJ.VoicePlayer.togglePause() end
function WFJ_VoiceReplay() WFJ.VoicePlayer.replay() end

local function update() pcall(Panel.update) end -- a panel error never stops the other listeners of an event

-- Called by Main after VoicePlayer. Every listener is guarded: they share events ("enabled", "language", "voice")
-- with UI/Render, which must run whatever happens here.
function Panel.init()
  local wasOn = Q.opt.on
  WFJ.State.on("voiceQueue", function()
    if not Q.opt.on then return end
    if not f and WFJ.VoicePlayer.state().item then pcall(build) end
    update()
  end)
  WFJ.State.on("enabled", update)
  -- the word data came after the line was read: its words are read again
  WFJ.State.on("wordData", function() timedFor = nil; Text.forget(); update() end)
  WFJ.State.on("language", update)
  WFJ.State.on("voice", update)
  WFJ.State.on("names", function()
    if f and displayed then pcall(showWho, displayed) end
  end)
  -- a choice on the settings page (voice.panel.*): redraw; switching Panel size to Off ends the line and hides the
  -- panel (only that change: other settings changed while it is Off leave a line playing alone)
  WFJ.State.on("voicePanel", function()
    local on = Q.opt.on
    if not on then
      if wasOn then pcall(WFJ.VoicePlayer.stop) end
      wasOn = false
      return pcall(hidePanel)
    end
    wasOn = true
    pcall(relayout)
  end)
  return true
end
