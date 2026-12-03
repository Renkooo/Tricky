extends GutTest

const TMP_ID: String = "zz_test_map_lib"
var lib: MapLibrary


func before_each() -> void:
	lib = MapLibrary.new()
	lib.save_dir_override = lib.user_dir  # never write to res:// in tests


func after_each() -> void:
	for id: String in [TMP_ID, TMP_ID + "_2"]:
		var p: String = lib.user_dir.path_join(id + ".json")
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	Registry.reload()


func test_list_marks_editable() -> void:
	var items: Array[Dictionary] = lib.list()
	assert_gt(items.size(), 10)
	var race: Dictionary = items.filter(func(i: Dictionary) -> bool: return i["id"] == "race_meadow_narrow")[0]
	assert_eq(race["editable"], OS.has_feature("editor"))


func test_save_makes_map_available_then_delete() -> void:
	var m := EditorMap.new_default()
	m.set_id(TMP_ID)
	assert_eq(lib.save(m), OK)
	assert_false(m.dirty)
	assert_true(Registry.maps.has(TMP_ID))
	var path: String = lib.user_dir.path_join(TMP_ID + ".json")
	assert_true(lib.list().any(func(i: Dictionary) -> bool: return i["id"] == TMP_ID and i["editable"]))
	assert_eq(lib.load_map(path).to_dict(), m.to_dict())
	assert_eq(lib.duplicate(path, TMP_ID + "_2"), TMP_ID + "_2")
	assert_true(Registry.maps.has(TMP_ID + "_2"))
	assert_true(lib.delete(path))
	assert_false(Registry.maps.has(TMP_ID))


func test_save_rejects_bad_id() -> void:
	var m := EditorMap.new_default()
	m.set_id("Bad Id")
	assert_eq(lib.save(m), ERR_INVALID_PARAMETER)


func test_invalid_map_is_skipped_by_registry() -> void:
	var m := EditorMap.new_default()
	m.set_id(TMP_ID)
	m.set_line("finish", 0)  # finish not above the platform -> error
	assert_eq(lib.save(m), OK)
	assert_false(Registry.maps.has(TMP_ID))


func test_delete_refuses_read_only() -> void:
	if OS.has_feature("editor"):
		pass_test("res:// is editable in editor runs")
		return
	assert_false(lib.delete("res://maps/race_meadow_narrow.json"))
