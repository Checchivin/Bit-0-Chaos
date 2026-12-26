"""Original seven-era arcade score and sound bank, synthesized with the stdlib."""
import array
from functools import lru_cache
import json
import math
from math import sin, tau
from pathlib import Path
import random
import wave

ROOT = Path(__file__).resolve().parents[1]
RATE = 22050
CUES = ('shot','impact','destroy','hit','pulse','pulse_ready','boss_warning',
        'boss_fire','boss_open','phase','boss_down','clear','upgrade','shift',
        'ui','death','break')

# Pitches use MIDI numbers. Keep a separate contour for each gameplay message.
CHIMES = {
    'ui': (.085, [79, 86]),
    'pulse_ready': (.44, [81, 88]),
    'boss_open': (.48, [69, 72, 76]),
    'clear': (.75, [74, 77, 81, 86]),
    'upgrade': (.62, [67, 74, 79, 83]),
    'death': (1.10, [69, 65, 62, 61, 50]),
}
# Duration, initial and final oscillator frequencies.
SWEEPS = {
    'shot': (.115, 1120, 190), 'boss_fire': (.23, 425, 61),
    'boss_warning': (.42, 494, 494), 'pulse': (.70, 95, 760),
    'phase': (.80, 145, 580), 'shift': (.95, 130, 1040),
}
IMPACTS = {
    'impact': (.115, 380, 100), 'destroy': (.38, 175, 44),
    'hit': (.31, 225, 49), 'break': (.34, 500, 88),
    'boss_down': (1.32, 158, 36),
}


def hz(midi):
    return 440 * 2**((midi-69)/12)


def envelope(t, duration, attack=.003, release=.02):
    return max(0, min(1, t/attack, (duration-t)/release))


def normalize(samples, peak):
    scale = peak / max(.00001, max(map(abs, samples)))
    result = [v*scale for v in samples]
    result[0] = result[-1] = 0.0
    return result


def mix(buffer, start, sound, gain=1):
    offset = round(start*RATE)
    for i in range(min(len(sound), len(buffer)-offset)):
        buffer[offset+i] += sound[i]*gain


def echo(samples, delay, gain):
    # Single tap. Work backwards so it never feeds back into itself.
    offset = round(delay*RATE)
    for i in range(len(samples)-1, offset-1, -1):
        samples[i] += samples[i-offset]*gain


def chip(phase):
    # Band-limited square, with the abrasive upper edge rolled off.
    return .80*sin(phase) + .24*sin(3*phase) + .11*sin(5*phase)


def oscillator(phase, era, age):
    if era == 0:
        return chip(phase)
    if era == 1:
        return .72*chip(phase) + .28*sin(2*phase)
    if era == 2:
        return .56*chip(phase) + .33*sin(2*phase) + .11*sin(4*phase)
    modulation = math.exp(-age*12)
    if era == 3:
        return sin(phase + 1.9*modulation*sin(2*phase))
    value = .68*sin(phase + modulation*sin(phase*3)) + .32*sin(phase*.5)
    if era >= 5:
        value += .26*sin(phase*1.009 + 1.5*modulation*sin(phase*2.018))
    if era == 6:
        value += .23*sin(phase*1.5) + .21*sin(phase*.25)
    return value


def chime(name, era):
    duration, notes = CHIMES[name]
    step = duration/(len(notes)+.55)
    result = [0.0]*round(duration*RATE)
    for j, midi in enumerate(notes):
        length = min(duration-step*j, step*(.79 + .16*era))
        pitch = tau*hz(midi)
        offset = round(j*step*RATE)
        for i in range(min(round(length*RATE), len(result)-offset)):
            t = i/RATE
            phase = pitch*t
            sound = oscillator(phase,era,t)
            if era >= 3 and name != 'ui':
                sound += .25*sin(phase*(.75 if name=='death' else 1.5))
            if era >= 5:
                sound += .36*sin(phase*2.01)*math.exp(-16*t)
            env = envelope(t,length,.003,.012)*(1-.7*t/length)
            result[offset+i] += sound*env
    return result


