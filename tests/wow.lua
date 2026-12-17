local W = { log = {}, invites = {}, kicks = {}, accepts = 0, casts = {}, timers = {},
  frames = {}, roster = {}, known = {}, runes = 10, clock = 1000, castingInfo = nil,
  tradeNpc = nil, targetMoney = 0, playerMoney = 0, playerItems = {}, merchant = {},
  gold = 1000000, hidden = {}, channels = {}, far = {}, zone = "Shattrath City", map = 111, mapOf = {}, mapInfo = {} }

local function obj(name)
  local o = { _attr = {}, _scripts = {}, _events = {}, _text = "", _shown = true, _name = name }
  return setmetatable(o, { __index = function(t, k)
    local m = rawget(W.methods, k)
    if m then return m end
    return function() end
  end })
end

W.methods = {
  SetScript = function(self, k, fn) self._scripts[k] = fn end,
  HookScript = function(self, k, fn) self._scripts[k] = fn end,
  GetScript = function(self, k) return self._scripts[k] end,
  SetAttribute = function(self, k, v) self._attr[k] = v end,
  GetAttribute = function(self, k) return self._attr[k] end,
  RegisterEvent = function(self, e) self._events[e] = true end,
  RegisterUnitEvent = function(self, e) self._events[e] = true end,
  CreateFontString = function()
    local fs = obj()
    W.fontStrings = W.fontStrings or {}
    W.fontStrings[#W.fontStrings + 1] = fs
    return fs
  end,
  SetText = function(self, t) self._text = t end,
  GetText = function(self) return self._text end,
  IsShown = function(self) return self._shown end,
  SetShown = function(self, v) self._shown = v end,
  Hide = function(self) self._shown = false end,
  Show = function(self) self._shown = true end,
  GetHighlightTexture = function() return obj() end,
  CreateTexture = function() return obj() end,
  SetTexture = function(self, tex) self._tex = tex end,
  GetTexture = function(self) return self._tex end,
  GetPoint = function() return "CENTER", nil, "CENTER", 0, 0 end,
  SetBackdrop = function(self)
    if rawget(self, "_backdrop") == false then error("SetBackdrop on a frame made without BackdropTemplate", 2) end
  end,
  SetBackdropColor = function(self, r, g, b)
    if rawget(self, "_backdrop") == false then error("SetBackdropColor on a frame made without BackdropTemplate", 2) end
    self._color = { r, g, b }
  end,
  SetTextColor = function(self, r, g, b, a) self._textColor = { r, g, b, a } end,
  SetHeight = function(self, h) self._height = h end,
}

local G = _G
G.time = function() return W.clock end
G.date = os.date
G.GetMoney = function() return W.gold end
G.GetRealZoneText = function() return W.zone end
G.C_Map = {
  GetBestMapForUnit = function(unit)
    if unit == "player" then return W.map end
    return W.mapOf[G.GetUnitName(unit)] or W.map
  end,
  GetMapInfo = function(id) return W.mapInfo[id] or { mapType = 3 } end,
}
G.UnitIsVisible = function(unit) return not W.hidden[G.GetUnitName(unit)] end
G.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
G.unpack = table.unpack
G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) W.log[#W.log + 1] = { "PRINT", m } end }
G.UIParent = obj("UIParent")
G.WorldFrame = obj("WorldFrame")
G.InitiateTrade = function(unit)
  W.tradesOpened = W.tradesOpened or {}
  local i = tonumber((unit or ""):match("^party(%d)$"))
  table.insert(W.tradesOpened, unit == "target" and W.target or i and W.roster[i] or nil)
end
G.TradeFrameTradeButton = obj("TradeFrameTradeButton")
function W.acceptInTradeWindow()
  local f = G.TradeFrameTradeButton._scripts.OnClick
  if f then f(G.TradeFrameTradeButton, "LeftButton") end
end
G.Settings = {
  RegisterCanvasLayoutCategory = function(frame, name)
    return { frame = frame, name = name, GetID = function() return name end }
  end,
  RegisterAddOnCategory = function(cat) W.settingsCategory = cat end,
  OpenToCategory = function(id)
    W.openedCategory = id
    local f = W.settingsCategory.frame
    f:Show()
    local onShow = f._scripts.OnShow
    if onShow then onShow(f) end
  end,
}
G.SlashCmdList = {}
W.tooltip = {}
G.GameTooltip = {
  SetOwner = function() W.tooltip = {} end,
  SetText = function(_, t) W.tooltip = { t } end,
  AddLine = function(_, t) W.tooltip[#W.tooltip + 1] = t end,
  Show = function() end,
  Hide = function() W.tooltip = {} end,
}

G.CreateFrame = function(_, name, _, template)
  local f = obj(name)
  f._backdrop = template ~= nil and template:find("BackdropTemplate", 1, true) ~= nil
  W.frames[#W.frames + 1] = f
  if name then G[name] = f end
  return f
end

-- W.forever: WoW Forever names are "First-Last". Chat and the party list give the whole name,
-- shown as "First Last", but UnitName gives only "First" (seen in a real /pd log: trade with
-- "Dorna" from customer "Dorna Vell"). Every unit and chat line carries a GUID.
W.me = "Mage"
W.guidOf = {}
local function guid(full)
  if not full then return nil end
  W.guidOf[full] = W.guidOf[full] or ("Player-1-" .. full)
  return W.guidOf[full]
end
local function unitFull(unit)
  if unit == "player" then return W.me end
  if unit == "target" then return W.target end
  if unit == "NPC" then return W.tradeNpc end
  local i = tonumber((unit or ""):match("party(%d)"))
  return i and W.roster[i]
end
G.UnitGUID = function(unit) return guid(unitFull(unit)) end
function W.chat(event, msg, sender)
  W.fire(event, msg, sender, "", "", "", "", 0, 0, "", 0, 0, guid(sender))
end

G.Ambiguate = function(name, ctx)
  if W.forever then return (name:gsub("-", " ")) end
  local n, realm = name:match("^([^-]+)-(.+)$")
  if not n then return name end
  if ctx == "short" or realm == "Home" then return n end
  return name
end

G.UnitName = function(unit)
  if W.forever then
    local full = unitFull(unit)
    return full and full:match("^[^-]+"), nil
  end
  if unit == "player" then return W.me, nil end
  if (unit or ""):match("^party%d") then
    local full = unitFull(unit)
    if not full then return nil end
    local n, r = full:match("^([^-]+)-?(.*)$")
    return n, r ~= "" and r or nil
  end
  if unit == "target" then return W.target and W.target:match("^[^-]+"), nil end
  if unit == "NPC" then
    local n, r = (W.tradeNpc or ""):match("^([^-]+)-?(.*)$")
    return n, r
  end
end
G.GetUnitName = function(unit)
  local i = tonumber(unit:match("party(%d)"))
  return i and W.roster[i]
end
G.GetNumSubgroupMembers = function() return #W.roster end
G.IsInGroup = function() return #W.roster > 0 end
G.IsInRaid = function() return false end
G.UnitIsGroupLeader = function() return true end
G.InCombatLockdown = function() return false end
G.UnitCastingInfo = function() return W.castingInfo end
G.GetCVarBool = function() return true end
G.IsPlayerSpell = function(id) return W.known[id] == true end
G.GetBindingKey = function() return nil end
G.GetBindingText = function(k) return k end

G.C_PartyInfo = { InviteUnit = function(n) W.invites[#W.invites + 1] = n end }
G.ERR_DECLINE_GROUP_S = "%s declines your group invitation."
G.ERR_ALREADY_IN_GROUP_S = "%s is already in a group."
W.declined = 0
G.DeclineGroup = function() W.declined = W.declined + 1 end
G.StaticPopup_Hide = function() end
G.StaticPopupDialogs = {
  FOREVER_RMT_TRADE_WARNING = { text = "Buying or selling gold for real money is against the rules. Accept this trade?" },
  PARTY_INVITE = { text = "%s invites you to a group." },
}
W.popups, W.popupsAccepted = {}, {}
G.hooksecurefunc = function(name, fn)
  local orig = G[name]
  G[name] = function(...) local r = orig(...) fn(...) return r end
end
G.StaticPopup_Show = function(which)
  local d = obj("StaticPopup_" .. which)
  d.which = which
  d.button1 = obj()
  d.button1.locked = W.popupLocked == true
  d.button1.IsEnabled = function(self) return not self.locked end
  d.button1.Click = function(self)
    if self.locked then return end
    W.popupsAccepted[#W.popupsAccepted + 1] = which
    W.popups[which] = nil
  end
  W.popups[which] = d
  return d
end
G.StaticPopup_FindVisible = function(which) return W.popups[which] end
G.GetMouseFocus = function() return W.mouseOver end
function W.frameChain(...)
  local parent
  for i = select("#", ...), 1, -1 do
    local f = obj((select(i, ...)))
    f.GetName = function(self) return self._name end
    local p = parent
    f.GetParent = function() return p end
    parent = f
  end
  return parent
end
function W.clickInvite(i)
  local b = G["PortalDeskTrade" .. i]
  if not b._shown or b.fs._text ~= "Invite" then return false end
  b._scripts.PreClick(b, "LeftButton", true)
  b._scripts.PostClick(b, "LeftButton", true)
  W.flush()
  return true
end
G.UninviteUnit = function(n) W.kicks[#W.kicks + 1] = n end
G.GetChannelName = function(i)
  local name = W.channels[i]
  if name then return i, name end
  return 0
end
G.CheckInteractDistance = function(unit) return not W.far[G.GetUnitName(unit)] end
G.GetSpellTexture = function(id) return "icon-" .. id end
G.SendChatMessage = function(msg, chan, _, target)
  W.log[#W.log + 1] = { chan, msg, target }
  if chan == "YELL" and W.yellEcho then
    if W.forever then W.chat("CHAT_MSG_YELL", msg, W.me) else W.fire("CHAT_MSG_YELL", msg, "Mage-Home") end
  end
end
G.C_Timer = {
  After = function(_, fn) W.timers[#W.timers + 1] = fn end,
  NewTicker = function(_, fn) W.ticker = fn end,
}
G.C_Item = { GetItemCount = function(id) return id == 17032 and W.runes or 0 end }

G.GetTargetTradeMoney = function() return W.targetMoney end
G.GetPlayerTradeMoney = function() return W.playerMoney end
G.GetTradePlayerItemInfo = function(i) return W.playerItems[i] end
G.AcceptTrade = function()
  W.accepts = W.accepts + 1
  if W.rmtOnAccept then G.StaticPopup_Show(W.rmtOnAccept) end
end

G.GetMerchantNumItems = function() return #W.merchant end
G.GetMerchantItemID = function(i) return W.merchant[i].id end
G.GetMerchantItemInfo = function(i)
  local m = W.merchant[i]
  return "item", nil, m.price, m.stack
end

function W.load(dir)
  local ns = {}
  for _, file in ipairs({ "Destinations.lua", "Match.lua", "Logic.lua", "Core.lua", "UI.lua", "Options.lua" }) do
    assert(loadfile(dir .. "/" .. file))("PortalDesk", ns)
  end
  W.ns = ns
  for _, f in ipairs(W.frames) do
    if f._scripts.OnEvent then W.core = f end
  end
  return ns
end

function W.fire(event, ...)
  W.core._scripts.OnEvent(W.core, event, ...)
end

function W.flush()
  local t = W.timers
  W.timers = {}
  for _, fn in ipairs(t) do fn() end
end

function W.press()
  local b = G.PortalDeskActionButton
  b._scripts.PreClick(b, "LeftButton", true)
  if b._attr.type == "spell" then W.casts[#W.casts + 1] = b._attr.spell end
  b._scripts.PreClick(b, "LeftButton", false)
  W.flush()
end

function W.trade(name, amount, completes)
  W.tradeNpc = name
  W.fire("TRADE_SHOW")
  W.targetMoney = amount
  W.fire("TRADE_MONEY_CHANGED")
  W.fire("TRADE_ACCEPT_UPDATE", 0, 1)
  if completes ~= false then
    W.fire("TRADE_ACCEPT_UPDATE", 1, 1)
    W.gold = W.gold + amount
  end
  W.targetMoney = 0
  W.fire("TRADE_CLOSED")
  W.fire("TRADE_CLOSED")
  W.flush()
end

function W.tick() W.ticker() end

function W.click(name)
  local b = G[name]
  if b._shown and b._attr.type == "spell" then W.casts[#W.casts + 1] = b._attr.spell end
end

function W.printed(pattern)
  for _, l in ipairs(W.log) do
    if l[1] == "PRINT" and l[2]:find(pattern, 1, true) then return true end
  end
  return false
end

function W.keypress()
  for _, f in ipairs(W.frames) do
    if f._scripts.OnKeyDown then f._scripts.OnKeyDown(f, "W") end
  end
end
function W.worldClick() G.WorldFrame._scripts.OnMouseDown(G.WorldFrame) end

function W.clickTrade(i)
  local b = G["PortalDeskTrade" .. i]
  if not b._shown then return false end
  b._scripts.PreClick(b, "LeftButton", true)
  if b._attr.type == "target" then W.target = b._attr.unit end
  b._scripts.PostClick(b, "LeftButton", true)
  W.flush()
  return true
end

function W.action() return W.ns.CurrentAction() end

function W.said(chan, pattern)
  for _, l in ipairs(W.log) do
    if l[1] == chan and l[2]:find(pattern) then return true end
  end
  return false
end

return W
