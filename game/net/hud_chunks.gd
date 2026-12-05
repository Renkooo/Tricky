class_name HudChunks
extends RefCounted
## Splits the HUD state dictionary {player_id: state} into pieces that fit one unreliable packet
## (docs/04 §3). Clients merge the pieces again (MatchSyncClient._cl_hud).

const MAX_BYTES := 1000  ## payload bound per chunk (MTU ~1400 minus RPC / ENet headers)


## Chunks in player order; each is a Dictionary, never larger than MAX_BYTES unless one state alone is.
static func split(states: Dictionary, max_bytes: int = MAX_BYTES) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var cur: Dictionary = {}
	var size: int = 8
	for pid: Variant in states:
		var n: int = var_to_bytes(states[pid]).size() + 8
		if not cur.is_empty() and size + n > max_bytes:
			out.append(cur)
			cur = {}
			size = 8
		cur[pid] = states[pid]
		size += n
	if not cur.is_empty() or out.is_empty():
		out.append(cur)
	return out


## Host: sends the states as numbered unreliable chunks to every client.
static func send(target: Node, states: Dictionary) -> void:
	var chunks: Array[Dictionary] = split(states)
	for i in chunks.size():
		Net.send_unreliable(target, &"_cl_hud", 0, [chunks[i], i, chunks.size()])
