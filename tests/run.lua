local here = arg[0]:match("^(.*)[/\\]") or "."
package.path = here .. "/?.lua;" .. package.path
local addon = here .. "/../PortalDesk"

local fails, passes = 0, 0
local function check(ok, name)
  if ok then passes = passes + 1 else fails = fails + 1; print("FAIL " .. name) end
end
local function eq(a, b, name) check(a == b, name .. " (got " .. tostring(a) .. ", want " .. tostring(b) .. ")") end

-- matcher, against the real destination table
local ns = {}
for _, f in ipairs({ "Destinations.lua", "Match.lua", "Logic.lua" }) do
  assert(loadfile(addon .. "/" .. f))("PortalDesk", ns)
end
local function pick(keys)
  local out = {}
  for _, d in ipairs(ns.DESTINATIONS) do
    for _, k in ipairs(keys) do if d.key == k then out[#out + 1] = d end end
  end
  return out
end
local horde = pick({ "orgrimmar", "undercity", "thunderbluff", "silvermoon", "shattrath",
  "stonard", "dalaran", "tolbarad", "vale", "warspear", "dalaranbi", "dazaralor", "oribos",
  "valdrakken", "dornogal" })
local alliance = pick({ "stormwind", "ironforge", "darnassus", "exodar", "shattrath",
  "theramore", "dalaran", "tolbarad", "vale", "stormshield", "dalaranbi", "boralus" })

local cases = {
  { horde, "org", "orgrimmar" }, { horde, "Org pls", "orgrimmar" }, { horde, "orgrimar", "orgrimmar" },
  { horde, "ogrimmar", "orgrimmar" }, { horde, "orgimar please", "orgrimmar" }, { horde, "ORGRIMMAR!!", "orgrimmar" },
  { horde, "port to org", "orgrimmar" }, { horde, "uc", "undercity" }, { horde, "UC please", "undercity" },
  { horde, "undercty", "undercity" }, { horde, "under city", "undercity" }, { horde, "tb", "thunderbluff" },
  { horde, "thunder bluff", "thunderbluff" }, { horde, "thunderbuff", "thunderbluff" }, { horde, "thunder bluf pls", "thunderbluff" },
  { horde, "silvermon", "silvermoon" }, { horde, "shatt", "shattrath" }, { horde, "shatrah", "shattrath" },
  { horde, "dazaralor", "dazaralor" }, { horde, "Dazar'alor", "dazaralor" }, { horde, "dazar alor", "dazaralor" },
  { horde, "valdrakken", "valdrakken" }, { horde, "valdrakan", "valdrakken" }, { horde, "dornogal", "dornogal" },
  { horde, "dalaran northrend", "dalaran" }, { horde, "legion dalaran", "dalaranbi" }, { horde, "tol barad", "tolbarad" },
  { horde, "vale", "vale" }, { horde, "oribos", "oribos" }, { horde, "stonard", "stonard" },
  { horde, "thunder", "thunderbluff" },
  { alliance, "sw", "stormwind" }, { alliance, "stormwnd", "stormwind" }, { alliance, "if", "ironforge" },
  { alliance, "ironforge pls", "ironforge" }, { alliance, "darn", "darnassus" }, { alliance, "darnasus", "darnassus" },
  { alliance, "exodar", "exodar" }, { alliance, "theramore", "theramore" }, { alliance, "boralus", "boralus" },
  { alliance, "stormshield", "stormshield" }, { alliance, "shatt", "shattrath" },
}
for _, c in ipairs(cases) do
  local d = ns.MatchDestination(c[2], c[1])
  eq(d and d.key, c[3], "match '" .. c[2] .. "'")
end

local noMatch = {
  { horde, "hi" }, { horde, "thanks!" }, { horde, "ok" }, { horde, "one sec" }, { horde, "lol" },
  { horde, "sending gold now" }, { horde, "brb" }, { horde, "how much?" }, { horde, "sw" },
  { alliance, "can you port me if possible to somewhere nice" }, { alliance, "org" },
  { horde, "trade sent" }, { horde, "where do i click" },
}
for _, c in ipairs(noMatch) do
  local d = ns.MatchDestination(c[2], c[1])
  eq(d and d.key, nil, "no match '" .. c[2] .. "'")
end

local d, tied = ns.MatchDestination("dal", horde)
check(d == nil and #tied == 2, "'dal' is ambiguous with both Dalarans known")
d, tied = ns.MatchDestination("org or uc", horde)
check(d == nil and #tied == 2, "'org or uc' is ambiguous")
d = ns.MatchDestination("dal", pick({ "orgrimmar", "dalaran" }))
eq(d and d.key, "dalaran", "'dal' resolves when only one Dalaran is known")

local allNames = pick({ "orgrimmar", "undercity", "thunderbluff", "dalaran" })
local function asks(msg, whispered) return (ns.IsPortalRequest(msg, allNames, whispered)) end

for _, m in ipairs({ "WTB portal to org", "LF port", "anyone port to UC?", "port to tb pls",
  "LF mage portal 50s", "need a portal", "can someone port me to org", "wtb tp to uc" }) do
  check(asks(m, false), "public portal request: " .. m)
end
for _, m in ipairs({ "WTS portals 50s", "selling ports", "LF tank", "need heals", "WTB mage water",
  "LF mage for water", "anyone got water", "LFM mage for dungeon", "need a mage", "any mage summon to org?",
  "WTB water and food", "supporting the guild", "report him", "check my inventory", "LF mage table",
  "org is laggy", "heading to uc" }) do
  check(not asks(m, false), "public line ignored: " .. m)
end
for _, m in ipairs({ "port", "org pls", "uc", "can i get a port", "portal to org", "water and a port to org",
  "Thunder bluf?" }) do
  check(asks(m, true), "whisper portal request: " .. m)
end
for _, m in ipairs({ "inv", "inv pls", "water pls", "can i get some water", "wtb water", "hey",
  "inv for water", "port water", "you have food?", "important question", "invite to guild?",
  "can you summon me", "need water for my run" }) do
  check(not asks(m, true), "whisper ignored: " .. m)
end

local LINK_UC = "|cff71d5ff|Hspell:11418:0|h[Portal: Undercity]|h|r"
local LINK_ORG = "|cff71d5ff|Hspell:11417:0|h[Portal: Orgrimmar]|h|r"
for _, m in ipairs({ LINK_UC .. " " .. LINK_ORG .. " 30s", "anyone need " .. LINK_UC, LINK_UC }) do
  check(not asks(m, false), "linked portal spell means a seller (public): " .. m)
  check(not asks(m, true), "linked portal spell means a seller (whisper): " .. m)
end
for _, m in ipairs({ "org uc tb portals 30s", "port org uc tb dal", "portals to org, uc, tb" }) do
  check(not asks(m, false), "three or more cities is an advert: " .. m)
  check(not asks(m, true), "three or more cities is an advert, even whispered: " .. m)
end
check(not asks("anyone need a port? org uc tb", false), "advert phrased as a question")

local function asksHere(msg, here, whispered)
  local ok, d = ns.IsPortalRequest(msg, allNames, whispered, here)
  return ok and (d and d.key or "?") or nil
end
for _, c in ipairs({
  { "wtb port uc > og", nil }, { "wtb port uc->org", nil }, { "wtb port from uc to org", nil },
  { "LF port uc 2 org", nil }, { "wtb port uc > tb", nil }, { "port from tb to uc pls", nil }, { "need port to org from uc", nil }, { "need a port to uc from org", "undercity" }, { "LF port to org", nil }, { "org pls", nil, true },
  { "LF port to UC", "undercity" }, { "wtb port og > uc", "undercity" }, { "org > tb pls", "thunderbluff", true },
  { "wtb portal to tb", "thunderbluff" }, { "LF port", "?" },
}) do
  eq(asksHere(c[1], "orgrimmar", c[3]), c[2], "standing in Orgrimmar: '" .. c[1] .. "'")
end
eq(asksHere("wtb port uc > og", nil), "orgrimmar", "city unknown: the route is still read for its destination")
eq(asksHere("port og", nil, true), "orgrimmar", "'og' is Orgrimmar")


for _, m in ipairs({ "wtb water", "water pls", "inv for water", "can i get some food", "wtb mana buns" }) do
  check(not asks(m, true), "food and water asks are never portal requests: " .. m)
end
check(asks("water and a port to uc", true), "a portal with a city still counts when food is mentioned")

eq(ns.ParseMoney("50s"), 5000, "parse 50s")
eq(ns.ParseMoney("1g 20s"), 12000, "parse 1g 20s")
eq(ns.ParseMoney("2500"), 2500, "parse copper")
eq(ns.ParseMoney("abc"), nil, "reject junk")
eq(ns.ParseMoney("5x"), nil, "reject partial junk")
eq(ns.FormatMoney(12050), "1g 20s 50c", "format money")
eq(ns.FormatMoney(0), "0c", "format zero")

-- full sales through the real addon with a fake client
local function fresh()
  for k in pairs(package.loaded) do if k == "wow" then package.loaded[k] = nil end end
  _G.PortalDeskDB = nil
  local W = require("wow")
  W.known = { [11417] = true, [11418] = true, [11420] = true, [53142] = true, [224871] = true }
  W.load(addon)
  W.fire("ADDON_LOADED", "PortalDesk")
  W.fire("PLAYER_LOGIN")
  return W
end

local function joined(W, name)
  W.roster[#W.roster + 1] = name
  W.fire("GROUP_ROSTER_UPDATE")
end
local function customer(name)
  for _, c in ipairs(PortalDeskDB.customers) do if c.name == name then return c end end
end
local function rowOf(name)
  local c = customer(name)
  for i = 1, 10 do
    local t = rawget(_G, "PortalDeskRemove" .. i)
    if c and t and t._shown and rawget(t, "who") == c then return i end
  end
end

do
  local W = fresh()
  W.merchant = { { id = 17032, price = 2000, stack = 1 } }
  W.fire("MERCHANT_SHOW")
  eq(PortalDeskDB.runePrice, 2000, "rune price read from vendor")

  W.fire("CHAT_MSG_WHISPER", "hey can i get a port to orgrimar", "Zug-Home")
  eq(W.invites[1], "Zug-Home", "auto-invited the whisperer with no key press")
  check(W.said("WHISPER", "Invite sent. Portal to Orgrimmar, 50s, trade me."), "whisper confirms invite, destination and price")
  eq(customer("Zug").ask, "hey can i get a port to orgrimar", "triggering message recorded against the customer")
  eq(PortalDeskPortal1.fs:GetText(), "Portal: Orgrimmar", "row button names the customer's portal")
  check(PortalDeskPortal1.tip:find("Zug: hey can i get a port to orgrimar", 1, true) ~= nil, "row tooltip shows who and their message")

  joined(W, "Zug")
  check(not W.said("PARTY", "."), "no party chatter on joining when their city is known")

  W.tradeNpc = "Zug-Some Realm"
  W.fire("TRADE_SHOW")
  W.targetMoney = 3000
  W.fire("TRADE_MONEY_CHANGED")
  check(W.action().kind ~= "accept", "will not offer to accept an underpayment")
  W.fire("TRADE_ACCEPT_UPDATE", 0, 1)
  check(W.said("WHISPER", "you offered 30s"), "tells customer they underpaid")
  W.press()
  eq(W.accepts, 0, "pressing during underpay does not accept")
  W.targetMoney = 5000
  W.fire("TRADE_MONEY_CHANGED")
  W.fire("TRADE_ACCEPT_UPDATE", 0, 0)
  eq(W.action().kind, "accept", "offers to accept full payment, even with the realm written differently")
  W.press()
  eq(W.accepts, 1, "AcceptTrade called once")
  W.fire("TRADE_ACCEPT_UPDATE", 1, 1)
  W.gold = W.gold + 5000
  W.targetMoney = 0
  W.fire("TRADE_MONEY_CHANGED")
  W.fire("TRADE_CLOSED")
  W.fire("TRADE_CLOSED")
  W.flush()
  eq(PortalDeskDB.session.earned, 5000, "ledger credited the gold actually received, once")
  eq(customer("Zug").status, "paid", "customer marked paid")
  check(not W.said("PARTY", "."), "no party chatter on paying")

  local a = W.action()
  eq(a.text, "Portal: Orgrimmar", "button names the portal")
  W.press()
  eq(W.casts[1], 11417, "secure button cast Portal: Orgrimmar")
  W.fire("UNIT_SPELLCAST_START", "player", "g", 11417)
  W.runes = 9
  W.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 11417)
  W.flush()
  check(W.said("PARTY", "Portal to Orgrimmar is up"), "announces portal")
  eq(PortalDeskDB.session.runes, 1, "one rune counted")
  eq(PortalDeskDB.session.runeCost, 2000, "rune cost booked")
  eq(W.ns.Net(PortalDeskDB.session), 3000, "net is 50s minus rune")

  W.tick()
  eq(customer("Zug").status, "ported", "still standing here: not removed yet")
  W.hidden.Zug = true
  W.tick()
  eq(customer("Zug").status, "done", "out of sight after the portal: took it")
  eq(W.kicks[1], "Zug-Home", "removed from the group automatically, no press")
  W.tick()
  eq(#W.kicks, 1, "not removed twice while the group updates")
  check(W.action().text ~= "Remove Zug", "main button doesn't ask you to remove them")
  W.roster = {}
  W.fire("GROUP_ROSTER_UPDATE")
  eq(#PortalDeskDB.customers, 0, "customer dropped once they're out of the group")
  eq(W.action().kind, "idle", "back to idle")

  local logged = table.concat(PortalDeskDB.log, "\n")
  for _, line in ipairs({ "Picked up Zug", "Invited Zug", "Zug joined", "Received 50s from Zug",
    "Cast portal to Orgrimmar", "Zug took the portal", "Removed Zug" }) do
    check(logged:find(line, 1, true) ~= nil, "log records: " .. line)
  end
end

do
  local W = fresh()
  W.fire("CHAT_MSG_WHISPER", "port uc pls", "Kim")
  joined(W, "Kim")
  W.trade("Kim", 5000)
  eq(PortalDeskDB.session.earned, 5000, "payment logged when you accept in Blizzard's trade window")
  eq(customer("Kim").status, "paid", "and the customer is marked paid")
  eq(W.accepts, 0, "without the addon pressing accept")

  W.trade("Rando", 2000)
  eq(PortalDeskDB.session.earned, 7000, "gold from someone who isn't a customer still reaches the ledger")
  eq(PortalDeskDB.session.sales, 2, "and counts as a portal sale")
  check(table.concat(PortalDeskDB.log, "\n"):find("Received 20s from Rando (not on the customer list)", 1, true) ~= nil, "logged for checking later")

  W.trade("Kim", 5000, false)
  eq(PortalDeskDB.session.earned, 7000, "a cancelled trade books nothing")
  eq(PortalDeskDB.session.sales, 2, "a cancelled trade is not a sale")
end

do
  local W = fresh()
  W.fire("CHAT_MSG_WHISPER", "port to tb", "Pat")
  joined(W, "Pat")
  W.trade("Pat", 3000)
  eq(customer("Pat").status, "joined", "a short trade does not count as paid")
  W.trade("Pat", 2000)
  eq(customer("Pat").status, "paid", "topped up to full price")
  eq(PortalDeskDB.session.earned, 5000, "both trades booked")
  eq(PortalDeskDB.session.sales, 1, "still one sale")
end

do
  local W = fresh()
  W.fire("CHAT_MSG_WHISPER", "wtb water", "Bob")
  W.fire("CHAT_MSG_WHISPER", "inv", "Ed")
  W.fire("CHAT_MSG_CHANNEL", "WTB mage water", "Sue")
  W.fire("CHAT_MSG_CHANNEL", "LFM mage for dungeon", "Lee")
  eq(#W.invites, 0, "water buyers, bare inv and group finders are not invited")
  eq(#PortalDeskDB.customers, 1, "only the bare inv is tracked, as someone to ask")
  eq(customer("Ed").status, "asked", "and they're asked where to, not invited")
  local to = {}
  for _, l in ipairs(W.log) do if l[1] == "WHISPER" then to[#to + 1] = l[3] end end
  eq(table.concat(to, ","), "Ed", "only the bare inv is messaged")

  W.tradeNpc = "Walkup"
  W.fire("TRADE_SHOW")
  eq(customer("Walkup"), nil, "a stranger opening a trade is left alone")
  W.fire("TRADE_CLOSED")
  W.flush()
end

do
  local W = fresh()
  W.fire("CHAT_MSG_CHANNEL", "WTS portals cheap", "Rival")
  eq(#PortalDeskDB.customers, 0, "ignores other sellers")
  W.fire("CHAT_MSG_CHANNEL", "LF port to UC", "Ana")
  eq(customer("Ana").dest, "undercity", "public request picked up with destination")
  eq(W.invites[1], "Ana", "public request auto-invited")
  eq(customer("Ana").ask, "LF port to UC", "public message recorded")
  joined(W, "Ana")
  W.fire("CHAT_MSG_PARTY", "actually dal", "Ana")
  check(W.said("PARTY", "Which one, Dalaran %(Northrend%) or Dalaran %(Broken Isles%)"), "asks which Dalaran")
  eq(customer("Ana").dest, "undercity", "ambiguous reply keeps old destination")
  W.fire("CHAT_MSG_PARTY", "northrend", "Ana")
  eq(customer("Ana").dest, "dalaran", "clarified destination")

  W.tradeNpc = "Ana"
  W.fire("TRADE_SHOW")
  W.playerMoney = 100
  W.targetMoney = 5000
  W.fire("TRADE_MONEY_CHANGED")
  eq(W.action().kind, "blocked", "refuses to accept while you are giving gold")
  W.playerMoney = 0
  W.fire("TRADE_CLOSED")
  W.flush()
  W.trade("Ana", 5000)
  W.press()
  eq(W.casts[1], 53142, "cast Northrend Dalaran")
  W.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 53142)
  W.flush()
  eq(customer("Ana").status, "ported", "ported")

  W.clock = W.clock + 61
  eq(W.action().kind, "cast", "portal expired with customer still here: one free recast")
  W.press()
  W.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 53142)
  W.flush()
  W.clock = W.clock + 61
  W.tick()
  eq(W.kicks[1], "Ana", "second expiry: removed automatically")
  eq(PortalDeskDB.session.ports, 2, "two portals counted")
  eq(PortalDeskDB.session.sales, 1, "one sale counted")
end

do
  local W = fresh()
  for _, n in ipairs({ "A", "B", "C", "D", "E" }) do W.fire("CHAT_MSG_WHISPER", "inv for port", n) end
  eq(#W.invites, 4, "auto-invited four, the party limit")
  check(W.said("WHISPER", "you're #1 in line"), "fifth is told they're in line")
  W.clock = W.clock + 61
  W.tick()
  eq(#W.invites, 5, "after invites time out, the line moves on its own")

  W.fire("CHAT_MSG_WHISPER", "port pls", "Mage")
  check(customer("Mage") == nil, "never queues yourself")
end

do
  local W = fresh()
  W.fire("CHAT_MSG_WHISPER", "port uc", "Zed")
  joined(W, "Zed")
  W.clock = W.clock + 181
  W.tick()
  eq(W.kicks[1], "Zed", "removes a customer idle 3 minutes without paying")
  check(PortalDeskDB.blacklist.zed ~= nil, "and blacklisted for not paying")
  check(W.printed("Blacklisted Zed (joined and never paid)"), "you're told who and why")
  W.clock = W.clock + 11
  W.tick()
  eq(#W.kicks, 2, "still in the group 10s later: removal retried")
  W.roster = {}
  W.fire("GROUP_ROSTER_UPDATE")
  local invites = #W.invites
  W.fire("CHAT_MSG_WHISPER", "port uc pls", "Zed")
  W.fire("CHAT_MSG_CHANNEL", "WTB portal to UC", "Zed")
  eq(#W.invites, invites, "blacklisted: their next request is ignored")
  eq(customer("Zed"), nil, "and not tracked")
  W.tradeNpc = "Zed"
  W.fire("TRADE_SHOW")
  eq(customer("Zed"), nil, "nor when they open a trade")
  W.fire("TRADE_CLOSED")
  W.flush()
  SlashCmdList.PORTALDESK("blocked")
  check(W.printed("Zed: joined and never paid"), "/pd blocked lists them")
  SlashCmdList.PORTALDESK("unblock Zed")
  W.fire("CHAT_MSG_WHISPER", "port uc pls", "Zed")
  eq(#W.invites, invites + 1, "unblocked: invited again")
  SlashCmdList.PORTALDESK("block Grief")
  W.fire("CHAT_MSG_WHISPER", "port uc pls", "Grief")
  eq(customer("Grief"), nil, "/pd block works on anyone")

  local W2 = fresh()
  W2.runes = 5
  W2.fire("CHAT_MSG_WHISPER", "port tb", "Tim")
  joined(W2, "Tim")
  W2.trade("Tim", 7500)
  eq(PortalDeskDB.session.earned, 7500, "tips are kept in the ledger")
  W2.fire("UNIT_SPELLCAST_START", "player", "g", 11420)
  W2.runes = 4
  W2.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 11420)
  W2.flush()
  eq(PortalDeskDB.session.unpricedRunes, 1, "rune held as unpriced until price known")
  SlashCmdList.PORTALDESK("rune 10s")
  eq(PortalDeskDB.session.runeCost, 1000, "unpriced runes costed once price set")
  eq(PortalDeskDB.session.unpricedRunes, 0, "unpriced cleared")
end

do
  local W = fresh()
  W.fire("CHAT_MSG_WHISPER", "port to org pls", "Ann")
  W.fire("CHAT_MSG_WHISPER", "uc please", "Bob")
  W.fire("CHAT_MSG_WHISPER", "orgrimar", "Cat")
  W.roster = { "Ann", "Bob", "Cat" }
  W.fire("GROUP_ROSTER_UPDATE")
  local jobs = W.ns.PortalJobs(PortalDeskDB.customers)
  eq(#jobs, 2, "three customers, two destinations, two portal jobs")
  eq(jobs[1].dest, "orgrimmar", "first job is the oldest request")
  eq(#jobs[1].customers, 2, "both Orgrimmar customers share one job")
  eq(PortalDeskPortal1.fs:GetText(), "Portal: Orgrimmar", "one Orgrimmar button for two customers")
  check(not PortalDeskPortal2._shown and not PortalDeskPortal3._shown, "Orgrimmar customers get no duplicate button")
  eq(PortalDeskPortal4.fs:GetText(), "Portal: Undercity", "Undercity customer gets its own button")
  check(PortalDeskPortal1.tip:find("Cat: orgrimar", 1, true) ~= nil, "grouped tooltip lists every customer's message")

  W.trade("Bob", 5000)
  eq(W.ns.PortalJobs(PortalDeskDB.customers)[1].dest, "undercity", "a paid job jumps ahead of unpaid ones")
  eq(W.action().text, "Portal: Undercity", "keybind casts the next ready job")
  eq(PortalDeskPortal1.fs:GetText(), "Cast: Undercity", "buttons reorder so the portal to cast is on top, and say Cast")
  W.click("PortalDeskPortal1")
  eq(W.casts[1], 11418, "clicking the row button casts Portal: Undercity")
end

do
  local W = fresh()
  W.fire("CHAT_MSG_WHISPER", "port org", "Pal")
  joined(W, "Pal")
  W.click("PortalDeskPortal1")
  W.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 11417)
  eq(customer("Pal").status, "ported", "a portal you cast for an unpaid customer still counts as served")
  check(PortalDeskDB.blacklist.pal == nil, "not blacklisted while they could still pay")
  W.hidden.Pal = true
  W.tick()
  eq(W.kicks[1], "Pal", "and they're removed once they've gone through")
  check(PortalDeskDB.blacklist.pal ~= nil, "took a portal without paying: blacklisted")
end

do
  local W = fresh()
  W.zone = "Orgrimmar"
  W.fire("CHAT_MSG_CHANNEL", LINK_UC .. " " .. LINK_ORG .. " 30s, whisper me", "OtherMage")
  W.fire("CHAT_MSG_CHANNEL", "wtb port uc > og", "InUC")
  W.fire("CHAT_MSG_WHISPER", "port to org pls", "AlsoInUC")
  eq(#W.invites, 0, "standing in Orgrimmar: sellers and people elsewhere are not invited")
  W.fire("CHAT_MSG_CHANNEL", "LF port to UC", "Local")
  eq(W.invites[1], "Local", "someone here wanting Undercity is invited")
  eq(customer("Local").dest, "undercity", "with their destination")

  W.mapInfo[111] = { mapType = 3, name = "Orgrimmar" }
  W.mapInfo[222] = { mapType = 3, name = "Thunder Bluff" }
  W.mapInfo[333] = { mapType = 5, parentMapID = 111, name = "Cleft of Shadow" }
  W.mapOf.Local = 333
  joined(W, "Local")
  W.tick()
  eq(#W.kicks, 0, "a city sub-area like Cleft of Shadow counts as here")

  W.trade("Local", 5000)
  W.mapOf.Local = 222
  W.tick()
  eq(#W.kicks, 0, "a paid customer who wanders off is not removed")
  check(not W.said("PARTY", "Come back"), "and nobody is nagged to come back")
  eq(_G["PortalDeskStatus" .. rowOf("Local")].fs:GetText(), "PAID, AWAY", "the row says they paid but are away")
  check(W.action().kind ~= "cast", "no portal offered while they're away")
  W.mapOf.Local = nil
  W.tick()
  eq(W.action().text, "Portal: Undercity", "back here: the portal is offered")

  W.fire("CHAT_MSG_WHISPER", "uc pls", "InTB")
  W.mapOf.InTB = 222
  joined(W, "InTB")
  W.tick()
  eq(W.kicks[1], "InTB", "joined from Thunder Bluff without paying: removed at once")
  check(W.said("WHISPER", "You're in Thunder Bluff, my portals are in Orgrimmar"), "and told why")
  check(PortalDeskDB.blacklist.intb == nil, "being in the wrong zone is not blacklisted")
  local whispers = 0
  for _, l in ipairs(W.log) do if l[1] == "WHISPER" and l[2]:find("You're in Thunder Bluff") then whispers = whispers + 1 end end
  W.tick()
  eq(whispers, 1, "told once, not every second")
end

do
  local W = fresh()
  W.fire("CHAT_MSG_WHISPER", "port to org", "Tipper")
  joined(W, "Tipper")
  W.trade("Tipper", 7500)
  eq(PortalDeskDB.session.earned, 7500, "the whole tip is in the ledger")
  eq(customer("Tipper").paid, 7500, "the tip stays with the portal")

end

do
  local W = fresh()
  W.fire("CHAT_MSG_WHISPER", "port uc", "Stuck")
  joined(W, "Stuck")
  W.clock = W.clock + 181
  W.fire("ADDON_ACTION_BLOCKED", "PortalDesk", "UninviteUnit()")
  check(W.printed("removed on your next click"), "told when WoW blocks automatic removal")
  local before = #W.kicks
  W.tick()
  eq(#W.kicks, before, "after a block, no more removals behind your back")
  eq(W.action().kind, "kick", "main button offers the removal instead")
  W.click("PortalDeskPortal1")
  PortalDeskPortal1._scripts.PreClick(PortalDeskPortal1)
  eq(W.kicks[#W.kicks], "Stuck", "your next portal click does it")
end

do
  local W = fresh()
  W.fire("CHAT_MSG_WHISPER", "port to tb pls", "Quiet")
  joined(W, "Quiet")
  W.trade("Quiet", 5000)
  W.press()
  W.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 11420)
  W.flush()
  W.hidden.Quiet = true
  W.tick()
  local sent = {}
  for _, l in ipairs(W.log) do
    if l[1] == "WHISPER" or l[1] == "PARTY" then sent[#sent + 1] = l[2] end
  end
  eq(#sent, 2, "a whole sale sends two messages: " .. table.concat(sent, " | "))
end

do
  local W = fresh()
  W.fire("CHAT_MSG_WHISPER", "port to uc", "Hungry")
  W.fire("CHAT_MSG_WHISPER", "port to uc", "Plain")
  joined(W, "Hungry")
  joined(W, "Plain")
  local hungry, plain = rowOf("Hungry"), rowOf("Plain")
  eq(_G["PortalDeskTrade" .. hungry].fs:GetText(), "Trade", "every row has a Trade button")
  check(W.clickTrade(hungry), "Trade button is shown")
  eq(W.tradesOpened[1], "Hungry", "clicking Trade opens a trade with them")

  W.tradeNpc = "Hungry"
  W.fire("TRADE_SHOW")
  eq(_G["PortalDeskTrade" .. hungry].fs:GetText(), "Trading", "during their trade the button says Trading")
  W.clickTrade(hungry)
  eq(#W.tradesOpened, 1, "and clicking it doesn't open another trade")
  eq(_G["PortalDeskTrade" .. plain].fs:GetText(), "Trade", "other rows still say Trade")
  W.fire("TRADE_CLOSED")
  W.flush()

  local b = _G["PortalDeskTrade" .. hungry]
  local opened = #W.tradesOpened
  b._scripts.PostClick(b, "LeftButton", true)
  b._scripts.PostClick(b, "LeftButton", false)
  eq(#W.tradesOpened, opened + 1, "one mouse click (press and release) acts once")
end

do
  local W = fresh()
  W.fire("CHAT_MSG_WHISPER", "port to uc", "Ann")
  W.fire("CHAT_MSG_WHISPER", "port to tb", "Bob")
  joined(W, "Ann")
  joined(W, "Bob")
  local x = _G["PortalDeskRemove" .. rowOf("Ann")]
  check(x._shown and rawget(x, "who").name == "Ann", "every customer row has a remove button")
  x._scripts.OnClick(x, "LeftButton")
  eq(W.kicks[1], "Ann", "clicking it removes them from the group")
  eq(customer("Ann"), nil, "and from the list")
  check(PortalDeskDB.blacklist.ann == nil, "without blacklisting them")
  eq(rawget(PortalDeskRemove2, "who").name, "Bob", "the rows move up")
  PortalDeskRemove2._scripts.OnClick(PortalDeskRemove2, "RightButton")
  eq(W.kicks[2], "Bob", "right-click removes too")
  check(PortalDeskDB.blacklist.bob ~= nil, "and blacklists them")
  check(not PortalDeskRemove1._shown and not PortalDeskRemove2._shown, "no customers, no remove buttons")

  W.fire("CHAT_MSG_WHISPER", "port to org", "Queued")
  SlashCmdList.PORTALDESK("remove queued")
  eq(customer("Queued"), nil, "/pd remove works by name")
  SlashCmdList.PORTALDESK("remove nobody")
  check(W.printed("No customer called nobody"), "/pd remove with a wrong name says so")
end

do
  local W = fresh()
  W.fire("CHAT_MSG_WHISPER", "port to tb", "Nameless")
  joined(W, "Nameless")
  W.tradeNpc = nil
  W.fire("TRADE_SHOW")
  W.tradeNpc = "Nameless"
  W.targetMoney = 5000
  W.fire("TRADE_MONEY_CHANGED")
  W.fire("TRADE_ACCEPT_UPDATE", 1, 1)
  W.gold = W.gold + 5000
  W.fire("TRADE_CLOSED")
  W.flush()
  eq(customer("Nameless").status, "paid", "no name when the trade opened: matched once WoW supplies it")
  eq(PortalDeskDB.session.sales, 1, "and counted as one sale")
end

do
  local W = fresh()
  W.runes = 0
  W.tick()
  check(PortalDeskFrame and W.ns.stats.stock:GetText():find("|cffff7f50No runes in bags|r", 1, true), "no runes: shown in orange")

  W.runes = 20
  W.tick()
  eq(W.ns.stats.stock:GetText(), "|cffffffff0|r sold   |cffffffff0|r cast   |cffffffff20|r runes in bags", "rune count")

  W.merchant = { { id = 17032, price = 1000, stack = 1 } }
  W.fire("MERCHANT_SHOW")
  W.runes = 30
  W.fire("MERCHANT_CLOSED")
  eq(PortalDeskDB.session.runesBought, 10, "runes bought at the vendor are counted")
  eq(PortalDeskDB.session.runeSpend, 10000, "and what they cost")
  W.tick()
  eq(W.ns.stats.stock:GetText(), "|cffffffff0|r sold   |cffffffff0|r cast   |cffffffff30|r runes in bags",
    "sold, cast and runes in bags")

  W.runes = 3
  W.tick()
  check(W.ns.stats.stock:GetText():find("|cffff7f503|r runes in bags", 1, true), "low on runes: shown in orange")

  SlashCmdList.PORTALDESK("runes")
  check(W.printed("They cost 30s (10s each). Sold as portals at 50s they bring in 1g 50s, a profit of 1g 20s."),
    "/pd runes explains it in a sentence")
end

local function yells(W) local n = 0 for _, l in ipairs(W.log) do if l[1] == "YELL" then n = n + 1 end end return n end

do
  local W = fresh()
  W.zone = "Orgrimmar"
  W.ns.Advertise()
  local yell
  for _, l in ipairs(W.log) do if l[1] == "YELL" then yell = l[2] end end
  check(yell and yell:find("^%[PortalDesk%] WTS mage portals 50s: UC, TB, Dal") ~= nil, "advert yells your portals and price: " .. tostring(yell))
  check(not yell:find("Org,", 1, true), "advert skips the city you're in")
  check(not yell:lower():find("food") and not yell:lower():find("water"), "advert is portals only")
  check(#yell <= 255, "advert fits in one chat line")
  check(not W.ns.IsPortalRequest(yell, W.ns.available, false, "orgrimmar"), "another PortalDesk won't treat your advert as a request")
  W.ns.Advertise()
  eq(yells(W), 1, "clicking again inside a minute does not yell twice")
  check(W.printed("Next advert in 60s"), "and says when you can")
  SlashCmdList.PORTALDESK("adtext Portals 40s, any city, whisper me")
  W.clock = W.clock + 60
  W.ns.Advertise()
  check(W.said("YELL", "^%[PortalDesk%] Portals 40s, any city, whisper me$"), "custom advert text")
end

do
  local W = fresh()
  W.yellEcho = true
  W.tick()
  eq(yells(W), 1, "shop ON: the timer yells straight away")
  W.clock = W.clock + 30
  W.tick()
  eq(yells(W), 1, "not again after 30s")
  eq(PortalDeskAdButton.fs:GetText(), "Advert in 30s", "the button counts down to the next one")
  W.clock = W.clock + 30
  W.tick()
  eq(yells(W), 2, "60s later it yells again, with no click or key press")
  for _ = 1, 10 do
    W.clock = W.clock + 60
    W.tick()
  end
  eq(yells(W), 12, "and keeps going every 60s")
  SlashCmdList.PORTALDESK("adevery 120")
  W.clock = W.clock + 60
  W.tick()
  eq(yells(W), 12, "/pd adevery 120: not after 60s")
  W.clock = W.clock + 60
  W.tick()
  eq(yells(W), 13, "but after 120s")
  SlashCmdList.PORTALDESK("adevery 30")
  check(W.printed("Usage: /pd adevery"), "under 60s is refused")
  SlashCmdList.PORTALDESK("adevery 60")
  eq(W.ns.AdState().heardAgo, 0, "each advert is confirmed by seeing it in chat")
  check(not W.printed("won't let PortalDesk yell"), "no complaints while it works")

  SlashCmdList.PORTALDESK("off")
  W.clock = W.clock + 600
  W.tick()
  eq(yells(W), 13, "shop OFF: no adverts")
  SlashCmdList.PORTALDESK("autoad off")
  SlashCmdList.PORTALDESK("on")
  W.clock = W.clock + 600
  W.tick()
  eq(yells(W), 13, "autoad off: no adverts")
end

do
  local W = fresh()
  W.yellEcho = false
  W.tick()
  eq(yells(W), 1, "timer tries to yell")
  W.clock = W.clock + 3
  W.tick()
  check(W.printed("WoW won't let PortalDesk yell on a timer here"), "the advert never showed up in chat: you're told once")
  W.clock = W.clock + 60
  W.tick()
  eq(yells(W), 1, "and the timer stops trying, so no error every minute")
  eq(PortalDeskAdButton.fs:GetText(), "Advertise now", "the button says an advert is due, never \"in 0s\"")
  W.yellEcho = true
  W.keypress()
  eq(yells(W), 2, "any key press sends it instead")
  W.clock = W.clock + 3
  W.tick()
  check(not W.printed("even from a click"), "a click-sent advert that shows up is fine")

  local W2 = fresh()
  W2.yellEcho = true
  W2.fire("ADDON_ACTION_BLOCKED", "PortalDesk", "SendChatMessage()")
  check(W2.printed("WoW won't let PortalDesk yell on a timer here"), "told when WoW reports blocking the yell")

  local W3 = fresh()
  W3.yellEcho = false
  W3.ns.Advertise()
  W3.clock = W3.clock + 3
  W3.tick()
  check(W3.printed("didn't show up in chat even from a click"), "if even a clicked advert never appears, you're told")
end

do
  for k in pairs(package.loaded) do if k == "wow" then package.loaded[k] = nil end end
  _G.PortalDeskDB = nil
  local W = require("wow")
  W.methods.SetPropagateKeyboardInput = function() error("protected") end
  W.known = { [11417] = true }
  W.load(addon)
  W.fire("ADDON_LOADED", "PortalDesk")
  W.fire("PLAYER_LOGIN")
  W.fire("ADDON_ACTION_BLOCKED", "PortalDesk", "SendChatMessage()")
  W.worldClick()
  check(yells(W) == 1, "if WoW refuses the key hook, clicks on the world still carry the advert")
end

do
  local W = fresh()
  W.tick()
  eq(PortalDeskFrame and W.ns.stats.earned:GetText(), "|cff3fd46b0c|r", "earned starts at zero")
  local function emptyShown()
    for _, fs in ipairs(W.fontStrings or {}) do
      if fs._text == "No customers yet. Watching whispers and city chat." then return fs:IsShown() end
    end
  end
  check(emptyShown() == true, "no customers: the list says so")
  check(W.printed ~= nil and rawget(_G, "PortalDeskFrame") ~= nil, "window exists")
  W.fire("CHAT_MSG_WHISPER", "port tb", "Paid")
  joined(W, "Paid")
  W.trade("Paid", 5000)
  eq(W.ns.stats.earned:GetText(), "|cff3fd46b50s|r", "earned in green")
  check(emptyShown() == false, "with a customer the empty message hides")
  check(W.ns.stats.stock:GetText():find("^|cffffffff1|r sold"), "one portal sold")
  local lines = table.concat(W.ns.LedgerLines("This session", PortalDeskDB.session), "\n")
  check(lines:find("earned 50s", 1, true) ~= nil, "ledger tooltip shows what you earned: " .. lines)
  PortalDeskDB.session.runes, PortalDeskDB.session.runeCost = 16, 28800
  PortalDeskDB.session.earned = 90000
  W.tick()
  eq(W.ns.stats.earned:GetText(), "|cff3fd46b9g|r", "the headline is gold earned, with nothing taken off for runes")
  local shown = W.ns.stats.earned:GetText() .. W.ns.stats.stock:GetText() .. W.ns.stats.caption:GetText()
    .. table.concat(W.ns.LedgerLines("This session", PortalDeskDB.session), "\n")
  check(not shown:find("Spent") and not shown:find("2g 88s") and not shown:find("net"), "no rune spending shown anywhere: " .. shown)
  eq(W.ns.stats.caption:GetText(), "EARNED SINCE " .. os.date("%H:%M", PortalDeskDB.session.start), "says when the session started")

  eq(PortalDeskResetButton.fs:GetText(), "Reset session", "reset button")
  PortalDeskResetButton._scripts.OnClick(PortalDeskResetButton)
  eq(PortalDeskDB.session.earned, 90000, "one click does not reset")
  eq(PortalDeskResetButton.fs:GetText(), "Click again to reset", "it asks for a second click")
  W.clock = W.clock + 4
  W.tick()
  eq(PortalDeskResetButton.fs:GetText(), "Reset session", "and forgets after 3 seconds")
  PortalDeskResetButton._scripts.OnClick(PortalDeskResetButton)
  W.clock = W.clock + 2
  PortalDeskResetButton._scripts.OnClick(PortalDeskResetButton)
  eq(PortalDeskDB.session.earned, 0, "two clicks start a new session")
  eq(PortalDeskDB.history[1].earned, 90000, "the old session is kept in history")
  eq(W.ns.stats.earned:GetText(), "|cff3fd46b0c|r", "panel shows the fresh session")
  eq(PortalDeskDB.lifetime.earned, 5000, "all-time totals are untouched")
end

do
  local W = fresh()
  W.forever = true
  W.chat("CHAT_MSG_WHISPER", "hi need portal to uc", "Dorna-Vell")
  eq(W.invites[1], "Dorna-Vell", "Forever names: invited by full name")
  joined(W, "Dorna-Vell")
  eq(customer("Dorna Vell").status, "joined", "Forever names: joining is seen")
  W.clickTrade(rowOf("Dorna Vell"))
  eq(W.tradesOpened and W.tradesOpened[1], "Dorna-Vell", "Forever names: the Trade button opens the trade")
  W.trade("Dorna-Vell", 5000)
  eq(customer("Dorna Vell").status, "paid", "Forever names: the trade window says only \"Dorna\", the payment still lands on Dorna Vell")
  eq(PortalDeskDB.session.sales, 1, "Forever names: counted as one sale")
  W.hidden["Dorna-Vell"] = true
  customer("Dorna Vell").status = "ported"
  W.tick()
  W.roster = {}
  W.fire("GROUP_ROSTER_UPDATE")
  eq(PortalDeskDB.blacklist["dorna vell"], nil, "Forever names: a paying customer is never blacklisted")
end

do
  local W = fresh()
  W.forever = true
  W.fire("CHAT_MSG_WHISPER", "port to uc", "Abo-Fel")
  joined(W, "Abo-Fel")
  W.trade("Abo-Fel", 5000)
  eq(customer("Abo Fel").status, "paid", "no GUID on the chat line: the first name still finds the one customer called Abo")

  local W2 = fresh()
  W2.forever = true
  W2.fire("CHAT_MSG_WHISPER", "port to uc", "Abo-Fel")
  W2.fire("CHAT_MSG_WHISPER", "port to tb", "Abo-Moon")
  joined(W2, "Abo-Fel")
  joined(W2, "Abo-Moon")
  W2.guidOf["Abo-Fel"] = "unknown"
  W2.trade("Abo-Fel", 5000)
  eq(customer("Abo Fel").status, "joined", "two customers called Abo and no GUID match: the gold isn't guessed onto either")
  eq(customer("Abo Moon").status, "joined", "nor the other one")
  check(table.concat(PortalDeskDB.log, "\n"):find("Trade partner Abo matched no customer", 1, true) ~= nil,
    "and the log says why, for checking later")

  local W3 = fresh()
  W3.forever = true
  W3.chat("CHAT_MSG_WHISPER", "port to uc", "Abo-Fel")
  W3.chat("CHAT_MSG_WHISPER", "port to tb", "Abo-Moon")
  joined(W3, "Abo-Fel")
  joined(W3, "Abo-Moon")
  W3.trade("Abo-Moon", 5000)
  eq(customer("Abo Moon").status, "paid", "two customers called Abo: the GUID tells them apart")
  eq(customer("Abo Fel").status, "joined", "and the other Abo is untouched")
end

do
  local W = fresh()
  W.forever = true
  W.me = "Cold-Start"
  W.fire("PLAYER_LOGIN")
  W.yellEcho = true
  W.tick()
  W.clock = W.clock + 5
  W.tick()
  check(not W.printed("won't let PortalDesk yell"), "Forever names: your own yell is recognised, so the timer keeps going")
  check(table.concat(PortalDeskDB.log, "\n"):find("Advert seen in chat: timed adverts work here", 1, true) ~= nil,
    "/pd log records that a timed advert reached chat")
  W.chat("CHAT_MSG_WHISPER", "wtb port to uc", "Dorna-Vell")
  W.chat("CHAT_MSG_YELL", "wtb portal uc", "Cold-Start")
  eq(#PortalDeskDB.customers, 1, "Forever names: your own chat is never treated as a customer")
end

do
  for k in pairs(package.loaded) do if k == "wow" then package.loaded[k] = nil end end
  _G.PortalDeskDB = {
    log = { "00:19:33 Received 50s from Tamsin (not on the customer list)", "00:05:01 Received 50s from Dorna (not a customer)" },
    blacklist = {
      ["tamsin reed"] = { name = "Tamsin Reed", reason = "took a portal without paying", t = 1 },
      ["dorna vell"] = { name = "Dorna Vell", reason = "took a portal without paying", t = 1 },
      ["real cheat"] = { name = "Real Cheat", reason = "took a portal without paying", t = 1 },
      ["tamsin pike"] = { name = "Tamsin Pike", reason = "blocked by you", t = 1 },
    },
  }
  local W = require("wow")
  W.load(addon)
  W.fire("ADDON_LOADED", "PortalDesk")
  eq(PortalDeskDB.blacklist["tamsin reed"], nil, "blacklisted for not paying, but the log shows they paid: unblocked")
  eq(PortalDeskDB.blacklist["dorna vell"], nil, "same for an older log line")
  check(PortalDeskDB.blacklist["real cheat"] ~= nil, "someone with no payment in the log stays blocked")
  check(PortalDeskDB.blacklist["tamsin pike"] ~= nil, "someone you blocked yourself stays blocked")
  PortalDeskDB.blacklist["tamsin reed"] = { name = "Tamsin Reed", reason = "took a portal without paying", t = 2 }
  W.fire("ADDON_LOADED", "PortalDesk")
  check(PortalDeskDB.blacklist["tamsin reed"] ~= nil, "the clean-up runs once, so a later real non-payer stays blocked")
end

local function rushTown(W)
  W.map = 111
  W.mapInfo[111] = { mapType = 3, name = "Orgrimmar" }
  W.mapInfo[444] = { mapType = 3, name = "Undercity" }
  W.zone = "Orgrimmar"
end

do
  local W = fresh()
  rushTown(W)
  W.fire("CHAT_MSG_WHISPER", "uc pls", "First")
  joined(W, "First")
  W.trade("First", 5000)
  W.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 11418)
  W.fire("CHAT_MSG_WHISPER", "uc pls", "Late")
  joined(W, "Late")
  W.trade("Late", 5000)
  eq(customer("Late").status, "ported", "paid while the portal is up: sent through it, no recast")
  check(W.action().kind ~= "cast", "the main button doesn't ask for a recast")
  check(PortalDeskPortal1.timer:GetText():match("^%d+s$"), "the portal button counts down how long it stays up")
  W.clock = W.clock + 5
  W.mapOf.Late = 444
  W.tick()
  check(not W.said("PARTY", "Come back"), "walked into the open portal: not told to come back")
  check(not table.concat(PortalDeskDB.log, "\n"):find("Late is in Undercity"), "and not logged as elsewhere")
  eq(W.kicks[1], "Late", "they went through the portal, so they're taken out of the group")
  check(PortalDeskDB.blacklist.late == nil, "a payer is never blacklisted")
  eq(PortalDeskDB.session.sales, 2, "both sales counted")

  W.fire("CHAT_MSG_WHISPER", "uc pls", "Sneak")
  joined(W, "Sneak")
  W.tick()
  W.mapOf.Sneak = 444
  W.tick()
  eq(PortalDeskDB.blacklist.sneak and PortalDeskDB.blacklist.sneak.reason, "took a portal without paying",
    "was here, unpaid, went through the open portal: blacklisted")

  W.clock = W.clock + 120
  W.fire("CHAT_MSG_WHISPER", "uc pls", "Hearth")
  joined(W, "Hearth")
  W.tick()
  W.mapOf.Hearth = 444
  W.tick()
  eq(W.kicks[#W.kicks], "Hearth", "unpaid, left for a city with no open portal: removed")
  check(PortalDeskDB.blacklist.hearth == nil, "but not blacklisted, they never used a portal")
  check(not W.said("WHISPER", "^%[PortalDesk%] You're in Undercity"), "and not told to come here, they were already here once")

  W.roster = {}
  W.fire("GROUP_ROSTER_UPDATE")
  W.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 11418)
  W.fire("CHAT_MSG_WHISPER", "uc pls", "FromUC")
  W.mapOf.FromUC = 444
  joined(W, "FromUC")
  W.tick()
  check(PortalDeskDB.blacklist.fromuc == nil, "joined from Undercity while a UC portal is open: never here, so not blacklisted")
  check(W.said("WHISPER", "^%[PortalDesk%] You're in Undercity"), "they're told the portals are here")
end

do
  local W = fresh()
  W.fire("CHAT_MSG_WHISPER", "uc pls", "Nope")
  eq(customer("Nope").status, "invited", "invited")
  W.fire("CHAT_MSG_SYSTEM", "Nope declines your group invitation.")
  eq(customer("Nope"), nil, "declining takes them off the list")
  W.fire("CHAT_MSG_WHISPER", "uc pls", "Nope")
  eq(W.invites[#W.invites], "Nope", "if they whisper again they are a new customer")

  W.fire("CHAT_MSG_WHISPER", "tb port", "Grouped")
  W.fire("CHAT_MSG_SYSTEM", "Grouped is already in a group.")
  eq(customer("Grouped"), nil, "already in a group: taken off the list")
  check(W.said("WHISPER", "^%[PortalDesk%] You're already in a group%. Leave it and whisper me again%.$"), "and told once what to do")

  W.fire("CHAT_MSG_WHISPER", "port to tb", "Asker")
  W.fire("PARTY_INVITE_REQUEST", "Asker")
  eq(customer("Asker"), nil, "someone who invites you instead of joining is taken off the list")
  eq(W.declined or 0, 0, "their invite popup is left for you")

  W.fire("CHAT_MSG_WHISPER", "uc", "Waiter")
  W.fire("CHAT_MSG_WHISPER", "uc", "Next1")
  W.fire("CHAT_MSG_WHISPER", "uc", "Next2")
  W.fire("CHAT_MSG_WHISPER", "uc", "Next3")
  W.fire("CHAT_MSG_WHISPER", "uc", "Queued")
  eq(customer("Next3").status, "queued", "party full of invites: the next one waits")
  W.fire("CHAT_MSG_SYSTEM", "Waiter declines your group invitation.")
  eq(customer("Next3").status, "invited", "a dropped customer frees their spot for the next in line")
  eq(customer("Queued").status, "queued", "and only that one spot")
end

do
  local W = fresh()
  W.forever = true
  W.chat("CHAT_MSG_WHISPER", "uc", "Dorna-Vell")
  W.fire("CHAT_MSG_SYSTEM", "Dorna Vell declines your group invitation.")
  eq(customer("Dorna Vell"), nil, "Forever names in system messages are matched")
end

do
  local W = fresh()
  W.fire("CHAT_MSG_WHISPER", "port to uc", "Ann")
  W.fire("CHAT_MSG_WHISPER", "uc please", "Bob")
  W.fire("CHAT_MSG_WHISPER", "tb pls", "Cid")
  joined(W, "Ann")
  joined(W, "Bob")
  joined(W, "Cid")
  W.trade("Ann", 5000)

  local kinds = {}
  for _, l in ipairs(W.ns.BoardLines(PortalDeskDB.customers)) do kinds[#kinds + 1] = l.kind end
  eq(table.concat(kinds, " "), "header customer customer header customer", "board: a header per destination, then its customers")
  eq(PortalDeskPortal1.fs:GetText(), "Cast: Undercity", "a header with a payer says Cast")
  eq(PortalDeskPortal4.fs:GetText(), "Portal: Thunder Bluff", "second header names its portal")
  check(not PortalDeskPortal2._shown and not PortalDeskPortal3._shown and not PortalDeskPortal5._shown, "customer lines have no portal button")
  check(PortalDeskStatus2._shown and not PortalDeskStatus1._shown, "status labels on customer lines only")
  check(not PortalDeskTrade1._shown and not PortalDeskRemove1._shown, "headers have no Trade or x")
  eq(PortalDeskPortal1.summary:GetText(), "1 of 2 paid", "header sums up who paid")
  eq(PortalDeskPortal4.summary:GetText(), "0 of 1 paid", "unpaid header summary")
  eq(PortalDeskPortal2.summary:GetText(), "", "no summary on a customer line")
  local function green(f) local c = rawget(f, "_color"); return c and c[2] > c[1] and c[2] > c[3] end
  local function violet(f) local c = rawget(f, "_color"); return c and c[1] > 0.3 and c[3] > c[2] end
  check(violet(PortalDeskPortal1) and not violet(PortalDeskPortal4), "a portal to cast is solid violet, one waiting for payment is plain")
  check(not green(PortalDeskPortal4) and not violet(PortalDeskPortal4), "waiting for payment uses neither the PAID green nor the cast violet")

  eq(_G["PortalDeskStatus" .. rowOf("Ann")].fs:GetText(), "PAID", "paid customer labelled PAID")
  eq(_G["PortalDeskStatus" .. rowOf("Bob")].fs:GetText(), "UNPAID", "joined customer labelled UNPAID")
  check(green(_G["PortalDeskStatus" .. rowOf("Ann")]) and not green(_G["PortalDeskStatus" .. rowOf("Bob")]), "PAID label is green, UNPAID is not")
  eq(_G["PortalDeskRow" .. rowOf("Ann")].name:GetText(), "Ann", "customer line names the customer")

  local annRow = _G["PortalDeskRow" .. rowOf("Ann")]
  eq(annRow.ask:GetText(), "", "with a destination, the message is not shown inline")
  annRow._scripts.OnEnter(annRow)
  eq(W.tooltip[1], "port to uc", "hovering the name shows the message")

  local before = PortalDeskFrame._height
  W.fire("CHAT_MSG_WHISPER", "need a portal", "Dee")
  joined(W, "Dee")
  check(PortalDeskFrame._height > before, "the window grows with the board")
  eq(customer("Dee").dest, nil, "Dee has not said where yet")
  local dee = _G["PortalDeskRow" .. rowOf("Dee")]
  eq(dee.ask:GetText(), '"need a portal"', "no destination: the message is shown inline")
  eq(_G["PortalDeskPortal" .. (rowOf("Dee") - 1)].fs:GetText(), "Where to?", "no destination: the header asks where to")

  W.fire("CHAT_MSG_WHISPER", "port to org", "Eve")
  W.fire("CHAT_MSG_WHISPER", "port to org", "Fay")
  local lines = W.ns.BoardLines(PortalDeskDB.customers)
  eq(lines[#lines].kind == "queued" and lines[#lines].n, 2, "one queued line counts everyone waiting")
  local last = _G["PortalDeskRow" .. #lines]
  eq(last.name:GetText(), "|cff9d9d9d2 waiting in line|r", "queued line says how many wait")
  check(not _G["PortalDeskStatus" .. #lines]._shown and not _G["PortalDeskTrade" .. #lines]._shown
    and not _G["PortalDeskPortal" .. #lines]._shown, "queued line shows nothing else")
  check(not _G["PortalDeskRow" .. (#lines + 1)]._shown, "rows past the list are hidden")

  W.press()
  W.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 11418)
  W.flush()
  eq(customer("Ann").status, "ported", "Ann ported")
  eq(_G["PortalDeskStatus" .. rowOf("Ann")].fs:GetText(), "PAID", "a customer's label is about payment; portal up shows on the destination")
  customer("Bob").status = "stale"
  customer("Cid").status = "done"
  W.ns.Refresh()
  eq(_G["PortalDeskStatus" .. rowOf("Bob")].fs:GetText(), "IDLE", "idle customer labelled IDLE")
  eq(rowOf("Cid"), nil, "someone who has gone through is off the board straight away")
  eq(customer("Cid").status, "done", "but still tracked until they're out of the group")

  local many = {}
  for i, d in ipairs({ "orgrimmar", "undercity", "thunderbluff", "silvermoon", "stonard", "shattrath" }) do
    many[i] = { name = "C" .. i, status = "joined", dest = d }
  end
  many[#many + 1] = { name = "Q", status = "queued" }
  eq(#W.ns.BoardLines(many), 10, "the board stops at ten lines")
end

do
  local W = fresh()
  W.forever = true
  W.chat("CHAT_MSG_WHISPER", "wtb portal to uc", "Brin-Tosk")
  joined(W, "Brin-Tosk")
  W.target = nil
  local t
  for i = 1, 10 do
    local b = rawget(_G, "PortalDeskTrade" .. i)
    if b and b._shown and rawget(b, "who") == customer("Brin Tosk") then t = b end
  end
  t._scripts.PreClick(t, "LeftButton", true)
  t._scripts.PostClick(t, "LeftButton", true)
  eq(W.tradesOpened and W.tradesOpened[1], "Brin-Tosk", "Trade opens a trade with the customer by party slot, no name targeting")
  check(not W.printed("Couldn't target"), "and never fails to target")

  W.fire("ADDON_ACTION_BLOCKED", "PortalDesk", "UninviteUnit()")
  W.trade("Brin-Tosk", 5000)
  W.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 11418)
  W.hidden["Brin-Tosk"] = true
  W.tick()
  eq(customer("Brin Tosk").status, "done", "took the portal")
  local before = #W.kicks
  W.tick()
  eq(#W.kicks, before, "WoW needs a click to remove them")
  W.acceptInTradeWindow()
  eq(W.kicks[#W.kicks], "Brin-Tosk", "accepting any trade in the trade window removes them")
  check(table.concat(PortalDeskDB.log, "\n"):find("WoW blocked removing", 1, true) ~= nil, "the block is in the log")
end

do
  local W = fresh()
  W.fire("CHAT_MSG_WHISPER", "uc pls", "Toro")
  joined(W, "Toro")
  W.trade("Toro", 2500)
  W.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 11418)
  W.hidden.Toro = true
  W.tick()
  W.roster = {}
  W.fire("GROUP_ROSTER_UPDATE")
  eq(PortalDeskDB.blacklist.toro, nil, "paid part of the price and took the portal: not blacklisted")
  check(table.concat(PortalDeskDB.log, "\n"):find("Toro paid 25s of 50s", 1, true) ~= nil, "the short payment is logged")
end

do
  local W = fresh()
  W.fire("CHAT_MSG_WHISPER", "uc pls", "Payer")
  joined(W, "Payer")
  W.rmtOnAccept = "FOREVER_RMT_TRADE_WARNING"
  W.tradeNpc = "Payer"
  W.fire("TRADE_SHOW")
  W.targetMoney = 5000
  W.fire("TRADE_MONEY_CHANGED")
  eq(W.action().kind, "accept", "the button offers the accept")
  W.press()
  eq(W.accepts, 1, "one press accepts the trade")
  eq(W.popupsAccepted[1], "FOREVER_RMT_TRADE_WARNING", "and confirms the gold-trade warning that popped up")
  check(table.concat(PortalDeskDB.log, "\n"):find("Popup: FOREVER_RMT_TRADE_WARNING", 1, true) ~= nil,
    "the popup's name is logged")

  W.rmtOnAccept = nil
  StaticPopup_Show("FOREVER_RMT_TRADE_WARNING")
  W.fire("TRADE_ACCEPT_UPDATE", 1, 0)
  eq(W.action().text, "Confirm trade warning", "a warning that appears later: the button offers to confirm it")
  W.press()
  eq(W.popupsAccepted[2], "FOREVER_RMT_TRADE_WARNING", "and the next press confirms it")
  check(W.action().kind ~= "confirm", "then it's gone from the button")

  StaticPopup_Show("PARTY_INVITE")
  check(W.action().kind ~= "confirm", "an unrelated popup during a trade is never confirmed")
  W.press()
  eq(#W.popupsAccepted, 2, "not even on a press")
  W.fire("TRADE_CLOSED")
  W.flush()
  StaticPopup_Show("FOREVER_RMT_TRADE_WARNING")
  check(W.action().kind ~= "confirm", "a trade warning with no trade open is left alone")
end

do
  local W = fresh()
  W.fire("CHAT_MSG_WHISPER", "uc pls", "Waiter")
  joined(W, "Waiter")
  W.popupLocked = true
  W.rmtOnAccept = "FOREVER_RMT_TRADE_WARNING"
  W.tradeNpc = "Waiter"
  W.fire("TRADE_SHOW")
  W.targetMoney = 5000
  W.fire("TRADE_MONEY_CHANGED")
  W.press()
  eq(W.accepts, 1, "first press accepts the trade")
  eq(#W.popupsAccepted, 0, "the warning's Accept is still locked, so nothing is clicked")
  eq(W.action().text, "Trade warning: wait", "the button says to wait while it's locked")
  W.press()
  eq(#W.popupsAccepted, 0, "pressing during the wait does nothing")
  W.popups.FOREVER_RMT_TRADE_WARNING.button1.locked = false
  W.tick()
  eq(W.action().text, "Confirm trade warning", "once it unlocks, the button offers to confirm")
  W.press()
  eq(W.popupsAccepted[1], "FOREVER_RMT_TRADE_WARNING", "second press confirms it")
end

do
  local W = fresh()
  StaticPopup_Show("SOMETHING_ELSE")
  check(table.concat(PortalDeskDB.log, "\n"):find("Popup: SOMETHING_ELSE", 1, true) ~= nil,
    "every popup's name is logged, trade or not, so the warning can be identified")

  W.mouseOver = W.frameChain("ForeverRmtAcceptButton", "ForeverRmtDialog", "UIParent")
  SlashCmdList.PORTALDESK("frame")
  check(table.concat(PortalDeskDB.log, "\n"):find("Under mouse: ForeverRmtAcceptButton < ForeverRmtDialog < UIParent", 1, true) ~= nil,
    "/pd frame logs the name of the window under the mouse")
end

do
  local W = fresh()
  W.fire("CHAT_MSG_WHISPER", "port to uc", "Ann")
  joined(W, "Ann")
  W.tick()
  local full = PortalDeskFrame._height
  check(PortalDeskPortal1._shown and W.ns.ledgerButton._shown, "full window shows the board and the ledger")

  PortalDeskCollapseButton._scripts.OnClick(PortalDeskCollapseButton)
  check(PortalDeskFrame._height < full, "the - button shrinks the window")
  check(PortalDeskActionButton._shown, "the action button stays when shrunk")
  check(not PortalDeskPortal1._shown and not PortalDeskStatus2._shown and not PortalDeskTrade2._shown
    and not W.ns.ledgerButton._shown, "shrunk: no customers, no ledger")
  W.tick()
  check(not PortalDeskPortal1._shown, "stays shrunk across ticks")
  eq(PortalDeskCollapseButton.fs:GetText(), "+", "the button offers to expand again")
  PortalDeskCollapseButton._scripts.OnClick(PortalDeskCollapseButton)
  check(PortalDeskPortal1._shown and PortalDeskFrame._height == full, "+ brings the board back")

  PortalDeskCloseButton._scripts.OnClick(PortalDeskCloseButton)
  check(not PortalDeskFrame._shown and PortalDeskDB.hidden, "the x button hides the window and remembers it")
  check(W.printed("/pd"), "and says how to bring it back")
  SlashCmdList.PORTALDESK("")
  check(PortalDeskFrame._shown and not PortalDeskDB.hidden, "/pd shows it again")
end

do
  local W = fresh()
  W.tick()
  eq(PortalDeskShopStatus.fs:GetText(), "Open", "status badge says the shop is open")
  check(PortalDeskPauseButton._shown, "an open shop offers a Pause button")
  PortalDeskPauseButton._scripts.OnClick(PortalDeskPauseButton)
  check(not PortalDeskDB.enabled, "Pause pauses the shop")
  eq(PortalDeskShopStatus.fs:GetText(), "Paused", "status badge says paused")
  check(not PortalDeskPauseButton._shown, "no Pause button while paused")
  eq(W.action().text, "Open shop", "the main button offers to open the shop, not a second Paused")
  W.press()
  check(PortalDeskDB.enabled, "pressing the main button opens the shop")
  eq(PortalDeskShopStatus.fs:GetText(), "Open", "and the badge follows")
end

do
  local W = fresh()
  for _, n in ipairs({ "Ann", "Bob", "Cid" }) do W.fire("CHAT_MSG_WHISPER", "port to uc", n) end
  for _, n in ipairs({ "Ann", "Bob", "Cid" }) do joined(W, n) end
  W.trade("Ann", 5000)
  eq(PortalDeskPortal1.summary:GetText(), "1 of 3 paid", "first payment counts straight away")
  W.trade("Bob", 5000)
  eq(PortalDeskPortal1.summary:GetText(), "2 of 3 paid", "second payment counts too")
  W.press()
  W.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 11418)
  W.flush()
  eq(PortalDeskPortal1.summary:GetText(), "2 of 3 paid", "payers still count as paid once the portal is up")
  eq(_G["PortalDeskStatus" .. rowOf("Ann")].fs:GetText(), "PAID", "a payer stays PAID once the portal is up")
  check(PortalDeskPortal1.timer:GetText():match("^%d+s$"), "portal up is shown once, on the destination, with a countdown")
  eq(_G["PortalDeskStatus" .. rowOf("Cid")].fs:GetText(), "UNPAID", "someone who hasn't paid still shows UNPAID with the portal up")
  W.trade("Cid", 2000)
  eq(_G["PortalDeskStatus" .. rowOf("Cid")].fs:GetText(), "PART PAID", "a short payment shows PART PAID")
  eq(PortalDeskPortal1.summary:GetText(), "2 of 3 paid", "and doesn't count as paid")
  W.clock = W.clock + 61
  W.tick()
  eq(customer("Ann").status, "paid", "portal expired: a payer is ready for a recast")
  eq(_G["PortalDeskStatus" .. rowOf("Cid")].fs:GetText(), "PART PAID", "a part payer is not turned into PAID when the portal expires")
  eq(PortalDeskPortal1.summary:GetText(), "2 of 3 paid", "still 2 of 3")
end

do
  local W = fresh()
  W.fire("CHAT_MSG_WHISPER", "port to uc", "Ann")
  joined(W, "Ann")
  eq(rawget(PortalDeskPortal1.icon, "_tex"), "icon-11418", "the portal button shows the spell's icon")
  W.trade("Ann", 5000)
  eq(W.action().kind, "cast", "ready to cast")
  W.ns.Refresh()
  eq(rawget(PortalDeskActionButton.icon, "_tex"), "icon-11418", "the main button shows the portal icon when it will cast")
end

do
  local W = fresh()
  local function trades() local n = 0 for _, l in ipairs(W.log) do if l[1] == "CHANNEL" then n = n + 1 end end return n end
  W.channels = { [1] = "General - Orgrimmar", [2] = "Trade - City", [3] = "Trade (Services) - City" }
  W.clock = W.clock + 600
  PortalDeskAdButton._scripts.OnClick(PortalDeskAdButton)
  check(trades() == 1, "a clicked advert also goes to Trade chat")
  for _, l in ipairs(W.log) do if l[1] == "CHANNEL" then eq(l[3], 2, "to the city Trade channel, not Services") end end
  W.clock = W.clock + 60
  PortalDeskAdButton._scripts.OnClick(PortalDeskAdButton)
  check(yells(W) == 2 and trades() == 2, "every advert goes to Trade as well as /yell")
  W.clock = W.clock + 10
  W.tick()
  check(table.concat(PortalDeskDB.log, "\n"):find("Trade advert didn't show up in chat", 1, true) ~= nil, "a Trade post that never shows up is logged")
  W.clock = W.clock + 60
  W.ns.Advertise(true)
  check(trades() == 2, "a timed advert never posts in Trade (it needs a click)")
  W.clock = W.clock + 60
  SlashCmdList.PORTALDESK("trade off")
  PortalDeskAdButton._scripts.OnClick(PortalDeskAdButton)
  check(trades() == 2, "/pd trade off keeps adverts out of Trade")
  W.channels = {}
  SlashCmdList.PORTALDESK("trade on")
  W.clock = W.clock + 60
  PortalDeskAdButton._scripts.OnClick(PortalDeskAdButton)
  check(trades() == 2, "outside a city there's no Trade channel to post in")
end

do
  local W = fresh()
  W.forever = true
  W.channels = { [2] = "Trade - City" }
  W.clock = W.clock + 600
  PortalDeskAdButton._scripts.OnClick(PortalDeskAdButton)
  W.chat("CHAT_MSG_CHANNEL", W.ns.AdText(), W.me)
  check(table.concat(PortalDeskDB.log, "\n"):find("Trade advert seen in chat", 1, true) ~= nil, "your own Trade post showing up is logged")
end

do
  local W = fresh()
  W.clock = W.clock + 600
  W.tick()
  W.clock = W.clock + 5
  W.tick()
  check(PortalDeskDB.yellNeedsClick == true, "a blocked timed advert is remembered")
  W.fire("ADDON_LOADED", "PortalDesk")
  check(not W.ns.AdState().auto, "after a reload it doesn't try the timer again")
end

do
  local W = fresh()
  W.fire("CHAT_MSG_WHISPER", "port to uc", "Ann")
  joined(W, "Ann")
  W.far.Ann = true
  W.ns.Refresh()
  local t = _G["PortalDeskTrade" .. rowOf("Ann")]
  check(rawget(t, "mode") == nil and rawget(t, "tip"):find("too far", 1, true), "too far away: Trade is greyed out and says why")
  W.far.Ann = nil
  W.ns.Refresh()
  eq(rawget(t, "mode"), "trade", "in range: Trade works")
end

do
  local W = fresh()
  W.fire("CHAT_MSG_WHISPER", "port to uc", "Ann")
  joined(W, "Ann")
  W.trade("Ann", 5000)
  W.fire("CHAT_MSG_WHISPER", "tb pls", "Nope")
  W.fire("CHAT_MSG_SYSTEM", "Nope declines your group invitation.")
  W.fire("CHAT_MSG_WHISPER", "port to org", "Cheat")
  joined(W, "Cheat")
  W.ns.RemoveCustomer(customer("Cheat"), true)
  local v = W.ns.LedgerView()
  eq(v.customers, 3, "the ledger counts every customer this session")
  eq(v.paid, 1, "and who paid")
  eq(v.blacklisted, 1, "and who was blacklisted")
  local byName = {}
  for _, e in ipairs(v.entries) do byName[e.name] = e end
  eq(byName.Ann.paid, 5000, "Ann's payment is in the ledger")
  eq(byName.Ann.dest, "Undercity", "with where she went")
  eq(byName.Nope.gone, "declined", "Nope's row says why they left")
  check(byName.Cheat.blacklisted ~= nil, "Cheat is marked blacklisted")
  eq(v.entries[1].name, "Cheat", "newest first")

  eq(PortalDeskLedgerButton.fs:GetText(), "Open ledger", "the stats panel has an Open ledger button")
  PortalDeskLedgerButton._scripts.OnClick(PortalDeskLedgerButton)
  check(PortalDeskLedger._shown, "it opens the ledger window")
  eq(PortalDeskLedgerButton.fs:GetText(), "Close ledger", "and then offers to close it")
  eq(PortalDeskLedger.customers.value:GetText(), "1/3", "it shows paid out of all customers")
  eq(PortalDeskLedgerRow1.cells[2]:GetText(), "Cheat", "and lists them, newest first")

  W.clock = W.clock + 3 * 24 * 3600
  W.fire("ADDON_LOADED", "PortalDesk")
  eq(#PortalDeskDB.journal, 0, "entries older than two days are deleted on load")
end

do
  local W = fresh()
  for _, m in ipairs({ "hey, can you buff me please", "buff pls", "int buff?", "can i get ai" }) do
    W.fire("CHAT_MSG_WHISPER", m, "Buffy")
    eq(customer("Buffy"), nil, "a buff request is not a portal customer: " .. m)
  end
  W.fire("CHAT_MSG_WHISPER", "port to thunder bluff pls", "Tb")
  check(customer("Tb") ~= nil and customer("Tb").dest == "thunderbluff", "Thunder Bluff still matches")
end

do
  local W = fresh()
  W.fire("CHAT_MSG_WHISPER", "port to uc", "Ann")
  joined(W, "Ann")
  W.ns.Refresh()
  local t = _G["PortalDeskTrade" .. rowOf("Ann")]
  local c = rawget(t, "_color")
  check(c and c[2] > 0.55 and c[2] > c[1] * 2, "in range, Trade is a bright green, not a dim one")
end

do
  local W = fresh()
  W.fire("CHAT_MSG_WHISPER", "port to uc", "Ann")
  W.far.Ann = true
  joined(W, "Ann")
  W.ns.Refresh()
  local t = _G["PortalDeskTrade" .. rowOf("Ann")]
  eq(t.fs:GetText(), "Too far to trade", "out of range the button says it is too far to trade, not just Too far")
  W.far.Ann = nil
  W.ns.Refresh()
  local c = rawget(t.fs, "_textColor")
  check(c and c[1] == 1 and c[2] == 1 and c[3] == 1 and c[4] == 1,
    "walking into range, the label is set back to fully opaque white, not left at the faded alpha")
  W.trade("Ann", 5000)
  W.ns.Refresh()
  check(t._shown and t.fs:GetText() == "Paid", "once Ann has paid the Trade button becomes a Paid marker, not a gap")
  t._scripts.PostClick(t, "LeftButton", GetCVarBool("ActionButtonUseKeyDown"))
  eq(#(W.tradesOpened or {}), 0, "and clicking it opens no trade")
  check(_G["PortalDeskStatus" .. rowOf("Ann")].fs:GetText() == "PAID", "and her row still says PAID")

  W.fire("CHAT_MSG_WHISPER", "port to uc", "Bob")
  joined(W, "Bob")
  W.clickTrade(rowOf("Bob"))
  W.fire("UI_ERROR_MESSAGE", 1, "Target is busy")
  check(table.concat(PortalDeskDB.log, "\n"):find("WoW said: Target is busy", 1, true), "WoW's red error during a trade ask lands in the log")
  W.clock = W.clock + 5
  W.tick()
  check(table.concat(PortalDeskDB.log, "\n"):find("Trade with Bob never opened", 1, true), "a trade that never opens is logged")
end

do
  local W = fresh()
  W.fire("CHAT_MSG_SAY", "zap me to undercity", "Zip")
  eq(customer("Zip"), nil, "an unknown word is not a request")
  PortalDeskDB.words.want.extra["zap me"] = true
  W.ns.WordsChanged()
  W.fire("CHAT_MSG_SAY", "zap me to undercity", "Zip")
  check(customer("Zip") ~= nil, "a custom phrase makes it a request")

  PortalDeskDB.words.want.off.port = true
  W.ns.WordsChanged()
  W.fire("CHAT_MSG_SAY", "wtb port uc", "Off")
  eq(customer("Off"), nil, "a built-in word switched off no longer counts")
  PortalDeskDB.words.want.off.port = nil
  W.ns.WordsChanged()
  W.fire("CHAT_MSG_SAY", "wtb port uc", "Off")
  check(customer("Off") ~= nil, "switched back on, it counts again")

  PortalDeskDB.words.ignore.extra.ride = true
  W.ns.WordsChanged()
  W.fire("CHAT_MSG_WHISPER", "need a ride to undercity", "Rider")
  eq(customer("Rider"), nil, "a custom ignore word stops a request")
  eq(W.ns.CleanTerm("  Mage-Port!! "), "mage port", "custom terms are cleaned to lowercase words")
  eq(W.ns.CleanTerm("x"), nil, "one letter is too short")
end

do
  local W = fresh()
  PortalDeskDB.listen.say = false
  W.fire("CHAT_MSG_SAY", "wtb port uc", "Sayer")
  eq(customer("Sayer"), nil, "with /say switched off, /say requests are ignored")
  W.fire("CHAT_MSG_WHISPER", "port uc", "Whis")
  check(customer("Whis") ~= nil, "whispers still work")
  PortalDeskDB.listen.whisper = false
  W.fire("CHAT_MSG_WHISPER", "port uc", "Whis2")
  eq(customer("Whis2"), nil, "with whispers off, whispers are ignored")
end

do
  local W = fresh()
  PortalDeskDB.autoBlacklist = false
  W.fire("CHAT_MSG_WHISPER", "port uc", "Zed")
  joined(W, "Zed")
  W.clock = W.clock + 181
  W.tick()
  eq(W.kicks[1], "Zed", "a non-payer is still removed")
  eq(PortalDeskDB.blacklist.zed, nil, "but not blacklisted when auto-blacklist is off")
end

do
  local W = fresh()
  SlashCmdList.PORTALDESK("friend Pal")
  W.fire("CHAT_MSG_WHISPER", "port uc", "Pal")
  joined(W, "Pal")
  eq(customer("Pal").status, "paid", "a friend counts as paid as soon as they join")
  eq(W.action().kind, "cast", "so the next action is the portal")
  SlashCmdList.PORTALDESK("block Pal")
  eq(PortalDeskDB.friends.pal, nil, "blocking someone takes them off the friends list")
end

do
  local W = fresh()
  check(rawget(_G, "PortalDeskOptionsButton") == nil, "no options button on the main window")
  eq(W.settingsCategory and W.settingsCategory.name, "PortalDesk", "PortalDesk is listed under the game's AddOns options")
  check(W.settingsCategory.frame == PortalDeskOptions, "and that page is the options themselves, not a launcher")
  SlashCmdList.PORTALDESK("options")
  eq(W.openedCategory, "PortalDesk", "/pd options opens the game's options at PortalDesk")
  eq(PortalDeskOptPrice:GetText(), "50s", "the price box shows the price the way you'd type it")
  PortalDeskOptPrice:SetText("75s")
  PortalDeskOptPrice._scripts.OnEnterPressed(PortalDeskOptPrice)
  eq(PortalDeskDB.price, 7500, "typing a new price and pressing Enter saves it")
  local say = PortalDeskOptListen_say
  eq(say.fs:GetText(), "On", "listen to /say starts On")
  say._scripts.OnClick(say)
  eq(PortalDeskDB.listen.say, false, "clicking it switches /say off")
  eq(say.fs:GetText(), "Off", "and it says Off")

  PortalDeskOptionsTab_words._scripts.OnClick(PortalDeskOptionsTab_words)
  local add = PortalDeskOptAdd_want
  add:SetText("Mage Port!")
  PortalDeskOptAddButton_want._scripts.OnClick(PortalDeskOptAddButton_want)
  check(PortalDeskDB.words.want.extra["mage port"], "typing a phrase and clicking Add saves it")
  local chip
  for i = 1, 40 do
    local c = rawget(_G, "PortalDeskOptWord_want" .. i)
    if c and rawget(c, "word") == "port" then chip = c end
  end
  check(chip ~= nil, "built-in words are listed")
  chip._scripts.OnClick(chip)
  check(PortalDeskDB.words.want.off.port, "clicking a built-in word switches it off")

  PortalDeskOptionsTab_players._scripts.OnClick(PortalDeskOptionsTab_players)
  PortalDeskOptAdd_blacklist:SetText("Griefer")
  PortalDeskOptAddButton_blacklist._scripts.OnClick(PortalDeskOptAddButton_blacklist)
  check(PortalDeskDB.blacklist.griefer ~= nil, "a name typed into the blacklist is blocked")
  local row = PortalDeskOpt_blacklistRow1
  row._scripts.OnClick(row)
  eq(PortalDeskDB.blacklist.griefer, nil, "Unblock takes them off")

  PortalDeskOptions:Hide()
  PortalDeskDB.price = 6000
  SlashCmdList.PORTALDESK("options")
  PortalDeskOptionsTab_general._scripts.OnClick(PortalDeskOptionsTab_general)
  eq(PortalDeskOptPrice:GetText(), "60s", "every time the page opens, its boxes are filled from your settings")
end

-- a bare "inv" whisper is asked about
local function order(msg, whispered)
  return ns.ReadOrder(msg, allNames, whispered, nil) or {}
end
for _, m in ipairs({ "inv", "inv pls", "invite", "can i get an inv?", "INV", "invite me please" }) do
  check(order(m, true).ask, "bare invite whisper is asked about: " .. m)
end
for _, m in ipairs({ "invite to guild?", "inv for dungeon", "inv for water", "inv me to your raid", "ginv" }) do
  check(not order(m, true).ask, "invite for something else is ignored: " .. m)
end
check(not order("inv", false).ask, "a bare inv in public chat is not for you")
check(order("inv uc", true).portal, "inv with a city is a portal order")

do
  local W = fresh()
  W.zone = "Orgrimmar"
  W.fire("CHAT_MSG_WHISPER", "inv", "Here")
  check(W.said("WHISPER", "^%[PortalDesk%] Where to%? I do UC, TB,"), "the question skips the city you're in")
  W.zone = nil
  W.fire("CHAT_MSG_WHISPER", "inv", "Shy")
  eq(#W.invites, 0, "bare inv: not invited yet")
  check(W.said("WHISPER", "^%[PortalDesk%] Where to%? I do Org, UC, TB, Dal, Legion Dal, 50s%. Whisper me the city%.$"),
    "asked where to, with the cities and price")
  local lines = W.ns.BoardLines(PortalDeskDB.customers)
  eq(lines[1] and lines[1].asked, 2, "the board counts the people asked where to")
  eq(PortalDeskRow1.name:GetText(), "|cff9d9d9d2 asked where to|r", "and says so")
  check(PortalDeskRow1.tip ~= nil, "with a tooltip explaining it")
  W.fire("CHAT_MSG_WHISPER", "inv pls", "Shy")
  local asks = 0
  for _, l in ipairs(W.log) do if l[1] == "WHISPER" and l[3] == "Shy" and l[2]:find("Where to") then asks = asks + 1 end end
  eq(asks, 1, "asking again doesn't repeat the question")
  W.fire("CHAT_MSG_WHISPER", "uc", "Shy")
  eq(W.invites[1], "Shy", "answering with a city gets the invite")
  eq(customer("Shy").dest, "undercity", "for that city")
  check(W.said("WHISPER", "Invite sent%. Portal to Undercity, 50s, trade me%."), "and the usual invite whisper")
  eq(customer("Shy").ask, "inv / uc", "both messages are kept for the tooltip")

  W.fire("CHAT_MSG_WHISPER", "inv", "Silent")
  W.clock = W.clock + 301
  W.tick()
  eq(customer("Silent"), nil, "someone who never answers is dropped after 5 minutes")
  eq(PortalDeskDB.journal[#PortalDeskDB.journal].gone, "never said where to", "and the ledger says why")

  SlashCmdList.PORTALDESK("adtext " .. string.rep("x", 300))
  W.ns.Advertise()
  local longest = 0
  for _, l in ipairs(W.log) do if l[1] == "YELL" then longest = math.max(longest, #l[2]) end end
  check(longest > 0 and longest <= 255, "a long custom advert plus the tag still fits one chat line")
end

do
  local src = io.open(addon .. "/Core.lua"):read("a")
  check(not src:find("AUTO_CAST") and not src:find("CastSpellByID"), "no automatic casting left in the addon")
end

print(string.format("%d passed, %d failed", passes, fails))
os.exit(fails == 0 and 0 or 1)
