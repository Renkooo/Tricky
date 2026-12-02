extends GutTest


func test_race_rows() -> void:
	var rows: Array[String] = HudFormat.rows({"time": 12.34, "height": 5.0, "finish": 12.0,
			"holding": true, "hold_left": 2.5})
	assert_eq(rows, ["Time: 12.3 s", "Height 5.0 / 12.0", "Hold the height! 2.5 s"] as Array[String])


func test_survival_and_puzzle_rows() -> void:
	assert_eq(HudFormat.rows({"lives": 2, "placed": 4, "target": 30}),
			["Lives: 2", "Placed 4 / 30"] as Array[String])
	var rows: Array[String] = HudFormat.rows({"lives": 3, "placed": 1, "target": 15, "score": 7,
			"laser": 4.2, "done": false})
	assert_true("Score: 7" in rows and "Laser 4.2" in rows)
	assert_eq(rows.size(), 4)


func test_unknown_key_is_generic() -> void:
	assert_eq(HudFormat.rows({"mana": 5}), ["mana: 5"] as Array[String])


func test_stats_text_skips_false_and_missing_time() -> void:
	assert_eq(HudFormat.stats_text({"time": -1.0, "reached": false, "height": 3.0}), "Height 3.0")
	assert_eq(HudFormat.stats_text({"placed": 5, "won": true}), "Placed 5, won")
