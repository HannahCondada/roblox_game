# Phase 1: Foundations

| | |
|---|---|
| PDF phase | 0 (Foundations) |
| Depends on | Nothing |
| Unlocks | Phase 2 |
| Start command | "Start phase 1" |

## Goal
Make the project safe and organized, and lay the prologue structure. Nothing a player sees changes yet, except that the old HATINGGABI horror loop is switched off.

## Decisions in force
All recommendations accepted (see `JATOT_Planning.md` §10). The ones this phase uses:
- **#1 Roblox**, **#2 1–4 players, designed for 4**
- **A: Replace.** The GASOLINAHAN place (placeId 128144342912033) becomes JATOT. Old scripts stay but are switched off.
- **B:** Name JATOT, original logo (the logo itself is built in phase 3)
- **E:** The maturity questionnaire is the user's task
- Conventions in `JATOT_Planning.md` §7: `J_` attribute prefix, all text in modules, every scene reachable by a debug jump

## Read before starting
- `HATINGGABI/README.md`, `HATINGGABI/Roblox/sync.json`, `Scripts/Tools/sync_snippet.luau`
- `Scripts/Server/ShiftManager.server.luau`, `HorrorDirector.server.luau` (these are being switched off)
- `Scripts/Tools/WorldBuilder.luau` `WB.structure()` (creates the folders and RemoteEvents)
- Roblox skills: list them with `list_roblox_skills` and load any that apply before writing code

## Steps

### 1.1 Version control
- `git init` in `roblox_game/`
- `.gitignore`: `*.blend1`, `__pycache__/`, `*.pyc`, `backups/`, `*.rbxl.lock`
- First commit: "Snapshot of HATINGGABI before JATOT"
- **Commit after every later step in every phase.** Messages start with `[P<phase>.<step>]`, for example `[P1.3] Add legacy mode flag`.

### 1.2 Rollback point
- Read the place's current version with `get_studio_state` and write it in `docs/ROLLBACK.md` (README said version 5; confirm it).
- Try to save a local `.rbxl` copy to `roblox_game/backups/GASOLINAHAN_pre-JATOT.rbxl`. If Studio tooling can't, ask the user: *File → Save to File As…*
- `docs/ROLLBACK.md` explains how to restore: Creator Dashboard → place → Version History → restore that version.

