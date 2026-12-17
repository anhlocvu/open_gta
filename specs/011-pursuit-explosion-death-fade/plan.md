# Implementation Plan: Active Far-Range Police Pursuit, Vehicle Fire/Explosion VFX & Cinematic Death/Respawn Audio-Visual Fade

**Branch**: `011-pursuit-explosion-death-fade` | **Date**: 2026-12-17 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/011-pursuit-explosion-death-fade/spec.md`

## Summary

Upgrade three tightly coupled Open World systems in Operation Chaos (`Godot 4.7`):
1. **Far-Range Police Pursuit & Accurate Distant Audio**: Keep active dispatch/search running whenever `heat.stars > 0`, refresh search targets along player movement via witness/dispatch updates, redeploy distant/stalled cruisers closer (`52m–88m`), deploy/path-steer foot officers from 1 star up, restrict civilian panic fleeing to `<= 70m`, gate police sirens to actively pursuing/moving units, and replace explosion-layered `car_crash.wav` with metal/glass crash audio.
2. **Vehicle Burning & Multi-Layer Explosion VFX/SFX**: Add `genny`-rendered `vehicle_fire_loop.wav` and multi-layer `explosion.wav`; add pooled burning flame/smoke + flickering light on burning vehicles and pooled 3D multi-layer explosion rigs (fireball flash + `OmniLight3D`, shockwave ring, `GPUParticles3D` sparks + rising smoke plume, smolder).
3. **Cinematic Death, Synchronized Audio-Visual Fade & Hospital Respawn**: Play `genny`-rendered `death_cinematic.wav` (movie low-end boom + breath), smoothly fade the screen to black while logarithmically fading `SFX`, `Vehicles`, and `Ambience` buses down to silence (`-80 dB`), fade `"YOU DIED"` in and out, perform unseen hospital respawn, and smoothly fade both the spawn scene and world audio buses back up to normal while preserving `A11y` / NVDA cues and full tween-cleanup safety.

## Technical Context

**Language/Version**: GDScript (Godot 4.7) + `genny` CLI (`0.2.0`) for offline WAV synthesis  
**Primary Dependencies**: Godot 4.7 `AudioServer`, `AudioStreamPlayer3D`, `GPUParticles3D`, `Tween`, `RoadGraph`, `WantedSystem`, `A11ySpatialAudio`  
**Storage**: `res://audio/` static `.wav` assets; runtime settings unaffected  
**Testing**: Headless GDScript `SceneTree` suites (`tests/test_*.gd`) via `godot_console --headless`  
**Target Platform**: Windows x86_64 desktop (`OperationChaos.exe`)  
**Performance Goals**: Pooled VFX/audio nodes (zero per-explosion/per-frame heap node churn), `GPUParticles3D` `one_shot` + `visibility_aabb`, `< 8ms` script time  
**Constraints**: Preserve `A11y` bus and NVDA speech during world audio fades; preserve direct `_respawn()` / `_set_down()` compatibility for existing test suites

## Constitution Check

- **Test-First (TDD)**: Write failing tests in `tests/test_police_pursuit.gd` and `tests/test_death_and_explosion.gd` before production code changes.
- **Pooling & Lifecycle Hygiene**: Reuse fixed pools in `ShotEffects` and `A11ySpatialAudio`; kill active `Tween`s before re-creating and restore bus volumes on exit/reset/pause/load.
- **Audio Bus Separation**: Fade only `SFX`, `Vehicles`, and `Ambience` buses during death/respawn so `Master` user volume and `A11y` accessibility cues remain clean.

## Project Structure

### Documentation (this feature)

```text
specs/011-pursuit-explosion-death-fade/
├── spec.md
├── plan.md
├── tasks.md
└── checklists/
    └── requirements.md
```

### Source Code (repository root)

```text
audio/batches/
├── sfx_combat.json      # Upgraded explosion.wav + new death_cinematic.wav
└── vehicles.json        # Updated car_crash.wav (no explosion boom) + new vehicle_fire_loop.wav
scripts/
├── wanted_system.gd     # Continuous active pursuit/search updates while stars > 0
├── game.gd              # Far-range cop redeploy, <=70m civilian flee, cinematic WASTED sequence + respawn
├── hud.gd               # Black fade overlay + "YOU DIED" title card fade tween helpers
├── vehicle.gd           # Burning fire VFX/audio lifecycle + clean repair reset
├── shot_effects.gd      # Pooled multi-layer 3D explosion + vehicle fire/smolder VFX
├── pedestrian.gd        # Wall-avoidance steering in Mood.CHASE & clean wanted==0 reset
└── accessibility/
    └── a11y_spatial_audio.gd # World bus fade multiplier, vehicle fire loop, death sting, gated sirens
tests/
├── test_police_pursuit.gd    # Extended far-range pursuit & continuous dispatch assertions
└── test_death_and_explosion.gd # New TDD suite for explosion VFX/SFX & death/respawn audio-visual fades
```
