extends Node
## Dev tool: screenshot of the darkness overlay or the meteor fire in the sandbox, then quits.
## Run OFF-SCREEN (never visible): godot --path game --position -10000,-10000 --resolution 1280x720
##   res://assets/dev/shot_fx.tscn -- fx=darkness|meteor out=C:/path/shot.png [at=1.5]

var _o: Dictionary = {"fx": "darkness", "out": "user://fx.png", "at": 1.5}
var _t: float = 0.0
var _tower: Tower
var _started: bool = false


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv: PackedStringArray = arg.split("=", true, 1)
		if kv.size() == 2:
			_o[kv[0]] = kv[1]
	var map: Dictionary = Registry.maps["race_meadow_narrow"]
	_tower = (load("res://core/tower/tower.tscn") as PackedScene).instantiate()
	add_child(_tower)
	_tower.setup(0, map, RuleSet.from_dict(Registry.presets["medium"]))
	var cam := TowerCamera.new()
	add_child(cam)
	cam.track(_tower, float(map["grid"]["w"]) * Grid.CELL * 0.5, 0.0)


func _process(delta: float) -> void:
	_t += delta
	if not _started and _t > 0.5:
		_started = true
		var tower: Tower = _tower
		if str(_o.fx) == "darkness":
			var rt := SpellRuntime.new()
			tower.add_child(rt)
			rt.setup(tower)
			var entry: Dictionary = (Registry.spells["darkness"] as Dictionary).duplicate(true)
			rt.apply_spell(entry, {}, 1.0)
		else:
			tower.spawn_meteor(4.0)
	if _t < float(_o.at):
		return
	var img: Image = get_viewport().get_texture().get_image()
	var err: Error = img.save_png(str(_o.out))
	print("saved ", _o.out, " ", img.get_size(), " err=", err)
	get_tree().quit(0 if err == OK else 1)
