"""Sculpt the tail and dorsal display organs in Blender.

    blender -b --factory-startup --python-exit-code 1 --python Blender/streamers.py

Tail ornaments are centered at the last vertebra with -Z aft. A flying
fish's paired fins sit at the two shoulder sockets and the row of fleshy
display plumes is seated individually in the living animal. The same bones
carry their fittings, including the light membranes, into the field.
"""
from math import cos,sin,tau,pi,exp,sqrt
from pathlib import Path
import bpy,sys
import numpy as np
sys.path.insert(0,str(Path(__file__).resolve().parent))
from ridgeback import Skin,head,ink,bell,smooth,grain,lerp,vec,UP,NOSE,RIGHT
from paws import unit,spline,power,pigment_material,OUT
from regalia import HIDE,NECK,UMBER,BRONZE,JET,TINE,IVORY,CHALK,RUSSET,WINE,FLESH,horn,vane
from regalia import BLOOD,TIP,SILK,BRASS,INNER,BLAZE
from armory import SHEET,HORN,ASH,BONE,OPAL,INNER,OIL,DUSK,PITH,TENDON,line,closed,wedge

POISON=ink(.163,.159,.086,.087,.115,.267)
AMBER=ink(.581,.332,.127,.016,.037,.287)
LIGHT=ink(.591,.637,.357,.028,.063,.381)
SLATE=ink(.048,.051,.061,.091,.013,.139)
RIM=ink(.099,.074,.033,.034,.214,.376)
BRUISE=ink(.039,.071,.087,.219,.061,.132)
BAND=ink(.011,.016,.023,.049,.029,.173)


def sheath(f,stem,scale=1.,bone=28,rows=(29,12,6),sides=(22,11,7),axis=UP):
    # Tendinous collar and exposed bands where the skin folds under
    # the root. Long ridges rise on top of the sheath and fade distally.
    def skin(t,u,x,y):
        over=smooth(.193,.981,t)
        stripe=cos(43.621*t+2.141*x+1.216*sin(13.119*t+2.992*y))
        height=sin(9.36*y-1.431*x+2.173*t)
        spot=grain(x*4.1+1.36*y,t*7.11)
        dark=lerp(HIDE,UMBER,over)
        tint=lerp(dark,SLATE,.241*over+.182*height*height)
        return tint*(.916+.101*stripe+.051*height+.113*spot)
    def carve(t,u,x,y):
        wrinkle=cos(43.621*t+2.141*x+1.216*sin(13.119*t+2.992*y))
        ridge=bell((abs(x)-.317-.172*cos(1.16*t))*19.61)
        grainline=cos(29.621*x+2.714*y-.36*sin(4.7*t))
        return 1.+.037*wrinkle+.096*ridge+.02*grainline
    f.tube(np.asarray(stem)*scale,skin,bone,sides=sides,rows=rows,up=axis,power_shape=.821,
        detail=carve,shine=.043)


