#!/bin/sh
set -eu
GODOT_BIN="${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}"
LOG_DIR="$(pwd)/builds/validation"
mkdir -p "$LOG_DIR"
python3 tools/audit_audio.py
"$GODOT_BIN" --headless --path . --log-file "$LOG_DIR/bit-import.log" --editor --import
"$GODOT_BIN" --headless --path . --log-file "$LOG_DIR/bit-tests.log" --script tests/run.gd -- --sandbox-profile --direct-profile
"$GODOT_BIN" --headless --path . --log-file "$LOG_DIR/bit-scene-organization.log" --script tests/scene_organization.gd -- --sandbox-profile --direct-profile
"$GODOT_BIN" --headless --path . --log-file "$LOG_DIR/bit-ui-regressions.log" --script tests/ui_regressions.gd -- --sandbox-profile --direct-profile
"$GODOT_BIN" --headless --path . --log-file "$LOG_DIR/bit-playthrough.log" --script tests/playthrough.gd -- --sandbox-profile --direct-profile
"$GODOT_BIN" --headless --path . --log-file "$LOG_DIR/bit-expansion.log" --script tests/expansion.gd -- --sandbox-profile --direct-profile
"$GODOT_BIN" --headless --path . --log-file "$LOG_DIR/bit-wave-clear.log" --script tests/wave_clear.gd -- --sandbox-profile --direct-profile
"$GODOT_BIN" --headless --path . --log-file "$LOG_DIR/bit-save-lancer.log" --script tests/save_lancer.gd -- --sandbox-profile --direct-profile
"$GODOT_BIN" --headless --path . --log-file "$LOG_DIR/bit-mother.log" --script tests/swarm_mother.gd -- --sandbox-profile --direct-profile
"$GODOT_BIN" --headless --path . --log-file "$LOG_DIR/bit-shifts.log" --script tests/chaos_shifts.gd -- --sandbox-profile --direct-profile
"$GODOT_BIN" --headless --path . --log-file "$LOG_DIR/bit-prism.log" --script tests/prism_warden.gd -- --sandbox-profile --direct-profile
"$GODOT_BIN" --headless --path . --log-file "$LOG_DIR/bit-practice.log" --script tests/practice.gd -- --sandbox-profile --direct-profile
"$GODOT_BIN" --headless --path . --log-file "$LOG_DIR/bit-rush-records.log" --script tests/rush_records.gd -- --sandbox-profile
"$GODOT_BIN" --headless --path . --log-file "$LOG_DIR/bit-ghost-exchange.log" --script tests/ghost_exchange.gd -- --sandbox-profile
"$GODOT_BIN" --headless --path . --log-file "$LOG_DIR/bit-colossus.log" --script tests/scrap_colossus.gd -- --sandbox-profile --direct-profile
"$GODOT_BIN" --headless --path . --log-file "$LOG_DIR/bit-chaos-engine.log" --script tests/chaos_engine.gd -- --sandbox-profile --direct-profile
"$GODOT_BIN" --headless --path . --log-file "$LOG_DIR/bit-reports.log" --script tests/playtest_report.gd -- --sandbox-profile --direct-profile
"$GODOT_BIN" --headless --path . --log-file "$LOG_DIR/bit-variety.log" --script tests/combat_variety.gd -- --sandbox-profile --direct-profile
"$GODOT_BIN" --headless --path . --log-file "$LOG_DIR/bit-presentation.log" --script tests/presentation.gd -- --sandbox-profile --direct-profile
"$GODOT_BIN" --headless --path . --log-file "$LOG_DIR/bit-save-slots.log" --script tests/save_slots.gd -- --sandbox-profile
"$GODOT_BIN" --headless --path . --log-file "$LOG_DIR/bit-pixel-chaos.log" --script tests/pixel_chaos.gd -- --sandbox-profile --direct-profile
"$GODOT_BIN" --headless --path . --log-file "$LOG_DIR/bit-full-spectrum.log" --script tests/full_spectrum.gd -- --sandbox-profile --direct-profile
"$GODOT_BIN" --headless --path . --log-file "$LOG_DIR/bit-audio-evolution.log" --script tests/audio_evolution.gd -- --sandbox-profile --direct-profile
"$GODOT_BIN" --headless --path . --log-file "$LOG_DIR/bit-chaos-identity.log" --script tests/chaos_identity.gd -- --sandbox-profile --direct-profile
"$GODOT_BIN" --headless --path . --log-file "$LOG_DIR/bit-era-progression.log" --script tests/era_progression.gd -- --sandbox-profile --direct-profile
"$GODOT_BIN" --headless --path . --log-file "$LOG_DIR/bit-ui-journeys.log" --script tests/ui_journeys.gd -- --sandbox-profile
"$GODOT_BIN" --headless --path . --log-file "$LOG_DIR/bit-arcade-controls.log" --script tests/arcade_controls.gd -- --sandbox-profile
