# Phase 2: Roles, lobby, and script text

| | |
|---|---|
| PDF phase | 1 (Prologue vertical slice), part 1 of 4 |
| Depends on | Phase 1 (director, remotes, debug jumps) |
| Unlocks | Phase 3 |
| Start command | "Start phase 2" |

## Goal
Players gather in a lobby, pick distinct roles, and the host starts the run. All prologue lines exist in one script file, ready for review.

## Decisions in force
- **C:** An unfilled role's clue becomes a world object (built in phase 5). This phase records which roles are unfilled.
- **H:** The lobby is a room inside the same place.
- **J:** Taglish text with `[English]` in brackets, the same format as `HorrorLines.luau`.
- **K:** Lobby time doesn't count toward the 10 minutes. Role select target: under 60 s.

## Read before starting
- `docs/phases/phase-01-foundations.md` (scene contract, ctx)
- `JATOT_Planning.md` §4 (the scene spec and role table) and the PDF's locked decisions
- `Modules/HorrorLines.luau` (text format to match)
- `UI/GameUI.client.luau`, `UI/InteractionUI.client.luau` (existing UI style: fonts, colours, overlay look)

## Steps

### 2.1 Role definitions: `Modules/Roles.luau`
```lua
Roles.list = { "Cashier", "Pumper", "Rider", "Guard" }
Roles.def.Cashier = {
  id = "Cashier",
  label = "Cashier",            -- Taglish label: "Kahera/Kahero" is optional; keep English for the UI
  blurb = "Hawak ang kaha at CCTV. [Runs the register and the cameras.]",
  orientationTask = "…",        -- text from JATOT_Planning.md §4
  clueId = "Camera04",
  toolId = "CamerasLocks",      -- used in phase 7
  color = Color3.fromRGB(…),    -- role colour for UI chips and name tags
}
-- same for Pumper (clueId "BikeGauge", toolId "BikeLure"),
-- Rider ("GhostOrder", "KnowsExit"), Guard ("Logbook", "KeysFlashlight")
```
Plus helpers: `Roles.isValid(id)`, `Roles.unfilled(assignments) -> {id}`.

### 2.2 RoleService: `Scripts/Server/RoleService.server.luau`
Studio path: `ServerScriptService.PrologueSystems.RoleService`
- State: `assignments: {[Player]: roleId}`. Mirrored to `player:SetAttribute("J_Role", id)`.
- `RolePick` remote (client → server, with a role id): accept if the role is free and `J_Scene == 0`. Otherwise reject and resend the state.
- `RoleState` remote (server → all): a map of role → player name or nil, and the host's UserId.
- **Host** = first player in the server, passed on if they leave.
- `RolePick` with `"__start"` from the host: valid when **every player in the server has a role**. Then RoleService fires the director's start (BindableEvent `ServerStorage.J_Signal`, kind `"StartRun"`).
- On leave: free their role.
- **Late joiners during a run** (until phase 10): they spawn as a spectator at the station with a subtitle "Naka-shift na ang barkada. [The group's shift already started.]" and `J_Role = "Spectator"`.
- Debug: `player:SetAttribute("J_ForceRole", "Guard")` assigns instantly (DEBUG only).
- **Auto-assign at 60 s:** if anyone hasn't picked after 60 s in the lobby (counted once ≥ 1 player has picked), give them a random free role. That keeps the role-select target.

### 2.3 Director changes
- Remove the 3-second auto-start. Scene 1 starts on `"StartRun"`.
- `ctx.roles` is filled from RoleService. `ctx.unfilled` = list of roles nobody holds.
- Funnel-ready log line: `"[J] run start players=N unfilled=…"`.

