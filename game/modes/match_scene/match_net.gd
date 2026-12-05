class_name MatchNet
extends RefCounted
## Online glue of MatchScene: turns MatchSync signals into tower / mode calls and relays the HUD
## state from the host to the clients. Offline the sync signals simply come straight back.

const HUD_INTERVAL_S := 0.2  ## host -> clients HUD state rate (5 Hz)

## Host only: RemoteTowerProxy of every remote player (what the mode sees).
var proxies: Dictionary[int, RemoteTowerProxy] = {}

var _scene: MatchScene
var _hud_timer: float = 0.0


func _init(scene: MatchScene) -> void:
	_scene = scene


func connect_sync() -> void:
	var sync: MatchSync = Net.match_sync
	sync.settled_reported.connect(_on_settled)
	sync.dropped_reported.connect(_on_dropped)
	sync.height_reported.connect(_on_height)
	sync.eliminated.connect(_on_eliminated)
	sync.shift_up_received.connect(_on_shift_up)
	sync.remove_piece_received.connect(_on_remove_piece)
	sync.stop_spawning_received.connect(_on_stop_spawning)
	sync.hud_received.connect(_on_hud)
	sync.player_left.connect(_on_player_left)
	sync.slot_enabled_received.connect(_on_slot_enabled)


## Everybody: laser line on the remote towers. Host: HUD states to the clients.
func tick(delta: float) -> void:
	_apply_hold_pause()
	if not Match.online:
		return
	for id in _scene.views:
		var row: Variant = _scene.mode.get_hud_state(id).get("laser_row")
		_scene.views[id].laser_row = float(row) if row is float else INF
	_hud_timer -= delta
	if Net.is_host() and _hud_timer <= 0.0:
		_hud_timer = HUD_INTERVAL_S
		var states: Dictionary = {}
		for id in Match.player_ids:
			states[id] = _scene.mode.get_hud_state(id)
		Net.match_sync.send_hud(states)


## Finish-line hold (#28): a holding player's falling piece is frozen. The host's mode decides;
## clients read the same flag from the mirrored HUD state (5 Hz, so a client pauses <= 0.2 s late).
func _apply_hold_pause() -> void:
	var playing: bool = Match.phase == Match.Phase.PLAYING
	for id: int in _scene.towers:
		var t: Tower = _scene.towers[id]
		if is_instance_valid(t):
			t.set_hold_paused(playing and bool(_scene.mode.get_hud_state(id).get("holding", false)))


func _on_settled(pid: int, piece: int, top: float) -> void:
	if proxies.has(pid):
		proxies[pid].note_settled(piece, top)
	_scene.forward(pid, piece, true)


func _on_dropped(pid: int, piece: int) -> void:
	if proxies.has(pid):
		proxies[pid].note_dropped(piece)
	_scene.forward(pid, piece, false)


func _on_height(pid: int, h: float) -> void:
	if proxies.has(pid):
		proxies[pid].note_height(h)


func _on_eliminated(pid: int) -> void:
	if _scene.towers.has(pid):
		_scene.towers[pid].process_mode = Node.PROCESS_MODE_DISABLED
	if _scene.bots.has(pid):
		_scene.bots[pid].enabled = false


func _on_shift_up(pid: int, cells: int) -> void:
	if _scene.towers.has(pid):
		_scene.towers[pid].shift_up(cells)


func _on_remove_piece(pid: int, piece: int) -> void:
	if _scene.towers.has(pid):
		if _scene.mode is PuzzleMode:  # client: the host zapped our piece
			for p: SettledPiece in _scene.towers[pid].get_settled_pieces():
				if p.id == piece:
					ZapLightning.play_on_piece(p)
		_scene.towers[pid].remove_piece(piece)
	elif _scene.views.has(pid):
		_scene.views[pid].remove_piece(piece)


func _on_stop_spawning(pid: int) -> void:
	if _scene.towers.has(pid):
		_scene.towers[pid].spawning_enabled = false


func _on_hud(states: Dictionary) -> void:
	if _scene.mode is HudMirrorMode:
		(_scene.mode as HudMirrorMode).cache = states


func _on_player_left(pid: int) -> void:
	if Match.is_authority() and _scene.take_over(pid):
		return
	# Outside PLAYING Match.left_players holds it; MatchScene applies the list when PLAYING starts.
	if _scene.mode != null and Match.is_authority() and Match.phase == Match.Phase.PLAYING:
		_scene.mode.on_player_left(pid)


## Co-op: the host tells the tower's owner that a member left.
func _on_slot_enabled(tid: int, slot: int, on: bool) -> void:
	if _scene.towers.has(tid):
		_scene.towers[tid].set_slot_enabled(slot, on)
