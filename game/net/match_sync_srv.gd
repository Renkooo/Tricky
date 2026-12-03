class_name MatchSyncSrv
extends Node
## Host-side receivers of client -> host RPCs (validated against the sender). Child of MatchSync (so the RPC path stays under /root/Net/Sync); public API is MatchSync.

@onready var sync: MatchSync = get_parent()


func _ready() -> void:
	Net.peer_left.connect(_on_peer_left)


func _on_peer_left(peer: int) -> void:
	var pid: int = Match.player_of_peer(peer)
	if Match.online and Net.is_host() and pid >= 0:
		print("[match_sync] player %d (peer %d) disconnected; host handing tower to bot" % [pid, peer])
		Match.mark_left(pid)
		sync.player_left.emit(pid)


func _sender_is(pid: int) -> bool:
	return Net.is_host() and TeamOwner.owns(Match.player_of_peer(multiplayer.get_remote_sender_id()), pid)


@rpc("any_peer", "reliable")
func _srv_settled(pid: int, piece_id: int, top_cells: float) -> void:
	if _sender_is(pid):
		sync.settled_reported.emit(pid, piece_id, top_cells)


@rpc("any_peer", "reliable")
func _srv_dropped(pid: int, piece_id: int) -> void:
	if _sender_is(pid):
		sync.dropped_reported.emit(pid, piece_id)


@rpc("any_peer", "reliable")
func _srv_height(pid: int, height: float) -> void:
	if _sender_is(pid):
		sync.height_reported.emit(pid, height)


@rpc("any_peer", "reliable")
func _srv_orb_claim(pid: int, orb_id: int) -> void:
	if _sender_is(pid):
		sync.orb_claimed.emit(pid, orb_id)


@rpc("any_peer", "reliable")
func _srv_spell_cast(pid: int, kind: String, target: int) -> void:
	if _sender_is(pid):
		sync.cast_requested.emit(pid, kind, target)


@rpc("any_peer", "reliable")
func _srv_crumbled(pid: int, x: int, y: int) -> void:
	if _sender_is(pid):
		sync.announce_crumbled(pid, x, y)


@rpc("any_peer", "reliable")
func _srv_command(cmd: int, arg: int) -> void:
	if not Net.is_host() or not ControlSwap.swappable(cmd):
		return
	var src: int = Match.player_of_peer(multiplayer.get_remote_sender_id())
	if src >= 0:
		var dest: int = sync.swap.target(src)
		if dest != src or TeamOwner.peer_of(src) != multiplayer.get_remote_sender_id():
			sync.deliver(dest, cmd, arg)
