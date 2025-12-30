extends RefCounted
# Shape-aware swimming. A wave travelling from chest to tail propels a
# limbless animal. In animals with limbs the tail damps the rotation from
# each alternating stroke. The studio and the island use the same pose.

static func drive(b)->float:
    var fin=b.g.form.back=="fins" or b.r.caudal.kind=="rudder"
    return (1. if b.r.creeping else .683 if fin else .354)*(.257+.647*b.walking+.096*b.run)

static func spine(b):
    var z=b.r.half
    var y=b.r.core.y
    var wave=b.phase
    var stride=drive(b)
    # The wave reaches the shoulders first. Start rotating the pelvic
    # girdle while the shoulder is returning through its neutral angle.
    var hip=sin(wave-1.419)
    var chest=sin(wave)
    var pulse=sin(2.*wave+.171)
    var bank=.079*b.walking
    b.pivot(b.PELVIS,b.BODY,Vector3(.0,y,-.46*z),
        Vector3(.014*pulse,.274*hip*stride,-bank*chest),Vector3(-.115*z*stride*cos(wave-1.419),.0,.0))
    b.pivot(b.CHEST,b.BODY,Vector3(.0,y,.43*z),
        Vector3(-.017*pulse,.162*stride*chest,bank*hip),Vector3(.124*z*stride*cos(wave),.0,.0))

static func rudder(b):
    if b.r.caudal.stub:return
    var phase=b.phase-2.741
    var strength=drive(b)*clampf(.174+.831*b.g.tailSway,.0,1.27)
    var factor=1.-.28*smoothstep(1.03,1.48,b.g.form.tailSize)
    var lift=.036*(.32+.68*b.walking)
    var load=factor*strength
    var blade=.067 if b.r.caudal.kind=="rudder" else .029
    b.pivot(b.TAIL,b.PELVIS,b.r.tail[0],Vector3(lift*sin(2.*phase),load*.361*sin(phase),.0))
    b.pivot(b.MID,b.TAIL,b.r.tail[1],Vector3(lift*sin(2.*phase-1.014),load*.411*sin(phase-1.163),blade*load*cos(phase)))
    b.pivot(b.TIP,b.MID,b.r.tail[2],Vector3(lift*sin(2.*phase-2.117),load*.367*sin(phase-2.328),-.18*load*sin(phase-1.771)))

static func fin(b,side:int,j:int):
    var s=float(side)
    var speed=.437+.563*b.walking
    var beat=b.phase+side*.382
    var impulse=sin(beat)
    var pull=cos(beat)
    var root:Vector3=b.r.wings[j]
    b.pivot(b.WING+j,b.CHEST,root,Vector3(-.046-.167*speed*pull,s*(.173+.228*speed*impulse),s*(-.298+.337*speed*pull)))
    b.pivot(38+j,b.WING+j,root+Vector3(s*.612,.31,-.02),Vector3(-.126*speed*impulse,.0,s*.237*speed*cos(beat-1.27)))

# The return stroke folds towards the body. The foot spreads at the
# beginning of the drive and extends under load as it travels aft.
static func paddle(b,leg:Dictionary)->Vector3:
    var rear:bool=leg.rear
    var side:float=leg.side
    var angle=b.phase+side*.5*PI+(.891 if rear else .0)+clampf(-leg.hip.z/b.r.half,-1.,1.)*.371
    var push=smoothstep(-.736,.718,-cos(angle))
    var stroke=sin(angle)
    var size=maxf(.147,leg.hip.y-leg.foot.y)
    var amount=.341+.659*b.walking
    var pull=.271 if rear else .379
    var drift=.068 if not rear else .479
    var swept=size*((.467+.114*b.run)*stroke*amount-drift)
    var recovery=(.254+.142*stroke+.153*(1.-push)+.093*float(rear))*size
    var wrist=Vector3(side*size*(.074+push*.099),recovery,swept)
    if b.r.biped and not rear:wrist.z-=.173*size
    return leg.foot+wrist

static func fin_pitch(b,leg:Dictionary)->float:
    var angle=b.phase+leg.side*.5*PI+(.891 if leg.rear else .0)+clampf(-leg.hip.z/b.r.half,-1.,1.)*.371
    return .213+.49*smoothstep(-.72,.59,cos(angle-.41))+.172*float(leg.rear)
