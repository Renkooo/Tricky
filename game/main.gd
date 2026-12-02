extends Node
## Root screen switcher: holds exactly one screen (menu, solo setup, match, final results) at a
## time and follows Match.phase_changed (docs/03 §6). The round-end results are an overlay.

const MAIN_MENU: PackedScene = preload("res://ui/main_menu/main_menu.tscn")
const SOLO_SETUP: PackedScene = preload("res://ui/solo_setup/solo_setup.tscn")
const MATCH_SCENE: PackedScene = preload("res://modes/match_scene/match_scene.tscn")

var screen: Node  ## the current screen
var _overlay: CanvasLayer  ## round-end results over the frozen match
var _last_cfg: Dictionary = {}  ## for "Hrať znova"


func _ready() -> void:
	_overlay = CanvasLayer.new()
	_overlay.layer = 10
	add_child(_overlay)
	Match.phase_changed.connect(_on_phase)
	show_screen(MAIN_MENU)


## Replaces the current screen with a new instance of the given scene.
func show_screen(scene: PackedScene) -> void:
	_set_screen(scene.instantiate())


## Configures and starts a match (the solo setup "Štart" path). False if the config is invalid.
func start_match(cfg: Dictionary) -> bool:
	if not Match.configure(cfg):
		return false
	_last_cfg = cfg
	Match.start_match()
	return true


func show_solo_setup() -> void:
	var s: SoloSetup = SOLO_SETUP.instantiate()
	s.start_requested.connect(start_match)
	s.back_requested.connect(show_screen.bind(MAIN_MENU))
	_set_screen(s)


func _set_screen(node: Node) -> void:
	_clear_overlay()
	if screen:
		screen.queue_free()
	screen = node
	add_child(node)
	if node.has_signal("solo_requested"):
		node.solo_requested.connect(show_solo_setup)


func _on_phase(phase: int) -> void:
	match phase:
		Match.Phase.COUNTDOWN:
			_clear_overlay()
			if not screen is MatchScene:
				_set_screen(MATCH_SCENE.instantiate())
		Match.Phase.ROUND_END:
			_show_results(false)
		Match.Phase.MATCH_END:
			_clear_overlay()
			var r := _make_results(true)
			_set_screen(r)
		Match.Phase.LOBBY:
			if screen is MatchScene or screen is Results:
				show_screen(MAIN_MENU)


func _show_results(final: bool) -> void:
	_overlay.add_child(_make_results(final))


func _make_results(final: bool) -> Results:
	var r := Results.new()
	r.final = final
	r.chosen.connect(_on_results_chosen)
	return r


func _on_results_chosen(action: String) -> void:
	match action:
		"next":
			Match.start_next_round()
		"again":
			start_match(_last_cfg)
		"menu":
			Match.reset()
			if screen is Results:  # reset() was a no-op (already LOBBY)
				show_screen(MAIN_MENU)


func _clear_overlay() -> void:
	for c in _overlay.get_children():
		c.queue_free()
