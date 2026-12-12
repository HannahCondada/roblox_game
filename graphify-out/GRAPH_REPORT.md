# Graph Report - roblox_game  (2026-12-08)

## Corpus Check
- 107 files · ~76,560 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 11 file(s) not represented in the graph (top: .glb 7, .blend 3, (none) 1)

## Summary
- 1334 nodes · 1973 edges · 104 communities (93 shown, 11 thin omitted)
- Extraction: 96% EXTRACTED · 4% INFERRED · 0% AMBIGUOUS · INFERRED: 71 edges (avg confidence: 0.85)
- Token cost: 0 input · 0 output

## Community Hubs (Navigation)
- HATINGGABI Config & Util
- Horror Prop Models
- Blender Build Scripts
- Gas Station Export Manifest
- Lobby Asset Models
- Environment Models
- Lobby Matchmaking
- Asset Manifest Entries
- Asset Importer & WorldBuilder
- Audio Generation
- Lobby World Parts
- Lobby Manifest Entries
- Buildings & Fuel Pumps
- Lobby Client UI
- Lobby Builder
- CCTV Client
- Game UI & Cutscenes
- Project Plan Decisions
- Prologue Scenes & Evidence
- Roles & Cutscenes
- Phase Checklist
- Survival & Miguel AI
- Registration Terminal
- UtilityPole Asset
- Canopy Asset
- StationSign Asset
- JeepneyWreck Asset
- RoadsideShrine Asset
- BeverageCooler Asset
- Restroom Asset
- SariSari Asset
- CCTVMonitor Asset
- WallClock Asset
- StoreDoor Asset
- WaitingShed Asset
- Candle Asset
- CashierCounter Asset
- CashRegister Asset
- Furniture Asset
- CCTVCamera Asset
- CeilingFan Asset
- FluorescentLight Asset
- IceCreamFreezer Asset
- LightSwitch Asset
- OldTV Asset
- Radio Asset
- RoadAltar Asset
- WarningSign Asset
- Miguel & Prologue Script
- BaleteTree Asset
- BambooFence Asset
- BananaClump Asset
- CoconutA Asset
- CoconutB Asset
- Debris Asset
- SedanWreck Asset
- Tricycle Asset
- Watcher Asset
- BaldeTabo Asset
- BoxStack Asset
- BrokenMirror Asset
- CanopyColumn Asset
- House Asset
- HouseNipa Asset
- RestroomDoor Asset
- Store Asset
- CashierBell Asset
- FireExtinguisher Asset
- MonoblocChair Asset
- MonoblocChairRed Asset
- MonoblocTable Asset
- PaperSign Asset
- Poster Asset
- SandBucket Asset
- ShelfStocked Asset
- Sink Asset
- Toilet Asset
- TrafficCone Asset
- TrashBin Asset
- WallShelf Asset
- GraveCross Asset
- Newspapers Asset
- PhotoFrame Asset
- SantoNino Asset
- Silhouette Asset
- WallAltar Asset
- WhiteLady Asset
- WoodenCross Asset
- Multiplayer & Monetization
- Lobby Manifest
- Store Building
- Vehicles
- Interaction UI
- Horror Props Manifest
- Lobby Redirect
- Lobby Asset Importer
- Studio MCP Config
- JATOT Branding
- Beverage Cooler
- Cashier Counter

## God Nodes (most connected - your core abstractions)
1. `asset()` - 102 edges
2. `Furniture` - 30 edges
3. `save()` - 25 edges
4. `Lobby` - 23 edges
5. `band()` - 21 edges
6. `WB.populate()` - 20 edges
7. `Builder` - 18 edges
8. `Util.playAt()` - 15 edges
9. `t_axis()` - 15 edges
10. `HorrorProps` - 14 edges

## Surprising Connections (you probably didn't know these)
- `GASOLINAHAN Lobby place (71683160273380)` --semantically_similar_to--> `Parties and reserved-server runs`  [INFERRED] [semantically similar]
  GASOLINAHAN_Lobby/README.md → docs/phases/phase-10-multiplayer-polish.md
