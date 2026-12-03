extends GutTest
## RemoteTowerView paints the platform with the shared TowerPlatform cell visuals.


func test_view_builds_painted_cells_and_drops_crumbled() -> void:
	var map: Dictionary = {"grid": {"w": 10, "h": 20}, "platform": [{"x": 0, "y": 0}, {"x": 1, "y": 0}, {"x": 2, "y": 0, "type": "crumble"}]}
	var v := RemoteTowerView.new()
	add_child_autofree(v)
	v.setup(1, map)
	assert_eq(v._art.get_child_count(), 3)
	assert_not_null((v._art.get_child(0) as Polygon2D).material)
	v.crumble_cell(2, 0)
	await get_tree().process_frame
	assert_eq(v._art.get_child_count(), 2)
