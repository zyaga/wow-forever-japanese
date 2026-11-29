-- Sizes and places the client keeps secret. A region anchored, directly or through others, to a region holding
-- secret text answers its measuring calls (GetWidth, GetStringWidth, GetLeft, CalculateScreenAreaFromCharacterSpan,
-- ...) with secret values, and comparing or doing arithmetic on one raises. H.secret("number") stands in for one.
local H = require("tests.lua.spec.helpers")
local Stub = require("tests.lua.spec.wow_stub")

local S = H.secret

describe("Compat.measure", function()
  local Compat

  before_each(function()
    Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
    local WFJ = H.loadChunks({ "Core/Compat.lua" })
    Compat = WFJ.Compat
    _G.issecretvalue = H.issecretvalue
    Compat.init(function(name) return _G[name] end)
  end)
  after_each(function() _G.issecretvalue = nil end)

  it("answers what the region answers when every value is readable", function()
    local r = { GetWidth = function() return 120 end, GetPoint = function() return "TOP", nil, "TOP", 4, -2 end }
    assert.are.equal(120, Compat.measure(r, "GetWidth"))
    assert.are.same({ "TOP", nil, "TOP", 4, -2 }, { Compat.measure(r, "GetPoint") })
  end)

  it("passes its arguments on", function()
    local r = { GetPointByName = function(_, name) return name, nil, name, 1, 2 end }
    assert.are.same({ "LEFT", nil, "LEFT", 1, 2 }, { Compat.measure(r, "GetPointByName", "LEFT") })
  end)

  it("answers nil for a secret value, among others too", function()
    local r = { GetWidth = function() return S("number") end,
      GetCenter = function() return 10, S("number") end }
    assert.is_nil(Compat.measure(r, "GetWidth"))
    assert.is_nil((Compat.measure(r, "GetCenter")))
  end)

  it("answers nil for a region that is not a table or lacks the method", function()
    assert.is_nil(Compat.measure(nil, "GetWidth"))
    assert.is_nil(Compat.measure({}, "GetWidth"))
    assert.is_nil(Compat.measure({ GetWidth = 3 }, "GetWidth"))
  end)

  it("measures on a client with no secret values at all", function()
    _G.issecretvalue = nil
    assert.are.equal(7, Compat.measure({ GetHeight = function() return 7 end }, "GetHeight"))
  end)
end)

