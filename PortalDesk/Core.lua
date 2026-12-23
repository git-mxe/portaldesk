local ADDON, ns = ...

local db, customers
local available = {}
local trade

local Send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
local Invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
local Uninvite = UninviteUnit or (C_PartyInfo and C_PartyInfo.UninviteUnit)
local ItemCount = (C_Item and C_Item.GetItemCount) or GetItemCount

local AD_COOLDOWN = 60
local PORTAL_STILL_USABLE = 8
local AD_EVERY_DEFAULT = 60
local AD_ECHO_WAIT = 3
local lastAd, lastHeard, lastTrade = 0, nil, 0
local TRADE_EVERY_DEFAULT = 60
local JOURNAL_KEEP = 2 * 24 * 3600
local JOURNAL_MAX = 400
local TRADE_ECHO_WAIT = 5
local pendingTrade
local yellNeedsClick = false
local yellBrokenTold = false
local pendingEcho
local switchToClicks
local LOW_RUNES = 5
local KICK_RETRY = 3
local kickNeedsClick = false
local TAG = "[PortalDesk] "
local AD_MAX = 255 - #TAG

local function print(msg)
  DEFAULT_CHAT_FRAME:AddMessage("|cff8ab4f8PortalDesk|r " .. msg)
end
ns.print = print

local function money(c) return ns.FormatMoney(c) end

local function isSecret(...)
  if not issecretvalue then return false end
  for i = 1, select("#", ...) do
    if issecretvalue((select(i, ...))) then return true end
  end
  return false
end

local function keyOf(name)
  if not name or name == "" then return nil end
  return Ambiguate(name, "short"):lower()
end

local myKey

-- GUIDs match across every API. Names don't on WoW Forever: chat and the party list give
-- "First-Last" but UnitName gives only "First", so names are the fallback
local function isMe(sender, guid)
  if guid and guid ~= "" then return guid == UnitGUID("player") end
  return keyOf(sender) == myKey
end

local function knows(id)
  if IsPlayerSpell and IsPlayerSpell(id) then return true end
  if C_SpellBook and C_SpellBook.IsSpellKnown and C_SpellBook.IsSpellKnown(id) then return true end
  if IsSpellKnown and IsSpellKnown(id) then return true end
  return false
end

