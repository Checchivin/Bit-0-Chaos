"""Validate shipped PCM and the original-audio manifest without an audio device."""
import array
import hashlib
import json
from pathlib import Path
import sys
import wave

ROOT = Path(__file__).resolve().parents[1]
checks = 0
failures = []


def verify(value, message):
    global checks
    checks += 1
    if not value:
        failures.append(message)


def pcm(path):
    with wave.open(str(path), 'rb') as stream:
        params = stream.getparams()
        data = array.array('h', stream.readframes(stream.getnframes()))
        if sys.byteorder != 'little':
            data.byteswap()
        return params, data


era_count = json.loads((ROOT/"resources/balance.json").read_text())["available_eras"]
manifest = json.loads((ROOT/'assets/audio/manifest.json').read_text())
bank = [e for e in manifest if e['id'] != 'unlock']
verify(len(bank) == era_count*20 and len({(e['era'], e['id']) for e in bank}) == era_count*20,
       'seven eras each contain seventeen effects and three distinct music contexts')
verify(sorted(e['era'] for e in manifest if e['id']=='unlock') == list(range(1,era_count)),
       'each unlockable era has its own fanfare')
hashes = {}
for entry in manifest:
    params, data = pcm(ROOT/entry['path'])
    peak = max(abs(v) for v in data)/32767
    dc = abs(sum(data)/len(data)/32767)
    rms = (sum(v*v for v in data)/len(data))**.5/32767
    verify(params.nchannels == 1 and params.sampwidth == 2 and params.framerate == 22050
           and params.nframes == entry['frames'] and data[0] == data[-1] == 0
           and .01 < peak <= entry['peak_limit']+.00004 and dc < .015 and rms > .005
           and abs(data[1])/32767 < .02 and abs(data[-2])/32767 < .02,
           'format, duration, signal, headroom, DC and quiet endpoints: '+entry['path'])
    if entry['id']=='unlock':
        verify(not entry['loop'] and len(data)==4*params.framerate and peak<=.351,
               'four-second one-shot at soundtrack gain: '+entry['path'])
    elif entry['loop']:
        quiet = sum(abs(v)<33 for v in data)/len(data)
        if entry['era'] == 0:
            verify(quiet > .60, 'Monochrome leaves space between pulses: '+entry['path'])
        elif entry['era'] >= 4:
            verify(quiet < .10, 'later scores sustain their harmony: '+entry['path'])
    else:
        attack = data[:round(.36*params.framerate)]
        level = (sum(v*v for v in attack)/len(attack))**.5/32767
        verify(level <= .221, 'controlled effect attack level: '+entry['path'])
    hashes.setdefault(entry['id'], set()).add(hashlib.sha256(data.tobytes()).hexdigest())
for name, variants in hashes.items():
    verify(len(variants) == (era_count-1 if name=='unlock' else era_count), 'distinct era audio: '+name)
params, data = pcm(ROOT/'docs/audio-preview.wav')
verify(params.nframes == round(era_count*4.8*22050) and max(abs(v) for v in data) < 32767,
       'seven-era listening preview has 33.6 seconds and no clipping')
report = (f'{checks} audio asset checks; {len(failures)} failures\n'
          f'{len(manifest)} original mono 16-bit/22050 Hz WAVs; distinct era variants, PCM headroom, '
          'signal/DC, loop endpoints and listening preview. No hardware/listening sign-off.\n'
          +'\n'.join(failures)+('\n' if failures else ''))
print(report)
sys.exit(1 if failures else 0)
