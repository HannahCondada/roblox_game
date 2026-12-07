# Phase 3: Characters and world

| | |
|---|---|
| PDF phase | 1 (Prologue vertical slice), part 2 of 4 |
| Depends on | Phase 2 (roles, lobby, script) |
| Unlocks | Phase 4 |
| Start command | "Start phase 3" |

## Goal
Everything the prologue needs exists in the world with the JATOT look: Miguel, the owner, the big bike, props, new areas, the brand, and new sounds. Miguel can walk around and talk.

## Decisions in force
- **B:** Name JATOT, **original logo and colours.** Don't copy the real fuel brand's red-and-orange stripe, letterforms, or sign shape.
- **F:** One shared tambayan where the four friends get the text together.
- **I:** Subtitles plus a non-word "murmur" sound per line.
- **L:** Custom low-poly R15 rigs. Miguel wears a work uniform, **no helmet**, and a scuffed jacket. The owner is a tired, older tita or tito.

## Read before starting
- `HATINGGABI/Blender/ModelingScripts/hg_lib.py` and `hg_assets_*.py` (builder style, atlas use)
- `Blender/Exports/manifest.json`, `Scripts/Tools/AssetImporter.luau` (import pipeline)
- `Scripts/Tools/WorldBuilder.luau`: `place()`, `signText()`, `WB.populate()`
- `Roblox/Sounds/gen_audio.py` (procedural sound style)
- Roblox skill `rbx-import-asset` (current import steps)

## Steps

### 3.1 Brand
- Logo design (original): the word **JATOT** in a chunky, slightly condensed sans. Pick a palette that doesn't resemble the real brand, such as **deep teal + warm yellow on off-white**. Add a simple mark (a fuel drop with a crescent moon, which ties into the night shift).
- Make `Blender/Textures/JATOT_Logo.png` (512×256) procedurally in Python (Pillow), the same way `gen_overlays.py` makes overlays. Upload it and add its asset id to `Config.Images.jatot_logo`.
- Replace PETRO SIKAT everywhere: `Canopy_BrandPanel` texture, the price sign, store signage via `signText()`, and the uniform chest patch. Run `grep -ri "petro\|sikat"` across the code; the only matches allowed are in the legacy README section.
- Recolour the canopy glow strips to the new palette in the atlas.
- Put the screenshots in `docs/screenshots/phase3/` and **show them to the user** before moving on.

### 3.2 Characters (Blender → Roblox)
New builder `Blender/ModelingScripts/hg_assets_characters.py`, added to `build_all.py`, exported to `Exports/Characters/HG_Characters.glb`.
- **Miguel:** R15-compatible proportions, low-poly. JATOT work polo in the brand colours, a scuffed dark jacket over it, jeans, worn rubber shoes. **No helmet.** Short messy hair, a friendly face. Faces are textured from the atlas (simple, readable eyes and smile). He should look like someone you'd want to hang out with.
- **Owner:** an older person, maybe a cardigan over a house dress or a polo, with reading glasses on a cord, tired eyes, and slightly hunched posture.
- Import and **rig** with the Studio `auto_setup_avatar` tool if it works for the mesh. Otherwise use a standard R15 rig with the meshes welded on. They must be able to play the default R15 walk and idle animations.
- Store under `ServerStorage.J_NPCs.Miguel` / `.Owner`.

### 3.3 Props (Blender)
Add to `hg_assets_props.py` or a new `hg_assets_jatot.py`:

