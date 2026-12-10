-- UI/QuestMap.lua: the Forever (camelot) quest log (area "quests"). camelot has no QuestLogFrame; it loads the
-- mainline quest map (QuestMapFrame inside the world map) and the objective tracker [verified: forever TOC
-- Blizzard_UIPanels_Game 96, 173–178; mainline/questmapframe.lua, .xml]. Surfaces (one Compat namespace, "questmap"):
--   questmap             the map's details pane: QuestInfo_Display(QUEST_TEMPLATE_MAP_DETAILS, …DetailsFrame
--                        .ScrollFrame.Contents) plus the pane's fixed words [verified: questmapframe.lua:1044–1114]
--   questmap.popup       the tracker's popup: QuestInfo_Display(QUEST_TEMPLATE_LOG, QuestLogPopupDetailFrame
--                        .ScrollFrame.ScrollChild) [verified: questmapframe.lua:2695–2696]
--   questmap.list        the quest list's title rows, after QuestLogQuests_Update [verified: :2101, rows :1806–1834]
--   questmap.listlabels  the list's fixed words (empty / no results / search / count)
--   questmap.storytip    the story tooltip's progress label and chapter count, after StoryHeaderMixin:ShowTooltip
--                        [verified: questmapframe.lua:2708–2766]; its own surface, so a list update while it is open
--                        never puts its words back
--   questmap.tracker     the objective tracker's quest headers [verified: blizzard_questobjectivetracker.lua:289–307]
--   questmap.trackerlabels  the tracker's two fixed headers (TRACKER_ALL_OBJECTIVES, TRACKER_HEADER_QUESTS)
--   questmap.trackerobjectives  the tracker's objective lines [verified: blizzard_objectivetrackerblock.lua:79–209]
--   questmap.title       the world map's title (MAP_AND_QUEST_LOG / WORLD_MAP, written by WorldMapMixin:SetupTitle
--                        and SynchronizeDisplayState, blizzard_worldmap.lua:13–141). QUEST_LOG stays in the set so a
--                        build that titles the window "Quest Log" is still rendered.
-- Objective lines (list rows, the panes' QuestInfoObjectivesFrame, the tracker) match the objective's own server
-- text by its fingerprint first (Core/Objectives, ADR-031), else a client template ("3/10 Kobold Vermin slain", the
-- name kept as written). The count and a " (Complete)" tag stay where the client put them.
-- UI/QuestFrame owns the one QuestInfo_Display hook and hands every `template.questLog` call here. The quest window,
-- the map and the popup write the SAME global FontStrings (questinfo.lua:99–110), so showing on one first forgets
-- the other two and a release never restores one surface's English over another's text (ADR-029).
-- The English comes from the quest API (C_QuestLog.GetSelectedQuest, GetTitleForQuestID, GetQuestLogQuestText,
-- as the client's own QuestInfo reads it). A widget that does not show exactly that English is left alone (ADR-009).
-- List and tracker titles also accept what the client writes in front of a title (the party members on the quest,
-- camelot's "[<level>(+)] " prefix, the quest's id while displayQuestID is on: splitPrefix) and the tracker's
-- difficulty colour, all kept verbatim, and the tracker's quest tag after the title (" (Elite)", " (Dungeon)",
-- " (PvP)", " (Raid)"), shown in Japanese around a Japanese title; the details title also accepts the failed
-- wording around it; any other decoration leaves the title English. Rows are keyed by quest ID, never position.
-- Everything is used by type: a name bound to a table degrades to untouched English.
local _, WFJ = ...
local QuestMap = {}
WFJ.QuestMap = QuestMap

local SURFACE = "questmap" -- the details pane, and the Compat namespace of every name below
-- one list for every call: the index caches its answers per list, so a list made per call is matched from scratch
local PARENS = { "PARENS_TEMPLATE" }
local POPUP = "questmap.popup"
-- Records on the shared QuestInfo widgets live on their own sub-surfaces, so the cross-surface forget drops only
-- them: a pane's own buttons (widgets no other surface writes) keep their Japanese while the quest window shows.
local INFO = "questmap.info"
local POPUP_INFO = "questmap.popup.info"
local LIST = "questmap.list"
local LIST_LABELS = "questmap.listlabels"
local STORY_TIP = "questmap.storytip"
local TRACKER = "questmap.tracker"
local TRACKER_LABELS = "questmap.trackerlabels"
local TRACKER_OBJECTIVES = "questmap.trackerobjectives"
QuestMap.INFO, QuestMap.POPUP_INFO = INFO, POPUP_INFO
QuestMap.SURFACE, QuestMap.POPUP, QuestMap.LIST, QuestMap.LIST_LABELS, QuestMap.TRACKER, QuestMap.TRACKER_LABELS =
  SURFACE, POPUP, LIST, LIST_LABELS, TRACKER, TRACKER_LABELS
QuestMap.TRACKER_OBJECTIVES = TRACKER_OBJECTIVES
local MAP_TITLE = "questmap.title"
QuestMap.MAP_TITLE = MAP_TITLE
QuestMap.QUESTINFO = { INFO, POPUP_INFO } -- the surfaces on the shared QuestInfo widgets (UI/QuestFrame forgets them)

-- The quest list's search box is an EditBox: never ours (ADR-016). Its placeholder (.Instructions) is a label.
QuestMap.NEVER_TOUCH = { "QuestScrollFrame.SearchBox" }

local Compat = WFJ.Compat

local CANDIDATES = {
  -- QuestMapFrame.DetailsFrame is set in QuestMapFrame_OnLoad (:466); the XML path is tried first.
  mapFrame        = { "QuestMapFrame" },
  worldMap        = { "WorldMapFrame" },                           -- blizzard_worldmap.xml:67
  worldMapBorder  = { "WorldMapFrame.BorderFrame" },               -- the SetTitle host (:85)
  details         = { "QuestMapFrame.QuestsFrame.DetailsFrame", "QuestMapFrame.DetailsFrame" },
  detailsContents = { "QuestMapDetailsScrollFrame.Contents",
                      "QuestMapFrame.QuestsFrame.DetailsFrame.ScrollFrame.Contents" },
  mapRewardsParent = { "QuestMapFrame.QuestsFrame.DetailsFrame.RewardsFrameContainer.RewardsFrame" }, -- .xml:743–749
  popup           = { "QuestLogPopupDetailFrame" },                                     -- .xml:308
  popupChild      = { "QuestLogPopupDetailFrameScrollFrame.ScrollChild",
                      "QuestLogPopupDetailFrame.ScrollFrame.ScrollChild" },
  listScroll      = { "QuestScrollFrame" },                                             -- .xml:490
  -- writers
  detailsButtons  = { "QuestMapFrame_UpdateQuestDetailsButtons" }, -- rewrites Track on both panes (:1142–1158)
  listUpdate      = { "QuestLogQuests_Update" },                   -- :2107, called by name
  -- the tracker's quest modules (Blizzard_ObjectiveTracker; the campaign module shares the mixin's UpdateSingle,
  -- blizzard_campaignquestobjectivetracker.lua:7) [verified: blizzard_questobjectivetracker.xml:26,
  -- blizzard_campaignquestobjectivetracker.xml:3]
  questTracker    = { "QuestObjectiveTracker" },
  campaignTracker = { "CampaignQuestObjectiveTracker" },
  -- the content-tracking module (blizzard_adventureobjectivetracker.xml:3, .lua:139–189)
  adventureTracker = { "AdventureObjectiveTracker" },
  trackerFrame    = { "ObjectiveTrackerFrame" },                   -- the container (blizzard_objectivetracker.xml:3)
  trackerAllHeader = { "ObjectiveTrackerFrame.Header.Text" },
  questsHeader    = { "QuestObjectiveTracker.Header.Text" },
  -- QuestMapLogTitleButton_OnEnter fires "QuestMapLogTitleButton.OnEnter" after GameTooltip:Show
  -- [verified: mainline/questmapframe.lua:2217–2305]
  eventRegistry   = { "EventRegistry" },
  storyHeader     = { "QuestScrollFrame.Contents.StoryHeader" },             -- .xml:552; lua:2146
  storyTooltip    = { "QuestScrollFrame.StoryTooltip" },                     -- lua:1243, 2708–2766
  eventsTab       = { "QuestMapFrame.EventsTab", "QuestMapFrame.QuestsFrame.EventsTab" }, -- .xml:450
  -- readers
  selectedQuest   = { "C_QuestLog.GetSelectedQuest" },
  titleFor        = { "C_QuestLog.GetTitleForQuestID" },
  questText       = { "GetQuestLogQuestText" },
  inCombat        = { "InCombatLockdown" },
  -- the shared QuestInfo fields [verified: mainline/questinfo.xml:728, 734, 749]
  title           = { "QuestInfoTitleHeader" },
  objectives      = { "QuestInfoObjectivesText" },
  description     = { "QuestInfoDescriptionText" },
  -- the shared QuestInfo labels [verified: mainline/questinfo.xml:366, 399, 423–503, 743, 746]
  descriptionHeader = { "QuestInfoDescriptionHeader" },
  objectivesHeader  = { "QuestInfoObjectivesHeader" },
  objectivesFrame   = { "QuestInfoObjectivesFrame" }, -- .Objectives: the objective FontStrings (questinfo.lua:199)
  learnLabel        = { "QuestInfoSpellObjectiveLearnLabel" },
  requiredMoney     = { "QuestInfoRequiredMoneyText" },
  groupSize         = { "QuestInfoGroupSize" },
  rewardsFrame      = { "QuestInfoRewardsFrame" },     -- the popup's rewards (mapView nil, questinfo.lua:59–67)
  mapRewardsFrame   = { "MapQuestInfoRewardsFrame" },  -- the map's rewards (mapView true) [verified: questinfo.xml:612]
  -- the details pane's buttons and strip (parentKey only: dotted paths) [verified: mainline/questmapframe.xml:694,
  -- 777, 807, 818, 843]
  backButton      = { "QuestMapFrame.QuestsFrame.DetailsFrame.BackFrame.BackButton" },
  rewardsLabel    = { "QuestMapFrame.QuestsFrame.DetailsFrame.RewardsFrameContainer.RewardsFrame.Label" },
  abandonButton   = { "QuestMapFrame.QuestsFrame.DetailsFrame.AbandonButton" },
  shareButton     = { "QuestMapFrame.QuestsFrame.DetailsFrame.ShareButton" },
  trackButton     = { "QuestMapFrame.QuestsFrame.DetailsFrame.TrackButton" },
  -- the waypoint buttons: their tooltipText is QUEST_WAYPOINT_FINAL / _ROUTE, shown on OnEnter as SetOwner →
  -- GameTooltip_AddColoredLine → Show [verified: mainline/questmapframe.xml:39–75, 713–742]
  destinationButton = { "QuestMapFrame.QuestsFrame.DetailsFrame.DestinationMapButton" },
  waypointButton  = { "QuestMapFrame.QuestsFrame.DetailsFrame.WaypointMapButton" },
  -- the popup's buttons [verified: mainline/questmapframe.xml:337–404]
  popupAbandon    = { "QuestLogPopupDetailFrameAbandonButton", "QuestLogPopupDetailFrame.AbandonButton" },
  popupTrack      = { "QuestLogPopupDetailFrameTrackButton", "QuestLogPopupDetailFrame.TrackButton" },
  popupShare      = { "QuestLogPopupDetailFrameShareButton", "QuestLogPopupDetailFrame.ShareButton" },
  popupShowMap    = { "QuestLogPopupDetailFrame.ShowMapButton.Text" },
  -- the list's fixed words [verified: mainline/questmapframe.xml:509, 515, 602, 634; questmapframe.lua:1245;
  -- camelot/questmapframeutils.lua:14–16]
  noResults       = { "QuestScrollFrame.NoSearchResultsText" },
  emptyText       = { "QuestScrollFrame.EmptyText" },
  searchHint      = { "QuestScrollFrame.SearchBox.Instructions" },
  questCount      = { "QuestLogQuestCount" },
}

