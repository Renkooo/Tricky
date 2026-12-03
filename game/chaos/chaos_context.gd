class_name ChaosContext
extends RefCounted
## What one chaos event may touch: ONE local tower, its SpellRuntime and the event's params.

var tower: Tower
var runtime: SpellRuntime  ## may be null (tests); spell-backed events then do nothing
var player_id: int = -1
var params: Dictionary = {}
var config: Dictionary = {}  ## chaos_list.json "params"
var strength: float = 1.0
var duration: float = 0.0
var primary: bool = true  ## true for exactly one tower per event: once-per-peer actions (control swap)
var state: Dictionary = {}  ## scratch space apply() leaves for revert()


## Run a timed spell (wind, earthquake, darkness) on this tower for the event's duration.
func run_spell(spell_id: String, spell_params: Dictionary = {}) -> void:
	if runtime == null or not Registry.spells.has(spell_id):
		return
	var entry: Dictionary = Registry.spells[spell_id].duplicate(true)
	entry["duration"] = duration
	runtime.apply_spell(entry, spell_params, strength)


## Stop a spell started by run_spell.
func end_spell(spell_id: String) -> void:
	if runtime != null and runtime._active.has(spell_id):  # ponytail: SpellRuntime has no public stop
		runtime._end(spell_id)
