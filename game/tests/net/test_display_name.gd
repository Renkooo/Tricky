extends GutTest
## Steam persona name is the local player's name everywhere (issue #30).

var _saved_chosen: String


func before_each() -> void:
	_saved_chosen = Net.player_name
	Net.set_player_name("Rene")


func after_each() -> void:
	Net.persona_override = ""
	Net.set_player_name(_saved_chosen)


func test_steam_name_used_in_solo_and_training_cfg() -> void:
	Net.persona_override = "SteamGuy"
	assert_eq(Net.display_name(), "SteamGuy")
	var solo: Dictionary = SoloSetupCfg.build("race", "random", "easy", 1)
	assert_eq(solo["players"][0]["name"], "SteamGuy")
	var tr_cfg: Dictionary = SoloSetupCfg.build_training("race", "random", "easy", 1, 2, "easy")
	assert_eq(tr_cfg["players"][0]["name"], "SteamGuy")


func test_set_player_name_does_not_beat_steam() -> void:
	Net.persona_override = "SteamGuy"
	Net.set_player_name("Other")
	assert_eq(Net.player_name, "SteamGuy")
	assert_eq(Net.peer_name(Net.my_id()), "SteamGuy")


func test_empty_persona_uses_settings_name() -> void:
	Net.persona_override = ""
	Net.set_player_name("Rene")
	assert_eq(Net.display_name(), "Rene")
	assert_eq(SoloSetupCfg.local_player()["name"], "Rene")
