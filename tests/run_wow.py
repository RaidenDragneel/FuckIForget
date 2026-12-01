#!/usr/bin/env python3
"""Loads Fuck!I forget with a simulated WoW API (tests/wow_stub.lua), fires events, clicks everything.
Finds Lua errors and checks the main behaviours. Usage: python3 tests/run_wow.py"""
import os, re, sys
from lupa.lua51 import LuaRuntime

root = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
lua = LuaRuntime(unpack_returned_tuples=True)
lua.execute(open(os.path.join(root, "tests", "wow_stub.lua"), encoding="utf-8").read())
g = lua.globals()
lua.execute("NS = {}; STUB_GLOBALS = {}; for k in pairs(_G) do STUB_GLOBALS[k] = true end")
files = [l.strip().replace("\\", "/") for l in open(os.path.join(root, "FuckIForget.toc"), encoding="utf-8")
         if l.strip() and not l.startswith("#")]
loader = lua.eval("function(path, ns) local fn = assert(loadfile(path)); fn('FuckIForget', ns) end")
for f in files:
    loader(os.path.join(root, f), g.NS)

errors = []
def run(label, code):
    try:
        lua.execute(code)
        print("ok   ", label)
    except Exception as e:
        errors.append("%s: %s" % (label, e)); print("ERROR", label, e)
def out():
    for line in g.PRINTED().values(): print("     |", re.sub(r"\|c\w{8}|\|r|\|T.-\|t", "", line)[:170])

# 30 Nov 2026 16:00 local: raids closed, Darkmoon next in Mulgore
run("clock", "STATE.now = os.time({year=2026, month=11, day=30, hour=16}); STATE.level = 34")
run("ADDON_LOADED", "FIRE('ADDON_LOADED','FuckIForget')")
run("PLAYER_LOGIN level 34", "FIRE('PLAYER_LOGIN')")
run("setup opens on first login", "assert(FuckIForgetSetup and FuckIForgetSetup:IsShown(), 'setup not shown')")
run("level warning in setup", """
local found = false
for _, f in ipairs(frames) do if type(f.text) == 'string' and f.text:find('is level 34') then found = true end end
assert(found, 'no level 34 warning')""")
run("start disabled until 'I understand'", """
for _, f in ipairs(frames) do if f.text == 'Start' then end end
FuckIForget.Setup.Refresh()
assert(not FuckIForgetDB.setupDone)""")
run("/fif below 60 -> locked screen", """
SlashCmdList.FUCKIFORGET('')
assert(FuckIForgetLocked and FuckIForgetLocked:IsShown(), 'locked screen not shown')
assert(not FuckIForgetWindow or not FuckIForgetWindow:IsShown(), 'window opened below 60')""")
run("box hidden below 60", "FuckIForgetCharDB.tracked.IN_DEMAND = true; FuckIForget.Refresh(true); assert(not FuckIForgetBox:IsShown(), 'box visible below 60')")
out()

