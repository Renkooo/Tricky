# 04 — Networking

## 1. Model
- **Host = server + player**, with up to 10 total slots. Bots fill empty slots and are simulated on the host or their team's tower owner.
- **Steam:** a friends-only Steam lobby supplies the host's Steam ID. Godot's `SteamMultiplayerPeer` sends existing RPCs over Steam Networking Sockets. The Spacewar test configuration uses AppID **480**.
- **Direct IP:** `ENetMultiplayerPeer` uses UDP port **7777** by default. This is available for LAN, VPN, and automated tests without Steam.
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
- `net/match_sync.gd` — routes gameplay events to/from host; the only place with gameplay RPCs (public API). Its RPC receivers live in child nodes `Sync/Srv` (`match_sync_srv.gd`, client->host + peer_left) and `Sync/Cl` (`match_sync_cl.gd`, host->client); both emit MatchSync signals.

## 4. Robustness
- Version string must match on join; else reject with a clear message.
- If a client disconnects mid-match: their tower freezes, they're marked "disconnected"; host may replace with a bot (setting) or count as eliminated.
- If the host disconnects: everyone returns to main menu with a message.
- No mid-match joining in v1 (join as spectator for next round is a stretch goal).

## 5. Testing
- Godot editor "Debug → Customize Run Instances" to run 2–4 instances locally.
- Add artificial latency/packet loss option in a dev menu (simulate in `Net.gd` by delaying/dropping outgoing snapshot packets) and test at 100 ms / 5 % loss.
- For a Steam transport smoke test, install the same GodotSteam build on two machines and sign in to two Steam accounts that are friends. Run the host command first and copy the printed Steam lobby ID to the client command:

  ```sh
  godot --headless --path game res://net/dev/match_smoke.tscn -- role=host transport=steam
  godot --headless --path game res://net/dev/match_smoke.tscn -- role=client transport=steam lobby=LOBBY_ID
  ```

- Steam invite: `Net.can_invite_steam_friends()` is true for any member of a Steam lobby; `Net.invite_steam_friends()` opens the overlay invite dialog or, if the overlay is not hooked, the Steam friends window (`steam://open/friends`). The lobby ID stays copyable as the last resort. The Steam lobby stays joinable for the whole session; `join_lock` rejects late joiners in the handshake.
- In exported builds, also test accepting an invite with Tricky open and from a closed game when Steam can launch the build, joining across separate networks, and losing the host mid-match. The smoke scene covers the lobby handshake and gameplay RPCs. The Steam overlay and launch arguments need an interactive check.

## 6. Implemented in M3-N1 (foundation)
**Handshake.** Client connects -> `Net._hello(version, name)` -> host replies `_welcome` (client emits `connected`, host emits `peer_joined(id)`) or `_rejected(reason)` and kicks the peer 0.3 s later. Reject reasons: version mismatch (`application/config/version`), lobby full (host counts as a player, max 6), `Net.join_lock` set (match in progress). Client timeout 8 s -> `connection_failed("Connection timed out...")`. Host lost after connecting -> `server_lost(reason)`.

**Lobby.** `NetLobby` (child node `/root/Net/Lobby`, no autoload) + pure `LobbyState`. Host owns the state and broadcasts the FULL state (`_cl_sync_lobby`) after every change. Clients send requests (`_srv_set_ready`, `_srv_set_name`, `_srv_set_cosmetics`) to the host. Slots carry `character`, `skin`, `color` (hex): the host validates ids against `Cosmetics` (bad values keep the old ones), defaults are distinct per slot (first unused character / skin / colour; bots too), a client sends its Settings look once after its first synced lobby state, and `build_cfg` copies them into `cfg.players` -> `Match.players[i]` (read by `Cosmetics.of_player`). `NetLobby.set_my_cosmetics()` changes your own look in the lobby (and saves it to Settings). `rule_overrides` is a lobby setting too. `start()` sets `Net.join_lock`, broadcasts `_cl_start_match(cfg)` (call_local), each peer fills `cfg.local_player_id` from its peer id and emits `match_starting(cfg)`.

