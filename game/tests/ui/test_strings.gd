extends GutTest
## Every translation key used by ui/ code or mode.json exists in strings.csv.

var _csv_keys: Dictionary = {}


func before_all() -> void:
	var f := FileAccess.open("res://ui/strings.csv", FileAccess.READ)
	f.get_csv_line()  # header
	while not f.eof_reached():
		var row: PackedStringArray = f.get_csv_line()
		if row.size() >= 2 and not row[0].is_empty():
			_csv_keys[row[0]] = row[1]


func _gd_files(dir: String) -> Array[String]:
	var out: Array[String] = []
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_gd_files(dir.path_join(d)))
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	return out


func test_all_used_keys_exist() -> void:
	var rx := RegEx.create_from_string('(?:\\btr|TranslationServer\\.translate)\\("([A-Z0-9_]+)"\\)|"((?:STAT|FLAG|MODE|DIFF|OPT)_[A-Z0-9_]+)"')
	var n := 0
	for path in _gd_files("res://ui"):
		for m in rx.search_all(FileAccess.get_file_as_string(path)):
			var key: String = m.get_string(1) if not m.get_string(1).is_empty() else m.get_string(2)
			n += 1
			assert_true(_csv_keys.has(key), "%s: missing key %s" % [path, key])
	assert_gt(n, 50, "scan found the keys")


func test_mode_name_keys_exist() -> void:
	for id: String in Registry.modes:
		assert_true(_csv_keys.has(Registry.modes[id]["name_key"]), "mode %s" % id)


func test_action_keys_exist() -> void:
	for a: String in Settings.DEFAULT_KEYS:
		assert_true(_csv_keys.has("ACTION_" + a.to_upper()), a)


func test_translation_resolves() -> void:
	assert_eq(tr("MENU_QUIT"), "Quit")
	assert_eq(HudFormat.mode_name("coop"), "Co-op")
