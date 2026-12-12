# JATOT: art direction and redesign plan (spec sections 9 and 10)

Written 2026-12-11 from the user's spec (sections 9, 10 and H) and their 8 reference images.
**Main rule from the user:** the place is *not* abandoned. It is a real old Filipino provincial
station still open at 2 AM. The lights are on, the store still sells snacks and the pumps work,
but the surroundings feel wrong.

## 1. What is there now (checked in Studio, 2026-12-11)

| Area | Current state | Gap against the spec |
|---|---|---|
| Fuel panel (`PumpClient`) | A plain dark box with 3 flat grade buttons (Gotham font) and an orange text readout and 4 px bar under the crosshair | Looks like a generic Roblox UI. No gauge, target, patience, earnings or result screen |
| Fuel mechanics (`PumpStation`) | The customer asks for a **peso amount** (₱100/150/200). Pumping runs **automatically** to exactly that amount | No requested litres, tank capacity, overfill/underfill, coins, rewards or penalties. **The UI in section 9B/9D needs these first** |
| Patience (`CustomerDirector`) | A hidden server timer (150 s with a Pumper, 45 s without) | Not sent to clients, so nothing can show it yet |
| Store (`Workspace.ConvenienceStore`) | A Blender mesh shell (`Store`) with glass and sign, a rusty awning, tiled floor, 2 stocked shelves, 3 wall shelves, 3 coolers, a freezer, a counter and register, a CCTV TV/monitor, a radio, a clock, a fan and 6 fluorescent fixtures. The door and props have interactions | Clean modern 7-Eleven feel: cream walls, white tiles, flat grey shelf ends. A "Coca-Kola" panel on the counter is too close to a real brand |
| Canopy and forecourt | A teal/brown canopy with white columns and red bands; 2 pump stations on one island | Reads as a modern Western station: too clean and too saturated |
| Lighting | Day in Edit mode. `AtmosphereSystem` sets night at runtime | It needs checking at 2 AM in Play mode before any lighting change |

## 2. Reading the references

| # | Image | What we take from it | What we leave out |
|---|---|---|---|
| 1 | Night station, green fog | The colour mood: sickly green fluorescent against oxidized red pumps, wet cracked concrete, fog | Abandonment: weeds everywhere, broken windows, an empty lot |
| 2 | Rusted control panel | The **UI material**: riveted plate, round analog gauges with amber glass, brass name plates, chunky push buttons | Nothing; this is the main reference for the fuel interface |
| 3 | 1970s PH Shell, black and white | Attendants in uniform, a boxy pump with a two-window price face, "NO SMOKING" boards, a flat canopy | The Shell name and logo |
| 4 | Sari-sari window, Coca-Cola wall | Mesh-grid window, hanging sachet strips, candy jars, white-painted wood, a red lower wall with a hand-painted ad | Real brand logos (we use invented hand-painted brands) |
| 5 | EASTERN Gasolinahang-Bayan | A **rounded box canopy** with a sunburst fascia, a jeepney and tricycle, a green rolling shutter, a "KEROSENE / UNLEADED" side booth, a painted island circle | The Eastern name and logo |
| 6 | Warehouse with GI sheets | Faded green corrugated walls, a rust-streaked GI roof, a steel gate, power lines across the frame, a wet road | |
| 7 | Sari-sari with tindera | Wood-grid shelves behind chicken wire, a red-framed "bintana" for paying, gallon jars, tarpaulin and paper posters on a turquoise base | Real cigarette and liquor ads |
| 8 | Price board and kerosene pump | A **flip-number price board** (navy number tiles on a dirty white board, coloured grade names), bunting flags, a bottle being filled at the pump | The "USA 88" brand |

The Filipino identity comes from: GI roofing, painted concrete with a coloured lower band, mesh
sari-sari windows, hand-painted signs (Tagalog first, English second), tarpaulin ads, bunting,
fluorescent tubes, jeepneys/tricycles/motorbikes, and power lines with tangled drops.

## 3. The palette (one set of values for UI and world)