def club(f):
    # Two enlarged side osteoderms meet around a dark strip of ligament.
    # Their striking edges are polished, chipped and dulled at different
    # heights. The root narrows to a corrugated cuff on the last vertebra.
    stem=[(.0,.002,.191,.023,.019),(.0,.001,.108,.039,.037),(.0,.0,.046,.06,.057),
          (.0,.0,-.018,.091,.097),(.0,.0,-.092,.157,.117),
          (.0,-.006,-.161,.183,.097),(.0,-.019,-.239,.083,.063),(.0,-.018,-.277,.023,.036)]
    sheath(f,stem)
    for side in [-1.,1.]:
        table=np.array([(.018,.021,-.034,.031,.013),
            (.052,.099,-.063,.051,.027),(.075,.125,-.09,.088,.065),
            (.109,.131,-.112,.059,.117),(.123,.127,-.104,.018,.149),
            (.142,.117,-.104,-.073,.163),(.148,.109,-.094,-.143,.162),
            (.161,.067,-.081,-.218,.147),(.137,.037,-.061,-.273,.103),
            (.103,.035,-.049,-.289,.069),(.056,.011,-.031,-.302,.024),
            (.043,.0,-.016,-.309,.004)])
        def shield(t,u):
            center,top,floor,z,width=spline(table,t)
            sn,cn=sin(tau*u),cos(tau*u)
            x=power(sn,.732)
            y=power(cn,.794)
            crown=bell((x-.231*sin(3.71*t+1.22*side))*3.436)
            split=bell((x+.434*cos(2.16*t+1.318*side))*11.92)
            ridge=bell((t-.347+.167*x)*17.)
            rib=bell((t-.579+.209*x)*18.)
            fracture=bell((t-.711+.119*x+.024*cos(16.31*x))*31.)*smooth(-.084,.778,x)
            wear=smooth(.479,.921,x)
            knock=bell((t-.417-.129*side)*18.)*wear
            flake=grain(4.139*x+side,7.917*t-.679*cn)
            # Chip the outer stratum and draw a shallow crescent where
            # each growth plate abuts the neighbouring shield.
            splitline=bell((t-.319-.153*side+.026*cos(9.72*sn))*29.)*wear
            jewel=bell((t-.771+.037*side-.059*sn)*34.)*wear
            notch=bell((t-.577+.081*side+.013*cos(17.116*sn))*41.)*smooth(.639,.932,sn)
            # Keep chips shallow at the narrow return of the striking rim.
            # Deep scores in that area would cut through to the underside.
            bed=smooth(.139,.378,t)*smooth(.971,.659,t)
            chip=.094*knock+.117*fracture+.097*splitline+.184*jewel+.118*notch
            taper=.993+(.018*flake-.668*chip)*bed
            p=vec(side*(center+x*width*taper),lerp(floor,top,.5+.5*y),z)
            patina=.009*crown+.004*flake-.012*split-.006*ridge-.008*fracture-.011*rib
            patina-=.009*jewel+.007*notch+.013*splitline
            patina-=(.017*wear-.007*crown)*smooth(.289,-.261,y)
            p[1]+=patina*bed
            p[2]-=(.011*knock+.006*x*y+.012*sin(t*4.71+side)*x)*bed
            color=lerp(SLATE,HORN,.178+.367*crown+.107*flake)
            color=lerp(color,TINE,.31*wear+.219*crown+.149*knock)
            color=lerp(color,IVORY,.32*knock+.153*wear*wear+.311*splitline+.317*jewel)
            color=lerp(color,DUSK,.247*notch+.211*fracture)
            color*=.896-.237*split+.128*flake-.27*ridge-.239*rib-.276*fracture+.08*cn
            return p,vec(side*sn,cn,.0),color,(28.,28.,t),5.+sn
        closed(f,((54,34),(20,14),(9,8)),shield)
        for j in range(3):
            origin=vec(side*(.078+.047*j),.054-.004*j,.037-.044*j)
            d=vec(.317*side,-.048,-1.)
            wedge(f,origin,d,vec(.542*side,1.,.0),.053,.196-.029*j,.019,.097+.007*j,
                2.316*j+side,((17,13),(8,7),(4,4)),spread=.008*side)
        # A staggered row of recessed shields bridges the underside
        # of the striking surface to the final wrap of the tendon.
        for j in range(3):
            anchor=vec(side*(.091-.017*j),-.013-.023*j,.035+.013*j)
            n=unit(vec(side,-.373-.519*j,-.37))
            wedge(f,anchor,vec(side*.167,-.207,-.981),n,.053,.221-.019*j,.021,.067,
                4.731*j+side,((14,11),(7,7),(4,4)),spread=-.014*side)
    for k in range(4):
        base=vec(.0,.027+.029*k,.132-k*.079)
        if k==3:base[1]=.097
        wedge(f,base,vec(.0,.181-.129*k,-1.),UP,.041+.014*k,.149+.009*k,.021,.043,
            3.143+k,((17,14),(8,8),(4,5)))


