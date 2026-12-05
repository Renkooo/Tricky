extends Node
## Dev tool: screenshot of the lobby / online menu / main menu.
## `godot --path game --resolution 1920x1080 res://ui/dev/shot_lobby.tscn -- screen=lobby humans=3 bots=2 out=C:/x.png`
## screen = lobby | online | menu. The lobby is shown from the host's view with fake players.

var _o: Dictionary = {"screen": "lobby", "humans": 3, "bots": 2, "out": "user://shot.png", "skill": "medium"}
var _frames: int = 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv: PackedStringArray = arg.split("=", true, 1)
		if kv.size() == 2:
			_o[kv[0]] = kv[1]
	match str(_o.screen):
		"lobby":
			_show_lobby()
		"online":
			add_child(OnlineMenu.new())
		_:
			add_child((load("res://ui/main_menu/main_menu.tscn") as PackedScene).instantiate())


func _show_lobby() -> void:
	Net.host(7791)
	var st: LobbyState = Net.lobby.state
	for i in range(1, int(_o.humans)):
		st.add_player(i + 1, ["Ann", "Bob", "Cyril", "Dana", "Eve", "Fero", "Gita", "Hugo", "Ivo"][i - 1])
		st.set_ready(i + 1, i % 2 == 1)
	st.set_bots(int(_o.bots), str(_o.skill))
	add_child(LobbyScreen.new())
	Net.lobby.lobby_changed.emit()


func _process(_delta: float) -> void:
	_frames += 1
	if _frames == 12:
		get_viewport().get_texture().get_image().save_png(str(_o.out))
		Net.leave()
		get_tree().quit()
