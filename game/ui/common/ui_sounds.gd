class_name UiSounds
extends Node
## Central UI sounds: hooks every button / tab bar that enters the tree (ui_click on press / tab change,
## a quiet rate-limited ui_hover on focus / mouse over). Installed once by `UiSounds.install()`.

const HOVER_DB := -10.0
const HOVER_GAP_MS := 90

static var _installed: bool = false
var _last_hover: int = 0


## Idempotent; call from any screen that is built (ScreenFrame, MainMenu).
static func install(tree: SceneTree) -> void:
	if _installed or tree == null:
		return
	_installed = true
	var n := UiSounds.new()
	n.name = "UiSounds"
	n.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child.call_deferred(n)
	tree.node_added.connect(n._hook)
	n._scan.call_deferred(tree.root)


func _scan(n: Node) -> void:
	_hook(n)
	for c in n.get_children():
		_scan(c)


func _hook(n: Node) -> void:
	if n is BaseButton:
		var b := n as BaseButton
		if b.focus_entered.is_connected(_hover):
			return  # already hooked (node_added raced the initial scan)
		b.pressed.connect(Audio.play_sfx.bind(&"ui_click", 0.0))
		b.focus_entered.connect(_hover)
		b.mouse_entered.connect(_hover)
	elif n is TabBar:
		(n as TabBar).tab_changed.connect(func(_i: int) -> void: Audio.play_sfx(&"ui_click"))


func _hover() -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_hover >= HOVER_GAP_MS:
		_last_hover = now
		Audio.play_sfx(&"ui_hover", HOVER_DB)