def sting(f):
    # The actual spike exits between two grooved shields. A paired row
    # of sensory hooks curls away from the ventral poison gland.
    gland=[(.0,-.013,.147,.017,.021),(.0,-.011,.056,.047,.051),
        (.0,-.007,.0,.063,.077),(.0,.016,-.065,.083,.091),
        (.0,.061,-.109,.082,.097),(.0,.119,-.128,.093,.082),
        (.0,.173,-.121,.087,.076),(.0,.229,-.087,.044,.048)]
    sheath(f,gland,axis=RIGHT,rows=(43,19,8),sides=(26,14,8))
    tube=[(.0,.121,-.109,.079,.068),(.0,.192,-.097,.091,.073),
        (.0,.251,-.064,.082,.063),(.0,.314,-.011,.061,.049),
        (.0,.368,.056,.044,.032),(.003,.402,.133,.032,.022),
        (.009,.423,.201,.018,.016),(.012,.419,.267,.009,.008),(.011,.391,.339,.0014,.001)]
    horn(f,tube,seed=.853,bone=28,rows=(66,27,14),sides=(24,12,7))
    for side in [-1.,1.]:
        for j in range(3):
            top=vec(.061*side,.067*j,-.038-.029*j)
            wedge(f,top,vec(.12*side,.31+.32*j,-.77+.211*j),vec(side,.06,.031),
                  .063-.004*j,.183-.022*j,.026,.059-.013*j,3.127*j+side,((21,13),(9,8),(4,5)))
        for j in range(3 if f.level<2 else 1):
            p=vec((.033+.011*j)*side,-.039+.044*j,-.021-.04*j)
            off=vec(.034*side,-.043,-.083)
            end=off+vec(.027*side,-.019,.0)
            line(f,[(*p,.013),(*(p+off*.43),.018),(*(p+off),.009),(*(p+end),.001)],JET,TINE,
                  bone=28,axis=RIGHT,dims=((13,8),(7,6),(4,4)),edge=.361)
        groove=[]
        for j in range(2,len(tube)):
            x,y,z,w,r=tube[j]
            groove.append((x+side*.838*r,y-w*.529,z+w*.118,.004*.854**j))
        line(f,groove,DUSK,POISON,28,axis=RIGHT,dims=((28,6),(9,4),(5,3)),shine=.271)


