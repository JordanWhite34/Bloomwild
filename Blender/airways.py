"""Editable olfactory apparatus and musculoskeletal facial relief.

    blender -b --factory-startup --python-exit-code 1 --python Blender/airways.py

Head space is X across, Y dorsal and Z forward. Animal noses are closed
volumes with a folded vestibule and recessed lining. The cheek and brow
sheets have buried borders. A longitudinal position and angle on each
vertex let the workshop carry the sheets over edits to the skull.
"""
from pathlib import Path
from math import sin,cos,sqrt,tau,pi,exp
import sys
import bpy
import numpy as np
sys.path.insert(0,str(Path(__file__).resolve().parent))
from ridgeback import Skin,head,ink,bell,smooth,lerp,grain,vec,UP,NOSE,RIGHT
from paws import unit,spline,pigment_material,OUT,power
from visage import WARM,BARK,LIGHT,THIN,LINING,DARK,CREAM
SHADOW=ink(.019,.016,.015,.022)
VALVE=ink(.042,.034,.033,.183,.0,.046)
MOSS=ink(.096,.081,.053,.286,.079,.136)
RIND=ink(.124,.068,.047,.197,.107,.218)
PINK=ink(.254,.104,.077,.157,.029,.048)
BLOOD=ink(.141,.033,.031,.128,.0,.053)
SAND=ink(.184,.123,.082,.282,.179,.134)
RUSSET=ink(.247,.118,.057,.123,.066,.228)
BROWN=ink(.065,.043,.033,.239,.029,.073)
BONE=ink(.299,.241,.15,.131,.189,.159)
SILVER=ink(.449,.376,.291,.031,.142,.109)
INTAKE=ink(.031,.018,.022,.062,.0,.039)
MOIST=ink(.051,.038,.041,.167,.046,.059)
# The section starts beneath the host, rolls out into a dry ala, turns
# over one wet edge and ends in a dark cul-de-sac within the nasal pad.
SECTION=np.array([
    [1.27,-1.62,.0],[1.39,-.91,.226],[1.323,-.523,.742],[1.149,-.082,.982],
    [1.017,.318,.786],[.932,.571,.671],[.811,.627,.627],[.758,.542,.501],
    [.669,.373,.291],[.592,.149,.124],[.471,.063,.041],[.317,.054,.01],
    [.213,.035,.004],[.026,.022,.0]])

def mirror(side,path):
    return [(x*side,y,z,*params)for x,y,z,*params in path]

def port(f,side,center,normal,axis,length,width,depth,flesh=WARM,
         curling=.369,dip=.083,detail=1.,small=False):
    n=unit(normal*vec(side,1.,1.))
    fore=unit(axis*vec(side,1.,1.))
    across=unit(np.cross(n,fore))*side
    fore=unit(np.cross(across,n))*side
    base=center*vec(side,1.,1.)
    rows=f.lod(18,10,5) if not small else f.lod(9,5,4)
    sides=f.lod(31,17,9) if not small else f.lod(15,9,5)
    sections=[spline(SECTION,i/rows) for i in range(rows+1)]
    def fold(t,a):
        radius,out,wax=sections[round(t*rows)]
        u,v=sin(a*tau),cos(a*tau)
        k=grain(u*4.123,v*3.313+t*2.391)
        indent=bell((v+.267)*3.621)*max(.0,-u)
        puff=bell((v-.437)*2.17)*max(.0,u)
        r=radius*(1.-.346*indent*curling+.111*puff+.033*k*detail)
        raised=.258*puff-.181*indent+.09*k*detail
        roll=.032*cos(8.897*u+2.531*v+1.941*t+.308*side)+.076*sin(7.951*v+.614*side)
        # A lopsided teardrop with the dorsal rim hanging over the lumen.
        blade=v+.089*curling*u+.024*sin(3.17*v+1.224*t)*detail
        edge=(u*(1.+curling*.333*v)+dip*(v*v-.317)+.113*v*curling)
        slot=across*width*edge+fore*length*blade
        h=(out+raised+roll*detail)-.223*v*v+.116*u
        p=base+slot*r+n*depth*h
        normal=n*(.268+.723*sin(pi*t))+unit(slot)*(.664-1.114*t)
        tone=lerp(MOIST,flesh,.366+.571*smooth(.376,.209,t)+.121*v+.147*k)
        tint=lerp(SHADOW,tone,wax)
        tint=lerp(tint,PINK,.241*bell((t-.618)*14.731)*puff)
        tint*=.847+.084*u+.113*k+.066*cos(14.68*v+.281*side)-.212*indent
        highlight=.044+.141*smooth(.153,.632,t)
        return p,normal,tint,head(1),highlight
    f.grid(rows,sides,fold)

