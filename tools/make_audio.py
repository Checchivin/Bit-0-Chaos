"""Original, editable synthesized effects and music. Python stdlib; no AI audio."""
import array
import json
import math
from pathlib import Path
import random
import wave

ROOT = Path(__file__).resolve().parents[1]
RATE = 22050
TAU = math.tau
CUES = {
    'shot': (.11, 880, 240), 'impact': (.12, 260, 90),
    'destroy': (.33, 180, 38), 'hit': (.28, 110, 42),
    'pulse': (.70, 95, 480), 'pulse_ready': (.44, 660, 1320),
    'boss_warning': (.42, 330, 330), 'boss_fire': (.22, 240, 75),
    'boss_open': (.48, 440, 880), 'phase': (.80, 120, 600),
    'boss_down': (1.0, 220, 55), 'clear': (.65, 523.25, 1046.5),
    'upgrade': (.52, 392, 784), 'shift': (.95, 140, 560),
    'ui': (.07, 1046.5, 880), 'death': (.90, 440, 55),
    'break': (.32, 200, 70),
}


def tone(phase, era):
    # Soft square -> triangle -> bright pluck -> layered, rounded synth.
    square = (math.sin(phase) + math.sin(3*phase)/3 + math.sin(5*phase)/5)/1.54
    triangle = (math.sin(phase) - math.sin(3*phase)/9)/1.12
    if era == 0:
        return square
    if era == 1:
        return .65*square + .35*triangle
    if era == 2:
        return .65*triangle + .25*math.sin(2*phase) + .1*math.sin(4*phase)
    if era == 3:
        return .65*math.sin(phase) + .22*math.sin(2*phase) + .13*math.sin(3*phase)
    if era == 5:
        return .57*math.sin(phase)+.25*math.sin(2*phase)+.12*math.sin(4*phase)+.06*math.sin(7*phase)
    if era == 6:
        return .62*math.sin(phase)+.20*math.sin(3*phase)+.12*math.sin(5*phase)+.06*math.sin(8*phase)
    return .68*math.sin(phase) + .18*math.sin(2*phase) + .09*math.sin(3*phase) + .05*math.sin(5*phase)


def envelope(t, duration, attack=.008):
    return min(1, t/attack)*max(0, 1-t/duration)**1.8 * min(1, (duration-t)/.012)


def effect(name, era):
    duration, start, end = CUES[name]
    rng = random.Random(1337 + era*101 + list(CUES).index(name)*8191)
    result = []
    phase = 0.0
    ringing = name in ['pulse_ready', 'boss_open', 'clear', 'upgrade']
    for i in range(round(RATE*duration)):
        t = i/RATE
        p = t/duration
        frequency = start * (end/start)**p
        if ringing:
            frequency = start * [1, 1.25, 1.5, 2][min(3, int(p*4))]
        phase += TAU*frequency/RATE
        value = tone(phase, era)
        if name == 'boss_warning':
            value *= .35+.65*(.5+.5*math.cos(TAU*t*7))
        if name in ['destroy', 'hit', 'boss_down', 'break', 'impact']:
            value = .45*value + .55*rng.uniform(-1, 1)
        if name in ['pulse', 'phase', 'shift']:
            value = .65*value + .25*math.sin(phase*.5) + .1*rng.uniform(-1, 1)
        if era >= 2 and ringing:
            value = .8*value + .2*math.sin(phase*1.5)
        result.append(value*envelope(t, duration))
    return normalize(result, .6)


def normalize(samples, peak):
    scale = peak / max(.00001, max(abs(v) for v in samples))
    # Every file starts/ends at zero to avoid clicks at playback/loop boundaries.
    result = [max(-peak, min(peak, v*scale)) for v in samples]
    result[0] = result[-1] = 0.0
    return result


def add_note(samples, start, duration, midi, gain, era):
    first = round(start*RATE)
    frequency = 440*2**((midi-69)/12)
    for i in range(round(duration*RATE)):
        if first+i >= len(samples):
            break
        t = i/RATE
        samples[first+i] += tone(TAU*frequency*t, era)*envelope(t, duration, .012)*gain


def music(era, context):
    bpm = {'menu': 90, 'combat': 112, 'boss': 124}[context]
    beat = 60/bpm
    duration = beat*16
    samples = [0.0]*round(duration*RATE)
    roots = [48, 44, 51, 46]
    motif = [0, 7, 10, 7, 3, 7, 12, 10]  # Original four-bar C-minor phrase.
    for step in range(32):
        t = step*beat*.5
        root = roots[step//8]
        note = root+12+motif[step%8]
        if context != 'menu' or step%2 == 0:
            add_note(samples, t, beat*.43, note, .25 if context == 'menu' else .32, era)
        if step%2 == 0:
            add_note(samples, t, beat*.8, root-12, .34, era)
        if era >= 1 and step%8 == 0:
            for interval in [0, 7, 12]:
                add_note(samples, t, beat*3.75, root+interval, .055 if era < 3 else .085, era)
        if era >= 2 and context != 'menu':
            # Deterministic low kick / short high-hat; leave warning frequencies clear.
            first = round(t*RATE)
            for i in range(round(.055*RATE)):
                if first+i >= len(samples):
                    break
                age = i/RATE
                kick = math.sin(TAU*(74*age-180*age*age)) if step%4 == 0 else math.sin(TAU*3200*age)*.18
                samples[first+i] += kick*envelope(age, .055, .003)*.2
        if era >= 3 and context == 'boss' and step%4 == 1:
            add_note(samples, t, beat*.25, note+12, .12, era)
    return normalize(samples, .35), bpm


def write(path, samples):
    path.parent.mkdir(parents=True, exist_ok=True)
    pcm = array.array('h', (round(v*32767) for v in samples))
    import sys
    if sys.byteorder != 'little':
        pcm.byteswap()
    with wave.open(str(path), 'wb') as output:
        output.setparams((1, 2, RATE, 0, 'NONE', 'not compressed'))
        output.writeframes(pcm.tobytes())


def main():
    manifest = []
    preview = []
    for era in range(7):
        tracks = {}
        for name in CUES:
            tracks[name] = effect(name, era)
        for context in ['menu', 'combat', 'boss']:
            samples, bpm = music(era, context)
            tracks['music_'+context] = samples
        for name, samples in tracks.items():
            path = ROOT/f'assets/audio/era_{era:02}/{name}.wav'
            write(path, samples)
            manifest.append(dict(id=name, era=era, path=str(path.relative_to(ROOT)),
                                 sample_rate=RATE, channels=1, bits=16, frames=len(samples),
                                 peak_limit=.35 if name.startswith('music_') else .6,
                                 loop=name.startswith('music_'), source='tools/make_audio.py',
                                 creator='Original code-authored synthesis and composition',
                                 ai_generation=None, status='development audio'))
        # Five 4.8-second excerpts: hear music under a shot, warning and pulse.
        excerpt = [v*.3 for v in tracks['music_combat'][:round(4.8*RATE)]]
        for name, start in [('shot', .25), ('boss_warning', 1.1), ('pulse', 2.0), ('pulse_ready', 3.4)]:
            first = round(start*RATE)
            for i, value in enumerate(tracks[name]):
                if first+i < len(excerpt):
                    excerpt[first+i] += value*.65
        preview.extend(excerpt)
    (ROOT/'assets/audio/manifest.json').write_text(json.dumps(manifest, indent=2)+'\n')
    write(ROOT/'docs/audio-preview.wav', preview)
    print(f'Created {len(manifest)} original era-specific WAVs and a seven-era listening preview')


if __name__ == '__main__':
    main()
