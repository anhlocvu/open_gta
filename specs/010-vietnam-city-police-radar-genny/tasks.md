# Tasks: Vietnamese Neighborhood Overhaul, Expanded Radar Places, Active Police Pursuit & Genny Audio Suite

**Input**: Design documents from `/specs/010-vietnam-city-police-radar-genny/`  
**Prerequisites**: `plan.md`, `spec.md`, `research.md`, `data-model.md`, `quickstart.md`

## Phase 1: Setup & Audio Rendering (`genny`)

- [x] T001 Create `audio/batches/` specs (`sfx_combat.json`, `sfx_world.json`, `vehicles.json`, `ambience.json`, `ui_a11y.json`) using verified `genny 0.2.0` catalog names and parameters
- [x] T002 Render all `.wav` assets to `audio/sfx/`, `audio/vehicles/`, `audio/ambience/`, `audio/ui/` via `genny render` and verify levels/sharpness via `genny info`

## Phase 2: TDD Test Updates (Write Failing/Verification Tests First)

- [x] T003 [US1] Add police pursuit & dispatch tests in `tests/test_police_pursuit.gd` (out-of-sight crime dispatch, A* chase velocity > 5 m/s, traffic/wall avoidance, cop backup & foot officer deployment)
- [x] T004 [US2] [US3] Update `tests/test_accessibility.gd` expected `Category.PLACES` count (`18` landmarks) + crate loot + Auto-Walk/Auto-Drive arrival checks for new venues
- [x] T005 [US3] [US4] Add Vietnamese city venues & `genny` WAV loading tests in `tests/test_vietnam_city_and_audio.gd` (static clearance at all 6 new venues, venue service effects, WAV asset presence & `LOOP_FORWARD` loop checks)

## Phase 3: User Story 1 - Active Police Pursuit & Dispatch (Priority: P1)

- [x] T006 [US1] Update `WantedSystem.report()` in `scripts/wanted_system.gd` to record `crime_pos` (`last_seen`) and initialize `_search` window whenever `stars > 0`
- [x] T007 [US1] Upgrade `Vehicle._ai_drive()` in `scripts/vehicle.gd` with `RoadGraph.astar_path()`, lateral obstacle avoidance, chase-target ramming exemption, red-light bypass on chase, and reverse-turn stall recovery
- [x] T008 [US1] Fix `cop_spawns` spawn height (`0.35`) in `scripts/city.gd`, pass crime `pos` in `Game._report()`, add proximity cruiser redeployment & armed foot-officer deployment in `scripts/game.gd`, and allow officer pursuit shooting/chase in `scripts/pedestrian.gd`

## Phase 4: User Story 2 & 3 - Vietnamese Neighborhood, 6 New Venues & Expanded Radar (Priority: P1/P2)

- [x] T009 [P] [US3] Add Vietnamese shophouse & terracotta roof textures/materials in `scripts/palette.gd`, `scripts/proc_tex.gd`, and `tools/bake_facades.py`
- [x] T010 [US2] [US3] Build `Pho Saigon`, `Street Cafe`, `Ben Thanh Market`, `Jade Pagoda`, `Petrol Station`, `Corner Mart`, tropical tree/stall props, and unified `City.places_data()` (18 places) in `scripts/city.gd`
- [x] T011 [US2] [US3] Register nav zones & doorway/apron portals for all new venues and `Central Park` / `Harbor Pier` / `Saigon Landmark` / `Army Airfield` in `scripts/city_nav_builder.gd`
- [x] T012 [US2] Update `A11yRadar` (`scripts/accessibility/a11y_radar.gd`) and `Radar` (`scripts/radar.gd`) to consume `City.places_data()` dynamically and include `crate_spawns` in `Category.LOOT`
- [x] T013 [US3] Wire Vietnamese district names and interactive services for the 6 new venues (`_use_pho`, `_use_cafe`, `_use_market`, `_use_pagoda`, `_use_mart`, petrol pad) in `scripts/game.gd` and `scripts/player.gd`

## Phase 5: User Story 4 - Genny Audio Integration (Priority: P2)

- [x] T014 [US4] Update `A11ySpatialAudio` (`scripts/accessibility/a11y_spatial_audio.gd`) to load `genny` WAV assets (multi-variant shots/footsteps, mono 3D, `LOOP_FORWARD` engines/sirens/ambiences, new market/pagoda/park zones) with safe fallback
- [x] T015 [US4] Update `CityAudio` (`scripts/city_audio.gd`) to use `genny` `player_engine_loop.wav`, `step_*.wav`, and `wanted_stinger.wav` with safe fallback

## Phase 6: Verification, Export & Documentation

- [x] T016 Run `godot_console --headless --path . --import` and all `tests/test_*.gd` suites (0 failures)
- [x] T017 Export Windows Desktop release (`export/windows/OperationChaos.exe`) and verify `--headless --quit-after 5`
- [x] T018 Update `GEMINI.md` project log with detailed implementation notes and verified test counts
