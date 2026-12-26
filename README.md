# Bit-O-Chaos

Bit-O-Chaos is an endless arcade shooter for desktop. Clear waves, spend Bits on permanent upgrades, and unlock seven visual and audio eras. The current source version is **0.6.0-playtest.2**. The project uses Godot's Compatibility renderer and a fixed 60 Hz simulation. [Game Design and Build Plan](https://chatgpt.com/space/page_29e34cbfa0bc819193c0c505cd644bc2)

## Run from source

Open `project.godot` in **Godot 4.7.stable.official.5b4e0cb0f**, let the editor import the project, and press F5. Choose an existing pilot or select **Create pilot**, enter a name and choose **Done** to reach the title screen. The last pilot is highlighted on launch. You can change Settings before choosing a pilot. Choose **Start run** to enter Wave 1 or continue a saved wave or boss. On macOS, you can also run Godot from the project root.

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

### Arcade sticks and buttons

Choose **Settings → Controls → Arcade setup** from pilot selection to set defaults for new pilots, or open it from an existing pilot for that pilot alone. Follow the eight prompts. Center the stick and release each button between prompts. Fire also confirms. Either assign a separate Back button or repeat Pause. The last prompt saves all eight inputs together. Escape or holding B and pressing Start cancels setup. F10 restores the defaults.

