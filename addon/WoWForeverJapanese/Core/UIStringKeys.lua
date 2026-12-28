-- Core/UIStringKeys.lua: which UI string keys take which arguments, which are matched only by key, and the other
-- per-key lists the UI string index reads (Core/UIStrings.lua). Adding or adjusting a key happens here; how a line is
-- matched and filled happens there. Loaded before Core/UIStrings.lua.
local _, WFJ = ...
local UIStrings = WFJ.UIStrings or {}
WFJ.UIStrings = UIStrings

-- What a `%s` may capture. By default a `%s` is a NUMBER ("%s Armor" must not
-- take "Blackened Defias" from a set-piece line). The keys below take other text, per argument index:
--   word  ONE word that must itself be a dictionary word (a school, a reputation standing), shown in Japanese; a
--         line whose word is not an entry is not this template ("+3 Fire Spell Damage", "+5 Spell Damage": a
--         random-suffix spell-power line never becomes a weapon-damage line);
--   words one or more words (a bag type: "Soul Bag"), shown in Japanese when it is an entry, verbatim otherwise;
--   text  shown verbatim (a name, a profession, a class list), never translated, and never containing a period (so a
--         prose sentence is never taken for a template argument);
--   skill what follows "Requires" when it is a skill or an equipment list ("Herbalism", "Bows, Crossbows, Guns"):
--         letters, spaces, apostrophes, hyphens and commas only; never "Level 40" or "Engineering (225)"
--         (`ITEM_REQ_SKILL`, which shares its English with SPELL_EQUIPPED_ITEM); each of its names shown in its
--         Japanese while names are Japanese, else as written; a part that is a weapon type the dictionary holds
--         (UIStrings.SKILL_FAMILIES: "Ranged Weapon") shows that word's Japanese whatever the names choice;
--   classes  a list of classes or of races ("Rogue, Druid"): each shown as the word prose uses for it while names are
--         Japanese, else as written;
--   time  a live duration ("30 sec", "1 hr 30 min"): shown in Japanese when it is one or two duration entries
--         (UIStrings.DURATIONS), verbatim otherwise;
--   verbatim  any text, periods included, shown exactly as captured (a gossip option's server text after
--         its prepend); only for templates in UIStrings.ONLY, which are matched only where a widget asks by key;
--   entry text that must itself be a dictionary entry or template ("(Rank 2)", "(Buyout)"): shown as that entry's
--         filled Japanese; a line whose text is not an entry is not this template.
--   percent  a percentage with an optional sign ("+5.00%", "-0.40%", "40%"), shown verbatim.
--   unitType  the word in brackets on a unit's level line: a CreatureType row's Japanese when it is one; the
--         client's word for a player shows the name list's spelling while names are Japanese; else as written.
--   class a class's word ("Warrior"), shown as the word prose uses for it while names are Japanese, else as written.
--   spec  what the client writes in front of a class: a spec ("Protection", a talent tree's name) or a race
--         ("Night Elf"), shown in its Japanese while names are Japanese, else as written; read together with the
--         `class` slot after it, so a line whose last words are no class's word stays as written.
-- In the windows, every other name-carrying template is `text` (a quest title, a talent tree, a skill, an item
-- stack, a pet family).
UIStrings.ARGS = {
  ITEM_RESIST_SINGLE = { [3] = "word" }, DAMAGE_TEMPLATE_WITH_SCHOOL = { [3] = "word" },
  PLUS_DAMAGE_TEMPLATE_WITH_SCHOOL = { [3] = "word" }, SINGLE_DAMAGE_TEMPLATE_WITH_SCHOOL = { [2] = "word" },
  PLUS_SINGLE_DAMAGE_TEMPLATE_WITH_SCHOOL = { [2] = "word" }, AMMO_SCHOOL_DAMAGE_TEMPLATE = { [2] = "word" },
  PLUS_AMMO_SCHOOL_DAMAGE_TEMPLATE = { [2] = "word" }, CONTAINER_SLOTS = { [2] = "words" },
  ITEM_REQ_REPUTATION = { [1] = "name", [2] = "word" },
  ITEM_REQ_SKILL = { [1] = "skill" }, ITEM_MIN_SKILL = { [1] = "name" },
  SPELL_EQUIPPED_ITEM = { [1] = "itemSubClassMask" }, SPELL_EQUIPPED_ITEM_NOSPACE = { [1] = "itemSubClassMask" },
  -- "Requires %s": an ItemSubClassMask row ("Melee Weapon") is shown in Japanese; a form, item or skill name is kept
  SPELL_REQUIRED_FORM = { [1] = "itemSubClassMask" }, SPELL_REQUIRED_FORM_NOSPACE = { [1] = "itemSubClassMask" },
  ITEM_CLASSES_ALLOWED = { [1] = "classes" }, ITEM_RACES_ALLOWED = { [1] = "classes" },
  ITEM_SPELL_EFFECT = { [1] = "name" },
  ITEM_WRITTEN_BY = { [1] = "text" }, ITEM_LIMIT_CATEGORY = { [1] = "name" },
  ITEM_LIMIT_CATEGORY_MULTIPLE = { [1] = "name" }, TOOLTIP_TALENT_TIER_POINTS = { [2] = "name" },
  ITEM_COOLDOWN_TIME = { [1] = "time" }, ITEM_COOLDOWN_TOTAL = { [1] = "time" },
  -- an item set's bonus line not yet active: the bonus spell's description, a sentence; UI/Tooltip puts that
  -- spell's Japanese in. The active line's "Set: %s" is BOSS_BANNER_LOOT_SET's English too, so it is declared as that
  -- key is; UI/Tooltip reads it by its prefix, never through this template
  ITEM_SET_BONUS = { [1] = "text" }, ITEM_SET_BONUS_GRAY = { [2] = "verbatim" },
  -- a quest's title inside a system line ("The Balance of Nature completed."): its Japanese title when exactly one
  -- quest title answers it (UIStrings.questTitle, set by UI/TooltipUnit), else as written
  ERR_QUEST_ACCEPTED_S = { [1] = "questTitle" }, ERR_QUEST_COMPLETE_S = { [1] = "questTitle" },
  -- a place or an item the client names inside a system line: its Japanese while names are on (UIStrings.name)
  ERR_ZONE_EXPLORED = { [1] = "name" }, LOOT_ITEM_SELF = { [1] = "name" },
  -- the chat and system lines that name an item, a spell, a skill, a faction, a creature or a place. Another
  -- player's name in the same line is a player's word and stays text.
  LOOT_ITEM_SELF_MULTIPLE = { [1] = "name" }, LOOT_ITEM_PUSHED_SELF = { [1] = "name" },
  LOOT_ITEM_PUSHED_SELF_MULTIPLE = { [1] = "name" }, LOOT_ITEM_CREATED_SELF = { [1] = "name" },
  LOOT_ITEM_CREATED_SELF_MULTIPLE = { [1] = "name" }, LOOT_ITEM_REFUND = { [1] = "name" },
  LOOT_ITEM_REFUND_MULTIPLE = { [1] = "name" }, LOOT_ITEM = { [1] = "text", [2] = "name" },
  LOOT_ITEM_MULTIPLE = { [1] = "text", [2] = "name" }, TRADESKILL_LOG_FIRSTPERSON = { [1] = "name" },
  CURRENCY_GAINED = { [1] = "name" }, CURRENCY_GAINED_MULTIPLE = { [1] = "name" },
  FACTION_STANDING_INCREASED = { [1] = "name" }, FACTION_STANDING_DECREASED = { [1] = "name" },
  SKILL_RANK_UP = { [1] = "name" }, ERR_SKILL_UP_SI = { [1] = "name" }, ERR_SKILL_GAINED_S = { [1] = "name" },
  ERR_LEARN_SPELL_S = { [1] = "name" }, ERR_LEARN_ABILITY_S = { [1] = "name" },
  ERR_LEARN_RECIPE_S = { [1] = "name" }, ERR_LEARN_PASSIVE_S = { [1] = "name" },
  ERR_SPELL_UNLEARNED_S = { [1] = "name" }, ERR_PET_SPELL_UNLEARNED_S = { [1] = "name" },
  ERR_PET_LEARN_SPELL_S = { [1] = "name" }, ERR_PET_LEARN_ABILITY_S = { [1] = "name" },
  COMBATLOG_XPGAIN_FIRSTPERSON = { [1] = "name" },
  COMBATLOG_XPGAIN_EXHAUSTION1 = { [1] = "name", [3] = "text", [4] = "text" },
  ERR_ZONE_EXPLORED_XP = { [1] = "name" }, ERR_DEATHBIND_SUCCESS_S = { [1] = "name" },
  ERR_QUEST_ADD_KILL_SII = { [1] = "name" }, ERR_QUEST_ADD_ITEM_SII = { [1] = "name" },
  -- the same English as a key above, and the one the index compiles the template under
  ERR_QUEST_ADD_FOUND_SII = { [1] = "name" }, LOOT_CURRENCY_REFUND = { [1] = "name" },
  -- the drink is a game name; the player before it is shown as written
  DRUNK_MESSAGE_ITEM_SELF1 = { [1] = "name" }, DRUNK_MESSAGE_ITEM_SELF2 = { [1] = "name" },
  DRUNK_MESSAGE_ITEM_SELF3 = { [1] = "name" }, DRUNK_MESSAGE_ITEM_SELF4 = { [1] = "name" },
  DRUNK_MESSAGE_ITEM_OTHER1 = { [1] = "text", [2] = "name" },
  DRUNK_MESSAGE_ITEM_OTHER2 = { [1] = "text", [2] = "name" },
  DRUNK_MESSAGE_ITEM_OTHER3 = { [1] = "text", [2] = "name" },
  DRUNK_MESSAGE_ITEM_OTHER4 = { [1] = "text", [2] = "name" },
  -- the food and the creature a guild defeated are game names; a player, and a pet a player named, as written
  FEEDPET_LOG_THIRDPERSON = { [1] = "text", [2] = "name" },
  FEEDPET_LOG_FIRSTPERSON = { [1] = "name" },
  SPELLDISMISSPETOTHER = { [1] = "text", [2] = "text" },
  SPELLDISMISSPETSELF = { [1] = "text" },
  GUILD_NEWS_FORMAT2 = { [1] = "text", [2] = "name" },
  -- the standing is a dictionary word; the faction a game name (a guild's name has none and stays as written)
  FACTION_STANDING_CHANGED = { [1] = "word", [2] = "name" },
  FACTION_STANDING_CHANGED_GUILDNAME = { [1] = "word", [2] = "name" },
  -- a /who row: the player's link and name as written, the race or spec and the class as names are, the guild as
  -- written, the zone a game name
  WHO_LIST_FORMAT = { [1] = "text", [2] = "text", [4] = "spec", [5] = "class", [6] = "name" },
  WHO_LIST_GUILD_FORMAT = { [1] = "text", [2] = "text", [4] = "spec", [5] = "class", [6] = "text", [7] = "name" },
  -- a pet added to the pet journal is a game name; a controller's name and the players around a raid target icon
  -- as written, the marked unit too (a player or a creature)
  BATTLE_PET_NEW_PET = { [1] = "name" },
  GAMEPAD_CONNECTED = { [2] = "text" }, GAMEPAD_DISCONNECTED = { [2] = "text" },
  TARGET_ICON_SET = { [1] = "text", [2] = "text", [4] = "text" },
  COMBATLOG_XPGAIN_EXHAUSTION2 = { [1] = "name", [3] = "text", [4] = "text" },
  ERR_AUCTION_WON_S = { [1] = "name" }, ERR_AUCTION_SOLD_S = { [1] = "name" },
  ERR_AUCTION_OUTBID_S = { [1] = "name" }, ERR_AUCTION_EXPIRED_S = { [1] = "name" },
  ERR_AUCTION_REMOVED_S = { [1] = "name" },
  ERR_QUEST_FAILED_S = { [1] = "questTitle" }, ERR_QUEST_FAILED_BAG_FULL_S = { [1] = "questTitle" },
  ERR_QUEST_FAILED_MAX_COUNT_S = { [1] = "questTitle" }, ERR_QUEST_FORCE_REMOVED_S = { [1] = "questTitle" },
  ERR_QUEST_PUSH_ALREADY_DONE_TO_RECIPIENT_S = { [1] = "text", [2] = "questTitle" },
  ERR_QUEST_PUSH_CLASS_TO_RECIPIENT_S = { [1] = "text", [2] = "questTitle" },
  ERR_QUEST_PUSH_DEAD_TO_RECIPIENT_S = { [1] = "text", [2] = "questTitle" },
  ERR_QUEST_PUSH_DIFFERENT_SERVER_DAILY_TO_RECIPIENT_S = { [1] = "text", [2] = "questTitle" },
  ERR_QUEST_PUSH_EXPANSION_TO_RECIPIENT_S = { [1] = "text", [2] = "questTitle" },
  ERR_QUEST_PUSH_HIGH_FACTION_TO_RECIPIENT_S = { [1] = "text", [2] = "questTitle" },
  ERR_QUEST_PUSH_HIGH_LEVEL_TO_RECIPIENT_S = { [1] = "text", [2] = "questTitle" },
  ERR_QUEST_PUSH_INVALID_TO_RECIPIENT_S = { [1] = "text", [2] = "questTitle" },
  ERR_QUEST_PUSH_LOG_FULL_TO_RECIPIENT_S = { [1] = "text", [2] = "questTitle" },
  ERR_QUEST_PUSH_LOW_FACTION_TO_RECIPIENT_S = { [1] = "text", [2] = "questTitle" },
  ERR_QUEST_PUSH_LOW_LEVEL_TO_RECIPIENT_S = { [1] = "text", [2] = "questTitle" },
  ERR_QUEST_PUSH_NEW_PLAYER_EXPERIENCE_TO_RECIPIENT_S = { [1] = "text", [2] = "questTitle" },
  ERR_QUEST_PUSH_ONQUEST_TO_RECIPIENT_S = { [1] = "text", [2] = "questTitle" },
  ERR_QUEST_PUSH_PREREQUISITE_TO_RECIPIENT_S = { [1] = "text", [2] = "questTitle" },
  ERR_QUEST_PUSH_RACE_TO_RECIPIENT_S = { [1] = "text", [2] = "questTitle" },
  ERR_QUEST_PUSH_WRONG_FACTION_TO_RECIPIENT_S = { [1] = "text", [2] = "questTitle" },
  -- the owner line under a pet, minion or guardian: the owner's name, as written
  UNITNAME_SUMMON_TITLE1 = { [1] = "name" }, UNITNAME_SUMMON_TITLE2 = { [1] = "name" },
  UNITNAME_SUMMON_TITLE3 = { [1] = "name" }, UNITNAME_SUMMON_TITLE4 = { [1] = "name" },
  UNITNAME_SUMMON_TITLE5 = { [1] = "name" }, UNITNAME_SUMMON_TITLE6 = { [1] = "name" },
  UNITNAME_SUMMON_TITLE7 = { [1] = "name" }, UNITNAME_SUMMON_TITLE8 = { [1] = "name" },
  UNITNAME_SUMMON_TITLE9 = { [1] = "name" }, UNITNAME_SUMMON_TITLE10 = { [1] = "name" },
  UNITNAME_SUMMON_TITLE11 = { [1] = "name" }, UNITNAME_SUMMON_TITLE12 = { [1] = "name" },
  UNITNAME_SUMMON_TITLE13 = { [1] = "name" }, UNITNAME_SUMMON_TITLE14 = { [1] = "name" },
  UNITNAME_SUMMON_TITLE15 = { [1] = "name" }, UNITNAME_SUMMON_TITLE16 = { [1] = "name" },
  UNITNAME_SUMMON_TITLE17 = { [1] = "name" }, UNITNAME_SUMMON_TITLE18 = { [1] = "name" },
  UNITNAME_SUMMON_TITLE19 = { [1] = "name" }, UNITNAME_SUMMON_TITLE20 = { [1] = "name" },
  UNITNAME_SUMMON_TITLE21 = { [1] = "name" }, UNITNAME_SUMMON_TITLE22 = { [1] = "name" },
  UNITNAME_SUMMON_TITLE23 = { [1] = "name" }, UNITNAME_SUMMON_TITLE24 = { [1] = "name" },
  UNITNAME_SUMMON_TITLE25 = { [1] = "name" }, UNITNAME_SUMMON_TITLE26 = { [1] = "name" },
  UNITNAME_SUMMON_TITLE28 = { [1] = "name" }, UNITNAME_SUMMON_TITLE29 = { [1] = "name" },
  UNITNAME_SUMMON_TITLE31 = { [1] = "name" }, UNITNAME_SUMMON_TITLE32 = { [1] = "name" },
  UNITNAME_SUMMON_TITLE33 = { [1] = "name" }, UNITNAME_SUMMON_TITLE34 = { [1] = "name" },
  UNITNAME_SUMMON_TITLE35 = { [1] = "name" }, UNITNAME_SUMMON_TITLE36 = { [1] = "name" },
  UNITNAME_SUMMON_TITLE37 = { [1] = "name" }, UNITNAME_SUMMON_TITLE38 = { [1] = "name" },
  UNITNAME_SUMMON_TITLE39 = { [1] = "name" }, UNITNAME_SUMMON_TITLE40 = { [1] = "name" },
  UNITNAME_SUMMON_TITLE41 = { [1] = "name" }, UNITNAME_SUMMON_TITLE42 = { [1] = "name" },
  UNITNAME_SUMMON_TITLE43 = { [1] = "name" }, UNITNAME_SUMMON_TITLE44 = { [1] = "name" },
  UNITNAME_SUMMON_TITLE45 = { [1] = "name" }, UNITNAME_SUMMON_TITLE46 = { [1] = "name" },
  UNITNAME_SUMMON_TITLE47 = { [1] = "name" }, UNITNAME_SUMMON_TITLE48 = { [1] = "name" },
  UNITNAME_SUMMON_TITLE49 = { [1] = "name" }, UNITNAME_SUMMON_TITLE50 = { [1] = "name" },
  UNITNAME_SUMMON_TITLE51 = { [1] = "name" }, UNITNAME_SUMMON_TITLE53 = { [1] = "name" },
  UNITNAME_SUMMON_TITLE54 = { [1] = "name" }, UNITNAME_SUMMON_TITLE55 = { [1] = "name" },
  UNITNAME_SUMMON_TITLE56 = { [1] = "name" }, UNITNAME_SUMMON_TITLE57 = { [1] = "name" },
  UNITNAME_SUMMON_TITLE58 = { [1] = "name" }, UNITNAME_SUMMON_TITLE59 = { [1] = "name" },
  UNITNAME_SUMMON_TITLE60 = { [1] = "name" }, UNITNAME_SUMMON_TITLE61 = { [1] = "name" },
  UNITNAME_TITLE_CHARM = { [1] = "name" }, UNITNAME_TITLE_COMPANION = { [1] = "name" },
  UNITNAME_TITLE_CREATION = { [1] = "name" }, UNITNAME_TITLE_GUARDIAN = { [1] = "name" },
  UNITNAME_TITLE_MINION = { [1] = "name" }, UNITNAME_TITLE_OPPONENT = { [1] = "name" },
  UNITNAME_TITLE_PET = { [1] = "name" }, UNITNAME_TITLE_SQUIRE = { [1] = "name" },
  -- the loot-trade window line's time text, the socket requirement's skill name, a skull-level creature type
  BIND_TRADE_TIME_REMAINING = { [1] = "text" }, SOCKET_ITEM_MIN_SKILL = { [1] = "name" },
  SOCKET_ITEM_REQ_SKILL = { [1] = "name" }, UNIT_TYPE_LETHAL_LEVEL_TEMPLATE = { [1] = "creatureType" },
  -- the always-visible windows
  -- Forever's English is "Level %s |c%s%s %s|r" (level, colour, spec, class): the level and colour are verbatim
  -- captures; the spec shows its talent tree's Japanese name and the class its Japanese word while names are
  -- Japanese
  PLAYER_LEVEL = { [1] = "text", [2] = "text", [3] = "spec", [4] = "class" },
  -- shares "Level %d %s" with UNIT_TYPE_LEVEL_TEMPLATE, so the same kind; a guild member's class is never a
  -- CreatureType row and stays as written (UI/Communities)
  FRIENDS_LEVEL_TEMPLATE = { [2] = "creatureType" },
  -- a recent ally's tooltip, "Level %d %s" with a class: the class shows its Japanese word while names are Japanese
  SOCIAL_UI_RECENT_ALLIES_TOOLTIP_LEVEL_CLASS_FORMAT = { [2] = "class" },
  -- a friend's broadcast and how long ago it was set: what the player typed, and a time, both as written
  SOCIAL_UI_FRIENDS_LIST_BATTLE_NET_FRIEND_BROADCAST_AND_DATE_FORMAT = { [1] = "text", [2] = "text" },
  -- a friend's own tags and a player's name are kept as written; the rest are a time or a status word
  SOCIAL_UI_FRIENDS_LIST_BATTLE_NET_FRIEND_TAGS_FORMAT = { [1] = "text" },
  SOCIAL_UI_FRIENDS_LIST_BATTLE_NET_FRIEND_TAGS_OFFLINE_FORMAT = { [1] = "text" },
  SOCIAL_UI_FRIENDS_LIST_FRIEND_IN_GROUP_TOOLTIP = { [1] = "text" },
  SOCIAL_UI_FRIEND_REQUESTS_CARD_TIMESTAMP_FORMAT = { [1] = "time" },
  SOCIAL_UI_PRESENCE_TYPE_DROPDOWN_TOOLTIP_FORMAT = { [1] = "word" },
  SOCIAL_UI_RAF_SUMMON_BUTTON_COOLDOWN_FORMAT = { [1] = "time" },
  -- a duel's end in chat: the two players' names, kept as written
  DUEL_WINNER_KNOCKOUT = { [1] = "text", [2] = "text" }, DUEL_WINNER_RETREAT = { [1] = "text", [2] = "text" },
  TRIVIAL_QUEST_DISPLAY = { [1] = "text" }, IGNORED_QUEST_DISPLAY = { [1] = "text" },
  MASTERY_POINTS_SPENT = { [1] = "name", [2] = "text" }, TRAINER_REQ_SKILL_RANK = { [1] = "skill" },
  TRAINER_REQ_SKILL_RANK_RED = { [1] = "skill" }, AUCTION_MAIL_ITEM_STACK = { [1] = "text" },
  LEARN_SKILL_TEMPLATE = { [1] = "name" }, UNIT_LEVEL_TEMPLATE = {},
  UNSPENT_TALENT_POINTS = { [1] = "text" }, -- the count arrives colour-wrapped (TalentFrameBase.lua:304)
  RESISTANCE_TOOLTIP_SUBTEXT = { [1] = "words", [3] = "words" }, PET_DIET_TEMPLATE = { [1] = "petFoodList" },
  PARENS_TEMPLATE = { [1] = "entry" }, AUCTION_INVOICE_FUNDS_DELAY = { [1] = "text" },
  MAIL_COD_ERROR_COLORBLIND = { [2] = "text" }, EXHAUST_TOOLTIP1 = { [1] = "restState" },
  MAINMENUBAR_PROTOCOLS_LABEL = { [1] = "text", [2] = "text" },
  MAINMENUBAR_COMMUNICATION_PROTOCOL_LABEL = { [1] = "text", [2] = "text" },
  -- a CPU share is a percentage ("0.04%"), which a `text` capture refuses for its period
  ADDON_LIST_PERFORMANCE_AVERAGE_CPU = { [1] = "percent" }, ADDON_LIST_PERFORMANCE_PEAK_CPU = { [1] = "percent" },
  BNET_LAST_ONLINE_TIME = { [1] = "time" }, FRIENDS_LIST_STATUS_TOOLTIP = { [1] = "word" },
  -- the talent tooltip's rank arrives colour-wrapped (blizzard_talentbuttonspend.lua:84–92); a
  -- replacing spell, a player and an item are names; the weapon-skill pane's values are FormatSignedPercent /
  -- FormatPercent output ("+5.00%", "40%": camelot/skillsframe.lua:61–76, 274–290)
  TALENT_BUTTON_TOOLTIP_RANK_FORMAT = { [1] = "text" }, TALENT_BUTTON_TOOLTIP_RANK_NO_MAX_FORMAT = { [1] = "text" },
  TALENT_BUTTON_TOOLTIP_REPLACED_BY_FORMAT = { [1] = "name" }, TALENT_FRAME_INCREASED_RANKS_TEXT = { [2] = "name" },
  -- a Legacy talent's requirement line, "Spend %d more points in the %s Legacy Tree": the tree is one of the
  -- window's own words (LEGACY_TREE_PROFESSIONS / _ADVENTURE / _PROGRESSION), shown as the window shows it
  ["SharedString:1318"] = { [2] = "words" },
  -- a class talent's requirement line, "Spend %d more points in %s Talents": the tree is a game name, shown as
  -- the talent window's tree header shows it
  ["SharedString:911"] = { [2] = "name" },
  TALENTS_INSPECT_FORMAT = { [1] = "text" },
  -- the chat header's whisper target, a corpse's name, the "new layout" atlas, the
  -- interact key's binding, a unit tooltip's level ("??" too) / race / class / creature type: all kept as shown;
  -- the loot opt-out's Yes / No and a settings category's names are dictionary words
  CHAT_WHISPER_SEND = { [1] = "text" }, CHAT_BN_WHISPER_SEND = { [1] = "text" }, CORPSE_TOOLTIP = { [1] = "text" },
  HUD_EDIT_MODE_NEW_LAYOUT = { [1] = "text" }, HUD_EDIT_MODE_NEW_LAYOUT_DISABLED = { [1] = "text" },
  INTERACT_KEY_TUTORIAL = { [1] = "text" }, OPT_OUT_LOOT_TITLE = { [1] = "word" },
  -- the creature-type slot shows a CreatureType row's Japanese ("Humanoid" → its row), anything else (a class,
  -- a spec, a pet family) as written. A race slot is `text`: "Undead" is a race name too, and names stay English
  -- a player's level line reaches TOOLTIP_UNIT_LEVEL with the race inside its value ("23 Night Elf (Player)"):
  -- the race shows its Japanese while names are Japanese
  -- the word in brackets is a creature's type, or the client's word for a player ("(Player)"): `unitType`
  TOOLTIP_UNIT_LEVEL = { [1] = "names" }, TOOLTIP_UNIT_LEVEL_TYPE = { [1] = "text", [2] = "unitType" },
  TOOLTIP_UNIT_LEVEL_RACE = { [1] = "text", [2] = "names" },
  TOOLTIP_UNIT_LEVEL_RACE_TYPE = { [1] = "text", [2] = "names", [3] = "unitType" },
  UNIT_TYPE_PLUS_LEVEL_TEMPLATE = { [2] = "creatureType" },
  -- these two share their English ("%s (%s)") with PVP_LEAVE_BUTTON_TIME, and one template is
  -- compiled per distinct English under the first key of the group, so the three MUST declare the same kinds, or
  -- whichever key sorts first decides how the others capture (uistrings_spec pins this). `entry` keeps the PvP
  -- countdown's "Leave Match (30)" matching; a settings subcategory or a key name that is no dictionary entry keeps
  -- the whole line English, and the second half is shown as the client wrote it.
  KEY_BINDING_NAME_AND_KEY = { [1] = "entry", [2] = "text" },
  SETTINGS_SUBCATEGORY_FMT = { [1] = "entry", [2] = "text" },
  -- the gossip option's quest prepend: "|cnPURE_BLUE_COLOR:(Quest)|r <option>"; the prepend is QUEST_PREPEND,
  -- the option the server's text (gossipframeshared.lua:71–82)
  GOSSIP_OPTION_PREPEND = { [1] = "entry", [2] = "verbatim" },
  WEAPON_SKILL_DETAIL_SAME_LEVEL = { [1] = "percent", [2] = "percent" },
  WEAPON_SKILL_DETAIL_SAME_LEVEL_RANGED = { [1] = "percent", [2] = "percent" },
  WEAPON_SKILL_DETAIL_BOSS = { [1] = "percent", [2] = "percent", [3] = "percent", [4] = "percent" },
  WEAPON_SKILL_DETAIL_BOSS_RANGED = { [1] = "percent", [2] = "percent" },
  -- the PvP rank panel: the rank title is a name, shown in its Japanese while names are Japanese; the season
  -- name's expansion part is filled with "" (" Season 1"); the season countdown is an unabbreviated duration
  -- (D_DAYS … below)
  PVP_RANK_NUMBER_AND_TITLE = { [2] = "name" }, EXPANSION_SEASON_NAME = { [1] = "text" },
  SEASON_ENDS_IN_TIME = { [1] = "time" },
  QUEST_LOG_COUNT_TEMPLATE = { [1] = "text" }, -- quest list count: the first argument is a colour code
  -- the character level line: the level and colour are kept as written, the class shows its Japanese word
  -- while names are Japanese
  PLAYER_LEVEL_NO_SPEC = { [1] = "text", [2] = "text", [3] = "class" },
  UNIT_TYPE_LEVEL_TEMPLATE = { [2] = "creatureType" },
  -- friends / Communities: the location after a Recruit-A-Friend label, and a member's race and
  -- class in the roster tooltip, are names, kept as written
  RAF_RECRUIT_FRIEND = { [1] = "text" }, RAF_RECRUITER_FRIEND = { [1] = "text" },
  -- a social tab's privacy notice: the tab's name, one word or several ("Friends", "Quick Join": camelot
  -- friendsframe.lua:685, blizzard_socialuishared/socialuisharedtemplates.lua:158–170), a dictionary entry
  SOCIAL_TAB_UNAVAILABLE = { [1] = "words" },
  -- the stable's loyalty line: a PetLoyalty rank, else the rank as written (camelot blizzard_stableui.lua:281)
  PET_LOYALTY_TEMPLATE = { [1] = "petLoyalty" },
  -- the new player tutorial: a key name, or NPE_UNBOUND_KEYBIND's "[Unbound]" (shown as its Japanese), and a cyan
  -- spell name kept as the client wrote it (blizzard_newplayerexperience/blizzard_tutorialtutorials.lua; FormatString,
  -- blizzard_tutorialmanager/blizzard_tutorialhelper.lua:39–67, 284–296)
  NPEV2_SHOW_BAGS = { [1] = "entryOrText" }, NPEV2_OPENCHARACTERSHEET = { [1] = "entryOrText" },
  NPEV2_PRESS_KEY_TO_USE_ABILITY = { [1] = "text", [2] = "text" },
  NPEV2_PLACE_ABILITY_BACK_ON_ACTION_BAR = { [1] = "text" },
  -- a guild member's tooltip, "Level %d %s %s" with a race and a class: the split between the two slots is not
  -- theirs (a two-word race), so they are read together like a spec and its class
  COMMUNITY_MEMBER_CHARACTER_INFO_FORMAT = { [2] = "spec", [3] = "class" },
  -- objective lines ("3/10 Kobold Vermin slain", "Neutral / Friendly Darnassus"): the mob, the faction
  -- and the player group are names, in Japanese while names are on; a standing is a dictionary word
  QUEST_MONSTERS_KILLED = { [1] = "name" }, QUEST_PLAYERS_KILLED = { [3] = "name" },
  -- the item, object and creature counts ("0/8 Solid Sharpening Stone", "2 x Linen Cloth"): no words of their own,
  -- so only the name changes while names are on
  QUEST_ITEMS_NEEDED = { [1] = "name" }, QUEST_OBJECTS_FOUND = { [1] = "name" },
  QUEST_ITEMS_NEEDED_NOPROGRESS = { [1] = "name" }, QUEST_OBJECTS_FOUND_NOPROGRESS = { [1] = "name" },
  QUEST_MONSTERS_KILLED_NOPROGRESS = { [1] = "name" },
  -- a currency tooltip's totals ("Total Maximum: 5,622/25,000"): what the client puts before the amount (a colour
  -- code or nothing) kept as written, the amounts numbers
  CURRENCY_TOTAL = { [1] = "verbatim" }, CURRENCY_TOTAL_CAP = { [1] = "verbatim" },
  CURRENCY_WEEKLY_CAP = { [1] = "verbatim" }, CURRENCY_SEASON_TOTAL = { [1] = "verbatim" },
  CURRENCY_SEASON_TOTAL_MAXIMUM = { [1] = "verbatim" },
  QUEST_PLAYERS_KILLED_NOPROGRESS = { [2] = "name" },
  QUEST_FACTION_NEEDED = { [1] = "name", [2] = "standing", [3] = "standing" },
  QUEST_FACTION_NEEDED_NOPROGRESS = { [1] = "name", [2] = "standing" },
  -- a spell's dual range ("Melee: 5 yd range") and a season currency requirement (the currency's name)
  SPELL_RANGE_DUAL = { [1] = "words" }, ITEM_REQ_AMOUNT_EARNED = { [2] = "name" },
  -- a spell's range is one distance, or its two ends ("8-30"), which is no single number
  SPELL_RANGE = { [1] = "range" },
  -- Communities: club, community, leader, inviter, realm, spec and class names and a name-check
  -- error are kept as written; "Guild" / "Community" / "Guilds" / "Communities", a reputation standing and a weekday
  -- are dictionary words shown in Japanese; a finder focus ("Social & Leveling") is a whole entry
  CLUB_FINDER_BANNED_POSTING_WARNING = { [1] = "word" }, ERR_CLUB_FINDER_ERROR_TYPE_FLAGGED_RENAME = { [1] = "word" },
  CLUB_FINDER_ROLE_TOOLTIP = { [1] = "word" }, CLUB_FINDER_FOCUS_STRING = { [1] = "entry" },
  CLUB_FINDER_LEADER = { [1] = "text" }, COMMUNITIES_INVIVATION_FRAME_LEADER_FORMAT = { [1] = "text" },
  CLUB_FINDER_REALM_NAME = { [1] = "text" },
  CLUB_FINDER_RECRUITING_ONE_SPEC = { [1] = "text", [2] = "text" },
  CLUB_FINDER_RECRUITING_TWO_SPECS = { [1] = "text", [2] = "text", [3] = "text" },
  CLUB_FINDER_RECRUITING_THREE_SPECS = { [1] = "text", [2] = "text", [3] = "text", [4] = "text" },
  CLUB_FINDER_RECRUITING_FOUR_SPECS = { [1] = "text", [2] = "text", [3] = "text", [4] = "text", [5] = "text" },
  COMMUNITIES_CALENDAR_EVENT_FORMAT = { [1] = "word", [2] = "text" },
  -- the name-check result is the client's sentence (C_Club.GetCommunityNameResultText, red-wrapped,
  -- communitiessettings.lua:355–371), periods included: `verbatim`, so these three are key-only (ONLY below)
  COMMUNITIES_CREATE_DIALOG_NAME_ERROR = { [1] = "verbatim" },
  COMMUNITIES_CREATE_DIALOG_SHORT_NAME_ERROR = { [1] = "verbatim" },
  COMMUNITIES_CREATE_DIALOG_NAME_AND_SHORT_NAME_ERROR = { [1] = "verbatim", [2] = "verbatim" },
  COMMUNITIES_INVITE_MANAGER_LABEL = { [1] = "text" }, COMMUNITIES_LIST_INVITATION_DISPLAY = { [1] = "text" },
  COMMUNITY_INVITATION_FRAME_INVITATION_TEXT = { [1] = "text" },
  REQUIRES_GUILD_FACTION = { [1] = "word" }, REQUIRES_GUILD_FACTION_TOOLTIP = { [1] = "word" },
  UNIT_TYPE_LEVEL_FACTION_TEMPLATE = { [2] = "text", [3] = "name" },
  -- Lines with a name, colour code, link or plural group around their words: a crafter's or gifter's name
  -- inside a colour code, a temporary enchant's name before its time left, the loot specialization's name, a
  -- talent tree's name, an item or skill name, a dialog's duration or player name, a reward faction, a tooltip's
  -- faction word, a chat hint's slash command, a quest waypoint's text. The dual-wield comparison carries the
  -- weapon's colour as eight hex digits before its name (`hex`).
  ITEM_CREATED_BY = { [1] = "text" }, ITEM_WRAPPED_BY = { [1] = "text" },
  ITEM_DELTA_DUAL_WIELD_COMPARISON_MAINHAND_DESCRIPTION = { [1] = "hex", [2] = "name" },
  ITEM_DELTA_DUAL_WIELD_COMPARISON_OFFHAND_DESCRIPTION = { [1] = "hex", [2] = "name" },
  LOOT_SPECIALIZATION_DEFAULT = { [1] = "name" }, TOOLTIP_TALENT_PREREQ = { [2] = "name" },
  ITEM_ENCHANT_TIME_LEFT_DAYS = { [1] = "name" }, ITEM_ENCHANT_TIME_LEFT_HOURS = { [1] = "name" },
  ITEM_ENCHANT_TIME_LEFT_MIN = { [1] = "name" }, ITEM_ENCHANT_TIME_LEFT_SEC = { [1] = "name" },
  ITEM_CREATE_LOOT_SPEC_ITEM = { [1] = "name" }, ITEM_MISSING = { [1] = "name" },
  ITEM_DISENCHANT_MIN_SKILL = { [1] = "name" }, REAGENT_COST_CONSUME_CHARGES = { [1] = "name" },
  REAGENT_COST_CONSUME_SINGLE_CHARGE = { [1] = "name" }, MAP_TOOLTIP_TIME_LEFT = { [1] = "entryOrText" },
  BONUS_OBJECTIVE_TIME_LEFT = { [1] = "entryOrText" }, WAYPOINT_OBJECTIVE_FORMAT_OPTIONAL = { [1] = "text" },
  DUEL_TO_THE_DEATH_REQUESTED = { [1] = "text", [2] = "text" },
  -- GetResSicknessDuration's C-side string, kept as written
  CONFIRM_XP_LOSS = { [1] = "text" },
  REMOVE_FRIEND_CONFIRMATION = { [1] = "text" }, BATTLETAG_REMOVE_FRIEND_CONFIRMATION = { [1] = "text" },
  REMOVE_TITLE_FRIEND_CONFIRMATION = { [1] = "text" },
  ACHIEVEMENT_COMPLETED_BY = { [1] = "text" }, ACHIEVEMENT_NOT_COMPLETED_BY = { [1] = "text" },
  ACHIEVEMENT_REQUIRES_GUILD_REPUTATION = { [1] = "standing" }, CALENDAR_VIEW_EVENTTITLE_LOCKED = { [1] = "name" },
  CLICK_BINDING_UNBOUND_OUTPUT = { [1] = "text" }, COMMUNITIES_CROSS_FACTION_BUTTON_TOOLTIP_TITLE = { [1] = "text" },
  CROSS_FACTION_INVITE_TOOLTIP = { [1] = "text" }, COMMUNITY_MEMBER_LIST_CROSS_FACTION = { [1] = "text" },
  GUILD_CHALLENGE_REWARD_GOLD = { [1] = "text" }, QUEST_REPUTATION_REWARD_TITLE = { [1] = "name" },
  QUEST_REPUTATION_REWARD_TOOLTIP = { [2] = "name" }, NPEV2_CHAT_HELP_HINT_DIFFERENT = { [1] = "text" },
  -- the friends tooltip's zone and realm (or region) are names (camelot friendsframe.lua:1964–1967)
  BNET_FRIEND_TOOLTIP_ZONE_AND_REALM = { [1] = "name", [2] = "text" },
  BNET_FRIEND_TOOLTIP_ZONE_AND_REGION = { [1] = "name", [2] = "text" },
  -- ADR-030: the Forever windows' templates whose %s is a name, a word or a duration (per family needs)
  ADDON_LIST_PERFORMANCE_CURRENT_CPU = { [1] = "text" }, ADDON_LIST_PERFORMANCE_ENCOUNTER_CPU = { [1] = "text" },
  CHARACTER_SPECIFIC_MACROS = { [1] = "text" }, CHATCONFIG_HEADER = { [1] = "text" }, CHAT_TAB_NAME = { [1] = "text" },
  CLICK_BINDING_INTERACTION_TITLE = { [1] = "entry" }, INSPECT_GUILD_FACTION = { [1] = "name" },
  LOOTUPGRADEFRAME_TITLE = { [1] = "name" },
  PROFESSIONS_CREATE_ALL_FORMAT = { [1] = "words" }, TRADE_WARNING_CHANGED_OFFER = { [1] = "text" },
  GUILD_CHARTER_TEMPLATE = { [1] = "text" }, SPELL_INTERRUPTED_BY = { [1] = "name" },
  WORLD_MAP_PLAYER_COORDS_MAP_NAME = { [3] = "name" }, WORLD_MAP_PLAYER_COORDS_MAP_NAME_INTEGER = { [3] = "name" },
  UNDISCOVERED_FACTION_FLIGHTPOINT = { [1] = "name" }, CURRENCY_TRANSFER_MENU_TITLE = { [1] = "name" },
  CURRENCY_TRANSFER_NEW_BALANCE_PREVIEW = { [1] = "text" }, GUILD_RENAME_OPTIONS_REFUND = { [1] = "time" },
  GUILD_RENAME_OPTIONS_RENAME_COOLDOWN = { [1] = "time" }, SL_SET_CONVERSION_RECHARGE_TIME = { [1] = "time" },
  -- "Time Left: %s": the black market's AUCTION_TIME_LEFT<n> word or a bonus objective's "5 min", one shape
  -- for the shared English. Any text after "Time Left:" matches; a value that is no entry is kept as written
  BLACK_MARKET_HOT_ITEM_TIME_LEFT = { [1] = "entryOrText" }, FACTION_CONTROLLED_TERRITORY = { [1] = "name" },
  TIME_IN_QUEUE = { [1] = "time" }, LFG_STATISTIC_AVERAGE_WAIT = { [1] = "time" },
  PVP_LEAVE_BUTTON_TIME = { [1] = "entry", [2] = "text" }, DEATH_RECAP_CAST_BY_TT = { [1] = "name", [2] = "name" },
  PVP_RATING_PREVIOUS = { [1] = "text" }, PVP_RATING_GAINED = { [1] = "text" }, PVP_RATING_NEW = { [1] = "text" },
  PVP_RATING_CURRENT = { [1] = "text" }, BATTLEGROUND_YOUR_PERSONAL_RATING = { [1] = "text" },
  BATTLEGROUND_ROLE_AVERAGE_MMV = { [1] = "text" }, COMBAT_TEXT_HONOR_GAINED = { [1] = "signed" },
  PVP_HONOR_CHANGE = { [1] = "signed" }, PVP_CONQUEST_CHANGE = { [1] = "signed" },
  PVP_RATING_CHANGE = { [1] = "signed" },
  -- two ratings around an arrow texture
  MATCHMAKING_YOUR_UPDATED_MATCHMAKING_VALUE = { [1] = "verbatim", [2] = "verbatim" },
  VOICE_CHAT_PROMPT_CHANNEL_ACTIVATE_PARTY = { [1] = "text" },
  VOICE_CHAT_PROMPT_CHANNEL_ACTIVATE_INSTANCE = { [1] = "text" },
  VOICE_CHAT_PROMPT_CHANNEL_ACTIVATE_RAID = { [1] = "text" },
  VOICE_CHAT_NOTIFICATION_CHANNEL_ACTIVATED_PARTY = { [1] = "text" },
  VOICE_CHAT_NOTIFICATION_CHANNEL_ACTIVATED_INSTANCE = { [1] = "text" },
  VOICE_CHAT_NOTIFICATION_CHANNEL_ACTIVATED_RAID = { [1] = "text" },
  VOICE_CHAT_NOTIFICATION_COMMS_MODE_PTT = { [1] = "text" }, RECENT_ALLY_INTERACTION_TIME_FORMAT = { [1] = "time" },
  RECENT_ALLY_PIN_EXPIRING_TOOLTIP = { [1] = "time" }, RAF_REWARD_TITLE = { [1] = "text" },
  REPORTING_REPORT_PLAYER = { [1] = "text" }, GM_TICKET_WAIT_TIME = { [1] = "time" },
  BN_TOAST_NEW_CLUB_INVITATION = { [1] = "text" }, TIME_PLAYED_ALERT = { [1] = "time" },
  KEY_UNBOUND_ERROR = { [1] = "text" },
  PRIMARY_KEY_UNBOUND_ERROR = { [1] = "text" },
  SETTINGS_BIND_KEY_TO_COMMAND_OR_CANCEL = { [1] = "text", [2] = "text" },
  MAC_MIC_PREMISSIONS_NOTIFICATION = { [1] = "text" }, CAA_DEBUFF_SELF_ALERT_FORMAT_DEBUFF_TYPE = { [1] = "word" },
  PREFERRED_PLAY_SETTINGS_LOCKED_REASON_FORMAT = { [1] = "time" }, GUILD_REPUTATION_WARNING = { [1] = "text" },
  GUILD_ACHIEVEMENTS_ELIGIBLE = { [3] = "text" }, GUILD_ACHIEVEMENTS_ELIGIBLE_MINXP = { [3] = "text" },
  GUILD_ACHIEVEMENTS_ELIGIBLE_MAXXP = { [1] = "text" }, BOSS_BANNER_LOOT_SET = { [1] = "text" },
  LOSS_OF_CONTROL_DISPLAY_INTERRUPT_SCHOOL = { [1] = "word" }, AUTOFOLLOWSTART = { [1] = "text" },
  AUTOFOLLOWSTOP = { [1] = "text" }, READY_CHECK_MESSAGE = { [1] = "text" },
  -- error keys whose English is another surface's template. One template is compiled per distinct English
  -- under the first key of the group, and these sort first, so they carry the kinds the group already had ("Requires
  -- %s" is ITEM_REQ_SKILL's `skill`; the ready check is READY_CHECK_MESSAGE's `text`), and, declared, they are not
  -- key-only (below), so the tooltip and ready-check lines still match unrestricted.
  ERR_USE_LOCKED_WITH_ITEM_S = { [1] = "skill" }, ERR_USE_LOCKED_WITH_SPELL_S = { [1] = "skill" },
  SPELL_FAILED_REQUIRES_SPELL_FOCUS = { [1] = "skill" }, SPELL_FAILED_TOTEMS = { [1] = "skill" },
  SPELL_FAILED_TOTEM_CATEGORY = { [1] = "skill" },
  ERR_RAID_LEADER_READY_CHECK_START_S = { [1] = "text" },
  -- error arguments that are words, not names (a mechanic ("stunned"), a power ("mana"), an item
  -- class ("Shield"), a difficulty), shown in Japanese when they are a dictionary entry, as written otherwise; and the
  -- cooldowns the client prints as a duration. [unverified: the exact words the client passes]
  ERR_ATTACK_PREVENTED_BY_MECHANIC_S = { [1] = "words" }, ERR_USE_PREVENTED_BY_MECHANIC_S = { [1] = "words" },
  SPELL_FAILED_PREVENTED_BY_MECHANIC = { [1] = "words" }, ERR_SPELL_FAILED_ALREADY_AT_FULL_POWER_S = { [1] = "words" },
  SPELL_FAILED_EQUIPPED_ITEM_CLASS = { [1] = "words" }, SPELL_FAILED_EQUIPPED_ITEM_CLASS_MAINHAND = { [1] = "words" },
  SPELL_FAILED_EQUIPPED_ITEM_CLASS_OFFHAND = { [1] = "words" },
  ERR_DUNGEON_DIFFICULTY_CHANGED_S = { [1] = "words" }, ERR_RAID_DIFFICULTY_CHANGED_S = { [1] = "words" },
  ERR_PLAYER_DIFFICULTY_CHANGED_S = { [1] = "words" }, ERR_LEGACY_RAID_DIFFICULTY_CHANGED_S = { [1] = "words" },
  ERR_PARTY_LFG_BOOT_COOLDOWN_S = { [1] = "time" }, ERR_PARTY_LFG_BOOT_NOT_ELIGIBLE_S = { [1] = "time" },
  ERR_PARTY_LFG_BOOT_INPATIENT_TIMER_S = { [1] = "time" }, ERR_DIFFICULTY_CHANGE_COOLDOWN_S = { [1] = "time" },
  ERR_DIFFICULTY_CHANGE_COMBAT_COOLDOWN_S = { [1] = "time" }, ERR_CHALLENGE_MODE_RESET_COOLDOWN_S = { [1] = "time" },
  -- removed from a community, :format(clubName) (communitieserrors.lua:126–132), the name as written
  CLUB_REMOVED_REASON_BANNED = { [1] = "text" }, CLUB_REMOVED_REASON_CLUB_DESTROYED = { [1] = "text" },
  CLUB_REMOVED_REASON_REMOVED = { [1] = "text" },
  -- system chat: words, not names: a stat ("Your Strength increases by 1."); the player's own away /
  -- busy message and the guild message of the day as typed (periods included); time played is a duration line
  LEVEL_UP_STAT = { [1] = "words" }, MARKED_AFK_MESSAGE = { [1] = "verbatim" }, MARKED_DND = { [1] = "verbatim" },
  GUILD_MOTD_TEMPLATE = { [1] = "verbatim" }, TIME_PLAYED_TOTAL = { [1] = "entry" },
  TIME_PLAYED_LEVEL = { [1] = "entry" },
  -- the voice service a group switched to: VOICE_CHAT_SERVICE_DISCORD / _LEGACY (channelframe.lua:568–569)
  VOICE_CHAT_SERVICE_SWITCHING = { [1] = "entryOrText" }, -- "Discord" is a name and stays as written
  -- a group finder listing's voice mode, VOICE_CHAT_MODE_NONE / _LEGACY / _DISCORD / _CUSTOM
  -- (blizzard_groupfinder_vanillastyle/blizzard_lfgvanilla_browse.lua:697–700)
  VOICE_CHAT_MODE_FORMAT = { [1] = "entry" },
  -- the add-alert disabled tooltip, "Cannot add cooldown alert: %s" around a status key
  -- (cooldownviewersettings.lua:291–292, 1793–1798)
  COOLDOWN_VIEWER_SETTINGS_ACTION_ADD_ALERT = { [1] = "entry" },
  -- a declared entry replaces a chat key's all-`text` default: every argument named
  ROLE_CHANGED_INFORM = { [1] = "text", [2] = "words" }, -- the role: Tank / Healer / Damage
  ROLE_CHANGED_INFORM_WITH_SOURCE = { [1] = "text", [2] = "words", [3] = "text" },
  EVENT_SCHEDULER_CHAT_REMINDER_SOON = { [1] = "text", [2] = "time" },
  COMMUNITIES_CHANNEL_ADDED_TO_CHAT_WINDOW = { [2] = "text" },
  COMMUNITIES_CHANNEL_REMOVED_FROM_CHAT_WINDOW = { [2] = "text" }, -- "[2. Trade]": the channel's name as written
  -- the chat line prefixes ("%s says: "): the name as written; UI/ChatSystem swaps their words by key only
  CHAT_SAY_GET = { [1] = "text" }, CHAT_YELL_GET = { [1] = "text" }, CHAT_WHISPER_GET = { [1] = "text" },
  CHAT_WHISPER_INFORM_GET = { [1] = "text" }, CHAT_BN_WHISPER_GET = { [1] = "text" },
  CHAT_BN_WHISPER_INFORM_GET = { [1] = "text" }, CHAT_AFK_GET = { [1] = "text" }, CHAT_DND_GET = { [1] = "text" },
  CHAT_CHANNEL_JOIN_GET = { [1] = "text" }, CHAT_CHANNEL_LEAVE_GET = { [1] = "text" },
  CHAT_RAID_WARNING_GET = { [1] = "text" }, CHAT_MONSTER_SAY_GET = { [1] = "text" },
  CHAT_MONSTER_YELL_GET = { [1] = "text" }, CHAT_MONSTER_WHISPER_GET = { [1] = "text" },
  -- a community action's error line is the action's sentence and a community error sentence
  -- (actionString:format(errorString), blizzard_communities/communitieserrors.lua:120–132): the second is an entry
  ERROR_CLUB_ACTION_ADD_BAN = { [1] = "entry" }, ERROR_CLUB_ACTION_CREATE = { [1] = "entry" },
  ERROR_CLUB_ACTION_CREATE_COMMUNITY = { [1] = "entry" }, ERROR_CLUB_ACTION_CREATE_MESSAGE = { [1] = "entry" },
  ERROR_CLUB_ACTION_CREATE_STREAM = { [1] = "entry" }, ERROR_CLUB_ACTION_CREATE_TICKET = { [1] = "entry" },
  ERROR_CLUB_ACTION_DECLINE_INVITATION = { [1] = "entry" }, ERROR_CLUB_ACTION_DESTROY = { [1] = "entry" },
  ERROR_CLUB_ACTION_DESTROY_COMMUNITY = { [1] = "entry" }, ERROR_CLUB_ACTION_DESTROY_MESSAGE = { [1] = "entry" },
  ERROR_CLUB_ACTION_DESTROY_STREAM = { [1] = "entry" }, ERROR_CLUB_ACTION_DESTROY_TICKET = { [1] = "entry" },
  ERROR_CLUB_ACTION_EDIT = { [1] = "entry" }, ERROR_CLUB_ACTION_EDIT_COMMUNITY = { [1] = "entry" },
  ERROR_CLUB_ACTION_EDIT_MEMBER = { [1] = "entry" }, ERROR_CLUB_ACTION_EDIT_MEMBER_NOTE = { [1] = "entry" },
  ERROR_CLUB_ACTION_EDIT_MESSAGE = { [1] = "entry" }, ERROR_CLUB_ACTION_EDIT_STREAM = { [1] = "entry" },
  ERROR_CLUB_ACTION_GET_BANS = { [1] = "entry" }, ERROR_CLUB_ACTION_GET_INVITATIONS = { [1] = "entry" },
  ERROR_CLUB_ACTION_GET_TICKET = { [1] = "entry" }, ERROR_CLUB_ACTION_GET_TICKETS = { [1] = "entry" },
  ERROR_CLUB_ACTION_INVITE_MEMBER = { [1] = "entry" }, ERROR_CLUB_ACTION_KICK_MEMBER = { [1] = "entry" },
  ERROR_CLUB_ACTION_LEAVE = { [1] = "entry" }, ERROR_CLUB_ACTION_LEAVE_COMMUNITY = { [1] = "entry" },
  ERROR_CLUB_ACTION_REDEEM_TICKET = { [1] = "entry" }, ERROR_CLUB_ACTION_REMOVE_BAN = { [1] = "entry" },
  ERROR_CLUB_ACTION_REVOKE_INVITATION = { [1] = "entry" }, ERROR_CLUB_ACTION_SUBSCRIBE = { [1] = "entry" },
  ERROR_CLUB_ACTION_SUBSCRIBE_COMMUNITY = { [1] = "entry" },
  -- ADR-038: names, tabs, channels, spells,
  -- layouts, categories, adapters, recipes and currencies are `text`; a shared English declares the same kinds under
  -- every key of its group ("%s Specific", "Created by %s", "%s deposited %s", "%s |cffff2020withdrew|r %s", "%s %s")
  BLIZZARD_COMBAT_LOG_MENU_BOTH = { [1] = "text" }, BLIZZARD_COMBAT_LOG_MENU_INCOMING = { [1] = "text" },
  BLIZZARD_COMBAT_LOG_MENU_OUTGOING = { [1] = "text" }, BLIZZARD_COMBAT_LOG_MENU_OUTGOING_ME = { [1] = "text" },
  BLIZZARD_COMBAT_LOG_MENU_SPELL_LINK = { [1] = "text" },
  COOLDOWN_VIEWER_SETTINGS_ASSIGN_TO_CATEGORY = { [1] = "text" },
  COOLDOWN_VIEWER_SETTINGS_CHARACTER_LAYOUTS_HEADER = { [1] = "text" },
  HUD_EDIT_MODE_CHARACTER_LAYOUTS_HEADER = { [1] = "text" },
  COOLDOWN_VIEWER_SETTINGS_ERROR_CANNOT_SWITCH_TO_LAYOUT_TOOLTIP_LINE = { [1] = "text", [2] = "text" },
  GUILDCONTROL_DISCORD_SETTINGS = { [1] = "text" }, SOCIAL_ENABLE_DISCORD_FUNCTIONALITY = { [1] = "text" }, -- |A…|a
  LEAVE_ZONE = { [1] = "name" }, TRANSMOG_SETS_FAVORITE_WITH_DESCRIPTION = { [1] = "text" },
  TRANSMOG_SETS_UNFAVORITE_WITH_DESCRIPTION = { [1] = "text" }, VOTE_TO_ABANDON_ON_COOLDOWN = { [1] = "time" },
  GX_ADAPTER_EXTERNAL = { [1] = "text" }, GX_ADAPTER_LOW_POWER = { [1] = "text" },
  ALREADY_FRIEND_FMT = { [1] = "text" },
  RAF_RECRUIT_ACTIVITY_DESCRIPTION = { [1] = "text" },
  DUNGEON_DIFFICULTY_BANNER_TOOLTIP = { [1] = "words" }, LOOT_HISTORY_CURRENT_WINNER = { [1] = "words" },
  RECENT_ALLY_TOOLTIP_LEVEL_RACE_FORMAT = { [2] = "text", [3] = "text" }, TOKEN_TRY_AGAIN_LATER = { [1] = "time" },
  TRADESKILL_RECIPE_LEVEL_RECIPE_FORMAT = { [1] = "name" },
  TRADESKILL_RECIPE_LEVEL_DROPDOWN_OPTION_FORMAT = { [1] = "text" }, -- "Rank %s": TALENT_BUTTON_…_NO_MAX_FORMAT's kinds
  TUTORIAL_TOKEN_GAME_TIME_STEP_2_BALANCE = { [1] = "verbatim" },
  AUCTION_HOUSE_BUYER_FORMAT = { [1] = "text" }, AUCTION_HOUSE_HIGH_BIDDER_FORMAT = { [1] = "text" },
  AUCTION_HOUSE_TIME_LEFT_FORMAT_ACTIVE = { [1] = "text" }, -- a colour-wrapped SecondsFormatter duration, as written
  AUCTION_HOUSE_TOOLTIP_DURATION_FORMAT = { [1] = "entry" },
  AUCTION_HOUSE_TOOLTIP_MULTIPLE_SELLERS_FORMAT = { [1] = "text" },
  AUCTION_HOUSE_TOOLTIP_OVERFLOW_SELLERS_FORMAT = { [1] = "text" },
  AUCTION_HOUSE_TOOLTIP_SELLER_FORMAT = { [1] = "text" },
  PROFESSIONS_REQUIRED_TOOLS = { [1] = "name" }, OPTIONAL_QUEST_OBJECTIVE_DESCRIPTION = { [1] = "verbatim" },
  TOOLTIP_VIGNETTE_OBJECTIVE_DEFEAT = { [1] = "name" },
  TOOLTIP_VIGNETTE_OBJECTIVE_DEFEAT_SHOW_HEALTH = { [1] = "name", [2] = "percent" },
  ACHIEVEMENTS_COMPLETED_CATEGORY = { [1] = "text" }, ACHIEVEMENT_META_COMPLETED_DATE = { [1] = "text" },
  AURA_END = { [1] = "name" }, CALENDAR_ANNOUNCEMENT_CREATEDBY_PLAYER = { [1] = "text" },
  -- "%s Begins" / "%s Ends" wrap only a holiday's title, the game's own name for it (UI/Calendar)
  CALENDAR_EVENT_CREATORNAME = { [1] = "text" }, CALENDAR_EVENTNAME_FORMAT_END = { [1] = "name" },
  CALENDAR_EVENTNAME_FORMAT_RAID_LOCKOUT = { [1] = "name" }, CALENDAR_EVENTNAME_FORMAT_RAID_RESET = { [1] = "name" },
  CALENDAR_EVENTNAME_FORMAT_START = { [1] = "name" }, CALENDAR_EVENT_INVITEDBY_PLAYER = { [1] = "text" },
  -- the barber shop's choice line ("3: Brown") and a locked choice's source ("Source: See colors")
  CHARACTER_CUSTOMIZATION_CHOICE_TOOLTIP = { [2] = "customizationChoice" },
  BARBERSHOP_CUSTOMIZATION_SOURCE_FORMAT = { [1] = "customizationSource" },
  -- the holiday's description is a HolidayDescription row's Japanese when it is one, else as written; a time is
  -- GameTime_GetFormattedTime's (TIME_TWELVEHOURAM / _PM, or digits): its Japanese when it is an entry
  CALENDAR_HOLIDAYFRAME_BEGINSENDS = { [1] = "holidayDescription", [2] = "text", [3] = "entryOrText", [4] = "text",
    [5] = "entryOrText" },
  CALENDAR_RAID_LOCKOUT_DESCRIPTION = { [1] = "name", [2] = "entryOrText" },
  CALENDAR_RAID_RESET_DESCRIPTION = { [1] = "name", [2] = "entryOrText" },
  CALENDAR_SIGNEDUP_FOR_GUILDEVENT_WITH_STATUS = { [1] = "entry" },
  CALENDAR_VIEW_EVENTTYPE = { [1] = "entry", [2] = "text" },
  CLICK_BINDING_MACRO_TITLE = { [1] = "text" }, -- CLICK_BINDINGS_BINDING_TEXT_FORMAT's kinds below
  CRAFTING_ORDER_RECIPE_PROFESSION_FMT = { [1] = "name" }, CRAFTING_ORDER_TIME_PENDING_FMT = { [1] = "time" },
  CURRENCY_TRANSFER_DESTINATION = { [1] = "text" },
  DEATH_RECAP_DAMAGE_TT = { [1] = "text", [2] = "words" }, TEXT_MODE_A_STRING_VALUE_SCHOOL = { [1] = "text",
  [2] = "words" },
  TEXT_MODE_A_STRING_RESULT_ABSORB = { [1] = "text" }, TEXT_MODE_A_STRING_RESULT_BLOCK = { [1] = "text" },
  TEXT_MODE_A_STRING_RESULT_OVERKILLING = { [1] = "text" }, TEXT_MODE_A_STRING_RESULT_RESIST = { [1] = "text" },
  DISCORD_GUILD_LINKED_CHANNEL = { [1] = "text" }, DISCORD_GUILD_LINKED_SERVER = { [1] = "text" },
  DISCORD_VALID_SERVER_CHANNEL_LIST = { [1] = "text" }, ENCHANTED_TOOLTIP_LINE = { [1] = "name" },
  ENCOUNTER_JOURNAL_SEARCH_RESULTS = { [1] = "verbatim" },
  FULLDATE = { [1] = "word", [2] = "word" }, -- the weekday and the month (a Japanese date)
  GUILDBANK_BUYTAB_MONEY_FORMAT = { [1] = "text", [2] = "verbatim" },
  GUILDBANK_DEPOSIT_FORMAT = { [1] = "text", [2] = "verbatim" }, GUILDBANK_DEPOSIT_MONEY_FORMAT = { [1] = "text",
  [2] = "verbatim" },
  GUILDBANK_WITHDRAW_FORMAT = { [1] = "text", [2] = "verbatim" },
  GUILDBANK_WITHDRAW_MONEY_FORMAT = { [1] = "text", [2] = "verbatim" },
  GUILDBANK_GUILD_RENAME_PURCHASE = { [1] = "text", [2] = "verbatim" },
  GUILDBANK_GUILD_RENAME_REFUND = { [1] = "text", [2] = "verbatim" },
  GUILDBANK_REPAIR_MONEY_FORMAT = { [1] = "text", [2] = "verbatim" },
  GUILDBANK_WITHDRAWFORTAB_MONEY_FORMAT = { [1] = "text", [2] = "verbatim" },
  GUILDBANK_MOVE_FORMAT = { [1] = "text", [2] = "verbatim", [4] = "text", [5] = "text" },
  GUILDBANK_AWARD_MONEY_SUMMARY_FORMAT = { [1] = "verbatim" }, GUILDBANK_UNLOCKTAB_FORMAT = { [1] = "text" },
  GUILDBANK_INFO_TITLE_FORMAT = { [1] = "text" }, GUILDBANK_LOG_TITLE_FORMAT = { [1] = "text" },
  GUILDBANK_REMAINING_MONEY = { [1] = "text", [2] = "entry" }, GUILD_BANK_LOG_TIME = { [1] = "time" },
  GUILD_TRADE_SKILL_TITLE = { [1] = "name" }, NOT_ENOUGH_CURRENCY = { [1] = "name" },
  QUICK_JOIN_TOAST_LFGLIST_MESSAGE = { [1] = "text", [2] = "verbatim" },
  QUICK_JOIN_TOAST_MESSAGE = { [1] = "text", [2] = "entryOrText" }, SOCIAL_QUEUE_FORMAT_BATTLEGROUND = { [1] = "name" },
  TRANSMOGRIFIED_ENCHANT = { [1] = "name" },
  VOICE_CHAT_CHANNEL_ANNOUNCE = { [1] = "verbatim", [2] = "verbatim", [3] = "verbatim" }, -- the voiceParts label form
  VOICE_CHAT_CHANNEL_MANAGEMENT_TIP = { [1] = "text", [2] = "text" },
  BAG_FILTER_ASSIGNED_TO = { [1] = "entryList" }, BANK_TAB_DEPOSIT_ASSIGNMENTS = { [1] = "entryList" },
  BANK_TAB_EXPANSION_ASSIGNMENT = { [1] = "entry" },
  GUILDEVENT_TYPE_DEMOTE = { [1] = "text", [2] = "text", [3] = "text" }, GUILDEVENT_TYPE_INVITE = { [1] = "text",
  [2] = "text" },
  GUILDEVENT_TYPE_JOIN = { [1] = "text" }, GUILDEVENT_TYPE_PROMOTE = { [1] = "text", [2] = "text", [3] = "text" },
  GUILDEVENT_TYPE_QUIT = { [1] = "text" }, GUILDEVENT_TYPE_REMOVE = { [1] = "text", [2] = "text" },
  GUILD_EVENT_FORMAT = { [1] = "entry", [2] = "text", [3] = "verbatim" }, -- [1] TODAY (colour-wrapped) or a weekday
  ITEM_COMPARISON_SWAP_ITEM_MAINHAND_DESCRIPTION = { [1] = "text" },
  ITEM_COMPARISON_SWAP_ITEM_OFFHAND_DESCRIPTION = { [1] = "text" },
  TALENTS_LINK_FORMAT = { [1] = "text", [2] = "text" }, COMMUNITIES_MESSAGE_OF_THE_DAY_FORMAT = { [1] = "verbatim" },
  RESTRICT_CHAT_TOOLTIP_FORMAT = { [1] = "entry", [2] = "entry" },
  -- the battle popups (blizzard_lfgutil/mainline/pvphelper.lua): a battle's name and a group's leader are
  -- copied as written; the closing countdown is a duration
  QUEUED_FOR = { [1] = "verbatim" }, INVITATION = { [1] = "verbatim" }, INVITATION_XREALM = { [1] = "verbatim" },
  INVITATION_XSHARD = { [1] = "verbatim" },
  WARGAME_CHALLENGED = { [1] = "verbatim", [2] = "verbatim" }, ARENA_COMPLETE_MESSAGE = { [1] = "time" },
  BATTLEGROUND_COMPLETE_MESSAGE = { [1] = "time" }, INSTANCE_SHUTDOWN_MESSAGE = { [1] = "time" },
  -- the recruitment dialog: a faction and a realm name, a date the client formats
  RAF_RECRUITS_FACTION_AND_REALM = { [1] = "verbatim", [2] = "verbatim" },
  RAF_ACTIVE_LINK_EXPIRE_DATE = { [1] = "verbatim" }, RAF_EXPENDED_LINK_EXPIRE_DATE = { [1] = "verbatim" },
  -- the Click Cast Bindings row: the modifier keys ("SHIFT-ALT", the key names as the keyboard shows them) and a mouse
  -- button word (blizzard_clickbindingui.lua:224–231)
  CLICK_BINDINGS_BINDING_TEXT_FORMAT = { [1] = "modifiers", [2] = "entry" },
  -- the audio assist resource options: the player's power word (the global named by the power token: a dictionary
  -- word)
  CAA_SAY_PLAYER_RESOURCE_LABEL = { [1] = "entry" }, CAA_SAY_PLAYER_RESOURCE_TOOLTIP = { [1] = "entry" },
  CAA_SAY_PLAYER_RESOURCE_FORMAT_TOOLTIP = { [1] = "entry" },
  CAA_SAY_PLAYER_RESOURCE_THROTTLE_TOOLTIP = { [1] = "entry" },
  CAA_SAY_PLAYER_RESOURCE_VOICE_TOOLTIP = { [1] = "entry" }, CAA_SAY_PLAYER_RESOURCE_VOLUME_TOOLTIP = { [1] = "entry" },
  -- the dialog templates (UI/Popups fills them from the dialog's own arguments, Index:formatArgs; a %s is a
  -- name, an amount or a sentence the client passes, copied as written) and the special dialogs' templates
  ABANDON_QUEST_CONFIRM = { [1] = "questTitle" },
  ABANDON_QUEST_CONFIRM_WITH_ITEMS = { [1] = "questTitle", [2] = "verbatim" },
  ADDON_ACTION_FORBIDDEN = { [1] = "verbatim" }, ADDON_PERFORMANCE_SPECIFIC_ERROR_TEXT = { [1] = "verbatim" },
  ANIMA_DIVERSION_CONFIRM_CHANNEL = { [1] = "verbatim", [2] = "verbatim" },
  ANIMA_DIVERSION_CONFIRM_REINFORCE = { [1] = "verbatim" }, AREA_SPIRIT_HEAL = { [2] = "verbatim" },
  ARTIFACT_RESPEC = { [1] = "verbatim" }, ARTIFACT_RESPEC_NOT_ENOUGH_POWER = { [1] = "verbatim" },
  BILLING_NAG_DIALOG = { [2] = "verbatim" }, BLACK_MARKET_AUCTION_CONFIRMATION = { [1] = "verbatim" },
  BLOCK_INVITES_CONFIRMATION = { [1] = "verbatim" }, BROWSER_EXTERNAL_LINK_DIALOG = { [1] = "verbatim" },
  CALENDAR_ERROR_CREATEDATE_AFTER_MAX = { [2] = "verbatim" }, CAMP_TIMER = { [2] = "verbatim" },
  CHANNEL_INVITE = { [1] = "verbatim" }, CHANNEL_PASSWORD = { [1] = "verbatim" },
  CHAT_INVITE_NOTICE_POPUP = { [1] = "verbatim", [2] = "verbatim" },
  CHAT_PASSWORD_NOTICE_POPUP = { [1] = "verbatim" }, CONFIRM_AZERITE_EMPOWERED_ITEM_RESPEC = { [1] = "verbatim" },
  CONFIRM_AZERITE_EMPOWERED_ITEM_RESPEC_EXPENSIVE = { [1] = "verbatim", [2] = "verbatim", [3] = "verbatim" },
  CONFIRM_BATTLEFIELD_ENTRY = { [1] = "verbatim" }, CONFIRM_BINDER = { [1] = "verbatim" },
  CONFIRM_DELETE_EQUIPMENT_SET = { [1] = "verbatim" }, CONFIRM_DESTROY_COMMUNITY_STREAM_LABEL = { [1] = "verbatim" },
  CONFIRM_GARRISON_FOLLOWER_TEMPORARY_ABILITY = { [1] = "verbatim" }, CONFIRM_GUILD_LEAVE = { [1] = "verbatim" },
  CONFIRM_GUILD_PROMOTE = { [1] = "verbatim" }, CONFIRM_HIGH_COST_ITEM = { [1] = "name" },
  CONFIRM_LEAVE_COMMUNITY_SUBTEXT = { [1] = "verbatim" },
  CONFIRM_LOOT_DISTRIBUTION = { [1] = "verbatim", [2] = "verbatim" },
  CONFIRM_MERCHANT_TRADE_TIMER_REMOVAL = { [1] = "verbatim" }, CONFIRM_OVERWRITE_EQUIPMENT_SET = { [1] = "verbatim" },
  -- a merchant's cost list, each name in Japanese while names are on, and the spec line as written
  CONFIRM_PURCHASE_NONREFUNDABLE_ITEM = { [1] = "costs", [2] = "verbatim" },
  CONFIRM_PURCHASE_TOKEN_ITEM = { [1] = "costs", [2] = "verbatim" },
  CONFIRM_REFUND_TOKEN_ITEM = { [1] = "verbatim", [2] = "verbatim" },
  CONFIRM_REMOVE_COMMUNITY_MEMBER_LABEL = { [1] = "verbatim" }, CONFIRM_SAVE_EQUIPMENT_SET = { [1] = "verbatim" },
  CONFIRM_SUMMON = { [1] = "verbatim", [2] = "verbatim", [4] = "verbatim" },
  CONFIRM_SUMMON_SCENARIO = { [1] = "verbatim", [2] = "verbatim", [4] = "verbatim" },
  CONFIRM_SUMMON_STARTING_AREA = { [1] = "verbatim", [2] = "verbatim", [4] = "verbatim" },
  COOLDOWN_VIEWER_SETTINGS_DELETE_LAYOUT_DIALOG_TITLE = { [1] = "text" },
  COOLDOWN_VIEWER_SETTINGS_RENAME_LAYOUT_DIALOG_TITLE = { [1] = "text" },
  CRAFTING_ORDERS_IGNORE_CONFIRMATION = { [1] = "verbatim" }, DEATH_RELEASE_TIMER = { [2] = "verbatim" },
  DELETE_GOOD_ITEM = { [1] = "verbatim" }, DELETE_GOOD_ITEM_GAMEPAD = { [1] = "verbatim" },
  DELETE_GOOD_QUEST_ITEM = { [1] = "verbatim" }, DELETE_GOOD_QUEST_ITEM_GAMEPAD = { [1] = "verbatim" },
  DELETE_ITEM = { [1] = "verbatim" }, DELETE_MAIL_CONFIRMATION = { [1] = "verbatim" },
  DELETE_QUEST_ITEM = { [1] = "verbatim" }, DUEL_OUTOFBOUNDS_TIMER = { [2] = "verbatim" },
  DUEL_REQUESTED = { [1] = "verbatim" }, DUEL_TO_THE_DEATH_CHALLENGE_CONFIRM = { [1] = "verbatim" },
  GARRISON_BOOT_TIMER = { [2] = "verbatim" },
  GROUP_FINDER_DELIST_WARNING_SUBTEXT = { [1] = "verbatim" },
  GROUP_FINDER_DELIST_WARNING_TITLE = { [1] = "verbatim" },
  GUILD_RENAME_DIALOG_TEXT = { [1] = "verbatim", [2] = "verbatim" },
  GUILD_RENAME_REFUND_DIALOG_SUBTEXT = { [1] = "verbatim" },
  GUILD_RENAME_REFUND_DIALOG_TEXT = { [1] = "verbatim", [2] = "verbatim", [3] = "verbatim" },
  HARDCORE_GUILDLEADER_DEATH = { [1] = "verbatim" }, INSTANCE_BOOT_TIMER = { [2] = "verbatim" },
  INSTANCE_LOCK_TIMER = { [1] = "verbatim", [2] = "verbatim" }, LFG_OFFER_CONTINUE = { [1] = "verbatim" },
  LIMITED_CURRENCY_PURCHASE = { [1] = "verbatim", [3] = "verbatim", [4] = "verbatim" },
  LIMITED_CURRENCY_PURCHASE_FINAL = { [1] = "verbatim", [2] = "verbatim", [3] = "verbatim" },
  LOOT_NO_DROP = { [1] = "verbatim" }, MAC_INPUT_MONITORING1014 = { [1] = "verbatim" },
  MAC_INPUT_MONITORING1015 = { [1] = "verbatim" }, MAC_OPEN_UNIVERSAL_ACCESS1090 = { [1] = "verbatim" },
  PET_BATTLE_PVP_DUEL_REQUESTED = { [1] = "verbatim" }, PET_RENAME_CONFIRMATION = { [1] = "verbatim" },
  PREMADE_GROUP_INSECURE_SEARCH = { [1] = "verbatim" },
  PROFESSIONS_RECRAFTING_REPLACE_OPTIONAL = { [1] = "verbatim" }, PROFESSION_CONFIRMATION1 = { [1] = "verbatim" },
  PROFESSION_CONFIRMATION2 = { [1] = "verbatim" }, PROFESSION_RESPEC_CONFIRMATION = { [1] = "verbatim" },
  PURCHASE_UNIQUE_AUCTION_CONFIRMATION = { [1] = "verbatim" }, QUEST_ACCEPT = { [1] = "verbatim", [2] = "questTitle" },
  QUEST_ACCEPT_LOG_FULL = { [1] = "verbatim", [2] = "questTitle" }, QUIT_TIMER = { [2] = "verbatim" },
  RAF_REMOVE_RECRUIT_CONFIRM = { [1] = "verbatim" }, REMOVE_AUTHENTICATOR_FROM_RANK = { [1] = "verbatim" },
  REPLACE_ENCHANT = { [1] = "verbatim", [2] = "verbatim" }, REPORT_BATTLEPET_NAME_CONFIRMATION = { [1] = "verbatim" },
  REPORT_PET_NAME_CONFIRMATION = { [1] = "verbatim" }, REPORT_SPAM_CONFIRMATION = { [1] = "verbatim" },
  RESURRECT_REQUEST = { [1] = "verbatim" }, RESURRECT_REQUEST_NO_SICKNESS = { [1] = "verbatim" },
  SAVED_VARIABLES_TOO_LARGE = { [1] = "verbatim" }, SET_FRIENDNOTE_LABEL = { [1] = "verbatim" },
  SL_SET_CONVERSION_ONE_CHARGE_REMAINING = { [1] = "verbatim" },
  TRADE_POTENTIAL_REMOVE_TRANSMOG = { [1] = "verbatim" }, TRADE_WITH_QUESTION = { [1] = "verbatim" },
  TRANSMOG_CUSTOM_SET_CONFIRM_DELETE = { [1] = "verbatim" },
  TRANSMOG_CUSTOM_SET_CONFIRM_OVERWRITE = { [1] = "verbatim" }, UNLEARN_SKILL = { [1] = "verbatim" },
  UNLEARN_SKILL_GAMEPAD = { [1] = "verbatim" }, VOTE_BOOT_PLAYER = { [1] = "verbatim", [2] = "verbatim" },
  VOTE_BOOT_REASON_REQUIRED = { [1] = "verbatim" }, WORLD_PVP_DESERTER = { [1] = "verbatim" },
  WORLD_PVP_ENTER = { [1] = "verbatim", [3] = "verbatim" }, WORLD_PVP_EXITED_BATTLE = { [1] = "verbatim" },
  WORLD_PVP_FAIL = { [1] = "verbatim" }, WORLD_PVP_INVITED = { [1] = "verbatim" },
  WORLD_PVP_INVITED_WARMUP = { [1] = "verbatim" }, WORLD_PVP_LOW_LEVEL = { [1] = "verbatim" },
  WORLD_PVP_NOT_WHILE_IN_RAID = { [1] = "verbatim" }, WORLD_PVP_PENDING = { [1] = "verbatim" },
  WORLD_PVP_PENDING_REMOTE = { [1] = "verbatim" }, WORLD_PVP_QUEUED = { [1] = "verbatim" },
  WORLD_PVP_QUEUED_WARMUP = { [1] = "verbatim" },
  -- the strings the loaded Forever files name outside the hooked windows' own files (pipeline/ui_loadset.txt):
  -- every text argument shown as the client wrote it
  ADDON_LOAD_FAILED = { [1] = "text", [2] = "text" },
  ADDON_PERFORMANCE_SPECIFIC_WARNING_TEXT = { [1] = "text" },
  BATTLEFIELD_BORDER_WARNING = { [1] = "name", [2] = "text" },
  BLIZZARD_STORE_VAS_ERROR_TOO_MUCH_MONEY_FOR_LEVEL = { [1] = "text" },
  BN_INLINE_TOAST_BROADCAST = { [1] = "text", [2] = "text" },
  BN_INLINE_TOAST_FRIEND_PENDING = { [1] = "text" },
  CENSORED_MESSAGE_SENT = { [1] = "text" },
  CHARACTER_FORM = { [1] = "name" },
  CHARACTER_LINK_CLASS_LEVEL_SPEC_TOOLTIP = { [2] = "text", [3] = "name" },
  CHAT_FILTERED = { [1] = "text" },
  CHAT_IGNORED = { [1] = "text" },
  CLUB_FINDER_LINK_COMMUNITY = { [1] = "text" },
  CLUB_FINDER_LINK_GUILD = { [1] = "text" },
  CLUB_INVITE_HYPERLINK_TEXT = { [1] = "text" },
  COMMUNITIES_ADD_DIALOG_CREATE_WOW_LABEL = { [1] = "text" },
  -- the delete-community lines an earlier build showed (their Japanese still ships: English is additive)
  CONFIRM_DESTROY_CHARACTER_COMMUNITY = { [1] = "text" }, CONFIRM_DESTROY_COMMUNITY = { [1] = "text" },
  CONFIRM_DESTROY_CHARACTER_COMMUNITY_UNPROMPTED = { [1] = "text" },
  CONFIRM_DESTROY_COMMUNITY_UNPROMPTED = { [1] = "text" },
  CONFIRM_GLYPH_PLACEMENT_NO_COST = { [1] = "name", [2] = "name" },
  CONFIRM_GLYPH_REMOVAL = { [1] = "name" },
  CONFIRM_LEAVE_CHARACTER_COMMUNITY_SUBTEXT = { [1] = "verbatim" },
  CONFIRM_LEAVE_RATED_MATCH_WITH_PENALTY = { [2] = "text", [3] = "text" },
  CONFIRM_REMOVE_CHARACTER_COMMUNITY_MEMBER_LABEL = { [1] = "text" },
  CONFIRM_UPGRADE_ITEM = { [1] = "text" },
  CONFIRM_UPGRADE_ITEM_BIND = { [1] = "text" },
  CONFIRM_XP_LOSS_AGAIN = { [1] = "text" },
  CRITERIA_COMPLETED_DATE = { [1] = "text" },
  DIALOG_CONFIRMATION_PROMPT_MKB = { [1] = "text" }, -- the word the player types to confirm, as the client wrote it
  DISCORD_USER_WITH_ID = { [1] = "text" },
  FRIENDS_FRIENDS_HEADER = { [1] = "text" },
  GENERIC_TRAIT_FRAME_CONFIRM_PURCHASE_FORMAT = { [1] = "text" },
  GM_CHAT_LAST_SESSION = { [1] = "text" },
  GUILD_NEWS_DUNGEON_ENCOUNTER_HEROIC = { [1] = "name" },
  GUILD_NEWS_DUNGEON_ENCOUNTER_MYTHIC = { [1] = "name" },
  GUILD_NEWS_MOTD = { [1] = "text" },
  HOUSING_DASHBOARD_NEIGHBORHOOD_FAVOR = { [1] = "text", [2] = "text" },
  INSTANCE_UNAVAILABLE_OTHER_NO_VALID_ROLES = { [1] = "text" },
  INVITE_CONFIRMATION_QUEUE_WARNING = { [1] = "text" },
  INVITE_CONFIRMATION_REQUEST = { [1] = "text" },
  INVITE_CONFIRMATION_REQUEST_COMMUNITY = { [1] = "text", [2] = "text" },
  INVITE_CONFIRMATION_REQUEST_COMMUNITY_QUICKJOIN = { [1] = "text", [2] = "text" },
  INVITE_CONFIRMATION_REQUEST_FRIEND = { [1] = "text", [2] = "text" },
  INVITE_CONFIRMATION_REQUEST_FRIEND_QUICKJOIN = { [1] = "text", [2] = "text" },
  INVITE_CONFIRMATION_REQUEST_FROM_COMMUNITY = { [1] = "text", [2] = "text" },
  INVITE_CONFIRMATION_REQUEST_FROM_COMMUNITY_QUICKJOIN = { [1] = "text", [2] = "text" },
  INVITE_CONFIRMATION_REQUEST_GUILD = { [1] = "text", [2] = "text" },
  INVITE_CONFIRMATION_REQUEST_GUILD_QUICKJOIN = { [1] = "text", [2] = "text" },
  INVITE_CONFIRMATION_REQUEST_QUICKJOIN = { [1] = "text" },
  INVITE_CONFIRMATION_SUGGEST = { [1] = "text", [2] = "text" },
  LOOT_NO_DROP_DISENCHANT = { [1] = "name" },
  NPEV2_CHAT_NEWCOMER_GRADUATION = { [1] = "text" },
  NPEV2_CHAT_NEWCOMER_GRADUATION_REMINDER = { [1] = "text" },
  PAGED_LIST_PAGING_FORMAT = { [1] = "text", [2] = "text" },
  PARAGON_REPUTATION_TOOLTIP_TEXT = { [1] = "name" },
  PARTY_PLAYER_CHROMIE_TIME_OTHER_LOCATION = { [1] = "name" },
  PARTY_PLAYER_CHROMIE_TIME_SELF_LOCATION = { [1] = "name" },
  PLAYER_IS_PVP_AFK = { [1] = "text" },
  PVP_LINK_LEVEL_CLASS_FORMAT_STRING = { [2] = "creatureType" },
  PVP_RATING_LINK_FORMAT_STRING = { [1] = "text" },
  QUEST_CLASSIFICATION_QUESTLINE_WITH_NAME = { [1] = "name" },
  QUEST_CLASSIFICATION_RECURRING_WITH_TIME = { [1] = "text" },
  RECOVER_CORPSE_TIMER = { [2] = "text" },
  REMOVE_GUILDMEMBER_LABEL = { [1] = "text" },
  -- a renown reward's "Mount: %s": the label in Japanese, and the reward's own name in its Japanese while names
  -- are Japanese
  RENOWN_REWARD_FOLLOWER_NAME_FORMAT = { [1] = "name" },
  RENOWN_REWARD_ILLUSION_NAME_FORMAT = { [1] = "name" },
  RENOWN_REWARD_MOUNT_NAME_FORMAT = { [1] = "name" },
  RENOWN_REWARD_TITLE_NAME_FORMAT = { [1] = "name" },
  RESURRECT_REQUEST_NO_SICKNESS_TIMER = { [1] = "text", [3] = "text" },
  RESURRECT_REQUEST_TIMER = { [1] = "text", [3] = "text" },
  SHARD_TRANSFER_COUNTDOWN_MESSAGE = { [1] = "text", [2] = "entry" }, -- [2] SECONDS / MINUTES (socialtoast.lua:78-86)
  SHARD_TRANSFER_COUNTDOWN_STATIC_POPUP_MESSAGE = { [1] = "text", [2] = "text" },
  SHARD_TRANSFER_REFRESH_MESSAGE = { [1] = "text", [2] = "entry" },
  SLASH_CAA_CONFIRMATION = { [1] = "text", [2] = "text" },
  SLASH_CAA_CONFIRMATION_DISABLED = { [1] = "text" },
  SLASH_CAA_CONFIRMATION_ENABLED = { [1] = "text" },
  SLASH_CAA_CONFIRMATION_ENABLED_WITH_HELP = { [1] = "text" },
  SLASH_CAA_HELP_SAY_PARTY_HEALTH_FREQUENCY = { [1] = "text" },
  SLASH_CAA_HELP_SOUND = { [1] = "text" },
  SLASH_CAA_HELP_SPEED = { [1] = "text" },
  SLASH_CAA_SAY_PARTY_HEALTH_VOICE_CHANGED_CONFIRMATION = { [1] = "text" },
  SLASH_CAA_SAY_RESOURCE_1_VOICE_CHANGED_CONFIRMATION = { [1] = "text" },
  SLASH_CAA_SAY_RESOURCE_2_VOICE_CHANGED_CONFIRMATION = { [1] = "text" },
  SLASH_CAA_SAY_TARGET_CASTS_VOICE_CHANGED_CONFIRMATION = { [1] = "text" },
  SLASH_CAA_SAY_TARGET_HEALTH_VOICE_CHANGED_CONFIRMATION = { [1] = "text" },
  SLASH_CAA_SAY_YOUR_CASTS_VOICE_CHANGED_CONFIRMATION = { [1] = "text" },
  SLASH_CAA_SAY_YOUR_DEBUFFS_VOICE_CHANGED_CONFIRMATION = { [1] = "text" },
  SLASH_CAA_SAY_YOUR_HEALTH_VOICE_CHANGED_CONFIRMATION = { [1] = "text" },
  SLASH_CAA_VOICE_CHANGED_CONFIRMATION = { [1] = "text" },
  SLASH_TEXTTOSPEECH_ALTVOICE_CHANGED_CONFIRMATION = { [1] = "text" },
  SLASH_TEXTTOSPEECH_CONFIRMATION_DISABLED = { [1] = "text" },
  SLASH_TEXTTOSPEECH_CONFIRMATION_ENABLED = { [1] = "text" },
  SLASH_TEXTTOSPEECH_VOICE_CHANGED_CONFIRMATION = { [1] = "text" },
  TALENT_BUTTON_TOOLTIP_COST_FORMAT = { [1] = "text" },
  TRANSMOG_APPEARANCE_USABLE_HOLIDAY = { [1] = "text" },
  WARDROBE_TOOLTIP_BOSS_DROP_FORMAT = { [1] = "text" },
  WARDROBE_TOOLTIP_BOSS_DROP_FORMAT_WITH_DIFFICULTIES = { [1] = "text", [2] = "text" },
  WARDROBE_TOOLTIP_DUNGEONS = { [1] = "text" },
  WARDROBE_TOOLTIP_ENCOUNTER_SOURCE = { [1] = "text", [2] = "text" },
  WARDROBE_TOOLTIP_RAIDS = { [1] = "text" },
}

