class_name SpellSystem
extends Node
## Host owns orb schedules, inventory and cast validation. Each peer draws orbs; only the
## target's owner runs the effect on its local Tower.

signal inventory_changed
signal target_changed
## Every peer: a milestone line was reached (`granted` = {kind: spell id}, may be empty).
signal line_claimed(player_id: int, index: int, granted: Dictionary)
## Every peer, when a cast is applied. `caster_id` -1 = unknown (debug / orb-less effects).
signal spell_cast(caster_id: int, spell_id: String)

var scene: MatchScene
var selected_target: int = -1
var sabotage: bool = false  ## Sabotage mode: no orbs; J cycles an item, K buys + sends it
var inventory: Dictionary[int, Dictionary] = {}
var orbs: Dictionary[int, Dictionary] = {}

var _rng := RandomNumberGenerator.new()
var _cfg: Dictionary = {}
var _sched := OrbScheduler.new()
var _next_orb_id: int = 1
var milestones := SpellMilestones.new()
var _overlays: Dictionary[int, SpellLineOverlay] = {}


## Configure for one round, after MatchScene has added towers and views.
func setup(p_scene: MatchScene, ctx: MatchContext) -> void:
	scene = p_scene
	sabotage = Registry.modes[ctx.mode_id].get("sabotage", false)
	_cfg = Registry.load_json(SpellCatalog.PATH).get("orb", {})
	_rng.seed = ctx.seed_value ^ 0x5E11
	for pid in ctx.player_ids:
		inventory[pid] = {"light": "", "dark": ""}
		_sched.add_player(pid, ctx.rules.orb_interval_s, ctx.rules.orb_height_step_cells)
	selected_target = SpellRules.first_opponent()
	milestones = SpellMilestones.create(Registry.modes[ctx.mode_id], ctx, Match.spells_enabled)
	if milestones.by == "height":
		_add_overlays(ctx)
	var sync: MatchSync = Net.match_sync
	sync.orb_spawned.connect(_show_orb)
	sync.orb_removed.connect(_remove_orb)
	sync.orb_claimed.connect(_claim_orb)
	sync.inventory_received.connect(_set_inventory)
	sync.cast_requested.connect(_cast_host)
	sync.spell_applied.connect(_apply_effect)
	sync.spell_line_claimed.connect(_on_line_claimed)


## Disconnect before a new round is built in the same frame.
func teardown() -> void:
	set_process(false)
	var sync: MatchSync = Net.match_sync
	sync.orb_spawned.disconnect(_show_orb)
	sync.orb_removed.disconnect(_remove_orb)
	sync.orb_claimed.disconnect(_claim_orb)
	sync.inventory_received.disconnect(_set_inventory)
	sync.cast_requested.disconnect(_cast_host)
	sync.spell_applied.disconnect(_apply_effect)
	sync.spell_line_claimed.disconnect(_on_line_claimed)


func _process(delta: float) -> void:
	if not Match.spells_enabled or sabotage or Match.phase != Match.Phase.PLAYING:
		return
	for pid: int in orbs.keys():
		if Match.is_authority():
			orbs[pid].left -= delta
			if orbs[pid].left <= 0.0:
				Net.match_sync.send_orb_remove(pid, orbs[pid].id)
				_remove_orb(pid, orbs[pid].id)
				continue
		if scene.towers.has(pid):
			var orb: SpellOrb = orbs[pid].node
			if orb.touches(scene.towers[pid].current_piece()):
				orb.claimed = true
				orb.visible = false
				Net.match_sync.report_orb_claim(pid, orb.orb_id)
	if Match.is_authority():
		_check_lines()
		for o: Dictionary in _sched.tick(delta, orbs, inventory, scene.mode.ctx.towers, _rng):
			_spawn(o.pid, o.kind, o.height)


## Select a player using the 1-based lobby slot keys.
func select_slot(slot: int) -> void:
	if slot < 1 or slot > Match.player_ids.size():
		return
	var pid: int = Match.player_ids[slot - 1]
	if pid != Match.local_player_id:
		selected_target = pid
		target_changed.emit()


## Request a cast from the local inventory (J/K).
func cast(kind: String) -> void:
	if not (Match.spells_enabled or sabotage) or Match.phase != Match.Phase.PLAYING:
		return
	Net.match_sync.request_spell_cast(Match.local_player_id, kind, selected_target)


## Host-owned bot casts through the same validation path as a human request.
func cast_for(pid: int, kind: String, target: int) -> void:
	if Match.is_authority() and not Match.bot_skill(pid).is_empty():
		_cast_host(pid, kind, target)


## Inventory of one player for the HUD.
func inventory_for(pid: int) -> Dictionary:
	return inventory.get(pid, {"light": "", "dark": ""})


## Debug build: apply any spell to the selected target, or to the host in solo play.
func debug_apply(id: String) -> void:
	if not OS.is_debug_build() or not Match.is_authority() or not Registry.spells.has(id):
		return
	var victim: int = selected_target if selected_target in Match.player_ids else Match.local_player_id
	var params: Dictionary = prepare_effect(id, scene.mode.ctx.towers[victim])
	if params.is_empty():
		return
	var strength: float = SpellRules.strength(Registry.spells[id])
	_apply_effect(id, victim, params, strength)
	Net.match_sync.send_spell_effect(id, victim, params, strength)


func _spawn(pid: int, kind: String, height: float) -> void:
	var width: int = int(scene.mode.ctx.map.get("grid", {}).get("w", Tower.DEFAULT_GRID.x))
	var x: float = (_rng.randi_range(1, maxi(width - 2, 1)) + 0.5) * Grid.CELL
	var y: float = -(height + float(_cfg.get("clearance_cells", 5)) + 1.0) * Grid.CELL
	var id: int = _next_orb_id
	_next_orb_id += 1
	_show_orb(pid, id, kind, x, y)
	Net.match_sync.send_orb_spawn(pid, id, kind, x, y)


