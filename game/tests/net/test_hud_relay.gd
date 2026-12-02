extends GutTest
## Client side of the host's HUD relay: states survive the RPC encoding and feed the HUD accessors.


func test_mirror_mode_returns_cached_state() -> void:
	var m := HudMirrorMode.new()
	add_child_autofree(m)
	assert_eq(m.get_hud_state(0), {})
	var states: Dictionary = {0: {"lives": 2, "pieces_left": 11}, 1: {"score": 4, "laser_row": 7.0, "done": false}}
	m.cache = bytes_to_var(var_to_bytes(states))  # what the RPC does to the dictionary
	assert_eq(m.get_hud_state(0), {"lives": 2, "pieces_left": 11})
	assert_eq(m.get_hud_state(1).laser_row, 7.0)
	assert_eq(m.get_hud_state(5), {})
	assert_eq(HudFormat.rows(m.get_hud_state(0)).size(), HudFormat.rows({"lives": 2, "pieces_left": 11}).size())


func test_host_states_come_from_the_mode() -> void:
	var c := MatchContext.new()
	c.mode_id = "survival"
	c.player_ids = [0, 1]
	c.mode_values = {"lives": 3, "pieces": 10}
	var mode := SurvivalMode.new()
	add_child_autofree(mode)
	mode.setup(c)
	mode.on_piece_dropped(1, 0)
	var states: Dictionary = {}
	for id in c.player_ids:
		states[id] = mode.get_hud_state(id)
	assert_eq(states[0].lives, 3)
	assert_eq(states[1].lives, 2)
