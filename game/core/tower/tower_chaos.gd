class_name TowerChaos
extends RefCounted
## Revertible chaos effects on a Tower's settled pieces: gravity scale, material swap, growth.
## The Tower forwards its set_* calls here and calls `on_landed` for every new settled piece.

var gravity_scale: float = 1.0
var piece_scale: float = 1.0
var _material: String = ""  ## "" = no override
var _orig: Dictionary = {}  # piece id -> material id before the override


func set_gravity_scale(f: float, bodies: Array[SettledPiece]) -> void:
	gravity_scale = f
	for p in bodies:
		p.gravity_scale = f


func set_material_all(id: String, bodies: Array[SettledPiece], rules: RuleSet) -> void:
	_material = id
	for p in bodies:
		_swap(p, id, rules)


func restore_materials(bodies: Array[SettledPiece], rules: RuleSet) -> void:
	_material = ""
	for p in bodies:
		if _orig.has(p.id):
			p.swap_material(_orig[p.id], rules)
	_orig.clear()


func set_piece_scale(f: float, bodies: Array[SettledPiece]) -> void:
	piece_scale = f
	for p in bodies:
		p.set_scale_factor(f)


## Gives a freshly landed piece the active effects.
func on_landed(p: SettledPiece, rules: RuleSet) -> void:
	p.gravity_scale = gravity_scale
	if piece_scale != 1.0:
		p.set_scale_factor(piece_scale)
	if _material != "":
		_swap(p, _material, rules)


func _swap(p: SettledPiece, id: String, rules: RuleSet) -> void:
	if not _orig.has(p.id):
		_orig[p.id] = p.material_id
	p.swap_material(id, rules)
