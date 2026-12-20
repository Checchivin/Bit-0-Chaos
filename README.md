# Bit-O-Chaos

Bit-O-Chaos is an endless arcade shooter for desktop. Clear waves, spend Bits on permanent upgrades, and unlock seven visual and audio eras. The current source version is **0.6.0-seven-eras**. The project uses Godot's Compatibility renderer and a fixed 60 Hz simulation. [Game Design and Build Plan](https://chatgpt.com/space/page_29e34cbfa0bc819193c0c505cd644bc2)

## Run from source

Open `project.godot` in **Godot 4.7.stable.official.5b4e0cb0f**, let the editor import the project, and press F5. Choose **Start run** on a fresh install to create your first Monochrome pilot and enter Wave 1. You can change Settings beforehand. Returning players open on the last valid pilot and can continue the saved wave or boss. On macOS, you can also run Godot from the project root.

```sh
GODOT_BIN=/Applications/Godot.app/Contents/MacOS/Godot
"$GODOT_BIN" --headless --editor --path . --import
"$GODOT_BIN" --path .
```

| Action | Keyboard | Gamepad |
| --- | --- | --- |
| Move | WASD or arrow keys along the current rail | D-pad or left stick |
| Fire cannon | Hold Space | Hold South / A |
| Pulse | Shift | West / X |
| Pause | Escape | Start / Menu |
| Confirm | Enter or Space | South / A |
| Back | Escape | East / B |
| Restore bindings | F10 | Settings → Restore defaults |

Settings groups input remapping, auto-fire and deadzone under **Controls**, the three volume levels under **Audio**, and fullscreen, background detail and reduced effects under **Display and effects**. Pause stays frozen as you navigate Settings. Choose **Resume** to return to flight.

Combat keeps Hull, Pulse, targets and score outside the square field. The active rail is marked at its edge. After a Chaos shift, release held movement and Fire to continue. New pilots receive short prompts that follow their active device and bindings.

## Progression

Clear every enemy to finish a wave. Missed enemies return from the entrance edge with their remaining health. Hangar upgrades improve Hull, Weapons, and Chaos Core. An automatic Chaos shift after wave 5 moves the ship to another rail, and movement follows the new screen orientation. Bosses follow every tenth wave, with Chaos Engine replacing the regular boss every hundredth wave. **Boss practice** lets you choose Swarm Mother, Prism Warden, Scrap Colossus, or Chaos Engine, plus a rail and starting strength.

Each ERA after Monochrome requires a boss milestone in a regular run and enough purchased upgrade ranks. Both conditions persist across runs and can be met in either order. Each track contributes up to 28 ranks. Practice leaves regular progression intact. The Hangar shows each unlock requirement separately and lets you select any earned ERA under **Appearance**. Auto follows the latest earned look. Selecting an earlier look keeps it pinned while you keep earning later eras.

In the Hangar, focus Hull, Weapons or Chaos Core to inspect the current layered ship and the next rank’s cost, stat change and visual milestone. Confirm an affordable track to focus its Buy action, then confirm again to purchase. At a mid-run stop, choose **Continue to wave N** whenever you are ready. New era reveals compare your actual ship before and after the unlock.

| ERA | Defeat boss after wave | Required contributing ranks |
| --- | ---: | ---: |
| Monochrome | — | 0 |
| First Signal | 10 | 6 |
| Color Arcade | 30 | 18 |
| Pixel Chaos | 60 | 33 |
| Full Spectrum | 80 | 42 |
| Neon Overdrive | 100 | 51 |
| Chaos Ascendant | 200 | 84 |

[Seven-ERA art comparison](docs/seven-era-art-proof.png) · [Enemy art comparison](docs/chaos-enemy-proof.png) · [Seven-ERA audio preview](docs/audio-preview.wav)

## Saves and playtest reports

**Pilots** shows three numbered slots and an **Original save** entry when a pre-slot profile exists. To delete a pilot, choose **Manage pilot**, select it, and confirm the named deletion. Its data goes to a local recovery archive. A damaged or incompatible pilot has a recovery screen with **Retry load**.

**Continue wave N** and **Continue boss encounter** restore the committed encounter boundary. **New run** asks before replacing that boundary and keeps permanent progress. Normal pilot data lives in Godot’s `user://` directory. The original uses `profile-v1.json` and numbered slots use `saves/slot-N/profile-v1.json`. Pilot data retains a recovery backup. Pre-pilot settings live separately and carry into newly created pilots.

Use **Settings → Playtest reporting → Open reports folder** to collect the local text and JSON reports for the selected save. For a balance report, include your platform, wave and boss, reproduction steps, and the session report. For fresh progression, create a new slot before starting.

## Private playtest packages

The current share-ready packages are **0.6.0-playtest.1** for Windows x64 and universal macOS. Extract the platform ZIP and read `README-FIRST.txt`. The package includes launch steps, build metadata, and engine notices. Godot is required only for source development. [Playtest downloads](builds/playtest/0.6.0-playtest.1/)

