class_name PieceDraw
extends RefCounted
## Placeholder drawing of a falling piece (flat colour + outline when no skin material), shared by
## ControlledPiece and its NudgeTrail ghosts. `tilt` (rad) leans the drawing about the piece's centroid
## (visual only, the collision cells do not turn).

const OUTLINE_WIDTH := 2.0


static func draw(ci: CanvasItem, kind: int, cells: Array[Vector2i], col: Color, tilt: float = 0.0) -> void:
	var outline: bool = ci.material == null
	if tilt != 0.0:
		var c: Vector2 = PieceMotion.centroid(cells)
		ci.draw_set_transform(c - c.rotated(tilt), tilt)
	if kind == PieceDefs.Kind.WHEEL:
		var rad: float = PieceDefs.box_size(kind) * Grid.CELL * 0.5
		ci.draw_circle(Vector2.ONE * rad, rad, col)
		if outline:
			ci.draw_arc(Vector2.ONE * rad, rad, 0.0, TAU, 32, col.darkened(0.4), OUTLINE_WIDTH)
	else:
		var cell_size := Vector2.ONE * Grid.CELL
		for c in cells:
			var r := Rect2(Vector2(c) * Grid.CELL, cell_size)
			ci.draw_rect(r, col)
			if outline:
				ci.draw_rect(r, Color(col.darkened(0.4), col.a), false, OUTLINE_WIDTH)
	ci.draw_set_transform(Vector2.ZERO)
