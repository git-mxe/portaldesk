local _, ns = ...

-- spells: every faction variant of the portal; the addon offers whichever the mage knows.
-- weak aliases are common words ("if") and only count in very short messages.
ns.DESTINATIONS = {
  { key = "orgrimmar",    label = "Orgrimmar",     short = "Org",       spells = { 11417 },
    aliases = { "orgrimmar", "org", "og", "orgri", "orgrim", "ogrimmar", "orgrimar", "orgimmar" } },
  { key = "undercity",    label = "Undercity",     short = "UC",        spells = { 11418 },
    aliases = { "undercity", "uc", "undercit" } },
  { key = "thunderbluff", label = "Thunder Bluff", short = "TB",        spells = { 11420 },
    aliases = { "thunderbluff", "tb", "thunder", "bluff" } },
  { key = "silvermoon",   label = "Silvermoon",    short = "Silvermoon", spells = { 32267 },
    aliases = { "silvermoon", "smc", "quelthalas" } },
  { key = "stonard",      label = "Stonard",       short = "Stonard",   spells = { 49361 },
    aliases = { "stonard", "swampofsorrows" } },
  { key = "warspear",     label = "Warspear",      short = "Warspear",  spells = { 176244 },
    aliases = { "warspear", "ashran" } },
  { key = "dazaralor",    label = "Dazar'alor",    short = "Dazar'alor", spells = { 281402 },
    aliases = { "dazaralor", "dazar", "zuldazar", "zandalar" } },

  { key = "stormwind",    label = "Stormwind",     short = "SW",        spells = { 10059 },
    aliases = { "stormwind", "sw", "storm", "stormwind city" } },
  { key = "ironforge",    label = "Ironforge",     short = "IF",        spells = { 11416 },
    aliases = { "ironforge", "iron", { "if", weak = true } } },
  { key = "darnassus",    label = "Darnassus",     short = "Darnassus", spells = { 11419 },
    aliases = { "darnassus", "darn", "darna", "darnasus", "teldrassil" } },
  { key = "exodar",       label = "Exodar",        short = "Exodar",    spells = { 32266 },
    aliases = { "exodar", "exo", "azuremyst" } },
  { key = "theramore",    label = "Theramore",     short = "Theramore", spells = { 49360 },
    aliases = { "theramore", "thera", "dustwallow" } },
  { key = "stormshield",  label = "Stormshield",   short = "Stormshield", spells = { 176246 },
    aliases = { "stormshield", "ashran" } },
  { key = "boralus",      label = "Boralus",       short = "Boralus",   spells = { 281400 },
    aliases = { "boralus", "bora", "kultiras" } },

  { key = "shattrath",    label = "Shattrath",     short = "Shatt",     spells = { 35717, 33691 },
    aliases = { "shattrath", "shatt", "shat", "shatrath", "outland" } },
  { key = "dalaran",      label = "Dalaran (Northrend)", short = "Dal",  spells = { 53142 },
    aliases = { "dalaran", "dal", "northrend", "wotlk", "wrath", "crystalsong" } },
  { key = "tolbarad",     label = "Tol Barad",     short = "Tol Barad", spells = { 88346, 88345 },
    aliases = { "tolbarad", "tol", "barad" } },
  { key = "vale",         label = "Vale of Eternal Blossoms", short = "Vale", spells = { 132626, 132620 },
    aliases = { "valeofeternalblossoms", "vale", "veb", "pandaria", "shrine", "mop" } },
  { key = "dalaranbi",    label = "Dalaran (Broken Isles)", short = "Legion Dal", spells = { 224871 },
    aliases = { "dalaran", "dal", "legion", "brokenisles", "legiondal", { "bi", weak = true } } },
  { key = "oribos",       label = "Oribos",        short = "Oribos",    spells = { 344597 },
    aliases = { "oribos", "shadowlands", { "sl", weak = true } } },
  { key = "valdrakken",   label = "Valdrakken",    short = "Vald",      spells = { 395289 },
    aliases = { "valdrakken", "vald", "valdraken", "dragonflight", "df" } },
  { key = "dornogal",     label = "Dornogal",      short = "Dornogal",  spells = { 446534 },
    aliases = { "dornogal", "dorn", "khazalgar", "tww" } },
}

ns.RUNE_OF_PORTALS = 17032
