# 08 — Roadmap

Work strictly in order. After each milestone: stop, report to René in Slovak, give him the **"Ako otestovať"** checklist below, wait for his OK. Owner role in brackets (see `agents/`).

## M0 — Project skeleton [orchestrator]
- Godot project in `game/`, folder layout from `03_ARCHITECTURE.md`, autoload stubs, GUT installed, `.gitignore`, git repo.
- Copy `data/maps` and `data/presets` into `game/`. `Registry` loads them and prints a summary.
- Input actions with default keys from `02_GAME_DESIGN.md §3`.
- Windows + macOS export presets, `autoload/Paths.gd`, and `build.sh`/`build.ps1` producing both zips (see `09`).
- **Ako otestovať:** projekt sa otvorí v Godote bez chýb; F5 spustí prázdne menu; `build.sh` vytvorí Windows aj Mac zip; .exe sa spustí na Windows a .app na Macu.

## M1 — Single tower prototype [core]
- Grid, piece defs, 7-bag `PieceQueue` (seeded, tested), ControlledPiece (half-cell moves, U/I full moves, 90° rotation, soft/hard drop, ghost), conversion to RigidBody2D on contact, platform from map JSON, drop detection, camera following tower, materials (wood/stone/ice/rubber/moss) switchable in a debug menu.
- Physics tuning pass: towers must stack believably; record final values in presets.
- **Ako otestovať:** dá sa postaviť veža na mape race; kocky sa správajú „ako v Tricky Towers"; debug menu prepína materiály a obtiažnosť.

## M2 — Modes framework + Race, Survival, Puzzle (local, solo) [modes]
- `GameMode` base + components, `Match` autoload, HUD per mode, round/match flow with results screen, difficulty presets incl. Hard modifiers (wind, gravity tilt).
- **Ako otestovať:** každý z 3 režimov sa dá dohrať sólo na Easy/Medium/Hard; Hard má vietor a náklon.

## M3 — Networking: lobby + live towers [net]
- Host/join by IP, lobby (names, ready, host settings), shared seed, tower snapshots + interpolation, host-authoritative match flow, disconnect handling, dev latency/loss simulation.
- **Ako otestovať:** 2–4 inštancie na jednom PC aj cez Tailscale s kamošom; Race/Survival/Puzzle sa dajú dohrať; veže súperov sa hýbu plynulo.

## M4 — Spells & orbs [spells]
- Spell system, orbs, all light/dark/targeted spells from design, target selection 1–6, spell HUD, networking of effects.
- **Ako otestovať:** každé kúzlo funguje v multiplayeri aj na botovi/tréningu; host vie kúzla vypnúť.

## M5 — AI bots + Training [ai]
- Bot brain with 3 skill levels, bots in Training mode and as multiplayer slot fillers.
- **Ako otestovať:** Tréning proti 1–5 botom; Hard bot je naozaj ťažký súper.

## M6 — More modes: Co-op, Sabotage, Battle royale, Chaos [modes + chaos]
- Shared co-op tower, sabotage points & injected pieces, crumbling platforms, chaos scheduler + all events.
- **Ako otestovať:** všetky režimy hrateľné v multiplayeri so 4+ hráčmi.

## M7 — Map editor [editor]
- Full editor per `agents/07_map_editor.md`; maps saved are immediately playable.
- **Ako otestovať:** nakreslím novú mapu, uložím, vyberiem ju v lobby a hráme.

## M8 — UI, settings, cosmetics [ui]
- Main menu, lobby polish, settings (key rebinding, audio, video), player customization synced, match presets, SK/EN strings.
- **Ako otestovať:** prebindovanie kláves funguje a pamätá sa; kamoši vidia moju postavu a skin.

## M9 — Art & audio pass [art]
- Shaders, skins, backgrounds, characters, effects, music, SFX integrated per `06_ART_AUDIO.md`.
- **Ako otestovať:** hra vyzerá maľovane/útulne, 4 mapy majú vlastné pozadie a hudbu.

## M10 — Solo campaign + release [modes + qa]
- Campaign of ≥ 15 levels with stars, progress save. Full QA pass, performance check (6 players, 60 FPS on a mid laptop), final export zip.
- **Ako otestovať:** kampaň je dohrateľná; Windows aj Mac zip sa rozbalí a spustí na čistom PC/Macu; Mac a Windows hráči spolu odohrajú zápas.

## Later (ideas backlog)
Spectator join, replays, more maps (cloud_island, winter_village, desert_temple), weekly challenges file, more spells/events, stats screen.
