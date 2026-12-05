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

## 4. Export (Windows, macOS, Linux)
- Export preset **"Windows Desktop"**: x86_64, embed PCK into exe, app icon (.ico), product name "Tricky", version from `project.godot`.
- Export preset **"macOS"**: universal binary (arm64 + x86_64), bundle id `sk.renkooo.tricky`, app icon (.icns), **ad-hoc code signing** (no Apple developer account, no notarization). Godot can export the ad-hoc-signed ZIP on both Linux and macOS.
- Export preset **"Linux"**: x86_64, embed the PCK in `Tricky.x86_64`.
- Defaults ship inside the PCK. The game loads them first and then checks the user data folder for additions and overrides:
  - Windows: `<exe_dir>/data/` (copied by build script)
  - macOS: `~/Library/Application Support/Tricky/data/` (an `.app` bundle must not be modified, it would break the signature). It holds only René's own or edited files (maps saved by the editor, overrides); defaults always come from res://, so updates are never shadowed by stale copies. Settings menu has a button "Otvoriť priečinok s mapami" (`OS.shell_open`).
  - Linux: `$XDG_DATA_HOME/Tricky/data/` or `~/.local/share/Tricky/data/` if unset. Only custom or edited files go here.
  - One helper `autoload/Paths.gd` resolves these paths; nothing else knows about OS differences.
- Export templates for the exact Godot version must be installed (Editor → Manage Export Templates).
- `build.sh` (all three by default on Linux or macOS; pass target names to choose):
  1. run tests (fail = stop)
  2. Windows: `godot --headless --path game --export-release "Windows Desktop" ../export/win/Tricky/Tricky.exe`, copy `game/maps`, `game/presets`, `game/campaign`, and `game/config` to `export/win/Tricky/data/`, add `HOW_TO_PLAY.txt` and `Tricky Editor.bat` → zip `export/Tricky_v<version>_Windows.zip`
  3. macOS: `godot --headless --path game --export-release "macOS" ../export/mac/Tricky.zip` (Godot outputs a zipped .app), add `HOW_TO_PLAY.txt` → `export/Tricky_v<version>_Mac.zip`
  4. Linux: `godot --headless --path game --export-release "Linux" ../export/linux/Tricky/Tricky.x86_64`, mark the executable and include `HOW_TO_PLAY.txt` → `export/Tricky_v<version>_Linux_x86_64.zip`.
- `build.ps1` does the Windows part only (for building on a Windows PC).
- Editor shortcut on Mac: run `open Tricky.app --args --editor` (document in HOW_TO_PLAY).
- Unsigned builds trigger OS warnings — document in `HOW_TO_PLAY.txt`:
  - Windows SmartScreen: "Ďalšie informácie → Spustiť aj tak". Firewall prompt on first host: allow on private networks.
  - macOS Gatekeeper: first launch via right-click → Otvoriť → Otvoriť; if macOS says the app is damaged, run `xattr -dr com.apple.quarantine /cesta/k/Tricky.app` once. Firewall: allow incoming connections for the host.
- Cross-platform check before every release: extract and launch each package on its native OS, then play a full match with Linux, Windows and macOS clients. Rotate the host across the three systems.

## 5. Continuous integration and release

- `.github/workflows/desktop.yml` runs on branch pushes, pull requests, and manual dispatch.
- The Ubuntu, Windows, and macOS jobs each run the full GUT suite, create their native release ZIP, verify its integrity, and briefly launch the packaged game headlessly. ZIPs are downloadable from successful jobs for 14 days. The macOS ZIP contains both Intel and Apple Silicon binaries; its CI startup check runs on Apple Silicon.
- From the repository root, fetch the release tags and run `python3 .github/scripts/prepare_release.py --dry-run` after committing the changes. The script uses the latest reachable release tag and non-merge commits since that tag. It selects a major bump for a Conventional Commit marked breaking, a minor bump for `feat:`, and a patch bump otherwise. Use `--bump major|minor|patch` to override the choice.
- Run the same command without `--dry-run` to update `game/project.godot`, `HOW_TO_PLAY.txt`, and `.github/RELEASE_NOTES.md`. The commit subjects are a draft. Edit the notes for players or pass `--notes-file path/to/notes.md` with the Markdown body. Commit these files and merge them to `main`.
- To publish, create and push a new matching tag on the merged commit, for example `git tag -a v1.2.0 -m "Tricky 1.2.0"` and `git push origin v1.2.0`. The three jobs validate the tag, game version, guide, and notes. If all jobs pass, GitHub publishes their tested ZIPs with the committed release notes. Untagged pushes, pull requests and manual runs never publish.
- Headless startup does not replace a graphical playtest or a real cross-platform multiplayer match.

## 6. Logs and crash reports (issue #27)

- Godot file logging is on in every build (`project.godot` `[debug] file_logging/*`, keeps 10 logs; `application/run/flush_stdout_on_print=true` so nothing is lost in a buffer). Everything printed, every error / script error and the native crash backtrace goes to `logs/godot.log` in the user folder; older sessions are renamed `godot<date>.log`.
- Release builds: Godot's crash handler is part of the official release templates too. On a native crash (segfault) it writes "Program crashed with signal ...", the engine version, a C++ backtrace (addresses only: release templates have no debug symbols) and the GDScript backtrace (`debug/settings/gdscript/always_track_call_stacks=true` makes GDScript stacks available in release builds) into the log, followed by our `crash_handler/message`. A freeze, Task Manager kill or power loss leaves no backtrace; then the breadcrumbs are the clue.
- `autoload/CrashLog.gd` prints a session header (game + Godot version, OS, CPU, GPU/renderer, screen, window mode, locale, Steam) and `[Tricky] hh:mm:ss ...` breadcrumbs (screens, match phases with mode/map/difficulty/players, online connect/peer/leave events). An `ErrorRing` logger (`OS.add_logger`) keeps the last 40 errors/warnings.
- Unclean-exit detection: each running game keeps `sessions/<pid>.txt` (header + breadcrumbs + recent errors, rewritten at most once a second). A clean quit deletes it. At the next start a marker whose process is gone becomes `crash_reports/crash_<date>.log` (marker text + the newest previous Godot log; the last 5 are kept) and the main menu says "Tricky closed unexpectedly last time" with "Open folder". Inactive under `--headless` (tests, smokes) unless the user arg `crashlog=1` is given.
- Where (user folder): Windows `%APPDATA%\Tricky\` · macOS `~/Library/Application Support/Tricky/` · Linux `${XDG_DATA_HOME:-~/.local/share}/Tricky/` → `logs/` and `crash_reports/`. Settings → Profile → "Open logs folder" opens `logs/`.
- To send a log: attach the newest `crash_reports/crash_*.log` (or the newest `logs/godot*.log` files) to a GitHub issue and say what you were doing.
