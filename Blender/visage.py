"""Editable musculoskeletal face library for the animal builder.

    blender -b --factory-startup --python-exit-code 1 --python Blender/visage.py

Head coordinates are X across, Y up, Z forward. The lower jaw hinge is at
(0,-.161,-.01). Mouth corners, nasal valves and lip ridges are all volumes
with a finite thickness. Joint channels 1 and 3 drive head and mandible.
"""
from pathlib import Path
from math import sin,cos,sqrt,tau,pi,exp
import sys
import bpy
import numpy as np
sys.path.insert(0,str(Path(__file__).resolve().parent))
from ridgeback import Skin,head,join,ink,bell,smooth,lerp,grain,vec,UP,NOSE,RIGHT
from ridgeback import INK,DENTIN,TOOTH,Lip,THROAT,FOLD,SOFT,GUM,FLESH,PALATE,VEIN
from paws import unit,spline,pigment_material,OUT
from export_assets import export_component

# Pigment triples followed by the coat, underside and accent weights.
WARM=ink(.023,.016,.014,.752,.116,.034)
BARK=ink(.044,.034,.021,.477,.035,.092)
LIGHT=ink(.061,.047,.038,.573,.285,.076)
THIN=ink(.101,.052,.044,.448,.092,.035)
LINING=ink(.049,.026,.021,.317,.0,.035)
DARK=ink(.083,.064,.047,.131,.0,.017)
CREAM=ink(.036,.026,.023,.283,.509,.044)
SALIVA=ink(.156,.064,.057,.041,.0,.036)
PURE=ink(.02,.012,.011)
SHELL=ink(.217,.158,.111,.107,.166,.149)
GOLD=ink(.336,.22,.144,.217,.098,.122)
ENAMEL=ink(.483,.388,.281,.048,.158,.0)
IVORY=ink(.731,.631,.496,.0,.093,.034)

