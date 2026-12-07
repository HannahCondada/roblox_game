# Phase 8: Chapter 1, part 1 (hints, secret cards, and evidence)

| | |
|---|---|
| PDF phase | 3 (Chapter 1 story layer), part 1 of 2 |
| Depends on | Phase 7 and the survival playtest fixes |
| Unlocks | Phase 9 |
| Start command | "Start phase 8" |

## Goal
While surviving, players slowly learn the sins. Stage 1 (hints) and stage 2 (objects) of the PDF's four reveal stages.

## Decisions in force
- **#4:** Each player **knows their own sin from the start**, on a private secret card.
- **#5:** Miguel doesn't fully accept he's dead. His warmth leaks out in small moments.
- **D:** Text chat first; clue sharing is a player choice.
- **PDF locked:** ₱8,000 taken as a dare during Miguel's night shift, Miguel took the blame, the group blocked him. Sins: **Cashier** took the cash. **Pumper** pumped free fuel. **Rider** told the owner "si Miguel po". **Guard** deleted the CCTV clip and removed him from the group chat.
- **PDF risk:** the sins must read as **impulsive and foolish, not cruel.**
- **PDF acceptance:** every sin has ≥ 2 clues. No player holds evidence about their own sin. The story can be pieced together only by talking.

## Evidence map (role → what they can find)
Each sin has **two** clues, held by two **different** roles, neither of which is the sinner.

| Sin (whose) | Clue 1 (holder) | Clue 2 (holder) |
|---|---|---|
| Cashier took the ₱8,000 | **Register ledger**: the night's count is ₱8,000 short, and the drawer was opened under the Cashier's employee code (holder: **Pumper**, found in the pump island cash box) | **Group-chat screenshot** on an old phone: "kunin mo na, dare lang 'to haha" with the Cashier's reply "G" (holder: **Guard**, in the office lost-and-found) |
| Pumper pumped free fuel | **Fuel log**: one full tank that night logged with no payment, with the Pumper's initials (holder: **Rider**, on the delivery tablet's station records) | **Pump meter printout**: pump 2's meter vs. the sales slip doesn't match (holder: **Cashier**, in the register's receipt roll) |
| Rider told the owner "si Miguel po" | **Owner's incident report**: a witness statement, "sabi po ni [Rider], si Miguel po ang kumuha" (holder: **Guard**, in the locked office) | **Voice memo** on the owner's old phone, the Rider's voice saying "si Miguel po" (holder: **Pumper**, in the owner's car by the pumps) |
| Guard deleted the CCTV clip, removed him from the chat | **CCTV archive**: the night's footage has a 14-minute gap, deleted under the Guard's login (holder: **Cashier**, through the camera system) | **Group-chat log**: "[Guard] removed Miguel" with the date (holder: **Rider**, on the tablet's notification history) |

So: Cashier holds Pumper + Guard clues, Pumper holds Cashier + Rider clues, Rider holds Pumper + Guard clues, Guard holds Cashier + Rider clues. **No role holds a clue about itself.**

**Fewer than 4 players:** at run start, every clue whose holder role is unfilled moves to a filled role that **isn't the sinner** (round-robin). If the only filled roles are the sinner's (solo), the clue is dropped; the player still knows their own sin from their card. A sin belonging to an unfilled role still has its clues, since the absent friend's sin is part of the story.
Implement this as a pure function `Evidence.assign(roles) -> {clueId: role}` in `Modules/Evidence.luau`.

## Steps

### 8.1 Secret cards: `UI/SecretCardUI.client.luau`
- At survival start (after the title card), each player sees **their own** card privately: a short first-person memory of what they did that night, with what they felt ("Dare lang yun. Akala ko ibabalik din namin."). Readable again any time from the pause menu.
- Text in `Modules/ChapterOneScript.luau`. Each card says what the character did and why it felt small at the time, **not** that it was cruel.
- **The cards never reach other clients** (sent with `FireClient` to that player only).

### 8.2 Stage 1, hints (Miguel's lines)
- Miguel's hunting lines gain hint lines as the threat rises: "May utang kayo sa akin" with no explanation, then "Bakit n'yo 'ko binlock?", then lines aimed at roles without naming the sin ("Ikaw pa naman ang pinagkatiwalaan ko…").
- **Warmth moments (decision #5):** when a player is downed close to him, he sometimes pauses and says something kind ("Ingat ka…") before walking off. When a player types or says "Miguel" in chat **near** him while hidden, there's a small chance he stops searching for a moment.

### 8.3 Stage 2, evidence objects
- The 8 clue objects from the map, placed in the world with `J_RoleOnly` (the holder role after `Evidence.assign`). Only the holder sees the prompt.
- Finding one adds it to the "Napansin ko" list, and **Show the group** posts a short, factual line in chat ("[Cashier] May 14 minutes na bura sa CCTV, login ni Guard.").
- Evidence becomes **available gradually**: 2 clues unlock per threat level step, so the reveal is slow (PDF: "slowly reveals the sins").
- Evidence in hard-to-reach places (locked rooms, near Miguel's patrol) ties the story to the survival loop.

### 8.4 Group board
- A shared corkboard in the office (`J_EvidenceBoard`): any shared clue is pinned there as a card. It helps groups without voice keep track.

### 8.5 Writing
- Claude drafts every card, hint line, and clue text in `Modules/ChapterOneScript.luau`, then **stops for the user to review** before marking the phase done.
- Tone check: impulsive and foolish, not cruel. Nobody laughs at Miguel's punishment in any line.

### 8.6 Analytics
`secret_card_seen`, `evidence_found {clue, role, t}`, `evidence_shared {clue, t}`, `hint_heard {id}`.

## Self-test (Claude runs these)
1. **Automatic evidence check:** run `Evidence.assign` for **every combination of 1–4 filled roles (15 combinations)**. Assert that no clue goes to its sinner, and with ≥ 2 roles filled, every sin of a filled role has ≥ 1 clue held by someone else. Save the output in `docs/playtest/evidence-check.txt`.
2. 4-player local server: each player sees only their own card and only their own clue prompts.
3. Shared clues show in chat and on the board.
4. Hints and warmth moments trigger in a run.
5. No errors.

## Done when
- [ ] Secret cards are private and readable again
- [ ] 8 clues, ≥ 2 per sin, none held by the sinner, in every role combination
- [ ] Gradual unlock tied to threat level
- [ ] User has reviewed every line

## User checks
- [ ] **Review `Modules/ChapterOneScript.luau`.** Does the dare read as foolish, not cruel?
- [ ] Play one run with friends, if possible: did you have to talk to put it together?

## Out of scope
Flashbacks, the confrontation, the ending (phase 9).