The game accepts keyboard encoders, D-pads, gamepad buttons and signed joystick axes from any recognized controller slot. All devices control the same ship. A gamepad setup keeps the keyboard bindings, and a keyboard setup keeps the pad bindings. For hardware that [Godot's gamepad mappings](https://docs.godotengine.org/en/stable/tutorials/inputs/controllers_gamepads_joysticks.html) do not recognize, try the board's XInput mode, a Steam Input gamepad layout or an encoder that sends the default keys.

Combat keeps Hull, Pulse, targets and score outside the square field. The active rail is marked at its edge. After a Chaos shift, release held movement and Fire to continue. New pilots receive short prompts that follow their active device and bindings.

## Progression

Clear every enemy to finish a wave. The wave-clear banner appears above the action. Every five waves, the Upgrades screen shows the Bits you banked and your progress toward the next era. Missed enemies return from the entrance edge with their remaining health. Hangar upgrades improve Hull, Weapons, and Chaos Core. An automatic Chaos shift after wave 5 moves the ship to another rail, and movement follows the new screen orientation. Bosses follow every tenth wave, with Chaos Engine replacing the regular boss every hundredth wave. **Boss practice** lets you choose Swarm Mother, Prism Warden, Scrap Colossus, or Chaos Engine, plus a rail and starting strength.

In **Practice Setup**, use Left or Right anywhere on the screen, or select **Era** to cycle through this pilot’s unlocked eras. The boss portrait and music change immediately. The fight uses the same era for the ship, enemies, effects, HUD and soundtrack. Retries keep it. **Exit practice** or return to the title to restore the pilot’s usual era. Practice leaves the saved era and checkpoint untouched.

Choose **Boss Practice → Boss Rush** for a timed run through Swarm Mother, Prism Warden, Scrap Colossus and Chaos Engine in that order. Pick one strength, rail and unlocked era for all four fights. Clear any remaining escorts to advance. Between bosses, incoming shots clear and you have 1.6 seconds to reposition. Hull and Pulse cooldown carry over. The timer includes these introductions and stops while paused.

Choose **Start Rush** to fly solo. Your fastest full clear records a ghost for that pilot, era and strength. Choose **Race PB Ghost** to race it on any rail. If your best predates ghost recording, tie or beat it to unlock the race. Times and ghosts stay in the separate Boss Rush leaderboard file.

The translucent ship marked **PB** replays your recorded movement, ship appearance, cannon flashes and Pulse cues. It cannot be hit or affect combat. Your ship keeps its current upgrades. The race uses the recorded attack seed, and bosses still react to your actions. The HUD shows which boss the ghost has reached and its finish time. You can keep fighting after the ghost finishes.

Defeat all four on one hull to complete the rush. Both retry options start from the first boss with full Hull and Pulse ready. In solo mode, repeat the same attack patterns or roll new ones. **Retry Ghost Race** always loads your fastest recording, including a new best you just set. **Solo Rush / New Patterns** returns to solo play. Boss Rush leaves your Bits, score, best wave, unlocks and regular checkpoint unchanged.

Each **split** is the total time when you clear a boss and its escorts. The banner and HUD compare it with the same point in the selected ghost’s run or, when flying solo, your own best for that era and strength. **Ahead** means you cleared it faster, **behind** means slower, and **even** means a tie to the hundredth. The HUD counts down to the next target split, then shows how far you’ve passed it. The results table also shows each **leg time**, measured from the previous clear and including the next boss introduction.

On a first solo attempt the HUD shows the current leg timer. Older personal bests still count as finish targets. Match or beat one to add its missing split comparisons. A new best becomes the target on your next solo or PB attempt.

[See the split breakdown from a test run](docs/rush-splits.png)

Open **Leaderboard** in Boss Rush setup or on the results screen. **My times** shows your five fastest clears for the selected era and wave strength, including your starting rail and the gap to your best. **Local pilots** ranks each pilot’s fastest clear on this device. Equal times share a rank. On both boards the bottom row shows your best across all five strengths in the selected era. Use Up and Down to choose a filter and Left and Right to change it. Browsing leaves your next rush settings intact.

To challenge another pilot, choose an unlocked era and strength, then switch **Board** to **Local Pilots**. Move down to a row marked **Race** and press Enter or the controller’s confirm button, or click the row. **You** marks your own pilot. A dash means there’s no playable recording. You can race before setting a time yourself.

The race uses your ship and selected starting rail. The tag under a ghost uses the first two characters of its pilot’s name. Unnamed pilots keep **P1**, **P2**, **P3** or **OG**. **Rematch** repeats the same opponent, even if you just set a personal best. Only your own leaderboard can change. [Preview local ghost selection with sample times](docs/rush-local-ghosts.png)

Only a full four-boss clear counts. Times are rounded to hundredths of a second and stored separately in `profile-v1.json.boss-rush.json` beside each pilot’s save. Deleting a pilot archives its times too. Earlier rushes have no saved times.

[See a ghost race in action](docs/rush-ghost.png) · [Preview the leaderboard with sample times](docs/rush-leaderboard.png)

### Race an imported ghost

In **Boss Rush → Leaderboard**, set **Board** to **Friends**. Choose an unlocked era and wave strength. Each imported recording gets its own row, even when two pilots use the same name. Finish times rank fastest first, and ties share a rank across pages. The trophy shows your personal best. The bottom row shows the fastest imported ghost at each strength for that era.

Move down from **Board** or hover over a ghost to compare its finish with your personal best at the selected era and strength. The table shows the **leg** for each boss and the **split** from the start of the rush. **Split gap** tells you how far ahead or behind your best run was at each clear. **Even** means both runs reached that split in the same hundredth of a second.

Both PB columns come from your fastest complete run. If your record predates split tracking, you can still compare the finish. Dashes mark missing times. You can review the ghost and race even without a personal best. Move back to the filters to see the fastest ghosts across all five strengths.

Press Enter or confirm, or click the highlighted row to race. For more than four recordings, use Left and Right on a row or select **Page**. The race uses the selected recording’s patterns and split times with your own ship and starting rail. Choose **Leaderboard** after the race to return to that recording, or **Rematch** to race it again.

[Friends leaderboard](docs/rush-friends.png) · [Pre-race comparison with sample times](docs/rush-comparison.png)

### Practice one boss against a friend

On the **Friends** board, click **Train** beside a recording or highlight the pilot and press the Pulse button (**Shift** or **X** by default). **Leg gap** compares each boss time from your fastest complete rush with the ghost’s time. **PB gap** compares your best single-boss practice time with that same ghost. Select a boss with Up and Down and press Enter or confirm, or click its row. Escape or Back returns to the pilot list.

You start with full hull and Pulse ready, using your ship and chosen rail. The ghost picks up at the previous boss clear, and you start at its position. The timer starts at zero and includes the original intro for bosses two through four. The HUD counts down to the ghost’s leg time. You can keep fighting after it finishes.

**Retry** repeats the same fight. **Choose another split** returns to the same recording and selected boss. Single-boss practice gives no rewards and leaves your campaign and full-rush records unchanged.

[Choose a boss](docs/rush-training.png) · [Practice results with sample times](docs/rush-training-result.png)

### Track ghost practice bests

Each pilot keeps their fastest ghost practice clear for each boss, era and wave strength. A clear counts even if the ghost finishes first. Times are rounded to hundredths of a second. Changing ghosts or starting rails keeps the same personal best. The HUD shows your previous best, and the results show how much you improved or missed it by.

Choose **Practice PBs** on the results screen or go to **Boss Rush → Leaderboard** and set **Board** to **Practice PBs**. Pick an era and strength to see all four bosses. **Train PB** shows your fastest practice clear. **Rush leg** shows the corresponding time from your fastest complete rush. Dashes mark missing times. The boss icons along the bottom light up as you clear each boss across the five strengths.

### Race your own practice ghost

On **Practice PBs**, select a boss marked **Race** and press Enter or confirm, or click its row. From the **Board** filter, press Down to reach the first available ghost. Left takes you back to the filters. Opening **Practice PBs** after a fight highlights that boss when a recording is available.

Your ghost carries a **PB** tag and replays your best run’s movement, shots and Pulse cues. You start at the recorded position with the same boss pattern, your current ship and your chosen rail. A faster clear replaces that boss’s time and ghost together. Select **Race latest PB ghost** on the results screen to challenge your new best immediately.

**Time** marks a best without a recording. Tie or beat it through **Friends → Train** or **Local Practice** to add a ghost. Once a recording exists, ties keep it. Practice times and ghosts stay in the pilot’s local `.ghost-practice.json` file. Removing an imported ghost leaves your own recordings available. Practice races leave campaign progress and full-rush records unchanged.

[Practice PBs with sample times](docs/rush-practice-bests.png) · [Racing a practice ghost](docs/rush-practice-ghost.png) · [Practice ghost results](docs/rush-practice-ghost-result.png)

### Race another local pilot’s practice ghost

In **Boss Rush → Leaderboard**, set **Board** to **Local Practice**. Choose an unlocked era and wave strength, then use **Boss** to cycle through the four fights. The icons below the standings show how many rival ghosts are available for each boss.

Each pilot gets one row for their fastest practice clear. Tied times share a rank. **Slot** distinguishes pilots with the same name, with **OG** for the original save. **You** marks your time and **Time** marks a rival without a recording.

Press Down from **Boss** to highlight a rival marked **Race**. If you have a practice best, the board shows your gap to that rival. Press Enter or confirm, or click the row to race. Left returns to the boss filter. You can race before setting your first time, even if you have no imported ghosts.

You keep your ship and rail and start at the rival’s recorded position with their boss pattern. Only your practice best and ghost can change. **Rematch** repeats the same recording. **Local Practice** returns to the selected boss and rival in the updated standings.

[Local practice leaderboard with sample times](docs/rush-local-practice.png) · [Race a local pilot](docs/rush-local-practice-fight.png) · [Race results](docs/rush-local-practice-result.png)

### Race friends’ imported practice ghosts

In **Boss Rush → Leaderboard**, set **Board** to **Practice Friends**. Choose an unlocked era, wave strength and boss. The four boss icons show how many practice ghosts you’ve imported for each fight at that era and strength. Each recording has its own row, with the fastest first. Tied times share a rank.

Press Down from **Boss** or hover over a friend to compare all four bosses at once. The table shows your practice best, your friend’s time and your gap on each fight. The **Ahead**, **Even** and **Behind** counts include only bosses where both of you have a time. Dashes mark missing times. Move back to the filters to see import counts again.

**Race from the comparison** by clicking any boss row marked **Race**. To keep a friend selected while you move the pointer, click **Bosses** beside their name. On keyboard or controller, highlight the friend and press Pulse (**Shift** or **X** by default). Use Up and Down to choose a boss, then press Enter or confirm to race. Escape or Back returns to the pilot list. Navigation skips bosses without an imported ghost. You can race before setting your first time.

The pilot list’s **Race** action still starts the exact recording you highlighted. For each other boss, the comparison uses the fastest imported ghost with the same pilot name, era and wave strength. Practice files identify friends by pilot name alone, so friends who share a name can appear together in one comparison. For more than four ghosts, use Left or Right on a pilot or select **Page**.

Open **Ghost Exchange** from this board to import a practice recording. When you return, the board highlights the new ghost if its era is unlocked. After a comparison race, choose **Practice Friends** to return to the boss you just raced and pick another fight. **Rematch** repeats the exact recording.

[Compare practice ghosts](docs/practice-friends.png) · [Choose a boss](docs/practice-friends-bosses.png) · [Updated gaps after a new best](docs/practice-friends-return.png)

### Race all four practice ghosts

On **Practice Friends**, choose **Bosses** beside a friend, then click **Race All** above the comparison. With a keyboard or controller, highlight the pilot, press Pulse (**Shift** or **X** by default), move Up or Down to **Race All** and confirm. The button shows the combined target for the four displayed ghosts. If any are missing for this era and wave strength, it shows how many you have. You can still race the available bosses individually.

The fights run back to back in Boss Rush order. Each starts with full hull, Pulse ready and the recorded ghost’s starting position and boss pattern. You keep your ship and rail. The clock adds up your four practice times. Each handoff shows your cumulative gap, and the countdown tracks the current ghost.

Every clear can improve that boss’s practice PB, even if you lose later. A loss ends the series. The combined time stays off the regular Boss Rush leaderboard and campaign progress stays unchanged. Choose **Rematch All** to race the same recordings again or **Practice Friends** to return to the comparison.

[Race All](docs/practice-friends-all.png) · [Between bosses](docs/practice-friends-all-split.png) · [Series results](docs/practice-friends-all-result.png)

### Track Race All personal bests

Choose **Race All PBs** on the results screen or set **Board** to **Race All PBs** in **Boss Rush → Leaderboard**. Pick an era and wave strength to see your fastest four-boss finish against each friend. The **Ghosts** column shows the combined target you raced when you set that best. **Your Gap** shows how far ahead or behind you finished. The bottom row shows your fastest time at each strength in the selected era.

Only a complete series counts, even if the ghosts finish faster. The game keeps your original record on a tie. The **Race All** button in **Practice Friends** shows your best alongside the current target, which can change when you import new ghosts.

Each local pilot has a separate `.race-all.json` file. Records follow the friend's exported pilot name across updated or removed imports. Friends with the same name share one entry for that era and strength. Tracking starts with your next complete series. Individual boss PBs can come from different runs and never get added together to create a Race All record.

[Race All personal bests with sample times](docs/race-all-pbs.png)

### Share a single-boss practice ghost

1. Open **Boss Rush → Leaderboard** and choose the era and wave strength of your practice best. In **Ghost Exchange**, highlight **Event** and use Left or Right to choose a boss.
2. Choose **Export practice PB** and send the saved `.bocghost` file to a friend. The filename includes your pilot, boss, era and strength. If you only have a time, tie or beat it in ghost practice to record a replay.
3. Your friend can choose **Import ghost** from any event. The game selects the matching boss and shows the imported pilot, era, strength, time and gap to their own best for that fight. **Race** starts just that boss. A first-time player can race without a personal best once the era is unlocked.

To revisit an import, select the boss under **Event** and cycle through **Friend**. You race with your own ship and rail, starting at the recorded position. **Rematch** repeats that recording. **Ghost Exchange** on the results screen returns to the same opponent so you can send back an improved time.

Each practice file carries one pilot name, boss, era, wave strength, finish time, ship ranks, pattern seed, timing and movement with firing and Pulse cues. Practice imports stay with the receiving pilot in a separate `.practice-friends.json` file. Importing a duplicate selects the existing recording. Removing it leaves the shared file on disk. Only your own clears can update your practice best. Campaign progress and full-rush standings stay unchanged.

[Practice Ghost Exchange](docs/practice-ghost-exchange.png) · [Single-boss results](docs/practice-ghost-results.png)

Try NOVA’s Monochrome Wave 10 practice recordings, generated with automated controls.

| Boss | Time |
| --- | --- |
| [Swarm Mother](docs/BOC-NOVA-Swarm-Mother-E1-W10.bocghost) | 00:26.15 |
| [Prism Warden](docs/BOC-NOVA-Prism-Warden-E1-W10.bocghost) | 00:13.88 |
| [Scrap Colossus](docs/BOC-NOVA-Scrap-Colossus-E1-W10.bocghost) | 00:14.98 |
| [Chaos Engine](docs/BOC-NOVA-Chaos-Engine-E1-W10.bocghost) | 00:13.09 |

### Share a Boss Rush ghost

1. In **Boss Rush → Leaderboard**, select an era and wave strength. Open **Ghost Exchange**, set **Event** to **Full rush**, then choose **Export PB** and save the `.bocghost` file. You need a recorded personal best for that combination.
2. Send the file to a friend. They can open **Ghost Exchange → Import ghost** on their computer, even before completing a rush. [Try NOVA’s Monochrome Wave 10 ghost](docs/NOVA-Monochrome-W10.bocghost) for a target of **01:09.97**.
3. Use Left and Right or the **Friend** button to browse recordings. Check the pilot, ship, era, strength and four splits, then choose **Race**. You keep your own ship and starting rail. Recordings from locked eras stay available until you unlock the era.

Each file contains one pilot name, the run’s era, strength, rail, ship ranks, pattern seed, times and movement with firing and Pulse cues. Your settings, campaign and other records stay on your computer. The game checks the file format and replay data. Shared times are unverified and appear only on the receiving pilot’s Friends board. Your own full clear can still set a personal best.

Imports stay with the receiving pilot. Importing an identical file selects the existing copy. **Remove ghost** asks for confirmation and leaves the shared file on disk. [Preview Ghost Exchange with sample times](docs/ghost-exchange.png)

### Unlocking eras

Each ERA after Monochrome requires a boss milestone in a regular run and enough purchased upgrade ranks. Both conditions persist across runs and can be met in either order. Each track contributes up to 28 ranks. Practice leaves regular progression intact. The Hangar shows both unlock requirements. A new pilot starts with a monochrome vector title. First Signal introduces color, and later eras add the pixel skyline, sunset and neon grid.

Open **Hangar → Era Gallery** or visit the gallery at an Upgrades stop. Move up or down to preview an unlocked era with your current ship. Press Right or select the row to reach its actions. Left returns to the list.

- **Music** cycles through the menu, combat and boss tracks. Switch eras to compare the same track across generations.
- **Replay transition** plays the animation and fanfare from the preceding era with your current upgrades. Monochrome is the starting era. Skip or finish a replay to return to the same preview.
- **Apply** saves the era for this pilot across menus, the HUD and combat. **Apply Auto** follows the latest unlock. Browsing and replaying leave progress and the saved choice untouched.

[View the Era Gallery](docs/era-gallery.png)

The arena follows the pilot’s selected ERA. Sparse stars and tumbling wireframe rocks give way to layered starfields, a cratered moon, drifting nebulae, rotating worlds and finally a black hole with a swirling disk. Under **Display and effects**, choose **Full** for all scenery, **Low** for stars alone or **Off** for a solid background. **Reduced effects** freezes the sky at its current position.

Music and effects follow the pilot’s selected ERA too. Monochrome’s two-note heartbeat speeds up as targets fall or a boss loses health. Later eras add a melody, drums, FM synthesis, layered chords and countermelodies. Each ERA has its own menu, wave and boss music. Listen for the rising pair of warning tones before a boss fires. **Settings → Audio → Test effects** plays a shot, an explosion, Pulse and its ready chime in sequence, even while paused.

In the Hangar, focus Hull, Weapons or Chaos Core to inspect the current layered ship and the next rank’s cost, stat change and visual milestone. Confirm an affordable track to focus its Buy action, then confirm again to purchase. At a mid-run stop, choose **Continue to wave N** whenever you are ready. When you unlock an ERA, a four-second fanfare plays as a sweep transforms your ship and the landscape changes color. Choose **Skip** or press Back at any point. **Reduced effects** shows the finished artwork immediately. The reveal previews the earned ERA even if you pinned an earlier one. Continuing restores your chosen appearance and music.

| ERA | Defeat boss after wave | Required contributing ranks |
| --- | ---: | ---: |
| Monochrome | — | 0 |
| First Signal | 10 | 6 |
| Color Arcade | 30 | 18 |
| Pixel Chaos | 60 | 33 |
| Full Spectrum | 80 | 42 |
| Neon Overdrive | 100 | 51 |
| Chaos Ascendant | 200 | 84 |

[Starfields](docs/starfields.png) · [Combat across all seven eras](docs/combat-eras.png) · [Sprite sheets](docs/seven-era-art-proof.png) · [Enemy sprites](docs/chaos-enemy-proof.png) · [Seven-ERA audio preview](docs/audio-preview.wav)

## Saves and playtest reports

**Pilots** supports three slots plus an **Original save** when a pre-slot profile exists. Choose **Create pilot** to enter one to eight letters or digits. Type directly or use the arcade keyboard with the mouse or controller. **Del** erases one character, **Clear** starts over and **Done** saves. **Back** cancels without using a slot. [Preview name entry](docs/pilot-name.png)

To change an existing name, choose **Manage pilot → your pilot → Rename pilot**. Your progress and personal bests stay with the same slot. New exports use the updated name. Files you already shared keep their original name.

To delete a pilot, choose **Manage pilot**, select it, and confirm the named deletion. Its data goes to a local recovery archive. A damaged or incompatible pilot has a recovery screen with **Retry load**.

**Continue wave N** and **Continue boss encounter** restore the committed encounter boundary. **New run** asks before replacing that boundary and keeps permanent progress. Normal pilot data lives in Godot’s `user://` directory. The original uses `profile-v1.json` and numbered slots use `saves/slot-N/profile-v1.json`. Pilot data retains a recovery backup. Pre-pilot settings live separately and carry into newly created pilots.

Use **Settings → Playtest reporting → Open reports folder** to collect the local text and JSON reports for the selected save. For a balance report, include your platform, wave and boss, reproduction steps, and the session report. For fresh progression, create a new slot before starting.

## Private playtest packages

The current share-ready packages are **0.6.0-playtest.2** for Windows x64, universal macOS and Steam Deck (native Linux x86_64). Extract the platform ZIP and read `README-FIRST.txt`. The package includes launch steps, build metadata, and engine notices. Godot is required only for source development. [Playtest downloads](builds/playtest/0.6.0-playtest.2/)

For Discord attachment limits, use the platform folder under `discord-parts/`. Share its `START-HERE-*.zip` and every accompanying `.partNNN` file. The included helper verifies the combined ZIP before extracting it. `DISCORD-POST.txt` is the prepared message for testers, and `SHA256SUMS.txt` records the full-download checksums. [Package manifest](builds/playtest/0.6.0-playtest.2/BUILD-MANIFEST.json)

For a private test, extract the entire ZIP and follow the included instructions to add a [Steam shortcut](https://help.steampowered.com/en/faqs/view/4B8B-9697-2338-40EC). Windows is unsigned. The Mac app is ad-hoc signed and unnotarized. The Deck build defaults to fullscreen on a fresh install, with proportional scaling at 1280×800. Launch the Linux executable without forcing Proton.

For [Steam Playtest](https://partner.steamgames.com/doc/features/playtest), see the generated [SteamPipe notes](builds/playtest/0.6.0-playtest.2/steampipe/README.txt) and preview template. The template needs your Playtest AppID and three OS-specific depot IDs. Packaging is local and does not publish a build.

To rebuild on macOS, install the [Godot 4.7 stable export templates](https://godotengine.org/download/archive/4.7-stable/) and run these commands from the project root. The Deck preset uses a local copy of the Linux release template.

```sh
GODOT_BIN=/Applications/Godot.app/Contents/MacOS/Godot
PLAYTEST_DIR="$PWD/builds/playtest/0.6.0-playtest.2"
mkdir -p "$PLAYTEST_DIR/windows" "$PLAYTEST_DIR/macos" "$PLAYTEST_DIR/steamdeck" builds/export-cache/4.7.stable
cp "$HOME/Library/Application Support/Godot/export_templates/4.7.stable/linux_release.x86_64" builds/export-cache/4.7.stable/
"$GODOT_BIN" --headless --editor --path . --import
"$GODOT_BIN" --headless --path . --export-release "Windows x64" "$PLAYTEST_DIR/windows/Bit-O-Chaos.exe"
"$GODOT_BIN" --headless --path . --export-release "macOS playtest" "$PLAYTEST_DIR/macos/Bit-O-Chaos.app"
"$GODOT_BIN" --headless --path . --export-release "Steam Deck" "$PLAYTEST_DIR/steamdeck/Bit-O-Chaos.x86_64"
python3 tools/package-playtest.py
```

The packaging script checks all three exported resource packs with the Mac host engine and starts the macOS release runtime in headless mode. It ad-hoc signs the Mac app and produces the platform ZIPs, Discord parts, and checksums. The separate local development bundle can be recreated with `tools/build-dev.sh` after importing the project.

## Development and validation

- Run `tools/check.sh` from the project root. Set `GODOT_BIN` for another engine location. Godot logs go to `builds/validation/` and the contact sheet to `builds/art-contact-sheet.png`. Tests use project-local sandbox saves.
- Run `godot --path . --script tools/starfield_preview.gd` with a graphical renderer to compare all seven skies and check animation, detail levels and Reduced effects. The image goes to `builds/ui-proofs/starfields.png`. Append `-- --motion` for eight seconds of frames at 24 fps.
- Run `godot --path . --script tools/era_reveal_preview.gd -- --sandbox-profile` to capture six real upgrade unlocks with disposable pilots. Append `--motion` to render 24 fps frames in `builds/ui-proofs/unlocks/`. Each set of 96 frames matches its four-second `assets/audio/era_0N/unlock.wav` score.
- Balance data lives in `resources/balance.json`. Application coordination is in `scripts/core/main.gd`; run state, profiles, saves and reports are in `scripts/core/`. Combat is in `scripts/combat/`, with boss behavior in `scripts/combat/bosses/`. Input/audio, HUD/menu presentation, player presentation, and shared pixel visuals live in `scripts/input/`, `scripts/audio/`, `scripts/ui/`, `scripts/player/`, and `scripts/presentation/` respectively.

## Editing guide

Open `scenes/main.tscn` to inspect the saved `Playfield`, `HUD`, title artwork, dimmer, pilot preview, menu shell, and chaos transition before pressing Play. The arena composition is `scenes/arena.tscn`; the reusable ship and its `Engine`, `Hull`, and `Weapon` layers are `scenes/player/player_ship.tscn`. HUD layout and preview values are in `scenes/ui/flight_hud.tscn`, and stable menu structure is in `scenes/ui/menu_shell.tscn`.

Enemy presentation is in `scenes/enemy.tscn`; combat lifecycle and wave rules are in `scripts/combat/`, and boss behavior is in `scripts/combat/bosses/` rather than the UI controller. Projectiles, hostile shots, temporary effects, wave spawns, and menu entries appear only at runtime in the Remote tree. Move the saved `Hull` group in the ship/HUD scene to adjust the authored group; runtime updates change values and visibility but do not replace authored layout positions.

The flight HUD’s local `Hull` and `Pulse` groups own their captions, values, bars, warnings and dividers. The shop/Hangar list is `Menu/Shell/ScrollContainer/MenuBox`; its Continue or Back action is the saved `Menu/Shell/Footer` outside the scroll clip. Edit `scripts/ui/flight_hud.gd` for display-only updates and `scripts/core/main.gd` for routing/state. Stable action IDs are stored on generated Buttons and `menu_nodes()` includes both visible action containers for tests.

Monochrome and First Signal use the stroke drawings in `scripts/presentation/vector_fleet.gd`. Godot rasterizes them once per family and era, with larger versions for Hangar and menu previews. Later eras use pixel sprites with lighting from `scripts/presentation/fleet_lighting.gdshader` starting at Pixel Chaos. Projectile shapes, exhaust and destruction effects live in `scripts/presentation/ordnance.gd`.

To compare the same staged fight across all seven eras, run Godot with a graphical display and `--script tools/combat_preview.gd -- --sandbox-profile`. It uses a temporary pilot and writes the comparison and full captures to `builds/ui-proofs/combat-*.png`.

Original pixel-art source is `tools/make_art.py` plus `tools/chaos_enemies.py`; regenerate with `python3 tools/make_art.py`, then inspect `docs/seven-era-art-proof.png` and `docs/chaos-enemy-proof.png`. Late-era boss silhouettes intentionally differ in construction across `assets/sprites/era_04`–`era_06`; do not hand-edit generated PNGs.
- Run `python3 tools/make_art.py` or `python3 tools/make_audio.py` to regenerate the original sprites or audio. The asset manifests record provenance and runtime metadata. Import the project again and run the checks after regenerating assets.
- Run Godot headless with `--script tools/art_proof.gd`, `tools/enemy_identity_proof.gd`, or `tools/title_proof.gd` to generate visual proofs. The title tool accepts `-- --sandbox-profile`. Run `tools/presentation_preview.gd` with the graphical Godot display driver to capture the live screens. The UI proof tools write to `builds/ui-proofs/`.
- Portable Git history is in `milestones/source-history.bundle`. To inspect it, clone the bundle into a new directory.

[Validation and remaining playtests](docs/VALIDATION.md) · [Godot license](docs/GODOT-LICENSE.txt) · [Third-party notices](docs/GODOT-THIRD-PARTY.json)
