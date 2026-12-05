extends Node
## Dev tool: `godot --path game --resolution 1920x1080 res://modes/match_scene/dev/shot_match.tscn -- mode=race bots=9 secs=6 out=C:/path/shot.png`
## Starts a match with bots, waits `secs` of play and saves the main viewport as a PNG, then quits.

var _o: Dictionary = {"mode": "race", "bots": 9, "secs": 6.0, "out": "user://shot.png", "skill": "medium"}
var _t: float = 0.0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv: PackedStringArray = arg.split("=", true, 1)
		if kv.size() == 2:
			_o[kv[0]] = kv[1]
	var cfg: Dictionary = SoloSetupCfg.build_training(str(_o.mode), "random", "medium", 1, int(_o.bots), str(_o.skill))
	if not Match.configure(cfg):
		get_tree().quit(1)
		return
	add_child((load("res://modes/match_scene/match_scene.tscn") as PackedScene).instantiate())
	Match.start_match()


func _process(delta: float) -> void:
	_t += delta
	if _t < float(_o.secs):
		return
	var img: Image = get_viewport().get_texture().get_image()
	var err: Error = img.save_png(str(_o.out))
	print("saved ", _o.out, " ", img.get_size(), " err=", err)
	get_tree().quit(0 if err == OK else 1)
