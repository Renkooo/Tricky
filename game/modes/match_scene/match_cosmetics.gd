class_name MatchCosmetics
extends RefCounted
## Visual-only glue between a match and the cosmetics catalog (docs/06 §3): gives a tower / remote view
## its owner's block skin (meta `cosmetics`, read by PieceSkin) and stands the owner's character
## beside the platform. Cosmetics come from Match.players keys character/skin/color, else defaults.

const CHARACTER_SCALE := 1.15
const CHARACTER_GAP_PX := 48.0  ## from the platform's left edge to the character's feet


## Call before the host node enters the tree (pieces read the meta in _ready).
static func set_skin(host: Node, player_id: int) -> Dictionary:
	var c: Dictionary = Cosmetics.of_player(Match.players, player_id)
	host.set_meta("cosmetics", {"skin": c["skin"], "color": c["color"]})
	return c


## Adds the owner's character to `host` (a Tower or RemoteTowerView) and returns it.
static func add_character(host: Node2D, cosmetics: Dictionary, map: Dictionary) -> CharacterView:
	var left: int = 0
	var top: int = 0
	var first: bool = true
	for cell: Dictionary in map.get("platform", []):
		var x: int = int(cell["x"])
		var y: int = int(cell["y"])
		if first or x < left or (x == left and y > top):
			left = x
			top = y
			first = false
	var view: CharacterView = Cosmetics.make_character(cosmetics["character"], cosmetics["color"])
	view.scale = Vector2.ONE * CHARACTER_SCALE
	view.position = Vector2(left * Grid.CELL - CHARACTER_GAP_PX, -(top + 1) * Grid.CELL)
	host.add_child(view)
	host.set_meta("character", view)
	return view


## Round over: first of the ranking cheers, the rest slump.
static func celebrate(frames: Dictionary, ranking: Array[int]) -> void:
	for i in ranking.size():
		var host: Node = frames.get(ranking[i])
		if host != null and host.has_meta("character"):
			(host.get_meta("character") as CharacterView).play(&"win" if i == 0 else &"lose")
