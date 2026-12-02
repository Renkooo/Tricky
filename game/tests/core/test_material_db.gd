extends GutTest


func _f(id: String) -> float:
	return MaterialDB.physics_material(id, RuleSet.new()).friction


func test_loads_five_materials() -> void:
	assert_eq(MaterialDB.ids().size(), 5)


func test_friction_and_bounce_order() -> void:
	assert_lt(_f("ice"), _f("wood"))
	assert_lt(_f("wood"), _f("stone"))
	assert_lt(_f("wood"), _f("moss"))
	var rules := RuleSet.new()
	for id: String in ["wood", "stone", "ice", "moss"]:
		assert_gt(MaterialDB.physics_material("rubber", rules).bounce,
				MaterialDB.physics_material(id, rules).bounce)


func test_wood_uses_rules() -> void:
	var r := RuleSet.new()
	r.friction = 0.35
	assert_almost_eq(MaterialDB.physics_material("wood", r).friction, 0.35, 0.001)


func test_mass_scales_with_cells() -> void:
	assert_eq(MaterialDB.mass("stone", 4), 2.0 * MaterialDB.mass("wood", 4))


func test_bad_id_falls_back_to_wood() -> void:
	assert_eq(_f("nope"), _f("wood"))
	assert_push_error("unknown material")
