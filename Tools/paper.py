"""Render a short, deterministic paper fold and slide from filtered noise."""
import math
import random
import struct
import wave
from pathlib import Path

rng = random.Random(154)
rate = 44100
slow = fast = 0.
samples = []
creases = [(rng.uniform(.09, .44), rng.uniform(.001, .009), rng.uniform(.08, .32))
           for _ in range(32)]
for i in range(rate):
    t = i / rate
    def pulse(at, width):
        return math.exp(-((t-at)/width)**2)
    n = rng.uniform(-1, 1)
    slow += .104 * (n-slow)
    fast += .51 * (n-fast)
    crinkle = sum(gain*pulse(at, width) for at, width, gain in creases)
    friction = .5*pulse(.24, .127) + .36*pulse(.71, .123)
    touch = pulse(.484, .024) * math.sin(2*math.pi*178*t)
    level = (fast - slow)*(friction + crinkle) + .17*touch + .65*slow*friction
    samples.append(round(9800*level*min(1, t*40, (1-t)*40)))
with wave.open(str(Path(__file__).resolve().parents[1]/'App/Art/Paper.wav'), 'wb') as out:
    out.setparams((1, 2, rate, 0, 'NONE', 'not compressed'))
    out.writeframes(struct.pack('<%dh' % len(samples), *samples))