def trough(f,side,path,skin=WARM,shade=BARK,up=UP,depth=.0,axis=1):
    def dye(t,a,x,y):
        hue=lerp(shade,skin,.591+.292*y+.163*sin(6.571*t+3.712*x))
        return hue*(.919+.089*grain(3.69*x,7.34*t)+.061*cos(15.72*t+.816*a))
    def folds(t,a,x,y):
        return 1.+(.036+depth)*grain(3.714*x,7.67*t)+.031*sin(29.328*t+3.173*x)
    f.tube(mirror(side,path),dye,axis,sides=(13,8,5),rows=(21,10,5),up=up,shine=.023,
           power_shape=.793,detail=folds)

def nostrils(f):
    # Slits lean back into a muscular fold running down the side of the
    # snout. The front of each pad narrows and sinks into the upper lip.
    for s in (-1.,1.):
        trough(f,s,[(.061,.003,.329,.011,.019),(.122,.008,.411,.031,.038),
            (.14,-.002,.493,.045,.034),(.147,-.021,.557,.047,.047),
            (.137,-.033,.618,.044,.039),(.102,-.036,.663,.028,.034),
            (.059,-.038,.697,.021,.027),(.028,-.051,.701,.004,.009)])
        port(f,s,vec(.156,.013,.558),vec(.727,.707,.363),
             vec(.103,.207,-.926),.079,.032,.027,THIN,.537,.243)
        if f.level<2:
            trough(f,s,[(.157,-.009,.401,.005,.006),(.19,-.021,.483,.014,.013),
                (.197,-.038,.547,.015,.014),(.191,-.046,.594,.016,.018),
                (.141,-.051,.641,.017,.014),(.121,-.062,.674,.006,.008)],LIGHT,LINING)

