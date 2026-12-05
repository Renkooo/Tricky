class_name TowerSlot
extends RefCounted
## One player's falling piece + piece queue inside a Tower (co-op towers have several slots).
## Tower is the facade; this helper reaches into it as a friend (ids, rules, height, spell state).

const _CONTROLLED := preload("res://core/piece/controlled_piece.tscn")
const _SETTLED := preload("res://core/piece/settled_piece.tscn")
const WHEEL_MATERIAL := "stone"  ## a wheel is stone-heavy unless a spell chose a material

var index: int
var count: int  ## slots in the tower (spawn spacing, proxy layers)
var queue: PieceQueue
var current: ControlledPiece
var current_material: String = "wood"
var soft_drop: bool = false
var enabled: bool = true
var spawn_top_y: float = 0.0
var paused: bool = false  ## finish-line hold: falling piece frozen, no new spawn


func _init(p_index: int, p_count: int, piece_seed: int) -> void:
	index = p_index
	count = p_count
	queue = PieceQueue.new(piece_seed + p_index)


func spawn(t: Tower) -> void:
	if not t.spawning_enabled or not enabled or paused:
		return
	var kind: int = queue.pop()
	var variant: int = t.spell_state.next_variant()
	var size: int = PieceDefs.box_size(kind, variant)
	var top_now: float = maxf(t._height, TowerSpawn.highest_top_cells(t._settled))  # fresh, incl. pieces still moving
	var origin: Vector2 = TowerSpawn.origin(t._map, t._grid, size, top_now, Tuning.spawn_clearance_cells, index, count, t.spawn_min_cells)
	spawn_top_y = origin.y
	current = _CONTROLLED.instantiate()
	current_material = t.spell_state.next_material(t.material_id)
	current.setup(t._next_id, kind, t.rules, origin, t.rules.fall_speed_at(t._landed_total, t._height), variant)
	current.fall_multiplier = t._fall_multiplier()
	if count > 1:  # teammates' falling pieces are obstacles (proxy on layer 2+index)
		current.proxy_layer = 2 << index
		current.probe_mask = 1 | ((((1 << count) - 1) * 2) ^ (2 << index))
	t._slot_of[t._next_id] = index
	t._next_id += 1
	current.landed.connect(t._on_landed.bind(self))
	t.add_child(current)
	if soft_drop:
		current.apply_command(PlayerInput.Cmd.SOFT_DROP_ON)


## Freeze / release the falling piece; a spawn that was held back happens on release.
func set_paused(t: Tower, on: bool) -> void:
	paused = on
	if current != null:
		current.paused = on
	if on:
		return
	if current == null:
		spawn(t)
	elif soft_drop:
		current.apply_command(PlayerInput.Cmd.SOFT_DROP_ON)


## Turns the current piece into a SettledPiece (added to the tower) and frees the falling one.
func settle(t: Tower) -> SettledPiece:
	var p: ControlledPiece = current
	var s: SettledPiece = _SETTLED.instantiate()
	var mat: String = WHEEL_MATERIAL if p.kind == PieceDefs.Kind.WHEEL and current_material == "wood" else current_material
	s.setup(p.id, p.kind, p.rot_index, t.rules, p.transform, Vector2(p.side_velocity, 0.0), mat, p.variant)
	t.add_child(s)
	p.queue_free()
	current = null
	return s


## Frees the falling piece if it is below `line_y`; returns its id or -1.
func drop_if_below(line_y: float) -> int:
	if current == null or current.position.y <= line_y:
		return -1
	var id: int = current.id
	current.queue_free()
	current = null
	return id


func command(cmd: int) -> void:
	if cmd == PlayerInput.Cmd.SOFT_DROP_ON:
		soft_drop = true
	elif cmd == PlayerInput.Cmd.SOFT_DROP_OFF:
		soft_drop = false
	if current != null:
		current.apply_command(cmd)
