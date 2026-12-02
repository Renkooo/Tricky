class_name HudMirrorMode
extends GameMode
## CLIENT stand-in for the mode node: clients do not run rules, they only show what the host sends
## (MatchSync hud_received, ~5 Hz). HUD / TowerLines call get_hud_state exactly as with a real mode.

var cache: Dictionary = {}  ## {player_id: hud state}


func get_hud_state(player_id: int) -> Dictionary:
	return cache.get(player_id, {})
