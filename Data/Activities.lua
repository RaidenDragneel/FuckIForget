--[[
  Recurring activities database - WoW Forever (client 1.60.1)
  Only content that is live in game as of 2026-11-30.
  Not included on purpose: raids (open 9 Dec), world bosses (not announced),
  Field of Honor weeks 5-10 (not unlocked yet).

  How detection works
  - questID present  -> C_QuestLog.IsQuestFlaggedCompleted(questID)
  - questID == nil    -> match by quest title (titlePattern) / NPC name and
                         learn the real ID into SavedVariables on accept/turn-in
  - factions          -> resolved by name at runtime (factionID only where known)
  - cooldowns         -> resolved by spell name in the player's spellbook

  confidence: "verified"  = ID/data confirmed on Wowhead / warcraft.wiki.gg
              "reported"  = community guides, not checked in game
              "check"     = must be confirmed in game before release
  Coordinates are zone coordinates (0-100). mapID = classic uiMapID (check).
]]

local _, ns = ...
ns = ns or {}

local DB = {}
ns.DB = DB

DB.meta = {
  version = 1,
  updated = "2026-11-30",
  gameBuild = "1.60.1",
}

---------------------------------------------------------------------------
-- RESETS
---------------------------------------------------------------------------
-- Read from the client first; the fixed values are only a fallback.
DB.reset = {
  dailyAPI  = "GetQuestResetTime",                        -- seconds to daily reset (check exists)
  weeklyAPI = "C_DateAndTime.GetSecondsUntilWeeklyReset", -- check exists in 1.60.1
  fallback = {
    EU = { weekday = 4, hourUTC = 4, confidence = "check" }, -- Wednesday (Lua wday: 1=Sun)
    US = { weekday = 3, hourUTC = 15, confidence = "check" }, -- Tuesday
  },
}

---------------------------------------------------------------------------
-- MAPS & NPCs
---------------------------------------------------------------------------
DB.maps = {
  StranglethornVale = { mapID = 1434, name = "Stranglethorn Vale" },
  Tanaris           = { mapID = 1446, name = "Tanaris" },
  RedridgeMountains = { mapID = 1433, name = "Redridge Mountains" },
  TheBarrens        = { mapID = 1413, name = "The Barrens" },
  ElwynnForest      = { mapID = 1429, name = "Elwynn Forest" },
  Mulgore           = { mapID = 1412, name = "Mulgore" },
  Riverglades       = { mapID = nil,  name = "Riverglades" }, -- new Forever zone, ID unknown
}

DB.npcs = {
  PixXizzix = {
    name = "Pix Xizzix", title = "Undermine Trader",
    map = "StranglethornVale", x = 28.4, y = 75.8, subzone = "Booty Bay",
    confidence = "verified",
  },
  WizzikDustfizz = {
    name = "Wizzik Dustfizz",
    map = "Tanaris", x = 51.9, y = 27.2, subzone = "Gadgetzan",
    confidence = "verified",
  },
  MarcyBaker = {
    name = "Marcy Baker", title = "Inventory Intake",
    map = "RedridgeMountains", x = 10.5, y = 72.7, subzone = "Three Corners",
    faction = "Alliance", confidence = "reported",
  },
  Dokimi = {
    name = "Dokimi", title = "Supply Officer",
    map = "TheBarrens", x = 50.0, y = 29.2, subzone = "west of the Crossroads",
    faction = "Horde", confidence = "reported",
  },
  MadamSwyndle = {
    name = "Madam Swyndle", title = "Agent of the Black Market",
    map = "Riverglades", x = nil, y = nil, subzone = "Powderfuse Port",
    confidence = "reported",
  },
}