| Token | RGB | UI use | World use |
|---|---|---|---|
| Charcoal | 22, 22, 20 | Panel base | Shadows, tyre marks |
| Soot | 38, 36, 33 | Raised plate, bar track | Grime, drain channels |
| Concrete | 118, 116, 108 | Dividers, unlit text | Walls, slab |
| Aged cream | 214, 204, 178 | Main text | Upper walls, signboards |
| Mustard | 201, 156, 52 | Labels, target line | Kerb paint, price-board frame, pump trim |
| Oxide red | 142, 46, 36 | Danger, overfill zone | Lower wall band, pump housings |
| Petrol blue | 44, 70, 92 | Neutral info | Price tiles, uniforms, roll-up shutter |
| Rust | 112, 62, 34 | Worn edges | GI roofing, beams |
| Fluoro green | 150, 196, 150 | "OK" and lamp glow (sparingly) | Fluorescent light colour |
| Amber glass | 232, 160, 60 | Gauge face glow, needle | Old pump displays, sodium lamps |

The grade colours are kept but muted to match: Unleaded green (70, 120, 78), Premium red (150, 52, 40), Regular silver (170, 168, 160).

## 4. The UI system ("Terminal" style)

One shared client module, `ReplicatedStorage.Modules.JUI`, used by every new interface so that
they cannot drift apart.

- **Panel:** a charcoal plate, a 1 px soot inner stroke, 4 small rivet dots in the corners and a faint grime texture overlay (the existing `UI/gen_overlays.py` makes this). Corners 2 px, never round.
- **Type:** `Oswald` (condensed, industrial) for headers and plate labels; `RobotoMono` for every number (litres, pesos, coins); `SpecialElite` (typewriter) only for the printed transaction slip. Tagalog line first, English in brackets, as the game already does.
- **Gauges:** a round analog dial with amber glass, tick marks and a needle for litres dispensed; a vertical "sight glass" tank bar beside it with a mustard **target line** and an oxide-red hatched **overfill zone**.
- **Bars:** square-ended, set into the plate, with tick marks every 10 %.
- **Motion:** panels slide in 12 px and fade over 0.25 s (Quad Out) and leave in 0.18 s. Numbers roll like a mechanical counter. Glitch effect: a 1–2 frame horizontal offset with a scanline flash, **at most once every 6–10 s and only when something is wrong**. No screen shake and no continuous flashing.
- **Patience:** a bar that goes neutral green → faded yellow → deep orange → muted red. Below 15 % it pulses slowly (1.2 s) and the dial glass flickers.
- **Scaling:** built with `UIScale` from viewport height (reference 1080 p, clamped 0.7–1.25) and anchored to the lower centre. It leaves the crosshair and the pump in view and has been checked at 16:9, 4:3 and phone landscape.
- **Integration:** it reuses the existing `PumpUI` ScreenGui and the `Fuel` remote. No second UI system.

Screens:
1. **Grade selector**: 3 brass-plate push buttons on a riveted panel, with a price in flip tiles.
2. **Fuelling HUD**: requested grade and litres, the dial (dispensed), the sight glass (tank capacity, target, overfill), a FULL lamp, the patience bar and estimated ₱/coins.
3. **Transaction slip**: a dot-matrix receipt printed out of a terminal slot. It shows requested vs dispensed, grade, satisfaction, over/under, base, deductions and total. *Perfect*: a green "SALAMAT" stamp. *Underfill*: a mustard "KULANG" stamp. *Overfill*: a red "SOBRA" stamp, a short glitch and a negative line. *Impatient*: an "UMALIS" stamp with the slip torn off.

## 5. World redesign rules

