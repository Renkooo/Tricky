class_name TowerBuilder
extends RefCounted
## Builds the towers of a MatchScene round: per player (race, ...) or per team (co-op) either a real
## Tower, or a RemoteTowerView (+ RemoteTowerProxy on the host). Also the host's take-over of a
## departed owner's tower. Fills the scene's `towers`, `views`, `runtimes`, `bots`, `slot_of_player`.

const _TOWER: PackedScene = preload("res://core/tower/tower.tscn")

var _scene: MatchScene


func _init(scene: MatchScene) -> void:
	_scene = scene


## Id of the tower `pid` plays on (the team's first member; the player itself without teams).
static func tower_id(ctx: MatchContext, pid: int) -> int:
	var t: int = ctx.team_of(pid)
	return int(ctx.teams[t][0]) if t >= 0 else pid


## One real tower / view for `group` (a team, or [id]) at column `x`.
func build(group: Array, x: float, ctx: MatchContext) -> void:
	var id: int = group[0]
	if not ctx.teams.is_empty():
		# Co-op: the owner simulates the team tower, everybody else watches it (docs/04 §8).
		if TeamOwner.peer_of(id) == Match.peer_of(Match.local_player_id) or not Match.online:
			add_tower(id, x, ctx, group)
		else:
			add_view(id, x, ctx)
	elif Match.online and id != Match.local_player_id and (not Match.is_authority() or Match.bot_skill(id).is_empty()):
		add_view(id, x, ctx)
	else:
		add_tower(id, x, ctx)


func add_tower(id: int, x: float, ctx: MatchContext, members: Array = []) -> void:
	var s: MatchScene = _scene
	var tower: Tower = _TOWER.instantiate()
	tower.position = Vector2(x, 0.0)
	var look: Dictionary = MatchCosmetics.set_skin(tower, id)
	s.add_child(tower)
	tower.setup(id, ctx.map, ctx.rules, ctx.seed_value, maxi(members.size(), 1))
	var runtime := SpellRuntime.new()
	tower.add_child(runtime)
	runtime.setup(tower)
	s.runtimes[id] = runtime
	tower.process_mode = Node.PROCESS_MODE_DISABLED  # frozen during the countdown
	var sync: MatchSync = Net.match_sync
	tower.piece_settled.connect(func(pid: int) -> void: sync.report_settled(id, pid, s.top_of(tower, pid)))
	tower.piece_dropped.connect(func(pid: int) -> void: sync.report_dropped(id, pid))
	tower.height_changed.connect(func(h: float) -> void: sync.report_height(id, h))
	tower.piece_removed.connect(func(pid: int) -> void: sync.send_remove_piece(id, pid))  # host: tell the clients
	s.fx.watch(tower, ctx.line("finish"))
	s.sfx.watch(tower, id)
	s.towers[id] = tower
	s.frames[id] = tower
	var hero: CharacterView = MatchCosmetics.add_character(tower, look, ctx.map)
	tower.piece_dropped.connect(func(_pid: int) -> void: hero.play(&"react"))
	for i in members.size():  # co-op: every member's entry points at the team tower
		s.towers[members[i]] = tower
		s.runtimes[members[i]] = runtime
		s.slot_of_player[members[i]] = i
	var lines := TowerLines.new()
	tower.add_child(lines)
	lines.setup(ctx, tower)
	s.lines.append(lines)
	Net.tower_sync.start(tower, id, members)  # offline too: control swap + crumble messages are wired here
	for i in maxi(members.size(), 1):
		var bid: int = members[i] if not members.is_empty() else id
		# Solo towers: bots live on the host. Team towers: on the owner (this peer, it built the tower).
		if (not members.is_empty() or Match.is_authority()) and not Match.bot_skill(bid).is_empty():
			var bot := BotInput.new()
			bot.slot = i
			bot.setup(tower, s.mode, Match.bot_skill(bid), ctx.seed_value + bid * 7919)
			bot.command.connect(func(cmd: int, arg: int) -> void:
				if not (Match.is_authority() and sync.route_command(bid, cmd, arg)):
					tower.handle_command(cmd, arg, i))
			s.add_child(bot)
			s.bots[bid] = bot


