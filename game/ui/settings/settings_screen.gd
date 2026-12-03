class_name SettingsScreen
extends Control
## Settings: tabs Controls / Audio / Video / Profile. Built in code, keyboard navigable,
## Esc or Back emits `back_requested` (the owner frees it). Used by the main menu and the pause overlay.

signal back_requested

var tabs: TabContainer
var controls: ControlsTab


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.09, 0.12, 0.97)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 240)
	for side: String in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 60)
	add_child(margin)
	var box := VBoxContainer.new()
	margin.add_child(box)
	var title := Label.new()
	title.text = tr("SETTINGS_TITLE")
	title.add_theme_font_size_override("font_size", 48)
	box.add_child(title)
	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(tabs)
	controls = ControlsTab.new()
	for pair: Array in [[controls, "TAB_CONTROLS"], [AudioTab.new(), "TAB_AUDIO"], [VideoTab.new(), "TAB_VIDEO"],
			[ProfileTab.new(), "TAB_PROFILE"]]:
		(pair[0] as Control).name = tr(pair[1])
		tabs.add_child(pair[0])
	var back := Button.new()
	back.text = tr("BACK")
	back.pressed.connect(back_requested.emit)
	box.add_child(back)
	tabs.get_tab_bar().focus_mode = Control.FOCUS_ALL
	tabs.get_tab_bar().grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back_requested.emit()
