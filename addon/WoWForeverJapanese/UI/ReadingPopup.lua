-- UI/ReadingPopup.lua: the word popup (ADR-039): the card UI/Readings shows in place of
-- its reading-only box when the hovered word carries a meaning (Core/Glosses) and `readings.glosses` is on.
--
--   倒して  たおして              the word (larger) and its reading
--   ← 倒す（たおす）              the dictionary form, only when it differs from the word
--   defeat (and then)            the word's meaning in this sentence, wrapped inside a fixed width
--
-- An English word's card (English first; Core/Readings.englishLookup makes its `card`):
--
--   defeat  /diˈfiːt/             the word and how it is said (left out when the table has no entry)
--   倒して　たおして              the Japanese word the line uses for it, and its reading
--   辞書形：倒す（たおす）        its dictionary form, only when it differs
--
-- Same strata and anchor as the reading box: bottom-centre above the word, clamped to the screen. It owns no data and
-- no hit testing: UI/Readings decides when it shows and hides.
local _, WFJ = ...
local Popup = {}
WFJ.ReadingPopup = Popup

-- UIParent is read through Compat.resolve (as UI/Readings does); this module declares no Compat surface.
local Compat = WFJ.Compat

Popup.WIDTH = 280 -- the card's width; the meaning wraps inside it. A head line (word + reading) wider than that
-- widens the card to fit it: a whole verb phrase is one word (減らしてやって欲しい)
local PAD = 10 -- inside the tooltip border
local GAP = 3

local frame, wordFs, readingFs, lemmaFs, meaningFs, hintFs

local function text(parent, size, r, g, b)
  -- a template font first, so SetText never meets a FontString without one if the bundled font is refused
  local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  WFJ.Font.set(fs, WFJ.Font.PATH, size, "")
  fs:SetTextColor(r, g, b)
  fs:SetJustifyH("LEFT")
  return fs
end

