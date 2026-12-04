class_name TowerFx
extends Node
## Visual-only reactions of one local Tower (docs/06 §1), timed like the reference game:
## spawn puff; nudge = camera shake + fading trail; piece released = camera shake, dust where it touches,
## gravel under the platform, the character waves every few pieces; piece lost = plume at the edge of the
## view + camera shake, and when it costs a life the character startles and a red cross flies to the heart.

const _GRAVEL := Color(0.45, 0.36, 0.28, 0.9)
const _MIST := Color(1.0, 1.0, 1.0, 0.55)

var _tower: Tower
var _fx: EffectsDirector
var _falling: Dictionary[int, WeakRef] = {}  ## piece id -> its ControlledPiece (position when it drops)
var _action_in: int = 0


static func attach(tower: Tower, fx: EffectsDirector) -> TowerFx:
	var t := TowerFx.new()
	t._tower = tower
	t._fx = fx
	t._action_in = randi_range(Tuning.fx_action_every_min, Tuning.fx_action_every_max)
	tower.add_child(t)
	for n in tower.get_children():  # the first piece already spawned in Tower.setup
		t._on_child(n)
	tower.child_entered_tree.connect(t._on_child)
	tower.piece_settled.connect(t._on_settled)
	tower.piece_dropped.connect(t._on_dropped)
	return t


func _on_child(n: Node) -> void:
	if not n is ControlledPiece:
		return
	var p: ControlledPiece = n
	_falling[p.id] = weakref(p)
	var size: float = PieceDefs.box_size(p.kind, p.variant) * Grid.CELL
	_fx.spawn_puff(_tower.to_global(p.position + Vector2.ONE * size * 0.5))
	p.nudged.connect(func(dir: int) -> void:
		_fx.shake(_tower.player_id, Tuning.fx_shake_nudge)
		NudgeTrail.spawn(p, dir))
	p.tree_exited.connect(func() -> void: _falling.erase(p.id), CONNECT_ONE_SHOT)


func _on_settled(_id: int) -> void:
	_fx.shake(_tower.player_id, Tuning.fx_shake_place)
	var s: SettledPiece = _tower.last_settled_piece()
	if s != null:
		_dust_later(s)
	_gravel()
	_action_in -= 1
	if _action_in <= 0:
		_action_in = randi_range(Tuning.fx_action_every_min, Tuning.fx_action_every_max)
		var hero: CharacterView = (_tower.get_meta("character") if _tower.has_meta("character") else null)
		if hero != null and hero.state == &"idle":
			hero.play(&"action")


## Dust puffs where the released piece rests on something, two physics frames later (it has touched).
func _dust_later(s: SettledPiece) -> void:
	for i in 2:
		await get_tree().physics_frame
	if not is_instance_valid(s) or not s.is_inside_tree():
		return
	var space: PhysicsDirectSpaceState2D = s.get_world_2d().direct_space_state
	var reach: float = Tuning.fx_dust_ray_cells * Grid.CELL
	var hits: Array[Vector2] = []
	for c: Vector2 in s.cell_centers_px():
		for dx: float in [-0.3, 0.3]:
			var from: Vector2 = _tower.to_global(c + Vector2(dx * Grid.CELL, Grid.CELL * 0.5 - 2.0))
			var q := PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, reach + 2.0), 1, [s.get_rid()])
			var hit: Dictionary = space.intersect_ray(q)
			if not hit.is_empty() and hits.all(func(h: Vector2) -> bool: return h.distance_to(hit.position) > Grid.CELL * 0.5):
				hits.append(hit.position)
	for h in hits:
		_fx.impact_dust(h)


func _gravel() -> void:
	var lo: float = INF
	var hi: float = -INF
	for cell: Dictionary in _tower._map.get("platform", []):
		lo = minf(lo, float(cell["x"]))
		hi = maxf(hi, float(cell["x"]) + 1.0)
	if is_finite(lo):
		var mid := Vector2((lo + hi) * 0.5 * Grid.CELL, _tower.get_base_y())
		_fx.gravel(_tower.to_global(mid), (hi - lo) * 0.5 * Grid.CELL, _GRAVEL)


func _on_dropped(id: int) -> void:
	var at: Vector2 = _lost_position(id)
	var view: Rect2 = _fx.view_of(_tower.player_id)
	_fx.shake(_tower.player_id, Tuning.fx_shake_lost)
	var edge: Vector2 = at
	var dir := Vector2.UP
	if view.has_area():
		if at.x < view.position.x or at.x > view.end.x:  # left the view sideways
			var left: bool = at.x < view.position.x
			edge = Vector2(view.position.x if left else view.end.x, clampf(at.y, view.position.y, view.end.y))
			dir = Vector2.RIGHT if left else Vector2.LEFT
		else:
			edge = Vector2(at.x, view.end.y)
	_fx.lost_plume(edge, dir, _MIST)
	var hearts: HeartsView = (_tower.get_meta("hearts") if _tower.has_meta("hearts") else null)
	if hearts == null or hearts.lives < 0:
		return  # no lives in this mode
	var hero: CharacterView = (_tower.get_meta("character") if _tower.has_meta("character") else null)
	if hero != null:
		hero.play(&"react")
		hero.jolt_by(Tuning.fx_character_shake)
	var start: Vector2 = edge + dir * Grid.CELL * 2.0  # 2 cells inside the view
	var mid_x: float = _tower.to_global(_tower.get_play_rect().get_center()).x
	_fx.flying_cross(start, func() -> Vector2: return _heart_global(hearts), -1.0 if at.x > mid_x else 1.0,
			dir == Vector2.UP)


## Global px where the dropped piece was (settled pieces are still listed when piece_dropped fires).
func _lost_position(id: int) -> Vector2:
	for s in _tower.get_settled_pieces():
		if s.id == id:
			return _tower.to_global(s.center_px())
	var ref: WeakRef = _falling.get(id)
	var p: ControlledPiece = ref.get_ref() as ControlledPiece if ref != null else null
	if p != null:
		return p.global_position
	var r: Rect2 = _tower.get_play_rect()
	return _tower.to_global(Vector2(r.get_center().x, r.end.y))


## Global centre of the heart that was lost last (the first grey one).
func _heart_global(h: HeartsView) -> Vector2:
	if not is_instance_valid(h):
		return Vector2.ZERO
	var i: int = clampi(h.lives, 0, maxi(h.max_lives - 1, 0))
	return h.to_global(Vector2(-HeartsView.STEP * (h.max_lives - 1) * 0.5 + i * HeartsView.STEP, 0.0))