def commissure(f,kind):
    """Flexible fold between the cheekbone, jaw angle and oral mucosa.

    Both margins bury in the underlying muscles. The lip turns into a
    darker, smaller inner fold and travels with the lower dental arcade.
    Negative surface values identify the striated throat, return and
    weathered edge of the lip. Extra geometry follows the full original
    mesh so earlier player attachments retain their triangle indices.
    """
    bill=kind in ('beak','nut','sieve','pick')
    narrow=kind in ('shears','raker','borer','sip')
    trap=kind=='croc'
    end=.337 if trap else .286 if narrow else .319 if bill else .364
    zmax=end+.057
    # distance, cheek width, arch height, inferior jaw, insertion radius
    sections=np.array([
        (-.184,.219,-.079,-.252,.141),(-.108,.322,-.074,-.322,.199),
        (-.013,.337,-.039,-.334,.229),(.089,.322,-.034,-.348,.237),
        (.173,.291,-.036,-.322,.239),(.249,.256,-.048,-.288,.204),
        (end,.237 if trap else .226,-.072,-.258,.196 if trap else .174),
        (zmax,.223 if trap else .204,-.068,-.239,.164 if trap else .151)])
    if narrow:
        sections[5:,1]*=.932
        sections[4:,3]*=.871
        sections[4:,4]*=.923
    if trap:sections[3:,4]+=.026
    if bill:sections[:,2]+=.015
    for side in [-1.,1.]:
        def field(t,u):
            z,w,top,bottom,width=spline(sections,t)
            mass=bell((t-.38+.036*u)*5.8)
            front=smooth(.54,.837,t)
            arch=bell((u-.293-.046*t)*6.98)
            fold=bell((u-.561-.077*t+.057*mass)*12.17)
            strap=bell((u-.68+.177*t)*8.11)
            corner=bell((u-.477+.103*t)*6.32)
            hollow=bell((u-.369+.094*t)*17.13)
            roll=bell((u-.823+.181*t)*12.072)
            pleat=bell((t-.598+.116*u)*8.3)
            ripple=.5+.5*sin(89.134*t+11.164*u+2.037*sin(9.86*u)+side*.749)
            scar=sin(146.814*t+5.913*u-7.21*t*u)
            bend=bell((t-.428+.172*u)*7.03)
            crest=bell((t-.536+.188*u+.021*arch)*14.43)
            keel=bell((t-.49+.181*u)*23.16)
            fray=grain(8.37*t,6.211*u)
            line=.5+.5*cos(89.165*u-14.13*t+1.49*sin(17.21*t)+side*.382)
            # The caudal edge enters the side of the throat. The free
            # edge runs into the corner of the mouth and then turns in.
            x=lerp(w,width,smooth(.344,.918,u))
            x+=.004*arch-.009*fold-.009*hollow+.009*roll+.015*strap
            x+=mass*(.009-.006*line*line)+.009*crest-.012*keel
            x-=.113*(1.-smooth(.0,.317,u))
            x-=.089*smooth(.746,1.,u)
            x-=.128*(1.-smooth(.0,.217,t))
            x-=.073*smooth(.807,1.,t)
            x+=.013*front*corner-.008*bend*(ripple**2)+.002*scar+.003*fray
            y=lerp(top,bottom,u)-.017*strap*pleat-.012*mass*roll+.007*crest
            y+=front*(.014*u-.027*corner)+.004*arch*line
            z-=.041*u-.019*arch+.012*pleat*u
            z-=.034*corner*front+.037*smooth(.885,1.,t)+.013*keel
            dark=smooth(.711,.929,t)*(.36+.59*corner)
            inside=smooth(.883,.992,t)
            c=lerp(WARM,CREAM,.091+.713*smooth(.391,.844,u))
            c=lerp(c,BARK,dark)
            c=lerp(c,LINING,inside*.897)
            c*=.996+.054*fray+.031*scar-.109*fold-.129*hollow+.082*roll
            c*=1.-.114*keel-.088*ripple**3*mass-.068*pleat*line
            weight=smooth(.087,.87,u)*(1.-.823*(1.-smooth(.057,.411,t)))
            weight=lerp(weight,smooth(.116,.797,u),front*.77)
            normal=vec(side,1.12-2.32*u,.662*front*inside)
            return vec(side*x,y,z),normal,c,join(weight),-(2.+round(1000.*t)+.91*u)
        f.grid(f.lod(39,17,8),f.lod(26,11,6),field,wrap=False,caps=False)


def jaws(f):
    def plane(p,t,a,x,y,s):
        bulge=bell((t-.224)*5.12)
        chin=bell((t-.873)*7.724)
        loose=bell((t-.384)*6.274)
        caudal=max(.0,-y)
        cut=bell((abs(x)-.379)*14.73)
        cord=bell((abs(x)-.614)*13.5)
        p[1]+=(.016*cut-.022*cord-.011*bell(x*9.))*(.42+.58*bulge)*caudal
        p[1]-=.019*chin*(.38+.62*caudal)-.006*loose*cos(t*64.71+.748*x)*caudal
        p[1]+=.008*grain(x*4.61,t*11.67)*caudal
        # Retain the occlusal line. Below it the ramus deepens into a
        # broad, cleft symphysis rather than a narrow pointed overhang.
        reach=smooth(.031,.361,p[2])
        body=bell((p[2]-.468)*6.4)
        lower=smooth(.394,-.793,y)
        mentum=bell((p[2]-.604)*14.97)
        socket=bell((abs(x)-.797)*7.46)
        split=bell(x*11.4)
        p[1]-=lower*reach*(.017+.026*body+.008*mentum-.012*mentum*split)
        p[1]-=.016*reach*socket*bell((t-.624)*9.1)
        p[0]*=1.+reach*(.074+.096*mentum-.047*socket)
        p[2]+=.018*lower*smooth(.503,.675,p[2])
        p[0]*=1.+.106*bulge-.039*bell((y+.116)*8.)+.023*grain(t*5.73,x*4.47)
        return p
    def tone(p,t,a,x,y):
        cut=bell((abs(x)-.379)*15.13)
        weather=grain(7.13*x,8.21*t)
        skin=lerp(CREAM,WARM,.229+.463*max(.0,x*x)+.136*weather)
        wet=lerp(Lip,LINING,.73+.187*weather)
        c=lerp(skin,wet,smooth(.321,.847,y))
        c=lerp(c,BARK,.221*smooth(.767,.963,t))
        return c*(.921+.101*weather-.146*cut+.056*cos(x*13.971+9.*t))
    f.deck([(0,-.337,-.194,-.071,.141),(0,-.241,-.289,-.072,.207),
            (0,-.117,-.332,-.096,.244),(0,.012,-.364,-.136,.259),
            (0,.119,-.362,-.157,.244),(0,.231,-.341,-.176,.226),
            (0,.337,-.309,-.197,.197),(0,.469,-.278,-.186,.176),
            (0,.577,-.273,-.168,.15),(0,.619,-.259,-.164,.141),
            (0,.659,-.238,-.152,.105),(0,.679,-.208,-.159,.037)],
            tone,3,plane,shape=.791,count=((51,40),(23,18),(12,10)))
    for side in (-1.,1.):
        # Flexor folds over the angle of the mandible.
        for j in range(2 if f.level==0 else 1):
            points=[]
            for k in range(8):
                t=k/7
                x=.072+.122*t+.057*sin(t*pi)
                y=-.259+.035*t+.034*j-.082*sin(t*pi)
                z=.383-.496*t-.063*j
                r=.003+.029*pow(sin(t*pi),.75)
                points.append((side*x,y,z,r*1.106,r*.916))
            f.tube(points,lambda t,a,x,y:lerp(CREAM,WARM,.307+.411*t)*(.897+.114*y),
                   3,sides=(11,6,4),rows=(19,8,4),power_shape=.789)

    commissure(f,'jaw')