- `Parties and reserved-server runs` --semantically_similar_to--> `Reserved server teleport data format`  [INFERRED] [semantically similar]
  docs/phases/phase-10-multiplayer-polish.md → GASOLINAHAN_Lobby/README.md
- `HG_Stage story stages 0-4` --semantically_similar_to--> `The four sins (8,000 peso dare night)`  [INFERRED] [semantically similar]
  HATINGGABI/README.md → docs/phases/phase-08-chapter1-hints-evidence.md
- `CoconutA()` --calls--> `_coconut()`  [INFERRED]
  GASOLINAHAN_Lobby/Blender/lobby_assets.py → HATINGGABI/Blender/ModelingScripts/hg_assets_environment.py
- `CoconutB()` --calls--> `_coconut()`  [INFERRED]
  GASOLINAHAN_Lobby/Blender/lobby_assets.py → HATINGGABI/Blender/ModelingScripts/hg_assets_environment.py

## Import Cycles
- None detected.

## Hyperedges (group relationships)
- **Prologue build phases 1-5** — docs_phases_phase_01_foundations, docs_phases_phase_02_roles_lobby_script, docs_phases_phase_03_characters_world, docs_phases_phase_04_scenes_1_3, docs_phases_phase_05_scenes_4_5_playtest [EXTRACTED 1.00]
- **Evidence discovery and sharing system** — docs_phases_phase_08_chapter1_hints_evidence_evidence_assign, docs_phases_phase_05_scenes_4_5_playtest_role_gating, docs_phases_phase_05_scenes_4_5_playtest_clue_sharing, docs_phases_phase_08_chapter1_hints_evidence_group_board [INFERRED 0.85]
- **Lobby to reserved-server run flow** — gasolinahan_lobby_roblox_server_matchmakingservice_server, gasolinahan_lobby_readme_session_teleporter, gasolinahan_lobby_readme_reserved_server_teleport, docs_phases_phase_02_roles_lobby_script_role_service [EXTRACTED 0.95]

## Communities (104 total, 11 thin omitted)

### Community 0 - "HATINGGABI Config & Util"
Cohesion: 0.05
Nodes (64): Config.image(), Config.sound(), Util.canSee(), Util.lookAngle(), Util.makeSound(), Util.playAt(), anchor(), anchorsFolder() (+56 more)

### Community 1 - "Horror Prop Models"
Cohesion: 0.05
Nodes (40): BaldeTabo(), BoxStack(), BrokenMirror(), Candle(), CashierBell(), CashRegister(), CCTVCamera(), CCTVMonitor() (+32 more)

### Community 2 - "Blender Build Scripts"
Cohesion: 0.07
Nodes (15): main(), main(), reset_scene(), build_atlas(), Builder, _cell_image(), _compute_uvs(), _fbm() (+7 more)

### Community 3 - "Gas Station Export Manifest"
Cohesion: 0.04
Nodes (44): categories, FuelPumps, Vehicles, front, notes, objects, origin, parts (+36 more)

### Community 4 - "Lobby Asset Models"
Cohesion: 0.05
Nodes (21): AbandonedCanopy(), BambooFence(), BulletinBoard(), CoconutA(), CoconutB(), Debris(), JeepneyWreck(), KmPost() (+13 more)

### Community 5 - "Environment Models"
Cohesion: 0.06
Nodes (24): BaleteTree(), BananaClump(), BananaTree(), Bench(), BlockFence(), Bush(), CanalCover(), _coconut() (+16 more)

### Community 6 - "Lobby Matchmaking"
Cohesion: 0.11
Nodes (25): MemoryStore matchmaking queue, GroupRegistry (unit-tested group logic), afterRemove(), broadcast(), doCreate(), doJoin(), failGroup(), handle() (+17 more)

### Community 7 - "Asset Manifest Entries"
Cohesion: 0.05
Nodes (37): notes, objects, origin, parts, size, tris, notes, objects (+29 more)

