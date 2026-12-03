class_name MainMenu
extends Control
## Main menu (placeholder until M8). `solo_requested` is handled by Main (screen switcher).

signal solo_requested
signal online_requested
signal training_requested

const SANDBOX_PATH := "res://core/sandbox/sandbox.tscn"


func _ready() -> void:
	%SoloButton.pressed.connect(solo_requested.emit)
	%OnlineButton.pressed.connect(online_requested.emit)
	%TrainingButton.pressed.connect(training_requested.emit)
	%SandboxButton.visible = OS.is_debug_build()  # dev tool
	%SandboxButton.pressed.connect(_on_sandbox)
	%EditorButton.visible = OS.is_debug_build() or "--editor" in OS.get_cmdline_args() \
			or "--editor" in OS.get_cmdline_user_args()  # dev tool
	%EditorButton.pressed.connect(EditorSession.open_from.bind(self))
	%CampaignButton.disabled = true  # no campaign levels yet
	%CampaignButton.tooltip_text = tr("MENU_COMING_SOON")
	%SettingsButton.pressed.connect(open_settings)
	%QuitButton.pressed.connect(get_tree().quit)
	%SoloButton.grab_focus()


## Shows the settings screen over the menu; focus returns to its button afterwards.
func open_settings() -> void:
	var s := SettingsScreen.new()
	s.back_requested.connect(func() -> void:
		s.queue_free()
		%SettingsButton.grab_focus())
	add_child(s)


func _unhandled_key_input(e: InputEvent) -> void:
	if OS.is_debug_build() and e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_F12:
		EditorSession.open_from(self)


func _on_sandbox() -> void:
	get_tree().change_scene_to_file(SANDBOX_PATH)
