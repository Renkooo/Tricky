class_name VideoTab
extends SettingsTab
## Fullscreen, vsync, UI scale, screen shake -> [video] in settings.cfg (applied immediately).


func _ready() -> void:
	add_check(tr("VIDEO_FULLSCREEN"), bool(Settings.get_value("video", "fullscreen", false)),
			func(on: bool) -> void: Settings.set_value("video", "fullscreen", on))
	add_check(tr("VIDEO_VSYNC"), bool(Settings.get_value("video", "vsync", true)),
			func(on: bool) -> void: Settings.set_value("video", "vsync", on))
	add_slider(tr("VIDEO_UI_SCALE"), Settings.UI_SCALE_MIN, Settings.UI_SCALE_MAX, 0.05,
			float(Settings.get_value("video", "ui_scale", 1.0)),
			func(v: float) -> void: Settings.set_value("video", "ui_scale", v))
	add_check(tr("VIDEO_SHAKE"), bool(Settings.get_value("video", "screen_shake", true)),
			func(on: bool) -> void: Settings.set_value("video", "screen_shake", on))
