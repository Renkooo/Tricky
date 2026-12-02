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
	%QuitButton.pressed.connect(get_tree().quit)
	%SoloButton.grab_focus()


func _on_sandbox() -> void:
	get_tree().change_scene_to_file(SANDBOX_PATH)
