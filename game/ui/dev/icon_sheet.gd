extends Control
## Dev tool: contact sheet of every spell icon. `godot --path game res://ui/dev/icon_sheet.tscn -- out=C:/x.png`

var _out: String = "user://icons.png"
var _frames: int = 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			_out = arg.substr(4)
	UiKit.fill(self)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("efe0bd"))
	var i := 0
	for id: String in SpellIcons.COLORS:
		var c := Vector2(90 + (i % 6) * 150, 90 + (i / 6) * 150)
		draw_circle(c, 56.0, Color(0.19, 0.12, 0.07, 0.9))
		SpellIcons.draw(self, id, c, 40.0)
		i += 1


func _process(_delta: float) -> void:
	_frames += 1
	if _frames == 5:
		get_viewport().get_texture().get_image().save_png(_out)
		get_tree().quit()