-- The UI errors frame's keys (ADR-035). An ERR_* / SPELL_FAILED_* key with no ARGS entry takes every `%s` as
-- `text` (a name, an item, a zone: shown as the client wrote it), and every error template is matched only by key:
-- the errors surface asks for the line's own key (UI/Errors.lua); no other surface's unrestricted match sees "%s
-- slain: %d/%d". Declaring kinds does not change that; only the keys below, whose English another
-- surface's template shares or which a window matches unrestricted, keep their unrestricted matching.
UIStrings.ERROR_UNRESTRICTED = { ERR_CLUB_FINDER_ERROR_TYPE_FLAGGED_RENAME = true, ERR_USE_LOCKED_WITH_ITEM_S = true,
  ERR_USE_LOCKED_WITH_SPELL_S = true, SPELL_FAILED_REQUIRES_SPELL_FOCUS = true, SPELL_FAILED_TOTEMS = true,
  SPELL_FAILED_TOTEM_CATEGORY = true, ERR_RAID_LEADER_READY_CHECK_START_S = true }

-- System chat: the lines the game sends as SYSTEM / LOOT / MONEY / COMBAT_* / SKILL … chat, named by GlobalStrings
-- family (no Lua names them; pipeline/wfj/dev/ui_inventory.py DYNAMIC["chatsystem"] lists the same families, and a
-- Python test fails when a listed chat template with `%s` is in neither this list nor ONLY). Like an error key: a
-- `%s` is shown as written unless declared, and the template is asked for by key (UI/ChatSystem), never matched
-- unrestricted.
UIStrings.CHAT_FAMILIES = { "^LOOT_ITEM$", "^LOOT_ITEM_", "^LOOT_ROLL_", "^CREATED_ITEM$", "^CREATED_ITEM_MULTIPLE$",
  "^LOOT_MONEY", "^YOU_LOOT_MONEY", "^LOOT_CURRENCY_REFUND$", "^CURRENCY_GAINED", "^COMBATLOG_XPGAIN_",
  "^COMBATLOG_HONOR", "^COMBATLOG_DISHONOR", "^COMBATLOG_ARENAPOINTS", "^FACTION_STANDING_INCREASED",
  "^FACTION_STANDING_DECREASED", "^SKILL_RANK_UP$", "^TRADESKILL_LOG_", "^OPEN_LOCK_", "^MARKED_AFK", "^MARKED_DND",
  "^CLEARED_AFK", "^CLEARED_DND", "^LEVEL_UP_NO_LINK$", "^LEVEL_UP_HEALTH", "^LEVEL_UP_STAT$",
  "^LEVEL_UP_SKILL_POINTS$", "^DURABILITYDAMAGE_DEATH$", "^INSTANCE_RESET_", "^RANDOM_ROLL_RESULT$",
  "^ACHIEVEMENT_BROADCAST", "^DRUNK_MESSAGE_", "^DUEL_WINNER_",
  -- lines the C client writes itself that players' English Collectors found in chat
  "^FEEDPET_LOG_", "^SPELLDISMISSPETOTHER$", "^SPELLDISMISSPETSELF$",
  "^GUILD_NEWS_FORMAT2$", "^FACTION_STANDING_CHANGED$",
  "^FACTION_STANDING_CHANGED_GUILDNAME$", "^WHO_LIST_FORMAT$", "^WHO_LIST_GUILD_FORMAT$", "^WHO_NUM_RESULTS$",
  "^BATTLE_PET_NEW_PET$", "^DUEL_COUNTDOWN$", "^GAMEPAD_CONNECTED$", "^GAMEPAD_DISCONNECTED$", "^TARGET_ICON_SET$",
  -- the lines Blizzard's Lua prints into chat (ui_inventory chat_call_keys), each by name
  "^EVENT_SCHEDULER_CHAT_REMINDER_", "^GENERIC_MONEY_GAINED_RECEIPT$", "^QUEST_SESSION_REPLAY_QUEST_REMOVED$",
  "^ROLE_CHANGED_INFORM", "^ROLE_REMOVED_INFORM", "^SLASH_COMMENTATOR", "^BN_UNABLE_TO_RESOLVE_NAME$",
  "^CALENDAR_EVENT_ALARM_MESSAGE$", "^CHAT_LEAVE_CHANNEL_PREVENTED$",
  "^COOLDOWN_VIEWER_SETTINGS_COPY_TO_CLIPBOARD_NOTICE$", "^HUD_EDIT_MODE_COPY_TO_CLIPBOARD_NOTICE$",
  "^HUD_EDIT_MODE_LAYOUT_APPLIED$", "^VOICE_CHAT_CHANNEL_ANNOUNCE_MEMBER_",
  "^VOICE_CHAT_CHANNEL_MANAGEMENT_TIP$", -- printed into chat (channelframe.lua)
  -- the level-up lines, the [Level N] link and the talent point line, printed on PLAYER_LEVEL_UP
  -- (blizzard_chatframebase/camelot/chatframeutiloverrides.lua:1–44, called from camelot/chatframeoverrides.lua:5;
  -- LEVEL_UP_CHAR_POINTS through GetText at :18), the countdown timer's lines (timer.lua:165–167),
  -- the newcomer chat's welcome (channelframe.lua:1021–1027), the censored-message prompts (chatframeutil.lua:884;
  -- itemrefhandlersshared.lua:204) and the trial restriction notices (chatframeoverrides.lua:447, 491)
  "^LEVEL_UP$", "^LEVEL_UP_CHAR_POINTS$", "^COUNTDOWN_SET$", "^COUNTDOWN_CLEAR$", "^NPEV2_CHAT_WELCOME_TO_CHANNEL_",
  "^CENSORED_MESSAGE_", "^CHAT_RESTRICTED_TRIAL$", "^CHAT_TRIAL_RESTRICTED_NOTICE_TRIAL$" }