local function rebuildAvailable()
  wipe(available)
  for _, d in ipairs(ns.DESTINATIONS) do
    for _, id in ipairs(d.spells) do
      if knows(id) then
        d.known = id
        available[#available + 1] = d
        break
      end
    end
  end
end
ns.available = available

local function destByKey(key)
  for _, d in ipairs(available) do
    if d.key == key then return d end
  end
end

ns.DestByKey = destByKey

local function destBySpell(id)
  for _, d in ipairs(ns.DESTINATIONS) do
    for _, s in ipairs(d.spells) do
      if s == id then return d end
    end
  end
end

local function destList()
  local names = {}
  for _, d in ipairs(available) do names[#names + 1] = d.short end
  return table.concat(names, ", ")
end

-- everything PortalDesk says carries its name
local function say(msg, chan, target) Send((TAG .. msg):sub(1, 255), chan, nil, target) end
local function party(msg) if IsInGroup() then say(msg, "PARTY") end end
local function whisper(c, msg) say(msg, "WHISPER", c.full) end

local function note(msg)
  local log = db.log
  log[#log + 1] = date("%H:%M:%S ") .. msg
  while #log > 300 do table.remove(log, 1) end
end

local function credit(field, n)
  db.session[field] = db.session[field] + n
  db.lifetime[field] = db.lifetime[field] + n
end

local ignoredNoted = {}

-- one entry per customer for the ledger window; c.jid points at it across reloads
local function entryOf(c)
  if not c.jid then return end
  for i = #db.journal, 1, -1 do
    if db.journal[i].id == c.jid then return db.journal[i] end
  end
end

local function jot(c, field, value)
  local e = entryOf(c)
  if e then e[field] = value end
end

local function pruneJournal()
  local cutoff, j = time() - JOURNAL_KEEP, db.journal
  while #j > 0 and (j[1].t < cutoff or #j > JOURNAL_MAX) do table.remove(j, 1) end
end

local function blacklist(c, reason)
  if db.blacklist[c.key] or db.friends[c.key] or not db.autoBlacklist then return end
  jot(c, "blacklisted", reason)
  db.blacklist[c.key] = { name = c.name, reason = reason, t = time() }
  note("Blacklisted " .. c.name .. ": " .. reason)
  print("Blacklisted " .. c.name .. " (" .. reason .. "). /pd unblock " .. c.name .. " to undo.")
end

local function findCustomer(id)
  if not id then return end
  for _, c in ipairs(customers) do
    if id.guid and c.guid == id.guid then return c end
  end
  local c = id.key and ns.Find(customers, id.key)
  if c or not id.first then return c end
  local only
  for _, x in ipairs(customers) do
    if x.name:lower():match("^[^ ]+") == id.first then
      if only then return end
      only = x
    end
  end
  return only
end

local function idOfUnit(unit)
  local first = UnitName(unit)
  if not first or first == "" then return end
  return { guid = UnitGUID(unit), key = keyOf(GetUnitName(unit, true)), first = first:lower() }
end

local function addCustomer(full, status, ask, guid)
  local key = keyOf(full)
  if not key or isMe(full, guid) then return end
  if db.blacklist[key] then
    if not ignoredNoted[key] then
      ignoredNoted[key] = true
      note("Ignored " .. Ambiguate(full, "short") .. " (blacklisted)")
    end
    return
  end
  local c = findCustomer({ guid = guid, key = key })
  if c then return c, false end
  c = { key = key, full = full, name = Ambiguate(full, "short"), status = status, t = time(), paid = 0, ask = ask,
    guid = guid }
  customers[#customers + 1] = c
  db.journalNext = (db.journalNext or 0) + 1
  c.jid = db.journalNext
  db.journal[#db.journal + 1] = { id = c.jid, t = c.t, name = c.name, ask = ask }
  pruneJournal()
  note("Picked up " .. c.name .. ": " .. (ask or ""))
  return c, true
end

local function setDestination(c, msg)
  if c.status == "ported" or c.status == "done" then return end
  local dest, tied = ns.MatchDestination(msg, available)
  if dest then
    if c.status == "stale" then c.status, c.t = "joined", time() end
    c.dest = dest.key
    jot(c, "dest", dest.label)
  elseif #tied > 1 then
    local names = {}
    for _, d in ipairs(tied) do names[#names + 1] = d.label end
    party("Which one, " .. table.concat(names, " or ") .. "?")
  end
end

local function partyUnits()
  local units = {}
  for i = 1, GetNumSubgroupMembers() do
    local id = idOfUnit("party" .. i)
    local c = findCustomer(id)
    local k = c and c.key or id and id.key
    if k then units[k] = "party" .. i end
  end
  return units
end

function ns.InTradeRange(c)
  local unit = partyUnits()[c.key]
  return unit ~= nil and CheckInteractDistance(unit, 2) and true or false
end

local function syncRoster()
  local present = partyUnits()
  for i = #customers, 1, -1 do
    local c = customers[i]
    if c.status == "invited" and present[c.key] then
      c.status, c.t = "joined", time()
      note(c.name .. " joined")
      if db.friends[c.key] then
        c.status, c.free = "paid", true
        note(c.name .. " is on your friends list: free portal")
      end
      if not c.dest then party("Where to, " .. c.name .. "? I do " .. destList() .. ".") end
    elseif ns.InGroup(c) and not present[c.key] then
      if (c.status == "ported" or c.status == "done") and c.paid == 0 and not c.reason then
        blacklist(c, "took a portal without paying")
      end
      if c.status == "paid" then
        print(c.name .. " left after paying " .. money(c.paid) .. " without a portal.")
      end
      note(c.name .. " left the group (" .. c.status .. ")")
      table.remove(customers, i)
    end
  end
end

local function readTrade()
  if not trade then return end
  trade.money = GetTargetTradeMoney() or 0
  local offers = (GetPlayerTradeMoney() or 0) > 0
  for i = 1, 6 do
    if GetTradePlayerItemInfo(i) then offers = true end
  end
  trade.playerOffers = offers
end

local function settleTrade(t)
  local amount = GetMoney() - t.startMoney
  if amount <= 0 then return note("Trade with " .. t.name .. " closed, no gold received") end
  credit("earned", amount)
  local c = ns.Find(customers, t.key)
  if not c then
    credit("sales", 1)
    return note("Received " .. money(amount) .. " from " .. tostring(t.name) .. " (not on the customer list)")
  end
  note("Received " .. money(amount) .. " from " .. c.name)
  if c.paid == 0 then credit("sales", 1) end
  c.paid = c.paid + amount
  jot(c, "paid", c.paid)
  if c.status == "paid" or c.status == "ported" or c.status == "done" or c.paid < db.price then return end
  local left = ns.PortalUpFor(c.dest)
  if left and left >= PORTAL_STILL_USABLE then
    c.status, c.t = "ported", time() - (ns.PORTAL_LIFE - left)
    local d = destByKey(c.dest)
    party("Portal to " .. d.label .. " is up.")
    return note(c.name .. " paid while the " .. d.label .. " portal was up: no recast")
  end
  c.status, c.t = "paid", time()
end

local function applyRunePrice()
  if not db.runePrice then return end
  for _, s in ipairs({ db.session, db.lifetime }) do
    if s.unpricedRunes > 0 then
      s.runeCost = s.runeCost + s.unpricedRunes * db.runePrice
      s.unpricedRunes = 0
    end
  end
end

local runesBefore

local SERVED = { joined = true, stale = true, paid = true }
local openPortals = {}

-- seconds left on the portal you opened to dest, or nil if none is open
function ns.PortalUpFor(dest)
  local t = dest and openPortals[dest]
  local left = t and ns.PORTAL_LIFE - (time() - t)
  if left and left > 0 then return left end
end

local function onPortalCast(d)
  local now = time()
  for _, c in ipairs(customers) do
    if SERVED[c.status] and c.dest == d.key then
      c.status, c.t = "ported", now
      jot(c, "ported", true)
    end
  end
  openPortals[d.key] = now
  note("Cast portal to " .. d.label)
  credit("ports", 1)
  party("Portal to " .. d.label .. " is up. Thanks for your business!")
  local before = runesBefore
  runesBefore = nil
  if before then
    C_Timer.After(1.5, function()
      local used = before - ItemCount(ns.RUNE_OF_PORTALS)
      if used > 0 then
        credit("runes", used)
        if db.runePrice then
          credit("runeCost", used * db.runePrice)
        else
          credit("unpricedRunes", used)
        end
        ns.Refresh()
      end
    end)
  end
end

local function scanMerchant()
  for i = 1, GetMerchantNumItems() do
    if GetMerchantItemID(i) == ns.RUNE_OF_PORTALS then
      local price, stack
      if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
        local info = C_MerchantFrame.GetItemInfo(i)
        if info then price, stack = info.price, info.stackCount end
      end
      if not price then
        local _
        _, _, price, stack = GetMerchantItemInfo(i)
      end
      if price and price > 0 then
        db.runePrice = math.floor(price / math.max(stack or 1, 1))
        applyRunePrice()
      end
      return
    end
  end
end

-- WoW Forever asks you to confirm gold trades in a popup whose name we haven't seen,
-- so it's recognised by its wording, and only while a trade is open
local warningWhich
local function tradeWarning()
  local d = warningWhich and StaticPopup_FindVisible(warningWhich)
  if not d then warningWhich = nil end
  return d
end

local WARNING_WORDS = { "trade", "gold", "money", "rmt" }
hooksecurefunc("StaticPopup_Show", function(which)
  local info = StaticPopupDialogs and StaticPopupDialogs[which]
  local text = tostring(info and info.text or "")
  note("Popup: " .. tostring(which) .. " (" .. text:sub(1, 80) .. ")")
  if not trade then return end
  local s = (tostring(which) .. " " .. text):lower()
  for _, w in ipairs(WARNING_WORDS) do
    if s:find(w, 1, true) then
      warningWhich = which
      return ns.Refresh()
    end
  end
end)

-- the warning's Accept stays locked for a few seconds; clicking it then does nothing
local function warningState()
  local d = tradeWarning()
  if not d then return end
  return d.button1:IsEnabled() and "ready" or "wait"
end

local function confirmTradeWarning()
  if warningState() ~= "ready" then return end
  local d = tradeWarning()
  warningWhich = nil
  d.button1:Click()
  note("Confirmed the trade warning")
end

local function env()
  local inRaid = IsInRaid()
  return {
    now = time(),
    price = db.price,
    kickNeedsClick = kickNeedsClick,
    inCombat = InCombatLockdown(),
    casting = UnitCastingInfo("player") ~= nil,
    canInvite = not inRaid and (not IsInGroup() or UnitIsGroupLeader("player")),
    partyCount = GetNumSubgroupMembers(),
    trade = trade,
    tradeWarning = warningState(),
  }
end

local function expire()
  for _, c in ipairs(ns.Expire(customers, time(), db.price)) do
    if c.status == "invited" then print(c.name .. " didn't accept the invite.") end
    jot(c, "gone", c.status == "invited" and "didn't accept the invite"
      or c.status == "asked" and "never said where to" or "waited too long")
  end
end

-- city sub-areas (Cleft of Shadow in Orgrimmar) have their own map; compare the zones they belong to
local ZONE_MAP_TYPE = 3
local function zoneOf(unit)
  if not (C_Map and C_Map.GetBestMapForUnit) then return end
  local id = C_Map.GetBestMapForUnit(unit)
  while id do
    local info = C_Map.GetMapInfo(id)
    if not info or info.mapType <= ZONE_MAP_TYPE then return id end
    id = info.parentMapID
  end
end

local function zoneName(id)
  local info = id and C_Map.GetMapInfo(id)
  return info and info.name or "another zone"
end

local function checkWhereabouts()
  local units = partyUnits()
  local mine = zoneOf("player")
  local now = time()
  local open = {}
  for key, t in pairs(openPortals) do
    if now - t <= ns.PORTAL_LIFE then open[key] = true end
  end
  for _, c in ipairs(customers) do
    local u = units[c.key]
    if u then
      local theirs = zoneOf(u)
      local here
      if mine and theirs then here = theirs == mine end
      local info = theirs and C_Map.GetMapInfo(theirs)
      local city = info and info.name and ns.MatchDestination(info.name, ns.DESTINATIONS)
      local verdict = ns.Whereabouts(c, { here = here, zone = city and city.key, visible = UnitIsVisible(u), open = open })
      c.away = verdict == "away" or nil
      if verdict == "here" then
        c.seenHere = true
      elseif verdict == "through" then
        c.status, c.t = "done", now
        note(c.name .. " took the portal")
      elseif verdict == "left" then
        c.status, c.t, c.reason = "done", now, "left"
        note(c.name .. " left for " .. zoneName(theirs) .. ", removing")
      elseif verdict == "elsewhere" then
        c.status, c.t, c.reason = "done", now, "elsewhere"
        whisper(c, "You're in " .. zoneName(theirs) .. ", my portals are in " .. zoneName(mine) .. ". Whisper me again when you're here.")
        note(c.name .. " is in " .. zoneName(theirs) .. ", removing")
      end
    end
  end
end

local function removeDue(fromClick)
  if InCombatLockdown() or (kickNeedsClick and not fromClick) then return end
  local now = time()
  for _, c in ipairs(ns.DueForRemoval(customers)) do
    if now - (c.kickedAt or 0) >= KICK_RETRY then
      if c.status == "stale" then blacklist(c, "joined and never paid") end
      if c.status == "done" and c.paid == 0 and not c.reason then
        blacklist(c, "took a portal without paying")
      end
      if c.paid > 0 and c.paid < db.price and not c.kickedAt then
        note(c.name .. " paid " .. money(c.paid) .. " of " .. money(db.price))
      end
      c.kickedAt = now
      Uninvite(c.full)
      note("Removed " .. c.name .. " (" .. (c.reason or c.status) .. ")")
    end
  end
end

local function autoInvite()
  expire()
  if not db.enabled or #available == 0 or InCombatLockdown() then return end
  local e = env()
  for c in function() return ns.NextInvite(customers, e) end do
    Invite(c.full)
    c.status, c.t = "invited", time()
    note("Invited " .. c.name)
    local d = c.dest and destByKey(c.dest)
    whisper(c, "Invite sent. " .. (d and ("Portal to " .. d.label .. ", ") or "Portals ")
      .. money(db.price) .. ", trade me.")
  end
end

local function tick()
  ns.CheckTradeAsk()
  expire()
  checkWhereabouts()
  removeDue(false)
  autoInvite()
  ns.AdTimer()
  ns.Refresh()
end

function ns.CurrentAction()
  if not db then return { kind = "idle", text = "Loading" } end
  if #available == 0 then return { kind = "blocked", text = "No portal spells known" } end
  expire()
  if not db.enabled then return { kind = "open", text = "Open shop" } end
  local a = ns.NextAction(customers, env())
  if a.kind == "cast" then
    local d = destByKey(a.dest)
    if not d then return { kind = "blocked", text = "Unknown portal for " .. a.who.name } end
    a.spell, a.text = d.known, "Portal: " .. d.label
  end
  return a
end

function ns.TradingWith() return trade and trade.key end

function ns.RemoveCustomer(c, block)
  if block then blacklist(c, "removed by you") end
  if ns.InGroup(c) or c.status == "invited" then Uninvite(c.full) end
  for i, x in ipairs(customers) do
    if x == c then table.remove(customers, i) break end
  end
  note("Removed " .. c.name .. " by hand")
  ns.Refresh()
end

-- a party slot, not a name: Forever's "First-Last" names don't survive targeting by name
local tradeAsk
local TRADE_OPEN_WAIT = 4

function ns.OpenTrade(c)
  local unit = partyUnits()[c.key]
  if unit then
    tradeAsk = { name = c.name, t = time() }
    note("Asked " .. c.name .. " to trade")
    InitiateTrade(unit)
  else
    print(c.name .. " isn't in your group yet.")
  end
end

-- runs inside the hardware event, so invite/accept/uninvite are allowed and the
-- secure template casts whatever spell we put in its attributes
function ns.OnPress(btn, _, down)
  btn:SetAttribute("type", nil)
  if InCombatLockdown() then return end
  if down ~= GetCVarBool("ActionButtonUseKeyDown") then return end
  ns.Chores()
  local a = ns.CurrentAction()
  if a.kind == "cast" then
    btn:SetAttribute("type", "spell")
    btn:SetAttribute("spell", a.spell)
  elseif a.kind == "accept" then
    AcceptTrade()
    confirmTradeWarning()
  elseif a.kind == "confirm" then
    confirmTradeWarning()
  elseif a.kind == "open" then
    SlashCmdList.PORTALDESK("on")
  elseif a.kind == "kick" then
    Uninvite(a.who.full)
    note("Removed " .. a.who.name)
  end
  C_Timer.After(0.1, ns.Refresh)
end

local function hereCity()
  local d = ns.MatchDestination(GetRealZoneText() or "", ns.DESTINATIONS)
  return d and d.key
end

-- portals worth offering: every one you know but the city you're standing in
local function forSale()
  local here, names = hereCity(), {}
  for _, d in ipairs(available) do
    if d.key ~= here then names[#names + 1] = d.short end
  end
  return table.concat(names, ", ")
end

-- a whisper that only says "inv" is someone who wants a portal but hasn't said where
local function onWhisper(msg, sender, guid)
  local c = findCustomer({ guid = guid, key = keyOf(sender) })
  if c and ns.InGroup(c) then return setDestination(c, msg) end
  local order = ns.ReadOrder(msg, available, true, hereCity())
  if not order then return end
  if order.ask then
    if c then return end
    c = addCustomer(sender, "asked", msg, guid)
    if c then whisper(c, "Where to? I do " .. forSale() .. ", " .. money(db.price) .. ". Whisper me the city.") end
    return
  end
  local fresh
  c, fresh = addCustomer(sender, "queued", msg, guid)
  if not c then return end
  if c.status == "asked" then
    c.status, c.t, fresh = "queued", time(), true
    c.ask = c.ask .. " / " .. msg
  end
  local dest = order.dest
  if dest then c.dest = dest.key; jot(c, "dest", dest.label) end
  autoInvite()
  if fresh and c.status == "queued" then
    local n = 0
    for _, x in ipairs(customers) do if x.status == "queued" then n = n + 1 end end
    whisper(c, "Portals " .. money(db.price) .. ". My group is full, you're #" .. n
      .. " in line and will get an invite when a spot opens.")
  end
end

local function onPublic(msg, sender, guid)
  local ok, dest = ns.IsPortalRequest(msg, available, false, hereCity())
  if not ok then return end
  local c = addCustomer(sender, "queued", msg, guid)
  if c and not c.dest and dest then c.dest = dest.key; jot(c, "dest", dest.label) end
  autoInvite()
end

local function onParty(msg, sender, guid)
  local c = findCustomer({ guid = guid, key = keyOf(sender) })
  if c then setDestination(c, msg) end
end

local f = CreateFrame("Frame")
local handlers = {}

function handlers.ADDON_LOADED(name)
  if name ~= ADDON then return end
  PortalDeskDB = PortalDeskDB or {}
  db = PortalDeskDB
  if db.enabled == nil then db.enabled = true end
  db.price = db.price or 5000
  if db.autoAd == nil then db.autoAd = true end
  if not db.adEvery or db.adEvery == 180 then db.adEvery = AD_EVERY_DEFAULT end
  if not db.tradeEvery or db.tradeEvery == 300 then db.tradeEvery = TRADE_EVERY_DEFAULT end
  db.journal = db.journal or {}
  pruneJournal()
  yellNeedsClick = db.yellNeedsClick == true
  db.session = db.session or ns.NewSession(time())
  db.lifetime = db.lifetime or ns.NewSession(time())
  db.history = db.history or {}
  db.customers = db.customers or {}
  db.log = db.log or {}
  db.blacklist = db.blacklist or {}
  db.friends = db.friends or {}
  db.words = db.words or {}
  for _, kind in ipairs({ "want", "ignore" }) do
    db.words[kind] = db.words[kind] or {}
    db.words[kind].off = db.words[kind].off or {}
    db.words[kind].extra = db.words[kind].extra or {}
  end
  ns.SetWords(db.words)
  db.listen = db.listen or {}
  for _, k in ipairs({ "whisper", "say", "channel" }) do
    if db.listen[k] == nil then db.listen[k] = true end
  end
  if db.autoBlacklist == nil then db.autoBlacklist = true end
  -- before 1.10 the trade window's first-name-only partner never matched, so payers were blacklisted
  if not db.paidBlacklistFixed then
    db.paidBlacklistFixed = true
    local log = table.concat(db.log, "\n")
    for key, b in pairs(db.blacklist) do
      local first = b.reason == "took a portal without paying" and b.name:match("^[^ ]+")
      if first and log:find("Received [^\n]* from " .. first:gsub("%p", "%%%0") .. " %(") then
        db.blacklist[key] = nil
        note("Unblocked " .. b.name .. ": the log shows they paid")
      end
    end
  end
  customers = db.customers
  db.sellFood, db.foodPrice = nil, nil
  for _, s in ipairs({ db.session, db.lifetime }) do
    s.runesBought, s.runeSpend = s.runesBought or 0, s.runeSpend or 0
    s.foodEarned, s.foodSales = nil, nil
  end
  for i = #customers, 1, -1 do
    local c = customers[i]
    if c.status == "buyer" then
      table.remove(customers, i)
    else
      c.key, c.want, c.wantsFood = keyOf(c.full), nil, nil
    end
  end
  ns.db = db
end

-- your own key presses and clicks on the game world are the only moments WoW lets an addon
-- yell; chores ride along on them. Keys still reach the game, and typing in chat is never seen.
local worldHooked, keysHooked = false, false
local function hookInput()
  if not worldHooked then
    worldHooked = true
    WorldFrame:HookScript("OnMouseDown", function() ns.Chores() end)
    if TradeFrameTradeButton then TradeFrameTradeButton:HookScript("OnClick", function() ns.Chores() end) end
  end
  if keysHooked or InCombatLockdown() then return end
  keysHooked = true
  local keys = CreateFrame("Frame", nil, UIParent)
  keys:SetSize(1, 1)
  keys:SetPoint("TOPLEFT")
  keys:SetScript("OnKeyDown", function() ns.Chores() end)
  local ok = pcall(function()
    keys:EnableKeyboard(true)
    keys:SetPropagateKeyboardInput(true)
  end)
  if not ok then
    keys:EnableKeyboard(false)
    note("Key presses can't carry the advert on this client; world clicks and PortalDesk buttons still do")
  end
end

function handlers.PLAYER_LOGIN()
  myKey = keyOf(UnitName("player"))
  rebuildAvailable()
  ns.CreateUI()
  syncRoster()
  C_Timer.NewTicker(1, tick)
  hookInput()
end

function handlers.SPELLS_CHANGED() rebuildAvailable(); ns.Refresh() end
function handlers.GROUP_ROSTER_UPDATE() syncRoster(); tick() end
handlers.PLAYER_ENTERING_WORLD = handlers.GROUP_ROSTER_UPDATE

function handlers.CHAT_MSG_WHISPER(msg, sender, ...)
  if db.enabled and db.listen.whisper then onWhisper(msg, sender, select(10, ...)); ns.Refresh() end
end
function handlers.CHAT_MSG_CHANNEL(msg, sender, ...)
  if db.enabled and db.listen.channel then onPublic(msg, sender, select(10, ...)); ns.Refresh() end
end
function handlers.CHAT_MSG_SAY(msg, sender, ...)
  if db.enabled and db.listen.say then onPublic(msg, sender, select(10, ...)); ns.Refresh() end
end
handlers.CHAT_MSG_YELL = handlers.CHAT_MSG_SAY
function handlers.CHAT_MSG_PARTY(msg, sender, ...) onParty(msg, sender, select(10, ...)); tick() end
handlers.CHAT_MSG_PARTY_LEADER = handlers.CHAT_MSG_PARTY

local function tradePartner()
  local id = idOfUnit("NPC")
  if not id then return end
  local c = findCustomer(id)
  if c then return c.key, c.name end
  note("Trade partner " .. tostring(UnitName("NPC")) .. " matched no customer (full name "
    .. tostring(GetUnitName("NPC", true)) .. ")")
  return id.key, UnitName("NPC")
end

-- WoW's own reasons a trade didn't happen ("busy", "too far", throttles) only show as red error text
function handlers.UI_ERROR_MESSAGE(a, b)
  local msg = type(a) == "number" and b or a
  if type(msg) ~= "string" then return end
  if tradeAsk or trade or msg:lower():find("trade") then
    note("WoW said: " .. msg .. (tradeAsk and (" (asking " .. tradeAsk.name .. " to trade)") or ""))
  end
end

function ns.CheckTradeAsk()
  if tradeAsk and time() - tradeAsk.t >= TRADE_OPEN_WAIT then
    note("Trade with " .. tradeAsk.name .. " never opened")
    print("The trade with " .. tradeAsk.name .. " didn't open. If WoW said why, it's in /pd log.")
    tradeAsk = nil
  end
end

function handlers.TRADE_SHOW()
  tradeAsk = nil
  local key, name = tradePartner()
  trade = { key = key, name = name, startMoney = GetMoney(), money = 0,
    playerOffers = false, weAccepted = false, warned = false }
  note("Trade opened with " .. tostring(name))
  readTrade()
  ns.Refresh()
end

local inviteResults = {}
for _, r in ipairs({ { ERR_DECLINE_GROUP_S, "declined" }, { ERR_ALREADY_IN_GROUP_S, "in a group" } }) do
  if r[1] then
    local pattern = "^" .. r[1]:gsub("[%^%$%(%)%.%[%]%*%+%-%?]", "%%%0"):gsub("%%s", "(.+)") .. "$"
    inviteResults[#inviteResults + 1] = { pattern = pattern, why = r[2] }
  end
end

local function customerNamed(name)
  return findCustomer({ key = keyOf(name), first = name:match("^[^ -]+"):lower() })
end

-- someone who won't or can't join is dropped; whispering again makes them a new customer
local function dropUnjoinable(c, why)
  for i, x in ipairs(customers) do
    if x == c then table.remove(customers, i) break end
  end
  jot(c, "gone", why)
  note(c.name .. ": " .. why .. ", removed")
end

function handlers.CHAT_MSG_SYSTEM(msg)
  if msg:lower():find("trade") then note("System: " .. msg) end
  for _, r in ipairs(inviteResults) do
    local name = msg:match(r.pattern)
    if name then
      local c = customerNamed(name)
      if c and c.status == "invited" then
        dropUnjoinable(c, r.why)
        if r.why == "in a group" then whisper(c, "You're already in a group. Leave it and whisper me again.") end
        autoInvite()
        ns.Refresh()
      end
      return
    end
  end
end

function handlers.PARTY_INVITE_REQUEST(name)
  local c = name and customerNamed(name)
  if not c or ns.InGroup(c) then return end
  dropUnjoinable(c, "invited you instead of joining")
  autoInvite()
  ns.Refresh()
end

function ns.ReInvite(c)
  Invite(c.full)
  c.status, c.t = "invited", time()
  note("Invited " .. c.name .. " by hand")
  ns.Refresh()
end

function handlers.TRADE_MONEY_CHANGED() readTrade(); ns.Refresh() end
handlers.TRADE_PLAYER_ITEM_CHANGED = handlers.TRADE_MONEY_CHANGED

function handlers.TRADE_ACCEPT_UPDATE(playerAccepted, targetAccepted)
  if not trade then return end
  if not trade.key then trade.key, trade.name = tradePartner() end
  readTrade()
  trade.weAccepted = playerAccepted == 1
  local c = ns.Find(customers, trade.key)
  local due = c and ns.AmountDue(c, db.price)
  if c and targetAccepted == 1 and due > 0 and trade.money < due and not trade.warned then
    trade.warned = true
    whisper(c, "That's " .. money(due) .. ", you offered " .. money(trade.money) .. ".")
  end
  ns.Refresh()
end

-- TRADE_CLOSED can fire twice; the first one takes the trade. The delay lets GetMoney catch up.
function handlers.TRADE_CLOSED()
  local t = trade
  trade = nil
  if t then C_Timer.After(1, function() settleTrade(t); tick() end) end
  ns.Refresh()
end

function handlers.UNIT_SPELLCAST_START(_, _, spellID)
  if destBySpell(spellID) then runesBefore = ItemCount(ns.RUNE_OF_PORTALS) end
  ns.Refresh()
end

function handlers.UNIT_SPELLCAST_SUCCEEDED(_, _, spellID)
  local d = destBySpell(spellID)
  if d then onPortalCast(d) end
  tick()
end

function handlers.UNIT_SPELLCAST_STOP() ns.Refresh() end
handlers.UNIT_SPELLCAST_FAILED = handlers.UNIT_SPELLCAST_STOP
handlers.UNIT_SPELLCAST_INTERRUPTED = handlers.UNIT_SPELLCAST_STOP

function handlers.ADDON_ACTION_BLOCKED(addon, func)
  if addon ~= ADDON then return end
  if tostring(func):find("SendChatMessage") then
    pendingEcho = nil
    return switchToClicks("blocked by WoW")
  end
  if not tostring(func):find("Uninvite") or kickNeedsClick then return end
  kickNeedsClick = true
  note("WoW blocked removing people without a click; removals now ride on your clicks")
  for _, c in ipairs(customers) do c.kickedAt = nil end
  print("WoW won't let PortalDesk remove people by itself here. They'll be removed on your next click of a portal or the main button.")
end
handlers.ADDON_ACTION_FORBIDDEN = handlers.ADDON_ACTION_BLOCKED

local runesAtVendor

function handlers.MERCHANT_SHOW()
  scanMerchant()
  runesAtVendor = ItemCount(ns.RUNE_OF_PORTALS)
  ns.Refresh()
end

function handlers.MERCHANT_CLOSED()
  if not runesAtVendor then return end
  local bought = ItemCount(ns.RUNE_OF_PORTALS) - runesAtVendor
  runesAtVendor = nil
  if bought <= 0 then return end
  credit("runesBought", bought)
  if db.runePrice then credit("runeSpend", bought * db.runePrice) end
  note("Bought " .. bought .. " Rune of Portals")
  ns.Refresh()
end

function handlers.BAG_UPDATE_DELAYED() ns.Refresh() end
function handlers.PLAYER_REGEN_DISABLED() ns.Refresh() end
function handlers.PLAYER_REGEN_ENABLED() hookInput(); ns.Refresh() end

local unitEvents = {
  UNIT_SPELLCAST_START = true, UNIT_SPELLCAST_SUCCEEDED = true, UNIT_SPELLCAST_STOP = true,
  UNIT_SPELLCAST_FAILED = true, UNIT_SPELLCAST_INTERRUPTED = true,
}
local chatEvents = {
  CHAT_MSG_WHISPER = true, CHAT_MSG_CHANNEL = true, CHAT_MSG_SAY = true, CHAT_MSG_YELL = true,
  CHAT_MSG_PARTY = true, CHAT_MSG_PARTY_LEADER = true,
}

for event in pairs(handlers) do
  if unitEvents[event] then f:RegisterUnitEvent(event, "player") else f:RegisterEvent(event) end
end

f:SetScript("OnEvent", function(_, event, ...)
  if chatEvents[event] then
    local msg, sender = ...
    if isSecret(msg, sender) then return end
    if isMe(sender, select(12, ...)) then
      if event == "CHAT_MSG_YELL" then ns.AdHeard() end
      if event == "CHAT_MSG_CHANNEL" then ns.TradeHeard() end
      return
    end
  end
  if not db and event ~= "ADDON_LOADED" then return end
  handlers[event](...)
end)


function ns.AdText()
  if db.adText then return db.adText end
  local text = "WTS mage portals " .. money(db.price) .. ": " .. forSale() .. ". Whisper me your city for an invite!"
  return text:sub(1, AD_MAX)
end

function ns.AdDue()
  return db.enabled and db.autoAd and time() - lastAd >= db.adEvery
end

function ns.AdCooldown()
  return math.max(0, AD_COOLDOWN - (time() - lastAd))
end

function ns.AdState()
  return {
    auto = not yellNeedsClick,
    due = ns.AdDue(),
    nextIn = math.max(0, db.adEvery - (time() - lastAd)),
    heardAgo = lastHeard and time() - lastHeard,
  }
end

function switchToClicks(reason)
  if yellNeedsClick then return end
  yellNeedsClick = true
  db.yellNeedsClick = true
  note("Timed adverts don't work here (" .. reason .. ")")
  print("WoW won't let PortalDesk yell on a timer here. When Advertise turns orange, your next click sends it.")
end

-- you hear your own yells, so an advert that never shows up in chat was stopped by WoW
function ns.TradeHeard()
  if not pendingTrade then return end
  pendingTrade = nil
  note("Trade advert seen in chat")
end

function ns.AdTimer()
  if pendingTrade and time() - pendingTrade >= TRADE_ECHO_WAIT then
    pendingTrade = nil
    note("Trade advert didn't show up in chat")
  end
  if pendingEcho and time() - pendingEcho.t >= AD_ECHO_WAIT then
    local byTimer = pendingEcho.byTimer
    pendingEcho = nil
    note("Advert didn't show up in chat")
    if byTimer then
      switchToClicks("no echo")
    elseif not yellBrokenTold then
      yellBrokenTold = true
      print("Your advert didn't show up in chat even from a click. Paste /pd log to whoever maintains PortalDesk.")
    end
  end
  if not yellNeedsClick and ns.AdDue() then ns.Advertise(true) end
end

function ns.AdHeard()
  if not pendingEcho then return end
  if not lastHeard then
    note(pendingEcho.byTimer and "Advert seen in chat: timed adverts work here" or "Advert seen in chat")
  end
  pendingEcho = nil
  lastHeard = time()
end

function ns.Chores()
  removeDue(true)
  if yellNeedsClick and ns.AdDue() then ns.Advertise() end
end

-- the city's Trade channel, not "Trade (Services)"; there is none outside cities
local function tradeChannel()
  for i = 1, 20 do
    local id, name = GetChannelName(i)
    local n = (name or ""):lower()
    if id and id > 0 and n:match("^trade") and not n:find("service") then return id end
  end
end

function ns.Advertise(byTimer)
  if not byTimer then
    local wait = ns.AdCooldown()
    if wait > 0 then return print("Next advert in " .. wait .. "s.") end
  end
  lastAd = time()
  pendingEcho = { t = lastAd, byTimer = byTimer }
  local text = ns.AdText()
  say(text, "YELL")
  note(byTimer and "Advertised (timer)" or "Advertised")
  -- channel messages need a click, like yells; less often than yells so Trade isn't spammed
  local ch = not byTimer and db.adTrade ~= false and tradeChannel()
  if ch and time() - lastTrade >= db.tradeEvery then
    lastTrade, pendingTrade = time(), time()
    say(text, "CHANNEL", ch)
    note("Advertised in Trade")
  end
  ns.Refresh()
end

local function setMoney(field, arg, label)
  local v = ns.ParseMoney(arg)
  if not v or v <= 0 then return print("Usage: /pd " .. label .. " 50s") end
  db[field] = v
  if field == "runePrice" then applyRunePrice() end
  print(label .. " set to " .. money(v) .. ".")
end

function ns.RuneStock()
  local count = ItemCount(ns.RUNE_OF_PORTALS) or 0
  local each = db.runePrice
  return {
    count = count,
    each = each,
    cost = each and count * each,
    sales = count * db.price,
    profit = each and count * (db.price - each),
    low = count < LOW_RUNES,
  }
end

-- what the ledger window shows: this session's totals and every customer from the last two days
function ns.LedgerView()
  local s, now = db.session, time()
  local hours = (now - s.start) / 3600
  local v = { earned = s.earned, sales = s.sales, ports = s.ports, start = s.start,
    perHour = hours >= 0.1 and math.floor(s.earned / hours) or nil,
    customers = 0, paid = 0, blacklisted = 0, entries = {} }
  for i = #db.journal, 1, -1 do
    local e = db.journal[i]
    v.entries[#v.entries + 1] = e
    if e.t >= s.start then
      v.customers = v.customers + 1
      if (e.paid or 0) >= db.price then v.paid = v.paid + 1 end
      if e.blacklisted then v.blacklisted = v.blacklisted + 1 end
    end
  end
  return v
end

function ns.LedgerLines(name, s)
  local lines = {
    string.format("%s: earned %s", name, money(s.earned)),
    string.format("  Portals: %d sold, %d cast", s.sales, s.ports),
  }
  return lines
end

local function report(name, s)
  for _, line in ipairs(ns.LedgerLines(name, s)) do print(line) end
end

local function runeReport()
  local r = ns.RuneStock()
  print(string.format("In your bags: %d Rune of Portals.", r.count))
  if r.each then
    print(string.format("They cost %s (%s each). Sold as portals at %s they bring in %s, a profit of %s.",
      money(r.cost), money(r.each), money(db.price), money(r.sales), money(r.profit)))
  else
    print(string.format("Sold as portals at %s they bring in %s. Visit a reagent vendor so I know what they cost.",
      money(db.price), money(r.sales)))
  end
end

function ns.Block(name)
  local key = keyOf(name)
  if not key then return end
  db.blacklist[key] = { name = Ambiguate(name, "short"), reason = "blocked by you", t = time() }
  db.friends[key] = nil
  note("Blacklisted " .. name .. " by hand")
end

function ns.Unblock(key)
  db.blacklist[key] = nil
  ignoredNoted[key] = nil
end

function ns.AddFriend(name)
  local key = keyOf(name)
  if not key then return end
  db.friends[key] = { name = Ambiguate(name, "short"), t = time() }
  ns.Unblock(key)
end

function ns.RemoveFriend(key) db.friends[key] = nil end

function ns.WordsChanged() ns.SetWords(db.words) end

SLASH_PORTALDESK1, SLASH_PORTALDESK2 = "/pd", "/portaldesk"
SlashCmdList.PORTALDESK = function(input)
  local cmd, arg = (input or ""):match("^%s*(%S*)%s*(.-)%s*$")
  cmd = cmd:lower()
  if cmd == "" then
    ns.ToggleUI()
  elseif cmd == "on" or cmd == "off" then
    local opening = cmd == "on" and not db.enabled
    db.enabled = cmd == "on"
    print(db.enabled and "Shop open." or "Shop closed.")
    if opening and db.autoAd then ns.Advertise() end
  elseif cmd == "autoad" then
    if arg == "on" or arg == "off" then db.autoAd = arg == "on" end
    print(db.autoAd and ("Advert goes out every " .. db.adEvery .. "s while the shop is open.")
      or "Advert only when you click Advertise.")
  elseif cmd == "price" then
    setMoney("price", arg, "price")
  elseif cmd == "rune" then
    setMoney("runePrice", arg, "rune")
  elseif cmd == "ledger" then
    report("Session", db.session)
    report("All time", db.lifetime)
    runeReport()
  elseif cmd == "frame" then
    local f = GetMouseFoci and GetMouseFoci()[1] or GetMouseFocus and GetMouseFocus()
    local names = {}
    while f do
      names[#names + 1] = f:GetName() or "(unnamed)"
      f = f:GetParent()
    end
    local line = "Under mouse: " .. (#names > 0 and table.concat(names, " < ") or "nothing")
    note(line)
    print(line)
  elseif cmd == "runes" then
    runeReport()
  elseif cmd == "adevery" then
    local m = tonumber(arg)
    if not m or m < 60 then return print("Usage: /pd adevery 60  (seconds, at least 60)") end
    db.adEvery = math.floor(m)
    print("Advert every " .. db.adEvery .. "s while the shop is open.")
  elseif cmd == "trade" then
    local m = tonumber(arg)
    if arg == "on" or arg == "off" then db.adTrade = arg == "on"
    elseif m and m >= 60 then db.adTrade, db.tradeEvery = true, math.floor(m)
    elseif arg ~= "" then return print("Usage: /pd trade on | off | <seconds, at least 60>") end
    print(db.adTrade == false and "Adverts stay out of Trade chat."
      or ("Adverts also go to Trade chat in cities, at most every " .. db.tradeEvery .. "s."))
  elseif cmd == "reset" then
    table.insert(db.history, 1, db.session)
    while #db.history > 30 do table.remove(db.history) end
    db.session = ns.NewSession(time())
    print("New session started.")
  elseif cmd == "log" then
    local n = tonumber(arg) or 20
    for i = math.max(1, #db.log - n + 1), #db.log do print(db.log[i]) end
  elseif cmd == "ad" then
    ns.Advertise()
  elseif cmd == "adtext" then
    db.adText = (arg ~= "" and arg:lower() ~= "reset") and arg:sub(1, AD_MAX) or nil
    print("Advert: " .. ns.AdText())
  elseif cmd == "remove" then
    local c = ns.Find(customers, keyOf(arg))
    if not c then return print("No customer called " .. arg .. ".") end
    ns.RemoveCustomer(c, false)
    print("Removed " .. c.name .. ".")
  elseif cmd == "blocked" then
    local n = 0
    for _, b in pairs(db.blacklist) do
      n = n + 1
      print(b.name .. ": " .. b.reason .. " (" .. date("%d %b", b.t) .. ")")
    end
    if n == 0 then print("Nobody is blacklisted.") end
  elseif cmd == "unblock" or cmd == "block" then
    local key = keyOf(arg)
    if not key then return print("Usage: /pd " .. cmd .. " <name>") end
    if cmd == "block" then ns.Block(arg) else ns.Unblock(key) end
    print(arg .. (cmd == "block" and " blacklisted." or " removed from the blacklist."))
  elseif cmd == "friend" or cmd == "unfriend" then
    local key = keyOf(arg)
    if not key then return print("Usage: /pd " .. cmd .. " <name>") end
    if cmd == "friend" then ns.AddFriend(arg) else ns.RemoveFriend(key) end
    print(arg .. (cmd == "friend" and " added to your friends list: free portals, never blacklisted."
      or " removed from your friends list."))
  elseif cmd == "options" or cmd == "config" or cmd == "settings" then
    ns.ToggleOptions()
  elseif cmd == "list" then
    print(#available > 0 and ("Portals: " .. destList()) or "No portal spells known.")
  elseif cmd == "clear" then
    wipe(customers)
    print("Customer list cleared.")
  else
    print("/pd  show or hide · on | off · price 50s · rune 10s · ledger · log [n] · reset · list · clear")
    print("/pd  ad · adtext <text> | reset · autoad on | off · adevery <seconds> · trade on | off | <seconds> · runes")
    print("/pd  remove <name> · blocked · block <name> · unblock <name> · friend <name> · unfriend <name>")
    print("/pd  options: all of the above in a window")
  end
  ns.Refresh()
end

BINDING_HEADER_PORTALDESK = "PortalDesk"
_G["BINDING_NAME_CLICK PortalDeskActionButton:LeftButton"] = "Next action (trade, portal, remove)"
_G["BINDING_NAME_CLICK PortalDeskAdButton:LeftButton"] = "Advertise"
