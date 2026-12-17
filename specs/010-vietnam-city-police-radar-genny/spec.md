# Feature Specification: Vietnamese Neighborhood Overhaul, Expanded Radar Places, Active Police Pursuit & Genny Audio Suite

**Feature Branch**: `010-vietnam-city-police-radar-genny`  
**Created**: 2026-12-17  
**Status**: Draft  
**Input**: User description: "1. mở rộng các địa điểm trong rada, bạn xem xem có những loại địa điểm nào chưa được hiện trong rada địa điểm, thì tìm cách thêm vào. 2. về cảnh sát, tôi giết người, nó tăng xao lên thật nhưng xe cảnh xác cứ đứng im và không truy bắt tôi giống GTA, bị lỗi gì đó hay sao á. 3. chỉnh lại khu phố trong game một tí cho việt nam hơn. và làm thêm một số địa điểm mới, tôi thấy ít địa điểm quá 4. tôi nghĩ nên làm những âm thanh nâng cao bằng genny thay vì tự sing"

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Active GTA-Style Police Pursuit & Arrest/Combat Escalation (Priority: P1)

As a player who commits crimes (killing or assaulting civilians, firing weapons, hitting police, stealing vehicles) anywhere in the city—even out of direct police line of sight—when my wanted stars rise (`1` to `5` stars), police patrol cars immediately dispatch toward the crime scene and my tracked position, navigate around city blocks and traffic without freezing at intersections or in front of other vehicles, flash lights and wail sirens, intercept or ram my vehicle, and deploy pursuing officers on foot when close so chases feel dynamic like GTA.

**Why this priority**: Currently, committing crimes out of a cop car's narrow 52m line-of-sight leaves `chase_target` null, and even when chasing, police vehicles freeze behind any vehicle raycast hit or stall at corners/red lights—completely breaking core GTA wanted-level gameplay.

**Independent Test**: Spawn an Open World session, place the player out of cop line-of-sight, knock down a pedestrian so wanted stars increase (`>= 1`), advance simulation ticks, and verify that police vehicles actively receive a pursuit/investigation target, move continuously along road paths toward the player without stalling (`speed > 5.0`), navigate around blocking cars, and engage/close distance with the player.

**Acceptance Scenarios**:

1. **Given** the player knocks down a pedestrian or fires a weapon far from any police car, **When** wanted stars increase to `>= 1`, **Then** police units immediately enter dispatch/search or pursuit toward the crime/last-seen location rather than staying idle on patrol.
2. **Given** one or more police vehicles are pursuing the player across intersections and traffic, **When** another vehicle or obstacle sits in front of a police car, **Then** the police car steers around traffic, ignores red lights, recovers from collisions/stalls automatically, and never brakes permanently in front of the player's own vehicle.
3. **Given** the player has `>= 2` wanted stars and is on foot or stopped, **When** a police car closes within engagement range (`<= 15m`), **Then** an officer unit can pursue on foot toward the player while additional police backup units spawn at surrounding intersections (`55m–95m` away) if existing units are distant or wrecked.

---

### User Story 2 - Expanded Radar Places & Full Map Coverage (Priority: P1)

As a player (especially using NVDA accessibility radar `B`/`Shift+B`, `,`/`.`, `M`, `P`, `O`, or viewing the visual radar), when I select the `Places` radar category (or `All`), every existing and newly added map landmark—including previously missing places (`Harbor Pier`, `Central Park`, `Saigon Landmark`, `Army Airfield`) as well as all new Vietnamese neighborhood venues—appears in `Places` with accurate bearings, distances, visual radar blips, and Auto-Walk/Auto-Drive navigation support.

**Why this priority**: Several major locations already built on the map (`_pier()`, `_park_block()`, `_landmark()`, military airfield/hangar) were omitted from `A11yRadar._places_list()` and `Radar._draw()`, leaving players unaware of them.

**Independent Test**: Verify `A11yRadar.collect_targets(..., Category.PLACES)` enumerates all existing and newly added landmarks (`>= 16` places) across the entire map with zero missing existing landmarks (`Harbor Pier`, `Central Park`, `Saigon Landmark`, `Army Airfield`), `Category.LOOT` includes uncollected military crates, and `Radar._draw()` renders matching blips for every registered place.

**Acceptance Scenarios**:

1. **Given** gameplay is active, **When** the player selects `Places` on the Radar and steps through targets with `,`/`.`, **Then** every city landmark (existing previously unlisted landmarks + new neighborhood locations) is announced with distance and relative bearing.
2. **Given** the player locks any place in `Places` and presses `M` (beacon) or `P` (Auto-Walk / Auto-Drive), **Then** the navigation system routes cleanly to that place's entrance apron or open pad without wall traps.

---

### User Story 3 - Vietnamese Neighborhood Atmosphere & New Interactive Locations (Priority: P2)

