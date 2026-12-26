"""Package the current Windows, macOS and Steam Deck exports for direct sharing and Steam testing.

Run as the project owner after exporting all three presets into the version folder.
No editor, test saves, user profiles or export-template caches enter the archives.
"""
from pathlib import Path
from datetime import date
import hashlib, json, os, plistlib, shutil, struct, subprocess, tempfile, zipfile

ROOT = Path(__file__).resolve().parents[1]
BUILD = '0.6.0-playtest.2'
OUT = ROOT/'builds/playtest'/BUILD
CHUNK = 9_000_000
if os.geteuid() == 0:
    raise SystemExit('Run as the project owner, not root, to preserve file ownership.')

def sha(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()

def run(args, **kwargs):
    return subprocess.run([str(a) for a in args], check=True, **kwargs)

common = f'''BIT-O-CHAOS — PRIVATE PLAYTEST
{BUILD} / {date.today()}

Extract the whole ZIP and keep the files together. No Godot install needed.
For Steam, open Games -> Add a Non-Steam Game, browse to the launcher above
and add it to your library. This is a private build with local saves.
Choose Create pilot and enter a name for a fresh start. Existing pilots
are stored separately from the game files. Avoid deleting an existing pilot.

CONTROLS
Move with WASD, arrows, D-pad or left stick. Hold Space or A (south) to fire.
Use Shift or X (west) for Pulse, Enter or A to confirm, Esc or B (east)
to go back, and Esc or Start/Menu to pause.

ARCADE STICKS AND BUTTONS
Open Settings -> Controls -> Arcade setup on the pilot screen before creating
a pilot, or from an existing pilot to configure that pilot. Follow the eight
prompts. Center the stick and release each button between steps. Fire also
confirms. You can use Pause again for Back. Esc cancels. On a pad, hold B and
press Start to cancel. F10 resets bindings.
Use a mapped gamepad, a stick in gamepad mode, or a keyboard encoder.
If your board isn't detected, try XInput mode if available or configure
Steam Input to send a gamepad layout or the keyboard keys above. Use one
mapping at a time if inputs double. All connected devices control one player.

WHAT TO TEST
- Create a pilot, navigate the menus, play through a rail shift and use Pulse.
- Pause, resume, unplug and reconnect a controller, then relaunch and check
  that your bindings still work. Try the D-pad, diagonals and rapid presses.
- Try Boss Practice and Boss Rush, and check the picture and sound after a
  new era unlock. Report clipping or unreadable prompts at your resolution.

FEEDBACK
Include the build ID, platform, resolution, input device and connection mode,
Steam Input setting, wave or boss, steps, expected result and actual result.
Playtest report -> Open reports folder shows local session reports. Review
the files before sharing them. The game does not upload them automatically.
Engine licensing and third-party notices are included separately.
'''
platform_notes = {
'windows': '''WINDOWS (64-bit Intel/AMD)
Extract all files, then double-click Bit-O-Chaos.exe. Keep Bit-O-Chaos.pck
beside it. This test executable is unsigned. If Windows asks about its
publisher, confirm that it came from the testing team before choosing to
run it. If your organization's policy blocks it, report that to the team.
Native Windows launch is pending the team's first PC test.
\n''',
'steamdeck': '''STEAM DECK (native Linux x86_64)
In Desktop Mode extract the ZIP to a permanent folder in your home directory.
The launcher is Bit-O-Chaos.x86_64. Keep Bit-O-Chaos.pck next to it.
In Properties -> Permissions, ensure the launcher is executable. Add it to
Steam as described below. Leave forced Proton compatibility off. Return to
Gaming Mode, open Library -> Non-Steam and select the game. Use a Gamepad
layout for Steam Input. The game opens fullscreen for new profiles.

''',
'macos': '''MAC (Apple Silicon and Intel)
Extract the ZIP and move Bit-O-Chaos.app to Applications, then open it.
The app has an ad-hoc signature and is not Apple-notarized. After attempting
to open it, if macOS says the developer cannot be verified, use System
Settings -> Privacy & Security -> Open Anyway for this app, provided you
recognize this build from the testing team. Do not disable Gatekeeper.
Apple's instructions: https://support.apple.com/en-us/102445
Report an actual damaged-app warning or a crash rather than bypassing it.
\n'''}

windows = OUT/'windows'
macos = OUT/'macos'
app = macos/'Bit-O-Chaos.app'
exe = windows/'Bit-O-Chaos.exe'
deck = OUT/'steamdeck'
linux = deck/'Bit-O-Chaos.x86_64'
if not exe.is_file() or not app.is_dir() or not linux.is_file():
    raise SystemExit('Export all three release presets into builds/playtest/'+BUILD+' first.')
with linux.open('rb') as stream:
    header = stream.read(20)
    if header[:6] != b'\x7fELF\x02\x01' or header[18:20] != b'\x3e\x00':
        raise SystemExit('Invalid Linux x86_64 executable')
linux.chmod(0o755)
with exe.open('rb') as stream:
    if stream.read(2) != b'MZ': raise SystemExit('Invalid Windows executable')
    stream.seek(0x3c); offset = struct.unpack('<I', stream.read(4))[0]
    stream.seek(offset)
    if stream.read(4) != b'PE\0\0' or struct.unpack('<H', stream.read(2))[0] != 0x8664:
        raise SystemExit('Windows executable is not PE x86_64')
info_path = app/'Contents/Info.plist'
with info_path.open('rb') as stream: info = plistlib.load(stream)
info['CFBundleShortVersionString'] = '0.6.0'
info['CFBundleVersion'] = '2'
with info_path.open('wb') as stream: plistlib.dump(info, stream)
mac_exe = app/'Contents/MacOS'/info['CFBundleExecutable']
arch = subprocess.check_output(['/usr/bin/lipo', '-archs', str(mac_exe)],text=True).strip()
if set(arch.split()) != {'arm64','x86_64'}: raise SystemExit('Mac is not universal: '+arch)

metadata = {'build_id':BUILD,'game_version':BUILD,'date':date.today().isoformat(),
'steamdeck':'Linux x86_64, native Deck validation pending',
'engine':(ROOT/'.godot-version').read_text().strip(),
'export':'official release templates; no editor required',
'windows':'x86_64; unsigned; native PC validation pending',
'macos':'universal arm64+x86_64; ad-hoc signed; not notarized',
'era_wave_thresholds':json.loads((ROOT/'resources/balance.json').read_text())['era_wave_thresholds']}
for folder in [windows,macos,deck]:
    (folder/'README-FIRST.txt').write_text(platform_notes[folder.name]+common)
    for notice in ['GODOT-LICENSE.txt','GODOT-THIRD-PARTY.json']:
        shutil.copy2(ROOT/'docs'/notice, folder/notice)
    (folder/'BUILD.json').write_text(json.dumps(metadata,indent=2)+'\n')
resources = app/'Contents/Resources'
resources.mkdir(exist_ok=True)
for notice in ['GODOT-LICENSE.txt','GODOT-THIRD-PARTY.json']:
    shutil.copy2(ROOT/'docs'/notice,resources/notice)
run(['/usr/bin/codesign','--force','--deep','--sign','-','--timestamp=none',app])
run(['/usr/bin/codesign','--verify','--deep','--strict',app])

# Release templates do not expose --script. Validate their actual PCK resources
# with the matching engine, then separately check the shipped runtime startup.
with tempfile.TemporaryDirectory(prefix='bit-o-chaos-export-') as isolated:
    env = dict(os.environ, BIT_O_CHAOS_TEST_SAVE_DIR=isolated)
    packs={'macos':next(resources.glob('*.pck')),'windows':windows/'Bit-O-Chaos.pck','steamdeck':deck/'Bit-O-Chaos.pck'}
    for label, pack in packs.items():
        env.update(BIT_O_CHAOS_TEST_SAVE_DIR=isolated+'/'+label, PLAYTEST_PLATFORM=label)
        log = OUT/(label+'-smoke.log')
        with log.open('w') as output:
            cp = subprocess.run(['/Applications/Godot.app/Contents/MacOS/Godot',
                '--headless','--main-pack',str(pack),'--quit-after','1200',
                '--log-file',isolated+'/'+label+'-engine.log','--script',str(ROOT/'tests/export_smoke.gd'),
                '--','--sandbox-profile'],cwd=isolated,env=env,stdout=output,stderr=subprocess.STDOUT,timeout=45)
        text = log.read_text()
        if cp.returncode or 'EXPORT_SMOKE_PASS' not in text or 'SCRIPT ERROR:' in text or 'ERROR:' in text:
            raise SystemExit('Exported '+label+' resource check failed: '+str(log)+'\n'+text[-5000:])
        print(label,next(line for line in text.splitlines() if 'EXPORT_SMOKE_PASS' in line),flush=True)
    env.update(BIT_O_CHAOS_TEST_SAVE_DIR=isolated+'/runtime', PLAYTEST_PLATFORM='macos')
    log=OUT/'macos-runtime-startup.log'
    with log.open('w') as output:
        cp=subprocess.run([str(mac_exe),'--headless','--quit-after','60',
            '--log-file',isolated+'/runtime.log','--','--sandbox-profile'],
            cwd=isolated,env=env,stdout=output,stderr=subprocess.STDOUT,timeout=30)
    if cp.returncode or 'ERROR:' in log.read_text():
        raise SystemExit('Mac release startup failed: '+log.read_text()[-5000:])
    print('Mac release runtime headless startup passed.',flush=True)

# Publisher files stay outside the three player ZIPs.
steam = OUT/'steampipe'
steam.mkdir(exist_ok=True)
depots = []
for platform, folder in [('WINDOWS',windows),('MAC',macos),('LINUX',deck)]:
    depots.append(f'''        "{platform}_DEPOT_ID"
        {{
            "FileMapping"
            {{
                "LocalPath" "{folder.name}/*"
                "DepotPath" "."
                "Recursive" "1"
            }}
        }}''')
(steam/'playtest-preview.vdf.template').write_text(f'''"AppBuild"
{{
    "AppID" "PLAYTEST_APP_ID"
    "Desc" "Bit-O-Chaos {BUILD}"
    "Preview" "1"
    "ContentRoot" ".."
    "BuildOutput" "output"
    "Depots"
    {{
{chr(10).join(depots)}
    }}
}}
''')
(steam/'README.txt').write_text('''STEAM PLAYTEST | Publisher setup
Use the separate Playtest AppID and three OS-specific depots. Keep this
folder beside the platform directories. Each maps to its depot root.

OS          Content folder    Launch option
Windows     windows           Bit-O-Chaos.exe
macOS       macos             Bit-O-Chaos.app
Linux       steamdeck         Bit-O-Chaos.x86_64

Assign each depot and launch option to its own OS. The Linux build targets
Steam Deck and defaults to fullscreen. Keep the executable bit on the Linux
launcher. The Windows and Linux depots contain different packs with the same
filename, so avoid mounting them together.

Copy playtest-preview.vdf.template to playtest-preview.vdf in this directory.
Replace PLAYTEST_APP_ID, WINDOWS_DEPOT_ID, MAC_DEPOT_ID and LINUX_DEPOT_ID
with the IDs from Steamworks. Use run_app_build with the absolute VDF path
in the Steamworks SDK SteamCMD client. Preview is set to 1 for a dry run.
Check the output manifest and launch settings before any upload. The template
has no SetLive branch or credentials.

https://partner.steamgames.com/doc/features/playtest
https://partner.steamgames.com/doc/sdk/uploading
''')

packages=[]
for key, label in [('windows','Windows-x64'),('macos','macOS-universal'),('steamdeck','Steam-Deck-Linux-x64')]:
    folder=OUT/key
    target=OUT/f'Bit-O-Chaos-{BUILD}-{label}.zip'
    run(['/usr/bin/ditto','-c','-k','--norsrc','--keepParent',folder,target])
    with zipfile.ZipFile(target) as z:
        if z.testzip() is not None: raise SystemExit('ZIP integrity failed: '+target.name)
        names=z.namelist()
        if key=='steamdeck' and not (z.getinfo('steamdeck/'+linux.name).external_attr >> 16) & 0o100:
            raise SystemExit('Missing executable permission on Steam Deck launcher')
        if any('/saves/' in n or '/playtests/' in n or '/tests/' in n or '/tools/' in n or '/export-cache/' in n for n in names):
            raise SystemExit('Unexpected development content in '+target.name)
    digest=sha(target)
    record={'file':target.name,'bytes':target.stat().st_size,'sha256':digest,'platform':key}
    packages.append(record)
    parts=OUT/'discord-parts'/key;parts.mkdir(parents=True,exist_ok=True)
    files=[]
    with target.open('rb') as stream:
        index=1
        while data:=stream.read(CHUNK):
            name=target.name+f'.part{index:03}'
            (parts/name).write_bytes(data);files.append(name);index+=1
    partial=target.name+'.partial'
    if key=='windows':
        quoted=','.join("'"+n+"'" for n in files)
        command=("$ErrorActionPreference='Stop'; $parts=@("+quoted+"); "
            "$out=[IO.File]::Create('"+partial+"'); try { foreach($part in $parts) { "
            "$inputFile=[IO.File]::OpenRead((Join-Path (Get-Location) $part)); "
            "try { $inputFile.CopyTo($out) } finally { $inputFile.Dispose() } } } finally { $out.Dispose() }; "
            "if ((Get-FileHash -LiteralPath '"+partial+"' -Algorithm SHA256).Hash.ToLower() -ne '"+digest+"') { throw 'Download incomplete or corrupt' }; "
            "Move-Item -LiteralPath '"+partial+"' -Destination '"+target.name+"' -Force; "
            "Expand-Archive -LiteralPath '"+target.name+"' -DestinationPath '.' -Force; "
            "Write-Host 'Ready: open windows then Bit-O-Chaos.exe'")
        script='@echo off\r\ncd /d "%~dp0"\r\npowershell -NoProfile -Command "'+command+'"\r\nif errorlevel 1 echo Assembly failed. Download every matching part and try again.\r\npause\r\n'
        script_name='Assemble-Windows.cmd'
    elif key=='steamdeck':
        operands=' '.join("'"+n+"'" for n in files)
        script=("#!/bin/sh\nset -eu\ncd -- \"$(dirname -- \"$0\")\"\ncat "+operands+" > '"+partial+"'\n"
            "printf '%s  %s\\n' '"+digest+"' '"+partial+"' | sha256sum -c -\n"
            "mv -f '"+partial+"' '"+target.name+"'\nunzip -o '"+target.name+"'\n"
            "chmod +x steamdeck/Bit-O-Chaos.x86_64\necho 'Open steamdeck/README-FIRST.txt.'\n")
        script_name='Assemble-Deck.sh'
    else:
        operands=' '.join("'"+n+"'" for n in files)
        script=("#!/bin/sh\nset -eu\ncd -- \"$(dirname -- \"$0\")\"\ncat "+operands+" > '"+partial+"'\n"
            "printf '%s  %s\\n' '"+digest+"' '"+partial+"' | shasum -a 256 -c -\n"
            "mv -f '"+partial+"' '"+target.name+"'\nditto -x -k '"+target.name+"' .\n"
            "echo 'Ready: open macos, then move Bit-O-Chaos.app to Applications.'\n")
        script_name='Assemble-Mac.command'
    helper=parts/script_name;helper.write_text(script,newline='');helper.chmod(0o755)
    instructions=('DISCORD PARTS / '+BUILD+' / '+label+'\n\nUse the full platform ZIP when your upload limit allows it. Otherwise:\n'
        '1. Download every matching .partNNN file and the small START-HERE ZIP.\n'
        '2. Extract START-HERE. Put ALL parts next to the assembly script.\n'
        '3. Run '+script_name+'. It checks SHA-256 and extracts the game.\n'
        '   Deck users can run sh Assemble-Deck.sh in Konsole in this folder.\n'
        '   Mac: if macOS blocks the command file, use Terminal and type sh\n'
        '   followed by a space, drag the command file into Terminal, then Return.\n'
        '4. Open the resulting '+key+' folder and read README-FIRST.txt.\n\n'
        'No Python, Godot, or third-party archive program is needed.\n'
        'The complete ZIP is reconstructed and verified before extraction.\n'
        'Every attachment part is at most 9,000,000 bytes.\n')
    (parts/'README-PARTS.txt').write_text(instructions)
    with zipfile.ZipFile(parts/('START-HERE-'+label+'.zip'),'w',zipfile.ZIP_DEFLATED) as z:
        z.write(helper,helper.name);z.write(parts/'README-PARTS.txt','README-PARTS.txt')
    record['discord_parts']=len(files)
    # Round-trip the exact bytes without retaining a second large ZIP.
    merged=hashlib.sha256()
    for name in files:
        merged.update((parts/name).read_bytes())
    if merged.hexdigest()!=digest: raise SystemExit('Split round-trip failed')
    print(target.name,round(target.stat().st_size/1_000_000,2),'MB;',len(files),'Discord-sized parts',flush=True)

(OUT/'SHA256SUMS.txt').write_text(''.join(p['sha256']+'  '+p['file']+'\n' for p in packages))
(OUT/'BUILD-MANIFEST.json').write_text(json.dumps({'build':metadata,'packages':packages,'mac_smoke':'exported pack checks and release-runtime startup passed','windows_pack_smoke':'passed with matching host engine','signature':'ad-hoc verified','windows_native_test':'pending','steamdeck_pack_smoke':'passed with matching host engine','deck_native_test':'pending'},indent=2)+'\n')
(OUT/'DISCORD-POST.txt').write_text(f'''BIT-O-CHAOS | {BUILD}

Pick the Windows, Mac or Steam Deck ZIP. Extract it fully and read README-FIRST.txt
for launch and Steam shortcut instructions. Windows is unsigned. The Mac app
has an ad-hoc signature and is not notarized. Steam Deck runs native Linux.
If you received split files, download every matching part and the START-HERE ZIP.

Create a pilot and try a run. Arcade stick players can use Settings -> Controls
-> Arcade setup. Please share your platform, controller model, Steam Input
setting and steps to reproduce any issues. Screenshots are welcome!
''')
print('Packages, checksums, feedback instructions, Discord post and small-file fallback are ready.',flush=True)
