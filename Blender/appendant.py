"""Model extra arms, pincer hands and striding legs in Blender.

    blender -b --factory-startup --python-exit-code 1 --python Blender/appendant.py

Each long bone shares two rings with its neighbour. The shoulder sits at
(0,0,0), with positive Y along the free limb. A fitted extremity replaces
the islands with a primary joint of 3 or above. On the shaft the Surface
channel stores the ring's fractional distance and the local skin angle.
All three authored distance meshes share the same pivot locations.
"""
from math import sin,cos,tau,pi
from pathlib import Path
import bpy,sys
import numpy as np
sys.path.insert(0,str(Path(__file__).resolve().parent))
from ridgeback import Skin,ink,bell,smooth,grain,lerp,vec,NOSE,RIGHT
from paws import spline,power,pigment_material,OUT,palm,Digit
from regalia import HIDE,NECK,UMBER,BRONZE,IVORY
from armory import TENDON,line
DARK=ink(.019,.014,.013,.41,.036,.047)
SHAFT=ink(.032,.031,.027,.618,.051,.162)
GOLD=ink(.171,.12,.046,.157,.064,.32)
SOLE=ink(.034,.028,.023,.29,.157,.113)
SLATE=ink(.064,.053,.048,.171,.019,.193)
GREY=ink(.173,.137,.11,.043,.119,.18)
SHOULDER=vec(.0,.0,.0)
KNEE=vec(.093,.473,.166)
HOCK=vec(.127,.847,-.171)
PAW=vec(.082,1.146,.052)

# Local progression, centre, cross-section and sagittal twist. The first
# few rings sit under the body. The angle of the plane follows a gentler
# curve than the centreline so inside folds never invert at the knee.
BED=np.array([
    [.0,-.017,-.194,-.041,.031,.036,.01],
    [.027,-.014,-.158,-.033,.123,.141,.02],
    [.058,-.008,-.094,-.017,.18,.193,.026],
    [.091,.0,.0,.0,.216,.247,.031],
    [.133,.022,.077,.027,.231,.267,.069],
    [.164,.038,.135,.046,.223,.249,.114],
    [.198,.047,.203,.09,.213,.223,.137],
    [.238,.063,.269,.127,.191,.206,.156],
    [.274,.072,.326,.147,.157,.172,.106],
    [.313,.082,.377,.159,.136,.159,.063],
    [.341,.087,.417,.163,.121,.143,-.018],
    [.359,.091,.449,.167,.124,.139,-.044],
    [.377,*KNEE,.124,.132,-.106],
    [.394,.095,.496,.154,.118,.126,-.141],
    [.413,.098,.521,.139,.12,.114,-.207],
    [.439,.103,.56,.101,.124,.127,-.26],
    [.477,.109,.607,.048,.129,.136,-.337],
    [.512,.116,.659,-.014,.104,.114,-.327],
    [.546,.12,.709,-.061,.091,.091,-.256],
    [.579,.122,.748,-.108,.078,.076,-.191],
    [.611,.124,.787,-.142,.069,.065,-.135],
    [.641,.126,.819,-.159,.073,.076,-.054],
    [.663,*HOCK,.086,.087,.019],
    [.683,.127,.872,-.164,.084,.082,.063],
    [.707,.122,.903,-.147,.079,.081,.129],
    [.742,.116,.946,-.12,.073,.074,.211],
    [.777,.11,.985,-.095,.066,.067,.221],
    [.811,.105,1.025,-.066,.071,.069,.232],
    [.848,.096,1.067,-.034,.076,.076,.231],
    [.883,.089,1.104,.007,.089,.101,.169],
    [.922,*PAW,.099,.117,.093],
    [.957,.078,1.174,.077,.083,.086,.041],
    [1.,.077,1.194,.083,.034,.027,.032]])


