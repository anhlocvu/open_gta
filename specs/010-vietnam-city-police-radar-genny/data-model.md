# Data Model & Module Interfaces

## 1. Unified Place Registry (`City.places_data()`)

Each entry is a `Dictionary`:
- `id`: `String` (e.g. `"place:pho_saigon"`, `"place:pier"`, `"place:park"`)
- `label`: `String` (NVDA & HUD spoken name)
- `position`: `Vector3` (clear exterior entrance / arrival coordinate)
- `color`: `Color` (visual `Radar` blip color)
- `zone_id`: `String` (optional `CityNavBuilder` zone id)

### Complete Place Set (18 Places)
- **Original 8**: `Gun Shop`, `Bar`, `Pay and Spray`, `Drop Warehouse`, `Hospital`, `Police Station`, `Army Base`, `Vehicle Dealership`
- **Previously Unlisted Existing 4**: `Harbor Pier`, `Central Park`, `Saigon Landmark`, `Army Airfield`
- **New Vietnamese Venues 6**: `Pho Saigon`, `Street Cafe`, `Ben Thanh Market`, `Jade Pagoda`, `Petrol Station`, `Corner Mart`

## 2. Police Pursuit State (`WantedSystem` + `Vehicle` + `Game`)

- `WantedSystem.report(crime: String, witnessed: bool, crime_pos := Vector3.ZERO) -> int`:
  - Updates `last_seen = crime_pos` and `_search = maxf(_search, 14.0 + float(stars) * 4.0)` whenever `stars > 0` and `crime_pos != Vector3.ZERO`.
- `Vehicle` AI pursuit fields:
  - `_ai_path: PackedVector3Array`, `_ai_path_i: int`, `_ai_repath_t: float`
  - `_ai_stuck_t: float`, `_ai_stuck_pos: Vector3`, `_ai_recover_t: float`, `_ai_recover_steer: float`
- `Game._update_cops()`:
  - Dispatches active cruisers to `target` (`in_sight`) or `last_seen_mark` (`searching()`) or `heat.last_seen`.
  - Spawns/redeploys cruisers at clear road graph intersections `55m–95m` from `_tracked().global_position` if active cruisers near player are below `heat.cop_count()`.
  - Deploys nearby armed foot officers (`ped.is_officer = true`, `ped.mood = Pedestrian.Mood.CHASE`) when `heat.stars >= 2` and a cop cruiser closes within `15m` of an on-foot player (throttled + capped).

## 3. Genny Audio Asset Map (`audio/`)

- `audio/batches/sfx_combat.json` -> `audio/sfx/` (`shot_player_0..1.wav`, `shot_enemy.wav`, `shot_ally.wav`, `reload_start.wav`, `reload_done.wav`, `empty.wav`, `bullet_impact.wav`, `explosion.wav`, `punch_swing.wav`, `punch_hit.wav`, `metal_hit.wav`)
- `audio/batches/sfx_world.json` -> `audio/sfx/` (`step_0..3.wav`, `jump.wav`, `land.wav`, `slide.wav`, `pickup.wav`, `shop_chime.wav`, `npc_scare.wav`, `npc_down.wav`)
- `audio/batches/vehicles.json` -> `audio/vehicles/` (`player_engine_loop.wav`, `traffic_engine_loop.wav`, `aircraft_engine_loop.wav`, `siren_loop.wav`, `car_door.wav`, `car_crash.wav`, `horn.wav`, `tire_screech.wav`, `fire_alarm.wav`)
- `audio/batches/ambience.json` -> `audio/ambience/` (`ocean_loop.wav`, `bar_groove_loop.wav`, `market_loop.wav`, `pagoda_loop.wav`, `park_loop.wav`)
- `audio/batches/ui_a11y.json` -> `audio/ui/` (`hit.wav`, `armor_break.wav`, `headshot.wav`, `hurt.wav`, `beacon.wav`, `crosshair.wav`, `obstacle.wav`, `sonar.wav`, `wanted_stinger.wav`)
