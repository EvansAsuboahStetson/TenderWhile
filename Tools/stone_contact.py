"""Generate a short, damped onyx-on-wood contact using only the standard library."""
import math
import random
import struct
import wave
from pathlib import Path

rng = random.Random(82)
rate = 44100
samples = []
grain = 0
for i in range(rate // 2):
    t = i / rate
    grain = grain * .81 + rng.uniform(-.19, .19)
    body = sum(level * math.sin(math.tau * hz * t) * math.exp(-decay * t)
               for hz, level, decay in ((166, .47, 21), (253, .25, 32),
                                        (521, .14, 49), (1074, .065, 98)))
    contact = body + grain * .6 * math.exp(-125 * t)
    samples.append(int(13000 * contact * (1 - math.exp(-950 * t))))
path = Path(__file__).resolve().parents[1] / 'App' / 'Art' / 'Contact.wav'
with wave.open(str(path), 'wb') as track:
    track.setparams((1, 2, rate, 0, 'NONE', ''))
    track.writeframes(struct.pack('<%dh' % len(samples), *samples))
