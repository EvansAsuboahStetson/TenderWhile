"""Offline stereo ambience. Python 3, NumPy. Run from repository root."""
from pathlib import Path
import wave
import numpy as np

rate, seconds = 24000, 36
n = rate*seconds
t = np.arange(n)/rate
hz = np.fft.rfftfreq(n, 1/rate)
rng = np.random.default_rng(3401)
rand = rng.uniform

def normalized(x):
    return x/np.sqrt(np.mean(x*x))

def band(lo, hi, tilt=.52):
    spectrum = rng.normal(size=len(hz))+1j*rng.normal(size=len(hz))
    shape = (hz+lo)**(-tilt) / np.sqrt((1+(lo/(hz+.01))**6)*(1+(hz/hi)**8))
    spectrum[0] = 0
    return normalized(np.fft.irfft(spectrum*shape))

def swell(cycles, phase=0):
    return .5-.5*np.cos(np.pi*2*cycles*t/seconds+phase)

def pan(track, offset, signal, balance):
    i = (int(offset*rate)+np.arange(len(signal)))%n
    track[i,0] += signal*np.sqrt(1-balance)
    track[i,1] += signal*np.sqrt(balance)

def droplets(track, density):
    # Independent impacts, resonances and diffuse early reflections on glass.
    u = np.arange(int(.075*rate))/rate
    for _ in range(density*seconds):
        f = rand(370,1880)
        drop = np.sin(2*np.pi*f*u*(1+.026*np.exp(-135*u)))
        click = rng.normal(size=len(u))*np.exp(-380*u)
        level = .16+rand()**6*1.82
        wavelet = (drop*.50*np.exp(-rand(120,270)*u)+click*1.9)*(1-np.exp(-2600*u))
        when, x = rand(0,seconds),rand(.04,.96)
        pan(track,when,level*wavelet,x)
        pan(track,when+.027,.26*level*wavelet,1-x)

def birds(track):
    for start in (2.4, 9.8, 17.3, 29.6):
        x, f = rand(.14,.86),rand(1540,2450)
        for j in range(int(rand(2,5))):
            u = np.arange(int(rate*rand(.10,.27)))/rate
            curve = f*(rand(.8,1.1)+rand(-.24,.29)*u/u[-1]+.045*np.sin(22*u))
            song = np.sin(np.cumsum(curve)*np.pi*2/rate)*np.sin(np.pi*u/u[-1])**2
            pan(track,start,song*.43,x)
            pan(track,start+.128,song*.11,1-x)
            start += u[-1]+rand(.04,.17)

def render(kind):
    out = np.zeros((n,2))
    wind = band(84,490)
    water = band(340,3400)
    for c in range(2):
        breeze = (.52*wind+.70*band(110,615))*(.39+.34*swell(3)+.23*swell(7,c))
        shore = (.35*water+.78*band(440,3750))*(.23+.4*swell(9,c*.38)+.15*swell(17))
        if kind in ('Rain','Thunder'):
            out[:,c] = breeze*.74 + shore*.35 + band(200,6300)*(.64+.16*swell(4,c))
        elif kind=='Mist':
            out[:,c] = .39*breeze+.53*shore+.12*band(1450,6200)
        else:
            out[:,c] = breeze*.68 + .17*shore + band(285,1160)*(.08+.19*swell(5,c))
    if kind=='Rain':
        droplets(out,105)
    if kind=='Thunder':
        droplets(out,38)
        # Gently rolling thunder 2.6 s after each distant glow in the shader.
        for start in (6.6,25.6):
            broad = band(43,194)
            for c in range(2):
                u = (t-start-.04*c)%seconds
                fall = (1-np.exp(-3*u))*np.exp(-u*.48)
                rolling = .64+.23*np.cos(5*u)+.12*np.sin(11*u)
                out[:,c] += (broad*4+band(74,310)*2.1)*fall*rolling
    if kind=='Mist':
        birds(out)
    for c in range(2):
        # A quiet diffuse tail, with circular delays to preserve the loop.
        for lag in (.045,.077,.118,.151,.213):
            out[:,c] += .092*np.roll(out[:,1-c],int(rate*(lag+.003*c)))
    level = dict(Rain=.072,Thunder=.071,Mist=.045,Snow=.031)[kind]
    return (np.tanh(normalized(out)*level)*32767).astype('<i2')

if __name__=='__main__':
    for kind in ('Rain','Thunder','Mist','Snow'):
        dest = Path('App/Art')/(kind+'.wav')
        with wave.open(str(dest),'wb') as w:
            w.setparams((2,2,rate,0,'NONE',''))
            w.writeframes(render(kind).tobytes())
