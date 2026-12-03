extends GutTest

const MODES: Dictionary = {
	"race": {"needs": ["finish"], "teams": false},
	"puzzle": {"needs": ["laser"], "teams": false},
	"coop": {"needs": ["finish"], "teams": true},
	"battle_royale": {"needs": [], "teams": false},
}


func _map() -> Dictionary:
	return {"format_version": 1, "id": "ok_map", "name": "Ok", "background": "meadow_hill",
		"grid": {"w": 10, "h": 40}, "modes": ["race"], "difficulties": ["easy"],
		"platform": [{"x": 3, "y": 0, "type": "solid"}, {"x": 4, "y": 0, "type": "solid"}],
		"lines": {"finish": 20, "laser": null}, "spawns": [{"x": 5, "y": 38}],
		"mode_values": {}, "modifiers": {"wind": 0.0, "gravity_tilt": 0.0}}


func _has(m: Dictionary, level: String, part: String) -> bool:
	for i: Dictionary in MapValidator.validate(m, MODES):
		if i["level"] == level and part in i["msg"]:
			return true
	return false


func test_valid_map_has_no_findings() -> void:
	assert_eq(MapValidator.validate(_map(), MODES).size(), 0)


func test_id_rules() -> void:
	var m := _map()
	m["id"] = "Bad Id"
	assert_true(_has(m, "error", "id"))
	m["id"] = ""
	assert_true(_has(m, "error", "id"))


func test_grid_range() -> void:
	var m := _map()
	m["grid"] = {"w": 5, "h": 40}
	assert_true(_has(m, "error", "width"))
	m["grid"] = {"w": 17, "h": 40}
	assert_true(_has(m, "error", "width"))
	m["grid"] = {"w": 10, "h": 19}
	assert_true(_has(m, "error", "height"))
	m["grid"] = {"w": 10, "h": 61}
	assert_true(_has(m, "error", "height"))
	m["grid"] = {"w": 6, "h": 20}
	m["lines"] = {"finish": 10, "laser": null}
	m["spawns"] = [{"x": 3, "y": 18}]
	assert_false(MapValidator.has_errors(MapValidator.validate(m, MODES)))


func test_platform_rules() -> void:
	var m := _map()
	m["platform"] = []
	assert_true(_has(m, "error", "platform is empty"))
	m = _map()
	m["platform"].append({"x": 10, "y": 0, "type": "solid"})
	assert_true(_has(m, "error", "outside"))
	m = _map()
	m["platform"].append({"x": 3, "y": 0, "type": "solid"})
	assert_true(_has(m, "error", "duplicate"))
	m = _map()
	m["platform"].append({"x": 0, "y": 0, "type": "lava"})
	assert_true(_has(m, "error", "unknown type"))


func test_required_lines_per_mode() -> void:
	var m := _map()
	m["lines"] = {"finish": null, "laser": null}
	assert_true(_has(m, "error", "needs a finish"))
	m["modes"] = ["puzzle"]
	assert_true(_has(m, "error", "needs a laser"))
	m["lines"] = {"finish": null, "laser": 10}
	assert_false(MapValidator.has_errors(MapValidator.validate(m, MODES)))


func test_unknown_mode_is_warning() -> void:
	var m := _map()
	m["modes"] = ["race", "nope"]
	assert_true(_has(m, "warning", "unknown mode"))
	m["modes"] = []
	assert_true(_has(m, "error", "no modes"))


func test_line_above_platform() -> void:
	var m := _map()
	m["lines"] = {"finish": 0, "laser": null}
	assert_true(_has(m, "error", "above the highest"))
	m["lines"] = {"finish": 45, "laser": null}
	assert_true(_has(m, "error", "inside the grid"))


func test_coop_spawns() -> void:
	var m := _map()
	m["modes"] = ["coop"]
	assert_true(_has(m, "error", "co-op needs"))
	m["spawns"] = [{"x": 2, "y": 38}, {"x": 7, "y": 38}]
	assert_false(MapValidator.has_errors(MapValidator.validate(m, MODES)))
	assert_true(_has(m, "warning", "3 spawns"))
	m["spawns"].append({"x": 5, "y": 38})
	assert_eq(MapValidator.validate(m, MODES).size(), 0)


func test_spawn_rules() -> void:
	var m := _map()
	m["spawns"] = [{"x": 20, "y": 38}]
	assert_true(_has(m, "error", "outside the grid"))
	m["spawns"] = [{"x": 5, "y": 15}]
	assert_true(_has(m, "error", "above the finish"))


func test_pivot_rules() -> void:
	var m := _map()
	m["platform"] = [{"x": 4, "y": 0, "type": "pivot"}, {"x": 4, "y": 1, "type": "solid"}]
	assert_eq(MapValidator.validate(m, MODES).size(), 0)
	m["platform"] = [{"x": 4, "y": 0, "type": "pivot"}, {"x": 5, "y": 1, "type": "solid"}]
	assert_true(_has(m, "error", "directly above"))
	m["platform"] = [{"x": 3, "y": 0, "type": "pivot"}, {"x": 3, "y": 1, "type": "solid"},
		{"x": 6, "y": 0, "type": "pivot"}, {"x": 6, "y": 1, "type": "solid"}]
	assert_true(_has(m, "error", "at most one pivot"))


func test_crumble_only_battle_royale() -> void:
	var m := _map()
	m["platform"].append({"x": 5, "y": 0, "type": "crumble"})
	assert_true(_has(m, "warning", "crumble"))
	assert_false(MapValidator.has_errors(MapValidator.validate(m, MODES)))
	m["modes"] = ["battle_royale"]
	assert_false(_has(m, "warning", "crumble"))


func test_difficulties_and_modifiers() -> void:
	var m := _map()
	m["difficulties"] = []
	assert_true(_has(m, "error", "no difficulties"))
	m["difficulties"] = ["insane"]
	assert_true(_has(m, "error", "unknown difficulty"))
	m = _map()
	m["modifiers"]["wind"] = 1.5
	assert_true(_has(m, "error", "wind"))


func test_name_and_background_warn() -> void:
	var m := _map()
	m["name"] = ""
	m["background"] = ""
	assert_true(_has(m, "warning", "no name"))
	assert_true(_has(m, "warning", "no background"))


func test_all_shipped_maps_validate() -> void:
	assert_gt(Registry.maps.size(), 10)
	for f: String in DirAccess.get_files_at("res://maps"):
		var d: Dictionary = Registry.load_json("res://maps".path_join(f))
		var errs: Array[Dictionary] = MapValidator.errors(MapValidator.validate(d))
		assert_eq(errs.size(), 0, "%s: %s" % [f, errs])
		assert_true(Registry.maps.has(d["id"]), "%s loaded by Registry" % f)