-- The duration templates a `time` argument may be: which of them the C client prints inside a cooldown line
-- is not in the UI source, so every candidate is listed.
UIStrings.DURATIONS = { "INT_SPELL_DURATION_DAYS", "INT_SPELL_DURATION_HOURS", "INT_SPELL_DURATION_MIN",
  "INT_SPELL_DURATION_SEC", "SPELL_DURATION_DAYS", "SPELL_DURATION_HOURS", "SPELL_DURATION_MIN", "SPELL_DURATION_SEC",
  "DAYS_ABBR", "HOURS_ABBR", "MINUTES_ABBR", "SECONDS_ABBR", "SECONDS_FLOAT_ABBR",
  -- the friends list's "last online %s ago" (BNET_LAST_ONLINE_TIME, FriendsFrame.lua:1510)
  "LASTONLINE_MINUTES", "LASTONLINE_HOURS", "LASTONLINE_DAYS", "LASTONLINE_MONTHS", "LASTONLINE_YEARS",
  -- the PvP rank season countdown's unabbreviated units (Forever timeutil.lua:84–87)
  "D_DAYS", "D_HOURS", "D_MINUTES", "D_SECONDS",
  -- the queue's "< 1 minute" (queuestatusframe.lua:1083–1086) and a log line's "< an hour"
  -- (TimeUtil.GetRecentTimeDate, timeutil.lua:24–44, in GUILD_BANK_LOG_TIME): the `time` capture admits a leading "<"
  "LESS_THAN_ONE_MINUTE", "LASTONLINE_MINS" }

