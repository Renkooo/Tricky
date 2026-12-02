class_name TowerModifiers
extends RefCounted
## Creates a tower's wind / gravity-tilt modifiers from rules + map and stores them on the tower.


static func install(tower: Tower, map: Dictionary, rules: RuleSet, base_seed: int) -> void:
	var mods: Dictionary = map.get("modifiers", {})
	var w: float = rules.wind + float(mods.get("wind", 0.0))
	if w > 0.0:
		tower.wind = WindModifier.new()
		tower.add_child(tower.wind)
		tower.wind.setup(tower, w, hash("wind%d" % base_seed))
		tower.wind_visual = WindVisual.new()
		tower.add_child(tower.wind_visual)
		tower.wind_visual.setup(tower.get_play_rect(), tower.wind)
	var t: float = rules.gravity_tilt + float(mods.get("gravity_tilt", 0.0))
	if t > 0.0:
		tower.tilt = GravityTiltModifier.new()
		tower.add_child(tower.tilt)
		tower.tilt.setup(tower, t, hash("tilt%d" % base_seed))
