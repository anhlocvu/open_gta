# Research Findings: Vietnamese Neighborhood, Police Pursuit Fix, Radar Places & Genny Audio

## 1. Root Cause Analysis: Why Police Cars Freeze & Fail to Chase

Inspection of `scripts/wanted_system.gd`, `scripts/game.gd`, `scripts/vehicle.gd`, and `scripts/road_graph.gd` identified four compounding defects:

1. **Out-of-Sight Crime Dispatch Gap (`WantedSystem.report` & `Game._update_cops`)**:
   - Killing or assaulting a pedestrian raises `heat.stars` (`1..5`), even if witnessed only by civilians or via gunfire.
   - `WantedSystem.report()` updates `heat`, `stars`, and `last_crime`, but **never sets `last_seen` or `_search`**.
   - `Game._update_wanted()` calls `heat.tick(delta, _cops_can_see(), ...)`. If no cop car is within `52m` with unobstructed forward LOS, `in_sight` is `false` and `heat.searching()` is `false`, so `Game._update_cops()` sets `cop.chase_target = null`.
   - **Fix**: Pass crime `pos` into `heat.report(crime, witnessed, pos)`, setting `last_seen = pos` and `_search = maxf(_search, 14.0 + float(stars) * 4.0)` whenever `stars > 0` so all police units immediately dispatch to the crime/last-seen coordinate.

2. **Blocking Raycast Freeze (`Vehicle._ai_drive`)**:
   - `Vehicle._ai_drive()` casts `car_q` forward `9.0m` against layers `4 | 8` (`CIVILIAN`/`PARKED`/`PLAYER` and `COP`). On hit, it unconditionally returns `Vector2(steer * 0.3, -0.2)` (reverse/brake).
   - When a cop car closes on the player's car or encounters another cop car / traffic car / parked car, it locks into `-0.2` braking at `0` speed forever without steering around.
   - Furthermore, `cop_spawns` in `City._markers()` used `y = 0.15` (lower than `traffic_spawns` at `y = 0.35`).
   - **Fix**:
     - If `car_q` hits `chase_target`, do **not** brake/reverse—maintain pursuit/ramming throttle and side-offset steering.
     - Use multi-ray left/right lateral clearance checks (`±35°`, `±65°`) to steer around blocking traffic or walls instead of stopping dead.
     - Add an AI pathing mode using `RoadGraph.astar_path()` on a `0.45s` repath interval + stalled-progress reverse-and-turn recovery (`_ai_stuck_t` / `_ai_recover_t`) so chasing cops navigate around blocks and never stall permanently.
     - Ignore traffic lights (`ignore_light = true`) for cops whenever `chase_target != null` or `heat.stars > 0`.

3. **Distant Spawns & Zero Backup Redeployment (`Game._update_cops`)**:
   - Four cop cars spawn at map corners in `_ready()`. Once 4 cops exist, `1–2` wanted stars spawn zero additional cars (`cop_count()` is `3..4`), and distant/wrecked cops leave the player unchased.
   - **Fix**: During `heat.stars > 0`, spawn/redeploy pursuit cruisers onto clear `RoadGraph` road intersections `55m–95m` away from the player when fewer than `need` active/nearby (`< 160m`) cruisers exist. At `>= 2` stars when a cop car stops within `15m` of an on-foot player, deploy an armed `Pedestrian` (`is_officer = true`, `mood = Mood.CHASE`) to pursue on foot (capped safely so entities stay bounded).

## 2. Radar Place Coverage Gap (`A11yRadar` & `Radar`)

- `A11yRadar._places_list(city)` currently returns 8 places (`Gun Shop`, `Bar`, `Pay and Spray`, `Drop Warehouse`, `Hospital`, `Police Station`, `Army Base`, `Vehicle Dealership`), omitting 4 already-built landmarks (`Harbor Pier`, `Central Park`, `Saigon Landmark`, `Army Airfield`) and lacking any newly added venues.
- `Radar._draw()` duplicates those 8 `_blip()` calls manually.
- `A11yRadar` `Category.LOOT` omits uncollected `city.crate_spawns`.
- **Decision**: Centralize `City.places_data()` returning `[id, label, position, blip_color, zone_id]`, consumed by both `A11yRadar._places_list()` and `Radar._draw()`, and surface uncollected `crate_spawns` in `Category.LOOT`.