-- The ones a spell's `$d` renders through: what `$D<k>` copies. The friends-list forms are left out on
-- purpose: "lasts for 30 minutes" in a tooltip is text the English wrote, not a duration the client chose, and
-- counting it would shift every `$D` after it (Deadly Poison would show 30分 where the poison lasts 12秒).
-- `core/align.DURATION_UNITS` is these strings' unit words; `test_align` holds the two together.
UIStrings.SPELL_DURATIONS = { "INT_SPELL_DURATION_DAYS", "INT_SPELL_DURATION_HOURS", "INT_SPELL_DURATION_MIN",
  "INT_SPELL_DURATION_SEC", "SPELL_DURATION_DAYS", "SPELL_DURATION_HOURS", "SPELL_DURATION_MIN", "SPELL_DURATION_SEC",
  "DAYS_ABBR", "HOURS_ABBR", "MINUTES_ABBR", "SECONDS_ABBR", "SECONDS_FLOAT_ABBR" }

-- What a spell's `$d` prints when the client has no number for it: a spell the character does not know reads
-- "Lasts until canceled." A phrase with no number, so it is not one of SPELL_DURATIONS (`Index:duration` reads a
-- number and its unit); `$D<k>` takes its Japanese where the slot can hold words (Core/Align `wordedSlots`).
UIStrings.SPELL_DURATION_WORDS = { "SPELL_DURATION_UNTIL_CANCELLED" }

