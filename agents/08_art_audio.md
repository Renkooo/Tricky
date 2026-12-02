# Agent: Art & audio integration

**Folders:** `game/assets/`, `game/ui/theme/`, visual-only scenes/shaders  ·  **Milestone:** M9 (placeholder specs earlier)

Spec: `docs/06_ART_AUDIO.md`.

## Build
1. Shaders: watercolor piece shader (edge darkening, pigment noise, paper grain; params for material overlays ice/stone/rubber/moss), background paper overlay, grass/tree sway, darkness effect (vignette mask around falling piece), wind streak particles.
2. Skin system loaders for block skins, characters, backgrounds (formats in `06 §3`); 3 starter block skins made procedurally/with shaders so the game looks good even before René adds images.
3. `assets/ART_REQUESTS.md`: exact list of images René should generate/source (backgrounds 4 × 4 layers at 1920×1080, characters 6 × idle/cast/win/lose, icons for every spell/chaos event, UI frames), with size, transparent background yes/no, and a one-line prompt suggestion in a painterly watercolor style — **without** naming Ghibli characters or copying any existing artwork.
4. Integrate delivered images; parallax backgrounds with ambient effects (clouds, leaves, fireflies, rain/lightning for storm_cliff).
5. Effects: landing dust (per material), spell cast/pickup sparkles, chaos announcement banner animation, win confetti/celebration.
6. Audio: buses, music per background with calm/intense layers, SFX list from `06 §4`; source CC0/CC-BY; log everything in `CREDITS.md`.

## Rules
Visuals never change physics or collision. Everything toggleable for performance (low/high effects setting).