def lantern(f):
    # A partly translucent light organ held by six longitudinal scales.
    # The brighter ends of three sacks emerge under the first scale.
    sheath(f,[(.0,.0,.153,.019),(.0,.0,.059,.037),(.0,.0,.0,.053),
        (.0,.012,-.058,.092),(.0,.041,-.103,.124),(.0,.069,-.139,.094),
        (.0,.113,-.157,.035)],axis=RIGHT)
    curve=np.array([(.0,.021,-.043,.034),(.0,.032,-.096,.084),(.0,.061,-.133,.106),
                    (.0,.107,-.196,.128),(.0,.144,-.247,.093),(.0,.168,-.285,.061),
                    (.0,.21,-.328,.022),(.0,.233,-.371,.003)])
    def skin(t,u):
        pt=spline(curve,t)
        d=unit(spline(curve,t+.002)[:3]-spline(curve,t-.002)[:3])
        above=unit(np.cross(RIGHT,d))
        a=tau*u
        n=sin(a)*RIGHT+cos(a)*above
        return pt[:3],n,pt[3]
    def lamp(t,u):
        p,n,r=skin(t,u)
        branch=.5+.5*cos(6.*tau*u+.499*sin(t*6.719))
        cap=bell((t-.573)*3.83)
        dent=grain(2.31*sin(tau*u),7.114*t)
        spot=bell((branch-.327)*4.821)
        w=r*(.853+.093*branch+.022*dent)
        c=lerp(POISON,AMBER,smooth(.021,.483,t))
        c=lerp(c,LIGHT,.311*cap+.282*branch+.169*spot)
        c*=.953+.061*dent-.191*spot
        return p+n*w,n,c,head(28),-.173-.317*cap-.113*branch
    closed(f,((47,32),(19,16),(9,8)),lamp)
    for j in range(6):
        base=j/6.+.041
        offset=.027*sin(6.121*j)
        def cage(t,u):
            a=sin(tau*u)
            b=cos(tau*u)
            v=base+.009*sin(8.17*t+j)+.017*sin(t*pi)
            k=(.026+.927*t)*(.98+offset)
            p,n,r=skin(k,v)
            dir=unit(skin(k+.001,v)[0]-skin(k-.001,v)[0])
            side=unit(np.cross(dir,n))
            w=(.033+.032*bell((t-.24)*7.27))*(1.-smooth(.118,.99,t)*.921)
            h=(.011+.019*bell((t-.163)*5.338))*(1.-.869*t)
            ridge=bell(a*6.936)
            stain=grain(2.61*a,4.17*t)
            p=p+n*(r*.994+h*(b+.223*ridge+.089*stain)-.003*a*a)+side*w*a
            c=lerp(HIDE,BRONZE,smooth(.094,.719,t))
            c=lerp(c,IVORY,.147*ridge+.129*t+.173*t*t)
            return p,n*b+side*a,c*(.944+.171*stain+.094*ridge),head(28),.121
        closed(f,((31,14),(14,8),(6,5)),cage)
        if j%2==1 and f.level<2:
            p,n,w=skin(.27,base)
            origin=p+n*w*.917
            d=unit(.627*n-NOSE+UP*.313)
            hook=origin+d*.094
            end=hook-NOSE*.049
            line(f,[(*origin,.015),(*(origin+.031*d),.023),(*hook,.012),(*end,.001)],
                SLATE,BRASS,28,axis=RIGHT,dims=((13,8),(7,5),(4,4)),shine=.141)
    for j in range(4):
        k=.066+.201*j
        p,n,r=skin(.228,k)
        root=p+n*.674*r
        d=n*.137+vec(.0,.037,-.117)
        q=[(*root,.016),(*(root+d*.39),.022),(*(root+d*.78),.011),
           (*(root+d),.004)]
        line(f,q,JET,BRONZE,28,axis=RIGHT,dims=((17,9),(8,5),(4,4)))


def leaf(f):
    # An interleaved leaf fan. Each vane carries its own longitudinal
    # veins, recurved midrib, pigment window and a broken outside edge.
    stem=[(.0,.0,.127,.014),(.0,.0,.061,.019),(.0,.0,.003,.044),
        (.0,.01,-.059,.048),(.0,.023,-.129,.043),(.0,.03,-.206,.011)]
    sheath(f,stem)
    for j in range(7 if f.level<2 else 5):
        idx=j if f.level<2 else j+1
        s=(idx-3)/3.
        h=abs(s)
        l=.492-.183*h
        root=vec(.022*s,-.043*h,.063)
        tip=vec(.273*s,.174*h*h-.046+.014*sin(idx*3.17),-l)
        mid=vec(.134*s,-.117*h+.037+.024*cos(idx*3.173),-.173+.061*h)
        d=unit(tip-root)
        out=unit(np.cross(UP,d))
        top=unit(np.cross(d,out))
        def ray(t):
            return (1.-t)**2*root+2.*(1.-t)*t*mid+t*t*tip
        def fan(t,u):
            a=tau*u
            x,y=sin(a),cos(a)
            bow=sin(pi*t)**.627
            width=(.076-.019*h)*(.128+.871*bow)
            slit=bell((t-.772+.053*sin(6.34*idx)+.027*x)*26.36)
            spot=grain(4.317*t+idx*.131,3.181*x)
            grow=.887+.116*spot-.126*slit*x*x
            along=.058*abs(x)*bow-.031*x*x*slit
            w=width*power(x,.791)*grow
            high=bell(x*5.372)
            rise=(.004+.007*bow)*y*(1.+.736*high)+.021*x*x*bow+.01*s*x
            p=ray(t)+d*along+out*w+top*rise
            patch=bell((t-.619+.127*x*x)*12.71)
            band=bell((t-.793+.041*x*x)*22.48)
            veins=cos(2.11*idx+76.2*t-4.67*abs(x))
            c=lerp(UMBER,SHEET,smooth(.137,.421,t))
            c=lerp(c,OIL,.47*patch+.341*smooth(.321,.753,t))
            c=lerp(c,TENDON,.357*high+.317*band+.438*smooth(.817,.997,t))
            c*=.931+.096*veins+.117*spot-.134*slit
            return p,top*y+out*.27*x,c,(28.,28.,.5+.5*x),11.+t
        closed(f,((34,18),(17,10),(7,6)),fan)
        path=[]
        for i in range(10):
            t=i/9.
            path.append((*(ray(t)+top*(.006+.01*sin(pi*t))),.013*(1.-.938*t)))
        line(f,path,NECK,BONE,28,axis=UP,dims=((21,8),(10,5),(4,4)),shine=.083)
        if f.level==0:
            for j0 in range(4):
                t=.203+.118*j0
                for side in [-1.,1.]:
                    a=ray(t)+.013*top
                    b=(ray(t+.087)+.023*top+out*side*.026)
                    c=ray(t+.157)+.028*top+out*side*.052
                    line(f,[(*a,.0037),(*b,.0024),(*c,.00071)],DUSK,TENDON,
                            28,axis=top,dims=((6,5),(3,4),(2,3)),shine=.051)


