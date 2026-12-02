class_name GhostBeam
extends RefCounted
## Landing preview: a translucent column under every column of the piece silhouette.


## Rects (piece-local px) from the bottom edge of each silhouette column down by `drop_px`.
static func rects(cells: Array[Vector2i], drop_px: float) -> Array[Rect2]:
	var bottoms: Dictionary[int, int] = {}  # column -> lowest cell row
	for c in cells:
		bottoms[c.x] = maxi(bottoms.get(c.x, c.y), c.y)
	var out: Array[Rect2] = []
	if drop_px <= 0.0:
		return out
	for x: int in bottoms:
		out.append(Rect2(x * Grid.CELL, (bottoms[x] + 1) * Grid.CELL, Grid.CELL, drop_px))
	return out


## Draws the beams on `canvas` (fades in towards the landing end).
static func draw(canvas: CanvasItem, cells: Array[Vector2i], drop_px: float, col: Color) -> void:
	var top := Color(col, Tuning.piece_ghost_alpha_top)
	var bottom := Color(col, Tuning.piece_ghost_alpha_bottom)
	for r in rects(cells, drop_px):
		var pts := PackedVector2Array([r.position, r.position + Vector2(r.size.x, 0.0), r.end, r.end - Vector2(r.size.x, 0.0)])
		canvas.draw_polygon(pts, PackedColorArray([top, top, bottom, bottom]))
		canvas.draw_line(Vector2(r.position.x, r.end.y), r.end, Color(col, Tuning.piece_ghost_edge_alpha), 2.0)
