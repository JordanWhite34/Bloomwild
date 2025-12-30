extends RefCounted

# Values live in the design, rather than a per-world animation state.
# Missing keys preserve the original timing and the saved recipe ID.
const RANGE={
    "step":["Stride length",.58,1.27,1.,"Longer strides mean fewer steps over the same ground."],
    "rise":["Foot lift",.39,1.54,1.,"Height of the paws as they return toward the chest."],
    "plant":["Ground time",-.126,.133,.0,"Change the fraction of each step in contact with the ground."],
    "lead":["Front pair timing",-.236,.236,.0,"Shift the forelegs against the hind legs. The middle pair follows halfway."],
    "drop":["Crouch",.0,.226,.0,"Lower the shoulders and pelvis while moving."],
    "sway":["Body sway",.23,1.61,1.,"Control sideways movement through the chest, hips and tail."]
}
const NATURAL=Vector4(1.,1.,.0,.0)

static func clean(input)->Dictionary:
    var result={}
    if not input is Dictionary:return result
    for k in RANGE:
        var v=input.get(k)
        if not (v is float or v is int) or not is_finite(v):continue
        var bounds=RANGE[k]
        var adjusted=clampf(v,bounds[1],bounds[2])
        if absf(adjusted-bounds[3])>.00001:result[k]=adjusted
    return result

static func store(g:Dictionary,data):
    var settings=clean(data)
    if settings:g.motion=settings
    else:g.erase("motion")

static func inherit(g:Dictionary,other:Dictionary,t:float):
    if not g.has("motion") and not other.has("motion"):return
    var local=g.get("motion",{})
    var donor=other.get("motion",{})
    var answer={}
    for k in RANGE:
        var v=RANGE[k][3]
        answer[k]=lerpf(local.get(k,v),donor.get(k,v),t) if t<1. else donor.get(k,v)
    store(g,answer)

static func profile(g:Dictionary)->Vector4:
    if not g.has("motion"):return NATURAL
    var data=g.motion
    return Vector4(data.get("step",1.),data.get("rise",1.),data.get("plant",.0),data.get("lead",.0))

# A stalking animal takes shorter steps before it falls to a shuffle.
# Keep the same phase driver for inherited and independently fitted legs.
static func distance(walk:float,run:float)->float:
    return lerpf(1.887,3.219,run)*(.183+.817*clampf(walk,0.,1.))

static func cycle(rig,i:int,stride:float,walk:float,run:float)->Vector4:
    var six=rig.legs.size()==6
    var right=i%2
    var front=1. if i>1 else 0.
    var lead=lerpf(.248,.467,walk)
    var stagger=.193 if rig.g.posture=="brute" else .131
    var gallop=front*.486+right*stagger
    var offset=lerpf(front*lead+right*.5,gallop,run)
    if six:offset=0. if i in [0,3,4] else .5
    elif rig.biped:offset=0. if i==0 or i==3 else .5
    var duty=lerpf(.614,.456,run) if six else lerpf(.638-walk*.134,.315,run)
    var arc=1.
    match rig.gait:
        "pace":
            if not rig.biped:offset=right*.5+(.1 if i in [2,3] else .21 if i>3 else 0.)
            duty=lerpf(.559,.377,run)
        "spring":
            if not rig.biped:
                offset=front*.394+right*lerpf(.064,.022,run)
                if i>3:offset+=.198
            duty=lerpf(.384,.299,run)
            arc=1.29
        "lumber":
            if not rig.biped:offset=right*.5+(.244 if i in [2,3] else .338 if i>3 else 0.)
            duty=lerpf(.677,.513,run)
            arc=.774
        "slink":
            if not six and not rig.biped:offset=right*.5+front*lerpf(.319,.465,run)
            duty=lerpf(.641,.413,run)
            arc=.741
        "wade":
            if not rig.biped:offset=right*.5+front*lerpf(.401,.466,run)
            duty=lerpf(.629,.441,run)
            arc=1.536
    if rig.rhythm!=NATURAL:
        var timing:Vector4=rig.rhythm
        if i>1:offset+=timing.w*(.5 if six and i<4 else 1.)
        duty=clampf(duty+timing.z,.21,.78)
        arc*=timing.y
    var phase=fposmod(stride/TAU-offset,1.)
    var length=lerpf(1.887,3.219,run)*rig.length_factor
    var progress=clampf((phase-duty)/(1-duty),0,1)
    var reach=length*(duty*.5-phase+progress*progress*(3-2*progress))
    var lift=pow(maxf(0.0,sin(PI*progress)),1.357)
    return Vector4(reach*walk,lift*walk*arc,lift*minf(1.237,arc)*(1.75-1.45*progress)*walk,TAU*phase)

