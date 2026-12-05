extends GutTest
## Darkness overlay data -> shader params, wind / earthquake loop counting, meteor fire attached.


func test_darkness_shader_params_follow_data() -> void:
	var m: ShaderMaterial = DarknessOverlay.make_material()
	DarknessOverlay.update(m, Vector2(10, 20), {"radius_cells": 7.0, "fade_cells": 3.5, "opacity": 1.0})
	assert_eq(float(m.get_shader_parameter("dark_radius")), 7.0 * Grid.CELL)
	assert_eq(float(m.get_shader_parameter("clear_radius")), 3.5 * Grid.CELL)
	assert_eq(float(m.get_shader_parameter("opacity")), 1.0)


func test_darkness_spell_is_opaque_and_big() -> void:
	var cfg: Dictionary = Registry.spells["darkness"].get("effect", {})
	assert_gte(float(cfg.get("opacity", 0.0)), 1.0)
	assert_gt(float(cfg.get("radius_cells", 0.0)), 2.5, "visible radius larger than the old square")


func test_cover_rect_extends_play_rect() -> void:
	var r := Rect2(0, -100, 320, 200)
	assert_true(DarknessOverlay.cover_rect(r).encloses(r))


func test_loops_are_counted() -> void:
	var a: MatchAudio = autofree(MatchAudio.new())
	a.loop_start(&"wind")
	a.loop_start(&"wind")
	a.loop_end(&"wind")
	assert_eq(int(a._loops[&"wind"]), 1)
	a.loop_end(&"wind")
	a.loop_end(&"wind")
	assert_eq(int(a._loops[&"wind"]), 0)


func test_meteor_has_fire_visual() -> void:
	var m: Meteor = autofree(Meteor.new())
	m.setup(Vector2.ZERO, 1000.0)
	var found := false
	for c in m.get_children():
		found = found or c is MeteorFire
	assert_true(found)
