extends GutTest


func test_every_spell_has_a_loadable_implementation() -> void:
	assert_eq(Registry.spells.size(), 17)
	for id: String in Registry.spells:
		var entry: Dictionary = Registry.spells[id]
		assert_true(SpellCatalog.valid(entry), id)
		assert_true((load(entry.script) as GDScript).new() is Spell, id)


func test_pick_respects_type_and_host_ban_list() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var banned: Array[String] = ["anchor", "scaffold", "slow_time", "glue", "shrink"]
	assert_eq(SpellCatalog.pick(Registry.spells, "light", banned, rng), "")
	assert_true(SpellCatalog.pick(Registry.spells, "dark", banned, rng) in Registry.spells)


func test_shape_variants_keep_whole_cells_and_fit_rotation() -> void:
	for kind in PieceDefs.KIND_COUNT:
		for rot in PieceDefs.ROTATIONS:
			assert_eq(PieceDefs.cells(kind, rot, PieceDefs.Variant.SHRUNK).size(), 3)
			assert_eq(PieceDefs.cells(kind, rot, PieceDefs.Variant.GIANT).size(), 16)
			for cell in PieceDefs.cells(kind, rot, PieceDefs.Variant.GIANT):
				assert_true(cell.x >= 0 and cell.x < PieceDefs.box_size(kind, PieceDefs.Variant.GIANT))
				assert_true(cell.y >= 0 and cell.y < PieceDefs.box_size(kind, PieceDefs.Variant.GIANT))


func test_variant_round_trips_in_snapshot_without_extra_bytes() -> void:
	var full: Dictionary = {"falling": {"id": 2, "kind": 3, "variant": 2, "rot_index": 1,
			"x": 0.0, "y": -32.0}, "pieces": [{"id": 1, "kind": 4, "variant": 1,
			"rot_index": 2, "material": 0, "x": 0.0, "y": 0.0, "rot": 0.0,
			"has_meta": true}]}
	var out: Dictionary = TowerSnapshot.decode(TowerSnapshot.encode(full))
	assert_eq(out.falling.variant, 2)
	assert_eq(out.pieces[0].variant, 1)
	assert_eq(TowerSnapshot.encode(full).size(), 12 + 8 + 9 + 3)


func test_orb_touches_piece_cells() -> void:
	var piece := ControlledPiece.new()
	piece.setup(1, PieceDefs.Kind.O, RuleSet.new(), Vector2(32, -128))
	var orb := SpellOrb.new()
	orb.setup(5, "light", Vector2(48, -112), 8.0)
	assert_true(orb.touches(piece))
	orb.position = Vector2(300, -112)
	assert_false(orb.touches(piece))
	piece.free()
	orb.free()
