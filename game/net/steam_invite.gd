class_name SteamInvite
extends RefCounted
## Opens the Steam friends UI for a lobby. Pure logic so it can be tested with a fake Steam object.

const FRIENDS_URL := "steam://open/friends"


## Preferred: the overlay's invite dialog for `lobby_id`. If the overlay is not hooked into the
## game (renderer not supported, started outside Steam) falls back to the Steam friends window.
## `opener` is `OS.shell_open` unless a test injects another. Returns OK when something opened.
static func open(steam: Object, lobby_id: int, opener: Callable = Callable()) -> Error:
	if steam == null or lobby_id <= 0:
		return ERR_UNAVAILABLE
	if bool(steam.call("isOverlayEnabled")):
		steam.call("activateGameOverlayInviteDialog", lobby_id)
		return OK
	push_warning("SteamInvite: overlay is not enabled, opening the Steam friends window instead.")
	if not opener.is_valid():
		opener = OS.shell_open
	return opener.call(FRIENDS_URL) as Error
