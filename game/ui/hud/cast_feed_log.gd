class_name CastFeedLog
extends RefCounted
## Pure state of the cast toast list: de-duplicates the one-signal-per-victim stream of a cast,
## keeps the newest MAX entries and expires them after LIFE seconds (fading over the last FADE).

const MAX := 3
const LIFE := 3.0
const FADE := 0.6
const DEDUP_S := 0.3

var entries: Array[Dictionary] = []  ## {key, text, born}
var _last: Dictionary[String, float] = {}  ## "caster|spell" -> time of the last signal


## Adds a toast unless the same caster + spell was already seen within DEDUP_S. Returns true if added.
func push(caster: int, spell_id: String, text: String, now: float) -> bool:
	var key := "%d|%s" % [caster, spell_id]
	var seen: float = _last.get(key, -100.0)
	_last[key] = now
	if now - seen < DEDUP_S:
		return false
	entries.append({"key": key, "text": text, "born": now})
	while entries.size() > MAX:
		entries.pop_front()
	return true


func prune(now: float) -> void:
	entries = entries.filter(func(e: Dictionary) -> bool: return now - float(e.born) < LIFE)


func alpha(entry: Dictionary, now: float) -> float:
	return clampf((LIFE - (now - float(entry.born))) / FADE, 0.0, 1.0)


func clear() -> void:
	entries.clear()
	_last.clear()