def labium(f):
    def upper(t,a,x,y):
        hinge=1.-smooth(.084,.391,t)
        wear=grain(11.316*t,3.94*x)
        trim=smooth(-.637,.723,y)
        dark=lerp(LINING,DARK,.28+.248*x+.17*wear)
        return lerp(dark,THIN,.83*trim+.081*hinge)*(.918+.117*wear)
    def lower(t,a,x,y):
        wear=grain(8.394*t,3.12*x)
        fold=bell((y-.13)*5.31)
        c=lerp(THIN,LINING,smooth(-.71,.68,y))
        c=lerp(c,LIGHT,.387*smooth(.053,-.43,y))
        return c*(.913+.081*wear-.167*fold+.062*sin(t*59.731+.541*y))
    def fluting(t,a,x,y):
        vein=.5+.5*cos(79.317*t+1.07*y)
        return .974+.051*grain(x*4.393,t*7.353)+.036*cos(24.697*t+3.288*y)-.059*vein**3
    def tone(t,a,x,y):
        freckles=bell((t-.433)*4.9)
        grainy=grain(13.45*t,4.2*x)
        c=lerp(WARM,LIGHT,.17+.191*grainy+.354*freckles)
        c=lerp(c,LINING,.692*smooth(.231,-.91,y))
        return c*(.935+.143*grainy+.047*sin(53.71*t+2.441*x))
    def surface(t,a,x,y):
        sulcus=bell((t-.368+.021*x)*43.77)*bell((y-.173)*3.43)
        fold=bell((t-.422+.017*x)*43.33)
        stria=bell((t-.373)*5.23)*cos(113.91*t+3.21*x+4.13*y)
        return 1.+.034*grain(t*9.1,4.*x)+.023*stria-.061*sulcus+.029*fold
    for side in (-1.,1.):
        def lip(path):return [(x*side,y,z,w,h) for x,y,z,w,h in path]
        f.tube(lip([(.144,-.143,.017,.043,.056),(.203,-.124,.095,.059,.073),
                (.231,-.108,.161,.071,.089),(.214,-.085,.247,.077,.101),
                (.194,-.078,.319,.081,.088),(.188,-.097,.403,.063,.072),
                (.169,-.103,.49,.059,.073),(.151,-.092,.57,.052,.068),
                (.113,-.083,.643,.058,.056),(.067,-.091,.689,.048,.044),
                (.016,-.101,.706,.041,.039),(.0,-.117,.711,.025,.021)]),
                tone,1,sides=(21,12,7),rows=(44,18,10),power_shape=.793,shine=.039,detail=surface)
        f.tube(lip([(.184,-.121,.061,.002,.002),(.221,-.116,.184,.028,.047),
                (.231,-.134,.292,.041,.047),(.209,-.152,.391,.04,.041),
                (.196,-.146,.492,.033,.038),(.161,-.129,.588,.032,.033),
                (.117,-.114,.663,.029,.031),(.051,-.117,.697,.023,.031),
                (.0,-.119,.706,.018,.023)]),upper,1,sides=(13,7,5),rows=(32,15,8),
                shine=.181,power_shape=.721,detail=fluting)
        f.tube(lip([(.192,-.167,.034,.011,.012),(.207,-.181,.116,.021,.033),
                (.229,-.191,.189,.031,.04),(.209,-.204,.29,.037,.038),
                (.189,-.209,.394,.039,.04),(.165,-.202,.51,.031,.036),
                (.132,-.187,.61,.027,.039),(.099,-.17,.658,.023,.03),
                (.048,-.169,.678,.021,.031),(.0,-.168,.681,.012,.024)]),lower,3,
                sides=(13,7,4),rows=(29,14,8),shine=.171,power_shape=.737,detail=fluting)

