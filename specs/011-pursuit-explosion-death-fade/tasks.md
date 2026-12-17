# Tasks: Active Far-Range Police Pursuit, Vehicle Fire/Explosion VFX & Cinematic Death/Respawn Audio-Visual Fade

**Input**: Design documents from `/specs/011-pursuit-explosion-death-fade/`
**Prerequisites**: `plan.md`, `spec.md`

## Phase 1: Audio Asset Authoring (`genny`)

- [x] T001 Inspect `genny` SFX/fx parameters and plan upgraded WAV specs
- [x] T002 Update `audio/batches/vehicles.json` (`car_crash.wav` without explosion boom, add `vehicle_fire_loop.wav`) and `audio/batches/sfx_combat.json` (upgrade `explosion.wav`, add `death_cinematic.wav`), render via `genny render`, and validate via `genny info`

## Phase 2: TDD Red Phase (Failing Tests First)

- [x] T003 [US1] Extend `tests/test_police_pursuit.gd` with far-range 1-star pursuit persistence (`>24s` elapsed + player relocation), nearby cruiser redeployment (`<=95m`), and `car_crash.wav` / siren gating checks
- [x] T004 [US2][US3] Create `tests/test_death_and_explosion.gd` testing vehicle burning VFX/audio, multi-layer `ShotEffects.emit_explosion()`, `death_cinematic.wav` load, synchronized death fade-out (`overlay alpha 0->1`, world audio buses `0 dB -> <= -70 dB`), `"YOU DIED"` fade-in/out, hospital respawn fade-in (`world_audio_fade -> 1.0`), and safe interruption on `_respawn()` / pause

## Phase 3: User Story 1 — Police Pursuit & Distant Audio Fix

- [x] T005 [US1] Update `scripts/wanted_system.gd` to sustain active search/dispatch whenever `stars > 0` and expose `refresh_search()`
- [x] T006 [US1] Update `scripts/game.gd` (`_update_cops`, `_update_civilians`, `_update_wanted`) for far-range 1-2 star cruiser pursuit, `<=95m` redeploy/dispatch, `>=1` star foot officer deployment, and `<=70m` civilian flee radius
- [x] T007 [US1] Update `scripts/pedestrian.gd` for wall-steering in `Mood.CHASE` and clean patrol reset when `wanted <= 0` outside Army Base
- [x] T008 [US1] Update `scripts/accessibility/a11y_spatial_audio.gd` `_tick_siren_audio()` to gate sirens to actively pursuing/moving police units

## Phase 4: User Story 2 — Vehicle Burning & Explosion VFX/SFX

- [x] T009 [US2] Load `vehicle_fire_loop.wav` and `death_cinematic.wav` in `scripts/accessibility/a11y_spatial_audio.gd`, adding pooled/tracked vehicle fire loop (`play_vehicle_fire` / `stop_vehicle_fire`) and `play_death_cinematic()`
- [x] T010 [US2] Upgrade `scripts/shot_effects.gd` with pooled multi-layer 3D explosion VFX (fireball + `OmniLight3D`, shockwave ring, `GPUParticles3D` sparks + smoke plume) and pooled vehicle fire/smolder emitters
- [x] T011 [US2] Wire burning flame/smoke VFX + loop lifecycle and post-explosion smolder/cleanup in `scripts/vehicle.gd` and `scripts/game.gd`

## Phase 5: User Story 3 — Cinematic Death, Audio-Visual Fade & Respawn

- [x] T012 [US3] Add `set_world_audio_fade(level: float)` and tweenable bus volume helpers (`SFX`, `Vehicles`, `Ambience`) in `scripts/accessibility/a11y_spatial_audio.gd`
- [x] T013 [US3] Add black screen fade overlay (`_death_fade`) and `"YOU DIED"` label (`_death_label`) + safe reset helpers in `scripts/hud.gd`
- [x] T014 [US3] Implement full cinematic `Phase.WASTED` Tween sequence (boom+breath -> fade-out scene & world audio -> `"YOU DIED"` fade in/out -> hospital respawn -> fade-in scene & world audio) with interruption safety in `scripts/game.gd`

## Phase 6: Verification, Review, Documentation & Export

- [x] T015 Run `godot_console --headless --import` and all `tests/test_*.gd` suites (verify 100% pass)
- [x] T016 Perform ECC code review against `common-code-review.md` & `godot-master` rules, update `GEMINI.md`, and export `export/windows/OperationChaos.exe`