---------------------------------------------------------------------------
-- WEEKLY: In Demand (Pix Xizzix) - one rotating variant per week
-- Removed from the quest log at weekly reset (hotfix 2026-11-13): no catch-up.
---------------------------------------------------------------------------
DB.inDemand = {
  key = "IN_DEMAND",
  frequency = "weekly",
  minLevel = 60,
  side = "Both",
  shareable = true,
  npc = "PixXizzix",
  titlePattern = "^In Demand %- ",
  catchUp = false,
  reward = {
    itemID = 271994, -- Undermine Satchel
    gold = { 10, 20, 40, 100 }, -- random treasure: Gold Nugget, Huge Quartz Gem, Silver Necklace, Gold Ring
  },
  variants = {
    {
      questID = 96076, title = "In Demand - Ancient Elven Curiosities",
      seenLive = true, confidence = "verified",
      objectives = {
        { item = "Felvine Seed",                boss = "Alzzin the Wildshaper", dungeon = "Dire Maul East" },
        { item = "Ancient Memento",             boss = "Prince Tortheldrin",    dungeon = "Dire Maul West" },
        { item = "Earthstone Diamond Pinky Ring", boss = "King Gordok",         dungeon = "Dire Maul North" },
      },
    },
    {
      questID = nil, title = "In Demand - Blackrock Legal Records",
      seenLive = true, confidence = "reported", -- ID to learn in game
      objectives = {
        { item = "Nefarion's Remit",            boss = "General Drakkisath",          dungeon = "Upper Blackrock Spire" },
        { item = "Overseer's License",          boss = "Overlord Wyrmthalak",         dungeon = "Lower Blackrock Spire" },
        { item = "Bronzebeard Wedding Contract", boss = "Emperor Dagran Thaurissan",  dungeon = "Blackrock Depths" },
      },
    },
    {
      questID = 96087, title = "In Demand - Plague Records",
      seenLive = false, confidence = "verified",
      objectives = {
        { item = "Headmaster's Records",        boss = "Darkmaster Gandling",          dungeon = "Scholomance" },
        { item = "Grain Shipment Orders",       boss = "Baron Rivendare",              dungeon = "Stratholme" },
        { item = "Dathrohan's Correspondence",  boss = "Grand Crusader Saidan Dathrohan", dungeon = "Scarlet Bastion" },
      },
    },
    {
      questID = 96088, title = "In Demand - Titan Relics",
      seenLive = true, confidence = "verified",            -- seen in game, week of 30 Nov 2026
      objectives = {
        { item = "Ysera's Tear",                boss = "Shade of Eranikus",  dungeon = "Sunken Temple" },
        { item = "Mark of Xavius",              boss = "Varrox Bleakhoof",   dungeon = "Blackmaw Hold" },
        { item = "Freya's Sigil",               boss = "Nanaya",             dungeon = "Shaper's Terrace" },
      },
    },
  },
}

---------------------------------------------------------------------------
-- WEEKLY: Field of Honor (PvP Season Journey) - one new step per reset
-- Unlocked steps stay available for the whole season (catch-up allowed).
-- Chain is 10 steps; only steps live today are listed.
---------------------------------------------------------------------------
DB.fieldOfHonor = {
  key = "FIELD_OF_HONOR",
  frequency = "weekly",
  minLevel = 60,
  side = "Both",
  shareable = false,
  npc = "WizzikDustfizz",
  titlePattern = "^Field of Honor: Week (%d+)",
  catchUp = true,
  totalSteps = 10,
  legacyPointWeeks = { [4] = true, [7] = true, [10] = true },
  rankPointCapMax = 24750, -- weekly cap rises to this (Rank 14); RP above cap are lost
  weeks = {
    { week = 1, questID = 96912, objective = "Win 10 duels",                                honor = 300, rankPoints = 500, confidence = "verified" },
    { week = 2, questID = 96913, objective = "Complete 3 Warsong Gulch battles",            honor = 300, rankPoints = 500, confidence = "verified" },
    { week = 3, questID = 96914, objective = "Kill 25 enemy players in Warsong Gulch",      honor = 300, rankPoints = 500, confidence = "verified" },
    { week = 4, questID = 96915, objective = "Complete 3 Arathi Basin battles",             honor = 300, rankPoints = 750, legacyPoint = true, confidence = "verified" },
  },
}

