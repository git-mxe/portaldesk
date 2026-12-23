local _, ns = ...

local WIDTH, PAD, ROW, LINE = 340, 8, 28, 13
local PORTAL_W = 178
local INDENT = 8
local TRADE_W = 48
local ROWS = 10
local HEADER_H = 18
local CHIP_H = 16
local GAP = 6
local ACTION_H = 30
local HEADING_H = 20
local LIST_TOP = PAD + HEADER_H + GAP + ACTION_H + GAP + HEADING_H
local STATS_H = 72
local RESET_CONFIRM = 3

local BG = { 0.065, 0.07, 0.085 }
local CARD = { 0.105, 0.11, 0.13 }
local RAISED = { 0.16, 0.165, 0.19 }
local EDGE = { 0.22, 0.23, 0.26 }

local GREEN  = { 0.25, 0.83, 0.42 }
local AMBER  = { 0.96, 0.72, 0.26 }
local ORANGE = { 1.00, 0.50, 0.31 }
local RED    = { 0.93, 0.36, 0.36 }
local BLUE   = { 0.40, 0.63, 0.98 }
local VIOLET = { 0.68, 0.52, 0.98 }
local GREY   = { 0.58, 0.60, 0.65 }

local KIND_TONE = { open = GREEN, cast = VIOLET, accept = GREEN, confirm = GREEN, invite = BLUE, kick = RED }

local STATES = {
  invited         = { "INVITED",     BLUE },
  joined          = { "UNPAID",      AMBER },
  part            = { "PART PAID",   AMBER },
  stale           = { "IDLE",        ORANGE },
  paid            = { "PAID",        GREEN },
  away            = { "PAID, AWAY",  AMBER },
  ported          = { "PAID",        GREEN },
}

-- tone blended into the window background: k = 0 is the background, 1 the full tone
local function mix(tone, k)
  return BG[1] + (tone[1] - BG[1]) * k, BG[2] + (tone[2] - BG[2]) * k, BG[3] + (tone[3] - BG[3]) * k
end

local MONEY_OWED = { joined = true, ported = true }

local function stateOf(c)
  if c.status == "paid" and c.away then return STATES.away end
  if MONEY_OWED[c.status] and not ns.PaidUp(c, ns.db.price) then
    return (c.paid or 0) > 0 and STATES.part or STATES.joined
  end
  return STATES[c.status]
end

local function spellIcon(id)
  local get = C_Spell and C_Spell.GetSpellTexture or GetSpellTexture
  return id and get and get(id) or nil
end

local function addIcon(parent, size, fs)
  local icon = parent:CreateTexture(nil, "ARTWORK")
  icon:SetSize(size, size)
  icon:SetPoint("LEFT", 3, 0)
  icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  fs:ClearAllPoints()
  fs:SetPoint("LEFT", icon, "RIGHT", 5, 0)
  fs:SetPoint("RIGHT", -4, 0)
  return icon
end

function ns.RowState(c) return stateOf(c)[1] end

