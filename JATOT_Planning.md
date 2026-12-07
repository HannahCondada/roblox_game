# JATOT Gas Station: Pre-Development Planning

Planning companion to *JATOT Gas Station: Game Development Plan* (working draft, Dec 7 2026).
Status: **planning only, nothing built yet.** This file covers what is still needed before Phase 1 starts. It does not change the locked decisions.

---

## 0. How to use this document

1. Go through **Section 2** and **Section 3**. Each decision has a recommendation, so you can accept it, change it, or reject it. Any decision you don't answer uses the recommendation.
2. Tell Claude **"Start phase 1"**. The build phases are in **Section 6A**. Claude runs one phase, tests it, and stops for you to check before you say "Start phase 2".
3. Every answer and default is recorded in the **Decision Log** (Section 10) so it isn't reopened later.
4. **The detailed per-phase specs and the master checklist live in `docs/`** (start at `docs/README.md`). Where they differ from Section 6A here, the phase files win.

---

## 1. What already exists in this folder (audit)

The folder already holds a working Roblox prototype, **HATINGGABI** ("Km 47, 2:30 AM"). It is a solo-style night-shift horror game at a fictional **PETRO SIKAT** station. It is published as place **GASOLINAHAN** (placeId 128144342912033).

| Area | What exists | Fit for JATOT |
|---|---|---|
| Station map | `WorldBuilder.luau` (1,177 lines) builds the station from Blender exports: canopy, pumps, store, restroom, CCTV, highway, trees | **Reuse.** This is the Phase 2 survival map and the Phase 1 orientation setting. It needs an owner's office, shutters, a logbook spot, and Camera 04. |
| Art pipeline | Blender bmesh builders → GLB → `AssetImporter` → Roblox. 512 px atlas, low-poly style | **Reuse as is.** New props (big bike, phone, logbook, shutters, home rooms) go through the same pipeline. |
| Audio | 22 original procedural sounds, already uploaded. `motorcycle_passby` is there | **Reuse.** Needs: idling big-bike loop, shutter slam, phone buzz, a lockdown stinger. |
| Visual FX | Grain, scanlines, vignette overlays, Future lighting | **Reuse.** |
| First-person controller | Walk, sprint, stamina, flashlight | **Reuse.** Flashlight becomes a Guard-only tool in Phase 2. |
| CCTV | Camera switching UI (`CCTVClient`) | **Reuse.** The Cashier's Camera 04 clue and the Scene 5 CCTV playback build on it. |
| Interactions | ProximityPrompt handlers: doors, pumps, radio, bell, CCTV, lights, TV, Read | **Reuse and extend.** Needs role gating (only the Cashier can use X). |
| Shift / tasks | One shared task list, clock 2:30 → 5:30, stages 0–4 | **Adapt.** A shared list works for the group. Tasks need per-role versions. Stages get replaced by the prologue scene sequence. |
| Horror events | HorrorDirector: White Lady, Santo Niño, ghost customer, radio "behind you", etc. | **Mostly park.** The PDF limits the prologue to two ride events, and the threat is Miguel. Keep the code for Phase 2 ambient scares (the "parked" commute-events idea). |
| Story text | `HorrorLines.luau`, Taglish with `[English]` subtitles | **Keep the pattern.** Use a new `PrologueScript.luau` in the same format. |
| Multiplayer | Scripts loop over `GetPlayers()` and use RemoteEvents, so it runs with several players. It has **no** roles, lobby, party, NPCs, or per-player story | **New work** (most of Phase 1). |
| NPCs | None | **New:** Miguel and the owner. |
| Version control | **The folder is not a git repo.** | **Fix before building** (see 7.1). |

**Takeaway:** about a third of what Phase 1 needs already exists (map, look, sound, controls, CCTV, prompts). The new work is roles, NPCs, a scripted scene sequence, the ride, the lobby, and the home spawn.

---

## 2. Open decisions from the PDF, with recommendations

