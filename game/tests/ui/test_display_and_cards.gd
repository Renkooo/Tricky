extends GutTest
## #26: display mode setting (mapping, persistence, migration), result cards fit their column, action bar on screen.

var _saved_cfg: ConfigFile
var _saved_path: String


func before_each() -> void:
	_saved_cfg = Settings.config
	_saved_path = Settings.path
	Settings.config = ConfigFile.new()
	Settings.path = "user://test_display.cfg"


func after_each() -> void:
	DirAccess.remove_absolute(Settings.path)
	Settings.config = _saved_cfg
	Settings.path = _saved_path
	Settings.apply_video()
	Match.reset()


func test_mode_mapping() -> void:
	assert_eq(Settings.window_mode_of("windowed"), DisplayServer.WINDOW_MODE_WINDOWED)
	assert_eq(Settings.window_mode_of("fullscreen"), DisplayServer.WINDOW_MODE_FULLSCREEN)
	assert_eq(Settings.window_mode_of("exclusive"), DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
	assert_eq(Settings.window_mode_of("junk"), DisplayServer.WINDOW_MODE_WINDOWED)


func test_default_and_migration() -> void:
	assert_eq(Settings.display_mode(), "windowed")
	Settings.config.set_value("video", "fullscreen", true)
	assert_eq(Settings.display_mode(), "fullscreen", "old bool true -> borderless")
	Settings.config.set_value("video", "fullscreen", false)
	assert_eq(Settings.display_mode(), "windowed")
	Settings.config.set_value("video", "display_mode", "exclusive")
	assert_eq(Settings.display_mode(), "exclusive", "new key wins")


func test_persists() -> void:
	Settings.set_value("video", "display_mode", "exclusive")
	var cfg := ConfigFile.new()
	assert_eq(cfg.load(Settings.path), OK)
	assert_eq(cfg.get_value("video", "display_mode"), "exclusive")


func test_toggle_returns_to_last_fullscreen_mode() -> void:
	Settings.set_value("video", "display_mode", "exclusive")
	Settings.toggle_fullscreen()
	assert_eq(Settings.display_mode(), "windowed")
	Settings.toggle_fullscreen()
	assert_eq(Settings.display_mode(), "exclusive")


func _row(rank: int = 1, local: bool = false) -> Dictionary:
	return {"rank": rank, "name": "A very long player name indeed", "local": local, "pieces": 44, "height": 12.8,
			"cups_total": 12, "player_id": 0}


func test_card_never_exceeds_column() -> void:
	for col_w: int in range(150, 901, 50):
		var card := ResultsCard.new(_row(1, true), true)
		add_child_autofree(card)
		var w: float = ResultsCard.fit_width(col_w)
		card.size = Vector2(w, 0.0)
		assert_lte(w, col_w - ResultsCard.MARGIN + 0.01, "fit_width col %d" % col_w)
		assert_lte(card.size.x, col_w, "card width col %d" % col_w)
		assert_lte(card.get_combined_minimum_size().x, w + 0.01, "min width col %d" % col_w)


func test_name_label_visible() -> void:
	var card := ResultsCard.new(_row(2, false), false)
	add_child_autofree(card)
	card.size = Vector2(ResultsCard.fit_width(150), 0.0)
	await get_tree().process_frame
	var l: Label = card.find_child("NameLabel", true, false)
	assert_ne(l.text, "")
	assert_gt(l.size.x, 20.0, "name label has real width")
	assert_gt(l.get_theme_color("font_color").a, 0.5)


func test_action_bar_inside_viewport() -> void:
	var cfg: Dictionary = SoloSetupCfg.build_training("race", "race_meadow_narrow", "easy", 1, 3, "easy")
	assert_true(Match.configure(cfg))
	Match.start_match()
	for vp: Vector2 in [Vector2(1918, 1034), Vector2(1280, 720), Vector2(1440, 900), Vector2(2560, 1080)]:
		var host := Control.new()
		host.size = vp
		add_child_autofree(host)
		var res := Results.new()
		host.add_child(res)
		await get_tree().process_frame
		var bar: Control = res.find_child("ActionBar", true, false)
		assert_not_null(bar)
		var r := Rect2(host.global_position, vp)
		assert_true(r.encloses(Rect2(bar.global_position, bar.size)), "bar in %s" % vp)
