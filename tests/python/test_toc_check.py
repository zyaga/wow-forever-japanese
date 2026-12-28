from pathlib import Path

from wfj.cmd import toc_check

TOC = "addon/WoWForeverJapanese/WoWForeverJapanese.toc"
CLIENTS = "pipeline/clients.toml"


def test_real_toc_fields_and_load_order(root):
    meta, files = toc_check.parse_toc(root / TOC)
    assert meta["Version"] == "@project-version@"
    assert meta["SavedVariables"] == "WFJ_DB, WFJ_Collector, WFJ_Log, WFJ_Words, WFJ_Study, WFJ_ChatWords, WFJ_Known, WFJ_Anki"
    assert meta["Interface"].isdigit()
    # An icon for the AddOn List (a client icon Blizzard's own Vanilla/QuestInfo.xml references) and Notes
    # that say where the settings are.
    assert meta["IconTexture"] == "Interface\\AddOns\\WoWForeverJapanese\\Media\\icon"
    assert "Esc > Options > AddOns" in meta["Notes"]
    assert "Hold Alt to see" not in meta["Notes"]
    # Dependency order as shipped: Core, then Data, the generated block, the Lookup slot, then the UI modules.
    head = ["Core/ErrorLog.lua", "Core/Const.lua", "Core/Compat.lua", "Core/Normalize.lua", "Core/Hash.lua", "Core/Data.lua"]
    tail = [
        "Core/Lookup.lua", "Core/Names.lua", "Core/Readings.lua", "Core/Glosses.lua",
        "Core/Align.lua", "Core/State.lua", "Core/Settings.lua",
        "Core/Voice.lua",  # the voice packs' registry, before the settings that read it
        "Core/ErrorVoices.lua",  # the voices the character's error lines may speak in, and that setting
        "Core/VoiceQueue.lua",  # the voice panel's order and choices
        "Core/Modifier.lua",
        "Core/Placeholders.lua", "Core/Translator.lua", "Core/UIStringKeys.lua", "Core/UIStrings.lua",
        "Core/Objectives.lua",  # objective lines
        "Core/SurfaceState.lua",
        "Core/Collector.lua", "Core/CollectorSend.lua", "Core/CollectorRemind.lua",  # the collector, its send, its reminder
        "Core/Intro.lua",  # whether the first-install window is owed
        "Core/Words.lua",  # the saved word list
        "Core/AnkiExport.lua",  # the list ready-made for the Anki add-on
        # word status: how often a word is used, its status, the score, the mark plan, the import
        "Core/WordData.lua", "Core/WordFrequency.lua", "Core/WordStatus.lua", "Core/WordTally.lua", "Core/WordScore.lua",
        "Core/WordMarks.lua",
        "Core/WordImport.lua",
        "Core/ChatWords.lua", "Core/ChatPhrases.lua",  # the words and phrases of the chat tools
        "Core/Fsrs.lua", "Core/Study.lua",  # studying it: the memory model, then the queue
        "Core/RecentLines.lua", "Core/Reports.lua", "Core/ReportText.lua",  # fix reports
        "Core/Diag.lua", "Core/Perf.lua", "Core/Slices.lua",  # the problem log, its timing, long work in slices
        "Core/BugReport.lua",  # the bug report link
        "UI/Font.lua", "UI/Frames.lua", "UI/ReadingPopup.lua", "UI/Readings.lua", "UI/WordSave.lua", "UI/WordMarks.lua", "UI/Render.lua",
        "UI/VoicePlayer.lua",  # voice playback, after Render that starts a line
        # the voice panel: its looks, head and text before the panel that uses them
        "UI/VoicePanelLooks.lua", "UI/VoicePanelHead.lua", "UI/VoicePanelText.lua",
        "UI/StudyVoice.lua",  # a saved word's sentence from the packs, after the timing it reads
        "UI/VoicePanel.lua",
        "UI/VoiceQuestLog.lua",  # the quest log's button and the remembered speaker
        "UI/VoiceErrors.lua",
        "UI/ButtonText.lua", "UI/Labels.lua", "UI/NameLabels.lua", "UI/NamePlateSetting.lua",
        "UI/TextWatch.lua",  # ADR-058: text followed from our own frame
        "UI/HtmlText.lua",
        "UI/PlayerText.lua",  # a player's own text in the bundled face, after the font and the HTML adapter
        "UI/IconPicker.lua",  # the labels every name-and-icon popup shares, before the windows that have one
        "UI/LoadOnDemand.lua",
        "UI/HelpTooltip.lua", "UI/TooltipData.lua",
        # ADR-030: shared helpers
        "UI/SettingsKeys.lua", "UI/LabelTree.lua", "UI/TooltipLines.lua",
        "UI/Character.lua", "UI/Reputation.lua", "UI/Skills.lua",
        "UI/PvPRank.lua",  # camelot's PvP rank panel
        "UI/SpellBook.lua",
        "UI/SpellBookNames.lua",  # the spellbook page's Japanese drawn over the game's own, an experiment (ADR-058)
        "UI/Talents.lua", "UI/Trainer.lua", "UI/GossipChrome.lua", "UI/Merchant.lua", "UI/Bank.lua",
        "UI/Bags.lua", "UI/Mail.lua", "UI/Friends.lua",
        "UI/FriendsTooltip.lua",  # the friends list's own tooltip
        "UI/Communities.lua",
        # the rest of the Communities window
        "UI/CommunitiesKit.lua", "UI/CommunitiesFrame.lua", "UI/CommunitiesGuild.lua", "UI/ClubFinder.lua",
        "UI/ClubFinderApplicants.lua", "UI/CommunitiesDialogs.lua", "UI/Raid.lua",
        "UI/MicroMenu.lua",
        "UI/Gamepad.lua", "UI/Menus.lua", "UI/MenusTags.lua", "UI/MenusUnit.lua", "UI/MenusUntagged.lua",  # menu entries; Gamepad loads before MenusUntagged
        "UI/HelpTips.lua",  # HelpTip callouts
        "UI/QuestFrame.lua", "UI/QuestMap.lua",
        "UI/TimeLine.lua",  # the cooldown countdown, before the tooltips that write it
        "UI/Tooltip.lua",
        "UI/TooltipUnit.lua",  # the unit mouseover lines
        "UI/TooltipFreeze.lua",  # the frozen copy of a tooltip, after the tooltips it reads
        "UI/GameMenu.lua", "UI/Gossip.lua",
        "UI/ItemText.lua",  # the book window
        "UI/DialogueUI.lua", "UI/DialogueUIFrames.lua", "UI/DialogueUIBook.lua",  # Dialogue UI's windows, when it is installed
        # ADR-030: every other Forever window
        "UI/Professions.lua", "UI/Crafting.lua", "UI/CustomerOrders.lua", "UI/QuestTimer.lua", "UI/Trade.lua",
        "UI/Loot.lua", "UI/GroupLoot.lua", "UI/Taxi.lua", "UI/Tabard.lua", "UI/Petition.lua",
        "UI/GuildRegistrar.lua", "UI/DressUp.lua", "UI/CastingBar.lua", "UI/MapLegend.lua", "UI/WorldMap.lua",
        "UI/MapPins.lua", "UI/FlightMap.lua", "UI/BattlefieldMap.lua", "UI/Tracker.lua", "UI/AuctionHouse.lua",
        "UI/BarberShop.lua", "UI/BlackMarket.lua", "UI/Currency.lua", "UI/CurrencyTransfer.lua",
        "UI/GuildBank.lua", "UI/GuildControl.lua", "UI/GuildRename.lua", "UI/ItemInteraction.lua",
        "UI/ItemSocketing.lua", "UI/ItemUpgrade.lua", "UI/ObliterumForge.lua", "UI/ScrappingMachine.lua",
        "UI/Stable.lua", "UI/SubscriptionInterstitial.lua", "UI/Transmog.lua", "UI/Achievement.lua",
        "UI/Calendar.lua", "UI/ClickBinding.lua", "UI/Collections.lua", "UI/MountJournal.lua", "UI/PetJournal.lua",
        "UI/Wardrobe.lua", "UI/Inspect.lua", "UI/Legacy.lua", "UI/Statistics.lua", "UI/Widgets.lua", "UI/Macro.lua", "UI/SpellSearch.lua",
        "UI/TimeManager.lua", "UI/CombatText.lua", "UI/CooldownViewer.lua", "UI/DamageMeter.lua",
        "UI/DeathRecap.lua", "UI/GamepadEdit.lua", "UI/HudLabels.lua", "UI/HudTips.lua", "UI/Minimap.lua",
        "UI/PvPMatch.lua", "UI/QueueStatus.lua", "UI/RaidManager.lua", "UI/UnitFrames.lua", "UI/GroupFinder.lua",
        "UI/Channels.lua", "UI/QuickJoin.lua", "UI/RecentAllies.lua", "UI/SocialUI.lua", "UI/RecruitAFriend.lua",
        "UI/ReportFrame.lua", "UI/HelpFrame.lua", "UI/StatusNotices.lua", "UI/BNetToast.lua",
        "UI/SettingsPanel.lua", "UI/SettingsTutorials.lua", "UI/QuickKeybind.lua",
        "UI/ColorPicker.lua", "UI/ChatConfig.lua", "UI/TextToSpeech.lua", "UI/ChatTabs.lua", "UI/CombatLog.lua",
        "UI/AddonList.lua", "UI/ScriptErrors.lua", "UI/Splash.lua", "UI/EventTrace.lua", "UI/ChromieTime.lua",
        "UI/Alerts.lua", "UI/Errors.lua", "UI/ChatSystem.lua", "UI/ChatUnlisted.lua", "UI/ChatInput.lua", "UI/Speech.lua", "UI/BossBanner.lua", "UI/Cinematic.lua",
        "UI/Subtitles.lua", "UI/CoinPickup.lua", "UI/CombatFeedback.lua",
        "UI/EquipmentFlyout.lua", "UI/GhostFrame.lua", "UI/GuildInvite.lua", "UI/InstanceAbandon.lua",
        "UI/LootHistory.lua", "UI/LossOfControl.lua", "UI/MajorFactionToast.lua",
        "UI/PartyPose.lua", "UI/PetHappiness.lua", "UI/PlayerChoice.lua", "UI/ReadyCheck.lua", "UI/StackSplit.lua",
        "UI/StreamingIcon.lua", "UI/ZoneText.lua",
        "UI/Tutorial.lua",  # the tutorial popup
        "UI/NewPlayerTutorial.lua",
        "UI/Popups.lua",
        "UI/Scan.lua",
        # the settings pages' copy, widgets, key capture, the modifier's override binding, the AddOn List button
        "UI/OptionsText.lua", "UI/OptionsWidgets.lua", "UI/KeyCapture.lua", "UI/BindingNames.lua",
            "UI/FixWindow.lua", "UI/CollectorSendWindow.lua", "UI/WordsWindow.lua", "UI/StudyWindow.lua",
            # the chat tools: word cards, the copy icon, phrase lines, the phrase book, the player's own words
            "UI/ChatLines.lua", "UI/ChatCards.lua", "UI/ChatCopy.lua", "UI/ChatPhraseLines.lua", "UI/PhraseBook.lua",
            "UI/ChatWordsWindow.lua",
            "UI/ChatMarks.lua", "UI/KnownWordsWindow.lua",  # word status marks on chat, the known words window
            "UI/CollectorReminder.lua", "UI/IntroWindow.lua",
            "UI/ReportWindow.lua",
            "UI/MinimapButton.lua",  # the minimap button
            "UI/RevealBinding.lua",
        "UI/AddonListButton.lua", "UI/Options.lua", "UI/Slash.lua", "Main.lua",
    ]
    assert files[: len(head)] == head and files[-len(tail) :] == tail
    generated = files[len(head) : -len(tail)]
    assert generated[:3] == ["Data/Meta.lua", "Data/Vectors.lua", "Data/ErrorSounds.lua"]
    assert all(f.startswith("Data/") and (root / "addon/WoWForeverJapanese" / f).is_file() for f in generated)
    assert generated == sorted(
        generated,
        key=lambda f: (
            ["Meta", "Vectors", "ErrorSounds", "Displays", "SpellShapes", "SpellIncludes", "Quest", "Item", "Spell", "Objective", "Area", "Gossip", "Book", "UI",
             "English", "Reading", "Gloss", "Chat", "Freq", "Names"].index(
                f.split("/")[1].split("_")[0].replace(".lua", "")
            ),
            f,
        ),
    )


