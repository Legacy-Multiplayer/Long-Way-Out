# Long Way Out

Co-op zombie survival for [Legacy Multiplayer](https://github.com/Legacy-Multiplayer). One to four survivors per lobby,
up to eight games at once, on PC and on phones.

## Preview

**Coldwater:** safe house, hospital, bus depot, back alleys

![A survivor on a street in Coldwater](docs/images/coldwater.jpg)

**Harrow Cut:** laundry, station, rail yard, church, lift bridge

![A survivor on Lantern Street in Harrow Cut](docs/images/harrow-cut.jpg)

## Features

- Player-made lobbies: public or private with a code, map and difficulty, joining while a game runs
- A horde that walks around walls, and four special infected: brute, stalker, screamer and bloater
- Searching for guns, medkits, pipe bombs and notes, a backpack, reviving, team radio
- Accounts, coins, characters, weapon looks, and accessories you place yourself in a fitting room
- An admin panel in the game

## Requirements

| Name | What it is for | Goes into |
| --- | --- | --- |
| [Server](https://github.com/Legacy-Multiplayer/Server/releases/latest) | Runs the game, with its built-in addons | this folder |
| [Addon-SQLite](https://github.com/Legacy-Multiplayer/Addon-SQLite/releases/latest) | Accounts, coins and bans | `addons` |
| [Addon-Sscanf](https://github.com/Legacy-Multiplayer/Addon-Sscanf/releases/latest) | Reads the maps and the loot lists | `addons` |
| [IPL-Loader](https://github.com/Legacy-Multiplayer/IPL-Loader/releases/latest) | Loads the maps | `includes` |
| [Android-Check](https://github.com/Legacy-Multiplayer/Android-Check/releases/latest) | Knows who plays on a phone | `includes`, `assets/web` |

Each name opens its download page. The server and the addons come in a Windows and a Linux version.

## Start your own

1. Download or clone this repository.
2. Download the server. Copy its program (`server.exe` on Windows, `server` on Linux) and its `addons` folder here. Leave
   its `main` folder and `setup.json` out: this repository has its own.
3. Get the other four, either way:
   - **With LMP**, in the terminal of VS Code with Lua Integration:

     ```sh
     lmp install
     ```

   - **By hand**, from the links above: the `.dll` (Windows) or `.so` (Linux) of both addons goes into `addons`, the `.lua`
     files from the `includes` folders of IPL-Loader and Android-Check go into `includes`, and `mobile-check.html` from
     Android-Check goes into `assets/web`.
4. Start the server and join `127.0.0.1:7777` with your Legacy client. On Windows, open `server.exe` and press
   **START SERVER**. On Linux, run `chmod +x server` once, then `./server`.

A 64-bit Linux needs the 32-bit C library, see the [server's README](https://github.com/Legacy-Multiplayer/Server#linux).
The first start takes a few seconds longer while the server packs the models.

## Settings

| What | Where |
| --- | --- |
| Name, port, player limit, public list | `setup.json` |
| The head admin's account name | `main/config.lua` |
| Difficulties | `LEVELS` in `main/game/director.lua` |
| Zombie speed and claws | the top of `main/game/horde.lua` |
| Guns, loot and notes | `main/game/loot.lua` |
| Shop items and prices | `main/shop/catalog.lua`, `main/shop/wearables.lua` |

To become the head admin, open `main/config.lua` and change `Replace_This` to your account name. Start the server and
register that name in the game **before** you open the server to others. Whoever owns that account opens the panel with F2
and can choose more admins.

## Keys

| Key | Does |
| --- | --- |
| E | Search, use, hold to revive, tap to break free |
| I | Backpack |
| H, X, G | Medkit, painkillers, pipe bomb |
| L | Flashlight |
| B (hold) | Team radio |
| F2, F3 | Admin panel, back to the lobby |

Phones get buttons for all of these.

## How it is built

```text
main/
  main.lua      ties pages, accounts, lobbies and games together
  config.lua    settings of this game mode
  core/         accounts, admin panel, text helpers
  lobby/        lobbies made by players
  game/         one running game: horde, director, loot, radar, animations, radio lines
  maps/         the objectives of each map, and data/ with its walking grid
  shop/         characters, weapon looks, accessories, fitting room
includes/       IPL-Loader and Android-Check go here
addons/         the addons go here
assets/         models, animations, sounds and web pages
resources/      map placements (.ide, .ipl), collision, the database
docs/images/    the pictures in this file
```

Both maps are made from scratch and stand above the sea, so `resources/world.collision` is an empty one. To put a game on
GTA's own streets, replace it with a full export.

## License

The code is [MIT](LICENSE). Some models are not ours: read [CREDITS.md](CREDITS.md) before you reuse anything in `assets`.
