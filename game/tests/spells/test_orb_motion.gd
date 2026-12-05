extends GutTest

const MIN_X := 48.0
const MAX_X := 304.0
var _p: Dictionary = OrbMotion.params({})


func test_deterministic() -> void:
	var o := Vector2(100, -300)
	assert_eq(OrbMotion.position_at(o, 7.3, MIN_X, MAX_X, _p), OrbMotion.position_at(o, 7.3, MIN_X, MAX_X, _p))


func test_starts_at_origin() -> void:
	var o := Vector2(100, -300)
	assert_eq(OrbMotion.position_at(o, 0.0, MIN_X, MAX_X, _p), o)


func test_bounded_and_bob_amplitude() -> void:
	var o := Vector2(100, -300)
	var max_dy: float = 0.0
	for i in 2000:
		var pos: Vector2 = OrbMotion.position_at(o, i * 0.05, MIN_X, MAX_X, _p)
		assert_between(pos.x, MIN_X, MAX_X)
		max_dy = maxf(max_dy, absf(pos.y - o.y))
	assert_almost_eq(max_dy, 0.5 * Grid.CELL, 0.2)


func test_moves_right_then_bounces() -> void:
	var o := Vector2(MAX_X - 8.0, 0)
	assert_gt(OrbMotion.position_at(o, 0.1, MIN_X, MAX_X, _p).x, o.x - 1.0)
	assert_lt(OrbMotion.position_at(o, 2.0, MIN_X, MAX_X, _p).x, o.x)


func test_pickup_at_moved_position() -> void:
	var piece := ControlledPiece.new()
	piece.setup(1, PieceDefs.Kind.O, RuleSet.new(), Vector2(200, -128))
	var orb := SpellOrb.new()
	orb.setup(1, "light", Vector2(100, -112), 8.0, "glue", _p, MIN_X, MAX_X)
	assert_false(orb.touches(piece))
	orb.advance(2.0)  # 3 cells right, bob back at ~0
	assert_gt(orb.position.x, 190.0)
	assert_true(orb.touches(piece))
	piece.free()
	orb.free()


func test_orb_icon_id_matches_spell() -> void:
	var orb := SpellOrb.new()
	orb.setup(1, "dark", Vector2.ZERO, 18.0, "ice")
	assert_eq(orb.spell_id, "ice")
	orb.free()
