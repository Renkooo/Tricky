class_name CampaignProgress
extends RefCounted
## Best stars per level, saved to user://campaign.cfg ([stars] level_id = 0..3).
## Unlocked: the first level and every level after one with >= 1 star.

static var default_path: String = "user://campaign.cfg"  ## dev / QA can point it at a temp file

var path: String = ""
var _stars: Dictionary[String, int] = {}


func _init(save_path: String = "") -> void:
	path = save_path if not save_path.is_empty() else default_path


func load() -> void:
	_stars.clear()
	var cf := ConfigFile.new()
	if cf.load(path) != OK:
		return
	for id in cf.get_section_keys("stars"):
		_stars[id] = clampi(int(cf.get_value("stars", id, 0)), 0, 3)


func save() -> void:
	var cf := ConfigFile.new()
	for id in _stars:
		cf.set_value("stars", id, _stars[id])
	if cf.save(path) != OK:
		push_error("CampaignProgress: cannot save %s" % path)


func stars(id: String) -> int:
	return _stars.get(id, 0)


func total_stars() -> int:
	var n: int = 0
	for id in _stars:
		n += _stars[id]
	return n


## Keeps the best result. Returns true if it improved.
func record(id: String, stars_won: int) -> bool:
	stars_won = clampi(stars_won, 0, 3)
	if stars_won <= stars(id):
		return false
	_stars[id] = stars_won
	return true


## Ordered levels (by `order`, then id): [{id, name, order, stars, unlocked, level}].
## `all` = level dictionaries by id (default Registry.campaign).
func levels(all: Dictionary = {}) -> Array[Dictionary]:
	if all.is_empty():
		all = Registry.campaign
	var list: Array[Dictionary] = []
	for id: String in all:
		list.append(all[id])
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return [int(a.get("order", 0)), str(a["id"])] < [int(b.get("order", 0)), str(b["id"])])
	var out: Array[Dictionary] = []
	var open: bool = true
	for l in list:
		out.append({"id": l["id"], "name": l.get("name", l["id"]), "order": int(l.get("order", 0)),
				"stars": stars(l["id"]), "unlocked": open, "level": l})
		open = stars(l["id"]) >= 1
	return out


func is_unlocked(id: String, all: Dictionary = {}) -> bool:
	for l in levels(all):
		if l.id == id:
			return l.unlocked
	return false