- **Preserve:** every store model, its position, every interaction attribute, tag and script stays. Changes are made **on top**: material and colour changes on existing parts, plus new decoration models in a new `Workspace.ConvenienceStore.Retrofit` folder that can be removed in one step. The `Store` mesh is the only place where a new texture would replace an old one, and the old mesh is backed up in `ServerStorage` first.
- **Operating, not abandoned:** fluorescents on (one tube flickers), coolers lit and stocked, price board current, swept forecourt with oil stains instead of weeds, a radio playing quietly.
- **The wrongness is small:** a light that goes out only when you look away, a poster that changes, a tarp ad with a face scratched off, a rider who is still sitting there after the bike has gone, a puddle that reflects a light that isn't there. This plugs into the existing `HorrorDirector`; it does not replace it.
- **Branding:** the JATOT name and logo stay. Every other brand is invented and hand-painted (for example "Kola Tropa", "Sardinas Bituin", a "Lakas 3-in-1" coffee sachet). This replaces the "Coca-Kola" panel.
- **Assets:** made with the existing Blender pipeline (`Blender/ModelingScripts/hg_*.py` → `Exports` → `AssetImporter`). Each prop stays under ~2k triangles and uses the shared `HG_Atlas` texture and SurfaceAppearance where it helps.

## 6. Proposed phases (one at a time; stop and report after each)

| Phase | Content | Depends on |
|---|---|---|
| **R1: UI kit and restyle** | The `JUI` module (palette, fonts, panel, bar, dial, slip, motion, scaling). The grade selector and current readout are restyled. **The game rules don't change.** | none |
| **R2: Fuel rules** | Requested litres, bike tank capacity, the player holds the trigger (so overfill and underfill become possible), patience sent to clients, reward and penalty calculation, coins. **Needs the user's rules (§7)** | the user's answers |
| **R3: Fuelling HUD, patience and transaction slip** | Screens 2 and 3 in full, with warnings and customer lines that change with patience | R1, R2 |
| **R4: Store exterior** | Two-tone painted wall (cream over oxide red), a GI-sheet awning in place of the plain one (same position), hand-painted signboards, a tarpaulin ad, a sari-sari mesh window next to the door, bunting, plastic stools, an ice-cooler box, a drain gutter | none |
| **R5: Store interior and lighting** | Grimy wall bands, worn terrazzo or vinyl in place of the white tiles (material only), wood-grid shelf ends, hanging sachet strips, candy jars on the counter, a flickering tube, cooler glow | R4 |
| **R6: Forecourt** | A rounded box canopy fascia (like ref 5) in JATOT colours that keeps its structure; pump housings re-skinned to oxide red with an amber two-window face; a flip-tile price board on a yellow post (ref 8); a painted island circle; oil stains | none |
| **R7: Surroundings and horror details** | Power poles with tangled drops, a kerosene side booth, a parked jeepney or tricycle, fog and night colour grade at 2 AM, and the small "wrong" details listed above | R4–R6 |

R1, R4 and R6 don't depend on each other and could run in parallel sessions.

## 7. Fuel rules: the user's answers (2026-12-11)

| # | Question | User's answer |
|---|---|---|
| 1 | Litres or pesos | **Pesos** ("₱100 lang"). The HUD shows the litre equivalent too |
| 2 | Pumping | **Manual**, so it feels hands-on |
| 3 | Tank capacity | **Shown** on the HUD |
| 4 | Currency, rewards and penalties | **Philippine pesos. No penalties for now.** But overfilling must show **fuel spilling out of the tank and the customer getting angry** at the player |
| 5 | Tolerance for "perfect" | **Yes** |

### R2 spec, built from those answers (my defaults; marked ⚙ where the user can change them)

- **Request:** pesos as now (₱100/150/200; ⚙ some riders say "Pa-full tank"). The litre target is `pesos / grade price`.
- **Bike tank:** every bike has a capacity (⚙ 4–12 L by model) and **arrives part-full** (⚙ 15–45 %). The empty space left in the tank is what makes overflow possible.
- **Manual pumping:** while the nozzle is in, the Pumper **holds** the action (mouse button, a touch button on the HUD, or gamepad RT) to squeeze the trigger. The flow ramps up over 0.4 s while held and the meter only runs while the action is held. Releasing stops the flow. "Tapos na" (a tap, or E) ends the fill. The server times the flow, so a player can't fake the amount.
- **Grading** (⚙ tolerance ±2 % of the request):
  - *Perfect:* within ±2 %.
  - *Kulang (underfill):* below −2 %.
  - *Sobra (overfill):* above +2 % of the request.
  - *Umapaw (overflow):* the tank itself is full. Fuel **spills**: a particle stream from the filler neck, a puddle decal under the bike, a splash sound. The rider gets angry: a line ("Hoy! Umaapaw na!"), an angry gesture, and they leave sooner.
