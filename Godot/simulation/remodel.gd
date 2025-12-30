extends RefCounted

# Turn a pointer gesture into ordinary body plan edits. Re-evaluate from
# the grab pose rather than integrating mouse samples. This keeps results
# stable at different frame rates and lets a gesture return to zero.
const Spine=preload("res://simulation/spine.gd")
const Joints=preload("res://simulation/appendages.gd")
const Names={
    "skull":"Skull","neck":"Neck","muzzle":"Snout","jaw":"Lower jaw",
    "eye":"Eye sockets","cheek":"Cheeks","ear":"Ears","crown":"Crest",
    "shoulder":"Shoulders","rib":"Rib cage","hip":"Hips","tail":"Tail",
    "root":"Limb sockets","knee":"Knees","heel":"Hocks","foot":"Feet",
    "wing":"Wings","plate":"Back plates","tailtip":"Tail tip","mane":"Mane"}
const FITTINGS={
    "organ":"muzzle","lips":"muzzle","teeth":"muzzle","tusks":"muzzle",
    "nose":"muzzle","nosebridge":"muzzle","jaw":"jaw","cheeks":"cheek",
    "brows":"skull","ears":"ear","crown":"crown","nape":"mane",
    "wings":"wing","tailtip":"tailtip","tailshield":"tail","dorsal":"plate"}
var initial:Dictionary
var site:Dictionary
var kind=""
var title=""
var leg=-1
var pair=-1
var side=1.
var hand=false
var joint:Dictionary
var pivot:Vector3
var half=1.
var height=1.
var width=1.
var radius=Vector3.ONE
var station=.5
var size=1.
var spread=.238
var gesture="move"
var changes={}
var translation=Vector3.ZERO
var stretch=Vector3.ZERO

func choose(spot:Dictionary,rig):
    site=spot
    var zone=site.zone
    station=spot.u
    pivot=spot.rest
    side=-1. if pivot.x<0. else 1.
    var g=rig.g
    half=rig.half
    height=rig.core.y
    width=rig.width
    size=rig.size
    pair=-1
    leg=-1
    hand=false
    if zone.begins_with("leg") or zone.begins_with("foot"):
        leg=int(zone[-1])
        pair=leg>>1
        joint=rig.legs[leg]
        side=joint.side
        hand=joint.hand
        if zone.begins_with("foot") or station>.871:kind="foot"
        elif station>.59:kind="heel"
        elif station>.271:kind="knee"
        else:kind="root"
        pivot=[joint.hip,joint.knee,joint.heel,joint.foot][["root","knee","heel","foot"].find(kind)]
        height=maxf(.22,joint.hip.y-joint.foot.y)
        radius=Vector3(.469,maxf(.244,height*.54),.434)*clampf(joint.thickness,.73,1.6)
        if kind=="foot":radius=Vector3(.414,.318,.573)*joint.paw
    elif zone=="body":
        kind="hip" if station<.342 else "shoulder" if station>.69 else "rib"
    elif zone=="head":
        kind="muzzle" if station>.57 else "skull"
        if station>.47 and cos(spot.angle)<-.373:kind="jaw"
    elif zone=="neck" or zone=="tail":kind=zone
    elif zone=="eyes":kind="eye"
    else:kind="skull"
    if leg<0 and FITTINGS.has(spot.get("fitting","")):
        kind=FITTINGS[spot.fitting]
        if kind=="cheek" and gesture=="move":kind="skull"
        if kind=="plate":
            station=clampf(.5+spot.rest.z/(2.*half),0.,1.)
            if gesture=="move":kind="hip" if station<.32 else "shoulder" if station>.657 else "rib"
    if kind in ["rib","hip","shoulder","plate"]:
        var rib=rig.section(station)
        pivot=Vector3(0,rib.y,rib.z)
        radius=Vector3(maxf(.18,rib.x)*2.41,maxf(.19,rib.w)*2.1,maxf(.314,half*spread*2.83))
    if kind in ["skull","cheek","neck","muzzle","jaw","ear","crown","eye","mane"]:
        if kind in ["skull","neck","cheek"]:
            pivot=rig.head
            radius=Vector3(.94,1.11,maxf(1.1,rig.head_span*1.64))*size
        elif kind=="eye":radius=Vector3(.15,.143,.138)*size*maxf(.65,g.eyes)
        elif kind in ["muzzle","jaw"]:
            pivot=rig.head+Vector3(0,-.117 if kind=="jaw" else 0.,rig.head_span*.63)*size
            radius=Vector3(.661,.275 if kind=="jaw" else .512,maxf(.41,rig.head_span*.66))*size
        else:radius=Vector3(.467,.597,.476)*size
    if kind in ["tail","tailtip"]:
        if spot.get("fitting","")=="tailshield":station=.53
        if kind=="tailtip":station=.093
        var tail_station=clampf(1.-station,.12,.98)
        pivot=rig.caudal.point(tail_station)
        radius=Vector3(.651,.918,maxf(.813,rig.caudal.length*.541))
    if kind=="wing":radius=Vector3(1.171,.951,1.121)
    title=Names[kind]
    if hand:
        title={"root":"Arm sockets","knee":"Elbows","heel":"Wrists","foot":"Hands"}[kind]
    elif leg>=0:
        title=("Hind" if pair==0 else "Fore" if pair*2+2==rig.legs.size() else "Middle")+" "+title.to_lower()
    if kind=="muzzle" and rig.custom_jaw:title="Beak" if g.form.mouth in ["pick","beak","nut","sieve"] else "Mouth"