**Snapshot layout** (`net/snapshot.gd`, little endian, positions fixed-point 1/8 px in i16 = +-4096 px = +-128 cells, clamped; towers are ~40 cells so i16 is enough):
| Part | Bytes | Fields |
|---|---|---|
| Header | 10 | tower_id u8, seq u16 (wraps), base_y i16, spawn_top_y i16, shift_cells i16, flags u8 (bit0 = falling piece present) |
| Falling piece (optional) | 8 | id u16, kind u8, rot_index u8, x i16, y i16 |
| Piece count | 2 | u16 |
| Piece | 9 (+3) | id u16, flags u8 (bit0 asleep, bit1 has_meta), x i16, y i16, rot i16 (radians wrapped to +-PI, scale 32767/PI); if has_meta: packed kind u8, rot_index u8, material u8 (index in `MaterialDB.ids()`) |
80 awake pieces = ~750 bytes (test limit 1200). `has_meta` is set by the sender the first time it sends a piece (and may repeat it for resync). Stale packets: `TowerSnapshot.is_newer(seq_a, seq_b)`.

**Dev simulation.** `Net.send_unreliable(node, method, to_peer, args)` applies `Net.latency_ms` / `Net.loss_pct` (also read from `settings.cfg` section `[dev]` keys `latency_ms`, `loss_pct`; setter `Net.set_sim`). The target RPC must be `@rpc("any_peer", "unreliable_ordered")`.

**Smoke test.** `game/net/dev/net_smoke.tscn`: `-- role=host [port=]` and `-- role=client ip=127.0.0.1 [port=] [version=]`.

