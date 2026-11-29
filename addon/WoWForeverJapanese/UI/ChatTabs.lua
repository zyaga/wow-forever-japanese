-- UI/ChatTabs.lua: the chat frame's own hover texts on Forever (surface "chattabs", area "ui", ADR-016):
-- the help tooltips of a chat window's tab and of the chat channels button, and the edit box's header. Chat
-- lines are not this module's (not a window's text); the edit box's own text is never touched.
--   A tab's OnEnter (blizzard_chatframebase/mainline/floatingchatframe.xml:357–372) builds
--     GameTooltip_SetTitle(format(CHAT_TAB_NAME, <the tab's text>)) ("%s Tab" around the window's name, which is
--     kept as written) and CHAT_TAB_RIGHT_CLICK. Tabs are ChatFrame<N>Tab; temporary whisper windows add more
--     (FCF_OpenTemporaryWindow, mainline/floatingchatframe.lua:881), so the tabs are registered again after it.
--   ChatFrameChannelButton (blizzard_chatframe/mainline/floatingchatframevoicechat.xml:4) shows
--     MicroButtonTooltipText(CHAT_CHANNELS, "TOGGLECHATTAB") through PropertyBindingMixin:SetTooltip →
--     GameTooltip_SetTitle (mainline/channelframebuttonmixin.lua:27–29; blizzard_sharedxml/
--     propertybindingmixin.lua:126–135): the word with its key binding, the `binding` label form.
--   The docked-tabs overflow list: FCFDockOverflowList_Update(list, dock) (global, mainline/floatingchatframe.lua:
--     2671–2675; floatingchatframe.xml:702) writes list.numTabs with CHAT_WINDOWS_COUNT ("%d Chat Windows"). The
--     list's buttons are chat windows' names: never touched.
--   the edit box header ("Say:", "Tell <name>:"). ChatFrameEditBoxMixin:UpdateHeader writes it:
--     header:SetText(_G["CHAT_"..type.."_SEND"]) or SetFormattedText(CHAT_WHISPER_SEND, target), then sizes it
--     (width 0, capped at half the box with the ": " suffix shown) and insets the typed text by its width
--     (blizzard_chatframebase/shared/chatframeeditbox.lua:626–728; mainline/chatframeeditboxoverrides.lua:5–18 for the
--     language header). A post-hook on each edit box's UpdateHeader shows the header in Japanese and sizes it again
--     the client's way, so the typed text starts after the Japanese; Alt re-sizes it for the English. A whisper
--     target's name is kept (a `text` argument). ChatFrame<N>EditBox; temporary whisper windows add more.
-- The rest is help tooltips: owners are registered with WFJ.HelpTooltip, each restricted to its own keys.
-- Never touched: a tab's own text (a chat window's name is the player's: "General", "Combat Log" or a rename).
local _, WFJ = ...
local ChatTabs = {}
WFJ.ChatTabs = ChatTabs

local SURFACE = "chattabs"
ChatTabs.SURFACE = SURFACE
local Compat = WFJ.Compat

ChatTabs.NEVER_TOUCH = {}
local MAX_TABS = 40 -- ten docked windows plus temporary whisper windows; the walk stops at the first missing frame
for i = 1, 10 do ChatTabs.NEVER_TOUCH[i] = "ChatFrame" .. i .. "Tab" end

local CANDIDATES = {
  firstTab = { "ChatFrame1Tab" }, channelButton = { "ChatFrameChannelButton" },
  openTemporary = { "FCF_OpenTemporaryWindow" }, overflowUpdate = { "FCFDockOverflowList_Update" },
}

local TAB = { only = { "CHAT_TAB_NAME", "CHAT_TAB_RIGHT_CLICK" } }
local CHANNELS = { only = { "CHAT_CHANNELS" } }
local COUNT = { only = { "CHAT_WINDOWS_COUNT" } }
local HEADER = { only = { "CHAT_SAY_SEND", "CHAT_YELL_SEND", "CHAT_PARTY_SEND", "CHAT_RAID_SEND",
  "CHAT_RAID_WARNING_SEND", "CHAT_INSTANCE_CHAT_SEND", "CHAT_GUILD_SEND", "CHAT_OFFICER_SEND", "CHAT_WHISPER_SEND",
  "CHAT_BN_WHISPER_SEND" } }
ChatTabs.HEADER_KEYS = HEADER.only
-- the newcomer chat hint under the box (ChatFrameEditBoxMixin:UpdateNewcomerEditBoxHint,
-- mainline/chatframeeditboxoverrides.lua:33–45), the slash command kept
local HINT = { only = { "NPEV2_CHAT_HELP_HINT_HERE", "NPEV2_CHAT_HELP_HINT_DIFFERENT" } }

-- hooksecurefunc target (<edit box>:UpdateNewcomerEditBoxHint). → 1 | 0
function ChatTabs.onNewcomerHint(box)
  if type(box) ~= "table" or type(box.GetName) ~= "function" then return 0 end
  local name = box:GetName()
  if type(name) ~= "string" then return 0 end -- records are keyed by the box's name; an unnamed box has none
  return WFJ.Labels.show(SURFACE, "hint." .. name, box.NewcomerHint, nil, HINT)
end
local HEADER_PAD, HEADER_RIGHT = 15, 13 -- the client's insets (chatframeeditbox.lua:727)

local function get(key) return Compat.get(SURFACE, key) end

-- hooksecurefunc target (FCF_OpenTemporaryWindow), and the first pass. → the number of tabs registered.
function ChatTabs.registerTabs()
  local n = 0
  for i = 1, MAX_TABS do
    local tab = Compat.resolve("ChatFrame" .. i .. "Tab")
    if type(tab) ~= "table" then break end
    WFJ.HelpTooltip.register(tab, TAB)
    WFJ.Labels.forbid(tab) -- the tab's text is a window's name
    n = n + 1
  end
  return n
end

-- The typed text's start, moved by the header's change in width only: the client has just laid the English header
-- out and set the inset (chatframeeditbox.lua:653, 713–727), so `bases` keeps that inset and the English's width,
-- and our Japanese moves it by the difference, which keeps whatever else the client added to the inset. A capped
-- header (the suffix shown) keeps the client's inset: its width is fixed at half the box. English back on the
-- header gives the client's inset.
local bases = setmetatable({}, { __mode = "k" }) -- box → { left, text, width } as the client left it

local function fitHeader(box)
  local base = bases[box]
  local header = Compat.resolve(box:GetName() .. "Header")
  if not base or type(header) ~= "table" or type(box.SetTextInsets) ~= "function" then return end
  local suffix = Compat.resolve(box:GetName() .. "HeaderSuffix")
  local left = base.left
  local text = header:GetText()
  if Compat.secret(text) then return end -- the client's inset stays: a secret is neither compared nor measured
  if text ~= base.text and not (type(suffix) == "table" and suffix:IsShown()) then
    local width = Compat.measure(header, "GetStringWidth")
    if not width then return end
    left = math.max(HEADER_PAD, base.left + width - base.width)
  end
  box:SetTextInsets(left, HEADER_RIGHT, 0, 0)
end

local refits = setmetatable({}, { __mode = "k" })

-- hooksecurefunc target (<edit box>:UpdateHeader). → 1 | 0
function ChatTabs.onHeader(box)
  if type(box) ~= "table" or type(box.GetName) ~= "function" then return 0 end
  local header = Compat.resolve(box:GetName() .. "Header")
  if type(header) ~= "table" then return 0 end
  local refit = refits[box]
  if not refit then
    refit = function() fitHeader(box) end
    refits[box] = refit
  end
  if type(box.GetTextInsets) == "function" then
    local left, text, width = (box:GetTextInsets()), header:GetText(), Compat.measure(header, "GetStringWidth")
    -- a header the client wrote with a secret (a name it hides in combat) is neither kept nor measured later
    if Compat.secret(left) or Compat.secret(text) or width == nil then
      bases[box] = nil
    else
      bases[box] = { left = left, text = text, width = width }
    end
  end
  local n = WFJ.Labels.show(SURFACE, "header." .. box:GetName(), header, refit, HEADER)
  if n > 0 then fitHeader(box) end
  return n
end

local headerHooked = setmetatable({}, { __mode = "k" })

-- Each chat window's edit box, once. → the number hooked now
function ChatTabs.registerEditBoxes()
  local n = 0
  for i = 1, MAX_TABS do
    local box = Compat.resolve("ChatFrame" .. i .. "EditBox")
    if type(box) ~= "table" then break end
    if not headerHooked[box] and type(box.UpdateHeader) == "function" then
      headerHooked[box] = true
      hooksecurefunc(box, "UpdateHeader", ChatTabs.onHeader)
      WFJ.Diag.watch(box, "UpdateHeader", WFJ.Diag.nameOf(box))
      if type(box.UpdateNewcomerEditBoxHint) == "function" then
        hooksecurefunc(box, "UpdateNewcomerEditBoxHint", ChatTabs.onNewcomerHint)
      end
      n = n + 1
    end
  end
  return n
end

-- hooksecurefunc target (FCFDockOverflowList_Update). → 1 | 0
function ChatTabs.onOverflow(list)
  local count = type(list) == "table" and list.numTabs or nil
  if type(count) ~= "table" then return 0 end
  return WFJ.Labels.show(SURFACE, "overflowCount", count, nil, COUNT)
end

local hooked = false

-- Called by Main after Compat.init, HelpTooltip.init and ButtonText.init.
function ChatTabs.init()
  for key, names in pairs(CANDIDATES) do Compat.declare(SURFACE, key, names) end
  if hooked or type(get("firstTab")) ~= "table" then return false end
  hooked = true
  ChatTabs.registerTabs()
  ChatTabs.registerEditBoxes()
  if type(get("openTemporary")) == "function" then
    hooksecurefunc("FCF_OpenTemporaryWindow", function() ChatTabs.registerTabs(); ChatTabs.registerEditBoxes() end)
  end
  if type(get("overflowUpdate")) == "function" then
    hooksecurefunc("FCFDockOverflowList_Update", ChatTabs.onOverflow)
  end
  local button = get("channelButton")
  if type(button) == "table" then WFJ.HelpTooltip.register(button, CHANNELS) end
  return true
end
