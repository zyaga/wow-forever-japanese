# Coverage: how much of the game ships in Japanese

> **Generated** by `make coverage` (`pipeline/wfj/dev/coverage.py`) on 2026-12-22 at commit `c56b2459e`.
> Do not edit by hand: every pull request that changes `data/` re-runs it. Measured from
> the English the Forever client serves, every line of it; a line that is only a
> name, a placeholder quest or a picture-only page counts as done (nothing to translate).

## Translation

| Surface | English lines | Ship Japanese | Nothing to translate | Done | Not yet |
|---|---|---|---|---|---|
| Quest text | 25,328 | 25,311 | 17 | 100.0% | 0 |
| NPC dialogue (gossip, speech) | 12,365 | 12,359 | 5 | 100.0% | 1 |
| Book / letter pages | 1,257 | 1,205 | 52 | 100.0% | 0 |
| Quest objective lines | 743 | 623 | 120 | 100.0% | 0 |
| Exploration / event objectives | 249 | 247 | 2 | 100.0% | 0 |
| Item descriptions | 10,873 | 10,871 | 0 | 100.0% | 2 |
| Spell tooltips + auras | 26,727 | 26,671 | 1 | 99.8% | 55 |
| Interface strings | 16,340 | 16,340 | 0 | 100.0% | 0 |
| **All** | **93,882** | | | **99.9%** | **58** |

Lines shipped as their English under a maintainer ruling (`ruling: accept`, for names, classes,
professions, internal strings): quest 340, gossip 94, item 927, spell 439, ui 313.

### Nothing to translate (counted as done)

| Surface | Why | Lines |
|---|---|---|
| Quest objective lines | name only (`pipeline/objective_names.txt`) | 120 |
| Exploration / event objectives | name only (`pipeline/area_names.txt`) | 2 |
| Quest text | a bare label: a name or a one-word placeholder (ships as the English) | 9 |
| Quest text | placeholder quest (never shown) | 8 |
| NPC dialogue (gossip, speech) | left English with its reason in `pipeline/gossip_left_english.txt` | 5 |
| Book / letter pages | Missing Text / picture-only page | 49 |
| Book / letter pages | picture-only or cipher page | 2 |
| Book / letter pages | a bare label: names and numbers only (ships as the English) | 1 |
| Spell tooltips + auras | a template that prints nothing (`$@null`) | 1 |

### What is not done yet

| Surface | Why | Lines |
|---|---|---|
| NPC dialogue (gossip, speech) | rejected: not_japanese | 1 |
| Item descriptions | no Japanese yet: the template cannot be drafted (branch_slots_unclear) | 1 |
| Item descriptions | no Japanese yet: the template has too many optional parts for one translation | 1 |
| Spell tooltips + auras | no Japanese yet: the template includes a spell the Forever tables do not hold | 35 |
| Spell tooltips + auras | no Japanese yet: the template has too many optional parts for one translation | 8 |
| Spell tooltips + auras | no Japanese yet: the template uses a template code the pipeline cannot place () | 3 |
| Spell tooltips + auras | no Japanese yet: the template names the aura's caster, which only the game knows | 2 |
| Spell tooltips + auras | no Japanese yet: the template includes an aura without saying which spell's | 2 |
| Spell tooltips + auras | no Japanese yet: the template uses a template code the pipeline cannot place (auradesc) | 2 |
| Spell tooltips + auras | no Japanese yet: the template does not say how many values it prints | 1 |
| Spell tooltips + auras | no Japanese yet: the template cannot be drafted (inclusion_cycle 1299778) | 1 |
| Spell tooltips + auras | no Japanese yet: the template cannot be drafted (branch_slots_unclear) | 1 |

### Interface lines left English, by reason

Every interface line in `pipeline/ui_exclusions.txt`, by the kind of reason it carries.
A reason that fits no category fails a test instead of dropping out of the count. The reasons
checked against the Forever client cite the file, table or disposition that proves the line
never shows, or the key that already shows the same English.

| Reason | Lines |
|---|---|
| Not on Forever (a retail-era system, a gated addon, an empty client table) | 1,294 |
| Spoken by screen narration or text-to-speech, never drawn | 101 |
| A slash command word or its argument | 122 |
| Shown through another key with the same English | 13 |
| A link label, or a line that is only a link | 20 |
| No words of its own (markup, numbers, punctuation, an abbreviation) | 227 |
| A name, or text the player types or edits | 161 |
| No Forever file writes it (a C-side line of other content) | 9 |
| A chat, error or system line another surface owns | 20 |
| Regex noise: a string no screen shows | 43 |
| Left as the client writes it: the addon's text there would block a protected action | 316 |
| A composite line no form renders | 14 |
| A glossary decision: the English word is the Japanese one | 1 |
| Decided per key: the reason names the client file | 67 |
| **All** | **2,408** |