def sweep(name, era):
    duration, start, end = SWEEPS[name]
    result = []
    phase = 0.0
    for i in range(round(duration*RATE)):
        t = i/RATE
        p = t/duration
        pitch = start*(end/start)**p
        amp = (1-p)**1.15
        age = t
        if name == 'boss_warning':
            # A double knock in every era, always above the bass and percussion.
            age = t % .21
            pitch = start if t < .21 else 659
            amp = envelope(age,.152,.004,.034)*(.9-.3*age/.15)
        elif name == 'phase':
            pitch = start*2**(int(p*6)/3)
            amp = .6+.35*sin(tau*9*t)
        elif name in ('shift','pulse'):
            amp = (.5+.45*sin(math.pi*p))*(1-p**4)
            if era >= 2:
                pitch *= 1 + .048*sin(tau*(8+era)*t)
        if era < 3:
            pitch = round(pitch/(32 >> era))*(32 >> era)
        phase += pitch*tau/RATE
        sound = oscillator(phase,era,age)
        if era >= 2 and name in ('shot','boss_fire'):
            sound += .44*sin(phase*.5) + .24*sin(phase*2)*math.exp(-age*95)
        if era >= 4 and name in ('pulse','phase','shift'):
            sound += .55*sin(phase*1.5) + .36*sin(phase*.25)
            if name=='shift':
                sound += .53*sin(tau*end*duration*(1-(start/end)**p)/math.log(end/start))
        if era >= 5 and name in ('shot','boss_fire'):
            # A pair of separated laser transients, still short enough for auto-fire.
            sound += .68*sin(phase*1.495)*math.sin(math.pi*p)**2
        if era >= 5 and name in ('pulse','shift'):
            chord = [0, 7, 12, 15, 19, 24]
            tick = min(5,int(p*6))
            age = (p*6-tick)*duration/6
            sound += .84*chip(tau*hz(50+chord[tick])*age)*envelope(age,duration/6)
        if era == 6 and name != 'boss_warning':
            sound += .62*sin(phase*.37 + math.sin(phase*1.5)*amp)
        result.append(sound*amp*envelope(t,duration,.002))
    return result


def impact(name, era):
    duration, start, end = IMPACTS[name]
    rng = random.Random(1337 + era*101 + list(IMPACTS).index(name)*8191)
    result = [0.0]*round(duration*RATE)
    # The first cabinets clock a single bit of noise. Later ones layer a pitched
    # body, filtered debris, then a metallic attack and a low shock wave.
    bursts = [0]
    if name == 'boss_down':
        bursts += [.21,.49] if era < 4 else [.12,.27,.44,.61]
    elif name == 'break' or (era >= 3 and name == 'destroy'):
        bursts += [.073]
    for j, delay in enumerate(bursts):
        length = duration-delay
        phase = low = 0.0
        clock = 1.0
        offset = round(delay*RATE)
        for i in range(len(result)-offset):
            t = i/RATE
            p = t/length
            clock += (4200 + 2200*era)*(1-.82*p)/RATE
            if clock >= 1:
                raw = rng.choice((-1,1)) if era==0 else rng.uniform(-1,1)
                clock -= 1
            low += (.06+.42*(1-p)**3)*(raw-low)
            phase += tau*(end+(start-end)*math.exp(-12*p))*(1-.08*j)/RATE
            amp = envelope(t,length,.002)*(1-p)**2
            sound = .82*raw + .18*chip(phase)
            if era >= 1:
                sound = .45*raw + .46*low + .55*chip(phase)
            if era >= 2:
                sound = .9*low + .52*sin(phase) + .29*raw*(1-p)
            if name == 'hit':
                sound += .63*chip(phase*1.45)
            if name == 'break' or era >= 3:
                sound += .43*sin(phase*3.73)*math.exp(-24*t)
            if era >= 4:
                sound += .48*sin(phase*.71) + .24*low
            if era >= 5:
                sound += .38*sin(phase*1.5+low*3.5)
                sound += .62*sin(phase*5.04)*math.exp(-17*t)
            if era == 6:
                sound += .85*sin(tau*(48+36*math.exp(-20*t))*t)
                if name in ('destroy','boss_down'):
                    sound += 1.1*low*math.sin(math.pi*p)
            result[offset+i] += amp*sound
    return result