def mouth(f):
    # The hinge is a stretchable sheet of mucosa. Fold the front edge
    # inward to keep it tucked beside the palate while the jaw is closed.
    for side in (-1.,1.):
        def form(t,a):
            x=side*(.159+.086*t+.014*sin(pi*t)-.038*a)
            z=.036+t*.247-.059*a+.039*pow(2.*a-1.,2.)
            y=-.083-.156*a-.023*sin(pi*t)
            x+=side*.007*sin(7.9*t+5.61*a)
            shade=.71+.091*sin(23.32*t+12.*a)+.148*grain(t*11.5,a*3.9)
            tint=lerp(LINING,PALATE,.118+.783*t)*shade
            return vec(x,y,z),vec(side,.3,.3),tint,join(smooth(.077,.894,a)),.212
        f.grid(f.lod(18,10,4),f.lod(13,6,4),form,wrap=False,caps=False)
    def damp(p,t,a,x,y):
        blood=.418+.263*grain(x*2.13,t*6.719)+.19*sin(52.47*t+2.*x)
        return lerp(VEIN,PALATE,blood)*(.829+.329*t)
    f.deck([(0,.018,-.172,-.099,.174),(0,.178,-.194,-.115,.229),
            (0,.29,-.195,-.107,.207),(0,.451,-.181,-.118,.173),
            (0,.571,-.167,-.109,.143),(0,.66,-.142,-.118,.068)],
            damp,1,shape=.692,count=((26,16),(12,10),(6,6)),shine=.123)
    def tongue(p,t,a,x,y,s):
        top=max(.0,y)
        groove=bell(x*12.)
        lick=grain(x*7.347,t*8.429)
        p[1]-=top*(.012*groove-.007*lick-.004*sin(t*42.+x*x*7.3))
        return p
    def red(p,t,a,x,y):
        c=lerp(VEIN,SOFT,.427+.36*t+.124*sin(x*22.9+3.2*t))
        return lerp(c,FLESH,.31*grain(13.*x,13.43*t))
    f.deck([(0,-.062,-.261,-.164,.181),(0,.116,-.241,-.141,.134),
            (0,.216,-.221,-.154,.139),(0,.34,-.216,-.149,.118),
            (0,.47,-.211,-.16,.114),(0,.579,-.201,-.152,.074),
            (0,.641,-.181,-.16,.028)],red,3,tongue,shape=.761,shine=.173,
            count=((24,20),(10,10),(6,6)))
    if f.level==0:
        for j in range(7):
            u=j/6
            path=[]
            for i in range(7):
                x=-1.+i/3
                z=.211+.296*u-.042*x*x
                y=-.19+.016*u+.027*x*x
                path.append((x*(.153-.039*u),y,z,.007,.008))
            f.tube(path,lambda t,a,x,y:lerp(VEIN,FLESH,.39+.28*x),1,rows=(11,6,4),sides=(6,5,4),shine=.179)

