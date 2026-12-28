local H = require("tests.lua.spec.helpers")
local Stub = require("tests.lua.spec.wow_stub")
local Loader = require("tests.lua.spec.loader")

-- Hand-written files in dependency order; the generated block (Meta, Vectors, shards) sits between HEAD and TAIL.
local HEAD = { "Core/ErrorLog.lua", "Core/Const.lua", "Core/Compat.lua", "Core/Normalize.lua", "Core/Hash.lua",
  "Core/Data.lua" }
local TAIL = {
  "Core/Lookup.lua", "Core/Names.lua", "Core/Readings.lua", "Core/Glosses.lua", "Core/Align.lua", "Core/State.lua",
  "Core/Settings.lua",
  "Core/Voice.lua", "Core/ErrorVoices.lua", "Core/VoiceQueue.lua", "Core/Modifier.lua",
  "Core/Placeholders.lua", "Core/Translator.lua", "Core/UIStringKeys.lua",
  "Core/UIStrings.lua", "Core/Objectives.lua", "Core/SurfaceState.lua",
  "Core/Collector.lua", "Core/CollectorSend.lua", "Core/CollectorRemind.lua", "Core/Intro.lua",
  "Core/Words.lua", "Core/AnkiExport.lua", "Core/WordData.lua", "Core/WordFrequency.lua", "Core/WordStatus.lua",
  "Core/WordTally.lua", "Core/WordScore.lua",
  "Core/WordMarks.lua",
  "Core/WordImport.lua", "Core/ChatWords.lua", "Core/ChatPhrases.lua", "Core/Fsrs.lua", "Core/Study.lua",
  "Core/RecentLines.lua", "Core/Reports.lua", "Core/ReportText.lua", "Core/Diag.lua", -- the fix reports, the log
  "Core/Perf.lua", -- the write paths' timing
  "Core/Slices.lua", -- long work done a little each frame
  "Core/BugReport.lua",
  "UI/Font.lua", "UI/Frames.lua", "UI/ReadingPopup.lua", "UI/Readings.lua", "UI/WordSave.lua", "UI/WordMarks.lua",
  "UI/Render.lua",
  "UI/VoicePlayer.lua", "UI/VoicePanelLooks.lua", "UI/VoicePanelHead.lua", "UI/VoicePanelText.lua",
  "UI/StudyVoice.lua",
  "UI/VoicePanel.lua", "UI/VoiceQuestLog.lua",
  "UI/VoiceErrors.lua", "UI/ButtonText.lua", "UI/Labels.lua", "UI/NameLabels.lua", "UI/NamePlateSetting.lua",
  "UI/TextWatch.lua",
  "UI/HtmlText.lua", "UI/PlayerText.lua", "UI/IconPicker.lua",
  "UI/LoadOnDemand.lua",
  "UI/HelpTooltip.lua", "UI/TooltipData.lua",
  -- shared helpers (ADR-030)
  "UI/SettingsKeys.lua", "UI/LabelTree.lua", "UI/TooltipLines.lua",
  -- the always-visible windows
  "UI/Character.lua", "UI/Reputation.lua", "UI/Skills.lua", "UI/PvPRank.lua",
  "UI/SpellBook.lua", "UI/SpellBookNames.lua", "UI/Talents.lua",
  "UI/Trainer.lua", "UI/GossipChrome.lua", "UI/Merchant.lua", "UI/Bank.lua", "UI/Bags.lua", "UI/Mail.lua",
  "UI/Friends.lua", "UI/FriendsTooltip.lua", "UI/Communities.lua",
  -- the rest of the Communities window
  "UI/CommunitiesKit.lua", "UI/CommunitiesFrame.lua", "UI/CommunitiesGuild.lua", "UI/ClubFinder.lua",
  "UI/ClubFinderApplicants.lua", "UI/CommunitiesDialogs.lua",
  "UI/Raid.lua", "UI/MicroMenu.lua", "UI/Gamepad.lua", "UI/Menus.lua",
  "UI/MenusTags.lua", "UI/MenusUnit.lua", "UI/MenusUntagged.lua", "UI/HelpTips.lua",
  -- Gamepad loads before MenusUntagged, which reads its menu keys at load
  "UI/QuestFrame.lua", "UI/QuestMap.lua", "UI/TimeLine.lua", "UI/Tooltip.lua",
  "UI/TooltipUnit.lua", "UI/TooltipFreeze.lua", "UI/GameMenu.lua",
  "UI/Gossip.lua",
  "UI/ItemText.lua", -- every other Forever window (ADR-030)
  "UI/DialogueUI.lua", "UI/DialogueUIFrames.lua", "UI/DialogueUIBook.lua", -- Dialogue UI's windows (ADR-073)
  "UI/Professions.lua", "UI/Crafting.lua", "UI/CustomerOrders.lua", "UI/QuestTimer.lua", "UI/Trade.lua",
  "UI/Loot.lua", "UI/GroupLoot.lua", "UI/Taxi.lua", "UI/Tabard.lua", "UI/Petition.lua", "UI/GuildRegistrar.lua",
  "UI/DressUp.lua", "UI/CastingBar.lua", "UI/MapLegend.lua", "UI/WorldMap.lua", "UI/MapPins.lua",
  "UI/FlightMap.lua", "UI/BattlefieldMap.lua", "UI/Tracker.lua", "UI/AuctionHouse.lua", "UI/BarberShop.lua",
  "UI/BlackMarket.lua", "UI/Currency.lua", "UI/CurrencyTransfer.lua", "UI/GuildBank.lua", "UI/GuildControl.lua",
  "UI/GuildRename.lua", "UI/ItemInteraction.lua", "UI/ItemSocketing.lua", "UI/ItemUpgrade.lua",
  "UI/ObliterumForge.lua", "UI/ScrappingMachine.lua", "UI/Stable.lua", "UI/SubscriptionInterstitial.lua",
  "UI/Transmog.lua", "UI/Achievement.lua", "UI/Calendar.lua", "UI/ClickBinding.lua", "UI/Collections.lua",
  "UI/MountJournal.lua", "UI/PetJournal.lua", "UI/Wardrobe.lua", "UI/Inspect.lua", "UI/Legacy.lua",
  "UI/Statistics.lua", "UI/Widgets.lua",
  "UI/Macro.lua",
  "UI/SpellSearch.lua", "UI/TimeManager.lua", "UI/CombatText.lua", "UI/CooldownViewer.lua", "UI/DamageMeter.lua",
  "UI/DeathRecap.lua", "UI/GamepadEdit.lua", "UI/HudLabels.lua", "UI/HudTips.lua", "UI/Minimap.lua",
  "UI/PvPMatch.lua", "UI/QueueStatus.lua", "UI/RaidManager.lua", "UI/UnitFrames.lua", "UI/GroupFinder.lua",
  "UI/Channels.lua", "UI/QuickJoin.lua", "UI/RecentAllies.lua", "UI/SocialUI.lua", "UI/RecruitAFriend.lua",
  "UI/ReportFrame.lua",
  "UI/HelpFrame.lua", "UI/StatusNotices.lua", "UI/BNetToast.lua", "UI/SettingsPanel.lua",
  "UI/SettingsTutorials.lua", "UI/QuickKeybind.lua", "UI/ColorPicker.lua", "UI/ChatConfig.lua",
  "UI/TextToSpeech.lua", "UI/ChatTabs.lua", "UI/CombatLog.lua", "UI/AddonList.lua", "UI/ScriptErrors.lua",
  "UI/Splash.lua", "UI/EventTrace.lua", "UI/ChromieTime.lua", "UI/Alerts.lua", "UI/Errors.lua", "UI/ChatSystem.lua",
  "UI/ChatUnlisted.lua", "UI/ChatInput.lua",
  "UI/Speech.lua",
  "UI/BossBanner.lua",
  "UI/Cinematic.lua", "UI/Subtitles.lua",
  "UI/CoinPickup.lua", "UI/CombatFeedback.lua", "UI/EquipmentFlyout.lua", "UI/GhostFrame.lua",
  "UI/GuildInvite.lua", "UI/InstanceAbandon.lua", "UI/LootHistory.lua",
  "UI/LossOfControl.lua", "UI/MajorFactionToast.lua", "UI/PartyPose.lua", "UI/PetHappiness.lua",
  "UI/PlayerChoice.lua", "UI/ReadyCheck.lua", "UI/StackSplit.lua", "UI/StreamingIcon.lua", "UI/ZoneText.lua",
  "UI/Tutorial.lua", -- the tutorial popup
  "UI/NewPlayerTutorial.lua",
  "UI/Popups.lua",
  "UI/Scan.lua",
  "UI/OptionsText.lua", "UI/OptionsWidgets.lua", "UI/KeyCapture.lua", "UI/BindingNames.lua", "UI/FixWindow.lua",
  "UI/CollectorSendWindow.lua", "UI/WordsWindow.lua", "UI/StudyWindow.lua",
  -- the chat tools
  "UI/ChatLines.lua", "UI/ChatCards.lua", "UI/ChatCopy.lua", "UI/ChatPhraseLines.lua", "UI/PhraseBook.lua",
  "UI/ChatWordsWindow.lua",
  "UI/ChatMarks.lua", "UI/KnownWordsWindow.lua", -- the word status marks on chat, the known words window
  "UI/CollectorReminder.lua",
  "UI/IntroWindow.lua",
  "UI/ReportWindow.lua",
  "UI/MinimapButton.lua",
  "UI/RevealBinding.lua",
  "UI/AddonListButton.lua",
  "UI/Options.lua", "UI/Slash.lua", "Main.lua", -- the settings pages' modules
}
-- the window modules declare the names of windows this stub does not build (and, in the client, windows that
-- load on demand); the unresolved checks below read only the other namespaces.
local WINDOW_NAMESPACES = { "character", "reputation", "skills", "spellbook", "talents", "trainer",
  "gossip.chrome", "merchant", "bank", "bags", "mail", "friends", "raid", "help",
  -- the camelot surfaces declare names only the Forever client defines
  "pvprank", "communities", "questmap",
  "professions", "crafting", "customerorders", "questtimer", "trade", "loot", "grouploot", "taxi",
  "tabard", "petition", "guildregistrar", "dressup", "castingbar", "maplegend", "worldmap", "mappins", "flightmap",
  "battlefieldmap", "tracker", "auctionhouse", "barbershop", "blackmarket", "currency", "currencytransfer",
  "guildbank", "guildcontrol", "guildrename", "iteminteraction", "itemsocketing", "itemupgrade", "obliterumforge",
  "scrappingmachine", "stable", "subscriptioninterstitial", "transmog", "achievement", "calendar", "clickbinding",
  "collections", "mountjournal", "petjournal", "wardrobe", "inspect", "legacy", "statistics", "widgets", "macro",
  "spellsearch",
  "timemanager", "combattext", "cooldownviewer", "damagemeter", "deathrecap", "gamepadedit",
  "gamepad", "hudlabels", "help",
  "help.hudtips", "help.minimap", "pvpmatch", "queuestatus", "raidmanager", "unitframes", "groupfinder",
  "channels", "quickjoin", "recentallies", "recruitafriend", "reportframe", "helpframe", "statusnotices",
  "bnettoast", "settingspanel", "settingstutorials", "quickkeybind", "colorpicker", "chatconfig",
  "texttospeech", "chattabs", "combatlog", "addonlist", "scripterrors", "splash", "eventtrace", "chromietime",
  "alerts", "errors", "chatsystem", "chat", "speech", "bossbanner", "cinematic", "coinpickup", "combatfeedback",
  "equipmentflyout",
  "ghostframe",
  "guildinvite", "instanceabandon", "npe", "loothistory", "lossofcontrol", "majorfactiontoast",
  "partypose", "pethappiness", "playerchoice", "readycheck", "stacksplit", "streamingicon", "zonetext",
  "popups", "tutorial" }