- **Money (pesos, no penalties):** the customer pays what was dispensed, up to the amount requested. An overfill is not charged (a "LIBRE" line on the slip). A perfect fill earns a **tip** (⚙ ₱5–20). Takings add up per player in the attribute `J_ShiftPesos` and show on the slip and the HUD. Nothing is deducted yet, but the slip already has a "Bawas" (deductions) line, set to ₱0, so penalties can be added later.
- **Patience:** the server sends a 0–1 value to clients through the pump attribute `CustomerPatience`, so the HUD can show it. The timers themselves stay the same.
- **Anger without a penalty:** overfill or overflow sets the rider's mood to angry (shown in their lines and stamp). Section 9D's "impatient" treatment applies when patience runs out.

### R2 status (built 2026-12-11, not playtested)

- Tunables: `PumpStation.CFG` (FLOW_LPS 0.32, FLOW_RAMP 0.35, TOLERANCE 0.02, TIP 5–20); `CustomerProfiles` (`bikes` 4/5.5/10/12 L, `startLevel` 15–45 %, `fullTankChance` 0.2, the new lines).
- The squeeze is the `PumpContext` InputContext, made by PumpClient: left mouse, gamepad RT, or the touch button PUMPIGA. "Done" is the tank prompt (E / X), which grades the fill.
- The result goes to the Pumper as `"result"` on the Fuel remote (all slip fields) and to listeners as `FuelGraded` on `J_Forecourt`. Takings are in player attribute `J_ShiftPesos`, reset when a shift starts.
- Spill sound is a slowed `tv_static_loop` stand-in. A real pouring sound needs generating and an upload (the user's OK).

### R3 status (built 2026-12-12, not playtested)

- **Blender:** not needed. R3 is screen UI only; every piece is drawn by JUI. Blender work starts with R4.
- **Waiting tickets** (top right, one per pump with a customer waiting): grade and request, the rider's mood, the
  patience bar (pulses below 15 %) and the rider's last line. Hidden for the pump the player is fuelling.
- **Fuelling HUD** (`FuelHUD`, bottom centre, replaces the R2 readout): dial for litres pumped (mustard target index,
  oxide arc past +2 %), tank sight glass (`JUI.sightGlass`: level, grey start line, mustard target line, hatched
  overfill zone), PUNO/FULL lamp, flow lamp, peso and litre counters, request and bike, estimated pay and shift total,
  patience bar and mood, the rider's lines, and warnings (umaapaw, sobra, malapit nang umapaw, sakto, malapit na,
  naiinip). Below 15 % patience the dial glass flickers. Glitches only while something is wrong, once per 6–10 s.
- **Transaction slip** (right): prints on `"result"` with stamps SALAMAT / KULANG / SOBRA / UMAPAW (SOBRA and UMAPAW
  glitch; an overfill prints a negative "LIBRE" line). When a waiting customer gives up, the server sends `"left"`
  and the slip prints UMALIS and is torn off.
- **Server:** the pump publishes `WaitFuel`, `WaitPesos`, `WaitFull`, `WaitBike`, `CustomerMood`, `CustomerLine`,
  `CustomerLineAt` while a bike is parked. Riders say a `hurry` line at 50 % patience and an `annoyed` line at 20 %
  (`CustomerProfiles`). `PumpStation:customerLeftImpatient` sends `"left"` and fires `CustomerImpatient`.
  The result now carries the rider's `mood`. Patience timers are unchanged (they still pause while being served).

### R4 status (built 2026-12-12, not playtested)

