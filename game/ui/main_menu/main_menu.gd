extends Control
## Main menu (placeholder until M8).

const SANDBOX_PATH := "res://core/sandbox/sandbox.tscn"


func _ready() -> void:
	%SandboxButton.pressed.connect(_on_sandbox)
	%QuitButton.pressed.connect(get_tree().quit)
	%SandboxButton.grab_focus()


func _on_sandbox() -> void:
	# ponytail: direct scene change until Main's screen switcher has a match flow (M2)
	get_tree().change_scene_to_file(SANDBOX_PATH)
