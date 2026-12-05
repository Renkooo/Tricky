class_name NetTraffic
extends RefCounted
## Dev latency / loss simulation for unreliable sends plus payload byte counters (Net owns one).

const STATS_WINDOW_S := 1.0

var latency_ms: int = 0
var loss_pct: float = 0.0
var max_packet: int = 0  ## largest single unreliable payload sent (bytes), for the MTU bound

var _delayed: Array[Dictionary] = []
var _tx_total: int = 0
var _rx_total: int = 0
var _win_start: int = 0
var _win_tx: int = 0
var _win_rx: int = 0
var _tx_bps: float = 0.0
var _rx_bps: float = 0.0


func set_sim(p_latency_ms: int, p_loss_pct: float) -> void:
	latency_ms = maxi(p_latency_ms, 0)
	loss_pct = clampf(p_loss_pct, 0.0, 100.0)


## True when the simulated loss eats this packet.
func drops() -> bool:
	return loss_pct > 0.0 and randf() * 100.0 < loss_pct


## Queues a send for `latency_ms` later (due times are monotonic).
func delay(node: Node, method: StringName, to_peer: int, args: Array) -> void:
	_delayed.append({"due": Time.get_ticks_msec() + latency_ms, "node": node, "method": method,
			"peer": to_peer, "args": args})


func clear() -> void:
	_delayed.clear()


func note_tx(bytes: int, packet: int = 0) -> void:
	max_packet = maxi(max_packet, packet)
	_tx_total += bytes
	_win_tx += bytes


func note_rx(bytes: int) -> void:
	_rx_total += bytes
	_win_rx += bytes


func stats() -> Dictionary:
	return {"tx_bps": _tx_bps, "rx_bps": _rx_bps, "tx_total": _tx_total, "rx_total": _rx_total, "max_packet": max_packet}


## Updates the bandwidth window; returns the delayed sends that are due now.
func tick() -> Array[Dictionary]:
	var now: int = Time.get_ticks_msec()
	if now - _win_start >= int(STATS_WINDOW_S * 1000.0):
		var secs: float = (now - _win_start) / 1000.0
		_tx_bps = _win_tx / secs
		_rx_bps = _win_rx / secs
		_win_start = now
		_win_tx = 0
		_win_rx = 0
	var due: Array[Dictionary] = []
	while not _delayed.is_empty() and _delayed[0].due <= now:
		due.append(_delayed.pop_front())
	return due