local function outsideWindows(list)
  local out = {}
  for _, name in ipairs(list) do
    local window = false
    for _, w in ipairs(WINDOW_NAMESPACES) do if name:sub(1, #w + 1) == w .. "." then window = true end end
    if not window then out[#out + 1] = name end
  end
  return out
end
local TOC_ORDER = {}
for _, f in ipairs(HEAD) do TOC_ORDER[#TOC_ORDER + 1] = f end
for _, f in ipairs(TAIL) do TOC_ORDER[#TOC_ORDER + 1] = f end

describe("addon loads in TOC order and answers /wfj version", function()
  local meta, WFJ

  setup(function()
    meta = Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
    Stub.installQuestAPI(); Stub.installTooltipAPI(); Stub.installGossipAPI(); Stub.installItemTextAPI()
    WFJ = Loader.load("WoWForeverJapanese")
  end)

  it("lists the files in dependency order, generated block between Data and Lookup", function()
    local files = Loader.tocFiles(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
    for i, f in ipairs(HEAD) do assert.are.equal(f, files[i]) end
    for i, f in ipairs(TAIL) do assert.are.equal(f, files[#files - #TAIL + i]) end
    local generated = {}
    for i = #HEAD + 1, #files - #TAIL do generated[#generated + 1] = files[i] end
    assert.are.equal("Data/Meta.lua", generated[1])
    assert.are.equal("Data/Vectors.lua", generated[2])
    assert.is_true(#generated > 2)
    for _, f in ipairs(generated) do assert.is_truthy(f:find("^Data/"), f) end
  end)

  it("exposes the namespace after load", function()
    assert.are.equal("WoWForeverJapanese", WFJ.ADDON)
    assert.are.equal(meta.Version, WFJ.VERSION)
    assert.is_function(WFJ.Normalize.v1)
    assert.is_function(WFJ.Hash.key)
    for _, m in ipairs({ "Compat", "Data", "Lookup", "Align", "Tooltip", "State", "Settings", "Modifier", "Translator",
      "SurfaceState", "Collector", "UIStrings", "ButtonText", "Labels", "GameMenu", "Gossip", "Scan",
      "Font", "Render", "Voice", "VoicePlayer",
      "QuestFrame", "Options", "Slash", "LoadOnDemand", "HelpTooltip", "Character",
      "Reputation", "Skills", "SpellBook", "Talents", "Trainer", "GossipChrome", "Merchant", "Bank", "Bags",
      "Mail", "Friends", "Raid", "MicroMenu", "ItemText",
      "OptionsText", "OptionsWidgets", "KeyCapture", "RevealBinding", "AddonListButton" }) do
      assert.is_table(WFJ[m], m)
    end
  end)

  it("builds the UI index on load from the client's globals and hooks the game menu", function()
    Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
    Stub.installQuestAPI(); Stub.installTooltipAPI(); Stub.installGossipAPI(); Stub.installItemTextAPI()
    _G.ACCEPT = "Accept"
    _G.QUEST_LOG = "Quest Log (changed)" -- not the English the Japanese was drafted from
    local ns = Loader.load("WoWForeverJapanese")
    Stub.fireAll("ADDON_LOADED", "WoWForeverJapanese")
    _G.ACCEPT, _G.QUEST_LOG = nil, nil
    local c = ns.UIIndex.counts
    assert.are.equal(ns.Data.count("ui"), c.shipped)
    assert.are.equal(2, c.indexed) -- ACCEPT, and ITEM_SPELL_TRIGGER_ONEQUIP ("Equip:", set by the tooltip stub)
    -- QUEST_LOG above, and the gossip stub's own GOSSIP_OPTION_PREPEND / QUEST_PREPEND globals, whose
    -- placeholder English is not the client's: three keys the index refuses to answer for
    assert.are.equal(3, c.mismatched)
    assert.are.equal("ACCEPT", (ns.UIIndex:match("Accept")))
    assert.are.equal(1, #(Stub.hooks["GameMenuFrame:InitButtons"] or {}))
    meta = Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
    Stub.installQuestAPI(); Stub.installTooltipAPI(); Stub.installGossipAPI(); Stub.installItemTextAPI()
    WFJ = Loader.load("WoWForeverJapanese")
  end)

  it("registers the slash command on ADDON_LOADED for its own name only", function()
    Stub.fireAll("ADDON_LOADED", "SomeOtherAddon")
    assert.is_nil(SlashCmdList.WFJ)
    Stub.fireAll("ADDON_LOADED", "WoWForeverJapanese")
    assert.is_function(SlashCmdList.WFJ)
    assert.are.equal("/wfj", SLASH_WFJ1)
  end)

  it("creates WFJ_DB at the current schema and registers the options panel on load", function()
    assert.is_table(WFJ_DB)
    assert.are.equal(WFJ.SCHEMA, WFJ_DB.schema)
    assert.are.equal("RegisterCanvasLayoutCategory", Stub.settingsCalls[1][1])
    assert.are.equal("WoW Forever Japanese", Stub.settingsCalls[1][3])
  end)

  it("installs the quest surfaces on load: writer post-hooks and OnHide releases", function()
    assert.are.equal(1, #(Stub.hooks.QuestInfo_Display or {}))
    assert.is_nil(Stub.hooks.QuestFrameProgressPanel_OnShow) -- XML-bound: hooked as a frame script instead
    assert.is_function(QuestFrameProgressPanel.scripts.OnShow)
    Stub.quest = { id = 2, title = "T", description = "", objectives = "", progress = "P", completion = "" }
    QuestFrameProgressPanel:Show() -- the frame script is wrapped: our hook captures the progress fields
    assert.is_table(WFJ.SurfaceState.get("questframe.progress", "progress"))
    WFJ.Render.release("questframe.progress")
    assert.is_function(QuestFrame.scripts.OnHide)
    assert.are.same({}, outsideWindows(WFJ.Compat.unresolved()))
    -- the gossip surface subscribes to the ScrollBox and post-hooks Update; the greeting writer by name
    assert.are.equal(1, #(Stub.hooks["GossipFrame:Update"] or {}))
    -- two subscribers: the option rows (UI/Gossip) and the grey-quest suffix (UI/GossipChrome)
    assert.are.equal(2, #GossipFrame.GreetingPanel.ScrollBox.callbacks.OnInitializedFrame)
    assert.are.equal(1, #GossipFrame.GreetingPanel.ScrollBox.callbacks.OnReleasedFrame)
    assert.is_function(GossipFrame.scripts.OnHide)
    assert.are.equal(1, #(Stub.hooks.QuestFrameGreetingPanel_OnShow or {}))
    -- the book window: a SetText post-hook on the SimpleHTML page, the XML-bound OnEvent and OnHide wrapped
    assert.are.equal(1, #(Stub.hooks["ItemTextPageText:SetText"] or {}))
    assert.is_function(_G.ItemTextFrame.scripts.OnEvent)
    assert.is_function(_G.ItemTextFrame.scripts.OnHide)
  end)

  it("a missing writer on the client does not break load and shows in Compat.unresolved", function()
    Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
    Stub.installQuestAPI(); Stub.installTooltipAPI(); Stub.installGossipAPI(); Stub.installItemTextAPI()
    _G.QuestInfo_Display = nil
    local ns = Loader.load("WoWForeverJapanese")
    assert.has_no.errors(function() Stub.fireAll("ADDON_LOADED", "WoWForeverJapanese") end)
    assert.are.same({ "questframe.display" }, outsideWindows(ns.Compat.unresolved()))
    -- restore the shared state the later cases read
    meta = Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
    Stub.installQuestAPI(); Stub.installTooltipAPI(); Stub.installGossipAPI(); Stub.installItemTextAPI()
    WFJ = Loader.load("WoWForeverJapanese")
    Stub.fireAll("ADDON_LOADED", "WoWForeverJapanese")
  end)

  it("fonts refused at load are retried after PLAYER_ENTERING_WORLD until none is pending", function()
    Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
    Stub.installQuestAPI(); Stub.installTooltipAPI(); Stub.installGossipAPI(); Stub.installItemTextAPI()
    local ticks = {}
    _G.C_Timer = { NewTicker = function(_, fn)
      local t = { cancelled = false }
      function t.Cancel() t.cancelled = true end
      ticks[#ticks + 1] = { fn = fn, t = t }
      return t
    end }
    CreateFrame("Frame", "UIParent") -- the client always has it; the probe hangs off it
    _G.WFJ_DB = { schema = 1, settings = {} } -- not a first install: the intro window stays out of this test
    local ns = Loader.load("WoWForeverJapanese")
    Stub.fontSetFails = true -- a fresh launch: the bundled font file is not loaded yet
    Stub.fireAll("ADDON_LOADED", "WoWForeverJapanese")
    assert.is_true(ns.Render.pendingFonts() > 0 or ns.Font.retryPending() > 0)
    -- the font retry is the one ticker started on entering the world
    local before = #ticks
    Stub.fireAll("PLAYER_ENTERING_WORLD", true, false)
    assert.are.equal(before + 1, #ticks)
    local font = ticks[before + 1]
    local probe = ns.Font.startProbe() -- started by PLAYER_ENTERING_WORLD: one visible character asking for our font
    assert.is_table(probe)
    assert.are.equal("あ", probe:GetText())
    font.fn(font.t)
    assert.is_false(font.t.cancelled) -- still refused
    Stub.fontSetFails = false
    font.fn(font.t)
    assert.is_true(font.t.cancelled)
    assert.are.same({ ns.Font.PATH, 8, "" }, { probe:GetFont() })
    assert.is_false(ns.Font.stopProbe()) -- already stopped when nothing was pending
    assert.are.equal(0, ns.Render.pendingFonts())
    assert.are.equal(0, ns.Font.retryPending())
    Stub.fireAll("PLAYER_ENTERING_WORLD", false, false)
    assert.are.equal(before + 1, #ticks) -- nothing pending: no second font ticker
    _G.C_Timer = nil
  end)

  it("keeps a problem log: a session on load; a blocked action is left to the game and other addons", function()
    Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
    Stub.installQuestAPI(); Stub.installTooltipAPI(); Stub.installGossipAPI(); Stub.installItemTextAPI()
    Loader.load("WoWForeverJapanese")
    Stub.fireAll("ADDON_LOADED", "WoWForeverJapanese")
    assert.are.equal(1, WFJ_Log.version)
    assert.are.equal("session", WFJ_Log.entries[#WFJ_Log.entries].kind)
    local before = #WFJ_Log.entries
    Stub.prints = {}
    Stub.fireAll("ADDON_ACTION_BLOCKED", "WoWForeverJapanese", "MainActionBar:SetPointBase()")
    assert.are.equal(before, #WFJ_Log.entries)
    assert.are.same({}, Stub.prints)
    SlashCmdList.WFJ("log 5")
    assert.is_true(#Stub.prints > 0)
  end)

  it("gives an error caught before the log loaded the load time (the clock is wired after compat)", function()
    Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
    Stub.installQuestAPI(); Stub.installTooltipAPI(); Stub.installGossipAPI(); Stub.installItemTextAPI()
    _G.date = function() return "2026-10-04 07:00:00" end
    local W = Loader.load("WoWForeverJapanese")
    W.ErrorLog.recordCaught("Interface/AddOns/WoWForeverJapanese/Data/Quest/Quest_0001.lua:3: unexpected symbol")
    Stub.fireAll("ADDON_LOADED", "WoWForeverJapanese")
    _G.date = nil
    local e = WFJ_Log.errors[1]
    assert.are.same({ "2026-10-04 07:00:00", "2026-10-04 07:00:00" }, { e.first, e.last })
  end)

  it("creates WFJ_Words on load, keeps a saved list, and never replaces a newer version's list", function()
    local function boot(saved)
      Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
      Stub.installQuestAPI(); Stub.installTooltipAPI(); Stub.installGossipAPI(); Stub.installItemTextAPI()
      _G.WFJ_Words = saved
      local W = Loader.load("WoWForeverJapanese")
      Stub.fireAll("ADDON_LOADED", "WoWForeverJapanese")
      return W
    end
    boot(nil)
    assert.are.same({ schema = 1, entries = {} }, WFJ_Words)
    boot("garbled")
    assert.are.same({ schema = 1, entries = {} }, WFJ_Words)
    local W = boot({ schema = 1, entries = { { key = "gossip:g1:数", word = "数" } }, everSaved = true })
    assert.are.equal(1, W.Words.count())
    assert.are.equal("数", WFJ_Words.entries[1].word)
    local newer = { schema = 99, entries = { { key = "k", word = "w" } } }
    W = boot(newer)
    assert.are.equal(newer, WFJ_Words)
    assert.is_true(W.Words.readonly())
  end)

  it("creates WFJ_Study after the words, drops cards of words no longer listed, keeps a newer version's", function()
    local function boot(words, study)
      Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
      Stub.installQuestAPI(); Stub.installTooltipAPI(); Stub.installGossipAPI(); Stub.installItemTextAPI()
      _G.WFJ_Words, _G.WFJ_Study = words, study
      local W = Loader.load("WoWForeverJapanese")
      Stub.fireAll("ADDON_LOADED", "WoWForeverJapanese")
      return W
    end
    boot(nil, nil)
    assert.are.same({ schema = 1, cards = {}, days = {} }, WFJ_Study)
    local card = { s = 2, d = 5, due = 1, last = 0, reps = 1, lapses = 0 }
    local W = boot({ schema = 1, entries = { { key = "gossip:g1:数", word = "数" } } },
      { schema = 1, cards = { ["gossip:g1:数"] = card, ["gossip:g2:gone"] = card }, days = {} })
    assert.is_truthy(W.Study.card("gossip:g1:数"))
    assert.is_nil(WFJ_Study.cards["gossip:g2:gone"])
    local newer = { schema = 99, cards = {} }
    W = boot(nil, newer)
    assert.are.equal(newer, WFJ_Study)
    assert.is_true(W.Study.readonly())
    -- listed in the TOC, so the client saves it
    local toc = H.readFile("addon/WoWForeverJapanese/WoWForeverJapanese.toc")
    assert.is_truthy(toc:find("## SavedVariables:[^\n]*WFJ_Study", 1))
  end)

  it("creates WFJ_Collector on load and discloses once, on the first PLAYER_ENTERING_WORLD", function()
    Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
    Stub.installQuestAPI(); Stub.installTooltipAPI(); Stub.installGossipAPI(); Stub.installItemTextAPI()
    Loader.load("WoWForeverJapanese")
    Stub.fireAll("ADDON_LOADED", "WoWForeverJapanese")
    assert.are.same({ version = 1, disclosed = false, builds = {}, bytes = 0, capped = false, entries = {},
      sent = {} },
      WFJ_Collector)
    Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
    Stub.installQuestAPI(); Stub.installTooltipAPI(); Stub.installGossipAPI(); Stub.installItemTextAPI()
    Loader.load("WoWForeverJapanese")
    Stub.fireAll("ADDON_LOADED", "WoWForeverJapanese")
    Stub.prints = {}
    Stub.fireAll("PLAYER_ENTERING_WORLD")
    assert.are.equal(2, #Stub.prints)
    assert.is_truthy(Stub.prints[2]:find("/wfj collector off", 1, true))
    assert.is_true(WFJ_Collector.disclosed)
    Stub.fireAll("PLAYER_ENTERING_WORLD")
    assert.are.equal(2, #Stub.prints)
    -- next session: the saved table is already disclosed
    local saved = WFJ_Collector
    Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
    Stub.installQuestAPI(); Stub.installTooltipAPI(); Stub.installGossipAPI(); Stub.installItemTextAPI()
    _G.WFJ_Collector = saved
    Loader.load("WoWForeverJapanese")
    Stub.fireAll("ADDON_LOADED", "WoWForeverJapanese")
    Stub.prints = {}
    Stub.fireAll("PLAYER_ENTERING_WORLD")
    assert.are.equal(0, #Stub.prints)
    -- collector off before first run: nothing printed, not marked disclosed
    Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
    Stub.installQuestAPI(); Stub.installTooltipAPI(); Stub.installGossipAPI(); Stub.installItemTextAPI()
    _G.WFJ_DB = { schema = 1, settings = { ["collector.enabled"] = false } }
    Loader.load("WoWForeverJapanese")
    Stub.fireAll("ADDON_LOADED", "WoWForeverJapanese")
    Stub.prints = {}
    Stub.fireAll("PLAYER_ENTERING_WORLD")
    assert.are.equal(0, #Stub.prints)
    assert.is_false(WFJ_Collector.disclosed)
    -- restore the shared state the later cases read
    meta = Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
    Stub.installQuestAPI(); Stub.installTooltipAPI(); Stub.installGossipAPI(); Stub.installItemTextAPI()
    WFJ = Loader.load("WoWForeverJapanese")
    Stub.fireAll("ADDON_LOADED", "WoWForeverJapanese")
  end)

  it("routes MODIFIER_STATE_CHANGED and PLAYER_ENTERING_WORLD to Modifier.refresh", function()
    Stub.keys.alt = true
    Stub.fireAll("MODIFIER_STATE_CHANGED", "LALT", 1)
    assert.is_true(WFJ.State.modifierHeld)
    Stub.keys.alt = false
    Stub.fireAll("PLAYER_ENTERING_WORLD")
    assert.is_false(WFJ.State.modifierHeld)
  end)

  it("ships with quest titles left to the client, wired into the policy layer as one switch", function()
    assert.is_false(WFJ.State.names)
    local en = "Kobold Camp Cleanup"
    local _, _, action = WFJ.Render.preview("spec", en, nil, "quests", "quest.title", 7, { live = en })
    assert.are.equal("leave", action)
    WFJ.State.names = true
    finally(function() WFJ.State.names = false end)
    _, _, action = WFJ.Render.preview("spec", en, nil, "quests", "quest.title", 7, { live = en })
    assert.are_not.equal("leave", action)
  end)

  it("wires Lookup into the Translator: a trusted quest title renders through Render.show", function()
    WFJ.State.names = true -- the sample here is a title
    finally(function() WFJ.State.names = false end)
    -- quest 7 (quest 2's title is the item name "Sharptalon's Claw", English letters by rule)
    local fs = Stub.fontString("Kobold Camp Cleanup", "Fonts\\FRIZQT__.TTF", 12, "")
    WFJ.Render.show("quest", "title", fs, "Kobold Camp Cleanup", "quests", "quest.title", 7)
    assert.are.equal("コボルドキャンプの掃討", fs:GetText())
    WFJ.Render.release("quest")
    assert.are.equal("Kobold Camp Cleanup", fs:GetText())
    local itemId = next(WFJ.Data.item)
    local action, payload = WFJ.Translator.new({
      enabled = function() return true end, areaEnabled = function() return true end,
      showsEnglish = function() return false end, lookup = WFJ.Lookup.get, marker = function() return false end,
    }).resolve("items", "item", itemId)
    assert.are.equal("none", action)
    assert.are.equal("unaligned_ungated", payload.reason)
  end)

  it("Main's expand fills a real shipped line from the client's unit functions", function()
    -- quest 791 completion: "実にいいね、{name}。あらゆる本物の{class}は…\n\nHordeの名の下に…" (the two-paragraph variant
    -- ships: completeness is checked against VMaNGOS's two-paragraph reward text)
    local fs = Stub.fontString("Good.", "Fonts\\FRIZQT__.TTF", 12, "")
    WFJ.Render.show("quest", "completion", fs, "Good.", "quests", "quest.completion", 791)
    assert.are.equal("実にいいね、Reyn。あらゆる本物のハンターは戦場でのこのバッグの使い方を知ってるものさ。\n\nHordeの名の下に戦わんとするお前の意志に敬礼！", fs:GetText())
    WFJ.Render.release("quest")
    assert.are.equal("Good.", fs:GetText())
  end)

  it("a client without UnitSex / UnitClass still renders: tokens stay literal, token-free text is untouched",
  function()
    local sex, class = _G.UnitSex, _G.UnitClass
    _G.UnitSex, _G.UnitClass = nil, nil
    WFJ.State.names = true -- the sample here is a title
    finally(function() WFJ.State.names = false end)
    local title = Stub.fontString("Kobold Camp Cleanup", "Fonts\\FRIZQT__.TTF", 12, "")
    assert.has_no.errors(function()
      WFJ.Render.show("quest", "title", title, "Kobold Camp Cleanup", "quests", "quest.title", 7)
    end)
    assert.are.equal("コボルドキャンプの掃討", title:GetText())
    local fs = Stub.fontString("Good.", "Fonts\\FRIZQT__.TTF", 12, "")
    assert.has_no.errors(function()
      WFJ.Render.show("quest", "completion", fs, "Good.", "quests", "quest.completion", 791)
    end)
    -- names are on in this test (the title above), so the name inside the line shows in Japanese too
    assert.are.equal("実にいいね、Reyn。あらゆる本物の{class}は戦場でのこのバッグの使い方を知ってるものさ。\n\nホードの名の下に戦わんとするお前の意志に敬礼！", fs:GetText())
    WFJ.Render.release("quest")
    -- the collector reads the same guarded reader: a missing UnitClass is a refusal, not an error
    WFJ.Settings.set("collector.enabled", true)
    assert.are.same({ "refused", "no_player" }, { WFJ.Collector.record("quest", 7, "description", "Kill ten boars.") })
    _G.UnitSex, _G.UnitClass = sex, class
  end)

  it("one player reader: the client's Unknown name is unavailable to both the tokens and the collector",
  function()
    local unknown = _G.UNKNOWNOBJECT
    _G.UNKNOWNOBJECT = "Reyn" -- the stub's player name plays the client's placeholder name
    local fs = Stub.fontString("Good.", "Fonts\\FRIZQT__.TTF", 12, "")
    WFJ.Render.show("quest", "completion", fs, "Good.", "quests", "quest.completion", 791)
    assert.are.equal("実にいいね、{name}。あらゆる本物のハンターは戦場でのこのバッグの使い方を知ってるものさ。\n\nHordeの名の下に戦わんとするお前の意志に敬礼！", fs:GetText())
    WFJ.Render.release("quest")
    WFJ.Settings.set("collector.enabled", true)
    assert.are.same({ "refused", "no_player" }, { WFJ.Collector.record("quest", 8, "description", "Kill ten wolves.") })
    _G.UNKNOWNOBJECT = unknown
  end)

  it("the shipped gossip key of quest text: asked again until the player is known, and per character", function()
    local keyed = WFJ.Lookup.keyed
    local text = "Well met, Reyn. Go now."
    local want = WFJ.Collector.key(text, { name = "Reyn", class = "Hunter", race = "Night Elf" })
    WFJ.Lookup.keyed = function(type_, k) return type_ == "gossip" and k == want and { ja = "x" } or nil end
    local unknown = _G.UNKNOWNOBJECT
    _G.UNKNOWNOBJECT = "Reyn" -- the player record has not loaded: the name is the client's placeholder
    assert.is_nil(WFJ.ShippedGossipKey(text))
    _G.UNKNOWNOBJECT = unknown
    assert.are.equal(want, WFJ.ShippedGossipKey(text)) -- the early miss was not kept
    local name = _G.UnitName
    _G.UnitName = function() return "Ostara" end -- another character: its own keys
    assert.is_nil(WFJ.ShippedGossipKey(text))
    _G.UnitName = name
    assert.are.equal(want, WFJ.ShippedGossipKey(text))
    WFJ.Lookup.keyed = keyed
  end)

  it("fills an unaligned item's placeholders from the live tooltip, on the real shards", function()
    local tt = _G.GameTooltip
    -- The client's own duration strings, as the real one defines them. UIStrings admits a row only when the
    -- client's English matches the English its Japanese was drafted against, so without these the duration
    -- renderer has nothing and a `$D<k>` line fails closed to English. That is the right failure, and is
    -- what every other spec in this file sees (ADR-028).
    _G.INT_SPELL_DURATION_SEC, _G.INT_SPELL_DURATION_MIN = "%d sec", "%d min"
    WFJ.BuildUIIndex()
    finally(function()
      _G.INT_SPELL_DURATION_SEC, _G.INT_SPELL_DURATION_MIN = nil, nil
      WFJ.BuildUIIndex()
    end)
    -- item 117 Tough Jerky, with the value and the duration as placeholders:
    --   "$D1かけて体力を$N1回復します。回復中は座っている必要があります。"
    -- The value and the duration both come out of the line the client is showing, so ONE stored translation
    -- serves every food item at any value, where the baked line it replaced only fitted this one.
    Stub.setItemTooltip(tt, "|Hitem:117:0:0:0:0:0:0:0|h[Tough Jerky]|h",
      { "Tough Jerky", "Use: Restores 61 health over 18 sec. Must remain seated while eating.", "Sell Price: 5c" })
    assert.are.equal("18秒かけて体力を61回復します。回復中は座っている必要があります。",
      _G.GameTooltipTextLeft2:GetText())
    assert.are.equal("Tough Jerky", _G.GameTooltipTextLeft1:GetText())
    assert.are.equal("Sell Price: 5c", _G.GameTooltipTextLeft3:GetText()) -- the stub client defines no SELL_PRICE
    tt:Hide()
    assert.are.equal("Use: Restores 61 health over 18 sec. Must remain seated while eating.",
      _G.GameTooltipTextLeft2:GetText())
    -- a different value is not a mismatch: it fills, so one stored line serves every value
    Stub.setItemTooltip(tt, "|Hitem:117:0:0:0:0:0:0:0|h[Tough Jerky]|h",
      { "Tough Jerky", "Use: Restores 70 health over 18 sec. Must remain seated while eating." })
    assert.are.equal("18秒かけて体力を70回復します。回復中は座っている必要があります。",
      _G.GameTooltipTextLeft2:GetText())
    tt:Hide()
    -- and a different UNIT follows the client, never the corpus (ADR-028)
    Stub.setItemTooltip(tt, "|Hitem:117:0:0:0:0:0:0:0|h[Tough Jerky]|h",
      { "Tough Jerky", "Use: Restores 70 health over 2 min. Must remain seated while eating." })
    assert.are.equal("2分かけて体力を70回復します。回復中は座っている必要があります。",
      _G.GameTooltipTextLeft2:GetText())
    tt:Hide()
  end)

  it("prints the TOC version on /wfj version", function()
    Stub.prints = {}
    SlashCmdList.WFJ("version")
    assert.are.equal(1, #Stub.prints)
    assert.is_truthy(Stub.prints[1]:find(meta.Version, 1, true))
  end)

  it("reports unknown verbs without erroring", function()
    Stub.prints = {}
    SlashCmdList.WFJ("bogus")
    assert.is_truthy(Stub.prints[1]:find("unknown command 'bogus'", 1, true))
  end)

  it("ships no legacy InterfaceOptions branch anywhere in the addon", function()
    for _, rel in ipairs(TOC_ORDER) do
      local src = H.readFile("addon/WoWForeverJapanese/" .. rel)
      assert.is_nil(src:find("InterfaceOptions_AddCategory", 1, true), rel)
      assert.is_nil(src:find("InterfaceOptionsFrame", 1, true), rel)
    end
  end)
end)

-- The word data ships in a second folder the client loads on demand (ADR-119).
describe("the word data folder", function()
  local OFF = { ["readings.enabled"] = false, ["chat.cards"] = false, ["marks.enabled"] = false }
  local function boot(settings)
    Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
    Stub.installQuestAPI(); Stub.installTooltipAPI(); Stub.installGossipAPI(); Stub.installItemTextAPI()
    -- a copy: a test that changes a setting writes into the saved table, and OFF is shared by the tests after it
    local copy = {}
    for k, v in pairs(settings or {}) do copy[k] = v end
    _G.WFJ_DB = { schema = 1, settings = copy }
    local ns = Loader.load("WoWForeverJapanese")
    Stub.fireAll("ADDON_LOADED", "WoWForeverJapanese")
    return ns
  end

  it("lists every word data file in its own TOC and none in the addon's", function()
    local main = Loader.tocFiles(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
    for _, f in ipairs(main) do
      local word = f:find("^Data/Reading/") or f:find("^Data/Gloss/") or f:find("^Data/English/")
        or f:find("^Data/Freq/") or (f:find("^Data/Chat/") and f ~= "Data/Chat/Chat_list.lua")
      assert.is_falsy(word, f)
    end
    local words = Loader.tocFiles(H.WORDS_DIR .. "/" .. H.WORDS_ADDON .. ".toc")
    assert.are.equal("Words.lua", words[1])
    assert.is_true(#words > 1000)
    local toc = H.readFile("addon/WoWForeverJapanese_Words/WoWForeverJapanese_Words.toc")
    assert.is_truthy(toc:find("\n## LoadOnDemand: 1\n", 1, true))
    assert.is_truthy(toc:find("\n## Dependencies: WoWForeverJapanese\n", 1, true))
    local interface = H.readFile("addon/WoWForeverJapanese/WoWForeverJapanese.toc"):match("## Interface: ([^\n]+)")
    assert.are.equal(interface, toc:match("## Interface: ([^\n]+)"))
  end)

  it("loads at login with the word features on, as shipped", function()
    local ns = boot()
    assert.are.equal(1, Stub.wordLoads)
    assert.is_true(ns.WordData.loaded())
    assert.is_true(ns.Data.count("reading") > 0)
    assert.is_true(ns.Data.count("gloss") > 0)
    assert.is_true(ns.WordFrequency.count("ja") > 0)
  end)

  it("logs nothing on a good load and builds no frequency list before the first read", function()
    Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
    Stub.installQuestAPI(); Stub.installTooltipAPI(); Stub.installGossipAPI(); Stub.installItemTextAPI()
    _G.WFJ_DB = { schema = 1, settings = {} }
    local ns = Loader.load("WoWForeverJapanese")
    -- the first read of the list during the login, for a failure to name
    local readFrom, original = nil, {}
    for _, name in ipairs({ "count", "rank", "at", "usesAt", "forms", "read" }) do
      local fn = ns.WordFrequency[name]
      original[name] = fn
      ns.WordFrequency[name] = function(...)
        readFrom = readFrom or debug.traceback("frequency list read (" .. name .. ") from", 2)
        return fn(...)
      end
    end
    Stub.fireAll("ADDON_LOADED", "WoWForeverJapanese")
    for _, e in ipairs(WFJ_Log.entries) do assert.are_not.equal("worddata", e.kind, e.msg) end
    -- the list is built on first use, not at login
    local function upvalue(fn, wanted)
      for i = 1, 30 do
        local name, value = debug.getupvalue(fn, i)
        if name == nil then return nil end
        if name == wanted then return value end
      end
    end
    local lists = upvalue(upvalue(original.count, "build"), "lists")
    assert.is_table(lists)
    assert.is_nil(next(lists), readFrom)
    assert.is_true(ns.WordFrequency.count("ja") > 0)
    assert.is_not_nil(next(lists))
  end)

  it("stays unloaded with every word feature off, the phrase book still working", function()
    local ns = boot(OFF)
    assert.are.equal(0, Stub.wordLoads)
    assert.are.equal(0, ns.Data.count("reading"))
    assert.is_true(ns.Data.count("phrase") > 0) -- the hand-written chat list ships with the addon
    assert.are.equal(0, #(ns.initErrors or {}))
  end)

  it("loads when a word window opens, and works the frequency list out again", function()
    local ns = boot(OFF)
    assert.are.equal(0, ns.WordFrequency.count("ja")) -- read before the data was there
    ns.State.fire("wordsWanted")
    assert.are.equal(1, Stub.wordLoads)
    assert.is_true(ns.WordFrequency.count("ja") > 0)
  end)

  for _, window in ipairs({ "WordsWindow", "StudyWindow", "KnownWordsWindow", "ChatWordsWindow" }) do
    it("loads when the " .. window .. " opens with every word feature off", function()
      local ns = boot(OFF)
      pcall(ns[window].open) -- the ask comes first; the stub lacks some of the window's frame templates
      assert.are.equal(1, Stub.wordLoads)
    end)
  end

  -- the voice panel's marks then light the recording's parts
  it("leaves it unloaded for a voiced line with every word feature off", function()
    local ns = boot(OFF)
    ns.VoicePanelText.pageSpans({ kind = "quest", id = 1, ja = "テスト" }, nil, "テスト")
    assert.are.equal(0, Stub.wordLoads)
    assert.is_false(ns.WordData.loaded())
  end)

  it("loads a word window's ask put off by a fight once the fight is over", function()
    local ns = boot(OFF)
    Stub.combat = true
    ns.State.fire("wordsWanted")
    assert.are.equal(0, Stub.wordLoads)
    Stub.combat = false
    Stub.fireAll("PLAYER_REGEN_ENABLED")
    assert.are.equal(1, Stub.wordLoads)
  end)

  it("loads when a word feature is turned on, after a fight when it is turned on in one", function()
    local ns = boot(OFF)
    Stub.combat = true
    ns.Settings.set("chat.cards", true)
    assert.are.equal(0, Stub.wordLoads)
    Stub.combat = false
    Stub.fireAll("PLAYER_REGEN_ENABLED")
    assert.are.equal(1, Stub.wordLoads)
    assert.is_true(ns.WordData.loaded())
  end)

  it("turns the folder back on and loads it when it was unticked in the addon list", function()
    Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
    Stub.installQuestAPI(); Stub.installTooltipAPI(); Stub.installGossipAPI(); Stub.installItemTextAPI()
    Stub.wordsDisabled = true
    _G.WFJ_DB = { schema = 1, settings = {} }
    local ns = Loader.load("WoWForeverJapanese")
    Stub.fireAll("ADDON_LOADED", "WoWForeverJapanese")
    assert.is_false(Stub.wordsDisabled)
    assert.is_true(ns.WordData.loaded())
    assert.is_true(ns.Data.count("reading") > 0)
  end)

  it("shows no word data, raises nothing and logs once with the folder missing", function()
    Stub.install(H.ADDON_DIR .. "/WoWForeverJapanese.toc")
    Stub.installQuestAPI(); Stub.installTooltipAPI(); Stub.installGossipAPI(); Stub.installItemTextAPI()
    Stub.wordsMissing = true
    _G.WFJ_DB = { schema = 1, settings = {} }
    local ns = Loader.load("WoWForeverJapanese")
    Stub.fireAll("ADDON_LOADED", "WoWForeverJapanese")
    assert.is_false(ns.WordData.loaded())
    assert.are.equal(0, ns.Data.count("reading"))
    assert.are.equal(0, #(ns.initErrors or {}))
    local logged = 0
    for _, e in ipairs(WFJ_Log.entries) do if e.kind == "worddata" then logged = logged + 1 end end
    assert.are.equal(1, logged)
  end)

  it("keeps the last Anki export when the word data never loaded", function()
    local ns = boot(OFF)
    _G.WFJ_Anki = { kept = true }
    Stub.fireAll("PLAYER_LOGOUT")
    assert.are.equal(0, Stub.wordLoads, Stub.wordLoadTrace)
    assert.is_false(ns.WordData.loaded())
    assert.is_true(_G.WFJ_Anki.kept)
  end)
end)