func add_view(id: int, x: float, ctx: MatchContext) -> void:
	var view := RemoteTowerView.new()
	view.origin_x = x
	var look: Dictionary = MatchCosmetics.set_skin(view, id)
	_scene.add_child(view)
	view.setup(id, ctx.map)
	view.finish_row = ctx.line("finish")
	MatchCosmetics.add_character(view, look, ctx.map)
	_scene.views[id] = view
	_scene.frames[id] = view
	Net.tower_sync.views[id] = view
	if Match.is_authority():
		_scene.net.proxies[id] = RemoteTowerProxy.new(id, view, Net.match_sync)


## The host turns a disconnected owner's last snapshot into a live bot tower (co-op: the leaver's slot
## becomes a bot, the other members keep playing through the host). False = nothing to take over.
func take_over(pid: int) -> bool:
	var s: MatchScene = _scene
	var ctx: MatchContext = Match.ctx
	if not Match.online or not Match.is_authority() or ctx == null:
		return false
	var tid: int = tower_id(ctx, pid)
	var members: Array = TeamOwner.team_of(pid)
	if not s.views.has(tid):
		return false
	if not members.is_empty() and TeamOwner.owner_of(members, Match.players, Match.host_owned_towers.has(tid)) != pid:
		return false  # a non-owner left: the owner just disables the slot
	var view: RemoteTowerView = s.views[tid]
	var pieces: Dictionary = view.latest_pieces()
	var falling_ids: Array = view.latest_falling_all().map(func(f: Dictionary) -> int: return int(f.id))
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
	if not members.is_empty():
		Match.host_owned_towers[tid] = true
	view.queue_free()
	s.views.erase(tid)
	s.frames.erase(tid)
	Net.tower_sync.views.erase(tid)
	s.net.proxies.erase(tid)
	add_tower(tid, x, ctx, members)
	var tower: Tower = s.towers[tid]
	tower.position.y = y
	tower.shift_cells = old_shift
	for i in maxi(members.size(), 1):
		tower.set_slot_enabled(i, false)  # frees the fresh pieces; re-enabled below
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
	for fid: int in falling_ids:
		next_id = maxi(next_id, fid + 1)
	tower._height = top
	tower._queue = PieceQueue.new(ctx.seed_value)  # slot 0 resumes; ponytail: other co-op slots restart their queue
	for i in next_id:
		tower._queue.pop()
	tower._next_id = next_id
	for i in maxi(members.size(), 1):
		var member: int = members[i] if not members.is_empty() else tid
		if member == pid or not Match.left_players.has(member):
			tower.set_slot_enabled(i, true)
	for id in ctx.player_ids:
		if tower_id(ctx, id) == tid:
			ctx.towers[id] = tower
	Match.left_players.erase(pid)
	if Match.phase == Match.Phase.PLAYING:
		tower.process_mode = Node.PROCESS_MODE_INHERIT
		s.bots[pid].enabled = true
	return true


## Union of all towers' ranges: lowest base .. highest spawn, centred between the towers.
static func frame_camera(cam: TowerCamera, frames: Dictionary[int, Node2D], stride_px: float, platform_px: float, scale_k: float) -> void:
	if frames.is_empty():
		return
	var bottom: float = -INF
	var top: float = INF
	for id in frames:
		var t: Node2D = frames[id]
		bottom = maxf(bottom, t.position.y + t.get_base_y())
		top = minf(top, t.position.y + t.get_spawn_top_y() - Tuning.camera_headroom_cells * Grid.CELL)
	var grid_w: float = stride_px - MatchScene.TOWER_GAP_CELLS * Grid.CELL
	var span: float = (frames.size() - 1) * stride_px + platform_px
	var center_x: float = ((frames.size() - 1) * stride_px + grid_w) * 0.5
	cam.frame_range(bottom, top, center_x, span + 2.0 * Tuning.camera_side_cells * Grid.CELL,
			MatchScene.HUD_TOP_PX * scale_k, MatchScene.HUD_BOTTOM_PX * scale_k)


static func platform_width_px(map: Dictionary) -> float:
	var lo: int = 1000000
	var hi: int = -1000000
	for c: Dictionary in map.get("platform", []):
		lo = mini(lo, int(c["x"]))
		hi = maxi(hi, int(c["x"]))
	return float(maxi(hi - lo + 1, 0)) * Grid.CELL

