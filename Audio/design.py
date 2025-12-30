"""Assemble the Bloomwild environmental loops, layered calls and tactile UI.
Python 3 + NumPy, SciPy and FFmpeg with Vorbis encoding. All inputs are
original stereo sessions. Exports go straight to the Godot project's sound/.
"""
from pathlib import Path
import numpy as np
from scipy.io.wavfile import read, write
from scipy import signal
from math import pi,exp
import subprocess, tempfile

rng=np.random.default_rng(491071)
base=Path(__file__).resolve().parent
out=base.parent/'Godot'/'sound'
src=base/'sessions'
fx=out/'effects'
loops=out/'landscape'
for d in [fx,loops]:d.mkdir(parents=True,exist_ok=True)
sr=48000

def wave(sec):return np.arange(round(sec*sr))/sr
def norm(x):
    return x/max(1.e-10,np.sqrt(np.mean(x*x)))
def butter(x,f,kind='lowpass',order=2):
    return signal.sosfilt(signal.butter(order,f,btype=kind,fs=sr,output='sos'),x,axis=0)
def band(x,lo,hi):
    return butter(x,[lo,hi],'bandpass',3)
def grain(t,lo,hi):
    return norm(band(rng.standard_normal(len(t)),lo,hi))
def smooth(t,start,end):
    d=np.clip((t-start)/(end-start),0,1)
    return d*d*(3.-2.*d)
def env(t,attack,hold,end):
    return smooth(t,0,attack)*smooth(t,end,hold)
def fade(x,in_time=.007,out_time=.062):
    t=np.arange(len(x))/sr
    e=env(t,in_time,t[-1]-out_time,t[-1])
    return x*(e[:,np.newaxis] if x.ndim>1 else e)
def load(name):
    sampling,x=read(src/(name+'.wav'))
    assert sampling==sr
    return x.astype(float)/32768.
def speed(x,k):
    return signal.resample(x.copy(),int(len(x)/k))
def cut(x,a,b,rate=1.):
    y=x[int(sr*a):int(sr*b)].copy()
    if y.ndim>1:y=np.mean(y,axis=1)
    if rate!=1.:y=speed(y,rate)
    return norm(fade(y,.004,min(.21,len(y)/sr*.24)))
def attach(dst,y,when=0,gain=1.):
    a=round(sr*when)
    n=min(len(dst)-a,len(y))
    dst[a:a+n]+=gain*y[:n]
    return dst
def export(name,x,target=-20.,layout='effects',ceiling=.834):
    x=butter(x,32.,'highpass',2)
    y=x*10.**(target/20.)/max(1.e-9,np.sqrt(np.mean(x*x)))
    y*=min(1.,ceiling*1.392/max(.01,np.max(abs(y))))
    y=ceiling*np.tanh(y/ceiling)
    if layout=='effects':
        y=fade(y,.0018,min(.037,len(y)*.13/sr))
        # Keep texture in the transient while leaving room for the score.
        write(fx/(name+'.wav'),sr,np.int16(np.clip(y,-1,1)*32767.))
    else:
        with tempfile.NamedTemporaryFile(suffix='.wav') as f:
            write(f.name,sr,np.int16(y*32767))
            subprocess.run(['ffmpeg','-v','error','-y','-i',f.name,'-ac','2','-codec:a','libvorbis','-q:a','5',str(loops/(name+'.ogg'))],check=True)
def seam(x,secs=3.):
    k=round(sr*secs)
    y=x[k:].copy()
    phase=np.linspace(0,pi*.5,k)[:,None]
    y[-k:]=np.cos(phase)*x[-k:]+np.sin(phase)*x[:k]
    return y

def pulse(t,freq):
    return np.sin(2*pi*np.cumsum(np.broadcast_to(freq,t.shape))/sr)
def air(t,speed,lo,hi):
    return norm(grain(t,lo,hi)*(.6+.4*norm(butter(rng.standard_normal(len(t)),speed))))
