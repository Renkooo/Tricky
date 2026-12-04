class_name NudgeTrail
extends Node2D
## Visual only: fading copies of a nudged piece strung out behind it (Tuning.fx_nudge_*). The copies stay
## where they were made sideways but follow the piece down; the trail frees itself when faded.

var _piece: WeakRef
var _kind: int = 0
var _cells: Array[Vector2i] = []
var _col: Color = Color.WHITE
var _xs: PackedFloat32Array = PackedFloat32Array()
var _age: float = 0.0


## Adds a trail for `piece` that was just nudged towards `dir` (-1 / 1) to the piece's parent.
static func spawn(piece: ControlledPiece, dir: int) -> void:
	var host: Node = piece.get_parent()
	if host == null or Tuning.fx_nudge_ghosts <= 0:
		return
	var t := NudgeTrail.new()
	t._piece = weakref(piece)
	t._kind = piece.kind
	t._cells = PieceDefs.cells(piece.kind, piece.rot_index, piece.variant)
	t._col = PieceDefs.color(piece.kind)
	t.rotation = piece.rotation
	t.position = piece.position
	t.z_index = piece.z_index - 1
	var n: int = Tuning.fx_nudge_ghosts
	for i in n:
		t._xs.append(piece.position.x - dir * Tuning.fx_nudge_trail_cells * Grid.CELL * i / n)
	host.add_child(t)


func _process(delta: float) -> void:
	_age += delta
	if _age >= Tuning.fx_nudge_trail_time:
		queue_free()
		return
	var p: ControlledPiece = _piece.get_ref() as ControlledPiece
	if p != null and is_instance_valid(p) and not p.is_queued_for_deletion():
		position.y = p.position.y
	queue_redraw()


func _draw() -> void:
	var n: int = _xs.size()
	var fade: float = 1.0 - _age / maxf(Tuning.fx_nudge_trail_time, 0.001)
	for i in range(n - 1, -1, -1):  # farthest first, nearest on top
		var c := Color(_col, (1.0 - float(i) / n) * Tuning.fx_nudge_trail_alpha * fade)
		draw_set_transform(Vector2(_xs[i] - position.x, 0.0))
		PieceDraw.draw(self, _kind, _cells, c)
