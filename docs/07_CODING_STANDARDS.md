# 07 — Coding standards

## Must
- **Typed GDScript everywhere**: typed vars, params, returns, `Array[int]`, etc. Enable *Untyped declaration* warning as error in project settings.
- `snake_case` files/functions/vars, `PascalCase` classes (`class_name`) and nodes, `UPPER_SNAKE` constants.
- One script = one responsibility. Aim ≤ 250 lines per file, ≤ 40 lines per function. Split before it grows.
- No magic numbers in gameplay code — use `RuleSet`, data files or named constants.
- Prefer composition (child nodes / helper objects) over deep inheritance. Max one level of custom inheritance (`GameMode` → `RaceMode`).
- Pure logic (`PieceQueue`, snapshot encoding, scoring, AI placement search, map validation) in `RefCounted` classes with no scene dependencies → unit tested.
- Signals for "something happened"; method calls for "do this".
- No `get_node("../../..")` chains. Use exported `NodePath`s, `@onready` with unique names (`%Name`), or dependency injection via `setup()`.
- Autoloads only those listed in `03_ARCHITECTURE.md`. Don't add new ones without updating the doc.
- All `@rpc` functions live in `net/` or `autoload/Net.gd`.
- Errors: `push_error()` with context; data loading never crashes the game.
- Every public function has a one-line `##` doc comment.

## Don't
- No copy-pasted mode logic — put shared behavior in `GameMode` helpers or small components (`LivesComponent`, `FinishLineWatcher`, `PieceCounter`).
- No hard-coded mode/spell id checks in core code.
- No physics on remote (network) towers.
- No new dependencies/addons without asking René (allowed: GUT).
- No premature optimisation; measure first (Godot profiler).

## Git
- `main` always runs. Feature branches `m<N>-<topic>`.
- Commit messages: `type(scope): summary` (`feat`, `fix`, `refactor`, `test`, `docs`, `chore`).
- `.gitignore` for `.godot/`, `export/`, `*.import` caches as appropriate.

## Definition of done for any task
1. Works in the running game (not just compiles).
2. GUT tests added/updated for pure logic; all tests pass (`godot --headless -s addons/gut/gut_cmdln.gd`).
3. No new errors/warnings in the Godot output.
4. Docs updated if interfaces/data changed; decision logged in `docs/DECISIONS.md` if any.