---------------------------------------------------------------------------
-- DAILY: Craftsman's Writs (supply faction reputation)
-- Sealed writs drop from chests / dungeons (mobs 10+), open into a random
-- "Craftsman's Writ: <item>" quest. Each specific writ: once per day.
---------------------------------------------------------------------------
DB.writs = {
  key = "WRITS",
  frequency = "daily",
  perWrit = true, -- the limit is per individual writ, not global
  questTitlePattern = "^Craftsman's Writ: ",
  sealed = {
    { name = "Sealed Apprentice's Writ",  tier = "Apprentice", rep = nil, confidence = "check" },
    { name = "Sealed Journeyman's Writ",  tier = "Journeyman", rep = 75,  confidence = "reported" },
    { name = "Sealed Expert's Writ",      tier = "Expert",     rep = 125, confidence = "reported" },
    { name = "Sealed Artisan's Writ",     tier = "Artisan",    rep = 200, confidence = "reported" },
  },
  rewardFaction = { Alliance = "AZEROTH_COMMERCE_AUTHORITY", Horde = "DUROTAR_SUPPLY_LOGISTICS" },
}

---------------------------------------------------------------------------
-- DAILY / MULTI-DAY: Profession & Legacy cooldowns
-- Resolve spellID at runtime by name; read remaining time with GetSpellCooldown.
-- Visibility: an entry is shown only if the character has it — the profession
-- is learned (GetSkillLineInfo) AND the spell is known (IsSpellKnown / spellbook);
-- legacyPerk entries only if the perk is unlocked. Writs need no profession.
---------------------------------------------------------------------------
DB.cooldowns = {
  {
    key = "TRANSMUTE_ELEMENTAL", profession = "Alchemy",
    namePattern = "^Transmute: ", excludes = { "Arcanite", "Legionite" },
    sharedTimer = true, hours = 23, confidence = "reported",
  },
  {
    key = "TRANSMUTE_ARCANITE", profession = "Alchemy",
    spellName = "Transmute: Arcanite", spellIDHint = 17187,
    hours = 47, confidence = "reported",
  },
  {
    key = "TRANSMUTE_LEGIONITE", profession = "Alchemy",
    spellName = "Transmute: Legionite", spellIDHint = nil, -- new in Forever
    hours = 47, confidence = "reported",
  },
  {
    key = "MOONCLOTH", profession = "Tailoring",
    spellName = "Mooncloth", spellIDHint = 18560,
    hours = 95, confidence = "reported",
  },
  {
    key = "DEDICATED_STUDY", profession = nil, legacyPerk = true,
    spellName = "Dedicated Study", spellIDHint = nil,
    hours = 24, confidence = "check",
  },
}

---------------------------------------------------------------------------
-- DAILY-ISH: Black Market Auction House (lots rotate roughly daily)
---------------------------------------------------------------------------
DB.blackMarket = {
  key = "BLACK_MARKET",
  frequency = "daily",
  npc = "MadamSwyndle",
  note = "Lots rotate about once a day; reminder only, no completion state.",
  confidence = "reported",
}

---------------------------------------------------------------------------
-- MONTHLY: Darkmoon Faire
-- Opens the Monday after the first Saturday, lasts 7 days, alternates zones.
-- Prefer the in-game calendar (C_Calendar) if available.
---------------------------------------------------------------------------
DB.darkmoonFaire = {
  key = "DARKMOON_FAIRE",
  frequency = "monthly",
  rule = "monday_after_first_saturday",
  durationDays = 7,
  openHourRealm = 4,
  -- anchor: Nov 2026 = Elwynn, then alternates every month
  anchor = { year = 2026, month = 11, location = "ElwynnForest" },
  locations = { "ElwynnForest", "Mulgore" },
  knownDates = {
    { year = 2026, month = 11, day = 9, location = "ElwynnForest", confidence = "verified" },
    { year = 2026, month = 12, day = 7, location = "Mulgore",      confidence = "reported" },
  },
  saygeBuffHours = 2, -- not active in raids
  -- What the Darkmoon tab tracks (Faire unchanged from Classic per guides)
  activities = {
    { key = "SAYGE",   name = "Sayge's Fortune", desc = "Pick a 2h buff by answering Sayge", onlyWhileOpen = true },
    { key = "TICKETS", name = "Prize tickets",   desc = "Beast drops and crafted goods turned in for Darkmoon Faire Tickets", onlyWhileOpen = true },
    { key = "DECK",    name = "Darkmoon deck",   desc = "World-drop cards Ace to Eight; full deck turned in at the Faire", onlyWhileOpen = false },
  },
  confidence = "reported",
}