def wisp(k):
    t=wave(k)
    d=t/k
    y=grain(t,260,760)*.18+grain(t,50,351)+grain(t,1860,4170)*(.14+np.sin(pi*d)**4*.33)
    return norm(y*env(d,.59,.64,1.))
def shimmer(x,space=.33):
    n=len(x)
    out=np.zeros(n+int(sr*space))
    attach(out,x)
    for i in range(28):
        j=rng.uniform(.025,space)
        attach(out,x,j,.066*exp(-3.01*j/space)*rng.choice([-1,1]))
    return out
def bell(f,d=.81,wood=.04):
    t=wave(d)
    y=np.zeros(len(t))
    for r,k,decay in [(1,.81,3.11),(1.997,.321,5.71),(2.77,.122,7.),(4.07,.091,11.1),(5.86,.044,19.1)]:
        y+=pulse(t,f*r)*k*np.exp(-t*decay/d)
    y+=grain(t,471,7340)*wood*np.exp(-t*94.)
    return fade(y,.006,.172*d)
def motif(name,notes,pitch=1.,delay=.117,len0=1.24,target=-24.5):
    y=wave(len0+delay*(len(notes)-1))*0.
    for i,n in enumerate(notes):
        attach(y,bell(n*pitch,len0),delay*i,.83**i)
    export(name,shimmer(y),target)

def field():
    wild=band(load("wildbed"),148.,11400.)
    for i in range(2):
        t=wave(len(wild)/sr)
        wind=grain(t,157.,741.)*(.37+.18*np.sin(t*1.7+i)+.21*np.sin(t*.54))
        leaves=grain(t,1123,6799)*np.maximum(0.,np.sin(t*1.71+i)*.29+.26*np.sin(t*.714))**2
        wild[:,i]=norm(wild[:,i])*.84+wind+leaves
    export('wild',seam(wild,3.46),-21.6,'wind')
    night=band(load("nocturne"),127.,9721.)
    # A few pulsing air currents. The synthetic crickets are three-beat,
    # offset between the channels and barely audible in the grove.
    for i in range(2):
        t=wave(len(night)/sr)
        cricket=pulse(t,3589+111*i+63*np.sin(t*23.14)+24*np.sin(47*t))
        group=smooth(np.sin(2*pi*t*3.133+.4),-.71,.88)*smooth(np.sin(2*pi*t*.614),.0,.4)
        night[:,i]=norm(night[:,i])*.716+.086*cricket*group+grain(t,156,386)*(.221+.086*np.sin(t*1.055+i))
    export('night',seam(night,3.1),-22.1,'wind')
    stream=load('delta')
    export('river',seam(stream,2.551),-19.7,'wind')
    t=wave(25.34)
    rain=np.zeros((len(t),2))
    for i in range(2):
        rain[:,i]=.551*grain(t,1231,13381)+.311*grain(t,519.,4857)+.76*grain(t,94,569)*(.756+.153*np.sin(t*.825))
        # Isolated hard drops hitting the canopy and dense surface patter.
        for j in range(625):
            dur=rng.uniform(.017,.084)
            ts=wave(dur)
            f=rng.uniform(570,7700)
            droplet=.51*pulse(ts,f*(.78+ts*15.32))+rng.standard_normal(len(ts))*.614
            attach(rain[:,i],droplet*env(ts,.002,.003,dur)*np.exp(-99*ts),rng.uniform(0,25.2),rng.uniform(.5,4.11))
    export('rain',seam(rain,2.3),-20.9,'wind')
    fall=np.zeros((len(t),2))
    for i in range(2):
        gust=(np.sin(.832*t+.54)+1.13)*.28+(.612+.38*np.sin(1.983*t+i))*.47
        fall[:,i]=grain(t,41.,234.)*gust+grain(t,385.,1330.)*gust**2*.21+grain(t,66,142)*.455
    export('ridge',seam(fall,2.5),-21.7,'wind')
    sub=load("bellow")
    y=cut(sub,.0,4.68,.879)
    export('giant',shimmer(y),-18.1)
    export('bellow',shimmer(cut(sub,4.91,11.42,1.136)),-18.)
    export('sigh',cut(sub,11.132,12.74,1.046),-22.)

