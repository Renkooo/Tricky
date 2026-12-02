# Agent: Map editor (dev tool for René)

**Folders:** `game/editor/`, `game/tests/editor/`  ·  **Milestone:** M7 (map validator in M1 is shared with core)

Opened from main menu when the game runs with `--editor` (or in debug builds via F12). Saves/loads the map JSON format from `docs/05_DATA_FORMATS.md §1`.

## Layout
- **Left panel:** map name, id (auto from name, editable), background picker (thumbnails), grid width (6–16) & height (20–60), supported modes (checkboxes), allowed difficulties (Easy/Medium/Hard), map modifiers (wind, gravity tilt sliders), mode-specific values (shown only for checked modes: survival pieces, battle royale crumble interval, …).
- **Center:** the grid canvas over the chosen background (dimmed), zoom (mouse wheel) and pan (middle mouse / space+drag). Bottom row = y 0.
- **Top toolbar (tools):** Solid platform · Crumble cell · Pivot · Eraser · Finish line · Laser line · Spawn point · Preview piece (drop any tetromino as a ghost to check scale) · Play-test.
- **Right panel:** validation list (live, uses the same `MapValidator` as the game; errors red, warnings yellow), map library (list of `maps/*.json` + `<exe>/data/maps/*.json`, load / duplicate / delete with confirm).

## Interaction
- Left drag paints with current tool, right drag erases. Lines: click a row to set; click same row to clear. Spawn: click to toggle.
- Mirror tool (copy left half to right), Clear, Shift-row up/down, Undo/Redo (Ctrl+Z / Ctrl+Y, command pattern).
- **Play-test** button: starts a solo Training match on this map with selected mode/difficulty; Esc returns to editor with the map still open.
- Save → `maps/<id>.json` in the editable data folder (`<exe_dir>/data/maps/` in export, `res://maps/` in editor runs). Unsaved-changes guard.
- New map presets: "Race – úzka", "Puzzle – miska", "Co-op – široká", "Sabotáž – piliere", "Battle royale", "Chaos – hojdačka", "Kampaň – schody" (same as the concept sketches).

## Done when
René can create a map from a preset or from scratch, validate it, play-test it, save it, and pick it in the lobby; tests cover validator, JSON round-trip, undo/redo.
