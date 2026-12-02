extends Node
## Root scene switcher: holds exactly one screen (menu, lobby, match, ...) at a time.

const MAIN_MENU: PackedScene = preload("res://ui/main_menu/main_menu.tscn")

var _screen: Node


func _ready() -> void:
	show_screen(MAIN_MENU)


## Replaces the current screen with a new instance of the given scene.
func show_screen(scene: PackedScene) -> void:
	if _screen:
		_screen.queue_free()
	_screen = scene.instantiate()
	add_child(_screen)
