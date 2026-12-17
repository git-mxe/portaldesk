local _, ns = ...

local W, H = 400, 520
local ROW_H = 24
local LIST_ROWS = 6

local S
local win, winContent, tabs, panels, current = nil, nil, {}, {}, "general"

local function db() return ns.db end

local function label(parent, s, font)
  local fs = S.text(parent, font or "GameFontHighlightSmall")
  fs:SetText(s)
  return fs
end

local function heading(parent, s, y, note)
  local h = label(parent, s, "GameFontNormal")
  h:SetPoint("TOPLEFT", S.PAD, y)
  h:SetTextColor(1, 1, 1, 1)
  if note then
    local n = label(parent, note, "GameFontDisableSmall")
    n:SetPoint("TOPLEFT", S.PAD, y - 16)
    n:SetPoint("RIGHT", parent, "RIGHT", -S.PAD, 0)
    n:SetWordWrap(true)
    n:SetJustifyH("LEFT")
  end
  return h
end

local function setToggle(b, on)
  b.on = on
  b.fs:SetText(on and "On" or "Off")
  if on then S.tint(b, S.GREEN, 0.55) b.fs:SetTextColor(1, 1, 1, 1)
  else S.paint(b, S.RAISED) b.fs:SetTextColor(1, 1, 1, 0.6) end
end

-- a labelled On/Off switch; get and set read and write the saved setting
local function toggle(parent, name, y, s, tip, get, set)
  local l = label(parent, s)
  l:SetPoint("TOPLEFT", S.PAD, y - 4)
  l:SetPoint("RIGHT", parent, "RIGHT", -S.PAD - 52, 0)
  local b = S.chip(parent, name)
  b:SetSize(44, S.CHIP_H + 2)
  b:SetPoint("TOPRIGHT", -S.PAD, y)
  S.hover(b, 0.12)
  b.tip = tip
  b:SetScript("OnEnter", S.showTip)
  b:SetScript("OnLeave", S.hideTip)
  b:SetScript("OnClick", function(self) set(not self.on) ns.RefreshOptions() end)
  b.sync = function() setToggle(b, get() and true or false) end
  return b
end

local function input(parent, name, width, onCommit)
  local e = CreateFrame("EditBox", name, parent, "BackdropTemplate")
  S.flat(e, S.CARD)
  e:SetSize(width, S.CHIP_H + 4)
  e:SetAutoFocus(false)
  e:SetFontObject(GameFontHighlightSmall)
  e:SetTextInsets(6, 6, 0, 0)
  e:SetScript("OnEscapePressed", function(self) self:ClearFocus() ns.RefreshOptions() end)
  e:SetScript("OnEnterPressed", function(self)
    onCommit(self:GetText() or "")
    self:ClearFocus()
    ns.RefreshOptions()
  end)
  e:SetScript("OnEditFocusGained", function(self) S.paint(self, S.CARD, S.VIOLET) end)
  e:SetScript("OnEditFocusLost", function(self) S.paint(self, S.CARD) end)
  return e
end

local function smallButton(parent, name, s, tone, onClick)
  local b = S.chip(parent, name)
  b:SetSize(S.fit(b.fs, { s }, 16), S.CHIP_H + 4)
  b.fs:SetText(s)
  S.tint(b, tone, 0.35)
  b.fs:SetTextColor(1, 1, 1, 1)
  S.hover(b, 0.12)
  b:SetScript("OnClick", onClick)
  return b
end

local function panel(key)
  local p = CreateFrame("Frame", nil, winContent)
  p:SetPoint("TOPLEFT", 0, -62)
  p:SetPoint("BOTTOMRIGHT", 0, 0)
  panels[key] = p
  return p
end

-- General -------------------------------------------------------------------