local function buildLines(customers)
  local lines, queued, asked = {}, 0, 0
  for _, job in ipairs(ns.PortalJobs(customers, ns.db and ns.db.price)) do
    lines[#lines + 1] = { kind = "header", job = job }
    for _, c in ipairs(job.customers) do lines[#lines + 1] = { kind = "customer", c = c } end
  end
  for _, c in ipairs(customers) do
    if c.status == "queued" then queued = queued + 1 end
    if c.status == "asked" then asked = asked + 1 end
  end
  if queued + asked > 0 then lines[#lines + 1] = { kind = "queued", n = queued, asked = asked } end
  for i = #lines, ROWS + 1, -1 do lines[i] = nil end
  return lines
end
ns.BoardLines = buildLines

local frame, button, label, bind, status, pause, ad, rows, heading, empty, stats, reset, listBg, ledger, collapse
local resetArmedUntil

local function paint(f, color, edge)
  f:SetBackdropColor(unpack(color))
  f:SetBackdropBorderColor(unpack(edge or EDGE))
end

local function flat(f, color, edge)
  f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
  paint(f, color, edge)
end

-- a tinted chip: dark fill and bright edge in the same hue, text in the tone itself
local function tint(f, tone, fill)
  f:SetBackdropColor(mix(tone, fill or 0.22))
  f:SetBackdropBorderColor(mix(tone, 0.6))
  local fs = rawget(f, "fs")
  if fs then fs:SetTextColor(tone[1], tone[2], tone[3], 1) end
end

local function text(parent, font, justify)
  local fs = parent:CreateFontString(nil, "OVERLAY", font)
  fs:SetJustifyH(justify or "LEFT")
  fs:SetWordWrap(false)
  return fs
end

local function hover(b, a)
  b:SetHighlightTexture("Interface\\Buttons\\WHITE8x8")
  b:GetHighlightTexture():SetVertexColor(1, 1, 1, a or 0.08)
end

local function showTip(self)
  if not self.tip then return end
  GameTooltip:SetOwner(self, "ANCHOR_LEFT")
  GameTooltip:SetText(self.tip, 1, 1, 1, 1, true)
  GameTooltip:Show()
end

local function hideTip() GameTooltip:Hide() end

local function iconButton(name, glyph, tip, onClick)
  local b = CreateFrame("Button", name, frame, "BackdropTemplate")
  b:SetSize(CHIP_H, CHIP_H)
  flat(b, RAISED)
  hover(b, 0.12)
  b.fs = text(b, "GameFontHighlightSmall", "CENTER")
  b.fs:SetAllPoints()
  b.fs:SetText(glyph)
  b.fs:SetTextColor(unpack(GREY))
  b:SetScript("OnClick", onClick)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(type(tip) == "function" and tip() or tip)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", hideTip)
  return b
end

-- the widest of these strings in fs's font, plus padding, so a box always fits its longest label
local function fit(fs, strings, pad)
  local w = 0
  for _, s in ipairs(strings) do
    fs:SetText(s)
    w = math.max(w, fs:GetStringWidth() or 0)
  end
  fs:SetText("")
  return math.ceil(w) + pad
end

local function chip(parent, name, template)
  local b = CreateFrame("Button", name, parent, template or "BackdropTemplate")
  flat(b, RAISED)
  b.fs = text(b, "GameFontHighlightSmall", "CENTER")
  b.fs:SetPoint("LEFT", 3, 0)
  b.fs:SetPoint("RIGHT", -3, 0)
  return b
end

ns.Style = {
  BG = BG, CARD = CARD, RAISED = RAISED, EDGE = EDGE, GREEN = GREEN, AMBER = AMBER, RED = RED, BLUE = BLUE,
  VIOLET = VIOLET, GREY = GREY, PAD = PAD, CHIP_H = CHIP_H,
  mix = mix, tint = tint, paint = paint, flat = flat, text = text, hover = hover, chip = chip, fit = fit,
  showTip = showTip, hideTip = hideTip,
}

function ns.CreateUI()
  local db = ns.db
  frame = CreateFrame("Frame", "PortalDeskFrame", UIParent, "BackdropTemplate")
  frame:SetSize(WIDTH, 100)
  flat(frame, { BG[1], BG[2], BG[3], 0.94 }, { 0, 0, 0 })
  frame:SetClampedToScreen(true)
  frame:SetMovable(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    db.point = { p, rp, x, y }
  end)
  local p = db.point
  if p then frame:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else frame:SetPoint("CENTER", 0, 150) end

  local top = CreateFrame("Frame", nil, frame)
  top:SetPoint("TOPLEFT", PAD, -PAD)
  top:SetPoint("TOPRIGHT", -PAD, -PAD)
  top:SetHeight(HEADER_H)

  local title = text(top, "GameFontNormal")
  title:SetPoint("LEFT")
  title:SetText("PortalDesk")
  title:SetTextColor(1, 1, 1, 1)

  status = CreateFrame("Frame", "PortalDeskShopStatus", frame, "BackdropTemplate")
  flat(status, RAISED)
  status.dot = status:CreateTexture(nil, "OVERLAY")
  status.dot:SetSize(6, 6)
  status.dot:SetPoint("LEFT", 6, 0)
  status.fs = text(status, "GameFontHighlightSmall")
  status.fs:SetPoint("LEFT", status.dot, "RIGHT", 4, 0)
  status.fs:SetPoint("RIGHT", -4, 0)
  status:SetSize(fit(status.fs, { "Open", "Paused" }, 24), CHIP_H)
  status:SetPoint("LEFT", title, "RIGHT", 8, 0)
  status:EnableMouse(true)
  status:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine(ns.db.enabled and "Shop is open" or "Shop is paused")
    GameTooltip:AddLine(ns.db.enabled and "Inviting customers and sending adverts." or "Not inviting anyone. Press Open shop to start.", 1, 1, 1)
    GameTooltip:Show()
  end)
  status:SetScript("OnLeave", hideTip)

  local close = iconButton("PortalDeskCloseButton", "x", "Hide PortalDesk (/pd brings it back)", function()
    ns.ToggleUI()
    if not frame:IsShown() then ns.print("Hidden. Type /pd to bring it back.") end
  end)
  close:SetPoint("RIGHT", top, "RIGHT")
  collapse = iconButton("PortalDeskCollapseButton", "-",
    function() return ns.db.compact and "Show customers and stats" or "Shrink to just the action button" end,
    function() ns.ToggleCompact() end)
  collapse:SetPoint("RIGHT", close, "LEFT", -4, 0)
  pause = chip(frame, "PortalDeskPauseButton")
  pause:SetSize(fit(pause.fs, { "Pause" }, 16), CHIP_H)
  pause:SetPoint("RIGHT", collapse, "LEFT", -6, 0)
  pause.fs:SetText("Pause")
  hover(pause, 0.12)
  pause:SetScript("OnClick", function() SlashCmdList.PORTALDESK("off") end)
  pause:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("Pause the shop: stop inviting and advertising")
    GameTooltip:Show()
  end)
  pause:SetScript("OnLeave", hideTip)

  ad = chip(frame, "PortalDeskAdButton")
  ad:SetHeight(CHIP_H)
  ad:SetPoint("LEFT", status, "RIGHT", 6, 0)
  ad.fill = ad:CreateTexture(nil, "ARTWORK")
  ad.fill:SetPoint("TOPLEFT", 1, -1)
  ad.fill:SetPoint("BOTTOMLEFT", 1, 1)
  ad.fill:SetColorTexture(VIOLET[1], VIOLET[2], VIOLET[3], 0.28)
  hover(ad)
  ad:SetScript("OnClick", function() ns.Advertise() end)
  ad:SetScript("OnEnter", function(self)
    local st = ns.AdState()
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("Advertise")
    local where = ns.db.adTrade == false and "a /yell" or "a /yell and a post in Trade chat (/2)"
    GameTooltip:AddLine("Sends " .. where .. ".", 1, 1, 1, true)
    if not ns.db.enabled or not ns.db.autoAd then
      GameTooltip:AddLine("Not on a timer. Open the shop, or /pd autoad on.", 1, 1, 1, true)
    elseif st.auto then
      GameTooltip:AddLine("Goes out every " .. ns.db.adEvery .. "s on its own.", 1, 1, 1, true)
    else
      GameTooltip:AddLine("WoW only lets addons advertise from a click. The bar fills over " .. ns.db.adEvery
        .. "s. When it says Advertise now, your next click or key press anywhere sends it.", 1, 1, 1, true)
    end
    if st.heardAgo then GameTooltip:AddLine("Last advert seen in chat " .. st.heardAgo .. "s ago.", 0.7, 0.7, 0.7) end
    GameTooltip:AddLine("Click to advertise now. /pd trade off keeps it out of Trade.", 0.5, 0.5, 0.5, true)
    GameTooltip:Show()
  end)
  ad:SetScript("OnLeave", hideTip)

  button = CreateFrame("Button", "PortalDeskActionButton", frame, "SecureActionButtonTemplate,BackdropTemplate")
  button:SetPoint("TOPLEFT", PAD, -PAD - HEADER_H - GAP)
  button:SetPoint("TOPRIGHT", -PAD, -PAD - HEADER_H - GAP)
  button:SetHeight(ACTION_H)
  button:RegisterForClicks("AnyUp", "AnyDown")
  button:SetScript("PreClick", ns.OnPress)
  flat(button, RAISED)
  hover(button)
  label = text(button, "GameFontHighlight", "CENTER")
  label:SetPoint("LEFT", 34, 0)
  label:SetPoint("RIGHT", -34, 0)
  button.icon = button:CreateTexture(nil, "ARTWORK")
  button.icon:SetSize(ACTION_H - 8, ACTION_H - 8)
  button.icon:SetPoint("LEFT", 4, 0)
  button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  bind = text(button, "NumberFontNormalSmallGray", "RIGHT")
  bind:SetPoint("RIGHT", -6, 0)

  listBg = frame:CreateTexture(nil, "ARTWORK")
  listBg:SetColorTexture(unpack(CARD))
  listBg:SetPoint("TOPLEFT", 1, -LIST_TOP + HEADING_H)
  listBg:SetPoint("BOTTOMRIGHT", -1, STATS_H + 1)

  heading = text(frame, "GameFontDisableSmall")
  heading:SetPoint("LEFT", frame, "TOPLEFT", PAD, -LIST_TOP + HEADING_H / 2)
  empty = text(frame, "GameFontDisableSmall")
  empty:SetPoint("LEFT", frame, "TOPLEFT", PAD, -LIST_TOP - ROW / 2)
  empty:SetPoint("RIGHT", frame, "TOPRIGHT", -PAD, -LIST_TOP - ROW / 2)
  empty:SetWordWrap(true)
  empty:SetText("No customers yet. Watching whispers and city chat.")

  local badgeW
  rows = {}
  for i = 1, ROWS do
    local band = CreateFrame("Frame", nil, frame)
    band:SetPoint("TOPLEFT", PAD, -LIST_TOP - (i - 1) * ROW)
    band:SetPoint("TOPRIGHT", -PAD, -LIST_TOP - (i - 1) * ROW)
    band:SetHeight(ROW)

    local b = chip(frame, "PortalDeskPortal" .. i, "SecureActionButtonTemplate,BackdropTemplate")
    b:SetSize(PORTAL_W, ROW - 6)
    b:SetPoint("LEFT", band, "LEFT")
    b.fs:SetJustifyH("LEFT")
    b.icon = addIcon(b, ROW - 10, b.fs)
    b.timer = text(b, "GameFontHighlightSmall", "RIGHT")
    b.timer:SetPoint("RIGHT", -6, 0)
    b.timer:SetTextColor(unpack(VIOLET))
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetScript("PreClick", function() ns.Chores() end)
    hover(b, 0.12)
    b:SetScript("OnEnter", showTip)
    b:SetScript("OnLeave", hideTip)
    b.summary = text(frame, "GameFontHighlightSmall", "RIGHT")
    b.summary:SetPoint("LEFT", b, "RIGHT", 8, 0)
    b.summary:SetPoint("RIGHT", band, "RIGHT")

    local t = chip(frame, "PortalDeskTrade" .. i, "SecureActionButtonTemplate,BackdropTemplate")
    t:SetSize(math.max(TRADE_W, fit(t.fs, { "Invite", "Trade", "Trading", "Paid", "Too far to trade" }, 12)), CHIP_H + 2)
    t:SetPoint("RIGHT", band, "RIGHT")
    t:RegisterForClicks("AnyUp", "AnyDown")
    hover(t, 0.12)
    t:SetScript("OnEnter", showTip)
    t:SetScript("OnLeave", hideTip)
    t:SetScript("PreClick", function(self, _, down)
      if down ~= GetCVarBool("ActionButtonUseKeyDown") or not self.who then return end
      ns.Chores()
    end)
    t:SetScript("PostClick", function(self, _, down)
      if down ~= GetCVarBool("ActionButtonUseKeyDown") or not self.who then return end
      if self.mode == "invite" then
        ns.ReInvite(self.who)
      elseif self.mode == "trade" then
        ns.OpenTrade(self.who)
      end
    end)

    local x = chip(frame, "PortalDeskRemove" .. i)
    x:SetSize(CHIP_H + 2, CHIP_H + 2)
    x:SetPoint("RIGHT", t, "LEFT", -4, 0)
    x:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    hover(x)
    x:GetHighlightTexture():SetVertexColor(RED[1], RED[2], RED[3], 0.3)
    x.fs:SetText("x")
    x.fs:SetTextColor(unpack(RED))
    x:SetScript("OnClick", function(self, mouse)
      ns.Chores()
      if self.who then ns.RemoveCustomer(self.who, mouse == "RightButton") end
    end)
    x:SetScript("OnEnter", function(self)
      if not self.who then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine("Remove " .. self.who.name)
      GameTooltip:AddLine("Right-click: remove and blacklist", 0.7, 0.7, 0.7)
      GameTooltip:Show()
    end)
    x:SetScript("OnLeave", hideTip)

    local badge = CreateFrame("Frame", "PortalDeskStatus" .. i, frame, "BackdropTemplate")
    flat(badge, RAISED)
    badge.fs = text(badge, "GameFontHighlightSmall", "CENTER")
    badge.fs:SetPoint("LEFT", 3, 0)
    badge.fs:SetPoint("RIGHT", -3, 0)
    if not badgeW then
      local labels = {}
      for _, s in pairs(STATES) do labels[#labels + 1] = s[1] end
      badgeW = fit(badge.fs, labels, 14)
    end
    badge:SetSize(badgeW, CHIP_H)
    badge:SetPoint("LEFT", band, "LEFT", INDENT, 0)

    local h = CreateFrame("Button", "PortalDeskRow" .. i, frame)
    h:SetPoint("LEFT", badge, "RIGHT", 8, 0)
    h:SetPoint("RIGHT", x, "LEFT", -8, 0)
    h:SetHeight(ROW - 2)
    h:EnableMouse(true)
    h:SetScript("OnEnter", showTip)
    h:SetScript("OnLeave", hideTip)
    h.name = text(h, "GameFontHighlightSmall")
    h.ask = text(h, "GameFontDisableSmall")
    h.ask:SetPoint("LEFT", h, "LEFT", 0, -LINE / 2)
    h.ask:SetPoint("RIGHT", h, "RIGHT", 0, -LINE / 2)

    rows[i] = { btn = b, badge = badge, hover = h, remove = x, trade = t }
  end

  ledger = CreateFrame("Frame", nil, frame, "BackdropTemplate")
  ledger:SetPoint("BOTTOMLEFT", 1, 1)
  ledger:SetPoint("BOTTOMRIGHT", -1, 1)
  ledger:SetHeight(STATS_H)
  flat(ledger, BG, BG)
  stats = {
    caption = text(ledger, "GameFontDisableSmall"),
    earned = text(ledger, "GameFontNormalLarge", "RIGHT"),
    stock = text(ledger, "GameFontHighlightSmall"),
  }
  stats.earned:SetPoint("RIGHT", ledger, "TOPRIGHT", -PAD, -14)
  stats.caption:SetPoint("LEFT", ledger, "TOPLEFT", PAD, -14)
  stats.caption:SetPoint("RIGHT", stats.earned, "LEFT", -8, 0)
  stats.stock:SetPoint("LEFT", ledger, "TOPLEFT", PAD, -33)
  stats.stock:SetPoint("RIGHT", ledger, "TOPRIGHT", -PAD, -33)
  ns.stats = stats

  local open = chip(ledger, "PortalDeskLedgerButton")
  open:SetHeight(CHIP_H + 4)
  open:SetPoint("BOTTOMLEFT", PAD, 7)
  open:SetPoint("BOTTOMRIGHT", ledger, "BOTTOM", -3, 7)
  hover(open, 0.12)
  open:SetScript("OnClick", function() ns.ToggleLedger() end)
  ns.ledgerOpenButton = open

  reset = chip(ledger, "PortalDeskResetButton")
  reset:SetHeight(CHIP_H + 4)
  reset:SetPoint("BOTTOMLEFT", ledger, "BOTTOM", 3, 7)
  reset:SetPoint("BOTTOMRIGHT", -PAD, 7)
  hover(reset, 0.12)
  reset:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("Start a new session")
    GameTooltip:AddLine("Click twice. The old session is kept in history; all-time totals don't change.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  reset:SetScript("OnLeave", hideTip)
  reset:SetScript("OnClick", function()
    if resetArmedUntil and time() <= resetArmedUntil then
      resetArmedUntil = nil
      SlashCmdList.PORTALDESK("reset")
    else
      resetArmedUntil = time() + RESET_CONFIRM
    end
    ns.Refresh()
  end)
  ledger:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("Ledger")
    for _, line in ipairs(ns.LedgerLines("This session", ns.db.session)) do GameTooltip:AddLine(line, 1, 1, 1) end
    for _, line in ipairs(ns.LedgerLines("All time", ns.db.lifetime)) do GameTooltip:AddLine(line, 0.7, 0.7, 0.7) end
    GameTooltip:Show()
  end)
  ledger:SetScript("OnLeave", hideTip)
  ns.ledgerButton = ledger

  if db.hidden then frame:Hide() end
  ns.Refresh()
end

local LEDGER_W, LEDGER_ROWS, LEDGER_ROW = 330, 14, 18
local ledgerFrame, ledgerOffset = nil, 0

local function money(c) return ns.FormatMoney(c) end

local function tile(parent, x, w, caption)
  local t = CreateFrame("Frame", nil, parent, "BackdropTemplate")
  t:SetPoint("TOPLEFT", x, -34)
  t:SetSize(w, 40)
  flat(t, CARD, CARD)
  t.value = text(t, "GameFontNormalLarge")
  t.value:SetPoint("TOPLEFT", 6, -6)
  t.value:SetPoint("RIGHT", -4, 0)
  t.value:SetTextColor(1, 1, 1, 1)
  t.caption = text(t, "GameFontDisableSmall")
  t.caption:SetPoint("BOTTOMLEFT", 6, 5)
  t.caption:SetText(caption)
  return t
end

local function buildLedger()
  local f = CreateFrame("Frame", "PortalDeskLedger", UIParent, "BackdropTemplate")
  f:SetSize(LEDGER_W, 108 + (LEDGER_ROWS + 1) * LEDGER_ROW)
  f:SetPoint("TOPLEFT", frame, "TOPRIGHT", 6, 0)
  flat(f, { BG[1], BG[2], BG[3], 0.96 }, { 0, 0, 0 })
  f:SetClampedToScreen(true)
  f:EnableMouse(true)
  f:EnableMouseWheel(true)

  local title = text(f, "GameFontNormal")
  title:SetPoint("TOPLEFT", PAD, -PAD - 2)
  title:SetText("Ledger")
  title:SetTextColor(1, 1, 1, 1)
  local close = chip(f, "PortalDeskLedgerClose")
  close:SetSize(CHIP_H, CHIP_H)
  close:SetPoint("TOPRIGHT", -PAD, -PAD)
  close.fs:SetText("x")
  close.fs:SetTextColor(unpack(GREY))
  close:SetScript("OnClick", function() f:Hide() ns.Refresh() end)

  local w = (LEDGER_W - 2 * PAD - 3 * 4) / 4
  f.earned = tile(f, PAD, w, "EARNED")
  f.perHour = tile(f, PAD + (w + 4), w, "PER HOUR")
  f.customers = tile(f, PAD + 2 * (w + 4), w, "CUSTOMERS")
  f.blocked = tile(f, PAD + 3 * (w + 4), w, "BLACKLISTED")
  f.earned.value:SetTextColor(unpack(GREEN))

  f.since = text(f, "GameFontDisableSmall")
  f.since:SetPoint("TOPLEFT", PAD, -82)
  f.since:SetPoint("RIGHT", -PAD, 0)

  local cols = { { "TIME", 0, 40 }, { "NAME", 42, 110 }, { "TO", 156, 74 }, { "PAID", 232, LEDGER_W - 2 * PAD - 232 } }
  local function cells(parent, y, font)
    local row = {}
    for i, col in ipairs(cols) do
      local fs = text(parent, font, i == 4 and "RIGHT" or "LEFT")
      fs:SetPoint("TOPLEFT", PAD + col[2], y)
      fs:SetWidth(col[3])
      row[i] = fs
    end
    return row
  end
  local head = cells(f, -100, "GameFontDisableSmall")
  for i, col in ipairs(cols) do head[i]:SetText(col[1]) end

  f.rows = {}
  for i = 1, LEDGER_ROWS do
    local y = -100 - i * LEDGER_ROW
    local hit = CreateFrame("Button", "PortalDeskLedgerRow" .. i, f)
    hit:SetPoint("TOPLEFT", PAD, y + 3)
    hit:SetPoint("RIGHT", -PAD, 0)
    hit:SetHeight(LEDGER_ROW)
    hit:SetScript("OnEnter", showTip)
    hit:SetScript("OnLeave", hideTip)
    hit.cells = cells(f, y, "GameFontHighlightSmall")
    f.rows[i] = hit
  end
  f.empty = text(f, "GameFontDisableSmall")
  f.empty:SetPoint("TOPLEFT", PAD, -100 - LEDGER_ROW)
  f.empty:SetText("No customers in the last two days.")

  f:SetScript("OnMouseWheel", function(_, delta)
    ledgerOffset = math.max(0, ledgerOffset - delta * 3)
    ns.RefreshLedger()
  end)
  f:Hide()
  return f
end

local function entryTip(e)
  local lines = { e.name .. (e.dest and (" to " .. e.dest) or "") }
  if e.ask then lines[#lines + 1] = '"' .. e.ask .. '"' end
  lines[#lines + 1] = (e.paid or 0) > 0 and ("Paid " .. money(e.paid)) or "Didn't pay"
  if e.ported then lines[#lines + 1] = "Got a portal" end
  if e.gone then lines[#lines + 1] = "Removed: " .. e.gone end
  if e.blacklisted then lines[#lines + 1] = "|cffee5c5cBlacklisted: " .. e.blacklisted .. "|r" end
  return table.concat(lines, "\n")
end

function ns.RefreshLedger()
  if not ledgerFrame or not ledgerFrame:IsShown() then return end
  local f, v = ledgerFrame, ns.LedgerView()
  f.earned.value:SetText(money(v.earned))
  f.perHour.value:SetText(v.perHour and money(v.perHour) or "-")
  f.customers.value:SetText(v.paid .. "/" .. v.customers)
  f.blocked.value:SetText(v.blacklisted)
  f.blocked.value:SetTextColor(unpack(v.blacklisted > 0 and RED or GREY))
  f.since:SetText("This session since " .. date("%d %b %H:%M", v.start) .. "  ·  " .. v.sales .. " sold, "
    .. v.ports .. " portals cast. Customers are paid/total. Kept for 2 days.")
  ledgerOffset = math.min(ledgerOffset, math.max(0, #v.entries - LEDGER_ROWS))
  f.empty:SetShown(#v.entries == 0)
  local today = date("%d", time())
  for i, row in ipairs(f.rows) do
    local e = v.entries[i + ledgerOffset]
    row:SetShown(e ~= nil)
    for _, fs in ipairs(row.cells) do fs:SetShown(e ~= nil) end
    if e then
      local c = row.cells
      c[1]:SetText(date(date("%d", e.t) == today and "%H:%M" or "%a", e.t))
      c[1]:SetTextColor(unpack(GREY))
      c[2]:SetText(e.name)
      c[2]:SetTextColor(unpack(e.blacklisted and RED or { 1, 1, 1 }))
      c[3]:SetText(e.dest or "-")
      c[3]:SetTextColor(unpack(GREY))
      local paid = e.paid or 0
      c[4]:SetText(paid > 0 and money(paid) or e.blacklisted and "blacklisted" or e.gone and "left" or "-")
      c[4]:SetTextColor(unpack(paid >= ns.db.price and GREEN or paid > 0 and AMBER or e.blacklisted and RED or GREY))
      row.tip = entryTip(e)
    end
  end
end

function ns.LedgerShown() return ledgerFrame ~= nil and ledgerFrame:IsShown() end

function ns.ToggleLedger()
  ledgerFrame = ledgerFrame or buildLedger()
  ledgerFrame:SetShown(not ledgerFrame:IsShown())
  ledgerOffset = 0
  ns.Refresh()
end

function ns.ToggleUI()
  if not frame then return end
  if InCombatLockdown() then return ns.print("Can't show or hide during combat.") end
  frame:SetShown(not frame:IsShown())
  ns.db.hidden = not frame:IsShown()
end

function ns.ToggleCompact()
  if not frame then return end
  if InCombatLockdown() then return ns.print("Can't resize during combat.") end
  ns.db.compact = not ns.db.compact
  ns.Refresh()
end

local function setPortal(r, job)
  if InCombatLockdown() then return end
  local b = r.btn
  b:SetShown(job ~= nil)
  if not job then
    b:SetAttribute("type", nil)
    b.tip = nil
    return
  end
  local d = job.dest and ns.DestByKey(job.dest)
  b:SetAttribute("type", d and "spell" or nil)
  b:SetAttribute("spell", d and d.known or nil)
  local icon = d and spellIcon(d.known)
  b.icon:SetTexture(icon)
  b.icon:SetShown(icon ~= nil)
  local left = ns.PortalUpFor(job.dest)
  local cast = d and job.ready > 0
  local up = d and not cast and (left or job.up)
  b.fs:SetText(not d and "Where to?" or cast and ("Cast: " .. d.label) or ("Portal: " .. d.label))
  b.timer:SetText(up and left and (left .. "s") or "")
  b.fs:SetPoint("RIGHT", up and left and -34 or -4, 0)
  -- violet is the portal action, like the main button: solid when it needs casting, outlined while it's up
  if cast then
    tint(b, VIOLET, 0.6)
    b:SetBackdropBorderColor(unpack(VIOLET))
  elseif up then
    tint(b, VIOLET, 0.12)
  else
    paint(b, RAISED)
  end
  b.fs:SetTextColor(1, 1, 1, (cast or up) and 1 or 0.7)
  local lines = { not d and "No destination yet" or cast and ("Cast the portal to " .. d.label .. ": someone has paid")
    or up and ("Portal to " .. d.label .. " is up") or ("Portal: " .. d.label .. ". Waiting for payment.") }
  if up and left then lines[#lines + 1] = "Up for another " .. left .. "s. No need to recast." end
  for _, c in ipairs(job.customers) do lines[#lines + 1] = c.name .. ": " .. (c.ask or "(no message)") end
  b.tip = table.concat(lines, "\n")
end

local function setTrade(r, c)
  r.remove.who = c
  r.remove:SetShown(c ~= nil)
  if InCombatLockdown() then return end
  local t = r.trade
  t.who = c
  t:SetShown(c ~= nil)
  if not c then
    t:SetAttribute("type", nil)
    return
  end
  t:SetAttribute("type", nil)
  t.mode, t.tip = nil, nil
  if c.status == "invited" then
    t.mode = "invite"
    t.fs:SetText("Invite")
    tint(t, BLUE)
    return
  end
  -- once they've paid the slot stays, as a settled outline rather than a button, so the row doesn't look broken
  if not MONEY_OWED[c.status] and c.status ~= "stale" or ns.PaidUp(c, ns.db.price) then
    t.fs:SetText("Paid")
    t:SetBackdropColor(unpack(BG))
    t:SetBackdropBorderColor(mix(GREEN, 0.5))
    t.fs:SetTextColor(GREEN[1], GREEN[2], GREEN[3], 1)
    t.tip = c.name .. " has paid. Nothing left to trade."
    return
  end
  if ns.TradingWith() == c.key then
    t.fs:SetText("Trading")
    paint(t, RAISED)
    t.fs:SetTextColor(1, 1, 1, 0.6)
  elseif ns.InTradeRange(c) then
    t.mode = "trade"
    t.fs:SetText("Trade")
    tint(t, GREEN, 0.8)
    t:SetBackdropBorderColor(0.55, 1, 0.65)
    t.fs:SetTextColor(1, 1, 1, 1)
  else
    t.fs:SetText("Too far to trade")
    paint(t, RAISED)
    t.fs:SetTextColor(1, 1, 1, 0.5)
    t.tip = c.name .. " owes you gold but is too far away to open a trade. This turns into a green Trade button when they come closer."
  end
end

local function setLine(r, line)
  local kind = line and line.kind
  local job = kind == "header" and line.job or nil
  local c = kind == "customer" and line.c or nil
  setPortal(r, job)
  setTrade(r, c)
  r.btn.summary:SetText(job and (job.paid .. " of " .. #job.customers .. " paid") or "")
  if job then
    r.btn.summary:SetTextColor(unpack(job.paid == 0 and GREY or job.paid < #job.customers and AMBER or GREEN))
  end
  r.badge:SetShown(c ~= nil)
  if c then
    local state = stateOf(c)
    r.badge.fs:SetText(state[1])
    tint(r.badge, state[2])
  end
  local h = r.hover
  h:SetShown(c ~= nil or kind == "queued")
  h.tip = c and c.dest and c.ask or nil
  local waiting = kind == "queued" and {} or nil
  if waiting and line.n > 0 then waiting[#waiting + 1] = line.n .. " waiting in line" end
  if waiting and line.asked > 0 then waiting[#waiting + 1] = line.asked .. " asked where to" end
  h.tip = h.tip or waiting and line.asked > 0
    and "Whispered you without saying where to. PortalDesk asked them; they're invited once they answer." or nil
  h.name:SetText(c and c.name or waiting and ("|cff9d9d9d" .. table.concat(waiting, ", ") .. "|r") or "")
  h.ask:SetText(c and not c.dest and c.ask and ('"' .. c.ask .. '"') or "")
  local up = h.ask:GetText() ~= "" and LINE / 2 or 0
  h.name:ClearAllPoints()
  h.name:SetPoint("LEFT", h, "LEFT", 0, up)
  h.name:SetPoint("RIGHT", h, "RIGHT", 0, up)
end

function ns.Refresh()
  if not frame then return end
  local db = ns.db
  local a = ns.CurrentAction()
  local tone = KIND_TONE[a.kind]

  label:SetText(a.text)
  local icon = a.kind == "cast" and spellIcon(a.spell)
  button.icon:SetTexture(icon or nil)
  button.icon:SetShown(icon and true or false)
  if tone then
    tint(button, tone, 0.45)
    button:SetBackdropBorderColor(unpack(tone))
  else
    paint(button, RAISED)
  end
  label:SetTextColor(1, 1, 1, tone and 1 or 0.6)
  local key = GetBindingKey("CLICK PortalDeskActionButton:LeftButton")
  bind:SetText(key and GetBindingText(key, true) or "")

  local shopTone = db.enabled and GREEN or GREY
  status.fs:SetText(db.enabled and "Open" or "Paused")
  tint(status, shopTone, 0.18)
  status.dot:SetColorTexture(unpack(shopTone))
  pause:SetShown(db.enabled)
  tint(pause, AMBER, 0.22)
  ad:SetPoint("RIGHT", db.enabled and pause or collapse, "LEFT", -6, 0)
  local st = ns.AdState()
  local running = db.enabled and db.autoAd
  local clickNow = running and not st.auto and st.due
  local dueNow = running and (clickNow or st.nextIn == 0)
  ad.fs:SetText(dueNow and "Advertise now"
    or running and ("Advert in " .. st.nextIn .. "s")
    or "Advertise")
  if dueNow then tint(ad, ORANGE, 0.5) else paint(ad, RAISED) end
  ad.fs:SetTextColor(1, 1, 1, running and not dueNow and 0.75 or 1)
  local fill = running and not dueNow and (1 - st.nextIn / db.adEvery) or 0
  ad.fill:SetShown(fill > 0)
  ad.fill:SetWidth(math.max(1, fill * ((ad:GetWidth() or 0) - 2)))

  local compact = db.compact
  collapse.fs:SetText(compact and "+" or "-")
  local lines = compact and {} or buildLines(db.customers)
  for i, r in ipairs(rows) do setLine(r, lines[i]) end
  local queued = 0
  for _, c in ipairs(db.customers) do
    if c.status == "queued" or c.status == "asked" then queued = queued + 1 end
  end

  local inGroup = #db.customers - queued
  heading:SetText("CUSTOMERS" .. (inGroup + queued > 0 and ("  |cffffffff" .. inGroup .. "|r"
    .. (queued > 0 and ("  |cff9d9d9d·  " .. queued .. " waiting|r") or "")) or ""))
  heading:SetShown(not compact)
  listBg:SetShown(not compact)
  ledger:SetShown(not compact)
  empty:SetShown(not compact and #lines == 0)

  local s, r, white = db.session, ns.RuneStock(), "|cffffffff"
  stats.caption:SetText("EARNED SINCE " .. date(time() - s.start > 20 * 3600 and "%d %b %H:%M" or "%H:%M", s.start))
  stats.earned:SetText("|cff3fd46b" .. ns.FormatMoney(s.earned) .. "|r")
  local stock = r.count == 0 and "|cffff7f50No runes in bags|r"
    or ((r.low and "|cffff7f50" or white) .. r.count .. "|r runes in bags")
  stats.stock:SetText(white .. s.sales .. "|r sold   " .. white .. s.ports .. "|r cast   " .. stock)
  local armed = resetArmedUntil and time() <= resetArmedUntil
  reset.fs:SetText(armed and "Click again to reset" or "Reset session")
  if armed then tint(reset, RED, 0.3) else paint(reset, RAISED) reset.fs:SetTextColor(1, 1, 1, 0.8) end
  local ledgerOpen = ns.LedgerShown()
  ns.ledgerOpenButton.fs:SetText(ledgerOpen and "Close ledger" or "Open ledger")
  if ledgerOpen then tint(ns.ledgerOpenButton, VIOLET, 0.25) else paint(ns.ledgerOpenButton, RAISED) ns.ledgerOpenButton.fs:SetTextColor(1, 1, 1, 1) end

  ns.RefreshLedger()

  if not InCombatLockdown() then
    frame:SetHeight(compact and (PAD + HEADER_H + 6 + ACTION_H + PAD)
      or (LIST_TOP + math.max(#lines, 1) * ROW + GAP + STATS_H))
  end
end
