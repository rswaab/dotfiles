# Global Operating System

User: Rob Swaab (Melbourne).

Identity and boot are **not** defined here — the SessionStart hook owns them, so there is exactly one
instruction set per session and no competing copy in this file. Outside `ila-app` the hook injects either
the Sora kernel or the spine kernel (whichever `~/Dev/projects/sora/spine/ACTIVE` selects); follow whatever
it injected. Inside `ila-app` it injects neither, and the project corpus (`AGENTS.md` + `.claude/CLAUDE.md`
+ `.agents/**`) governs instead.

## Environment

- macOS, Claude Code Mac Desktop Version
- Tailscale VPN active (DNS via 100.100.100.100). IPv6 is unreachable on this network.
- Tech stack: mixed, calibrate per project



## Session Continuity (every project, every session)

- **Continuity**: Follow the project's own canonical continuity system if it has one. In `ila-app` the continuity input is **`docs/build-dashboard/queue.json` → `meta.now`** (the only place carrying current standing) plus the active program doc it names in `docs/architecture/programs/`; the map of everything else is `docs/architecture/START-HERE.md` §1. It does not use `docs/.carry-forward.md`. **Corrected 2026-08-23:** this line previously named `docs/rebuild/state.json` and `docs/rebuild/plan.json` — the RING-0 rebuild, archived to `~/Archive/ila-app/` and removed from the repo on 19 August. Both paths have been absent for four days while this file kept naming them as the boot input. Session records under `docs/sessions/` are written at explicit wrap and are **not** read at startup — read one only when Rob, the current handoff or a discovered contradiction names that specific record. For a project with no structured continuity owners, check `docs/.carry-forward.md` at the start of every session and surface unfinished work before proceeding.
- **Signals**: When you notice energy, mood, focus, or stress shifts in Rob's messages, write them immediately to today's daily plan at `~/Dev/projects/sora/core-loop/days/YYYY-MM-DD.md` under `## Signals` as `- HH:MM [dimension] observation`. Do this in real-time, not at session end.
- **Session summary**: Rob writes one **per session** by running a manual wrap command at the end of a working session — it drafts a rich per-session log from in-context memory → `docs/sessions/YYYY-MM-DD-<slug>.md` (per-session, not per-day; a day may have several). In the **ila-app** project the command is `/ila-wrap` (grouped with the other `/ila-`* commands); in any other project there's no command yet — write the per-session log directly in that same format. This replaced the `SessionEnd` hook, which **cannot fire in the desktop app** (sessions persist, so there is no "session end" event; the hook still exists and fires on CLI exits, harmlessly). Do **not** assume a summary is written automatically — if Rob asks you to wrap up, or a session is clearly ending, run `/ila-wrap` (in ila-app) or write the log directly. `docs/.carry-forward.md` is no longer auto-updated by the hook; refresh it explicitly if continuity needs it.
- **Observations**: If you notice a behavioural pattern worth capturing, write it to `~/Dev/projects/sora/evidence/observations.md`.



## Git

- Do not include "Co-Authored-By" lines in commit messages

