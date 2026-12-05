extends GutTest
## Visual effects timed like the reference game (assets/effects, Tuning.fx_*): camera shake, nudge lean +
## trail, hovering character, flying cross, and TowerFx hooks on a real tower.

const MAP := "race_meadow_narrow"


func test_camera_shake_offsets_then_settles() -> void:
	var saved: Variant = Settings.get_value("video", "screen_shake", true)
	Settings.set_value("video", "screen_shake", true)
	var cam := TowerCamera.new()
	add_child_autofree(cam)
	cam.shake(Vector2(6.0, 6.0), 0.1)
	await wait_physics_frames(2)
	assert_lte(absf(cam.offset.x), 6.0)
	await wait_seconds(0.2)
	assert_eq(cam.offset, Vector2.ZERO, "back to rest after the duration")
	Settings.set_value("video", "screen_shake", false)
	cam.shake(Vector2(6.0, 6.0), 1.0)
	await wait_physics_frames(2)
	assert_eq(cam.offset, Vector2.ZERO, "screen shake off in settings")
	Settings.set_value("video", "screen_shake", saved)


func test_nudge_leans_piece_and_leaves_a_fading_trail() -> void:
	var host := Node2D.new()
	add_child_autofree(host)
	var p := ControlledPiece.new()
	p.setup(0, PieceDefs.Kind.T, RuleSet.from_dict(Registry.presets["medium"]), Vector2(0.0, -400.0))
	host.add_child(p)
	var dirs: Array[int] = []
	p.nudged.connect(func(d: int) -> void: dirs.append(d))
	p.apply_command(PlayerInput.Cmd.MOVE_R_FULL)
	assert_eq(dirs, [1] as Array[int])
	assert_almost_eq(p._tilt, deg_to_rad(Tuning.fx_nudge_tilt_deg), 0.001)
	NudgeTrail.spawn(p, 1)
	assert_eq(host.get_children().filter(func(n: Node) -> bool: return n is NudgeTrail).size(), 1)
	p.apply_command(PlayerInput.Cmd.MOVE_R_HALF)
	assert_eq(dirs.size(), 1, "half steps are not nudges")
	await wait_seconds(Tuning.fx_nudge_trail_time + 0.15)
	assert_eq(p._tilt, 0.0, "straightened")
	assert_eq(host.get_children().filter(func(n: Node) -> bool: return n is NudgeTrail).size(), 0, "trail freed")


func test_character_follows_tower_height() -> void:
	var host := Node2D.new()
	add_child_autofree(host)
	var view := Node2D.new()
	host.add_child(view)
	var h: Array[float] = [0.0]
	var f := CharacterFollow.new()
	f.view = view
	f.x = 100.0
	f.height_fn = func() -> float: return h[0]
	host.add_child(f)
	h[0] = 20.0
	await wait_seconds(5.0)  # eases at 1/s: ~99 % there
	var target_feet: float = -(20.0 + 1.0 + Tuning.fx_character_above_cells) * Grid.CELL + CharacterFollow.CENTRE_ABOVE_FEET
	assert_lt(view.position.y, -400.0, "flew up")
	assert_almost_eq(view.position.y, target_feet, 0.5 * Grid.CELL * 2.0)
	assert_almost_eq(view.position.x, 100.0, Grid.CELL)


func test_flying_cross_reaches_target_and_frees() -> void:
	var c := FlyingCross.new()
	c.target_fn = func() -> Vector2: return Vector2(300.0, -200.0)
	add_child(c)
	c.global_position = Vector2.ZERO
	c._start = Vector2.ZERO
	# Sample mid-flight: near the end a slow CI runner may already have freed it.
	await wait_seconds(Tuning.fx_cross_time * 0.5)
	assert_true(is_instance_valid(c), "still flying mid-way")
	if is_instance_valid(c):
		assert_gt(c.global_position.x, 0.0, "moving towards the target")
	await wait_seconds(Tuning.fx_cross_time * 0.5 + 0.3)
	assert_false(is_instance_valid(c), "freed after the flight")


func test_tower_fx_hooks_spawn_and_drop() -> void:
	var fx := EffectsDirector.new()
	add_child_autofree(fx)
	var t: Tower = (load("res://core/tower/tower.tscn") as PackedScene).instantiate()
	add_child_autofree(t)
	t.setup(1, Registry.maps[MAP], RuleSet.from_dict(Registry.presets["medium"]), 3)
	fx.watch(t, INF)
	var tfx: TowerFx = t.get_children().filter(func(n: Node) -> bool: return n is TowerFx)[0]
	assert_true(tfx._falling.has(t.current_piece().id), "first piece (spawned in setup) is tracked")
	t.current_piece().apply_command(PlayerInput.Cmd.MOVE_L_FULL)
	assert_eq(t.get_children().filter(func(n: Node) -> bool: return n is NudgeTrail).size(), 1)
	t.current_piece().position.y = 5000.0  # far below the drop line
	var dropped: Array[int] = []
	t.piece_dropped.connect(func(id: int) -> void: dropped.append(id))
	await wait_physics_frames(3)
	assert_eq(dropped.size(), 1, "drop handled without errors")
	assert_gt(fx.get_child_count(), 0, "lost plume emitted")
