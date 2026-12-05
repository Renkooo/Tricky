class_name LobbyTheme
extends RefCounted
## The lobby uses the project theme at a smaller default font size so ten player rows plus the
## match settings fit one screen without scrolling.


static func compact(font_size: int) -> Theme:
	var base: Theme = ThemeDB.get_project_theme()
	var t: Theme = base.duplicate() if base != null else Theme.new()
	t.default_font_size = font_size
	return t
