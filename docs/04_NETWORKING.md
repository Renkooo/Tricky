# 04 — Networking

## 1. Model
- **Host = server + player** (Godot ENet, `ENetMultiplayerPeer`), UDP port **7777** (configurable). Max 6 players (+ AI bots fill empty slots, simulated on host).
- Friends connect by IP over **Tailscale / Radmin VPN / ZeroTier** (recommended) or with port forwarding. No relay/master server in v1.
- **Physics is NOT deterministic** across PCs, so we never simulate the same tower on two machines.

### Authority split
| Thing | Authority |
|---|---|
| A player's own tower (falling piece, settled pieces physics) | **that player's client** |
| Match state: phase, rounds, scores, eliminations, timers, seed, chaos schedule, orb spawns, spell validation, sabotage queue | **host** |
| AI bots' towers | host |
| Lobby settings | host |

Effects that change *your* tower (wind, ice, lightning on you…) are **sent to you** and you apply them locally to your own simulation.

## 2. Messages
### Reliable (RPC, `reliable`)
- Lobby: `join_request(name, version)`, `player_list(...)`, `player_cosmetics(...)`, `settings_changed(...)`, `ready(bool)`, `start_match(seed, rules, map_id, player_order)`
- Gameplay events from client → host: `piece_settled(id, piece_type)`, `piece_dropped(id)`, `height_report(h)`, `cast_spell(kind, target)`, `sabotage(target, kind)`
- Host → clients: `apply_effect(effect_id, params, duration)`, `chaos_announce(event_id, t_start)`, `chaos_apply(event_id)`, `orb_spawn(player_id, pos, kind)`, `life_lost(player_id)`, `eliminated(player_id)`, `round_result(ranking)`, `scores(...)`, `inject_piece(player_id, piece_kind)`
- Host decides race finish / survival / puzzle results using client reports + its own timers. (We trust friends; no anti-cheat.)

### Unreliable (`unreliable_ordered`, separate channel)
- **Tower snapshots** client → host → others at **20 Hz**: for the falling piece and every *awake* settled piece: `id (u16), x, y (i16, 1/8 px precision via fixed-point), rot (i16), material (u8 only when changed)`. Sleeping bodies are sent once when they fall asleep, then skipped.
- Remote towers are drawn by **interpolating** between snapshots with ~100 ms buffer. Remote pieces are visual-only (`Sprite`/`Node2D`, no physics).

## 3. Files
- `autoload/Net.gd` — host(port), join(ip, port), leave(), peer list, version check, disconnect handling.
- `net/lobby.gd` — lobby state + RPCs.
- `net/snapshot.gd` — pure encode/decode of snapshots (`PackedByteArray`), unit-tested.
- `net/tower_sync.gd` — sends local tower snapshots, receives and interpolates remote towers.
- `net/match_sync.gd` — routes gameplay events to/from host; the only place with gameplay RPCs.

## 4. Robustness
- Version string must match on join; else reject with a clear message.
- If a client disconnects mid-match: their tower freezes, they're marked "disconnected"; host may replace with a bot (setting) or count as eliminated.
- If the host disconnects: everyone returns to main menu with a message.
- No mid-match joining in v1 (join as spectator for next round is a stretch goal).

## 5. Testing
- Godot editor "Debug → Customize Run Instances" to run 2–4 instances locally.
- Add artificial latency/packet loss option in a dev menu (simulate in `Net.gd` by delaying/dropping outgoing snapshot packets) and test at 100 ms / 5 % loss.
