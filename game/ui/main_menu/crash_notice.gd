class_name CrashNotice
extends AcceptDialog
## Main-menu notice after an unclean exit (issue #27): "OK" + "Open folder" (crash reports).
## Shown once per start; `show_if_pending` does nothing when there is no new report.

const OPEN_ACTION := &"open_folder"


## Adds and pops up the notice on `parent` if CrashLog saved a report at this start.
static func show_if_pending(parent: Node) -> CrashNotice:
	if CrashLog.pending_report == "":
		return null
	CrashLog.pending_report = ""  # once
	var d := CrashNotice.new()
	parent.add_child(d)
	d.popup_centered()
	return d


func _init() -> void:
	title = tr("CRASH_NOTICE_TITLE")
	dialog_text = tr("CRASH_NOTICE_TEXT")
	ok_button_text = tr("CRASH_NOTICE_OK")
	add_button(tr("CRASH_NOTICE_OPEN"), true, OPEN_ACTION)
	custom_action.connect(_on_action)
	confirmed.connect(queue_free)
	canceled.connect(queue_free)


func _on_action(action: StringName) -> void:
	if action == OPEN_ACTION:
		CrashLog.open_reports_folder()
