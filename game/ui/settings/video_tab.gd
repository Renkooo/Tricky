class_name VideoTab
extends SettingsTab
## Fullscreen, vsync, UI scale, screen shake -> [video] in settings.cfg (applied immediately).


func _ready() -> void:
	var modes: Array[String] = [tr("VIDEO_MODE_WINDOWED"), tr("VIDEO_MODE_BORDERLESS"), tr("VIDEO_MODE_EXCLUSIVE")]
	add_choice(tr("VIDEO_DISPLAY_MODE"), modes, Settings.DISPLAY_MODES.find(Settings.display_mode()),
			func(i: int) -> void: Settings.set_value("video", "display_mode", Settings.DISPLAY_MODES[i]))
	add_check(tr("VIDEO_VSYNC"), bool(Settings.get_value("video", "vsync", true)),
			func(on: bool) -> void: Settings.set_value("video", "vsync", on))
	var caps: Array[String] = []
	for c in Settings.FPS_CAPS:
		caps.append(tr("VIDEO_FPS_UNLIMITED") if c == 0 else str(c))
	var cur: int = Settings.FPS_CAPS.find(int(Settings.get_value("video", "max_fps", 0)))
	add_choice(tr("VIDEO_FPS_LIMIT"), caps, cur if cur >= 0 else Settings.FPS_CAPS.size() - 1,
			func(i: int) -> void: Settings.set_value("video", "max_fps", Settings.FPS_CAPS[i]))
	add_slider(tr("VIDEO_UI_SCALE"), Settings.UI_SCALE_MIN, Settings.UI_SCALE_MAX, 0.05,
			float(Settings.get_value("video", "ui_scale", 1.0)),
			func(v: float) -> void: Settings.set_value("video", "ui_scale", v))
	add_check(tr("VIDEO_SHAKE"), bool(Settings.get_value("video", "screen_shake", true)),
			func(on: bool) -> void: Settings.set_value("video", "screen_shake", on))