### Community 8 - "Asset Importer & WorldBuilder"
Cohesion: 0.12
Nodes (33): findPart(), Importer.process(), measure(), anchorPart(), at(), blocked(), clear(), collider() (+25 more)

### Community 9 - "Audio Generation"
Cohesion: 0.23
Nodes (29): band(), bell(), click(), crickets(), dog_bark(), door_chime(), door_creak(), drone() (+21 more)

### Community 10 - "Lobby World Parts"
Cohesion: 0.07
Nodes (30): RegistrationHall, SariSariStore, bay1, bay2, bay3, bay4, bulb, sign (+22 more)

### Community 11 - "Lobby Manifest Entries"
Cohesion: 0.07
Nodes (29): notes, objects, origin, parts, size, tris, AbandonedCanopy, StreetLight (+21 more)

### Community 12 - "Buildings & Fuel Pumps"
Cohesion: 0.08
Nodes (13): Canopy(), CanopyColumn(), FuelPump(), House(), HouseNipa(), PumpIsland(), Restroom(), RestroomDoor() (+5 more)

### Community 13 - "Lobby Client UI"
Cohesion: 0.18
Nodes (15): button(), corner(), groupRow(), label(), makeLoading(), memberRow(), new(), openBoard() (+7 more)

### Community 14 - "Lobby Builder"
Cohesion: 0.37
Nodes (19): anchorAt(), atmosphere(), audio(), B.build(), bounds(), folder(), ground(), light() (+11 more)

### Community 15 - "CCTV Client"
Cohesion: 0.20
Nodes (14): buildGui(), close(), hideNoCCTV(), open(), spawnFake(), views(), make(), pushSave() (+6 more)

### Community 16 - "Game UI & Cutscenes"
Cohesion: 0.15
Nodes (12): bar(), cutTo(), dawn(), fadeSound(), fadeTo(), frame(), label(), loopIn() (+4 more)

### Community 17 - "Project Plan Decisions"
Cohesion: 0.16
Nodes (15): Config.GAME_MODE flag (JATOT|HATINGGABI), World areas: tambayan, ride road, station additions, Phase 6: Survival, Miguel hunts, Rollback point (place version 23), Gas station place GASOLINAHAN (128144342912033), GASOLINAHAN Lobby place (71683160273380), Lobby Blender assets (LB_Lobby.glb, asset 93437774106464), LobbyRedirect bridge script (option A) (+7 more)

### Community 18 - "Prologue Scenes & Evidence"
Cohesion: 0.18
Nodes (12): J_JumpToScene debug jump, PrologueDirector, Scene module contract (start/finish/isComplete, ctx), Phase 5: Scenes 4-5 and playtest build, Prologue analytics funnel, Napansin ko list and 'Show the group', Ping wheel, Group evidence board (+4 more)

### Community 19 - "Roles & Cutscenes"
Cohesion: 0.17
Nodes (13): RoleSelectUI, RoleService, Roles.luau module, CutsceneClient, Scripted on-rails jeep ride (Scene 2), Role-gated interactions (J_RoleOnly), Evidence map and Evidence.assign, Secret cards (private sin memory) (+5 more)

### Community 20 - "Phase Checklist"
Cohesion: 0.24
Nodes (12): JATOT Master Checklist, Phase 1: Foundations, Phase 2: Roles, lobby, script text, Phase 3: Characters and world, Phase 7: Survival, role tools and balance, Phase 8: Chapter 1 hints and evidence, Phase 9: Flashbacks, confrontation, dawn, Phase 11: Monetization and launch (+4 more)

### Community 21 - "Survival & Miguel AI"
Cohesion: 0.17
Nodes (10): Remotes module, PhoneClient, Lockdown and SURVIVE UNTIL DAWN title card, Downed and revive mechanic, MiguelAI state machine, SurvivalDirector, Role tools (cameras/locks, bike lure, exit, keys/flashlight), SurvivalTuning.luau (+2 more)