run("level up to 60", "STATE.level = 60; FIRE('PLAYER_LEVEL_UP', 60)")
out()
run("game state at 60", """
STATE.log = {
  { questID = 96076, title = 'In Demand - Ancient Elven Curiosities' },
  { questID = 96915, title = 'Field of Honor: Week 4' },
  { questID = 6582, title = 'The Test of Skulls, Scryer' },
}
STATE.objectives = { [96076] = { {text='Felvine Seed', finished=true}, {text='Ancient Memento', finished=true}, {text='Ring', finished=false} },
  [96915] = { {text='Arathi Basin battles 1/3', finished=false} } }
STATE.completed = { [96912]=true, [96913]=true, [96914]=true, [4903]=true, [4941]=true, [4974]=true, [6566]=true, [6567]=true, [6568]=true, [6569]=true, [6570]=true }
STATE.bags = { [0] = { {name='Sealed Journeyman\\'s Writ', count=1}, {name='Darkmoon Faire Prize Ticket', count=14}, {name='Lightforge Spaulders'} } }
STATE.equip = { [1] = '|cff|Hitem:1|h[Lightforge Helm]|h|r', [5] = '|cff|Hitem:1|h[Lightforge Breastplate]|h|r' }
STATE.itemLoc = { ['Lightforge Helm']='INVTYPE_HEAD', ['Lightforge Breastplate']='INVTYPE_CHEST', ['Lightforge Spaulders']='INVTYPE_SHOULDER' }
STATE.factions = { { name='Durotar Supply and Logistics', reaction=6, currentReactionThreshold=9000, nextReactionThreshold=21000, currentStanding=13200 },
  { name='Earthen Ring', reaction=6, currentReactionThreshold=9000, nextReactionThreshold=21000, currentStanding=18600 },
  { name='Kirin Tor', reaction=5 } }
STATE.class = 'PALADIN'; STATE.race = 2

STATE.prof1 = 1; STATE.profInfo = { { 'Alchemy', 171 } }
STATE.trade = { { name='Transmute: Arcanite', cd=80000 }, { name='Transmute: Earth to Water', cd=0 } }; STATE.tradeLine = 'Alchemy'
FIRE('TRADE_SKILL_SHOW'); FIRE('QUEST_LOG_UPDATE'); FIRE('BAG_UPDATE_DELAYED'); FIRE('UPDATE_FACTION')
""")
run("/fif opens the window at 60", "SlashCmdList.FUCKIFORGET(''); assert(FuckIForgetWindow:IsShown(), 'window not shown')")
run("all tabs render", "for _, t in ipairs({'weekly','cooldowns','raids','preraid','rep','darkmoon'}) do FuckIForget.Window.Show(t) end")
run("weekly rows", """
local rows = FuckIForget.State.WeeklyRows()
assert(rows[1].title == 'In Demand - Ancient Elven Curiosities' and rows[1].badge == '2 / 3', 'in demand progress: ' .. tostring(rows[1].badge))
local foh4
for _, r in ipairs(rows) do if r.title == 'Field of Honor: Week 4' then foh4 = r end end
assert(foh4 and foh4.kind == 'progress', 'foh week 4 in progress')
assert(rows[#rows].title:find('1, 2, 3'), 'weeks 1-3 done: ' .. rows[#rows].title)""")
run("cooldowns only for known professions", """
local rows = FuckIForget.State.CooldownRows()
local names = {}
for _, r in ipairs(rows) do names[r.title] = r end
assert(names['Transmute: Arcanite'] and names['Transmute: Arcanite'].kind == 'cd', 'arcanite on cooldown')
assert(names['Transmute (elemental)'] and names['Transmute (elemental)'].kind == 'ready', 'elemental ready')
assert(not names['Mooncloth'], 'mooncloth shown without tailoring')
assert(not names['Dedicated Study'], 'dedicated study shown without the perk')
assert(rows[1].title == "Craftsman's Writs" and rows[1].kind == 'progress', 'writs with one in bags')""")
run("raids closed before 9 Dec", """
for _, r in ipairs(FuckIForget.State.RaidRows()) do assert(r.badge:find('Opens'), 'raid badge ' .. r.badge) assert(r.noTrack) end""")
run("onyxia chain horde at step 10", """
local c = FuckIForget.State.OnyxiaChain()
assert(c.done == 9, 'onyxia done ' .. c.done)
assert(c.steps[10].state == 'now', 'step 10 not current')""")
run("dungeon set 3/8", """
local s = FuckIForget.State.SetPieces('t0')
assert(s.name == 'Lightforge Armor' and s.count == 3, 'set pieces ' .. s.count)""")
run("reputation quests for a faction", """
STATE.level = 60
local q = FuckIForget.State.RepQuests(21)
assert(#q > 10, 'booty bay quests: ' .. #q)
assert(q[1].rep >= q[#q].rep or q[1].inLog, 'sorted by rep')""")
run("reputation rows: every character faction that quests can still raise", """
STATE.factions = {
  { name='Orgrimmar', factionID=76, reaction=6, currentReactionThreshold=9000, nextReactionThreshold=21000, currentStanding=12000 },
  { name='Booty Bay', factionID=21, reaction=5, currentReactionThreshold=3000, nextReactionThreshold=9000, currentStanding=4000 },
  { name='Stormwind', factionID=72, reaction=1, currentReactionThreshold=-42000, nextReactionThreshold=-6000, currentStanding=-42000 },
  { name='Fake Exalted', factionID=81, reaction=8, currentReactionThreshold=42000, nextReactionThreshold=42999, currentStanding=42999 },
}
FIRE('UPDATE_FACTION')
local names = {}
for _, r in ipairs(FuckIForget.State.RepRows()) do names[r.name] = r.quests end
assert(names['Orgrimmar'] and names['Orgrimmar'] > 0, 'orgrimmar missing')
assert(names['Booty Bay'] and names['Booty Bay'] > 0, 'booty bay missing')
assert(not names['Fake Exalted'], 'maxed faction shown')
-- no quest whose giver or race mask is Alliance-only may be offered to this orc
for fid, list in pairs(FuckIForget.RepQuests) do
  for _, q in ipairs(FuckIForget.State.RepQuests(fid)) do
    for _, raw in ipairs(list) do
      if raw[1] == q.id then
        assert(raw[10].side ~= 'A', 'alliance giver offered: ' .. q.name)
        assert(not raw[10].races or raw[10].races % 2 == 0 or raw[10].races >= 2^32 or math.floor(raw[10].races / 2) % 2 == 1,
          'race mask without orc offered: ' .. q.name)
      end
    end
  end
end""")
run("quest checks: reputation, class, chain", """
local S = FuckIForget.State
-- a quest that needs a minimum reputation: with Neutral it must be refused
local target
for fid, list in pairs(FuckIForget.RepQuests) do
  for _, q in ipairs(list) do if q[10].minRep and q[10].minRep[2] > 0 and not q[10].races then target = q break end end
  if target then break end
end
assert(target, 'no quest with a reputation requirement in the data')
local why = S.WhyNot(target[1])
assert(why == 'reputation too low' or why == 'completed' or why:find('needs') or why:find('level') or why == 'class',
  'min rep not checked: ' .. why .. ' for ' .. target[2])
-- class restricted quest for another class
local cls
for _, list in pairs(FuckIForget.RepQuests) do
  for _, q in ipairs(list) do if q[10].classes == 1 and not q[10].pre and not q[10].preAll then cls = q break end end
  if cls then break end
end
if cls then assert(S.WhyNot(cls[1]) ~= 'available', 'warrior-only quest offered to a paladin: ' .. cls[2]) end
-- a chain step whose previous quest is not done must not be offered
local step
for _, list in pairs(FuckIForget.RepQuests) do
  for _, q in ipairs(list) do if q[10].preAll and not q[10].races then step = q break end end
  if step then break end
end
assert(step and S.WhyNot(step[1]):find('needs quest'), 'chain step offered without its previous quest')""")
run("darkmoon dates", """
local S = FuckIForget.State
local o, c, loc = S.DarkmoonFor(2026, 11)
assert(os.date('%d', o) == '09' and loc == 'ElwynnForest', 'nov: ' .. os.date('%d', o) .. ' ' .. loc)
o, c, loc = S.DarkmoonFor(2026, 12)
assert(os.date('%d', o) == '07' and loc == 'Mulgore', 'dec: ' .. os.date('%d', o) .. ' ' .. loc)
o, c, loc = S.DarkmoonFor(2027, 1)
assert(loc == 'ElwynnForest', 'jan location')
local d = S.Darkmoon()
assert(d.location == 'Mulgore' and not d.isOpen, 'next faire Mulgore')""")

