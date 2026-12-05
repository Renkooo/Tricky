extends Node
## Dev tool: screenshot of a match with the spell HUD filled in.
## `godot --path game --resolution 1920x1080 res://ui/dev/shot_spells.tscn -- mode=race bots=3 secs=8 light=glue dark=wind out=C:/x.png`
## Gives the local player the two spells shortly before the shot (so the pickup pulse is visible) and fakes casts for the feed.

var _o: Dictionary = {"mode": "race", "bots": 3, "secs": 8.0, "out": "user://shot.png", "skill": "medium",
		"light": "glue", "dark": "wind", "pulse": 0.25}
var _t: float = 0.0
var _scene: Node
var _given: bool = false
var _fed: bool = false


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv: PackedStringArray = arg.split("=", true, 1)
		if kv.size() == 2:
			_o[kv[0]] = kv[1]
	var cfg: Dictionary = SoloSetupCfg.build_training(str(_o.mode), "random", "medium", 1, int(_o.bots), str(_o.skill))
	if not Match.configure(cfg):
		get_tree().quit(1)
		return
	_scene = (load("res://modes/match_scene/match_scene.tscn") as PackedScene).instantiate()
	add_child(_scene)
	Match.start_match()


func _process(delta: float) -> void:
	_t += delta
	var secs: float = float(_o.secs)
	if not _given and _t > secs - float(_o.pulse):
		_given = true
		var sp: SpellSystem = (_scene as MatchScene).spells
		if sp != null:
			var who: Array = sp.inventory.keys() if str(_o.get("all", "0")) == "1" else [Match.local_player_id]
			for pid: int in who:
				sp.inventory[pid] = {"light": str(_o.light), "dark": str(_o.dark)}
			sp.inventory_changed.emit()
	if not _fed and _t > secs - 1.5:
		_fed = true
		var sync: MatchSync = Net.match_sync
		for c: Array in [[1, "curse"], [1, "curse"], [2, "lightning"], [Match.local_player_id, "anchor"]]:
			sync.spell_applied.emit(c[1], 0, {"caster": c[0]}, 1.0)
	if _t < secs:
		return
	var img: Image = get_viewport().get_texture().get_image()
	var err: Error = img.save_png(str(_o.out))
	print("saved ", _o.out, " ", img.get_size(), " err=", err)
	get_tree().quit(0 if err == OK else 1)