### Community 22 - "Registration Terminal"
Cohesion: 0.17
Nodes (12): RegistrationTerminal, prompt, screen, RegistrationTerminal, RegistrationTerminal_GlowGreen, RegistrationTerminal_Screen, notes, objects (+4 more)

### Community 23 - "UtilityPole Asset"
Cohesion: 0.18
Nodes (11): UtilityPole, w1, w2, w3, UtilityPole, notes, objects, origin (+3 more)

### Community 24 - "Canopy Asset"
Cohesion: 0.18
Nodes (11): Canopy, notes, objects, origin, parts, size, tris, Canopy (+3 more)

### Community 25 - "StationSign Asset"
Cohesion: 0.18
Nodes (11): StationSign, StationSign, StationSign_GlowWhite, StationSign_Logo, StationSign_Prices, notes, objects, origin (+3 more)

### Community 26 - "JeepneyWreck Asset"
Cohesion: 0.20
Nodes (10): notes, objects, origin, parts, size, tris, JeepneyWreck, panel (+2 more)

### Community 27 - "RoadsideShrine Asset"
Cohesion: 0.20
Nodes (10): RoadsideShrine, flame, RoadsideShrine, RoadsideShrine_Flames_GlowWarm, notes, objects, origin, parts (+2 more)

### Community 28 - "BeverageCooler Asset"
Cohesion: 0.20
Nodes (10): notes, objects, origin, parts, size, tris, BeverageCooler, BeverageCooler (+2 more)

### Community 29 - "Restroom Asset"
Cohesion: 0.20
Nodes (10): Restroom, Restroom, Restroom_GlowWarm, Restroom_Sign, notes, objects, origin, parts (+2 more)

### Community 30 - "SariSari Asset"
Cohesion: 0.20
Nodes (10): SariSari, SariSari, SariSari_GlowWarm, SariSari_Sign, notes, objects, origin, parts (+2 more)

### Community 31 - "CCTVMonitor Asset"
Cohesion: 0.20
Nodes (10): notes, objects, origin, parts, size, tris, CCTVMonitor, CCTVMonitor (+2 more)

### Community 32 - "WallClock Asset"
Cohesion: 0.20
Nodes (10): WallClock, WallClock, WallClock_HourHand, WallClock_MinuteHand, notes, objects, origin, parts (+2 more)

### Community 33 - "StoreDoor Asset"
Cohesion: 0.22
Nodes (9): StoreDoor, StoreDoor, StoreDoor_Glass_Glass, notes, objects, origin, parts, size (+1 more)

### Community 34 - "WaitingShed Asset"
Cohesion: 0.22
Nodes (9): WaitingShed, WaitingShed, WaitingShed_Sign, notes, objects, origin, parts, size (+1 more)

### Community 35 - "Candle Asset"
Cohesion: 0.22
Nodes (9): notes, objects, origin, parts, size, tris, Candle, Candle (+1 more)

### Community 36 - "CashierCounter Asset"
Cohesion: 0.22
Nodes (9): notes, objects, origin, parts, size, tris, CashierCounter, CashierCounter (+1 more)

### Community 37 - "CashRegister Asset"
Cohesion: 0.22
Nodes (9): notes, objects, origin, parts, size, tris, CashRegister, CashRegister (+1 more)

### Community 38 - "Furniture Asset"
Cohesion: 0.22
Nodes (9): Furniture, WaterDispenser, WaterDispenser, notes, objects, origin, parts, size (+1 more)

### Community 39 - "CCTVCamera Asset"
Cohesion: 0.22
Nodes (9): notes, objects, origin, parts, size, tris, CCTVCamera, CCTVCamera (+1 more)

### Community 40 - "CeilingFan Asset"
Cohesion: 0.22
Nodes (9): notes, objects, origin, parts, size, tris, CeilingFan, CeilingFan (+1 more)

### Community 41 - "FluorescentLight Asset"
Cohesion: 0.22
Nodes (9): notes, objects, origin, parts, size, tris, FluorescentLight, FluorescentLight (+1 more)

