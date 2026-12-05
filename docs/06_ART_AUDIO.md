# 06 — Art & audio

## 1. Style
**Painterly, watercolor, cozy** — the *mood* of Studio Ghibli films: soft natural colors, hand-painted skies and landscapes, warm light, gentle wind. Inspiration only: **no Ghibli (or Tricky Towers) characters, images or assets**, ever.

- Pieces: painted wood by default, subtle texture, soft outline (dark brown, not black), soft contact shadow.
- Backgrounds: layered parallax (sky, far hills/mountains, mid trees, foreground grass), slow ambient motion (clouds, leaves, fireflies).
- UI: rounded, paper/parchment feel, readable font (e.g. a friendly rounded Google font like *Nunito* or *Fredoka*, OFL licensed).
- Effects: dust puffs where a landed piece touches, sparkles on spell, wind streaks, small screen shakes timed like the reference game (placing, nudging, losing a piece; toggle in settings).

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

## 5. M9 implementation (procedural, original)
- **Backgrounds**: `BackgroundView` (`assets/background_view.gd`) builds sky shader (`bg_sky.gdshader`) + silhouette bands (`bg_layer.gdshader`: hills/peaks/trees/water, watercolor edge + paper grain) + `BackgroundAmbient` (clouds, leaves, fireflies, mist, rain, lightning) from `art/backgrounds/<id>/background.json` (`sky`, `layers` with `parallax`, `ambient`, `music`). Drop `sky/far/mid/near.png` next to the json: they replace the layer with that `name`. Unknown ids fall back to `meadow_hill` (`BackgroundView.ALIASES` maps extra ids). MatchScene mounts it in a CanvasLayer -10.
- **Platforms**: `platform_paint.gdshader` (stone / crumbling sandstone with cracks / plank wood for the see-saw) + grass cap, drawn by `TowerPlatform`. Remote views (`RemoteTowerView`) paint the same cells via `TowerPlatform.paint_cell`.
- **Effects** (`assets/effects/`): `EffectsDirector` (particles, camera shakes through `ColumnViews.shake`, orb shimmer, finish glow, win confetti) + one `TowerFx` per local tower (spawn puff, nudge shake + `NudgeTrail` + lean, landing shake + contact dust + platform gravel, character wave every 3rd–7th piece, lost-piece plume at the view edge + shake, and in modes with lives a startle + `FlyingCross` to the lost heart). All values in `config/tuning.json` section `fx`. The character hovers beside the tower top (`CharacterFollow`, `fx.character_follow`).
- **Audio**: autoload `Audio` (`play_sfx(id, volume_db)`, `play_music(id)` crossfade 1.5 s, `has_sfx/has_music`). Files `assets/audio/sfx/<id>.wav`, `assets/audio/music/<id>.wav` (an .ogg of the same name also works). Generated by `assets/audio/dev/synth.gd` (run command in its header). SFX peak -3 dBFS, music -9 dBFS. `MatchAudio` wires gameplay signals. SFX: rotate, move, soft_drop, hard_drop, land, piece_dropped, spell_cast, spell_hit, orb_pickup, win, lose, countdown_tick, countdown_go, ui_click, ui_hover, chaos_warning, crumble, wind, earthquake (3.2 s swells; MatchAudio repeats them every 2.7 s while a wind gust or a wind / earthquake spell or chaos event is active on the local tower). Music: music_menu, music_meadow, music_lake, music_shrine, music_storm (menu music starts in `Audio._ready`; a match plays its background's track).

## 6. UI look (M8.1 overhaul)
- One global theme `game/ui/theme/tricky_theme.tres` (project setting `gui/theme/custom`), generated by `game/ui/theme/build_theme.gd` (`godot --headless --path game -s res://ui/theme/build_theme.gd`; edit the script, re-run, commit both). Palette: cream cards, wood-brown buttons, forest-green primary, gold focus ring. Base font 32 px (1920x1080 design size), titles 72-88, buttons min height 64.
- Variations: `TitleLabel`, `ScreenTitle`, `HeaderLabel`, `HudLabel` (cream + dark outline, for in-game text), `HudPanel` / `HudPanelLocal` (dark wood HUD cards), `PrimaryButton`, `SlotPanel`, `DimmerPanel`. Screens never set font sizes except the HUD's per-tower-count scaling.
- Code-built screens use `ui/common/ui_kit.gd` (`UiKit.fill`, `row`, `button`) and `ScreenFrame` (backdrop or dimmer + card + title + scrolling body + footer). Rule: fill a code-built Control with `set_anchors_and_offsets_preset(FULL_RECT)` (`UiKit.fill`); `set_anchors_preset` alone leaves it at size 0.
- HUD: one top bar (round, local numbers such as height/goal or pieces left, timer / global rows), each player's held spells as two small round icons (light | dark; Sabotage: selected item + points number, dimmed when unaffordable; no text; `SpellMarks`, a child of the character's `HeartsView` under the character, attached by `SpellBar`, drawn by `SpellIcons`, scaled up in small opponent columns), a 3-toast cast feed under the bar (`CastFeed`), the local player's next pieces stacked vertically in a `NextPanel` in the top-right corner of the local column (`NextQueue`), notices stacked under the bar, lives as `HeartsView` under each platform with the character hanging below it. No per-tower text cards. The playfield is one screen column per tower (`ColumnViews`: a SubViewport sharing the World2D + its own `TowerCamera`, local column always 60 % of the width (`camera.local_share`), first, left, at `camera.local_visible_cells` (34 rows), opponents share the rest at `camera.opponent_visible_cells` (40); each scrolls up with its own tower's spawn/top; platform and character may leave the screen on tall towers). Columns start 110 px (1080p) under the top. `UiSounds` (installed by ScreenFrame and MainMenu) adds ui_click and a quiet ui_hover to every button.
- Open font note: the default Godot font is used (licence rule). A rounded OFL font (Nunito / Fredoka) would suit the mood; drop the .ttf into `assets/fonts/`, log it in CREDITS.md and set `default_font` in `build_theme.gd`.

- **Darkness** (spell + chaos event): `assets/shaders/darkness.gdshader` + `assets/effects/darkness_overlay.gd`, drawn by `SpellRuntime`. Opaque black outside a circle around the falling piece, soft radial falloff. Data: `spell_list.json` darkness effect {radius_cells 7 = fully dark from here, fade_cells 3.5, opacity 1}.
- **Meteor fire**: `assets/effects/meteor_fire.gd` (visual child of `Meteor`): flame trail, embers, glow head, impact burst. Dev screenshot tool `assets/dev/shot_fx.tscn` needs a window: run only on request.
