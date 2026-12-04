class_name MatchCosmetics
extends RefCounted
## Visual-only glue between a match and the cosmetics catalog (docs/06 §3): gives a tower / remote view
## its owner's block skin (meta `cosmetics`, read by PieceSkin) and adds the owner's character: hovering
## beside the tower top (Tuning.fx_character_follow, CharacterFollow) or standing under the platform.
## Cosmetics come from Match.players keys character/skin/color, else defaults.

const CHARACTER_SCALE := 1.15
const HEARTS_GAP_PX := 24.0  ## platform bottom -> centre of the hearts row
const FEET_GAP_PX := 190.0  ## platform bottom -> the character's feet (hearts row + head room in between)
const BELOW_PX := 205.0  ## world px under the platform the camera keeps in view for them
const BELOW_FOLLOW_PX := 48.0  ## the same when the character hovers beside the tower instead
const SIDE_MARGIN_CELLS := 1.5  ## column room beyond the hovering character's middle


## World px under the platform each column keeps in view.
static func below_px() -> float:
	return BELOW_FOLLOW_PX if Tuning.fx_character_follow else BELOW_PX


## Cells beside the platform a column needs so the hovering character fits (0 when it stands below).
static func side_pad_cells(map: Dictionary) -> float:
	if not Tuning.fx_character_follow:
		return 0.0
	return _side_cells(map) - TowerBuilder.platform_width_px(map) * 0.5 / Grid.CELL + SIDE_MARGIN_CELLS


## Distance (cells) of the hovering character from the platform middle: outside the platform edge.
static func _side_cells(map: Dictionary) -> float:
	return maxf(Tuning.fx_character_side_cells, TowerBuilder.platform_width_px(map) * 0.5 / Grid.CELL + 2.0)


## Call before the host node enters the tree (pieces read the meta in _ready).
static func set_skin(host: Node, player_id: int) -> Dictionary:
	var c: Dictionary = Cosmetics.of_player(Match.players, player_id)
	host.set_meta("cosmetics", {"skin": c["skin"], "color": c["color"]})
	host.set_meta("player_id", player_id)
	return c


## Adds the owner's character to `host` (a Tower or RemoteTowerView) and returns it.
static func add_character(host: Node2D, cosmetics: Dictionary, map: Dictionary) -> CharacterView:
	var x: float = _anchor_x(map)
	var view: CharacterView = Cosmetics.make_character(cosmetics["character"], cosmetics["color"])
	view.scale = Vector2.ONE * CHARACTER_SCALE
	var base_y: float = TowerSpawn.base_y(map)  # platform bottom edge, tower-local
	view.position = Vector2(x, base_y + FEET_GAP_PX)
	host.add_child(view)
	host.set_meta("character", view)
	var hearts := HeartsView.new()  # lives (modes without lives draw nothing)
	hearts.player_id = int(host.get_meta("player_id", -1))
	hearts.position = Vector2(x, base_y + HEARTS_GAP_PX)
	host.add_child(hearts)
	host.set_meta("hearts", hearts)
	if Tuning.fx_character_follow:
		_follow(host, view, hearts, x + _side_cells(map) * Grid.CELL)
	_react_to_net(view, int(host.get_meta("player_id", -1)), hearts)
	return view


static func _follow(host: Node2D, view: CharacterView, hearts: HeartsView, x: float) -> void:
	view.scale.x = -CHARACTER_SCALE  # right of the tower, facing it
	var f := CharacterFollow.new()
	f.view = view
	f.hearts = hearts
	f.x = x
	f.height_fn = host.get_top_height_cells if host is Tower else CharacterFollow.remote_height.bind(host)
	host.add_child(f)


## Tower-local x (px) the character hangs at: the pivot cell of a see-saw (the plank tilts, the pivot does
## not), else the middle of the platform.
static func _anchor_x(map: Dictionary) -> float:
	var lo: float = INF
	var hi: float = -INF
	for cell: Dictionary in map.get("platform", []):
		if str(cell.get("type", "solid")) == "pivot":
			return (float(cell["x"]) + 0.5) * Grid.CELL
		lo = minf(lo, float(cell["x"]))
		hi = maxf(hi, float(cell["x"]) + 1.0)
	return (lo + hi) * 0.5 * Grid.CELL if is_finite(lo) else 0.0


## The character casts when it is the caster of an applied spell (params.caster, same on every peer)
## and reacts when hit by someone else's spell or when another player's dropped piece costs a life
## (host / offline only: MatchSync.dropped_reported is not sent to clients).
static func _react_to_net(view: CharacterView, pid: int, hearts: HeartsView) -> void:
	if pid < 0 or not is_instance_valid(Net.match_sync):
		return
	var sync: MatchSync = Net.match_sync
	var on_spell := func(_id: String, victim: int, params: Dictionary, _strength: float) -> void:
		if int(params.get("caster", -1)) == pid:
			view.play(&"cast")
		elif victim == pid:
			view.play(&"react")
	var on_drop := func(player_id: int, _piece_id: int) -> void:
		if player_id == pid and pid != Match.local_player_id and hearts.lives >= 0:
			view.play(&"react")
			view.jolt_by(Tuning.fx_character_shake)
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