## Served text inventory

Every text column the client serves on 1.60.1.71542 (`pipeline/served_columns.txt`: its
tables, hotfixes and server caches), with the disposition
`pipeline/served_dispositions.txt` gives it.
Lines are non-empty values; a server cache counts the records this install holds.

| Disposition | Columns | Lines |
|---|---|---|
| Shipped through a surface above | 71 | 87,680 |
| Names (stay English) | 55 | 89,621 |
| Internal (never printed) | 98 | 457,434 |
| No place in the Forever client | 30 | 1,912 |
| Same text as another column | 6 | 12,121 |
| Empty on this build | 3 | 0 |

### Every column

| Column | Disposition | Lines | Why |
|---|---|---|---|
| `achievement.f0` | surface:ui:AchievementDescription | 394 | Description_lang |
| `achievement.f1` | surface:ui:AchievementTitle | 438 | Title_lang |
| `achievement.f2` | surface:ui:AchievementReward | 130 | Reward_lang |
| `achievement_category.f0` | surface:ui:AchievementCategory | 56 | Name_lang |
| `animkitboneset.f0` | internal | 18 | animation bone set names |
| `areaconditionaldata.f0` | names | 2 | place names (The Drunken Dwarf) |
| `areapoi.f0` | names | 372 | place names (Anvilmar, Brill) |
| `areapoi.f1` | surface:ui:AreaPoiDescription | 150 | Description_lang: map point tooltip lines (zone and faction names stay English) |
| `areapoistate.f0` | surface:ui:AreaPoiState | 17 | Description_lang |
| `areatable.f0` | internal | 1,390 | ZoneName: CamelCase tokens (DunMorogh) |
| `areatable.f1` | names | 1,390 | AreaName_lang: zone and subzone names |
| `auctionhouse.f0` | names | 24 | auction house names (Stormwind Auction House) |
| `availablesuperdistrict.f0` | no-display | 6 | ruleset names, realm list (blizzard_gluexml superdistrict.lua) |
| `availablesuperdistrict.f1` | no-display | 6 | ruleset descriptions, realm list (blizzard_gluexml superdistrict.lua) |
| `availablesuperdistrict.f2` | internal | 1 | atlas names (Mode-Selection-Card-Hardcore) |
| `availablesuperdistrict.f3` | internal | 1 | atlas names |
| `bannedaddons.f0` | internal | 69 | addon names the client refuses to load |
| `bannedaddons.f1` | internal | 63 | addon version strings |
| `barbershopstyle.f0` | no-display | 1,051 | legacy table: the barber shop reads ChrCustomization only (C_BarberShop.GetAvailableCustomizations) |
| `battlemasterlist.f0` | names | 9 | battleground names |
| `battlemasterlist.f2` | no-display | 4 | PvP UI descriptions; blizzard_pvpui.toc excludes camelot |
| `battlemasterlist.f3` | no-display | 5 | PvP UI descriptions; blizzard_pvpui.toc excludes camelot |
| `battlepaycurrency.f0` | internal | 54 | currency codes (USD) |
| `battlepaycurrency.f1` | internal | 42 | price formats ($%s) |
| `battlepaycurrency.f2` | internal | 42 | price formats |
| `battlepaycurrency.f3` | no-display | 41 | blizzard_catalogshop.toc and blizzard_storeui.toc declare UseSecureEnvironment: 1 |
| `broadcasttext.f0` | surface:ui:BroadcastText | 114 | Text_lang: the archive's rows (cinematic subtitles) |
| `cfg_categories.f0` | internal | 100 | realm list categories (glue screen) |
| `cfg_datacenterlocality.f0` | internal | 9 | data center names |
| `cfg_regions.f0` | internal | 249 | region codes |
| `cfg_regions.f1` | internal | 16 | region names (DEV, Alpha) |
| `characterserviceinfo.f0` | no-display | 9 | character services, glue screens (blizzard_glueparent characterservices*.lua); blizzard_classtrial is standard-only |
| `characterserviceinfo.f1` | no-display | 9 | character services, glue screens |
| `characterserviceinfo.f2` | no-display | 5 | character services, glue screens |
| `chartitles.f0` | names | 41 | player titles (Bloodsail Admiral %s), names |
| `chartitles.f1` | names | 41 | player titles, female form |
| `chatchannels.f0` | names | 20 | channel names (General - %s); UI/Channels.lua keeps channel names English |
| `chatchannels.f1` | names | 20 | channel names (Trade) |
| `chatprofanity.f0` | internal | 3,748 | profanity filter list |
| `chrclasses.f0` | names | 9 | class names |
| `chrclasses.f1` | internal | 9 | class tokens (WARRIOR) |
| `chrclasses.f2` | names | 9 | class names |
| `chrclasses.f4` | internal | 9 | pet tokens (PET) |
| `chrclasses.f5` | no-display | 9 | character create class descriptions (blizzard_charactercreate, AllowLoad: Glue) |
| `chrclasses.f8` | names | 9 | class names, female form |
| `chrclasses.f9` | names | 9 | class names, male form |
| `chrcustomization.f0` | no-display | 76 | no reader; option labels come from ChrCustomizationOption |
| `chrcustomizationcategory.f0` | surface:ui:CustomizationCategory | 62 | CategoryName_lang |
| `chrcustomizationchoice.f0` | surface:ui:CustomizationChoice | 5,333 | Name_lang |
| `chrcustomizationoption.f0` | surface:ui:CustomizationOption | 1,170 | Name_lang |
| `chrcustomizationreq.f0` | surface:ui:CustomizationSource | 13 | ReqSource_lang |
| `chrraceracialability.f0` | internal | 40 | developer names (Human - Active - Will to Survive) |
| `chrraceracialability.f1` | no-display | 40 | character create racial ability text (blizzard_charactercreate, AllowLoad: Glue) |
| `chrraceracialability.f2` | no-display | 40 | character create racial ability text (blizzard_charactercreate, AllowLoad: Glue) |
| `chrraces.f0` | internal | 58 | two-letter race codes (Hu) |
| `chrraces.f1` | names | 58 | race names |
| `chrraces.f10` | no-display | 34 | character create race descriptions (blizzard_charactercreate, AllowLoad: Glue) |
| `chrraces.f11` | names | 26 | race kind names (Elf) |
| `chrraces.f13` | internal | 26 | lower-case race kind tokens |
| `chrraces.f2` | names | 58 | race names |
| `chrraces.f3` | names | 9 | race names |
| `chrraces.f4` | internal | 58 | lower-case race tokens for file names (human) |
| `chrraces.f5` | internal | 9 | lower-case race tokens |
| `chrraces.f6` | names | 35 | race names |
| `chrraces.f8` | internal | 26 | lower-case race tokens (sin'dorei) |
| `chrspecialization.f0` | names | 10 | specialization names |
| `chrspecialization.f1` | names | 10 | specialization names |
| `chrspecialization.f2` | internal | 1 | a developer string (I'm a pet!) |
| `clientsettings.f0` | internal | 8 | setting names (CMAA2) |
| `collectablesourceinfo.f0` | internal | 1,283 | developer labels (Item Appearance: (63286) - ...) |
| `collectablesourcevendorsparse.*` | internal | 0 | a secondary-key sparse table the reader cannot open; its name and siblings (collectablesourceinfo) hold developer labels only |
| `configurationwarning.f0` | no-display | 8 | login screen hardware warnings (glue) |
| `covenant.f0` | internal | 2 | [DNT] rows (do not translate) |
| `covenant.f1` | internal | 2 | [DNT] |
| `creature.f0` | names | 180 | companion and creature names |
| `creature.f2` | names | 3 | a creature title (Lord of Terror) |
| `creaturefamily.f0` | names | 27 | pet family names (docs/research/2026-09-26-client-table-text.md) |
| `creaturetype.f0` | surface:ui:CreatureType | 13 | Name_lang |
| `criteriatree.f0` | surface:ui:CriteriaText | 5,661 | Description_lang: achievement and Legacy criteria (the achievements' own trees) |
| `currencycategory.f0` | surface:ui:CurrencyCategory | 6 | Name_lang |
| `currencytypes.f0` | names | 9 | Name_lang: currency names (Honor Points, Darkmoon Prize Ticket) |
| `currencytypes.f1` | surface:ui:CurrencyDescription | 8 | Description_lang |
| `datatagxrecord.f0` | internal | 210 | tag tokens (HouseDecor) |
| `difficulty.f0` | surface:ui:Difficulty | 22 | Name_lang |
| `dungeonencounter.f0` | names | 365 | boss names |
| `emotes.f0` | internal | 124 | animation tokens (ONESHOT_TALK) |
| `emotestext.f0` | internal | 255 | slash tokens (AGREE) |
| `emotestextdata.f0` | surface:ui:EmoteText | 1,334 | Text_lang |
| `exhaustion.f0` | surface:ui:RestState | 5 | Name_lang (the XXX developer rows never listed) |
| `exhaustion.f1` | internal | 4 | GlobalStrings keys (COMBATLOG_XPGAIN_EXHAUSTION1) |
| `faction.f0` | names | 253 | Name_lang |
| `faction.f1` | surface:ui:FactionDescription | 59 | Description_lang |
| `factiongroup.f0` | names | 4 | Player, Alliance, Horde, Monster |
| `factiongroup.f1` | names | 2 | Alliance, Horde |
| `friendshipreputation.f0` | names | 1 | Rank Points: the PvP rank currency's name |
| `friendshipreputation.f1` | surface:ui:FriendshipGain | 1 | StandingModified_lang: You gain %d Rank Points. |
| `gamemode.f0` | internal | 6 | mode tokens (wfhc, standard) |
| `gameobjects.f0` | names | 1,421 | object names (Old Coast Road) |
| `gametips.f0` | no-display | 72 | loading screen tips are drawn by the client, not by a Lua frame an addon can reach (only the showLoadingScreenTips CVar, blizzard_settingsdefinitions_frame/camelot/interfaceoverrides.lua:67) |
| `globalcolor.f0` | internal | 337 | colour constant names |
| `globalstrings.f0` | internal | 27,403 | BaseTag: the key, not shown |
| `globalstrings.f1` | surface:ui:GlobalStrings | 27,360 | TagText_lang, inventoried key by key in pipeline/ui_inventory.txt (ui_keys.txt or ui_exclusions.txt) |
| `gmsurveyanswers.f0` | no-display | 83 | no GM survey frame (blizzard_wowsurveyui/blizzard_wowsurveyui.lua:12) |
| `gmsurveyquestions.f0` | no-display | 25 | no GM survey frame; surveys open on the web (blizzard_wowsurveyui/blizzard_wowsurveyui.lua:12) |
| `groupfinderactivity.f0` | surface:ui:LfgActivity | 109 | FullName_lang (dungeon names stay English; the curated list keeps the rest) |
| `groupfinderactivity.f1` | covered-by:groupfinderactivity.f0 | 109 | ShortName_lang: the same dungeon names, shortened |
| `groupfinderactivitygrp.f0` | surface:ui:LfgActivityGroup | 7 | Name_lang |
| `groupfindercategory.f0` | surface:ui:LfgCategory | 5 | Name_lang |
| `hash-c842493a.*` | internal | 0 | a hotfix-only table the listfile does not name; no strings on 1.60.1.70532, 1.60.1.70707 or 1.60.1.70790, where its rows are one 4-byte number each, its own id (3 rows, then 2, then 9; recheck when the row count moves) |
| `holidaydescriptions.f0` | surface:ui:HolidayDescription | 17 | Description_lang |
| `holidaynames.f0` | names | 16 | Name_lang: event names (Darkmoon Faire) |
| `hotfixes.f0` | internal | 94,580 | Hotfixes.db2: the client's own hotfix record, each value a table name (NAMESPROFANITY, NAMESRESERVED, QUESTV2, SPELL, …: 184 distinct over 17,219 rows on 1.60.1.70685); first read as text on that build, never shown |
| `itembagfamily.f0` | no-display | 24 | Lua reads only the family number (C_Container.GetContainerNumFreeSlots); no reader prints the name |
| `itemclass.f0` | no-display | 17 | the camelot auction data (blizzard_auctionhouseui/camelot/blizzard_auctiondata.lua) uses GlobalStrings categories; the class-only branch (shared/blizzard_auctiondata.lua:93-94) is never reached |
| `itemlimitcategory.f0` | names | 32 | item names (Signet Ring of the Bronze Dragonflight) |
| `itemnamedescription.f0` | surface:ui:ItemNameDescription | 92 | Description_lang |
| `itempetfood.f0` | surface:ui:PetFood | 8 | Name_lang: pet diet words |
| `itemsearchname.f0` | covered-by:itemsparse.f0 | 11,989 | item names again, for the search index; the names in itemsparse.f4 stay English and this table carries nothing else |
| `itemset.f0` | names | 545 | item set names (The Gladiator) |
| `itemsparse.f0` | surface:item.description | 4,925 | Description_lang |
| `itemsparse.f1` | empty | 0 | Display3_lang |
| `itemsparse.f2` | empty | 0 | Display2_lang |
| `itemsparse.f3` | empty | 0 | Display1_lang |
| `itemsparse.f4` | names | 25,205 | Display_lang: item names |
| `itemsubclass.f0` | surface:ui:ItemSubClass | 100 | DisplayName_lang |
| `itemsubclass.f1` | surface:ui:ItemSubClassName | 36 | VerboseName_lang |
| `itemsubclassmask.f0` | surface:ui:ItemSubClassMask | 3 | Name_lang (Requires Melee Weapon) |
| `languages.f0` | names | 16 | language names (Orcish) |
| `languagewords.f0` | internal | 1,592 | the made-up words other-faction speech is scrambled into |
| `lfgdungeons.f0` | names | 71 | dungeon names |
| `lightskybox.f0` | internal | 28 | model file paths |
| `liquidtype.f0` | internal | 57 | liquid type names (Water, Ocean) used by tools |
| `locale.f0` | internal | 12 | locale names for the glue screen language list |
| `locktype.f0` | surface:ui:LockTypeName | 23 | Name_lang: the lock action (Pick Lock, Disarm Trap); the gathering skills (Herbalism, Mining, Fishing) are names and left out |
| `locktype.f1` | surface:ui:LockTypeResource | 23 | ResourceName_lang: what the lock opens (Locked Items, Herbs) |
| `locktype.f2` | surface:ui:LockTypeVerb | 19 | Verb_lang: the action verb (Pick, Gather) |
| `locktype.f3` | internal | 3 | tokens (PickLock, GatherHerbs) |
| `mailtemplate.f0` | surface:ui:MailBody | 114 | Body_lang: NPC mail bodies |
| `manifestinterfacedata.f0` | internal | 134,284 | interface file folders |
| `manifestinterfacedata.f1` | internal | 134,284 | interface file names |
| `map.f0` | internal | 75 | Directory: map folder tokens |
| `map.f1` | names | 75 | MapName_lang: continent and instance names |
| `map.f2` | no-display | 6 | battleground short descriptions read only by blizzard_pvpui, which camelot does not load |
| `map.f3` | no-display | 6 | battleground long descriptions read only by blizzard_pvpui, which camelot does not load |
| `map.f4` | no-display | 1 | battleground objective title read only by blizzard_pvpui (the queue status shows the long description, map.f5) |
| `map.f5` | surface:ui:PvpLongDescription | 1 | PvpLongDescription_lang: the battleground queue subtitle |
| `mapdifficulty.f0` | surface:ui:InstanceEntryMessage | 21 | Message_lang: the error when entering an instance under its level |
| `mapdifficultyxcondition.f0` | surface:ui:InstanceEntryFailure | 139 | FailureDescription_lang |
| `mount.f0` | names | 141 | mount names |
| `namegen.f0` | internal | 2,737 | random name generator syllables |
| `namesprofanity.f0` | internal | 267 | name filter list |
| `namesreserved.f0` | internal | 703 | reserved name list |
| `namesreservedlocale.f0` | internal | 2 | reserved name patterns |
| `pagetextmaterial.f0` | internal | 6 | page background material names |
| `paperdollitemframe.f0` | internal | 48 | frame names (HeadSlot) |
| `petloyalty.f0` | surface:ui:PetLoyalty | 8 | Name_lang |
| `playercondition.f0` | surface:ui:PlayerConditionFailure | 99 | Failure_description_lang: a requirement line (Requires Frostwolf Clan - Exalted); faction names inside stay English |
| `powerdisplay.f0` | internal | 5 | GlobalStrings keys (POWER_TYPE_MANA) |
| `powertype.f0` | internal | 6 | power tokens (MANA) |
| `powertype.f1` | internal | 6 | GlobalStrings keys (MANA_COST) |
| `pvpscoreboardcolumnheader.f0` | surface:ui:PvpColumn | 12 | Name_lang |
| `pvpscoreboardcolumnheader.f1` | surface:ui:PvpColumnTooltip | 12 | Tooltip_lang |
| `pvpscoreboardcolumnheader.f2` | covered-by:pvpscoreboardcolumnheader.f0 | 12 | the same three header names (Flag Captures, Bases Assaulted) |
| `pvpstat.f0` | surface:ui:PvpStat | 12 | Description_lang: the scoreboard's stat names (Alterac Valley's are not in the header table) |
| `questfeedbackeffect.f0` | internal | 34 | effect names (openhandglow) |
| `questinfo.f0` | surface:ui:QuestTag | 7 | InfoName_lang: quest type tags (Elite, Dungeon) |
| `questline.f0` | names | 3 | quest line names, quest titles |
| `questsort.f0` | surface:ui:QuestSort | 39 | SortName_lang |
| `renownrewards.f0` | surface:ui:RenownRewardName | 21 | Name_lang (reward item names stay English) |
| `renownrewards.f1` | surface:ui:RenownRewardDescription | 22 | Description_lang |
| `renownrewards.f2` | surface:ui:RenownRewardToast | 22 | ToastDescription_lang |
| `resistances.f0` | covered-by:globalstrings.f1 | 7 | all 7 school names are GlobalStrings text (Physical, Holy, ...) |
| `rolodextype.f0` | surface:ui:RecentAllyType | 21 | Description_lang: the Recent Allies tab (shown on Forever, in game 1.60.1.70170) |
| `rolodextype.f1` | surface:ui:RecentAllyInteraction | 19 | the most recent interaction (Traded, Whispered) |
| `scenescriptglobaltext.f0` | internal | 29 | script names |
| `scenescriptglobaltext.f1` | internal | 29 | Lua source |
| `scenescriptpackage.f0` | internal | 9 | script package names |
| `scenescripttext.f0` | internal | 147 | script names |
| `scenescripttext.f1` | internal | 145 | Lua source |
| `screeneffect.f0` | internal | 80 | effect names (Ghost Screen Effect) |
| `screenlocation.f0` | internal | 12 | position names (Center) |
| `servermessages.f0` | surface:ui:ServerMessage | 15 | Text_lang: server notices in chat ([SERVER] Shutdown in %s); the bare %s row and the DEBUG row are left out |
| `sharedstring.f0` | surface:ui:SharedString | 37 | String_lang: talent requirement lines (profession names stay English) |
| `skillline.f0` | names | 154 | DisplayName_lang: skill and profession names |
| `skillline.f2` | surface:ui:SkillLineDescription | 56 | Description_lang |
| `skilllinecategory.f0` | surface:ui:SkillCategory | 9 | Name_lang |
| `soundemitters.f0` | internal | 1,790 | sound emitter names |
| `soundmixgroup.f0` | internal | 210 | sound mix group names |
| `soundmixgroup.f1` | internal | 210 | sound mix group names |
| `soundproviderpreferences.f0` | internal | 41 | sound test names |
| `spammessages.f0` | internal | 137 | spam filter patterns |
| `spell.f0` | surface:ui:SpellSubtext | 4,784 | NameSubtext_lang: Racial Passive and the like; Rank N stays English |
| `spell.f1` | surface:spell.description | 17,953 | Description_lang |
| `spell.f2` | surface:spell.aura | 7,960 | AuraDescription_lang |
| `spellcategory.f0` | internal | 269 | developer category names (Direct Damage - Spell); no Forever display site (docs/research/2026-09-26-client-table-text.md) |
| `spelldescriptionvariables.f0` | internal | 46 | formulas ($power=${...}) |
| `spelldiminish.f0` | no-display | 12 | stored, never printed (blizzard_spelldiminishui/blizzard_spelldiminishuitemplates.lua:21-22; arena frames show icons) |
| `spelldispeltype.f0` | surface:ui:DispelType | 11 | Name_lang |
| `spelldispeltype.f1` | internal | 4 | InternalName: the same four words, upper-case tokens for code |
| `spellflyout.f0` | surface:ui:FlyoutName | 19 | Name_lang: a spellbook flyout's name (Portal, Summon Demon) |
| `spellflyout.f1` | surface:ui:FlyoutDescription | 19 | Description_lang: the flyout's tooltip description |
| `spellfocusobject.f0` | names | 244 | object names a recipe or spell needs (Anvil, Forge, Ambermill Leyline Focus); names stay English |
| `spellitemenchantment.f0` | surface:ui:SpellItemEnchantment | 2,218 | Name_lang: enchant lines on item tooltips |
| `spellkeyboundoverride.f0` | internal | 1 | a key token (JUMP) |
| `spellmechanic.f0` | internal | 36 | lower-case mechanic names (charmed, dazed); no Forever display site (docs/research/2026-09-26-client-table-text.md) |
| `spellmissilemotion.f0` | internal | 70 | missile motion names |
| `spellname.f0` | names | 32,248 | Name_lang: spell names |
| `spelloverridename.f0` | names | 4 | one spell name |
| `spellrange.f0` | no-display | 61 | in game on 1.60.1.70170, Wrath (SpellRange 4 "Medium Range", 30 yards) shows SPELL_RANGE "30 yd range", already Japanese; melee spells use MELEE_RANGE |
| `spellrange.f1` | no-display | 61 | the short range names (Medium); not printed, as spellrange.f0 |
| `spellscript.f0` | internal | 1 | script name |
| `spellscript.f1` | internal | 1 | Lua source |
| `spellscript.f2` | internal | 1 | author name of a script |
| `spellshapeshiftform.f0` | names | 21 | form names (Cat Form), spell names |
| `talenttab.f0` | names | 27 | talent tree names (Fire, Frost) |
| `talenttab.f1` | internal | 27 | background file tokens (MageFire) |
| `taxinodes.f0` | names | 101 | flight point names |
| `terraintype.f0` | internal | 23 | terrain names for footstep sounds |
| `terraintypesounds.f0` | internal | 20 | terrain names for footstep sounds |
| `totemcategory.f0` | names | 28 | totem and tool item names (Earth Totem) |
| `toy.f0` | no-display | 1 | in game on 1.60.1.70170, ToggleCollectionsJournal(COLLECTIONS_JOURNAL_TAB_INDEX_TOYS) opens Appearances with one tab (Items); there is no Toy Box |
| `tradeskillcategory.f0` | surface:ui:TradeSkillCategory | 216 | Name_lang: recipe list headers (profession names stay English) |
| `traitcost.f0` | no-display | 10 | talent costs print CurrencyTypes text (blizzard_sharedtalentui/blizzard_sharedtalentframe.lua:1837-1849), not TraitCost |
| `traitcurrencysource.f0` | no-display | 187 | only C_ProfSpecs.GetSourceTextForPath reads it (blizzard_professions/blizzard_professionsspecializationstemplates.lua:121); camelot's profession frame has no specialization page |
| `traitdefinition.f0` | internal | 1 | one numeric override string (16972) |
| `transmogoutfitentry.f1` | names | 3 | outfit names the player gives (Outfit 1) |
| `transmogoutfitslotinfo.f0` | internal | 15 | slot tokens (HEADSLOT) |
| `transmogoutfitslotoption.f0` | surface:ui:TransmogSlotOption | 42 | Name_lang: the outfit window's slot options (One Handed Weapon, Cloth) |
| `transmogset.f0` | names | 7 | set names |
| `transmogsetgroup.f0` | names | 2 | set names |
| `transmogsituation.f0` | surface:ui:TransmogSituation | 30 | Name_lang: the transmog outfit window's situation options |
| `transmogsituationtrigger.f0` | surface:ui:TransmogTrigger | 7 | Name_lang: the outfit window's situation groups |
| `transmogsituationtrigger.f1` | surface:ui:TransmogTriggerDescription | 5 | Description_lang: the situation group's help text |
| `uicamera.f0` | internal | 380 | camera names |
| `uicameratype.f0` | internal | 10 | camera type names |
| `uieventtoast.f0` | covered-by:globalstrings.f1 | 2 | Level %d, Rank %d are GlobalStrings text |
| `uieventtoast.f1` | covered-by:globalstrings.f1 | 2 | You've Reached is GlobalStrings text |
| `uieventtoast.f3` | surface:ui:EventToastText | 2 | SubIcon_lang |
| `uiexpansiondisplayinfoicon.f0` | no-display | 3 | expansion feature lines (GetExpansionDisplayInfo().features[i].text) on glue screens only: the promotion panel (blizzard_gluexml/promotionframe.lua:90-104) and character select (blizzard_gluexml/mainline/characterselect.lua:1133-1168); its in-game readers blizzard_classtrial and blizzard_expansiontrial are gated on camelot (pipeline/forever_addons.txt) |
| `uimap.f0` | names | 60 | map names |
| `uimodelsceneactor.f0` | internal | 1,016 | actor names |
| `uimodelscenecamera.f0` | internal | 305 | camera names |
| `uitextureatlaselement.f0` | internal | 20,817 | atlas names |
| `uitextureatlasmember.f0` | internal | 20,677 | atlas names |
| `uitexturekit.f0` | internal | 850 | texture kit names |
| `uiwidgetstringsource.f0` | surface:ui:WidgetText | 103 | Value_lang |
| `uiwidgetvistypedatareq.f0` | internal | 515 | developer labels |
| `uiwidgetvisualization.f0` | internal | 648 | developer labels |
| `vignette.f0` | names | 2 | creature names |
| `virtualattachment.f0` | internal | 1 | a developer label |
| `voiceoverpriority.f0` | internal | 19 | developer labels |
| `wbaccesscontrollist.f0` | internal | 172 | URL patterns |
| `wdb-creaturecache.*` | names | 15,874 | creature names and their titles (<Innkeeper>); UI/TooltipUnit.lua leaves line 1 and title lines as the client wrote them |
| `wdb-gameobjectcache.*` | names | 2,561 | object names |
| `wdb-npccache.*` | surface:gossip.text | 0 | NPC dialogue; gossip English comes from VMaNGOS and the in-game collector (docs/systems/collector.md) |
| `wdb-pagetextcache.*` | surface:book.text | 1 | book and letter pages; English from VMaNGOS and the collector |
| `wdb-petitioncache.*` | internal | 0 | player-written guild charter names and text, never game text |
| `wdb-questcache.*` | surface:quest.* | 5,911 | quest text, objectives and area text, plus each conditional description and completion log line keyed like NPC dialogue; the whole server set is harvested by the quest scan |
| `wmoareatable.f0` | names | 7,755 | area names inside buildings |
| `worldstateexpression.f0` | internal | 4,028 | encoded expressions |
| `zoneintromusictable.f0` | internal | 54 | music names |
| `zonelight.f0` | internal | 23 | light names |
| `zonemusic.f0` | internal | 164 | music names |

## Word cards (readings with meanings)

| Type | Lines that can carry a word list | With one | Done | Stale | Words | With a meaning |
|---|---|---|---|---|---|---|
| quest | 23,787 | 23,787 | 100.0% | 201 | 376,540 | 100.0% |
| gossip | 12,219 | 12,219 | 100.0% | 0 | 121,017 | 100.0% |
| ui | 15,512 | 15,512 | 100.0% | 0 | 48,452 | 100.0% |
| book | 1,167 | 1,167 | 100.0% | 0 | 39,629 | 100.0% |
| item | 11,315 | 11,315 | 100.0% | 34 | 62,224 | 100.0% |
| spell | 26,873 | 26,873 | 100.0% | 1 | 174,308 | 100.0% |

Item and spell text shows its word cards on a frozen tooltip. Objective and area text
take none; HTML book pages and lines holding a `|` escape are not counted.

## English word cards (English first)

With the game text set to English first, pointing at an English word shows the Japanese word the
translation uses for it. The pairs are read off the meanings the readings already hold.

| Type | Lines with English and a word list | Words that can take a card | With one | Done |
|---|---|---|---|---|
| quest | 23,771 | 486,646 | 442,288 | 90.9% |
| gossip | 12,213 | 160,073 | 146,593 | 91.6% |
| ui | 14,533 | 49,588 | 44,522 | 89.8% |
| book | 1,102 | 44,735 | 40,920 | 91.5% |
| **All** | | **741,042** | **674,323** | **91.0%** |

A word is counted each time it occurs. Names (a capitalised word inside a sentence) and codes
the client fills in are not counted, and neither are the words that take no card by design: the
articles, the bare forms of be, have and do, and to, of, in, on, at, for, as, by, than, off,
upon. A contraction counts as carded through its first word (you're: you). A book page marked
up as HTML shows no cards in game, in either language, though its words are counted here.

## Voice

Lines the voice reads, from `data/voice/` and the audio record `data/voice/audio.jsonl`.
In step: the recorded file was made from the Japanese that ships now, in the speaker's cast
voice. A line several differently cast speakers say has a file per voice, so files can
outnumber lines.

| Kind | Lines | Files | In step | Stale | Not made | Read by the narrator |
|---|---|---|---|---|---|---|
| Quest offer | 4,720 | 4,801 | 4,770 | 9 | 22 | 504 |
| Quest progress | 3,630 | 3,682 | 3,601 | 7 | 74 | 143 |
| Quest turn-in | 4,955 | 5,016 | 4,911 | 17 | 88 | 231 |
| NPC talk (greetings, gossip, quest text keyed by its English) | 2,681 | 3,292 | 3,250 | 0 | 42 | 3 |
| Book and letter pages | 1,102 | 1,102 | 1,102 | 0 | 0 | 1,039 |
| The character's error lines (one file per race and sex, and per NPC voice) | 50 | 3,600 | 3,600 | 0 | 0 | 0 |

Lines that play another line's file (a female wording of a gossip line, or a quest's text Forever repeats under another id): 2.

### Silent lines

Shipped Japanese the voice does not read, by reason.

| Why | Lines |
|---|---|
| NPC speech in chat, or other NPC text no voiced window shows (from VMaNGOS) | 8,854 |
| Collected in game with no known speaker | 769 |
| No speaker found for the quest | 742 |
| HTML book page (keeps the client's layout) | 38 |
| NPC text with no known speaker | 29 |
| A quest log line (the completion text the tracker shows) | 26 |