-- Templates with almost no literal text of their own ("%2$s %1$s", "%s at %s") would take any
-- line that starts with a dictionary word ("Return to Verner", "Frost Resistance increased by 30"). They are matched
-- only where a widget asks for them by key (matchOnly), never by an unrestricted match.
-- The colour-wrapped templates the compiled client prints without their codes (a tooltip data line carries its
-- colour as the line's, not in the text): only these get a bare form, so a player's own text in the shape of
-- another coloured template ("Raid night (Inactive)") is never matched.
UIStrings.BARE = { ITEM_CREATED_BY = true, ITEM_WRAPPED_BY = true }

UIStrings.ONLY = { COOLDOWN_VIEWER_SETTINGS_ACTION_ADD_ALERT = true,
  -- "%s Reputation" and "%s Unbound" would take any line ending in that word: the quest reward row and the click
  -- binding window ask for them by key
  QUEST_REPUTATION_REWARD_TITLE = true, CLICK_BINDING_UNBOUND_OUTPUT = true,
  -- "%s Player" would take any line ending in "Player": the communities roster tooltip asks for it by key
  COMMUNITIES_CROSS_FACTION_BUTTON_TOOLTIP_TITLE = true,
  -- a free text and a word or two after it ("%s missing", "%s (5 min)", "%s (3 charges)") would take any line of that
  -- shape ("Talent points missing", a talent's "Rank 3 (5 min)"): the item tooltip's pass asks for them by key, and
  -- the calendar for its locked title
  ITEM_MISSING = true, ITEM_ENCHANT_TIME_LEFT_DAYS = true, ITEM_ENCHANT_TIME_LEFT_HOURS = true,
  ITEM_ENCHANT_TIME_LEFT_MIN = true, ITEM_ENCHANT_TIME_LEFT_SEC = true, REAGENT_COST_CONSUME_CHARGES = true,
  REAGENT_COST_CONSUME_SINGLE_CHARGE = true, CALENDAR_VIEW_EVENTTITLE_LOCKED = true,
  -- a set bonus line is translated only with its spell's Japanese (UI/Tooltip setBonuses), never around the English
  ITEM_SET_BONUS_GRAY = true,
  -- "%s in %s" and "%s by %s": two free-text halves around one short word would split any sentence without a
  -- period at that word and show the halves in the Japanese order ("Cannot change equip status while in combat"
  -- in an item tooltip became "combatのCannot change equip status while"); the death recap asks for its own by key
  WARDROBE_TOOLTIP_ENCOUNTER_SOURCE = true, DEATH_RECAP_CAST_BY_TT = true,
  -- a renown reward's "Mount: %s" / "Illusion: %s": the name of an item or spell, so only where the renown window asks
  RENOWN_REWARD_FOLLOWER_NAME_FORMAT = true, RENOWN_REWARD_ILLUSION_NAME_FORMAT = true,
  RENOWN_REWARD_MOUNT_NAME_FORMAT = true, RENOWN_REWARD_TITLE_NAME_FORMAT = true,
  QUEST_MONSTERS_KILLED = true, QUEST_PLAYERS_KILLED = true, QUEST_PLAYERS_KILLED_NOPROGRESS = true,
  QUEST_FACTION_NEEDED = true, QUEST_FACTION_NEEDED_NOPROGRESS = true, COMMUNITIES_CALENDAR_EVENT_FORMAT = true,
  -- a count and a name, no words: they would take any "3/10 …" or "2 x …" line, so only an objective line asks
  QUEST_ITEMS_NEEDED = true, QUEST_OBJECTS_FOUND = true, QUEST_ITEMS_NEEDED_NOPROGRESS = true,
  QUEST_OBJECTS_FOUND_NOPROGRESS = true, QUEST_MONSTERS_KILLED_NOPROGRESS = true,
  -- "%s (%s)" and "Level %s" take almost any line: only where a widget asks for them
  KEY_BINDING_NAME_AND_KEY = true, SETTINGS_SUBCATEGORY_FMT = true, TOOLTIP_UNIT_LEVEL = true,
  TOOLTIP_UNIT_LEVEL_TYPE = true, TOOLTIP_UNIT_LEVEL_RACE = true, TOOLTIP_UNIT_LEVEL_RACE_TYPE = true,
  CORPSE_TOOLTIP = true, GOSSIP_OPTION_PREPEND = true,
  -- "%d: %s" and "Source: %s" would take "3: Kill Hogger…" or "Source: Dropped by …" anywhere;
  -- only the barber shop's tooltip asks for them (UI/BarberShop)
  CHARACTER_CUSTOMIZATION_CHOICE_TOOLTIP = true, BARBERSHOP_CUSTOMIZATION_SOURCE_FORMAT = true,
  -- system chat lines outside the chat families, asked for by UI/ChatSystem only
  GUILD_MOTD_TEMPLATE = true, TIME_PLAYED_TOTAL = true, TIME_PLAYED_LEVEL = true,
  CHAT_SAY_GET = true, CHAT_YELL_GET = true, CHAT_WHISPER_GET = true, CHAT_WHISPER_INFORM_GET = true,
  CHAT_BN_WHISPER_GET = true, CHAT_BN_WHISPER_INFORM_GET = true, CHAT_AFK_GET = true, CHAT_DND_GET = true,
  CHAT_CHANNEL_JOIN_GET = true, CHAT_CHANNEL_LEAVE_GET = true, CHAT_RAID_WARNING_GET = true,
  CHAT_MONSTER_SAY_GET = true, CHAT_MONSTER_YELL_GET = true, CHAT_MONSTER_WHISPER_GET = true,
  COMMUNITIES_CHANNEL_ADDED_TO_CHAT_WINDOW = true, COMMUNITIES_CHANNEL_REMOVED_FROM_CHAT_WINDOW = true,
  -- templates with little literal text, a `verbatim` / `entryOrText` argument, or a writer that asks by key
  -- (a log line, a menu entry, a composite a surface splits itself). "%s is already your friend." shares its English
  -- with ERR_FRIEND_ALREADY_S, which sorts after it: listing it here keeps the group key-only (UI/Errors asks by key)
  ALREADY_FRIEND_FMT = true, BLIZZARD_COMBAT_LOG_MENU_SPELL_LINK = true, LEAVE_ZONE = true,
  COOLDOWN_VIEWER_SETTINGS_ERROR_CANNOT_SWITCH_TO_LAYOUT_TOOLTIP_LINE = true,
  COOLDOWN_VIEWER_SETTINGS_ASSIGN_TO_CATEGORY = true,
  GX_ADAPTER_EXTERNAL = true, GX_ADAPTER_LOW_POWER = true, LOOT_HISTORY_CURRENT_WINNER = true,
  TRADESKILL_RECIPE_LEVEL_RECIPE_FORMAT = true, TUTORIAL_TOKEN_GAME_TIME_STEP_2_BALANCE = true,
  OPTIONAL_QUEST_OBJECTIVE_DESCRIPTION = true, CALENDAR_HOLIDAYFRAME_BEGINSENDS = true, CALENDAR_VIEW_EVENTTYPE = true,
  CURRENCY_TRANSFER_DESTINATION = true, DEATH_RECAP_DAMAGE_TT = true,
  TEXT_MODE_A_STRING_VALUE_SCHOOL = true, DISCORD_GUILD_LINKED_CHANNEL = true, DISCORD_GUILD_LINKED_SERVER = true,
  ENCOUNTER_JOURNAL_SEARCH_RESULTS = true, GUILDBANK_BUYTAB_MONEY_FORMAT = true, GUILDBANK_DEPOSIT_FORMAT = true,
  GUILDBANK_DEPOSIT_MONEY_FORMAT = true, GUILDBANK_WITHDRAW_FORMAT = true, GUILDBANK_WITHDRAW_MONEY_FORMAT = true,
  GUILDBANK_GUILD_RENAME_PURCHASE = true, GUILDBANK_GUILD_RENAME_REFUND = true, GUILDBANK_REPAIR_MONEY_FORMAT = true,
  GUILDBANK_WITHDRAWFORTAB_MONEY_FORMAT = true, GUILDBANK_MOVE_FORMAT = true,
  GUILDBANK_AWARD_MONEY_SUMMARY_FORMAT = true,
  GUILDBANK_UNLOCKTAB_FORMAT = true, GUILDBANK_INFO_TITLE_FORMAT = true, GUILDBANK_LOG_TITLE_FORMAT = true,
  GUILD_TRADE_SKILL_TITLE = true, QUICK_JOIN_TOAST_LFGLIST_MESSAGE = true, QUICK_JOIN_TOAST_MESSAGE = true,
  VOICE_CHAT_CHANNEL_ANNOUNCE = true, VOICE_CHAT_SERVICE_SWITCHING = true,
  GUILDEVENT_TYPE_DEMOTE = true, GUILDEVENT_TYPE_INVITE = true,
  GUILDEVENT_TYPE_JOIN = true, GUILDEVENT_TYPE_PROMOTE = true, GUILDEVENT_TYPE_QUIT = true,
  GUILDEVENT_TYPE_REMOVE = true,
  GUILD_EVENT_FORMAT = true, COMMUNITIES_MESSAGE_OF_THE_DAY_FORMAT = true, RESTRICT_CHAT_TOOLTIP_FORMAT = true,
  COMMUNITIES_CREATE_DIALOG_NAME_ERROR = true, COMMUNITIES_CREATE_DIALOG_SHORT_NAME_ERROR = true,
  COMMUNITIES_CREATE_DIALOG_NAME_AND_SHORT_NAME_ERROR = true,
  -- templates whose argument holds text (a name, a tab, a recipe, a currency, an event title) are asked for by key
  -- on their surface only (each surface's `only` lists them); matched unrestricted, "%s Recipe" / "%s Begins" /
  -- "Illusion: %s" would take item, quest and spell names (a Lua spec runs every name through the unrestricted match)
  ACHIEVEMENTS_COMPLETED_CATEGORY = true, ACHIEVEMENT_META_COMPLETED_DATE = true, AUCTION_HOUSE_BUYER_FORMAT = true,
  AUCTION_HOUSE_HIGH_BIDDER_FORMAT = true, AUCTION_HOUSE_TIME_LEFT_FORMAT_ACTIVE = true,
  AUCTION_HOUSE_TOOLTIP_DURATION_FORMAT = true, AUCTION_HOUSE_TOOLTIP_MULTIPLE_SELLERS_FORMAT = true,
  AUCTION_HOUSE_TOOLTIP_OVERFLOW_SELLERS_FORMAT = true, AUCTION_HOUSE_TOOLTIP_SELLER_FORMAT = true, AURA_END = true,
  BAG_FILTER_ASSIGNED_TO = true, BANK_TAB_DEPOSIT_ASSIGNMENTS = true, BANK_TAB_EXPANSION_ASSIGNMENT = true,
  BLIZZARD_COMBAT_LOG_MENU_BOTH = true, BLIZZARD_COMBAT_LOG_MENU_INCOMING = true,
  BLIZZARD_COMBAT_LOG_MENU_OUTGOING = true, BLIZZARD_COMBAT_LOG_MENU_OUTGOING_ME = true,
  CALENDAR_ANNOUNCEMENT_CREATEDBY_PLAYER = true, CALENDAR_EVENTNAME_FORMAT_END = true,
  CALENDAR_EVENTNAME_FORMAT_RAID_LOCKOUT = true, CALENDAR_EVENTNAME_FORMAT_RAID_RESET = true,
  CALENDAR_EVENTNAME_FORMAT_START = true, CALENDAR_EVENT_CREATORNAME = true, CALENDAR_EVENT_INVITEDBY_PLAYER = true,
  CALENDAR_RAID_LOCKOUT_DESCRIPTION = true, CALENDAR_RAID_RESET_DESCRIPTION = true,
  CALENDAR_SIGNEDUP_FOR_GUILDEVENT_WITH_STATUS = true, CLICK_BINDING_MACRO_TITLE = true,
  COOLDOWN_VIEWER_SETTINGS_CHARACTER_LAYOUTS_HEADER = true, CRAFTING_ORDER_RECIPE_PROFESSION_FMT = true,
  DISCORD_VALID_SERVER_CHANNEL_LIST = true, DUNGEON_DIFFICULTY_BANNER_TOOLTIP = true, ENCHANTED_TOOLTIP_LINE = true,
  GUILDBANK_REMAINING_MONEY = true, GUILDCONTROL_DISCORD_SETTINGS = true,
  HUD_EDIT_MODE_CHARACTER_LAYOUTS_HEADER = true, ITEM_COMPARISON_SWAP_ITEM_MAINHAND_DESCRIPTION = true,
  ITEM_COMPARISON_SWAP_ITEM_OFFHAND_DESCRIPTION = true, NOT_ENOUGH_CURRENCY = true,
  PROFESSIONS_REQUIRED_TOOLS = true, RAF_RECRUIT_ACTIVITY_DESCRIPTION = true,
  RECENT_ALLY_TOOLTIP_LEVEL_RACE_FORMAT = true, SOCIAL_ENABLE_DISCORD_FUNCTIONALITY = true,
  SOCIAL_QUEUE_FORMAT_BATTLEGROUND = true, TALENTS_LINK_FORMAT = true, TEXT_MODE_A_STRING_RESULT_ABSORB = true,
  TEXT_MODE_A_STRING_RESULT_BLOCK = true, TEXT_MODE_A_STRING_RESULT_OVERKILLING = true,
  TEXT_MODE_A_STRING_RESULT_RESIST = true, TOOLTIP_VIGNETTE_OBJECTIVE_DEFEAT = true,
  TOOLTIP_VIGNETTE_OBJECTIVE_DEFEAT_SHOW_HEALTH = true, TRADESKILL_RECIPE_LEVEL_DROPDOWN_OPTION_FORMAT = true,
  TRANSMOGRIFIED_ENCHANT = true, TRANSMOG_SETS_FAVORITE_WITH_DESCRIPTION = true,
  TRANSMOG_SETS_UNFAVORITE_WITH_DESCRIPTION = true,
  -- combat text trailers (a fragment after a number, asked for by UI/CombatText) are in the list below
  -- the dialogs and the other windows' templates: each surface asks for its own
  -- keys (UI/Popups formats them from the dialog's arguments), so none takes a line by an unrestricted match
  ABANDON_QUEST_CONFIRM = true, ABANDON_QUEST_CONFIRM_WITH_ITEMS = true, ABSORB_TRAILER = true,
  ADDON_ACTION_FORBIDDEN = true, ADDON_PERFORMANCE_SPECIFIC_ERROR_TEXT = true, ANIMA_DIVERSION_CONFIRM_CHANNEL = true,
  ANIMA_DIVERSION_CONFIRM_REINFORCE = true, AREA_SPIRIT_HEAL = true, ARENA_COMPLETE_MESSAGE = true,
  ARTIFACT_RESPEC = true, ARTIFACT_RESPEC_NOT_ENOUGH_POWER = true, BATTLEGROUND_COMPLETE_MESSAGE = true,
  BILLING_NAG_DIALOG = true, BLACK_MARKET_AUCTION_CONFIRMATION = true, BLOCK_INVITES_CONFIRMATION = true,
  BLOCK_TRAILER = true, BROWSER_EXTERNAL_LINK_DIALOG = true, CAA_SAY_PLAYER_RESOURCE_FORMAT_TOOLTIP = true,
  CAA_SAY_PLAYER_RESOURCE_LABEL = true, CAA_SAY_PLAYER_RESOURCE_THROTTLE_TOOLTIP = true,
  CAA_SAY_PLAYER_RESOURCE_TOOLTIP = true, CAA_SAY_PLAYER_RESOURCE_VOICE_TOOLTIP = true,
  CAA_SAY_PLAYER_RESOURCE_VOLUME_TOOLTIP = true, CALENDAR_ERROR_CREATEDATE_AFTER_MAX = true, CAMP_TIMER = true,
  CHANNEL_INVITE = true, CHANNEL_PASSWORD = true, CHAT_INVITE_NOTICE_POPUP = true, CHAT_PASSWORD_NOTICE_POPUP = true,
  CLICK_BINDINGS_BINDING_TEXT_FORMAT = true, CONFIRM_AZERITE_EMPOWERED_ITEM_RESPEC = true,
  CONFIRM_AZERITE_EMPOWERED_ITEM_RESPEC_EXPENSIVE = true, CONFIRM_BATTLEFIELD_ENTRY = true, CONFIRM_BINDER = true,
  CONFIRM_DELETE_EQUIPMENT_SET = true, CONFIRM_DESTROY_COMMUNITY_STREAM_LABEL = true,
  CONFIRM_GARRISON_FOLLOWER_TEMPORARY_ABILITY = true, CONFIRM_GUILD_LEAVE = true, CONFIRM_GUILD_PROMOTE = true,
  CONFIRM_HIGH_COST_ITEM = true, CONFIRM_LEAVE_COMMUNITY_SUBTEXT = true, CONFIRM_LOOT_DISTRIBUTION = true,
  CONFIRM_MERCHANT_TRADE_TIMER_REMOVAL = true, CONFIRM_OVERWRITE_EQUIPMENT_SET = true,
  CONFIRM_PURCHASE_NONREFUNDABLE_ITEM = true, CONFIRM_PURCHASE_TOKEN_ITEM = true,
  CONFIRM_REFUND_MAX_ARENA_POINTS = true, CONFIRM_REFUND_MAX_HONOR = true, CONFIRM_REFUND_MAX_HONOR_AND_ARENA = true,
  CONFIRM_REFUND_TOKEN_ITEM = true, CONFIRM_REMOVE_COMMUNITY_MEMBER_LABEL = true, CONFIRM_SAVE_EQUIPMENT_SET = true,
  CONFIRM_SUMMON = true, CONFIRM_SUMMON_SCENARIO = true, CONFIRM_SUMMON_STARTING_AREA = true,
  COOLDOWN_VIEWER_SETTINGS_DELETE_LAYOUT_DIALOG_TITLE = true,
  COOLDOWN_VIEWER_SETTINGS_ERROR_MAX_ACCOUNT_LAYOUTS = true, COOLDOWN_VIEWER_SETTINGS_ERROR_MAX_CHAR_LAYOUTS = true,
  COOLDOWN_VIEWER_SETTINGS_ERROR_MAX_LAYOUTS = true, COOLDOWN_VIEWER_SETTINGS_RENAME_LAYOUT_DIALOG_TITLE = true,
  CRAFTING_ORDERS_IGNORE_CONFIRMATION = true, DEATH_RELEASE_TIMER = true, DELETE_GOOD_ITEM = true,
  DELETE_GOOD_ITEM_GAMEPAD = true, DELETE_GOOD_QUEST_ITEM = true, DELETE_GOOD_QUEST_ITEM_GAMEPAD = true,
  DELETE_ITEM = true, DELETE_MAIL_CONFIRMATION = true, DELETE_QUEST_ITEM = true, DUEL_OUTOFBOUNDS_TIMER = true,
  DUEL_REQUESTED = true, DUEL_TO_THE_DEATH_CHALLENGE_CONFIRM = true,
  EVENTTRACE_ARG_FMT = true, FPS_COUNTER_CPU_BOUND = true, FPS_COUNTER_GPU_BOUND = true, GARRISON_BOOT_TIMER = true,
  GROUP_FINDER_DELIST_WARNING_SUBTEXT = true, GROUP_FINDER_DELIST_WARNING_TITLE = true,
  GUILD_RENAME_DIALOG_TEXT = true, GUILD_RENAME_REFUND_DIALOG_SUBTEXT = true, GUILD_RENAME_REFUND_DIALOG_TEXT = true,
  HARDCORE_GUILDLEADER_DEATH = true, INSTANCE_BOOT_TIMER = true, INSTANCE_LOCK_TIMER = true,
  INSTANCE_SHUTDOWN_MESSAGE = true, INVITATION = true, INVITATION_XREALM = true, INVITATION_XSHARD = true,
  LFG_OFFER_CONTINUE = true,
  LIMITED_CURRENCY_PURCHASE = true,
  LIMITED_CURRENCY_PURCHASE_FINAL = true, LOOT_NO_DROP = true, MAC_INPUT_MONITORING1014 = true,
  MAC_INPUT_MONITORING1015 = true, MAC_OPEN_UNIVERSAL_ACCESS1090 = true, PET_BATTLE_FORFEIT_CONFIRMATION = true,
  PET_BATTLE_PVP_DUEL_REQUESTED = true, PET_RENAME_CONFIRMATION = true, PLUNDERSTORM_LOGOUT_TEXT = true,
  PREMADE_GROUP_INSECURE_SEARCH = true, PROFESSIONS_RECRAFTING_REPLACE_OPTIONAL = true,
  PROFESSION_CONFIRMATION1 = true, PROFESSION_CONFIRMATION2 = true, PROFESSION_RESPEC_CONFIRMATION = true,
  PURCHASE_UNIQUE_AUCTION_CONFIRMATION = true, QUEST_ACCEPT = true, QUEST_ACCEPT_LOG_FULL = true, QUEUED_FOR = true,
  QUIT_TIMER = true, RAF_ACTIVE_LINK_EXPIRE_DATE = true, RAF_EXPENDED_LINK_EXPIRE_DATE = true,
  RAF_FULL_RECRUITS = true, RAF_LINK_REMAINING_USES = true, RAF_NO_ACTIVE_LINK = true, RAF_RECRUITMENT_DESC = true,
  RAF_RECRUITS_FACTION_AND_REALM = true, RAF_REMOVE_RECRUIT_CONFIRM = true, REMOVE_AUTHENTICATOR_FROM_RANK = true,
  REPLACE_ENCHANT = true, REPORT_BATTLEPET_NAME_CONFIRMATION = true, REPORT_PET_NAME_CONFIRMATION = true,
  REPORT_SPAM_CONFIRMATION = true, RESIST_TRAILER = true, RESURRECT_REQUEST = true,
  RESURRECT_REQUEST_NO_SICKNESS = true, SAVED_VARIABLES_TOO_LARGE = true, SETTINGS_TIMED_CONFIRMATION = true,
  SET_FRIENDNOTE_LABEL = true, SL_SET_CONVERSION_MULTIPLE_CHARGES_REMAINING = true,
  SL_SET_CONVERSION_ONE_CHARGE_REMAINING = true, TRADE_POTENTIAL_REMOVE_TRANSMOG = true, TRADE_WITH_QUESTION = true,
  TRANSMOG_CUSTOM_SET_CONFIRM_DELETE = true, TRANSMOG_CUSTOM_SET_CONFIRM_OVERWRITE = true, UNLEARN_SKILL = true,
  UNLEARN_SKILL_GAMEPAD = true, VOTE_BOOT_PLAYER = true, VOTE_BOOT_REASON_REQUIRED = true, WARGAME_CHALLENGED = true,
  WARN_LEAVE_RESTRICTED_CHALLENGE_MODE = true, WEB_ERROR = true, WORLD_PVP_DESERTER = true, WORLD_PVP_ENTER = true,
  WORLD_PVP_EXITED_BATTLE = true, WORLD_PVP_FAIL = true, WORLD_PVP_INVITED = true, WORLD_PVP_INVITED_WARMUP = true,
  WORLD_PVP_LOW_LEVEL = true, WORLD_PVP_NOT_WHILE_IN_RAID = true, WORLD_PVP_PENDING = true,
  WORLD_PVP_PENDING_REMOTE = true, WORLD_PVP_QUEUED = true, WORLD_PVP_QUEUED_WARMUP = true,
}

-- keys whose Japanese belongs to the key alone: one English with its own Japanese on one screen ("Back" on
-- the auction house is 戻る while the Back slot is 背中). An owned key stays out of the by-English index, so it never
-- makes the other key ambiguous and never answers an unrestricted match; it answers matchOnly when the widget's
-- `only` set names it. Plain strings only (no template); of the forms, only `wrapped`. Validate reads this table
-- (validate.ui_own) and leaves owned keys out of its one-Japanese-per-English rule.
UIStrings.OWN = {
  -- the tutorial popup's titles whose English no other key has; "Swimming" is also a spell's name. Only the
  -- popup's title (UI/Tutorial.lua, `only` TUTORIAL_TITLE<n>) may show them, never an unrestricted match
  TUTORIAL_TITLE17 = true, TUTORIAL_TITLE18 = true, TUTORIAL_TITLE28 = true, TUTORIAL_TITLE37 = true,
  TUTORIAL_TITLE46 = true, TUTORIAL_TITLE52 = true,
  -- the PvP scoreboard's two-line column headers ("Damage\nDone"; the one-line English is the header tooltips' title)
  SCORE_DAMAGE_DONE = true, SCORE_HEALING_DONE = true, SCORE_HONORABLE_KILLS = true, SCORE_KILLING_BLOWS = true,
  SCORE_RATING_CHANGE = true,
  -- the spell book's two-line assisted combat button label ("Single-Button|nAssistant"; the one-line English is
  -- the settings category's); only UI/SpellBook.lua's `only` match shows it
  ASSISTED_COMBAT_ROTATION_SPELLBOOK_LABEL = true,
  -- "Back" (the equipment slot is 背中): the auction house, the quest map, the crafting order form
  AUCTION_HOUSE_BACK_BUTTON = true, BACK = true, PROFESSIONS_CRAFTING_FORM_BACK = true,
  -- "Available" (the friends status is 在席): the auction house column, the trainer filter, a cooldown alert event,
  -- and a boss not yet defeated in an instance lock's tooltip (UI/TooltipData.lua's `only` names it)
  AUCTION_HOUSE_BROWSE_HEADER_QUANTITY = true, AVAILABLE = true, COOLDOWN_VIEWER_SETTINGS_ALERT_WHEN_AVAILABLE = true,
  BOSS_ALIVE = true,
  -- "Deposit" (the bank button), "Disabled" (無効 is a turned-off setting), "Exit" (EXIT closes a window)
  AUCTION_HOUSE_DEPOSIT_LABEL = true, LOSS_OF_CONTROL_DISPLAY_PACIFYSILENCE = true, LEAVE_VEHICLE = true,
  -- "Slots" (the bag slot count is スロット数) on the professions filter, "Ground" (the world marker is 地面) on
  -- the mount journal filter
  TRADESKILL_FILTER_SLOTS = true, MOUNT_JOURNAL_FILTER_GROUND = true,
  -- UI/Gamepad: the gamepad footer's "Back" (戻る, not the 背中 slot), the radial's "Point" and "Train" emotes
  -- (the resample-quality option is ポイント, the trainer's button 訓練)
  FRAME_ACTION_BACK = true, RADIAL_LABEL_POINT = true, RADIAL_LABEL_TRAIN = true,
  -- UI/ChatConfig: the combat log's unit filter "Friends" is friendly units (味方), not the friends list (フレンド)
  COMBATLOG_FILTER_STRING_FRIENDLY_UNITS = true,
  -- UI/Crafting: the recipe form's "Reagents:" is crafting materials (素材); in a spell tooltip it is 触媒
  PROFESSIONS_REAGENT_CONTAINER_LABEL = true,
  -- the combat text options' menu entries: "Effects" is the effects shown on a target (効果; the volume slider is
  -- 効果音) and "Shields" is an absorb shield (シールド; the item subclass is 盾)
  SHOW_TARGET_EFFECTS = true, SHOW_COMBAT_HEALING_ABSORB_SELF = true, SHOW_COMBAT_HEALING_ABSORB_TARGET = true,
}

-- argument kind → the one fingerprint family it may be shown as
UIStrings.FAMILY_KINDS = { creatureType = "CreatureType", unitType = "CreatureType",
  holidayDescription = "HolidayDescription", customizationChoice = "CustomizationChoice",
  customizationSource = "CustomizationSource",
  restState = "RestState", itemSubClassMask = "ItemSubClassMask",
  petLoyalty = "PetLoyalty" }

-- The families a part of a `skill` value may be a word of: the weapon type a spell asks for ("Requires Ranged
-- Weapon", "Requires Two-Handed Exotics") is the client's weapon mask or weapon subclass word, a dictionary word.
-- Only the weapon class of the subclass names: the recipe subclasses are named after professions, which are names.
UIStrings.SKILL_FAMILIES = { "ItemSubClassMask", "ItemSubClassName:2" }

-- Prefix entries whose rest is a list of game names, each maybe with a count ("Reagents: |nDeathweed (5), Crystal
-- Vial", "Tools: Runed Copper Rod"): the list shows its names' Japanese while names are Japanese, and only when every
-- name of it has one; else the list stays as written after the Japanese label.
UIStrings.LIST_AFTER = { SPELL_REAGENTS = true, SPELL_TOTEMS = true }

-- argument kind → the family each piece of a comma-separated list may be shown as ("Meat, Fish, Bread"); a piece
-- that is not that family's row is kept as written, and the separators are kept
UIStrings.FAMILY_LIST_KINDS = { petFoodList = "PetFood" }

-- Label forms: only these entries take a value after them ("Sell Price: 5c", "Speed 2.60", "Rank 3"); a line such as
-- "Libram: Cleanse" (a spell name) is never read as "<Libram>: <rest>". A `"<English>: "` prefix entry (Tools: ),
-- or one that ends with the client's line break after it (Reagents: |n), is a label by construction.
-- A value is one form or a list of forms. Forms:
--   colon      "<entry>: <rest>"           number   "<entry> <number>"
--   bareColon  "<entry>:" and nothing more (the paperdoll stat labels are SPELL_STAT1_NAME .. ":")
--   wrapped    "|cAARRGGBB<entry or template>|r" (+ trailing spaces): the same colour around the Japanese
--   binding    "<entry or template> |cffffd200(<key>)|r" (MicroButtonTooltipText): the key binding kept as shown
--   equip      "<ITEM_SPELL_TRIGGER_ONEQUIP> <template>" (a description-run "Equip:" stat line; FORM_PATTERNS)
--   colonPrefix "<entry ending in ':'> <rest>" ("Item Sold: Linen Cloth", "Latency: 45ms"): the rest kept as shown
--   joined     "<template>  <template>" or "<template>  " (the who list's two-space join): both halves filled
--   paragraphs "<entry or template>\n\n<entry or template>…" (the XP bar tooltip joins its help sentence and the rest
--              state): every part must be a `paragraphs` key; any part that is not leaves the whole line English
--   list       "<entry ending in ':'> <item>, <item>…" (the trainer's requirements line): every item that is a
--              `listItem` key is shown in Japanese, every other item (an ability name) as shown
--   icon       "|T…|t <entry>" / "|A…|a <entry>" (a role radio's INLINE_TANK_ICON .. " " .. TANK, the friends
--              status radios): the icon markup kept verbatim in front of the Japanese
--   optionTip  "|cAARRGGBB<entry>|r: |cAARRGGBB<entry>|r" / "|cAARRGGBB<entry>|r:" (a Settings option's
--              "<label>: <tooltip>" line, blizzard_settings.lua:443–461): both halves in Japanese, each colour kept
-- `wrapped` also takes a `number`-form label inside the colour ("|cffffffffStrength 18|r", the paperdoll hovers), and
-- `binding` also takes the pet bar's "|cffffd200 (Ctrl-1)|r" variant with the space inside the colour.
UIStrings.LABELS = { SPEED = "number", RANK = "number",
  -- the sell price, and a stack's range: a "Sell Price:" header, then each value indented four spaces
  -- (gametooltip.lua:325–333)
  SELL_PRICE = { "colon", "bareColon" }, MINIMUM = "colon", MAXIMUM = "colon",
  -- paperdoll / pet stat labels ("Strength:")
  SPELL_STAT1_NAME = { "bareColon", "number", "wrapped" }, SPELL_STAT2_NAME = { "bareColon", "number", "wrapped" },
  SPELL_STAT3_NAME = { "bareColon", "number", "wrapped" }, SPELL_STAT4_NAME = { "bareColon", "number", "wrapped" },
  SPELL_STAT5_NAME = { "bareColon", "number", "wrapped" },
  -- inbox expiry ("|cff20ff203 Days |r")
  DAYS_ABBR = "wrapped", HOURS_ABBR = "wrapped", MINUTES_ABBR = "wrapped", SECONDS_ABBR = "wrapped",
  -- tooltip titles built by MicroButtonTooltipText ("Character Info |cffffd200(C)|r")
  CHARACTER_BUTTON = "binding", SPELLBOOK_ABILITIES_BUTTON = "binding", TALENTS = "binding",
  QUESTLOG_BUTTON = "binding", SOCIAL_BUTTON = "binding", GUILD = "binding", WORLDMAP_BUTTON = "binding",
  MAINMENU_BUTTON = "binding", HELP_BUTTON = "binding", BACKPACK_TOOLTIP = "binding", CHARACTER_INFO = "binding",
  PET = "binding", REPUTATION = "binding", SKILLS = "binding", HONOR = "binding", LOOKINGFORGUILD = "binding",
  GUILD_AND_COMMUNITIES = "binding", KEYRING = "binding", LFG_BUTTON = "binding", FRIENDS = "binding",
  WHO = "binding", RAID = "binding",
  PET_ACTION_ATTACK = "binding", PET_ACTION_FOLLOW = "binding", PET_ACTION_WAIT = "binding",
  PET_ACTION_DISMISS = "binding", PET_MODE_AGGRESSIVE = "binding", PET_MODE_DEFENSIVE = "binding",
  PET_MODE_PASSIVE = "binding", PET_MODE_ASSIST = "binding",
  -- stat hover titles ("|cffffffffStrength 18|r") and resistance hovers ("Fire Resistance 5")
  ARMOR = { "number", "wrapped" }, MELEE_ATTACK_POWER = { "number", "wrapped" },
  RANGED_ATTACK_POWER = { "number", "wrapped" }, RESISTANCE2_NAME = "number", RESISTANCE3_NAME = "number",
  RESISTANCE4_NAME = "number", RESISTANCE5_NAME = "number", RESISTANCE6_NAME = "number",
  GROUP = "number", RAID_INSTANCE_EXPIRES_EXPIRED = "wrapped", MAINMENUBAR_LATENCY_LABEL = "colonPrefix",
  WHO_FRAME_TOTAL_TEMPLATE = "joined", WHO_FRAME_SHOWN_TEMPLATE = "joined",
  NEWBIE_TOOLTIP_XPBAR = "paragraphs", EXHAUST_TOOLTIP1 = "paragraphs", -- ExpBarOverrides.lua:23–27
  -- the camelot Spirit tooltip and the sitting warning joined after it (paperdollframestats.lua:310); a Warrior's
  -- and a Rogue's Spirit tooltip is their class's own string (:268–272)
  DEFAULT_SPIRIT_TOOLTIP = "paragraphs", SPIRIT_STANDING_WARNING = "paragraphs",
  WARRIOR_SPIRIT_TOOLTIP = "paragraphs", ROGUE_SPIRIT_TOOLTIP = "paragraphs",
  SPELLBOOK = "binding", PET_TYPE_PET = "binding", PET_TYPE_DEMON = "binding", -- spellbook tab tooltips (xml:43–45)
  -- Forever's (mainline family) micro-button titles via MicroButtonTooltipText ("Professions |cffffd200(K)|r")
  PROFESSIONS_BUTTON = "binding", PLAYERSPELLS_BUTTON = "binding", SPELLBOOK_BUTTON = "binding",
  ACHIEVEMENT_BUTTON = "binding", LEGACY_BUTTON = "binding", HOUSING_MICRO_BUTTON = "binding",
  DUNGEONS_BUTTON = "binding", COLLECTIONS = "binding", ENCOUNTER_JOURNAL = "binding", ADVENTURE_JOURNAL = "binding",
  REQUIRES_LABEL = "list", TRAINER_REQ_LEVEL = "listItem", TRAINER_REQ_LEVEL_RED = "listItem",
  TRAINER_REQ_SKILL_RANK = "listItem", TRAINER_REQ_SKILL_RANK_RED = "listItem",
  -- mail invoice labels joined to an item or player name ("Item Sold: Linen Cloth")
  ITEM_SOLD_COLON = "colonPrefix", ITEM_PURCHASED_COLON = "colonPrefix", SOLD_BY_COLON = "colonPrefix",
  PURCHASED_BY_COLON = "colonPrefix",
  -- the club finder's disabled notice, red-wrapped (camelot blizzard_communities/clubfinder.xml:1249–1251)
  COMMUNITY_FEATURE_UNAVAILABLE_MUTED = "wrapped", COMMUNITY_FEATURE_UNAVAILABLE_SILENCED = "wrapped",
  -- the trainer filter menu's colour-wrapped checkboxes (mainline/blizzard_trainerui.lua:252–254); AVAILABLE
  -- owns its Japanese (OWN: it shares "Available" with the friends status)
  AVAILABLE = "wrapped", UNAVAILABLE = "wrapped", USED = "wrapped",
  -- the name completion box's grey hint (blizzard_autocomplete/autocomplete.lua:133)
  PRESS_TAB = "wrapped",
  -- the dressing room's custom-set dropdown: its grey empty text and its green menu entry
  -- (blizzard_framexml/wardrobecustomsets.lua:22, 144)
  TRANSMOG_CUSTOM_SET_NONE = "wrapped", TRANSMOG_CUSTOM_SET_NEW = "wrapped",
  -- the Click Cast Bindings prompts, green- or red-wrapped (blizzard_clickbindingui.lua:216–222)
  CLICK_BINDINGS_NEW_EMPTY_PROMPT = "wrapped", CLICK_BINDINGS_SET_BINDING_PROMPT = "wrapped",
  CLICK_BINDINGS_UNBOUND_TEXT = "wrapped",
  -- the Battle.net toast's online line, grey-wrapped around its own green word
  -- (blizzard_bnet/mainline/bnet.lua:237)
  BN_TOAST_ONLINE = "wrapped",
  -- an empty key slot on the key bindings page, grey-wrapped (blizzard_sharedxml/bindingutil.lua:228)
  NOT_BOUND = "wrapped",
  -- colour-wrapped Communities menu entries (clubfinder.lua:1101–1102; clubfinderapplicantlist.lua:69–70;
  -- communitiesstreams.lua:90–91)
  CLUB_FINDER_REAPPLY = "wrapped", CLUB_FINDER_INVITE_APPLICANT_REDO = "wrapped",
  COMMUNITIES_CREATE_CHANNEL = "wrapped",
  -- the PvP match results outcome line, wrapped in the winning team's colour
  -- (blizzard_pvpmatch/camelot/pvpmatchresults.lua:60–62)
  VICTORY_TEXT0 = "wrapped", VICTORY_TEXT1 = "wrapped",
  -- ADR-030
  TRADEFRAME_NOT_MODIFIED_TEXT = "wrapped", TRIAL_RESTRICTED = "wrapped",
  VIDEO_OPTIONS_COMBAT_CUES_DISABLED_WARNING = "wrapped", VOICE_TOOLTIP_DEAFEN = "binding",
  VOICE_TOOLTIP_UNDEAFEN = "binding", VOICE_TOOLTIP_MUTE_MIC = "binding", VOICE_TOOLTIP_UNMUTE_MIC = "binding",
  -- UI/Gamepad: the persistent controller legend's white-wrapped headers
  -- (gamepadpersistentinputlegend.lua:341, 369, 389, 429) and the skip button's held countdown, "Skip 2"
  -- (consoletemplates.lua:143)
  PROMPT_FRIENDLY_TARGETING_ACTIONS = "wrapped", PROMPT_HOSTILE_TARGETING_ACTIONS = "wrapped",
  PROMPT_SHORTCUT_ACTIONS = "wrapped", PROMPT_INSPECT_HUD = "wrapped", SKIP = "number",
}

-- Forms granted by key pattern rather than one by one.
UIStrings.FORM_PATTERNS = { equip = { "^ITEM_MOD_" } }
