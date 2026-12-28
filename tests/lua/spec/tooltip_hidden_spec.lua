-- UI/Tooltip in combat: a hidden pass (every row's text secret) translates the client's own tooltip data for the
-- spell or item and writes it by row; the cooldown countdown is written by the client from its hidden duration
-- (UI/TimeLine); a buff tooltip, whose identity is hidden too, is left in English; the trace counts repeated passes
-- instead of filling up and names each row's line kind.
-- The stub tells a secret by its value, so the frame's hidden rows carry a trailing space here: the client's own
-- data rows, with the plain text, stay readable, as they do in game.
local H = require("tests.lua.spec.helpers")
local Stub = require("tests.lua.spec.wow_stub")

local FILES = { "Core/Const.lua", "Core/Compat.lua", "Core/Align.lua", "Core/State.lua", "Core/Settings.lua",
  "Core/Modifier.lua", "Core/Translator.lua", "Core/SurfaceState.lua", "Core/Normalize.lua", "Core/Hash.lua",
  "Core/Collector.lua", "UI/Font.lua", "UI/Render.lua", "UI/TimeLine.lua", "UI/Tooltip.lua", "UI/TooltipUnit.lua" }

-- Forever 1.60.1.70170's English for the cooldown line
local TIME_GLOBALS = {
  INT_SPELL_DURATION_SEC = "%d sec",
  INT_SPELL_DURATION_MIN = "%d min",
  INT_SPELL_DURATION_HOURS = "%d |4hour:hrs;",
  INT_SPELL_DURATION_DAYS = "%d |4day:days;",
  ITEM_COOLDOWN_TIME = "Cooldown remaining: %s",
}

-- the UI dictionary, reduced to whole lines
local UI_LINES = {
  ["Cooldown remaining: 37 sec"] = "残りクールダウン: 37秒", ["Cooldown remaining: 37 min"] = "残りクールダウン: 37分",
  ["Cooldown remaining: 37 hrs"] = "残りクールダウン: 37時間", ["Cooldown remaining: 37 days"] = "残りクールダウン: 37日",
  ["Rank 1"] = "ランク 1", ["40 yd range"] = "射程 40ヤード", ["Instant cast"] = "即時",
  ["Sell Price: 5c"] = "売値: 5c",
}

local AURA_EN = "Heals 12 damage every 3 seconds."
local AURA_JA = "$N2秒ごとに$N1のダメージを回復します。"
local AURA_SHOWN = "3秒ごとに12のダメージを回復します。"
local LINES = { "Rejuvenation", AURA_EN, "25 minutes remaining" }
local SHIELD_DESC = "Draws on the soul of the friendly target to shield them, absorbing 44 damage. Lasts 30 sec."
local SHIELD_JA = "味方にシールドを張り、44ダメージを吸収します。30秒間持続します。"
-- the frame's rows as the client writes them on a hidden pass (every text secret), with the countdown
local HIDDEN = { { "Power Word: Shield ", "Rank 1 " }, "40 yd range ", "Instant cast ", "Cooldown remaining: 2 sec ",
  SHIELD_DESC .. " ", " ", "Press F6 " }
-- the client's own data for spell 17 as it answers in game: five rows, the countdown hidden, the description typed
local COUNTDOWN_EN = "Cooldown remaining: 2 sec"
local SHIELD_ROWS = { { leftText = "Power Word: Shield", rightText = "Rank 1" }, { leftText = "40 yd range" },
  { leftText = "Instant cast" }, { leftText = COUNTDOWN_EN }, { leftText = SHIELD_DESC, type = 34 } }
local JERKY = "|Hitem:117:0:0:0:0:0:0:0|h[Tough Jerky]|h"
local JERKY_DESC = "Use: Restores 61 health over 18 sec. Must remain seated while eating."
local JERKY_HIDDEN = { "Tough Jerky ", JERKY_DESC .. " ", "Sell Price: 5c " }
local JERKY_ROWS = { { leftText = "Tough Jerky" }, { leftText = JERKY_DESC }, { leftText = "Sell Price: 5c" } }

local ROUNDING = { Up = 1, Nearest = 2, Down = 3 }

local DATA

-- The client's formatter for a hidden duration, modelled in Lua: it applies the breakpoints the addon hands it.
local function installFormatter()
  _G.Enum.NumericRuleFormatRounding = ROUNDING
  local function round(mode, x)
    if mode == ROUNDING.Up then return math.ceil(x) end
    if mode == ROUNDING.Down then return math.floor(x) end
    return math.floor(x + 0.5)
  end
  _G.C_StringUtil = { CreateNumericRuleFormatter = function()
    local f = {}
    function f:SetBreakpoints(b) self.breakpoints = b end
    return f
  end }
  _G.C_DurationUtil = { CreateDuration = function()
    local d = {}
    function d:SetTimeFromStart(start, seconds) self.left = start + seconds - GetTime() end
    function d:FormatRemainingDuration(f)
      local pick
      for _, b in ipairs(f.breakpoints) do
        if self.left >= b.threshold and (not pick or b.threshold >= pick.threshold) then pick = b end
      end
      local c = pick.components and pick.components[1]
      return pick.format:format(round(c and c.rounding or pick.rounding, self.left / (c and c.div or 1)))
    end
    return d
  end }
end

local function duration(seconds)
  local d = _G.C_DurationUtil.CreateDuration()
  d:SetTimeFromStart(GetTime(), seconds)
  return d
end

local function setup()
  DATA = {
    ["spell.aura"] = { [774] = { ja = AURA_JA, status = "u" } },
    ["spell.description"] = { [17] = { ja = "味方にシールドを張り、$N1ダメージを吸収します。$N2秒間持続します。", status = "u" } },
    ["item.description"] = { [117] = { ja = "18秒間でhealthを61回復。回復中は\n座っている必要があります。", status = "u" } },
    ui = {},
  }
  for en, ja in pairs(UI_LINES) do DATA.ui[en] = { ja = ja, status = "." } end
  Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
  Stub.installTooltipAPI()
  for k, v in pairs(TIME_GLOBALS) do _G[k] = v end
  _G.date = function() return "12:00:00" end
  _G.Enum.TooltipDataLineType = { None = 0, UnitName = 2, QuestTitle = 17, SpellDescription = 34 }
  _G.C_TooltipInfo = {
    GetSpellByID = function(id) if id == 17 then return { id = 17, lines = SHIELD_ROWS } end end,
    GetItemByID = function(id) if id == 117 then return { id = 117, lines = JERKY_ROWS } end end,
  }
  _G.GetActionInfo = nil
  _G.C_Item = _G.C_Item or {}
  local WFJ = H.loadChunks(FILES)
  WFJ.Compat.init(function(name) return _G[name] end)
  WFJ.Settings.load(nil, 1, {})
  WFJ.Render.init(WFJ.Translator.new({
    enabled = function() return WFJ.State.enabled end,
    areaEnabled = WFJ.State.areaEnabled,
    showsEnglish = WFJ.Modifier.english,
    lookup = function(kind, id) return DATA[kind] and DATA[kind][id] end,
    kindOff = function(kind) return kind == "name" and not WFJ.State.names end,
    name = function(en) return WFJ.Names and WFJ.Names.item(en) end,
    marker = function(n) return WFJ.Settings.get("marker." .. n) end,
    align = WFJ.Align.check,
  }))
  WFJ.Lookup = { get = function(kind, id) return DATA[kind] and DATA[kind][id] end }
  WFJ.UIIndex = { match = function(_, t) if UI_LINES[t] then return t, {} end end,
    matchOnly = function() return nil end, -- no line here is one a widget asks for by key
    clientTail = function() return nil end } -- no line here carries a cooldown or max-level tail
  Stub.spellDescriptions[17] = SHIELD_DESC
  WFJ.Tooltip.init()
  return WFJ, _G.GameTooltip
end

local function text(i) return _G["GameTooltipTextLeft" .. i]:GetText() end
local function right(i) return _G["GameTooltipTextRight" .. i]:GetText() end

-- a hidden pass: every line text the client writes on the frame is one the addon may not read, and so is anything
-- in `more` (the client's hidden data rows, a hidden id)
local function hide(lines, more)
  local secret = {}
  for _, l in ipairs(lines) do
    if type(l) == "table" then secret[l[1]] = true; secret[l[2]] = true else secret[l] = true end
  end
  for _, v in ipairs(more or {}) do secret[v] = true end
  _G.issecretvalue = function(v) return secret[v] == true end
end

-- the frame's rows as the client typed them: the spell's name row and its description row
local function typeRows(tt, descRow)
  local lines = {}
  for i = 1, descRow do lines[i] = { lineIndex = i, type = i == descRow and 34 or (i == 1 and 13 or 0) } end
  tt.primaryInfo = { tooltipData = { lines = lines } }
end

-- the frame's rows written by the client, then the Spell post-call
local function spellPass(tt, lines, descRow, id)
  tt.spell = { name = "Power Word: Shield", id = id or 17 }
  tt.item = nil
  if descRow then typeRows(tt, descRow) else tt.primaryInfo = nil end
  tt:writeLines(lines)
  Stub.fireTooltipSet(tt, "Spell")
end

describe("UI/Tooltip: a readable description the spell API words differently", function()
  it("the row the client typed SpellDescription is the description, gated by the live numbers", function()
    local WFJ, tt = setup()
    -- a trainer's spell the player has not learned: the API's text differs from the tooltip's line
    local live = "Draws on the soul of the friendly target to shield them, absorbing 48 damage. Lasts 30 sec."
    WFJ.Tooltip.trace = {}
    spellPass(tt, { { "Power Word: Shield", "Rank 1" }, "40 yd range", "Instant cast", live }, 4)
    assert.are.equal("味方にシールドを張り、48ダメージを吸収します。30秒間持続します。", text(4))
    assert.is_truthy(WFJ.Tooltip.trace[#WFJ.Tooltip.trace]:find("typed row 4", 1, true))
    WFJ.Tooltip.trace = nil
    -- no typed row: nothing is guessed, the line stays as the client wrote it
    spellPass(tt, { { "Power Word: Shield", "Rank 1" }, "40 yd range", "Instant cast", live })
    assert.are.equal(live, text(4))
  end)
end)

describe("UI/Tooltip: hidden passes", function()
  after_each(function() _G.issecretvalue, _G.GetActionInfo = nil, nil end)

  describe("a spell on the action bar", function()
    it("every row comes from the client's data: the right column, the structural rows and the description", function()
      local WFJ, tt = setup()
      tt.owner = "ActionButton1"
      hide(HIDDEN, { COUNTDOWN_EN })
      spellPass(tt, HIDDEN, 5)
      assert.are.equal("Power Word: Shield ", text(1)) -- names are English: the name is the client's
      assert.are.equal("ランク 1", right(1))
      assert.are.equal("射程 40ヤード", text(2))
      assert.are.equal("即時", text(3))
      assert.are.equal(SHIELD_JA, text(5))
      assert.are.equal("Press F6 ", text(7)) -- rows past the client's data (another addon's) are left alone
      assert.are.equal(1, WFJ.Tooltip.hidden.written)
      assert.is_truthy(WFJ.Tooltip.hidden.last:find("data rows 5, hidden: 4", 1, true))
      assert.is_truthy(WFJ.Tooltip.hidden.last:find("description row 5 from the client's data", 1, true))
      assert.is_true(WFJ.Font.dressed(_G.GameTooltipTextLeft5)) -- a written row wears the bundled face
    end)

    it("with Japanese names on the name row is Japanese too; English wanted gives the client's text back", function()
      local WFJ, tt = setup()
      WFJ.Names = { item = function(en) if en == "Power Word: Shield" then return "パワー・ワード：シールド" end end }
      WFJ.State.setNames(true)
      tt.owner = "ActionButton1"
      hide(HIDDEN, { COUNTDOWN_EN })
      spellPass(tt, HIDDEN, 5)
      assert.are.equal("パワー・ワード：シールド", text(1))
      assert.is_true(WFJ.Font.dressed(_G.GameTooltipTextLeft1))
      assert.are.equal("ランク 1", right(1))
      assert.are.equal(SHIELD_JA, text(5))
      WFJ.Tooltip.restoreHidden()
      assert.are.equal("Power Word: Shield ", text(1))
      -- a name the list does not hold stays, and so does every name once names are English
      WFJ.Names.item = function() return nil end
      spellPass(tt, HIDDEN, 5)
      assert.are.equal("Power Word: Shield ", text(1))
      WFJ.Names.item = function() return "パワー・ワード：シールド" end
      spellPass(tt, HIDDEN, 5)
      assert.are.equal("パワー・ワード：シールド", text(1))
      WFJ.State.setNames(false) -- the tooltip is still up: the choice takes the Japanese name off it at once
      assert.are.equal("Power Word: Shield ", text(1))
      spellPass(tt, HIDDEN, 5)
      assert.are.equal("Power Word: Shield ", text(1))
    end)

    it("the countdown row, hidden in the client's data too, is written by the client from the hidden cooldown",
      function()
        local WFJ, tt = setup()
        installFormatter()
        tt.owner = "ActionButton1"
        _G.C_Spell.GetSpellCooldownDuration = function(id) if id == 17 then return duration(1.4) end end
        hide(HIDDEN, { COUNTDOWN_EN })
        spellPass(tt, HIDDEN, 5)
        assert.are.equal("残りクールダウン: 2秒", text(4))
        assert.are.equal(SHIELD_JA, text(5))
        assert.is_truthy(WFJ.Tooltip.hidden.last:find("countdown row 4: hidden, written by the client", 1, true))
        -- the countdown keeps the rule as it counts: 100 s left reads as 2 minutes
        _G.C_Spell.GetSpellCooldownDuration = function() return duration(100) end
        spellPass(tt, HIDDEN, 5)
        assert.are.equal("残りクールダウン: 2分", text(4))
        -- no duration from the client: the row is left as the client wrote it
        _G.C_Spell.GetSpellCooldownDuration = nil
        spellPass(tt, HIDDEN, 5)
        assert.are.equal("Cooldown remaining: 2 sec ", text(4))
        assert.is_truthy(WFJ.Tooltip.hidden.last:find("countdown row 4: no cooldown duration API", 1, true))
      end)

    it("only one hidden data row is the countdown: with more hidden, none is written and the name row stays",
      function()
        local WFJ, tt = setup()
        installFormatter()
        tt.owner = "ActionButton1"
        _G.C_Spell.GetSpellCooldownDuration = function() return duration(1.4) end
        -- the client hides the name row and the countdown row
        local rows = { { leftText = "hidden name", rightText = "Rank 1" }, SHIELD_ROWS[2], SHIELD_ROWS[3],
          SHIELD_ROWS[4], SHIELD_ROWS[5] }
        _G.C_TooltipInfo.GetSpellByID = function() return { id = 17, lines = rows } end
        hide(HIDDEN, { COUNTDOWN_EN, "hidden name" })
        spellPass(tt, HIDDEN, 5)
        assert.are.equal("Power Word: Shield ", text(1))
        assert.are.equal("Cooldown remaining: 2 sec ", text(4))
        assert.are.equal(SHIELD_JA, text(5))
        assert.is_truthy(WFJ.Tooltip.hidden.last:find("hidden data rows left as the client wrote them", 1, true))
        -- one hidden row again: the countdown is written, never onto row 1
        _G.C_TooltipInfo.GetSpellByID = function() return { id = 17, lines = SHIELD_ROWS } end
        hide(HIDDEN, { COUNTDOWN_EN })
        spellPass(tt, HIDDEN, 5)
        assert.are.equal("残りクールダウン: 2秒", text(4))
        assert.are.equal("Power Word: Shield ", text(1))
      end)

    it("a data row with no left text and a secret right text is hidden, not read past the hole", function()
      local WFJ, tt = setup()
      tt.owner = "ActionButton1"
      local rows = { { leftText = nil, rightText = "secret rank" }, SHIELD_ROWS[2], SHIELD_ROWS[3], SHIELD_ROWS[4],
        SHIELD_ROWS[5] }
      _G.C_TooltipInfo.GetSpellByID = function() return { id = 17, lines = rows } end
      hide(HIDDEN, { COUNTDOWN_EN, "secret rank" })
      assert.has_no.errors(function() spellPass(tt, HIDDEN, 5) end)
      assert.are.equal("Rank 1 ", right(1)) -- left as the client wrote it
      assert.are.equal(SHIELD_JA, text(5))
      assert.is_truthy(WFJ.Tooltip.hidden.last:find("hidden: 1,4", 1, true))
    end)

    it("Alt, the switch or the area off gives every hidden row the client's text and face back at once", function()
      local WFJ, tt = setup()
      installFormatter()
      tt.owner = "ActionButton1"
      _G.C_Spell.GetSpellCooldownDuration = function() return duration(1.4) end
      hide(HIDDEN, { COUNTDOWN_EN })
      spellPass(tt, HIDDEN, 5)
      assert.are.equal(SHIELD_JA, text(5))
      assert.are.equal("残りクールダウン: 2秒", text(4))
      Stub.keys.alt = true; WFJ.Modifier.refresh() -- no rebuild from the client yet
      assert.are.equal(SHIELD_DESC .. " ", text(5))
      assert.are.equal("Cooldown remaining: 2 sec ", text(4))
      assert.are.equal("Rank 1 ", right(1))
      assert.is_false(WFJ.Font.dressed(_G.GameTooltipTextLeft5))
      Stub.keys.alt = false; WFJ.Modifier.refresh()
      spellPass(tt, HIDDEN, 5) -- the client's next rebuild: Japanese again
      assert.are.equal(SHIELD_JA, text(5))
      WFJ.State.setArea("spells", false)
      assert.are.equal(SHIELD_DESC .. " ", text(5))
      WFJ.State.setArea("spells", true)
    end)

    it("in combat IsZero's answer is a secret boolean: it is never compared, and the client writes the countdown",
      function()
        local WFJ, tt = setup()
        installFormatter()
        tt.owner = "ActionButton1"
        local d = duration(1.4)
        function d.IsZero() return true end
        _G.C_Spell.GetSpellCooldownDuration = function() return d end
        hide(HIDDEN, { COUNTDOWN_EN, true }) -- the boolean IsZero returns is hidden too
        spellPass(tt, HIDDEN, 5)
        assert.are.equal("残りクールダウン: 2秒", text(4))
        assert.is_nil(WFJ.Tooltip.hidden.last:find("no cooldown running", 1, true))
      end)

    it("a cooldown that is not running, or two rows between the data and the description, writes no countdown",
      function()
        local WFJ, tt = setup()
        installFormatter()
        tt.owner = "ActionButton1"
        local zero = duration(1.4)
        function zero.IsZero() return true end
        _G.C_Spell.GetSpellCooldownDuration = function() return zero end
        hide(HIDDEN, { COUNTDOWN_EN })
        spellPass(tt, HIDDEN, 5)
        assert.are.equal("Cooldown remaining: 2 sec ", text(4))
        assert.is_truthy(WFJ.Tooltip.hidden.last:find("countdown row 4: no cooldown running", 1, true))
        -- the data has three rows before the description, the frame five: not the one countdown row
        local fourRows = { SHIELD_ROWS[1], SHIELD_ROWS[2], SHIELD_ROWS[5] }
        _G.C_TooltipInfo.GetSpellByID = function() return { id = 17, lines = fourRows } end
        _G.C_Spell.GetSpellCooldownDuration = function() return duration(1.4) end
        spellPass(tt, HIDDEN, 5)
        assert.are.equal("Cooldown remaining: 2 sec ", text(4))
        assert.are.equal("Instant cast ", text(3))
        assert.are.equal(SHIELD_JA, text(5)) -- the description still comes through its typed row
        assert.is_truthy(WFJ.Tooltip.hidden.last:find("2 frame rows between", 1, true))
      end)

    it("the frame's typed description row places the rows when the client's data lacks the countdown", function()
      local WFJ, tt = setup()
      installFormatter()
      tt.owner = "ActionButton1"
      _G.C_Spell.GetSpellCooldownDuration = function() return duration(1.4) end
      local fourRows = { SHIELD_ROWS[1], SHIELD_ROWS[2], SHIELD_ROWS[3], SHIELD_ROWS[5] }
      _G.C_TooltipInfo.GetSpellByID = function() return { id = 17, lines = fourRows } end
      hide(HIDDEN)
      -- the description is row 5 on the frame and row 4 in the data: row 4 is the frame's own, the countdown
      spellPass(tt, HIDDEN, 5)
      assert.are.equal("残りクールダウン: 2秒", text(4))
      assert.are.equal(SHIELD_JA, text(5))
      assert.are.equal("即時", text(3))
      -- no typed rows from the frame: the rows meet one to one and the description comes from the data's row
      spellPass(tt, HIDDEN)
      assert.are.equal(SHIELD_JA, text(4))
      -- the frame's description above the data's: no row can be placed, only the description is written
      spellPass(tt, HIDDEN, 3)
      assert.are.equal(SHIELD_JA, text(3))
      assert.are.equal("40 yd range ", text(2))
      assert.is_truthy(WFJ.Tooltip.hidden.last:find("row 3 on the frame but row 4 in the data", 1, true))
    end)

    it("the spell id hidden too: the owner's action slot names it; no slot, or English wanted, writes nothing",
      function()
        -- a secret stands in for the hidden id here (the stub tells a secret by its value)
        local WFJ, tt = setup()
        tt.owner = { action = 5 }
        _G.GetActionInfo = function(slot) if slot == 5 then return "spell", 17 end end
        hide(HIDDEN, { COUNTDOWN_EN, "hidden id" })
        spellPass(tt, HIDDEN, 5, "hidden id")
        assert.are.equal(SHIELD_JA, text(5))
        tt.owner = "ActionButton1"
        spellPass(tt, HIDDEN, 5, "hidden id")
        assert.are.equal(SHIELD_DESC .. " ", text(5))
        assert.are.equal("the spell or item itself is hidden", WFJ.Tooltip.hidden.last)
        hide(HIDDEN, { COUNTDOWN_EN })
        Stub.keys.alt = true; WFJ.Modifier.refresh()
        spellPass(tt, HIDDEN, 5)
        assert.are.equal(SHIELD_DESC .. " ", text(5))
        assert.are.equal("English wanted", WFJ.Tooltip.hidden.last)
        Stub.keys.alt = false; WFJ.Modifier.refresh()
        _G.GetActionInfo = nil
      end)

    it("the client's data hidden as a whole: the description comes from the spell API, the rest is left", function()
      local WFJ, tt = setup()
      tt.owner = "ActionButton1"
      _G.C_TooltipInfo.GetSpellByID = function() return { id = 17, lines = { { leftText = "x" } } } end
      hide(HIDDEN, { "x" })
      spellPass(tt, HIDDEN, 5)
      assert.are.equal(SHIELD_JA, text(5))
      assert.are.equal("40 yd range ", text(2))
      assert.is_truthy(WFJ.Tooltip.hidden.last:find("description row 5 from the spell API", 1, true))
      -- no data at all and the spell API hidden too: nothing is written and /wfj debug counts the pass as left
      _G.C_TooltipInfo.GetSpellByID = nil
      hide(HIDDEN, { SHIELD_DESC })
      spellPass(tt, HIDDEN, 5)
      assert.are.equal(SHIELD_DESC .. " ", text(5))
      assert.are.equal(1, WFJ.Tooltip.hidden.written)
      assert.are.equal(1, WFJ.Tooltip.hidden.left)
      assert.is_truthy(WFJ.Tooltip.hidden.last:find("no C_TooltipInfo.GetSpellByID", 1, true))
    end)

    it("readable again: the ordinary path renders through records, after a hidden pass on the same frame", function()
      local _, tt = setup()
      tt.owner = "ActionButton1"
      hide(HIDDEN, { COUNTDOWN_EN })
      spellPass(tt, HIDDEN, 5)
      _G.issecretvalue = nil
      local readable = { "Power Word: Shield", "40 yd range", "Instant cast", SHIELD_DESC }
      spellPass(tt, readable)
      assert.are.equal(SHIELD_JA, text(4))
      assert.are.equal("射程 40ヤード", text(2))
    end)
  end)

  describe("records let go on a hidden pass", function()
    it("a record whose row the client rewrote with secret text is dropped without reading it, and its face given back",
      function()
        local WFJ, tt = setup()
        tt.owner = "ActionButton1"
        local readable = { "Power Word: Shield", "40 yd range", "Instant cast", SHIELD_DESC }
        spellPass(tt, readable)
        assert.are.equal(WFJ.Font.PATH, (_G.GameTooltipTextLeft4:GetFont())) -- the record applied the face
        hide(HIDDEN, { COUNTDOWN_EN })
        _G.C_TooltipInfo.GetSpellByID = nil
        hide(HIDDEN, { COUNTDOWN_EN, SHIELD_DESC })
        spellPass(tt, HIDDEN, 5) -- nothing can be written: the rows stay the client's, in the client's face
        assert.are_not.equal(WFJ.Font.PATH, (_G.GameTooltipTextLeft4:GetFont()))
        assert.are.equal(0, WFJ.SurfaceState.count("tooltip.GameTooltip"))
        -- a record left behind on a widget the client rewrote with secret text: a refresh drops it without comparing
        _G.issecretvalue = nil
        spellPass(tt, readable)
        assert.is_true(WFJ.SurfaceState.count("tooltip.GameTooltip") > 0)
        hide(readable)
        tt:writeLines(readable) -- the client's rewrite, every text secret, no post-call yet
        assert.has_no.errors(function() WFJ.Render.refresh("tooltip.GameTooltip") end)
        assert.are.equal(0, WFJ.SurfaceState.count("tooltip.GameTooltip"))
        assert.are.equal(SHIELD_DESC, text(4)) -- left as the client wrote it
      end)
  end)

  describe("fonts after a hidden pass", function()
    it("a row a hidden pass dressed gets the client's face back when the tooltip hides, and a later render on "
      .. "the same rows wears the bundled face from its own records", function()
      local WFJ, tt = setup()
      tt.owner = "ActionButton1"
      hide(HIDDEN, { COUNTDOWN_EN })
      spellPass(tt, HIDDEN, 5)
      WFJ.Tooltip.release(tt) -- OnHide: every row the pass dressed gets the client's face back
      assert.is_false(WFJ.Font.dressed(_G.GameTooltipTextLeft5))
      assert.are_not.equal(WFJ.Font.PATH, (_G.GameTooltipTextLeft5:GetFont()))
      _G.issecretvalue = nil
      -- the next render through records on the same widgets: Japanese in the bundled face, never the client's
      local readable = { "Power Word: Shield", "40 yd range", "Instant cast", SHIELD_DESC }
      spellPass(tt, readable)
      assert.are.equal(SHIELD_JA, text(4))
      assert.are.equal(WFJ.Font.PATH, (_G.GameTooltipTextLeft4:GetFont()))
      assert.are.equal(WFJ.Font.PATH, (_G.GameTooltipTextLeft2:GetFont()))
      WFJ.Tooltip.release(tt)
      spellPass(tt, readable)
      assert.are.equal(WFJ.Font.PATH, (_G.GameTooltipTextLeft4:GetFont()))
    end)
  end)

  describe("an item on the action bar", function()
    it("the item named by the owner's action slot, its run and the other rows from the client's data", function()
      local _, tt = setup()
      tt.owner = { action = 24 }
      _G.GetActionInfo = function(slot) if slot == 24 then return "item", 117 end end
      hide(JERKY_HIDDEN, { JERKY })
      tt.item = { name = "Tough Jerky", link = JERKY }
      tt.spell = nil
      tt.primaryInfo = nil
      tt:writeLines(JERKY_HIDDEN)
      Stub.fireTooltipSet(tt, "Item")
      assert.are.equal("Tough Jerky ", text(1))
      assert.are.equal(DATA["item.description"][117].ja, text(2))
      assert.are.equal("売値: 5c", text(3))
      _G.GetActionInfo = nil
    end)

    it("an item whose rows do not line up with the client's data is left as the client wrote it", function()
      local WFJ, tt = setup()
      tt.owner = { action = 24 }
      _G.GetActionInfo = function() return "item", 117 end
      local lines = { "Tough Jerky ", "Cooldown remaining: 75 sec ", JERKY_DESC .. " ", "Sell Price: 5c " }
      hide(lines, { JERKY })
      tt.item = { name = "Tough Jerky", link = JERKY }
      tt.spell = nil
      tt.primaryInfo = nil
      tt:writeLines(lines) -- four rows; the data has three
      Stub.fireTooltipSet(tt, "Item")
      assert.are.equal(JERKY_DESC .. " ", text(3))
      assert.are.equal("Cooldown remaining: 75 sec ", text(2))
      assert.is_truthy(WFJ.Tooltip.hidden.last:find("carry no kind to place by", 1, true))
      _G.GetActionInfo = nil
    end)

    it("a hidden data row of an item is its cooldown, written from the seconds left, or left when hidden", function()
      local WFJ, tt = setup()
      tt.owner = { action = 24 }
      _G.GetActionInfo = function() return "item", 117 end
      local countdown = "Cooldown remaining: 75 sec"
      _G.C_TooltipInfo.GetItemByID = function() return { id = 117, lines = { JERKY_ROWS[1], { leftText = countdown },
        JERKY_ROWS[2], JERKY_ROWS[3] } } end
      local lines = { "Tough Jerky ", "Cooldown remaining: 75 sec ", JERKY_DESC .. " ", "Sell Price: 5c " }
      _G.C_Item.GetItemCooldown = function(id) if id == 117 then return 0, 75, 1 end end
      hide(lines, { JERKY, countdown })
      tt.item = { name = "Tough Jerky", link = JERKY }
      tt.spell = nil
      tt.primaryInfo = nil
      tt:writeLines(lines)
      Stub.fireTooltipSet(tt, "Item")
      assert.are.equal("残りクールダウン: 75秒", text(2))
      assert.are.equal(DATA["item.description"][117].ja, text(3))
      assert.are.equal("売値: 5c", text(4))
      _G.C_Item.GetItemCooldown = function() return 1000.25, 2.75, 1 end
      hide(lines, { JERKY, countdown, 1000.25, 2.75 })
      tt:writeLines(lines)
      Stub.fireTooltipSet(tt, "Item")
      assert.are.equal("Cooldown remaining: 75 sec ", text(2))
      assert.is_truthy(WFJ.Tooltip.hidden.last:find("countdown row 2: item cooldown hidden", 1, true))
      _G.GetActionInfo, _G.C_Item.GetItemCooldown = nil, nil
    end)
  end)

  describe("a buff in combat", function()
    local function aura(key, spellId, lines)
      Stub.auraData[key] = { data = { spellId = spellId, expirationTime = 1500 }, lines = lines }
    end

    it("is left in the client's English, which buff it is being hidden too, and is Japanese again once readable",
      function()
        local WFJ, tt = setup()
        WFJ.Tooltip.trace = {}
        aura("player#11", 774, LINES)
        -- first hovered in combat: the aura id itself is secret, the rows too
        hide(LINES, { 11 })
        assert.has_no.errors(function() tt:SetUnitAuraByAuraInstanceID("player", 11) end)
        assert.are.equal(AURA_EN, text(2))
        assert.are.equal(0, WFJ.Tooltip.auraErrors)
        local found = false
        for _, e in ipairs(WFJ.Tooltip.trace) do
          if e:find("secret aura", 1, true) and e:find("the client hides which buff it is", 1, true) then
            found = true
          end
        end
        assert.is_true(found)
        -- the fight ends: the rows are readable and the ordinary path renders
        _G.issecretvalue = nil
        tt:rebuild(LINES)
        assert.are.equal(AURA_SHOWN, text(2))
        -- the rows hidden again mid-hover: the records are let go without reading them, the English stays
        hide(LINES)
        assert.has_no.errors(function() tt:rebuild(LINES) end)
        assert.are.equal(AURA_EN, text(2))
        WFJ.Tooltip.trace = nil
      end)
  end)

  describe("the trace", function()
    local SHIELD_LINES = { "Power Word: Shield", "40 yd range", "Instant cast", SHIELD_DESC }
    local JERKY_LINES = { "Tough Jerky", JERKY_DESC, "Sell Price: 5c" }

    it("an identical pass is counted on the entry before it, not added again", function()
      local WFJ, tt = setup()
      WFJ.Tooltip.trace = {}
      tt.owner = "ActionButton1"
      for _ = 1, 3 do Stub.setSpellTooltip(tt, 17, SHIELD_LINES) end
      local t = WFJ.Tooltip.trace
      assert.are.equal(1, #t)
      local tail = "\n  (seen 3 times, last 12:00:00)"
      assert.are.equal(tail, t[1]:sub(-#tail))
      assert.are.equal(1, select(2, t[1]:gsub("seen %d+ times", ""))) -- the count is replaced, not appended
      Stub.setItemTooltip(tt, JERKY, JERKY_LINES) -- another pass starts new entries: as laid out, then rendered
      assert.are.equal(3, #t)
      assert.truthy(t[2]:find("item as the client laid it out", 1, true))
      Stub.setSpellTooltip(tt, 17, SHIELD_LINES) -- and the spell again is a new entry after it
      assert.are.equal(4, #t)
      WFJ.Tooltip.trace = nil
    end)

    it("a hidden pass names every data row, the row map and the countdown's duration in its entry", function()
      local WFJ, tt = setup()
      installFormatter()
      WFJ.Tooltip.trace = {}
      tt.owner = "ActionButton1"
      _G.C_Spell.GetSpellCooldownDuration = function() return duration(1.4) end
      hide(HIDDEN, { COUNTDOWN_EN })
      spellPass(tt, HIDDEN, 5)
      local entry = WFJ.Tooltip.trace[1]
      assert.is_truthy(entry:find("secret spell id=17", 1, true), entry)
      assert.is_truthy(entry:find('data 1 ? "Power Word: Shield" | "Rank 1"', 1, true), entry)
      assert.is_truthy(entry:find("data 4 ? <hidden>", 1, true), entry)
      assert.is_truthy(entry:find('data 5 SpellDescription "Draws', 1, true), entry)
      assert.is_truthy(entry:find("map 1=1 2=2 3=3 4=4 5=5, extra", 1, true), entry)
      assert.is_truthy(entry:find("countdown row 4: hidden, written by the client (duration table", 1, true), entry)
      -- the rows are read for the trace after the pass wrote them: the stub's rows are plain again, the client's
      -- keep their secret aspect
      assert.is_truthy(entry:find("\n  5 SpellDescription L", 1, true), entry)
      WFJ.Tooltip.trace = nil
    end)

    it("a note is one line, counted the same way; with the trace off nothing is kept", function()
      local WFJ = setup()
      WFJ.Tooltip.trace = nil
      assert.has_no.errors(function() WFJ.Tooltip.traceNote("not one of ours") end)
      WFJ.Tooltip.trace = {}
      WFJ.Tooltip.traceNote("aura post-call on X: not one of ours")
      WFJ.Tooltip.traceNote("aura post-call on X: not one of ours")
      WFJ.Tooltip.traceNote("aura post-call on X: not one of ours")
      assert.are.same({ "[12:00:00] aura post-call on X: not one of ours (seen 3 times)" }, WFJ.Tooltip.trace)
      WFJ.Tooltip.traceNote("SetUnitAura(player, 1, HELPFUL) called")
      assert.are.equal(2, #WFJ.Tooltip.trace)
      WFJ.Tooltip.trace = nil
    end)

    it("each row names its line kind from the tooltip data, or ? where the client gave none", function()
      local WFJ, tt = setup()
      WFJ.Tooltip.trace = {}
      tt:writeLines({ "Young Thistle Boar", "Wolf Pelts", "Level 2" })
      tt.primaryInfo = { tooltipData = { lines = { { lineIndex = 1, type = 2 }, { lineIndex = 2, type = 17 } } } }
      WFJ.Tooltip.traceFrame(tt, "unit", nil, WFJ.Tooltip.lines(tt), "-> wrote 0")
      local entry = WFJ.Tooltip.trace[1]
      assert.is_truthy(entry:find("\n  1 UnitName L \"Young Thistle Boar\"", 1, true), entry)
      assert.is_truthy(entry:find("\n  2 QuestTitle L \"Wolf Pelts\"", 1, true), entry)
      assert.is_truthy(entry:find("\n  3 ? L \"Level 2\"", 1, true), entry)
      WFJ.Tooltip.trace = nil
    end)
  end)
end)

describe("UI/TimeLine: the cooldown countdown by Blizzard's one-term rule", function()
  after_each(function() _G.issecretvalue = nil end)

  it("seconds round up; a larger unit takes over at 1.5 of it and rounds up", function()
    local WFJ = setup()
    local P = WFJ.TimeLine.predict
    assert.are.same({ "sec", 2 }, { P(1.4) })
    assert.are.same({ "sec", 89 }, { P(89) })
    assert.are.same({ "min", 2 }, { P(90) })
    assert.are.same({ "min", 2 }, { P(100) })
    assert.are.same({ "min", 90 }, { P(5399) })
    assert.are.same({ "hour", 2 }, { P(5400) })
    assert.are.same({ "day", 2 }, { P(129600) })
    assert.are.equal("残りクールダウン: 2秒", WFJ.TimeLine.render(1.4))
    assert.are.equal("残りクールダウン: 90分", WFJ.TimeLine.render(5399))
  end)

  it("the client's formatter carries the rule: four breakpoints, every unit rounded up, built once", function()
    local WFJ = setup()
    installFormatter()
    local f = WFJ.TimeLine.formatter()
    assert.is_not_nil(f)
    local thresholds = {}
    for i, b in ipairs(f.breakpoints) do
      thresholds[i] = b.threshold
      assert.are.equal(ROUNDING.Up, b.components and b.components[1].rounding or b.rounding)
    end
    assert.are.same({ 0, 90, 5400, 129600 }, thresholds)
    assert.are.equal(f, WFJ.TimeLine.formatter())
    assert.is_truthy(WFJ.TimeLine.status():find("ready", 1, true))
  end)

  it("writes a hidden duration through the client, a readable number of seconds in Lua, nothing for no cooldown",
    function()
      local WFJ = setup()
      installFormatter()
      local fs = Stub.namedFontString("TimeLineProbe", "", "Fonts\\FRIZQT__.TTF", 12, "")
      assert.is_true(WFJ.TimeLine.writeDuration(fs, duration(1.4)))
      assert.are.equal("残りクールダウン: 2秒", fs:GetText())
      assert.is_true(WFJ.TimeLine.writeSeconds(fs, 75))
      assert.are.equal("残りクールダウン: 75秒", fs:GetText())
      local ok, why = WFJ.TimeLine.writeSeconds(fs, 0)
      assert.is_nil(ok)
      assert.are.equal("no cooldown running", why)
      ok, why = WFJ.TimeLine.writeDuration(fs, nil)
      assert.is_nil(ok)
      assert.are.equal("no duration object", why)
    end)

  it("a Japanese line the dictionary could not give is asked for again later, not cached as missing", function()
    local WFJ = setup()
    installFormatter()
    WFJ.State.setArea("ui", false)
    assert.is_nil(WFJ.TimeLine.render(1.4))
    assert.is_nil(WFJ.TimeLine.formatter())
    WFJ.State.setArea("ui", true)
    assert.are.equal("残りクールダウン: 2秒", WFJ.TimeLine.render(1.4))
    assert.is_not_nil(WFJ.TimeLine.formatter())
  end)

  it("without the client's rule formatter no hidden line is written, and the status says why", function()
    local WFJ = setup()
    _G.C_StringUtil = nil
    local fs = Stub.namedFontString("TimeLineProbe2", "", "Fonts\\FRIZQT__.TTF", 12, "")
    local ok, why = WFJ.TimeLine.writeDuration(fs, {})
    assert.is_nil(ok)
    assert.are.equal("no rule formatter", why)
    assert.is_truthy(WFJ.TimeLine.status():find("no rule formatter", 1, true))
  end)
end)
