"""Bake original, deterministic stereo Foley. Run with Python 3 from the project root."""
from array import array
from math import exp, sin, tau
from random import Random
import sys
import wave

rng = Random(342)
rate = 44100
size = int(3.85 * rate)
channels = [[0.] * size for _ in range(2)]


def contact(start, level, pan, pitch):
    # Shoe clearance, heel and toe. Two damped floor modes and filtered grain.
    for delay, power, decay, cutoff, bass in [
        (-.137, .21, .045, .11, 0), (-.05, .08, .055, .17, 0),
        (0, 1, .056, .089, .52),
        (.048*pitch, .56, .043, .12, .22),
        (.109, .24, .079, .11, 0), (.158, .058, .052, .32, 0)
    ]:
        low = air = 0
        for i in range(int(rate * decay * 7)):
            t = i / rate
            k = int((start + delay) * rate) + i
            noise = rng.uniform(-1, 1)
            low += cutoff * (noise - low)
            air += .023 * (noise - air)
            grain = (low - air) * (1 + .26*sin(t*230))
            resonant = sin(tau*pitch*(83*t+.13*(1-exp(-100*t))))
            resonant += .39 * sin(tau*pitch*151*t) * exp(-t*19)
            env = (1 - exp(-t * (75 if bass == 0 else 720))) * exp(-t/decay)
            sample = (grain + bass*resonant) * level * power * env
            channels[0][k] += sample*(1-pan)
            channels[1][k] += sample*(1+pan)


for index, (level, pitch) in enumerate([(1, .99), (.77, 1.12), (.93, .94), (.61, 1.14)]):
    contact(.44 + index*.72, level, .16 if index%2 else -.16, pitch)
# Sparse wall reflections plus the short diffuse tail of a furnished room.
for ch in channels:
    dry = ch[:]
    for i in range(25):
        delay = rng.uniform(.009, .029) + i*.007
        offset = int(delay*rate)
        gain = rng.choice([-1, 1]) * .15 * exp(-delay/.07)
        for j in range(offset, size):
            ch[j] += gain*dry[j-offset]
scale = 7400 / max(abs(x) for ch in channels for x in ch)
pcm = array('h', (round(x*scale) for pair in zip(*channels) for x in pair))
if sys.byteorder != 'little':
    pcm.byteswap()
with wave.open('App/Art/Steps.wav','wb') as f:
    f.setparams((2,2,rate,0,'NONE','not compressed'))
    f.writeframes(pcm.tobytes())