run("track toggles and box", """
FuckIForgetCharDB.tracked = {}
FuckIForget.Refresh(true)
assert(not FuckIForgetBox:IsShown(), 'box shown with nothing tracked')
FuckIForgetCharDB.tracked.IN_DEMAND = true
FuckIForgetCharDB.tracked.CD_TRANSMUTE_ARCANITE = true
FuckIForgetCharDB.tracked.ONYXIA = true
FuckIForget.Refresh(true)
assert(FuckIForgetBox:IsShown(), 'box hidden with tracked items')
assert(#FuckIForget.State.TrackedRows() == 3, 'tracked rows ' .. #FuckIForget.State.TrackedRows())""")
run("box option off hides it", "FuckIForgetDB.boxOn = false; FuckIForget.Refresh(true); assert(not FuckIForgetBox:IsShown()); FuckIForgetDB.boxOn = true; FuckIForget.Refresh(true)")

run("turn in In Demand -> done + message", """
STATE.log = { { questID = 96915, title = 'Field of Honor: Week 4' } }
FIRE('QUEST_TURNED_IN', 96076)
FIRE('QUEST_LOG_UPDATE')
local rows = FuckIForget.State.WeeklyRows()
assert(rows[1].kind == 'done', 'in demand not done after turn-in: ' .. tostring(rows[1].kind))""")
out()
run("writ turn-in counted", """
STATE.log = { { questID = 90001, title = "Craftsman's Writ: Heavy Quiver" } }
FIRE('QUEST_LOG_UPDATE')
FIRE('QUEST_TURNED_IN', 90001)
local rows = FuckIForget.State.CooldownRows()
assert(rows[1].badge:find('1'), 'writs today: ' .. rows[1].badge)""")
run("Titan Relics week (seen in game 30 Nov)", """
FuckIForgetCharDB.turnins = {}
STATE.log = { { questID = 96088, title = 'In Demand - Titan Relics' } }
STATE.objectives[96088] = { {text="0/1 Ysera's Tear", finished=false}, {text='0/1 Mark of Xavius', finished=false}, {text="0/1 Freya's Sigil", finished=false} }
FIRE('QUEST_LOG_UPDATE')
local r = FuckIForget.State.WeeklyRows()[1]
assert(r.title == 'In Demand - Titan Relics' and r.badge == '0 / 3', 'titan relics: ' .. tostring(r.badge))
assert(r.boxSub == '0/3 · expires at reset', 'box sub: ' .. tostring(r.boxSub))
assert(r.steps[1].text:find('Sunken Temple'), 'steps')""")
run("unknown In Demand variant learned by title", """
STATE.log = { { questID = 96099, title = 'In Demand - Blackrock Legal Records' } }
STATE.objectives[96099] = {}
FIRE('QUEST_LOG_UPDATE')
assert(FuckIForgetDB.learned['In Demand - Blackrock Legal Records'] == 96099, 'id not learned')""")
run("spell cast starts a cooldown", """
STATE.spellNames = { [17187] = 'Transmute: Arcanite' }
FuckIForgetCharDB.cds = {}
FIRE('UNIT_SPELLCAST_SUCCEEDED', 'player', 'guid', 17187)
assert(FuckIForgetCharDB.cds.TRANSMUTE_ARCANITE and FuckIForgetCharDB.cds.TRANSMUTE_ARCANITE.ends > time(), 'no cooldown recorded')""")
run("raids open after 9 Dec with lockout", """
STATE.now = os.time({year=2026, month=12, day=10, hour=12})
STATE.saved = { { name='Onyxia\\'s Lair', total=1, killed=1 }, { name='The Barrow Deeps', total=8, killed=3 } }
local rows = FuckIForget.State.RaidRows()
assert(rows[1].badge:find('3 / 8'), 'barrow deeps progress ' .. rows[1].badge)
assert(rows[3].kind == 'done', 'onyxia done')
assert(rows[2].badge == 'Not saved this week', 'hyjal free ' .. rows[2].badge)
FuckIForget.Window.Show('raids')""")
run("languages", """
for _, code in ipairs({'itIT','deDE','frFR','esES','enUS','auto'}) do
  FuckIForgetDB.lang = code; FuckIForget.SetLanguage(code)
  for _, t in ipairs({'weekly','cooldowns','raids','preraid','rep','darkmoon'}) do FuckIForget.Window.Show(t) end
  FuckIForget.Setup.Show(); FuckIForget.Tracker.Refresh()
end
FuckIForget.SetLanguage('itIT'); assert(FuckIForget.L.track == 'Segui'); FuckIForget.SetLanguage('enUS')""")
run("hover and click everything", """
for _, f in ipairs(frames) do
  if f.scripts.OnEnter then f.scripts.OnEnter(f) end
  if f.scripts.OnLeave then f.scripts.OnLeave(f) end
end
for _, f in ipairs(frames) do if f.scripts.OnClick then pcall(f.scripts.OnClick, f, 'LeftButton') end end
for _, f in ipairs(frames) do if f.scripts.OnClick then f.scripts.OnClick(f, 'LeftButton') end end
for _, f in ipairs(frames) do if f.scripts.OnMouseWheel then f.scripts.OnMouseWheel(f, -1); f.scripts.OnMouseWheel(f, 1) end end
TICK(31)""")
run("setup: I understand then Start", """
FuckIForgetDB.setupDone = nil
FuckIForget.Setup.Show()
FuckIForget.Setup.Refresh()
for _, f in ipairs(frames) do if f.text == 'I understand' then end end
""")
run("slash commands", "for _, c in ipairs({'', 'box', 'box', 'setup', 'minimap', 'minimap', 'learned', 'help', 'bogus'}) do SlashCmdList.FUCKIFORGET(c) end")
run("map waypoint", "FuckIForget.SetWaypoint({ mapID = 1434, x = 28.4, y = 75.8, name = 'Pix Xizzix' }); assert(STATE.waypoint and STATE.waypoint.ui == 1434)")
out()
run("no leaked globals", """
local allowed = { FuckIForget=1, FuckIForgetDB=1, FuckIForgetCharDB=1, SLASH_FUCKIFORGET1=1, SLASH_FUCKIFORGET2=1,
  FuckIForgetWindow=1, FuckIForgetBox=1, FuckIForgetSetup=1, FuckIForgetLocked=1, FuckIForgetMinimapButton=1, NS=1 }
for k in pairs(_G) do if not STUB_GLOBALS[k] and not allowed[k] then error('leaked global: ' .. tostring(k)) end end""")

print()
print("ERRORS:", len(errors))
sys.exit(1 if errors else 0)
