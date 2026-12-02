extends GutTest


func test_race_rows() -> void:
	var rows: Array[String] = HudFormat.rows({"time": 12.34, "height": 5.0, "finish": 12.0,
			"holding": true, "hold_left": 2.5})
	assert_eq(rows, ["Time: 12.3 s", "Height 5.0 / 12.0", "Hold the height! 2.5 s"] as Array[String])


func test_survival_and_puzzle_rows() -> void:
	assert_eq(HudFormat.rows({"lives": 2, "pieces_left": 12}),
			["Lives: 2", "Pieces left: 12"] as Array[String])
	var rows: Array[String] = HudFormat.rows({"score": 7, "laser_row": 4.0, "done": false})
	assert_eq(rows, ["Score: 7", "Laser 4.0"] as Array[String])


func test_unknown_key_is_generic() -> void:
	assert_eq(HudFormat.rows({"mana": 5}), ["mana: 5"] as Array[String])


func test_stats_text_skips_false_and_missing_time() -> void:
	assert_eq(HudFormat.stats_text({"time": -1.0, "reached": false, "height": 3.0}), "Height 3.0")
	assert_eq(HudFormat.stats_text({"placed": 5, "won": true}), "Placed 5, won")
