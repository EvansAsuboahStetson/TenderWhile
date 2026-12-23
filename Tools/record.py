"""After the Rain. An original felt piano miniature and a short needle cue."""
from pathlib import Path
import numpy as np
import wave

rate = 32000
rng = np.random.default_rng(51)
def save(name, samples, level):
    path = Path("App/Art") / (name + ".wav")
    with wave.open(str(path),"wb") as f:
        f.setparams((2,2,rate,0,"NONE",""))
        f.writeframes(np.round(samples * (32767 * level / np.max(abs(samples)))).astype("<i2").tobytes())

cue = rng.normal(size=(rate,2))
t = np.arange(rate) / rate
cue = np.cumsum(cue,axis=0)
cue = cue - np.roll(cue,14,axis=0)
cue *= .002
for pos in [.02,.043,.15,.31,.43,.59,.68]:
    d = np.maximum(0,t-pos)
    cue += ((.31 if pos==.02 else .046)*np.exp(-d*110)*np.sin(2*np.pi*(120+pos*810)*d))[:,None]
save("Needle",cue*np.minimum(1,25*np.minimum(t,1-t))[:,None],.15)

beat = .93
bars = [
(38,57,62,66,69),(45,57,61,64,71),(47,54,62,66,69),(43,55,59,62,66),
(40,55,59,64,66),(42,54,57,62,69),(43,55,59,62,71),(45,57,62,64,69),
(38,57,62,66,73),(45,57,61,64,71),(47,54,62,66,69),(43,55,59,62,67),
(40,52,59,64,66),(45,55,59,64,69),(38,54,57,62,66),(38,57,62,66,69)]
music = np.zeros((int(rate*(len(bars)*4*beat+9)),2))
def note(at,key,volume):
    start = int((at*beat+rng.uniform(.04,.071))*rate)
    t = np.arange(8*rate)/rate
    freq = 440.*2**((key-69)/12)
    theta = 2*np.pi*freq*t
    signal = np.zeros(len(t))
    for n,weight in enumerate([1,.32,.11,.077,.026,.019,.008],1):
        phase = theta*n*(1+.000076*n*n)
        signal += weight*(np.sin(phase)+.58*np.sin(phase*1.0014))*np.exp(-t*(.52+.36*(n-1)+freq*.00062))
    signal *= volume*(1-np.exp(-t*135))*np.minimum(1,8-t)
    pan = .47+(key-55)*.009
    music[start:start+len(t)] += signal[:,None]*np.sqrt([1-pan,pan])
for i,(bass,low,third,fifth,high) in enumerate(bars):
    note(4*i,bass,.52)
    note(4*i+.12,low,.24)
    note(4*i+.78,third,.29)
    note(4*i+1.46,fifth,.23)
    if i not in (3,7,14):
        note(4*i+(2.4 if i%2 else .22),high,.39)
    if i in (1,5,9,12): note(4*i+3.17,fifth,.2)
    if i in (2,6,10): note(4*i+2.8,third+12,.26)
dry=music.copy()
for delay in rng.uniform(.04,2.3,64):
    offset=int(delay*rate)
    music[offset:] += dry[:-offset,::-1]*.105*np.exp(-delay*1.98)
save("AfterRain",music,.51)