### 2.4 Lobby room (WorldBuilder)
- New `WB.lobby()` in `Scripts/Tools/WorldBuilder.luau`. Place it away from the station (it must not be visible from the station or the road).
- Look: a small dim room with a corkboard holding four role "job posting" cards (SurfaceGui), a bench, and one fluorescent tube. The JATOT logo goes here in phase 3; use a placeholder sign for now.
- `SpawnLocation` in the lobby, the only enabled spawn while `J_Scene == 0`.
- Teleport anchors named `J_Spawn_Tambayan_1..4` are placeholders for phase 3. In this phase, Start teleports players to the station forecourt.

### 2.5 Role select UI: `UI/RoleSelectUI.client.luau`
Studio path: `StarterGui.RoleSelectUI.Controller`
- Shown while `J_Scene == 0`. Four cards: role name, blurb, role colour, and who has taken it.
- Tap or click to pick; tap again to release. Host sees a **Start** button (greyed out until everyone has a role) with a player count.
- Works on mobile: large tap targets, safe-area insets. Check in the Device Simulator at 375×812.
- Hidden as soon as `J_Scene` becomes ≥ 1.

### 2.6 Prologue script: `Modules/PrologueScript.luau`
Every player-facing line in the prologue, grouped by scene, each with an id, speaker, and duration:
```lua
Script.S1 = {
  text = { id = "s1_text", from = "Unknown", body = "Pre, ako to. May hiring sa JATOT, night shift. Sama kayo?" },
  choices = { { id = "sige", label = "Sige" }, { id = "sino", label = "Sino 'to?" } },
  ...
}
Script.S3.reunion = {
  { id = "s3_01", speaker = "Miguel", text = "…", en = "…", dur = 4 },
  ...
}
Script.S3.personal = { Cashier = {…}, Pumper = {…}, Rider = {…}, Guard = {…} }
Script.S4.tasks / Script.S4.clues
Script.S5 = { owner lines, title "SURVIVE UNTIL DAWN" }
```
**Writing rules:** Taglish as people actually text and talk. Miguel is warm, teasing, and a bit too forgiving. Prologue lines **never mention the sins or the ₱8,000.** The awkwardness hints that something happened, without naming it. Each personal line in Scene 3 shows a shared memory (a nickname, an inside joke, an old tambayan habit).

The PDF fixes these lines: "Pre, ako to. May hiring sa JATOT, night shift. Sama kayo?", "Wala na yun. Bati na tayo, diba?", "Si Miguel, walong buwan nang patay."

Claude drafts everything else, then **stops for the user to review this file** before the phase is marked done.

### 2.7 Sync and docs
- New files go into `sync.json`. Tick the checklist.

## Self-test (Claude runs these)
1. Solo Play: the lobby shows, pick Guard, Start appears, Start → scene 1 placeholder at the station, and the role UI disappears.
2. Studio **local server with 2 players** (Test → Clients and Servers): both can't pick the same role, the host's Start stays greyed until both have picked, and the non-host sees no Start button.
3. Host leaves the lobby → the other player becomes host.
4. Wait 60 s without picking → a role is auto-assigned.
5. `J_ForceRole` works. `ctx.unfilled` in the log lists the right roles (2 players → 2 unfilled).
6. Device Simulator check of the role UI (phone portrait and landscape). Screenshot both.
7. `PrologueScript` loads with no errors, and a lint check confirms every line has `id`, `text`, and `dur`, with no duplicate ids.

## Done when
- [ ] 1–4 players can pick distinct roles and start in under 60 s
- [ ] Host and auto-assign rules work, and late joiners become spectators
- [ ] `ctx.roles` and `ctx.unfilled` reach the scenes
- [ ] Role UI works on PC and phone layouts
- [ ] `PrologueScript.luau` holds every prologue line, reviewed by the user

## User checks
- [ ] **Read and edit `Modules/PrologueScript.luau`.** Miguel's voice matters most. Change anything that doesn't sound like real barkada talk.
- [ ] Run a 2-player local server test, or confirm Claude's screenshots look right

## Out of scope
The tambayan, Miguel's model, and the scene content (phases 3–5). Separate lobby place and parties (phase 10).
