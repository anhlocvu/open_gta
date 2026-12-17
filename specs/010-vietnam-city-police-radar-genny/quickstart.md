# Quickstart Validation Guide

## Prerequisites
- Godot `4.7.2` (`godot_console`)
- `genny 0.2.0` (`genny --version`)
- Python 3 + Pillow (optional if regenerating facade PNGs via `tools/bake_facades.py`)

## Validation Scenarios

1. **Genny Asset Generation & Loudness Verification**:
   - Run `genny render <batch.json> --quiet` for all 5 batches under `audio/batches/`.
   - Run `genny info audio/**/*.wav` to verify durations, mono/loop formats, and non-piercing sharpness (`sharp <= 2.0`, `above5k <= 3%` on tonal/loop cues).
2. **Godot Resource Import**:
   - Run `godot_console --headless --path . --import` and confirm exit code `0`.
3. **Headless Automated Test Suites**:
   - Run all `tests/test_*.gd` scripts (including expanded `test_accessibility.gd`, `test_save_and_audio.gd`, `test_game_integration.gd`, `test_harbor_feel.gd`, and new police pursuit + Vietnamese city tests) and verify `0` failures.
4. **Windows Export Verification**:
   - Re-export `Windows Desktop` preset to `export/windows/OperationChaos.exe` and verify `OperationChaos.exe --headless --quit-after 5` exits `0`.