def station(t,arm):
    j=int(np.searchsorted(BED[:,0],t,side='right'))-1
    j=min(len(BED)-2,max(0,j))
    u=(j+(t-BED[j,0])/(BED[j+1,0]-BED[j,0]))/(len(BED)-1)
    r=spline(BED,u)
    if arm:
        # A pincer is a lighter limb with a prominent forearm running
        # into the paired abductors of the claw.
        r[4]*=.712+.15*bell((t-.51)*7.46)+.113*bell((t-.786)*8.11)
        r[5]*=.734+.157*bell((t-.493)*7.33)+.167*bell((t-.773)*8.23)
    else:
        # The broad heel meets a flared carpus. Cross sections spread
        # gradually past the paired Achilles tendons at the hock.
        spread=smooth(.674,.83,t)*(1.-smooth(.854,.964,t))
        r[4]*=1.+.334*spread
        r[5]*=1.+.282*spread
        r[3]+=.028*bell((t-.791)*12.7)
    return r


def joint(t):
    def arc(gap,station,width):
        u=smooth(station-width,station+width,gap)
        r=max(.0,min(1.,.5+.5*(gap-station)/width))
        return .379*u+.621*r
    if t<.527:return (0.,1.,arc(t,.377,.115))
    if t<.799:return (1.,2.,arc(t,.663,.118))
    return (2.,3.,arc(t,.905,.089))


def tissue(t,x,y,arm):
    # Paired thigh bellies divided by a tapering hollow run into the
    # patellar ligament. Two calf heads wrap the tendon behind the hock.
    # A slimmer, more forward flexor replaces the thigh on a grasping arm.
    outside=max(0.,x)
    medial=max(0.,-x)
    forward=max(0.,y)
    back=max(0.,-y)
    d=t+.012*y-.018*x
    root=bell((d-.131)*11.67)
    long=bell((d-.208)*8.95)
    drive=bell((d-.256+.036*y)*13.281)
    crease=bell((y-.117-.317*(t-.16))*9.12)
    seam=bell((y+.397-.237*sin(13.74*t))*7.11)
    blade=bell((y-.568+.103*cos(12.44*t))*5.81)
    split=bell((x-.182-.117*cos(8.73*t))*11.36)
    triceps=bell((d-.217-.024*x)*9.26)*bell((y+.469+.131*x)*4.261)
    cuff=bell((d-.13-.012*y)*23.1)
    fold=bell((d-.069-.011*y)*79.)
    nape=bell((d-.115-.014*y)*106.)
    radius=root*(.043-.044*fold-.024*nape)+long*(.087*blade-.052*seam)
    radius+=.081*drive*outside-.036*crease*long+.053*medial*drive
    radius+=.096*triceps*(1. if arm else .547)+.041*cuff*blade
    hue=-.051*seam*long-.071*fold-.06*nape+.023*outside
    # A narrow band in front and two condyles to either side.
    spur=bell((d-.377)*29.6)
    ridge=bell((d-.352)*11.141)*bell((x-.033)*4.71)
    tendon=bell((d-.397+.022*x)*17.863)
    gutter=bell((y-.32+.179*sin(t*8.47))*7.113)
    flex=bell((d-.374+.014*x)*81.21)*back
    crests=bell((d-.367+.013*y)*39.87)*bell((abs(x)-.819)*12.436)
    radius+=.146*ridge*forward+.081*spur*abs(x)+.069*crests-.149*flex
    radius+=.033*tendon-.077*tendon*gutter
    hue+=.037*spur-.17*flex-.102*gutter*tendon
    # Gastrocnemius, lateral shin and exposed heel cord.
    calf=bell((d-.489+.023*outside)*15.14)
    channel=bell((y+.527+.147*cos(t*9.744))*7.367)
    crest=bell((y-.293+.121*sin(19.64*t))*5.683)
    cord=bell((d-.589)*13.17)
    ankle=bell((d-.667)*27.164)
    radial=bell((d-.659+.029*outside+.016*y)*37.7)
    cross=bell((d-.678-.011*y)*64.127)
    radius+=calf*(.129*outside+.166*crest-.069*crease-.03*split*back)
    radius+=cord*(.163*back+.087*crest-.137*channel)+.11*ankle*back
    radius+=.081*radial*outside-.091*cross*forward
    hue+=.036*calf*crest-.143*cord*channel-.14*cross*forward
    # Extensor cables, an ankle roll and two short compression grooves.
    low=bell((t-.801)*9.121)
    pull=bell((y-.067+.019*cos(t*27.9))*7.881)
    elbow=bell((y+.36+.051*cos(t*27.9))*12.114)
    tendons=bell((abs(x)-.374-.087*sin(t*13.43))*11.777)
    line=bell((t-.864+.014*y-.017*x)*98.)
    hem=bell((t-.837+.019*y-.014*x)*111.)
    fan=bell((t-.897)*27.)
    radius+=low*(.103*pull-.072*elbow+.096*forward*tendons+.084*back)
    radius+=.071*fan*outside-.061*line-.029*hem
    hue+=low*(.049*pull-.091*elbow)-.077*line-.048*hem+.045*fan
    radius+=.013*cos(t*89.191+3.27*x+2.144*y)+.013*grain(t*4.743,x*3.47+1.115*y)
    return 1.+radius,1.+hue


