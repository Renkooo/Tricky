class_name BackgroundAmbient
extends Control
## Slow ambient motion drawn over a BackgroundView's layers: clouds, leaves / petals, fireflies, mist, rain + lightning flashes.
## Config = background.json "ambient": {kind: {count, color, alpha, speed}}. Everything lives in 0..1 screen space.

var _cfg: Dictionary = {}
var _items: Dictionary = {}  # kind -> Array[Dictionary] {p: Vector2, r: float, ph: float, s: float}
var _t: float = 0.0
var _flash: float = 0.0
var _next_flash: float = 4.0
var _rng := RandomNumberGenerator.new()


func setup(cfg: Dictionary) -> void:
	_cfg = cfg
	_rng.seed = 7
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for kind: String in cfg:
		var arr: Array[Dictionary] = []
		for i in int(cfg[kind].get("count", 0)):
			arr.append({"p": Vector2(_rng.randf(), _rng.randf()), "r": _rng.randf_range(0.6, 1.4),
					"ph": _rng.randf() * TAU, "s": _rng.randf_range(0.7, 1.3)})
		_items[kind] = arr


func _process(delta: float) -> void:
	_t += delta
	_flash = maxf(_flash - delta * 2.5, 0.0)
	if _cfg.has("lightning"):
		_next_flash -= delta
		if _next_flash <= 0.0:
			_flash = 0.5
			_next_flash = _rng.randf_range(5.0, 11.0)
	queue_redraw()


func _draw() -> void:
	var sz: Vector2 = size
	for kind: String in _items:
		var c: Dictionary = _cfg[kind]
		var col := Color(c.get("color", "#ffffff"))
		var speed: float = float(c.get("speed", 10.0)) / maxf(sz.x, 1.0)  # fraction of the screen per second
		for it: Dictionary in _items[kind]:
			var p: Vector2 = it.p
			match kind:
				"clouds":
					_cloud(sz, p, it, col, float(c.get("alpha", 0.4)), speed)
				"mist":
					var x: float = fposmod(p.x + _t * speed * it.s, 1.4) - 0.2
					draw_set_transform(Vector2(x, 0.62 + 0.2 * p.y) * sz, 0.0, Vector2(5.0, 1.0))
					for k in 4:  # stacked rings = soft edge
						draw_circle(Vector2.ZERO, (60.0 - k * 11.0) * it.r, Color(col, float(c.get("alpha", 0.15)) * 0.4))
					draw_set_transform(Vector2.ZERO)
				"leaves":
					var x2: float = fposmod(p.x + _t * speed * it.s, 1.1) - 0.05
					var y2: float = fposmod(p.y + _t * speed * 0.5 * it.s * sz.x / sz.y, 1.1) - 0.05
					draw_set_transform(Vector2(x2 + 0.01 * sin(_t * 1.3 + it.ph), y2) * sz, _t * 1.2 + it.ph, Vector2(1.0, 0.55))
					draw_circle(Vector2.ZERO, 5.0 * it.r, Color(col, 0.7))
					draw_set_transform(Vector2.ZERO)
				"fireflies":
					var fp := Vector2(p.x + 0.02 * sin(_t * 0.3 * it.s + it.ph), 0.45 + 0.5 * p.y + 0.015 * sin(_t * 0.5 + it.ph * 2.0)) * sz
					var a: float = 0.5 + 0.5 * sin(_t * 1.6 * it.s + it.ph)
					draw_circle(fp, 10.0, Color(col, 0.05 * a))
					draw_circle(fp, 5.0, Color(col, 0.18 * a))
					draw_circle(fp, 2.2, Color(col, 0.9 * a))
				"rain":
					var rs: float = float(c.get("speed", 900.0))
					var rx: float = fposmod(p.x - _t * rs * 0.25 / sz.x * it.s, 1.0)
					var ry: float = fposmod(p.y + _t * rs * it.s / sz.y, 1.0)
					var from := Vector2(rx, ry) * sz
					draw_line(from, from + Vector2(-8.0, 22.0) * it.r, Color(col, 0.28), 1.5)
	if _flash > 0.0:
		var lc := Color(_cfg.get("lightning", {}).get("color", "#e8f0ff"))
		draw_rect(Rect2(Vector2.ZERO, sz), Color(lc, _flash * 0.35))


func _cloud(sz: Vector2, p: Vector2, it: Dictionary, col: Color, alpha: float, speed: float) -> void:
	var x: float = fposmod(p.x + _t * speed * it.s, 1.5) - 0.25
	var base := Vector2(x, 0.06 + 0.3 * p.y) * sz
	var k: float = it.r * 38.0
	for j in 6:
		var off := Vector2((j - 2.5) * 0.9 * k, -absf(j - 2.5) * 0.18 * k + sin(it.ph + j) * 0.12 * k)
		draw_circle(base + off, k * (1.2 - absf(j - 2.5) * 0.12), Color(col, alpha * 0.28))
		draw_circle(base + off + Vector2(0, k * 0.1), k * (0.85 - absf(j - 2.5) * 0.1), Color(col, alpha * 0.28))
		draw_circle(base + off + Vector2(0, k * 0.25), k * 0.5, Color(col, alpha * 0.2))
