"""Check the shipped slide against the timing and turn in Room/Tray.swift."""
from pathlib import Path
import math
import re
import struct
import wave

source = Path("Room/Tray.swift").read_text().split("enum TrayMotion {")[1]
duration = float(re.search(r"duration = ([\d.]+)", source)[1])
turn = float(re.search(r"if t < ([\d.]+)", source)[1])
with wave.open("App/Art/Slide.wav", "rb") as track:
    rate, count = track.getframerate(), track.getnframes()
    assert track.getnchannels() == 1 and track.getsampwidth() == 2
    assert count == round(rate * duration)
    samples = struct.unpack(f"<{count}h", track.readframes(count))

def level(center):
    index = round(center * count)
    values = samples[index-rate//30:index+rate//30]
    return math.sqrt(sum(s*s for s in values) / len(values))

outward, returning = level(.12), level(.69)
assert outward > returning > 300
assert level(turn) < returning * .22
assert max(map(abs, samples)) < 16384
assert samples[0] == samples[-1] == 0
