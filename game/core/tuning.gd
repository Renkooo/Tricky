class_name Tuning
extends RefCounted
## Every gameplay tuning value in one place. The static vars below are the defaults (tests rely
## on them); `config/tuning.json` overrides them at startup through `apply()`.
## JSON layout: {"section": {"key": value}}  ->  static var `<section>_<key>`.

# --- spawn ---
static var spawn_clearance_cells: float = 11.3  ## spawn this far above the tower top (capped by the map spawn row)
# --- camera ---
static var camera_min_visible_cells: float = 16.0
static var camera_max_visible_cells: float = 28.0
static var camera_local_visible_cells: float = 27.7  ## rows visible in the local player's column
static var camera_opponent_visible_cells: float = 32.6  ## rows visible in opponent columns (smaller scale)
static var camera_local_share: float = 0.6  ## fraction of screen width for the local column
static var camera_opponent_rows_from_players: int = 7  ## from this many players the opponent columns form a grid of several rows
static var camera_opponent_max_rows: int = 2  ## most rows of the opponent grid
static var camera_margin_cells: float = 1.0
static var camera_headroom_cells: float = 2.0
static var camera_side_cells: float = 4.0
static var camera_smooth: float = 5.0
static var camera_tower_anchor: float = 0.4815  ## tall tower: highest block stays this fraction of the view height above the bottom (reference 20 of 41.54 rows)
static var camera_low_margin: float = 0.2407  ## view fraction kept free under the lowest tower (reference 10 of 41.54 rows)
static var camera_zoom_out_max: float = 2.0  ## the view never grows beyond this many times its base height
static var camera_endgame_margin_cells: float = 1.0  ## spare cells around the whole tower in the round/match-end view
static var camera_endgame_reserve_top: float = 0.14  ## column height share kept free at the top (result card)
static var camera_endgame_reserve_bottom: float = 0.08  ## column height share kept free at the bottom (action bar)
# --- piece ---
static var piece_lock_delay: float = 0.0
static var piece_max_lock_resets: int = 8
static var piece_soft_drop_accel: float = 60.0  ## cells/s^2 the fall speeds up while soft drop is held
static var piece_soft_drop_decel: float = 100.0  ## cells/s^2 it slows back to the normal speed after release
static var piece_soft_drop_max: float = 60.0  ## cells/s, fastest soft drop
static var piece_tuck_step: float = 2.0  ## px, vertical nudge step when a sideways move is blocked
static var piece_tuck_max: float = 4.0  ## px, largest vertical nudge
static var piece_probe_skin: float = 1.0  ## px, cells are tested this much smaller
static var piece_sweep_step: float = 2.0  ## px, step when a blocked move slides as far as possible
static var piece_graze_overlap_max: float = 3.8  ## px, a falling piece ignores a horizontal overlap this narrow
static var piece_side_release_min: float = 8.0  ## px, a sideways move stopped at least this short releases the piece
static var piece_kickback_self: float = 0.6  ## cells/s the released piece bounces back after a half-step bump
static var piece_kickback_other: float = 1.2  ## cells/s given to the bumped piece (standard 4-cell piece)
static var piece_nudge_kickback: float = 4.5  ## cells/s for both pieces when a full-cell nudge bumps
static var piece_blocked_rotation_release: bool = true  ## blocked rotation turns part way and releases the piece
static var piece_ghost_refresh: float = 0.1
static var piece_ghost_alpha_top: float = 0.03  ## ghost beam alpha under the piece
static var piece_ghost_alpha_bottom: float = 0.3  ## ghost beam alpha at the landing end
static var piece_ghost_edge_alpha: float = 0.5  ## alpha of the thin line at the landing spot
static var piece_rotation_kicks: Array = [0.0]  ## cells, tried in order
# --- controls ---
static var controls_max_side_cells: int = 10  ## the controlled piece may move this many cells left / right of its spawn x
# --- input ---
static var input_das_delay: float = 0.2
static var input_das_interval: float = 0.05
# --- tower ---
static var tower_drop_line_cells: float = 3.0  ## below the lowest platform cell
static var tower_stable_speed: float = 20.0  ## px/s, slower pieces count for the height
static var tower_stable_spin: float = 0.3  ## rad/s, a finish-line win needs every piece below this
static var tower_height_interval: float = 0.2
# --- platform ---
static var platform_crumble_warning: float = 1.0  ## s a crumble cell shakes before it vanishes
static var platform_seesaw_deg_per_load: float = 0.6  ## degrees of tilt per (piece mass x cells from the hinge)
static var platform_seesaw_follow_rate: float = 2.0  ## 1/s, how fast the plank eases to its target angle
static var platform_seesaw_max_deg: float = 20.0  ## largest see-saw angle each way
static var platform_seesaw_max_speed_deg: float = 25.0  ## degrees per second, fastest tilting
# --- chaos ---
static var chaos_meteor_mass: float = 12.0
static var chaos_meteor_radius_cells: float = 0.8
static var chaos_meteor_speed: float = 250.0  ## px/s downward at the start
# --- modifiers (Hard / chaos) ---
static var modifiers_warning_lead: float = 1.5  ## s, warning shown this long before a gust / tilt
static var modifiers_wind_gap_min: float = 8.0  ## s between gusts (end -> next start)
static var modifiers_wind_gap_max: float = 18.0
static var modifiers_wind_duration_min: float = 2.0  ## s, gust length
static var modifiers_wind_duration_max: float = 4.0
static var modifiers_wind_max_accel: float = 500.0  ## px/s^2 on settled pieces at strength 1
static var modifiers_wind_drift_cells: float = 1.5  ## cells/s the falling piece drifts at strength 1
static var modifiers_wind_shield_falloff: int = 4  ## cells upwind within which another piece / the platform shields a piece (0 = no shielding)
static var modifiers_wind_shield_hz: float = 20.0  ## how often wind exposure is recomputed (cached in between)
static var modifiers_wind_visual_streaks: int = 40  ## max air streaks drawn behind the tower
static var modifiers_wind_visual_warning: float = 0.2  ## streak intensity (0..1) during the warning
static var modifiers_wind_visual_speed: float = 700.0  ## px/s of a streak at full intensity
static var modifiers_wind_visual_alpha: float = 0.35  ## max streak alpha
static var modifiers_wind_visual_len_min: float = 40.0  ## px
static var modifiers_wind_visual_len_max: float = 140.0  ## px
static var modifiers_wind_visual_fade: float = 2.0  ## intensity change per second
static var modifiers_tilt_gap_min: float = 12.0
static var modifiers_tilt_gap_max: float = 25.0
static var modifiers_tilt_duration_min: float = 4.0
static var modifiers_tilt_duration_max: float = 6.0
static var modifiers_tilt_max_deg: float = 12.0  ## degrees at strength 1
static var modifiers_tilt_ease: float = 1.0  ## s to tilt in / out
static var modifiers_fall_speed_max: float = 15.0  ## cells/s cap for the ramped fall speed
# --- physics ---
static var physics_gravity: float = 576.0  ## px/s^2, applied to the default 2D physics space
# --- fx (visual only; shakes = [x, y] px max offset, duration s) ---
static var fx_shake_place: Array = [3.2, 4.2, 0.2]  ## a piece is released onto the tower
static var fx_shake_nudge: Array = [6.4, 2.2, 0.1]  ## full-cell nudge
static var fx_shake_lost: Array = [6.4, 8.3, 0.2]  ## a piece fell off
static var fx_shake_finish: Array = [6.4, 8.3, 0.3]  ## the round winner's column
static var fx_character_shake: Array = [3.2, 4.2, 0.2]  ## the character jolts when a life is lost
static var fx_nudge_ghosts: int = 8  ## fading copies behind a nudged piece
static var fx_nudge_trail_cells: float = 1.7
static var fx_nudge_trail_alpha: float = 0.6
static var fx_nudge_trail_time: float = 0.3
static var fx_nudge_tilt_deg: float = 25.0  ## the nudged piece leans, then straightens
static var fx_nudge_tilt_time: float = 0.1
static var fx_dust_ray_cells: float = 0.3  ## landing dust where something is this close under the piece
static var fx_action_every_min: int = 3  ## the character waves after every 3rd..7th placed piece
static var fx_action_every_max: int = 7
static var fx_cross_time: float = 0.8  ## s the red cross flies to the lost heart
static var fx_character_follow: bool = true  ## the character hovers beside the tower top
static var fx_character_above_cells: float = 4.0  ## its centre this far above the tower top
static var fx_character_side_cells: float = 5.5  ## min distance from the platform centre
static var fx_character_follow_rate: float = 1.0  ## 1/s, how fast it catches up with the height
static var fx_character_float: Array = [0.5, 0.55]  ## cells of idle hovering (x at 1 rad/s, y at 2 rad/s)