---------------------------------------------------------------------------
-- REPUTATIONS (no daily/weekly caps documented)
-- factionID only where known; otherwise resolve via faction name.
---------------------------------------------------------------------------
DB.factions = {
  AZEROTH_COMMERCE_AUTHORITY = {
    name = "Azeroth Commerce Authority", side = "Alliance", npc = "MarcyBaker",
    currency = "Merchant's Favor",
    sources = {
      { type = "writ",  desc = "Craftsman's Writs (daily per writ)" },
      { type = "crate", desc = "Filled Waylaid Crates (5-30 Merchant's Favor + rep)" },
      { type = "once",  desc = "Shipping Label (first crate): 50 Favor + 2000 rep" },
    },
    confidence = "reported",
  },
  DUROTAR_SUPPLY_LOGISTICS = {
    name = "Durotar Supply and Logistics", side = "Horde", npc = "Dokimi",
    currency = "Merchant's Favor",
    sources = {
      { type = "writ",  desc = "Craftsman's Writs (daily per writ)" },
      { type = "crate", desc = "Filled Waylaid Crates (5-30 Merchant's Favor + rep)" },
      { type = "once",  desc = "Shipping Label (first crate): 50 Favor + 2000 rep" },
    },
    confidence = "reported",
  },
  BARKSKIN_BURROW = {
    name = "Barkskin Burrow", side = "Both", zone = "Mount Hyjal", minLevel = 54,
    sources = { { type = "turnin", item = "Deadwood Tribal Beads", count = 8, rep = 150, capStanding = "Revered" } },
    confidence = "reported",
  },
  NIGHTCLAW_DRUIDS = {
    name = "Nightclaw Druids", side = "Both", zone = "Zephras Isle",
    sources = { { type = "turnin", item = "Al'Aketh Ear", count = 5, rep = 200, quest = "More Al'Aketh Ears" } },
    confidence = "reported",
  },
  KIRIN_TOR = {
    name = "Kirin Tor", side = "Alliance", zone = "Dalaran", minLevel = 48,
    sources = { { type = "turnin", item = "Unstable Magic", capStanding = "Honored" } },
    confidence = "reported",
  },
  EARTHEN_RING = {
    name = "Earthen Ring", side = "Horde", zone = "Mulgore", minLevel = 48,
    sources = { { type = "turnin", item = "Unstable Magic", capStanding = "Honored" } },
    confidence = "reported",
  },
  WINDSHAPERS = {
    name = "Windshapers", side = "Horde", zone = "Zephras Isle",
    sources = { { type = "turnin", item = "Runecloth", count = 20, rep = 50, quest = "Additional Runecloth" } },
    confidence = "reported",
  },
  HIGH_ORDER = {
    name = "High Order", side = "Alliance", zone = "Zephras Isle",
    sources = { { type = "turnin", item = "Runecloth", count = 20, rep = 50 } },
    confidence = "check",
  },
  DARKSPEAR_RAIDERS = {
    name = "Darkspear Raiders", side = "Horde", zone = "Darkspear Islands", minLevel = 30,
    sources = { { type = "pvp", desc = "Battlegrounds / Marks of Honor (3 win, 1 loss, max 30)" } },
    confidence = "reported",
  },
  THERAMORE_EXPEDITIONARY_FORCE = {
    name = "Theramore Expeditionary Force", side = "Alliance", zone = "Darkspear Islands", minLevel = 30,
    sources = { { type = "pvp", desc = "Battlegrounds / Marks of Honor (3 win, 1 loss, max 30)" } },
    confidence = "reported",
  },
  THE_WATCHERS = {
    name = "The Watchers", side = "Both", zone = "Barrow Deeps",
    sources = { { type = "turnin", item = "Unsullied Owl Statuette", rep = 1500 } },
    confidence = "check",
  },
  -- Quest-only factions (no known repeatable): tracked for standing only
  CENARION_SCOUTS             = { name = "Cenarion Scouts",             side = "Both",     questOnly = true },
  GUARDIANS_OF_HYJAL          = { name = "Guardians of Hyjal",          side = "Both",     questOnly = true },
  BOLDEROK_CLAN               = { name = "Bolder'ok Clan",              side = "Horde",    questOnly = true },
  BROTHERHOOD_OF_THE_HORSE    = { name = "Brotherhood of the Horse",    side = "Alliance", questOnly = true },
  POWDERFUSE                  = { name = "Powderfuse",                  side = "Both",     questOnly = true },
  -- Steamwheedle Cartel (classic IDs)
  BOOTY_BAY  = { name = "Booty Bay",  factionID = 21,  side = "Both", questOnly = true },
  GADGETZAN  = { name = "Gadgetzan",  factionID = 369, side = "Both", questOnly = true },
  RATCHET    = { name = "Ratchet",    factionID = 470, side = "Both", questOnly = true },
  EVERLOOK   = { name = "Everlook",   factionID = 577, side = "Both", questOnly = true },
}

