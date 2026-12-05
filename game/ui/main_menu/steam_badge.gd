class_name SteamBadge
extends Label
## Small "Steam: <nickname>" label in the top-right corner of the main menu; hidden without a name.


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 24)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	add_theme_font_size_override("font_size", 24)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_name("")


func show_name(nick: String) -> void:
	visible = not nick.is_empty()
	text = tr("MENU_STEAM_USER") % nick if visible else ""