## Overrides known keys from a parsed tuning.json. Unknown keys warn, wrong types error and
## keep the current value. Keys starting with "_" (e.g. "_help") are ignored.
static func apply(d: Dictionary) -> void:
	var script: GDScript = Tuning
	for section: String in d:
		if section.begins_with("_") or section in ["format_version", "id"]:
			continue
		if not d[section] is Dictionary:
			push_error("Tuning: section '%s' must be an object" % section)
			continue
		var keys: Dictionary = d[section]
		for key: String in keys:
			if key.begins_with("_"):
				continue
			var cur: Variant = script.get("%s_%s" % [section, key])
			if cur == null:
				push_warning("Tuning: unknown key '%s.%s'" % [section, key])
				continue
			var v: Variant = _coerce(cur, keys[key])
			if v == null:
				push_error("Tuning: '%s.%s' has the wrong type (keeping %s)" % [section, key, cur])
				continue
			script.set("%s_%s" % [section, key], v)


## Pushes the gravity value into a 2D physics space (the game's default world).
static func apply_gravity(space: RID) -> void:
	PhysicsServer2D.area_set_param(space, PhysicsServer2D.AREA_PARAM_GRAVITY, physics_gravity)


# Returns `value` converted to the type of `current`, or null if it does not fit (JSON numbers are floats).
static func _coerce(current: Variant, value: Variant) -> Variant:
	if (current is float and (value is float or value is int)) or (current is int and value is int):
		return value if current is int else float(value)
	if current is int and value is float and is_equal_approx(value, roundf(value)):
		return int(value)
	if current is bool and value is bool:
		return value
	if current is Array and value is Array:
		return value
	return null
