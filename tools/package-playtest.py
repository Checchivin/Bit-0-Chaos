"""Package the current official Windows/macOS exports for private Discord testing.

Run as the project owner after exporting the two presets into the version folder.
No editor, test saves, user profiles or export-template caches enter the archives.
"""
from pathlib import Path
import hashlib, json, os, plistlib, shutil, struct, subprocess, tempfile, zipfile

ROOT = Path(__file__).resolve().parents[1]
BUILD = '0.6.0-playtest.1'
OUT = ROOT/'builds/playtest'/BUILD
CHUNK = 9_000_000
if os.geteuid() == 0:
    raise SystemExit('Run as the project owner, not root, to preserve file ownership.')

def sha(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()

def run(args, **kwargs):
    return subprocess.run([str(a) for a in args], check=True, **kwargs)

common = '''BIT-O-CHAOS — PRIVATE PLAYTEST
Build: 0.6.0-playtest.1 / Seven ERAs / 2026-12-01

No Godot installation is needed. Extract the whole ZIP before launching.
Keep the game files together. Saves are stored in your user account, outside
this download. This build uses existing Bit-O-Chaos saves if you have them;
choose Create new save to test fresh progression without overwriting one.

START PLAYING
Start game -> Create new save -> Launch new run.
Boss practice is available for combat checks; it does not award Bits or ERAs.

CONTROLS
Horizontal rails: A/D or Left/Right. Vertical rails: W/S or Up/Down.
Fire: hold Space. Pulse: Shift. Pause/back: Escape. Confirm: Enter.
Gamepad: D-pad/stick movement, A/South fire and confirm, X/West pulse,
B/East back, Start/Menu pause. Settings has remapping and Auto fire.
Release movement and fire after a Chaos shift to resume safely.

WHAT TO TEST
- Fresh save, ordinary waves, all four rails and automatic Chaos shifts.
- Shop purchases, death/restart, quit/relaunch and Resume.
- Boss practice: all four bosses, each rail and different strengths.
- Visual era selection, pause, audio levels, Reduced effects and controller.
- ERA requirements: First Signal 6 upgrades + wave-10 boss; Color Arcade
  18 + wave 30; Pixel Chaos 33 + wave 60; Full Spectrum 42 + wave 80;
  Neon Overdrive 51 + wave 100; Chaos Ascendant 84 + wave 200.
  Each track contributes up to 28 ranks. Both conditions persist across
  regular runs; existing earned looks remain unlocked.

SEND FEEDBACK
Include the build ID above, Windows/Mac, computer/GPU and input device,
fresh or existing save, wave/boss/rail, exact reproduction steps, expected
versus actual result, and screenshots/video if useful.
Open Playtest report from the title or pause menu, then Open reports folder.
Attach the matching .txt and .json session reports to your Discord feedback.
Recording is local; the game does not upload reports automatically.

This is a private test build. Human pacing, native Windows behavior and
physical-controller coverage are still being evaluated.
Godot engine licensing and third-party notices are included separately.
'''
platform_notes = {
'windows': '''WINDOWS (64-bit Intel/AMD)
Extract all files, then double-click Bit-O-Chaos.exe. Keep Bit-O-Chaos.pck
beside it. This test executable is unsigned. If Windows asks about its
publisher, confirm that it came from the testing team before choosing to
run it. If your organization's policy blocks it, report that to the team.
Native Windows launch is pending the team's first PC test.
\n''',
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
if not exe.is_file() or not app.is_dir():
    raise SystemExit('Export both release presets into builds/playtest/'+BUILD+' first.')
with exe.open('rb') as stream:
    if stream.read(2) != b'MZ': raise SystemExit('Invalid Windows executable')
    stream.seek(0x3c); offset = struct.unpack('<I', stream.read(4))[0]
    stream.seek(offset)
    if stream.read(4) != b'PE\0\0' or struct.unpack('<H', stream.read(2))[0] != 0x8664:
        raise SystemExit('Windows executable is not PE x86_64')
info_path = app/'Contents/Info.plist'
with info_path.open('rb') as stream: info = plistlib.load(stream)
info['CFBundleShortVersionString'] = '0.6.0'
info['CFBundleVersion'] = '1'
with info_path.open('wb') as stream: plistlib.dump(info, stream)
mac_exe = app/'Contents/MacOS'/info['CFBundleExecutable']
arch = subprocess.check_output(['/usr/bin/lipo', '-archs', str(mac_exe)],text=True).strip()
if set(arch.split()) != {'arm64','x86_64'}: raise SystemExit('Mac is not universal: '+arch)

metadata = {'build_id':BUILD,'game_version':'0.6.0-seven-eras','date':'2026-12-01',
'engine':(ROOT/'.godot-version').read_text().strip(),
'export':'official release templates; no editor required',
'windows':'x86_64; unsigned; native PC validation pending',
'macos':'universal arm64+x86_64; ad-hoc signed; not notarized',
'era_wave_thresholds':json.loads((ROOT/'resources/balance.json').read_text())['era_wave_thresholds']}
for folder in [windows,macos]:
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
    packs={'macos':next(resources.glob('*.pck')),'windows':windows/'Bit-O-Chaos.pck'}
    for label, pack in packs.items():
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
    log=OUT/'macos-runtime-startup.log'
    with log.open('w') as output:
        cp=subprocess.run([str(mac_exe),'--headless','--quit-after','60',
            '--log-file',isolated+'/runtime.log','--','--sandbox-profile'],
            cwd=isolated,env=env,stdout=output,stderr=subprocess.STDOUT,timeout=30)
    if cp.returncode or 'ERROR:' in log.read_text():
        raise SystemExit('Mac release startup failed: '+log.read_text()[-5000:])
    print('Mac release runtime headless startup passed.',flush=True)

packages=[]
for key, label in [('windows','Windows-x64'),('macos','macOS-universal')]:
    folder=OUT/key
    target=OUT/f'Bit-O-Chaos-{BUILD}-{label}.zip'
    run(['/usr/bin/ditto','-c','-k','--norsrc','--keepParent',folder,target])
    with zipfile.ZipFile(target) as z:
        if z.testzip() is not None: raise SystemExit('ZIP integrity failed: '+target.name)
        names=z.namelist()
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
(OUT/'BUILD-MANIFEST.json').write_text(json.dumps({'build':metadata,'packages':packages,'mac_smoke':'exported pack checks and release-runtime startup passed','windows_pack_smoke':'passed with matching host engine','signature':'ad-hoc verified','windows_native_test':'pending'},indent=2)+'\n')
(OUT/'DISCORD-POST.txt').write_text('BIT-O-CHAOS 0.6.0 playtest — Seven ERAs\n\nDownload the ZIP for your computer. Extract it fully and read README-FIRST.txt.\nWindows: run Bit-O-Chaos.exe with its PCK beside it.\nMac: move Bit-O-Chaos.app to Applications. Apple may require Privacy & Security -> Open Anyway (private, non-notarized test build).\n\nStart game -> Create new save -> Launch new run. Boss practice is also available.\nControls: arrows/WASD move; hold Space to fire; Shift pulse; Esc pause.\n\nPlease report your platform, wave/boss, reproduction steps, screenshots/video, and session reports (Playtest report -> Open reports folder). Reports stay local until you share them.\n\nIf the full ZIP exceeds your Discord upload limit, download its START-HERE helper ZIP and all matching .partNNN files. Put the parts next to the extracted assembly script and run it.\n\nWindows native launch and hardware/controller coverage need this testing round.\n')
print('Packages, checksums, feedback instructions, Discord post and small-file fallback are ready.',flush=True)