def teeth(f,long):
    def color(t,a,x,y):
        bone=lerp(DENTIN,IVORY,smooth(.074,.734,t))
        stained=.876+.101*cos(18.078*a+1.267*t)+.087*grain(t*4.3,x*4.7)
        return bone*stained
    for side in (-1.,1.):
        # The canine and the adjacent diastema differentiate hunters from
        # grazers. The lower row is offset to pass behind the upper arcade.
        for lower in (False,True):
            for j in range(10):
                if f.level==2 and j not in (1,4,6,8):continue
                if f.level==1 and j%2==0:continue
                if long and j in (2,3) and not lower:continue
                fang=long and j==1 and not lower
                t=(j+(.451 if lower else 0.))/10.
                x=.089+.111*t+.019*sin(t*pi)-(.018 if lower else .0)
                y=-.138-.028*t-(.061 if lower else .0)
                z=.636-.366*t
                tip=.052+.019*cos(9.31*j+2.734*side)
                radius=.017+.004*sin(13.317*j+.681)
                width=1.369 if not long else 1.
                if fang:x=.159;y=-.114;z=.561;tip=.238;radius=.051;width=.761
                if lower:y+=.008*t
                path=[]
                for k in range(6):
                    u=k/5
                    h=(1. if lower else -1.)*tip*u
                    w=.001+radius*(1.-.987*u**(1.368 if long else 3.964))
                    bend=(.026*u-.048*u*u if fang else -.013*u*u)
                    lean=(.168 if fang else .046)*u
                    path.append((x*side*(1.+lean),y+h,z+bend,w,w*width))
                f.tube(path,color,3 if lower else 1,up=NOSE,rows=(14 if fang else 7,8 if fang else 4,4),
                    sides=(17 if fang else 9,8 if fang else 6,4),power_shape=.838,shine=.101,
                    detail=lambda t,a,x,y:1.+.044*sin(tau*a*6.+t*4.97)+.024*grain(y*7.2,t*8.7))

def tusk(f):
    def tooth(t,a,x,y):
        seam=bell((t-.119)*27.18)
        stria=.126*sin(53.17*a+1.61*t)+.071*grain(x*8.7,t*17.5)
        crack=bell((sin(21.917*a+.917*t)+.421)*11.579)*bell((t-.28)*4.4)
        line=bell((t-.726+.096*cos(13.638*a))*47.1)
        warn=lerp(BARK,GOLD,smooth(.0,.129,t))
        c=lerp(warn,IVORY,smooth(.06,.714,t))
        return c*(.915+stria-.241*seam-.231*crack-.156*line)
    for side in (-1.,1.):
        path=[(.091,-.212,.404,.039,.052),(.153,-.206,.466,.089,.081),
            (.219,-.187,.508,.093,.088),(.268,-.139,.534,.089,.076),
            (.298,-.073,.546,.077,.069),(.316,-.003,.54,.064,.055),
            (.329,.069,.521,.046,.049),(.322,.145,.487,.029,.036),
            (.296,.209,.461,.013,.021),(.261,.261,.429,.001,.002)]
        f.tube([(x*side,y,z,w,h)for x,y,z,w,h in path],tooth,3,up=NOSE,rows=(43,19,10),sides=(22,11,7),
            power_shape=.793,shine=.127,detail=lambda t,a,x,y:1.+.016*cos(22.*x+3.411*t)+.019*grain(x*3.,t*14.31))
        if f.level==2:continue
        # Raised, pigmented gum lies over the root of the ivory.
        f.tube([(x*side,y,z,w*1.143,h*1.137) for x,y,z,w,h in path[:3]],
            lambda t,a,x,y:lerp(WARM,FOLD,.38+.31*y+.137*cos(t*17.31)),3,up=NOSE,
            rows=(13,5,3),sides=(17,11,6),power_shape=.817)