def effect(name, era):
    if name in CHIMES:
        samples = chime(name,era)
    elif name in SWEEPS:
        samples = sweep(name,era)
    else:
        samples = impact(name,era)
    if era >= 4 and name not in ('ui','boss_warning'):
        short = name in ('shot','impact','boss_fire')
        samples.extend([0.0]*round(RATE*(.024 if short else .042*(era-2))))
        echo(samples,.018 if short else .073,.12+.05*(era-4))
        if era == 6:
            echo(samples,.011 if short else .041,.17)
    # A square wave can sound far louder than a short transient with the same
    # peak. Match the energy of the attack across the different instruments.
    samples = normalize(samples,.60)
    attack = samples[:round(.36*RATE)]
    rms = math.sqrt(sum(v*v for v in attack)/len(attack))
    ceiling = .12 if name in IMPACTS else .18
    if name == 'boss_warning':
        ceiling = .22
    if rms > ceiling:
        return [v*ceiling/rms for v in samples]
    return samples



# Four-bar phrases, with a second pass and turnaround in the later eras.
# Bass root and third, followed by the lead line on a sixteenth-note grid.
CHORDS = {
    'menu': [(50,3), (46,4), (53,4), (48,4)],
    'combat': [(50,3), (46,4), (48,4), (45,3)],
    'boss': [(50,3), (51,4), (46,4), (45,4)],
}
LEADS = {
    'menu': [
        [(0,69,5),(6,74,4),(12,77,3)],
        [(0,76,3),(4,74,5),(11,69,4)],
        [(0,72,5),(6,69,3),(10,65,2),(13,67,2)],
        [(0,67,7),(9,64,3),(13,69,2)]],
    'combat': [
        [(0,74,3),(3,69,2),(6,72,3),(10,74,2),(12,77,3)],
        [(0,77,2),(3,76,2),(6,74,5),(12,69,2),(14,65,2)],
        [(0,67,3),(4,72,2),(6,76,3),(10,79,2),(13,76,2)],
        [(0,72,4),(6,69,4),(11,67,2),(14,69,2)]],
    'boss': [
        [(0,62,2),(2,62,2),(5,69,2),(8,74,3),(12,75,2),(14,74,2)],
        [(0,70,4),(5,67,2),(8,70,2),(11,75,4)],
        [(0,65,2),(2,65,2),(5,70,2),(8,77,3),(12,75,2),(14,74,2)],
        [(0,73,5),(6,69,2),(9,67,2),(12,64,2),(14,61,2)]],
}
TEMPOS = {
    'menu':   [72, 82, 95, 98, 92, 106, 100],
    'combat': [92, 106, 122, 130, 126, 136, 144],
    'boss':   [122, 128, 140, 146, 142, 152, 160],
}


