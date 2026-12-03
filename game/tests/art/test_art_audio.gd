extends GutTest
## M9: procedural backgrounds (json + view), map background ids, Audio autoload, every sfx id used in code has a file.

const BGS: Array[String] = ["meadow_hill", "mountain_lake", "forest_shrine", "storm_cliff"]
const SCAN_DIRS: Array[String] = ["res://assets/audio/", "res://modes/match_scene/", "res://assets/effects/", "res://ui/"]


func test_background_json_valid() -> void:
	for id in BGS:
		var d: Dictionary = BackgroundView.load_data(id)
		assert_eq(d.get("id"), id)
		assert_true(d.has("sky") and d.has("layers") and d.has("ambient"), id)
		assert_gt((d.layers as Array).size(), 2, id)
		assert_true(Audio.has_music(StringName(d.get("music", ""))), "%s music" % id)


func test_every_map_background_resolves() -> void:
	for map_id in Registry.maps:
		var bg: String = String(Registry.maps[map_id].get("background", ""))
		assert_true(bg in BGS, "map %s background '%s'" % [map_id, bg])
		assert_eq(BackgroundView.resolve(bg), bg)
	assert_eq(BackgroundView.resolve("nope"), BackgroundView.FALLBACK)


func test_view_builds_for_each_background() -> void:
	for id in BGS:
		var v := BackgroundView.new()
		add_child_autofree(v)
		v.setup(id)
		assert_gt(v.get_child_count(), 4, id)  # sky + layers + ambient


func test_audio_unknown_ids_are_noops() -> void:
	var before: StringName = Audio.current_music
	Audio.play_sfx(&"definitely_not_a_sound")
	Audio.play_music(&"definitely_not_music")
	assert_eq(Audio.current_music, before)
	assert_false(Audio.has_sfx(&"definitely_not_a_sound"))


func test_music_switch_sets_current() -> void:
	Audio.play_music(&"music_meadow")
	assert_eq(Audio.current_music, &"music_meadow")
	Audio.play_music(Audio.MENU_MUSIC)


func test_every_listed_and_used_sfx_exists() -> void:
	for id in MatchAudio.SFX_IDS:
		assert_true(Audio.has_sfx(id), "listed sfx %s" % id)
	var re := RegEx.create_from_string("play_sfx\\(&\"(\\w+)\"")
	for dir in SCAN_DIRS:
		for path in _gd_files(dir):
			for m in re.search_all(FileAccess.get_file_as_string(path)):
				assert_true(Audio.has_sfx(StringName(m.get_string(1))), "%s uses missing sfx %s" % [path, m.get_string(1)])


func _gd_files(dir: String) -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir + f)
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_gd_files(dir + d + "/"))
	return out


func test_effects_run_and_free_themselves() -> void:
	var fx: EffectsDirector = add_child_autofree(EffectsDirector.new())
	fx.dust(Vector2(10, 10))
	fx.poof(Vector2(20, 20))
	var tower := Node2D.new()
	add_child_autofree(tower)
	fx.confetti({0: tower}, [0] as Array[int])
	assert_eq(fx.get_child_count(), 4)  # dust, poof (2 bursts), confetti
