class_name TowerCards
extends Control
## One TowerCard under every tower column, following the camera (towers are world-space, the HUD is
## screen-space). Card width = the column pitch on screen, so neighbours never collide; fonts shrink
## with the tower count. Reads MatchScene / Match only.

const MARGIN := 10.0
const MAX_W := 560.0

var scene: MatchScene  ## set before add_child
var _cards: Dictionary[int, TowerCard] = {}


func _ready() -> void:
	UiKit.fill(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	if scene == null or scene.mode == null:
		return
	for id: int in _cards.keys():
		if not scene.frames.has(id):
			_cards[id].queue_free()
			_cards.erase(id)
	var n: int = scene.frames.size()
	var font: int = 30 if n <= 2 else (26 if n <= 4 else 21)
	var pitch: float = _pitch()
	for id: int in scene.frames:
		var local: bool = id == Match.local_player_id or _owns(id)
		if not _cards.has(id):
			_cards[id] = TowerCard.new(local, font)
			add_child(_cards[id])
		_fill(_cards[id], id, local)
		_place(_cards[id], scene.frames[id], pitch)
	var tallest: float = 0.0
	var y: float = INF
	for c: TowerCard in _cards.values():
		tallest = maxf(tallest, c.size.y)
		y = minf(y, c.position.y)
	for c: TowerCard in _cards.values():  # one shared baseline for all cards
		c.position.y = minf(y, get_viewport_rect().size.y - tallest - MARGIN)


func _owns(id: int) -> bool:
	return scene.towers.get(Match.local_player_id) == scene.frames[id]  # co-op: the shared team tower


func _fill(card: TowerCard, id: int, local: bool) -> void:
	var state: Dictionary = scene.mode.get_hud_state(id)
	var rows: Array[String] = HudFormat.tower_rows(state)
	var next: Array[int] = []
	var tower: Tower = scene.towers.get(id)
	if local and tower != null:
		next = tower.next_pieces(maxi(1, mini(tower.rules.preview_count, 3)))
	card.show_info(_name_of(id), "\n".join(rows), next)


func _place(card: TowerCard, frame: Node2D, pitch: float) -> void:
	var vp: Vector2 = get_viewport_rect().size
	var xf: Transform2D = scene.get_viewport().get_canvas_transform()
	var zoom: float = xf.get_scale().x
	var platform: Vector2 = _platform_x()
	var top := xf * Vector2(frame.position.x + (platform.x + platform.y) * 0.5, frame.position.y + frame.get_base_y())
	card.custom_minimum_size.x = clampf(pitch * zoom - 56.0, 200.0, MAX_W)
	card.size = Vector2(card.custom_minimum_size.x, 0.0)
	card.position = Vector2(clampf(top.x - card.size.x * 0.5, MARGIN, maxf(vp.x - card.size.x - MARGIN, MARGIN)),
			top.y + 6.0)


## Smallest distance between two neighbouring tower origins (world px); one tower: a wide default.
func _pitch() -> float:
	var xs: Array[float] = []
	for f: Node2D in scene.frames.values():
		xs.append(f.position.x)
	xs.sort()
	var best: float = INF
	for i in range(1, xs.size()):
		best = minf(best, xs[i] - xs[i - 1])
	return best if is_finite(best) else MAX_W


## x range (px, tower-local) of the map platform.
func _platform_x() -> Vector2:
	var lo: float = INF
	var hi: float = -INF
	for c: Dictionary in Match.ctx.map.get("platform", []):
		lo = minf(lo, float(c["x"]))
		hi = maxf(hi, float(c["x"]) + 1.0)
	return Vector2(lo, hi) * Grid.CELL if is_finite(lo) else Vector2.ZERO


func _name_of(id: int) -> String:
	for p in Match.players:
		if int(p.get("player_id", -1)) == id and str(p.get("name", "")) != "":
			return str(p["name"])
	return tr("PLAYER_N") % (id + 1)