@lru_cache(maxsize=256)
def note(voice, midi, frames):
    sound = array.array('f')
    pitch = tau*hz(midi)
    duration = frames/RATE
    attack = .004
    release = min(.055,duration*.25)
    if voice in ('pad','choir'):
        attack, release = .26, .32
    for i in range(frames):
        t = i/RATE
        p = pitch*t
        tail = 1-.45*t/duration
        if voice == 'throb':
            v = chip(p+.38*(1-math.exp(-75*t)))*(1-t/duration)**.35
        elif voice == 'triangle':
            v = sin(p)-sin(3*p)/9+sin(5*p)/25
        elif voice == 'square':
            v = chip(p)
        elif voice == 'pulse':
            v = .66*chip(p)+.45*sin(2*p)
        elif voice == 'fm':
            v = sin(p+2.2*math.exp(-11*t)*sin(2*p))
        elif voice == 'bass':
            v = .68*sin(p)+.26*chip(p*2)+.2*sin(3*p)*math.exp(-8*t)
        elif voice == 'pluck':
            v = (.66*sin(p)+.32*sin(2*p)+.21*sin(3*p))*math.exp(-9*t)
        elif voice == 'bell':
            v = sin(p+1.65*math.exp(-9*t)*sin(p*3.01))*math.exp(-5*t)
        elif voice == 'pad':
            v = .48*sin(.997*p)+.44*sin(1.003*p)+.18*sin(2*p)
        elif voice == 'choir':
            v = .54*sin(p+.1*sin(tau*t*5))+.28*sin(1.995*p)+.16*sin(p*3.007)
        elif voice == 'lead':
            vibrato = .27*min(1,4*t)*sin(tau*5.5*t)
            v = .61*sin(p+vibrato)+.28*sin(2*p+vibrato)+.17*sin(3*p)
        elif voice == 'saw':
            v = .43*chip(.995*p)+.43*chip(1.005*p)+.30*sin(2*p)+.14*sin(4*p)
        elif voice == 'brass':
            v = .54*chip(p)+.45*sin(1.996*p)+.22*sin(3.01*p)+.18*sin(4*p)
        else:
            raise ValueError(voice)
        sound.append(v*tail*envelope(t,duration,attack,release))
    return sound


@lru_cache(maxsize=None)
def drum(kind, era):
    rng = random.Random(105+era)
    length = {'kick':.26, 'snare':.19, 'hat':.065, 'open':.16, 'crash':.72, 'tom':.23}[kind]
    samples = []
    last = 0.0
    for i in range(round(length*RATE)):
        t = i/RATE
        noise = rng.uniform(-1,1)
        high = (noise-last)*.8
        last = noise
        if kind == 'kick':
            p = tau*(53*t + (1.05+.16*era)*(1-math.exp(-47*t)))
            v = sin(p)*math.exp(-12*t) + .13*high*math.exp(-220*t)
        elif kind == 'snare':
            v = (.77*noise + .53*sin(1190*t)*math.exp(-12*t))*math.exp(-19*t)
            if era >= 4:
                v += .35*noise*math.exp(-9*t)*(.5+.5*sin(t*162))
        elif kind == 'tom':
            v = sin(610*t + 12*(1-math.exp(-19*t)))*math.exp(-12*t)
        else:
            v = high*math.exp(-3*t/length)
        if era == 2:
            v = round(v*7)/7
        samples.append(v*envelope(t,length,.0015,.018))
    return samples


