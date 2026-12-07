# Phase 4: Prologue Scenes 1–3 (the text, the ride, the reunion)

| | |
|---|---|
| PDF phase | 1 (Prologue vertical slice), part 3 of 4 |
| Depends on | Phase 3 (NPCs, world, props, sounds) |
| Unlocks | Phase 5 |
| Start command | "Start phase 4" |

## Goal
The first 5 minutes of the prologue are playable from Start to the moment Miguel sends everyone off to their tasks.

## Decisions in force
- **F:** Shared tambayan. **G:** Scripted on-rails ride. **I:** Subtitles + murmur.
- **Pillar 2:** Miguel must feel like a real friend. **Pillar 1:** keep to the budget.
- **PDF:** the death is revealed in-world only, with no cold open. The prologue doesn't mention the sins.

## Time budget
| Scene | Window | Budget |
|---|---|---|
| 1. The text | 0:00–1:00 | 60 s |
| 2. The ride | 1:00–2:30 | 90 s |
| 3. Reunion | 2:30–5:00 | 150 s |

## Read before starting
- `docs/phases/phase-01-foundations.md` (scene contract), `JATOT_Planning.md` §4 (scene spec + "Rules for Miguel")
- `Modules/PrologueScript.luau` (the user-approved lines)
- `ServerStorage.J_NPCApi` (from phase 3)

## Steps

### 4.1 PhoneClient: `Scripts/Client/PhoneClient.client.luau`
Path `StarterPlayer.StarterPlayerScripts.PhoneClient`. A phone UI that slides up from the bottom:
- A messaging-app look (original design, not a copy of a real app): a thread view with the sender's name "Unknown number" and the number masked as `+63 9•• ••• ••47`.
- The typing indicator ("…") shows for 1.5 s, then the message appears.
- Choice buttons from `PrologueScript.S1.choices`. Picking one sends the reply bubble, then the phone slides away after 1.5 s.
- Driven by the `PhoneMessage` remote: `{ from, body, choices? }`. Replies go back on the same remote.
- Mobile: the phone fills about 60 % of the screen height; on PC it sits bottom-right.

### 4.2 Scene 1: The text (`Scenes/Scene1_Text.luau`)
1. Teleport players to `J_Spawn_Tambayan_1..4` (by role order). Night lighting preset for the tambayan; ambience loop on.
2. Brief "settle in" time: 8 s of free movement. A subtitle line from the script sets the scene (friends hanging out, an old habit).
3. **All phones buzz at once** (`phone_buzz` sound + a small screen shake). The text arrives.
4. Each player picks a choice. Both lead to the same reply from the unknown number (in the script). The group sees each other's choices as subtitles: "[Guard] Sino 'to?".
5. `isComplete` = everyone replied, or 50 s passed. Then the jeep pulls up: `jeep_engine_loop`, headlights.
- Movement is limited to the tambayan area (invisible walls tagged `J_SceneBounds_1`, removed in `finish`).

### 4.3 CutsceneClient: `Scripts/Client/CutsceneClient.client.luau`
Path `StarterPlayer.StarterPlayerScripts.CutsceneClient`. Driven by the `CutsceneCue` remote: `{ kind, args }`.
- `"SeatRide"`: locks the character into a seat, first-person, free look clamped to ±100° yaw and ±40° pitch.
- `"Fade"` (in, out, duration), `"Letterbox"` (on, off), `"Shake"` (intensity, duration), `"LookHint"` (a world position: a soft vignette nudge, **never** forces the camera).
- All cues must work on mobile (touch to look).