def long_bones(f,arm=False):
    rows,sides=((96,32),(39,16),(19,8))[f.level]
    seats=[station(i/rows,arm) for i in range(rows+1)]
    def envelope(t,u):
        _,cx,cy,cz,rx,rz,rot=seats[round(t*rows)]
        x=sin(tau*u)
        y=cos(tau*u)
        carve,tone=tissue(t,x,y,arm)
        width=power(x,.923)*rx*carve
        depth=power(y,.947)*rz*carve
        p=vec(cx+width,cy-sin(rot)*depth,cz+cos(rot)*depth)
        n=vec(x,-sin(rot)*y,cos(rot)*y)
        c=lerp(NECK,SHAFT,smooth(.091,.61,t))
        c=lerp(c,DARK,.527*smooth(.619,.889,t))
        c=lerp(c,TENDON,.066*bell((t-.614)*21.)*abs(x))
        c*=tone*(.96+.078*y+.063*grain(4.72*x,t*7.126))
        # A single float stores a 1/1000 station and a subring angle.
        return p,n,c,joint(t),2.+round(t*1000.)+.911*u
    f.grid(rows,sides,envelope)
    # The cap inherits its first rim colour, but its UV sits on the axis.
    for i in range(len(f.motion)-2,len(f.motion)):
        a,b,c,w=f.motion[i]
        f.motion[i]=(a,b,c,w+.157)


def strider(f):
    # The three broad digits share the folds and nail bed of the
    # workshop paw. They can be exchanged for any fitted foot. A buried
    # patch of the distal tendon enters the ankle between the toe pads.
    first=len(f.points)
    palm(f,'paw',3)
    claws=Skin(f.name+'_toes',f.level)
    for j in range(3):Digit('paw',3,j).build(f,claws)
    start=len(f.points)
    f.points.extend(claws.points)
    f.hints.extend(claws.hints)
    f.pigments.extend(claws.pigments)
    f.motion.extend(claws.motion)
    f.uv.extend((t,u,id_+len(f.islands)) for t,u,id_ in claws.uv)
    f.islands.extend([id_+len(f.faces) for id_ in claws.islands])
    f.faces.extend([(a+start,b+start,c+start) for a,b,c in claws.faces])
    scale=vec(1.06,-1.026,1.012)
    heel=vec(.082,1.258,.041)
    for j in range(first,len(f.points)):
        p=f.points[j]
        v=p*scale+heel
        x,y,z=p
        # Roll the upper margin beneath the advancing Achilles tendon.
        # A gradual shift eliminates a straight rim in ankle flexion.
        rise=smooth(.109,.302,y)*(1.-smooth(.012,.148,z))
        v[2]-=.068*rise+.009*smooth(.044,-.046,z)
        v[1]+=.043*rise
        v[0]-=x*.142*rise
        # Keep the lower pad and talon contact positions a few mm apart.
        v[1]=min(v[1],1.2598-.009*max(.0,abs(x)-.107))
        f.points[j]=v
        f.hints[j]=f.hints[j]/scale
        t,u,_=f.uv[j]
        gloss=f.motion[j][3]
        if j>=start:gloss=-(2.+round(1000.*max(.0,min(1.,t)))+.911*u)
        f.motion[j]=(3.,3.,.0,gloss)
    for sign in [-1.,1.]:
        d=vec(sign*.097,.042,.157)
        p=vec(.082+.021*sign,1.087,.011)
        path=[(*p,.024),(*(p+d*.36),.031),(*(p+d*.92),.021),(*(p+1.26*d),.009)]
        line(f,path,DARK,SOLE,3,axis=RIGHT,dims=((13,8),(6,5),(4,3)),shine=.016)


