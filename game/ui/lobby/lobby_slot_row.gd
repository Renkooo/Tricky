class_name LobbySlotRow
extends PanelContainer
## One lobby slot: small animated character, name, ready status, skin swatch, colour chip and (host,
## bots only) a remove button. Your own slot also shows a small picker (character / skin / colour)
## that goes through Net.lobby.set_my_cosmetics.

signal remove_requested

const PORTRAIT := Vector2(34, 40)
const READY_COLOR := Color("2f7d32")
const WAIT_COLOR := Color("8a7a6a")

var _portrait: Control
var _char: CharacterView
var _skin_holder: Control
var _chip: ColorRect
var _label: Label
var _status: Label
var _remove: Button
var _picker: HBoxContainer
var _pick_char: OptionButton
var _pick_skin: OptionButton
var _pick_color: OptionButton
var _text: String = ""
var text: String:  ## the whole row as one line (tests / screen readers)
	get:
		return _text
var _key: String = ""
var _updating: bool = false


func _init() -> void:
	theme_type_variation = &"SlotPanel"
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 2)
	add_child(inner)
	var main := HBoxContainer.new()
	main.add_theme_constant_override("separation", 10)
	inner.add_child(main)
	_portrait = Control.new()
	_portrait.custom_minimum_size = PORTRAIT
	_portrait.clip_contents = true
	_portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	main.add_child(_portrait)
	_label = Label.new()
	_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_label.clip_text = true
	main.add_child(_label)
	_status = Label.new()
	_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	main.add_child(_status)
	_skin_holder = Control.new()
	_skin_holder.custom_minimum_size = Vector2(28, 28)
	_skin_holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	main.add_child(_skin_holder)
	_chip = ColorRect.new()
	_chip.custom_minimum_size = Vector2(20, 20)
	_chip.visible = false
	_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	main.add_child(_chip)
	_remove = Button.new()
	_remove.text = "✕"
	_remove.visible = false
	_remove.flat = true  # no big button frame: keeps the row slim
	_remove.custom_minimum_size = Vector2(44, 30)
	for s: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		_remove.add_theme_stylebox_override(s, StyleBoxEmpty.new())  # also drops the tall button padding
	for c: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		_remove.add_theme_color_override(c, WAIT_COLOR.darkened(0.4))
	_remove.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_remove.pressed.connect(remove_requested.emit)
	main.add_child(_remove)
	_picker = HBoxContainer.new()
	_picker.visible = false
	inner.add_child(_picker)
	_pick_char = _make_pick(Cosmetics.characters())
	_pick_skin = _make_pick(Cosmetics.skins())
	_pick_color = OptionButton.new()
	for c: Color in Cosmetics.colors():
		var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		img.fill(c)
		_pick_color.add_icon_item(ImageTexture.create_from_image(img), "")
	_pick_color.item_selected.connect(_picked)
	_picker.add_child(_pick_color)
	var box := get_theme_stylebox("panel") as StyleBoxFlat
	if box != null:  # tighter than the shared SlotPanel so ten rows fit
		box = box.duplicate()
		box.content_margin_top = 4.0
		box.content_margin_bottom = 4.0
		add_theme_stylebox_override("panel", box)


## `slot` = LobbyState slot dict, or {} for an empty slot. `removable`: show the remove button (host, bots).
func show_slot(index: int, slot: Dictionary, my_peer: int, removable: bool = false) -> void:
	_text = LobbyFormat.slot_row(index, slot, my_peer)
	_label.text = LobbyFormat.slot_name(index, slot, my_peer)
	_status.text = LobbyFormat.slot_status(slot)
	_status.add_theme_color_override("font_color", READY_COLOR if slot.get("ready", false) else WAIT_COLOR)
	_remove.visible = removable and slot.get("is_bot", false)
	var mine: bool = not slot.is_empty() and slot.peer_id == my_peer
	_picker.visible = mine
	var look: Dictionary = LobbySlotRow.look_of(slot)
	var key: String = "%s|%s|%s" % [look.character, look.skin, look.color]
	if slot.is_empty():
		key = ""
	if key == _key:
		return
	_key = key
	_rebuild(look, not slot.is_empty())
	_updating = true
	_pick_char.select(maxi(Cosmetics.ids("c").find(look.character), 0))
	_pick_skin.select(maxi(Cosmetics.ids("s").find(look.skin), 0))
	var hex: Array = Cosmetics.colors().map(func(c: Color) -> String: return c.to_html(false))
	_pick_color.select(maxi(hex.find(look.color), 0))
	_updating = false


## Validated {character, skin, color (hex)} of a slot; defaults for missing keys.
static func look_of(slot: Dictionary) -> Dictionary:
	return LobbyState.clean_cosmetics(slot, {"character": Cosmetics.DEFAULT_CHARACTER,
			"skin": Cosmetics.DEFAULT_SKIN, "color": Cosmetics.colors()[0].to_html(false)})


func first_focus() -> Control:
	return _pick_char


func _rebuild(look: Dictionary, filled: bool) -> void:
	for h: Control in [_portrait, _skin_holder]:
		for c in h.get_children():
			h.remove_child(c)
			c.queue_free()
	_chip.visible = filled
	if not filled:
		return
	var col := Cosmetics.valid_color(look.color)
	_chip.color = col
	_char = Cosmetics.make_character(look.character, col)
	_char.scale = Vector2.ONE * 0.4
	_char.position = Vector2(PORTRAIT.x * 0.5, PORTRAIT.y - 2.0)
	_portrait.add_child(_char)
	var sw: Control = Cosmetics.preview_skin(look.skin, col)
	sw.scale = Vector2.ONE * 0.42
	sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skin_holder.add_child(sw)


func _make_pick(items: Array[Dictionary]) -> OptionButton:
	var o := OptionButton.new()
	for it in items:
		o.add_item(it.name)
	o.item_selected.connect(_picked)
	_picker.add_child(o)
	return o


func _picked(_i: int) -> void:
	if _updating:
		return
	Net.lobby.set_my_cosmetics(Cosmetics.ids("c")[_pick_char.selected], Cosmetics.ids("s")[_pick_skin.selected],
			Cosmetics.colors()[_pick_color.selected].to_html(false))
