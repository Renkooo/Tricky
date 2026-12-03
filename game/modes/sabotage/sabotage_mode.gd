class_name SabotageMode
extends RaceMode
## Race rules, no orbs. Clean placements (no piece of that tower dropped for `clean_delay_s`)
## earn points; points are spent on sabotage items sent to one opponent (SpellSystem does the
## targeting/cast over the normal MatchSync path, see docs/03 §3). Host-authoritative.

const ITEMS: Array[String] = ["bad_piece", "stone", "wheel", "clock"]
const LABELS: Dictionary[String, String] = {"bad_piece": "Bad piece", "stone": "Heavy stone",
		"wheel": "Wheel", "clock": "Clock"}

var points: Dictionary[int, int] = {}
var items: Array[String] = []
var _earned: Dictionary[int, int] = {}
var _spent: Dictionary[int, int] = {}
var _selected: Dictionary[int, int] = {}  ## index into `items`
var _pending: Dictionary[int, Array] = {}  ## settle times (elapsed) waiting out the clean delay
var _received: Dictionary[int, Dictionary] = {}
var _seq: int = 0  ## increases with every item sent (HUD toast key)


func setup(match_ctx: MatchContext) -> void:
	super(match_ctx)
	for item in ITEMS:
		if item != "wheel" or PieceDefs.Kind.get("WHEEL", -1) != -1:  # wheel piece comes from core
			items.append(item)
	for id in ctx.player_ids:
		points[id] = 0
		_earned[id] = 0
		_spent[id] = 0
		_selected[id] = 0
		_pending[id] = []


func on_piece_settled(player_id: int, piece_id: int) -> void:
	super(player_id, piece_id)
	_pending[player_id].append(elapsed)


## A drop cancels every settle still waiting out the clean delay.
func on_piece_dropped(player_id: int, _piece_id: int) -> void:
	_pending[player_id].clear()


func on_tick(delta: float) -> void:
	super(delta)
	var delay: float = ctx.get_float("clean_delay_s")
	for id in ctx.player_ids:
		var list: Array = _pending[id]
		while not list.is_empty() and elapsed - float(list[0]) >= delay:
			list.pop_front()
			points[id] += ctx.get_int("points_per_clean")
			_earned[id] += ctx.get_int("points_per_clean")


func item_id(player_id: int) -> String:
	return items[_selected[player_id]] if not items.is_empty() else ""


func item_cost(item: String) -> int:
	return int((ctx.mode_values.get("costs", {}) as Dictionary).get(item, 1))


func cycle_item(player_id: int) -> void:
	if not items.is_empty():
		_selected[player_id] = (_selected[player_id] + 1) % items.size()


## Spell id of the selected item if `player_id` can afford it, else "".
func ready_item(player_id: int) -> String:
	var item: String = item_id(player_id)
	return "sab_" + item if item != "" and points[player_id] >= item_cost(item) else ""


## Charges the selected item and records it for the victim's HUD (call after the effect was applied).
func spend(player_id: int, victim: int) -> void:
	var item: String = item_id(player_id)
	points[player_id] -= item_cost(item)
	_spent[player_id] += item_cost(item)
	_seq += 1
	_received[victim] = {"from": player_id, "item": LABELS[item], "seq": _seq}


func get_hud_state(player_id: int) -> Dictionary:
	var out: Dictionary = super(player_id)
	var item: String = item_id(player_id)
	out["points"] = points.get(player_id, 0)
	out["selected_item"] = LABELS.get(item, "")
	out["item_cost"] = item_cost(item) if item != "" else 0
	if _received.has(player_id):
		var r: Dictionary = _received[player_id]
		out["last_received"] = r
		out["notice"] = "%s sent you: %s" % [HudFormat.player_name(r.from, -1, 2), r.item]
	return out


func get_round_result() -> Dictionary:
	var out: Dictionary = super()
	for id: int in out:
		out[id]["points_earned"] = _earned[id]
		out[id]["points_spent"] = _spent[id]
	return out
