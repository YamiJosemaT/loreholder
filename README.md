# LoreHolder

*[Leer en español](README.es.md)*

An addon for **World of Warcraft: Forever** that tracks only the quests that matter where you are,
and helps you follow the story of a zone by doing its quests in order.

It adds three small buttons to the game's objective tracker: one click and you only track the
quests of your current zone, of a zone from your quest log, or of a dungeon. It can also do it by
itself when you change zone. In the quest log, the *Lore* checkbox shows the quests of a zone in the
order of its story.

> **Download:** [LoreHolder on CurseForge](https://www.curseforge.com/wow/addons/loreholder).
> This repository holds version 0.6.1, still being tested. The version on CurseForge may be older
> and not include everything described here, such as the lore routes.

## Features

### Quest tracking

- **Current zone.** Tracks the quests you can do or turn in on the map you are on, whichever zone
  they belong to. Inside a dungeon, it tracks the quests of that dungeon.
- **Choose a zone.** Tracks the quests that belong to a zone of your quest log, wherever they are
  done.
- **Choose a dungeon.** Tracks the quests of a dungeon plus the previous steps in your log that lead
  to them.
- **Your active quest is never removed** and stays first in the game's tracker. Each choice replaces
  the previous one, and you can go back to the previous selection.
- **When you change zone or enter a dungeon**, it can track the new quests automatically (default),
  ask you with a small question on the tracker, or do nothing. Zones and dungeons are set
  separately. It never changes anything in combat or on a flight path.
- **Quest order:** as in the quest log, by level (lowest or highest first) or by lore.

### Lore routes

- Tick **Lore** in the quest log to see the quests of a zone split into chapters, with your progress
  and the **next step** you can take.
- Each quest has a label: Main, Side, Optional, Filler, Repeatable or Class. You can hide the ones you
  don't care about.
- Click a quest to open its details if you have it, to mark on the map who gives it if you don't, or
  to read its story again if you have done it and its text was saved.
- Finishing a chapter opens a summary of its story.
- The first reviewed route is **Darkshore and Blackfathom Deeps** (Alliance). Other zones and dungeons
  show their quests in an automatic order, by chain and level, marked as not reviewed.

### Quest texts

- LoreHolder saves the story text of the quests you read, so you can read it again later. The texts
  stay on your computer and are not sent to anyone. Can be turned off in the options.

The addon is in English and Spanish.

## Installation

1. Install [QuestieDB](https://www.curseforge.com/wow/addons/questiedb). It is **required**: without
   it, the game doesn't load LoreHolder.
2. Download the addon and copy the `LoreHolder` folder into
   `World of Warcraft\_forever_\Interface\AddOns\`.
3. Start the game (or log out to the character screen and back in) and make sure *LoreHolder* is
   enabled in the AddOns list.

## Usage

Use the three buttons on the header of the objective tracker. Right-click any of them for the options
and the previous selection. All the options are in Options > AddOns > LoreHolder.

| Command | What it does |
|---|---|
| `/loreholder` | List the commands. |
| `/loreholder zone` | Track the quests of your current zone. |
| `/loreholder log [name]` | Track a quest log zone; without a name, list them. |
| `/loreholder dungeon [name]` | Track a dungeon; without a name, the one you are in, or a list. |
| `/loreholder previous` | Go back to the previous selection. |
| `/loreholder entrances` | Include or leave out dungeon quests in the zone of their entrance. |
| `/loreholder options` | Open the options. |
| `/loreholder texts` | Tell how many quest texts have been saved. |
| `/loreholder report zone\|log\|dungeon` | List which quests each rule picks. Useful for reporting a problem. |

## Requirements and compatibility

- World of Warcraft: Forever, interface 16001 (game version 1.60.1).
- QuestieDB is required. Questie is optional: if you use its tracker, the buttons appear above it, but
  the quest order is the one Questie sets.
- The game can track 25 quests at most.
- Quest locations come from QuestieDB. If a quest is missing or out of place there, LoreHolder may
  leave it out.

## Safety

The addon only uses the game's official API. It chooses which quests are tracked, shows information
and places map marks. It doesn't accept, complete or abandon quests, and it doesn't automate any
gameplay.

## Development

- `LoreHolder/`: the addon itself (Lua). This is the folder that gets published.
- `rutas/zonas/`: source of the lore routes, one YAML file per zone.
- `herramientas/rutas.py` (or `Generar rutas.bat`): checks the routes against QuestieDB, generates
  `LoreHolder/RutasGeneradas.lua` (don't edit it by hand) and runs the tests.
- `herramientas/pruebas/probar.py`: runs the addon outside the game with the installed QuestieDB.
- `herramientas/leer_textos.py`: shows the quest texts saved while playing.
- `herramientas/enlazar_addon.py` (or `Enlazar addon con WoW.bat`): links the addon folder into the
  game's `AddOns` folder with a directory junction, so changes show up with `/reload`.
- `herramientas/generar_logo.py`: draws the project logo (`arte/logo.png`). It's an original drawing,
  with no Blizzard art.
- `herramientas/empaquetar.py`: builds the release `.zip` (in `.release/`) with the addon folder and
  the license.

The route tools and the tests need Python with `lupa`, `cbor2` and `pyyaml` in a `.venv`, and
QuestieDB installed in the game.

## License

[MIT](LICENSE).

## Credits

- Quest data comes from QuestieDB, which is installed separately.
- Icons and textures come from World of Warcraft.
- World of Warcraft is a trademark of Blizzard Entertainment. This addon is a fan project, not
  affiliated with or endorsed by Blizzard or the Questie team.

Author: [YamiJosemaT](https://github.com/YamiJosemaT).
