-- The word-reading box (ADR-036): the crash guard, word location, where it attaches and the setting.
local H = require("tests.lua.spec.helpers")
local Stub = require("tests.lua.spec.wow_stub")

local FILES = { "Core/Const.lua", "Core/Data.lua", "Core/Readings.lua", "Core/State.lua", "Core/Settings.lua",
  "Core/Modifier.lua", "Core/Translator.lua", "Core/SurfaceState.lua", "Core/Compat.lua", "UI/Font.lua",
  "UI/Readings.lua", "UI/Render.lua" }

local JA = "御機嫌よう、{name}。私はConservator Ilthalaine。少しの生き物たちを狩り、数を減らしてほしい。"
-- word, reading, meaning number (false when the word carries none)
local WORDS = { "御機嫌よう", "ごきげんよう", false, "私", "わたし", false, "少し", "すこし", false, "生き物", "いきもの", 7,
  "狩り", "かり", false, "数", "かず", false, "減らして", "へらして", false }
local PACKED = "御機嫌よう=ごきげんよう 私=わたし 少し=すこし 生き物=いきもの=7 狩り=かり 数=かず 減らして=へらして"

local function isBoundary(text, i)
  if i == #text + 1 then return true end
  local c = text:byte(i)
  return c ~= nil and (c < 0x80 or c >= 0xC0)
end

-- A FontString whose span call behaves like the client's: a split character or an escape sequence is fatal (the
-- client exits; here: error), anything else returns one area per call.
local function spanFontString(text)
  local fs = Stub.fontString(text, "F.ttf", 14, "")
  fs.spanCalls = 0
  function fs:CalculateScreenAreaFromCharacterSpan(a, b)
    self.spanCalls = self.spanCalls + 1
    local t = self.text
    if t:find("|", 1, true) then error("CRASH: escape sequence") end
    if not isBoundary(t, a) or not isBoundary(t, b) or b <= a then error(("CRASH: span %d..%d"):format(a, b)) end
    return { { left = a, bottom = 0, width = b - a, height = 14 } }
  end
  function fs:GetParent() return self.parentFrame end
  return fs
end

-- The frame methods UI/Readings uses that the shared stub does not carry.
local function extendFrames()
  local create = _G.CreateFrame
  _G.CreateFrame = function(...)
    local f = create(...)
    function f:SetAllPoints(target) self.allPoints = target or true end
    function f:GetParent() return self.parent end
    function f:SetParent(p) self.parent = p end
    function f:IsMouseOver() return self.mouseOver == true end
    function f:SetMouseMotionEnabled(v) self.motion = v end
    function f:SetPropagateMouseMotion(v) self.propagate = v end
    function f:SetMouseClickEnabled(v) self.clicks = v end
    function f:SetPropagateMouseClicks(v) self.propagateClicks = v end
    function f:SetFrameStrata(s) self.strata = s end
    function f:ClearAllPoints() self.point = nil end
    function f:SetShown(v) if v then self:Show() else self:Hide() end end
    function f.GetLeft() return 100 end
    function f.GetBottom() return 200 end
    function f.GetEffectiveScale() return 1 end
    local createTexture = f.CreateTexture
    function f:CreateTexture(...)
      local t = createTexture(self, ...)
      function t.SetAllPoints() end
      function t.ClearAllPoints(tx) tx.point = nil end
      function t.Show(tx) tx.shown = true end
      function t.Hide(tx) tx.shown = false end
      return t
    end
    local createFontString = f.CreateFontString
    function f:CreateFontString(...)
      local fs = createFontString(self, ...)
      function fs.GetStringWidth() return 40 end
      function fs.GetStringHeight() return 12 end
      return fs
    end
    return f
  end
end

