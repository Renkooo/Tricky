class_name SettingsScreen
extends Control
## Settings: tabs Controls / Audio / Video / Profile. Built in code, keyboard navigable,
## Esc or Back emits `back_requested` (the owner frees it). Used by the main menu and the pause overlay.

signal back_requested

var tabs: TabContainer
var controls: ControlsTab


func _ready() -> void:
	UiKit.fill(self)
	var frame := ScreenFrame.new(tr("SETTINGS_TITLE"), 1500.0, false, false, false)
	add_child(frame)
	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.body.add_child(tabs)
	controls = ControlsTab.new()
	for pair: Array in [[controls, "TAB_CONTROLS"], [AudioTab.new(), "TAB_AUDIO"], [VideoTab.new(), "TAB_VIDEO"],
			[ProfileTab.new(), "TAB_PROFILE"]]:
		(pair[0] as Control).name = tr(pair[1])
		tabs.add_child(pair[0])
	frame.footer.add_child(UiKit.button(tr("BACK"), back_requested.emit, true))
	tabs.get_tab_bar().focus_mode = Control.FOCUS_ALL
	tabs.get_tab_bar().grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back_requested.emit()