## 3. Vietnamese Neighborhood Layout & New Venues

- `City._grid()` leaves most `(i, j)` blocks (out of `10 x 14 = 140` blocks) as generic 2-building blocks (`_city_block()`).
- Civic/existing blocks: `(4,1)` Drop Warehouse, `(8,12)` Hospital, `(9,8)` Police Station, `(1,7)` Pay & Spray, `(7,3)` Gun Shop, `(3,10)` Bar, `(6,4)` Dealership, `(4..5, 6..7)` Central Park, `(5,8)` Landmark Tower.
- Free non-conflicting blocks for 6 new Vietnamese venues (each verified to face a clear street/sidewalk with unobstructed entrance aprons and `CityNavBuilder` nav zones):
  1. **Pho Saigon** (`(5, 9)` south edge, facing `st_zs[10]`): warm yellow plaster shophouse, red-yellow awning, sidewalk tables; `E` buys Pho (`$25`, heals `+50` HP & full stamina).
  2. **Street Cafe** (`(3, 6)` south edge, facing `st_zs[7]`): corner open cafe with low stools/umbrellas; `E` buys Iced Milk Coffee (`$15`, heals `+20` HP + temporary sprint stamina boost).
  3. **Ben Thanh Market** (`(2, 4)` block, facing `st_zs[5]`): terracotta-roofed market hall with colorful stalls; `E` trades/buys armored vest supply (`$85` restores `+50` armor/HP resilience or sells loot bonus).
  4. **Jade Pagoda** (`(8, 5)` block, facing `st_zs[6]`): ochre-gold temple wall, tiered red-tiled roof, courtyard gate & incense burner; `E` donates/prays (`$50`) to calm 1 wanted star when unseen (and heal `+15` HP).
  5. **Petrol Station** (`(2, 9)` block, open drive-through forecourt facing `st_zs[10]`): red/amber canopy + fuel pumps + `Area3D` pad; holding still in a vehicle repairs/refuels (`$100`).
  6. **Corner Mart** (`(7, 8)` block, facing `st_zs[9]`): 24h convenience storefront; `E` buys Banh Mi & Water (`$35`, heals `+35` HP).
- **Visual/Procedural Styling**: Add ochre/cream Vietnamese plaster (`plaster_ochre`), teal-shutter plaster (`plaster_teal`), terracotta tile roofs (`roof_tile`), striped awnings, and tropical tree canopies (`_tree()` enhancements) via `Palette`, `ProcTex`, and `tools/bake_facades.py`.

## 4. Genny Audio Architecture

- `genny 0.2.0` provides physically-modelled `car_engine`, `gunshot`, `ricochet`, `reload`, `siren`, `car_horn`, `explosion`, `footfall`, `door`, `cash_register`, `waves`, `crowd`, `birds`, `airplane`, `windchimes`, `singing_bowl`, `punch`, `hit`, `glass_break`, `sonar`, and `fx` (`mono`, `lowpass`, `reverb`, `compressor`, `loop`).
- **Design constraints (from `genny` + `godot-audio-systems` skills)**:
  - All 3D positional cues end with `{"type": "mono"}` and include crisp upper harmonics (>2 kHz) for clear stereo/HRTF localization.
  - Player & traffic `car_engine` loops use `"bright": 0`, lowpass <= 2.5 kHz, and `"loop": 0.3` for fatigue-free continuous driving.
  - Continuous loops (`car_engine`, `siren`, `waves`, `crowd`, `birds`, `airplane`, `bar_groove`, `pagoda_chimes`) set `AudioStreamWAV.LOOP_FORWARD` on load.
  - Keep declarative batch JSONs under `audio/batches/` and output WAVs under `audio/sfx/`, `audio/vehicles/`, `audio/ambience/`, `audio/ui/`.
