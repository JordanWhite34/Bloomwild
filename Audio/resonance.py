"""Prepare the animal call library, mouth motion curves and a dry review reel.
Inputs are original 48 kHz stereo field sessions. Run with Python 3 + NumPy and
SciPy. Frequencies are in Hz, all times in seconds. See design.py for routing.
"""
from pathlib import Path
from scipy import signal
import json
import numpy as np
from scipy.io import wavfile
import design as d
sr=d.sr
def segment(name,start,end,rate=1.,lo=40,hi=11200):
    x=d.cut(d.load(name),start,end,rate)
    return d.norm(d.band(x,lo,hi))

def sample(tag,*a,**kw):
    return segment("voice_"+tag,*a,**kw)

def layers(*parts):
    out=np.zeros(max(round(start*sr)+len(x) for start,x,g in parts))
    for when,x,gain in parts:
        d.attach(out,x,when,gain)
    return d.fade(out,.011,.092)

def bend(x,times,values):
    # A flexible oral cavity draws the upper harmonics down at the end.
    k=np.arange(len(x))
    curve=np.interp(k/sr,times,values)
    u=np.cumsum(curve)
    return d.norm(np.interp(np.arange(round(u[-1])),u,x))

def air(t,density=1.):
    x=sample("ash",6.61,7.73,1.46,62,2980)
    y=sample("granite",1.061,1.829,1.154,81,4700)
    return d.speed(layers((.01,x,.719),(.119,y,density)),t)

def call_bank():
    # Sweeten the contact calls with material from the same animal or a
    # second register played at chest pitch. No synthetic pitched oscillators.
    so=sample("forest",.228,1.884,1.116,61,5610)
    co=sample("forest",2.16,3.178,.894,75,3900)
    fog=sample("veil",.35,2.82,1.392,73,1900)
    hoot=sample("forest",.842,1.873,.555,62,5990)
    rock=sample("granite",1.106,1.93,.623,51,3410)
    sn=segment("ravager",16.23,17.927,1.183,141,9340)
    breath=bend(sn,[.0,.216,.61,1.37],[1.091,.711,.986,1.26])
    banks={}
    banks["stone"]=layers((.01,rock,.649),(.103,air(.817),.491),(.127,hoot,.69),(.162,fog,.529),(.715,breath,.249))
    banks["hollow"]=layers((.0,so,.93),(.197,d.speed(so,.714),.279),(.059,air(1.133),.367),(.467,breath,.174))
    bugle=sample("thorn",.432,4.287,1.277,73,6200)
    banks["horn"]=layers((.088,bugle,.687),(.151,d.speed(bugle,.824),.265),(.002,rock,.496),(.819,fog,.449))
    # The bank used for short distant contact calls has no low chorus.
    reed=sample("reed",.156,2.139,1.213,116,8680)
    reed2=sample("reed",.689,1.96,.967,310,7120)
    banks["reed"]=layers((0.,reed,.741),(.371,reed2,.258),(.341,d.speed(co,.897),.257))
    wing=sample("wing",.316,1.618,.762,399,9743)
    wingtail=sample("wing",2.191,3.514,.953,503,9930)
    banks["hawk"]=layers((.0,wing,.731),(.021,d.speed(wing,.791),.367),(.914,wingtail,.276),(.0,sn,.1))
    throat=sample("tide",.207,1.619,1.031,154,6153)
    banks["tide"]=layers((.04,throat,.49),(.0,d.speed(throat,.664),.721),(.271,air(.918),.233),(.137,co,.311))
    shell=sample("chitin",.072,2.151,1.262,110,12110)
    t=np.arange(len(shell))/sr
    strength=.946-.697*d.smooth(t,.38,.58)*d.smooth(t,.83,.614)
    shell*=strength
    banks["click"]=layers((.0,shell,.336),(.051,d.speed(shell,.627),.442),(.126,d.speed(throat,.896),.467),(.01,rock,.371))
    throat2=sample("veil",.261,3.21,1.347,48,8720)
    banks["snarl"]=layers((.0,throat2,.85),(.091,d.speed(throat2,.813),.272),(.552,air(.627),.239),(.119,sn,.181))
    banks["trumpet"]=layers((.0,rock,.545),(.19,d.speed(co,.667),.658),(.149,sample("thorn",.419,2.661,1.36,114,3882),.371),(.82,air(.679),.291))
    lead=sample("colossus",.21,4.546,1.18,46,6402)
    resonance=d.speed(d.norm(d.band(lead,91,860)),.732)
    banks["titan"]=layers((.0,lead,.756),(.061,resonance,.523),(.19,rock,.241),(.121,d.speed(fog,.481),.612))
    banks["air"]=layers((.0,d.speed(air(.904),.859),.737),(.011,breath,.68))
    banks["rattle"]=layers((.0,shell,.414),(.041,d.speed(shell,.724),.626),(.093,d.speed(sn,.724),.231))
    banks["purr"]=layers((.013,fog,.311),(.0,d.speed(co,.641),.629),(.393,air(.671),.752))
    return banks

def print_bank():
    envelopes={}
    reel=np.zeros(1)
    for name,out in call_bank().items():
        y=d.norm(out)
        # tame very high transients on the chitin and bill clatter
        y=d.norm(np.tanh(y*.331))
        y=signal.sosfilt(signal.butter(2,51,fs=sr,btype="highpass",output="sos"),y)
        d.export("v_"+name,y,-21.73 if name in ("click","reed","hawk","rattle") else -18.46)
        speed,data=wavfile.read(d.fx/("v_"+name+".wav"))
        assert speed==48000
        n=len(data)
        x=data.astype(float)/32768.
        peak=max(abs(x))
        rms=np.sqrt(np.mean(x*x))
        assert .031<rms<.166 and peak<.87
        # 30 Hz envelope for jaw and throat. Median panels derived from PCM
        # make the model track breath, trills and pauses in the actual call.
        bins=1600
        power=np.sqrt(np.mean(np.pad(x,(0,(-len(x))%bins)).reshape(-1,bins)**2,axis=1))
        power=np.convolve(power,[.07,.16,.216,.246,.19,.091,.027],mode="same")
        env=np.clip(power/max(.01,np.percentile(power,94.5)),0.,1.)**.763
        env[0]=env[-1]=0.
        envelopes[name]={"level":np.round(env*255).astype(int).tolist(),"seconds":round(n/sr,6)}
        print('%-9s  %.3fs  peak %.1f  rms %.1f'%(name,n/sr,20*np.log10(peak),20*np.log10(rms)))
        reel=np.r_[reel,data,np.zeros(round(sr*.311))]
    path=d.out/"calls.json"
    path.write_text(json.dumps(envelopes,separators=(',',':'))+"\n",encoding="utf-8")
    return np.int16(reel)

if __name__=="__main__":
    import argparse
    p=argparse.ArgumentParser()
    p.add_argument("--review",type=Path)
    opt=p.parse_args()
    reel=print_bank()
    if opt.review:wavfile.write(opt.review,sr,reel)