describe("Readings", function()
  local WFJ, R, S, V

  before_each(function()
    Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
    extendFrames()
    _G.UIParent = CreateFrame("Frame", "UIParent")
    _G.GetCursorPosition = function() return Stub.cursor[1], Stub.cursor[2] end
    Stub.cursor = { 0, 0 }
    WFJ = H.loadChunks(FILES)
    WFJ.Compat.init(function(name) return _G[name] end)
    WFJ.Data.add("reading", { ["quest:456"] = { description = PACKED }, ["gossip:g1"] = { text = "私=わたし" },
      ["ui:QUEST_REWARDS"] = { text = "報酬=ほうしゅう" }, ["book:bk1"] = { text = "悪魔=あくま 鎧=よろい" } })
    R, S, V = WFJ.Render, WFJ.Settings, WFJ.ReadingView
    S.load(nil, 1, {})
    local DATA = { ["quest.description"] = { [456] = { ja = JA:gsub("{name}", "Reyn"), status = "." } },
      gossip = { g1 = { ja = "私は元気だ。", status = "." } }, ["quest.title"] = { [456] = { ja = "題", status = "." } },
      ui = { QUEST_REWARDS = { ja = "報酬", status = "." }, CLASS_LABEL = { ja = "ドルイドの道", status = "." } },
      book = { bk1 = { ja = "この悪魔の鎧は古い。", status = "." },
        bk2 = { ja = "<HTML><BODY><P>悪魔の鎧</P></BODY></HTML>", status = "." } } }
    R.init(WFJ.Translator.new({
      enabled = function() return WFJ.State.enabled end,
      areaEnabled = WFJ.State.areaEnabled,
      showsEnglish = WFJ.Modifier.english,
      lookup = function(kind, id) return DATA[kind] and DATA[kind][id] end,
      marker = function() return false end,
    }))
  end)

  after_each(function() _G.UIParent, _G.GetCursorPosition = nil, nil end)

  local function questFs()
    local fs = spanFontString("Greetings, Reyn.")
    fs.parentFrame = CreateFrame("Frame")
    return fs
  end

  -- A cover is a table that holds its frame (the frame carries no field): the tests read both through one view,
  -- the cover's state first, then its frame.
  local function coverOf(fs)
    for _, fr in ipairs(Stub.frames) do
      if fr.allPoints == fs then
        local state = WFJ.ReadingView.coverAt(fs)
        return setmetatable({ frame = fr }, { __index = function(_, k)
          local v = state and state[k]
          if v ~= nil then return v end
          return fr[k]
        end, __newindex = function(_, k, v)
          if state then state[k] = v else fr[k] = v end
        end })
      end
    end
    return nil
  end

  -- ── word location ────────────────────────────────────────────────

  describe("Core/Readings (pure)", function()
    it("finds the words in order in the text on screen, with the name substituted", function()
      local ns = { Data = { reading = { ["quest:456"] = { description = PACKED } } } }
      H.loadPure("Core/Readings.lua", nil, ns)
      local text = JA:gsub("{name}", "Reyn")
      local spans = ns.Readings.lookup("quest.description", 456, text)
      assert.are.equal(7, #spans)
      for i, sp in ipairs(spans) do assert.are.equal(WORDS[3 * i - 2], text:sub(sp.first, sp.last)) end
      assert.are.equal("すこし", spans[3].reading)
    end)

    it("a word the text does not hold is skipped; the rest are still found", function()
      local ns = { Data = { reading = { ["quest:456"] = { description = PACKED } } } }
      H.loadPure("Core/Readings.lua", nil, ns)
      local text = JA:gsub("{name}", "Reyn"):gsub("少し", "たくさん")
      local spans = ns.Readings.lookup("quest.description", 456, text)
      assert.are.equal(6, #spans)
      assert.are.equal("生き物", text:sub(spans[3].first, spans[3].last))
    end)

    it("a row holding a later part of the line finds every word of that part, a word repeated earlier included",
      function()
        -- item 262890: the tooltip shows the description over two rows, and 依頼 stands in both parts
        local packed = "封筒=ふうとう 依頼=いらい 職人=しょくにん 配送中=はいそうちゅう 未処理=みしょり 製作=せいさく 依頼=いらい"
          .. " 目的=もくてき"
        local ns = { Data = { reading = { ["item:262890"] = { description = packed } } } }
        H.loadPure("Core/Readings.lua", nil, ns)
        local second = "\"配送中に横取りされた、未処理の製作依頼です。目的を果たす。\""
        local spans = ns.Readings.lookup("item.description", 262890, second)
        local found = {}
        for _, sp in ipairs(spans) do found[#found + 1] = second:sub(sp.first, sp.last) end
        assert.are.same({ "配送中", "未処理", "製作", "依頼", "目的" }, found)
        local first = "封筒の依頼は職人向けです。"
        local whole = {}
        for _, sp in ipairs(ns.Readings.lookup("item.description", 262890, first)) do
          whole[#whole + 1] = first:sub(sp.first, sp.last)
        end
        assert.are.same({ "封筒", "依頼", "職人" }, whole)
      end)

    it("the packed row parses back to the word list", function()
      local ns = { Data = { reading = { ["quest:456"] = { description = PACKED } } } }
      H.loadPure("Core/Readings.lua", nil, ns)
      assert.are.same(WORDS, ns.Readings.words("quest.description", 456))
    end)

    it("no row, another field, or an unknown kind → nil", function()
      local ns = { Data = { reading = { ["quest:456"] = { description = PACKED } } } }
      H.loadPure("Core/Readings.lua", nil, ns)
      assert.is_nil(ns.Readings.lookup("quest.title", 456, "x"))
      assert.is_nil(ns.Readings.lookup("quest.description", 457, "x"))
      assert.is_nil(ns.Readings.lookup("item.description", 456, "x")) -- no item row
      assert.is_nil(ns.Readings.lookup("area", 456, "x"))
      assert.is_nil(ns.Readings.lookup("item.name", 456, "x"))
      assert.is_nil(ns.Readings.words("gossip", nil))
    end)

    it("tooltip text: an item's description and a spell's description and aura have rows of their own", function()
      local ns = { Data = { reading = {
        ["item:6948"] = { description = "場所=ばしょ=7 戻ります=もどります=8" },
        ["spell:10"] = { description = "氷=こおり=1", aura = "受けます=うけます=2" },
      } } }
      H.loadPure("Core/Readings.lua", nil, ns)
      local text = "ホームに設定した場所へ戻ります。"
      local spans = ns.Readings.lookup("item.description", 6948, text)
      assert.are.equal(2, #spans)
      assert.are.equal("場所", text:sub(spans[1].first, spans[1].last))
      assert.are.equal(8, spans[2].gloss)
      assert.are.equal("こおり", ns.Readings.lookup("spell.description", 10, "氷の破片")[1].reading)
      assert.are.equal("うけます", ns.Readings.lookup("spell.aura", 10, "ダメージを受けます。")[1].reading)
      -- a field the type does not have finds nothing
      assert.is_nil(ns.Readings.lookup("item.aura", 6948, text))
      assert.is_nil(ns.Readings.lookup("spell.title", 10, "氷"))
    end)
  end)

  -- ── the crash guard ──────────────────────────────────────────────

  describe("the crash guard", function()
    it("never calls the client with a split character, a bad range or an escape sequence", function()
      local text = "自然界のバランス"
      local fs = spanFontString(text)
      local cases = {
        { 2, 3 }, -- inside 自 (3 bytes)
        { 1, 1 }, -- right end 2 would split 自
        { 4, 2 }, -- right before left
        { 0, 3 }, -- left out of range
        { 1, #text + 1 }, -- right past the end
      }
      for _, c in ipairs(cases) do
        assert.has_no.errors(function() assert.is_nil((V.spanAreas(fs, text, c[1], c[2]))) end)
      end
      assert.are.equal(0, fs.spanCalls)
      assert.are.equal(#cases, V.refused)
      assert.is_string(V.refusedAt)
      local esc = "|cffffd100自然|r界"
      fs.text = esc
      assert.has_no.errors(function() assert.is_nil((V.spanAreas(fs, esc, 11, 16))) end)
      assert.are.equal(0, fs.spanCalls)
      -- a chat line's indices count its escape sequences (the client's own text selection counts them so there):
      -- through the chat line's own entry point the span goes through, and a span that splits a character is
      -- refused all the same. The chat line here exits only on a split character or a bad range, as the client
      -- does for one.
      local chat = Stub.fontString(esc, "F.ttf", 14, "")
      chat.spanCalls = 0
      function chat:CalculateScreenAreaFromCharacterSpan(a, b)
        self.spanCalls = self.spanCalls + 1
        if not isBoundary(self.text, a) or not isBoundary(self.text, b) or b <= a then error("CRASH") end
        return { { left = a, bottom = 0, width = b - a, height = 14 } }
      end
      assert.is_nil((V.spanAreas(chat, esc, 11, 16, "chat")))
      -- no caller can switch the check off
      assert.is_nil((V.spanAreas(chat, esc, 11, 16, "chat", true)))
      assert.are.equal(0, chat.spanCalls)
      assert.is_table((V.chatSpanAreas(chat, esc, 11, 16)))
      assert.are.equal(1, chat.spanCalls)
      assert.has_no.errors(function() assert.is_nil((V.chatSpanAreas(chat, esc, 12, 16))) end)
      assert.are.equal(1, chat.spanCalls)
    end)

    it("calls the client for every whole word of a line (bytes, right end exclusive)", function()
      local text = JA:gsub("{name}", "Reyn")
      local fs = spanFontString(text)
      local spans = WFJ.Readings.lookup("quest.description", 456, text)
      for _, sp in ipairs(spans) do
        local areas
        assert.has_no.errors(function() areas = V.spanAreas(fs, text, sp.first, sp.last) end)
        assert.are.equal(sp.first, areas[1].left)
        assert.are.equal(sp.last + 1 - sp.first, areas[1].width)
      end
      assert.are.equal(#spans, fs.spanCalls)
    end)
  end)

  -- ── where it attaches ────────────────────────────────────────────

  describe("attach / detach through Render", function()
    it("a cover is never a child of a layout frame: it sits one level up and follows the text's parent", function()
      -- a layout frame reads fields off every child and sizes itself around the shown ones
      local window, section = CreateFrame("Frame"), CreateFrame("Frame")
      section.parent = window
      function section.IsLayoutFrame() return true end
      function section.GetFrameLevel() return 5 end
      function section.IsVisible(f) return f.shown and window.shown end -- shown, and its window shown
      window:Show(); section:Show()
      local fs = spanFontString("Greetings, Reyn.")
      fs.parentFrame = section
      R.show("questframe.detail", "description", fs, fs:GetText(), "quests", "quest.description", 456)
      local cover = coverOf(fs)
      assert.is_table(cover)
      assert.are.equal(window, cover.frame:GetParent())
      assert.are.equal(fs, cover.frame.allPoints) -- still laid over the text
      assert.is_true(cover.frame:IsShown())
      for key in pairs({ ignoreInLayout = true, layoutIndex = true, spans = true, text = true, fs = true }) do
        assert.is_nil(rawget(cover.frame, key)) -- no field the client's layout looks for, and none of the cover's own
      end
      section:Hide() -- the cover is no longer under the section, so it hides and shows with it by hook
      assert.is_false(cover.frame:IsShown())
      section:Show()
      assert.is_true(cover.frame:IsShown())
      -- the setting switched while the section is out of sight: the cover stays hidden until the section shows
      section:Hide()
      V.setEnabled(false); V.setEnabled(true)
      assert.is_false(cover.frame:IsShown())
      section:Show()
      assert.is_true(cover.frame:IsShown())
      -- a section inside a hidden window is shown but not visible: a line laid again there keeps its cover hidden
      window:Hide()
      V.attach(WFJ.SurfaceState.get("questframe.detail", "description"))
      assert.is_false(cover.frame:IsShown())
    end)

    it("a cover whose text is under a plain parent stays that parent's child", function()
      local fs = questFs()
      R.show("questframe.detail", "description", fs, fs:GetText(), "quests", "quest.description", 456)
      assert.are.equal(fs.parentFrame, coverOf(fs).frame:GetParent())
    end)

    it("attaches after an apply on a quest prose surface and shows the whole reading under the mouse", function()
      local fs = questFs()
      R.show("questframe.detail", "description", fs, fs:GetText(), "quests", "quest.description", 456)
      local cover = coverOf(fs)
      assert.is_table(cover)
      assert.is_true(cover:IsShown())
      assert.is_true(cover.motion)
      -- a click goes to whatever is under the text (a search box behind its placeholder, a clickable row)
      assert.are.same({ false, true }, { cover.clicks, cover.propagateClicks })
      -- the mouse over 少し: cover origin (100, 200); areas are x = first byte .. right, y = 0..14
      local text = fs:GetText()
      local s, e = text:find("少し", 1, true)
      Stub.cursor = { 100 + s + 1, 205 }
      cover.scripts.OnEnter(cover)
      assert.is_function(cover.scripts.OnUpdate)
      cover.scripts.OnUpdate(cover, 0.01)
      local box
      for _, f in ipairs(Stub.frames) do if f.strata == "TOOLTIP" then box = f end end
      assert.is_true(box:IsShown())
      local label
      for _, c in ipairs(box.children) do if c.GetText then label = c end end
      assert.are.equal("すこし", label:GetText())
      -- BOTTOM of the box at the middle of the word's top edge, 2 px up, relative to the cover's BOTTOMLEFT
      assert.are.same({ "BOTTOM", cover.frame, "BOTTOMLEFT", s + (e + 1 - s) / 2, 0 + 14 + 2 }, box.point)
      -- off every word: hidden
      Stub.cursor = { 100 + #text + 50, 205 }
      cover.scripts.OnUpdate(cover, 0.01)
      assert.is_false(box:IsShown())
      cover.scripts.OnLeave(cover)
      assert.is_nil(cover.scripts.OnUpdate)
    end)

    describe("names the addon wrote in Japanese", function()
      local NAME = { ja = "コンサベーター・イルサレイン", english = "Conservator Ilthalaine",
        reading = "こんさべーたー・いるされいん" }
      local saves

      -- the policy layer as Main builds it while names are on: the name inside the line, and a name on its own
      before_each(function()
        local line = JA:gsub("{name}", "Reyn")
        R.init(WFJ.Translator.new({
          enabled = function() return WFJ.State.enabled end,
          areaEnabled = WFJ.State.areaEnabled,
          showsEnglish = WFJ.Modifier.english,
          lookup = function(kind, id)
            return kind == "quest.description" and id == 456 and { ja = line, status = "." } or nil
          end,
          marker = function() return false end,
          names = function(ja) return (ja:gsub(NAME.english, NAME.ja)), { NAME } end,
          name = function(english) if english == NAME.english then return NAME.ja, NAME.reading end end,
        }))
        saves = 0
        WFJ.WordSave = { choice = function() return "click" end, hint = function() return "hint" end,
          release = function() saves = saves + 1 end }
      end)
      after_each(function() WFJ.WordSave = nil end)

      local function boxLabel()
        local box
        for _, f in ipairs(Stub.frames) do if f.strata == "TOOLTIP" then box = f end end
        if not box or not box:IsShown() then return nil end
        for _, c in ipairs(box.children) do if c.GetText then return c:GetText() end end
      end

      local function hover(cover, fs, word)
        local s = fs:GetText():find(word, 1, true)
        Stub.cursor = { 100 + s + 1, 205 }
        cover.scripts.OnEnter(cover)
        cover.scripts.OnUpdate(cover, 0.01)
      end

      it("a name inside a quest line shows its reading under the mouse; the line's own words still do",
      function()
        local fs = questFs()
        R.show("questframe.detail", "description", fs, fs:GetText(), "quests", "quest.description", 456)
        assert.is_truthy(fs:GetText():find(NAME.ja, 1, true))
        local cover = coverOf(fs)
        hover(cover, fs, NAME.ja)
        assert.are.equal(NAME.reading, boxLabel())
        assert.is_true(cover.hovered.name)
        assert.are.equal(NAME.english, cover.hovered.card.meaning)
        hover(cover, fs, "少し")
        assert.are.equal("すこし", boxLabel())
      end)

      it("the save click on a name saves nothing; on a word of the line it still saves", function()
        local fs = questFs()
        R.show("questframe.detail", "description", fs, fs:GetText(), "quests", "quest.description", 456)
        local cover = coverOf(fs)
        local down = false
        _G.IsMouseButtonDown = function() return down end
        finally(function() _G.IsMouseButtonDown = nil end)
        local function click(word)
          hover(cover, fs, word)
          down = true; cover.scripts.OnUpdate(cover, 0.01)
          down = false; cover.scripts.OnUpdate(cover, 0.01)
        end
        click(NAME.ja)
        assert.are.equal(0, saves)
        click("少し")
        assert.are.equal(1, saves)
      end)

      it("a name inside a window label takes its card, with or without a word list for the label", function()
        R.init(WFJ.Translator.new({
          enabled = function() return WFJ.State.enabled end,
          areaEnabled = WFJ.State.areaEnabled,
          showsEnglish = WFJ.Modifier.english,
          lookup = function(kind, id)
            return kind == "ui" and id == "VISIT" and { ja = NAME.english .. "を訪ねよう", status = "." } or nil
          end,
          marker = function() return false end,
          names = function(ja) return (ja:gsub(NAME.english, NAME.ja)), { NAME } end,
        }))
        local fs = questFs()
        R.show("character", "ui.visit", fs, "Visit " .. NAME.english, "ui", "ui", "VISIT")
        assert.are.equal(NAME.ja .. "を訪ねよう", fs:GetText())
        local cover = coverOf(fs)
        assert.is_table(cover)
        hover(cover, fs, NAME.ja)
        assert.are.equal(NAME.reading, boxLabel())
      end)

      it("a widget that holds only a name takes its card in a window, and none on a tooltip", function()
        local fs = questFs()
        R.show("merchant", "ui.title", fs, NAME.english, "ui", "name", NAME.english)
        assert.are.equal(NAME.ja, fs:GetText())
        local cover = coverOf(fs)
        assert.is_table(cover)
        hover(cover, fs, NAME.ja)
        assert.are.equal(NAME.reading, boxLabel())
        local tip = questFs()
        R.show("tooltip.GameTooltip", "name.L1", tip, NAME.english, "items", "name", NAME.english)
        assert.are.equal(NAME.ja, tip:GetText())
        assert.is_nil(coverOf(tip))
      end)
    end)

    it("in combat a line with no cover yet gets none (the propagate call is protected); out of combat it does",
    function()
      local fs = questFs()
      Stub.combat = true
      R.show("questframe.detail", "description", fs, fs:GetText(), "quests", "quest.description", 456)
      assert.is_nil(coverOf(fs))
      Stub.combat = false
      Stub.keys.alt = true; WFJ.Modifier.refresh()
      Stub.keys.alt = false; WFJ.Modifier.refresh()
      assert.is_true(coverOf(fs).propagate)
    end)

    it("the modifier (English) detaches; letting go attaches again", function()
      local fs = questFs()
      R.show("questframe.detail", "description", fs, fs:GetText(), "quests", "quest.description", 456)
      local cover = coverOf(fs)
      Stub.keys.alt = true; WFJ.Modifier.refresh()
      assert.are.equal("Greetings, Reyn.", fs:GetText())
      assert.is_false(cover:IsShown())
      Stub.keys.alt = false; WFJ.Modifier.refresh()
      assert.is_true(cover:IsShown())
    end)

    -- ── English first ──────────────────────────────────────────────
    local function englishFirst()
      WFJ.Data.add("english", { ["quest:456"] = { description = "greetings=1" } })
      S.set("direction", "en")
    end

    it("English first leaves the client's line alone and lays English cards on it", function()
      englishFirst()
      local fs = questFs()
      R.show("questframe.detail", "description", fs, fs:GetText(), "quests", "quest.description", 456)
      assert.are.equal("Greetings, Reyn.", fs:GetText())
      local cover = coverOf(fs)
      assert.is_true(cover:IsShown())
      assert.are.equal("Greetings, Reyn.", cover.text)
      Stub.cursor = { 100 + 3, 205 } -- over "Greetings"
      cover.scripts.OnEnter(cover)
      cover.scripts.OnUpdate(cover, 0.01)
      local box
      for _, f in ipairs(Stub.frames) do if f.strata == "TOOLTIP" then box = f end end
      local label
      for _, c in ipairs(box.children) do if c.GetText then label = c end end
      assert.are.equal("御機嫌よう（ごきげんよう）", label:GetText())
      Stub.cursor = { 100 + 13, 205 } -- over "Reyn": a name gets no card
      cover.scripts.OnUpdate(cover, 0.01)
      assert.is_false(box:IsShown())
    end)

    it("the key swaps the English cards for the Japanese ones and back, twenty times, on one cover", function()
      englishFirst()
      local fs = questFs()
      R.show("questframe.detail", "description", fs, fs:GetText(), "quests", "quest.description", 456)
      local cover = coverOf(fs)
      local ja = JA:gsub("{name}", "Reyn")
      for _ = 1, 20 do
        Stub.keys.alt = true; WFJ.Modifier.refresh()
        assert.are.equal(ja, fs:GetText())
        assert.are.same({ ja, "御機嫌よう", true }, { cover.text, cover.spans[1].word, cover:IsShown() })
        Stub.keys.alt = false; WFJ.Modifier.refresh()
        assert.are.equal("Greetings, Reyn.", fs:GetText())
        assert.are.same({ "Greetings, Reyn.", "Greetings", true }, { cover.text, cover.spans[1].word, cover:IsShown() })
      end
      local covers = 0
      for _, f in ipairs(Stub.frames) do if f.allPoints == fs then covers = covers + 1 end end
      assert.are.equal(1, covers)
    end)

    it("changing the direction re-renders a line that is on screen, both ways", function()
      WFJ.Data.add("english", { ["quest:456"] = { description = "greetings=1" } })
      local fs = questFs()
      R.show("questframe.detail", "description", fs, fs:GetText(), "quests", "quest.description", 456)
      local ja = JA:gsub("{name}", "Reyn")
      assert.are.equal(ja, fs:GetText())
      S.set("direction", "en")
      assert.are.equal("Greetings, Reyn.", fs:GetText())
      assert.are.equal("Greetings", coverOf(fs).spans[1].word)
      S.set("direction", "ja")
      assert.are.equal(ja, fs:GetText())
      assert.are.equal("御機嫌よう", coverOf(fs).spans[1].word)
    end)

    it("English first lays no cover on a line with an escape sequence, a line with no listed word, or with cards off",
    function()
      englishFirst()
      local fs = questFs()
      fs:SetText("|cffffd100Greetings|r, Reyn.")
      R.show("questframe.detail", "description", fs, fs:GetText(), "quests", "quest.description", 456)
      assert.is_nil(coverOf(fs))
      assert.are.equal(0, fs.spanCalls)
      local other = questFs()
      other:SetText("Reyn, hello.")
      R.show("questframe.reward", "description", other, other:GetText(), "quests", "quest.description", 456)
      assert.is_nil(coverOf(other))
      S.set("readings.enabled", false)
      local third = questFs()
      R.show("questframe.progress", "description", third, third:GetText(), "quests", "quest.description", 456)
      assert.is_false(coverOf(third):IsShown())
    end)

    it("Japanese first with translation off lays no English cards", function()
      WFJ.Data.add("english", { ["quest:456"] = { description = "greetings=1" } })
      S.set("enabled", false)
      local fs = questFs()
      R.show("questframe.detail", "description", fs, fs:GetText(), "quests", "quest.description", 456)
      assert.is_nil(coverOf(fs))
    end)

    it("release and forget detach", function()
      local fs = questFs()
      R.show("questframe.detail", "description", fs, fs:GetText(), "quests", "quest.description", 456)
      R.release("questframe.detail")
      assert.is_false(coverOf(fs):IsShown())
      R.show("questframe.detail", "description", fs, fs:GetText(), "quests", "quest.description", 456)
      assert.is_true(coverOf(fs):IsShown())
      R.forget("questframe.detail")
      assert.is_false(coverOf(fs):IsShown())
    end)

    it("a tooltip, a list row, a gossip option or a widget without the span call gets no cover", function()
      local fs = questFs()
      R.show("tooltip.item", "desc", fs, fs:GetText(), "quests", "quest.description", 456)
      R.show("tracker", "title", questFs(), "x", "quests", "quest.description", 456)
      local opt = spanFontString("Hello")
      opt.parentFrame = CreateFrame("Frame")
      R.show("gossip", "option.1", opt, "Hello", "gossip", "gossip", "g1")
      local plain = Stub.fontString("Greetings, Reyn.")
      R.show("questframe.detail", "description", plain, "Greetings, Reyn.", "quests", "quest.description", 456)
      assert.is_nil(coverOf(fs)); assert.is_nil(coverOf(opt)); assert.is_nil(coverOf(plain))
      assert.are.equal(0, V.attached)
    end)

    -- ── ADR-044: book / letter pages, drawn in UI/ItemText's own FontString ──────────────────────
    -- A page adapter as UI/ItemText's: plain text goes to its FontString (spanRegion), HTML stays in the SimpleHTML.
    local function pageAdapter(en)
      local fs = spanFontString("")
      fs.parentFrame = CreateFrame("Frame")
      local page = { logical = en, html = en, fs = fs }
      function page:GetText() return self.logical end
      function page:SetText(t)
        self.logical = t
        if t ~= en and not t:find("<HTML", 1, true) then
          fs:SetText(t); self.html = ""
        else
          fs:SetText(""); self.html = t
        end
      end
      function page.GetFont() return fs:GetFont() end
      function page.SetFont(_, ...) return fs:SetFont(...) end
      function page:spanRegion() return self.fs end
      return page, fs
    end

    it("English first: a page adapter that draws the client's English in its FontString takes English cards there",
      function()
        WFJ.Data.add("english", { ["book:bk1"] = { text = "armor=2 demon=1" } })
        local en = "This demon armor is old."
        local page, fs = pageAdapter(en)
        function page:englishRegion() -- as UI/ItemText's: draws the page there when it shows the client's English
          if self.logical ~= en then return nil end
          fs:SetText(en); self.html = ""
          return fs
        end
        S.set("direction", "en")
        R.show("itemtext", "page", page, page:GetText(), "books", "book", "bk1")
        local cover = coverOf(fs)
        assert.is_true(cover:IsShown())
        assert.are.same({ en, "demon", "armor" }, { cover.text, cover.spans[1].word, cover.spans[2].word })
        assert.are.equal("悪魔（あくま）", cover.spans[1].reading)
        Stub.keys.alt = true; WFJ.Modifier.refresh() -- the Japanese page, with its own cards
        assert.are.equal("悪魔", cover.spans[1].word)
        Stub.keys.alt = false; WFJ.Modifier.refresh()
        assert.are.equal("demon", cover.spans[1].word)
        -- an adapter with no way to draw the English there takes none
        local other, otherFs = pageAdapter(en)
        R.show("itemtext", "other", other, other:GetText(), "books", "book", "bk1")
        assert.is_nil(coverOf(otherFs))
      end)

    it("a plain-text Japanese book page takes a cover on the adapter's FontString; English detaches it",
      function()
        local page, fs = pageAdapter("These demon plates are old.")
        R.show("itemtext", "page", page, page:GetText(), "books", "book", "bk1")
        assert.are.equal("この悪魔の鎧は古い。", fs:GetText())
        local cover = coverOf(fs)
        assert.is_table(cover)
        assert.is_true(cover:IsShown())
        assert.are.equal(2, #cover.spans)
        assert.are.equal("あくま", cover.spans[1].reading)
        Stub.keys.alt = true; WFJ.Modifier.refresh()
        assert.are.equal("These demon plates are old.", page.html)
        assert.is_false(cover:IsShown())
        Stub.keys.alt = false; WFJ.Modifier.refresh()
        assert.is_true(cover:IsShown())
      end)

    it("an HTML book page, a page without words and the setting off take no cover", function()
      local page, fs = pageAdapter("<HTML><BODY><P>Demon plates</P></BODY></HTML>")
      R.show("itemtext", "page", page, page:GetText(), "books", "book", "bk2")
      assert.is_nil(coverOf(fs))
      local page3, fs3 = pageAdapter("No words here.")
      R.show("itemtext", "page3", page3, page3:GetText(), "books", "book", "bk3")
      assert.is_nil(coverOf(fs3))
      assert.are.equal(0, V.attached)
      S.set("readings.enabled", false)
      local page4, fs4 = pageAdapter("These demon plates are old.")
      R.show("itemtext", "page4", page4, page4:GetText(), "books", "book", "bk1")
      local cover = coverOf(fs4)
      assert.is_true(cover == nil or not cover:IsShown())
    end)

    -- ── ADR-041: plain-text labels in every window ──────────────────────────────────────────────
    local function labelFs(parent)
      local fs = spanFontString("Rewards")
      fs.parentFrame = parent or CreateFrame("Frame")
      return fs
    end

    it("a plain-text window label takes readings on any window surface", function()
      for _, surface in ipairs({ "questframe.reward", "character", "mail", "spellbook.static" }) do
        local fs = labelFs()
        R.show(surface, "ui.rewardsHeader", fs, "Rewards", "ui", "ui", "QUEST_REWARDS")
        assert.are.equal("報酬", fs:GetText(), surface)
        assert.is_table(coverOf(fs), surface)
        assert.is_true(coverOf(fs):IsShown(), surface)
      end
    end)

    it("a label in a button, a tooltip, a protected frame or on a non-window surface gets none", function()
      local button = CreateFrame("Frame")
      function button.IsObjectType(_, t) return t == "Button" end
      local secure = CreateFrame("Frame")
      function secure.IsProtected() return true, true end
      local refused = {
        { "character", labelFs(button) }, { "character", labelFs(secure) }, { "help", labelFs() },
        { "tracker", labelFs() }, { "hudlabels", labelFs() }, { "alerts.loot", labelFs() },
        { "friends.tooltip", labelFs() }, { "tooltip.unit", labelFs() },
        -- GameTooltip lines under names without "tooltip", and the tracker's headers
        { "deathrecap.tip", labelFs() }, { "quickjoin.tip", labelFs() },
        { "communities.benefits.rewardtip", labelFs() },
        { "auctionhouse.token", labelFs() }, { "questmap.trackerlabels", labelFs() }, { "gamepad", labelFs() },
      }
      for i, r in ipairs(refused) do
        R.show(r[1], "ui." .. i, r[2], "Rewards", "ui", "ui", "QUEST_REWARDS")
        assert.are.equal("報酬", r[2]:GetText(), r[1]) -- the label is still translated
        assert.is_nil(coverOf(r[2]), r[1] .. " " .. i)
      end
      -- a Button's text reaches Render as an adapter without the span call
      local adapter = Stub.fontString("Rewards")
      R.show("character", "ui.button", adapter, "Rewards", "ui", "ui", "QUEST_REWARDS")
      assert.is_nil(coverOf(adapter))
      assert.are.equal(0, V.attached)
    end)

    it("a label holding only a class word, with no word list of its own, gets no cover", function()
      WFJ.Placeholders = { CLASS = { DRUID = "ドルイド" }, RACE = {} }
      assert.are.equal(1, #WFJ.Readings.withTokenWords({}, "ドルイドの道")) -- prose would get the class card
      -- the study card's tested word takes none, even a class word: its card is the answer
      assert.are.equal(0, #WFJ.Readings.withTokenWords({}, "ドルイドの道", { first = 1, last = 9 }))
      assert.are.equal(1, #WFJ.Readings.withTokenWords({}, "ドルイドの道", { first = 13, last = 18 }))
      local fs = spanFontString("Path of the Druid")
      fs.parentFrame = CreateFrame("Frame")
      R.show("character", "ui.class", fs, "Path of the Druid", "ui", "ui", "CLASS_LABEL")
      assert.are.equal("ドルイドの道", fs:GetText())
      assert.is_nil(coverOf(fs))
      -- with a word list of its own the label takes a cover, and still only its own words
      WFJ.Data.reading["ui:CLASS_LABEL"] = { text = "道=みち" }
      local fs2 = spanFontString("Path of the Druid")
      fs2.parentFrame = CreateFrame("Frame")
      R.show("character", "ui.class2", fs2, "Path of the Druid", "ui", "ui", "CLASS_LABEL")
      local cover = coverOf(fs2)
      assert.is_table(cover)
      assert.are.equal(1, #cover.spans)
      assert.are.equal("道", cover.spans[1].word)
      WFJ.Placeholders = nil
    end)

    it("a label with no word list gets no cover; prose surfaces are unchanged", function()
      WFJ.Data.reading["ui:QUEST_REWARDS"] = nil
      local fs = labelFs()
      R.show("character", "ui.x", fs, "Rewards", "ui", "ui", "QUEST_REWARDS")
      assert.is_nil(coverOf(fs))
      local q = questFs()
      R.show("questframe.detail", "description", q, q:GetText(), "quests", "quest.description", 456)
      assert.is_true(coverOf(q):IsShown())
    end)

    it("nonWindow matches a listed surface and every surface under it, and any tooltip", function()
      assert.is_true(V.nonWindow("tracker")); assert.is_true(V.nonWindow("alerts.achievement"))
      assert.is_true(V.nonWindow("questmap.trackerobjectives")); assert.is_true(V.nonWindow("settingspanel.tooltip"))
      assert.is_false(V.nonWindow("questmap.list")); assert.is_false(V.nonWindow("questframe.reward"))
      assert.is_false(V.nonWindow("character.static")); assert.is_true(V.nonWindow(nil))
      assert.is_true(V.nonWindow("help.xpbar")); assert.is_false(V.nonWindow("helpframe"))
      V.tooltipSurface("recruitafriend.activity")
      assert.is_true(V.nonWindow("recruitafriend.activity")); assert.is_false(V.nonWindow("recruitafriend"))
    end)

    it("the gossip greeting row takes readings; a line with no readings gets no cover", function()
      local g = spanFontString("Hello")
      g.parentFrame = CreateFrame("Frame")
      R.show("gossip", "greeting", g, "Hello", "gossip", "gossip", "g1")
      assert.is_true(coverOf(g):IsShown())
      local t = questFs()
      R.show("questframe.detail", "title", t, t:GetText(), "quests", "quest.title", 456)
      assert.is_nil(coverOf(t))
    end)

    it("a caller's own words (rec.spans) are used as given: the voice panel's sentence of a longer line", function()
      local page = "私は元気だ。"
      local fs = spanFontString(page)
      fs.parentFrame = CreateFrame("Frame")
      local s, e = page:find("元気", 1, true)
      local rec = { surface = "voicepanel", key = "text", fs = fs, applied = page,
        meta = { kind = "gossip", id = "g1" }, spans = { { first = s, last = e, word = "元気", reading = "げんき" } } }
      assert.is_true(V.attach(rec))
      local cover = coverOf(fs)
      assert.is_true(cover:IsShown())
      assert.are.equal(1, #cover.spans)
      assert.are.equal("元気", cover.spans[1].word) -- not the line's own lookup (私)
      rec.spans = nil
      assert.is_true(V.attach(rec)) -- without them: looked up in the text as before
      assert.are.equal("私", cover.spans[1].word)
    end)

    it("a cover on a widget the client rewrote behind Render does nothing on enter, and hides", function()
      local fs = questFs()
      R.show("questframe.detail", "description", fs, fs:GetText(), "quests", "quest.description", 456)
      local cover = coverOf(fs)
      fs.text = "Some other quest's text"
      cover.scripts.OnEnter(cover)
      assert.is_nil(cover.scripts.OnUpdate)
      assert.are.equal(0, fs.spanCalls)
      assert.is_false(cover:IsShown()) -- a stale cover takes no more mouse motion
    end)

    it("the cover follows its FontString to a new parent (QuestInfo moves them between panes)", function()
      local fs = questFs()
      local detail = fs.parentFrame
      R.show("questframe.detail", "description", fs, fs:GetText(), "quests", "quest.description", 456)
      local cover = coverOf(fs)
      assert.are.equal(detail, cover:GetParent())
      R.release("questframe.detail")
      local map = CreateFrame("Frame")
      fs.parentFrame = map
      R.show("questmap.info", "description", fs, fs:GetText(), "quests", "quest.description", 456)
      assert.are.equal(map, cover:GetParent())
      assert.are.equal(fs, cover.allPoints)
      assert.is_true(cover:IsShown())
    end)

    it("a re-attach under a resting mouse starts hovering again without a new OnEnter", function()
      local fs = questFs()
      R.show("questframe.detail", "description", fs, fs:GetText(), "quests", "quest.description", 456)
      local cover = coverOf(fs)
      cover.frame.mouseOver = true
      R.forget("questframe.detail")
      R.show("questframe.detail", "description", fs, fs:GetText(), "quests", "quest.description", 456)
      assert.is_function(cover.scripts.OnUpdate)
    end)

    it("an error in the reading box is counted and never stops a surface from rendering", function()
      V.attach = function() error("boom") end
      local fs = questFs()
      assert.has_no.errors(function()
        R.show("questframe.detail", "description", fs, fs:GetText(), "quests", "quest.description", 456)
      end)
      assert.are.equal("Reyn", fs:GetText():match("Reyn"))
      assert.are.equal(1, R.readingErrors)
    end)

    it("the reading box draws a solid fill under its border, so text behind it never shows through", function()
      local fs = questFs()
      R.show("questframe.detail", "description", fs, fs:GetText(), "quests", "quest.description", 456)
      local cover = coverOf(fs)
      cover.scripts.OnEnter(cover)
      local word = cover.words[1]
      Stub.cursor = { 100 + word.rects[1].left + 1, 200 + 5 }
      cover.scripts.OnUpdate(cover)
      local solid = false
      for _, f in ipairs(Stub.frames) do
        if f.template == "TooltipBackdropTemplate" and f:IsShown() then
          for _, t in ipairs(f.children) do
            if t.layer == "BACKGROUND" and t.color and t.color[4] == 1 then solid = true end
          end
        end
      end
      assert.is_true(solid)
    end)

    it("a refused font waits: the words attach once the font is applied", function()
      Stub.fontSetFails = true
      local fs = questFs()
      R.show("questframe.detail", "description", fs, fs:GetText(), "quests", "quest.description", 456)
      assert.is_nil(coverOf(fs))
      Stub.fontSetFails = false
      R.retryFonts()
      assert.is_true(coverOf(fs):IsShown())
    end)
  end)

  -- ── the setting ──────────────────────────────────────────────────

  describe("the setting", function()
    it("defaults on; off hides every cover at once, on shows them again", function()
      assert.is_true(S.get("readings.enabled"))
      local fs = questFs()
      R.show("questframe.detail", "description", fs, fs:GetText(), "quests", "quest.description", 456)
      S.set("readings.enabled", false)
      assert.is_false(coverOf(fs):IsShown())
      coverOf(fs).scripts.OnEnter(coverOf(fs))
      assert.is_nil(coverOf(fs).scripts.OnUpdate)
      S.set("readings.enabled", true)
      assert.is_true(coverOf(fs):IsShown())
    end)

    it("a saved WFJ_DB from before the setting existed loads with it on", function()
      local saved = { schema = 1, settings = { enabled = true, ["marker.stale"] = false } }
      local db = S.load(saved, 1, {})
      assert.is_true(S.get("readings.enabled"))
      assert.is_false(S.get("marker.stale"))
      assert.is_nil(db.backup)
    end)
  end)
end)
