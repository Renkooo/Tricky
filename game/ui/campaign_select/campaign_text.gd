class_name CampaignText
extends RefCounted
## Pure text helpers of the campaign UI: star conditions in readable English (via translation keys).

const KEYS: Dictionary[String, String] = {
	"finish": "COND_FINISH", "lives_left": "COND_LIVES", "time_s": "COND_TIME", "pieces_used": "COND_PIECES",
	"height": "COND_HEIGHT", "score": "COND_SCORE", "dropped": "COND_DROPPED",
}


## "Pieces dropped: max 3" for one condition (unknown keys fall back to "key value").
static func condition(key: String, value: Variant) -> String:
	if not KEYS.has(key):
		return "%s %s" % [key, str(value)]
	var fmt: String = TranslationServer.translate(KEYS[key])
	return fmt % int(value) if "%" in fmt else fmt


## [{star, text}] of every condition of a level, ordered by star.
static func goals(level: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var table: Dictionary = level.get("stars", {})
	for star: int in [1, 2, 3]:
		var conds: Dictionary = table.get(str(star), {})
		for key: String in conds:
			out.append({"star": star, "text": condition(key, conds[key])})
	return out


## "★★ Pieces dropped: max 3"
static func goal_line(g: Dictionary) -> String:
	return "%s %s" % ["★".repeat(int(g.star)), g.text]


## The value the player reached for a condition key, as text ("" if none), from CampaignStars.player_result.
static func reached(key: String, result: Dictionary) -> String:
	match key:
		"lives_left":
			return str(int(result.get("lives", 0)))
		"time_s":
			return "%.1f s" % float(result.get("time_s", 0.0))
		"pieces_used":
			return str(int(result.get("placed", 0)) + int(result.get("dropped", 0)))
		"height":
			return "%.1f" % float(result.get("height", 0.0))
		"score":
			return str(int(result.get("score", 0)))
		"dropped":
			return str(int(result.get("dropped", 0)))
	return ""