def music(era, context):
    bpm = TEMPOS[context][era]
    unit = 15/bpm
    menu = context == 'menu'
    boss = context == 'boss'
    bars = 4 if era < 3 else 8
    samples = [0.0]*round(RATE*unit*16*bars)

    def play(start, length, midi, gain, voice):
        sound = note(voice,midi,round(length*unit*RATE))
        mix(samples,unit*(bar*16+start),sound,gain)

    for bar in range(bars):
        root, third = CHORDS[context][bar%4]
        if era == 0:
            # Only a low alternating clock in flight. Bosses add a short pickup.
            for tick in range(0,16,8 if menu else 4):
                midi = (50,45)[tick//4%2] if not menu else (50,57)[tick//8]
                play(tick,1.05,midi,.83,'throb')
            if boss:
                play(14,.7,38,.56,'throb')
            if menu and bar%2==0:
                play(11,1.2,69,.44,'square')
                play(13,1.2,74,.42,'square')
            continue

        # Grow the low pulse into a syncopated octave bass.
        bass = [0,8] if menu else [0,4,8,12]
        if era >= 2 and not menu:
            bass = [0,3,6,8,12,14] if not boss else [0,2,4,7,8,10,12,14]
        if era >= 4 and menu:
            bass = [0,6,8,14]
        if era == 5 and not menu:
            bass = range(0,16,2)
        if era == 6 and not menu:
            bass = [0,2,3,6,8,10,11,14]
        for tick in bass:
            offset = 12 if tick in (2,6,10) else 7 if tick in (7,14) else 0
            length = 3.5 if menu and tick in (0,8) else 2.4 if era==1 else 1.5
            voice = 'triangle' if era < 3 else 'fm' if era==3 else 'bass'
            play(tick,length,root-12+offset,.56 if offset==0 else .39,voice)

        # The sparse radio call of First Signal becomes the main theme.
        lead = ['', 'square','pulse','fm','lead','saw','brass'][era]
        if menu and era>=4:
            lead = 'bell' if era==4 else 'lead'
        phrase = LEADS[context][bar%4]
        if era == 1:
            phrase = phrase[::2] if bar%2==0 else phrase[-2:]
        if bar == 7:
            phrase = [(0,69,3),(4,72 if not boss else 73,3),(8,76,2),(10,79,2),(12,81,3)]
        for tick, midi, beats in phrase:
            if bar in (4,6) and tick >= 10:
                midi -= 12
            length = beats*(.55 if era<=2 else .89)
            play(tick,length,midi,.30 if era < 4 else .34,lead)
            if era >= 4:
                play(tick+3,length,midi,.083,lead)
            if era == 6:
                play(tick,length,midi-12,.19,'saw')

        if era >= 3:
            chord = [root,root+third,root+7,root+12]
            for tick in range(1,16,4 if menu else 2):
                midi = chord[(tick//2+bar)%4]+12
                play(tick,1.6,midi,.135 if era<5 else .16,'pluck')
            if era >= 4:
                for midi in chord[:3]:
                    play(0,15.95,midi,.15 if era==4 else .185,'pad')
            if era >= 5:
                for tick in (2,6,10,14):
                    play(tick,2,chord[tick//4]+12,.12,'bell')
            if era == 6:
                for tick, index in [(0,2),(6,1),(12,0)]:
                    play(tick,5 if tick<12 else 4,chord[index]+12,.24,'choir')
                for tick in [3,11,13]:
                    play(tick,1,chord[1]+24,.10,'pluck')

        if era < 2 or (menu and era < 3):
            continue

        def hit(tick, kind, gain):
            mix(samples,unit*(bar*16+tick),drum(kind,era),gain*(.64 if menu else 1))

        kicks = [0,8] if menu or era==2 else [0,6,8,11]
        if boss:
            kicks = [0,2,6,8,10,14]
        if era==5:
            kicks = [0,4,8,12]
        elif era==6:
            kicks = [0,3,6,10,14] if not boss else [0,2,3,6,10,11,14]
        for tick in kicks:
            hit(tick,'kick',.68)
        for tick in ([8] if era==6 else [4,12]):
            hit(tick,'snare',.35 if era<=3 else .49)
        for tick in range(2,16,4 if era==2 or menu else 2):
            hit(tick,'open' if era>=4 and tick%8==6 else 'hat',.145 if tick%4 else .07)
        if era >= 3 and bar%4 == 3:
            for tick in [13,14,15]:
                hit(tick,'tom' if tick==14 else 'snare',.19+.07*(tick-13))
        if era >= 5 and bar%4==0:
            hit(0,'crash',.23)
        if era==6:
            for tick in [5,7,13,15]:
                hit(tick,'hat',.11)
    # Soft saturation keeps quiet parts audible under the weapon effects.
    for i, value in enumerate(samples):
        end = min(1,(len(samples)-1-i)/(.02*RATE))
        samples[i] = math.tanh(value*1.18)*end
    return normalize(samples,.35)


def unlock(era):
    """Twelve beats at 180 BPM. The ship transforms on beat five in era_reveal.gd."""
    step = 1/3
    samples = [0.0]*(4*RATE)
    voices = ['square','square','pulse','fm','lead','saw','brass']

    def play(beat, length, midi, gain, voice):
        mix(samples, beat*step, note(voice,midi,round(length*step*RATE)), gain)

    # A familiar ascending pickup, then the newly earned instrument answers.
    for beat, midi in [(0,50),(1,57),(2,62),(2.5,65),(3,69),(3.5,72)]:
        play(beat, .68 if beat<2 else .40, midi, .43, voices[era-1])
        if era>=3:
            play(beat, .45, midi+12, .22, 'bell')
    for beat, midi in [(4,74),(5.5,69),(6,77),(7,76),(8,74),(9,81)]:
        length = 2.94 if beat==9 else 1.28 if beat==4 else .42 if beat==5.5 else .87
        play(beat,length,midi,.52,voices[era])
        if era>=3:
            play(beat+.21,length,midi,.13,'pluck')
        if era>=5:
            play(beat,length,midi-12,.29,'brass')
    for beat, root, third in [(4,46,4),(6,48,4),(8,50,3)]:
        length = 3.94 if beat==8 else 1.94
        play(beat,length,root-12,.72,'triangle' if era<3 else 'bass')
        if era>=2:
            mix(samples,beat*step,drum('kick',era),.75)
            play(beat+.5,.75,root+7,.25,'pulse')
        if era>=3:
            mix(samples,(beat+1)*step,drum('snare',era),.36)
            for i in range(4):
                play(beat+i*.5,.49,root+[0,third,7,12][i]+12,.25,'pluck')
        if era>=4:
            for interval in (0,third,7):
                play(beat,length,root+interval,.24,'pad')
        if era>=5:
            mix(samples,beat*step,drum('crash',era),.19)
            for i in range(8):
                play(beat+i*.25,.42,root+[0,7,12,15][i%4]+12,.16,'bell')
        if era==6:
            play(beat,length,root+19,.46,'choir')
            for i in (0,1.5):
                mix(samples,(beat+i)*step,drum('tom',era),.54)
    for i, value in enumerate(samples):
        samples[i] = math.tanh(value*1.35)*min(1,(len(samples)-1-i)/(.18*RATE))
    return normalize(samples,.35)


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
        tracks = {name: effect(name,era) for name in CUES}
        for context in TEMPOS:
            tracks['music_'+context] = music(era,context)
        if era > 0:
            tracks['unlock'] = unlock(era)
        for name, samples in tracks.items():
            path = ROOT/f'assets/audio/era_{era:02}/{name}.wav'
            write(path, samples)
            manifest.append(dict(id=name, era=era, path=str(path.relative_to(ROOT)),
                                 sample_rate=RATE, channels=1, bits=16, frames=len(samples),
                                 peak_limit=.6 if name in CUES else .35,
                                 loop=name.startswith('music_'), source='tools/make_audio.py',
                                 creator='Original code-authored synthesis and composition',
                                 ai_generation=None, status='development audio'))
        # Same actions at the same times for a direct comparison across eras.
        excerpt = [v*.69 for v in tracks['music_combat'][:round(4.8*RATE)]]
        for name, start, gain in [('shot',.48,.86), ('destroy',.80,1.1),
                                  ('boss_warning',1.55,1.2), ('pulse',2.34,1.12),
                                  ('pulse_ready',3.43,1.05)]:
            mix(excerpt,start,tracks[name],gain)
        for i, sample in enumerate(excerpt):
            preview.append(sample*envelope(i/RATE,4.8,.003,.14))
        print(f'Rendered era {era}', flush=True)
    (ROOT/'assets/audio/manifest.json').write_text(json.dumps(manifest, indent=2)+'\n')
    write(ROOT/'docs/audio-preview.wav', preview)
    print(f'Created {len(manifest)} original era-specific WAVs and a seven-era listening preview')


if __name__ == '__main__':
    main()
