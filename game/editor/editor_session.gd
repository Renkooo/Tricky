class_name EditorSession
extends RefCounted
## Keeps the edited document alive while a play-test replaces the editor screen.

const SCENE_PATH := "res://editor/map_editor.tscn"

static var doc: EditorMap = null  ## parked document (taken once by the next editor instance)


## Parks the document, starts the match and returns to the editor when Match is back to LOBBY.
static func start_playtest(tree: SceneTree, ctrl: EditorController, cfg: Dictionary) -> void:
	var main: Node = tree.current_scene
	if main == null or not main.has_method("start_match"):
		return
	doc = ctrl.doc
	if not main.start_match(cfg):
		return
	var w := Node.new()
	var back := func(phase: int) -> void:
		if phase == Match.Phase.LOBBY:
			(func() -> void:
				main.show_screen(load(SCENE_PATH))
				w.queue_free()).call_deferred()
	Match.phase_changed.connect(back)
	w.tree_exiting.connect(func() -> void: Match.phase_changed.disconnect(back))
	tree.root.add_child(w)


## Opens the editor as a screen of Main (called by the main menu).
static func open_from(menu: Node) -> void:
	var main: Node = menu.get_parent()
	if main.has_method("show_screen"):
		main.show_screen(load(SCENE_PATH))


static func take() -> EditorMap:
	var d: EditorMap = doc
	doc = null
	return d
