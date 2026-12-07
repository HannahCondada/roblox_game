# Phase 6: Survival, part 1 (Miguel hunts)

| | |
|---|---|
| PDF phase | 2 (Survival core loop), part 1 of 2 |
| Depends on | Phase 5 and the user's prologue playtest results |
| Unlocks | Phase 7 |
| Start command | "Start phase 6" |

## Goal
After the title card, the lockdown is a real threat. Miguel hunts; he can't be killed but can be delayed. The group survives until dawn or doesn't. **No story in this phase** (PDF).

## Decisions in force
- **#3:** No AI bots. The game must work with 1–4 players.
- **Run length target:** set from the phase 5 playtest. **Default until then: 15 minutes of survival** (`Config.J.SURVIVAL_SECONDS = 900`).
- **PDF risk:** repetition. Variation is built into this phase, not later.

## Read before starting
- `JATOT_Planning.md` §9 (the pathfinding spike)
- `HorrorDirector.server.luau` and `HorrorClient.client.luau` (event and scare patterns to reuse)
- `FirstPersonController.client.luau` (stamina, sprint, flashlight)
- Roblox docs on PathfindingService (`rbx-docs-search`); skill `rbx-perf-profiling`

## Decisions Claude proposes at the start of this phase
Claude asks the user before building step 6.4:
- **What happens when Miguel catches a player?** Recommended: **"Downed"**. The screen goes dark, the player can whisper on chat but not move, and a friend can revive them with a 4 s hold. If everyone is downed, the run is lost. Other options: out until dawn (spectate), or a single jump scare and a respawn at a safe spot with a penalty.

## Steps

### 6.1 Survival director: `Scripts/Server/SurvivalDirector.server.luau`
- Path `ServerScriptService.SurvivalSystems.SurvivalDirector`. Starts on `J_Scene == 6`.
- Owns the clock (reuse the ShiftManager clock idea: an in-world clock in `J_Clock`, the sky drifts toward dawn), the threat level (rises over time), win and lose.
- **Win:** dawn arrives with ≥ 1 player up. **Lose:** every player downed at once.
- Ending screens (simple for now): "UMAGA NA" *[It's morning]* or "HINDI KAYO NAKAABOT" *[You didn't make it]* + return to lobby.
- Debug: `J_SetClock`, `J_ThreatLevel`, `J_MiguelFreeze`.

### 6.2 Lockdown map: `WB.lockdown()`
- Shutters down on every exit. The store, office, restroom, storage, canopy, and pumps are all playable.
- **Hiding spots** (≥ 6): the restroom stall, under the counter, the storage closet, behind the ice chest, inside the office, the generator nook. Tag `J_Hide`.
- **Dark zones:** the canopy lights flicker on and off with the threat level. A few emergency lights stay on.
- **Choke points and loops** so chases have a way around (check the layout supports at least two loops).

### 6.3 Miguel's AI: `Scripts/Server/MiguelAI.server.luau`
State machine: `Patrol → Suspicious → Chase → Search → Patrol`, and `Stunned` (delayed).
- **Patrol:** visits weighted waypoints (`J_Patrol_*`). The route is **random per run**.
- **Senses:** sight (a cone + raycast; shorter range in dark zones), and hearing from player actions (sprint footsteps, doors, dropped items, a ringing phone) with a radius per action.
- **Chase:** PathfindingService path recomputed every 0.5 s while the player is in sight. Speed: slightly slower than a sprint, faster than a walk (`Config.J.MIGUEL_SPEED`).
- **Search:** goes to the last known position, checks the nearest 2 hiding spots, then gives up.
- **Cannot be killed.** Can be **delayed**: phase 7 tools stun or lure him. In this phase, slamming a door in his face makes him stop for 2 s.
- **Animation and presence:** the friendly Miguel model from phase 3, with slightly different idle and walk animations. He speaks while hunting (short lines that sound friendly, which makes them worse: "Pre? Asan ka?"). **No story lines yet**; phase 8 adds them.
- Performance: one AI on the server, with network ownership kept on the server. Check with MicroProfiler.

### 6.4 Catch and revive (per the decision above)
- Downed state on the player (`J_Downed`), revive prompt, screen effect, chat-only whispering.

### 6.5 Variation (the repetition risk)
- Random patrol route per run, random hiding spot that's "compromised" (Miguel checks it first), random start position for Miguel.
- **Event deck:** reuse and rework the parked HATINGGABI events as ambient scares (`ForceEvent` names exist already): lights surge, knocking on the restroom door, the radio turning on, the TV static, footsteps. A random subset each run, rate-limited by `MIN_GAP_BETWEEN_SCARES`.
- `Config.J.SEED` (debug) to replay a specific run.

### 6.6 Analytics
Events: `survival_start`, `downed {t, where}`, `revived`, `survival_end {result, t, playersUp}`.

## Self-test (Claude runs these)
1. **Pathfinding spike first** (first day of the phase): Miguel follows a player through the store, around the canopy, into the office and back without getting stuck in a 5-minute test. If he gets stuck, fix the navmesh (pathfinding modifiers, wider doors) before anything else.
2. Hiding works: Miguel loses a player who hides out of sight.
3. Win and lose both reachable (use `J_SetClock` to skip time).
4. Different routes on 3 runs with different seeds.
5. 2-player local server: downed and revive works.
6. MicroProfiler: the AI's server time per frame is small (no spikes while repathing).
7. No errors over a 15-minute run.

## Done when
- [ ] Miguel patrols, hears, sees, chases, searches, and gets delayed, without getting stuck
- [ ] Catch and revive work, win and lose work
- [ ] Each run is noticeably different
- [ ] Grey-box survival prototype is playable end to end, prologue included

## User checks
- [ ] Play 2–3 runs. Is it scary? Does it feel different each time? Too easy or too hard?

## Out of scope
Role tools (phase 7), story (phases 8–9).
