class_name EditorUi
extends RefCounted
## Small widget builders shared by the editor panels (every control gets a tooltip) and the
## plain-language wording of validation messages.

const BUTTON_H := 44.0
const HINT_COLOR := Color(0.36, 0.22, 0.1)


static func heading(text: String) -> Label:
	var l := UiKit.label(text)
	l.add_theme_color_override("font_color", HINT_COLOR)
	l.add_theme_font_size_override("font_size", 26)
	return l


static func row(caption: String, ctrl: Control) -> HBoxContainer:
	return UiKit.row(caption, ctrl, 110.0)


static func button(text: String, tip: String, on_press: Callable, primary: bool = false) -> Button:
	var b := UiKit.button(text, on_press, primary)
	b.custom_minimum_size.y = BUTTON_H
	b.tooltip_text = tip
	return b


## Validation message (core/map_validator.gd) in words a map maker understands.
static func plain(msg: String) -> String:
	if msg == "platform is empty":
		return "Paint some platform cells for the pieces to land on."
	if msg == "map lists no modes":
		return "Tick at least one game mode."
	if msg.begins_with("mode '") and msg.contains(" needs a laser"):
		return "%s needs a laser: pick the Laser tool, choose Horizontal or Vertical and click the grid." % \
				HudFormat.mode_name(msg.split("'")[1])
	if msg.contains("laser (") and msg.contains("must be"):
		return "A laser is outside the grid or not above the platform. Click it again to remove it."
	if msg.begins_with("mode '") and msg.contains(" needs a "):
		var parts: PackedStringArray = msg.split("'")
		var line: String = msg.get_slice(" needs a ", 1).trim_suffix(" line")
		return "%s needs a %s line: pick the %s line tool and click a row." % [
				HudFormat.mode_name(parts[1]), line, line.capitalize()]
	if msg.contains(" line (") and msg.contains("must be above the highest platform"):
		return "The %s line must be higher than the platform." % msg.get_slice(" line", 0)
	if msg.contains("must be above the") and msg.begins_with("spawn"):
		return "The %s line is too high: the piece start must be above it." % msg.get_slice("above the ", 1).get_slice(" ", 0)
	if msg == "map has no name":
		return "Give the map a name."
	if msg.begins_with("crumble cells only"):
		return "Crumble cells only do something in Battle royale."
	return msg.substr(0, 1).to_upper() + msg.substr(1) + "."
