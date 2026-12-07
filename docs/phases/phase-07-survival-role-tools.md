# Phase 7: Survival, part 2 (role tools and balance)

| | |
|---|---|
| PDF phase | 2 (Survival core loop), part 2 of 2. **Completes PDF Phase 2** |
| Depends on | Phase 6 |
| Unlocks | Phase 8, after the user's survival playtest |
| Start command | "Start phase 7" |

## Goal
Each role's tool changes what the group does. The survival loop is balanced and tunable without code.

## Decisions in force
- **C:** Unfilled roles' tools can be picked up by anyone (a world item).
- **Avoid pay-to-win** later: none of these tools can ever be sold or boosted (PDF Phase 5).

## Steps

### 7.1 Tools (all in `Scripts/Server/RoleTools.server.luau` + `Scripts/Client/RoleToolsClient.client.luau`)
| Role | Tool | What it does | Limits |
|---|---|---|---|
| **Cashier** | Cameras and locks | Opens a CCTV view (reuse `CCTVClient`) where Miguel **is** visible during survival. Can lock or unlock any one door remotely | A door stays locked 20 s, 40 s cooldown. Using CCTV means standing still at the counter |
| **Pumper** | Big-bike lure | Starts the big bike (`bigbike_start`, `bigbike_idle_loop`), which draws Miguel to the pumps for 15 s | 90 s cooldown. Pumper must be at the bike |
| **Rider** | The one unlocked exit | Only the Rider sees an outline on the one shutter that can be opened from the inside. The exit changes per run. Opening it gives the group a way to loop outside for 30 s | Once per run. Only the Rider can see the outline, so they must **say** where it is |
| **Guard** | Keys + flashlight | Keys open locked rooms (the storage, the office) that have hiding spots and items. The flashlight beam on Miguel for 2 s makes him flinch and stop (stun 3 s) | Flashlight battery (30 s total, recharges slowly). Stun has a 20 s cooldown |

- Unfilled roles: their tool becomes a world item (`J_ToolPickup_<Role>`) that anyone can carry, with the same limits.
- The flashlight (`F`) from the existing controller becomes Guard-only. Others get a weak phone light.

### 7.2 Tuning file: `Modules/SurvivalTuning.luau`
Every number in phases 6 and 7 in one place: Miguel speeds, sense ranges, cooldowns, durations, threat curve, run length, scare gap. Comments explain each one. Changing a value needs no other code change.

### 7.3 Communication support (decision D)
- **Ping wheel** (hold Q / tap button): "Nandito siya!" *(He's here!)*, "Tago!" *(Hide!)*, "Tulong!" *(Help!)*, "Dito ang exit" *(Exit here)*. Shows a marker for 5 s.
- This keeps text-only players in the game when there is no time to type.

### 7.4 Balance pass
- Claude runs scripted test runs with fake players (dummy characters following simple routes) to check that Miguel's pressure and the tools' cooldowns don't break the loop (no permanent stun-lock, no impossible runs).
- Default target from the phase 5 playtest (or 15 min). A full 4-player run should be survivable but tense, and a solo run should be hard but possible.

### 7.5 Analytics
`tool_used {role, tool, t}`, `ping_used {kind}`.

## Self-test (Claude runs these)
1. Each tool works alone, with its limits and cooldowns.
2. A stun-lock check: the Guard can't keep Miguel stunned forever (cooldown + battery).
3. Unfilled-role tool pickups work in a 1-player run.
4. 4-player local server: each player sees only their own role's UI. The Rider's exit outline shows only for the Rider.
5. Change three values in `SurvivalTuning.luau` and confirm the game picks them up.
6. Full run with no errors.

## Done when (PDF Phase 2 acceptance)
- [ ] Each role's tool changes what the group does
- [ ] A run lasts the target length
- [ ] The tuning file controls the balance
- [ ] (After the playtest) testers want a second run

## User checks (required before phase 8)
- [ ] **Survival playtest with 4 people:** did every role matter? Did they want another run?
- [ ] Give Claude the results; fixes go in before phase 8

## Out of scope
Story, sins, evidence (phase 8).