---------------------------------------------------------------------------
-- RAIDS (unlock Wednesday 9 Dec 2026, level 60, weekly lockout)
-- Hidden as "Opens 9 Dec" until availableFrom; then lockout read with
-- GetSavedInstanceInfo. Card art: a texture from the game client (path to
-- find in the Forever client), never images shipped with the addon.
---------------------------------------------------------------------------
DB.raids = {
  availableFrom = { year = 2026, month = 12, day = 9 },
  lockout = "weekly",
  list = {
    { key = "BARROW_DEEPS",  name = "The Barrow Deeps", size = 10, bosses = 8,
      where = "Mount Hyjal (entrances also from Winterspring and Blackmaw Hold)", attunement = nil, texture = nil },
    { key = "HYJAL_SUMMIT",  name = "Hyjal Summit",     size = 20, bosses = 13,
      where = "Summit of Mount Hyjal, near Nordrassil", attunement = nil, texture = nil },
    { key = "ONYXIAS_LAIR",  name = "Onyxia's Lair",    size = 40, bosses = 1,
      where = "Dustwallow Marsh", attunement = "Drakefire Amulet (carried in bags)", texture = nil },
  },
  confidence = "verified",
}

---------------------------------------------------------------------------
-- PRE-RAID: attunements and dungeon sets (verified content only)
-- Chain progress: first questID not flagged completed = current step.
-- Barrow Deeps and Hyjal Summit: no attunement.
-- Left out until confirmed in game: Dungeon Set 2 (T0.5), raid tier sets,
-- UBRS key (Seal of Ascension quest 4742 still exists, need unclear).
---------------------------------------------------------------------------
DB.attunements = {
  ONYXIA = {
    raid = "ONYXIAS_LAIR",
    reward = { itemID = 16309, name = "Drakefire Amulet", note = "carry in bags, no need to equip" },
    confidence = "verified", -- Blizzard: chain unchanged from Classic
    Alliance = {
      { questID = 4182, name = "Dragonkin Menace",        where = "Burning Steppes" },
      { questID = 4183, name = "The True Masters",        where = "Redridge Mountains" },
      { questID = 4184, name = "The True Masters",        where = "Stormwind" },
      { questID = 4185, name = "The True Masters",        where = "Stormwind" },
      { questID = 4186, name = "The True Masters",        where = "Stormwind" },
      { questID = 4223, name = "The True Masters",        where = "Redridge Mountains" },
      { questID = 4224, name = "The True Masters",        where = "Burning Steppes" },
      { questID = 4241, name = "Marshal Windsor",         where = "Blackrock Depths" },
      { questID = 4242, name = "Abandoned Hope",          where = "Burning Steppes" },
      { questID = 4264, name = "A Crumpled Up Note",      where = "Blackrock Depths" },
      { questID = 4282, name = "A Shred of Hope",         where = "Blackrock Depths" },
      { questID = 4322, name = "Jail Break!",             where = "Blackrock Depths" },
      { questID = 6402, name = "Stormwind Rendezvous",    where = "Stormwind" },
      { questID = 6403, name = "The Great Masquerade",    where = "Stormwind" },
      { questID = 6501, name = "The Dragon's Eye",        where = "Winterspring" },
      { questID = 6502, name = "Drakefire Amulet",        where = "Upper Blackrock Spire" },
    },
    Horde = {
      { questID = nil,  name = "Warlord Goretooth's Command", where = "Badlands", item = 12563, note = "letter, starts from item" },
      { questID = 4903, name = "Warlord's Command",       where = "Lower Blackrock Spire" },
      { questID = 4941, name = "Eitrigg's Wisdom",        where = "Orgrimmar" },
      { questID = 4974, name = "For The Horde!",          where = "Upper Blackrock Spire" },
      { questID = 6566, name = "What the Wind Carries",   where = "Orgrimmar" },
      { questID = 6567, name = "The Champion of the Horde", where = "Desolace" },
      { questID = 6568, name = "The Testament of Rexxar", where = "Western Plaguelands" },
      { questID = 6569, name = "Oculus Illusions",        where = "Upper Blackrock Spire" },
      { questID = 6570, name = "Emberstrife",             where = "Dustwallow Marsh" },
      { questID = 6582, name = "The Test of Skulls, Scryer",    where = "Winterspring", elite = true },
      { questID = 6583, name = "The Test of Skulls, Somnus",    where = "Swamp of Sorrows", elite = true },
      { questID = 6584, name = "The Test of Skulls, Chronalis", where = "Tanaris", elite = true },
      { questID = 6585, name = "The Test of Skulls, Axtroz",    where = "Wetlands", elite = true },
      { questID = 6601, name = "Ascension...",            where = "Dustwallow Marsh" },
      { questID = 6602, name = "Blood of the Black Dragon Champion", where = "Upper Blackrock Spire" },
    },
  },
}

