class_name NextQueue
extends Control
## The local player's upcoming pieces as a vertical NextPanel in the top-right corner of the local tower's column. Screen space; the column rect comes from MatchScene.columns.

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
	# inside the top-right corner of the (wide) local column, away from the spawn column in its middle
	_panel.position = Vector2(r.end.x - _panel.size.x - GAP, r.position.y + GAP)
