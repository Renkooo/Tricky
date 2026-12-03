class_name MatchScene
extends Node2D
## Plays the rounds of Match (docs/03 §6): one Tower per player side by side, one shared camera
## framing the union of their ranges, the mode node, and the local player's input.
## The HUD (ui/hud/hud.gd) is mounted into %HudLayer and reads `mode`, `towers` and Match.
## Online (Match.online): the local player's tower and host-owned bots are real Towers (`towers`);
## the others are RemoteTowerViews (`views`). The host runs the mode for everybody (remote towers via
## RemoteTowerProxy); a client runs a HudMirrorMode that shows the host's HUD states. Gameplay events
## travel through Net.match_sync (offline it just calls back locally).

signal round_built  ## towers + mode of a new round exist (the HUD re-wires its modifier warnings)

const _TOWER: PackedScene = preload("res://core/tower/tower.tscn")
const TOWER_GAP_CELLS := 6  ## empty cells between neighbouring maps

var mode: GameMode
## Towers simulated on this machine: every player offline; local player and bots on the host online.
var towers: Dictionary[int, Tower] = {}
var views: Dictionary[int, RemoteTowerView] = {}  ## remote players (online)
var runtimes: Dictionary[int, SpellRuntime] = {}
var bots: Dictionary[int, BotInput] = {}
## Team modes: player id -> index in the team (= tower slot); every member of a team shares one Tower.
var slot_of_player: Dictionary[int, int] = {}
var chaos: ChaosScheduler  ## null unless mode.json "chaos": true
var spells: SpellSystem

var _frames: Dictionary[int, Node2D] = {}  ## towers + views (camera range: get_base_y / get_spawn_top_y)
var _net := MatchNet.new(self)
var _input: PlayerInput
var _cam: TowerCamera
var _stride_px: float = 0.0
var _platform_px: float = 0.0
var input_blocked: bool = false  ## the HUD's pause overlay is open (online it does not pause the tree)
var _over: bool = false
var _lines: Array[TowerLines] = []


func _ready() -> void:
	_cam = TowerCamera.new()
	add_child(_cam)
	_input = PlayerInput.new()
	_input.enabled = false
	_input.command.connect(_on_command)
	add_child(_input)
	Match.phase_changed.connect(_on_phase)
	_net.connect_sync()
	var hud := Hud.new()
	hud.scene = self
	%HudLayer.add_child(hud)
	if Match.phase == Match.Phase.COUNTDOWN:
		_build_round()


func _process(delta: float) -> void:
	if mode == null:
		return
	if Match.phase == Match.Phase.PLAYING and Match.is_authority():
		mode.on_tick(delta)
	_net.tick(delta)
	_frame_camera()


func _exit_tree() -> void:
	Net.tower_sync.stop()


func _on_phase(phase: int) -> void:
	if phase == Match.Phase.COUNTDOWN:
		_build_round()
	elif phase == Match.Phase.PLAYING:
		_set_towers_active(true)
		_input.enabled = true
		for bot: BotInput in bots.values():
			bot.enabled = true
		mode.on_round_start()
		_apply_left_players.call_deferred(mode)
	elif phase in [Match.Phase.ROUND_END, Match.Phase.MATCH_END]:
		_input.enabled = false  # a client learns the round is over from the host
		for bot: BotInput in bots.values():
			bot.enabled = false
		_set_towers_active(false)


## Departed players are out of every later round too (deferred: a mode may finish at once, which
## must not happen inside the PLAYING phase_changed emission).
func _apply_left_players(m: GameMode) -> void:
	if m != mode or not Match.is_authority():
		return
	for pid in Match.left_players:
		if Match.phase == Match.Phase.PLAYING:
			m.on_player_left(pid)


