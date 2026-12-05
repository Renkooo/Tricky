class_name SpellBar
extends Control
## Spell HUD glue: the cast toast feed (top-left of the local column) and the SpellMarks icons it hangs
## under every player's character (child of the character's HeartsView, so they follow it in the column).

const GAP := 14.0
const BELOW_FEET_PX := 150.0 + 16.0  ## HeartsView sits 150 px above the feet; icons start just under them

var scene: MatchScene  ## set before add_child
var _feed := CastFeed.new()


func _ready() -> void:
	UiKit.fill(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_feed)
	if scene.spells != null:
		scene.spells.spell_cast.connect(_on_cast)


func _process(_delta: float) -> void:
	var r: Rect2 = scene.columns.local_rect()
	if r.size != Vector2.ZERO:
		_feed.position = Vector2(r.position.x + GAP, r.position.y + 120.0)
	if scene.spells == null or scene.mode == null:
		return
	for id: int in scene.frames:
		var marks: SpellMarks = _marks_of(scene.frames[id])
		if marks == null:
			continue
		var zoom: float = scene.columns.zoom_of(id)
		if zoom > 0.0:
			marks.set_zoom(zoom)
		marks.position = Vector2(-2.0 * (marks.scale.x - 1.0) * SpellMarks.R, BELOW_FEET_PX + SpellMarks.R * marks.scale.x)
		_update(marks)
		if marks.player_id == Match.local_player_id:
			marks.set_key_hints(key_for("cast_light"), key_for("cast_dark"))


## First key bound to an input action (live from the key bindings, so rebinding updates it).
static func key_for(action: String) -> String:
	if PadBinding.gamepad_last:
		var codes: Array = Settings.pad_of(action)
		return PadBinding.label(str(codes[0])) if not codes.is_empty() else ""
	var keys: Array = Settings.keys_of(action)
	return HudFormat.key_label(int(keys[0])) if not keys.is_empty() else ""


func _update(marks: SpellMarks) -> void:
	var pid: int = marks.player_id
	var state: Dictionary = scene.mode.get_hud_state(pid)
	if state.has("points"):
		var item: String = SpellMarks.sabotage_item_id(str(state.get("selected_item", "")))
		var cost: int = int(state.get("item_cost", 0))
		marks.set_sabotage(item, int(state["points"]), item != "" and int(state["points"]) >= cost)
	else:
		var bag: Dictionary = scene.spells.inventory_for(pid)
		marks.set_spells(str(bag.light), str(bag.dark))


## The host's marks node, created on first use; null while the character has no HeartsView yet.
func _marks_of(host: Node2D) -> SpellMarks:
	if host.has_meta("spell_marks") and is_instance_valid(host.get_meta("spell_marks")):
		return host.get_meta("spell_marks")
	var hearts: Node = host.get_meta("hearts", null)
	if not is_instance_valid(hearts):
		return null
	var marks := SpellMarks.new()
	marks.player_id = int(host.get_meta("player_id", -1))
	hearts.add_child(marks)
	host.set_meta("spell_marks", marks)
	return marks


func _on_cast(caster: int, _id: String) -> void:
	if not scene.spells.sabotage:
		return
	for host: Node2D in scene.frames.values():
		if host.has_meta("spell_marks") and is_instance_valid(host.get_meta("spell_marks")):
			var m: SpellMarks = host.get_meta("spell_marks")
			if m.player_id == caster:
				m.flash(0)
