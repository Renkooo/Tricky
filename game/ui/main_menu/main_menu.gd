class_name MainMenu
extends Control
## Main menu (placeholder until M8). `solo_requested` is handled by Main (screen switcher).

signal solo_requested
signal online_requested
signal training_requested
signal campaign_requested

const SANDBOX_PATH := "res://core/sandbox/sandbox.tscn"


func _ready() -> void:
	UiSounds.install(get_tree())
	var back := MenuBackdrop.new()
	add_child(back)
	move_child(back, 0)
	_add_hero()
	var badge := SteamBadge.new()
	add_child(badge)
	badge.show_name(Net.get_steam_persona_name())
	%SoloButton.pressed.connect(solo_requested.emit)
	%OnlineButton.pressed.connect(online_requested.emit)
	%TrainingButton.pressed.connect(training_requested.emit)
	%SandboxButton.visible = OS.is_debug_build()  # dev tool
	%SandboxButton.pressed.connect(_on_sandbox)
	%EditorButton.visible = true  # issue #21: the map editor is part of the game
	%EditorButton.pressed.connect(EditorSession.open_from.bind(self))
	%CampaignButton.pressed.connect(campaign_requested.emit)
	var progress := CampaignProgress.new()
	progress.load()
	%CampaignButton.text = "%s   ★ %d/%d" % [tr("MENU_CAMPAIGN"), progress.total_stars(), Registry.campaign.size() * 3]
	%SettingsButton.pressed.connect(open_settings)
	%QuitButton.pressed.connect(get_tree().quit)
	%SoloButton.grab_focus()
	CrashNotice.show_if_pending(self)  # issue #27: last session crashed


## The player's chosen character (Settings > Profile) beside the buttons.
func _add_hero() -> void:
	var id: String = Cosmetics.valid_character(str(Settings.get_value("player", "character", Cosmetics.DEFAULT_CHARACTER)))
	var hex: String = str(Settings.get_value("player", "color", Cosmetics.colors()[0].to_html(false)))
	var hero: CharacterView = Cosmetics.make_character(id, Cosmetics.valid_color(hex))
	hero.scale = Vector2.ONE * 4.5
	hero.position = Vector2(%Stage.custom_minimum_size.x * 0.5, %Stage.custom_minimum_size.y - 30.0)
	%Stage.add_child(hero)


## Shows the settings screen over the menu; focus returns to its button afterwards.
func open_settings() -> void:
	var s := SettingsScreen.new()
	s.back_requested.connect(func() -> void:
		s.queue_free()
		%SettingsButton.grab_focus())
	add_child(s)


func _unhandled_key_input(e: InputEvent) -> void:
	if OS.is_debug_build() and e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_F12:
		EditorSession.open_from(self)


func _on_sandbox() -> void:
	get_tree().change_scene_to_file(SANDBOX_PATH)