def muzzle(f,snout=False):
    # The rhinarium flows into a median philtrum. The snub organ has a
    # broader septum, a blunt flaring disc, and deeper corrugations.
    width=1.149 if snout else 1.
    def planes(p,t,a,x,y,s):
        ridge=bell((abs(x)-.736)*5.173)
        wing=bell((abs(x)-.54)*7.417)
        valley=bell(x*7.619)
        arc=smooth(.239,.773,t)
        p[0]*=width*(1.-.103*max(.0,-y)-.061*valley+.017*grain(x*2.31,t*6.73))
        p[1]+=arc*(.024*ridge-.007*wing-.021*valley+.006*grain(x*3.71,t*2.593))
        p[2]+=arc*(.017*ridge-.026*valley-.023*max(.0,-y)+.011*cos(x*12.731+t*8.134))
        return p
    def pigment(p,t,a,x,y):
        fleas=grain(7.34*x,6.718*t)
        margin=bell((t-.456)*9.13)
        hollow=bell(x*9.171)
        disc=lerp(VALVE,MOSS,.326+.117*y+.216*fleas) if not snout else lerp(BROWN,THIN,.713+.141*y+.318*fleas)
        tint=lerp(WARM,disc,smooth(.103,.569,t))
        return tint*(.958+.172*fleas-.284*margin-.227*hollow)
    f.deck([(0,.347,-.079,.011,.049),(0,.481,-.088,.023,.103),
        (0,.571,-.109,.039,.149),(0,.639,-.143,.042,.167),
        (0,.695,-.154,.032,.174),(0,.731,-.141,.014,.152),
        (0,.752,-.121,-.013,.117),(0,.766,-.087,-.021,.068),
        (0,.768,-.057,-.037,.027)],pigment,1,planes,shape=.724,shine=.143,
        count=((31,34),(17,18),(8,11)))
    for s in (-1.,1.):
        if snout:
            port(f,s,vec(.103,-.033,.766),vec(.313,.114,1.),
                 vec(.591,.746,-.342),.059,.038,.033,THIN,.821,.473)
        else:
            port(f,s,vec(.113,-.028,.745),vec(.671,.373,.727),
                 vec(.809,.154,-.596),.065,.027,.037,VALVE,.851,.594)
        # Two oblique ridges of the alar cartilage, sunk at both ends.
        trough(f,s,[(.077,-.066,.495,.008,.011),(.156,-.009,.565,.033,.044),
            (.172*width,-.034,.633,.032,.041),(.151*width,-.051,.689,.039,.043),
            (.141*width,-.064,.726,.026,.028),(.09*width,-.079,.743,.008,.009)],
            THIN if snout else MOIST,BARK)
        if f.level==2:continue
        for k in range(3 if snout else 1):
            t=.039*k
            trough(f,s,[(.046,-.021,.46+t,.006,.008),(.079,.022,.516+t,.022,.017),
                (.133,.039,.553+t,.019,.015),(.166,.002,.59+t,.018,.009),
                (.171,-.022,.603+t,.003,.004)],THIN if snout else DARK,VALVE)
    if f.level<2:
        f.tube([(0.,-.046,.74,.0055),(0.,-.058,.742,.0067),
            (0.,-.098,.735,.0049),(0.,-.133,.723,.0012)],INTAKE,1,up=NOSE,
            sides=(9,5,4),rows=(9,4,3),shine=.132)

def siphons(f):
    # Paired snorkels with annular contractions and longitudinal
    # tendons. Ventral rods stiffen each tube while the tips bend.
    for side in (-1.,1.):
        path=mirror(side,[(.063,-.057,.424,.031,.024),(.113,-.021,.517,.073,.076),
              (.144,.006,.563,.068,.065),(.162,.041,.604,.051,.062),
              (.17,.092,.659,.037,.049),(.183,.17,.703,.041,.048),
              (.193,.201,.758,.051,.053),(.201,.208,.776,.054,.049),
              (.202,.209,.782,.044,.041)])
        def contraction(t,a,x,y):
            canal=bell((abs(x)-.716)*10.)
            pinch=bell((t-.57)*4.321)
            wave=.5+.5*sin(68.31*t+1.351*y+2.31*x+.374*side)
            return 1.-.149*wave**4*pinch-.113*canal+.037*grain(6.71*t,3.71*x)
        def tone(t,a,x,y):
            c=lerp(WARM,THIN,.16+.661*t+.197*x)
            c=lerp(c,RIND,.68*smooth(.711,.907,t))
            return c*(.945+.114*y+.082*grain(7.1*t,3.76*x)-.159*sin(t*66.736+1.614*y))
        f.tube(path,tone,1,sides=(26,13,8),rows=(44,19,9),up=RIGHT,power_shape=.877,
               detail=contraction,shine=.047)
        port(f,side,vec(.207,.219,.791),vec(.176,.383,.911),vec(.88,.071,-.176),
             .053,.043,.028,RIND,.591,.317)
        trough(f,side,[(.129,-.028,.489,.016,.015),(.169,.017,.548,.036,.033),
             (.214,.057,.609,.019,.016),(.219,.114,.664,.011,.012),
             (.219,.179,.726,.013,.014),(.228,.191,.758,.004,.006)],
             LIGHT,BROWN,RIGHT)
        if f.level<2:
            for q in range(2):
                trough(f,side,[(.085,-.041,.468,.009,.011),(.122+.039*q,.003,.567,.021,.027),
                    (.136+.038*q,.03,.628,.015,.014),(.141+.046*q,.081,.686,.009,.012),
                    (.177+.044*q,.152,.743,.007,.008),(.184+.037*q,.179,.779,.003,.006)],
                    RIND,THIN,RIGHT)

