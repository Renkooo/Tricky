# 09 — Testing & release

## 1. Automated (GUT)
- Tests in `game/tests/` mirroring source folders (`tests/core/test_piece_queue.gd`, …).
- Must-have test coverage: piece rotations & cell layouts, 7-bag fairness and seeding, map loading + validation, preset loading, snapshot encode/decode round-trip, scoring/ranking for every mode, spell/chaos registry loading, AI placement search returns legal placements.
- Run headless: `godot --headless --path game -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit`

## 2. Manual playtests
- Each milestone has an "Ako otestovať" checklist in `08_ROADMAP.md`.
- Multiplayer: run 2–4 local instances (Debug → Customize Run Instances) and once per milestone a real test over Tailscale.
- Dev menu (F1 in debug builds): show FPS, physics bodies count, network stats (ping, snapshot size, packet loss), toggle latency/loss simulation, spawn any piece/material, trigger any spell/chaos event, skip round.

## 3. Performance targets
60 FPS with 6 towers × ~80 pieces each on a mid-range laptop; snapshot bandwidth < 30 KB/s per client. Remote towers are visual only; settled pieces that are asleep cost nothing on the network.

## 4. Export (Windows + macOS)
- Export preset **"Windows Desktop"**: x86_64, embed PCK into exe, app icon (.ico), product name "Tricky", version from `project.godot`.
- Export preset **"macOS"**: universal binary (arm64 + x86_64), bundle id `sk.renkooo.tricky`, app icon (.icns), **ad-hoc code signing** (no Apple developer account, no notarization). Mac build is made on René's Mac (codesign tool available there).
- Maps/presets/campaign stay **outside** the PCK so René can add maps without rebuilding. Game loads `res://` defaults first, then overrides/adds from the user data folder:
  - Windows: `<exe_dir>/data/` (copied by build script)
  - macOS: `~/Library/Application Support/Tricky/data/` (an `.app` bundle must not be modified, it would break the signature). It holds only René's own or edited files (maps saved by the editor, overrides); defaults always come from res://, so updates are never shadowed by stale copies. Settings menu has a button "Otvoriť priečinok s mapami" (`OS.shell_open`).
  - One helper `autoload/Paths.gd` resolves these paths; nothing else knows about OS differences.
- Export templates for the exact Godot version must be installed (Editor → Manage Export Templates).
- `build.sh` (runs on René's Mac, builds both):
  1. run tests (fail = stop)
  2. Windows: `godot --headless --path game --export-release "Windows Desktop" ../export/win/Tricky/Tricky.exe`, copy `game/maps`, `game/presets`, `game/campaign` to `export/win/Tricky/data/`, add `HOW_TO_PLAY.txt` and `Tricky Editor.bat` → zip `export/Tricky_v<version>_Windows.zip`
  3. macOS: `godot --headless --path game --export-release "macOS" ../export/mac/Tricky.zip` (Godot outputs a zipped .app), add `HOW_TO_PLAY.txt` → `export/Tricky_v<version>_Mac.zip`
  4. print both paths + sizes
- `build.ps1` does the Windows part only (for building on a Windows PC).
- Editor shortcut on Mac: run `open Tricky.app --args --editor` (document in HOW_TO_PLAY).
- Unsigned builds trigger OS warnings — document in `HOW_TO_PLAY.txt`:
  - Windows SmartScreen: "Ďalšie informácie → Spustiť aj tak". Firewall prompt on first host: allow on private networks.
  - macOS Gatekeeper: first launch via right-click → Otvoriť → Otvoriť; if macOS says the app is damaged, run `xattr -dr com.apple.quarantine /cesta/k/Tricky.app` once. Firewall: allow incoming connections for the host.
- Cross-platform check before every release: Mac host + Windows client and Windows host + Mac client, one full match each.
