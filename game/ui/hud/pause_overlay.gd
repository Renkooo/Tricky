class_name PauseOverlay
extends Control
## Esc menu over the match: Resume, Settings, Main menu. Pure UI; the HUD owns pausing the tree.

signal resume_requested
signal menu_requested

var resume_button: Button


func _init() -> void:
	visible = false
	UiKit.fill(self)
	var frame := ScreenFrame.new(tr("PAUSED"), 640.0, true, true)
	add_child(frame)
	resume_button = UiKit.button(tr("RESUME"), resume_requested.emit, true)
	resume_button.name = "Resume"
	frame.body.add_child(resume_button)
	frame.body.add_child(UiKit.button(tr("MENU_SETTINGS"), _open_settings))
	frame.body.add_child(UiKit.button(tr("MAIN_MENU"), menu_requested.emit))


## B / Esc resumes (an open Settings child handles its own back first).
func _unhandled_input(event: InputEvent) -> void:
	if visible and PadMenu.is_back(event):
		resume_requested.emit()
		get_viewport().set_input_as_handled()


func _open_settings() -> void:
	var s := SettingsScreen.new()
	s.back_requested.connect(func() -> void:
		s.queue_free()
		resume_button.grab_focus())
	add_child(s)