func _show_orb(pid: int, id: int, kind: String, x: float, y: float) -> void:
	_remove_orb(pid, -1)
	var frame: Node2D = scene.towers.get(pid, scene.views.get(pid))
	if frame == null:
		return
	var orb := SpellOrb.new()
	orb.setup(id, kind, Vector2(x, y), float(_cfg.get("radius_px", 18.0)))
	frame.add_child(orb)
	orbs[pid] = {"id": id, "kind": kind, "node": orb,
			"left": float(_cfg.get("lifetime_s", 20.0))}


func _remove_orb(pid: int, id: int) -> void:
	if not orbs.has(pid) or (id >= 0 and orbs[pid].id != id):
		return
	(orbs[pid].node as SpellOrb).queue_free()
	orbs.erase(pid)


func _claim_orb(pid: int, id: int) -> void:
	if not Match.is_authority() or not orbs.has(pid) or orbs[pid].id != id:
		return
	var kind: String = orbs[pid].kind
	Net.match_sync.send_orb_remove(pid, id)
	_remove_orb(pid, id)
	if not inventory[pid][kind].is_empty():
		return
	var spell_id: String = SpellCatalog.pick(Registry.spells, kind, Match.disabled_spells, _rng)
	if spell_id.is_empty():
		return
	inventory[pid][kind] = spell_id
	Net.match_sync.send_inventory(pid, inventory[pid].light, inventory[pid].dark)
	inventory_changed.emit()


func _add_overlays(ctx: MatchContext) -> void:
	var width_px: float = float(ctx.map.get("grid", {}).get("w", Tower.DEFAULT_GRID.x)) * Grid.CELL
	for pid in ctx.player_ids:
		var frame: Node2D = scene.towers.get(pid, scene.views.get(pid))
		if frame == null or _overlays.has(pid):
			continue
		var ov := SpellLineOverlay.new()
		frame.add_child(ov)
		ov.setup(milestones.rows, width_px)
		_overlays[pid] = ov


## Host: grant spells to players whose progress crossed a milestone line.
func _check_lines() -> void:
	if not milestones.active() or Match.phase != Match.Phase.PLAYING:
		return
	for pid in Match.player_ids:
		if pid in Match.left_players or not inventory.has(pid):
			continue
		var progress: float = _progress(pid)
		for index in milestones.advance(pid, progress):
			var got: Dictionary = milestones.grant(inventory[pid], Registry.spells, Match.disabled_spells, _rng)
			if not got.is_empty():
				Net.match_sync.send_inventory(pid, inventory[pid].light, inventory[pid].dark)
				inventory_changed.emit()
			Net.match_sync.send_spell_line(pid, index, got)
			_on_line_claimed(pid, index, got)


## Height in cells or pieces used, whichever the mode's lines are measured in.
func _progress(pid: int) -> float:
	if milestones.by == "height":
		return scene.mode.ctx.towers[pid].get_top_height_cells()
	return milestones.goal - float(scene.mode.get_hud_state(pid).get("pieces_left", milestones.goal))


func _on_line_claimed(pid: int, index: int, granted: Dictionary) -> void:
	milestones.advance(pid, milestones.rows[index])  # clients: keep tick state in step
	if _overlays.has(pid):
		_overlays[pid].claim(index)
	line_claimed.emit(pid, index, granted)


func _set_inventory(pid: int, light: String, dark: String) -> void:
	inventory[pid] = {"light": light, "dark": dark}
	inventory_changed.emit()


func _cast_host(pid: int, kind: String, target: int) -> void:
	if not Match.is_authority() or Match.phase != Match.Phase.PLAYING or not (Match.spells_enabled or sabotage):
		return
	if kind.begins_with("sab_"):
		SabotageCaster.cast(self, pid, kind, target)
		return
	if not inventory.has(pid) or kind not in ["light", "dark"]:
		return
	var id: String = inventory[pid][kind]
	if id.is_empty() or id in Match.disabled_spells or not Registry.spells.has(id):
		return
	var entry: Dictionary = Registry.spells[id]
	var targets: Array[int] = SpellRules.targets(pid, target, entry.target)
	if targets.is_empty():
		return
	for victim in targets:
		var params: Dictionary = prepare_effect(id, scene.mode.ctx.towers[victim])
		if params.is_empty():
			return
		params["caster"] = pid
		var strength: float = SpellRules.strength(entry)
		_apply_effect(id, victim, params, strength)
		Net.match_sync.send_spell_effect(id, victim, params, strength)
	inventory[pid][kind] = ""
	Net.match_sync.send_inventory(pid, inventory[pid].light, inventory[pid].dark)
	inventory_changed.emit()


## Roll an effect's params on the host; empty when `tower` cannot take the spell.
## Non-empty results always carry "caster" (-1 = unknown) so a legit empty roll isn't mistaken.
func prepare_effect(id: String, tower: Object) -> Dictionary:
	var effect: Spell = (load(Registry.spells[id].script) as GDScript).new()
	if not effect.can_cast(tower):
		return {}
	var params: Dictionary = effect.prepare(tower, _rng)
	effect.host_prepare(tower, params)
	params["caster"] = -1
	return params


func _apply_effect(id: String, victim: int, params: Dictionary, strength: float) -> void:
	spell_cast.emit(int(params.get("caster", -1)), id)
	if scene.towers.has(victim) and Registry.spells.has(id):
		scene.runtimes[victim].apply_spell(Registry.spells[id], params, strength)
