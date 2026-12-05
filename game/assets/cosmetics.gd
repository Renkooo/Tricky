class_name Cosmetics
extends RefCounted
## Cosmetics catalog (docs/06 §3, 02 §11): 6 characters, 6 block skins, 8 accent colours.
## Everything is procedural today; painted art later replaces the drawers/shader per the same json.
## Cosmetics never touch physics. Unknown ids fall back to c1 / s1.

const ART := "res://assets/art/"
const SKIN_SHADER: Shader = preload("res://assets/shaders/block_skin.gdshader")
const MATERIAL_INDEX := {"wood": 0, "stone": 1, "ice": 2, "rubber": 3, "glue": 4, "moss": 5}
const DEFAULT_CHARACTER := "c1"
const DEFAULT_SKIN := "s1"
const COUNT := 6

static var _json_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}


static func colors() -> Array[Color]:
	var out: Array[Color] = []
	for h: String in ["e8665d", "f2b84b", "9ccc4f", "3fb8a4", "5aa9e6", "7b78e0", "b36ad9", "ee7fb0", "f08a3c", "8a9bb0"]:
		out.append(Color.html(h))
	return out


static func characters() -> Array[Dictionary]:
	return _list("c")


static func skins() -> Array[Dictionary]:
	return _list("s")


static func ids(prefix: String) -> Array[String]:
	var out: Array[String] = []
	for i in range(1, COUNT + 1):
		out.append("%s%d" % [prefix, i])
	return out


## Hex string or Color -> Color; empty/invalid values (e.g. an unset setting) fall back to the first catalog colour.
## Palette colour for a player without an own colour: slot `idx` as before, but skipping colours
## another player picked or an earlier default player already got (a human may pick a bot's colour).
static func _default_color(players: Array, idx: int, pal: Array[Color]) -> Color:
	var taken: Dictionary = {}
	for p: Variant in players:
		if p is Dictionary and (p as Dictionary).has("color"):
			taken[valid_color((p as Dictionary)["color"]).to_html(false)] = true
	var col: Color = pal[idx % pal.size()]
	for i in mini(idx + 1, players.size()):
		if players[i] is Dictionary and (players[i] as Dictionary).has("color"):
			continue
		var slot: int = i
		for _try in pal.size():
			if not taken.has(pal[slot % pal.size()].to_html(false)):
				break
			slot += 1
		col = pal[slot % pal.size()]
		taken[col.to_html(false)] = true
	return col


static func valid_color(v: Variant) -> Color:
	if v is Color:
		return v
	var h: String = str(v)
	return Color.html(h) if h != "" and Color.html_is_valid(h) else colors()[0]


static func valid_character(id: String) -> String:
	return id if id in ids("c") else DEFAULT_CHARACTER


static func valid_skin(id: String) -> String:
	return id if id in ids("s") else DEFAULT_SKIN


## Parsed character.json (kind "c") / skin.json (kind "s") of an id; {} if missing or broken.
static func data(kind: String, id: String) -> Dictionary:
	var path: String = "%s%s/%s/%s" % [ART, "characters" if kind == "c" else "skins", id,
			"character.json" if kind == "c" else "skin.json"]
	if not _json_cache.has(path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		_json_cache[path] = parsed if parsed is Dictionary else {}
	return _json_cache[path]


static func make_character(id: String, color: Color) -> CharacterView:
	var view := CharacterView.new()
	view.setup(valid_character(id), color)
	return view


## Cached ShaderMaterial for a node that draws its cells with the piece colour as vertex colour.
static func skin_material(id: String, color: Color, material_id: String = "wood") -> ShaderMaterial:
	id = valid_skin(id)
	var key: String = "%s|%s|%s" % [id, color.to_html(), material_id]
	if not _mat_cache.has(key):
		var d: Dictionary = data("s", id)
		var m := ShaderMaterial.new()
		m.shader = SKIN_SHADER
		m.set_shader_parameter("skin", int(d.get("shader_skin", 0)))
		m.set_shader_parameter("mat", int(MATERIAL_INDEX.get(material_id, 0)))
		m.set_shader_parameter("player_col", color)
		var amount: float = 0.0 if d.get("tint_mode", "blend") == "piece" else float(d.get("tint_amount", 0.3))
		m.set_shader_parameter("tint_amount", amount)
		m.set_shader_parameter("ink", Color.html(str(d.get("outline_color", "3d291f"))))
		_mat_cache[key] = m
	return _mat_cache[key]


## Menu preview: a 2x2 block in the skin (64x64 px).
static func preview_skin(id: String, color: Color, piece_color: Color = Color(0.93, 0.78, 0.45),
		material_id: String = "wood") -> Control:
	var p := SkinPreview.new()
	p.setup(id, color, piece_color, material_id)
	return p


## Cosmetics of a player: Match.players entry keys character/skin/color, else defaults by index.
static func of_player(players: Array, player_id: int) -> Dictionary:
	var idx: int = 0
	var entry: Dictionary = {}
	for i in players.size():
		if int(players[i].get("player_id", i)) == player_id:
			idx = i
			entry = players[i]
	var pal: Array[Color] = colors()
	var col: Color = _default_color(players, idx, pal)
	if entry.has("color"):
		col = valid_color(entry["color"])
	return {
		"character": valid_character(str(entry.get("character", "c%d" % (idx % COUNT + 1)))),
		"skin": valid_skin(str(entry.get("skin", "s%d" % (idx % COUNT + 1)))),
		"color": col,
	}


static func _list(prefix: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id in ids(prefix):
		out.append({"id": id, "name": str(data(prefix, id).get("name", id))})
	return out
