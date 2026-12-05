# 02 — Game design

All numbers here are **starting values**; they live in data files and will be tuned by playtesting.

## 1. Core loop
1. A piece spawns above your tower and falls at the mode/difficulty fall speed.
2. While falling it is **controlled**: kinematic, moves in half-cell steps, rotates in 90° steps, does not collide physically yet.
3. On first contact with the tower/platform (or when hard-dropped to contact), it **becomes a physics body** (`RigidBody2D`) and the next piece spawns.
4. Physics decides whether your tower stands. Pieces that fall below the platform are **dropped** (consequence depends on mode).
5. Mode rules decide scoring, elimination and the winner.

## 2. Grid & pieces
- `CELL = 32 px`. All pieces and platforms consist of whole cells. No piece is ever e.g. 3.5 cells wide.
- Horizontal position snaps to **half cells**; rotation is only 0/90/180/270°.
- **Shapes:** the 7 classic tetrominoes only: I, O, T, S, Z, J, L. (Special sabotage/chaos pieces in §8 are also built from whole cells, or have a circular collider whose diameter is whole cells.)
- **Randomizer:** 7-bag, seeded. All players in a match get the **same seed** → same piece sequence (fairness). Sabotage-injected pieces are inserted on top of that queue.
- **Preview:** number of next pieces shown depends on difficulty.
- **Ghost:** a translucent vertical **beam** (column with the piece's silhouette) is cast from the falling piece straight down to where it would land on hard drop, like Tricky Towers. Shown on Easy/Medium, optional on Hard (host setting).

## 3. Controls (defaults — all rebindable, saved per player)
| Action | Default key |
|---|---|
| Move left half cell | A |
| Move right half cell | D |
| Move left one full cell (fast) | U |
| Move right one full cell (fast) | I |
| Soft drop (faster fall while held) | S |
| Rotate (one direction, clockwise) | Space |
| Rotate left / right | N / M |
| Hard drop (instant drop to contact) | W |
| Cast light spell (self) | J |
| Cast dark spell (opponents) | K |
| Pause / menu | Esc |

Holding a move key auto-repeats after a short delay (DAS-style, configurable in settings). Soft drop and hard drop can be disabled by difficulty/mode rules.

**Gamepad defaults** (native Godot joypad, same actions; Steam Input maps other pads to the Xbox layout): D-pad / left stick = move (half cell, DAS/ARR like keys) and soft drop (down); D-pad Up or Y = hard drop; A = rotate CW; B or X = rotate CCW; LT / RT = full-cell nudge L / R; LB = light spell; RB = dark spell; Start = pause. Menus: `PadMenu.ensure_ui_events()` guarantees the `ui_*` pad events at startup (D-pad/left stick navigate, A accept, B back; B resumes in the pause menu). Bindings are stored separately from keys (`[input_pad]`).

## 4. Difficulty presets (`presets/difficulty_*.json`)
Presets fill a `RuleSet`; **Custom** lets the host edit every field.

| Parameter | Easy | Medium | Hard |
|---|---|---|---|
| Base fall speed (cells/s) | 1.5 | 2.5 | 3.5 (+ speeds up over time) |
| Soft drop | yes | yes | no |
| Hard drop | yes | yes | yes |
| Ghost outline | yes | yes | no |
| Piece friction | high (0.9) | normal (0.6) | low (0.35)  (note: shipped presets all use 0.3, see DECISIONS 2026-12-05) |
| Tower wobble (bounce/damping) | minimal | medium | strong |
| Next-piece preview | 3 | 2 | 1 |
| Dark spell strength | weak | normal | strong |
| Survival lives | 5 | 3 | 1 |
| Platform variant | wide & flat | normal | narrow / uneven |
| **Wind modifier** | off | off | on – occasional gusts from left/right, announced by arrow + sound |
| **Gravity tilt modifier** | off | off | on – world tilts a few degrees for a few seconds |

Wind and gravity tilt are **modifiers** (part of the RuleSet), not a separate mode. In Custom they can be turned on at any strength in any mode.

## 5. Modes
Every mode = a `GameMode` script + default rules JSON. Every mode works with any compatible map (map declares which modes it supports, see `05_DATA_FORMATS.md`).

### Race
- Goal: be first to have your tower reach the **finish line** and stay stable above it for 3 s (countdown shown). The whole tower must be at rest (no piece moving or spinning) for the full 3 s; any movement or dropping below the line restarts the countdown (issue #17). While the countdown runs (3, 2, 1, 0 shown big over your column, small over opponents') your falling piece is frozen (no fall, moves, drops) and no new piece spawns; if the hold breaks, the piece resumes where it was (issue #28). Only settled pieces count for the line.
- Dropped pieces: no penalty (just lost time).
- Spells: on by default.

### Survival
- No height limit. Every player has a fixed **piece budget** (N pieces, default 30) and **3 lives** (fixed for the mode, independent of difficulty).
- Each dropped piece = −1 life, with a **life-loss cooldown** (mode value `lives_cooldown_s`, default 1.0): after a lost life further drops of that player cost nothing for that long, so one collapse = one life (the pieces still count as used). 0 lives = eliminated (becomes spectator).
- Winner = the **first player to use up all their pieces**, or the **last one alive**.
- HUD: hearts + pieces left.

### Puzzle (close to the original)
- **Touching the laser is allowed**; only a piece sticking above it (more than `laser_tolerance_cells`, default 0.15, to forgive slight tilt) counts.
- A **laser line** sits above the platform. Pieces are **unlimited**.
- Goal: fit as many pieces as possible **fully below the laser**. Most pieces wins (tiebreak = lower tower).
- Lasers come from the map (`lasers`, old `lines.laser`) and are the same for everybody. A map may have **several**, **horizontal and vertical**. A piece crossing a **vertical** laser (cells on both sides) is zapped like one above a horizontal laser; pieces fully on one side are fine, so you can build on either side. The falling piece is never zapped. Hard mode lowers only the horizontal ones. René 2026-12-06.
- **Every dropped piece** (Easy/Medium, `drop_penalty: shift_tower`) → only **your tower** (platform + pieces) is moved **up 1 cell**, closer to the laser. Hard (`lower_laser_all`) → the shared laser goes **down 1 row for everyone**. Several pieces falling at once queue up: one step every `shift_interval` s (0.4). After a step **only the pieces sticking above** the laser are zapped (removed) and **that player's round ends** (`zap_ends_round`, like the reference game); pieces below stay. A platform pushed up to the laser ends the round too. René 2026-12-04.
- If **the piece you just placed** settles **sticking above** the laser → that one piece is removed and **your round ends**.
- No lives in Puzzle (the drop penalty is the shift / lowered laser). Score = pieces fully below the laser when your round ends.

### Co-op tower
- Teams of 2–3 share **one wide platform**; each teammate controls their own falling piece simultaneously (separate spawn points from the map).
- Goal: team reaches finish line first (team vs team), or solo-team vs time / vs AI team.
- Pieces of teammates collide physically.

### Sabotage
- Like Race, but **no spells**. Instead you earn **sabotage points** for clean placements (placed without dropping anything within 3 s).
- Spend points to **inject a piece into every opponent's queue** (one send hits everyone, points are spent once; cast with K):
  - Bad piece (S or Z) — 1 pt
  - Heavy stone piece (slides after landing) — 2 pt
  - Wheel (round, rolls) — 2 pt
  - Clock (opponents' next piece falls 2× faster) — 1 pt
- Each victim sees who sent it.

### Battle royale
- Up to 6 players, survival-style lives.
- Platform **edge cells crumble** on a timer (map marks crumble cells); the platform shrinks over time.
- Every 45 s the player with the **lowest tower** loses a life. Last alive wins.

### Chaos
- Base goal = Race (host can switch base goal to Survival).
- Every 10–15 s a random **chaos event** (§7) hits everyone, announced 3 s in advance (icon + sound + countdown).
- Spells work normally. Wind + gravity tilt are on at max strength. Intended to be pure mayhem.

### Solo campaign
- Sequence of levels defined in `campaign/*.json`: each level = map + mode + rules + goal (+ optional AI opponents) + star thresholds.
- Unlocks linearly (>= 1 star opens the next level); best stars per level saved locally (`user://campaign.cfg`). 19 levels: race basics, survival lives, puzzle, ledges/ice/wind/tilt, spells vs a bot, sabotage, crumbling ground vs bots, see-saw, chaos, two boss levels. Format and star conditions: `05_DATA_FORMATS.md` §5.

### Training
- Any mode vs 1–5 AI bots, any difficulty. No network needed.

## 6. Spells (`spells/`)
Pickup: like the original — a **spell orb** appears at certain heights/intervals; the piece that touches it grants a random spell of that type. Each player holds max 1 light + 1 dark spell.

**Spell milestone lines** (Medium/Hard, RuleSet `spell_lines` = 4, Easy 0 = off): thin purple lines at every 1/N of the goal (25/50/75 %, none at 100 %). The first time a player reaches one (once per line per round) the host grants one random light AND one random dark spell, each only into an EMPTY slot. Race/Chaos(race base): tower height vs. finish line (lines drawn in the tower); Survival/Chaos(survival base): pieces used vs. piece limit (purple ◆◇ ticks under the top bar); Puzzle: light spell only, height vs. the initial laser line. Sabotage, Battle Royale, Co-op: none. Off when spells are disabled in the lobby; `disabled_spells` respected. HUD shows "+ Spell: <name>".

**Light (self, key J):**
- Anchor — your last placed piece is frozen in place permanently.
- Scaffold — temporary side support walls next to your tower for 10 s.
- Slow time — your pieces fall 50 % slower for 10 s.
- Glue — your next 3 pieces have very high friction.
- Shrink — your next piece is the 1-cell-smaller variant (still whole cells: becomes a 3-cell tromino of the same family).

**Dark (all opponents, key K):**
- Ice — opponents' next 3 pieces are ice material.
- Wind — gust pushes opponents' towers sideways for 5 s.
- Earthquake — opponents' platforms shake for 3 s.
- Giant — opponents' next piece is 2× scale (each cell becomes 2×2 cells).
- Darkness — opponents see only around their falling piece for 8 s.
- Mirror — opponents' left/right controls are swapped for 8 s.

**Dark, single-tower effects (still hit all opponents at once, key K; no target selection):**
- Lightning — destroys one random settled piece in every opponent's tower (skipped for a tower with none).
- Curse — every opponent's next 2 pieces are rubber (bouncy).

Each spell = one script implementing the `Spell` interface (see architecture) + one entry in `spells/spell_list.json` (id, type, target, duration, strength per difficulty, icon). Spells can be enabled/disabled individually by the host.

## 7. Chaos events (`chaos/`)
Same pattern as spells (one script + data entry). Announced 3 s ahead.
- Wind from any side — left, right, **up** (pieces fall faster) or **down** (pieces float/slow).
- Gravity tilt — gravity vector rotates up to ±20° for 6 s.
- Low gravity — "moon" gravity for 8 s.
- Earthquake — all platforms shake.
- Darkness — everyone sees only their falling piece.
- Material swap — all settled pieces become ice or rubber for 10 s.
- Meteor — a heavy round object falls onto a random tower.
- Control swap — two random players swap inputs for 10 s (network: inputs are re-routed by host).
- Growth — all settled pieces scale up 10 % for 5 s (may break towers).

## 8. Materials (`core/materials/*.tres` + `materials.json`)
| Material | Behavior | Look |
|---|---|---|
| Wood (default) | normal friction/bounce | painted wood |
| Stone | heavy, high friction, doesn't slide | grey stone |
| Ice | very low friction | pale blue, glossy |
| Rubber | bouncy | pink, soft |
| Moss | sticky (very high friction, low bounce) | green, mossy top |

Material comes from the mode/difficulty default, and can be overridden per piece by spells, chaos events or sabotage.

## 9. Platforms
- Defined by the map as a list of grid cells with a type: `solid`, `crumble` (Battle royale), `pivot` (Chaos see-saw hinge point).
- Typical variants per mode: Race = narrow 4 cells; Survival = 6; Puzzle = bowl with steps; Co-op = wide 10 with 2–3 spawns; Sabotage = two pillars with a gap; Battle royale = crumbling edges; Chaos = see-saw on a pivot; Campaign = anything (stairs, L-shapes, islands).
- Each mode can have several platform variants; one is picked randomly or by the host. Difficulty may pick narrower/uneven variants on Hard.
- **In multiplayer everyone always has the identical platform.**

## 10. Match structure & settings (host)
- Rounds per match (1–15, default best of 5), points per round placement (default 3/2/1/0…), first to X points or most points after N rounds.
- Mode, map (or random), difficulty preset / custom RuleSet, spells on/off and per spell, AI bots (count + skill), teams (co-op).
- All saved as "match presets" the host can name and reuse.

## 11. Players & cosmetics
Each player chooses in the lobby (synced to everyone): name, character (wizard-like avatar standing next to the tower; original designs), block skin (texture set), accent color, celebration effect. Cosmetics never change physics.

## 12. Camera & screen layout
- The camera frames a **vertical range** of world height: from the lowest interesting point (platform / tower base) up to the spawn area. Zoom adapts so the whole range fits; while the tower is short you see the whole tower plus the spawn area.
- The camera shows blocks 1.5x larger than the original framing (issue #11): `camera.*_visible_cells` in `config/tuning.json` are divided by 1.5; grid and physics unchanged.
- Follow rules (issue #23, read from the reference game, numbers at 1 unit = 1 cell): the camera follows the HIGHEST block of ANY player (not the spawn). Reference view = 41.5 rows tall (single tower 20 rows tower + 21.5 headroom); the tower top stays 20 of 41.5 rows (48 %) above the view bottom once taller than that, below that the view rests on the floor. The lowest tower plus 10 rows must be visible too, so ALL players' views zoom out together when towers differ by more than ~10 rows (no upper limit there; we cap at `camera.zoom_out_max` and keep the own top visible). Top and bottom edge each chase their target with lerp 5 x dt (about 5 /s, no dead zone, no delay), so a collapsing tower pulls the view down at once. Horizontal: fixed on the platform (no follow); only Puzzle widens the view: height >= (widest tower + 2) / aspect, min 40 rows. Piece spawn is 17 above the tower top. Ours (René, 2026-12-05): all reference row distances divided by 1.5 so blocks stay 1.5x larger with the same proportions: base view 27.7 rows, spawn 11.3 above the tower (about 89 % of the view height, visible at once), floor rest up to ~13 rows, low margin ~6.7 rows. Race intro pans up to the finish line (target - 17 rows, 0.8-1.5 s ease in/out) and back in 0.4-0.55 s. Ours: `camera.tower_anchor` 0.4815, `camera.low_margin` 0.2407 (fractions of the view height), `zoom_out_max` 2, `smooth` 5; blocks stay 1.5x larger than the reference scale (#11). Pure rule: `TowerCamera.fit_follow`.
- Tall towers (issue #20): each column always shows the highest settled block (freshest measure, any piece, also moving; remote towers from the snapshot pieces) and the spawn point above it, plus `camera.headroom_cells`; the bottom is cropped when it does not fit.
- Endgame (issue #22): at ROUND_END / MATCH_END every column zooms out smoothly (`camera.smooth`) to show the whole tower, platform to highest block, ignoring `max_visible_cells` but never closer than the normal scale; `camera.endgame_*` keep room for the result card (top) and action bar (bottom). Back to normal framing on COUNTDOWN.
- A new piece spawns centred on the platform middle line and at least `spawn.clearance_cells` above the highest piece (moving pieces included); the player may move it at most `controls.max_side_cells` (10) cells either side of that spawn point.
- Zoom has a limit (max visible height). When the range is taller than that, the view keeps the **spawn area and the top part** of the tower; the lower part is cropped.
- Pieces spawn high enough above the tower top that the player has time to aim (constant `SPAWN_CLEARANCE_CELLS`, tuned by playtest).
- **Multiplayer (René, 2026-12-02): one shared view for everyone.** All towers are on one screen side by side, and the vertical range is the **union over all players** — from the lowest player's tower top/base to the highest player's spawn — so every player always sees where their piece lands. Everybody sees the same framing. If the range exceeds the zoom limit, the view keeps every player's spawn + top area visible as much as possible (exact rule decided in M3 playtests).
- Co-op: the team tower is framed the same way.
## 13. AI bots
- Run on the host (or locally in Training). Use the same input actions as humans (no cheating physics).
- Skill levels: Easy (slow, random mistakes), Medium, Hard (fast, good placements, uses spells smartly).
- Details: `agents/05_ai_bots.md`.

## 14. Map editor (dev tool for René)
- Opened from the main menu (the button is always visible, issue #21), with `--editor`, or via F12 in a dev build.
- Simple by design (#25): paint solid/crumble cells (right mouse or Eraser removes) on a fixed-size grid, click a row for the Finish line, place any number of Laser lines (Horizontal: click a row, Vertical: click a column line, key X switches; click again to remove), Mirror, Clear, undo/redo, name + scenery + mode ticks, plain-language checks, Open/Save/New, one-click Play-test. Spawns are placed automatically (centred over the platform, two for co-op); grid size, difficulties, modifiers, mode values, ids, presets, pivot and shift are no longer exposed but stay in the JSON and are preserved when a map is edited. Every control has a tooltip.
- Details: `agents/07_map_editor.md`.
