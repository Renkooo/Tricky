class_name SpellSystem
extends Node
## Host owns orb schedules, inventory and cast validation. Each peer draws orbs; only the
## target's owner runs the effect on its local Tower.

signal inventory_changed
signal target_changed
## Every peer, when a cast is applied. `caster_id` -1 = unknown (debug / orb-less effects).
signal spell_cast(caster_id: int, spell_id: String)

var scene: MatchScene
var selected_target: int = -1
var sabotage: bool = false  ## Sabotage mode: no orbs; J cycles an item, K buys + sends it
var inventory: Dictionary[int, Dictionary] = {}
var orbs: Dictionary[int, Dictionary] = {}

var _rng := RandomNumberGenerator.new()
var _cfg: Dictionary = {}
var _timers: Dictionary[int, float] = {}
var _next_height: Dictionary[int, float] = {}
var _next_kind: Dictionary[int, String] = {}
var _next_orb_id: int = 1


## Configure for one round, after MatchScene has added towers and views.
func setup(p_scene: MatchScene, ctx: MatchContext) -> void:
	scene = p_scene
	sabotage = Registry.modes[ctx.mode_id].get("sabotage", false)
	_cfg = Registry.load_json(SpellCatalog.PATH).get("orb", {})
	_rng.seed = ctx.seed_value ^ 0x5E11
	for pid in ctx.player_ids:
		inventory[pid] = {"light": "", "dark": ""}
		_timers[pid] = ctx.rules.orb_interval_s
		_next_height[pid] = ctx.rules.orb_height_step_cells
		_next_kind[pid] = "light"
	selected_target = _first_opponent()
	var sync: MatchSync = Net.match_sync
	sync.orb_spawned.connect(_show_orb)
	sync.orb_removed.connect(_remove_orb)
	sync.orb_claimed.connect(_claim_orb)
	sync.inventory_received.connect(_set_inventory)
	sync.cast_requested.connect(_cast_host)
	sync.spell_applied.connect(_apply_effect)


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
		_schedule(delta)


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
	var effect: Spell = (load(Registry.spells[id].script) as GDScript).new()
	var target: Object = scene.mode.ctx.towers[victim]
	if not effect.can_cast(target):
		return
	var params: Dictionary = effect.prepare(target, _rng)
	effect.host_prepare(target, params)
	var strength: float = _strength(Registry.spells[id])
	_apply_effect(id, victim, params, strength)
	Net.match_sync.send_spell_effect(id, victim, params, strength)


func _schedule(delta: float) -> void:
	for pid in Match.player_ids:
		if pid in Match.left_players or orbs.has(pid):
			continue
		_timers[pid] -= delta
		var height: float = scene.mode.ctx.towers[pid].get_top_height_cells()
		if _timers[pid] > 0.0 and height < _next_height[pid]:
			continue
		var kind: String = _next_kind[pid]
		if not inventory[pid][kind].is_empty():
			kind = "dark" if kind == "light" else "light"
		if inventory[pid][kind].is_empty() and not SpellCatalog.pick(Registry.spells, kind,
				Match.disabled_spells, _rng).is_empty():
			_spawn(pid, kind, height)
		_timers[pid] = Match.rules.orb_interval_s
		_next_height[pid] = height + Match.rules.orb_height_step_cells
		_next_kind[pid] = "dark" if kind == "light" else "light"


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


func _set_inventory(pid: int, light: String, dark: String) -> void:
	inventory[pid] = {"light": light, "dark": dark}
	inventory_changed.emit()


func _cast_host(pid: int, kind: String, target: int) -> void:
	if not Match.is_authority() or Match.phase != Match.Phase.PLAYING or not (Match.spells_enabled or sabotage):
		return
	if kind.begins_with("sab_"):
		_sabotage_host(pid, kind, target)
		return
	if not inventory.has(pid) or kind not in ["light", "dark"]:
		return
	var id: String = inventory[pid][kind]
	if id.is_empty() or id in Match.disabled_spells or not Registry.spells.has(id):
		return
	var entry: Dictionary = Registry.spells[id]
	var targets: Array[int] = _targets(pid, target, entry.target)
	if targets.is_empty():
		return
	var effect: Spell = (load(entry.script) as GDScript).new()
	for victim in targets:
		var target_tower: Object = scene.mode.ctx.towers[victim]
		if not effect.can_cast(target_tower):
			return
		var params: Dictionary = effect.prepare(target_tower, _rng)
		effect.host_prepare(target_tower, params)
		params["caster"] = pid
		var strength: float = _strength(entry)
		_apply_effect(id, victim, params, strength)
		Net.match_sync.send_spell_effect(id, victim, params, strength)
	inventory[pid][kind] = ""
	Net.match_sync.send_inventory(pid, inventory[pid].light, inventory[pid].dark)
	inventory_changed.emit()


## Sabotage kinds: "sab_next" cycles the sender's item, "sab_send" buys + sends it to `target`.
func _sabotage_host(pid: int, kind: String, target: int) -> void:
	var mode := scene.mode as SabotageMode
	if not sabotage or mode == null or pid in Match.left_players:
		return
	if kind == "sab_next":
		mode.cycle_item(pid)
		return
	var id: String = mode.ready_item(pid)
	var targets: Array[int] = _targets(pid, target, "opponent")
	if id.is_empty() or targets.is_empty() or not Registry.spells.has(id):
		return
	var effect: Spell = (load(Registry.spells[id].script) as GDScript).new()
	if not effect.can_cast(mode.ctx.towers[targets[0]]):
		return
	var params: Dictionary = effect.prepare(mode.ctx.towers[targets[0]], _rng)
	effect.host_prepare(mode.ctx.towers[targets[0]], params)
	params["caster"] = pid
	_apply_effect(id, targets[0], params, 1.0)
	Net.match_sync.send_spell_effect(id, targets[0], params, 1.0)
	mode.spend(pid, targets[0])


func _apply_effect(id: String, victim: int, params: Dictionary, strength: float) -> void:
	spell_cast.emit(int(params.get("caster", -1)), id)
	if scene.towers.has(victim) and Registry.spells.has(id):
		scene.runtimes[victim].apply_spell(Registry.spells[id], params, strength)


func _targets(pid: int, chosen: int, target_rule: String) -> Array[int]:
	if target_rule == "self":
		return [pid] as Array[int]
	if target_rule == "opponent":
		return [chosen] as Array[int] if chosen in Match.player_ids and chosen != pid and chosen not in Match.left_players else [] as Array[int]
	var out: Array[int] = []
	for other in Match.player_ids:
		if other != pid and other not in Match.left_players:
			out.append(other)
	return out


func _first_opponent() -> int:
	for pid in Match.player_ids:
		if pid != Match.local_player_id:
			return pid
	return -1


func _strength(entry: Dictionary) -> float:
	var scale: float = float(entry.get("strength_by_difficulty", {}).get(Match.difficulty_id, 1.0))
	return scale * (Match.rules.dark_spell_strength if entry.type == "dark" else 1.0)
