# Agent: UI & menus

**Folders:** `game/ui/`, `game/autoload/Settings.gd`, `game/tests/ui/` (settings logic)  ·  **Milestones:** basic HUD in M2, lobby screens in M3, full pass in M8

## Screens
- **Main menu:** Hrať online (Hostovať / Pripojiť), Tréning, Kampaň, Editor máp (only if `--editor` flag or dev build), Nastavenia, Koniec.
- **Join dialog:** IP + port, remembers last values; clear error messages.
- **Lobby:** 6 player slots (name, character preview, skin, color, ready), host panel (mode, map w/ thumbnail or "random", difficulty preset + "Custom" editor of every RuleSet field, spells toggles, rounds/points, bots count+skill, teams for co-op), save/load match presets, Start (host, all ready).
- **HUD:** own tower large, opponents strip (name, score, lives/hearts, placed/N, spell icons), next-piece preview, held spells (J/K), selected target number, mode info (finish countdown, laser, crumble warning), chaos announcement banner with countdown, round timer.
- **Results:** round ranking + points, match standings, Next round / Back to lobby.
- **Settings:** controls (rebind every action, DAS/ARR sliders, reset to defaults, conflict warning), audio buses, video (fullscreen, vsync, UI scale, screen shake toggle), language SK/EN, player profile (name, character, skin, color).
- **Campaign select:** level grid with stars, locked/unlocked.
- **Pause (Esc):** resume, settings, leave match (online: pause is only an overlay; the game keeps running).

## Rules
- Painterly theme via one `Theme` resource (`ui/theme/main_theme.tres`); placeholders fine until M9.
- All strings via translation keys (`ui/strings.csv`, sk + en).
- UI reads state and calls `Match`/`Net`/`Settings` methods; contains no game rules.
- Everything usable with keyboard only (focus navigation).
