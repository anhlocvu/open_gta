# Tasks: Reliable Police Cruiser Pursuit, GTA-Style Dismount & Star-Scaled Foot Combat

- [x] T001 Create SpecKit feature files (`specs/012-police-chase-dismount-combat/`) and set `.specify/feature.json`
- [x] T002 Write TDD failing tests in `tests/test_police_pursuit.gd` (mid-block A*, cruiser dismount stop, 1-star arrest-only vs 2-star shooting on foot & into vehicle)
- [x] T003 Fix `Vehicle._ai_drive()` waypoint overshoot, vehicle-aware direct chase check, and vacated cruiser braking in `scripts/vehicle.gd`
- [x] T004 Upgrade `Game._update_wanted()`, `Game._cops_can_see()`, `Game._update_cops()`, and `Game._deploy_foot_officer()` in `scripts/game.gd` + NVDA dismount cue
- [x] T005 Upgrade `Pedestrian._physics_process()` (`Mood.CHASE`) for 1-star arrest pursuit, 2+ star gunfire (`1.4m..30m`, on-foot + vehicle target), tactical spacing, and wall+car avoidance
- [x] T006 Run all `tests/test_*.gd` suites, fix any issues, run `graft build`, export Windows release `.exe`, verify `.exe --headless --quit-after 5`, and log to `GEMINI.md`
