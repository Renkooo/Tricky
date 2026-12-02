extends GutTest

const TEST_PORT := 47777


func after_all() -> void:
	Net.leave()
	Match.reset()


func test_sorted_ips_tailscale_first_and_filtered() -> void:
	var got: Array[String] = LobbyFormat.sorted_ips(PackedStringArray(
			["fe80::1", "127.0.0.1", "192.168.1.5", "169.254.3.3", "100.101.2.3", "10.0.0.2", "bad.1.2.3"]))
	assert_eq(got, ["100.101.2.3", "192.168.1.5", "10.0.0.2"] as Array[String])


func test_slot_row_tags() -> void:
	var host := {"peer_id": 1, "name": "Ann", "ready": true, "is_bot": false}
	var cl := {"peer_id": 5, "name": "Bob", "ready": false, "is_bot": false}
	assert_eq(LobbyFormat.slot_row(0, host, 5), "1. Ann (host)   [READY]")
	assert_eq(LobbyFormat.slot_row(1, cl, 5), "2. Bob (you)   [not ready]")
	assert_eq(LobbyFormat.slot_row(2, {}, 5), "3. (empty)")


func test_settings_dict() -> void:
	var d: Dictionary = LobbyFormat.settings("race", Match.RANDOM_MAP, "easy", 99)
	assert_eq(d["rounds"], LobbyState.MAX_ROUNDS)
	assert_eq(d["mode_id"], "race")


func test_match_options_roundtrip() -> void:
	var o := MatchOptions.new()
	add_child_autofree(o)
	var want: Dictionary = LobbyFormat.settings("survival", Match.RANDOM_MAP, "hard", 5)
	o.show_settings(want)
	assert_eq(o.settings(), want)


func test_host_spell_options_roundtrip() -> void:
	var o := MatchOptions.new()
	add_child_autofree(o)
	var want: Dictionary = LobbyFormat.settings("race", Match.RANDOM_MAP, "medium", 3,
			false, ["ice", "wind"] as Array[String])
	o.show_settings(want)
	assert_eq(o.settings(), want)
	var i: int = o._spell_ids.find("wind")
	o._toggle_spell(i)
	assert_false("wind" in o.settings().disabled_spells)


func test_screens_instantiate_while_hosting() -> void:
	var online := OnlineMenu.new()
	add_child_autofree(online)
	assert_eq(Net.host(TEST_PORT), OK)
	var lobby := LobbyScreen.new()
	add_child_autofree(lobby)
	await wait_process_frames(2)
	assert_true(lobby._start.visible)
	assert_string_contains(lobby._rows[0].text, "(host)")
	Net.leave()
	await wait_process_frames(1)
	assert_string_contains(lobby._rows[0].text, "(empty)")
