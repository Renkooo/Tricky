# Agent: Networking

**Folders:** `game/autoload/Net.gd`, `game/net/`, `game/ui/lobby/` (logic only; visuals with UI agent), `game/tests/net/`  ·  **Milestone:** M3 (+ net parts of M4, M6)

Read `docs/04_NETWORKING.md` fully — it is your spec.

## Build
1. `Net.gd`: `host(port)`, `join(ip, port)`, `leave()`, signals `connected`, `connection_failed(reason)`, `peer_joined(id)`, `peer_left(id)`, version handshake. Dev latency/loss simulation for outgoing unreliable packets.
2. `lobby.gd`: player slots (max 6, humans + bots), names/cosmetics, ready flags, host-only settings (mode, map, difficulty/custom rules, spells on/off, rounds, bots). Host broadcasts changes; clients see them live.
3. `snapshot.gd` (pure): encode/decode tower state to `PackedByteArray` (fixed-point positions, quantized rotation, only awake bodies + newly sleeping). Round-trip tests.
4. `tower_sync.gd`: 20 Hz send of local tower; remote `RemoteTowerView` builds sprite-only pieces and interpolates with ~100 ms buffer; handles piece creation/removal.
5. `match_sync.gd`: the only gameplay RPC hub. Client → host events (settled, dropped, height, cast, sabotage); host → client effects (apply_effect, inject_piece, chaos, orbs, lives, results). Locally (single-player/training) it calls the same functions directly — gameplay code must not care.
6. Disconnect handling per spec (freeze tower, bot replacement setting, host loss → main menu).
7. Control-swap chaos event support: host reroutes `InputCommand`s between two players for its duration.

## Done when
M3 checklist passes incl. a real Tailscale test, 100 ms / 5 % loss stays playable, snapshot tests pass, bandwidth < 30 KB/s per client with 6 players.
