class_name MatchScene
extends Node2D
## Plays the rounds of Match (docs/03 §6): one Tower per player side by side, one shared camera
## framing the union of their ranges, the mode node, and the local player's input.
## The HUD (ui/hud/hud.gd) is mounted into %HudLayer and reads `mode`, `towers` and Match.
## Online (Match.online): the local player's tower and host-owned bots are real Towers (`towers`);
## the others are RemoteTowerViews (`views`). Co-op: a team tower is real on its owner only (TeamOwner). The host runs the mode for everybody (remote towers via
## RemoteTowerProxy); a client runs a HudMirrorMode that shows the host's HUD states. Gameplay events
## travel through Net.match_sync (offline it just calls back locally).

signal round_built  ## towers + mode of a new round exist (the HUD re-wires its modifier warnings)

const HUD_TOP_PX := 100.0  ## screen px (at 1080p) kept free under the top bar and above the TowerCards
const HUD_BOTTOM_PX := 150.0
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

var frames: Dictionary[int, Node2D] = {}  ## towers + views (camera range: get_base_y / get_spawn_top_y)
var net := MatchNet.new(self)
var _builder := TowerBuilder.new(self)
var _input: PlayerInput
var _cam: TowerCamera
var _stride_px: float = 0.0
var _platform_px: float = 0.0
var input_blocked: bool = false  ## the HUD's pause overlay is open (online it does not pause the tree)
var _over: bool = false
var lines: Array[TowerLines] = []
var fx := EffectsDirector.new()  ## dust / poof / confetti / finish glow (assets/effects)
var sfx := MatchAudio.new()  ## gameplay sounds (assets/audio)
var _bg := BackgroundView.new()  ## painted parallax behind everything (CanvasLayer -10)


func _ready() -> void:
	var bg_layer := CanvasLayer.new()
	bg_layer.layer = -10
	bg_layer.add_child(_bg)
	add_child(bg_layer)
	fx.z_index = 10
	add_child(fx)
	add_child(sfx)
	_cam = TowerCamera.new()
	add_child(_cam)
	_input = PlayerInput.new()
	_input.enabled = false
	_input.command.connect(_on_command)
	add_child(_input)
	Match.phase_changed.connect(_on_phase)
	net.connect_sync()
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
	net.tick(delta)
	_frame_camera()


func _exit_tree() -> void:
	Audio.play_music(Audio.MENU_MUSIC)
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
	var bg_id: String = BackgroundView.resolve(String(ctx.map.get("background", "")))
	if bg_id != _bg.id:
		_bg.setup(bg_id)
	Audio.play_music(StringName(String(_bg.data.get("music", ""))))
	var grid: Dictionary = ctx.map.get("grid", {})
	var width: float = float(grid.get("w", Tower.DEFAULT_GRID.x)) * Grid.CELL
	_stride_px = width + TOWER_GAP_CELLS * Grid.CELL
	_platform_px = _platform_width_px(ctx.map)
	var groups: Array = ctx.teams
	if groups.is_empty():
		groups = ctx.player_ids.map(func(i: int) -> Array: return [i])
	for i in groups.size():
		_builder.build(groups[i], i * _stride_px, ctx)
	if Match.is_authority():
		for id in ctx.player_ids:
			ctx.towers[id] = towers[id] if towers.has(id) else net.proxies[TowerBuilder.tower_id(ctx, id)]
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
		sfx.watch_spells(spells)
	for bot: BotInput in bots.values():
		bot.mode = mode
		bot.spell_system = spells
	if Registry.modes[ctx.mode_id].get("chaos", false):
		chaos = ChaosScheduler.new()
		add_child(chaos)
		chaos.setup(self, ctx)
	for l in lines:
		l.mode = mode
	mode.round_finished.connect(_on_round_finished)
	mode.player_eliminated.connect(Net.match_sync.send_eliminated)
	_over = false
	_cam.position = Vector2.ZERO
	_frame_camera()
	round_built.emit()


## The host turns a disconnected owner's last snapshot into a live bot tower (see TowerBuilder).
func take_over(pid: int) -> bool:
	return _builder.take_over(pid)


func top_of(tower: Tower, piece_id: int) -> float:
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
	var lp: int = Match.local_player_id
	if Match.phase == Match.Phase.PLAYING and not input_blocked and (towers.has(lp) or Match.ctx.team_of(lp) >= 0):
		MatchAudio.command(cmd)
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
				if not Net.match_sync.route_command(lp, cmd, arg) and towers.has(lp):
					towers[lp].handle_command(cmd, arg, slot_of_player.get(lp, 0))


func _on_round_finished(ranking: Array[int]) -> void:
	_over = true
	_input.enabled = false
	_set_towers_active(false)
	MatchCosmetics.celebrate(frames, ranking)
	fx.confetti(frames, ranking)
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
	frames = {}
	net.proxies.clear()
	lines.clear()
	Net.tower_sync.stop()
	if mode != null:
		mode.queue_free()
		mode = null


## Union of all towers' ranges: lowest base .. highest spawn, centred between the towers.
func _frame_camera() -> void:
	if frames.is_empty():
		return
	var bottom: float = -INF
	var top: float = INF
	for id in frames:
		var t: Node2D = frames[id]
		bottom = maxf(bottom, t.position.y + t.get_base_y())
		top = minf(top, t.position.y + t.get_spawn_top_y() - Tuning.camera_headroom_cells * Grid.CELL)
	var scale_k: float = get_viewport_rect().size.y / 1080.0  # HUD design size
	var grid_w: float = _stride_px - TOWER_GAP_CELLS * Grid.CELL
	var span: float = (frames.size() - 1) * _stride_px + _platform_px
	var center_x: float = ((frames.size() - 1) * _stride_px + grid_w) * 0.5
	_cam.frame_range(bottom, top, center_x, span + 2.0 * Tuning.camera_side_cells * Grid.CELL,
			HUD_TOP_PX * scale_k, HUD_BOTTOM_PX * scale_k)


func _platform_width_px(map: Dictionary) -> float:
	var lo: int = 1000000
	var hi: int = -1000000
	for c: Dictionary in map.get("platform", []):
		lo = mini(lo, int(c["x"]))
		hi = maxi(hi, int(c["x"]))
	return float(maxi(hi - lo + 1, 0)) * Grid.CELL

