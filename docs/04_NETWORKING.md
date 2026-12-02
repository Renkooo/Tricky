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

## 6. Implemented in M3-N1 (foundation)
**Handshake.** Client connects -> `Net._hello(version, name)` -> host replies `_welcome` (client emits `connected`, host emits `peer_joined(id)`) or `_rejected(reason)` and kicks the peer 0.3 s later. Reject reasons: version mismatch (`application/config/version`), lobby full (host counts as a player, max 6), `Net.join_lock` set (match in progress). Client timeout 8 s -> `connection_failed("Connection timed out...")`. Host lost after connecting -> `server_lost(reason)`.

**Lobby.** `NetLobby` (child node `/root/Net/Lobby`, no autoload) + pure `LobbyState`. Host owns the state and broadcasts the FULL state (`_cl_sync_lobby`) after every change. Clients send requests (`_srv_set_ready`, `_srv_set_name`) to the host. `start()` sets `Net.join_lock`, broadcasts `_cl_start_match(cfg)` (call_local), each peer fills `cfg.local_player_id` from its peer id and emits `match_starting(cfg)`.

**Snapshot layout** (`net/snapshot.gd`, little endian, positions fixed-point 1/8 px in i16 = +-4096 px = +-128 cells, clamped; towers are ~40 cells so i16 is enough):
| Part | Bytes | Fields |
|---|---|---|
| Header | 10 | tower_id u8, seq u16 (wraps), base_y i16, spawn_top_y i16, shift_cells i16, flags u8 (bit0 = falling piece present) |
| Falling piece (optional) | 8 | id u16, kind u8, rot_index u8, x i16, y i16 |
| Piece count | 2 | u16 |
| Piece | 9 (+2) | id u16, flags u8 (bit0 asleep, bit1 has_meta), x i16, y i16, rot i16 (radians wrapped to +-PI, scale 32767/PI); if has_meta: kind u8, material u8 (index in `MaterialDB.ids()`) |
80 awake pieces = ~750 bytes (test limit 1200). `has_meta` is set by the sender the first time it sends a piece (and may repeat it for resync). Stale packets: `TowerSnapshot.is_newer(seq_a, seq_b)`.

**Dev simulation.** `Net.send_unreliable(node, method, to_peer, args)` applies `Net.latency_ms` / `Net.loss_pct` (also read from `settings.cfg` section `[dev]` keys `latency_ms`, `loss_pct`; setter `Net.set_sim`). The target RPC must be `@rpc("any_peer", "unreliable_ordered")`.

**Smoke test.** `game/net/dev/net_smoke.tscn`: `-- role=host [port=]` and `-- role=client ip=127.0.0.1 [port=] [version=]`.
