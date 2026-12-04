class_name CharacterFollow
extends Node
## Visual only: keeps a player's character (and its hearts) hovering beside the tower top, like the
## caster flying up with the tower. Height = `height_fn` (cells above platform row 0); the character eases
## towards Tuning.fx_character_above_cells above it at Tuning.fx_character_follow_rate and bobs gently.
## Starts from where the character stands, so it flies up at the beginning of a round.

const CENTRE_ABOVE_FEET := 58.0  ## px from the feet to the middle of the (scaled) character
const HEARTS_ABOVE_FEET := 150.0  ## px from the feet to the hearts row

var view: Node2D
var hearts: Node2D
var height_fn: Callable
var x: float = 0.0
var _y: float = NAN  ## current centre y (host-local px)
var _t: float = randf() * 3.0


## Height (cells) of the highest settled piece of a remote view's newest snapshot.
static func remote_height(view: RemoteTowerView) -> float:
	var top: float = 0.0
	var pieces: Dictionary = view.latest_pieces()
	for id: int in pieces:
		top = maxf(top, float(pieces[id].get("top", 0.0)))
	return top


func _process(delta: float) -> void:
	if not is_instance_valid(view) or not height_fn.is_valid():
		return
	if is_nan(_y):
		_y = view.position.y - CENTRE_ABOVE_FEET
	_t += delta
	var h: float = maxf(float(height_fn.call()), 0.0)
	var target: float = -(h + 1.0 + Tuning.fx_character_above_cells) * Grid.CELL
	_y = lerpf(_y, target, minf(delta * Tuning.fx_character_follow_rate, 1.0))
	var fl: Array = Tuning.fx_character_float
	var bob := Vector2(sin(_t) * float(fl[0]), sin(_t * 2.0) * float(fl[1])) * Grid.CELL if fl.size() >= 2 else Vector2.ZERO
	view.position = Vector2(x, _y + CENTRE_ABOVE_FEET) + bob
	if is_instance_valid(hearts):
		hearts.position = view.position + Vector2(0.0, -HEARTS_ABOVE_FEET)
