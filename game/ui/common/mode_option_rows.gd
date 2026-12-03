class_name ModeOptionRows
extends VBoxContainer
## Mode-specific dropdowns driven by the small `DEFS` table: `team_size` (modes with `teams: true`)
## and mode.json `defaults` keys such as chaos `base_goal`. `values()` is a cfg fragment:
## {team_size?, mode_values: {key: value}}.

signal changed

## key -> {label, values, names}. Shown when mode.json `teams` (team_size) / `defaults` has the key.
const DEFS: Dictionary = {
	"team_size": {"label": "OPT_TEAM_SIZE", "values": [2, 3], "names": ["2", "3"]},
	"base_goal": {"label": "OPT_BASE_GOAL", "values": ["race", "survival"], "names": ["MODE_RACE", "MODE_SURVIVAL"]},
}

var _opts: Dictionary[String, OptionButton] = {}
var _readonly: bool = false


## Option keys that apply to `mode_def` (pure; used by tests).
static func keys_for(mode_def: Dictionary, with_teams: bool = true) -> Array[String]:
	var out: Array[String] = []
	for k: String in DEFS:
		if k == "team_size":
			if with_teams and mode_def.get("teams", false):
				out.append(k)
		elif (mode_def.get("defaults", {}) as Dictionary).has(k):
			out.append(k)
	return out


## Rebuilds the rows for `mode_def`; keeps the current choice of keys that still apply.
func set_mode(mode_def: Dictionary, with_teams: bool = true) -> void:
	var old: Dictionary = values()
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_opts.clear()
	for k in keys_for(mode_def, with_teams):
		var def: Dictionary = DEFS[k]
		var l := Label.new()
		l.text = tr(def.label)
		add_child(l)
		var o := OptionButton.new()
		for n: String in def.names:
			o.add_item(tr(n) if n.begins_with("MODE_") else n)
		var dflt: Variant = (mode_def.get("defaults", {}) as Dictionary).get(k)
		o.select(maxi((def.values as Array).find(dflt), 0))
		o.disabled = _readonly
		o.item_selected.connect(func(_i: int) -> void: changed.emit())
		add_child(o)
		_opts[k] = o
	show_values(old)


func values() -> Dictionary:
	var out: Dictionary = {}
	var mv: Dictionary = {}
	for k: String in _opts:
		var v: Variant = DEFS[k].values[_opts[k].selected]
		if k == "team_size":
			out["team_size"] = v
		else:
			mv[k] = v
	out["mode_values"] = mv
	return out


## Selects the choices in `d` ({team_size?, mode_values?}); unknown / missing keys are skipped.
func show_values(d: Dictionary) -> void:
	var mv: Dictionary = d.get("mode_values", {})
	for k: String in _opts:
		var v: Variant = d.get("team_size") if k == "team_size" else mv.get(k)
		var i: int = (DEFS[k].values as Array).find(v)
		if i >= 0:
			_opts[k].select(i)


func set_readonly(v: bool) -> void:
	_readonly = v
	for o: OptionButton in _opts.values():
		o.disabled = v
