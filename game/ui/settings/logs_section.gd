class_name LogsSection
extends VBoxContainer
## Settings > Profile: "Open logs folder" + a one-line hint (issue #27 crash log).

var open_button: Button


func _ready() -> void:
	open_button = UiKit.button(tr("SETTINGS_OPEN_LOGS"), CrashLog.open_logs_folder)
	open_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_child(open_button)
	var hint := UiKit.label(tr("SETTINGS_LOGS_HINT"))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(hint)