| Prop | Notes |
|---|---|
| Big bike (Miguel's) | A sport-touring bike, low-poly. Separate parts: `Gauge_Needle` (to animate in phase 5), `Headlight` (light), `Exhaust` (smoke/sound emitter). Seat must look empty and normal |
| Phone (hand-held) | For the phase 4 phone UI and a world copy |
| Delivery tablet | Rider's clue (phase 5) |
| Logbook | Open book with a cover. A page `SurfaceGui` for entries |
| Roll-up shutters | Store front, side door, office. Must animate down (two states: up and down) |
| Tambayan set | A sari-sari store front with a bench, a monobloc table and chairs, a hanging bulb, crates of empty bottles |
| Ride vehicle | A tricycle, or a jeep if four players must fit (recommend **jeepney back** with 4 seats + driver). The driver is an NPC with a towel over the face (normal, not scary) |
| Uniforms | JATOT polo as a clothing texture, applied to players' characters at the end of scene 3 |

### 3.4 World areas: `WorldBuilder.luau`
- `WB.tambayan()`: the sari-sari store at night, far enough from the station that it is out of sight, with anchors `J_Spawn_Tambayan_1..4`.
- `WB.rideRoad()`: a road from the tambayan to the station's highway (it can be a straight run with gentle curves, with terrain and trees reused from `WB.terrain`). It needs: anchors `J_Ride_Path_1..N` (the rail path for phase 4), `J_Event_Figure` (the roadside figure spot), and `J_Event_Bike` (the idling bike spot on the shoulder).
- `WB.stationAdditions()`:
  - The owner's office (a small back room with a desk, a CCTV monitor, and a door).
  - Shutters on every store opening (start open). Tag `J_Shutter`.
  - A logbook on the guard post or counter, with `Interact = "Logbook"`.
  - **Camera 04**, a new CCTV camera aimed at the cashier counter, added to the camera list `CCTVClient` uses.
  - Miguel's big bike parked by the pumps, `Interact = "BigBike"`.
  - A delivery tablet on the counter, `Interact = "Tablet"`.
  - Anchors: `J_Miguel_Entrance`, `J_Miguel_Counter`, `J_Owner_Entrance`, `J_Gather_Counter`.
- Every area is built by its own `WB.*` function, so a rebuild touches only that area.

### 3.5 NPCService: `Scripts/Server/NPCService.server.luau`
Path `ServerScriptService.PrologueSystems.NPCService`. Exposes a module-style API through `ServerStorage.J_NPCApi` (a ModuleScript so scenes can `require` it):
```lua
NPC.spawn(name, anchorName) -> model
NPC.walkTo(model, anchorOrPosition, opts?) -> yields until arrival or timeout. Uses PathfindingService with a fallback to a straight MoveTo.
NPC.face(model, player or position)
NPC.say(model, lineId, target?)   -- looks the line up in PrologueScript, fires Dialogue to clients, plays the murmur sound from the NPC's head
NPC.play(model, animName)         -- "idle", "wave", "nod", "lookAway", "hand_uniform"
NPC.vanishWhenUnseen(model, timeout?) -- removes the model only when no player's camera can see it (clients report visibility through a remote; the server picks the safe moment)
NPC.despawn(model)
```
- **Visibility check:** each client reports `{npcName: visible}` twice a second, using `Camera:WorldToViewportPoint` plus a raycast for walls. The server treats the NPC as "unseen" when no client sees it.
- The murmur: a new procedural sound `murmur_male.wav` / `murmur_older.wav` (pitch-varied per line).

### 3.6 Sounds: extend `gen_audio.py`
New files, original and procedural, uploaded with their ids added to `Config.Sounds`:
`bigbike_idle_loop`, `bigbike_start`, `shutter_slam`, `phone_buzz`, `lockdown_stinger`, `murmur_male`, `murmur_older`, `jeep_engine_loop`, `tambayan_ambience_loop` (crickets, a distant karaoke, a dog).

### 3.7 Docs
- Update `manifest.json` and `upload_log.json` (automatic from the pipeline), `sync.json`, and the checklist.

## Self-test (Claude runs these)
1. Rebuild with `blender -b --factory-startup -P ModelingScripts/build_all.py`, with no errors, then render previews to `Blender/Previews/`.
2. Import into Studio. Every new asset is under `ReplicatedStorage.Assets` and none is a placeholder box.
3. Play solo + `J_JumpToScene` test: spawn Miguel at `J_Miguel_Entrance`, `walkTo` the counter, `say` a line (subtitle + murmur), then `vanishWhenUnseen` while the player looks away. It works, and he doesn't vanish while seen.
4. Shutters animate down and up.
5. Camera 04 appears in the CCTV camera list.
6. Screenshots of: the tambayan, the road, both ride event spots, the station with the new brand, the office, Miguel close-up, the owner close-up, and the big bike. Saved in `docs/screenshots/phase3/`.
7. A `grep` for PETRO SIKAT returns only the legacy README.
8. Quick performance check: the frame rate in a play test is not noticeably lower than before (MicroProfiler if in doubt, using the `rbx-perf-profiling` skill).

## Done when
- [ ] Original JATOT branding everywhere, user approved
- [ ] Miguel and the owner are rigged, animate, and talk
- [ ] Every prop and area in 3.3 and 3.4 exists
- [ ] NPC API works, including vanishing only when unseen
- [ ] New sounds uploaded and in `Config.Sounds`

## User checks
- [ ] **Look at the screenshots.** Is Miguel likable? Does the logo look original and good?
- [ ] Approve or ask for changes to the brand colours

## Out of scope
Scene logic (phases 4–5), Miguel's hunting AI (phase 6).

## Risks
- `auto_setup_avatar` may not rig custom meshes well. Fallback: a standard R15 rig plus welded meshes. Don't spend more than half a day on rigging.
- The ride road can get big. Keep it short and loop the scenery if needed, since the ride is only 90 s.
