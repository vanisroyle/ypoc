<p align="center">
  <img src="game/assets/icons/launcher.svg" width="112" height="112" alt="Power of Chaos icon">
</p>

# Yu-Gi-Oh! Power of Chaos — Remake

A Godot reimplementation of **Yugi the Destiny, Kaiba the Revenge and Joey the Passion** combined into **one game**: a single menu, one card collection (1,113 obtainable cards) and a campaign that runs through all three rivals in order.

**Play it on the web:** https://power-of-chaos.pages.dev — works as an installable PWA on iOS 16+ (Safari → Share → Add to Home Screen) and in any modern desktop browser.

## Contents

- [What the game is](#what-the-game-is)
- [Platforms](#platforms)
- [Getting the game resources](#getting-the-game-resources)
- [Playing](#playing)
- [Multiplayer](#multiplayer)
- [Building](#building)
- [Project status and notices](#project-status-and-notices)

## What the game is

The original trilogy shipped as three separate Windows programs, each with its own
card pool, its own save and its own menus. This remake reimplements the three duel
engines in Godot and unifies the shell around them:

- **One menu** (styled after Joey's): Duel · Deck Construction · Card List · Options · Exit.
- **One campaign**: beat Yugi to unlock Kaiba, beat Kaiba to unlock Joey. Defeated
  rivals stay open for rematches, and Joey keeps his seven AI levels.
- **Expanded rival AI**: each rival keeps their classic decks plus extra ones —
  bundled community recipes (mill, Exodia, hand control, beatdown…), two
  generated competitive builds per rival (beatdown and bastion), and any decks
  you drop in `PoC Data/ai_decks/<rival>/` (`.ydc` or `.json`). The AI reaches
  for the extra pool more often as your win streak grows.
- **Self-play training** (dev tool, not shipped in builds):
  `tools/selfplay/run_selfplay.bat [games]` plays CPU-vs-CPU matches headless
  (~600/hour), then `tools/selfplay/train.py` distills the win signal into
  `PoC Data/ai_policy.json` — per-card weights the rival decision layer blends
  with its classic heuristic on every pick. Delete the file to revert.
- **One collection**: all 1,113 cards obtainable across the three games feed a
  single shared collection and the deck-building trunk.
- **One deck**: all duels run on Joey's engine, whose card pool is the union of
  all three games — so you build a single deck from every card you own and each
  rival answers with their own themed deck and AI level. Deck Construction opens
  the real editor directly (trunk, drag & drop, filters, sort, import/export).

"Remake" means the engine is rebuilt; card art, voices and music come from your
own copy of the games.

## Platforms

| Platform | How | Notes |
| --- | --- | --- |
| **Windows** | `PowerOfChaos.exe` + `PoC Data/` folder | Keep the two together — saves and resources are portable. |
| **Web / PWA** | https://power-of-chaos.pages.dev | Static Cloudflare Pages deploy; card packs download once (~320 MB) and are cached offline by the service worker. |
| **TrimUI Brick / ARM64 handhelds** | `tools/build_handheld.sh` | muOS / Knulli / ROCKNIX package with gamepad-driven cursor. |
| **Nintendo Switch** | `switch` branch | `.nro` homebrew + installable NSP forwarder, built with the godot-switch-nro port. |

The engine runs the OpenGL compatibility renderer; the Switch build ships both
GL and Vulkan backends.

## Getting the game resources

**Nothing from the original games is in this repository** — no card art, no
voices, no music, not even the card database. Everything is extracted at import
time from a copy of the original games that *you* supply. This is the required
first step for any build, source checkout or prebuilt executable: without
imported resources there is nothing to play.

### What you need

For each game you want to import, one of:

- **An installed copy** of the original game — a folder containing the game
  executable (`yugi_pc.exe` / `kaiba_pc.exe` / `joey_pc.exe`) together with
  `data.dat`, `voice.dat` and `region.dat`, or
- **The original CD** as an `.iso` file (7-Zip is required to unpack ISOs —
  install `7z`/`p7zip` and make sure it is on your PATH).

The games are the 2003–2004 Konami PC releases: *Yu-Gi-Oh! Power of Chaos:
Yugi the Destiny*, *Kaiba the Revenge* and *Joey the Passion*. One imported game
is enough to play; import all three for the full 1,113-card collection. Any
region/language version works — additional language `voice.dat` files can be
imported on top as extra voice packs.

### How to import

**Option A — in the app (easiest).** Run the game (from a prebuilt exe or from
source, see [Building](#building)). With no resources present the launcher opens
the **"Add your resources"** screen: pick each game, point it at the install
folder or the ISO, and the built-in converter extracts everything into
`PoC Data/resources/` — WebP images, OGG audio, engine tables and the card
database. You can come back later to import more games or voice packs.

**Option B — command line** (useful for automation or headless setups):

```bash
python -m pocx.import_games \
  --yugi /path/to/yugi-install-or.iso \
  --kaiba /path/to/kaiba-install-or.iso \
  --joey /path/to/joey-install-or.iso \
  --out "PoC Data/resources"
```

Any subset of the three `--yugi/--kaiba/--joey` flags works. Extra voice packs:
`--voice yugi=/path/to/other-voice.dat` (repeatable). Run
`python -m pocx.import_games --help` for the remaining options (`--replace`,
`--reimport`, `--no-compact`…).

### Where things live afterwards

| Files | Location |
| --- | --- |
| Converted resources and engine data | `PoC Data/resources/` |
| Saves, decks, collection, settings | `PoC Data/saves/`, `PoC Data/system.json` |
| Extra AI decks you add yourself | `PoC Data/ai_decks/<yugi\|kaiba\|joey>/` |

The `PoC Data` folder is portable: copy it next to any build of the game (or
keep it in the repo root when running from source) and everything works.
Resources are imported once and shared by every build target — the same
`PoC Data` serves the Windows exe, the web export and the handheld packages.

## Playing

- **Duel** — pick an unlocked rival; toggle **Match mode** for best-of-3 sets
  with a side deck, open **LAN / Online Duel**, or watch saved **Replays**.
- **Deck Construction** — full editor (trunk, type filters, sorting, side/fusion
  zones, .ydc import/export).
- **Card List** — the whole obtainable collection with per-card details.
- **Options** — volume, card set, forbidden cards, screen mode.
- Keyboard, mouse and gamepad are supported (gamepad drives the hand cursor;
  A = click). Shortcuts inside the editor: **Tab** bag/deck, **S** side deck,
  **F** filter, **O** sort, **W** expand collection.

## Multiplayer

Two ways to duel another player:

- **LAN** — direct connection on the local network (replaces the original
  DirectPlay dependency), plus an ONLINE mode for internet play.
- **Online relay** — a tiny room-code WebSocket relay in `tools/online/`: the
  host creates a **public** room (guests see it in a list) or a **private** room
  (join by 6-char code). The relay only pipes opaque game frames.
  - `tools/online/relay_server.py` — Python reference server.
  - `tools/online/go/` — hardened Go server (connection caps, per-IP limits,
    room TTL, optional shared key).
  - `tools/online/worker/` — Cloudflare Worker + Durable Objects version
    (serverless, free tier).

Point the game at your relay in `PoC Data/system.json`:

```json
{ "online": { "relay": "ws://your-server:8765" } }
```

See `tools/online/README.md` for deployment details.

## Building

Requirements:

- **Godot 4.7.2** (exact version — the build scripts verify it; standard
  stable build from [godotengine.org](https://godotengine.org/download), no
  export templates needed for running from source)
- **Python 3.12+** with the converter package installed (`pillow`, `numpy`
  and `soundfile` come in as dependencies)
- **7-Zip** (`7z`/`7zz` on PATH) — only if you import from ISO images

```bash
git clone https://github.com/vanisroyle/ypoc.git
cd ypoc
python -m pip install ./tools

# 1. Import resources first — see "Getting the game resources" above.
#    Either run the CLI import now, or skip this and use the in-app importer
#    on first launch.

# 2. Run from source:
godot --path game
#    or open the project in the editor:
godot --editor --path game
```

The game looks for `PoC Data/` next to the executable — when running from
source that is the repo root, so resources imported there are picked up
directly.

### Release builds

| Target | Script | Output |
| --- | --- | --- |
| Windows exe | `python tools/build_windows.py` | `PowerOfChaos.exe` + portable `PoC Data/` |
| Web/PWA export | `tools/build_web.sh` | `dist/web/` static site |
| ARM64 handheld package | `tools/build_handheld.sh` | muOS/Knulli/ROCKNIX package |
| Nintendo Switch | `switch` branch | `.nro` homebrew + NSP forwarder |

The web build splits card data into ~20 MB packs (`packs/*.pck`) downloaded at
boot with an in-game progress screen, and splits `index.wasm` into parts
streamed back together by a fetch shim — every file stays under Cloudflare
Pages' 25 MiB limit, so a deploy is plain static hosting (`dist/cf-deploy`
contains a ready `wrangler.toml`, `deploy.bat` and `_headers` with the required
COOP/COEP isolation).

## Project status and notices

This is an independent, unofficial project — not affiliated with or endorsed by
Konami or the rights holders of the original games. Original assets and
trademarks remain with their owners; they are read only from copies each player
provides.

The source includes work derived through reverse engineering for
interoperability. Third-party components retain their own licenses — see
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md). Release history lives in
[RELEASE_NOTES.md](RELEASE_NOTES.md).
