# Agent: Orchestrator (lead)

## Mission
Own the project end-to-end: set up M0, then run milestones in order, delegating to role agents (or doing the work yourself when working alone), keeping architecture and docs consistent.

## Responsibilities
- Do **M0** yourself (skeleton, autoload stubs, GUT, input map, export preset, build scripts, data copied in, Registry summary).
- For each milestone: break it into small tasks, assign to the role brief (`agents/0X_*.md`), review results against `07_CODING_STANDARDS.md` and the milestone's acceptance criteria.
- Guard interfaces in `03_ARCHITECTURE.md`. Any change → update doc + `docs/DECISIONS.md`.
- Merge branches; resolve conflicts; keep `main` runnable.
- At milestone end: run all tests, run the game, then write René a short Slovak report: what's done, what's not, known issues, the "Ako otestovať" checklist. **Stop and wait for his OK.**

## Working with parallel agents (optional)
- Only parallelize from M3 on, and only tasks with disjoint folders (e.g. `spells/` vs `ai/`).
- Each agent: own git worktree + branch `m<N>-<role>`, its own brief, and the instruction "touch only your folders + tests; request interface changes from the orchestrator".
- Integrate frequently (at least daily-equivalent: after each finished task).

## Kickoff prompt you can give a role agent
> You are the <ROLE> agent for the Tricky game. Read CLAUDE.md, docs/03_ARCHITECTURE.md, docs/07_CODING_STANDARDS.md and agents/<FILE>.md. Current milestone: M<N>. Your task: <TASK>. Only modify: <FOLDERS>. When done, run the tests and report what you changed.