def nares(f):
    # Narrow, obliquely slotted airways. The muscular ala is part of the
    # face and the dark recess is deep under an overhanging weathered lip.
    for side in (-1.,1.):
        normal=unit(vec(side*.633,.843,.318))
        long=unit(np.cross(normal,vec(-side*.571,.521,.538)))*side
        axis=unit(np.cross(normal,long))
        center=vec(.137*side,.011,.592)
        def surface(t,a):
            sn,cn=sin(a*tau),cos(a*tau)
            # Outer taper, roll, rim, crease, and a nearly black throat.
            path=np.array([[1.271,-.038,.17],[1.169,-.013,.702],
                [1.087,.012,.913],[.944,.023,.773],[.807,.024,.654],
                [.713,.018,.45],[.628,.014,.084],[.532,.011,.003],[.051,.004,.0]])
            distance,out,color=spline(path,t)
            sn*=1.+.147*cn
            p=center+distance*(axis*(.027*sn+.009*cn*cn)+long*.092*cn)
            p+=normal*(out-.016*cn*cn+.002*grain(3.91*cn,7.31*t))
            n=normal*max(.0,sin(pi*t))+(.463-.711*t)*(long*cn+axis*sn)
            tint=lerp(PURE,WARM,color)*(.89+.11*grain(x=cn*3.433,y=sn*6.741))
            if t>.788:tint=PURE
            return p,n,tint,head(1),.029+.174*smooth(.473,.788,t)
        f.grid(f.lod(21,11,6),f.lod(34,19,9),surface)
        path=[(.073*side,-.037,.461,.021,.023),(.107*side,-.03,.518,.066,.034),
              (.134*side,-.038,.592,.049,.04),(.14*side,-.059,.65,.021,.016)]
        f.tube(path,lambda t,a,x,y:lerp(WARM,BARK,.311-.29*y),1,
               rows=(21,10,4),sides=(18,10,5),power_shape=.816)

def run():
    if not bpy.app.background:raise RuntimeError('Background Blender instance required')
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    sc=bpy.context.scene
    sc.name='Visage • lips, hinge, teeth and nasal vents'
    OUT.mkdir(parents=True,exist_ok=True)
    mats=[pigment_material('Leather',.729),pigment_material('Soft palate',.461),pigment_material('Enamel',.423)]
    for level,tag in enumerate(('Sculpt','Field','Long shot')):
        group=bpy.data.collections.new(tag)
        sc.collection.children.link(group)
        for label,fun,mat in [('jaw',jaws,0),('lips',labium,0),('oral',mouth,1),
            ('teeth_snout',lambda q:teeth(q,False),2),('teeth_fangs',lambda q:teeth(q,True),2),
            ('tusks',tusk,2),('nose_nares',nares,0)]:
            skin=Skin('visage_'+label,level)
            fun(skin)
            skin.materialize(group,(0.,0.,0.),mats[mat])
            if label in ('teeth_fangs','tusks'):
                obj=group.objects['visage_'+label+('','_game','_light')[level]]
                obj.hide_render=True
                obj.hide_viewport=True
        if level:
            group.hide_render=True
            group.hide_viewport=True
    bpy.data.texts.new('Export Visage.py').write("""import bpy,runpy
from pathlib import Path
root=Path(bpy.data.filepath).resolve().parent.parent
export=runpy.run_path(str(root/'Blender'/'export_assets.py'))['export_component']
for ob in bpy.context.scene.objects:
    if ob.get('export_key','').startswith('visage_'):
        export(ob,root/'Godot'/'art'/'fauna')
""")
    for screen in bpy.data.screens:
        for area in screen.areas:
            for space in area.spaces:
                if space.type=='VIEW_3D':
                    space.region_3d.view_distance=1.947
                    space.shading.color_type='VERTEX'
                elif space.type=='FILE_BROWSER' and space.params:
                    n=space.params.bl_rna.properties['directory'].length_max
                    space.params.directory=b' '*(n-1)
                    space.params.directory=b'//'
    bpy.ops.wm.save_as_mainfile(filepath=str(Path(__file__).with_name('Visage.blend')),compress=True)

if __name__=='__main__':run()
