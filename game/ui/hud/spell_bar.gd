class_name SpellBar
extends Control
## The local player's spell cards (Light [J] / Dark [K], or sabotage item + points) plus the cast toast
## feed. Screen space, placed in the bottom-left corner of the local column (clear of the tower and NextPanel).

const GAP := 14.0
const DARK_COLOR := Color("b06ad0")
const LIGHT_COLOR := Color("f2c14e")

var scene: MatchScene  ## set before add_child
var _light := SpellCard.new()
var _dark := SpellCard.new()
var _feed := CastFeed.new()


func _ready() -> void:
	UiKit.fill(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_light.accent = LIGHT_COLOR
	_dark.accent = DARK_COLOR
	for n: Control in [_light, _dark, _feed]:
		add_child(n)
	_light.visible = false
	_dark.visible = false
	if scene.spells != null:
		scene.spells.spell_cast.connect(_on_cast)


static func caption(kind: String, key: String) -> String:
	return TranslationServer.translate("HUD_SLOT_DARK" if kind == "dark" else "HUD_SLOT_LIGHT") % key


## Name shown on a slot: the spell, or "Empty".
static func slot_title(id: String) -> String:
	return TranslationServer.translate("HUD_SLOT_EMPTY") if id.is_empty() else HudFormat.spell_name(id)


## Sabotage item id ("sab_wheel") from the mode's display label ("Wheel"); "" when none is selected.
static func sabotage_item_id(label: String) -> String:
	var key: Variant = SabotageMode.LABELS.find_key(label)
	return "sab_" + str(key) if key != null else ""


func _process(_delta: float) -> void:
	var r: Rect2 = scene.columns.local_rect()
	var tower: Tower = scene.towers.get(Match.local_player_id)
	if scene.spells == null or scene.mode == null or tower == null or r.size == Vector2.ZERO:
		_light.visible = false
		_dark.visible = false
		return
	var k1: String = HudFormat.key_name("cast_light")
	var k2: String = HudFormat.key_name("cast_dark")
	var state: Dictionary = scene.mode.get_hud_state(Match.local_player_id)
	_light.animate = not state.has("points")
	_dark.animate = _light.animate
	if state.has("points"):
		_show_sabotage(state, k1, k2)
	else:
		var bag: Dictionary = scene.spells.inventory_for(Match.local_player_id)
		_fill_slot(_light, "light", k1, str(bag.light), "")
		_fill_slot(_dark, "dark", k2, str(bag.dark), tr("HUD_HITS_ALL"))
	_light.visible = true
	_dark.visible = true
	var bottom: float = r.end.y - GAP
	_dark.position = Vector2(r.position.x + GAP, bottom - SpellCard.SIZE_PX.y)
	_light.position = _dark.position - Vector2(0, SpellCard.SIZE_PX.y + 8.0)
	_feed.position = Vector2(r.position.x + GAP, r.position.y + 120.0)


func _fill_slot(card: SpellCard, kind: String, key: String, id: String, hint: String) -> void:
	card.caption = caption(kind, key)
	card.dim = false
	card.set_state(id, slot_title(id), hint)


func _show_sabotage(state: Dictionary, k1: String, k2: String) -> void:
	var item: String = sabotage_item_id(str(state.get("selected_item", "")))
	var cost: int = int(state.get("item_cost", 0))
	var points: int = int(state.get("points", 0))
	_light.caption = tr("HUD_SAB_ITEM") % k1
	_light.dim = false
	_light.set_state(item, slot_title(item), tr("HUD_SAB_COST") % cost if item != "" else "")
	_dark.caption = tr("HUD_SAB_SEND") % k2
	_dark.dim = item == "" or points < cost
	_dark.set_state(item, tr("HUD_SAB_POINTS_N") % points, tr("HUD_HITS_ALL"))


func _on_cast(caster: int, _id: String) -> void:
	if caster == Match.local_player_id and scene.spells.sabotage:
		_dark.flash()
