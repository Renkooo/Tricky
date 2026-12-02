extends GutTest
## Ghost beam geometry, WindVisual state and the Tower settled-piece API.


func test_beam_rects_follow_silhouette_bottoms() -> void:
	# L-like shape: column 0 has cells rows 0..2, column 1 only row 2 -> both bottoms at row 2.
	var cells: Array[Vector2i] = [Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 2)]
	var r: Array[Rect2] = GhostBeam.rects(cells, 100.0)
	assert_eq(r.size(), 2)
	assert_eq(r[0], Rect2(0, 3 * Grid.CELL, Grid.CELL, 100.0))
	# T shape: column 1 reaches lower than the side columns.
	var t: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, 1)]
	var rt: Array[Rect2] = GhostBeam.rects(t, 50.0)
	assert_eq(rt.size(), 3)
	assert_eq(rt[1].position.y, 2.0 * Grid.CELL)
	assert_eq(rt[0].position.y, 1.0 * Grid.CELL)


func test_beam_empty_when_no_drop() -> void:
	var cells: Array[Vector2i] = [Vector2i(0, 0)]
	assert_eq(GhostBeam.rects(cells, 0.0).size(), 0)


func test_wind_visual_reacts_to_signals() -> void:
	var v := WindVisual.new()
	add_child_autofree(v)
	v.setup(Rect2(0, -500, 400, 500))
	v.on_warning(-1, 1.5)
	assert_eq(v.direction, -1)
	assert_almost_eq(v.target, Tuning.modifiers_wind_visual_warning, 0.001)
	v.on_started(1, 3.0)
	assert_eq(v.direction, 1)
	assert_gt(v.target, Tuning.modifiers_wind_visual_warning)
	v._process(0.1)
	assert_gt(v.intensity, 0.0)
	v.on_ended()
	assert_eq(v.target, 0.0)
	for i in 100:
		v._process(0.1)
	assert_eq(v.intensity, 0.0)


func test_tower_creates_wind_visual_only_with_wind() -> void:
	var calm: Tower = _tower("easy")
	assert_null(calm.wind_visual)
	var hard: Tower = _tower("hard")
	assert_not_null(hard.wind_visual)


func test_get_settled_and_remove_piece() -> void:
	var tower: Tower = _tower("medium")
	tower.handle_command(PlayerInput.Cmd.HARD_DROP)
	var pieces: Array[SettledPiece] = tower.get_settled_pieces()
	assert_eq(pieces.size(), 1)
	var id: int = pieces[0].id
	await wait_physics_frames(30)
	assert_gt(pieces[0].top_cells(), 0.0)
	watch_signals(tower)
	tower.remove_piece(id)
	assert_eq(tower.get_settled_pieces().size(), 0)
	assert_eq(tower.settled_count(), 0)
	assert_signal_emitted_with_parameters(tower, "piece_removed", [id])
	assert_signal_not_emitted(tower, "piece_dropped")


func _tower(preset: String) -> Tower:
	var t: Tower = (load("res://core/tower/tower.tscn") as PackedScene).instantiate()
	add_child_autofree(t)
	t.setup(0, Registry.maps["race_meadow_narrow"], RuleSet.from_dict(Registry.presets[preset]), 7)
	return t
