class_name ProfileTab
extends SettingsTab
## Player name (+ the cosmetics container the next task fills). Keys: [player] name, character, skin, color.

var name_edit: LineEdit
var cosmetics: VBoxContainer  ## "ProfileCosmetics": filled by the cosmetics task (characters / skins / colours)


func _ready() -> void:
	var l := Label.new()
	l.text = tr("PLAYER_NAME")
	box.add_child(l)
	name_edit = LineEdit.new()
	name_edit.max_length = LobbyState.MAX_NAME_LEN
	name_edit.custom_minimum_size.x = 360.0
	name_edit.text = String(Settings.get_value("player", "name", Net.player_name))
	name_edit.text_submitted.connect(func(_t: String) -> void: commit_name())
	name_edit.focus_exited.connect(commit_name)
	box.add_child(name_edit)
	# --- ProfileCosmetics: placeholder container, next task adds pickers here ---
	cosmetics = VBoxContainer.new()
	cosmetics.name = "ProfileCosmetics"
	box.add_child(cosmetics)


## Cleans + stores the name and applies it to Net.
func commit_name() -> void:
	var n: String = LobbyState.clean_name(name_edit.text)
	name_edit.text = n
	Net.set_player_name(n)
	Settings.set_value("player", "name", n)