def plume(f):
    # Rectrices are swept back from a fleshy cover. Their inner surfaces
    # overlap the next pair. Short coverts hide the thick ends of the
    # rachides and straggling, curled barbs splay past the edges.
    sheath(f,[(.0,.0,.127,.014),(.0,.0,.062,.028),(.0,.0,-.012,.044),
          (.0,.012,-.094,.061),(.0,.031,-.193,.037),(.0,.033,-.261,.01)])
    for tier in range(3 if f.level==0 else 2 if f.level==1 else 1):
        rows=[5,4,4][tier]
        for j in range(-rows,rows+1):
            z=(j+.286*(tier%2))/rows
            sign=-1. if z<.0 else 1.
            q=abs(z)
            length=(.764-.317*q**1.237)*[1.,.684,.387][tier]
            rise=.086*tier+.041*cos(j*5.17+1.17*tier)-.036*q
            start=vec(z*.023,.019*tier-.016*q,.076)
            midpoint=vec(z*.269,.053+.031*tier-.048*q,-.373+.113*tier)
            end=vec(z*.361*(1.-.24*tier),rise-.078+.087*tier,-length)
            path=[]
            for k in range(10):
                t=k/9.
                p=(1.-t)**2*start+2.*t*(1.-t)*midpoint+t*t*end
                p[0]+=.024*sign*sin(pi*t)*sin(t*4.3+tier)
                p[1]+=.044*sin(pi*t)*cos(pi*.639*q)
                w=.005+.066*(sin(pi*t)**.721)
                w*=1.-.248*q+.078*tier
                path.append((*p,w))
            vane(f,path,float(j)+1.761*tier,bone=28,crest=tier!=0)