local function buildGeneral()
  local p = panel("general")
  local y = -4
  local function slash(cmd) return function(v) SlashCmdList.PORTALDESK(cmd .. " " .. v) end end

  heading(p, "Shop", y)
  y = y - 24
  local priceL = label(p, "Price per portal (e.g. 50s or 1g 20s)")
  priceL:SetPoint("TOPLEFT", S.PAD, y - 4)
  p.price = input(p, "PortalDeskOptPrice", 90, slash("price"))
  p.price:SetPoint("TOPRIGHT", -S.PAD, y)
  y = y - ROW_H - 4

  heading(p, "Listen for portal requests in", y)
  y = y - 24
  p.toggles = {}
  local function listen(key, s, tip)
    local t = toggle(p, "PortalDeskOptListen_" .. key, y, s, tip,
      function() return db().listen[key] end, function(v) db().listen[key] = v end)
    p.toggles[#p.toggles + 1] = t
    y = y - ROW_H
  end
  listen("whisper", "Whispers", "People who whisper you about a portal get invited.")
  listen("say", "/say and /yell nearby", "People asking for a portal in /say or /yell near you.")
  listen("channel", "Trade and General chat", "People asking for a portal in city channels like Trade (/2).")
  y = y - 4

  heading(p, "Adverts", y)
  y = y - 24
  p.toggles[#p.toggles + 1] = toggle(p, "PortalDeskOptAutoAd", y, "Remind me to advertise on a timer",
    "While the shop is open, the advert button lights up every few minutes. Your next click or key press sends it.",
    function() return db().autoAd end, function(v) db().autoAd = v end)
  y = y - ROW_H
  local everyL = label(p, "Advert every (seconds, at least 60)")
  everyL:SetPoint("TOPLEFT", S.PAD, y - 4)
  p.adEvery = input(p, "PortalDeskOptAdEvery", 60, slash("adevery"))
  p.adEvery:SetPoint("TOPRIGHT", -S.PAD, y)
  y = y - ROW_H
  p.toggles[#p.toggles + 1] = toggle(p, "PortalDeskOptAdTrade", y, "Also post adverts in Trade chat (/2)",
    "Only in cities, and at most as often as the next setting.",
    function() return db().adTrade ~= false end, function(v) db().adTrade = v end)
  y = y - ROW_H
  local tradeL = label(p, "Trade chat at most every (seconds)")
  tradeL:SetPoint("TOPLEFT", S.PAD, y - 4)
  p.tradeEvery = input(p, "PortalDeskOptTradeEvery", 60, slash("trade"))
  p.tradeEvery:SetPoint("TOPRIGHT", -S.PAD, y)
  y = y - ROW_H
  local textL = label(p, "Advert text (Enter to save, empty for the default)")
  textL:SetPoint("TOPLEFT", S.PAD, y - 4)
  y = y - 18
  p.adText = input(p, "PortalDeskOptAdText", W - 2 * S.PAD, function(v)
    SlashCmdList.PORTALDESK("adtext " .. (v == "" and "reset" or v))
  end)
  p.adText:SetPoint("TOPLEFT", S.PAD, y)
  y = y - ROW_H - 8

  heading(p, "Non-payers", y)
  y = y - 24
  p.toggles[#p.toggles + 1] = toggle(p, "PortalDeskOptAutoBlacklist", y,
    "Blacklist people who don't pay",
    "Blacklist anyone who takes a portal without paying, or joins and never pays. Blacklisted people are ignored. Your friends list is never blacklisted.",
    function() return db().autoBlacklist end, function(v) db().autoBlacklist = v end)

  p.sync = function()
    for _, t in ipairs(p.toggles) do t.sync() end
    local d = db()
    if not p.price:HasFocus() then p.price:SetText(ns.FormatMoney(d.price)) end
    if not p.adEvery:HasFocus() then p.adEvery:SetText(tostring(d.adEvery)) end
    if not p.tradeEvery:HasFocus() then p.tradeEvery:SetText(tostring(d.tradeEvery)) end
    if not p.adText:HasFocus() then p.adText:SetText(ns.AdText()) end
  end
end

-- Chat words ----------------------------------------------------------------

local function wordSection(p, kind, title, note, tone)
  local sec = CreateFrame("Frame", nil, p)
  sec:SetPoint("RIGHT", p, "RIGHT")
  heading(sec, title, 0, note)
  local box = CreateFrame("Frame", nil, sec)
  box:SetPoint("TOPLEFT", S.PAD, -48)
  box:SetPoint("RIGHT", sec, "RIGHT", -S.PAD, 0)
  box.chips = {}
  local add = input(sec, "PortalDeskOptAdd_" .. kind, 200, function(v)
    local term = ns.CleanTerm(v)
    if not term then return end
    db().words[kind].extra[term] = true
    db().words[kind].off[term] = nil
    ns.WordsChanged()
  end)
  local addB = smallButton(sec, "PortalDeskOptAddButton_" .. kind, "Add", tone, function()
    add:GetScript("OnEnterPressed")(add)
  end)

  local function chipFor(i)
    local c = box.chips[i]
    if c then return c end
    c = S.chip(box, "PortalDeskOptWord_" .. kind .. i)
    c:SetHeight(S.CHIP_H + 2)
    S.hover(c, 0.12)
    c:SetScript("OnEnter", S.showTip)
    c:SetScript("OnLeave", S.hideTip)
    c:SetScript("OnClick", function(self)
      local w = db().words[kind]
      if self.custom then w.extra[self.word] = nil
      elseif w.off[self.word] then w.off[self.word] = nil
      else w.off[self.word] = true end
      ns.WordsChanged()
      ns.RefreshOptions()
    end)
    box.chips[i] = c
    return c
  end

  -- lays the words out left to right, wrapping, and returns the height used
  sec.sync = function()
    local w = db().words[kind]
    local list = {}
    for _, word in ipairs(ns.WORDS[kind]) do list[#list + 1] = { word = word, off = w.off[word] } end
    local custom = {}
    for term in pairs(w.extra) do custom[#custom + 1] = term end
    table.sort(custom)
    for _, term in ipairs(custom) do list[#list + 1] = { word = term, custom = true } end

    local maxW = W - 2 * S.PAD
    local x, row = 0, 0
    for i, item in ipairs(list) do
      local c = chipFor(i)
      c.word, c.custom = item.word, item.custom == true
      c.fs:SetText(item.custom and (item.word .. "  x") or item.word)
      local cw = math.ceil(c.fs:GetStringWidth() or 0) + 14
      c:SetWidth(cw)
      if x > 0 and x + cw > maxW then x, row = 0, row + 1 end
      c:ClearAllPoints()
      c:SetPoint("TOPLEFT", box, "TOPLEFT", x, -row * (S.CHIP_H + 6))
      x = x + cw + 4
      if item.custom then
        S.tint(c, S.VIOLET, 0.35)
        c.fs:SetTextColor(1, 1, 1, 1)
        c.tip = "Your word. Click to remove it."
      elseif item.off then
        S.paint(c, S.CARD)
        c.fs:SetTextColor(1, 1, 1, 0.35)
        c.tip = "Switched off. Click to switch it back on."
      else
        S.tint(c, tone, 0.3)
        c.fs:SetTextColor(1, 1, 1, 1)
        c.tip = "Built in. Click to switch it off."
      end
      c:Show()
    end
    for i = #list + 1, #box.chips do box.chips[i]:Hide() end
    local h = (row + 1) * (S.CHIP_H + 6)
    box:SetHeight(h)
    add:ClearAllPoints()
    add:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -4)
    addB:ClearAllPoints()
    addB:SetPoint("LEFT", add, "RIGHT", 6, 0)
    if not add:HasFocus() then add:SetText("") end
    return 48 + h + S.CHIP_H + 4 + 16
  end
  sec.chips = box.chips
  return sec
end

local function buildWords()
  local p = panel("words")
  p.want = wordSection(p, "want", "Words that mean someone wants a portal",
    "A message needs one of these to count as a request. Add your own, phrases too (\"mage port\").", S.GREEN)
  p.ignore = wordSection(p, "ignore", "Words that mean it isn't a portal request",
    "Messages with these are ignored unless they also name a portal and a city.", S.RED)
  p.want:SetPoint("TOPLEFT", 0, -4)
  p.sync = function()
    local used = p.want.sync()
    p.want:SetHeight(used)
    p.ignore:SetHeight(p.ignore.sync())
    -- the second list starts wherever the first one ends, as it grows with your own words
    p.ignore:ClearAllPoints()
    p.ignore:SetPoint("TOPLEFT", 0, -4 - used - 6)
    p.ignore:SetPoint("RIGHT", p, "RIGHT")
  end
end

-- Players -------------------------------------------------------------------

local function nameList(p, kind, y, title, note, actionText, onAction, addText, onAdd, tone)
  heading(p, title, y, note)
  local rows = {}
  local offset = 0
  local box = CreateFrame("Frame", nil, p, "BackdropTemplate")
  box:SetPoint("TOPLEFT", S.PAD, y - 50)
  box:SetPoint("RIGHT", p, "RIGHT", -S.PAD, 0)
  box:SetHeight(LIST_ROWS * 20)
  S.flat(box, S.CARD)
  box:EnableMouseWheel(true)
  local empty = label(box, "", "GameFontDisableSmall")
  empty:SetPoint("TOPLEFT", 6, -6)
  for i = 1, LIST_ROWS do
    local r = CreateFrame("Frame", nil, box)
    r:SetHeight(20)
    r:SetPoint("TOPLEFT", 0, -(i - 1) * 20)
    r:SetPoint("RIGHT", box, "RIGHT")
    r.name = label(r, "")
    r.name:SetPoint("LEFT", 6, 0)
    r.name:SetWidth(110)
    r.why = label(r, "", "GameFontDisableSmall")
    r.why:SetPoint("LEFT", 120, 0)
    r.btn = smallButton(r, "PortalDeskOpt_" .. kind .. "Row" .. i, actionText, tone, function(self)
      if self.key then onAction(self.key) ns.RefreshOptions() end
    end)
    r.btn:SetHeight(S.CHIP_H)
    r.btn:SetPoint("RIGHT", -4, 0)
    r.why:SetPoint("RIGHT", r.btn, "LEFT", -6, 0)
    rows[i] = r
  end
  local add = input(p, "PortalDeskOptAdd_" .. kind, 200, function(v)
    v = v:gsub("^%s+", ""):gsub("%s+$", "")
    if v ~= "" then onAdd(v) end
  end)
  add:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -6)
  local addB = smallButton(p, "PortalDeskOptAddButton_" .. kind, addText, tone, function()
    add:GetScript("OnEnterPressed")(add)
  end)
  addB:SetPoint("LEFT", add, "RIGHT", 6, 0)

  box.sync = function()
    local entries = {}
    for key, e in pairs(db()[kind]) do entries[#entries + 1] = { key = key, e = e } end
    table.sort(entries, function(a, b) return (a.e.t or 0) > (b.e.t or 0) end)
    offset = math.max(0, math.min(offset, #entries - LIST_ROWS))
    for i, r in ipairs(rows) do
      local item = entries[i + offset]
      r:SetShown(item ~= nil)
      if item then
        r.name:SetText(item.e.name or item.key)
        r.why:SetText(item.e.reason or (item.e.t and date("%d %b", item.e.t)) or "")
        r.btn.key = item.key
      end
    end
    empty:SetText(#entries == 0 and "Nobody yet." or "")
  end
  box:SetScript("OnMouseWheel", function(_, delta) offset = offset - delta box.sync() end)
  return box
end

local function buildPlayers()
  local p = panel("players")
  p.blacklist = nameList(p, "blacklist", -4, "Blacklist",
    "Ignored: never invited. Scroll to see more.", "Unblock", function(key) ns.Unblock(key) end,
    "Block", function(name) ns.Block(name) end, S.RED)
  p.friends = nameList(p, "friends", -206, "Friends",
    "Free portals, never blacklisted. They're marked paid as soon as they join.", "Remove",
    function(key) ns.RemoveFriend(key) end, "Add friend", function(name) ns.AddFriend(name) end, S.GREEN)
  p.sync = function() p.blacklist.sync() p.friends.sync() end
end

-- Window --------------------------------------------------------------------

local TABS = { { "general", "General" }, { "words", "Chat words" }, { "players", "Blacklist & friends" } }

local function show(key)
  current = key
  for k, p in pairs(panels) do p:SetShown(k == key) end
  ns.RefreshOptions()
end

local category

-- the page lives in Escape > Options > AddOns > PortalDesk; win is what the game shows, content holds a fixed-width layout
local function build()
  S = ns.Style
  local embedded = Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory
  win = CreateFrame("Frame", "PortalDeskOptions", embedded and nil or UIParent, "BackdropTemplate")
  win.name = "PortalDesk"
  win:Hide()
  -- listed in the game's AddOns options before anything else is built, so a later error can't hide the entry
  if embedded then
    category = Settings.RegisterCanvasLayoutCategory(win, "PortalDesk")
    Settings.RegisterAddOnCategory(category)
  elseif InterfaceOptions_AddCategory then
    InterfaceOptions_AddCategory(win)
  end
  local content = CreateFrame("Frame", nil, win)
  content:SetSize(W, H)
  content:SetPoint("TOPLEFT", embedded and 8 or 0, embedded and -8 or 0)
  winContent = content

  if not embedded then
    win:SetSize(W, H)
    win:SetPoint("CENTER")
    win:SetFrameStrata("DIALOG")
    S.flat(win, { S.BG[1], S.BG[2], S.BG[3], 0.97 }, { 0, 0, 0 })
    win:SetClampedToScreen(true)
    win:SetMovable(true)
    win:EnableMouse(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", win.StopMovingOrSizing)
    if UISpecialFrames then table.insert(UISpecialFrames, "PortalDeskOptions") end
    local close = S.chip(content, "PortalDeskOptionsClose")
    close:SetSize(S.CHIP_H, S.CHIP_H)
    close:SetPoint("TOPRIGHT", -S.PAD, -S.PAD)
    close.fs:SetText("x")
    close.fs:SetTextColor(unpack(S.GREY))
    close:SetScript("OnClick", function() win:Hide() end)
  end

  local title = S.text(content, "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", S.PAD, -S.PAD - 2)
  title:SetText("PortalDesk")
  title:SetTextColor(1, 1, 1, 1)

  local x = S.PAD
  for _, t in ipairs(TABS) do
    local b = S.chip(content, "PortalDeskOptionsTab_" .. t[1])
    local bw = S.fit(b.fs, { t[2] }, 20)
    b:SetSize(bw, S.CHIP_H + 6)
    b:SetPoint("TOPLEFT", x, -32)
    b.fs:SetText(t[2])
    S.hover(b, 0.12)
    b:SetScript("OnClick", function() show(t[1]) end)
    tabs[t[1]] = b
    x = x + bw + 4
  end

  buildGeneral()
  buildWords()
  buildPlayers()
  for k, p in pairs(panels) do p:SetShown(k == current) end
  -- every time the page appears, fill it from the saved settings
  win:SetScript("OnShow", function() ns.RefreshOptions() end)

end

function ns.RefreshOptions()
  if not win or not win:IsShown() or not ns.db then return end
  for key, b in pairs(tabs) do
    if key == current then S.tint(b, S.VIOLET, 0.35) b.fs:SetTextColor(1, 1, 1, 1)
    else S.paint(b, S.RAISED) b.fs:SetTextColor(1, 1, 1, 0.7) end
  end
  panels[current].sync()
  ns.Refresh()
end

function ns.ToggleOptions()
  if category and Settings.OpenToCategory then
    Settings.OpenToCategory(category:GetID())
  else
    win:SetShown(not win:IsShown())
  end
end

build()