local function get(key) return Compat.get(SURFACE, key) end

local function isText(w)
  return type(w) == "table" and type(w.GetText) == "function" and type(w.SetText) == "function"
end

local function hookScript(key, script, fn)
  local f = get(key)
  if type(f) == "table" and type(f.HookScript) == "function" then
    f:HookScript(script, fn)
    return true
  end
  return false
end

-- The panes have no refit. UpdateScrollChildRect called from addon code runs the scroll frame's range scripts under
-- this addon's taint, and they write the scroll bar's fields (questmapframe.lua:466–468, 965–968, 1015–1040). The next
-- QuestMapFrame_ShowQuestDetails reads them in ScrollBar:ScrollToBegin (:1055; scrollbar.lua:143–145, 219–220) and
-- sets the map and the quest id tainted, which the tracker and the map's quest pins then read in combat (ADR-077).
-- The client keeps the range current itself: the details pane re-measures in SetRewardsHeight after its
-- QuestInfo_Display calls (:1050–1075, 1011), and the popup never calls it at all (:2696).

-- ── labels ───────────────────────────────────────────────────────────────────────────────────────────────────────

local function named(key) return function() return get(key) end end
local function child(frameKey, field)
  return function()
    local f = get(frameKey)
    return type(f) == "table" and f[field] or nil
  end
end
local function xpReceive()
  local f = get("rewardsFrame")
  local xp = type(f) == "table" and f.XPFrame or nil
  return type(xp) == "table" and xp.ReceiveText or nil
end

-- Words both panes show through QuestInfo (the same widgets as the quest window, so the same record keys).
local QUESTINFO_LABELS = {
  { "ui.descriptionHeader", named("descriptionHeader") }, { "ui.objectivesHeader", named("objectivesHeader") },
  { "ui.learnLabel", named("learnLabel") }, { "ui.requiredMoney", named("requiredMoney") },
  { "ui.groupSize", named("groupSize") },
}
local MAP_LABELS = {
  -- "Back" is also INVTYPE_CLOAK's English (the cloak slot): the button takes BACK only, so it never shows the slot's
  -- Japanese.
  { "ui.back", named("backButton"), { only = { "BACK" } } }, { "ui.rewardsLabel", named("rewardsLabel") },
  { "ui.abandon", named("abandonButton") }, { "ui.share", named("shareButton") }, { "ui.track", named("trackButton") },
  { "ui.mapItemChoose", child("mapRewardsFrame", "ItemChooseText") },
  { "ui.mapItemReceive", child("mapRewardsFrame", "ItemReceiveText") },
  { "ui.mapPlayerTitle", child("mapRewardsFrame", "PlayerTitleText") },
}
-- The popup's rewards words are QuestInfoRewardsFrame's, the quest window's too (a shared widget).
local POPUP_INFO_LABELS = {
  { "ui.rewardsHeader", child("rewardsFrame", "Header") },
  { "ui.rewardsChoose", child("rewardsFrame", "ItemChooseText") },
  { "ui.rewardsReceive", child("rewardsFrame", "ItemReceiveText") },
  { "ui.rewardsTitle", child("rewardsFrame", "PlayerTitleText") }, { "ui.xpReceive", xpReceive },
}
local POPUP_LABELS = {
  { "ui.abandon", named("popupAbandon") }, { "ui.share", named("popupShare") }, { "ui.track", named("popupTrack") },
  { "ui.showMap", named("popupShowMap") },
}
local LIST_LABEL_ITEMS = {
  { "ui.noResults", named("noResults") }, { "ui.emptyText", named("emptyText") },
  { "ui.searchHint", named("searchHint") }, { "ui.questCount", named("questCount") },
}

