extends GutTest
## Every spell (incl. sabotage items) goes through SpellSystem.prepare_effect without a script error.
## Regression: a refactor typo in prepare_effect broke every cast at runtime while other tests passed.


func test_prepare_effect_runs_for_every_spell() -> void:
	var tower: Tower = (load("res://core/tower/tower.tscn") as PackedScene).instantiate()
	add_child_autofree(tower)
	tower.setup(0, Registry.maps["race_meadow_narrow"], RuleSet.from_dict(Registry.presets["medium"]), 3)
	var sys := SpellSystem.new()
	add_child_autofree(sys)
	for id: String in Registry.spells:
		var params: Variant = sys.prepare_effect(id, tower)
		assert_true(params is Dictionary, id)
		if params is Dictionary and not (params as Dictionary).is_empty():
			assert_true((params as Dictionary).has("caster"), "%s reached the end of prepare_effect" % id)