### 4.4 Scene 2: The ride (`Scenes/Scene2_Ride.luau`)
1. Players are seated on the jeep (`SeatRide`). Anyone who doesn't board in 20 s is teleported to a free seat.
2. **The jeep moves on rails**: a server-side TweenService or a CFrame-lerped path through the `J_Ride_Path_*` anchors, **90 s ±5 total**. The jeep model is anchored and moved on the server; seats are welded. Check smoothness on clients; if it stutters, move the jeep on each client instead with the server sending the start time.
3. **Event A, around 1:30 run time** (≈30 s into the ride): a figure stands at `J_Event_Figure` at the roadside. The headlights sweep across it, then it's gone after the light passes (hide it on the clients once the headlights have passed). No sound sting; it's quiet and wrong. A `LookHint` toward it 1 s before.
4. **Event B, around 2:05 run time** (≈65 s into the ride): Miguel's big bike idles on the shoulder at `J_Event_Bike`, headlight on, `bigbike_idle_loop` playing, **with nobody on it and nobody around.** The jeep passes it without slowing. The NPC driver says nothing.
5. Optional and cheap: one subtitle from the script where a friend wonders out loud ("May nakita ba kayo?").
6. Arrival at the station: the jeep stops at the forecourt, players get out (seat unlock), and the jeep drives off and despawns out of view.
- **This is the first wrong-feeling detail before 3:00.** The analytics event `first_wrong_detail` fires at Event A (phase 5 wires the funnel; log it now).

### 4.5 Scene 3: Reunion (`Scenes/Scene3_Reunion.luau`)
1. Players are at the forecourt under the canopy. The canopy lights are on, the station is quiet and normal.
2. **Miguel walks out** from under the canopy (`J_Miguel_Entrance` → the group). No helmet. He waves.
3. Dialogue: `PrologueScript.S3.reunion`, Miguel and a friend going back and forth. The friends' lines appear as subtitles with the role label. Players don't pick lines; dialogue auto-advances (with the existing `Dialogue` remote and UI).
4. **One personal line per role** (`S3.personal[role]`). Miguel turns to face that player (`NPC.face`). Lines for unfilled roles are skipped.
5. The key line: **"Wala na yun. Bati na tayo, diba?"** Hold a 2 s beat after it with no dialogue, just ambience. Miguel smiles.
6. Miguel hands out uniforms: players' characters get the JATOT polo (clothing swap). A small "Uniform on" toast.
7. Miguel: "Sige, kanya-kanya muna" (or the approved line), and the director moves to Scene 4.
- **Apply the Rules for Miguel:** no CCTV appearance, no touching doors in view. If the script needs him to open the store door, it is already open when he gets there.
- Movement is limited to the canopy area (`J_SceneBounds_3`).
- `isComplete` = the last line finished. Fail-safe = budget.

### 4.6 Analytics hooks (log only for now)
`[J] event first_wrong_detail t=…`, `[J] scene_start N t=…`. Phase 5 turns these into AnalyticsService funnel steps.

## Self-test (Claude runs these)
1. Solo full run, Start → Scene 4 start: record times. Scene 4 must begin at **5:00 ±15 s**.
2. Ride length is 90 ±5 s. Event A happens before 3:00 run time. Both events show up in screenshots taken from the seat, looking forward.
3. `J_JumpToScene` 1, 2, and 3 each work alone, with clean `finish()` (no leftover jeep, walls, or NPCs).
4. 2-player local server: both see the same thing at the same time (the ride and events in sync within about 0.5 s). The phone choices of each player show for the other.
5. Device Simulator: phone UI and seat camera on a phone layout.
6. No errors in the output for the whole run.

## Done when
- [ ] Start → Scene 4 at 5:00 ±15 s, solo and with 2 players
- [ ] Phone, ride, and reunion all work with clean jumps
- [ ] The first wrong detail appears before 3:00
- [ ] Miguel follows the Rules for Miguel

## User checks
- [ ] **Play 0:00–5:00 once, solo.** Does Miguel feel like a friend? Is anything too slow?
- [ ] Tell Claude any line changes; they go into `PrologueScript.luau`

## Out of scope
Scene 4–5 content, role-gated interactions, the funnel (phase 5).
