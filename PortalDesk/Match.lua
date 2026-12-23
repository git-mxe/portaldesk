local _, ns = ...

local STOP = {
  port = true, ports = true, portal = true, portals = true, to = true, pls = true, plz = true,
  please = true, the = true, a = true, me = true, need = true, wtb = true, want = true, go = true,
  can = true, i = true, get = true, thanks = true, thx = true, ty = true, hi = true, hello = true,
  hey = true, yo = true, ["for"] = true, ["and"] = true, of = true, city = true, mage = true, inv = true,
  invite = true, im = true, going = true, like = true, would = true, id = true, one = true,
}

-- chat links arrive as "|cff71d5ff|Hspell:11418:0|h[Portal: Undercity]|h|r"; keep only the visible text
local function plain(msg)
  return (msg:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1"))
end

local function tokens(msg)
  local out = {}
  msg = plain(msg):lower():gsub("'", "")
  for w in msg:gmatch("%a+") do out[#out + 1] = w end
  return out
end

local function canon(s)
  return (s:lower():gsub("[^%a]", ""))
end

local function distance(a, b, cap)
  local la, lb = #a, #b
  if math.abs(la - lb) > cap then return cap + 1 end
  local prev2, prev, cur = {}, {}, {}
  for j = 0, lb do prev[j] = j end
  for i = 1, la do
    cur = { [0] = i }
    local rowMin = i
    local ca = a:byte(i)
    for j = 1, lb do
      local cb = b:byte(j)
      local cost = (ca == cb) and 0 or 1
      local v = math.min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost)
      if i > 1 and j > 1 and ca == b:byte(j - 1) and a:byte(i - 1) == cb then
        v = math.min(v, prev2[j - 2] + 1)
      end
      cur[j] = v
      if v < rowMin then rowMin = v end
    end
    if rowMin > cap then return cap + 1 end
    prev2, prev = prev, cur
  end
  return prev[lb]
end

local function fuzzCap(len)
  if len < 4 then return 0 end
  if len <= 5 then return 1 end
  if len <= 9 then return 2 end
  return 3
end

local function score(word, alias)
  if word == alias then return 0 end
  if #word >= 4 and #alias >= 6 and alias:sub(1, #word) == word then return 0.5 end
  local cap = math.min(fuzzCap(#alias), fuzzCap(#word))
  if cap == 0 then return nil end
  local d = distance(word, alias, cap)
  if d <= cap then return d end
  return nil
end

function ns.MatchDestination(msg, available)
  local words = tokens(msg)
  local content = {}
  for _, w in ipairs(words) do
    if not STOP[w] then content[#content + 1] = w end
  end
  if #content == 0 then return nil, {} end

  local probes = {}
  for i, w in ipairs(content) do
    probes[#probes + 1] = w
    if content[i + 1] then probes[#probes + 1] = w .. content[i + 1] end
    if content[i + 2] then probes[#probes + 1] = w .. content[i + 1] .. content[i + 2] end
  end
  local short = #content <= 3

  local best, bestHits, bestDests = math.huge, 0, {}
  for _, dest in ipairs(available) do
    local destBest, hits = math.huge, 0
    for _, a in ipairs(dest.aliases) do
      local alias, weak = a, false
      if type(a) == "table" then alias, weak = a[1], a.weak end
      alias = canon(alias)
      if not weak or short then
        for _, p in ipairs(probes) do
          local s = score(p, alias)
          if s then
            if s < destBest then destBest = s end
            if s <= 0.5 then hits = hits + 1 end
          end
        end
      end
    end
    if destBest < math.huge then
      if destBest < best or (destBest == best and hits > bestHits) then
        best, bestHits, bestDests = destBest, hits, { dest }
      elseif destBest == best and hits == bestHits then
        bestDests[#bestDests + 1] = dest
      end
    end
  end

  if #bestDests == 1 then return bestDests[1] end
  return nil, bestDests
end

local function set(list)
  local t = {}
  for w in list:gmatch("%S+") do t[w] = true end
  return t
end

local PORTAL = set("port ports portal portals porta portl portel protal potral prot tp teleport")
local BUY = set("wtb lf need needing looking anyone any buy buying someone who can could pls plz please")
local SELL = set("wts selling sell offering lfw")
local OFFTOPIC = set([[water waters food drink drinks refreshment refreshments mana bread conjure
  conjured muffin muffins strudel strudels cookies bun buns table tables gem gems summon summons summ sum boost boosting
  carry guild ginv dungeon raid tank healer heals dps lfg lfm mythic key keys
  buff buffs buffed int intellect brilliance ai]])

local function hasAny(words, list)
  for _, w in ipairs(words) do
    if list[w] then return true end
  end
  return false
end

local function sorted(t)
  local out = {}
  for w in pairs(t) do out[#out + 1] = w end
  table.sort(out)
  return out
end

-- the built-in lists, shown in the options window; users switch words off and add their own
ns.WORDS = { want = sorted(PORTAL), ignore = sorted(OFFTOPIC) }
local BUILT_IN = { want = PORTAL, ignore = OFFTOPIC }
local active = { want = PORTAL, ignore = OFFTOPIC }
local extra = { want = {}, ignore = {} }

-- a custom term is lowercase letters and single spaces, so "mage port" can be a phrase
function ns.CleanTerm(s)
  s = (s or ""):lower():gsub("'", ""):gsub("[^%a]+", " "):gsub("^ +", ""):gsub(" +$", "")
  if #s < 2 or #s > 30 then return nil end
  return s
end

-- cfg = { want = { off = { [word] = true }, extra = { [term] = true } }, ignore = { ... } }
function ns.SetWords(cfg)
  for kind, base in pairs(BUILT_IN) do
    local c = cfg and cfg[kind] or {}
    local on = {}
    for w in pairs(base) do
      if not (c.off and c.off[w]) then on[w] = true end
    end
    active[kind] = on
    extra[kind] = {}
    for term in pairs(c.extra or {}) do extra[kind][#extra[kind] + 1] = " " .. term .. " " end
  end
end

local function has(kind, words)
  if hasAny(words, active[kind]) then return true end
  if #extra[kind] == 0 then return false end
  local line = " " .. table.concat(words, " ") .. " "
  for _, term in ipairs(extra[kind]) do
    if line:find(term, 1, true) then return true end
  end
  return false
end

local ADVERT_CITIES = 3

local function citiesNamed(words, list)
  local seen, n = {}, 0
  for _, w in ipairs(words) do
    local d = ns.MatchDestination(w, list)
    if d and not seen[d.key] then seen[d.key], n = true, n + 1 end
  end
  return n
end

local function splitRoute(msg)
  local s = " " .. plain(msg):lower() .. " "
  local i, j, from = s:find("%sfrom%s+([%a']+)")
  if from then return from, s:sub(1, i) .. s:sub(j + 1) end
  for _, sep in ipairs({ "%->", ">", "%sto%s", "%s2%s" }) do
    local i, j = s:find(sep)
    if i then return s:sub(1, i - 1), s:sub(j + 1) end
  end
end

function ns.IsPortalRequest(msg, available, whispered, here)
  if msg:find("|Hspell:") then return false end
  local words = tokens(msg)
  if hasAny(words, SELL) or citiesNamed(words, available) >= ADVERT_CITIES then return false end
  local portal = has("want", words)

  local dest = ns.MatchDestination(msg, available)
  local left, right = splitRoute(msg)
  local origin = left and ns.MatchDestination(left, ns.DESTINATIONS)
  if origin then dest = ns.MatchDestination(right, available) end

  if has("ignore", words) and not (portal and dest) then return false end
  if origin and here and origin.key ~= here then return false end
  if here and dest and dest.key == here then return false end
  local ok
  if whispered then ok = portal or dest ~= nil
  else ok = portal and (dest ~= nil or hasAny(words, BUY)) end
  if ok then return true, dest end
  return false
end

local INVITE = set("inv invite invit invi invy inviet ivn")

-- { portal = true, dest } for a portal request, { ask = true } for a whisper that only says "inv", or nil
function ns.ReadOrder(msg, available, whispered, here)
  local ok, dest = ns.IsPortalRequest(msg, available, whispered, here)
  if ok then return { portal = true, dest = dest } end
  if not whispered or msg:find("|Hspell:") then return end
  local words = tokens(msg)
  if hasAny(words, INVITE) and not hasAny(words, SELL) and not has("ignore", words) then return { ask = true } end
end

ns._distance = distance
