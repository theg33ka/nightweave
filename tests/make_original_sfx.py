"""Bake Nightweave's original one-shot sound design. Pure stdlib, no sample inputs."""
from pathlib import Path
import math, random, struct, wave
OUT=Path(__file__).resolve().parents[1]/'assets'/'audio'/'r5'
SR=32000
TAU=math.tau
DUR={
 'brace':.21,'shard':.25,'rift':.33,'surf':.32,'thorn':.23,'veil':.26,'signal':.25,'comet':.34,
 'cast':.46,'crumble':.15,'hurt':.27,'down':.55,'revive':.50,'shard_xp':.12,'level':.49,
 'elite':.61,'danger':.31,'step':.105,'reload':.15,'ui':.075,'evolve':.53}
def bake(kind,seed):
    rng=random.Random(seed)
    q=rng.uniform(.91,1.10)
    dur=DUR[kind]*rng.uniform(.96,1.04)
    n=int(dur*SR)
    low=mid=high=slow=last=hp=0.
    ph=[rng.uniform(-.45,.45) for _ in range(4)]
    g=[rng.uniform(0.,TAU) for _ in range(4)]
    vals=[]
    for i in range(n):
        t=i/SR
        x=t/dur
        white=rng.uniform(-1,1)
        low+=.032*(white-low); mid+=.18*(white-mid); high+=.55*(white-high);slow+=.011*(white-slow)
        bass=low*3.6; air=(high-mid)*1.8; grit=(mid-low)*2.5
        def tone(j,f):
            ph[j]+=TAU*f*q/SR
            return math.sin(ph[j])
        def dec(s):
            return math.exp(-t/s)
        def tap(at,s):
            d=t-at
            return 0. if d<0 else min(1.,d/.0016)*math.exp(-d/s)
        if kind=='brace': # short padded punch, rattling wrist iron
            y=.84*dec(.062)*tone(0,84+118*dec(.023))+.34*grit*(dec(.045)+.50*tap(.034,.028))+.18*dec(.073)*tone(1,386)
        elif kind=='shard': # brittle shards breaking into an icy afterimage
            y=.49*dec(.092)*tone(0,1770+600*dec(.03))+.31*dec(.052)*tone(1,2840)+.57*air*(dec(.03)+.36*tap(.048,.038))
        elif kind=='rift': # unstable low sweep and moving granular rim
            y=.74*dec(.14)*tone(0,71+132*dec(.077))+.44*bass*(.2+math.sin(math.pi*x)**1.5)+.2*dec(.14)*tone(1,240+65*math.sin(31*t))
        elif kind=='surf':
            y=(.38*bass+.7*grit+.29*air)*(.11*dec(.02)+math.sin(math.pi*x**.62)**2)+.18*dec(.13)*tone(0,118+120*dec(.08))
        elif kind=='thorn':
            ticks=dec(.026)+.83*tap(.023,.026)+.50*tap(.063,.039)
            y=(.72*grit+.25*air)*ticks+.4*(dec(.073)+.22*tap(.046,.048))*tone(0,290+320*dec(.04))
        elif kind=='veil':
            y=(.54*air+.41*grit)*math.sin(math.pi*x**.72)**1.7+.35*tone(0,420+490*math.sin(math.pi*x))*(dec(.07)+.31*tap(.064,.046))
        elif kind=='signal':
            am=(.58+.42*math.sin(141*t+g[1]))
            y=.39*grit*am*dec(.11)+.53*tone(0,655+190*math.sin(19*t))*am*dec(.089)+.24*tone(1,1035-360*x)*dec(.11)
        elif kind=='comet':
            y=.59*air*(dec(.018)+.60*tap(.024,.043))+.6*tone(0,144+1060*dec(.037))*dec(.083)+.23*tone(1,2250-1140*x)*dec(.12)
        elif kind=='cast':
            y=(.31*air+.51*grit)*math.sin(math.pi*x**.68)**1.7+.53*tone(0,190+610*math.sin(math.pi*x**.71)**2)*math.sin(math.pi*x)**2+.19*dec(.16)*tone(1,103+50*dec(.08))
        elif kind=='crumble':
            y=(.69*grit+.32*bass)*(dec(.036)+.43*tap(.035,.025)+.17*tap(.070,.017))+.19*dec(.035)*tone(0,158)
        elif kind=='hurt':
            y=(.54*grit+.25*air)*(dec(.034)+.62*tap(.070,.047))+.70*tone(0,78+98*dec(.04))*(dec(.062)+.48*tap(.070,.072))
        elif kind=='down':
            y=.79*tone(0,61+190*dec(.13))*dec(.20)+(.36*bass+.23*grit)*(.85*dec(.07)+.71*tap(.14,.11))
        elif kind=='revive':
            y=(.56*air+.35*grit)*math.sin(math.pi*x)**2+.51*tone(0,180+710*(1.-dec(.18)))*math.sin(math.pi*x**.78)**2+.11*tone(1,1220+210*x)*math.sin(math.pi*x)**2
        elif kind=='shard_xp': # small glass bead / not a melodic jingle
            y=.5*tone(0,1580+550*dec(.013))*dec(.033)+.29*tone(1,2770)*dec(.019)+.37*air*dec(.014)
        elif kind=='level':
            y=.42*tone(0,540+430*(1.-dec(.072)))*dec(.15)+.43*tone(1,1453+80*dec(.023))*dec(.115)+.26*tone(2,2348)*dec(.09)+.29*air*(dec(.022)+math.sin(math.pi*x)**2*.36)
        elif kind=='elite': # large bowed-metal scrape; unlike player weapons
            z=math.sin(math.pi*x**.77)**1.4
            y=.57*tone(0,102+37*math.sin(math.pi*x))*z+.33*tone(1,159+13*math.sin(24*t))*z+.55*grit*z*(.6+.4*math.sin(44*t+g[0]))+.27*bass*dec(.2)
        elif kind=='danger':
            y=(.65*air+.42*grit)*(.03+math.sin(math.pi*x**1.5)**1.5)+.38*tone(0,900+380*x)*math.sin(math.pi*x)**2*(.7+.3*math.sin(96*t))
        elif kind=='step':
            y=(.55*bass+.42*grit)*(dec(.025)+.32*tap(.021,.027))+.34*dec(.032)*tone(0,61+36*dec(.017))
        elif kind=='reload':
            y=(.61*air+.38*grit)*(dec(.015)+.69*tap(.05,.024))+.19*tone(0,695)*tap(.05,.034)
        elif kind=='ui':
            y=.4*grit*dec(.012)+.5*tone(0,823+260*dec(.008))*dec(.019)
        elif kind=='evolve':
            z=math.sin(math.pi*x**.62)**2
            y=.53*tone(0,330+690*math.sin(math.pi*x**.69))*z+.30*tone(1,1420+150*x)*z+.41*air*(.85*dec(.033)+.54*z)
        # 28 Hz DC blocker, tiny soft attack and smooth terminal fade.
        hp=.994*(hp+y-last);last=y
        vals.append(hp*min(1.,t/.003)*min(1.,(dur-t)/.016))
    peak=max(abs(s) for s in vals)
    return b''.join(struct.pack('<h',round(s/peak*23880)) for s in vals)
def main():
    OUT.mkdir(exist_ok=True,parents=True)
    total=0
    for i,k in enumerate(DUR):
        for v in range(2):
            data=bake(k,3701+113*i+v)
            with wave.open(str(OUT/(k+'_'+str(v)+'.wav')),'wb') as w:
                w.setparams((1,2,SR,0,'NONE','not compressed'));w.writeframes(data)
            total+=len(data)
    print(f'{len(DUR)*2} original SFX, {total:,} PCM bytes at {SR} Hz')
if __name__=='__main__':main()

