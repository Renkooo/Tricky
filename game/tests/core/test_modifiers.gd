extends GutTest
## Wind, gravity tilt, event schedule, fall speed ramp, modifier creation from presets.

var _tower: Tower


func _make_tower(preset: String, piece_seed: int = 1234) -> Tower:
	var t: Tower = (load("res://core/tower/tower.tscn") as PackedScene).instantiate()
	add_child_autofree(t)
	t.setup(0, Registry.maps["race_meadow_narrow"], RuleSet.from_dict(Registry.presets[preset]), piece_seed)
	return t


func _settled_pieces(t: Tower) -> Array[SettledPiece]:
	var out: Array[SettledPiece] = []
	for c in t.get_children():
		if c is SettledPiece:
			out.append(c)
	return out


func test_schedule_is_deterministic_per_seed() -> void:
	var a := EventSchedule.new(42)
	var b := EventSchedule.new(42)
	var c := EventSchedule.new(43)
	var gap := Vector2(8.0, 18.0)
	var dur := Vector2(2.0, 4.0)
	var differs := false
	for i in 10:
		var ea: Dictionary = a.next(gap, dur)
		assert_eq(ea, b.next(gap, dur))
		assert_between(float(ea["gap"]), gap.x, gap.y)
		assert_between(float(ea["duration"]), dur.x, dur.y)
		assert_true(int(ea["dir"]) in [-1, 1])
		differs = differs or ea != c.next(gap, dur)
	assert_true(differs, "other seed gives another sequence")


func test_medium_has_no_modifiers_hard_has_both() -> void:
	var m := _make_tower("medium")
	assert_null(m.wind)
	assert_null(m.tilt)
	var h := _make_tower("hard")
	assert_not_null(h.wind)
	assert_not_null(h.tilt)
	assert_almost_eq(h.wind.strength, 0.5, 0.001)


func test_wind_pushes_settled_piece_with_correct_sign() -> void:
	var t := _make_tower("hard")
	t.handle_command(PlayerInput.Cmd.HARD_DROP)
	await wait_seconds(1.0)
	var p: SettledPiece = _settled_pieces(t)[0]
	var vx0: float = p.linear_velocity.x
	var old: float = Tuning.modifiers_wind_max_accel
	Tuning.modifiers_wind_max_accel = 3000.0  # beat the platform friction in a short test
	t.wind.start_now(1, 0.3)
	await wait_seconds(0.25)
	var v_right: float = p.linear_velocity.x
	assert_gt(v_right, vx0 + 5.0, "right gust pushes right")
	await wait_seconds(0.2)  # gust over; give the piece a left push from there
	t.wind.start_now(-1, 0.3)
	await wait_seconds(0.25)
	Tuning.modifiers_wind_max_accel = old
	assert_lt(p.linear_velocity.x, v_right, "left gust pushes left")


func test_wind_warns_before_starting() -> void:
	var old: Array = [Tuning.modifiers_warning_lead, Tuning.modifiers_wind_gap_min,
			Tuning.modifiers_wind_gap_max, Tuning.modifiers_wind_duration_min, Tuning.modifiers_wind_duration_max]
	Tuning.modifiers_warning_lead = 0.2
	Tuning.modifiers_wind_gap_min = 0.5
	Tuning.modifiers_wind_gap_max = 0.5
	Tuning.modifiers_wind_duration_min = 0.2
	Tuning.modifiers_wind_duration_max = 0.2
	var t := _make_tower("hard")
	watch_signals(t.wind)
	await wait_seconds(1.0)
	Tuning.modifiers_warning_lead = old[0]
	Tuning.modifiers_wind_gap_min = old[1]
	Tuning.modifiers_wind_gap_max = old[2]
	Tuning.modifiers_wind_duration_min = old[3]
	Tuning.modifiers_wind_duration_max = old[4]
	assert_signal_emitted(t.wind, "gust_warning")
	assert_signal_emitted(t.wind, "gust_started")
	assert_signal_emitted(t.wind, "gust_ended")


