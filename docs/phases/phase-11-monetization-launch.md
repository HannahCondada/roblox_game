# Phase 11: Monetization and launch prep

| | |
|---|---|
| PDF phase | 5 (Monetization and launch) |
| Depends on | Phase 10 |
| Unlocks | Launch (the user decides when) |
| Start command | "Start phase 11" |

## Goal
A business model that fits Roblox without hurting the horror, plus everything needed to release. **The prologue and core story stay fully playable for free.**

## Decisions in force (from the PDF)
- **Candidate model:** free prologue, paid chapters or an episodic pass. On Roblox this means **game passes** (one-time) and possibly **private servers**.
- **Friend Pass:** one player buys, up to three friends join free.
- **Cosmetics:** uniforms, name tags, caps, helmets, phone cases, flashlight skins.
- **Never sell:** revives, safety, scare removal, or anything pay-to-win.
- **Recommended for the first release:** Chapter 1 stays **free** (it's the "core story" the PDF says must be free). Launch with **cosmetics + a Supporter pack** only. Paid chapters start with Chapter 2. The chapter-pass code is built now so it's ready.

## Steps

### 11.1 Cosmetics
- `Modules/Cosmetics.luau`: a catalogue (id, slot, name, price type, asset).
- Slots: uniform colour, name tag style, cap, helmet (worn in the lobby and the ride, removed at work, which is a nice touch since Miguel has none), phone case (seen on the phase 4 phone UI), flashlight skin (Guard).
- Lobby **locker** to preview and equip. Equipped items sync into the run through teleport data.
- Art through the existing Blender pipeline. Claude makes 2–3 items per slot to start.
- **Automatic check:** a test asserts that no cosmetic changes any gameplay value (speed, light range, stealth, hitbox size).

### 11.2 Passes and products (code side)
- `Scripts/Server/Monetization.server.luau`: `MarketplaceService` ownership checks with caching, `PromptGamePassPurchase`, and `ProcessReceipt` for any developer products (with the idempotent receipt pattern and DataStore record).
- **Chapter pass** (for Chapter 2+): gates chapter selection in the lobby.
- **Friend Pass:** if the party leader owns it, the reserved server lets the party into paid chapters. Ownership is checked on the leader at teleport time.
- **Supporter pack:** a game pass with a cosmetic bundle and a name-tag badge.
- Pass ids go in `Config.Passes`. Claude uses placeholder ids until the user creates the passes.

### 11.3 Launch readiness
- **Performance pass on low-end mobile** (`rbx-perf-profiling`, `rbx-scene-analysis`): frame rate in the store during survival, memory use, instance counts. Fix the worst offenders.
- **Device check** of every UI with the Device Simulator (`rbx-device-simulator-lua`).
- **Remove debug:** `Config.J.DEBUG = false`, no debug attributes exposed, no `print` spam.
- **Security pass:** every RemoteEvent handler validates its input on the server (role, distance, cooldown); nothing trusts the client.
- **Launch checklist** in `docs/launch-checklist.md`: thumbnails and icon (Claude makes drafts from in-game screenshots), the description in Taglish and English, genre and tags, the maturity questionnaire is up to date, server size = 4, and a known-issues list.
- **Store text drafts** (title, description, pass descriptions) for the user to approve.

### 11.4 Analytics
Economy events for purchases (AnalyticsService economy events per the `rbx-instrument-analytics` skill).

## Self-test (Claude runs these)
1. Purchases in Studio test mode (game passes and products) grant the right thing, and ownership persists across a rejoin.
2. A **no-purchase run** from the lobby to Chapter 1's credits works with nothing locked.
3. The cosmetics test passes (no gameplay effect).
4. The Friend Pass lets a non-owner into a gated chapter when the leader owns it.
5. Performance numbers are recorded before and after.

## Done when (PDF Phase 5 acceptance)
- [ ] The prologue and core story are fully playable without payment
- [ ] Cosmetics, the Supporter pack, and (ready, gated) the chapter pass and Friend Pass work
- [ ] Nothing pay-to-win
- [ ] Launch checklist complete except the user's items

## User checks (Claude can't do these)
- [ ] **Create the game passes on the Creator Dashboard and set prices.** Claude gives the exact list, names, and descriptions, then swaps in the real ids.
- [ ] Approve thumbnails, icon, and store text
- [ ] Recheck the maturity questionnaire
- [ ] **Decide when to make the experience public.** Claude never publishes.

## After launch
Each new chapter (PDF Phase 6) gets its own phase file, planned when you're ready, starting from the PDF's Parked list: the redemption path through Miguel's old messages, the larger threat Miguel keeps out, the set-table "next time" motif, and the cut commute events as ambient scares.
