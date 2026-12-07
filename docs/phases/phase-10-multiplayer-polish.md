# Phase 10: Multiplayer and retention polish

| | |
|---|---|
| PDF phase | 4 (Multiplayer and retention polish) |
| Depends on | Phase 9 and the full-game playtest fixes |
| Unlocks | Phase 11 |
| Start command | "Start phase 10" |

## Goal
A group of four can start a session in under two minutes, solo players can find a group, and a player who drops can come back.

## Decisions in force
- **#3:** Matchmaking, no bots.
- **H:** A separate lobby place now, with reserved servers for runs.
- **D:** Text chat first, voice as a bonus.

## Steps

### 10.1 Lobby place (user creates it; Claude builds it)
- **User:** in Studio, create a second place in the same experience (*Asset Manager → Places → Add*), and name it "JATOT Lobby". Make it the experience's **start place**. Claude can't create places.
- Claude moves the lobby room from phase 2 into it, adds the JATOT logo, and adds a party board.
- The game place stops being the start place; players only reach it by teleport.

### 10.2 Parties and starting a run
- **Party:** invite friends (Roblox's own friend invite + a party code). The party leader presses **Start**.
- `TeleportService` with **reserved servers** (`ReserveServer` + `TeleportAsync` with `TeleportOptions`), passing the party's role picks as teleport data. The game place reads it and skips its own role select.
- Target: from opening the game to Scene 1 in **under 2 minutes** for a ready group of four.

### 10.3 Matchmaking for solo players and small groups
- A **"Find a group"** queue in the lobby, using `MemoryStoreService` (a sorted map or queue): fills groups of up to 4, preferring full groups, with a 60 s wait before starting with fewer.
- Players can choose "Play solo now" at any time.
- Use the `rbx-docs-search` skill for the current MemoryStore limits and patterns before building.

### 10.4 Reconnect and join-in-progress
- **Reconnect:** if a player in a run drops, their role and state are held for 3 minutes. On rejoin (the lobby sees they have an active run in a MemoryStore entry), they're teleported back to the same reserved server and get their role, secret card, found clues, and position back.
- **Join-in-progress** for non-party players: not allowed in runs (horror needs the group's shared history). A party member can still join late, in the prologue only, until Scene 4 starts.
- When a player's role is permanently empty (they left for good), the phase 5 unfilled-role rules take over: clues move, tools become pickups.

### 10.5 Checkpoint after the reveal
- If the whole group loses during survival, they can **restart from the title card** (skipping the prologue), offered on the lose screen.
- Save progress with `DataStoreService`: chapters completed, confrontation choices (from phase 9), cosmetics owned (phase 11). Use the session-locking pattern from the docs.

### 10.6 Chat and voice
- `TextChatService`: a role-coloured name tag in chat, a group channel, and the clue-share messages in a distinct style.
- Proximity voice: use the default spatial voice (works for eligible players). Text-only players keep the ping wheel and clue sharing.

### 10.7 Analytics
`party_start {size, time_to_start}`, `matchmade {size, wait}`, `reconnect {success}`, `checkpoint_restart`.

## Self-test (Claude runs these)
1. Studio multi-client tests: party → reserved server → roles carried over.
2. Drop a client mid-survival, then rejoin within 3 minutes: role, card, clues, position restored.
3. The matchmaking queue fills a group of 3 test clients and starts after the wait.
4. Checkpoint restart skips the prologue and resets survival.
5. DataStore saves and loads (Studio API access must be on: *Game Settings → Security → Enable Studio Access to API Services*, which the user turns on).
6. Network simulator (`rbx-network-simulator` skill): play at mobile-level latency; check the ride and the CCTV playback still sync.

## Done when (PDF Phase 4 acceptance)
- [ ] A group of four can start a session in under two minutes
- [ ] A player who drops can return
- [ ] Solo players can matchmake or play solo
- [ ] Progress saves

## User checks
- [ ] Create the lobby place and set it as the start place
- [ ] Turn on Studio access to API services (for DataStore testing)
- [ ] **Test with friends on real devices, including at least one phone**, since Studio can't fully test teleports between places
