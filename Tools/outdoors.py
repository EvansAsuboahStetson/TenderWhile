"""Render deterministic outdoor spatial pairs with Python 3 and NumPy."""
from weather import np, n, t, seconds, rate, normalized, swell, band, pan, rand, birds, droplets, wave, Path


def field(name):
    mix = np.zeros((n, 2))
    breeze, bass = band(135, 700), band(48, 190)
    for side in range(2):
        gust = .21 + .27*swell(4, side*.6) + .15*swell(7)
        mix[:, side] = (.55*breeze + .7*band(190, 1290))*gust
        if name == 'Dock':
            mix[:, side] += band(340, 2990)*(.13+.32*swell(16, side*.55)**3)
        elif name == 'Beach':
            phase = 10*np.pi*t/seconds + .32*np.sin(4*np.pi*t/seconds) - side*.44
            mix[:, side] += (bass+band(70,590))*(.22+.75*(.5-.5*np.cos(phase)))
            mix[:, side] += band(660,7200)*(.15+1.18*(.5-.5*np.cos(phase-.93))**2)
        elif name == 'Porch':
            mix[:, side] += band(1000,6600)*gust**2 + .16*band(80,330)
        else:
            mix[:, side] += bass*.41 + .48*band(400,5600)
    if name == 'Porch':
        birds(mix)
    if name == 'Dock':
        for _ in range(390):
            u = np.arange(int(rate*.16))/rate
            splash = np.sin(2*np.pi*rand(280,1260)*u*(1+.85*u))*np.exp(-u*rand(28,93))
            pan(mix,rand(0,seconds),splash*(1-np.exp(-u*340))*rand(.21,1.1),rand(.01,.99))
    if name == 'Balcony':
        droplets(mix, 50)
        for _ in range(14):
            x = ((t-rand(0,seconds)+18)%seconds-18)*rand(.53,.85)
            vehicle = band(91,480)*np.exp(-.76*x*x)
            for side in range(2):
                mix[:,side] += vehicle*np.sqrt(.5+(side-.5)*np.tanh(x))
    return (np.tanh(normalized(mix)*.052)*32767).astype('<i2')


for title in ('Dock','Beach','Porch','Balcony'):
    with wave.open(str(Path('App/Art')/(title+'.wav')), 'wb') as out:
        out.setparams((2,2,rate,0,'NONE',''))
        out.writeframes(field(title).tobytes())
