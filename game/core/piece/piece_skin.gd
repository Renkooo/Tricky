class_name PieceSkin
extends RefCounted
## Visual-only hook: gives a piece node its owner's block skin. The owner's cosmetics are the meta
## `cosmetics` ({skin: String, color: Color}) on the piece's parent (Tower / RemoteTowerView),
## set by TowerBuilder. No meta (tests, dev scenes) = the plain placeholder look.


## Returns true when a skin material was applied (the piece then skips its flat outline).
static func apply(piece: CanvasItem, material_id: String = "wood") -> bool:
	var host: Node = piece.get_parent()
	if host == null or not host.has_meta("cosmetics"):
		piece.material = null
		return false
	var c: Dictionary = host.get_meta("cosmetics")
	piece.material = Cosmetics.skin_material(c["skin"], c["color"], material_id)
	piece.queue_redraw()
	return true
