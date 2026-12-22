# Feature Specification: Fix Police Spawn Near Player & Vehicle AI Steering

**Feature Branch**: `013-fix-police-spawn-pursuit`  
**Created**: 2026-12-22  
**Status**: Approved  
**Input**: User report: "Sau phiên sửa lỗi trước đó, khi người chơi thực hiện một hành động làm lên sao, không thấy xe cảnh sát nào xuất hiện ở khu vực chỗ người chơi đang đứng."

## Root Causes Diagnosed

1. **Inverted Steering Sign in `Vehicle._ai_drive()` (`scripts/vehicle.gd`)**:
   - `Vehicle._physics_process()` applies `rotate_y(-steer * turn * signf(speed) * delta)` (`steer > 0` turns right, `steer < 0` turns left).
   - `Vehicle._ai_drive()` computed `var steer := clampf(angle / 0.42, -1.0, 1.0)` without negation, plus inverted signs in `_ai_recover_steer` and wall/car fallback steering. As a result, whenever a cop car was not already aligned straight along the axis to its target, it steered away from the target and crashed into corner buildings or drove off the grid.
2. **Distant, Diagonal-Facing Backup Spawns & Excessive Corner Speed (`scripts/game.gd`, `scripts/vehicle.gd`)**:
   - `_pick_cop_spawn_near()` searched `[52m, 115m]` (preferring `72m`), rotated new units diagonally toward `me` (often into building blocks), started them at `0.0` speed, and drove them up to `62–77 m/s` on `9.4m`-wide streets without corner deceleration.
3. **Stalled/Exhausted Dispatch Pool in `_update_cops()` (`scripts/game.gd`)**:
   - Wrecked/exploded cruisers stayed in `cops` counting against the `6`-car cap without replacement.
   - Vacated cruisers (`has_driver == false`) within `<= 65m` were never recycled, and `nearby_intact < mini(need, 2)` stopped dispatching once 2 distant cruisers sat near `95–105m` even when stars increased.

## Requirements

- **FR-001**: `Vehicle._ai_drive()` MUST negate `signed_angle_to` (`steer := -clampf(angle / 0.42, -1.0, 1.0)`), fix reverse-recovery and fallback steer signs, and modulate throttle for sharp turns and upcoming `RoadGraph` corners so cruisers track `9.4m` streets cleanly.
- **FR-002**: `_pick_cop_spawn_near()` MUST prefer nearby road nodes (`34m–95m`, target `~48m`, expanding to `26m–115m` if needed) clear of vehicles, and `_orient_cop_along_road()` MUST align spawned/recycled cruisers along the outgoing road edge toward the target with an initial rolling speed.
- **FR-003**: `_update_cops()` MUST trigger immediate dispatch on star rank-up (`stars > _last_wanted` / `heat.just_ranked`), scale nearby active cruiser count with stars (`mini(need, 2 + mini(heat.stars / 2, 2))`), and recycle wrecked or vacated (`> 42m`) or distant (`> 95m`) cruisers so active units always converge on the player.

## Success Criteria

- **SC-001**: Raising wanted stars via real gameplay (`jack_mission` / `hit_ped` / `shoot_cop`) brings at least one active police cruiser within `<= 35m` of the player within `8s`.
- **SC-002**: A cruiser angled off-axis (`yaw` offset) turns cleanly along the `RoadGraph` corner toward the player instead of steering away.
- **SC-003**: Even when all `6` cop slots are vacated (`has_driver = false` at `45–60m`) or `wrecked`, raising/maintaining stars deploys/recycles an active cruiser near the player.
- **SC-004**: 100% of `tests/test_*.gd` pass with `0` failures.
