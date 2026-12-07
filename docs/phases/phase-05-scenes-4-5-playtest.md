# Phase 5: Prologue Scenes 4–5, analytics, and the playtest build

| | |
|---|---|
| PDF phase | 1 (Prologue vertical slice), part 4 of 4. **Completes PDF Phase 1** |
| Depends on | Phase 4 |
| Unlocks | Phase 6, **after the user's playtest** |
| Start command | "Start phase 5" |

## Goal
The full prologue, lobby to SURVIVE UNTIL DAWN, in ≤ 10 minutes, ready for a real playtest.

## Decisions in force
- **C:** An unfilled role's clue is a world object on the counter.
- **D:** Text chat first. Clues must be describable in one sentence so they can be typed.
- **PDF:** each clue points at the death, never at the sins.

## Time budget
| Scene | Window | Budget |
|---|---|---|
| 4. Orientation | 5:00–7:30 | 150 s |
| 5. The owner | 7:30–9:30 | 120 s |
| Buffer | 9:30–10:00 | 30 s |

## Read before starting
- `JATOT_Planning.md` §4 (role task + clue table, Rules for Miguel) and §8 (playtest plan)
- `Interactions.server.luau` (handlers, `Interact` attribute binding), `CCTVClient.client.luau`
- Roblox skill `rbx-instrument-analytics`

## Steps

### 5.1 Role gating in Interactions
- `makePrompt` takes an optional `role` (from the model attribute `J_RoleOnly`). Only that role's players see the prompt (set `ProximityPrompt.Enabled` per client through a small client script, or put the prompt in a client-side copy). Server handlers also **check the role**, so exploits can't bypass it.
- When that role is unfilled (`ctx.unfilled`), the gate is lifted, so anyone can use it.

### 5.2 Scene 4: Orientation (`Scenes/Scene4_Orientation.luau`)
Each role gets a short task (2–3 min), shown in the existing task list UI (`TaskUpdate` remote) under the role name. Everyone's tasks are visible to everyone; **clues are private to the finder** until they share.