-- Dungeon Set 1 (Tier 0): reported live in Forever with reworked stats.
-- Owned pieces detected from equipped items + bags + bank (cached).
-- Only slot sources confirmed by guides are filled in; the rest stay nil.
DB.dungeonSet1 = {
  dungeons = { "Upper Blackrock Spire", "Lower Blackrock Spire", "Scholomance", "Stratholme" },
  bonuses = { [2] = "+8 all resistances", [6] = "small regeneration bonus", [5] = "class specific" },
  knownSources = {
    HEAD  = { boss = "Darkmaster Gandling",   dungeon = "Scholomance" },
    CHEST = { boss = "General Drakkisath",    dungeon = "Upper Blackrock Spire" },
    LEGS  = { boss = "Baron Rivendare",       dungeon = "Stratholme" },
  },
  -- set names by class (classic names, item IDs to read from the client set data)
  sets = {
    PALADIN = "Lightforge Armor", WARRIOR = "Battlegear of Valor", HUNTER = "Beaststalker Armor",
    ROGUE = "Shadowcraft Armor", PRIEST = "Vestments of the Devout", MAGE = "Magister's Regalia",
    WARLOCK = "Dreadmist Raiment", DRUID = "Wildheart Raiment", SHAMAN = "The Elements",
  },
  confidence = "reported",
}

