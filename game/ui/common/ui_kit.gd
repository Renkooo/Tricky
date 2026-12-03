class_name UiKit
extends RefCounted
## Small builders shared by the code-built screens. Sizes come from the global theme
## (ui/theme/tricky_theme.tres); nothing here sets font sizes.

const LABEL_W := 280.0  ## caption column of a form row
const BUTTON_H := 64.0


## Makes `c` fill its parent. Anchors AND offsets: `set_anchors_preset` alone leaves a code-built
## Control at size 0 (the M8 "Settings shows nothing" bug).
static func fill(c: Control) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


static func label(text: String, variation: StringName = &"") -> Label:
	var l := Label.new()
	l.text = text
	if variation != &"":
		l.theme_type_variation = variation
	return l


## "Caption ........ [control]": caption left, control takes the rest of the row.
static func row(caption: String, ctrl: Control, caption_w: float = LABEL_W) -> HBoxContainer:
	var r := HBoxContainer.new()
	var l := label(caption)
	l.custom_minimum_size.x = caption_w
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(l)
	ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(ctrl)
	return r


static func button(text: String, on_press: Callable, primary: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = BUTTON_H
	if primary:
		b.theme_type_variation = &"PrimaryButton"
	b.pressed.connect(on_press)
	return b
