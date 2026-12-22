# Feature Specification: Reliable Police Cruiser Pursuit, GTA-Style Dismount & Star-Scaled Foot Combat

**Feature Branch**: `012-police-chase-dismount-combat`  
**Created**: 2026-12-21  
**Status**: Approved  
**Input**: User description: "1. khi phạm tội và lên sao, có xe cảnh sát thật nhưng nó không rượt theo tôi, thấy tôi không xuống xe bắn súng. 2. khi 1 sao, cảnh sát chỉ đi đến và tóm cổ thôi; đến 2 sao mới có bắn súng; khi ngồi trong xe bị chặn/áp sát cảnh sát cũng xuống xe giống GTA."

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Reliable Road-Graph Police Cruiser Pursuit (Priority: P1)

As a wanted player (`1–5` stars), police cruisers actively drive forward along city streets to intercept me without U-turning back to behind-the-car intersection nodes, orbiting empty intersections, or leaving stalled/abandoned cruisers blocking backup dispatch.

**Why this priority**: If police cruisers fail to reach the player's position reliably, no police chase, arrest, or shootout can happen.

**Independent Test**: Place a pursuing police cruiser mid-block (`16m` past an intersection), give the player `1+` stars, step physics, and verify the cruiser accelerates forward along the path toward the player instead of reversing/turning back to the previous intersection; also verify unseen pursuit updates track the player's live street area rather than orbiting stale intersection coordinates.

**Acceptance Scenarios**:

1. **Given** a police cruiser is mid-block (`> 6.5m` past its nearest intersection) and `chase_target` is ahead, **When** `Vehicle._ai_drive()` recomputes its `RoadGraph` A* path, **Then** it skips the already-passed starting node and drives forward toward the next waypoint along the route.
2. **Given** `heat.stars > 0` and the player is unseen or behind corners, **When** `_update_wanted()` refreshes search coordinates, **Then** `last_seen` tracks the player's current position closely (`> 14m` move threshold) so cruisers converge on the player's block instead of circling empty intersections.
3. **Given** existing cruisers are wrecked, dismounted (`has_driver == false`), or stalled far away (`> 70m`), **When** `_update_cops()` evaluates nearby active pursuers, **Then** backup cruisers spawn or redeploy smoothly so active motorized pursuit continues.

---

### User Story 2 - GTA-Style Cruiser Braking, Dismount & Clear-Side Officer Spawn (Priority: P1)

As a wanted player, when an intact police cruiser closes in with unobstructed line of sight (`<= 19m`) while I am on foot or driving slowly (`< 11 m/s`), the cruiser brakes firmly to a stop, vacates its driver (`has_driver = false`, `ai_enabled = false`), emits braking/door audio + NVDA callout, and deploys `1–2` officers onto clear non-wall ground to confront me.

**Why this priority**: Previously `_deploy_foot_officer()` spawned a pedestrian while leaving the cruiser driving at `65+` speed with `has_driver = true`, and skipped dismount whenever the player sat inside a vehicle.

**Independent Test**: Place a moving police cruiser with LOS within `18m` of an on-foot player (and separately next to a stopped player vehicle), run `_update_cops()` and physics frames, and verify the cruiser transitions to `has_driver == false`, `ai_enabled == false`, decelerates toward `0`, and spawns at least one `foot_cops` `Pedestrian` in `Mood.CHASE` outside static building walls.

**Acceptance Scenarios**:

1. **Given** `heat.stars >= 1` and an intact cruiser reaches `< 19m` with LOS to an on-foot player (or a player in a slow/stopped vehicle `< 11 m/s`), **When** dismount cooldown allows, **Then** the cruiser stops chasing, sets `has_driver = false`, `ai_enabled = false`, brakes firmly, plays door/screech audio, and deploys `1` officer (or `2` at `>= 2` stars when room allows) on an unobstructed side of the car.
2. **Given** the player speeds away (`> 38m`) after officers exit, **When** `_update_cops()` ticks, **Then** backup cruisers continue chasing by vehicle without leaving the city devoid of active police cars.

---

### User Story 3 - Star-Scaled Officer Combat: 1-Star Arrest Only, 2+ Star Gunfire (On Foot & Into Vehicles) (Priority: P1)

As a wanted player, at `1` star, pursuing officers sprint to close distance and arrest (`BUSTED`) me without firing guns; at `2+` stars, officers with line of sight aim and fire immediately (both when I am on foot—even at close range `>= 1.6m`—and when I am seated inside a vehicle, damaging the vehicle and nearby occupant) while steering around vehicles and walls.