As a player exploring the city, the urban environment reflects a lively Vietnamese coastal city aesthetic (warm ochre/cream and pastel shophouse facades, terracotta roofs, colorful street awnings, tropical trees, street stalls/plastic tables, Vietnamese-inspired district names) and features new interactive venues (`Pho Saigon`, `Street Cafe`, `Ben Thanh Market`, `Jade Pagoda`, `Petrol Station`, `Corner Mart`) distributed across city blocks with meaningful gameplay actions and accessible navigation portals.

**Why this priority**: Transforming the visual/spatial identity and adding 6+ new functional destinations makes the open world feel distinctly Vietnamese and substantially richer to explore.

**Independent Test**: Build `City` in headless mode, verify all new locations have valid world positions clear of building wall colliders, have registered `CityNavBuilder` entrance/apron portals, appear in `A11yRadar` `Places`, and support their interactive effects (`Pho Saigon` healing, `Street Cafe` stamina boost, `Ben Thanh Market` supply/bounty interaction, `Jade Pagoda` calm wanted star / blessing, `Petrol Station` vehicle repair pad, `Corner Mart` snack healing).

**Acceptance Scenarios**:

1. **Given** the city builds, **When** inspecting buildings, street props, and district names, **Then** blocks use Vietnamese shophouse palettes/roofing/awnings, tropical foliage, and Vietnamese-themed district names (`Bach Dang Pier`, `Cho Lon Market`, `Saigon Center`, etc.).
2. **Given** the player visits any new venue (`Pho Saigon`, `Street Cafe`, `Ben Thanh Market`, `Jade Pagoda`, `Corner Mart`) on foot and presses `E` (`interact`), **Then** the venue performs its distinct service, deducts the small fee if applicable, updates HUD/NVDA feedback, and plays audio feedback.
3. **Given** the player drives a damaged vehicle onto the `Petrol Station` pad and holds still, **Then** the station repairs the vehicle (`$100`) cleanly.

---

### User Story 4 - High-Quality Genny Audio Suite Replacing Raw Procedural Synth (Priority: P2)

As a player relying on spatial audio and atmospheric feedback, all core sound effects, weapon shots/reloads, footsteps, impacts/explosions, vehicle engines/sirens/horns/crashes, UI/radar cues, and district zone ambiences use offline-rendered `genny` WAV assets (mono for 3D spatialized cues, smoothly looped for continuous beds, non-piercing loudness) instead of raw GDScript sine-wave loops, while keeping safe runtime fallback if an asset is missing.

**Why this priority**: Raw GDScript sine-wave loops sound harsh and artificial; replacing them with `genny`-designed foley, physically-modeled `car_engine` loops, realistic `gunshot`/`siren`/`explosion`/`waves`/`crowd` assets dramatically upgrades immersion and 3D blind-navigation clarity.

**Independent Test**: Verify all planned `genny` WAV files exist under `res://audio/`, load cleanly as `AudioStreamWAV` in `A11ySpatialAudio` and `CityAudio`, preserve mono format on 3D positional cues and `LOOP_FORWARD` on continuous loops, and execute all existing audio/save/gameplay tests without errors or loudness clipping.

**Acceptance Scenarios**:

1. **Given** the game initializes `A11ySpatialAudio` and `CityAudio`, **When** streams are loaded, **Then** gunfire, footsteps, punches, pickups, vehicle doors/horns/crashes/sirens/engines, aircraft prop, ocean/market/pagoda/bar ambiences, and UI/sonar cues resolve to the generated `genny` WAV assets.
2. **Given** the player drives a car or hears passing traffic/police sirens, **When** speed or distance changes, **Then** `genny` `car_engine` and `siren` loops play smoothly with Doppler/attenuation and no harsh aliasing above 2.5 kHz on the player's own cabin engine bed.

### Edge Cases