def pit_sense(f):
    # A channel of thermoreceptive pits along the labial scales.
    for side in (-1.,1.):
        trough(f,side,[(.089,.016,.431,.016,.016),(.128,.018,.499,.036,.047),
             (.142,-.006,.556,.051,.056),(.128,-.019,.621,.042,.042),
             (.068,-.023,.69,.016,.01)])
        port(f,side,vec(.149,.018,.59),vec(.721,.536,.542),vec(.081,.467,-.883),
             .061,.032,.036,MOSS,.326,.083)
        trough(f,side,[(.124,-.029,.189,.011,.017),(.201,-.061,.272,.053,.071),
            (.211,-.067,.362,.055,.069),(.202,-.062,.443,.046,.068),
            (.176,-.064,.543,.041,.063),(.121,-.047,.648,.031,.041),
            (.092,-.037,.66,.006,.017)],BARK,THIN)
        for j in range(6):
            t=j/5.
            z=.311+.24*t
            y=-.076+.034*t+.009*cos(1.214*j+side*.312)
            x=.294-.081*t**1.417-.012*t
            r=.015+.007*sin(pi*t)
            port(f,side,vec(x,y,z),vec(.936,.27,.361*t+.059),vec(.013,.436,-.764),
                 r,r*.741,.019,SAND,.627,.114,.678,True)
            if f.level==2:continue
            trough(f,side,[(x-.089,y+.041,z-.023,.012,.023),(x-.019,y+.039,z-.024,.023,.019),
                (x+.003,y-.003,z-.021,.008,.013),(x-.013,y-.039,z-.007,.013,.014),
                (x-.041,y-.071,z+.013,.014,.018)],SAND,LINING,NOSE)

def ridge(f):
    # Ridge and its umbrella folds descend into the forepart of the nose.
    def boss(p,t,a,x,y,s):
        tap=smooth(.119,.561,t)
        p[1]+=(.031*bell(x*4.191)-.019*bell((abs(x)-.566)*7.813))*max(.0,y)
        p[1]+=.008*grain(4.913*x,8.121*t)
        p[0]*=.946+.091*grain(1.683*x,t*4.919)
        p[2]+=.023*max(.0,-y)*tap
        return p
    def glow(p,t,a,x,y):
        abrasion=.69*bell(x*4.26)
        c=lerp(MOSS,SAND,abrasion+.086*grain(9.11*x,6.725*t))
        return c*(.952+.158*grain(3.652*x,11.361*t)+.081*sin(51.37*t+.741*x))
    f.deck([(0,.152,.079,.133,.026),(0,.234,.066,.153,.067),
        (0,.312,.021,.127,.087),(0,.411,-.009,.117,.094),
        (0,.509,-.046,.09,.119),(0,.553,-.073,.079,.136),
        (0,.641,-.101,.066,.128),(0,.729,-.133,.003,.079),
        (0,.762,-.131,-.072,.026)],glow,1,boss,shape=.697,shine=.063,
        count=((33,22),(16,13),(9,7)))
    for s in (-1.,1.):
        trough(f,s,[(.066,-.037,.416,.015,.026),(.114,.013,.528,.049,.073),
            (.134,-.016,.614,.057,.069),(.108,-.033,.686,.041,.049),
            (.064,-.058,.727,.031,.037),(.043,-.099,.738,.013,.018)],MOSS,BARK)
        port(f,s,vec(.159,.003,.631),vec(.736,.371,.528),
            vec(-.327,.583,-.729),.073,.039,.041,SAND,.441,.244)
        if f.level<2:
            trough(f,s,[(.03,.054,.221,.004,.007),(.057,.107,.289,.031,.043),
                (.08,.059,.372,.029,.034),(.101,.054,.479,.021,.027),
                (.128,.056,.549,.013,.019),(.131,.034,.616,.005,.006)],LIGHT,BARK)

