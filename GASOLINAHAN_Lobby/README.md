# GASOLINAHAN Lobby

A separate lobby **place** for GASOLINAHAN. Players gather at a dark roadside, one kilometre before the station
(KM 46). They form groups of 1 to 4 at the registration terminals, and each group goes to its **own reserved
server** of the existing gas station place.

The gas station place (placeId 128144342912033) is not changed. Its `RoleService` already runs reserved servers
from teleport data in this format:

```
{ jatot = 1, accessCode, leader = userId, roles = { [userIdString] = "Cashier"|"Pumper"|"Rider"|"Guard" }, cosmetics, partyStartedAt }
```

On a reserved server it waits up to 20 s for the whole group, then starts the normal run. The lobby only sends
that data.

## How it fits together

```
Player joins ──► Lobby place (public server, many players)
                  │  walk to a terminal, press E: create or join (max 4)
                  │  the leader presses Start: 5 s countdown, then the loading screen
                  ▼
   TeleportService:ReserveServer(gas station) ──► Group A's session  (reserved server A)
   (one fresh reserved server per group)      ──► Group B's session  (reserved server B)
                                              ──► Group C's session  (reserved server C)
```

## Folders

| Path | What |
|---|---|
| `Blender/lobby_assets.py` | 22 low-poly models built with the station's builder (`HATINGGABI/Blender/ModelingScripts/hg_lib.py`, read-only) and its texture atlas |
| `Blender/build_lobby.py` | Builds them, saves `Lobby.blend`, exports `Exports/LB_Lobby.glb` + `manifest.json`, renders `Previews/` |
| `Roblox/Shared/LobbyConfig.luau` | Settings: gameplay place ID, group size, countdown, roles, text |
| `Roblox/Server/GroupRegistry.luau` | Pure group logic (unit-tested) |
| `Roblox/Server/SessionTeleporter.luau` | Reserved servers, teleport data, retries, rejoin |
| `Roblox/Server/TerminalDisplay.luau` | Writes the CRT screens, wires the terminal prompts |
| `Roblox/Server/MatchmakingService.server.luau` | The server-authoritative service and remotes |
| `Roblox/Client/LobbyClient.client.luau` | Group board, countdown, loading screen, rejoin button |
| `Roblox/Client/LobbyAtmosphere.client.luau` | Light flicker, random distant sounds, the watcher |
| `Roblox/Tools/LobbyAssetImporter.luau` | Turns the inserted GLB into clean models (edit-time) |
| `Roblox/Tools/LobbyBuilder.luau` | Builds the map, lighting, audio, terminals (edit-time) |
| `Roblox/sync.json` | File → Studio path map for the lobby place |
| `Bridge/LobbyRedirect.server.luau` | **Optional**, for the gas station place, only with approval (see below) |

Every script refuses to run in the gas station place.

## Setup (Studio)

1. **Create the lobby place** (Claude can't create places): in Studio with GASOLINAHAN open, go to
   *View → Asset Manager → Places*, right-click → *Add New Place*. Name it **GASOLINAHAN Lobby** and open it.
2. Rebuild the models if you changed them:
   `"C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" -b --factory-startup -P GASOLINAHAN_Lobby/Blender/build_lobby.py`
3. Upload `Blender/Exports/LB_Lobby.glb` as a Model asset (Open Cloud, or *Import 3D* in Studio), insert it, then run
   `require(game.ServerStorage.LobbyTools.LobbyAssetImporter).process(<inserted model>, game.ServerStorage.LobbyTools.Manifest.Value)`.
4. Sync the scripts (see *Syncing scripts again* below), and run
   `require(game.ServerStorage.LobbyTools.LobbyBuilder).build()`.
5. *Game Settings → Security*: turn on **Allow HTTP Requests** only while syncing. Teleports need no setting
   inside one experience.
6. *Lighting → Technology → Future* (plugins can't set it).
7. Lobby server size: 24–32 players is fine (8 terminals × 4).
8. Publish the lobby place.

### The start place

Roblox always starts players in the experience's start place, and that is the gas station place. It can't be
changed. Two options:

- **A (chosen 2026-12-07, script added to the gas station place, inactive until the ID is set):** add `Bridge/LobbyRedirect.server.luau` to the gas station place as a **new** script.
  It only acts on public servers, outside Studio, after you fill in the lobby place ID. It moves joining players to
  the lobby and leaves anyone with a live run alone. It edits no existing script, and reserved run servers ignore it.
  At the end of a run, the existing code sends players to a public gas station server, which then forwards them
  to the lobby.
- **B:** change nothing in the gas station place. Players reach the lobby only through a link or a teleport. The
  existing in-place lobby room keeps working as before.

## Testing

| Test | How | Notes |
|---|---|---|
| Group rules | Registry unit test (27 checks: create, join, full, double membership, leave, leader handover, empty groups, locks, 8 groups at once) | Passes |
| Spawning, terminals, UI | Studio Play in the lobby place | |
| 2–4 players, leader leaving | *Test → Clients and Servers*, 2–4 players | Leader leaves → the oldest member leads; during the countdown it cancels |
| Start in Studio | Start → countdown → loading → "Studio can't teleport" → group back to open | This is the teleport-failure recovery path |
| Real teleports, groups in separate sessions | Publish both places, play with friends | Studio can't teleport between places |
| Gas station intact | Open the gas station place and play solo as before | No gas station files changed |

## Current state (2026-12-08)

| Item | Value |
|---|---|
| Lobby place | **GASOLINAHAN Lobby**, placeId **71683160273380**, same experience (universe 10781857627) |
| Gas station place | 128144342912033 (start place). New script `ServerScriptService.LobbyBridge.LobbyRedirect` with `LOBBY_PLACE_ID = 71683160273380` |
| Uploaded models | Model asset **93437774106464** ("GASOLINAHAN Lobby Props", from `LB_Lobby.glb`). Imported into `ServerStorage.LobbyAssets` (22 models), so re-inserting isn't needed |
| Blender manifest | Also stored in the lobby place as `ServerStorage.LobbyTools.Manifest`, so rebuilds work offline |
| Tested in Studio | Spawn, all request errors, create/leave/create-at-terminal, terminal **E** prompt, CRT screen text, countdown, loading screen, Studio teleport failure → group back to open. No console errors. Group logic: 27 unit checks |
| Not yet tested | Real teleports and separate sessions (needs both places published), and 2–4 real players |

### Syncing scripts again
Studio's Assistant only allows HTTP to `127.0.0.1:8765`. If port 8765 is free, serve this folder on it:
`python -m http.server 8765 --bind 127.0.0.1 --directory GASOLINAHAN_Lobby`, then turn on HttpEnabled, apply `Roblox/sync.json`,
and turn HttpEnabled off again. If the HATINGGABI sync server is already on 8765, a temporary junction
`HATINGGABI\_lobby_sync_tmp` → `GASOLINAHAN_Lobby` works. Remove it afterwards with `cmd /c rmdir` (this removes only the link).
