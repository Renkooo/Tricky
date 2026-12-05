extends GutTest
## Harmful casts hit every opponent: never the caster or co-op teammates; victims that cannot take
## the spell are skipped while the others still get it.

var _saved_ids: Array[int] = []
var _saved_left: Array[int] = []


class StubTower:
	extends Node
	var pieces: Array = []

	func get_settled_pieces() -> Array:
		return pieces


class StubPiece:
	extends RefCounted
	var id: int = 7


func before_each() -> void:
	_saved_ids = Match.player_ids.duplicate()
	_saved_left = Match.left_players.duplicate()


func after_each() -> void:
	Match.player_ids = _saved_ids
	Match.left_players = _saved_left


func _ids(n: int) -> Array[int]:
	var out: Array[int] = []
	for i in n:
		out.append(i)
	return out


func _stub(has_piece: bool) -> StubTower:
	var t := StubTower.new()
	if has_piece:
		t.pieces = [StubPiece.new()]
	add_child_autofree(t)
	return t


func test_all_hits_every_opponent_in_ten_players() -> void:
	Match.player_ids = _ids(10)
	var got: Array[int] = SpellRules.targets(3, "all")
	assert_eq(got.size(), 9)
	assert_does_not_have(got, 3)


func test_left_players_are_skipped() -> void:
	Match.player_ids = _ids(4)
	Match.left_players = [2] as Array[int]
	assert_eq(SpellRules.targets(0, "all"), [1, 3] as Array[int])


func test_self_rule_is_caster_only() -> void:
	Match.player_ids = _ids(4)
	assert_eq(SpellRules.targets(1, "self"), [1] as Array[int])


func test_coop_teammates_and_own_tower_are_never_hit() -> void:
	Match.player_ids = _ids(6)
	var a: StubTower = _stub(true)  # team A: players 0, 1
	var b: StubTower = _stub(true)  # team B: players 2, 3
	var c: StubTower = _stub(true)  # team C: players 4, 5
	var towers: Dictionary = {0: a, 1: a, 2: b, 3: b, 4: c, 5: c}
	var got: Array[int] = SpellRules.targets(0, "all", towers)
	assert_does_not_have(got, 0)
	assert_does_not_have(got, 1)
	assert_eq(got.size(), 2, "one victim per enemy tower")
	assert_has(got, 2)
	assert_has(got, 4)


func test_prepare_all_skips_victims_that_cannot_take_it() -> void:
	var sys := SpellSystem.new()
	add_child_autofree(sys)
	var towers: Dictionary = {1: _stub(true), 2: _stub(false), 3: _stub(true)}
	var got: Dictionary = sys.prepare_all("lightning", [1, 2, 3] as Array[int], towers, 0)
	assert_eq(got.keys(), [1, 3], "victim 2 has nothing to strike and is skipped")
	assert_eq(int(got[1].caster), 0, "effect carries the caster for the UI")
	assert_eq(int(got[3].caster), 0)


func test_prepare_all_empty_when_nobody_can_take_it() -> void:
	var sys := SpellSystem.new()
	add_child_autofree(sys)
	var towers: Dictionary = {1: _stub(false), 2: _stub(false)}
	assert_true(sys.prepare_all("lightning", [1, 2] as Array[int], towers, 0).is_empty())