def test_real_toc_passes(root):
    assert toc_check.check(root / TOC, root / CLIENTS) == []
    assert toc_check.run([str(root / TOC), str(root / CLIENTS)]) == 0


def test_interface_mismatch_fails(root, tmp_path: Path):
    bad = tmp_path / "clients.toml"
    bad.write_text('[forever]\ninterface = 99999\ntested = "x"\n', encoding="utf-8")
    problems = toc_check.check(root / TOC, bad)
    assert any("Interface" in p for p in problems)
    assert toc_check.run([str(root / TOC), str(bad)]) == 1


def test_the_word_data_toc_passes_and_follows_the_client(root, tmp_path: Path):
    """The word data folder (ADR-119) saves nothing, so it needs no SavedVariables, but its Interface is checked like
    the addon's: a stale one makes the client refuse it as out of date."""
    words = root / "addon/WoWForeverJapanese_Words/WoWForeverJapanese_Words.toc"
    assert toc_check.check(words, root / CLIENTS) == []
    bad = tmp_path / "clients.toml"
    bad.write_text('[forever]\ninterface = 99999\ntested = "x"\n', encoding="utf-8")
    assert any("Interface" in p for p in toc_check.check(words, bad))


def test_missing_required_field_fails(root, tmp_path: Path):
    toc = tmp_path / "x.toc"
    toc.write_text("## Interface: 11509\n## Title: x\nMain.lua\n", encoding="utf-8")
    problems = toc_check.check(toc, root / CLIENTS)
    assert "missing ## Version" in problems and "missing ## SavedVariables" in problems


def test_usage_error():
    assert toc_check.run(["only-one-arg"]) == 1