def fins(f):
    # Pectoral fin of a gliding animal. The leading ray is dense,
    # triangular and dark. Each following ray tapers sooner than the
    # last. Thin, asymmetric concave membranes drape between them.
    tips=np.array([(.99,.427,-.511),(.96,.404,-.644),(.86,.387,-.769),
        (.748,.322,-.877),(.596,.218,-.941),(.453,.123,-.929),
        (.324,.055,-.881),(.199,-.016,-.777),(.098,-.079,-.693)])
    def spar(j,t):
        q=j/(len(tips)-1)
        a=vec(-.064+.067*q,-.089+.033*q,.063-.199*q)
        b=vec(.323-.149*q,.289-.216*q,.146-.638*q)
        c=vec(.745-.583*q,.437-.391*q,.073-.886*q)
        # Let the last ray bend steadily toward its neighbor. An abrupt
        # inward hook twists the thin trailing web back across itself.
        if j==len(tips)-1:c+=vec(-.017,.021,.061)
        p=(1.-t)**3*a+3.*(1.-t)**2*t*b+3.*(1.-t)*t*t*c+t**3*tips[j]
        p+=UP*.017*sin(t*pi)*sin(12.76*t+.273*j)
        return p
    for j in range(len(tips)-1):
        def skin(t,u):
            x,y=sin(tau*u),cos(tau*u)
            v=.5+.5*power(x,.873)
            bow=sin(pi*v)
            stretch=.977-.082*bow-.047*bell((v-.267)*8.721)*(.5+.5*sin(5.14*j))
            reach=t*stretch
            p1=spar(j,reach)
            p2=spar(j+1,reach)
            n=unit(np.cross(spar(j,reach+.002)-p1,p2-p1))
            across=unit(p2-p1)
            along=unit(spar(j,reach+.002)-p1)
            n=-n if n[1]<0 else n
            streak=cos(31.97*v+.449*cos(9.781*t+j))
            ripple=grain(3.81*v,6.217*t+.921*j)
            thick=(.014-.011*t)*(1.+.196*streak+.184*ripple)
            dip=.492*cos(8.772*j+.1)+.5
            p=lerp(p1,p2,v)
            p+=n*(thick*y-.023*bow*(.173+.816*t)*(.677+.71*dip))
            p+=along*(.013*ripple*bow*t)
            c=lerp(HIDE,SHEET,smooth(.11,.528,t))
            c=lerp(c,TIP,.473*bell((t-.642+.089*v+.043*j)*7.482))
            c=lerp(c,TENDON,.427*smooth(.641,.971,t))
            center=bell((t-.729+.104*j-.023*v)*14.361)
            band=bell((t-.874+.036*v)*21.)
            root=bell((t-.369-.081*v)*8.343)
            c=lerp(c,BRUISE,.581*center+.307*root)
            c=lerp(c,RUSSET,.423*band+.14*smooth(.767,.981,t))
            c*=.931+.112*ripple+.069*streak-.073*root
            return p,n*y+across*.31*x,c,(27.,27.,v),11.+t
        closed(f,((27,15),(13,9),(6,6)),skin)
    for j in range(len(tips)):
        path=[]
        for i in range(14):
            t=i/13.
            p=spar(j,t)
            r=(.033-.001*j)*(.951-.492*t)
            if j==0:r*=1.854
            r*=1.-.887*smooth(.671,.984,t)
            r*=1.+.21*bell((t-.611+.019*j)*17.73)+.161*bell((t-.378)*18.)
            path.append((*p,r,r*(.739 if j==0 else .721)))
        if j==0:
            horn(f,path,1.617,27,rows=(49,24,11),sides=(18,10,7),axis=UP)
        else:
            line(f,path,NECK,TENDON,27,axis=UP,dims=((27,11),(13,7),(6,4)),edge=.174)
    sheath(f,[(-.113,-.109,.039,.053,.041),(-.017,-.017,-.029,.138,.104),
        (.193,.141,-.141,.183,.093),(.327,.193,-.198,.129,.064),
        (.441,.23,-.251,.089,.043),(.563,.229,-.311,.019,.011)],
        bone=27,rows=(25,12,5),sides=(16,9,6))
    for j in range(6 if f.level<2 else 3):
        t=.103+.054*j
        p=spar(j,t)
        d=unit(spar(j,.679)-p)
        wedge(f,p,d,UP,.071-.004*j,.343-.022*j,.033,.113-.014*j,
            .541+j*1.346,((15,11),(7,7),(4,4)),.014)


