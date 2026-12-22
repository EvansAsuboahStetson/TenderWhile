"""Render deterministic 36 second, seamless spatial pairs with NumPy."""
from weather import Path, wave, np, rate, seconds, n, t, rand, band, swell, pan, normalized, rng


def render(kind):
    pair = np.zeros((n, 2))
    wind = band(100, 620)
    for c in range(2):
        air = wind * .35 + .6 * band(135, 750)
        gust = .43 + .25 * swell(3, c*.6) + .25 * swell(8, .2*c)
        if kind == 'Ocean':
            # Longer breaking swells, with a short delay between sand and foam.
            cycle = 2*np.pi*5*t/seconds + .38*np.sin(2*np.pi*2*t/seconds) - .31*c
            rush = (.5-.5*np.cos(cycle))**2
            recede = .5-.5*np.cos(cycle-.88)
            pair[:,c] = air*gust*.32 + band(62, 480)*(.19+.73*rush) + band(690,5400)*(.09+.42*recede)
        elif kind == 'Lake':
            pair[:,c] = air*gust + .19*band(460,2900)*(.4+swell(17,c))
        elif kind == 'Forest':
            pair[:,c] = air*gust + band(1200,4800)*gust**3*.27 + band(65,210)*(.54 if c==0 else .12)
        else:
            pair[:,c] = .5*air*gust + .68*band(58,240) + .15*band(350,1550)
    if kind == 'City':
        for _ in range(17):
            u = (t-rand(0,seconds)+18)%seconds-18
            x = u*rand(.44,.92)*rng.choice([-1,1])
            gain = rand(.4,1.2)*np.exp(-.6*x*x)
            # A vehicle passing below the apartment.
            motor = np.sin(2*np.pi*rand(86,144)*(u-.046*np.sqrt(1+x*x)))
            car = gain*(motor*.23+band(140,920))
            for c in range(2):
                pair[:,c] += car*np.sqrt(.5+(c-.5)*np.tanh(x))
    if kind == 'Forest':
        for _ in range(270):
            u = np.arange(int(rate*.085))/rate
            crack = rng.normal(size=len(u))*np.exp(-u*rand(75,450))
            pan(pair,rand(0,seconds),crack*(.22+rand()**5*2.3),rand(.02,.21))
    if kind == 'Lake':
        for _ in range(390):
            u = np.arange(int(rate*.18))/rate
            ripple = np.sin(2*np.pi*rand(260,870)*u*(1+.55*u))*np.exp(-u*rand(35,86))
            pan(pair,rand(0,seconds),ripple*(1-np.exp(-u*460))*rand(.1,.81),rand(.04,.96))
    for lag in (.032,.074,.127):
        pair += .074*np.roll(pair[:,::-1],int(rate*lag),axis=0)
    return (np.tanh(normalized(pair)*.048)*32767).astype('<i2')


for name in ('Ocean','Lake','Forest','City'):
    with wave.open(str(Path('App/Art')/(name+'.wav')), 'wb') as dest:
        dest.setparams((2,2,rate,0,'NONE',''))
        dest.writeframes(render(name).tobytes())
