# Feature Specification: Active Far-Range Police Pursuit, Vehicle Fire/Explosion VFX & Cinematic Death/Respawn Audio-Visual Fade

**Feature Branch**: `011-pursuit-explosion-death-fade`  
**Created**: 2026-12-17  
**Status**: Approved  
**Input**: User description: "1. cảnh sát không đuổi theo khi phạm 1-2 sao và ở xa cảnh sát, nhưng lại nghe tiếng cảnh sát và tiếng súng từ xa mà không mất máu. 2. nâng cấp xe hư cháy và nổ đàng hoàng cả hiệu ứng bùng nổ lẫn âm thanh; nâng cấp hiệu ứng chết: âm thanh bùm + hơi thở điện ảnh, cảnh xung quanh mờ dần chậm rãi đồng thời âm thanh nhỏ dần, hiện dần chữ YOU DIED, mờ dần chữ đi, respawn, hiện dần khung cảnh spawn đồng thời âm thanh to dần từ nhỏ nhất về bình thường."

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Reliable Far-Range Police Pursuit & Accurate Distant Audio (Priority: P1)

As a player who commits a crime resulting in `1` or `2` wanted stars far from any police patrol car, police units actively pursue and converge on my area instead of giving up after a brief search timer or stalling across town, and distant non-combat traffic events never sound like phantom gunfire while I take zero damage.

**Why this priority**: Core GTA open-world loop breaks when 1-2 star wanted levels leave distant police idle while global sirens and explosion-layered traffic crashes create false combat cues.

**Independent Test**: Spawn an Open World session, place the player >120m from all initial police cars, commit a crime (`1` star), move away from the initial crime spot over several seconds, and verify at least one police cruiser actively moves/redeploys toward the player's zone (`chase_target != null`), `car_crash.wav` uses metallic/glass impact without an explosion boom, and sirens/gunfire only sound when units are actively pursuing/shooting in valid range.

**Acceptance Scenarios**:

1. **Given** the player has `1` or `2` wanted stars out of police sight, **When** time advances beyond the initial 18-22s search window or the player moves to a neighboring block, **Then** police cars continue active search/pursuit (redeploying closer if `> 125m` or stalled) rather than reverting to `chase_target = null` and stopping at traffic lights while stars remain `> 0`.
2. **Given** `heat.stars > 0`, **When** civilian vehicles react, **Then** only nearby civilians (`<= 70m`) flee, and vehicle collisions play realistic metal-crunch/glass-shatter audio rather than explosion-layered booms that mimic gunfire from afar.
3. **Given** `heat.stars >= 1` and a police car closes within `14.5m` of an on-foot player, **When** deployment cooldown is ready, **Then** an officer deploys on foot and navigates around obstacles toward the player, returning cleanly to patrol/despawning when wanted stars clear to `0`.

---

### User Story 2 - Full Vehicle Burning & Multi-Layer Explosion VFX/SFX (Priority: P1)

As a player damaging or blowing up vehicles, when a vehicle reaches `0` HP it visibly burns with animated flames, rising dark smoke, flickering firelight, and realistic crackling fire audio; when its burn countdown completes, it erupts in a multi-layered 3D explosion (fireball flash + dynamic light, shockwave ring, GPU spark/debris burst, billowing smoke plume, smoldering wreck smoke, camera shake, and layered sub-bass + shatter explosion audio).

**Why this priority**: Previously explosions were two plain white expanding spheres with an alarm beep on fire; real multi-stage fire and explosion feedback delivers visceral combat impact and clear spatial audio cues.

**Independent Test**: Damage a vehicle to `0` HP (`burning == true`), verify fire VFX and `vehicle_fire_loop.wav` activate without errors; advance past `burn_timer` (`_explode()`), verify `ShotEffects.emit_explosion()` activates multi-layer fireball/shockwave/particles/light, `explosion.wav` plays via `A11ySpatialAudio`, and `Vehicle.repair()` cleanly resets burning/explosion state.

**Acceptance Scenarios**:

1. **Given** a vehicle takes lethal damage (`hp <= 0`), **When** it enters `burning`, **Then** flame/smoke VFX and `vehicle_fire_loop.wav` play at the vehicle position until it explodes or is repaired.
2. **Given** a burning vehicle reaches `burn_timer <= 0`, **When** `_explode()` triggers, **Then** pooled multi-layer explosion VFX (flash, light, shockwave, sparks, smoke plume) and `explosion.wav` trigger cleanly, charring the hull and leaving smoldering post-blast smoke without leaking nodes or timers.

---

### User Story 3 - Cinematic Death, Synchronized Audio-Visual Fade & Hospital Respawn (Priority: P1)

As a player whose health reaches `0`, the moment of death triggers a cinematic low-end boom + fading breath audio sting while the surrounding 3D world and all active world audio buses (`SFX`, `Vehicles`, `Ambience`) slowly fade out together to complete darkness and silence; `"YOU DIED"` then fades in on the black screen and fades back out, followed by an unseen hospital respawn where both the spawn scene and world audio fade smoothly back up from minimum to normal volume.

**Why this priority**: Directly fulfills the user's cinematic death/respawn design and prevents jarring audio cuts during visual fades while keeping NVDA/accessibility cues functional.

**Independent Test**: Trigger `player.health = 0` (`Phase.WASTED`), verify `death_cinematic.wav` plays, verify `hud` fade overlay alpha ramps `0 -> 1` synchronized with world audio bus fade `1.0 -> 0.0`, verify `"YOU DIED"` fades in then out, verify automatic transition to `_perform_respawn()` at hospital, and verify fade-in (`1 -> 0` black overlay, `0 -> 1` world audio buses) restores full gameplay and audio cleanly; also verify calling `_respawn()` directly or pausing/reloading cancels tweens and restores bus volumes immediately.

