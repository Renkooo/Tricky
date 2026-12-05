class_name LobbySlotRow
extends PanelContainer
## One lobby slot: small animated character, text row, skin swatch, colour chip. Your own slot also
## shows a small picker (character / skin / colour) that goes through Net.lobby.set_my_cosmetics.

const PORTRAIT := Vector2(40, 46)

var _portrait: Control
var _char: CharacterView
var _skin_holder: Control
var _chip: ColorRect
var _label: Label
var _picker: HBoxContainer
var _pick_char: OptionButton
var _pick_skin: OptionButton
var _pick_color: OptionButton
var text: String:  ## the text row (tests / screen readers)
	get:
		return _label.text
var _key: String = ""
var _updating: bool = false


func _init() -> void:
	theme_type_variation = &"SlotPanel"
	var inner := VBoxContainer.new()
	add_child(inner)
	var main := HBoxContainer.new()
	inner.add_child(main)
	_portrait = Control.new()
	_portrait.custom_minimum_size = PORTRAIT
	_portrait.clip_contents = true
	_portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	main.add_child(_portrait)
	_label = Label.new()
	_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_label.add_theme_font_size_override("font_size", 26)
	main.add_child(_label)
	_skin_holder = Control.new()
	_skin_holder.custom_minimum_size = Vector2(34, 34)
	_skin_holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	main.add_child(_skin_holder)
	_chip = ColorRect.new()
	_chip.custom_minimum_size = Vector2(24, 24)
	_chip.visible = false
	_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	main.add_child(_chip)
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


## `slot` = LobbyState slot dict, or {} for an empty slot.
func show_slot(index: int, slot: Dictionary, my_peer: int) -> void:
	_label.text = LobbyFormat.slot_row(index, slot, my_peer)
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
	_char.scale = Vector2.ONE * 0.46
	_char.position = Vector2(PORTRAIT.x * 0.5, PORTRAIT.y - 2.0)
	_portrait.add_child(_char)
	var sw: Control = Cosmetics.preview_skin(look.skin, col)
	sw.scale = Vector2.ONE * 0.5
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