def claw(f,path,bone,seed,axis=RIGHT,rows=(28,11,6),sides=(14,8,5)):
    # The enamel sheath turns in from a wide, grooved quick to a blunt
    # hook. A shorter, worn barb follows the same closing joint.
    first=len(f.points)
    def keratin(t,u,x,y):
        stain=grain(t*6.314+seed,u*4.12)
        ridge=bell((x-.086*sin(6.294*t))*9.486)
        growth=cos(18.493*t+2.161*y+.474*seed)
        c=lerp(SLATE,GREY,smooth(.036,.572,t))
        c=lerp(c,IVORY,.724*smooth(.619,.998,t))
        return c*(.937+.093*stain+.073*growth+.119*ridge)
    def relief(t,u,x,y):
        # Hard cutting ridge on the inside of each pincer, with a
        # shallow kerf and a chipped margin below the polished point.
        keel=bell((x-.082*sin(t*11.5+seed))*6.018)
        groove=bell((abs(x)-.488+.063*cos(t*6.166))*9.718)
        chip=bell((t-.781+.056*x)*46.847)
        return 1.+.083*bell((t-.147)*27.3)+.137*keel-.091*groove-.123*chip+.023*cos(31.167*t+seed)
    f.tube(path,keratin,bone=bone,rows=rows,sides=sides,up=axis,power_shape=.821,
        detail=relief,shine=.143)
    for i in range(first,len(f.points)):
        t,u,_=f.uv[i]
        f.motion[i]=(float(bone),float(bone),.0,-(2.+round(1000.*max(.0,min(1.,t)))+.911*u))


