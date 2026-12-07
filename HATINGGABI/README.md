# HATINGGABI — Km 47, 2:30 AM

A low-poly Filipino analog-horror game set at a provincial highway gas station (fictional brand **PETRO SIKAT**).
Roblox place: **GASOLINAHAN** (placeId 128144342912033), last saved as version 5.

## One manual step
Studio does not let plugins set the lighting technology. Open **Lighting → Technology** and set it to **Future**.
Everything else is already in the place.

## How to play
- **WASD** move · **Shift** sprint (stamina) · **F** flashlight · **E** interact (tap the prompt on mobile).
- In CCTV: **A / D** switch cameras, **Q** exit (on-screen buttons on mobile).
- In dialogue: **1 / 2** or tap a choice.
- Tasks (top right): check the 3 pumps, check the CCTV, check the restroom, turn on the radio, then wait for morning.
- The shift runs from 2:30 to 5:30 AM. One in-game minute = 8 real seconds, so about 24 minutes.

## Story stages (workspace attribute `HG_Stage`)
| Stage | Trigger | What it unlocks |
|---|---|---|
| 0 | start | ambience only |
| 1 | 2 tasks done, or 4 min | highway or coconut-tree figure, Santo Niño turns, footsteps, TV, radio |
| 2 | 4 tasks done, or 10 min | restroom knocking, tricycle lights, window shadow, ghost customer (not on CCTV), White Lady, lights surge |
| 3 | 16 min | the radio calls the player's name, then "behind you" |
| 4 | 5:30 AM | dawn ending |

## Debug
- Server, force an event: `workspace:SetAttribute("HG_ForceEvent", "RestroomKnock")`
  (also TVOn, RadioMessage, SantoNinoTurn, TricycleLights, LightsSurge, Footsteps, HighwayFigure, CoconutPerson, WindowShadow, WhiteLady, ForestFigure, GhostCustomer, BehindYou).
- Client only: `game.Players.LocalPlayer:SetAttribute("HG_TestEvent", "WhiteLady")`

## Folders
- `Blender/` — `GasStation.blend` and `Materials/HG_MaterialLibrary.blend`.
  - `ModelingScripts/` holds the bmesh builders; build with `blender -b --factory-startup -P ModelingScripts/build_all.py`.
  - `Textures/` holds the 512 px atlas.
  - `Exports/<Category>/HG_<Category>.glb` plus `manifest.json`.
- `Roblox/Modules` holds Config (all asset IDs), Util and HorrorLines (all story text).
- `Roblox/Scripts/Server`, `Scripts/Client` and `UI/` hold the game scripts. `Scripts/Tools` holds WorldBuilder and AssetImporter (edit-time).
- `Roblox/Sounds/gen_audio.py` and `Roblox/UI/gen_overlays.py` generate the original procedural audio and overlays. Every asset ID is in `Roblox/Assets/upload_log.json`.

## Re-syncing scripts after editing files
1. Serve the folder: `python -m http.server 8765 --bind 127.0.0.1 --directory HATINGGABI`
2. Run `Roblox/Scripts/Tools/sync_snippet.luau` in the Studio command bar. It applies the mapping in `Roblox/sync.json`.
