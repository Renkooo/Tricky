class_name NextQueue
extends Control
## The local player's upcoming pieces as a vertical NextPanel beside the local tower's column (inside its
## top-right corner when there is no room). Screen space; the column rect comes from MatchScene.columns.

const GAP := 10.0

var scene: MatchScene  ## set before add_child
var _panel := NextPanel.new()


func _ready() -> void:
	UiKit.fill(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)


func _process(_delta: float) -> void:
	if scene == null or scene.mode == null:
		return
	var tower: Tower = scene.towers.get(Match.local_player_id)
	var kinds: Array[int] = []
	if tower != null:
		kinds = tower.next_pieces(maxi(1, mini(tower.rules.preview_count, 3)))
	_panel.set_kinds(kinds)
	var r: Rect2 = scene.columns.local_rect()
	if r.size == Vector2.ZERO:
		return
	var vw: float = get_viewport_rect().size.x
	var w: float = _panel.size.x + 2.0 * GAP
	var x: float = r.end.x - _panel.size.x - GAP  # default: inside, top-right of the column
	if r.end.x + w <= vw:  # room beside the column: keep the spawn area clear
		x = r.end.x + GAP
	elif r.position.x - w >= 0.0:
		x = r.position.x - GAP - _panel.size.x
	_panel.position = Vector2(x, r.position.y + GAP)
