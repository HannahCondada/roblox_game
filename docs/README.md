# JATOT Gas Station: Docs

| File | What it's for |
|---|---|
| `../JATOT_Planning.md` | The pre-development plan: audit, decisions and their reasons, prologue spec, architecture, risks, **Decision Log** (§10) |
| `CHECKLIST.md` | Master checklist across all phases. **Current phase is at the top.** |
| `phases/phase-NN-*.md` | Full spec per build phase: goal, decisions, files, steps, self-tests, done criteria, user checks |
| `ROLLBACK.md` | Created in phase 1: how to restore the pre-JATOT place |
| `playtest/` | Created in phase 5: playtest kits and results |
| `screenshots/` | Created in phase 3: screenshots per phase |

## How to run a phase
Say **"Start phase N"**. Claude then:
1. Reads this folder's phase file, `CHECKLIST.md`, and the Decision Log.
2. Checks the previous phase is fully ticked, including your **[U]** items. If not, it tells you what's missing and stops.
3. Builds the steps in order, commits after each, and runs the self-tests in Studio.
4. Ticks the **[C]** items, writes a short report, and stops. It never starts the next phase on its own.

To change a decision, say so in the same message ("Start phase 3, but make the logo blue"). Claude records it in the Decision Log.

Keep Roblox Studio open with the GASOLINAHAN place loaded while a phase runs.

## Phase list
| # | Phase | PDF phase |
|---|---|---|
| 1 | [Foundations](phases/phase-01-foundations.md) | 0 |
| 2 | [Roles, lobby, script](phases/phase-02-roles-lobby-script.md) | 1 |
| 3 | [Characters and world](phases/phase-03-characters-world.md) | 1 |
| 4 | [Scenes 1–3](phases/phase-04-scenes-1-3.md) | 1 |
| 5 | [Scenes 4–5, playtest build](phases/phase-05-scenes-4-5-playtest.md) | 1 |
| 6 | [Survival: Miguel hunts](phases/phase-06-survival-miguel-hunts.md) | 2 |
| 7 | [Survival: role tools](phases/phase-07-survival-role-tools.md) | 2 |
| 8 | [Chapter 1: hints, evidence](phases/phase-08-chapter1-hints-evidence.md) | 3 |
| 9 | [Chapter 1: flashbacks, confrontation](phases/phase-09-chapter1-flashbacks-confrontation.md) | 3 |
| 10 | [Multiplayer polish](phases/phase-10-multiplayer-polish.md) | 4 |
| 11 | [Monetization and launch](phases/phase-11-monetization-launch.md) | 5 |
