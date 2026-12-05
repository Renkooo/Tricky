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
	assert_eq(lobby._rows.size(), 0, "no placeholder rows offline")


func test_online_menu_shows_both_sections() -> void:
	var online := OnlineMenu.new()
	add_child_autofree(online)
	assert_true(online._lan.is_visible_in_tree())
	assert_eq(online._host_btn.disabled, not Net.get_steam_unavailable_reason().is_empty())


func test_lobby_shows_only_present_players_and_bot_buttons() -> void:
	assert_eq(Net.host(TEST_PORT), OK)
	var lobby := LobbyScreen.new()
	add_child_autofree(lobby)
	await wait_process_frames(2)
	assert_eq(lobby._rows.size(), 1)
	lobby._add_bot.pressed.emit()
	lobby._add_bot.pressed.emit()
	assert_eq(lobby._rows.size(), 3)
	assert_eq(lobby._bot_count(), 2)
	lobby._rows[2].remove_requested.emit()
	assert_eq(lobby._rows.size(), 2)
	for i in 12:
		lobby._add_bot.pressed.emit()
	assert_eq(lobby._rows.size(), LobbyState.MAX_SLOTS)
	assert_true(lobby._add_bot.disabled)
	Net.leave()


func test_manual_steam_join_rejects_noncanonical_lobby_id() -> void:
	var online := OnlineMenu.new()
	add_child_autofree(online)
	online._steam_id.text = "123example"
	online._steam_id.text_submitted.emit(online._steam_id.text)
	assert_eq(online._status.text, tr("ONLINE_ERR_STEAM_ID"))
	assert_false(online._cancel.visible)


func test_steam_invite_does_not_replace_an_active_lobby() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	add_child_autofree(main)
	assert_eq(Net.host(TEST_PORT), OK)
	main.show_lobby()
	var lobby: Node = main.screen
	Net.steam_join_requested.emit(123)
	assert_eq(main.screen, lobby)
	assert_true(Net.is_host())
	Net.leave()
	await wait_process_frames(1)