- **All cops destroyed or stuck across the map**: If active cop cars are wrecked/exploded or >180m away while `heat.stars > 0`, `_update_cops()` spawns/redeploys fresh pursuit cruisers on clear road intersections `55m–95m` from the player (respecting `cop_count()` cap + reserve replacement) so pursuit never stalls permanently.
- **Player inside enclosed storefront during high wanted stars**: Cop cars pull up to the exterior street/apron without driving through storefront walls, while foot officers can approach the doorway/entrance.
- **New Vietnamese venues vs existing Save/Load & Navigation**: Existing landmark coordinates (`hospital_pos`, `station_pos`, `dealership_pos`, `spray_pos`, `garage_pos`, `gun_shop_pos`, `bar_pos`, `base_pos`) remain compatible with existing tests and saved games; new venues occupy previously generic city blocks without overlapping civic blocks or the central park.
- **Missing or failed `.wav` load**: `A11ySpatialAudio` / `CityAudio` fall back gracefully to minimal synthesized silence/tone if a WAV file is absent so headless or partial environments never crash.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: `A11yRadar._places_list(city)` and `City` MUST expose every major map landmark—including existing previously unlisted landmarks (`Harbor Pier`, `Central Park`, `Saigon Landmark`, `Army Airfield`) and all new Vietnamese venues (`Pho Saigon`, `Street Cafe`, `Ben Thanh Market`, `Jade Pagoda`, `Petrol Station`, `Corner Mart`)—and `Radar._draw()` MUST render blips dynamically from that unified places registry.
- **FR-002**: `A11yRadar` `Category.LOOT` MUST also surface uncollected `crate_spawns` (`Army Rifle Crate`) alongside `world_pickups`.
- **FR-003**: `WantedSystem.report()` MUST record the crime position (`last_seen = pos`) and initiate an active search/dispatch window (`_search >= 14.0`) whenever `stars > 0`, even if no police unit had direct line-of-sight at the moment of the crime.
- **FR-004**: `Vehicle._ai_drive()` MUST route chasing police vehicles using `RoadGraph.astar_path()`, steer around blocking traffic/walls via multi-ray clearance instead of stopping behind cars (`-0.2`), never brake in front of the active `chase_target`, ignore traffic lights when `chase_target != null`, and execute automatic reverse-and-turn stall recovery when stuck.
- **FR-005**: `Game._update_cops()` MUST actively dispatch, redeploy/spawn nearby road backup units (`55m–95m` away) when existing cops are wrecked or too far (`> 180m`) during `heat.stars > 0`, and deploy/activate armed officer pursuit behavior when close to an on-foot player at `>= 2` stars.
- **FR-006**: `City`, `Palette`, `ProcTex`, and `tools/bake_facades.py` MUST introduce Vietnamese urban architecture visuals (ochre/pastel plaster shophouse facades, terracotta roofs, colorful street awnings, tropical trees, street market/cafe props) and Vietnamese-inspired district names in `Game.district_name()`, while keeping existing landmark clearances intact.
- **FR-007**: `City` and `CityNavBuilder` MUST build the 6 new Vietnamese venues (`Pho Saigon`, `Street Cafe`, `Ben Thanh Market`, `Jade Pagoda`, `Petrol Station`, `Corner Mart`) on non-conflicting city blocks with unobstructed entrance aprons, nav zones, and interactive services in `Game`.
- **FR-008**: All `genny` batch specs under `audio/batches/` MUST render WAV assets into `audio/sfx/`, `audio/vehicles/`, `audio/ambience/`, and `audio/ui/`, and `A11ySpatialAudio` + `CityAudio` MUST load and play those WAV assets across gameplay with proper mono 3D spatialization, loop flags, and bus routing (`SFX`, `Vehicles`, `Ambience`, `A11y`).

### Key Entities

- **Place Descriptor**: Unified landmark entry (`id`, `label`, `position`, `blip_color`, `zone_id`) shared by `City`, `A11yRadar`, `Radar`, and `CityNavBuilder`.
- **Police Pursuit State**: Per-cop AI navigation state (`astar_path`, `repath_timer`, `stuck_timer`, `recover_timer`, `chase_target`) and global dispatch/backup deployment state in `WantedSystem` and `Game`.
- **Genny Audio Manifest**: Declarative JSON batch specs (`audio/batches/*.json`) producing deterministic WAV assets mapped by cue ID in `A11ySpatialAudio` and `CityAudio`.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: `A11yRadar` `Category.PLACES` lists all `>= 14` distinct map places (all 8 original landmarks + 4 previously unlisted landmarks + 6 new Vietnamese venues = 18 places), and `Radar._draw()` renders every place blip accurately.
- **SC-002**: Headless pursuit tests confirm that killing/hitting a pedestrian out of police sight raises `heat.stars >= 1` AND causes police cars to accelerate (`speed > 5.0`), route around city blocks, close distance toward the player, and recover cleanly when boxed in by traffic/walls.
- **SC-003**: All 6 new Vietnamese venues pass static collider clearance checks (`intersect_point` empty at entrance/interaction positions), Auto-Walk/Auto-Drive portal arrival tests, and interactive gameplay tests (`Pho Saigon` heal, `Street Cafe` boost, `Jade Pagoda` star calm, `Petrol Station` repair, `Ben Thanh Market` / `Corner Mart` services).
- **SC-004**: 100% of generated `genny` WAV assets pass `genny info` quality checks (non-piercing, expected mono/loop properties), load cleanly in Godot headless `--import`, and 100% of `tests/test_*.gd` suites pass with `0` failures.

## Assumptions

- `genny` CLI (`0.2.0`) is installed locally and used at build/authoring time to render static `.wav` files committed under `res://audio/`, so players running the exported `.exe` need zero external tools.
- UI, HUD, and NVDA speech output remain in clear English (using recognizable Vietnamese venue/district names like `Pho Saigon`, `Ben Thanh Market`, `Jade Pagoda`, `Bach Dang Pier`) to preserve compatibility with the user's English NVDA voice setup and existing accessibility patterns.
- Existing landmark coordinates (`hospital_pos`, `station_pos`, `dealership_pos`, `spray_pos`, `garage_pos`, `gun_shop_pos`, `bar_pos`, `base_pos`) remain stable so existing Save/Load and navigation guarantees stay unbroken.