func test_tilt_rotates_gravity_and_restores() -> void:
	var t := _make_tower("hard")
	var area: Area2D = t.tilt.area
	assert_eq(area.gravity_space_override, Area2D.SPACE_OVERRIDE_DISABLED)
	t.tilt.start_now(1, 3.0)
	assert_eq(area.gravity_space_override, Area2D.SPACE_OVERRIDE_REPLACE)
	assert_almost_eq(area.gravity, Tuning.physics_gravity, 0.001)
	await wait_seconds(1.6)  # past the ease-in
	var max_deg: float = Tuning.modifiers_tilt_max_deg * t.tilt.strength
	assert_almost_eq(t.tilt.current_deg(), max_deg, 0.01)
	assert_gt(area.gravity_direction.x, 0.0, "dir +1 pulls to the right")
	assert_almost_eq(rad_to_deg(Vector2.DOWN.angle_to(area.gravity_direction)), -max_deg, 0.05)
	await wait_seconds(1.8)
	assert_eq(area.gravity_space_override, Area2D.SPACE_OVERRIDE_DISABLED)
	assert_eq(area.gravity_direction, Vector2.DOWN)


func test_apply_force_all_is_continuous_and_expires() -> void:
	var t := _make_tower("medium")
	t.handle_command(PlayerInput.Cmd.HARD_DROP)
	await wait_seconds(1.0)
	var p: SettledPiece = _settled_pieces(t)[0]
	t.apply_force_all(Vector2(1500.0 * p.mass, 0.0), 0.3)
	await wait_seconds(0.25)
	var v_mid: float = p.linear_velocity.x
	assert_gt(v_mid, 10.0)
	await wait_seconds(0.3)  # force has expired by now
	var v_after: float = p.linear_velocity.x
	await wait_seconds(0.3)
	assert_lt(p.linear_velocity.x, v_after + 1.0, "no more push after the duration")


func test_fall_speed_ramp_per_settled_piece_and_cap() -> void:
	var rs := RuleSet.from_dict({"fall_speed": 3.5, "fall_speed_ramp": 0.05})
	assert_almost_eq(rs.fall_speed_at(0), 3.5, 0.0001)
	assert_almost_eq(rs.fall_speed_at(30), 5.0, 0.0001)
	var old: float = Tuning.modifiers_fall_speed_max
	Tuning.modifiers_fall_speed_max = 4.0
	assert_almost_eq(rs.fall_speed_at(100), 4.0, 0.0001)
	Tuning.modifiers_fall_speed_max = old
	assert_almost_eq(RuleSet.from_dict({"fall_speed": 2.5}).fall_speed_at(50), 2.5, 0.0001)


func test_fall_speed_grows_with_tower_height() -> void:
	var rs := RuleSet.from_dict(Registry.presets["medium"])
	assert_almost_eq(rs.fall_speed_at(0, 0.0), 3.0, 0.0001)
	assert_almost_eq(rs.fall_speed_at(0, 20.0), 5.0, 0.0001, "+0.1 cells/s per cell of height")
	assert_almost_eq(rs.fall_speed_at(0, 500.0), Tuning.modifiers_fall_speed_max, 0.0001, "capped")


func test_tower_falling_piece_uses_ramped_speed() -> void:
	var t := _make_tower("hard")
	for i in 2:
		t.handle_command(PlayerInput.Cmd.HARD_DROP)
		await wait_seconds(0.5)
	var cur: ControlledPiece = null
	for c in t.get_children():
		if c is ControlledPiece:
			cur = c
	assert_not_null(cur)
	var rs: RuleSet = RuleSet.from_dict(Registry.presets["hard"])
	assert_gt(cur.fall_speed_px(), rs.fall_speed * Grid.CELL, "faster than the base once the tower grew")
	assert_lte(cur.fall_speed_px(), rs.fall_speed_at(2, t.get_top_height_cells() + 1.0) * Grid.CELL, "base + height ramp")
