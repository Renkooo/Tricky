extends Node2D
## Dev preview: all characters cycling through their states, all skins x materials.
## Run: godot --path game res://assets/dev/cosmetics_gallery.tscn [-- --shot=/path/out.png]

const STATES: Array[StringName] = [&"idle", &"cast", &"react", &"action", &"win", &"lose"]

var _chars: Array[CharacterView] = []
var _t: float = 0.0
var _shot: String = ""


func _ready() -> void:
	scale = Vector2.ONE * 1.5  # layout is authored for 1280x720; the project viewport is 1920x1080
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			_shot = a.trim_prefix("--shot=")
	var cols: Array[Color] = Cosmetics.colors()
	var chars: Array[Dictionary] = Cosmetics.characters()
	for i in chars.size():
		var c: CharacterView = Cosmetics.make_character(chars[i].id, cols[i])
		c.position = Vector2(120 + i * 205, 300)
		c.scale = Vector2.ONE * 1.6
		add_child(c)
		_chars.append(c)
		_label(str(chars[i].name), Vector2(60 + i * 205, 316), 18)
	var mats: Array = Cosmetics.MATERIAL_INDEX.keys()
	var skins: Array[Dictionary] = Cosmetics.skins()
	var piece_cols: Array[Color] = [Color(0.93, 0.78, 0.45), Color(0.55, 0.78, 0.95), Color(0.9, 0.5, 0.45)]
	for m in mats.size():
		_label(mats[m], Vector2(250 + m * 160, 360), 16)
	for s in skins.size():
		_label(str(skins[s].name), Vector2(40, 392 + s * 50), 16)
		for m in mats.size():
			for k in 2:  # two cells side by side, two piece colours
				var r := ColorRect.new()
				r.color = piece_cols[(s + k) % piece_cols.size()]
				r.size = Vector2(64, 32)
				r.position = Vector2(250 + m * 160 + k * 66, 388 + s * 50)
				r.material = Cosmetics.skin_material(skins[s].id, cols[s], mats[m])
				add_child(r)


func _label(text: String, pos: Vector2, size: int) -> void:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(0.25, 0.18, 0.14))
	add_child(l)


func _draw() -> void:
	var top := Color(0.99, 0.93, 0.8)
	var bottom := Color(0.82, 0.9, 0.86)
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(1280, 0), Vector2(1280, 720), Vector2(0, 720)]),
			PackedColorArray([top, top, bottom, bottom]))
	draw_rect(Rect2(0, 300, 1280, 6), Color(0.55, 0.42, 0.3, 0.5))


func _process(delta: float) -> void:
	_t += delta
	for i in _chars.size():
		var idx: int = int(_t / 1.6 + i) % STATES.size()
		if _chars[i].state != STATES[idx] and (STATES[idx] == &"idle" or _t - _chars[i].get_meta("last", -9.0) > 1.4):
			_chars[i].set_meta("last", _t)
			_chars[i].play(STATES[idx])
	if _shot != "" and _t > 2.0:
		get_viewport().get_texture().get_image().save_png(_shot)
		get_tree().quit()