def leaf(f):
    # Bat-like acoustic leaves. The centre is a low membrane between
    # two thick, branching cartilages. Veins converge above the airway.
    for side in (-1.,1.):
        def sheet(t,u):
            sn,cn=sin(tau*u),cos(tau*u)
            profile=.737+.364*sin(t*pi)
            spread=.014+.103*profile*sin(t*pi)**.714
            span=(.061*bell((t-.261)*4.67)+.039*bell((t-.641)*3.38)+.013)
            x=.117+.142*t*t-.016*sin(t*7.133)+sn*spread
            y=-.047+.398*t+.029*sn
            z=.551+.052*sin(pi*t)-.137*t*t
            leading=bell((sn-.792)*7.716)
            keel=bell((sn+.077)*8.633)
            vein=.5+.5*cos(42.636*t-6.719*abs(sn)+.782*side)
            thin=.431+.209*sn*sn+.211*keel+.427*leading+.141*vein
            z+=cn*span*thin-.041*sn+.028*sn*sn+.022*keel-.012*vein*t
            x+=.004*grain(3.78*sn,t*4.26)
            color=lerp(RUSSET,BLOOD,.247+.481*t+.113*grain(sn*7.74,t*11.653))
            color=lerp(color,WARM,.897*smooth(.493,.06,t))
            color=lerp(color,SAND,.296*keel+.291*leading)
            return (vec(side*x,y,z),vec(sn*side,-.436*sn+.16,cn),
                    color*(.897+.096*vein+.11*cn+.131*keel),head(1),.079)
        f.grid3(((37,29),(18,14),(8,8)),sheet)
        for v in [-1.,1.]:
            ridge=[]
            for k in range(9):
                t=k/8.
                p=sheet(t,.101 if v>0 else .904)[0]
                span=(.022-.011*t)*(.87+.169*sin(t*pi))
                ridge.append((*p,span,span*.793))
            f.tube(ridge,lambda t,a,x,y:lerp(THIN,MOSS,.36+.346*y),1,up=NOSE,
                sides=(11,7,4),rows=(22,10,5),shine=.033,power_shape=.883)
        trough(f,side,[(.087,-.047,.457,.022,.034),(.107,-.013,.526,.074,.087),
            (.137,.013,.591,.074,.083),(.147,.013,.636,.058,.069),
            (.124,-.037,.679,.03,.043),(.083,-.059,.683,.011,.017)],THIN,BARK)
        port(f,side,vec(.159,.033,.669),vec(.317,.209,.929),vec(.341,.718,-.466),
            .083,.041,.038,THIN,.66,.187)

def valves(f):
    for side in (-1.,1.):
        trough(f,side,[(.08,.016,.273,.014,.017),(.143,.027,.358,.054,.043),
            (.162,.011,.441,.062,.063),(.151,-.002,.517,.077,.066),
            (.142,-.033,.563,.056,.058),(.104,-.038,.619,.027,.023),
            (.069,-.063,.662,.019,.017)],WARM,MOSS)
        port(f,side,vec(.197,.027,.493),vec(.737,.781,.279),vec(.063,.403,-.912),
            .086,.049,.044,MOSS,.913,.417)
        # Muscular folds can lie flat over the slot while submerged.
        for k in range(3 if f.level<2 else 1):
            s=k*.031
            trough(f,side,[(.151,.017,.428+s,.014,.014),
                (.188,.039,.453+s,.034,.023),(.213,.052,.466+s,.032,.023),
                (.241,.038,.482+s,.016,.014),(.238,.011,.501+s,.009,.006),
                (.206,-.021,.515+s,.006,.008)],SAND,MOIST,NOSE)
        if f.level==0:
            for k in range(4):
                d=k*.041
                trough(f,side,[(.207-d*.339,-.074,.452+d,.018,.016),
                    (.253-.38*d,-.033,.438+d,.019,.016),(.231-.384*d,-.01,.416+d,.009,.013),
                    (.163-.344*d,-.003,.398+d,.004,.004)],THIN,LINING,NOSE)

