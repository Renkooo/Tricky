class_name MatchCosmetics
extends RefCounted
## Visual-only glue between a match and the cosmetics catalog (docs/06 §3): gives a tower / remote view
## its owner's block skin (meta `cosmetics`, read by PieceSkin) and stands the owner's character
## beside the platform. Cosmetics come from Match.players keys character/skin/color, else defaults.

const CHARACTER_SCALE := 1.15
const HEARTS_LIFT_PX := 150.0  ## from the character's feet up to the hearts row
const HEARTS_SHIFT_PX := 0.0  ## sideways nudge of the hearts row
const CHARACTER_GAP_PX := 48.0  ## from the platform's left edge to the character's feet


## Call before the host node enters the tree (pieces read the meta in _ready).
static func set_skin(host: Node, player_id: int) -> Dictionary:
	var c: Dictionary = Cosmetics.of_player(Match.players, player_id)
	host.set_meta("cosmetics", {"skin": c["skin"], "color": c["color"]})
	host.set_meta("player_id", player_id)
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
	var hearts := HeartsView.new()  # lives (modes without lives draw nothing)
	hearts.player_id = int(host.get_meta("player_id", -1))
	hearts.position = view.position + Vector2(HEARTS_SHIFT_PX, -HEARTS_LIFT_PX)
	host.add_child(hearts)
	_react_to_net(view, int(host.get_meta("player_id", -1)))
	return view


## The character casts when it is the caster of an applied spell (params.caster, same on every peer)
## and reacts when hit by someone else's spell or when another player's piece drops (host / offline
## only: MatchSync.dropped_reported is not sent to clients).
static func _react_to_net(view: CharacterView, pid: int) -> void:
	if pid < 0 or not is_instance_valid(Net.match_sync):
		return
	var sync: MatchSync = Net.match_sync
	var on_spell := func(_id: String, victim: int, params: Dictionary, _strength: float) -> void:
		if int(params.get("caster", -1)) == pid:
			view.play(&"cast")
		elif victim == pid:
			view.play(&"react")
	var on_drop := func(player_id: int, _piece_id: int) -> void:
		if player_id == pid and pid != Match.local_player_id:
			view.play(&"react")
	sync.spell_applied.connect(on_spell)
	sync.dropped_reported.connect(on_drop)
	view.tree_exiting.connect(func() -> void:
		sync.spell_applied.disconnect(on_spell)
		sync.dropped_reported.disconnect(on_drop))


## Round over: first of the ranking cheers, the rest slump.
static func celebrate(frames: Dictionary, ranking: Array[int]) -> void:
	for i in ranking.size():
		var host: Node = frames.get(ranking[i])
		if host != null and host.has_meta("character"):
			(host.get_meta("character") as CharacterView).play(&"win" if i == 0 else &"lose")