func grab(model:Dictionary,spot:Dictionary,rig,mode:String,influence:float):
    gesture=mode
    spread=influence
    initial=model.duplicate(true)
    changes.clear()
    choose(spot,rig)
    translation=Vector3.ZERO
    stretch=Vector3.ZERO

func set_value(g:Dictionary,k:String,change:float):
    var member=k.begins_with("j_")
    var dst=Joints.limb(g,pair) if member else g.form if g.form.has(k) else g
    var source=Joints.limb(initial,pair) if member else initial.form if initial.form.has(k) else initial
    var key=k.trim_prefix("j_")
    var limit=Joints.RANGES[key] if member else Wild.book.limits[key]
    var value=clampf(source[key]+change,limit[1],limit[2])
    dst[key]=source[key] if is_zero_approx(change) else value
    changes[limit[0]]=value
    return value-source[key]

func column(g:Dictionary,vertical:float,axial:float,breadth:float,depth:float):
    var rows=initial.spine
    var nearest=INF
    # Normalize by the nearest station. Three-rib creatures must be just
    # as responsive as highly articulated eleven-rib ones.
    for rib in rows:nearest=minf(nearest,absf(rib.station-station))
    var range_sq=maxf(.007,spread*spread)
    var weights=[]
    for i in rows.size():
        var u=rows[i].station
        var w=exp((nearest*nearest-pow(u-station,2.))/range_sq)
        weights.append(w)
        var entry=g.spine[i]
        for pair_value in [["lift",vertical],["width",breadth],["ribHeight",depth]]:
            var key=pair_value[0]
            var bounds=Spine.LIMITS[key]
            entry[key]=clampf(rows[i][key]+pair_value[1]*w,bounds[1],bounds[2])
        entry.station=u
    # Shift internal stations until the next vertebra would be reached.
    # Process toward the tail when moving forward, and vice versa.
    for j in range(1,rows.size()-1):
        var i=rows.size()-j-1 if axial>0 else j
        var span=Spine.span(g.spine,i)
        g.spine[i].station=clampf(rows[i].station+weights[i]*axial/(2.*half),span[1],span[2])
    var a=Spine.new(rows).at(station)
    var b=Spine.new(g.spine).at(station)
    translation=Vector3(0.,b.x-a.x,axial*.73)
    stretch=Vector3(b.y/a.y-1.,b.z/a.z-1.,.0)
    if gesture=="move":
        changes["Lift"]=b.x
        if absf(breadth)>.013:changes["Width"]=b.y
    else:
        changes["Width"]=b.y
        changes["Depth"]=b.z

func fit_limb(g:Dictionary,v:Vector3,gain:float):
    if gesture=="move":
        var f=v.z
        var up=v.y
        var out=v.x*side
        match kind:
            "root":
                f=set_value(g,"j_mount",f/(2.*half))*half*2.
                up=set_value(g,"j_seat",up/(joint.h*1.526))*joint.h*1.526
                out=set_value(g,"j_rootSpan",out/(width*.72))*width*.72
            "knee":
                f=set_value(g,"j_bend",f)
                up=set_value(g,"j_lift",up/height)*height
                out=set_value(g,"j_bow",out)
            "heel":
                f=set_value(g,"j_heel",f)
                up=set_value(g,"j_ankle",up/height)*height
                out=set_value(g,"j_heelSpan",out)
            "foot":
                f=set_value(g,"j_reach",f)
                out=set_value(g,"j_base",out)
                if hand:up=-set_value(g,"j_palm",-up/joint.hip.y)*joint.hip.y
                else:
                    # Keep planted soles on the ground. Raise a foot to
                    # lengthen its pair, lifting the trunk over that pair.
                    up=set_value(g,"backLength" if pair==0 else "frontLength",up*.923)*.391
        translation=Vector3(out,up,f)
    else:
        var knob={"root":"j_muscle","knee":"j_jointScale","heel":"j_tendon","foot":"j_paw"}[kind]
        var scale=set_value(g,knob,gain)
        stretch=Vector3(scale,.26*scale,scale)
        if kind=="foot":
            stretch.y=.53*scale
            translation.y=joint.paw*.068*scale
        if kind=="root":
            # Keep the transition to the joint tapered, even on a hand.
            set_value(g,"j_jointScale",gain*.314)
            set_value(g,"j_tendon",gain*.184)