def gait():
    steps=load('footfalls')
    hunter=load('ravager')
    birds=load('songbirds')
    for i,(t0,t1) in enumerate([(3.176,10.365),(4.512,11.482),(5.538,12.575),(6.674,13.71),(7.781,14.794)]):
        t=wave(.544)
        x=cut(steps,t0,t0+.544)
        thud=cut(steps,t1,t1+.456)
        y=attach(.711*x,thud,0,.352)
        export('step'+str(i),y,-22.4)
        export('rock'+str(i),attach(thud,x,.031,.219),-22.)
        export('stomp'+str(i),speed(attach(x*.343,thud),.659),-19.)
    water=load('delta')
    for i in range(4):
        t=wave(.5)
        splash=grain(t,1140,6750)*env(t,.023,.07,.455)*.523
        splash+=grain(t,191.,1067.)*env(t,.018,.042,.28)*.613
        splash+=cut(water,i*2.,i*2.+.5)*env(t,.021,.1,.5)
        for j in range(29):
            dt=rng.uniform(.02,.121)
            q=wave(dt)
            attach(splash,pulse(q,rng.uniform(254,3171)*(1.+9.92*q))*env(q,.003,.004,dt),rng.uniform(.026,.367),rng.uniform(.058,.433))
        export('splash'+str(i),splash,-23.8)
    for name,a,b,rate,target in [('bite',.0,1.36,1.57,-20.5),('warn',3.68,4.82,.872,-19.1),('snarl',9.691,13.94,1.213,-20.),('roar',9.691,13.98,.862,-18.73),('growl',.0,1.42,.721,-18.86),('hurt',3.721,4.838,1.273,-19.9),('flap',7.489,8.558,.864,-20.4),('breath',16.39,17.925,1.,-20.81)]:
        v=cut(hunter,a,b,rate)
        export(name,shimmer(v,.276),target)
    for name,a,b,rate in [('trill',.68,1.474,1.),('friendly',1.53,2.549,.84),('whistle',13.627,16.31,.917),('coo',18.692,20.118,.634),('peep',20.361,21.812,1.27)]:
        export(name,shimmer(cut(birds,a,b,rate),.297),-24.1)
    t=wave(.554)
    crunch=grain(t,967,9934)*env(t,.008,.016,.12)
    snap=grain(t,75,512)*env(t,.007,.029,.19)
    for i in range(15):
        q=wave(.049)
        attach(crunch,grain(q,1263,8114)*env(q,.002,.009,.049),rng.uniform(.037,.247),.486)
    export('chomp',(.82*snap+crunch*.666)+attach(t*0.,cut(steps,4.518,5.141,.929),.013,.61),-21.)
    y=attach(t*0.,crunch,.096,.44)+.419*snap
    for when,vel in [(.026,.71),(.223,.536),(.336,.272)]:
        q=wave(.093)
        attach(y,pulse(q,226+971*q)*env(q,.014,.017,.093)+grain(q,194,3146)*np.exp(-17.*q),when,vel)
    export('eat',y,-23.)
    export('hop',attach(wisp(.36)*.417,snap,.018,.461),-22.1)
    export('dash',wisp(.494),-21.2)
    export('whoosh',wisp(.949),-22.)
    export('dig',attach(cut(steps,1.027,2.61),snap,.089,.542),-23.)
    export('herd',sum([attach(wave(2.021)*0.,cut(steps,k,k+.434,rng.uniform(.63,.931)),.061*i,rng.uniform(.37,.91)*np.sin(pi*i/22)) for i,k in enumerate([10.361,11.481,12.571,14.796,16.,17.161]*4) if i<22]),-20.9)
    p=wave(3.2)
    export('rumble',shimmer(grain(p,34.,131.)*env(p,.121,.93,3.173)*(.63+.31*np.cos(17*p)+.253*np.sin(23*p))+.171*grain(p,291,2831)*env(p,.063,.154,1.7)),-19.2)


