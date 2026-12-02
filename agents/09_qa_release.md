# Agent: QA & release

**Folders:** `game/tests/`, build scripts, `export/` (ignored by git)  ·  **Milestones:** check at every milestone, own M10 release

Spec: `docs/09_TESTING_RELEASE.md`.

## Each milestone
1. Run all GUT tests headless; report failures to the owning agent.
2. Run the milestone's "Ako otestovať" checklist yourself (multiple local instances for net features).
3. Check the Godot output for errors/warnings; check files against `07_CODING_STANDARDS.md` (size, typing, RPC placement, magic numbers).
4. File issues in `docs/ISSUES.md` (one line each: milestone, severity, area, description, repro steps).

## Release (M10)
1. Performance test: 6 towers (bots) × 80 pieces, 60 FPS target; network stats under limits.
2. Build via `build.sh`, test **both** zips: Windows on a clean Windows machine/VM and macOS on a Mac without Godot (launch, Gatekeeper steps, host, join, each mode, editor via `--editor`). Then cross-platform matches: Mac host + Windows client and vice versa.
3. Write `HOW_TO_PLAY.txt` in Slovak (one for each zip): controls, how to host/join over Tailscale, firewall + SmartScreen/Gatekeeper notes, where to drop new maps on that OS.
4. Tag release in git `v1.0.0`.
