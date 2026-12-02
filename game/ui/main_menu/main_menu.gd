extends Control
## Main menu (placeholder until M8).


func _ready() -> void:
	%QuitButton.pressed.connect(get_tree().quit)
