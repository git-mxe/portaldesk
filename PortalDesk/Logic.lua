local _, ns = ...

ns.PORTAL_LIFE = 60
ns.INVITE_TIMEOUT = 60
ns.QUEUE_TIMEOUT = 300
ns.IDLE_TIMEOUT = 180
ns.MAX_PARTY = 4

local IN_GROUP = { joined = true, paid = true, ported = true, stale = true, done = true }
local UNPAID_IN_GROUP = { joined = true, stale = true }

local function inGroup(c) return IN_GROUP[c.status] == true end
ns.InGroup = inGroup

-- w.here is nil when either zone is unknown; w.open holds destinations with a portal up right now.
-- Arriving in one of those cities after being here means they used the portal, paid or not.
function ns.Whereabouts(c, w)
  if c.status == "ported" and not w.visible then return "through" end
  if w.here == nil then return end
  if w.here then return "here" end
  if c.seenHere and w.zone and w.open[w.zone] and (c.status == "paid" or c.status == "ported" or UNPAID_IN_GROUP[c.status]) then
    return "through"
  end
  if UNPAID_IN_GROUP[c.status] then return c.seenHere and "left" or "elsewhere" end
  if c.status == "paid" then return "away" end
end

function ns.Expire(customers, now, price)
  local dropped = {}
  for i = #customers, 1, -1 do
    local c = customers[i]
    local age = now - c.t
    if (c.status == "queued" or c.status == "asked") and age >= ns.QUEUE_TIMEOUT
      or c.status == "invited" and age >= ns.INVITE_TIMEOUT then
      table.remove(customers, i)
      dropped[#dropped + 1] = c
    elseif c.status == "ported" and age >= ns.PORTAL_LIFE then
      if (c.recast or 0) < 1 then
        c.status, c.recast, c.t = ns.PaidUp(c, price) and "paid" or "joined", 1, now
      else
        c.status, c.t = "done", now
      end
    elseif c.status == "joined" and (c.paid or 0) == 0 and age >= ns.IDLE_TIMEOUT then
      c.status, c.t = "stale", now
    end
  end
  return dropped
end

local function oldest(customers, pred)
  local pick
  for _, c in ipairs(customers) do
    if pred(c) and (not pick or c.t < pick.t) then pick = c end
  end
  return pick
end

function ns.AmountDue(c, price)
  return math.max(0, price - (c.paid or 0))
end

function ns.NextAction(customers, env)
  if env.inCombat then return { kind = "blocked", text = "In combat" } end

  if env.tradeWarning == "ready" then return { kind = "confirm", text = "Confirm trade warning" } end
  if env.tradeWarning == "wait" then return { kind = "wait", text = "Trade warning: wait" } end

  local trade = env.trade
  if trade and not trade.weAccepted then
    local c = ns.Find(customers, trade.key)
    if c then
      if trade.playerOffers then
        return { kind = "blocked", text = "Take your gold/items out of the trade" }
      end
      local due = ns.AmountDue(c, env.price)
      if due > 0 and trade.money >= due then
        return { kind = "accept", who = c, text = "Accept " .. ns.FormatMoney(trade.money) .. " from " .. c.name }
      end
      return { kind = "wait", text = c.name .. " owes " .. ns.FormatMoney(due) }
    end
  end

  if not env.casting then
    local j = ns.PortalJobs(customers, env.price)[1]
    if j and j.dest and j.ready > 0 then
      return { kind = "cast", who = j.customers[1], dest = j.dest, text = "Cast portal" }
    end
  end

  if env.kickNeedsClick then
    local k = oldest(customers, function(x) return x.status == "stale" or x.status == "done" end)
    if k then return { kind = "kick", who = k, text = "Remove " .. k.name } end
  end

  local w = oldest(customers, function(x) return inGroup(x) or x.status == "invited" end)
  if w then
    local need
    if w.status == "invited" then need = "to join"
    elseif w.status == "ported" then need = "to take portal"
    elseif not w.dest then need = "destination"
    else need = "payment" end
    return { kind = "wait", text = "Waiting: " .. w.name .. " (" .. need .. ")" }
  end
  return { kind = "idle", text = "Waiting for customers" }
end

-- payment and journey are separate: someone who paid still counts as paid once their portal is up
function ns.PaidUp(c, price)
  return c.status == "paid" or price ~= nil and (c.paid or 0) >= price
end

-- paid: customers who have paid in full. ready: paid and still waiting for a portal here.
function ns.PortalJobs(customers, price)
  local jobs, byDest = {}, {}
  for i, c in ipairs(customers) do
    -- done customers are gone or going; they wait only for the group removal, off the board
    if c.status ~= "queued" and c.status ~= "asked" and c.status ~= "done" then
      local k = c.dest or false
      local j = byDest[k]
      if not j then
        j = { dest = c.dest, customers = {}, paid = 0, ready = 0, up = false, order = i }
        byDest[k] = j
        jobs[#jobs + 1] = j
      end
      j.customers[#j.customers + 1] = c
      if ns.PaidUp(c, price) then j.paid = j.paid + 1 end
      if c.status == "paid" and not c.away then j.ready = j.ready + 1 end
      if c.status == "ported" then j.up = true end
    end
  end
  table.sort(jobs, function(a, b)
    if (a.dest == nil) ~= (b.dest == nil) then return b.dest == nil end
    if (a.ready > 0) ~= (b.ready > 0) then return a.ready > 0 end
    return a.order < b.order
  end)
  return jobs
end

function ns.NextInvite(customers, env)
  if not env.canInvite then return end
  local pending = 0
  for _, c in ipairs(customers) do
    if c.status == "invited" then pending = pending + 1 end
  end
  if env.partyCount + pending >= ns.MAX_PARTY then return end
  return oldest(customers, function(x) return x.status == "queued" end)
end

function ns.DueForRemoval(customers)
  local due = {}
  for _, c in ipairs(customers) do
    if c.status == "done" or c.status == "stale" then due[#due + 1] = c end
  end
  return due
end

function ns.Find(customers, key)
  for _, c in ipairs(customers) do
    if c.key == key then return c end
  end
end

function ns.ParseMoney(s)
  s = (s or ""):lower():gsub("%s", "")
  if s:match("^%d+$") then return tonumber(s) end
  local total, any = 0, false
  for n, unit in s:gmatch("(%d+)([gsc])") do
    any = true
    total = total + tonumber(n) * (unit == "g" and 10000 or unit == "s" and 100 or 1)
  end
  if any and s:gsub("%d+[gsc]", "") == "" then return total end
end

function ns.FormatMoney(c)
  c = math.floor(c or 0)
  local neg = c < 0
  c = math.abs(c)
  local g, s, cp = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
  local parts = {}
  if g > 0 then parts[#parts + 1] = g .. "g" end
  if s > 0 then parts[#parts + 1] = s .. "s" end
  if cp > 0 or #parts == 0 then parts[#parts + 1] = cp .. "c" end
  return (neg and "-" or "") .. table.concat(parts, " ")
end

function ns.NewSession(now)
  return { start = now, earned = 0, sales = 0, ports = 0, runes = 0, runeCost = 0, unpricedRunes = 0,
    runesBought = 0, runeSpend = 0 }
end

function ns.Net(session)
  return session.earned - session.runeCost
end
