class_name HoldCountdown
extends Control
## Finish-line hold countdown (#28): big 3-2-1-0 over the local column, small over opponents'.
## Driven only by the mode's HUD state (`holding`, `hold_left`), so it works online (mirrored state) too.

const BIG_PX := 160
const SMALL_PX := 56

var scene: MatchScene  ## set before add_child


## Digit to show for a HUD state: ceil(hold_left) while holding, 0 once reached, -1 = nothing.
static func digit(state: Dictionary) -> int:
	if not state.has("hold_left"):
		return -1
	var left: float = float(state["hold_left"])
	if bool(state.get("holding", false)):
		return maxi(ceili(left), 1)
	return 0 if left <= 0.0 else -1


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if scene == null or scene.mode == null or Match.phase != Match.Phase.PLAYING:
		return
	var ids: Array = scene.frames.keys()
	for id: int in ids:
		var d: int = digit(scene.mode.get_hud_state(id))
		var r: Rect2 = scene.columns.rect_of(id)
		if d < 0 or r.size == Vector2.ZERO:
			continue
		var big: bool = id == Match.local_player_id
		var px: int = BIG_PX if big else SMALL_PX
		var pos := Vector2(r.position.x, r.position.y + r.size.y * (0.35 if big else 0.2) + px * 0.5)
		var font: Font = get_theme_default_font()  # the game theme font
		draw_string_outline(font, pos, str(d), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, px, 12, Color.BLACK)
		draw_string(font, pos, str(d), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, px, Color(1.0, 0.9, 0.3))
