extends GutTest
## Code-built overlays must size themselves (M8 bug: Settings rendered at size 0), the global theme is
## active, and the lives hearts follow the lives value.


func _full_parent(size_px: Vector2 = Vector2(1280, 720)) -> Control:
	var parent := Control.new()
	parent.size = size_px
	add_child_autofree(parent)
	return parent


func test_settings_screen_fills_its_parent_and_tabs_have_size() -> void:
	var parent: Control = _full_parent()
	var s := SettingsScreen.new()
	parent.add_child(s)
	await wait_process_frames(3)
	assert_eq(s.size, parent.size)
	assert_gt(s.tabs.size.x, 400.0)
	assert_gt(s.tabs.size.y, 200.0)
	for i in s.tabs.get_tab_count():
		var tab: Control = s.tabs.get_tab_control(i)
		s.tabs.current_tab = i
		await wait_process_frames(1)
		assert_gt(tab.size.x, 100.0, "tab %d" % i)
		assert_gt(tab.size.y, 100.0, "tab %d" % i)


func test_other_code_built_screens_fill_their_parent() -> void:
	var parent: Control = _full_parent()
	for screen: Control in [SoloSetup.new(), OnlineMenu.new(), PauseOverlay.new(), ScreenFrame.new("x")]:
		parent.add_child(screen)
		screen.visible = true
		await wait_process_frames(2)
		assert_eq(screen.size, parent.size, screen.get_class())


func test_global_theme_is_set() -> void:
	assert_not_null(ThemeDB.get_project_theme())
	assert_gte(ThemeDB.get_project_theme().default_font_size, 30)


func test_hearts_show_lives_and_loss() -> void:
	var h := HeartsView.new()
	add_child_autofree(h)
	h.set_lives(3)
	assert_eq(h.hearts_alive(), 3)
	assert_eq(h.max_lives, 3)
	h.set_lives(2)
	assert_eq(h.hearts_alive(), 2)
	assert_eq(h.max_lives, 3, "lost hearts stay as grey outlines")
	assert_true(h._lost_at.has(2), "the lost heart pops")
	await wait_seconds(HeartsView.POP_S + 0.2)
	assert_true(h._lost_at.is_empty())
	h.set_lives(-1)
	assert_eq(h.hearts_alive(), 0)