def chela(f):
    # Flexor pads form a broad V above the carpus. Both chelae have a
    # separate pivot. Short inside pegs keep an irregular grip line when
    # the two long outer hooks meet. A third spur opposes the palm.
    # A broad median ridge and two smaller adductor bellies seat
    # against the forearm. The core tapers between the flexor hinges.
    # Keep the carpal axis straight enough for the inside surface of
    # the thick palm to carry the moving thumb in all three meshes.
    core=[(.103,1.031,-.031,.031,.026),(.094,1.078,-.007,.06,.063),
          (.086,1.127,.018,.089,.083),(.085,1.179,.04,.114,.091),
          (.087,1.234,.056,.127,.09),(.09,1.277,.072,.095,.069),
          (.093,1.31,.082,.039,.034)]
    def stain(t,u,x,y):
        focal=x-.088*sin(11.71*t+1.182)
        tendon=bell((abs(focal)-.437)*8.756)
        groove=bell((abs(focal)-.618)*12.411)
        crease=bell((t-.753+.064*x)*23.73)
        c=lerp(SHAFT,SOLE,smooth(.161,.781,t))
        c=lerp(c,DARK,.297*groove+.41*crease)
        c=lerp(c,SLATE,.478*tendon)
        return c*(.931+.103*tendon+.132*grain(5.*x,7.349*t))
    def emboss(t,u,x,y):
        cross=bell((t-.51+.034*x+.013*y)*32.15)
        fold=bell((t-.76+.027*x+.039*y)*38.74)
        tendon=bell((abs(x)-.483+.057*sin(11.188*t))*7.87)
        cleft=bell((x-.146*sin(9.18*t))*7.26)
        return 1.+.141*tendon-.083*cleft-.069*cross-.038*fold
    f.tube(core,stain,bone=3,rows=(28,14,7),sides=(23,12,7),up=NOSE,
        power_shape=.872,detail=emboss,shine=.041)
    for index,side in enumerate([-1.,1.]):
        joint_id=4+index
        def location(x,y,z):
            return vec(.082+side*x,y,z+side*.009)
        def pivot(t,a):
            return (3.,float(joint_id),smooth(.073,.348,t))
        seeds=[(.046,1.126,.053,.066,.069),(.072,1.184,.069,.081,.084),
            (.101,1.242,.074,.084,.094),(.128,1.299,.077,.068,.091),
            (.151,1.359,.094,.058,.079),(.169,1.412,.112,.052,.064),
            (.166,1.474,.133,.061,.063),(.159,1.511,.144,.047,.046)]
        path=[(*location(*v[:3]),*v[3:]) for v in seeds]
        def pad(t,u,x,y):
            joint=bell((t-.372+.019*y)*31.268)
            line=bell((t-.641+.016*x)*24.365)
            shine=bell((y-.499+.073*x)*4.728)
            c=lerp(SHAFT,UMBER,smooth(.057,.726,t))
            c=lerp(c,BRONZE,.579*shine+.113*t)
            return c*(.914+.089*grain(x*3.6,6.19*t)-.213*joint-.191*line)
        def carve(t,u,x,y):
            pit=bell((t-.372+.021*y+.019*x)*23.196)
            crease=bell((t-.662-.027*y)*27.11)
            raised=bell((abs(x)-.43+.046*y)*7.86)
            channel=bell((x-.117*cos(14.698*t))*7.117)
            collar=bell((t-.867-.024*x)*23.991)
            ripples=.018*cos(t*66.76+2.11*x)+.016*sin(14.767*x-13.82*t)
            return 1.-.101*pit-.064*crease+.117*raised-.077*channel+.089*collar+ripples
        f.tube(path,pad,bone=pivot,up=NOSE,detail=carve,power_shape=.832,
             sides=(21,12,7),rows=(33,17,8),shine=.058)
        rack=[]
        for x,y,z,w in [(.151,1.413,.111,.027),(.166,1.47,.121,.053),
            (.168,1.532,.131,.049),(.148,1.603,.151,.039),
            (.116,1.649,.177,.019),(.083,1.676,.197,.002)]:
            rack.append((*location(x,y,z),w,.84*w))
        claw(f,rack,joint_id,.619+index,axis=NOSE)
        for j in range(3):
            off=.012 if index else -.011
            n=vec(-.032*side,.051,.038)
            p=location(.099+.016*j,1.279+.059*j+off,.056+.018*j)
            h=.023-.002*j
            claw(f,[(*p,h),(*(p+n*.46),h*1.176),(*(p+n*.91),.011),
                (*(p+n*1.11),.001)],joint_id,.476*j+index,axis=NOSE,rows=(11,6,3),sides=(8,5,4))
        # Each shield spans the extensor of its own articulated digit.
        # Wrap the outer margin into the flexor skin, and leave a worn
        # central keel standing proud where the previous shield slides
        # over it. Existing grip and detail anchors keep their indices.
        center=np.asarray(path)
        for j in range(3):
            rows,sides=((13,9),(6,6),(3,4))[f.level]
            seed=2.117*index+1.679*j
            def shield(t,u):
                x=power(sin(tau*u),.831)
                y=power(cos(tau*u),.768)
                rail=bell((x-.11*cos(5.314*t+seed))*5.417)
                cleft=bell((x-.477*sin(3.814*t+seed))*7.37)
                base=sin(pi*t)**.643
                inset=t-(.118*x*x*t+.063*sin(seed)*x)*base*(1.,.681,.23)[f.level]
                station=.074+.224*j+(.349+.021*cos(seed))*inset
                tx,ty,tz,w,h=spline(center,station)
                span=(.334+.704*base)*(1.-.182*smooth(.573,.943,t))
                bevel=.183*rail-.078*cleft+.039*cos(12.19*x+2.317*t+seed)
                edge=.368*x*x-.082*x*sin(seed)
                # Thicker over the living socket, then drawn to a hard,
                # raised point along the distal edge. A short return
                # tucks the polished lip under the following shield.
                arch=.661+.256*base+.146*t+.237*smooth(.391,.889,t)-.249*smooth(.819,1.,t)
                arch+=span*(.172*y+base*(bevel-edge))
                if f.level:
                    # A thicker worn section on the simplified pieces
                    # keeps the outer edge visible in oblique foreshortening.
                    fade=.677 if f.level==1 else 1.
                    span=lerp(span,.431+.562*base,fade)
                    arch=lerp(arch,.817+.143*base+.119*t+span*(.347*y-base*.141*x*x),fade)
                p=vec(tx-w*x*span,ty,tz+h*arch)
                n=vec(-x,-.051,y)
                dye=lerp(SLATE,GREY,.107+.297*rail+.138*t)
                dye=lerp(dye,BRONZE,.334*smooth(.461,.881,t)+.156*base)
                dye*=.824+.263*t+.248*grain(3.117*x,4.52*t)-.237*cleft-.169*smooth(.857,1.,t)
                return p,n,dye,(float(joint_id),float(joint_id),.0),.059
            f.grid(rows,sides,shield)
    spur=[(.066,1.143,.023,.058),(.068,1.19,-.049,.066),(.071,1.246,-.084,.071),
        (.077,1.305,-.097,.053),(.084,1.363,-.083,.037),(.087,1.397,-.057,.028)]
    line(f,spur,DARK,HIDE,3,axis=RIGHT,dims=((23,16),(12,8),(6,6)),edge=.437)
    claw(f,[(.081,1.354,-.091,.037),(.087,1.387,-.071,.039),(.086,1.429,-.038,.032),
        (.086,1.458,.011,.018),(.082,1.476,.05,.002)],3,1.864)