**Acceptance Scenarios**:

1. **Given** `player.health <= 0` during gameplay, **When** `Phase.WASTED` starts, **Then** `death_cinematic.wav` (movie-style boom + breath) plays while the screen fades slowly to black (`~2.0s`) and world buses (`SFX`, `Vehicles`, `Ambience`) fade smoothly down to silence (`-80 dB`) in lockstep, after which world loops stop.
2. **Given** the screen is black after death fade-out, **When** the title card phase runs, **Then** `"YOU DIED"` fades in smoothly, holds briefly, and fades out to black while NVDA announces `"You died."`.
3. **Given** the `"YOU DIED"` text has faded out, **When** respawn completes at the hospital, **Then** the black overlay fades out (`~1.8s`) while world audio buses fade smoothly up from minimum (`-80 dB`) to normal (`0 dB`), unlocking player control and announcing hospital respawn via NVDA.

### Edge Cases

- **Manual respawn shortcut or unit tests calling `_respawn()` directly**: Any active death-sequence `Tween` is killed immediately and world audio bus fade is restored to `1.0` (`0 dB`) so gameplay/tests never remain muted or stuck behind a black overlay.
- **Pause, Load Game, or Return to Main Menu during `WASTED` sequence**: Kills active sequence tweens, clears fade overlay/death text, and resets world audio bus volumes to normal.
- **Master Volume interaction**: Fading `SFX`, `Vehicles`, `Ambience` buses independently preserves the user's `Master` bus volume setting and keeps `A11y` / NVDA screen-reader narration audible throughout death and respawn.
- **Police audio after death/respawn**: Sirens and traffic loops fade down naturally during death fade-out, stop once black, and stay silent after hospital respawn (`heat.clear()`).

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: `WantedSystem` and `Game._update_cops()` MUST keep active police dispatch/pursuit running whenever `heat.stars > 0`, updating dispatch target coordinates periodically when the player moves out of old `last_seen` zones and redeploying stalled or distant (`> 125m`) cruisers to `52m–88m` road intersections.
- **FR-002**: `Game._update_civilians()` MUST limit panic fleeing to civilian vehicles within `70m` of the tracked player, and `audio/batches/vehicles.json` MUST render `car_crash.wav` without an explosion boom layer so distant traffic collisions cannot be mistaken for gunfire.
- **FR-003**: `A11ySpatialAudio._tick_siren_audio()` MUST only emit sirens for police vehicles actively pursuing or moving under active wanted dispatch (`wanted > 0` and `(chase_target != null or abs(speed) > 2.0)`).
- **FR-004**: `Pedestrian` `Mood.CHASE` MUST steer around static wall hits and revert to patrol (or despawn if `temp_pursuit`) when `wanted <= 0` outside the Army Base trespass zone.
- **FR-005**: `audio/batches/vehicles.json` and `audio/batches/sfx_combat.json` MUST render mono `genny` WAV assets for `vehicle_fire_loop.wav` (loopable fire crackle/roar), upgraded `explosion.wav` (layered sub-bass + blast + shatter), and `death_cinematic.wav` (low-end movie boom + breath).
- **FR-006**: `Vehicle` and `ShotEffects` MUST provide pooled, leak-free 3D burning fire/smoke VFX during `burning` and multi-layer explosion VFX (fireball flash + `OmniLight3D`, shockwave ring, `GPUParticles3D` sparks + smoke plume, post-blast smolder) on `_explode()`, cleanly reset on `repair()`.
- **FR-007**: `Game` and `GameHUD` MUST execute the multi-stage `Phase.WASTED` sequence (cinematic boom+breath -> synchronized scene & world-bus fade-out -> `"YOU DIED"` fade-in/hold/fade-out -> hospital respawn -> synchronized spawn scene & world-bus fade-in from minimum to normal), with safe tween interruption and bus volume restoration on `_respawn()`, pause, load, or scene exit.

### Key Entities

- **World Audio Fade Multiplier (`world_audio_fade`)**: Scalar `[0.0, 1.0]` applied logarithmically (`linear_to_db`) to `SFX`, `Vehicles`, and `Ambience` buses without muting `A11y` or overriding `Master`.
- **Pooled Explosion Rig (`ShotEffects`)**: Fixed-capacity reusable 3D VFX rig containing fireball mesh, shockwave ring, `OmniLight3D`, spark `GPUParticles3D`, and smoke `GPUParticles3D`.
- **Death Transition Overlay (`GameHUD`)**: Top-layer `ColorRect` fade curtain plus centered `"YOU DIED"` `Label` driven by interruptible `Tween` chains.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Headless police pursuit test confirms `1`-star out-of-sight crime keeps cruisers actively pursuing/redeploying even after 25+ seconds and across player relocation (`dist < 95m` or active closure), with zero silent `chase_target = null` stalls while `stars > 0`.
- **SC-002**: `genny info` validates `car_crash.wav`, `vehicle_fire_loop.wav`, `explosion.wav`, and `death_cinematic.wav` as valid non-clipping WAV assets with expected mono/loop behavior, and `A11ySpatialAudio` loads all of them cleanly.
- **SC-003**: Automated death-sequence test verifies `WASTED` drives overlay alpha `0 -> 1`, world audio buses `0 dB -> <= -70 dB`, `"YOU DIED"` text visibility cycle, hospital respawn, and fade-in restoration back to `0.0 dB` (`world_audio_fade == 1.0`) and `alpha == 0.0`.
- **SC-004**: 100% of existing and new `tests/test_*.gd` suites pass with `0` failures after final edits, and Windows release export succeeds cleanly.