| # | Question | Needed by | Recommendation | Why |
|---|---|---|---|---|
| 1 | Platform | Phase 0 | **Roblox (PC + mobile; console later)** | The place, the art pipeline, uploaded assets, and Studio MCP tooling are already Roblox. The Friend Pass and private-server model in Phase 5 fit Roblox well. Switching would throw away the existing prototype. |
| 2 | Player count | Phase 0 | **1–4 per server, designed for 4.** `Players.MaxPlayers = 4` | The four roles map to four players. Allowing fewer keeps friend groups of 2–3 from being locked out (see 3-C for unfilled roles). |
| 3 | Solo support | Phase 2 | **Phase 1: a solo player can finish the prologue (unfilled roles become world clues). Phase 2+: no AI bots. Use matchmaking to fill groups.** | Bots that act like friends and discuss evidence are very expensive and weaken pillar 4. Matchmaking (Phase 4) is cheaper and better. |
| 4 | Do characters know their own sins? | Phase 3 | **Yes, they know from the start, privately.** Each player gets a secret card in Chapter 1 that only they see. | This fits "secret cards" and "no player holds evidence about their own sin." It produces the best voice-chat tension: you know your sin and choose whether to confess while others find evidence about it. |
| 5 | Does Miguel know he is dead? Any warmth left? | Phase 3 | **He does not fully accept it. Warmth leaks out in small moments** (he says "ingat kayo", reaches to fix someone's collar, stops a hunt for a beat when someone says his name kindly). | This serves pillar 5 and the reveal pillar. It also sets up the parked redemption path without committing to it. |
| 6 | When is "he died riding toward them" revealed? | Phase 3 | **At the end of the Chapter 1 confrontation, as the last line before dawn.** The prologue only hints at it (the riderless bike on CCTV). | It is the emotional payoff that turns "villain" into "friend we failed." Revealing it earlier spends the best card too soon. |

---

## 3. New decisions the audit turned up (not in the PDF)

| ID | Question | Needed by | Recommendation |
|---|---|---|---|
| A | **Is JATOT a new game, or does it replace HATINGGABI?** | Phase 0 | **Turn the existing place into JATOT** (new branch of the code, rename later). The station, mood, and systems fit. If you want HATINGGABI kept as its own solo game, copy the place and put JATOT in a new place instead. |
| B | **Brand / name.** "JATOT" is a spoof of a real fuel brand's sign. | Phase 0 | Keep the name "JATOT" as wordplay, but **design an original logo and colours**. Don't copy the real brand's red-and-orange stripe, typeface, or sign shape. That avoids a takedown risk on Roblox. The existing PETRO SIKAT sign gets replaced. |
| C | **Unfilled roles when fewer than 4 players** | Phase 1 | Each role's Scene 4 clue also appears as a world object that anyone can find (for example, the logbook sits on the counter if there's no Guard). Role *tools* in Phase 2 can be shared by whoever picks up the role item. |
| D | **Voice chat is not available to everyone on Roblox** (it needs age and phone verification, and many players are under 13 or have it off). Pillar 4 depends on talking. | Phase 1 | Design for **text chat first, voice as a bonus.** Add a quick-share action ("Show evidence to group", which pings a photo or summary into a shared group board) so players who can't use voice can still trade clues without giving away role-locked items for free. |
| E | **Content maturity rating** (death, ghost, guilt, a dead friend) | Phase 0 | Fill in Roblox's Content Maturity questionnaire early. Expect a rating around *Moderate*. No gore is needed for this story; keep it that way so the audience stays wide. |
| F | **Home spawn: 4 separate homes, or one shared hangout?** | Phase 1 | **One shared tambayan** (a sari-sari store bench or one friend's house). The four friends get the text together. It costs a quarter of the building work, gets players talking from minute 0, and leads straight into a shared ride. |
| G | **The ride: do players drive, or is it scripted?** | Phase 1 | **Scripted on-rails ride** with everyone in one vehicle (a tricycle or jeep). Players can look around but not steer. This keeps the 1:30 budget exact and makes sure both ride events are seen. |
| H | **Lobby: a separate place, or inside the game place?** | Phase 1 | **Phase 1: a lobby room in the same place** (4-player servers; role select happens there). **Phase 4:** a separate lobby place with parties and `TeleportService` reserved servers. |
| I | **Dialogue delivery** | Phase 1 | **Subtitles (Taglish + `[English]`) plus a non-word "murmur" sound per line** for Phase 1. Record real voice lines only after the script passes playtests. |
| J | **Language default** | Phase 1 | Taglish on screen, with English always in brackets as the existing code does. Revisit an English-only toggle in Phase 4. |
| K | **Does the 10-minute target include lobby waiting?** | Phase 1 | **No.** The clock starts when the host presses Start. Scene 1's 0:00–1:00 covers the home spawn and the text, not the role select. Role select is timed separately (target: under 60 s). |
| L | **Miguel and the owner's look** | Phase 1 | Use a custom R15 rig in the same low-poly style. Miguel: work uniform, **no helmet**, a scuffed jacket (this hints at the crash without showing it). Make the owner a tired, older tita or tito so the reveal reads as grief, not a jump scare. |

---

## 4. Prologue production spec (Phase 1 content)

Each scene has a **trigger to start**, a **time budget**, and a **fail-safe timeout** so a player who wanders off or goes AFK can't stall the group.

| Scene | Budget | Start trigger | What must happen | Fail-safe |
|---|---|---|---|---|
| 1. The text | 0:00–1:00 | Host presses Start → everyone spawns at the tambayan | Phones buzz at the same moment. The text from the unknown number appears. A choice: "Sige" or "Sino 'to?" (both lead to the same outcome) | Auto-continue at 0:55 |
| 2. The ride | 1:00–2:30 | Everyone in the vehicle, or a 20 s timeout teleports stragglers into their seats | Event A (~1:30): a roadside figure that is gone when the headlights pass. Event B (~2:05): a big bike idling on the shoulder with nobody on it. **This is the first wrong-feeling detail, before 3:00 ✔** | The ride is on rails and can't stall |
| 3. Reunion | 2:30–5:00 | Arrive at the station. Miguel walks out from under the canopy | Warm, awkward banter. One line per role that shows **shared history** (inside jokes, nicknames). The key line: "Wala na yun. Bati na tayo, diba?" Miguel hands out the uniforms | Dialogue auto-advances. Players can't leave the canopy area (soft walls) |
| 4. Orientation | 5:00–7:30 | Miguel says "Sige, kanya-kanya muna" | **Parallel role tasks** (below). Each ends with that role's clue | Each task auto-completes at 7:15. An unfilled role's clue sits on the counter |
| 5. The owner | 7:30–9:30 | Everyone is gathered at the counter (prompted by Miguel's call), or 7:30 hard cut | The owner arrives and asks who they are talking to. "Si Miguel, walong buwan nang patay." The CCTV playback shows the bike pulling in **with no rider**. Lights cut, shutters slam, title card: **SURVIVE UNTIL DAWN** | Fully scripted cutscene |
| (buffer) | 9:30–10:00 | | 30 s of slack for slow loads | |

### Scene 4 role tasks and clues

| Role | Orientation task (2–3 min) | Clue (points at the death, never at the sins) | Systems it uses |
|---|---|---|---|
| Cashier | Count the float and check the CCTV monitor | Camera 04 shows Miguel standing right behind them for one second. When they turn around, he isn't there | CCTVClient + new timed frame swap |
| Pumper | Top up pumps 1–3 and fill Miguel's big bike | The bike's fuel gauge doesn't move | Interactions.Pump + new bike gauge UI |
| Rider | Take the first delivery order on the tablet | The address is a highway house that nobody has lived in for years (shown with a tiny photo) | New tablet UI |
| Guard | Sign in to the logbook and walk the perimeter | Old entries signed by Miguel. The last one is 8 months ago, and the handwriting trails off | Interactions.Read + new logbook page UI |

### Rules for Miguel in the prologue
- He never appears on the CCTV feed (except the one Camera 04 frame, which is "behind" the viewer).
- He is never in the same frame as the owner.
- He never touches doors or objects in view. Things are "already done" when players look back.
- These rules are invisible on a first run and obvious on a second. They support the "reveal reframes what players saw" pillar.

---

## 5. Phase 1 architecture

Server-authoritative. One **PrologueDirector** runs the scene state machine. Clients only show what they are told.

```
ServerScriptService
  PrologueSystems/
    PrologueDirector   (Script)        scene state machine, timeouts, analytics
    RoleService        (Script)        role select, assignment, unfilled-role fallback
    NPCService         (Script)        spawns Miguel/owner, walk-to, face, talk, vanish
    Scenes/            (ModuleScripts) Scene1_Text … Scene5_Owner, one file each:
                                       start(ctx), update(ctx), finish(ctx)
ReplicatedStorage
  Modules/Roles, Modules/PrologueScript   (all lines + timings in one place, like HorrorLines)
  RemoteEvents/ SceneChanged, Dialogue, PhoneMessage, RolePicked, CutsceneCue, ClueFound
StarterPlayerScripts
  CutsceneClient   camera rails, CCTV playback, lockdown FX
  PhoneClient      phone UI and text messages
StarterGui
  RoleSelectUI, TitleCardUI, DialogueUI (extends InteractionUI's dialogue)
```

- **State on the server:** `workspace:GetAttribute("J_Scene")` (1–5, then 6 = lockdown) and `player:GetAttribute("J_Role")`. This uses the same attribute pattern as the existing `HG_Stage`.
- **Debug hooks** (same idea as `HG_ForceEvent`): `workspace:SetAttribute("J_JumpToScene", 4)` and `J_ForceRole`. This saves hours of replaying the first 5 minutes.
- **HorrorDirector and ShiftManager are turned off during the prologue.** They come back, reworked, in Phase 2.
- **Analytics:** fire an AnalyticsService funnel step at every scene start and at the title card. This gives the "where players quit" and "completion rate" numbers the PDF asks for at no extra cost.

---

## 6. Phase 1 task list (draft, confirm before building)

Paths are relative to `HATINGGABI/Roblox/` unless marked. Work in this order: each step can be played and tested before the next.

| # | Task | Files | Done when |
|---|---|---|---|
| 1 | Version control and a backup of the current place | repo root: `git init`, `.gitignore` (ignore `*.blend1`, `__pycache__`) and a published-place backup | First commit exists. The old place version number is written down |
| 2 | Debug and scene skeleton | `Scripts/Server/PrologueDirector.server.luau`, `Scripts/Server/Scenes/*.luau` (stubs), `sync.json` entries | `J_JumpToScene` moves between 5 empty scenes with a subtitle each. Timeouts fire |
| 3 | Roles | `Modules/Roles.luau`, `Scripts/Server/RoleService.server.luau`, `UI/RoleSelectUI.client.luau` | 1–4 players pick distinct roles in under 60 s. Unpicked roles are logged as "unfilled" |
| 4 | Script text | `Modules/PrologueScript.luau` | Every line in Section 4 is in one file, with timings. No text is hard-coded in scene files |
| 5 | NPC rigs and service | Blender: `ModelingScripts/hg_assets_characters.py` (Miguel, owner) → import; `Scripts/Server/NPCService.server.luau` | Miguel can walk to a point, face a player, "say" a line, and vanish when unobserved |
| 6 | World additions | `Scripts/Tools/WorldBuilder.luau` (+ lobby room, tambayan, road segment, owner's office, shutters, logbook spot, Camera 04), Blender props: big bike, phone, tablet, logbook, shutter | Each new area loads, and the station still builds cleanly |
| 7 | Scene 1 + phone | `Scenes/Scene1_Text.luau`, `Scripts/Client/PhoneClient.client.luau` | All players receive the text at the same time. The choice works. It auto-continues |
| 8 | Scene 2 ride | `Scenes/Scene2_Ride.luau`, `Scripts/Client/CutsceneClient.client.luau` | Ride lasts 90 s ±5. Both events happen in view of the forward camera |
| 9 | Scene 3 reunion | `Scenes/Scene3_Reunion.luau`, `UI/DialogueUI` changes | Every role gets one personal line. The key line plays. Playtester note: "Miguel feels like a friend" |
| 10 | Scene 4 orientation | `Scenes/Scene4_Orientation.luau`, `Interactions.server.luau` (role gating), new tablet / gauge / logbook UIs | Four distinct tasks and clues. A solo player still finds all four clues |
| 11 | Scene 5 + lockdown | `Scenes/Scene5_Owner.luau`, `CutsceneClient` (CCTV playback, blackout, shutter), `UI/TitleCardUI` | Ends on SURVIVE UNTIL DAWN with no errors in the output |
| 12 | Branding pass | WorldBuilder sign, Blender `Canopy_BrandPanel` texture, UI logo | No PETRO SIKAT remains. The JATOT logo is original |
| 13 | Analytics and playtest build | `PrologueDirector` funnel events | Funnel shows Scene 1 → title card in Studio test sessions |

**Phase 1 exit check** (from the PDF): a run takes ≤ 10:00, the first wrong detail appears before 3:00, there are 4 distinct tasks and clues, and testers can explain what happened and why Miguel matters.

---

## 6A. Build Phases: what to tell Claude

The whole game is split into **11 build phases** that Claude can run on its own. Start one by saying **"Start phase 1"**, then **"Start phase 2"**, and so on.

> **Numbering note:** these *build* phases are smaller than the *PDF* phases. When you say "phase N" to Claude, it means the build phase in this section. The mapping is:
>
> | PDF phase | Build phases |
> |---|---|
> | 0 Foundations | 1 |
> | 1 Prologue vertical slice | 2, 3, 4, 5 |
> | 2 Survival core loop | 6, 7 |
> | 3 Chapter 1 story layer | 8, 9 |
> | 4 Multiplayer and retention polish | 10 |
> | 5 Monetization and launch | 11 |
> | 6 Post-launch chapters | planned later, one build phase per chapter |

### How every phase runs

1. **Decision check.** Claude reads the Decision Log (Section 10). Any decision the phase needs that is still *pending* uses the **recommendation** in Sections 2 and 3, and Claude logs it as "default". To override, say so in the same message, for example "Start phase 2, but use four separate homes."
2. **Build.** Claude works through the phase's steps in order and commits to git after each step.
3. **Self-test.** Claude runs the game in Studio, reads the output for errors, takes screenshots, and uses the debug jumps to check every "Done when" item.
4. **Stop and report.** Claude stops at the end of the phase. It reports what was built, what passed, what didn't, and the exact things **you** need to check (usually a short play-through). The next phase never starts on its own.

**Claude can't do these, so they are always yours:** playtesting with real people, recording voice lines, filling in Roblox's content maturity questionnaire, creating game passes or anything that costs Robux, publishing or making the game public, and testing on a real phone. Each phase lists the ones it needs.

Keep Roblox Studio open with the game's place loaded while a phase runs.

---

### Phase 1: Foundations

- **Goal:** a safe, organized project ready for new work. Nothing playable changes yet.
- **Decisions used:** #1 platform, #2 player count, A (new place or replace HATINGGABI), B (logo), E (maturity rating), Section 7 conventions.
- **Claude does:**
  1. `git init` at `roblox_game/`, adds `.gitignore` (`*.blend1`, `__pycache__/`), and makes a first commit of everything as it is.
  2. Writes down the current place version as a rollback point. If decision A = "separate place", gives you the steps to copy the place in Studio (Claude can't create places), then points the sync at it.
  3. Sets `Players.MaxPlayers = 4` and adds the `J_` attribute conventions.
  4. Builds the scene skeleton: `PrologueDirector` plus five empty scene modules, `J_JumpToScene`, and timeouts. It adds them to `sync.json` and turns HorrorDirector and ShiftManager off behind a flag (they aren't deleted).
  5. Fills in the Decision Log with every answer and default.
- **Done when:** a Play test cycles Scene 1 → 5 with a placeholder subtitle each, `J_JumpToScene` works, there are no errors in the output, and the old HATINGGABI scripts are off but still present.
- **You check:** press Play once and see the 5 placeholder scenes cycle. Fill in the content maturity questionnaire on the Creator Dashboard (decision E).

### Phase 2: Roles, lobby, and script text

- **Goal:** players can gather, pick roles, and start a run.
- **Decisions used:** C (unfilled roles), H (lobby inside the place), J (language), K (lobby time excluded).
- **Claude does:**
  1. `Modules/Roles.luau`: the four roles, their task text, their clue, and their Phase 7 tool (stub).
  2. `RoleService` + `UI/RoleSelectUI`: role picking, no duplicates, a host Start button, and the unfilled-role list.
  3. A lobby room built in WorldBuilder.
  4. `Modules/PrologueScript.luau`: every prologue line, with Taglish + `[English]` and timings. **This is a writing step:** Claude drafts the lines from Section 4. You review and rewrite them, since the voice of Miguel matters most.
- **Done when:** 1–4 players (Studio local server test) pick distinct roles in under 60 s, Start teleports everyone into Scene 1, and unfilled roles are logged.
- **You check:** read and edit the drafted lines in `PrologueScript.luau`. Run a 2-player local server test.

### Phase 3: Characters and world

- **Goal:** everything the prologue needs exists in the world, with the JATOT look.
- **Decisions used:** B (logo), F (home spawn), L (Miguel and owner look).
- **Claude does:**
  1. Blender builders for Miguel and the owner (low-poly R15 rigs), the big bike, phone, tablet, logbook, and shutters, then imports them through the existing pipeline.
  2. `NPCService`: walk to a point, face a player, "say" a line with a murmur sound, vanish when no one is looking.
  3. WorldBuilder additions: tambayan or homes, the road for the ride, the owner's office, shutters on every opening, the logbook spot, and Camera 04.
  4. Branding pass: original JATOT logo on the canopy, signs, and UI. PETRO SIKAT is removed.
  5. New sounds: big-bike idle loop, shutter slam, phone buzz, lockdown stinger (generated with the existing `gen_audio.py` approach).
- **Done when:** every new area loads without errors, Miguel can walk around and talk in a test, and screenshots of each area look consistent with the existing style.
- **You check:** look at the screenshots and say whether Miguel looks *likable* (the reveal depends on it).

### Phase 4: Prologue Scenes 1–3 (text, ride, reunion)

- **Goal:** the first 5 minutes are playable.
- **Decisions used:** F (shared hangout), G (scripted ride), I (dialogue delivery).
- **Claude does:**
  1. `PhoneClient` + Scene 1: everyone gets the text together, the choice, auto-continue.
  2. `CutsceneClient` + Scene 2: the on-rails ride, the roadside figure, the riderless idling bike.
  3. Scene 3: Miguel's entrance with no helmet, one personal line per role, "Wala na yun. Bati na tayo, diba?", uniforms handed out.
  4. Applies the "Rules for Miguel" from Section 4.
- **Done when:** jumping to Scene 1 and playing through reaches Scene 4 at 5:00 ±15 s, the first wrong detail appears before 3:00, and the ride lasts 90 ±5 s.
- **You check:** play 0:00–5:00 once, solo. Does Miguel feel like a friend?

### Phase 5: Prologue Scenes 4–5, analytics, and the playtest build

- **Goal:** the full 10-minute prologue, from lobby to SURVIVE UNTIL DAWN. *(This completes PDF Phase 1.)*
- **Decisions used:** C (unfilled roles), D (text chat first, clue sharing).
- **Claude does:**
  1. Scene 4: four role tasks with role-gated interactions, the clue UIs (Camera 04 frame, bike gauge, delivery tablet, logbook), and the fallback clues on the counter.
  2. Scene 5: the owner's line, the CCTV playback of the riderless bike, blackout, shutters, and the title card.
  3. Analytics funnel events at every scene.
  4. A playtest checklist and a feedback form based on Section 8.
- **Done when:** a full run takes ≤ 10:00, a solo run still finds all four clues, there are no errors from lobby to title card, and the funnel events appear.
- **You check:** **run the Section 8 playtest with real people.** Tell Claude the results. Fixes from the playtest happen before Phase 6.

### Phase 6: Survival, part 1: Miguel hunts

- **Goal:** the lockdown is a real threat. *(First half of PDF Phase 2; no story.)*
- **Decisions used:** #3 solo support, plus the run length target from the Phase 5 playtest.
- **Claude does:**
  1. The lockdown version of the station map: blocked exits, hiding spots, dark zones.
  2. Miguel's AI: patrol, hear, see, chase, lose track. He **can't be killed but can be delayed.** Uses PathfindingService, tuned for the small station.
  3. What happens when caught (downed, then revived by a friend, or out until dawn; Claude proposes options at the start of the phase).
  4. Dawn win condition and the run clock.
  5. Built-in variation: random patrol routes and random event triggers (the PDF's repetition risk).
- **Done when:** in Studio tests, Miguel finds and chases a player through the store and canopy without getting stuck, hiding works, and a run can be won and lost.
- **You check:** play 2–3 runs. Is it scary? Does it feel different each time?

### Phase 7: Survival, part 2: role tools and balance

- **Goal:** every role changes what the group does. *(Completes PDF Phase 2.)*
- **Claude does:**
  1. Cashier: cameras and remote door locks. Pumper: starts the big bike as a lure. Rider: knows the one unlocked exit. Guard: keys and flashlight.
  2. Ambient scares from the parked HATINGGABI events, reworked to fit Miguel.
  3. Tuning variables in one config file, so you can adjust difficulty without code.
- **Done when:** each tool works in a test and the run length lands near the target.
- **You check:** playtest with 4 people. Did every role matter? Did people want a second run?

### Phase 8: Chapter 1, part 1: hints, secret cards, and evidence

- **Goal:** the sins start surfacing while players survive.
- **Decisions used:** #4 (own sins known), #5 (Miguel's warmth).
- **Claude does:**
  1. Secret cards: each player sees their own sin privately.
  2. Stage 1 hints: Miguel's "may utang kayo sa akin" and similar lines during the hunt.
  3. Stage 2 evidence: register ledger, fuel log, owner's incident report, CCTV archive. Each is role-locked and **never about the holder's own sin**, with at least two clues per sin.
  4. Clue-sharing action for players without voice (decision D).
  5. A writing step: Claude drafts the evidence text; you review it.
- **Done when:** an automatic check confirms that nobody holds evidence about their own sin and every sin has ≥ 2 clues, for every role combination including 1–3 players.
- **You check:** review the evidence text. Make sure the dare reads as foolish, not cruel.

### Phase 9: Chapter 1, part 2: flashbacks, confrontation, and dawn

- **Goal:** a complete Chapter 1, from lockdown to dawn. *(Completes PDF Phase 3.)*
- **Decisions used:** #5, #6 (when "he died riding toward them" is revealed).
- **Claude does:**
  1. Stage 3 flashbacks: short scenes of the dare night at key locations.
  2. Stage 4 confrontation: Miguel names the sins aloud, then the final reveal of how he died.
  3. The dawn ending and credits.
  4. A writing step: Claude drafts the flashback and confrontation lines; you review them.
- **Done when:** a full Chapter 1 run plays from lockdown to dawn without errors, and all four reveal stages fire in order.
- **You check:** playtest the whole game, prologue + Chapter 1, with people who haven't seen it. Can they piece the story together only by talking?

### Phase 10: Multiplayer polish

- **Goal:** a group of four starts in under 2 minutes, and dropped players can return. *(PDF Phase 4.)*
- **Claude does:**
  1. A separate lobby place with parties and reserved servers (`TeleportService`).
  2. Matchmaking for solo players and small groups.
  3. Join-in-progress rules, reconnect handling, and a checkpoint after the reveal.
  4. Text chat polish and voice chat settings.
- **Done when:** the Studio multi-client tests pass for a start, a drop, and a rejoin.
- **You check:** create the lobby place in Studio if Claude asks (it can't create places), then test with friends on real devices, including one phone.

### Phase 11: Monetization and launch prep

- **Goal:** the game is ready to release. The prologue and core story stay fully playable for free. *(PDF Phase 5.)*
- **Claude does:**
  1. Cosmetics system: uniforms, name tags, caps, helmets, phone cases, flashlight skins. None of them affect gameplay.
  2. Code for the chapter pass and the Friend Pass (one buys, up to three friends join free), with an automatic check that nothing pay-to-win slipped in.
  3. Performance pass on low-end mobile, plus a launch checklist (thumbnails, description, age rating, store text drafts).
- **Done when:** purchases work in Studio test mode, and a run with no purchases can reach the end of Chapter 1.
- **You check:** **you create the game passes and set prices** on the Creator Dashboard (Claude will tell you exactly which ones), review the store text, and decide when to publish.

### After launch

Each new chapter (PDF Phase 6) gets its own build phase, planned when you're ready. It starts from the Parked list in the PDF.

---

## 7. Working conventions (set before coding)

1. **Git** before anything else. Commit per task in Section 6. Never commit `.blend1` backups.
2. **Files are the source of truth**, Studio is the build target. Keep using `sync.json` + `sync_snippet.luau`, or switch to Rojo. *(Recommendation: keep the current sync for Phase 1, and consider Rojo in Phase 2 when there are more files.)*
3. **All player-facing text** lives in `PrologueScript.luau` / `HorrorLines.luau`. This makes rewrites and future translation cheap.
4. **Attribute prefix:** `J_` for the new systems, so they don't collide with the existing `HG_` ones.
5. **Every scene must be reachable through a debug jump.** No feature is "done" until it can be tested without replaying from the start.
6. **Scope guard:** any new idea goes to the survival loop or the Parked list, never into the prologue (this is the PDF's "prologue creep" risk).

---

## 8. Playtest plan for Phase 1

- **Who:** 2 groups of 4 who have **not** read the story, plus 1 solo tester. At least one group should be Filipino Taglish speakers, and one should rely on the English subtitles.
- **Record:** completion rate, quit scene (from the analytics funnel), time to the first "huh?" (watch or record a stream), and whether the reveal landed.
- **After-run questions** (ask in this order, without leading):
  1. "What happened in the story?"
  2. "Who is Miguel to you?"
  3. "When did you first feel something was wrong?"
  4. "Did anything you saw earlier make sense after the ending?"
- **Set numeric targets after this test**, as the PDF says.

---

## 9. Risks to test early (spikes before or during Phase 1)

| Risk | Why it matters | Spike |
|---|---|---|
| Miguel's hunting AI in a small, cluttered station | The whole of Phase 2 depends on it | A 1-day PathfindingService test on the current station map, run during Phase 1 |
| Voice chat dependence | Pillar 4 breaks for players without voice | Play Scene 4 with text chat only. Can clues still be shared? |
| Mobile performance with Future lighting and overlays | Roblox's audience is mostly mobile | Run the station on a low-end phone profile in the Device Simulator |
| A 10-min prologue on Roblox, where players drop fast | Players expect action quickly | Watch the funnel for drop-off in Scenes 1–3 and cut if needed |
| Sins reading as bullying (from the PDF) | Tone | Write the flashback lines early, even though they ship in Phase 3, and test reactions |

---

## 10. Decision Log

| Date | Decision | Choice | Notes |
|---|---|---|---|
| 2026-12-07 | Locked decisions from the PDF (Section 2 of the PDF) | Locked | |
| 2026-12-07 | Open #1 Platform | **Roblox** (PC + mobile, console later) | Accepted recommendation |
| 2026-12-07 | Open #2 Player count | **1–4 per server, designed for 4**, `MaxPlayers = 4` | Accepted |
| 2026-12-07 | Open #3 Solo support | **Solo can finish the prologue; no AI bots; matchmaking in phase 10** | Accepted |
| 2026-12-07 | Open #4 Own sins | **Known from the start, on a private secret card** | Accepted |
| 2026-12-07 | Open #5 Miguel's awareness | **Doesn't fully accept he's dead; warmth leaks in small moments** | Accepted |
| 2026-12-07 | Open #6 "Died riding toward them" | **Last line of the Chapter 1 confrontation** | Accepted |
| 2026-12-07 | A. New game vs replace HATINGGABI | **Replace: turn the GASOLINAHAN place into JATOT** (old code kept, turned off) | Accepted |
| 2026-12-07 | B. Brand | **Name JATOT kept, original logo and colours** | Accepted |
| 2026-12-07 | C. Unfilled roles | **Clue appears as a world object; tools shareable** | Accepted |
| 2026-12-07 | D. Voice chat | **Text chat first; "show evidence to group" action** | Accepted |
| 2026-12-07 | E. Maturity rating | **Fill in questionnaire early; no gore; expect Moderate** | Accepted (user task) |
| 2026-12-07 | F. Home spawn | **One shared tambayan** | Accepted |
| 2026-12-07 | G. Ride | **Scripted on-rails ride, one vehicle** | Accepted |
| 2026-12-07 | H. Lobby | **Lobby room in the same place now; separate lobby place in phase 10** | Accepted |
| 2026-12-07 | I. Dialogue | **Subtitles + murmur sound; voice lines later** | Accepted |
| 2026-12-07 | J. Language | **Taglish with `[English]` in brackets** | Accepted |
| 2026-12-07 | K. Lobby time | **Excluded from the 10-minute target; role select under 60 s** | Accepted |
| 2026-12-07 | L. Character look | **Custom low-poly R15; Miguel in uniform, no helmet, scuffed jacket; owner a tired older tita/tito** | Accepted |
| 2026-12-07 | Sync tooling | **Keep `sync.json` + `sync_snippet.luau`; revisit Rojo in phase 6** | Accepted |

---

## 11. Exit checklist for the planning phase

- [ ] Open decisions 1 and 2 are answered (blocks Phase 0)
- [ ] Decisions A, B, and E are answered (also block Phase 0)
- [ ] Decisions C, D, F–L are answered (block Phase 1)
- [ ] The out-of-scope list for the first release is agreed (the PDF's Parked list plus: bots, a separate lobby place, voice-acted lines)
- [ ] The Section 6A build phases are confirmed
- [ ] The git repo is set up and the current place is backed up (done by build phase 1)

Unanswered decisions don't block anything: they fall back to the recommendations. Only decision **A** (new place or replace HATINGGABI) is worth answering before "Start phase 1", because it decides where everything is built.