def run():
    if not bpy.app.background:raise RuntimeError('Use a background Blender instance')
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    sc=bpy.context.scene
    sc.name='Appendages • arm and strider'
    OUT.mkdir(parents=True,exist_ok=True)
    material=pigment_material('Fitted limb and pincer sheath',.611)
    for level,tag in enumerate(('Sculpt','Field','Long shot')):
        group=bpy.data.collections.new(tag)
        sc.collection.children.link(group)
        for i,(name,func) in enumerate([('strider',strider),('pincer',chela)]):
            skin=Skin('appendant_'+name,level)
            long_bones(skin,arm=i==1)
            before=len(skin.points)
            func(skin)
            assert all(q[0]<3. for q in skin.motion[:before])
            assert all(q[0]>=3. for q in skin.motion[before:])
            skin.materialize(group,(i*1.212,.0,.0),material)
            group.objects[-1]['surface']='Add-on limbs'
        if level:
            group.hide_render=True
            group.hide_viewport=True
    bpy.data.texts.new('Export Appendages.py').write("""import bpy,runpy
from pathlib import Path
root=Path(bpy.data.filepath).resolve().parent.parent
export=runpy.run_path(str(root/'Blender'/'export_assets.py'))['export_component']
for ob in bpy.context.scene.objects:
    if ob.get('export_key','').startswith('appendant_'):
        export(ob,root/'Godot'/'art'/'fauna')
""")
    for screen in bpy.data.screens:
        for area in screen.areas:
            for space in area.spaces:
                if space.type=='VIEW_3D':
                    space.region_3d.view_distance=2.921
                    space.region_3d.view_location=(.69,.12,.719)
                    space.shading.color_type='VERTEX'
                elif space.type=='FILE_BROWSER' and space.params:
                    n=space.params.bl_rna.properties['directory'].length_max
                    space.params.directory=b' '*(n-1)
                    space.params.directory=b'//'
    bpy.ops.wm.save_as_mainfile(filepath=str(Path(__file__).with_name('Appendages.blend')),compress=True)

if __name__=='__main__':run()
