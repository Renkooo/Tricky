# 06 — Art & audio

## 1. Style
**Painterly, watercolor, cozy** — the *mood* of Studio Ghibli films: soft natural colors, hand-painted skies and landscapes, warm light, gentle wind. Inspiration only: **no Ghibli (or Tricky Towers) characters, images or assets**, ever.

- Pieces: painted wood by default, subtle texture, soft outline (dark brown, not black), soft contact shadow.
- Backgrounds: layered parallax (sky, far hills/mountains, mid trees, foreground grass), slow ambient motion (clouds, leaves, fireflies).
- UI: rounded, paper/parchment feel, readable font (e.g. a friendly rounded Google font like *Nunito* or *Fredoka*, OFL licensed).
- Effects: dust puffs on landing, sparkles on spell, wind streaks, screen shake only for big events (toggle in settings).

## 2. Production approach (agents can't paint — so)
1. **Placeholders first** (M1–M6): flat colored cells with outlines — enough to play.
2. **Shaders** (agent-made): watercolor edge darkening, paper grain overlay, soft color bleeding on pieces; wind sway shader for grass/trees.
3. **Images** for backgrounds/characters: René generates or sources them (AI image generator, itch.io / OpenGameArt CC0 packs). Agents define the exact list of needed images, sizes and layers in `assets/ART_REQUESTS.md`, then integrate what René drops into `assets/art/`.
4. Every external asset logged in `assets/CREDITS.md` (source, license).

## 3. Skins
- **Block skin** = folder `assets/art/skins/<id>/` with `cell.png` (32×32 base, 64×64 for 2× scale), optional `normal.png`, and `skin.json` (tint mode, outline color). Material visuals (ice, stone, rubber, moss) are overlays/shader params on top of the skin, so every skin works with every material.
- **Character** = `assets/art/characters/<id>/` with idle / cast / win / lose frames + `character.json`.
- **Procedural implementation (M8)**: `Cosmetics` (game/assets/cosmetics.gd): `characters()`, `skins()` ({id,name}), `colors()` (8 accents), `make_character(id, color) -> CharacterView` (`play(&"idle"|"cast"|"react"|"win"|"lose")`), `skin_material(id, color, material_id) -> ShaderMaterial` (node draws cells with the piece colour; `PieceSkin.apply(node, material_id)` is the piece hook), `preview_skin(id, color) -> Control`, `of_player(players, pid)`. `character.json`: id, name, drawer (script), palette {main, second, skin, extra}, frames. `skin.json`: id, name, shader_skin, tint_mode (piece|blend), tint_amount, outline_color. Painted art replaces drawer / shader per `assets/ART_REQUESTS.md`. Preview: `res://assets/dev/cosmetics_gallery.tscn`.
- **Background** = `assets/art/backgrounds/<id>/` with layers `sky.png, far.png, mid.png, near.png` + `background.json` (parallax factors, ambient effects).

Initial backgrounds: `meadow_hill` (Lúčny kopec, day), `mountain_lake` (Horské jazero, misty morning), `forest_shrine` (Lesná svätyňa, dusk, fireflies), `storm_cliff` (Búrkový útes, storm — Chaos). Later: `cloud_island`, `winter_village`, `desert_temple`.

## 4. Audio
- Music: calm acoustic/orchestral loops per background (menu, gameplay calm, gameplay intense when someone is close to winning). CC0/CC-BY or René-provided.
- SFX: piece rotate, move tick, land (per material), drop/fall whoosh, spell pickup, cast light, cast dark, chaos warning, countdown, win/lose jingles, UI clicks.
- Audio buses: Master, Music, SFX, UI. All volumes in settings.
