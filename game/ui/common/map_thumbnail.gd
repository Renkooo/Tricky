class_name MapThumbnail
extends Control
## Small map preview: platform cells + finish / laser lines, drawn from the map dict.
## `build()` is pure (tested); the Control only paints its result.

const COLOR_CELL := Color(0.75, 0.62, 0.42)
const COLOR_FINISH := Color(0.4, 0.85, 0.4)
const COLOR_LASER := Color(0.9, 0.3, 0.3)
const COLOR_BG := Color(0.12, 0.14, 0.18)

var _data: Dictionary = {}


func _init() -> void:
	custom_minimum_size = Vector2(150, 210)


## Shows `map` (a Registry.maps entry); {} clears.
func show_map(map: Dictionary) -> void:
	_data = build(map, custom_minimum_size) if not map.is_empty() else {}
	queue_redraw()


## {cells: Array[Rect2], lines: Array[{rect, color}]} in a box of `size` px: the grid is scaled
## uniformly to fit and centred; y grows upwards from the bottom.
static func build(map: Dictionary, size: Vector2) -> Dictionary:
	var grid: Dictionary = map.get("grid", {})
	var gw: int = maxi(int(grid.get("w", 10)), 1)
	var gh: int = maxi(int(grid.get("h", 20)), 1)
	var s: float = minf(size.x / gw, size.y / gh)
	var origin := Vector2((size.x - gw * s) * 0.5, size.y - (size.y - gh * s) * 0.5)  # bottom-left
	var cells: Array[Rect2] = []
	for c: Dictionary in map.get("platform", []):
		cells.append(Rect2(origin + Vector2(int(c.x) * s, -(int(c.y) + 1) * s), Vector2(s, s)))
	var lines: Array[Dictionary] = []
	var defs: Dictionary = map.get("lines", {})
	if defs.get("finish") != null:
		var fy: float = origin.y - float(defs["finish"]) * s
		lines.append({"rect": Rect2(origin.x, fy - 1.0, gw * s, 2.0), "color": COLOR_FINISH})
	for l: Dictionary in MapLasers.parse(map):
		if l.axis == MapLasers.H:
			var y: float = origin.y - float(l.at) * s
			lines.append({"rect": Rect2(origin.x, y - 1.0, gw * s, 2.0), "color": COLOR_LASER})
		else:
			var x: float = origin.x + float(l.at) * s
			lines.append({"rect": Rect2(x - 1.0, origin.y - gh * s, 2.0, gh * s), "color": COLOR_LASER})
	return {"cells": cells, "lines": lines}


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, custom_minimum_size), COLOR_BG)
	for r: Rect2 in _data.get("cells", []):
		draw_rect(r, COLOR_CELL)
	for l: Dictionary in _data.get("lines", []):
		draw_rect(l.rect, l.color)
