"""Render friction over walnut, following the outward and return arcs in TrayMotion."""
import math
import random
import struct
import sys
import wave
from pathlib import Path

rate = 44100
frames = round(1.65 * rate)
turn = .38
rng = random.Random(1804)
# The same small variations in wood grain are crossed twice, in reverse order.
grain = [rng.uniform(.5, 1.35) for _ in range(130)]
modes = []
for hz, decay, weight in [(183, 75, .68), (302, 145, .53), (476, 192, .48),
                          (765, 310, .30), (1182, 490, .22), (2115, 760, .12)]:
    radius = math.exp(-decay/rate)
    angle = math.tau*hz/rate
    modes.append([2*radius*math.cos(angle), -radius**2,
                  weight * math.sin(angle) * math.sqrt(1-radius), 0., 0.])

signal = []
smooth = low = 0.
for i in range(frames):
    t = i/(frames-1)
    if t < turn:
        angle = math.pi*.5*t/turn
        position, speed = math.sin(angle), math.cos(angle)
    else:
        angle = math.pi*(t-turn)/(1-turn)
        position, speed = .5+.5*math.cos(angle), .61*math.sin(angle)
    distance = position*126
    k = int(distance)
    roughness = grain[k] + (grain[k+1]-grain[k])*(distance-k)
    ramp = min(1, i/(.034*rate), (frames-1-i)/(.065*rate))
    velocity = roughness * speed**.88 * ramp
    noise = rng.uniform(-1, 1)
    smooth += (.075+.24*speed)*(noise-smooth)
    low += .035*(smooth-low)
    drive = (smooth-low)*velocity
    sound = drive*.39
    for mode in modes:
        a, b, gain, one, two = mode
        value = a*one + b*two + gain*drive
        mode[3], mode[4] = value, one
        sound += value
    signal.append(sound*ramp)

gain = 10400/max(map(abs,signal))
path = Path(sys.argv[1]) if len(sys.argv)>1 else Path(__file__).resolve().parents[1]/"App/Art/Slide.wav"
with wave.open(str(path), "wb") as track:
    track.setparams((1, 2, rate, 0, "NONE", ""))
    track.writeframes(struct.pack(f"<{frames}h", *(round(s*gain) for s in signal)))
