# Art requests (M9 painted replacements)

Everything below currently exists as **procedural placeholder art** (code-drawn / shader). Painted art plugs into the same
folders and json files (`docs/06 §3`); style: painterly watercolor, soft dark-brown outline, cozy, original designs only.

## Characters `game/assets/art/characters/c1..c6/` (PNG, transparent, ~256x320, feet at bottom centre, facing right)
Frames per state (idle 4, cast 6, react 3, win 6, lose 4 — or one sheet + `character.json` frame counts). Accent area (scarf / hat band /
neckerchief / ribbon / cap rim) as a separate greyscale-ish layer so it can be tinted with the player colour.
- c1 Forest mage: round-bellied, green leaf cloak and hood, glowing staff, red scarf (accent).
- c2 Moth sage: tall slate-purple robe, dusty lavender wings, antennae, warm lantern, sash (accent).
- c3 Fox apprentice: tiny orange fox, enormous purple pointed hat with bent tip, hat band (accent), wand.
- c4 Stone builder: gentle grey golem, moss patches, glowing amber eyes, hammer, neckerchief (accent).
- c5 Cloud spirit: puffy white-blue cloud, wispy tail, rosy cheeks, ribbon (accent), floating stars.
- c6 Mushroom witch: red spotted cap, cream stalk, purple apron, ladle with bubble, cap rim (accent).

## Block skins `game/assets/art/skins/s1..s6/` (`cell.png` 32x32 + `cell@2x.png` 64x64, seamless-ish edges, optional `normal.png`)
Greyscale-friendly so the piece colour tints it (`tint_mode` in skin.json). Material overlays (ice, stone, rubber, glue, moss) stay shader-driven.
- s1 painted wood planks with nail heads; s2 mossy stone block; s3 glazed ceramic tile with grout; s4 folded paper (origami);
  s5 faceted crystal; s6 candy stripes with gloss.
