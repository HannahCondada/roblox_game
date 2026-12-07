# JATOT Master Checklist

Tick items as they're done. **[C]** = Claude does it, **[U]** = only you can do it.
Each phase's full spec is in `docs/phases/`. A phase is done only when every item, including the **[U]** ones, is ticked.

**Current phase:** Planning complete. Next: **Phase 1**

---

## Planning ✅
- [x] [U] Development plan PDF written
- [x] [C] Pre-development plan (`JATOT_Planning.md`) with an audit of HATINGGABI
- [x] [U] All recommendations accepted (Decision Log, `JATOT_Planning.md` §10)
- [x] [C] Phase reference files 1–11 and this checklist

---

## Phase 1: Foundations → `phases/phase-01-foundations.md`
- [ ] [C] Git repo + snapshot commit, `.gitignore`
- [ ] [C] Rollback point in `docs/ROLLBACK.md` (+ `.rbxl` backup)
- [ ] [C] `GAME_MODE` flag; HATINGGABI loop switched off, not deleted
- [ ] [C] `Config.J` block
- [ ] [C] PrologueDirector + 5 scene modules + Remotes module
- [ ] [C] `J_JumpToScene` works for every scene
- [ ] [C] README updated with a JATOT section
- [ ] [C] Self-test passes, no errors
- [ ] [U] Watch the 5 placeholder scenes cycle once
- [ ] [U] Content Maturity questionnaire filled in
- [ ] [U] Max players = 4 (if Claude couldn't)
- [ ] [U] `.rbxl` backup saved (if Claude couldn't)

## Phase 2: Roles, lobby, script → `phases/phase-02-roles-lobby-script.md`
- [ ] [C] `Modules/Roles.luau`
- [ ] [C] RoleService (pick, host, auto-assign at 60 s, spectator late joiners, `J_ForceRole`)
- [ ] [C] Director starts on the host's Start; `ctx.roles` + `ctx.unfilled`
- [ ] [C] Lobby room
- [ ] [C] Role select UI (PC + phone)
- [ ] [C] `Modules/PrologueScript.luau` drafted
- [ ] [C] Self-test passes (solo, 2-player, device simulator)
- [ ] [U] **Review and edit `PrologueScript.luau`**
- [ ] [U] 2-player test, or approve Claude's screenshots

## Phase 3: Characters and world → `phases/phase-03-characters-world.md`
- [ ] [C] Original JATOT logo + palette; PETRO SIKAT removed
- [ ] [C] Miguel and the owner modelled, rigged, animated
- [ ] [C] Props: big bike, phone, tablet, logbook, shutters, tambayan set, jeep, uniforms
- [ ] [C] Areas: tambayan, ride road, owner's office, shutters, Camera 04, anchors
- [ ] [C] NPC API (walk, face, say, play, vanish when unseen)
- [ ] [C] New sounds uploaded
- [ ] [C] Screenshots in `docs/screenshots/phase3/`
- [ ] [U] **Approve the brand and Miguel's look** (is he likable?)

## Phase 4: Scenes 1–3 → `phases/phase-04-scenes-1-3.md`
- [ ] [C] Phone UI + Scene 1 (the text)
- [ ] [C] Cutscene client + Scene 2 (the ride, both events)
- [ ] [C] Scene 3 (reunion, personal lines, uniforms)
- [ ] [C] Scene 4 starts at 5:00 ±15 s; first wrong detail before 3:00
- [ ] [C] Self-test passes (solo, 2-player sync, phone layout)
- [ ] [U] **Play 0:00–5:00 solo.** Does Miguel feel like a friend?

## Phase 5: Scenes 4–5 + playtest build → `phases/phase-05-scenes-4-5-playtest.md`
- [ ] [C] Role-gated interactions
- [ ] [C] Scene 4: four tasks + four clues + unfilled-role counter clues + "Show the group"
- [ ] [C] Scene 5: owner reveal, riderless-bike CCTV playback, lockdown, title card
- [ ] [C] Analytics funnel and events
- [ ] [C] Playtest kit (`docs/playtest/prologue-playtest.md`), debug off
- [ ] [C] Full run ≤ 10:00 solo, 2-player, and 4-player
- [ ] [U] **Run the prologue playtest** (2 groups of 4 + 1 solo)
- [ ] [C] Playtest fixes done, numeric targets set
- 🏁 **PDF Phase 1 complete**

## Phase 6: Survival, Miguel hunts → `phases/phase-06-survival-miguel-hunts.md`
- [ ] [U] Choose what happens when caught (recommended: downed + revive)
- [ ] [C] Pathfinding spike passes (no getting stuck)
- [ ] [C] Survival director (clock, threat, win and lose)
- [ ] [C] Lockdown map with hiding spots, dark zones, loops
- [ ] [C] Miguel AI (patrol, senses, chase, search, delay)
- [ ] [C] Catch and revive
- [ ] [C] Variation (random routes, event deck, seeds)
- [ ] [U] Play 2–3 runs: scary? different each time?

## Phase 7: Survival, role tools → `phases/phase-07-survival-role-tools.md`
- [ ] [C] Cashier cameras + locks, Pumper bike lure, Rider exit, Guard keys + flashlight
- [ ] [C] Unfilled-role tool pickups
- [ ] [C] `SurvivalTuning.luau` controls all balance values
- [ ] [C] Ping wheel
- [ ] [C] Balance pass, no stun-lock
- [ ] [U] **Survival playtest with 4 people** (did every role matter? second run?)
- [ ] [C] Playtest fixes done
- 🏁 **PDF Phase 2 complete**

## Phase 8: Chapter 1, hints + evidence → `phases/phase-08-chapter1-hints-evidence.md`
- [ ] [C] Secret cards (private)
- [ ] [C] Stage 1 hint lines + warmth moments
- [ ] [C] 8 clues per the evidence map, role-locked, unlocked gradually
- [ ] [C] `Evidence.assign` passes all 15 role combinations
- [ ] [C] Group evidence board
- [ ] [U] **Review `ChapterOneScript.luau`** (foolish, not cruel)

## Phase 9: Chapter 1, flashbacks + confrontation → `phases/phase-09-chapter1-flashbacks-confrontation.md`
- [ ] [C] Four flashbacks, triggered by shared evidence
- [ ] [C] Confrontation (by clues or by time), sins named, responses, warmth beat
- [ ] [C] Last line: how he died; dawn; credits
- [ ] [C] Full run, prologue → credits, no errors
- [ ] [U] **Review flashback and confrontation lines**
- [ ] [U] **Full-game playtest** with new players
- [ ] [C] Playtest fixes done
- 🏁 **PDF Phase 3 complete**

## Phase 10: Multiplayer polish → `phases/phase-10-multiplayer-polish.md`
- [ ] [U] Create the lobby place and set it as the start place
- [ ] [U] Turn on Studio access to API services
- [ ] [C] Parties + reserved-server teleports (start in < 2 min)
- [ ] [C] Matchmaking queue + play solo
- [ ] [C] Reconnect within 3 minutes
- [ ] [C] Checkpoint restart after the reveal; DataStore progress
- [ ] [C] Chat polish, spatial voice
- [ ] [U] **Test with friends on real devices, including a phone**
- 🏁 **PDF Phase 4 complete**

## Phase 11: Monetization + launch → `phases/phase-11-monetization-launch.md`
- [ ] [C] Cosmetics + locker; no-gameplay-effect test passes
- [ ] [C] Pass and product code (Supporter pack; chapter pass + Friend Pass ready)
- [ ] [C] No-purchase run reaches Chapter 1's credits
- [ ] [C] Performance, device, and security passes; debug off
- [ ] [C] Launch checklist, thumbnail and store text drafts
- [ ] [U] **Create game passes and set prices**
- [ ] [U] Approve store text, thumbnails, icon
- [ ] [U] Recheck the maturity questionnaire
- [ ] [U] **Decide when to go public**
- 🏁 **PDF Phase 5 complete: ready to launch**