def petal(f):
    # A folded vascular flap with a lightly scalloped blade and paired
    # tendrils at the pointed end. Each side is attached independently
    # on the spine so the frill follows silhouette and posture edits.
    shape=np.array([(.0,-.061,.0,.023,.018),(.0,.024,.0,.049,.043),
        (.0,.117,-.013,.083,.039),(.001,.243,-.048,.107,.037),
        (.014,.393,-.129,.124,.034),(.038,.503,-.183,.108,.026),
        (.049,.627,-.242,.061,.023),(.041,.696,-.308,.029,.016),
        (.023,.721,-.389,.007,.004)])
    def sail(t,u):
        w=spline(shape,t)
        d=unit(spline(shape,t+.001)[:3]-spline(shape,t-.001)[:3])
        n=unit(np.cross(RIGHT,d))
        across=unit(np.cross(d,n))
        x,y=sin(tau*u),cos(tau*u)
        station=bell((t-.671)*7.64)
        ridgeline=bell((x-.028*sin(t*17.73))*6.315)
        wave=cos(47.13*t-8.971*abs(x))
        gel=grain(2.417*x-1.23*t,t*6.19)
        flare=.029*x*x*station
        split=bell((t-.694+.107*x)*27.461)
        ripple=bell((abs(x)-.514+.179*cos(t*12.53))*16.143)
        p=w[:3]+across*(x*w[3]*(1.+.079*gel-.101*split*abs(x)))
        p+=n*(w[4]*power(y,.774)*(1.+.28*ridgeline+.112*wave)-flare)
        p+=d*w[3]*(.239*abs(x)+.048*wave)
        c=lerp(HIDE,TIP,smooth(.071,.39,t))
        c=lerp(c,RUSSET,.366*station+.197*abs(x)*sin(pi*t))
        c=lerp(c,TENDON,.31*ridgeline+.613*smooth(.711,.987,t))
        c*=.948+.087*wave+.079*gel-.191*ripple-.161*split
        return p,y*n+.291*x*across,c,(0.,0.,.5+.5*x),11.+t
    closed(f,((29,16),(13,9),(6,5)),sail)
    for side in [-1.,1.]:
        path=[]
        for i in range(10):
            t=i/9.
            w=spline(shape,t)
            p=w[:3]+vec(w[3]*side*.791,-.006,w[4]*.46)
            p+=smooth(.563,.971,t)*vec(.025*side,.071+.011*side,-.048)
            path.append((*p,.013*(1.-.893*t)))
        line(f,path,HIDE,BRASS,axis=RIGHT,dims=((17,7),(9,5),(4,4)),shine=.137)


CATALOG={'tail_leaf':leaf,'tail_sting':sting,'tail_club':club,'tail_plume':plume,
    'tail_lantern':lantern,'wing_fins':fins,'dorsal_petals':petal}


def run():
    if not bpy.app.background:raise RuntimeError('Use a background Blender instance')
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    sc=bpy.context.scene
    sc.name='Streamers • tail and back'
    OUT.mkdir(parents=True,exist_ok=True)
    material=pigment_material('Fin, barb and sheath',.641)
    for level,tag in enumerate(('Sculpt','Field','Long shot')):
        group=bpy.data.collections.new(tag)
        sc.collection.children.link(group)
        for i,(name,func) in enumerate(CATALOG.items()):
            skin=Skin('regalia_'+name,level)
            func(skin)
            skin.materialize(group,(i%4*1.584,i//4*1.41,.0),material)
            group.objects[-1]['surface']='Tail' if name.startswith('tail') else 'Back'
        if level:
            group.hide_render=True
            group.hide_viewport=True
    bpy.data.texts.new('Export Streamers.py').write("""import bpy,runpy
from pathlib import Path
root=Path(bpy.data.filepath).resolve().parent.parent
export=runpy.run_path(str(root/'Blender'/'export_assets.py'))['export_component']
for ob in bpy.context.scene.objects:
    if ob.get('export_key','').startswith('regalia_'):
        export(ob,root/'Godot'/'art'/'fauna')
""")
    for screen in bpy.data.screens:
        for area in screen.areas:
            for space in area.spaces:
                if space.type=='VIEW_3D':
                    space.region_3d.view_distance=4.83
                    space.region_3d.view_location=(2.362,.753,.127)
                    space.shading.color_type='VERTEX'
                elif space.type=='FILE_BROWSER' and space.params:
                    n=space.params.bl_rna.properties['directory'].length_max
                    space.params.directory=b' '*(n-1)
                    space.params.directory=b'//'
    bpy.ops.wm.save_as_mainfile(filepath=str(Path(__file__).with_name('Streamers.blend')),compress=True)

if __name__=='__main__':run()