- **Blender:** 10 props modelled in the store's own frame in `HATINGGABI/Blender/Retrofit/retrofit_assets.py`
  (build: `build_retrofit.py`, about 4.8k tris in all). Uploaded once as asset **99063933110408** ("JATOT R4 Store
  Retrofit"). `RetrofitImporter` turns it into templates in `ServerStorage.JATOT_Retrofit` (the manifest is kept in
  `ServerStorage.HG_Tools.RetrofitManifest`, so the import can run again without the local server).
- **Props:** GI-sheet awning (rust and grey sheets, mustard fascia, gutter, downpipe), sari-sari window on the east
  pillar (red frame, chicken wire, jars and sachets, ledge, sign), Kola Tropa board (west wall), hanging no-smoking plate,
  LOAD/YELO/KAPE/PAN pillar sign, Lakas 3-in-1 Kape tarp (east skin), bunting, plastic stools, ice cooler, drain gutter.
- **Paint:** cream over an oxide-red band with a mustard pinstripe and a soot skirting, as thin skin parts on the front,
  west and back walls. EastWallSkin is only recoloured (old colours in attribute `R4_OrigColor`). All lettering is
  SurfaceGui text, so R7 can change it.
- **Replaced / moved:** `RustyAwning` is in `ServerStorage.R4_Backup`. The missing-person poster
  (`Decorations.PaperSign`, `Line=MissingPoster`) was under the new sari-sari window: it is now on the outside of the
  front window glass, still `Interact=Read` (old pivot in `R4_OrigPivot`). The WarningSign paper is untouched.
- **Tool:** `ServerStorage.HG_Tools.RetrofitBuilder` — `.build()` rebuilds `Workspace.ConvenienceStore.Retrofit`,
  `.remove()` undoes all of the above.

### R5 status (built 2026-12-12, not playtested by the user)

- **2 AM check first:** in this place the night is set on the client by `StarterPlayerScripts.ShiftHUD`
  (ClockTime 0.5, dark blue ambient) as soon as the player is at the station. `ShiftManager` and `HorrorDirector`
  are disabled in JATOT mode. Before R5 the white tiles were the brightest thing in the room and the cooler glow barely showed.
