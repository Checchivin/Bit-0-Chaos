# Validation

## UI redesign source validation

The pinned Godot 4.7 build passed **3,716 checks across 22 suites**, including **52 UI journey checks**, using `GODOT_BIN=/Applications/Godot.app/Contents/MacOS/Godot sh tools/check.sh` in an isolated project copy. The UI journey exercises the normal main scene and isolated pilots, first launch through Wave 5 and its rail shift, remembered-pilot reload, checkpoint and new-run confirmation, nested pause settings, remap conflicts, reconnect gating, death, Hangar previews, and confirmed pilot deletion. The existing suites also exercise legacy recovery, failed saves and rewards, all seven eras on four rails, both unlock orders, pinned appearances, reporting, and practice retries. [Full check output](../builds/validation/ui-redesign-checks.log)

The startup journey also ran without sandbox command-line flags using injected temporary storage. The native gameplay and save-selection smoke scripts passed in source mode. The resource smoke script passed all **361 checks** in source mode, and the title proof passed its focus and layout assertions.

The Compatibility renderer captured and displayed the 1100 × 860 native layout. Resized windows at 1280 × 960, 1920 × 1080, and 2560 × 1440 kept the 1× logical canvas. On the 3360 × 2100 macOS fullscreen display, Godot rendered the 2200 × 1720 canvas at 2×. The captures include the title, Home, Pilots, Hangar, flight, Pause, a boss briefing and live boss, a reduced-effects shift, practice, Signal lost, Controls, all four rails, and fullscreen. [Graphical captures and title proofs](../builds/ui-proofs/)

Keyboard, gamepad buttons and stick axes were exercised with synthetic events. Physical controller reconnect, cabinet hardware and listening checks still require hands-on verification.

## Playtest build 0.6.0-playtest.1

- Both release presets were rebuilt in a fresh project copy. The resulting resource packs each passed 361 smoke checks with the matching Godot engine. Checks cover fresh saves, combat, boss-gated progression, reload, 210 sprite sheets, 140 audio files, and seven-era menu layout.
- The universal macOS app passed headless startup and ad-hoc signature verification.
- Both full ZIPs passed integrity and SHA-256 checks. Reassembling the Discord parts reproduced the same hashes.

Native Windows launch and the Windows reassembly helper need a Windows test. On-screen readability, physical controllers, audio mixing, fresh-save balance, and long-session performance need further desktop playtesting. [Build manifest](../builds/playtest/0.6.0-playtest.1/BUILD-MANIFEST.json)

## Artwork, menu and flight readability milestone

The source baseline at `95287fd` passed the existing Godot 4.7 runner before this milestone. The final local run used `GODOT_BIN=/Applications/Godot.app/Contents/MacOS/Godot sh tools/check.sh` and passed 3,752 checks with zero failures, including the 162-check audio audit, the 15 scene-organization checks, 13 new UI-regression checks, and eight late-era art geometry checks. The expected injected save-write diagnostics, macOS certificate warning, and ObjectDB leak warning from the wave-clear path remain warnings rather than failed checks.

New regression coverage is in `tests/ui_regressions.gd`: stable lesson keys and portrait expiry, paused/practice lesson hiding, low-Hull warning and independent meter styles, non-overlapping local text bounds, fixed Wave 5 footer placement, and large-rank Hangar status. Existing UI journey and presentation suites were updated to search both `menu_box` and the saved footer. `tests/presentation.gd` also measures first-frame opaque-mask IOU for Full Spectrum, Neon Overdrive and Chaos Ascendant boss construction.

Late-era boss source changes are limited to `tools/make_art.py` and regenerated `assets/sprites/era_05/` and `assets/sprites/era_06/` boss sheets. The runtime paths, 96×96 grids, frame counts, pivots and audio files were preserved. The graphical Godot proof tools and live `tools/presentation_preview.gd` captures could not be rerun in this environment because standalone Godot launches intermittently crash in the local Metal/SPIR-V path after import; existing baseline captures remain in `builds/ui-proofs/`. Physical controller, audio listening and fullscreen visual inspection remain unverified.