| Role | Task steps | Clue moment |
|---|---|---|
| **Cashier** | 1. Count the float at the register (hold E for 3 s). 2. Check the CCTV monitor | In CCTV, switching to **Camera 04** shows the cashier counter **with Miguel standing right behind the player** for **one second**, then gone. If the player turns around in the world: nobody there. A low `stinger_soft`. |
| **Pumper** | 1. Top up pumps 1–3 (reuse `Pump` handler). 2. Fill Miguel's big bike (`BigBike` interact, hold 4 s) | A gauge UI pops up during the fill: **the fuel needle never moves.** The pump counter runs, the bike's needle stays on E. |
| **Rider** | 1. Pick up the delivery tablet. 2. Accept the first order | The order screen: a delivery to a highway house, with a tiny street photo of an **abandoned, overgrown house** and the note "Nakaabang na po kami." *[We're waiting for you.]* |
| **Guard** | 1. Sign in to the logbook. 2. Walk the perimeter (3 checkpoints, existing pattern) | The logbook UI flips back a few pages: **entries signed "Miguel"**, the last one dated **8 months ago**, with the handwriting trailing off at the end. |

- **Unfilled roles:** the clue object for each unfilled role is placed on the counter at Scene 4 start (the logbook open, the tablet lit, a printed CCTV still of Camera 04, the bike's fuel slip saying "0 L") with a generic `Read` prompt. Anyone can find them.
- **Miguel during Scene 4:** he drifts between areas, appears where nobody is looking, says a short friendly line when a player comes near (`S4.miguelIdle`), and is **never seen by any CCTV camera** (hide him on the CCTV viewport).
- **Clue sharing (decision D):** each found clue adds a card to a private "Napansin ko" (*things I noticed*) list in the UI. A **"Show the group"** button posts a short line in chat: "[Guard] May pirma si Miguel sa logbook, 8 buwan na." This happens only when the player chooses.
- Analytics event per clue found: `clue_found {role, clue, t}`.
- `isComplete` = every task done, or 7:15 run time (auto-complete the rest). Then Miguel calls everyone to the counter: "Uy, tara dito saglit".

### 5.3 Scene 5: The owner (`Scenes/Scene5_Owner.luau`)
1. Gather at `J_Gather_Counter`. Anyone not there in 15 s is gently teleported (a fade, then they're there).
2. **Miguel steps out of view** ("Kuha lang ako ng kape") and is despawned with `vanishWhenUnseen`.
3. The **owner** enters from `J_Owner_Entrance` surprised to see the group. They ask who hired them. The group says Miguel (an auto-subtitle from the script).
4. The owner, quiet: **"Si Miguel, walong buwan nang patay."** Hold 3 s of silence (ambience drops).
5. The owner leads them to the office CCTV (or brings the monitor up on the counter): a **CCTV playback** of tonight, in the CCTVClient style with a timestamp. **The big bike pulls in at the pumps with no rider**, the kickstand drops by itself, the headlight stays on.
6. **Lockdown:** at the end of the playback, every light cuts (`StoreLightsOn` off + canopy off), `shutter_slam` as every shutter (`J_Shutter`) drops, a fade to black.
7. **Title card** via the `TitleCard` remote: "SURVIVE UNTIL DAWN" in the overlay style (grain, scanlines), held 4 s. `J_Scene = 6`.
8. Analytics: `reveal_seen`, `prologue_complete {t}`.
- After the title card in phase 5: "End of prologue. Salamat sa paglalaro!" plus a return to the lobby (phase 6 replaces this with the survival loop).

### 5.4 Analytics funnel (`PrologueDirector`)
Use AnalyticsService per the `rbx-instrument-analytics` skill:
- **Funnel "Prologue"**: steps `lobby_join`, `run_start`, `scene_1`…`scene_5`, `title_card`.
- **Custom events**: `first_wrong_detail` (with run time), `clue_found`, `player_left_during {scene}`, `run_length`.
- Data shows up in the Creator Dashboard only for live servers. In Studio, it's checked through the logs.

### 5.5 Playtest kit
- `docs/playtest/prologue-playtest.md`: how to run the session, from `JATOT_Planning.md` §8: who, setup, what to watch, the 4 questions in order, and a table to fill in per tester.
- Turn off `DEBUG` and `DEBUG_FAST` for the playtest build. Make sure the debug overlay is hidden.
- A short "known issues" list for testers.

## Self-test (Claude runs these)
1. **Solo full run**, lobby → title card: ≤ 10:00 run time, all four clues findable (three through the counter objects), no errors.
2. **4-player local server run**: each role sees only its own prompts and task; Camera 04 works only for the Cashier; clue sharing posts to chat; every player sees the playback and title card together.
3. **2-player run**: the 2 unfilled roles' clues are on the counter.
4. Every scene can still be jumped to on its own.
5. Miguel never shows on any CCTV feed except the single Camera 04 frame (check by looking at every camera during Scene 4).
6. Log check: every funnel step and event fires once per run in order.
7. Device Simulator check of the clue UIs, gauge, tablet, logbook, and title card on a phone layout.

## Done when (PDF Phase 1 acceptance)
- [ ] Total run time is 10:00 or less
- [ ] The first wrong-feeling detail appears before 3:00
- [ ] All four roles have a distinct task and clue
- [ ] Solo and 2-player runs still give access to every clue
- [ ] Funnel and events fire
- [ ] The playtest kit is ready, and the debug features are off in the playtest build
- [ ] (After the playtest) testers can say what happened and why Miguel matters

## User checks (required before phase 6)
- [ ] **Run the playtest** in `docs/playtest/prologue-playtest.md` with 2 groups of 4 and 1 solo player
- [ ] Give Claude the results. Claude turns them into fixes, which are done **before** phase 6 starts, and sets the numeric targets (as the PDF says: after the first test, not before)

## Out of scope
Anything after the title card (phases 6–9).