func grow(g:Dictionary,gain:float):
    var coeff=gain
    match kind:
        "rib","hip","shoulder":
            column(g,.0,.0,gain,gain*.85)
            return
        "neck":coeff=set_value(g,"throat",gain)
        "skull":
            coeff=set_value(g,"head",gain)
            set_value(g,"throat",gain*.532)
        "eye":coeff=set_value(g,"eyes",gain)
        "muzzle","jaw":
            coeff=set_value(g,"lipSize",gain)
            set_value(g,"jaw",gain*.63)
            if g.form.mouth in ["nut","beak","pick","sieve"]:set_value(g,"ceres",gain*.52)
        "cheek":coeff=set_value(g,"cheek",gain)
        "crown":coeff=set_value(g,"crownSize",gain)
        "ear":coeff=set_value(g,"ear",gain)
        "wing","plate":coeff=set_value(g,"backSize",gain)
        "mane":coeff=set_value(g,"quills",gain)
        "tailtip":coeff=set_value(g,"fanSize",gain)
        "tail":
            coeff=set_value(g,"tailBase",gain)
            set_value(g,"caudalWidth",gain*.64)
            set_value(g,"caudalDepth",gain*.64)
    stretch=Vector3.ONE*coeff
    if kind in ["tail","mane","plate","jaw","neck","muzzle"]:stretch.z*=.14
    if kind=="jaw":stretch.y*=.53

func move(g:Dictionary,delta:Vector3,gain:float):
    changes.clear()
    translation=Vector3.ZERO
    stretch=Vector3.ZERO
    var f=delta.z
    var up=delta.y
    var out=delta.x*side
    if leg>=0:
        fit_limb(g,delta,gain)
    elif gesture=="grow":grow(g,gain)
    else:
        match kind:
            "rib","hip","shoulder":
                var extension=.0
                if kind!="rib":
                    var dir=1. if kind=="shoulder" else -1.
                    extension=set_value(g,"length",f*dir*.615)
                    f-=extension*dir
                column(g,up,f,out/maxf(.23,width),.0)
                translation.z+=extension*(1. if kind=="shoulder" else -1.)
            "skull","neck":
                translation.z=set_value(g,"reachHead",f)
                translation.y=set_value(g,"liftHead",up)
                var w=set_value(g,"skullWidth" if kind=="skull" else "throat",out*1.727)
                stretch.x=w
            "muzzle","jaw":
                var stretch_factor=f/maxf(.251,size*.531)
                translation.z=set_value(g,"mouthDepth",stretch_factor)*.51*size
                if kind=="jaw":
                    translation.y=-set_value(g,"jaw",-up*2.893)*.343
                else:
                    translation.y=set_value(g,"profile",up/size)*size
                stretch.x=set_value(g,"muzzleWidth",out*3.47)
            "eye":
                translation.z=-set_value(g,"gaze",-f/(.226*size))*.226*size
                translation.y=set_value(g,"browSpace",up/size)*size
            "ear":
                translation.z=set_value(g,"earTilt",f*2.06)*.431
                stretch.y=set_value(g,"ear",up*2.31)
            "tail","tailtip":
                var lever=clampf((1.-station)*1.27,.43,1.)
                translation.z=-set_value(g,"tailSize",-f/(1.663*lever))*1.66*lever
                translation.y=set_value(g,"tailArc",up/lever)*lever
            "crown","mane":
                stretch.y=set_value(g,"crownSize" if kind=="crown" else "quills",up*1.798)
                translation.y=stretch.y*.34
            "wing":
                stretch.x=set_value(g,"backSize",out*.781+up*.569)
                translation.z=-set_value(g,"wingSweep",-f*.746)