func _build_round() -> void:
	_clear()
	var ctx: MatchContext = Match.ctx
	var grid: Dictionary = ctx.map.get("grid", {})
	var width: float = float(grid.get("w", Tower.DEFAULT_GRID.x)) * Grid.CELL
	_stride_px = width + TOWER_GAP_CELLS * Grid.CELL
	_platform_px = _platform_width_px(ctx.map)
	var groups: Array = ctx.teams
	if groups.is_empty():
		groups = ctx.player_ids.map(func(i: int) -> Array: return [i])
	for i in groups.size():
		var id: int = groups[i][0]
		if not ctx.teams.is_empty():  # online co-op (views of teammates) is the net agent's task
			_add_tower(id, i * _stride_px, ctx, groups[i])
		elif Match.online and id != Match.local_player_id and (not Match.is_authority() or Match.bot_skill(id).is_empty()):
			_add_view(id, i * _stride_px, ctx)
		else:
			_add_tower(id, i * _stride_px, ctx)
	if Match.is_authority():
		for id in ctx.player_ids:
			ctx.towers[id] = towers[id] if towers.has(id) else _net.proxies[id]
		var script: GDScript = load(Registry.modes[ctx.mode_id]["script"])
		mode = script.new()
	else:
		mode = HudMirrorMode.new()
	add_child(mode)
	mode.setup(ctx)
	if Match.spells_enabled or Registry.modes[ctx.mode_id].get("sabotage", false):
		spells = SpellSystem.new()
		add_child(spells)
		spells.setup(self, ctx)
	for bot: BotInput in bots.values():
		bot.mode = mode
		bot.spell_system = spells
	if Registry.modes[ctx.mode_id].get("chaos", false):
		chaos = ChaosScheduler.new()
		add_child(chaos)
		chaos.setup(self, ctx)
	for l in _lines:
		l.mode = mode
	mode.round_finished.connect(_on_round_finished)
	mode.player_eliminated.connect(Net.match_sync.send_eliminated)
	_over = false
	_cam.position = Vector2.ZERO
	_frame_camera()
	round_built.emit()


func _add_tower(id: int, x: float, ctx: MatchContext, members: Array = []) -> void:
	var tower: Tower = _TOWER.instantiate()
	tower.position = Vector2(x, 0.0)
	add_child(tower)
	tower.setup(id, ctx.map, ctx.rules, ctx.seed_value, maxi(members.size(), 1))
	var runtime := SpellRuntime.new()
	tower.add_child(runtime)
	runtime.setup(tower)
	runtimes[id] = runtime
	tower.process_mode = Node.PROCESS_MODE_DISABLED  # frozen during the countdown
	var sync: MatchSync = Net.match_sync
	tower.piece_settled.connect(func(pid: int) -> void: sync.report_settled(id, pid, _top_of(tower, pid)))
	tower.piece_dropped.connect(func(pid: int) -> void: sync.report_dropped(id, pid))
	tower.height_changed.connect(func(h: float) -> void: sync.report_height(id, h))
	tower.piece_removed.connect(func(pid: int) -> void: sync.send_remove_piece(id, pid))  # host: tell the clients
	towers[id] = tower
	_frames[id] = tower
	for s in members.size():  # co-op: every member's entry points at the team tower
		towers[members[s]] = tower
		runtimes[members[s]] = runtime
		slot_of_player[members[s]] = s
	var lines := TowerLines.new()
	tower.add_child(lines)
	lines.setup(ctx, tower)
	_lines.append(lines)
	Net.tower_sync.start(tower, id)  # offline too: control swap + crumble messages are wired here
	for s in maxi(members.size(), 1):
		var bid: int = members[s] if not members.is_empty() else id
		if Match.is_authority() and not Match.bot_skill(bid).is_empty():
			var bot := BotInput.new()
			bot.slot = s
			bot.setup(tower, mode, Match.bot_skill(bid), ctx.seed_value + bid * 7919)
			bot.command.connect(func(cmd: int, arg: int) -> void:
				if not Net.match_sync.route_command(bid, cmd, arg):
					tower.handle_command(cmd, arg, s))
			add_child(bot)
			bots[bid] = bot


func _add_view(id: int, x: float, ctx: MatchContext) -> void:
	var view := RemoteTowerView.new()
	view.origin_x = x
	add_child(view)
	view.setup(id, ctx.map)
	view.finish_row = ctx.line("finish")
	views[id] = view
	_frames[id] = view
	Net.tower_sync.views[id] = view
	if Match.is_authority():
		_net.proxies[id] = RemoteTowerProxy.new(id, view, Net.match_sync)


