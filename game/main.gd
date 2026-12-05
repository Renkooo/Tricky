extends Node
## Root screen switcher: holds exactly one screen (menu, solo setup, match, final results) at a
## time and follows Match.phase_changed (docs/03 §6). The round-end results are an overlay.

const MAIN_MENU: PackedScene = preload("res://ui/main_menu/main_menu.tscn")
const SOLO_SETUP: PackedScene = preload("res://ui/solo_setup/solo_setup.tscn")
const MATCH_SCENE: PackedScene = preload("res://modes/match_scene/match_scene.tscn")

var screen: Node  ## the current screen
var results: Results  ## open round / match results over the frozen match (null otherwise)
var _overlay: CanvasLayer  ## round-end results over the frozen match
var _last_cfg: Dictionary = {}  ## for "Play again"


func _ready() -> void:
	_overlay = CanvasLayer.new()
	_overlay.layer = 10
	add_child(_overlay)
	Match.phase_changed.connect(_on_phase)
	Net.lobby.match_starting.connect(start_match)
	Net.server_lost.connect(_on_server_lost)
	Net.steam_join_requested.connect(_on_steam_join_requested)
	Net.lobby.returned_to_lobby.connect(_go_lobby)
	show_screen(MAIN_MENU)


## Replaces the current screen with a new instance of the given scene.
func show_screen(scene: PackedScene) -> void:
	_set_screen(scene.instantiate())


## Configures and starts a match (the solo setup "Start" path). False if the config is invalid.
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


func show_campaign_select() -> void:
	CampaignRunner.clear()
	var s := CampaignSelect.new()
	s.play_requested.connect(start_campaign_level)
	s.back_requested.connect(show_screen.bind(MAIN_MENU))
	_set_screen(s)


func start_campaign_level(id: String) -> void:
	Match.reset()  # from a results card: configure() would reset (-> main menu -> clear the campaign) after begin()
	start_match(CampaignRunner.begin(id))


func show_training_setup() -> void:
	var s: SoloSetup = SOLO_SETUP.instantiate()
	s.training = true
	s.start_requested.connect(start_match)
	s.back_requested.connect(show_screen.bind(MAIN_MENU))
	_set_screen(s)


## Online screen: name, host / join. On success continues to the lobby.
func show_online() -> OnlineMenu:
	var s := OnlineMenu.new()
	s.lobby_entered.connect(show_lobby)
	s.back_requested.connect(show_screen.bind(MAIN_MENU))
	_set_screen(s)
	return s


func _on_steam_join_requested(lobby_id: int) -> void:
	if screen is OnlineMenu:
		screen.join_steam_lobby(lobby_id)
		return
	if Net.is_online() or screen is MatchScene:
		_show_message(tr("ONLINE_STEAM_INVITE"), tr("ONLINE_STEAM_INVITE_BUSY"))
		return
	show_online().join_steam_lobby(lobby_id)


func show_lobby() -> void:
	var s := LobbyScreen.new()
	s.leave_requested.connect(_leave_online)
	_set_screen(s)


func _leave_online() -> void:
	CrashLog.note("Online: left")
	Net.leave()
	Match.reset()
	if not screen is MainMenu:
		show_screen(MAIN_MENU)


func _on_server_lost(reason: String) -> void:
	_leave_online()
	_show_message("Disconnected", "Connection to the host was lost: %s" % reason)


func _show_message(title: String, message: String) -> void:
	var d := AcceptDialog.new()
	d.title = title
	d.dialog_text = message
	d.confirmed.connect(d.queue_free)
	d.canceled.connect(d.queue_free)
	add_child(d)
	d.popup_centered()


func _set_screen(node: Node) -> void:
	_clear_overlay()
	if screen:
		screen.queue_free()
	screen = node
	add_child(node)
	CrashLog.note("Screen: %s" % _screen_name(node))
	if node.has_signal("solo_requested"):
		CampaignRunner.clear()  # every way back to the main menu leaves the campaign
		node.solo_requested.connect(show_solo_setup)
		node.online_requested.connect(show_online)
		node.training_requested.connect(show_training_setup)
		node.campaign_requested.connect(show_campaign_select)


## "LobbyScreen (host)" etc. for the crash-log breadcrumbs.
static func _screen_name(node: Node) -> String:
	var s: Script = node.get_script()
	var n: String = String(s.get_global_name()) if s != null else ""
	if n == "":
		n = String(node.name)
	if Net.is_online():
		n += " (online %s)" % ("host" if Net.is_host() else "client")
	return n


func _on_phase(phase: int) -> void:
	match phase:
		Match.Phase.COUNTDOWN:
			_clear_overlay()
			if not screen is MatchScene:
				_set_screen(MATCH_SCENE.instantiate())
			if CampaignRunner.is_campaign_round() and Match.round_index == 1:
				_overlay.add_child(LevelIntro.new(CampaignRunner.current_level_id))
		Match.Phase.ROUND_END:
			_show_results(false)
		Match.Phase.MATCH_END:
			_clear_overlay()
			_show_results(true)  # overlay: the frozen towers stay visible (#16)
		Match.Phase.LOBBY:
			if screen is MatchScene:
				if Net.is_online():
					show_lobby()
				else:
					show_screen(MAIN_MENU)


func _show_results(final: bool) -> void:
	results = _make_results(final)
	_overlay.add_child(results)


func _make_results(final: bool) -> Results:
	var r := Results.new()
	r.final = final
	if screen is MatchScene:
		r.column_rect = (screen as MatchScene).columns.rect_of
	r.chosen.connect(_on_results_chosen)
	return r


func _on_results_chosen(action: String) -> void:
	match action:
		"next_level":
			start_campaign_level(CampaignRunner.next_level_id(CampaignRunner.current_level_id))
		"retry":
			start_campaign_level(CampaignRunner.current_level_id)
		"level_select":
			Match.reset()
			show_campaign_select()
		"next":
			Match.start_next_round()
		"again":
			start_match(_last_cfg)
		"lobby":
			if Net.is_host():
				Net.lobby.return_to_lobby()  # everybody follows (also calls _go_lobby here)
			else:
				_go_lobby()
		"menu":
			Net.leave()
			Match.reset()
			if results != null:  # reset() was a no-op (already LOBBY)
				show_screen(MAIN_MENU)


func _go_lobby() -> void:
	Match.reset()
	if results != null:  # reset() was a no-op (already LOBBY)
		show_lobby()


func _clear_overlay() -> void:
	results = null
	for c in _overlay.get_children():
		c.queue_free()