local function showLabels(surface, lists)
  local items = {}
  for _, list in ipairs(lists) do
    for _, l in ipairs(list) do items[#items + 1] = { l[1], l[2](), l[3] } end
  end
  return WFJ.Labels.showAll(surface, items)
end

-- ── the two QuestInfo panes ──────────────────────────────────────────────────────────────────────────────────────

local PANES = {
  map   = { surface = SURFACE, info = INFO, infoLabels = { QUESTINFO_LABELS }, labels = { MAP_LABELS },
            track = "trackButton" },
  popup = { surface = POPUP, info = POPUP_INFO, infoLabels = { QUESTINFO_LABELS, POPUP_INFO_LABELS },
            labels = { POPUP_LABELS }, track = "popupTrack" },
}

-- Before a pane shows on the shared QuestInfo widgets: forget the other pane's shared records and the quest window's
-- (their records may still sit on these widgets, and their release would restore their English over ours). Only the
-- shared records: the panes' own buttons are untouched.
local function forgetOthers(info)
  for _, s in ipairs(QuestMap.QUESTINFO) do
    if s ~= info then WFJ.Render.forget(s) end
  end
  local QF = WFJ.QuestFrame
  if type(QF) == "table" and type(QF.forgetQuestInfo) == "function" then QF.forgetQuestInfo() end
end

local failedTitle -- defined with the title decorations below

local function showField(pane, field, en, id)
  local fs = get(field)
  local variant = field == "description" and type(WFJ.ShippedGossipKey) == "function"
    and not (type(WFJ.IsQuestFieldEnglish) == "function" and WFJ.IsQuestFieldEnglish(id, field, en))
      and WFJ.ShippedGossipKey(en)
  if variant and isText(fs) and fs:GetText() == en then
    -- a conditional description (another wording for this character), keyed by its English
    WFJ.Render.show(pane.info, field, fs, en, "quests", "gossip", variant, { compact = true })
    return 1
  end
  local shown = isText(fs) and type(en) == "string" and en ~= ""
    and (fs:GetText() == en and fs or field == "title" and failedTitle(fs, en)) or nil
  if shown then
    -- live: the API English, for the stale marker's live check (ADR-019); a quest gets one missing marker: on its
    -- title, or on its description while titles stay the client's English (the title is then never marked)
    WFJ.Render.show(pane.info, field, shown, en, "quests", "quest." .. field, id,
      { live = en, compact = field ~= (WFJ.State.names and "title" or "description") })
    return 1
  end
  WFJ.SurfaceState.drop(pane.info, field)
  return 0
end

-- The pane's objective lines: QuestInfo_ShowObjectives writes QuestInfoObjectivesFrame.Objectives[1..n] and
-- shows only the first n (mainline/questinfo.lua:194–250). Shared QuestInfo widgets, so on the pane's info surface.
local detailObjectiveKey = WFJ.Labels.keyer("objective.")
function QuestMap.showDetailObjectives(pane)
  local frame = get("objectivesFrame")
  local list = type(frame) == "table" and frame.Objectives or nil
  if type(list) ~= "table" then return 0 end
  local n = 0
  for _, fs in ipairs(list) do
    if type(fs) == "table" and (type(fs.IsShown) ~= "function" or fs:IsShown()) then
      n = n + QuestMap.showObjective(pane.info, detailObjectiveKey(fs), fs)
    end
  end
  return n
end

-- The selected quest on one pane: its three fields, then the pane's fixed words. → the number of fields shown
function QuestMap.showPane(paneName)
  local pane = PANES[paneName]
  forgetOthers(pane.info)
  local selected, titleFor, questText = get("selectedQuest"), get("titleFor"), get("questText")
  local id = type(selected) == "function" and type(titleFor) == "function" and type(questText) == "function"
    and selected() or nil
  if type(id) ~= "number" or id == 0 then
    WFJ.Render.forget(pane.info)
    WFJ.Render.forget(pane.surface)
    return 0
  end
  local title = titleFor(id)
  local description, objectives = questText()
  WFJ.Collector.record("quest", id, "title", title)
  WFJ.Collector.record("quest", id, "objectives", objectives)
  WFJ.Collector.record("quest", id, "description", description)
  local n = showField(pane, "title", title, id) + showField(pane, "objectives", objectives, id)
    + showField(pane, "description", description, id)
  QuestMap.showDetailObjectives(pane)
  showLabels(pane.info, pane.infoLabels)
  showLabels(pane.surface, pane.labels)
  return n
end

-- The item names on the details pane's reward buttons (surface "questmap.items", area "items"):
-- MapQuestInfoRewardsFrame.RewardButtons, made on demand by QuestInfo_GetRewardButton (mainline/questinfo.lua:
-- 446–454). An item's Name is written in the item-load callback of QuestInfo_ShowRewardAsItemCommon (:538–556), which
-- can run after the redraw returned, so each button's Name is post-hooked too (once). While names are on each shows
-- the item's Japanese (UI/NameLabels); a currency's Name (:584) stays English unless the name list has it.
-- Plain labels: SmallQuestRewardItemButtonTemplate is a plain Button (questinfo.xml:38;
-- blizzard_itembutton/mainline/itembuttontemplate.xml:227–258, Name a fixed 92x36 FontString), and the client never
-- reads or measures a Name: it lays the rewards out by button height (questinfo.lua:700, 723–724). The popup's
-- buttons are QuestInfoRewardsFrame's, the quest window's own (UI/QuestFrame).
local ITEMS = "questmap.items"
QuestMap.ITEMS = ITEMS
local itemKey = WFJ.Labels.keyer("item.")
local nameHooked = setmetatable({}, { __mode = "k" })

-- Post-hook of a reward button's Name:SetText. This addon's own writes echo here (the item's Japanese going on, the
-- client's English put back) and are left; any other text is the client's.
local function onRewardName(fs, text)
  if not WFJ.SurfaceState.secret(text) then
    local rec = WFJ.SurfaceState.get(ITEMS, itemKey(fs))
    if rec and rec.fs == fs and (text == rec.en or text == WFJ.Names.item(rec.en)) then return end
  end
  WFJ.NameLabels.show(ITEMS, itemKey(fs), fs, "items")
end

-- The pane's reward buttons: a shown button's name, a hidden button's record dropped. → the number of names shown
function QuestMap.showRewardNames()
  local rewards = get("mapRewardsFrame")
  local list = type(rewards) == "table" and rewards.RewardButtons or nil
  if type(list) ~= "table" then return 0 end
  local n = 0
  for _, button in ipairs(list) do
    local fs = type(button) == "table" and button.Name or nil
    if type(fs) == "table" then
      if not nameHooked[fs] and type(fs.SetText) == "function" then
        nameHooked[fs] = true
        hooksecurefunc(fs, "SetText", onRewardName)
      end
      if type(button.IsShown) == "function" and button:IsShown() then
        n = n + WFJ.NameLabels.show(ITEMS, itemKey(fs), fs, "items")
      else
        WFJ.SurfaceState.drop(ITEMS, itemKey(fs))
      end
    end
  end
  WFJ.Render.updateBanner(ITEMS)
  return n
end

-- Called by UI/QuestFrame's QuestInfo_Display hook for every quest-log template. The map's rewards call
-- (QUEST_TEMPLATE_MAP_REWARDS into the rewards strip, :1051) writes only the rewards frame: its words are shown on the
-- details surface, nothing forgotten. Any other parent is not ours. → the number of fields (or labels) shown
function QuestMap.onDisplay(_, parentFrame)
  if parentFrame == nil then return 0 end
  if parentFrame == get("detailsContents") then return QuestMap.showPane("map") end
  if parentFrame == get("popupChild") then return QuestMap.showPane("popup") end
  if parentFrame == get("mapRewardsParent") then
    QuestMap.showRewardNames()
    if WFJ.SurfaceState.count(SURFACE) == 0 then return 0 end -- the details write came first and found nothing
    return showLabels(SURFACE, { MAP_LABELS })
  end
  return 0
end

-- hooksecurefunc target on QuestMapFrame_UpdateQuestDetailsButtons: it rewrites both Track buttons
-- (TRACK_QUEST_ABBREV / UNTRACK_QUEST_ABBREV) after every details show and on watch-list changes (:1151–1158,
-- 538, 588, 594, 1101, 2606). Only a pane that is live (holds records) is re-shown. → the number of words shown
function QuestMap.onButtons()
  local n = 0
  for _, pane in pairs(PANES) do
    if WFJ.SurfaceState.count(pane.surface) > 0 then
      n = n + WFJ.Labels.show(pane.surface, "ui.track", get(pane.track))
      WFJ.Render.updateBanner(pane.surface)
    end
  end
  return n
end

-- ── objective lines ─────────────────────────────────────────────────────────────────────────────────────────────

-- The templates an objective line may be (Forever GlobalStrings): only these, so "3/10 …" is never read as another key.
QuestMap.OBJECTIVE_KEYS = { "QUEST_MONSTERS_KILLED", "QUEST_PLAYERS_KILLED", "QUEST_PLAYERS_KILLED_NOPROGRESS",
  "QUEST_FACTION_NEEDED", "QUEST_FACTION_NEEDED_NOPROGRESS",
  -- a failed quest's tracker line (blizzard_questobjectivetracker.lua:355)
  "FAILED",
  -- a finished quest's tracker line (blizzard_questobjectivetracker.lua:321-343)
  "QUEST_WATCH_QUEST_READY", "QUEST_WATCH_QUEST_COMPLETE", "QUEST_WATCH_CLICK_TO_COMPLETE" }

-- An item, object or creature count ("0/8 Solid Sharpening Stone", "2 x Linen Cloth") has no words of its own, and an
-- objective's own text has the same shape ("0/1 Tower Marked"). So a line takes the count form's Japanese only while
-- its name has Japanese to show; any other line of that shape stays exactly as the client wrote it.
QuestMap.COUNT_KEYS = { "QUEST_ITEMS_NEEDED", "QUEST_OBJECTS_FOUND", "QUEST_ITEMS_NEEDED_NOPROGRESS",
  "QUEST_OBJECTS_FOUND_NOPROGRESS", "QUEST_MONSTERS_KILLED_NOPROGRESS" }
local function namedCount(core)
  local name = core:match("^%d+/%d+ (.+)$") or core:match("^%d+ x (.+)$")
  local resolve = WFJ.UIStrings and WFJ.UIStrings.name
  return name ~= nil and type(resolve) == "function" and resolve(name) ~= nil
end

-- " (Complete)", which the details pane appends to a finished objective (mainline/questinfo.lua:238): its Japanese
-- through PARENS_TEMPLATE / COMPLETE, and the objective before it. → text before the tag, the tag's Japanese (with its
-- leading space) | text, ""
local function completeTag(en)
  local ui = WFJ.UIIndex
  local paren = en:match(" (%(.-%))$")
  if not paren or not ui then return en, "" end
  local key, args = ui:matchOnly(paren, PARENS)
  local ja = key and ui:fill(ui.rows[key][1], args)
  if not ja then return en, "" end
  return en:sub(1, #en - #paren - 1), " " .. ja
end

-- A quest's completion log line ("Speak with Deathguard Billmuth at Tyr's Watch."), the line the tracker and the
-- quest log show once the quest is ready: quest-cache text keyed like NPC dialogue. → key | nil
local function completionLogKey(core)
  return type(WFJ.ShippedGossipKey) == "function" and WFJ.ShippedGossipKey(core) or nil
end

-- One objective line's Japanese without a record (a tooltip the client rebuilds every frame), by the same lookups as
-- showObjective. → Japanese | nil
function QuestMap.objectiveJapanese(en, surface)
  if type(en) ~= "string" or en == "" then return nil end
  local core, tag = completeTag(en)
  local ui, objectives = WFJ.UIIndex, WFJ.ObjectiveIndex
  local id, args, kind
  if objectives then id, args, kind = objectives:match(core) end
  if id then
    args.after = args.after .. tag
    return WFJ.Render.preview(surface, en, nil, "quests", kind, id, { args = args, compact = true })
  end
  local keyed = completionLogKey(core)
  if keyed then
    return WFJ.Render.preview(surface, en, nil, "quests", "gossip", keyed,
      { args = { form = "affix", before = "", after = tag }, compact = true })
  end
  local key
  if ui then key, args = ui:matchOnly(core, QuestMap.OBJECTIVE_KEYS) end
  if not key and ui and namedCount(core) then key, args = ui:matchOnly(core, QuestMap.COUNT_KEYS) end
  if key then
    return WFJ.Render.preview(surface, en, nil, "quests", "ui", key,
      { args = { form = "affix", before = "", after = tag, inner = args }, compact = true })
  end
  return nil
end

-- One objective line on `fs` as record `recKey`. `refit` (optional) lays the line's owner out again after a write.
-- → 1 when shown (or still ours), else 0 and the record is dropped
function QuestMap.showObjective(surface, recKey, fs, refit)
  if not isText(fs) then
    WFJ.SurfaceState.drop(surface, recKey)
    return 0
  end
  local en = fs:GetText()
  -- a unit tooltip's lines are secret in combat: a secret can be neither compared nor matched, so the client's stays
  if WFJ.Compat.secret(en) then
    WFJ.SurfaceState.drop(surface, recKey)
    return 0
  end
  local rec = WFJ.SurfaceState.get(surface, recKey)
  if rec and rec.fs == fs and rec.applied ~= nil and en == rec.applied then return 1 end
  if type(en) ~= "string" or en == "" then
    WFJ.SurfaceState.drop(surface, recKey)
    return 0
  end
  local core, tag = completeTag(en)
  local ui, objectives = WFJ.UIIndex, WFJ.ObjectiveIndex
  -- the objective's own text first: a server text that starts with a dictionary word ("Learn cooking from Tomas")
  -- must never be read as a client template. The index holds objective and area rows; `kind` names which.
  local id, args, kind
  if objectives then id, args, kind = objectives:match(core) end
  if id then
    args.after = args.after .. tag
    WFJ.Render.show(surface, recKey, fs, en, "quests", kind, id, { refit = refit, args = args, compact = true })
    return 1
  end
  local keyed = completionLogKey(core)
  if keyed then
    WFJ.Render.show(surface, recKey, fs, en, "quests", "gossip", keyed,
      { refit = refit, args = { form = "affix", before = "", after = tag }, compact = true })
    return 1
  end
  local key
  if ui then key, args = ui:matchOnly(core, QuestMap.OBJECTIVE_KEYS) end
  if not key and ui and namedCount(core) then key, args = ui:matchOnly(core, QuestMap.COUNT_KEYS) end
  if key then
    WFJ.Render.show(surface, recKey, fs, en, "quests", "ui", key,
      { refit = refit, args = { form = "affix", before = "", after = tag, inner = args }, compact = true })
    return 1
  end
  WFJ.SurfaceState.drop(surface, recKey)
  return 0
end

-- ── titles in the list and the tracker ───────────────────────────────────────────────────────────────────────────

-- A title widget seen through its verbatim decoration: GetText returns the text between `prefix` and `suffix`,
-- SetText writes them back around it, GetFont / SetFont go to the widget. One adapter per widget (weak-keyed), so a
-- record keeps its widget identity across pooled reuse (SurfaceState: one record per widget); the decoration is set on
-- every show.
-- A decoration with words of its own ("%s (low level)") has a Japanese suffix too: written around a Japanese title,
-- the English one around the English title (the modifier held), and either is stripped when reading.
local adapters = setmetatable({}, { __mode = "k" })
local function decorated(fs, prefix, suffix, jaSuffix, en)
  local a = adapters[fs]
  if not a then
    a = { prefix = "", suffix = "" }
    function a.GetText()
      local text, p = fs:GetText(), a.prefix
      if type(text) ~= "string" or text:sub(1, #p) ~= p then return text end
      for _, x in ipairs({ a.suffix, a.jaSuffix }) do
        if (p ~= "" or x ~= "") and #text >= #p + #x and (x == "" or text:sub(-#x) == x) then
          return text:sub(#p + 1, #text - #x)
        end
      end
      return text
    end
    function a.SetText(_, text)
      -- the Japanese suffix goes around a Japanese title only: the English title, alone or after the missing
      -- marker (which ends "|r " before a title: UI/Render inlineMarker), keeps the client's own wording. A Japanese
      -- title may itself end with the English name, so the end of the text alone does not tell
      local title = a.en
      local english = type(title) == "string" and type(text) == "string"
        and (text == title or text:sub(-(#title + 3)) == "|r " .. title)
      local x = (a.jaSuffix and not english) and a.jaSuffix or a.suffix
      fs:SetText(a.prefix .. (text or "") .. x)
    end
    function a.GetFont() return fs:GetFont() end
    function a.SetFont(_, path, size, flags) return fs:SetFont(path, size, flags) end
    adapters[fs] = a
  end
  a.prefix, a.suffix, a.jaSuffix, a.en = prefix, suffix, jaSuffix, en
  return a
end

-- What the client writes in front of a title, in its order, each piece optional: the party members on the quest
-- "[n] ", camelot's level prefix "[" .. level .. ("+" for elite) .. "] " (on tracker titles too:
-- QuestUtilsOverrides.GetQuestTitlePrefix, blizzard_framexmlutil/camelot/questutilsoverrides.lua:6–9), the two
-- markers it writes only while its displayInternalOnlyStatus / showReadyToRecord settings are on, and the quest's
-- id while displayQuestID is on (QuestLogQuests_GetTitle, blizzard_uipanels_game/mainline/questmapframe.lua:1610–1639,
-- the settings read at :2082–2084). With `en` the read stops
-- where the rest starts with it, so a title that itself starts like a piece is kept whole. → the prefix and the
-- rest, or nil
local PREFIX_PIECES = { "^%[%d+%] ", "^%[%d+%+?%] ", "^<Not Ready for Translation> ", "^%(Internal only%) ",
  "^%d+ %- " }
local function splitPrefix(text, en)
  if type(text) ~= "string" then return nil end
  local at = 1
  for _, piece in ipairs(PREFIX_PIECES) do
    if en and text:sub(at, at + #en - 1) == en then break end
    local _, stop = text:find(piece, at)
    if stop then at = stop + 1 end
  end
  if at == 1 then return nil end
  return text:sub(1, at - 1), text:sub(at)
end
QuestMap.splitPrefix = splitPrefix

-- The quest tags camelot writes after a tracker title and in a list row's TagText, each as PARENS_TEMPLATE around
-- one of these words [verified: blizzard_framexmlutil/camelot/questutilsoverrides.lua:20–35].
QuestMap.TAG_KEYS = { "ELITE", "CALENDAR_TYPE_DUNGEON", "CALENDAR_TYPE_PVP", "RAID" }

-- A tracker title's quest tag after its API English: `body` is en .. " " .. PARENS_TEMPLATE:format(<tag word>)
-- (blizzard_questobjectivetracker.lua:300–306, camelot/blizzard_questobjectivetrackeroverride.lua:5–7). → the tag
-- with its leading space, its Japanese (with the space) or nil when the dictionary has none | nil (no tag)
local function questTag(body, en)
  if #body <= #en + 1 or body:sub(1, #en + 1) ~= en .. " " then return nil end
  local tail, parens = body:sub(#en + 2), Compat.resolve("PARENS_TEMPLATE")
  if type(parens) ~= "string" or not parens:find("%s", 1, true) then return nil end
  for _, k in ipairs(QuestMap.TAG_KEYS) do
    local word = Compat.resolve(k)
    if type(word) == "string" and word ~= "" and parens:format(word) == tail then
      local ui = WFJ.UIIndex
      local key, args
      if ui then key, args = ui:matchOnly(tail, PARENS) end
      local ja = key and ui:fill(ui.rows[key][1], args)
      return " " .. tail, ja and (" " .. ja) or nil
    end
  end
  return nil
end

-- The decorations a title may carry around its API English, kept verbatim: camelot's level prefix, the tracker's
-- quest tag after the title (questTag; its Japanese around a Japanese title), and the tracker's difficulty colour
-- wrap "|cAARRGGBB" .. title .. "|r" around them all (SetQuestTitleLevelAndDifficultyColor, which camelot gives the
-- prefix always and the colour while showQuestDifficultyColor is on: difficultyutil.lua:84–99,
-- blizzard_framexmlutil/camelot/questutilsoverrides.lua:6–18). → prefix, suffix[, jaSuffix] | nil (any other
-- decoration)
-- The quest-row wrappers with words of their own (the talk and quest windows, gossipframeshared.lua:27–39,
-- questframe.lua): split around their "%s", with the dictionary's Japanese suffix. → prefix, suffix, jaSuffix | nil
local WRAPPERS = { "TRIVIAL_QUEST_DISPLAY", "IGNORED_QUEST_DISPLAY" }
local function wrapper(text, en, keys)
  for _, key in ipairs(keys or WRAPPERS) do
    local template = Compat.resolve(key)
    local head, tail
    if type(template) == "string" then head, tail = template:match("^(.-)%%s(.*)$") end
    if head and text == head .. en .. tail then
      local entry = WFJ.Lookup and WFJ.Lookup.get("ui", key)
      local jaHead, jaTail
      if type(entry) == "table" and type(entry.ja) == "string" then jaHead, jaTail = entry.ja:match("^(.-)%%s(.*)$") end
      return head, tail, (jaHead == head and jaTail) or nil
    end
  end
  return nil
end

local function decoration(text, en)
  if type(text) ~= "string" or type(en) ~= "string" then return nil end
  if text == en then return "", "" end
  local wp, ws, wj = wrapper(text, en)
  if wp then return wp, ws, wj end
  local color, inner = text:match("^(|c%x%x%x%x%x%x%x%x)(.*)|r$")
  local head, suffix = color or "", color and "|r" or ""
  inner = inner or text
  local p, rest = splitPrefix(inner, en)
  local body = p and rest or inner
  head = head .. (p or "")
  if body == en then return head, suffix end
  local tag, jaTag = questTag(body, en)
  if tag then return head, tag .. suffix, jaTag and (jaTag .. suffix) or nil end
  return nil
end
QuestMap.decoration = decoration

-- The details title of a failed quest: the client writes QUEST_TITLE_FORMAT_FAILED around the title in the quest
-- log's details only (QuestInfo_ShowTitle, blizzard_uipanels_game/mainline/questinfo.lua:152–157). The wording has
-- one word, the client's FAILED string, so around a Japanese title that word is the dictionary's Japanese for
-- FAILED, as a tracker title's tag is built from its word (questTag). → the title widget seen through that
-- wording, or nil when the text is not the wording around `en`
local FAILED_WRAPPER = { "QUEST_TITLE_FORMAT_FAILED" }
failedTitle = function(fs, en)
  local head, tail, jaTail = wrapper(fs:GetText(), en, FAILED_WRAPPER)
  if not head then return nil end
  if not jaTail then
    local word, entry = Compat.resolve("FAILED"), WFJ.Lookup and WFJ.Lookup.get("ui", "FAILED")
    local at, stop
    if type(word) == "string" and word ~= "" then at, stop = tail:find("(" .. word .. ")", 1, true) end
    if at and type(entry) == "table" and type(entry.ja) == "string" and entry.ja ~= "" then
      jaTail = tail:sub(1, at) .. entry.ja .. tail:sub(stop)
    end
  end
  return decorated(fs, head, tail, jaTail, en)
end

-- Drops `key` and any other record on this widget's adapter: a reused block or row that no longer shows its old quest
-- must not keep that quest's record (and its font) for the rest of the session.
local function dropWidget(surface, key, fs)
  if key then WFJ.SurfaceState.drop(surface, key) end
  local a = type(fs) == "table" and adapters[fs] or nil
  if not a then return end
  for k, rec in pairs(WFJ.SurfaceState.records(surface)) do
    if rec.fs == a then WFJ.SurfaceState.drop(surface, k) end
  end
end

-- One quest title on a list row or a tracker header. `refit` (optional) lays the widget's owner out again after a
-- write. → 1 when shown, else 0 (and that quest's record, and any other on the widget, is dropped)
QuestMap.dropWidget = dropWidget

local function showTitle(surface, questID, fs, refit, given, row)
  local key = "title." .. tostring(questID)
  local titleFor = get("titleFor")
  local canRead = type(fs) == "table" and type(fs.GetText) == "function" and type(fs.SetText) == "function"
    and type(fs.GetFont) == "function" and type(fs.SetFont) == "function"
  if type(questID) ~= "number" or questID == 0 or type(titleFor) ~= "function" or not canRead then
    dropWidget(surface, key, fs)
    return 0
  end
  -- `given`: the title the caller's API returned (an offered quest is not in the log, so titleFor has none)
  local en = given or titleFor(questID)
  if type(en) ~= "string" or en == "" then
    dropWidget(surface, key, fs)
    return 0
  end
  WFJ.Collector.record("quest", questID, "title", en)
  local prefix, suffix, jaSuffix = decoration(fs:GetText(), en)
  -- the adapter may already carry this widget's record (our Japanese inside the decoration): same record
  local a = adapters[fs]
  local rec = WFJ.SurfaceState.get(surface, key)
  if not prefix and a and rec and rec.fs == a and rec.applied ~= nil and a.GetText() == rec.applied then return 1 end
  if not prefix then
    dropWidget(surface, key, fs)
    return 0
  end
  WFJ.Render.show(surface, key, decorated(fs, prefix, suffix, jaSuffix, en), en, "quests", "quest.title", questID,
    { live = en, refit = refit, compact = true, row = row })
  return 1
end
QuestMap.showTitle = showTitle

-- A list objective row: keyed by the row frame (pooled, so never a position). The list's rows are never resized and
-- the list is never laid out again here, even where a Japanese line wraps differently: the next QuestLogQuests_Update
-- measures them and, in the same pass, focuses the map's quest pins, which are protected in combat (ADR-069).
local listObjectiveKey = WFJ.Labels.keyer("objective.")
local listTagKey = WFJ.Labels.keyer("tag.")
local listHeaderKey = WFJ.Labels.keyer("header.")

-- camelot's quest tag: button.TagText holds QuestUtilsOverrides.GetQuestTagText, PARENS_TEMPLATE around ELITE,
-- CALENDAR_TYPE_DUNGEON, CALENDAR_TYPE_PVP or RAID, in its own FontString (blizzard_framexmlutil/camelot/
-- questutilsoverrides.lua:20–35; mainline/questmapframe.lua:1831–1834). Only that template.
local TAG_ONLY = { only = { "PARENS_TEMPLATE" } }

-- hooksecurefunc target on QuestLogQuests_Update: the client released every row and wrote the active ones; our
-- records from before are forgotten (their widgets are rewritten or hidden), then every active row is walked
-- [verified: mainline/questmapframe.lua:2102–2103, 1232; pools: blizzard_sharedxmlbase/pools.lua:166–168]. The list's
-- fixed words follow. → the number of titles shown
local STORY_PROGRESS = { only = { "QUEST_STORY_STATUS" } }
local STORY_TIP_LABEL = { only = { "STORY_PROGRESS" } }
local STORY_TIP_COUNT = { only = { "STORY_CHAPTERS" } }

-- hooksecurefunc target on the story header's ShowTooltip (StoryHeaderMixin, applied in XML to the header,
-- questmapframe.xml:552; OnEnter calls it, lua:2784): the story tooltip's progress label and count; the story's
-- name (its Title) and the chapter names are never touched. → the number shown
function QuestMap.onStoryTooltip()
  local tip = get("storyTooltip")
  if type(tip) ~= "table" then return 0 end
  return WFJ.Labels.show(STORY_TIP, "story.tipLabel", tip.ProgressLabel, nil, STORY_TIP_LABEL)
    + WFJ.Labels.show(STORY_TIP, "story.tipCount", tip.ProgressCount, nil, STORY_TIP_COUNT)
end

-- In combat the list keeps the client's English. Every map update runs QuestLogQuests_Update, which measures the
-- rows' text, and in the same pass places the map's quest pins, a call the client protects in combat: measuring text
-- this addon wrote taints the rest of that pass, and the pins are blocked under this addon's name (ADR-058).
-- Seen in game: the map blocked at every opening in combat with the list translated, never with it left
-- alone. The list gets its Japanese back when combat ends (QuestMap.onCombatEnded).
local function inCombat()
  local f = get("inCombat")
  return type(f) == "function" and f() and true or false
end

function QuestMap.onListUpdate()
  WFJ.Render.forget(LIST)
  if inCombat() then
    WFJ.Render.updateBanner(LIST)
    return 0
  end
  local n = 0
  local story = get("storyHeader") -- the story header's progress line; its Text is the story's name
  if type(story) == "table" then
    n = n + WFJ.Labels.show(LIST, "story.progress", story.Progress, nil, STORY_PROGRESS)
  end
  local scroll = get("listScroll")
  local pool = type(scroll) == "table" and scroll.titleFramePool or nil
  local ok, err = pcall(function()
    if type(pool) == "table" and type(pool.EnumerateActive) == "function" then
      for button in pool:EnumerateActive() do
        if type(button) == "table" then
          n = n + showTitle(LIST, button.questID, button.Text)
          if type(button.TagText) == "table" then
            WFJ.Labels.show(LIST, listTagKey(button.TagText), button.TagText, nil, TAG_ONLY)
          end
        end
      end
    end
    -- the category headers (ADR-042) (QuestLogQuests_AddStandardHeaderButton → button:SetText(info.title),
    -- mainline/questmapframe.lua:2042–2046; ListHeaderVisualTemplate's title region). A header is a zone name or a
    -- QuestSort word ("Seasonal", "Epic"); only the QuestSort family is matched, so a zone name is never read as a
    -- dictionary word. A header that is no sort word is a place: while names are on it shows the place's Japanese
    -- from the name list, under the same record.
    local headers = type(scroll) == "table" and scroll.headerFramePool or nil
    if type(headers) == "table" and type(headers.EnumerateActive) == "function" then
      for header in headers:EnumerateActive() do
        if type(header) == "table" then
          local fs = header
          if type(header.GetTitleRegion) == "function" then
            local okT, title = pcall(header.GetTitleRegion, header)
            if okT and type(title) == "table" then fs = title end
          end
          local key = listHeaderKey(header)
          if WFJ.Labels.show(LIST, key, fs, nil, WFJ.Labels.families("QuestSort")) == 0 then
            WFJ.NameLabels.show(LIST, key, fs)
          end
        end
      end
    end
    -- the rows' objective lines; a complete quest's row is its completion text (GetQuestLogCompletionText), which
    -- for a quest with no counted objectives is the quest's whole objective text, shown as the tracker shows it
    -- [verified: blizzard_uipanels_game/mainline/questmapframe.lua:1889–1894, row.questID :1891]
    local objectives = type(scroll) == "table" and scroll.objectiveFramePool or nil
    if type(objectives) == "table" and type(objectives.EnumerateActive) == "function" then
      for row in objectives:EnumerateActive() do
        if type(row) == "table" then
          local key = listObjectiveKey(row)
          if QuestMap.showObjective(LIST, key, row.Text) == 0 then
            QuestMap.showQuestText(LIST, key, row.Text, row.questID)
          end
        end
      end
    end
  end)
  if not ok then error(err, 0) end
  WFJ.Render.updateBanner(LIST)
  QuestMap.showListLabels()
  return n
end

-- PLAYER_REGEN_ENABLED: a map left open through combat shows the list's Japanese again. → titles shown
function QuestMap.onCombatEnded()
  local map = get("worldMap")
  if type(map) ~= "table" or type(map.IsShown) ~= "function" or not map:IsShown() then return 0 end
  return QuestMap.onListUpdate()
end

function QuestMap.showListLabels()
  return showLabels(LIST_LABELS, { LIST_LABEL_ITEMS })
end

-- The tracker's fixed headers. "Quests" and "All Objectives" are short words another key may share, so each header
-- takes only its own key. Always-visible chrome: never released (the modifier and toggles still refresh it).
local TRACKER_LABEL_ITEMS = {
  { "ui.trackerAll", named("trackerAllHeader"), { only = { "TRACKER_ALL_OBJECTIVES" } } },
  { "ui.trackerQuests", named("questsHeader"), { only = { "TRACKER_HEADER_QUESTS" } } },
}
function QuestMap.showTrackerLabels()
  return showLabels(TRACKER_LABELS, { TRACKER_LABEL_ITEMS })
end

-- The window title: only the three words the map can be titled with (a title is never matched as free text).
local MAP_TITLE_ONLY = { only = { "MAP_AND_QUEST_LOG", "WORLD_MAP", "QUEST_LOG" } }
QuestMap.MAP_TITLE_KEYS = MAP_TITLE_ONLY.only

-- The map's title: at init, after every BorderFrame:SetTitle (Labels.title's hook) and on WorldMapFrame's OnShow.
-- → 1 | 0
function QuestMap.showMapTitle()
  local n = WFJ.Labels.title(MAP_TITLE, get("worldMapBorder"), MAP_TITLE_ONLY)
  WFJ.Render.updateBanner(MAP_TITLE)
  return n
end

-- ── tracker headers ──────────────────────────────────────────────────────────────────────────────────────────────
-- ObjectiveTrackerBlockMixin:SetHeader writes the English, measures HeaderText:GetHeight() and stores it as
-- block.height; AddObjective then adds each line's height and LayoutBlock sizes the block from block.height, the next
-- block anchored to its BOTTOM [verified: blizzard_objectivetrackerblock.lua:134–158, 161–205;
-- blizzard_objectivetrackermodule.lua:254–282, 341–354, 422–446]. block.height is never written here: the module adds
-- it into its contentsHeight (module.lua:417), which the container and Edit Mode's layout pass read, so a value this
-- addon wrote there taints that whole pass (in game: the action bars' protected SetPoint blocked, the scenario
-- tracker's aura read refused). The height the Japanese adds or removes is kept in `extra` instead and put on the
-- block's frame only: after LayoutBlock (a post-hook on the module), and at once when a refit runs after the layout
-- (the modifier, a toggle). The module's frame is sized the same way: UpdateHeight sets it from contentsHeight
-- (module.lua:223–231) and the container anchors the next module and the background to its bottom (container.lua:
-- 100–118), so a post-hook on UpdateHeight adds its blocks' extra to the frame, never to contentsHeight. contentsHeight
-- stays the English one, so a tracker near its height limit may cut a block a line early or late [in-game check: a
-- long title with the tracker near its height limit].
local headerBase = setmetatable({}, { __mode = "k" }) -- block → its header's height in the English, at SetHeader
local extra = setmetatable({}, { __mode = "k" }) -- block → { header = px, lines = { [line] = px } }
local blockRefits = setmetatable({}, { __mode = "k" })
local blocksHooked = setmetatable({}, { __mode = "k" })
local blockModule = setmetatable({}, { __mode = "k" }) -- block → the module that last laid it out
local moduleBase = setmetatable({}, { __mode = "k" }) -- module → the frame height its own UpdateHeight gave it

local function extraOf(block)
  local e = extra[block]
  if not e then return 0 end
  local total = e.header or 0
  -- a line counts only while the block holds it: Reset clears `used` to nil and FreeLine leaves parentBlock set
  -- [verified: blizzard_objectivetrackerblock.lua:39–40, 98–101]
  local held = type(block.usedLines) == "table" and block.usedLines or {}
  for line, px in pairs(e.lines) do
    if line.used and held[line.objectiveKey] == line then total = total + px end
  end
  return total
end

-- The module's frame at the client's height plus its laid-out blocks' extra.
function QuestMap.sizeModule(module)
  local base = moduleBase[module]
  if type(base) ~= "number" or type(module.SetHeight) ~= "function" then return end
  local px = 0
  for block, m in pairs(blockModule) do
    if m == module and block.used ~= false then px = px + extraOf(block) end
  end
  module:SetHeight(base + px)
end
-- post-hook on a tracker module's UpdateHeight
local function onModuleHeight(module)
  if type(module) ~= "table" then return end
  moduleBase[module] = Compat.measure(module, "GetHeight")
  QuestMap.sizeModule(module)
end

-- The block's frame at the client's height plus ours, and its module's frame with it.
function QuestMap.sizeBlock(block)
  if type(block) ~= "table" or type(block.height) ~= "number" or type(block.SetHeight) ~= "function" then return end
  if not extra[block] then return end
  local want = block.height + extraOf(block)
  local now = Compat.measure(block, "GetHeight")
  if now and math.abs(now - want) <= 0.5 then return end
  block:SetHeight(want)
  if blockModule[block] then QuestMap.sizeModule(blockModule[block]) end
end
-- post-hook on a tracker module's LayoutBlock(block)
local function onLayoutBlock(module, block)
  if type(block) == "table" then blockModule[block] = module end
  QuestMap.sizeBlock(block)
end

local function blockRefit(block)
  local fn = blockRefits[block]
  if fn then return fn end
  fn = function()
    local fs = block.HeaderText
    local h, base = Compat.measure(fs, "GetHeight"), headerBase[block]
    if type(h) ~= "number" or type(base) ~= "number" then return end
    local e = extra[block] or { lines = {} }
    extra[block] = e
    if e.header == h - base then return end
    e.header = h - base
    QuestMap.sizeBlock(block)
  end
  blockRefits[block] = fn
  return fn
end

-- hooksecurefunc target on a block's SetHeader (and the late path below): a new layout of the block starts, so the
-- height ours added is measured again. → 1 | 0
function QuestMap.onBlockHeader(block)
  if type(block) ~= "table" then return 0 end
  local fs = block.HeaderText
  headerBase[block] = Compat.measure(fs, "GetHeight")
  extra[block] = { header = 0, lines = {} }
  local n = showTitle(TRACKER, block.id, fs, blockRefit(block))
  WFJ.Render.updateBanner(TRACKER)
  return n
end

-- ── tracker objective lines ─────────────────────────────────────────────────────────────────────────────────────
-- AddObjective sets the line's text, sizes the line to the text's height and adds that height to block.height; the
-- layout then sizes the block from block.height (blizzard_objectivetrackerblock.lua:161–209). A post-hook on the
-- BLOCK's AddObjective translates the line before the layout; its refit sizes the line to the Japanese and keeps the
-- difference in the block's `extra` (block.height is never written, above), only while the line is still sized to
-- its text (an overrideHeight line is left as the client sized it).
local lineHeights = setmetatable({}, { __mode = "k" }) -- line → its text height in the English, at AddObjective
local lineSizes = setmetatable({}, { __mode = "k" }) -- line → the height this addon last gave it
local lineRefits = setmetatable({}, { __mode = "k" })
local trackerObjectiveKey = WFJ.Labels.keyer("line.")

local function lineRefit(block, line)
  local fn = lineRefits[line]
  if fn and fn.block == block then return fn.run end
  fn = { block = block }
  fn.run = function()
    local fs = line.Text
    local h, base = Compat.measure(fs, "GetHeight"), lineHeights[line]
    if type(h) ~= "number" or type(base) ~= "number" then return end
    local sized = lineSizes[line] or base
    local now = Compat.measure(line, "GetHeight")
    if not now or math.abs(now - sized) > 0.5 then return end
    -- a freed line keeps its text and our record, but it is no longer this block's
    if line.parentBlock ~= block or not line.used then return end
    if h == sized then return end
    line:SetHeight(h)
    lineSizes[line] = h
    local e = extra[block] or { lines = {} }
    extra[block] = e
    e.lines[line] = h - base
    QuestMap.sizeBlock(block)
  end
  lineRefits[line] = fn
  return fn.run
end

-- hooksecurefunc target on a block's AddObjective(objectiveKey, text, …). → 1 | 0
function QuestMap.onAddObjective(block, objectiveKey)
  local lines = type(block) == "table" and block.usedLines or nil
  local line = type(lines) == "table" and lines[objectiveKey] or nil
  if type(line) ~= "table" or type(line.Text) ~= "table" then return 0 end
  local fs = line.Text
  lineHeights[line], lineSizes[line] = Compat.measure(fs, "GetHeight"), nil
  if extra[block] then extra[block].lines[line] = nil end -- re-added: measured again from the English
  local recKey, refit = trackerObjectiveKey(line), lineRefit(block, line)
  local n = QuestMap.showObjective(TRACKER_OBJECTIVES, recKey, fs, refit)
  if n == 0 then n = QuestMap.showQuestText(TRACKER_OBJECTIVES, recKey, fs, block.id, refit) end
  WFJ.Render.updateBanner(TRACKER_OBJECTIVES)
  return n
end

-- A quest with no counted objectives shows its whole objective text as one tracker line
-- (GetQuestLogCompletionText falls back to it; blizzard_questobjectivetracker.lua:326-336): the line is that quest's
-- own text when its hash is the quest's objectives hash. → 1 | 0
function QuestMap.showQuestText(surface, recKey, fs, questID, refit)
  if type(questID) ~= "number" or not isText(fs) then return 0 end
  local en = fs:GetText()
  if type(en) ~= "string" or en == "" then return 0 end
  -- the quest's objectives English, read as the live check reads it (player words, the female variant)
  if type(WFJ.IsQuestFieldEnglish) ~= "function" or not WFJ.IsQuestFieldEnglish(questID, "objectives", en) then
    return 0
  end
  -- a list or tracker row: compact (never the missing marker inline), checked against the live English
  return WFJ.Render.show(surface, recKey, fs, en, "quests", "quest.objectives", questID,
    { refit = refit, compact = true, live = en }) and 1 or 0
end

-- ── content-tracking lines ──────────────────────────────────────────────────────────────────────────────────────
-- AdventureObjectiveTrackerMixin:ProcessTrackingEntry writes a tracked appearance / encounter / vendor block: its
-- header is the tracked thing's name (C_ContentTracking.GetTitle, never touched: no SetHeader hook here), line 1 the
-- server's objective text or CONTENT_TRACKING_RETRIEVING_INFO, line 2 CONTENT_TRACKING_LOCATION_UNAVAILABLE /
-- _ROUTE_UNAVAILABLE or OPTIONAL_QUEST_OBJECTIVE_DESCRIPTION:format(waypointText) (the waypoint text kept)
-- [verified: blizzard_adventureobjectivetracker.lua:139–180]. Each line is matched only against these four keys,
-- from the block's AddObjective post-hook (before LayoutBlock), with the quest lines' height refit. The module's
-- blocks come from its own pool (ObjectiveTrackerManager:AcquireFrame keys pools by parent, manager.lua:61–74).
QuestMap.CONTENT_TRACKING_KEYS = { "CONTENT_TRACKING_RETRIEVING_INFO", "CONTENT_TRACKING_LOCATION_UNAVAILABLE",
  "CONTENT_TRACKING_ROUTE_UNAVAILABLE", "OPTIONAL_QUEST_OBJECTIVE_DESCRIPTION" }
local CONTENT_ONLY = { only = QuestMap.CONTENT_TRACKING_KEYS }
local contentBlocksHooked = setmetatable({}, { __mode = "k" })

-- hooksecurefunc target on a content-tracking block's AddObjective(objectiveKey, text, …). → 1 | 0
function QuestMap.onContentObjective(block, objectiveKey)
  local lines = type(block) == "table" and block.usedLines or nil
  local line = type(lines) == "table" and lines[objectiveKey] or nil
  if type(line) ~= "table" or type(line.Text) ~= "table" then return 0 end
  local fs = line.Text
  lineHeights[line], lineSizes[line] = Compat.measure(fs, "GetHeight"), nil
  if extra[block] then extra[block].lines[line] = nil end -- re-added: measured again from the English
  local n = WFJ.Labels.show(TRACKER_OBJECTIVES, trackerObjectiveKey(line), fs, lineRefit(block, line), CONTENT_ONLY)
  WFJ.Render.updateBanner(TRACKER_OBJECTIVES)
  return n
end

-- hooksecurefunc target on the content-tracking module's GetBlock(id, template).
function QuestMap.onContentBlock(module, id, template)
  if type(module) ~= "table" or type(module.GetExistingBlock) ~= "function" then return end
  local block = module:GetExistingBlock(id, template)
  -- GetBlock resets the block for a new layout and a content block has no SetHeader hook: its extra starts over here
  if type(block) == "table" then extra[block] = nil end
  if type(block) ~= "table" or contentBlocksHooked[block] or type(block.AddObjective) ~= "function" then return end
  contentBlocksHooked[block] = true
  hooksecurefunc(block, "AddObjective", QuestMap.onContentObjective)
end

-- → true when the block was hooked now
local function hookBlock(block)
  if type(block) ~= "table" or blocksHooked[block] or type(block.SetHeader) ~= "function" then return false end
  blocksHooked[block] = true
  hooksecurefunc(block, "SetHeader", QuestMap.onBlockHeader)
  if type(block.AddObjective) == "function" then hooksecurefunc(block, "AddObjective", QuestMap.onAddObjective) end
  return true
end

-- hooksecurefunc target on a module's GetBlock(id, template): the block is in usedBlocks now and its SetHeader has not
-- run yet (UpdateSingle: GetBlock, then SetHeader; blizzard_questobjectivetracker.lua:297–307).
function QuestMap.onGetBlock(module, id, template)
  if type(module) ~= "table" or type(module.GetExistingBlock) ~= "function" then return end
  hookBlock(module:GetExistingBlock(id, template))
end

-- hooksecurefunc target on a quest tracker module's UpdateSingle(quest): the tracker's fixed headers, and a block not
-- hooked yet (built before we loaded, so its header was written without us) is hooked now and translated after the
-- layout; the refit corrects its height. → 1 | 0
function QuestMap.onTrackerUpdate(module, quest)
  QuestMap.showTrackerLabels() -- a cheap no-op while they are still ours
  if type(module) ~= "table" or type(quest) ~= "table" or type(quest.GetID) ~= "function" then return 0 end
  local questID = quest:GetID()
  if type(questID) ~= "number" or type(module.GetExistingBlock) ~= "function" then return 0 end
  local block = module:GetExistingBlock(questID)
  if type(block) ~= "table" or block.id ~= questID then return 0 end
  if hookBlock(block) then
    -- built before we loaded: its lines were written without us too. The header first: it starts the block's
    -- extra over, which would otherwise drop the lines' just recorded
    local n = QuestMap.onBlockHeader(block)
    if type(block.usedLines) == "table" then
      for objectiveKey in pairs(block.usedLines) do QuestMap.onAddObjective(block, objectiveKey) end
    end
    return n
  end
  return 0
end

-- ── the list title's tooltip ────────────────────────────────────────────────────────────────────────────────────
-- The title button's GameTooltip: the title, its objective lines (the client's templates), "<Click to view Quest
-- Details>" (CLICK_QUEST_DETAILS, a whole line of its own, questmapframe.lua:2288) and party lines. Walked once
-- through UI/HelpTooltip with only these keys, so the quest title and the party members' names are never read.
-- In gamepad mode the click line is "<input icon>Toggle Focus on Quest" and "<input icon>More" instead
-- (GameTooltip_AddLineWithInputIcon, questmapframe.lua:2290–2292; UIStrings `icon` form)
QuestMap.TITLE_TOOLTIP_KEYS = { "CLICK_QUEST_DETAILS", "MAP_PIN_TOGGLE_QUEST_FOCUS",
  "CONTEXT_ACTION_LABEL_MORE_ACTIONS",
  -- the gamepad line between them and the party line after them (questmapframe.lua:2291, 2297)
  "OBJECTIVES_VIEW_IN_QUESTLOG", "PARTY_QUEST_STATUS_ON" }
for _, k in ipairs(QuestMap.OBJECTIVE_KEYS) do QuestMap.TITLE_TOOLTIP_KEYS[#QuestMap.TITLE_TOOLTIP_KEYS + 1] = k end

-- Each leaderboard line is written as QUEST_DASH .. text (questmapframe.lua:2267): the dash is kept and
-- the rest goes through the objective lookup (showObjective: the objective's own text, then OBJECTIVE_KEYS), recorded
-- on the help surface under the line's own key so the tooltip's refit and release are HelpTooltip's. The money line
-- (:2284) matches nothing and stays.
local dashAdapters = setmetatable({}, { __mode = "k" })
local function dashed(fs, dash)
  local a = dashAdapters[fs]
  if not a then
    a = {}
    function a.GetText()
      local text = fs:GetText()
      if type(text) == "string" and text:sub(1, #dash) == dash then return text:sub(#dash + 1) end
      return text
    end
    function a.SetText(_, text) fs:SetText(dash .. (text or "")) end
    function a.GetFont() return fs:GetFont() end
    function a.SetFont(_, path, size, flags) return fs:SetFont(path, size, flags) end
    dashAdapters[fs] = a
  end
  return a
end

-- One tooltip line written as QUEST_DASH .. an objective (the quest log title's tooltip here; the map's quest, blob
-- and task pins through UI/MapPins: questdataprovider.lua:252–267, questblobdataprovider.lua:226,
-- gametooltip.lua:705–723): the dash kept, the rest through showObjective. → 1 | 0 (not a dash line, or no match)
function QuestMap.showDashed(surface, recKey, fs, refit)
  local dash = Compat.resolve("QUEST_DASH")
  local text = type(fs) == "table" and type(fs.GetText) == "function" and fs:GetText() or nil
  if type(text) ~= "string" or WFJ.Compat.secret(text) then return 0 end
  if type(dash) ~= "string" or dash == "" or #text <= #dash or text:sub(1, #dash) ~= dash then return 0 end
  return QuestMap.showObjective(surface, recKey, dashed(fs, dash), refit)
end

-- The EventRegistry callback (owner, button, questID). Line 1 is the quest's title (the list row's lookup); the
-- description line under it is the quest's objectives (GetQuestLogQuestText) or, once finished, its completion line
-- (questmapframe.lua:2248–2256), each shown only when it is that quest's own English. → the number of lines shown
function QuestMap.onTitleTooltip(_, button, questID)
  local help = WFJ.HelpTooltip
  -- the legend line under the title is the quest's tag ("Elite", "Dungeon"), a QuestTag row's name
  -- (QuestUtil.SetQuestLegendToTooltip, questutils.lua:604-632)
  local n = help.walkAs(nil, WFJ.Labels.familiesWith(QuestMap.TITLE_TOOLTIP_KEYS, "QuestTag"))
  local tt = Compat.get(help.SURFACE, "tooltip")
  local dash = Compat.resolve("QUEST_DASH")
  if type(tt) ~= "table" or type(tt.NumLines) ~= "function" or type(tt.GetName) ~= "function"
      or type(dash) ~= "string" or dash == "" then return n end
  local name = tt:GetName()
  n = n + showTitle(help.SURFACE, questID, Compat.resolve(name .. "TextLeft1"), help.refit)
  -- the objectives English as the client wrote it into the tooltip (GetQuestLogQuestText for the row's log index):
  -- numbers filled in, so compared whole, as the details pane compares its own line
  local questText, objectives = get("questText"), nil
  if type(questText) == "function" and type(button) == "table" and type(button.questLogIndex) == "number" then
    objectives = select(2, questText(button.questLogIndex))
  end
  for i = 2, tt:NumLines() or 0 do
    local fs = Compat.resolve(name .. "TextLeft" .. i)
    local text = type(fs) == "table" and type(fs.GetText) == "function" and fs:GetText() or nil
    local rec = WFJ.SurfaceState.get(help.SURFACE, "L" .. i)
    -- blank, or already shown (and counted) by the walk: the click line, also while the reveal key shows its English
    local skip = type(text) ~= "string" or text:match("^%s*$")
      or (rec and rec.fs == fs and (rec.applied == text or (rec.applied == nil and rec.en == text)))
    if not skip and #text > #dash and text:sub(1, #dash) == dash then
      n = n + QuestMap.showDashed(help.SURFACE, "L" .. i, fs, help.refit)
    elseif not skip then
      local shown = QuestMap.showObjective(help.SURFACE, "L" .. i, fs, help.refit)
      if shown == 0 and type(questID) == "number" and text == objectives then
        WFJ.Render.show(help.SURFACE, "L" .. i, fs, text, "quests", "quest.objectives", questID,
          { refit = help.refit, live = text, compact = true })
        shown = 1
      end
      n = n + shown
    end
  end
  return n
end

-- ── release / init ───────────────────────────────────────────────────────────────────────────────────────────────

function QuestMap.releaseDetails()
  return WFJ.Render.release(INFO) + WFJ.Render.release(SURFACE) + WFJ.Render.release(ITEMS)
end
function QuestMap.releasePopup() return WFJ.Render.release(POPUP_INFO) + WFJ.Render.release(POPUP) end
function QuestMap.releaseList() return WFJ.Render.release(LIST) + WFJ.Render.release(LIST_LABELS) end
function QuestMap.releaseMapTitle() return WFJ.Render.release(MAP_TITLE) end

local trackersHooked = setmetatable({}, { __mode = "k" })

-- The tracker modules live in Blizzard_ObjectiveTracker; they are hooked once that addon is present. → the number
-- hooked now
function QuestMap.hookTrackers()
  local n = 0
  for _, key in ipairs({ "questTracker", "campaignTracker", "adventureTracker", "trackerFrame", "trackerAllHeader",
    "questsHeader" }) do
    Compat.declare(SURFACE, key, CANDIDATES[key]) -- re-resolve: the addon may have loaded after the first lookup
  end
  local function hookMethod(key, method, fn)
    local t = get(key)
    local done = type(t) == "table" and trackersHooked[t] or nil
    if type(t) ~= "table" or type(t[method]) ~= "function" or (done and done[method]) then return end
    done = done or {}
    done[method] = true
    trackersHooked[t] = done
    hooksecurefunc(t, method, fn)
    n = n + 1
  end
  hookMethod("questTracker", "GetBlock", QuestMap.onGetBlock)
  hookMethod("campaignTracker", "GetBlock", QuestMap.onGetBlock)
  hookMethod("questTracker", "UpdateSingle", QuestMap.onTrackerUpdate)
  hookMethod("campaignTracker", "UpdateSingle", QuestMap.onTrackerUpdate)
  hookMethod("adventureTracker", "GetBlock", QuestMap.onContentBlock)
  for _, key in ipairs({ "questTracker", "campaignTracker", "adventureTracker" }) do
    hookMethod(key, "LayoutBlock", onLayoutBlock) -- the block's frame takes the height the Japanese adds
    hookMethod(key, "UpdateHeight", onModuleHeight) -- and so does the module's frame
  end
  -- the headers' writers, called by method on the instance (a later Init / SetHeader); both already ran once for a
  -- tracker loaded before us, so the headers are shown now too
  hookMethod("trackerFrame", "Init", QuestMap.showTrackerLabels)
  hookMethod("questTracker", "SetHeader", QuestMap.showTrackerLabels)
  QuestMap.showTrackerLabels()
  return n
end

local hooked = false

-- The details pane's markers go right of its back button, one per line, the one free spot at the top: inline, the
-- message pushed the description down and read as part of it. The popup pane has no back button and keeps them
-- inline. → true when the banner was made
QuestMap.BANNER_GAP, QuestMap.BANNER_WIDTH = 8, 200
function QuestMap.makeBanner()
  local back = get("backButton")
  if QuestMap.banner or type(back) ~= "table" or type(back.GetParent) ~= "function"
      or type(back:GetParent()) ~= "table" then
    return false
  end
  QuestMap.banner, QuestMap.bannerFrame =
    WFJ.Render.createBannerBeside(back, QuestMap.BANNER_GAP, QuestMap.BANNER_WIDTH)
  WFJ.Render.setBanner(SURFACE, QuestMap.banner)
  WFJ.Render.setBanner(INFO, QuestMap.banner)
  return true
end

-- Called by Main after Compat.init. Declares the candidates and hooks the writers that resolve.
function QuestMap.init()
  for key, names in pairs(CANDIDATES) do Compat.declare(SURFACE, key, names) end
  if hooked then return false end
  hooked = true
  WFJ.Labels.forbidNames(QuestMap.NEVER_TOUCH)
  -- The waypoint buttons' one-line tooltips go through UI/HelpTooltip, each owner taking only its own key.
  local help = WFJ.HelpTooltip
  if type(help) == "table" and type(help.register) == "function" then
    help.register(get("destinationButton"), { only = { "QUEST_WAYPOINT_FINAL" } })
    help.register(get("waypointButton"), { only = { "QUEST_WAYPOINT_ROUTE" } })
    help.register(get("eventsTab"), { only = { "EVENT_SCHEDULER_FRAME_LABEL" } })
  end
  local storyHeader = get("storyHeader")
  if type(storyHeader) == "table" and type(storyHeader.ShowTooltip) == "function" then
    hooksecurefunc(storyHeader, "ShowTooltip", QuestMap.onStoryTooltip)
  end
  if type(get("detailsButtons")) == "function" then
    hooksecurefunc("QuestMapFrame_UpdateQuestDetailsButtons", QuestMap.onButtons)
  end
  if type(get("listUpdate")) == "function" then hooksecurefunc("QuestLogQuests_Update", QuestMap.onListUpdate) end
  local registry = get("eventRegistry")
  if type(get("listUpdate")) == "function" and type(registry) == "table"
      and type(registry.RegisterCallback) == "function" then
    registry:RegisterCallback("QuestMapLogTitleButton.OnEnter", QuestMap.onTitleTooltip, QuestMap)
  end
  QuestMap.makeBanner()
  hookScript("details", "OnHide", QuestMap.releaseDetails)
  hookScript("popup", "OnHide", QuestMap.releasePopup)
  hookScript("mapFrame", "OnHide", QuestMap.releaseList)
  -- the window title: Blizzard_WorldMap loads at login, so there is no load-on-demand wait
  hookScript("worldMap", "OnShow", QuestMap.showMapTitle)
  hookScript("worldMap", "OnHide", QuestMap.releaseMapTitle)
  QuestMap.showMapTitle()
  local LOD = WFJ.LoadOnDemand
  if type(LOD) == "table" and type(LOD.when) == "function" then
    LOD.when("Blizzard_ObjectiveTracker", QuestMap.hookTrackers)
  else
    QuestMap.hookTrackers()
  end
  return true
end