## The host turns a disconnected player's last settled snapshot into a live bot tower.
func take_over(pid: int) -> bool:
	if not Match.online or not Match.is_authority() or not views.has(pid):
		return false
	var view: RemoteTowerView = views[pid]
	var pieces: Dictionary = view.latest_pieces()
	var falling: Dictionary = view.latest_falling()
	var x: float = view.origin_x
	var y: float = view.position.y
	var old_shift: int = int(roundf(-y / Grid.CELL))
	var material_ids: Array[String] = MaterialDB.ids()
	for player in Match.players:
		if int(player.player_id) == pid:
			player.peer_id = -pid - 1
			player.name = "Medium Bot"
			player.is_bot = true
			player.bot_skill = "medium"
	view.queue_free()
	views.erase(pid)
	_frames.erase(pid)
	Net.tower_sync.views.erase(pid)
	_net.proxies.erase(pid)
	_add_tower(pid, x, Match.ctx)
	var tower: Tower = towers[pid]
	tower.position.y = y
	tower.shift_cells = old_shift
	if tower.current_piece() != null:
		tower.current_piece().queue_free()
		tower._current = null
	var top: float = 0.0
	var next_id: int = 0
	for id: int in pieces:
		var data: Dictionary = pieces[id]
		if int(data.kind) < 0:
			continue
		var material: String = material_ids[clampi(int(data.material), 0, material_ids.size() - 1)]
		var settled: SettledPiece = (load("res://core/piece/settled_piece.tscn") as PackedScene).instantiate()
		settled.setup(id, int(data.kind), int(data.rot_index), Match.rules,
				Transform2D(float(data.rot), Vector2(float(data.x), float(data.y))),
				Vector2.ZERO, material, int(data.variant))
		tower.add_child(settled)
		tower._settled.append(settled)
		top = maxf(top, float(data.top))
		next_id = maxi(next_id, id + 1)
	if not falling.is_empty():
		next_id = maxi(next_id, int(falling.id) + 1)
	tower._height = top
	tower._queue = PieceQueue.new(Match.ctx.seed_value)
	for i in next_id:
		tower._queue.pop()
	tower._next_id = next_id
	tower._spawn_next()
	Match.ctx.towers[pid] = tower
	Match.left_players.erase(pid)
	if Match.phase == Match.Phase.PLAYING:
		tower.process_mode = Node.PROCESS_MODE_INHERIT
		bots[pid].enabled = true
	return true


func _top_of(tower: Tower, piece_id: int) -> float:
	for p in tower.get_settled_pieces():
		if p.id == piece_id:
			return p.top_cells()
	return 0.0


func forward(player_id: int, piece_id: int, settled: bool) -> void:
	if Match.phase != Match.Phase.PLAYING or _over:
		return
	if settled:
		mode.on_piece_settled(player_id, piece_id)
	else:
		mode.on_piece_dropped(player_id, piece_id)


func _on_command(cmd: int, arg: int) -> void:
	if Match.phase == Match.Phase.PLAYING and not input_blocked and towers.has(Match.local_player_id):
		match cmd:
			PlayerInput.Cmd.CAST_LIGHT:
				if spells != null:
					spells.cast("sab_next" if spells.sabotage else "light")
			PlayerInput.Cmd.CAST_DARK:
				if spells != null:
					spells.cast("sab_send" if spells.sabotage else "dark")
			PlayerInput.Cmd.SELECT_TARGET:
				if spells != null:
					spells.select_slot(arg)
			_:
				if not Net.match_sync.route_command(Match.local_player_id, cmd, arg):
					towers[Match.local_player_id].handle_command(cmd, arg, slot_of_player.get(Match.local_player_id, 0))


func _on_round_finished(ranking: Array[int]) -> void:
	_over = true
	_input.enabled = false
	_set_towers_active(false)
	Match.report_round_finished(ranking, mode.get_round_result())


func _set_towers_active(on: bool) -> void:
	var pm: Node.ProcessMode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	for id in towers:
		towers[id].process_mode = pm


func _clear() -> void:
	if chaos != null:
		chaos.teardown()
		chaos.queue_free()
		chaos = null
	if spells != null:
		spells.teardown()
		spells.queue_free()
		spells = null
	for id in towers:
		towers[id].queue_free()
	towers = {}
	slot_of_player.clear()
	for bot: BotInput in bots.values():
		bot.queue_free()
	bots.clear()
	runtimes.clear()
	for id in views:
		views[id].queue_free()
	views = {}
	_frames = {}
	_net.proxies.clear()
	_lines.clear()
	Net.tower_sync.stop()
	if mode != null:
		mode.queue_free()
		mode = null


## Union of all towers' ranges: lowest base .. highest spawn, centred between the towers.
func _frame_camera() -> void:
	if _frames.is_empty():
		return
	var bottom: float = -INF
	var top: float = INF
	for id in _frames:
		var t: Node2D = _frames[id]
		bottom = maxf(bottom, t.position.y + t.get_base_y())
		top = minf(top, t.position.y + t.get_spawn_top_y() - Tuning.camera_headroom_cells * Grid.CELL)
	var grid_w: float = _stride_px - TOWER_GAP_CELLS * Grid.CELL
	var span: float = (_frames.size() - 1) * _stride_px + _platform_px
	var center_x: float = ((_frames.size() - 1) * _stride_px + grid_w) * 0.5
	_cam.frame_range(bottom, top, center_x, span + 2.0 * Tuning.camera_side_cells * Grid.CELL)


func _platform_width_px(map: Dictionary) -> float:
	var lo: int = 1000000
	var hi: int = -1000000
	for c: Dictionary in map.get("platform", []):
		lo = mini(lo, int(c["x"]))
		hi = maxi(hi, int(c["x"]))
	return float(maxi(hi - lo + 1, 0)) * Grid.CELL

