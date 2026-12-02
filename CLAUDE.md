# CLAUDE.md — entry point for all agents

You are building **Tricky**, a physics-based Tetris-like party game (inspired by the gameplay of *Tricky Towers*) for up to 6 friends over the network. The owner is René (Slovak; talks to you in Slovak — reply in Slovak, write code and code comments in English).

## Read before doing anything

0. `docs/STATUS.md` — current state, René's standing wishes, open items, next step (handoff file; orchestrator updates it after every task)
1. `docs/01_VISION.md` — what we build and what "done" means
2. `docs/03_ARCHITECTURE.md` — where code goes and how modules talk
3. `docs/07_CODING_STANDARDS.md` — non-negotiable code rules
4. `docs/08_ROADMAP.md` — find the current milestone; work only on it
5. Your role brief in `agents/` (if you were given one)

Read the other docs when your task touches them (`02` game design, `04` networking, `05` data formats, `06` art/audio, `09` testing & release).

## Tech stack (fixed — do not change without asking René)

- **Godot 4.x** latest stable, standard build, **typed GDScript** only. 2D.
- Godot built-in 2D physics. (If stacking stability is bad after tuning in M1, evaluate the Rapier2D addon — propose it to René first.)
- Godot high-level multiplayer over **ENet**, UDP port 7777.
- Tests: **GUT** (Godot Unit Test) addon.
- Targets: **Windows x86_64** (`.exe` in a `.zip`) and **macOS universal** (arm64 + x86_64, `.app` in a `.zip`). Cross-platform multiplayer (Mac ↔ Windows) must work. No Steam, no store.
- Never use OS-specific code paths except in `autoload/Paths.gd`-style helpers (data folder location, file dialogs).

## Golden rules

1. **One milestone at a time.** Finish it, meet its acceptance criteria, then stop and report to René in Slovak with a short test checklist.
2. **Simple, modular code.** Small files (≲250 lines), one responsibility each, typed, no god objects. Modules talk through signals and the documented interfaces in `03_ARCHITECTURE.md`.
3. **Data over code.** Modes, difficulties, spells, maps, chaos events and materials are configured by data (JSON / `.tres`) wherever possible. Adding a new map or difficulty must not need code changes.
4. **Gameplay logic is separate from nodes** where practical (pure `RefCounted` classes) so it can be unit-tested and run by AI bots.
5. **Grid is law.** Everything is measured in grid cells (`Grid.CELL = 32` px). Pieces and platforms are whole cells; horizontal movement steps are half a cell.
6. **Placeholder art first.** Never block gameplay on art. Art goes through the skin system (`06_ART_AUDIO.md`).
7. **No copyrighted assets.** Nothing taken from Tricky Towers or Studio Ghibli. Only original, CC0, or assets René provides. Log every third-party asset in `assets/CREDITS.md`.
8. **Keep docs true.** If you change an interface, data format or decision, update the relevant doc in the same change. Record decisions in `docs/DECISIONS.md` (create if missing; one dated line each).
9. **Ask, don't guess,** on gameplay feel and scope questions. Make reasonable calls on pure implementation details and note them in `DECISIONS.md`.
10. **Commit often** with clear messages (`feat(core): piece rotation`, `fix(net): snapshot jitter`).

## Project layout (summary — full version in 03_ARCHITECTURE.md)

```
game/                 # the Godot project (project.godot lives here)
  core/               # grid, pieces, tower, physics materials, input
  modes/              # game modes (one folder each)
  spells/             # spells (one file each) + spell system
  chaos/              # chaos events + scheduler
  net/                # networking, lobby, sync
  ai/                 # bots
  ui/                 # menus, HUD, settings, lobby UI
  editor/             # in-game map editor (dev tool)
  maps/               # map JSON files
  presets/            # difficulty presets, mode defaults
  assets/             # art, audio, fonts, shaders + CREDITS.md
  tests/              # GUT tests
docs/  agents/  data/  # instructions (this folder)
```
