extends GutTest
## TowerSync.build_snapshot on a real tower, round-tripped through the codec into a view buffer.


func test_snapshot_of_a_real_tower() -> void:
	var map: Dictionary = Registry.maps[Registry.maps_for_mode("survival")[0]]
	var tower: Tower = (load("res://core/tower/tower.tscn") as PackedScene).instantiate()
	add_child_autofree(tower)
	tower.setup(2, map, RuleSet.new(), 5)
	await wait_physics_frames(2)
	tower.handle_command(PlayerInput.Cmd.HARD_DROP)
	await wait_physics_frames(3)
	assert_eq(tower.settled_count(), 1)
	var sync := TowerSync.new()
	add_child_autofree(sync)
	sync.start(tower, 2)
	var snap: Dictionary = TowerSnapshot.decode(TowerSnapshot.encode(sync.build_snapshot(false)))
	assert_eq(snap.tower_id, 2)
	assert_true(snap.has("falling"))
	assert_eq(snap.pieces.size(), 1)
	assert_true(snap.pieces[0].has_meta)
	var buf := SnapshotBuffer.new()
	buf.push(snap, 1.0)
	var piece: Dictionary = buf.latest().pieces[snap.pieces[0].id]
	assert_eq(piece.kind, (tower.get_settled_pieces()[0] as SettledPiece).kind)
	assert_almost_eq(piece.top, (tower.get_settled_pieces()[0] as SettledPiece).top_cells(), 0.05)
	# a sleeping piece is only sent once (when it falls asleep) and in full snapshots
	tower.get_settled_pieces()[0].sleeping = true
	assert_eq(sync.build_snapshot(false).pieces.size(), 1)
	assert_eq(sync.build_snapshot(false).pieces.size(), 0)
	assert_eq(sync.build_snapshot(true).pieces.size(), 1)