For Discord attachment limits, use the platform folder under `discord-parts/`. Share its `START-HERE-*.zip` and every accompanying `.partNNN` file. The included helper verifies the combined ZIP before extracting it. `DISCORD-POST.txt` is the prepared message for testers, and `SHA256SUMS.txt` records the full-download checksums. [Package manifest](builds/playtest/0.6.0-playtest.1/BUILD-MANIFEST.json)

To rebuild both packages on macOS, install the matching Godot `4.7.stable` export templates and run the commands from the project root.

```sh
GODOT_BIN=/Applications/Godot.app/Contents/MacOS/Godot
PLAYTEST_DIR="$PWD/builds/playtest/0.6.0-playtest.1"
mkdir -p "$PLAYTEST_DIR/windows" "$PLAYTEST_DIR/macos"
"$GODOT_BIN" --headless --editor --path . --import
"$GODOT_BIN" --headless --path . --export-release "Windows x64" "$PLAYTEST_DIR/windows/Bit-O-Chaos.exe"
"$GODOT_BIN" --headless --path . --export-release "macOS playtest" "$PLAYTEST_DIR/macos/Bit-O-Chaos.app"
python3 tools/package-playtest.py
```

The packaging script checks both exported resource packs and starts the macOS release runtime in headless mode. It ad-hoc signs the Mac app and produces the platform ZIPs, Discord parts, and checksums. The separate local development bundle can be recreated with `tools/build-dev.sh` after importing the project.

## Development and validation

- Run `tools/check.sh` from the project root. Set `GODOT_BIN` for another engine location. Godot logs go to `builds/validation/` and the contact sheet to `builds/art-contact-sheet.png`. Tests use project-local sandbox saves.
- Balance data lives in `resources/balance.json`. Application coordination is in `scripts/core/main.gd`; run state, profiles, saves and reports are in `scripts/core/`. Combat is in `scripts/combat/`, with boss behavior in `scripts/combat/bosses/`. Input/audio, HUD/menu presentation, player presentation, and shared pixel visuals live in `scripts/input/`, `scripts/audio/`, `scripts/ui/`, `scripts/player/`, and `scripts/presentation/` respectively.

## Editing guide

Open `scenes/main.tscn` to inspect the saved `Playfield`, `HUD`, title artwork, dimmer, pilot preview, menu shell, and chaos transition before pressing Play. The arena composition is `scenes/arena.tscn`; the reusable ship and its `Engine`, `Hull`, and `Weapon` layers are `scenes/player/player_ship.tscn`. HUD layout and preview values are in `scenes/ui/flight_hud.tscn`, and stable menu structure is in `scenes/ui/menu_shell.tscn`.

Enemy presentation is in `scenes/enemy.tscn`; combat lifecycle and wave rules are in `scripts/combat/`, and boss behavior is in `scripts/combat/bosses/` rather than the UI controller. Projectiles, hostile shots, temporary effects, wave spawns, and menu entries appear only at runtime in the Remote tree. Move the saved `Hull` group in the ship/HUD scene to adjust the authored group; runtime updates change values and visibility but do not replace authored layout positions.

The flight HUD’s local `Hull` and `Pulse` groups own their captions, values, bars, warnings and dividers. The shop/Hangar list is `Menu/Shell/ScrollContainer/MenuBox`; its Continue or Back action is the saved `Menu/Shell/Footer` outside the scroll clip. Edit `scripts/ui/flight_hud.gd` for display-only updates and `scripts/core/main.gd` for routing/state. Stable action IDs are stored on generated Buttons and `menu_nodes()` includes both visible action containers for tests.

Original pixel-art source is `tools/make_art.py` plus `tools/chaos_enemies.py`; regenerate with `python3 tools/make_art.py`, then inspect `docs/seven-era-art-proof.png` and `docs/chaos-enemy-proof.png`. Late-era boss silhouettes intentionally differ in construction across `assets/sprites/era_04`–`era_06`; do not hand-edit generated PNGs.
- Run `python3 tools/make_art.py` or `python3 tools/make_audio.py` to regenerate the original sprites or audio. The asset manifests record provenance and runtime metadata. Import the project again and run the checks after regenerating assets.
- Run Godot headless with `--script tools/art_proof.gd`, `tools/enemy_identity_proof.gd`, or `tools/title_proof.gd` to generate visual proofs. The title tool accepts `-- --sandbox-profile`. Run `tools/presentation_preview.gd` with the graphical Godot display driver to capture the live screens. The UI proof tools write to `builds/ui-proofs/`.
- Portable Git history is in `milestones/source-history.bundle`. To inspect it, clone the bundle into a new directory.

[Validation and remaining playtests](docs/VALIDATION.md) · [Godot license](docs/GODOT-LICENSE.txt) · [Third-party notices](docs/GODOT-THIRD-PARTY.json)