**Why this priority**: Directly implements the user's GTA rule: 1 star = arrest only, 2+ stars = real gunfire on foot and at occupied vehicles, removing the `dist > 4.2` + `1.2s` initial cooldown deadzone that stopped officers from ever shooting.

**Independent Test**: Verify at `1` star an officer in `Mood.CHASE` with clear LOS approaches the player without dealing bullet damage (`player.health == 100.0`); verify at `2` stars an officer with LOS within `28m` (including at `6m` range and when the player is seated inside `coupe`) fires shots (`player.health < 100.0` on foot; `coupe.hp < 100.0` when in vehicle).

**Acceptance Scenarios**:

1. **Given** `wanted == 1` and a foot officer has LOS to the player, **When** `_physics_process()` updates `Mood.CHASE`, **Then** the officer pursues on foot to bust the player and fires `0` gunshots.
2. **Given** `wanted >= 2` and a foot officer has LOS within `30m` (`dist >= 1.4m`), **When** `_chase_fire_cd <= 0.0`, **Then** the officer fires shots (to `player` on foot, or to `active_vehicle` + light grazing damage if `ply.in_vehicle`), holds/strafes tactical firing distance at `< 12m`, and emits tracer + 3D gunshot/impact audio.

### Edge Cases

- **Dismount next to a building wall**: `_find_clear_exit_pos()` probes left, right, rear, and front offsets around the cruiser with `mask = 1` raycasts so officers never spawn inside building colliders.
- **High-speed vehicle drive-by**: When `player.in_vehicle` and `absf(active_vehicle.speed) >= 11.0`, cruisers keep chasing by car rather than jumping out into empty air while the player speeds away.
- **Save/Load & Respawn**: Clearing wanted stars or respawning at hospital frees `temp_pursuit` officers cleanly and resets dismounted cruisers when returning to normal/respawned play.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: `Vehicle._ai_drive()` MUST advance `_ai_path_i` past already-passed `start_i` nodes during `chasing` repaths and MUST brake firmly when `kind == Kind.COP and not has_driver and not occupied`.
- **FR-002**: `Game._update_wanted()` and `Game._update_cops()` MUST refresh `last_seen` smoothly without snapping away from the player's actual street spot (`> 14m` threshold), detect stalled/abandoned cruisers, and recycle/spawn backup cruisers whenever active nearby pursuers are insufficient.
- **FR-003**: `Game._deploy_foot_officer()` MUST stop and vacate the deploying cruiser (`has_driver = false`, `ai_enabled = false`, `chase_target = null`, `braking = true`), play 3D screech/door cues + concise NVDA callout, spawn `1–2` officers on wall-free side/rear offsets, and support dismount both on foot and when the player's vehicle is slow/stopped (`< 11 m/s`) within `19m` with LOS.
- **FR-004**: `Pedestrian._physics_process()` (`Mood.CHASE`) MUST NOT shoot at `wanted == 1` (arrest pursuit only), MUST steer around both static walls and vehicles (`mask = 1 | 4 | 8`), and at `wanted >= 2` MUST fire with LOS across `1.4m..30.0m` both at on-foot players and at occupied vehicles (`active_vehicle.apply_damage()` + grazing damage), starting with a brief `0.35s` post-dismount reaction delay and holding tactical range (`< 12m`) instead of blindly rushing inside `4.2m`.

### Key Entities

- **Cruiser Dismount State (`Vehicle`)**: Transitions from active AI cruiser (`has_driver = true, ai_enabled = true`) to stopped vacated cruiser (`has_driver = false, ai_enabled = false, braking = true`) upon deploying officers.
- **Star-Scaled Foot Officer (`Pedestrian`)**: `is_officer == true, temp_pursuit == true` unit behaving as arrest-only at `1` star and ranged shooter (on-foot + anti-vehicle) at `2+` stars.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Mid-block A* pursuit test confirms cruisers advance toward the player without U-turning back to `start_i`.
- **SC-002**: Dismount test confirms close-range cruisers with LOS brake to a stop (`has_driver == false`, `ai_enabled == false`) and deploy unobstructed `foot_cops` both when player is on foot and when player is in a stopped car.
- **SC-003**: Star-scaled combat test confirms `wanted == 1` officer deals `0` gunshot damage while chasing, and `wanted >= 2` officer damages on-foot player (including at `6m` range) and damages occupied player vehicle.
- **SC-004**: 100% of `tests/test_*.gd` suites pass with `0` failures and Windows release export succeeds cleanly.
