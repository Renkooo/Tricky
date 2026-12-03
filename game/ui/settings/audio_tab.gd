class_name AudioTab
extends SettingsTab
## Master / Music / SFX volume + mute -> [audio] in settings.cfg (applied immediately).


func _ready() -> void:
	for key: String in ["master", "music", "sfx"]:
		add_slider(tr("AUDIO_" + key.to_upper()), 0.0, 1.0, 0.05, float(Settings.get_value("audio", key, 1.0)),
				func(v: float) -> void: Settings.set_value("audio", key, v))
	add_check(tr("AUDIO_MUTE"), bool(Settings.get_value("audio", "mute", false)),
			func(on: bool) -> void: Settings.set_value("audio", "mute", on))
