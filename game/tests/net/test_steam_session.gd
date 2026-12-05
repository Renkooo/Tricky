extends GutTest

const SteamSession = preload("res://net/steam_session.gd")


class FakeSteam extends RefCounted:
	var create_calls := 0
	var joins: Array[int] = []
	var left: Array[int] = []

	func createLobby(_type: int, _max_members: int) -> void:
		create_calls += 1

	func joinLobby(id: int) -> void:
		joins.append(id)

	func leaveLobby(id: int) -> void:
		left.append(id)

	func getLobbyData(_id: int, _key: String) -> String:
		return ""

	func run_callbacks() -> void:
		pass


func test_host_can_retry_and_leaves_abandoned_lobby() -> void:
	var session := SteamSession.new()
	var steam := FakeSteam.new()
	session._steam = steam
	add_child_autofree(session)
	assert_eq(session.host(10, "1"), OK)
	var first_attempt: int = session._attempt
	session._on_timeout(first_attempt)
	assert_eq(session.host(10, "1"), OK)
	session._on_lobby_joined(123, 0, false, 1)
	session._on_timeout(first_attempt)
	assert_eq(steam.create_calls, 2)
	assert_eq(steam.left, [] as Array[int])
	session._on_lobby_created(2, 0)
	assert_eq(steam.left, [123] as Array[int])


func test_join_can_retry_same_lobby_despite_late_failure() -> void:
	var session := SteamSession.new()
	var steam := FakeSteam.new()
	session._steam = steam
	add_child_autofree(session)
	watch_signals(session)
	assert_eq(session.join(123, "1"), OK)
	session._on_timeout(session._attempt)
	assert_eq(session.join(123, "1"), OK)
	session._on_lobby_joined(123, 0, false, 2)
	session._on_lobby_joined(456, 0, false, 1)
	assert_signal_emit_count(session, "failed", 1)
	assert_eq(steam.left, [456] as Array[int])
	session._on_lobby_joined(123, 0, false, 1)
	assert_signal_emitted_with_parameters(session, "failed", ["This Steam lobby does not belong to Tricky."], 1)
	assert_eq(steam.joins, [123, 123] as Array[int])
