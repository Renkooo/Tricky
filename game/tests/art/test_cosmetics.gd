extends GutTest
## Cosmetics catalog: 6 characters + 6 skins, valid json, fallbacks, every state / skin x material works.


func test_catalog_sizes() -> void:
	assert_eq(Cosmetics.characters().size(), 6)
	assert_eq(Cosmetics.skins().size(), 6)
	assert_eq(Cosmetics.colors().size(), 10)


func test_json_valid() -> void:
	for c in Cosmetics.characters():
		var d: Dictionary = Cosmetics.data("c", c.id)
		assert_eq(d.get("id"), c.id)
		assert_ne(str(d.get("name", "")), "")
		for k: String in ["main", "second", "skin", "extra"]:
			assert_true(d.palette.has(k), "%s palette %s" % [c.id, k])
		assert_true(ResourceLoader.exists("res://assets/art/characters/%s/%s" % [c.id, d.drawer]))
	for s in Cosmetics.skins():
		var d: Dictionary = Cosmetics.data("s", s.id)
		assert_eq(d.get("id"), s.id)
		assert_true(d.has("shader_skin") and d.has("tint_mode") and d.has("outline_color"))


func test_fallbacks() -> void:
	assert_eq(Cosmetics.valid_character("nope"), "c1")
	assert_eq(Cosmetics.valid_skin("nope"), "s1")
	assert_eq(autofree(Cosmetics.make_character("zzz", Color.RED)).character_id, "c1")
	assert_eq(Cosmetics.skin_material("zzz", Color.RED).get_shader_parameter("skin"), 0)


func test_every_character_plays_every_state() -> void:
	for c in Cosmetics.characters():
		var view: CharacterView = Cosmetics.make_character(c.id, Color.TOMATO)
		add_child_autofree(view)
		for st in CharacterView.STATES:
			view.play(st)
			for i in 3:
				view._process(0.2)
			assert_eq(view.pose().size() > 0, true)
		view.play(&"bogus")
		assert_eq(view.state, &"idle")
		await wait_frames(1)  # runs _draw


func test_one_shot_states_return_to_idle() -> void:
	var view: CharacterView = Cosmetics.make_character("c3", Color.SKY_BLUE)
	add_child_autofree(view)
	view.play(&"react")
	view._process(0.6)
	assert_eq(view.state, &"idle")
	view.play(&"win")
	view._process(5.0)
	assert_eq(view.state, &"win")


func test_every_skin_material_combination_builds() -> void:
	for s in Cosmetics.skins():
		for m in MaterialDB.ids():
			var mat: ShaderMaterial = Cosmetics.skin_material(s.id, Color.CORAL, m)
			assert_not_null(mat.shader, "%s/%s" % [s.id, m])
			assert_eq(mat.get_shader_parameter("mat"), Cosmetics.MATERIAL_INDEX[m])
	assert_same(Cosmetics.skin_material("s2", Color.CORAL, "ice"), Cosmetics.skin_material("s2", Color.CORAL, "ice"))


func test_preview_skin_is_a_control() -> void:
	var p: Control = Cosmetics.preview_skin("s4", Color.CORAL)
	add_child_autofree(p)
	assert_eq(p.custom_minimum_size, Vector2(64, 64))


func test_defaults_vary_by_player_index_and_respect_lobby_keys() -> void:
	var players: Array[Dictionary] = [{"player_id": 0}, {"player_id": 1}, {"player_id": 2, "character": "c6", "skin": "s5", "color": "3fb8a4"}]
	var a: Dictionary = Cosmetics.of_player(players, 0)
	var b: Dictionary = Cosmetics.of_player(players, 1)
	assert_ne(a.character, b.character)
	assert_ne(a.color, b.color)
	var c: Dictionary = Cosmetics.of_player(players, 2)
	assert_eq([c.character, c.skin], ["c6", "s5"])
	assert_eq(c.color, Color.html("3fb8a4"))


func test_piece_without_cosmetics_meta_stays_plain() -> void:
	var host := Node2D.new()
	add_child_autofree(host)
	var piece := RemotePiece.new()
	host.add_child(piece)
	assert_null(piece.material)
	host.set_meta("cosmetics", {"skin": "s3", "color": Color.CORAL})
	piece.setup(0, 0, Color.WHITE, 0, "ice")
	assert_not_null(piece.material)


func test_valid_color_falls_back_on_empty_or_invalid() -> void:
	assert_eq(Cosmetics.valid_color(""), Cosmetics.colors()[0])
	assert_eq(Cosmetics.valid_color("col1"), Cosmetics.colors()[0])
	assert_eq(Cosmetics.valid_color("00ff00"), Color(0, 1, 0))
	assert_eq(Cosmetics.of_player([{"player_id": 0, "color": ""}], 0)["color"], Cosmetics.colors()[0])