- **Blender:** 4 props in their own frames in `HATINGGABI/Blender/Retrofit/interior_assets.py` (build:
  `build_interior.py`, about 3.1k tris in all, none over 1.3k). Uploaded once as asset **99876394097583** ("JATOT R5 Store
  Interior"). `RetrofitImporter.process(model, manifest, "Interior")` makes the templates in `ServerStorage.JATOT_Interior`
  (the manifest is kept in `ServerStorage.HG_Tools.InteriorManifest`).
- **Props:** wood-grid shelf ends with chicken wire, sachet strips and a price card, on both ends of the 2 gondolas
  (`ShelfEndWide`) and the 3 wall shelves (`ShelfEndNarrow`). Each end sits just outside the furthest stock item on that
  end. A sachet line over the cashier counter, hung from the ceiling, and 2 pairs of candy jars on the counter top.
- **Paint and floor:** dusty green wall band up to the window line with a mustard stripe and a soot skirting, grime under
  the ceiling (thin skins on all 4 inner walls, door gaps left open). The 672 floor tiles became a worn oxide-red and cream
  vinyl checker, scuffed along the walkways, with some stained tiles. The grout is darker. This is a colour and material change only, and the old
  values are in `R5_OrigColor` / `R5_OrigMaterial`.
- **Coca-Kola:** covered (not changed) by a hand-painted **Kola Tropa** panel 1 cm in front of `CashierCounter...SodaSign`.
- **Lights:** the 3 cooler glow strips are recoloured slightly greener, with a soft PointLight behind each cooler's glass, and
  there's a faint light in the freezer. One tube (back-west, over the coolers) flickers: a `J_FlickerTube` holder with its own light
  (also tagged `HG_StoreLight`, so the switch turns it off). `StarterPlayerScripts.InteriorFXClient` stutters it every 4–11 s
  with a short buzz, only while `StoreLightsOn`. With `HG_ReduceFlashing` the tube just stays dim instead of blinking.
- **Tool:** `ServerStorage.HG_Tools.InteriorBuilder` — `.build()` / `.remove()`. `RetrofitBuilder.build()` / `.remove()`
  call it too, so one call still covers R4 and R5.

### R6 status (built 2026-12-12, not playtested by the user)

- **Blender:** 5 props in their own frames in `HATINGGABI/Blender/Retrofit/forecourt_assets.py` (build:
  `build_forecourt.py`, 1,266 tris in all, none over 610). Uploaded once as asset **84552669837491** ("JATOT R6 Forecourt").
  `RetrofitImporter.process(model, manifest, "Forecourt")` makes the templates in `ServerStorage.JATOT_Forecourt`
  (the manifest is kept in `ServerStorage.HG_Tools.ForecourtManifest`).
- **Canopy:** a rounded box fascia (like ref 5) wraps the old canopy edge without touching it: oxide-red bottom band, cream
  face, mustard lip, and a half sunburst in the middle of the front and back. The lettering is SurfaceGui: JATOT
  GASOLINAHAN and BUKAS 24 ORAS on the front, SALAMAT PO! BALIK KAYO on the back, a slogan on both short sides. The teal glow
  panels under the roof and the 6 canopy spotlights are now fluorescent white-green. 6 warm fascia lamps light the band at
  night. The JATOT roof sign is raised 1.5 studs, because the lip covered its letters, and it has soot post extensions. Two hanging
  boards over the island ends say BAWAL MANIGARILYO and PATAYIN ANG MAKINA.
- **Pumps:** colour only. Oxide-red body with a light grime texture, cream header with oxide JATOT lettering, mustard stripe,
  soot kick and bezel, charcoal base. A chrome two-window face (`PumpFace`) is fitted over each Screen. Behind the amber glass, the
  `Display` SurfaceGui has a new layout: the top window shows BOMBA n, the state and the order; the lower windows show HALAGA ₱
  (`Peso`) and LITRO (`Litre`). The old `Meter` label is hidden, not deleted. `PumpStation` fills `Peso`/`Litre` wherever it
  updates the meter (they're optional, so a plain screen still works).
- **Island:** a painted mustard ring with an oxide pinstripe around the island, worn through in a few places; oil stains under the
  parked bikes and by the pump bases (the old flat rectangles are hidden); mustard bollards and kerb paint; petrol-blue
  attendant stand.
- **Price board:** a flip-tile board on mustard posts at the lot's front edge (-27, -86), angled toward the west entrance: PRESYO
  NGAYON, the grade names and navy number tiles. The prices are read from `FuelTypes` at build time, so if the prices change, run
  build() again. A small lamp under its GI cap lights it at night. All new lights are tagged `HG_CanopyLight`, so the station
  switch turns them off.
- **Checked:** daytime and 2 AM (ShiftHUD lighting) screenshots, and remove() → build() restores and rebuilds every value
  (67 `R6_Orig*` attributes). `PumpStation` compiles. A live fill in Play mode hasn't been tested.
- **Tool:** `ServerStorage.HG_Tools.ForecourtRetrofit` — `.build()` / `.remove()`; everything new is in
  `Workspace.GasStation.R6_Forecourt`. If `ForecourtBuilder.build()` rebuilds the pumps, run `ForecourtRetrofit.build()` again.

### R7 status (built 2026-12-12, not playtested by the user)

- **The user's choices:** the wrong details run in a new client script (`WrongnessClient`), not `HorrorDirector`; the
  fog and grade go in `ShiftHUD`; both a jeepney and a tricycle; new sounds generated and uploaded.
- **Blender:** 5 props in their own frames in `HATINGGABI/Blender/Retrofit/surroundings_assets.py` (build:
  `build_surroundings.py`, 4,234 tris in all, the biggest mesh is the jeepney at 1,458). Uploaded once as asset
  **98295509615320** ("JATOT R7 Surroundings"). Templates are in `ServerStorage.JATOT_Surroundings` (manifest kept in
  `ServerStorage.HG_Tools.SurroundingsManifest`).
- **Props:** a parked jeepney on the west side (chrome hood with two horse silhouettes, cream body with stripes,
  route board BAYAN · PALENGKE · SAN ISIDRO, "Mahal ko si Inay" on the sides); a new tricycle by the store's west corner
  (SAN ISIDRO TODA · 27). The rough HATINGGABI tricycle is in `ServerStorage.R7_Backup`, and its `Interact` attribute
  moved to the new one, so "Suriin" still works. A kerosene booth on the east edge (GAAS · KEROSENE, SARADO NA PO, a lit
  tube on the station switch, a drum with a hand pump). A pista tarp on bamboo poles near the east entrance, with the
  kapitan's face scratched off. Three service poles (west entrance, east entrance, store's east corner), each with
  kWh meters and a tangle of coiled drop wire; BAWAL UMIHI DITO is painted on the store pole.
- **Wires:** 17 Beams: road poles → entrance poles → store pole (two spans over the forecourt), 5 tangled drops from
  the store pole to the store roof, 2 from the east pole to the booth.
- **Sounds** (`HATINGGABI/Roblox/Sounds/gen_audio_r7.py`, all approved): `transformer_hum_loop` 92964815366120
  (road transformer and store pole), `fuel_pour_loop` 119227721309554 (now the overflow sound in `Rider:spill`, in
  place of the slowed static), `tuko_call` 77606194588621, `dog_howl_distant` 91251959256619, `water_drip`
  74140923360591.
- **2 AM grade** (`ShiftHUD`): low, faintly green fog and a muted green tint on `AnalogGrade`. "Dread" = 0 before
  prologue scene 3, 1 from scene 3, and 1 + `J_Threat` in the lockdown (max 4). Each step adds a little fog and green
  and takes away a little colour, over 12 s. LobbyZone still removes Atmosphere and AnalogGrade in the lobby.
- **Wrong details** (`StarterPlayerScripts.WrongnessClient`, all local): one at a time, none at dread 0, then every
  110–170 s at dread 1 down to 45–80 s at dread 4, never in the first 60 s at the station.
  - *light:* a `J_WrongLight` (restroom outside lamp, sari-sari bulb, house window, the two entrance streetlights) goes
    out while off screen, stays out until looked at for 2 s, and comes back the next time you look away.
  - *poster:* the missing-person poster shows the player's own headshot and name ("HULING KITA: DITO, 2:00 AM") while
    unseen, and goes back once it has been seen.
  - *puddle:* a `J_WrongPuddle` out in the open reflects a warm lamp that isn't there, and drips.
  - *rider (dread 2+):* when a parked customer's bike leaves, the rider can stay sitting in the air at that spot.
    They vanish once seen and looked away from, or fade out if the player walks within 9 studs.
  - *tuko:* a gecko calls from the trees every 60–140 s (normal night life). From dread 3, some calls come from inside
    the store. *howl:* a distant dog may howl when the threat goes up.
  - `HG_ReduceFlashing`: lights fade back on instead of snapping. Debug (`Config.J.DEBUG`): set workspace
    `J_Wrong` = `light` / `poster` / `puddle` / `rider` / `tuko` / `tuko_inside` / `howl`.
- **Checked in Play mode** (with run attributes set by hand, not a real run): grade at dread 3; light out → seen →
  back on; poster swap; puddle reflection; rider copy with a stand-in rig; tuko and howl. No console errors. Not
  checked: a real customer leaving, and the full prologue → lockdown progression.
- **Tool:** `ServerStorage.HG_Tools.SurroundingsRetrofit` — `.build()` / `.remove()`; everything new is in
  `Workspace.R7_Surroundings`, plus the tricycle in `Workspace.Vehicles` (attribute `R7`). A copy of the source is in
  `HATINGGABI/Roblox/Scripts/Tools/`.