local function ensure()
  if frame then return frame end
  -- the game's own tooltip frame and border, so the card looks like the client's widgets [verified:
  -- TooltipBackdropTemplate, Blizzard_SharedXML/Shared/Tooltip/SharedTooltipTemplates.xml, Blizzard_SharedXML.toc:
  -- 160–161; the calendar's description field uses it]
  frame = CreateFrame("Frame", nil, Compat.resolve("UIParent"), "TooltipBackdropTemplate")
  frame:SetFrameStrata("TOOLTIP")
  -- verified on Forever: blizzard_menu/menu.lua:1567 calls SetClampedToScreen(true) on a frame
  frame:SetClampedToScreen(true)
  WFJ.ReadingView.solid(frame)
  wordFs = text(frame, 16, 1, 1, 1)
  readingFs = text(frame, 13, 1, 0.82, 0)
  lemmaFs = text(frame, 12, 0.72, 0.72, 0.72)
  meaningFs = text(frame, 12, 0.92, 0.92, 0.92)
  hintFs = text(frame, 11, 0.6, 0.6, 0.6)
  frame:Hide()
  return frame
end

-- No card: nothing about it could be measured. → nil
local function unshown()
  frame:Hide()
  frame.owner = nil
  return nil
end

-- The lines the card shows for `word` (a Core/Readings span: { word, reading }) and its gloss → head, reading,
-- dictionary form (nil when it is the word itself), meaning. Pure layout text, tested on its own.
function Popup.lines(word, gloss)
  if gloss.english then return Popup.englishLines(word, gloss) end
  local lemma
  -- the dictionary form laid out like the head line (word, then its reading) in softer colours of its own (pale
  -- blue word, muted gold reading), so it reads as the entry behind the word above (a bare
  -- "←" read as pointing at nothing)
  if gloss.lemma ~= word.word then
    lemma = "|cffbfd4f2" .. gloss.lemma .. "|r　|cffc9a65a" .. gloss.lemmaReading .. "|r"
  end
  -- a kana word is its own reading: shown once
  return word.word, word.reading ~= word.word and word.reading or "", lemma, gloss.meaning
end

-- The same four slots for an English word: the word, how it is said, the Japanese word with its reading, and the
-- dictionary form when the meaning row has one that differs ("" → the line is left out).
function Popup.englishLines(word, card)
  local ja = "|cffbfd4f2" .. card.ja .. "|r"
  if card.jaReading ~= card.ja then ja = ja .. "　|cffc9a65a" .. card.jaReading .. "|r" end
  local dictionary = ""
  local g = card.gloss and WFJ.Glosses and WFJ.Glosses.get(card.gloss)
  if g and g.lemma ~= card.ja then
    dictionary = "辞書形：" .. g.lemma
    if g.lemmaReading ~= g.lemma then dictionary = dictionary .. "（" .. g.lemmaReading .. "）" end
  end
  return word.word, card.ipa and ("/" .. card.ipa .. "/") or "", ja, dictionary
end

-- Shows the card for `word` above the point (x, y) of `anchor` (the cover frame, its BOTTOMLEFT origin). `hint`: an
-- optional grey line at the bottom (how to save the word, until the player has saved one).
function Popup.show(anchor, x, y, word, gloss, size, hint)
  local f = ensure()
  local head, reading, lemma, meaning = Popup.lines(word, gloss)
  local headSize = math.max((WFJ.Font.size(size) or 12) + 2, 14)
  -- measured while standing on UIParent: where the card last stood (a chat line's cover, say) may by now hold a secret,
  -- and a card anchored to one measures secret too (Core/Compat.measure). A size still secret shows no card.
  f:ClearAllPoints()
  f:SetPoint("CENTER", Compat.resolve("UIParent"), "CENTER")
  WFJ.Font.set(wordFs, WFJ.Font.PATH, headSize, "")
  wordFs:SetText(head)
  readingFs:SetText(reading)
  wordFs:ClearAllPoints()
  wordFs:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -PAD)
  readingFs:ClearAllPoints()
  readingFs:SetPoint("LEFT", wordFs, "RIGHT", 8, 0)
  local headHeight, headWidth = Compat.measure(wordFs, "GetStringHeight"), Compat.measure(wordFs, "GetStringWidth")
  local readingWidth = Compat.measure(readingFs, "GetStringWidth")
  if not (headHeight and headWidth and readingWidth) then return unshown() end
  local height = PAD + headHeight
  local below = wordFs
  local width = math.max(Popup.WIDTH, 2 * PAD + headWidth + 8 + readingWidth)
  if lemma then
    -- an English word's second line is its Japanese word: the thing looked for, so a size up
    WFJ.Font.set(lemmaFs, WFJ.Font.PATH, gloss.english and 14 or 12, "")
    lemmaFs:SetText(lemma)
    lemmaFs:ClearAllPoints()
    lemmaFs:SetPoint("TOPLEFT", below, "BOTTOMLEFT", 0, -GAP)
    lemmaFs:Show()
    local h, w = Compat.measure(lemmaFs, "GetStringHeight"), Compat.measure(lemmaFs, "GetStringWidth")
    if not (h and w) then return unshown() end
    height = height + GAP + h
    width = math.max(width, 2 * PAD + w)
    below = lemmaFs
  else
    lemmaFs:SetText("")
    lemmaFs:Hide()
  end
  meaningFs:SetWidth(width - 2 * PAD)
  meaningFs:SetText(meaning)
  meaningFs:ClearAllPoints()
  meaningFs:SetPoint("TOPLEFT", below, "BOTTOMLEFT", 0, -GAP - 2)
  if meaning ~= "" then
    meaningFs:Show()
    local h = Compat.measure(meaningFs, "GetStringHeight")
    if not h then return unshown() end
    height = height + GAP + 2 + h
  else
    meaningFs:Hide() -- an English word whose Japanese word is already its dictionary form
  end
  height = height + PAD
  if hint then
    hintFs:SetWidth(width - 2 * PAD)
    hintFs:SetText(hint)
    hintFs:ClearAllPoints()
    hintFs:SetPoint("TOPLEFT", meaningFs, "BOTTOMLEFT", 0, -GAP - 2)
    hintFs:Show()
    local h = Compat.measure(hintFs, "GetStringHeight")
    if not h then return unshown() end
    height = height + GAP + 2 + h
  else
    hintFs:Hide()
  end
  f:SetSize(width, height)
  if WFJ.ReadingView and WFJ.ReadingView.reparent then WFJ.ReadingView.reparent(f, anchor) end
  f:ClearAllPoints()
  f:SetPoint("BOTTOM", anchor, "BOTTOMLEFT", x, y)
  f.owner = anchor
  f:Show()
  return f
end

function Popup.hide(owner)
  if frame and (owner == nil or frame.owner == owner) then
    frame:Hide()
    frame.owner = nil
  end
end

function Popup.frame() return frame end