def high(f):
    for side in (-1.,1.):
        trough(f,side,[(.077,.123,.144,.057,.067),(.096,.138,.214,.087,.091),
            (.117,.129,.284,.082,.081),(.138,.096,.354,.073,.083),
            (.117,.071,.413,.049,.061),(.087,.036,.469,.026,.043)],WARM,BARK)
        port(f,side,vec(.113,.201,.311),vec(.347,.791,.423),vec(-.021,.501,-.957),
            .101,.042,.036,THIN,.569,.138)
        if f.level<2:
            trough(f,side,[(.037,.19,.141,.016,.023),(.041,.229,.209,.024,.027),
                (.041,.218,.278,.032,.033),(.056,.184,.359,.023,.024),
                (.076,.109,.403,.016,.02),(.104,.061,.413,.003,.009)],LIGHT,THIN)

# Neutral cranium. The face sheets below use the same stations as the
# live animal. The two first binding channels are material coordinates.
SKULL=np.array([
    [-.36,-.086,.149,.192],[-.259,-.048,.279,.277],[-.109,-.011,.349,.335],
    [.03,.002,.348,.318],[.177,-.016,.308,.271],[.293,-.056,.245,.184],
    [.412,-.084,.213,.136],[.565,-.079,.187,.113],[.664,-.069,.151,.085],
    [.7,-.079,.074,.041],[.717,-.066,.002,.002]])

def patch(f,stations,span,field):
    def section(t,v):
        u,a,h,tint,jaw=field(t,v)
        z,y,w,d=spline(SKULL,u)
        sn,cn=sin(a),cos(a)
        n=vec(sn,cn,.0)
        p=vec(w*sn,y+d*cn,z)+n*h
        return p,n,tint,(u,a,jaw),.026
    f.grid(stations,span,section,wrap=False,caps=False)

def cheeks(f):
    for side in (-1.,1.):
        def patchwork(t,v):
            # The malar arch curves from the corner of the eye under
            # the cheekbone, clear of the masseter. A second ridge
            # drapes over its ventral margin, following the lower jaw.
            u=.117+.429*t+.027*sin(pi*v)*sin(pi*t)
            a=1.209+1.474*v+.088*t-.151*sin(pi*t)
            edge=min(t,1.-t,v,1.-v)
            rear=bell((t-.236+.08*v)*6.83)
            front=bell((t-.813+.07*v)*6.073)
            base=bell((t-.52)*3.161)
            arch=.296+.104*pow(t-.337,2.)+.043*cos(t*5.21)
            roll=.433+.092*(1.-t)-.119*(t-.347)**2
            lip=bell((v-arch)*12.73)
            root=bell((v-arch-.082)*23.41)
            tendon=bell((v-roll+.084)*19.6)
            hollow=bell((v-roll-.053)*16.67)
            flex=bell((v-.699)*5.09)
            striae=.5+.5*cos(99.37*t-9.77*v+1.463*side)
            dent=bell((t-.6-.127*v)*47.42)*bell((v-.571)*4.1)
            wrinkle=.5+.5*cos(56.847*v-9.317*t-1.96*cos(8.23*t)+side*.718)
            grit=grain(7.831*t,4.132*v)
            h=.004+.008*base+.009*front
            h+=.006*rear+.016*lip-.009*root+.009*tendon-.008*hollow
            h+=.011*flex*(.281+rear+base)-.007*wrinkle**3*flex*base
            h-=.004*(striae**4)*rear+.008*dent
            h+=.0024*grit
            h=lerp(-.014,h,smooth(-.013,.242,edge))
            e=bell((v-.117)*5.42)
            h-=.021*front*e
            dye=lerp(WARM,CREAM,smooth(.413,.891,v))
            dye=lerp(dye,BARK,.32*root+.217*e+.143*dent)
            dye*=.949+.083*grit+.079*lip-.184*hollow-.116*wrinkle**3*flex-.078*rear*striae
            hinge=.519*smooth(.467,.913,v)*smooth(.264,.789,t)
            return u,side*a,h,dye,hinge
        patch(f,f.lod(47,21,10),f.lod(29,14,7),patchwork)

