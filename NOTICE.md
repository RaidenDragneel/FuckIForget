# Licenses and data provenance

- The addon is released under the **GPL-3.0** (see LICENSE).
- `Data/RepQuests.lua` (reputation quests and their requirements) is **derived** from Questie/QuestieDB
  (https://github.com/Questie/QuestieDB, GPL-3.0), **Forever** flavor, exported with the repository's official
  generator and converted by `tools/extract_rep.py`. Zone IDs from QuestieDB's `support/Forever/Zones/areaIdToUiMapId.lua`.
  Raid and event content of later Classic patches that is not in Forever is left out (list in `tools/extract_rep.py`).
- `Data/Activities.lua` (weekly quests, cooldowns, raids, attunement chains, reputations, Darkmoon Faire) was written
  by hand from the game client, Blizzard's announcements and community guides (Wowhead, Icy Veins, Warcraft Wiki,
  WarcraftMaps, Warcraft Tavern and others). Facts only, no text copied. Entries marked `check` or `reported` are not
  confirmed in game.
- `Media/disc.tga`, `icons.tga`, `ring.tga`, `shadow.tga` come from SousouPath (same author, GPL-3.0): original
  drawings, no game images.
- `Media/fonts/Inter-*.ttf` (Inter, The Inter Project Authors) and `Media/fonts/Cinzel-Bold.ttf` (Cinzel, The Cinzel
  Project Authors) are under the SIL Open Font License 1.1 (`Media/fonts/OFL-*.txt`). They are static instances of the
  variable fonts from Google Fonts.
- Raid artwork is not shipped: the addon shows the game's own Encounter Journal images at run time.
- `tests/wow_stub.lua` is based on SousouPath's test stub (same author).
- The code in `Core/` and `UI/` is written from scratch.