### Community 42 - "IceCreamFreezer Asset"
Cohesion: 0.22
Nodes (9): IceCreamFreezer, notes, objects, origin, parts, size, tris, IceCreamFreezer (+1 more)

### Community 43 - "LightSwitch Asset"
Cohesion: 0.22
Nodes (9): LightSwitch, notes, objects, origin, parts, size, tris, LightSwitch (+1 more)

### Community 44 - "OldTV Asset"
Cohesion: 0.22
Nodes (9): OldTV, notes, objects, origin, parts, size, tris, OldTV (+1 more)

### Community 45 - "Radio Asset"
Cohesion: 0.22
Nodes (9): Radio, Radio, Radio_GlowRed, notes, objects, origin, parts, size (+1 more)

### Community 46 - "RoadAltar Asset"
Cohesion: 0.22
Nodes (9): RoadAltar, RoadAltar, RoadAltar_Glass_Glass, notes, objects, origin, parts, size (+1 more)

### Community 47 - "WarningSign Asset"
Cohesion: 0.22
Nodes (9): WarningSign, WarningSign, WarningSign_Board, notes, objects, origin, parts, size (+1 more)

### Community 48 - "Miguel & Prologue Script"
Cohesion: 0.36
Nodes (7): PrologueScript.luau (all prologue lines), Miguel's big bike prop, NPCService / NPC API, Phase 4: Prologue Scenes 1-3, Confrontation and last line (stage 4), Miguel (dead friend, antagonist), The owner (tired older tita/tito)

### Community 49 - "BaleteTree Asset"
Cohesion: 0.25
Nodes (8): notes, objects, origin, parts, size, tris, BaleteTree, BaleteTree

### Community 50 - "BambooFence Asset"
Cohesion: 0.25
Nodes (8): notes, objects, origin, parts, size, tris, BambooFence, BambooFence

### Community 51 - "BananaClump Asset"
Cohesion: 0.25
Nodes (8): notes, objects, origin, parts, size, tris, BananaClump, BananaClump

### Community 52 - "CoconutA Asset"
Cohesion: 0.25
Nodes (8): notes, objects, origin, parts, size, tris, CoconutA, CoconutA

### Community 53 - "CoconutB Asset"
Cohesion: 0.25
Nodes (8): notes, objects, origin, parts, size, tris, CoconutB, CoconutB

### Community 54 - "Debris Asset"
Cohesion: 0.25
Nodes (8): notes, objects, origin, parts, size, tris, Debris, Debris

### Community 55 - "SedanWreck Asset"
Cohesion: 0.25
Nodes (8): SedanWreck, SedanWreck, notes, objects, origin, parts, size, tris

### Community 56 - "Tricycle Asset"
Cohesion: 0.25
Nodes (8): Tricycle, Tricycle, notes, objects, origin, parts, size, tris

### Community 57 - "Watcher Asset"
Cohesion: 0.25
Nodes (8): Watcher, Watcher, notes, objects, origin, parts, size, tris

### Community 58 - "BaldeTabo Asset"
Cohesion: 0.25
Nodes (8): notes, objects, origin, parts, size, tris, BaldeTabo, BaldeTabo

### Community 59 - "BoxStack Asset"
Cohesion: 0.25
Nodes (8): notes, objects, origin, parts, size, tris, BoxStack, BoxStack

### Community 60 - "BrokenMirror Asset"
Cohesion: 0.25
Nodes (8): notes, objects, origin, parts, size, tris, BrokenMirror, BrokenMirror

### Community 61 - "CanopyColumn Asset"
Cohesion: 0.25
Nodes (8): CanopyColumn, notes, objects, origin, parts, size, tris, CanopyColumn

### Community 62 - "House Asset"
Cohesion: 0.25
Nodes (8): House, notes, objects, origin, parts, size, tris, House

### Community 63 - "HouseNipa Asset"
Cohesion: 0.25
Nodes (8): HouseNipa, notes, objects, origin, parts, size, tris, HouseNipa

