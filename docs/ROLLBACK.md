# Rollback point (before JATOT)

Recorded 2026-12-07, at the start of phase 1.

| | |
|---|---|
| Place | GASOLINAHAN |
| Place ID | 128144342912033 |
| Universe ID | 10781857627 |
| **Place version before any JATOT change** | **23** |
| Git commit with the matching scripts | `[P1.2]` commit (Studio scripts pulled into files) |

The old README said "version 5". That was out of date: Studio reports version 23.

## How to restore the pre-JATOT game
1. Creator Dashboard → Creations → GASOLINAHAN → the place → **Version History**.
2. Find **version 23** and choose **Restore**.
3. Or, without restoring anything: in Studio set `Config.GAME_MODE = "HATINGGABI"` in `ReplicatedStorage.Modules.Config`. The old night-shift game runs as before.

## Local backup
A `.rbxl` copy is not made automatically (the Studio tools can only save to Roblox).
To make one: Studio → **File → Save to File As…** → `roblox_game/backups/GASOLINAHAN_pre-JATOT.rbxl`.
The `backups/` folder is ignored by git.