describe("word cards where the client keeps sizes secret", function()
  local FILES = { "Core/Const.lua", "Core/Data.lua", "Core/Readings.lua", "Core/Glosses.lua", "Core/State.lua",
    "Core/Settings.lua", "Core/Modifier.lua", "Core/Translator.lua", "Core/SurfaceState.lua", "Core/Compat.lua",
    "UI/Font.lua", "UI/ReadingPopup.lua", "UI/Readings.lua", "UI/Render.lua" }
  local WFJ, View, Popup, everything

  -- A frame measures secret when it, or anything it is anchored to, holds a secret (`secretAnchor`), as the
  -- client's SecretWhenAnchoringSecret calls do; `everything` makes every measurement secret.
  local function anchoredToSecret(frame)
    for _ = 1, 20 do
      if type(frame) ~= "table" then return false end
      if frame.secretAnchor then return true end
      local p = frame.point
      frame = p and p[2]
    end
    return false
  end
  local function measured(frame, value)
    if everything or anchoredToSecret(frame) then return S("number") end
    return value
  end

  before_each(function()
    Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
    everything = false
    local create = _G.CreateFrame
    _G.CreateFrame = function(...)
      local f = create(...)
      function f:SetAllPoints(target) self.allPoints = target or true end
      function f:GetParent() return self.parent end
      function f:SetParent(p) self.parent = p end
      function f:SetFrameStrata(s) self.strata = s end
      function f:SetClampedToScreen(v) self.clamped = v end
      function f:ClearAllPoints() self.point = nil end
      function f:SetShown(v) if v then self:Show() else self:Hide() end end
      function f:GetLeft() return measured(self, 100) end
      function f:GetBottom() return measured(self, 200) end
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
        fs.owner = self
        function fs.GetStringWidth(s) return measured(s.owner, 40) end
        function fs.GetStringHeight(s) return measured(s.owner, 12) end
        return fs
      end
      return f
    end
    _G.UIParent = CreateFrame("Frame", "UIParent")
    _G.issecretvalue = H.issecretvalue
    _G.IsMouseButtonDown = function() return Stub.down == true end
    Stub.down = false
    WFJ = H.loadChunks(FILES)
    WFJ.Compat.init(function(name) return _G[name] end)
    WFJ.Settings.load(nil, 1, {})
    View, Popup = WFJ.ReadingView, WFJ.ReadingPopup
  end)
  after_each(function()
    _G.UIParent, _G.issecretvalue, _G.IsMouseButtonDown = nil, nil, nil
    WFJ.WordSave = nil
  end)

  local GLOSS = { lemma = "少し", lemmaReading = "すこし", meaning = "a little" }
  local WORD = { word = "少し", reading = "すこし", rects = { { left = 1, bottom = 0, width = 10, height = 14 } } }

  local function cover(secretAnchor)
    local frame = CreateFrame("Frame")
    frame.secretAnchor = secretAnchor
    local fs = Stub.fontString("少し", "F.ttf", 14, "")
    return { frame = frame, fs = fs, tints = {} }
  end

  it("a card measures before it is placed, so where it last stood never makes it secret", function()
    local chat, quest = cover(true), cover(false)
    assert.has_no.errors(function() Popup.show(chat.frame, 5, 14, WORD, GLOSS, 14) end)
    Popup.hide()
    local f
    assert.has_no.errors(function() f = Popup.show(quest.frame, 5, 14, WORD, GLOSS, 14) end)
    assert.is_true(f:IsShown())
    assert.are.equal(quest.frame, f.point[2])
  end)

  it("a card whose size is secret wherever it stands is not shown, and nothing raises", function()
    everything = true
    local f
    assert.has_no.errors(function() f = Popup.show(cover(false).frame, 5, 14, WORD, GLOSS, 14) end)
    assert.is_falsy(f and f:IsShown())
  end)

  it("the reading-only box measures before it is placed too, and stays hidden when its size is secret", function()
    local chat, quest = cover(true), cover(false)
    local word = { word = "私", reading = "わたし", rects = WORD.rects }
    assert.has_no.errors(function() View.showHover(chat, word) end)
    View.clearHover(chat)
    assert.has_no.errors(function() View.showHover(quest, word) end)
    local box
    for _, fr in ipairs(Stub.frames) do if fr.strata == "TOOLTIP" then box = fr end end
    assert.is_true(box:IsShown())
    View.clearHover(quest)
    everything = true
    assert.has_no.errors(function() View.showHover(quest, word) end)
    assert.is_false(box:IsShown())
  end)

  it("a click on a word whose place is secret saves nothing and raises nothing", function()
    local saves = 0
    WFJ.WordSave = { choice = function() return "click" end, hint = function() return nil end,
      release = function() saves = saves + 1 end }
    local c = cover(true)
    c.hovered = WORD
    c.wasDown = false
    Stub.down = true
    assert.has_no.errors(function() View.poll(c) end)
    Stub.down = false
    assert.has_no.errors(function() View.poll(c) end)
    assert.are.equal(0, saves)
    -- the same click where the place can be read saves the word
    local plain = cover(false)
    plain.hovered, plain.wasDown = WORD, false
    Stub.down = true
    View.poll(plain)
    Stub.down = false
    View.poll(plain)
    assert.are.equal(1, saves)
  end)

  it("a word whose place on the line holds a secret number has no place", function()
    local fs = Stub.fontString("少しだけ", "F.ttf", 14, "")
    function fs.CalculateScreenAreaFromCharacterSpan()
      return { { left = S("number"), bottom = 0, width = 10, height = 14 } }
    end
    assert.is_nil(View.spanAreas(fs, fs:GetText(), 1, 6))
    assert.is_nil(View.chatSpanAreas(fs, fs:GetText(), 1, 6))
    function fs.CalculateScreenAreaFromCharacterSpan() return { { left = 1, bottom = 0, width = 10, height = 14 } } end
    assert.is_table(View.spanAreas(fs, fs:GetText(), 1, 6))
  end)
end)
