# Phase 9: Chapter 1, part 2 (flashbacks, confrontation, and dawn)

| | |
|---|---|
| PDF phase | 3 (Chapter 1 story layer), part 2 of 2. **Completes PDF Phase 3** |
| Depends on | Phase 8 |
| Unlocks | Phase 10, after the full-game playtest |
| Start command | "Start phase 9" |

## Goal
A complete Chapter 1 from lockdown to dawn: stage 3 (flashbacks) and stage 4 (confrontation), ending with how Miguel died.

## Decisions in force
- **#5:** Miguel doesn't fully accept he's dead. Warmth leaks through.
- **#6:** "He died riding toward them" is revealed **as the last line of the confrontation**, right before dawn.
- **Pillar 5:** Miguel is the villain, but he was a good friend first.
- **PDF risk:** tone. Foolish, not cruel.

## Steps

### 9.1 Stage 3, flashbacks
- **Four short flashback fragments** (15–25 s each), one per sin, at the place it happened: the register, pump 2, the office (the owner's questioning), the CCTV room.
- Triggered when a player stands at that spot **after** the matching evidence has been shared with the group. Everyone nearby sees it; players elsewhere see a short subtitle that something happened there.
- Look: the same space, warm daytime-ish colour grade (the dare night was lit and loud), the friends as silhouettes or low-detail versions, laughter and chatter, Miguel at work, unaware. Use the CutsceneClient (`Letterbox`, grade, fade) and the NPC API. The player's camera stays free so it feels like a memory overlaid on the present.
- **Survival pauses** during a flashback for players inside it (Miguel's AI ignores them). This keeps the story from punishing players for watching.
- Dialogue in `ChapterOneScript.luau`, drafted by Claude and reviewed by the user.

### 9.2 Stage 4, the confrontation
- Triggered when **all filled roles' sins have had ≥ 1 clue shared**, or at a set time before dawn (fail-safe: `Config.J.CONFRONTATION_AT` = 4:45 AM in-game).
- The lights come back on low. Miguel stops hunting and stands at the counter. Players are drawn there (a soft path of flickering lights, no forced teleport unless they don't come within 45 s).
- Miguel **names each sin aloud**, one by one, looking at that player (unfilled roles: he speaks to the empty spot). Each player can respond with one of two short lines (apology or deflection), shown to everyone. The choice is remembered for later chapters (stored per run; save data comes in phase 10).
- **Warmth beat:** after the last sin, Miguel admits he wasn't angry about the money. "Nagtampo lang ako kasi hindi n'yo 'ko pinakinggan." *[I was hurt because you didn't listen to me.]*
- **Last line (#6):** how he died: on his big bike, that night, riding toward them to talk it out. Keep it short and plain.
- Then dawn: light floods in, the shutters rise, Miguel is gone. The big bike is still parked at the pumps, its headlight fading out.

### 9.3 Ending and credits
- "UMAGA NA" + a short epilogue text, then credits (the user's name/team, tools, and the music and sound credits from `upload_log.json`).
- A teaser line for the next chapter (from the Parked list, chosen by the user).
- Return to the lobby.

### 9.4 Full chapter flow
- Prologue → title card → survival with hints, evidence, flashbacks → confrontation → dawn → credits. One continuous run.
- **Debug:** `J_JumpToChapterStage` (1–4), `J_RevealAll` (marks every clue as shared).

### 9.5 Analytics
`flashback_seen {sin}`, `confrontation_start {trigger: "clues"|"time"}`, `confrontation_choice {role, choice}`, `chapter_complete {t, survivors}`.

## Self-test (Claude runs these)
1. Each flashback triggers only after its evidence is shared, and survival pauses for players in it.
2. Confrontation triggers both by clues and by time.
3. The confrontation works with 1, 2, 3, and 4 players (unfilled sins are named to the empty spot).
4. A full run, prologue to credits, with `DEBUG_FAST`. Then a normal-speed run. No errors.
5. All four reveal stages fire in order in the log.

## Done when (PDF Phase 3 acceptance)
- [ ] Every sin has at least two discoverable clues (from phase 8)
- [ ] No player holds evidence about their own sin (from phase 8)
- [ ] Complete Chapter 1 from lockdown to dawn
- [ ] All lines reviewed by the user
- [ ] (After the playtest) players could piece the story together only by talking

## User checks (required before phase 10)
- [ ] **Review the flashback and confrontation lines**
- [ ] **Full-game playtest** with people who haven't seen it. Use the §8 questions plus: "What did each friend do?" and "How did you feel about Miguel at the end?"
- [ ] Give Claude the results; fixes go in before phase 10