### Community 64 - "RestroomDoor Asset"
Cohesion: 0.25
Nodes (8): RestroomDoor, RestroomDoor, notes, objects, origin, parts, size, tris

### Community 65 - "Store Asset"
Cohesion: 0.25
Nodes (8): Store, Buildings, door_hinge, notes, objects, origin, size, tris

### Community 66 - "CashierBell Asset"
Cohesion: 0.25
Nodes (8): notes, objects, origin, parts, size, tris, CashierBell, CashierBell

### Community 67 - "FireExtinguisher Asset"
Cohesion: 0.25
Nodes (8): notes, objects, origin, parts, size, tris, FireExtinguisher, FireExtinguisher

### Community 68 - "MonoblocChair Asset"
Cohesion: 0.25
Nodes (8): MonoblocChair, notes, objects, origin, parts, size, tris, MonoblocChair

### Community 69 - "MonoblocChairRed Asset"
Cohesion: 0.25
Nodes (8): MonoblocChairRed, notes, objects, origin, parts, size, tris, MonoblocChairRed

### Community 70 - "MonoblocTable Asset"
Cohesion: 0.25
Nodes (8): MonoblocTable, notes, objects, origin, parts, size, tris, MonoblocTable

### Community 71 - "PaperSign Asset"
Cohesion: 0.25
Nodes (8): PaperSign, notes, objects, origin, parts, size, tris, PaperSign

### Community 72 - "Poster Asset"
Cohesion: 0.25
Nodes (8): Poster, Poster, notes, objects, origin, parts, size, tris

### Community 73 - "SandBucket Asset"
Cohesion: 0.25
Nodes (8): SandBucket, SandBucket, notes, objects, origin, parts, size, tris

### Community 74 - "ShelfStocked Asset"
Cohesion: 0.25
Nodes (8): ShelfStocked, ShelfStocked, notes, objects, origin, parts, size, tris

### Community 75 - "Sink Asset"
Cohesion: 0.25
Nodes (8): Sink, Sink, notes, objects, origin, parts, size, tris

### Community 76 - "Toilet Asset"
Cohesion: 0.25
Nodes (8): Toilet, Toilet, notes, objects, origin, parts, size, tris

### Community 77 - "TrafficCone Asset"
Cohesion: 0.25
Nodes (8): TrafficCone, TrafficCone, notes, objects, origin, parts, size, tris

### Community 78 - "TrashBin Asset"
Cohesion: 0.25
Nodes (8): TrashBin, TrashBin, notes, objects, origin, parts, size, tris

### Community 79 - "WallShelf Asset"
Cohesion: 0.25
Nodes (8): WallShelf, WallShelf, notes, objects, origin, parts, size, tris

### Community 80 - "GraveCross Asset"
Cohesion: 0.25
Nodes (8): notes, objects, origin, parts, size, tris, GraveCross, GraveCross

### Community 81 - "Newspapers Asset"
Cohesion: 0.25
Nodes (8): Newspapers, notes, objects, origin, parts, size, tris, Newspapers

### Community 82 - "PhotoFrame Asset"
Cohesion: 0.25
Nodes (8): PhotoFrame, PhotoFrame, notes, objects, origin, parts, size, tris

### Community 83 - "SantoNino Asset"
Cohesion: 0.25
Nodes (8): SantoNino, SantoNino, notes, objects, origin, parts, size, tris

### Community 84 - "Silhouette Asset"
Cohesion: 0.25
Nodes (8): Silhouette, Silhouette, notes, objects, origin, parts, size, tris

### Community 85 - "WallAltar Asset"
Cohesion: 0.25
Nodes (8): WallAltar, WallAltar, notes, objects, origin, parts, size, tris

### Community 86 - "WhiteLady Asset"
Cohesion: 0.25
Nodes (8): WhiteLady, WhiteLady, notes, objects, origin, parts, size, tris

### Community 87 - "WoodenCross Asset"
Cohesion: 0.25
Nodes (8): WoodenCross, WoodenCross, notes, objects, origin, parts, size, tris