### 1.3 Mode flag (switch off HATINGGABI without deleting it)
- `Modules/Config.luau`: add `Config.GAME_MODE = "JATOT"` (values: `"JATOT"` | `"HATINGGABI"`).
- `ShiftManager.server.luau` and `HorrorDirector.server.luau`: the first executable line returns early when `Config.GAME_MODE ~= "HATINGGABI"`, with a print `"[HG] disabled (JATOT mode)"`.
- `AtmosphereSystem`, `Interactions`, and the client scripts stay on (they're reused).
- Client horror events (`HorrorClient`) stay loaded. They only react to server events, so they stay quiet.

### 1.4 JATOT config block
Add to `Config.luau`, under a `-- JATOT` heading:
```lua
Config.J = {
  MAX_PLAYERS = 4,
  SCENE_BUDGET = {  -- seconds, from JATOT_Planning.md §4
    [1] = 60, [2] = 90, [3] = 150, [4] = 150, [5] = 120,
  },
  SCENE_TIMEOUT_GRACE = 5,   -- seconds after budget before force-advance
  DEBUG = true,              -- shows the debug overlay and allows jumps; false for release
}
```

### 1.5 Prologue skeleton
New files (add each one to `sync.json`):

| File | Studio path | Class |
|---|---|---|
| `Scripts/Server/PrologueDirector.server.luau` | `ServerScriptService.PrologueSystems.PrologueDirector` | Script |
| `Scripts/Server/Scenes/Scene1_Text.luau` | `ServerScriptService.PrologueSystems.Scenes.Scene1_Text` | ModuleScript |
| `…/Scene2_Ride.luau` | `….Scenes.Scene2_Ride` | ModuleScript |
| `…/Scene3_Reunion.luau` | `….Scenes.Scene3_Reunion` | ModuleScript |
| `…/Scene4_Orientation.luau` | `….Scenes.Scene4_Orientation` | ModuleScript |
| `…/Scene5_Owner.luau` | `….Scenes.Scene5_Owner` | ModuleScript |
| `Modules/Remotes.luau` | `ReplicatedStorage.Modules.Remotes` | ModuleScript |

**Scene module contract** (every scene, every phase):
```lua
local Scene = {}
Scene.id = 1
Scene.name = "The text"
function Scene.start(ctx) end      -- set up, spawn, play. Can yield.
function Scene.finish(ctx) end     -- clean up anything start() made. Must be safe to call twice.
-- Optional: Scene.isComplete(ctx): boolean. Director polls it once per second.
return Scene
```
`ctx` holds: `players` (array), `roles` (map player → role id, empty until phase 2), `remotes`, `say(text, duration, target?)`, `elapsed()`, `scene` (current id).

**PrologueDirector:**
- Workspace attributes: `J_Scene` (0 = lobby, 1–5 = scenes, 6 = lockdown/title), `J_RunElapsed` (seconds since Start), `J_SceneElapsed`.
- Runs scenes 1 → 5 in order. It advances when `isComplete` returns true, **or** at budget + grace (the fail-safe). Logs `"[J] scene N done in Xs (timeout|complete)"`.
- Calls `finish()` on the old scene before `start()` on the next, including on jumps.
- **Debug:** `workspace:SetAttribute("J_JumpToScene", n)` finishes the current scene and starts scene `n`, then clears the attribute. Works only when `Config.J.DEBUG`.
- Phase 1 has no lobby yet, so the director auto-starts scene 1 three seconds after the first player joins. Phase 2 replaces this with the host's Start button.

**Remotes module:** on the server, creates any missing RemoteEvents under `ReplicatedStorage.RemoteEvents`. On the client, `WaitForChild`s them. New names: `SceneChanged`, `PhoneMessage`, `RolePick`, `RoleState`, `CutsceneCue`, `ClueFound`, `TitleCard`. Existing ones are reused: `Subtitle`, `Dialogue`, `ScreenFX`, `CCTVState`.

**Placeholder scenes for phase 1:** each `start()` sends one subtitle, `"[Scene N: name, placeholder]"`, via the existing `Subtitle` remote, and has no `isComplete`. So each scene runs to its timeout. To make Phase 1 testing quick, give `Config.J` a `DEBUG_FAST = true` option that scales every budget ×0.1.

### 1.6 Max players
- Try to set max players to 4 from Studio. If the tooling can't, add it to the user checklist: *Game Settings → Places → Max Players = 4*.

### 1.7 Docs
- `HATINGGABI/README.md`: add a "JATOT mode" section at the top covering the mode flag, debug attributes, and the location of these phase docs. Keep the HATINGGABI notes below it under a "Legacy" heading.
- Tick the phase 1 items in `docs/CHECKLIST.md`.

## Self-test (Claude runs these)
1. Sync the scripts into Studio (`sync_snippet` with the local HTTP server).
2. Play solo with `DEBUG_FAST`. Expect 5 placeholder subtitles in order, then `J_Scene = 6`.
3. Output shows `"[HG] disabled (JATOT mode)"` twice and **no** red errors.
4. During play, set `J_JumpToScene = 4`. Expect scene 3's `finish` and scene 4's `start` to be logged.
5. Set `GAME_MODE = "HATINGGABI"` temporarily, play, and confirm the old game still starts (the legacy check). Then set it back.
6. Screenshot of the output window, kept for the report.

## Done when
- [ ] Git repo with the first snapshot commit and one commit per step
- [ ] Rollback version recorded in `docs/ROLLBACK.md` (+ `.rbxl` backup or a user note)
- [ ] `GAME_MODE` flag switches between JATOT and legacy HATINGGABI
- [ ] Director runs scenes 1–5 by timeout with no errors
- [ ] `J_JumpToScene` works for every scene
- [ ] README updated

## User checks (Claude can't do these)
- [ ] Press Play once and watch the 5 placeholder scenes cycle
- [ ] Fill in the Content Maturity questionnaire (Creator Dashboard → the experience → Audience)
- [ ] Set Max Players = 4 if Claude couldn't
- [ ] Save a `.rbxl` backup if Claude couldn't

## Out of scope
Roles, lobby, real scene content, art, branding.

## Hand-off to phase 2
The director, scene contract, remotes, and debug jumps are the base everything else builds on. Phase 2 swaps the 3-second auto-start for the lobby's Start button.
