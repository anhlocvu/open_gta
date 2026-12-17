# Implementation Plan: Vietnamese Neighborhood Overhaul, Expanded Radar Places, Active Police Pursuit & Genny Audio Suite

**Branch**: `010-vietnam-city-police-radar-genny` | **Date**: 2026-12-17 | **Spec**: [spec.md](spec.md)

## Summary

Upgrade **Operation Chaos** (`GTA-mini`, Godot 4.7.2) across four integrated tracks:
1. **Active GTA-Style Police Pursuit**: Fix out-of-sight dispatch in `WantedSystem`, upgrade `Vehicle._ai_drive()` with `RoadGraph.astar_path()`, lateral obstacle avoidance, ramming/chase exemption against `chase_target`, and stall recovery, and add proximity backup spawning + foot-officer deployment in `Game._update_cops()`.
2. **Expanded Radar Coverage**: Unify `City.places_data()` to expose all 8 original + 4 previously unlisted (`Harbor Pier`, `Central Park`, `Saigon Landmark`, `Army Airfield`) + 6 new Vietnamese venues (18 places total), sync `Radar._draw()` dynamically, and surface uncollected military crates in `Category.LOOT`.
3. **Vietnamese Neighborhood & 6 New Interactive Venues**: Infuse Vietnamese shophouse/street aesthetics (`Palette`, `ProcTex`, `tools/bake_facades.py`, `City`, `Game.district_name()`) and build `Pho Saigon`, `Street Cafe`, `Ben Thanh Market`, `Jade Pagoda`, `Petrol Station`, and `Corner Mart` with unobstructed `CityNavBuilder` portals and interactive gameplay services.
4. **Genny Offline Audio Suite**: Render curated WAV sound effects, loops, vehicles, ambiences, and UI/A11y cues via `genny` batches (`audio/batches/*.json` -> `audio/...`) and wire them into `A11ySpatialAudio` and `CityAudio` with `AudioStreamWAV` loading + fallback.

## Technical Context

**Language/Version**: GDScript (Godot 4.7.2 stable), Python 3 (`tools/bake_facades.py`), JSON (`genny 0.2.0`)  
**Primary Dependencies**: `genny` CLI (authoring-time WAV synthesis), NVDA ClassDB (`libgdnvda`), `RoadGraph`, `CityNavBuilder`, `A11ySpatialAudio`, `A11yRadar`  
**Testing**: Headless `godot_console --headless --path . --script tests/test_*.gd`  
**Target Platform**: Windows Desktop (`OperationChaos.exe` + `.pck`)  
**Performance Goals**: Keep `City` draw calls batched via `_mesh_box` `MultiMeshInstance3D`; reuse preloaded/cached `AudioStreamWAV` instances across existing audio pools without per-frame allocations.

## Constitution Check

- **NVDA-Only Accessibility**: All new venues, district transitions, service prompts, and police dispatch states MUST emit clear NVDA announcements via `A11yUIHelper` without re-enabling SAPI or AccessKit.
- **Immutability & Clean Modularity**: Keep `City`, `CityNavBuilder`, `A11yRadar`, `WantedSystem`, `Vehicle`, `Game`, `A11ySpatialAudio`, and `CityAudio` cleanly separated by responsibility; no circular dependencies.
- **Test-First Verification**: Write/update headless tests covering police pursuit, expanded radar places, new venue clearance/interactions, and `genny` WAV asset loading before finalizing.

## Project Structure & Planned File Touches

### Planning & Audio Specs (New)
- `specs/010-vietnam-city-police-radar-genny/` (`spec.md`, `plan.md`, `research.md`, `data-model.md`, `quickstart.md`, `tasks.md`)
- `audio/batches/*.json` + rendered `.wav` files under `audio/sfx/`, `audio/vehicles/`, `audio/ambience/`, `audio/ui/`

### Core Gameplay & World (Modify)
- `scripts/wanted_system.gd`: Record `last_seen` & `_search` window in `report()` on crime position.
- `scripts/vehicle.gd`: Upgrade `_ai_drive()` with A* pathing, multi-ray traffic/wall steering, chase-target ramming exemption, and reverse-turn stall recovery.
- `scripts/pedestrian.gd`: Support police cruiser-deployed foot officers pursuing and attacking/arresting wanted players.
- `scripts/game.gd`: Dispatch crime position on `_report()`, spawn/redeploy nearby police backup + foot officers in `_update_cops()`, Vietnamese district names in `district_name()`, and interactive services for the 6 new venues (`_use_pho`, `_use_cafe`, `_use_market`, `_use_pagoda`, `_use_mart`, petrol station pad check).
- `scripts/city.gd`, `scripts/city_nav_builder.gd`: Add `places_data()`, fix `cop_spawns` Y height (`0.35`), build the 6 new Vietnamese venues + Vietnamese street/shophouse styling + tropical trees + market/cafe props, and register `CityNavBuilder` nav zones & portals.
- `scripts/palette.gd`, `scripts/proc_tex.gd`, `tools/bake_facades.py`: Add Vietnamese ochre plaster, teal/pastel facades, and terracotta tile roof materials/textures.
- `scripts/accessibility/a11y_radar.gd`, `scripts/radar.gd`: Read places dynamically from `City.places_data()`, include uncollected military crates in `Category.LOOT`, and sync visual radar blips.
- `scripts/accessibility/a11y_spatial_audio.gd`, `scripts/city_audio.gd`: Load `genny`-generated WAV assets (plus multi-variant footsteps/shots, new market/pagoda/park ambiences) with `LOOP_FORWARD` and safe fallback.
- `tests/`: Update `test_accessibility.gd` place count & add comprehensive tests for police pursuit, expanded radar, Vietnamese venues, and `genny` WAV loading.