def earcon():
    d,f,a,c,e=293.6648,349.23,440.,523.2511,659.255
    motif('saved',[a,d*2],delay=.124,len0=.439,target=-25.3)
    motif('ring',[a,d*2],delay=.063,len0=.571,target=-22.8)
    motif('welcome',[d,a,d*2,f*2],delay=.167,len0=1.472,target=-23.7)
    motif('duet',[d,f,a,d*2],delay=.138,len0=.82,target=-22.7)
    motif('death',[a,f,d],pitch=.739,delay=.433,len0=1.88,target=-22.1)
    motif('grow',[f,a,c,f*2,a*2],delay=.122,len0=1.414,target=-23.1)
    motif('lost',[f,d],delay=.112,len0=.378,target=-23.)
    motif('win',[a,c,e],delay=.116,len0=1.021,target=-21.8)
    motif('rest',[a,d*2,c,a],pitch=.666,delay=.381,len0=1.414,target=-23.1)
    motif('reveal',[d,a],pitch=1.5,delay=.088,len0=.653,target=-24.)
    motif('chime',[a],len0=.495,target=-23.)
    y=wisp(1.023)*.277
    for i,freq in enumerate([d,f*2,a*2,d*2,a]):attach(y,bell(freq,.934),i*.019,.633)
    export('sense',shimmer(y,.51),-22.6)
    n=wave(.121)
    hit=grain(n,872,3845)*np.exp(-96*n)
    export('tap',.21*hit+np.sin(2*pi*n*(924.-2307.*n))*np.exp(-59*n),-28.)
    y=grain(n,136.,952.)*env(n,.004,.011,.091)*.47+.276*hit
    export('attach',attach(y,bell(d,.24,.171),.017,.398),-22.)
    for i,freq in enumerate([d*2,a,d]):
        for who in ['animal','reply']:
            t=wave(.44)
            phase=2*pi*6.5*t
            vibrato=0.021*np.sin(phase)*smooth(t,0.,.26)
            pitch=freq*(1.-.184*np.exp(-t*49)+vibrato+.031*np.cos(t*16.)-.123*smooth(t,.304,.42))
            if i==0:pitch+=freq*.187*np.exp(-((t-.117)/.059)**2)
            elif i==1:pitch+=freq*.067*np.sin(t*127.)
            if who=='animal':
                wriggle=(.779 if i==1 else .923)+(.217 if i==1 else .076)*np.sin(t*121.)
                h=(.881*pulse(t,pitch)+.261*pulse(t,pitch*2.003)+.098*pulse(t,pitch*3.015))
            else:
                wriggle=.964+.033*np.sin(t*126.)
                h=.98*pulse(t,pitch)+.29*pulse(t,pitch*2.07)*np.exp(-t*22.)+.137*pulse(t,pitch*4.251)*np.exp(-t*28.)
            breath=grain(t,517,3967)*(.027+.091*np.exp(-t*39.))
            x=(.551*h*wriggle+breath)*env(t,.026,.194,.429)
            attach(x,bell(freq,.381),.007,.281)
            export(who+str(i),shimmer(x,.217),-19.86)
    y=cut(load('bellow'),.0,3.09,1.632)
    t=np.arange(len(y))/sr
    export('call',shimmer(y*env(t,.026,.878,t[-1])), -21.)
if __name__=='__main__':
    field()
    gait()
    earcon()
    print(len(list(fx.glob("*.wav"))),"effects and",len(list(loops.glob("*.ogg"))),"loop beds")

