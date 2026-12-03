class_name BackgroundView
extends Control
## Layered parallax background of a map (docs/06 §3), drawn procedurally from `art/backgrounds/<id>/background.json`
## (sky shader + silhouette bands + BackgroundAmbient). If `sky.png / far.png / mid.png / near.png` exist in that
## folder they replace the matching procedural layer (painted art swap path). Visual only; put it in a back CanvasLayer.

const DIR := "res://assets/art/backgrounds/"
const FALLBACK := "meadow_hill"
const ALIASES: Dictionary = {}  ## map background id -> folder id, for ids that have no folder of their own
const _SKY: Shader = preload("res://assets/shaders/bg_sky.gdshader")
const _LAYER: Shader = preload("res://assets/shaders/bg_layer.gdshader")
const _KINDS: Dictionary = {"hills": 0, "peaks": 1, "trees": 2, "water": 3}
const _PNG_LAYERS: Array[String] = ["sky", "far", "mid", "near"]

var id: String = ""
var data: Dictionary = {}
var _layers: Array[Dictionary] = []  # {node, parallax, base}
var _cam_origin: Vector2 = Vector2.INF


## Resolved folder id (alias, unknown -> FALLBACK).
static func resolve(bg_id: String) -> String:
	var r: String = String(ALIASES.get(bg_id, bg_id))
	return r if FileAccess.file_exists(DIR + r + "/background.json") else FALLBACK


static func load_data(bg_id: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + resolve(bg_id) + "/background.json"))
	return parsed if parsed is Dictionary else {}


## Music id of a background (for Audio.play_music).
static func music_of(bg_id: String) -> StringName:
	return StringName(String(load_data(bg_id).get("music", "")))


func setup(bg_id: String) -> void:
	for c in get_children():
		c.queue_free()
	_layers.clear()
	_cam_origin = Vector2.INF
	id = resolve(bg_id)
	data = load_data(id)
	size = get_viewport_rect().size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add_sky(data.get("sky", {}))
	for l: Dictionary in data.get("layers", []):
		_add_layer(l)
	var amb := BackgroundAmbient.new()
	amb.setup(data.get("ambient", {}))
	add_child(amb)


func _process(_delta: float) -> void:
	size = get_viewport_rect().size  # a CanvasLayer parent does not resize Controls
	var cam: Camera2D = get_viewport().get_camera_2d()
	if cam == null or _layers.is_empty():
		return
	var pos: Vector2 = cam.get_screen_center_position()
	if _cam_origin == Vector2.INF:
		_cam_origin = pos
	var d: Vector2 = pos - _cam_origin
	for l in _layers:
		var p: float = l.parallax
		var node: CanvasItem = l.node
		if node.material is ShaderMaterial:
			var m := node.material as ShaderMaterial
			m.set_shader_parameter("shift_x", d.x * p * 0.002)
			m.set_shader_parameter("shift_y", clampf(-d.y * p / 1080.0, 0.0, 0.3))
			m.set_shader_parameter("aspect", maxf(size.x, 1.0) / maxf(size.y, 1.0))


func _add_sky(s: Dictionary) -> void:
	var png: Texture2D = _png("sky")
	if png != null:
		_add_texture(png, 0.0)
		return
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	var m := ShaderMaterial.new()
	m.shader = _SKY
	m.set_shader_parameter("top", Color(s.get("top", "#9ed0e6")))
	m.set_shader_parameter("bottom", Color(s.get("bottom", "#f6ecc9")))
	m.set_shader_parameter("glow_color", Color(s.get("glow", "#fff0b8")))
	var gp: Array = s.get("glow_pos", [0.7, 0.2])
	m.set_shader_parameter("glow_pos", Vector2(float(gp[0]), float(gp[1])))
	m.set_shader_parameter("glow_size", float(s.get("glow_size", 0.3)))
	m.set_shader_parameter("glow_strength", float(s.get("glow_strength", 0.4)))
	m.set_shader_parameter("stars", float(s.get("stars", 0.0)))
	r.material = m
	add_child(r)


func _add_layer(l: Dictionary) -> void:
	var png: Texture2D = _png(String(l.get("name", "")))
	if png != null:
		_add_texture(png, float(l.get("parallax", 0.0)))
		return
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	var m := ShaderMaterial.new()
	m.shader = _LAYER
	m.set_shader_parameter("col_top", Color(l.get("top", "#88aa77")))
	m.set_shader_parameter("col_bottom", Color(l.get("bottom", "#779966")))
	var h := Color(l.get("haze", "#ffffff"))
	h.a = float(l.get("haze_alpha", 0.0))
	m.set_shader_parameter("haze", h)
	for k: String in ["base", "amp", "freq", "seed", "spike", "teeth"]:
		if l.has(k):
			m.set_shader_parameter(k, float(l[k]))
	m.set_shader_parameter("kind", int(_KINDS.get(String(l.get("kind", "hills")), 0)))
	r.material = m
	add_child(r)
	_layers.append({"node": r, "parallax": float(l.get("parallax", 0.02))})


func _add_texture(tex: Texture2D, parallax: float) -> void:
	var t := TextureRect.new()
	t.texture = tex
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(t)
	_layers.append({"node": t, "parallax": parallax})


## `<id>/<name>.png` when the name is one of sky / far / mid / near and the file exists.
func _png(layer_name: String) -> Texture2D:
	if layer_name in _PNG_LAYERS and ResourceLoader.exists("%s%s/%s.png" % [DIR, id, layer_name]):
		return load("%s%s/%s.png" % [DIR, id, layer_name]) as Texture2D
	return null
