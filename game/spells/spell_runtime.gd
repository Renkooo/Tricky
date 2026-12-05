class_name SpellRuntime
extends Node2D
## Timed effects on one locally simulated tower. The owner alone changes its physics.

signal effect_started(id: String)  ## timed effect applied (audio / visual hooks)
signal effect_ended(id: String)

var tower: Tower
var _active: Dictionary[String, Dictionary] = {}
var _wind_step: float = 0.0
var _quake_step: float = 0.0
var _quake_dir: int = 1
var _wind_dir: int = 1
var _scaffold: Array[StaticBody2D] = []


## Bind to a local tower after Tower.setup().
func setup(p_tower: Tower) -> void:
	tower = p_tower
	z_index = 10
	if not Match.phase_changed.is_connected(_on_phase_changed):
		Match.phase_changed.connect(_on_phase_changed)


## All timed effects (darkness overlay included) end with the round, so the end view is clear.
func _on_phase_changed(phase: int) -> void:
	if phase in [Match.Phase.ROUND_END, Match.Phase.MATCH_END, Match.Phase.LOBBY]:
		clear_effects()


## Apply a catalog entry; the same timed effect reverts then refreshes its duration.
func apply_spell(entry: Dictionary, params: Dictionary, strength: float) -> void:
	var id: String = entry.id
	if _active.has(id):
		_end(id)
	var script: Spell = (load(entry.script) as GDScript).new()
	var ctx := SpellContext.new(self, tower, params, strength, float(entry.duration), entry.get("effect", {}))
	script.apply(ctx)
	if ctx.duration > 0.0:
		_active[id] = {"spell": script, "ctx": ctx, "left": ctx.duration}
		effect_started.emit(id)


## Clear every timed effect when the round ends.
func clear_effects() -> void:
	for id: String in _active.keys():
		_end(id)
	queue_redraw()


func _exit_tree() -> void:
	clear_effects()


func _process(delta: float) -> void:
	for id: String in _active.keys():
		_active[id].left -= delta
		if _active[id].left <= 0.0:
			_end(id)
	if _active.has("wind"):
		var wind_cfg: Dictionary = (_active["wind"].ctx as SpellContext).config
		_wind_step += float(wind_cfg.get("drift_cells_s", 0.5)) * Grid.CELL * delta
		if _wind_step >= Grid.HALF_CELL:
			_wind_step -= Grid.HALF_CELL
			tower.handle_external_command(PlayerInput.Cmd.MOVE_R_HALF if _wind_dir > 0 else PlayerInput.Cmd.MOVE_L_HALF)
	if _active.has("earthquake"):
		var quake_cfg: Dictionary = (_active["earthquake"].ctx as SpellContext).config
		_quake_step -= delta
		if _quake_step <= 0.0:
			_quake_step = float(quake_cfg.get("step_s", 0.18))
			_quake_dir *= -1
			var strength: float = (_active["earthquake"].ctx as SpellContext).strength
			tower.apply_force_all(Vector2(_quake_dir * float(quake_cfg.get("accel_px_s2", 1100.0)) * strength, 0),
					_quake_step, true)
			tower.platform_body().position.x = _quake_dir * float(quake_cfg.get("platform_px", 2.0)) * strength
	if _active.has("darkness"):
		queue_redraw()


func _end(id: String) -> void:
	var state: Dictionary = _active[id]
	(state.spell as Spell).revert(state.ctx)
	_active.erase(id)
	effect_ended.emit(id)
	queue_redraw()


## Freeze the newest settled piece permanently.
func anchor() -> void:
	var p: SettledPiece = tower.last_settled_piece()
	if p != null:
		p.linear_velocity = Vector2.ZERO
		p.angular_velocity = 0.0
		p.freeze = true


## Create temporary solid side walls next to the map grid.
func scaffold(ctx: SpellContext) -> void:
	clear_scaffold()
	var height: float = maxf(float(ctx.config.get("min_height_cells", 16.0)),
			tower.get_top_height_cells() + Tuning.spawn_clearance_cells)
	for x: float in [-Grid.CELL * 0.5, tower.grid_width_px() + Grid.CELL * 0.5]:
		var body := StaticBody2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(Grid.CELL, height * Grid.CELL)
		var collider := CollisionShape2D.new()
		collider.shape = shape
		body.position = Vector2(x, -height * Grid.CELL * 0.5)
		body.add_child(collider)
		tower.add_child(body)
		_scaffold.append(body)


## Remove side walls after expiry.
func clear_scaffold() -> void:
	for body in _scaffold:
		body.queue_free()
	_scaffold.clear()


## Push the tower and the falling piece to the right for the effect duration.
func wind(ctx: SpellContext) -> void:
	_wind_step = 0.0
	_wind_dir = int(ctx.params.get("direction", 1))
	tower.spell_state.wind_accel = _wind_dir * float(ctx.config.get("accel_px_s2", 300.0)) * ctx.strength
	tower.wake_all()


## Enable periodic shaking.
func earthquake() -> void:
	_quake_step = 0.0
	_quake_dir = 1


## Restore the platform's base position after shaking.
func stop_earthquake() -> void:
	tower.platform_body().position.x = 0.0


func _draw() -> void:
	if not _active.has("darkness") or tower == null:
		return
	var rect: Rect2 = tower.get_play_rect()
	var piece: ControlledPiece = tower.current_piece()
	var center: Vector2 = piece.position + Vector2.ONE * Grid.CELL if piece != null else rect.get_center()
	if material == null:
		material = DarknessOverlay.make_material()
	DarknessOverlay.update(material as ShaderMaterial, center, (_active["darkness"].ctx as SpellContext).config)
	draw_rect(DarknessOverlay.cover_rect(rect), Color.BLACK)
