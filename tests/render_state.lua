-- Sample game for tests/render.py: an Alliance Paladin, level 34 first, then 60 with some progress.
STATE.now = os.time({ year = 2026, month = 11, day = 30, hour = 17, min = 32 })
STATE.level = 34
STATE.faction = "Alliance"
STATE.daily, STATE.weekly = 41280, 127380

function RENDER_STATE_60()
  STATE.level = 60
  STATE.log = {
    { questID = 96076, title = "In Demand - Ancient Elven Curiosities" },
    { questID = 96915, title = "Field of Honor: Week 4" },
    { questID = 6402, title = "Stormwind Rendezvous" },
  }
  STATE.objectives = {
    [96076] = { { text = "Felvine Seed", finished = true }, { text = "Ancient Memento", finished = true }, { text = "Ring", finished = false } },
    [96915] = { { text = "Arathi Basin battles: 1/3", finished = false } },
  }
  STATE.completed = { [96912] = true, [96913] = true, [96914] = true }
  for _, id in ipairs({ 4182, 4183, 4184, 4185, 4186, 4223, 4224, 4241, 4242, 4264, 4282, 4322 }) do STATE.completed[id] = true end
  STATE.bags = { [0] = { { name = "Sealed Journeyman's Writ", count = 1 }, { name = "Darkmoon Faire Prize Ticket", count = 14 },
    { name = "Lightforge Spaulders" } } }
  STATE.equip = { [1] = "|cff|Hitem:1|h[Lightforge Helm]|h|r", [5] = "|cff|Hitem:1|h[Lightforge Breastplate]|h|r" }
  STATE.itemLoc = { ["Lightforge Helm"] = "INVTYPE_HEAD", ["Lightforge Breastplate"] = "INVTYPE_CHEST", ["Lightforge Spaulders"] = "INVTYPE_SHOULDER" }
  STATE.factions = {
    { name = "Azeroth Commerce Authority", factionID = 2586, reaction = 4, currentReactionThreshold = 0, nextReactionThreshold = 3000, currentStanding = 2075 },
    { name = "Booty Bay", factionID = 21, reaction = 5, currentReactionThreshold = 3000, nextReactionThreshold = 9000, currentStanding = 6985 },
    { name = "Gadgetzan", factionID = 369, reaction = 5, currentReactionThreshold = 3000, nextReactionThreshold = 9000, currentStanding = 7345 },
    { name = "Ratchet", factionID = 470, reaction = 5, currentReactionThreshold = 3000, nextReactionThreshold = 9000, currentStanding = 5710 },
    { name = "Everlook", factionID = 577, reaction = 5, currentReactionThreshold = 3000, nextReactionThreshold = 9000, currentStanding = 6035 },
    { name = "Stormwind", factionID = 72, reaction = 7, currentReactionThreshold = 21000, nextReactionThreshold = 42000, currentStanding = 30000 },
    { name = "Ironforge", factionID = 47, reaction = 6, currentReactionThreshold = 9000, nextReactionThreshold = 21000, currentStanding = 15000 },
    { name = "Darnassus", factionID = 69, reaction = 8, currentReactionThreshold = 42000, nextReactionThreshold = 42999, currentStanding = 42999 },
  }
  STATE.prof1 = 1; STATE.profInfo = { { "Alchemy", 171 } }
  STATE.trade = { { name = "Transmute: Arcanite", cd = 80000 }, { name = "Transmute: Earth to Water", cd = 0 } }
  STATE.tradeLine = "Alchemy"
  FuckIForgetCharDB.tracked = { IN_DEMAND = true, FIELD_OF_HONOR4 = true, WRITS = true, CD_TRANSMUTE_ELEMENTAL = true, ONYXIA = true }
  FuckIForgetCharDB.writs = { since = STATE.now, list = { "Heavy Quiver", "Elixir of Wisdom" } }
end
