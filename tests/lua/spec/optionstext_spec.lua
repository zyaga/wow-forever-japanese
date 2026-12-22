local H = require("tests.lua.spec.helpers")

describe("UI/OptionsText: every page string in both languages", function()
  local Text
  setup(function() Text = H.loadChunks({ "UI/OptionsText.lua" }).OptionsText end)

  local function placeholders(s)
    local _, n = s:gsub("%%s", "")
    return n
  end

  it("has non-empty English and Japanese with the same number of %s for every key", function()
    local n = 0
    for key, t in pairs(Text.T) do
      n = n + 1
      assert.is_true(type(t.en) == "string" and #t.en > 0, key .. " en")
      assert.is_true(type(t.ja) == "string" and #t.ja > 0, key .. " ja")
      assert.are.equal(placeholders(t.en), placeholders(t.ja), key)
      assert.is_truthy(t.ja:find("[\128-\255]"), key .. ": the Japanese has no Japanese in it")
    end
    assert.is_true(n > 30)
  end)

  it("no English line carries Japanese (it would switch the English to the Japanese face and wrap)", function()
    -- the About page's marker line held "[要更新 …" in its English and ran into the next row
    -- page.main is the addon's name, written the same in both languages (and so in the same face) on a wide header
    for key, t in pairs(Text.T) do
      if key ~= "page.main" then assert.is_nil(t.en:find("[\227-\233\239]"), key) end
    end
  end)

  it("formats both languages and refuses a missing key", function()
    local en, ja = Text.get("warn.takeover", "Q", "Action Button 5", "Q")
    assert.are.equal('Q is used for "Action Button 5". While this addon is loaded, Q shows English instead.', en)
    assert.is_truthy(ja:find("「Action Button 5」", 1, true))
    assert.has_error(function() Text.get("no.such.key") end)
  end)
end)

describe("UI/OptionsText: the lines that say what the held key shows", function()
  local WFJ, Text
  setup(function()
    WFJ = H.loadChunks({ "Core/State.lua", "UI/OptionsText.lua" })
    Text = WFJ.OptionsText
  end)
  after_each(function() WFJ.State.setDirection("ja") end)

  it("say English in Japanese first and Japanese in English first, in both languages", function()
    for _, key in ipairs({ "about.hold", "warn.takeover", "warn.revealConflict" }) do
      WFJ.State.setDirection("ja")
      assert.are.equal(key, Text.directed(key))
      WFJ.State.setDirection("en")
      local d = Text.directed(key)
      assert.are_not.equal(key, d)
      assert.are_not.equal(Text.T[key].ja, Text.T[d].ja)
      assert.is_truthy(Text.T[d].en:find("Japanese", 1, true), d)
      assert.is_truthy(Text.T[d].ja:find("日本語", 1, true), d)
    end
    assert.are.equal("study.footer", Text.directed("study.footer")) -- the same either way
  end)

  it("the tagline is true whichever language is first", function()
    assert.is_truthy(Text.T.tagline.en:find("switch", 1, true))
    assert.is_truthy(Text.T.tagline.ja:find("切り替", 1, true))
  end)
end)

describe("UI/OptionsText: no text is kept that nothing shows", function()
  it("there is no copy for the voice panel page that was folded into Voice", function()
    assert.is_nil(H.loadChunks({ "UI/OptionsText.lua" }).OptionsText.T["page.voicePanel"])
  end)
end)

describe("UI/OptionsText: the pages' explanations are short", function()
  it("each is one sentence or two, never a paragraph, in both languages", function()
    local Text = H.loadChunks({ "UI/OptionsText.lua" }).OptionsText
    -- at the page's width a line holds about 95 Latin letters or 48 Japanese characters: two lines at most
    for _, key in ipairs({ "main.welcome", "tagline", "collector.explain", "collector.steps", "words.explain",
        "study.explain", "about.open", "about.hold", "about.readings", "about.fix", "about.bug",
        "about.voice.none" }) do
      local t = Text.T[key]
      assert.is_true(#t.en <= 190, key .. " en " .. #t.en)
      local chars = select(2, t.ja:gsub("[^\128-\191]", ""))
      assert.is_true(chars <= 96, key .. " ja " .. chars)
      assert.is_nil(t.en:find("\n", 1, true), key) -- one block, not a list of steps
    end
  end)
end)

describe("UI/OptionsText.SLASH names every command", function()
  local function source(path)
    local f = assert(io.open(H.ADDON_DIR .. "/" .. path, "rb"))
    local text = f:read("*a")
    f:close()
    return text
  end

  it("lists every settings page after config, as does the status line", function()
    local Text = H.loadChunks({ "UI/OptionsText.lua" }).OptionsText
    local pages = {}
    for id in source("UI/Options.lua"):gmatch('{ id = "(%l+)", title = "page%.') do
      if id ~= "main" then pages[#pages + 1] = id end -- the page /wfj config opens by itself
    end
    assert.are.equal(4, #pages)
    local list = "/wfj config [" .. table.concat(pages, " | ") .. "]"
    assert.is_truthy(table.concat(Text.SLASH, "\n"):find(list, 1, true), list)
    assert.is_truthy(source("UI/Slash.lua"):find("/wfj config [" .. table.concat(pages, "|") .. "]", 1, true))
  end)

  it("lists every top-level verb and every debug sub-verb", function()
    local Text = H.loadChunks({ "UI/OptionsText.lua" }).OptionsText
    -- the About page shows the player's verbs; the diagnostic ones are kept beside them
    local all = table.concat(Text.SLASH, "\n") .. "\n" .. table.concat(Text.SLASH_DEBUG, "\n")
    for _, verb in ipairs({ "modifier", "area", "marker" }) do -- settings, not verbs of their own
      assert.is_truthy(all:find("/wfj " .. verb, 1, true), verb)
    end
    -- the verbs as the dispatcher compares them, so a new one cannot be left off the list
    local verbs = 0
    for verb in source("UI/Slash.lua"):gmatch('lower == "(%l+)"') do
      verbs = verbs + 1
      assert.is_truthy(all:find("/wfj " .. verb, 1, true) or all:find("| " .. verb, 1, true), verb)
    end
    assert.is_true(verbs >= 20, verbs .. " verbs read")
    assert.is_truthy(all:find("/wfj panel reset", 1, true))
    assert.is_truthy(all:find("/wfj study [reset]", 1, true))
    local debug = {}
    for list in all:gmatch("/wfj debug %[(.-)%]\n") do debug[#debug + 1] = list end
    for list in all:gmatch("/wfj debug %[(.-)%]$") do debug[#debug + 1] = list end
    local subs = table.concat(debug, " | ")
    for _, sub in ipairs({ "hash", "quest", "item", "spell", "gossip", "book", "objective", "fonts", "ui", "scan" }) do
      assert.is_truthy(subs:find(sub, 1, true), sub)
    end
  end)
end)
