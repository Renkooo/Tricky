class_name BotHints
extends RefCounted
## M6 additions to the mode's AI hints (weights come from bot_profiles.json "modifiers"):
## see-saw balance about the pivot, crumble columns to avoid, battle-royale "don't be lowest",
## co-op slot zone + teammate's columns. Pure reads of tower / mode, no state.


static func extend(hints: Dictionary, tower: Tower, mode: GameMode, slot: int, map: Dictionary,
		mods: Dictionary) -> void:
	var w: Dictionary = (hints.weights as Dictionary).duplicate()
	hints["weights"] = w
	var pivot: float = BotHeightmap.pivot_col(map)
	if pivot >= 0.0:  # keep the centre of mass over the pivot; lean against the current tilt
		w.merge(mods.get("seesaw", {}), true)
		hints["pivot"] = pivot
		hints["middle"] = pivot - tower.platform_angle() * float(w.get("tilt_gain", 0.0))
	var risky: Dictionary = BotHeightmap.crumble_cols(map)
	if not risky.is_empty():
		hints["risky"] = risky
		w.merge(mods.get("crumble", {}), true)
	if bool(hints.get("prefer_height", false)):
		if is_behind(tower, mode, float(mods.get("behind_margin", 1.0))):
			w.merge(mods.get("behind", {}), true)
		var low: float = lowest_other(tower, mode)  # battle royale: stay just above the lowest rival, tall towers topple
		if low < INF and mods.has("lead_cells"):
			hints["ceiling"] = low + float(mods.lead_cells)
			w["ceiling"] = float(mods.get("ceiling_weight", 3.0))
	if tower.slot_count() > 1:
		_coop(hints, tower, slot, map, mods, w)


static func target_key(slot: int) -> String:
	return "bot_target_%d" % slot


## Height of the lowest other tower (cells), INF when alone.
static func lowest_other(tower: Tower, mode: GameMode) -> float:
	var low: float = INF
	for other: Object in mode.ctx.towers.values():
		if other != tower and other.has_method("get_top_height_cells"):
			low = minf(low, float(other.get_top_height_cells()))
	return low


## Battle royale: we are already `lead_cells` above the lowest rival, so let pieces fall at their own
## speed (no hard/soft drop): fewer pieces stacked, the tower stays low enough not to topple.
static func should_pace(tower: Tower, mode: GameMode, mods: Dictionary) -> bool:
	if not mods.has("lead_cells") or not bool(mode.get_ai_hints(tower.player_id).get("prefer_height", false)):
		return false
	return tower.get_top_height_cells() >= lowest_other(tower, mode) + float(mods.lead_cells)


## True when no other tower is clearly lower than ours (we risk being the lowest).
static func is_behind(tower: Tower, mode: GameMode, margin: float) -> bool:
	var low: float = lowest_other(tower, mode)
	return low < INF and tower.get_top_height_cells() <= low + margin


static func _coop(hints: Dictionary, tower: Tower, slot: int, map: Dictionary, mods: Dictionary,
		w: Dictionary) -> void:
	w.merge(mods.get("coop", {}), true)
	var span: Vector2 = BotHeightmap.platform_span(map)
	var n: int = tower.slot_count()
	var part: float = (span.y - span.x) / float(n)
	hints["zone"] = Vector2(span.x + part * slot, span.x + part * (slot + 1))
	var reserved: Dictionary = {}
	for other in n:
		var piece: ControlledPiece = tower.current_piece(other) if other != slot else null
		if piece == null:
			continue
		var first: int = roundi(piece.position.x / Grid.HALF_CELL)
		var last: int = first + 2 * PieceDefs.box_size(piece.kind, piece.variant)
		var target: Array = tower.get_meta(target_key(other), [])  # [first col, end col, piece id]
		if target.size() == 3 and int(target[2]) == piece.id:  # the teammate's chosen landing columns
			first = mini(first, int(target[0]))
			last = maxi(last, int(target[1]))
		for col in range(first, last):
			reserved[col] = true
	hints["reserved"] = reserved
