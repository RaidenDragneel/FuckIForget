![Fuck!I forget](docs/images/banner_1600x400.png)

# Fuck!I forget

Weekly quests, cooldowns, raids, pre-raid chains, reputation and the Darkmoon Faire for **level 60** characters in
WoW Forever. Press Track on what you care about and it shows up in a small on-screen box that ticks itself.
Sister addon of SousouPath (leveling).

Unofficial fan-made addon, not made or endorsed by Blizzard. Data comes from the game client, QuestieDB and community
guides: entries marked *unverified* are not confirmed in game yet.

## What it tracks
- **Weekly**: In Demand (Pix Xizzix, Booty Bay; no catch-up, expires at the weekly reset) and the Field of Honor
  weeks (Wizzik Dustfizz, Gadgetzan; missed weeks can be caught up).
- **Cooldowns**: Craftsman's Writs (each writ once a day), transmutes, Mooncloth, Dedicated Study, only when the
  character knows them. Black Market as a daily reminder.
- **Raids**: Barrow Deeps, Hyjal Summit, Onyxia's Lair with the game's own artwork from the Encounter Journal,
  attunement status and bosses killed this lockout (from 9 December 2026).
- **Pre-raid**: Onyxia attunement chain (Alliance and Horde) and T0.5 upgrade chain, step by step; Dungeon Set 1 and
  Dungeon Set 2 pieces you own (equipped, bags, bank).
- **Reputation**: every faction of the character that quests can still raise. Click one to see the quests you can
  take right now, with level, race, class, profession, reputation, chain and exclusive-quest checks, and a waypoint.
- **Darkmoon**: next opening and location, Sayge, prize tickets.

Below level 60 the addon sleeps and wakes up by itself at 60.

## Screenshots
| | |
|---|---|
| ![Weekly](docs/images/01_weekly.png) | ![Box](docs/images/02_box.png) |
| ![Raids](docs/images/03_raids.png) | ![Pre-raid](docs/images/04_preraid.png) |
| ![Reputation quests](docs/images/06_reputation_quests.png) | ![Setup](docs/images/08_setup.png) |

## Install
Download the release zip and extract the `FuckIForget` folder into `World of Warcraft/_forever_/Interface/AddOns/`
(or install it from CurseForge). Type `/fif` in game.

## Commands
`/fif` window · `/fif box` show/hide the box · `/fif setup` setup and options · `/fif minimap` minimap button ·
`/fif why <questID>` why a reputation quest is not listed · `/fif raidart` raids found in the journal ·
`/fif learned` quest IDs learned in game

## Languages
English, Italiano, Deutsch, Français, Español (follows the client, can be changed in the setup).

## Development
- `python3 tests/run_wow.py` loads the addon on a simulated WoW API and checks the behaviour (needs `pip install lupa`).
- `python3 tests/render.py [outdir]` draws approximate screenshots of every screen (needs Pillow).
- `python3 tools/extract_rep.py <cache> <QuestieDB>` rebuilds `Data/RepQuests.lua` (see the file header).
- `RENDER_SCALE=2 RENDER_ALPHA=1 python3 tests/render.py /tmp/hd` then `python3 tools/make_promo.py /tmp/hd docs/images` rebuilds the logo, banner and screenshots.

License: GPL-3.0. See NOTICE.md for data and asset provenance.
