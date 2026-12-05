extends GutTest

const SteamSessionScript = preload("res://net/steam_session.gd")


class FakeSteam:
	extends RefCounted
	var overlay: bool = true
	var invited: int = 0

	func isOverlayEnabled() -> bool:
		return overlay

	func activateGameOverlayInviteDialog(id: int) -> void:
		invited = id


var _opened: Array[String] = []


func _opener(url: String) -> Error:
	_opened.append(url)
	return OK


func test_overlay_available_opens_invite_dialog() -> void:
	var steam := FakeSteam.new()
	assert_eq(SteamInvite.open(steam, 42, _opener), OK)
	assert_eq(steam.invited, 42)
	assert_eq(_opened.size(), 0)


func test_overlay_missing_falls_back_to_friends_window() -> void:
	var steam := FakeSteam.new()
	steam.overlay = false
	assert_eq(SteamInvite.open(steam, 42, _opener), OK)
	assert_eq(steam.invited, 0)
	assert_eq(_opened, [SteamInvite.FRIENDS_URL] as Array[String])


func test_no_lobby_or_steam_is_unavailable() -> void:
	assert_eq(SteamInvite.open(FakeSteam.new(), 0, _opener), ERR_UNAVAILABLE)
	assert_eq(SteamInvite.open(null, 5, _opener), ERR_UNAVAILABLE)


func test_session_without_steam_cannot_invite() -> void:
	var session: Node = SteamSessionScript.new()
	assert_false(session.can_invite())
	assert_eq(session.invite(_opener), ERR_UNAVAILABLE)
	session.set_joinable(true)  # must not crash without Steam
	session.free()
