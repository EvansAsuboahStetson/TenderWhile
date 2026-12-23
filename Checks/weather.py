"""Verify the shipped stereo loops and the two delayed thunder swells."""
from pathlib import Path
from array import array
import wave

for name in ("Rain", "Thunder", "Mist", "Snow", "Lake", "Ocean", "Forest", "City", "Dock", "Beach", "Porch", "Balcony"):
    with wave.open(str(Path("App/Art") / (name + ".wav")), "rb") as track:
        rate = track.getframerate()
        assert rate == 24000 and track.getnframes() == 36 * rate
        assert track.getnchannels() == 2 and track.getsampwidth() == 2
        samples = array("h", track.readframes(36 * rate))
        assert samples[::2] != samples[1::2]
        assert 1000 < max(map(abs, samples)) < 30000
        def power(sec):
            block = samples[2*sec*rate:2*(sec+1)*rate]
            return sum(x*x for x in block)/len(block)
        assert min(power(sec) for sec in range(36)) > 100
        if name == "Thunder":
            for flash in (4, 23):
                assert power(flash+3) > 1.5*power(flash)