### Community 88 - "Multiplayer & Monetization"
Cohesion: 0.33
Nodes (6): In-place lobby room (WB.lobby), Phase 10: Multiplayer polish, Parties and reserved-server runs, Game passes: Supporter pack, chapter pass, Friend Pass, Reserved server teleport data format, SessionTeleporter

### Community 89 - "Lobby Manifest"
Cohesion: 0.40
Nodes (4): categories, Lobby, front, unit

### Community 90 - "Store Building"
Cohesion: 0.40
Nodes (5): Store, Store_Glass_Glass, Store_GlowWarm, Store_Sign, parts

### Community 91 - "Vehicles"
Cohesion: 0.50
Nodes (3): Tricycle(), _underbone(), _wheel()

### Community 93 - "Horror Props Manifest"
Cohesion: 0.50
Nodes (4): HorrorProps, objects, origin, Customer

## Ambiguous Edges - Review These
- `sync.json + sync_snippet resync workflow` → `ping.txt (connectivity test, contains 'pong')`  [AMBIGUOUS]
  HATINGGABI/Roblox/ping.txt · relation: conceptually_related_to

## Knowledge Gaps
- **21 isolated node(s):** `cmd.exe`, `GroupRegistry (unit-tested group logic)`, `ping.txt (connectivity test, contains 'pong')`, `Working conventions (git, J_ prefix, debug jumps)`, `Early risk spikes` (+16 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 690 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **11 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `Furniture` connect `Furniture Asset` to `Gas Station Export Manifest`, `BeverageCooler Asset`, `CCTVMonitor Asset`, `WallClock Asset`, `CashierCounter Asset`, `CashRegister Asset`, `CCTVCamera Asset`, `CeilingFan Asset`, `FluorescentLight Asset`, `IceCreamFreezer Asset`, `LightSwitch Asset`, `OldTV Asset`, `Radio Asset`, `BaldeTabo Asset`, `BoxStack Asset`, `CashierBell Asset`, `FireExtinguisher Asset`, `MonoblocChair Asset`, `MonoblocChairRed Asset`, `MonoblocTable Asset`, `PaperSign Asset`, `Poster Asset`, `SandBucket Asset`, `ShelfStocked Asset`, `Sink Asset`, `Toilet Asset`, `TrafficCone Asset`, `TrashBin Asset`, `WallShelf Asset`?**
  _High betweenness centrality (0.109) - this node is a cross-community bridge._
- **What connects `cmd.exe`, `GroupRegistry (unit-tested group logic)`, `ping.txt (connectivity test, contains 'pong')` to the rest of the system?**
  _21 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `HATINGGABI Config & Util` be split into smaller, more focused modules?**
  _Cohesion score 0.050940438871473356 - nodes in this community are weakly interconnected._
- **Why does `categories` connect `Gas Station Export Manifest` to `Store Asset`, `Horror Props Manifest`, `Furniture Asset`?**
  _High betweenness centrality (0.106) - this node is a cross-community bridge._
- **Should `Horror Prop Models` be split into smaller, more focused modules?**
  _Cohesion score 0.053410893707033315 - nodes in this community are weakly interconnected._
- **Why does `Buildings` connect `Store Asset` to `RestroomDoor Asset`, `StoreDoor Asset`, `WaitingShed Asset`, `Gas Station Export Manifest`, `Restroom Asset`, `SariSari Asset`, `Canopy Asset`, `StationSign Asset`, `CanopyColumn Asset`, `House Asset`, `HouseNipa Asset`?**
  _High betweenness centrality (0.061) - this node is a cross-community bridge._

### Low-confidence Hints
_AMBIGUOUS edges — the extractor was unsure. Verify before acting on these._

- **What is the exact relationship between `sync.json + sync_snippet resync workflow` and `ping.txt (connectivity test, contains 'pong')`?**
  _Edge tagged AMBIGUOUS (relation: conceptually_related_to) - confidence is low._