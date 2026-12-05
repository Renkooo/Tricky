class_name CastFeed
extends Control
## Small toast list "<name> cast <Spell> on everyone" / "<name> used <Spell>" fed by Net.match_sync.spell_applied.

const ROW_H := 38.0

var log := CastFeedLog.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Net.match_sync.spell_applied.connect(_on_spell)


func _exit_tree() -> void:
	if Net.match_sync.spell_applied.is_connected(_on_spell):
		Net.match_sync.spell_applied.disconnect(_on_spell)


static func text_for(caster_name: String, spell_name: String, light: bool) -> String:
	return TranslationServer.translate("FEED_USED" if light else "FEED_CAST_ALL") % [caster_name, spell_name]


func _on_spell(spell_id: String, _victim: int, params: Dictionary, _strength: float) -> void:
	var caster: int = int(params.get("caster", -1))
	if caster < 0 or not Registry.spells.has(spell_id):
		return
	var light: bool = str(Registry.spells[spell_id].get("type", "")) == "light"
	var text: String = text_for(HudFormat.name_of(caster), HudFormat.spell_name(spell_id), light)
	if log.push(caster, spell_id, text, _now()):
		queue_redraw()


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _process(_delta: float) -> void:
	if log.entries.is_empty():
		return
	log.prune(_now())
	queue_redraw()


func _draw() -> void:
	var font: Font = get_theme_font("font", "HudLabel")
	var now: float = _now()
	var y: float = 0.0
	for e: Dictionary in log.entries:
		var a: float = log.alpha(e, now)
		var w: float = font.get_string_size(e.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 28.0
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.19, 0.12, 0.07, 0.85 * a)
		box.border_color = Color(0.54, 0.35, 0.21, a)
		box.set_border_width_all(2)
		box.set_corner_radius_all(14)
		draw_style_box(box, Rect2(0, y, w, ROW_H - 4.0))
		draw_string(font, Vector2(14, y + 24.0), e.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.97, 0.93, 0.82, a))
		y += ROW_H