def bridge(f):
    def patchwork(t,v):
        # Two convex arcs form the paired nasals. Deep transverse
        # corrugations shorten behind them before they meet the forehead.
        u=.217+.513*t
        d=2.*v-1.
        a=d*(.739+.187*sin(t*pi))
        s=abs(d)
        edge=min(t,1.-t,v,1.-v)
        arc=.214+.123*sin(6.741*t)+.098*t
        ridge=bell((s-arc)*7.41)
        margin=bell((s-arc-.227)*14.327)
        canal=bell(s*9.7)
        base=bell((t-.48)*3.725)
        front=bell((t-.84)*5.31)
        rear=bell((t-.212)*5.94)
        scar=bell((t-.541+.279*d)*45.26)*bell((d+.467)*7.23)
        fleck=grain(8.754*t,3.671*d)
        pleat=(.5+.5*cos(73.2*t+3.172*d*d+.943*sin(d*6.17)))**3.746
        h=.004+.009*base+.014*ridge-.004*canal-.008*margin
        h-=.008*pleat*rear+.011*front+.004*scar
        h+=.0034*fleck
        h=lerp(-.014,h,smooth(-.01,.224,edge))
        dye=lerp(WARM,BARK,.108+.272*canal+.143*base)
        dye*=.893+.113*ridge-.114*margin+.117*fleck-.112*pleat*rear
        return u,a,h,dye,.0
    patch(f,f.lod(52,22,8),f.lod(33,16,8),patchwork)

def run():
    if not bpy.app.background:raise RuntimeError('Background Blender instance required')
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    sc=bpy.context.scene
    sc.name='Airways • olfactory and thermoceptive organs'
    OUT.mkdir(parents=True,exist_ok=True)
    mats=[pigment_material('Cheek and brow',.719),pigment_material('Ala',.422)]
    parts=[('cheeks',cheeks),('nosebridge',bridge),('nose_nares',nostrils),
            ('nose_snub',lambda f:muzzle(f,True)),('nose_pad',muzzle),('nose_valve',valves),
            ('nose_ridge',ridge),('nose_pit',pit_sense),('nose_tubes',siphons),
            ('nose_leaf',leaf),('nose_high',high)]
    for level,tag in enumerate(('Sculpt','Field','Long shot')):
        group=bpy.data.collections.new(tag)
        sc.collection.children.link(group)
        for k,(label,make) in enumerate(parts):
            skin=Skin('airways_'+label,level)
            make(skin)
            shift=(.0,.0,.0) if k<3 else (1.147*(k%3-1),1.073*(k//3),.0)
            skin.materialize(group,shift,mats[int(k>=2)])
        if level:
            group.hide_render=True
            group.hide_viewport=True
    bpy.data.texts.new('Export Airways.py').write("""import bpy,runpy
from pathlib import Path
root=Path(bpy.data.filepath).resolve().parent.parent
export=runpy.run_path(str(root/'Blender'/'export_assets.py'))['export_component']
for ob in bpy.context.scene.objects:
    if ob.get('export_key','').startswith('airways_'):
        export(ob,root/'Godot'/'art'/'fauna')
""")
    for screen in bpy.data.screens:
        for area in screen.areas:
            for space in area.spaces:
                if space.type=='VIEW_3D':
                    space.region_3d.view_distance=4.82
                    space.region_3d.view_location=(.0,.862,.06)
                    space.shading.color_type='VERTEX'
                elif space.type=='FILE_BROWSER' and space.params:
                    n=space.params.bl_rna.properties['directory'].length_max
                    space.params.directory=b' '*(n-1)
                    space.params.directory=b'//'
    bpy.ops.wm.save_as_mainfile(filepath=str(Path(__file__).with_name('Airways.blend')),compress=True)

if __name__=='__main__':run()