-- Dungeon Set 2 (Tier 0.5): one guide reports it live. Shown behind the
-- T0 / T0.5 switch with an "unverified" badge. One set per class only
-- (spec/variant versions are ignored on purpose).
DB.dungeonSet2 = {
  minLevel = 58,
  start = { Alliance = { npc = "Deliana", zone = "Ironforge" }, Horde = { npc = "Mok'var", zone = "Orgrimmar" } },
  -- Classic requirements, to confirm in Forever
  requires = { fullT0 = true, reputations = { ARGENT_DAWN = "Honored", CENARION_CIRCLE = "Friendly" } },
  consumesT0 = true,
  -- Chain from the Classic version; questIDs unknown for Forever -> matched by
  -- title and learned on accept. upgrade = slots rewarded at that step.
  -- "{npc}" = Deliana / Mok'var by faction. Steps 20 and 22 are 1 of 4 random.
  chain = {
    { name = "An Earnest Proposition",            where = "{city}",               upgrade = { "WRIST" } },
    { name = "A Supernatural Device",             where = "Gadgetzan" },
    { name = "The Ectoplasmic Distiller",         where = "Gadgetzan" },
    { name = "Hunting for Ectoplasm",             where = "Silithus, Winterspring, Eastern Plaguelands" },
    { name = "A Portable Power Source",           where = "Burning Steppes" },
    { name = "A Shifty Merchant",                 where = "Gadgetzan" },
    { name = "Return to {npc}",                   where = "{city}" },
    { name = "Just Compensation",                 where = "{city}",               upgrade = { "WAIST", "HANDS" } },
    { name = "In Search of Anthion",              where = "Stratholme" },
    { name = "Dead Man's Plea",                   where = "Stratholme" },
    { name = "Proof of Life",                     where = "Stratholme" },
    { name = "Anthion's Strange Request",         where = "Eastern Plaguelands" },
    { name = "Anthion's Old Friend",              where = "Dire Maul" },
    { name = "Falrin's Vendetta",                 where = "Dire Maul" },
    { name = "The Instigator's Enchantment",      where = "Dire Maul" },
    { name = "The Challenge",                     where = "Blackrock Depths" },
    { name = "Anthion's Parting Words",           where = "Eastern Plaguelands",  upgrade = { "LEGS", "FEET", "SHOULDER" } },
    { name = "Bodley's Unfortunate Fate",         where = "Blackrock Mountain" },
    { name = "The Three Kings of Flame",          where = "Blackrock Depths, Upper Blackrock Spire" },
    { name = "Left Piece of Lord Valthalak's Amulet",  where = "random (1 of 4)", random = true },
    { name = "I See Alcaz Island In Your Future", where = "Dustwallow Marsh" },
    { name = "Right Piece of Lord Valthalak's Amulet", where = "random (1 of 4)", random = true },
    { name = "Final Preparations",                where = "Blackrock Spire" },
    { name = "Mea Culpa, Lord Valthalak",         where = "Upper Blackrock Spire" },
    { name = "Return to Bodley",                  where = "Blackrock Mountain" },
    { name = "Saving the Best for Last",          where = "{city}",               upgrade = { "CHEST", "HEAD" } },
  },
  finalBoss = { boss = "Lord Valthalak", dungeon = "Upper Blackrock Spire" },
  needsT0Piece = true,
  sets = {
    PALADIN = "Soulforge Armor", WARRIOR = "Battlegear of Heroism", HUNTER = "Beastmaster Armor",
    ROGUE = "Darkmantle Armor", PRIEST = "Vestments of the Virtuous", MAGE = "Sorcerer's Regalia",
    WARLOCK = "Deathmist Raiment", DRUID = "Feralheart Raiment", SHAMAN = "The Five Thunders",
  },
  confidence = "check",
}

---------------------------------------------------------------------------
-- TRACKING
-- Every activity has a "Track" toggle in the main window (per character,
-- SavedVariables). The on-screen box lists only tracked activities and is
-- hidden when nothing is tracked. Default: nothing tracked.
-- First run: setup screen with disclaimer ("I understand" required).
---------------------------------------------------------------------------
-- LEVEL GATE: the whole addon is for level 60 only.
-- Below 60: first setup still runs (with a warning), the on-screen box,
-- map popups and toasts stay off, and opening the window shows the
-- "See you at level 60" screen with a level bar. PLAYER_LEVEL_UP to 60
-- wakes the addon without /reload.
DB.levelGate = { minLevel = 60, warnInSetup = true, lockedScreen = true }

DB.tracking = {
  defaultTracked = {},
  hideBoxWhenEmpty = true,
  firstRunDisclaimer = true,
}

---------------------------------------------------------------------------
-- Index used by the UI: what to show in the Daily / Weekly / Monthly tabs
---------------------------------------------------------------------------
DB.tabs = {
  weekly    = { "IN_DEMAND", "FIELD_OF_HONOR" },
  -- Forever has no daily quest hubs: everything with a timer lives here,
  -- each with its own reset (writs per writ/day, transmutes, Mooncloth...).
  -- Black Market last, as a reminder only.
  cooldowns = { "WRITS", "TRANSMUTE_ELEMENTAL", "TRANSMUTE_ARCANITE", "TRANSMUTE_LEGIONITE",
                "MOONCLOTH", "DEDICATED_STUDY", "BLACK_MARKET" },
  raids     = "raids",
  preraid   = { "attunements", "dungeonSet1", "dungeonSet2" },
  reputation = "factions",
  darkmoon  = { "DARKMOON_FAIRE" },
}

return DB