## 7. Implemented in M3-N3 (networked match)
- **Authority.** Every peer simulates ONLY its own `Tower` (`MatchScene.towers`); other players are `RemoteTowerView`s (sprites + platform, no physics). The host runs the mode for everybody; remote players appear in `ctx.towers` as `RemoteTowerProxy` (height from `height_report`, piece tops from snapshots / `piece_settled`, effects forwarded). Clients run a `HudMirrorMode` (HUD state sent by the host at 5 Hz, unreliable). Finish-line hold pause (#28): no extra RPC, each peer pauses its own falling piece from the mirrored HUD flag `holding` (MatchNet._apply_hold_pause, up to 0.2 s late).
- **Snapshot routing.** Clients send to the host only (`TowerSync._rx_snapshot`), the host relays to the other clients (one upload per client). Header flag bit1 = `full`; meta byte now also carries `rot_index` (3 meta bytes: kind, rot_index, material). Sender: falling piece + awake pieces + pieces that just fell asleep (once); a `full` snapshot every 2 s lists every piece (receivers drop unlisted ones; log line `[tower_sync] full snapshot`); meta is sent for the first 3 sends of a piece and in full snapshots. Receivers merge deltas into a per-entry full state (`SnapshotBuffer`), interpolate 100 ms in the past, never extrapolate. Removed / dropped ids are tombstoned so late deltas cannot resurrect them; pieces below the drop line are culled.
- **Latency / loss.** All snapshot and HUD sends go through `Net.send_unreliable` (sim applies to the relay hop too). Reliable events are unaffected by the sim.
- **Reliable events.** client -> host: `piece_settled(pid, id, top_cells)`, `piece_dropped`, `height_report` (Tower already emits it at 5 Hz, no extra throttle). The host accepts them only when the sender's peer maps to `pid`. host -> clients: round start (index), PLAYING, round result (ranking, points, stats), `eliminated`, effects `shift_up`, `remove_piece` (to everybody so views drop it at once; the host also announces removals on its own tower), `stop_spawning`. Puzzle's "lower laser" needs no message: the laser row is part of the HUD state and the laser is only a rule + line.
- **Phases.** Host drives `COUNTDOWN -> PLAYING -> ROUND_END/MATCH_END` and tells the clients; clients tick the countdown for display only and wait for the host's PLAYING (they start ~latency/2 later than the host). Same cfg `seed` on every peer -> same piece sequence. Messages that arrive before `Match.configure` ran are held until `start_match()`.
- **Disconnects.** Client leaves: `MatchSync` records the player in `Match.left_players` (any phase) and emits `player_left(pid)`; the mode is told (`on_player_left`) while PLAYING, or by MatchScene right after PLAYING starts, for every round of the match (Survival: all lives lost, Puzzle: round over for them, Race: frozen, can no longer win; ranked by height). They stay in `player_ids` / standings. Leaving via the pause overlay's "Main menu" = `Net.leave()` + `Match.reset()`; `Match.reset()` / `Net.leave()` also drop `MatchSync`'s pending queue. Bot replacement: M5. Host lost: `Net.server_lost` -> `Match.reset()` (phase LOBBY, UI returns to the menu).
- **Stats.** `Net.stats()` = payload bytes/s of unreliable traffic (tx / rx), no ENet headers.
- **Measured** (2 headless processes, localhost): idle tower with 30 sleeping pieces = 590 B/s up (20 B delta x 20 Hz + 380 B full / 2 s); worst case with all 30 pieces awake = 5.8 KB/s up; real chaotic stacking 3-5 KB/s up. Client download = sum of the other towers (6 players, all awake worst case ~29 KB/s, normal 3-5 KB/s). RPC node-path overhead not included.
- **Dev smoke.** `net/dev/match_smoke.tscn` (`-- role=host|client [port=7790] [mode=survival|race] [pieces=40] [latency=100 loss=5]`).
- **Pause.** Online the pause overlay is overlay-only (tree keeps running); it blocks local piece commands (`MatchScene.input_blocked`) and closes when the round ends.
- **Back to lobby.** Host's results button -> `Lobby.return_to_lobby()`: clears `join_lock`, resets all ready flags, broadcasts `returned_to_lobby`; every peer resets Match and shows the lobby.
- **Known gaps.** Bots (M5), control-swap routing, spectators.

## 8. M4 spells and orbs
- `MatchSync` carries reliable orb spawn/remove, owner pickup claim, inventory updates, cast requests and effects. The host checks a claim against an active orb id and a cast against inventory, allowed ids and valid targets. Effect parameters, including wind direction and lightning's piece id, are chosen once by the host.
- The target tower's owner applies physics through `SpellRuntime`; other peers see the result in snapshots. Host `RemoteTowerProxy` removes lightning's piece immediately so ranking logic does not wait for a full snapshot.
- Snapshot `kind` packs the shape variant in its high bits (`kind | variant << 3`): 0 normal, 1 shrunk, 2 giant. Falling and settled pieces use the same byte count as M3. `SnapshotBuffer` keeps `variant` in merged state and `RemotePiece` draws it.
- Lobby settings now include `spells_enabled` and `disabled_spells`; mode defaults set the initial toggle. The host can change either before starting. M3's documented 3–5 KB/s expectation remains for normal pieces; giant pieces do not increase snapshot bytes per piece.

## 9. M6 platforms, wheel, chaos, control swap (M6-T2)
- **Crumble.** Host `RemoteTowerProxy.crumble_next()` -> `MatchSync.send_crumble(pid)` (reliable broadcast + local signal `crumble_requested`); the owner's `TowerSync` (hooked in `start()`) calls `Tower.crumble_next()`. The owner reports each vanished cell (`Tower.platform_crumbled` -> `report_crumbled` -> host -> broadcast `platform_crumbled(pid, x, y)`); `RemoteTowerView.crumble_cell` drops it. `proxy.crumble_cells_left()` counts down locally from the view's map. Remote views do not show the 1 s warning shake (cell just disappears).
- **See-saw.** Snapshot flag `FLAG_ANGLE` (4): an i16 angle (rad * 32767/PI) after the flags, only when non-zero (no extra bytes on normal maps). `SnapshotBuffer` interpolates it; `RemoteTowerView` tilts the whole platform drawing about the `pivot` cell centre.
- **Wheel.** `RemotePiece` draws `Kind.WHEEL` as a circle; `top_cells` uses centre minus radius.
- **Piece info for modes.** `RemotePieceInfo` offers `id`, `top_cells()` and `cell_centers_px()` (built from the snapshot entry, same maths as `SettledPiece`), so LaserWatcher also checks vertical lasers on remote towers. Reported-only pieces (no snapshot yet) have no cell centres.
- **Meteors** (`Tower.spawn_meteor`) are not in snapshots: only the owner sees them (their effect on the tower arrives via settled pieces).
- **Chaos messages.** Host: `send_chaos_warning(event_id, in_s, params)`, `send_chaos_start(event_id, params)`, `send_chaos_end(event_id)`; reliable ordered; signals `chaos_warning / chaos_started / chaos_ended` on every peer (host and offline included).
- **Control swap.** Host `set_control_swap(a, b)` / `clear_control_swap()` (state `MatchSync.swap`, a pure `ControlSwap`, broadcast to all). Input sources call `MatchSync.route_command(src_pid, cmd, arg)` for movement/rotate/drop commands: true = swapped (do not apply locally). Client -> host `_srv_command` (target derived from the sender), host relays to the target's peer (`_cl_command`) or emits locally; every peer emits `command_delivered(pid, cmd, arg)` and `TowerSync` applies it with `Tower.handle_external_command`. Bots (peer_id < 0) are delivered locally on the host. Casting/targeting commands are never swapped. Latency: one RTT (client -> host -> client) for remote targets.
- **Wiring needed outside net/** (modes owner): in `MatchScene._on_command` and the bot `command` lambda call `Net.match_sync.route_command(pid, cmd, arg)` first and skip `tower.handle_command` when it returns true; call `Net.tower_sync.start(tower, id)` also offline (it is cheap, `_process` still only sends online) so swapped commands, crumble requests and `platform_crumbled` reach towers.

## 10. Online co-op (M6-T7)
- `team_size` (2|3, default 2) is a lobby setting (`LobbyState.settings`, clamped) and travels in the start cfg; every peer derives the same `ctx.teams`.
- One tower per team, simulated by ONE peer, the owner (`TeamOwner`): the first human member in slot order; a team of bots only, or a tower the host took over, belongs to the host. Everyone else has a `RemoteTowerView` (the host's mode sees one shared `RemoteTowerProxy` for all members). Snapshots are keyed by the tower id (first member); the host accepts them from any member of the team.
- Non-owner members: `MatchScene._on_command` -> `MatchSync.route_command` -> `_srv_command` (host) -> `_deliver` -> `_cl_command` to the owner, which applies `handle_external_command(cmd, slot)` (TowerSync hook, member -> slot). Extra latency for non-owner teammates (client -> host -> owner) is accepted. Control swap uses the same path (target player's slot on the other tower).
- Bots of a team run on the owner peer (real tower there), not on the host.
- Snapshot: `FLAG_MORE` (8) = u8 count + extra falling pieces after the first (`falling_more`, one per extra slot, 8 bytes each); absent for single-slot towers. Views draw them all.
- Leave: a non-owner member's slot is disabled on the owner (`MatchSync.send_slot_enabled`, via `RemoteTowerProxy.set_slot_enabled` from CoopMode). If the owner leaves, the host takes the tower over from the latest snapshot (`TowerBuilder.take_over`): leaver's slot becomes a medium bot, other members relay to the host (`Match.host_owned_towers`, kept for the rest of the match). Other co-op slots restart their piece queue after a takeover.
- Not done: `HudMirrorMode` already shows `team` / `teammates` (they come in the host's HUD state); the lobby dropdown for `team_size` is a UI task; the mirror spell does not apply to relayed member commands.

## 11. Ten players (M11)
- **Limits.** `Net.MAX_PLAYERS` = `LobbyState.MAX_SLOTS` = 10 (host + 9 clients, bots fill the rest). `_reject_reason`: `_names.size() + 1 >= MAX_PLAYERS` counts the host, so the 10th human is the last one accepted; a full lobby still admits a human while a bot slot exists (the bot is replaced).
- **MTU bound.** Every unreliable payload stays under ~1200 bytes (encoded snapshot / HUD chunk <= 1100 B + RPC args). `NetTraffic.max_packet` / `Net.stats().max_packet` tracks the largest one sent (smoke prints it).
- **Snapshots.** `TowerSnapshot.split()` cuts a snapshot with too many pieces into parts with the same header + falling piece and consecutive `seq`; only the first part keeps `full`, the rest are deltas that merge into it (a lost part shows as missing pieces until the next full, <= 2 s). Real towers (< ~90 awake pieces) are one packet.
- **HUD.** `_cl_hud(states, part, parts)`: the host splits `{player_id: state}` with `HudChunks.split` (<= 1000 B per chunk); clients merge the chunks and emit `hud_received` once the last chunk arrived.
- **Rate.** With more than 6 players towers are sent at 15 Hz instead of 20 Hz (`TowerSync.BIG_MATCH`); the 100 ms interpolation delay still covers one interval.
- **Measured** (10 participants: host + 2 clients + 7 bots, localhost, smoke towers of 240-390 pieces = worst case): max packet 1116 B in race / sabotage / coop with and without 100 ms / 5 % loss; client download 20-45 KB/s in sabotage / race at 15 Hz (pathological piles), 6-19 KB/s in coop.
