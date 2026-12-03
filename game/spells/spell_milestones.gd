class_name SpellMilestones
extends RefCounted
## Spell milestone lines (docs/02 §6): at every 1/N of the goal (not at 100 %) a player gets a random
## spell per listed type, each only into an EMPTY slot. Pure logic; SpellSystem runs it on the host.
## Mode key `spell_lines` in mode.json: {"by": "height"|"pieces"|"base_goal", "goal": "finish"|"laser",
## "types": ["light","dark"]}. `base_goal` (Chaos) = height of the base mode's goal when it is "race",
## else pieces. N = RuleSet.spell_lines (0 = off).

var by: String = ""
var types: Array[String] = []
var goal: float = 0.0
var rows: Array[float] = []  ## progress value (cells or pieces) of each line
var _done: Dictionary[int, int] = {}  ## player id -> number of lines already triggered


## Inactive (`by == ""`) when lines are off for this rules / mode / lobby setting.
static func create(mode_def: Dictionary, ctx: MatchContext, spells_on: bool) -> SpellMilestones:
	var m := SpellMilestones.new()
	var cfg: Variant = mode_def.get("spell_lines")
	var n: int = ctx.rules.spell_lines
	if not spells_on or n < 2 or not cfg is Dictionary:
		return m
	var by_key: String = str(cfg.get("by", ""))
	var goal_key: String = str(cfg.get("goal", "finish"))
	if by_key == "base_goal":
		by_key = "height" if str(ctx.mode_values.get("base_goal", "race")) == "race" else "pieces"
		goal_key = "finish"
	if by_key not in ["height", "pieces"]:
		return m
	var goal: float = ctx.line(goal_key) if by_key == "height" else float(ctx.mode_values.get("pieces", 0))
	if not is_finite(goal) or goal <= 0.0:
		return m
	m.goal = goal
	for t: Variant in cfg.get("types", ["light", "dark"]):
		if str(t) in ["light", "dark"]:
			m.types.append(str(t))
	for i in range(1, n):
		m.rows.append(goal * float(i) / float(n))
	m.by = by_key
	return m


func active() -> bool:
	return by != "" and not types.is_empty()


## Lines newly reached by `progress` (indices, ascending). Each index is returned once per player.
func advance(pid: int, progress: float) -> Array[int]:
	var out: Array[int] = []
	var i: int = _done.get(pid, 0)
	while i < rows.size() and progress >= rows[i]:
		out.append(i)
		i += 1
	_done[pid] = i
	return out


func claimed(pid: int) -> int:
	return _done.get(pid, 0)


## Fills empty slots of `inv` ({light, dark}) with random enabled spells; returns {kind: id} filled.
func grant(inv: Dictionary, spells: Dictionary[String, Dictionary], disabled: Array, rng: RandomNumberGenerator) -> Dictionary:
	var got: Dictionary = {}
	for kind in types:
		if not String(inv.get(kind, "")).is_empty():
			continue
		var id: String = SpellCatalog.pick(spells, kind, disabled, rng)
		if not id.is_empty():
			inv[kind] = id
			got[kind] = id
	return got
