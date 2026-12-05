class_name ProfileTab
extends SettingsTab
## Player name + cosmetics pickers. Keys: [player] name, character, skin, color.

var name_edit: LineEdit
var cosmetics: VBoxContainer  ## "ProfileCosmetics": character / skin / colour pickers
var picker: CosmeticsSection


func _ready() -> void:
	_add_steam_name()
	name_edit = LineEdit.new()
	name_edit.max_length = LobbyState.MAX_NAME_LEN
	name_edit.text = String(Settings.get_value("player", "name", Net.player_name))
	name_edit.text_submitted.connect(func(_t: String) -> void: commit_name())
	name_edit.focus_exited.connect(commit_name)
	box.add_child(UiKit.row(tr("PLAYER_NAME"), name_edit))
	cosmetics = VBoxContainer.new()
	cosmetics.name = "ProfileCosmetics"
	box.add_child(cosmetics)
	picker = CosmeticsSection.new()
	cosmetics.add_child(picker)
	box.add_child(LogsSection.new())


## Issue #30: with Steam running the Steam name is the player name everywhere; show it read-only.
## The editable name below stays saved and is used when Steam is not running.
func _add_steam_name() -> void:
	var steam_name: String = Net.get_steam_persona_name()
	if steam_name.is_empty():
		return
	var shown := Label.new()
	shown.name = "SteamName"
	shown.text = steam_name
	box.add_child(UiKit.row("Steam", shown))
	var hint := UiKit.label(tr("PROFILE_STEAM_NAME"))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(hint)


## Cleans + stores the name and applies it to Net.
func commit_name() -> void:
	var n: String = LobbyState.clean_name(name_edit.text)
	name_edit.text = n
	Net.set_player_name(n)
	Settings.set_value("player", "name", n)
