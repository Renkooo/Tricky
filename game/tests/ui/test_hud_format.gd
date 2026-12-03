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


func test_mode_names_and_spell_filter() -> void:
	assert_eq(HudFormat.mode_name("battle_royale"), "Battle Royale")
	assert_eq(HudFormat.mode_name("coop"), "Co-op")
	assert_eq(HudFormat.listed_spells(["sab_wheel", "wind", "ivy"]), ["ivy", "wind"] as Array[String])


func test_mode_hud_texts() -> void:
	var s := {"points": 3, "selected_item": "Wheel", "item_cost": 2, "last_received": {"from": 1, "item": "Wheel"}}
	assert_eq(HudFormat.sabotage_text(s), "Points: 3 · [Wheel] 2 pt (J cycle, K send)")
	assert_eq(HudFormat.received_text(s, func(_i: int) -> String: return "Bob"), "Bob sent you a Wheel!")
	assert_eq(HudFormat.rows(s).size(), 0)
	assert_eq(HudFormat.royale_rows({"next_crumble_s": 12.0, "next_lowest_s": -1.0}), ["Crumble in 12 s"] as Array[String])
	var c := {"chaos_next": "meteor", "chaos_countdown": 2.2, "chaos_active": ["wind", "low_gravity"]}
	assert_eq(HudFormat.chaos_banner(c), "⚠ METEOR in 3…")
	assert_eq(HudFormat.chaos_chips(c), "[Wind] [Low Gravity]")
	assert_eq(HudFormat.event_name("x", {"events": [{"id": "x", "name": "Ex"}]}), "Ex")


func test_coop_team_rows_readable() -> void:
	var rows: Array[String] = HudFormat.rows({"team": 1, "teammates": [0, 3]})
	assert_eq(rows, ["Team 2", "With: Player 1, Player 4"] as Array[String])
