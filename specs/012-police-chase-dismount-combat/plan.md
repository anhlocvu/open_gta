# Implementation Plan: Reliable Police Cruiser Pursuit, GTA-Style Dismount & Star-Scaled Foot Combat

**Branch**: `012-police-chase-dismount-combat` | **Date**: 2026-12-21 | **Spec**: [spec.md](spec.md)

## Summary

Fix the root causes preventing police cruisers from chasing, dismounting, and firing:
1. **Road-Graph Pursuit Fix (`Vehicle`, `Game`)**: Skip already-passed `start_i` waypoints in `Vehicle._ai_drive()`, track player movement smoothly in `Game._update_wanted()` without intersection-snap orbiting, include obstacle-free corridor checks with vehicle exclusions, and detect stalled/abandoned cruisers in `Game._update_cops()`.
2. **GTA Cruiser Dismount (`Game`, `Vehicle`, `A11ySpatialAudio`)**: Brake and vacate the cruiser (`has_driver = false`, `ai_enabled = false`, `braking = true`) when approaching within `19m` with LOS (on foot or vs slow/stopped vehicle `< 11 m/s`), spawn `1–2` officers on raycast-verified clear ground, play 3D screech/door audio, and speak a non-spammy NVDA cue.
3. **Star-Scaled Foot Officer Combat (`Pedestrian`)**: Enforce `1` star = arrest-only pursuit (no gunfire), `2+` stars = active gunfire across `1.4m..30.0m` with `0.35s` initial reaction delay, tactical spacing (`< 12m`), vehicle+wall obstacle avoidance (`mask = 1 | 4 | 8`), and shooting into occupied player vehicles.

## Technical Context

- **Language**: GDScript (Godot 4.7)
- **Key Files**: `scripts/vehicle.gd`, `scripts/game.gd`, `scripts/pedestrian.gd`, `scripts/accessibility/a11y_gameplay_controller.gd`, `tests/test_police_pursuit.gd`
- **Constraints**: Preserve existing save/load schema (`save_id`, `has_driver`, `ai_enabled`), avoid spawning inside walls, preserve 1-star non-lethal arrest rule per user confirmation, maintain 100% pass across all existing `tests/test_*.gd`.

## Constitution Check

- **TDD Mandatory**: Extend `tests/test_police_pursuit.gd` with failing tests for mid-block A* progression, cruiser dismount stop, 1-star no-shoot vs 2-star shoot (on foot and in vehicle) before editing production scripts.
- **Audio & Accessibility**: Ensure 3D screech/door/gunfire cues and NVDA pursuit announcements fire cleanly without spamming.
