# 01 — Vision

## One sentence
A cozy-looking but chaotic physics-Tetris party game where up to 6 friends stack wobbly towers over the network, help themselves with spells and sabotage each other.

## Why (what René wants better than Tricky Towers)
- **Thinking + physics stacking** is the core fun — keep it.
- Original game stopped getting updates: no new maps, challenges, modes. Our answer: **everything is data-driven** and René has an **in-game map editor**, so new maps/challenges are cheap to add.
- More modes (Sabotage, Battle royale, Co-op tower, Chaos), difficulty presets, deep match customization, per-player cosmetics, AI bots for training.

## Audience
René and his friends. Private distribution as `.zip` files: Windows `.exe` and macOS `.app`. Keyboard only. Each player on their own PC.

## Pillars
1. **Readable chaos** — lots happens, but you always understand why your tower fell.
2. **Fair** — same pieces (shared seed), same platform, same rules for everyone in a match.
3. **Configurable** — host can tune almost everything; presets make it one click.
4. **Moddable by René** — maps, presets, campaign levels are files he can edit.

## Definition of done (v1.0)
- 2–6 players can connect over Tailscale/VPN by IP, sit in a lobby, pick settings, play matches of all modes, and see each other's towers live without visible desync.
- Modes: Race, Survival, Puzzle, Co-op tower, Sabotage, Battle royale, Chaos; Solo campaign; Training vs AI.
- Difficulty: Easy / Medium / Hard / Custom.
- Spells (light + dark + targeted), materials, chaos events working.
- AI bots at 3 skill levels, usable in training and to fill multiplayer slots.
- In-game map editor that saves/loads map JSON used by the game.
- Painterly visual style, music + SFX, settings menu with key rebinding.
- Windows and macOS exports zipped, run without installation; Mac and Windows players can play together.

## Out of scope (v1.0)
Gamepad, split-screen/local multiplayer, Steam/store release, matchmaking servers, accounts, anti-cheat, mobile.
