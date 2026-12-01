#!/usr/bin/env python3
"""Builds Data/RepQuests.lua: for every faction id, every Forever quest that gives reputation with it,
with all the fields needed to decide in game if the character can take it (level, race, class, profession,
reputation needed, prerequisites, exclusive quests, chains, repeatable...).

Source: the full QuestieDB Forever database (GPL-3.0), exported to one-line-per-entity files by
SousouPath's tools/export_forever.py:
    python3 SousouPath/tools/export_forever.py /path/to/QuestieDB
    python3 tools/extract_rep.py SousouPath/tools/cache /path/to/QuestieDB"""
import os, re, sys
from lupa.lua51 import LuaRuntime

cache, qdb = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
root = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
lua = LuaRuntime(unpack_returned_tuples=True)

def load_entities(name):
    src = open(os.path.join(cache, "forever%s.txt" % name), encoding="utf-8").read()
    return lua.execute("return {" + src + "}")

Q, N, O, I = load_entities("Quest"), load_entities("Npc"), load_entities("Object"), load_entities("Item")
ztxt = open(os.path.join(qdb, "support", "Forever", "Zones", "areaIdToUiMapId.lua"), encoding="utf-8").read()
blocks = re.findall(r"\[\[return (\{.*?\})\]\]", ztxt, re.S)
AREA_UI = {}
for b in reversed(blocks):          # main table first, then the overrides on top
    t = lua.execute("return " + b)
    for k, v in t.items():
        AREA_UI[int(k)] = int(v)

def lst(t):
    if not t: return []
    return [t[i] for i in range(1, len(t) + 1) if t[i] is not None]

def s(v): return '"' + str(v).replace("\\", "\\\\").replace('"', '\\"') + '"'
def ids(t): return "{" + ",".join(str(int(x)) for x in lst(t)) + "}"
def num(v): return str(int(v)) if v is not None else "nil"

def spawn_of(entity, spawn_idx, zone_idx):
    sp = entity[spawn_idx] if entity else None
    if not sp: return None
    zone = entity[zone_idx]
    keys = [k for k in sp.keys()]
    if zone and zone in keys: z = zone
    elif keys: z = keys[0]
    else: return None
    coords = lst(sp[z])
    if not coords: return None
    c = coords[0]
    if c[1] is None or c[1] < 0: return None
    return int(z), float(c[1]), float(c[2])

def giver(q):
    st = q[2]
    if st:
        npcs, objs, items = lst(st[1]), lst(st[2]), lst(st[3])
        for n in npcs:
            e = N[n]
            if e:
                loc = spawn_of(e, 7, 9)
                return (e[1] or "?"), loc, (e[13] or "")
        for o in objs:
            e = O[o]
            if e:
                loc = spawn_of(e, 4, 5)
                return (e[1] or "?"), loc, ""
        for it in items:
            e = I[it]
            if e: return ("Item: " + (e[1] or "?")), None, ""
    return "", None, ""

# Content that is in the Questie data but not in WoW Forever (raids and events of later Classic patches).
# Checked by hand: keep this list in step with what Forever actually releases.
EXCLUDE_FACTIONS = {270, 910}                  # Zandalar Tribe (Zul'Gurub), Brood of Nozdormu (Ahn'Qiraj)
EXCLUDE_UI = {232, 233, 247, 287, 319, 320, 162}   # Molten Core, Zul'Gurub, AQ20, BWL, AQ40, Naxxramas
EXCLUDE_TEXT = ("Head of Nefarian", "Heart of Hakkar", "Head of Ossirian", "Eye of C'Thun", "Task Briefing",
                "Ancient Qiraji Artifact", "Scarab Gong", "Qiraji", "Zandalarian", "Hakkari", "Cenarion Battlegear")

by_faction = {}
for qid, q in Q.items():
    reps = lst(q[26])
    if not reps: continue
    name, lvl, minl = q[1], q[5], q[4]
    if not name or (lvl is not None and lvl > 60): continue
    gname, loc, gside = giver(q)
    if not gname: continue                       # no known starter: nowhere to send the player
    if any(t in (gname or "") or t in (name or "") for t in EXCLUDE_TEXT): continue
    area = loc[0] if loc else (q[17] if q[17] and q[17] > 0 else 0)
    ui = AREA_UI.get(int(area), 0) if area else 0
    if ui in EXCLUDE_UI: continue
    x, y = (loc[1], loc[2]) if loc else (0, 0)
    pair = lambda p: "{%d,%d}" % (int(p[1]), int(p[2])) if p and p[1] else "nil"
    opt = []
    for key, val in (("races", num(q[6]) if q[6] else None), ("classes", num(q[7]) if q[7] else None),
                     ("preAll", ids(q[12]) if lst(q[12]) else None), ("pre", ids(q[13]) if lst(q[13]) else None),
                     ("excl", ids(q[16]) if lst(q[16]) else None), ("skill", pair(q[18]) if q[18] else None),
                     ("minRep", pair(q[19]) if q[19] else None), ("maxRep", pair(q[20]) if q[20] else None),
                     ("next", num(q[22]) if q[22] else None), ("qflags", num(q[23]) if q[23] else None),
                     ("special", num(q[24]) if q[24] else None), ("parent", num(q[25]) if q[25] else None),
                     ("spell", num(q[30]) if q[30] else None), ("maxl", num(q[32]) if q[32] else None),
                     ("untilDone", num(q[33]) if q[33] else None), ("startWith", num(q[34]) if q[34] else None),
                     ("disabledBy", num(q[36]) if q[36] else None), ("children", ids(q[14]) if lst(q[14]) else None),
                     ("sort", num(q[17]) if q[17] and q[17] < 0 else None),
                     ("side", '"%s"' % gside if gside in ("A", "H") else None)):
        if val and val != "nil": opt.append("%s=%s" % (key, val))
    for r in reps:
        fid, amount = int(r[1]), int(r[2])
        if amount <= 0 or fid in EXCLUDE_FACTIONS: continue
        e = "{%d,%s,%d,%d,%d,%d,%s,%.1f,%.1f,{%s}}" % (int(qid), s(name), int(lvl or 0), int(minl or 0), ui, amount,
                                                      s(gname), x, y, ",".join(opt))
        by_faction.setdefault(fid, []).append((amount, int(lvl or 0), e))

out = ["-- GENERATED by tools/extract_rep.py from QuestieDB (Forever flavor, GPL-3.0). DO NOT EDIT BY HAND.",
       "-- [factionID] = { {questID, name, level, minLevel, uiMapID, rep, giver, x, y, {checks}} }",
       "-- checks: races/classes masks, pre (any of) / preAll, excl, skill/minRep/maxRep {id,value}, next, qflags,",
       "--         special (1 = repeatable), parent, spell, maxl, untilDone, startWith, disabledBy, children, sort, side (giver friendly only to A or H)",
       "local _, ns = ...",
       "ns.RepQuests = {"]
total = 0
for fid in sorted(by_faction):
    rows = sorted(by_faction[fid], key=lambda e: (-e[0], e[1]))
    total += len(rows)
    out.append("  [%d] = {" % fid)
    for _, _, e in rows: out.append("    " + e + ",")
    out.append("  },")
out.append("}")
path = os.path.join(root, "Data", "RepQuests.lua")
open(path, "w", encoding="utf-8").write("\n".join(out) + "\n")
print("factions:", len(by_faction), "quest rows:", total, "->", os.path.getsize(path) // 1024, "KB")
