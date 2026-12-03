class_name TeamOwner
extends RefCounted
## Online co-op: which peer simulates a team's tower (docs/04 §8). The owner is the first human member
## in slot order; a team of bots only (or a tower the host took over) is simulated by the host.


## Player id that owns the team tower, -1 = the host. `host_owned`: the host took the tower over.
static func owner_of(team: Array, players: Array, host_owned: bool = false) -> int:
	if host_owned:
		return -1
	for pid: int in team:
		for p: Dictionary in players:
			if int(p.player_id) == pid and not bool(p.get("is_bot", false)):
				return pid
	return -1


## Team (array of player ids) of `pid` in the running round; [] when the mode has no teams.
static func team_of(pid: int) -> Array:
	if Match.ctx != null:
		var t: int = Match.ctx.team_of(pid)
		if t >= 0:
			return Match.ctx.teams[t]
	return []


## Peer that simulates the tower `pid` plays on (a team's owner, else the player's own peer).
static func peer_of(pid: int) -> int:
	var team: Array = team_of(pid)
	if team.is_empty():
		return Match.peer_of(pid)
	var o: int = owner_of(team, Match.players, Match.host_owned_towers.has(int(team[0])))
	return Net.HOST_ID if o < 0 else Match.peer_of(o)


## True if `sender` may report for tower `tower_id`: itself, or a teammate (the owner reports).
static func owns(sender: int, tower_id: int) -> bool:
	if sender == tower_id:
		return true
	return sender >= 0 and sender in team_of(tower_id)
