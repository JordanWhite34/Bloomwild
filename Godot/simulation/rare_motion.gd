extends RefCounted

# Physical timing is shared by the encounter, the skin and the loose object.
# The small delay before the release gives an observer time to turn toward it.
const BEATS={
    "sentinel":["browse",2.81,1.37,6.29],
    "leviathan":["sift",2.58,1.08,5.91],
    "drifter":["cache",2.37,.71,4.92],
    "redwind":["mantle",1.39,2.63,4.51]}
var kind:String
var mode:String
var site:Dictionary
var time=.0
var walking=.0
var turning=.0
var release:float
var fall:float
var duration:float
var released=false
var lands_at=.0
var hunt=.0

func _init(id:String,spot:Dictionary):
    kind=id
    site=spot
    # Warm air favours stretching and a long brake. In the cool
    # half-light this hunter bunches low and strikes in a tighter arc.
    if kind=="redwind":
        var solar=absf(site.get("hour",.5)-.5)
        hunt=smoothstep(.087,.203,solar)*(1.-smoothstep(.253,.347,solar))
    var beats=BEATS[kind]
    mode=beats[0]
    release=beats[1]
    fall=beats[2]
    duration=beats[3]

func move(w,a:Dictionary,info:Dictionary,dt:float)->bool:
    if time<=0. and a.pos.distance_to(site.approach)>.33 and kind=="drifter":
        walking+=dt
        if walking>3.63:return true
        w.walk(a,Wild.aim(site.approach-a.pos),info.speed*.47,dt,6.27)
        return false
    # Another herd may push a feeding animal away from the branch or
    # sandbar. Abandon that reach before a find could appear out of range.
    if time>0. and not released and kind!="redwind":
        var reach_limit=1.42 if kind=="sentinel" else .76
        if a.pos.distance_squared_to(site.approach)>reach_limit*reach_limit:return true
    var before=time
    time+=dt
    var facing=a.yaw
    if kind=="redwind" and time>.81 and time<1.92 and a.pos.distance_to(site.finish)>.28:
        w.walk(a,Wild.aim(site.finish-a.pos),5.41,dt,9.)
    else:
        w.idle(a,dt)
        a.yaw=lerp_angle(a.yaw,Wild.aim(site.dir),1.-exp(-3.76*dt))
    turning=absf(angle_difference(facing,a.yaw))
    if turning>.004:a.stride+=turning*3.18
    match kind:
        "sentinel":
            if before<.84 and time>=.84:w.sound("breath",.65,.78,a.pos)
            if before<3.93 and time>=3.93:w.sound("chomp",.68,.64,a.pos)
        "leviathan","drifter":
            if before<release-1.02 and time>=release-1.02:
                if kind=="leviathan":
                    w.sound("splash",.68,1.06,Wild.pos(site.from))
                else:
                    w.sound("dig",.91,.68,Wild.pos(site.from))
                    w.pop(Wild.pos(site.from),"dust",6,.13)
            if before<.36 and time>=.36:w.sound("breath",.61 if kind=="leviathan" else 1.11,.81,a.pos)
        "redwind":
            if before<.59 and time>=.59:w.sound("flap",.71,1.,a.pos)
            if before<1.84 and time>=1.84:
                w.sound("flap",.83,.98,a.pos)
                w.pop(a.pos,"dust",14,.14)
    if not released and time>=release:
        released=true
        lands_at=w.p.elapsed+fall
        if kind=="redwind":
            # Trailing edge of the inner primaries at the downstroke.
            var axis=Wild.dir(a.yaw)
            var tip=a.pos-axis*3.64+axis.orthogonal()*site.side*3.23
            site.from=Vector3(tip.x,a.y+2.99,tip.y)
        var point=Wild.pos(site.from)
        match kind:
            "sentinel":
                w.sound("chomp",.69,.92,point)
                w.pop(point,"pollen",17,site.from.y-Wild.floor_at(point))
            "leviathan":
                w.sound("splash",.53,1.17,point)
                w.sound("bellow",.94,.69,a.pos)
            "drifter":
                w.sound("dig",.83,.79,point)
                w.pop(point,"dust",12,.12)
            "redwind":
                w.sound("whistle",.74,.93,a.pos)
                for herd in w.ranges.flocks:
                    if herd.kind=="grazer" and herd.flee_time<=0. and herd.mid.distance_squared_to(a.pos)<146.:
                        w.ranges.scatter(w,herd)
    return time>duration

func lift(t:float,begin:float,length:float)->float:
    return sin(PI*clampf((t-begin)/length,0.,1.))

func animate(b,t:float,remainder:float):
    var q=time+remainder
    var weight=smoothstep(.12,1.82,q)*(1.-smoothstep(release+.48,duration-.26,q))
    var crouch=.0
    b.walking=maxf(b.walking,smoothstep(.001,.061,turning)*.41)
    b.glance=0.
    match kind:
        "sentinel":
            b.nod=.55*weight
            b.bite=.52*lift(q,release-.37,.66)+.39*lift(q,3.71,.58)
            b.glance=.11*weight*sin(q*6.43)
            b.call_amt=.16*lift(q,4.64,1.)
            crouch=.159*weight
        "leviathan":
            if b.swimming:
                b.swimming=false
                b.surface_y=b.position.y
            b.nod=.46*weight+.14*lift(q,1.14,.7)
            b.call_amt=.79*lift(q,2.84,1.42)
            b.glance=.42*weight*site.side
            crouch=.148*weight
        "drifter":
            if time<=0.:
                b.nod=.84+.21*sin(13.*walking)
                b.glance=.32*sin(6.14*walking)
            else:
                b.nod=.63*weight-.32*lift(q,release,1.12)
                b.bite=.42*lift(q,2.96,.53)
                b.glance=.31*weight*sin(7.43*q)
                crouch=.277*weight
        "redwind":
            b.glide=q>.22 and q<3.47
            b.air=lift(q,.85,1.06)
            b.call_amt=(.49+.265*hunt)*lift(q,1.06,.85)
            var poise=lift(q,.245,.578)
            var impact=lift(q,1.882,.477)
            crouch=(.122+.111*hunt)*poise+.161*impact
            b.glance=site.side*.281*lift(q,.13,.517)-.201*site.side*lift(q,2.28,1.32)
            b.nod=.272*poise+(.412+.235*hunt)*b.air+.273*lift(q,1.62,.72)
    # Keep both eyes on the moving food or the ground ahead.
    var across=site.side*.147 if kind=="leviathan" else .0
    b.aim_offset=Vector2(across,.183)*(b.air if kind=="redwind" else weight)
    b.animate(t)
    if crouch>.0001:
        bend(b,crouch)
        if kind in ["sentinel","drifter"]:
            var pull=lift(q,release,1.32 if kind=="drifter" else 1.84)
            reach(b,weight*(1.-.43*pull))
    if kind=="leviathan":rake(b,5 if site.side>0. else 4,q)
    if kind=="drifter":rake(b,2,q)
    if kind=="redwind":mantle(b,q,t)
    for slot in b.r.living:b.attachment(slot,t)
    b.wing_beat=.0
    b.animation_phase=.0
    b.apply_pose()

func turn(b,base:Vector3,rotation:Basis,indices:Array):
    var m=Transform3D(rotation,base-rotation*base)
    for j in indices:b.pose[j]=m*b.pose[j]

# Lean from the shoulders first and solve the feet again, so stretching the
# muzzle to a branch or down into leaf litter doesn't slide the hind legs.
func bend(b,amount:float):
    var chest=b.pose[0]*b.r.core
    turn(b,chest,Basis(Vector3.RIGHT,amount),[30,31,26,27,38,39]+Wild.HEAD_JOINTS)
    for j in b.r.legs.size():
        if not b.r.legs[j].rear and not b.r.legs[j].off:b.step(j)

func reach(b,weight:float):
    var neck=b.pose[31]*b.r.neck
    var snout=b.pose[1]*(b.r.head+Vector3(0.,-.1,b.r.head_span*b.r.size*.65))
    var target=b.transform.affine_inverse()*site.from
    var aim=Quaternion((snout-neck).normalized(),(target-neck).normalized())
    var rotate=Basis(Quaternion.IDENTITY.slerp(aim,minf(weight,1.17/maxf(.001,aim.get_angle()))))
    turn(b,neck,rotate,[31]+Wild.HEAD_JOINTS)

# Wind up above the surface, plant, then rake back. Keep all four joints
# contiguous even when the six-legged giant stands across a shoreline.
func rake(b,j:int,q:float):
    var t=q-release
    var arc=lift(t,-1.79,.77)+lift(t,-.8,.8)
    var pull=lift(t,-1.02,.39)+lift(t,0.,.54)
    if maxf(arc,pull)<.001:return
    # A lineage may replace the original six legs with a quadruped, a
    # biped or a crawler. Use the nearest walking pair still present.
    while j>=0 and (j>=b.r.legs.size() or b.r.legs[j].off or b.r.legs[j].hand):j-=2
    if j<0:
        var muzzle=lift(t,-.257,.517)
        if muzzle>.0:reach(b,muzzle)
        return
    var leg=b.r.legs[j]
    var hip=b.pose[6+j]*leg.hip
    var knee=b.pose[12+j]*leg.knee
    var heel=b.pose[32+j]*leg.heel
    var tip=b.pose[18+j]*leg.foot
    var strike=Vector3(.048*leg.side*pull,.327*arc,.243*arc-.29*pull)
    if kind=="leviathan":
        # Place the scoop at the selected shell at release. Body plans
        # change the hip height, the foot socket and the distance to the
        # outer toes. Bend through both the elbow and the ankle.
        var point=b.transform.affine_inverse()*site.from
        var weight=smoothstep(-.421,-.051,t)*(1.-smoothstep(.046,.385,t))
        strike=strike.lerp((point-tip).limit_length(.76*leg.upper+.46*leg.lower),weight)
    var mid=knee+Vector3(0.,.145*arc,-.145*arc-.117*pull)+strike*.234
    var toe=tip+strike
    var ankle=heel+strike
    b.bone(6+j,leg.hip,leg.knee,hip,mid)
    b.bone(12+j,leg.knee,leg.heel,mid,ankle)
    b.bone(32+j,leg.heel,leg.foot,ankle,toe)
    b.pose[18+j].origin+=strike
    if leg.has("shoe") and leg.shoe.first>=0:
        for ray in 2*leg.shoe.rays.size():
            b.pose[leg.shoe.first+ray].origin+=strike

# A short running bound. The wings fan to brake on landing and fold again.
func mantle(b,q:float,t:float):
    var open=smoothstep(.155+.124*hunt,.818,q)*(1.-smoothstep(2.54-.257*hunt,4.15-.327*hunt,q))
    var beat=5.986*(q-.873)
    var drive=1.-smoothstep(1.64,2.41,q)
    var brake=lift(q,1.426,1.133)
    var arc=.168+(.587+.093*hunt)*drive*cos(beat+.213*sin(beat))
    var wind=.044*sin(t*2.241)+.034*b.walking*sin(b.phase)
    var scan=site.side*lift(q,2.27,1.193)
    var roll=.059*site.side*b.air
    var up=arc+.211*brake+.079*scan
    var fan=up-.089+.17*drive*sin(beat-.481)
    var sweep=.093+.153*drive*(1.-sin(beat))-.297*brake
    b.spread=open
    b.wing_beat=.873*drive
    b.animation_phase=beat+PI*.5
    for j in 2:
        if b.g.form.back!="wings":break
        var flex=(.13*scan+roll)*(-1. if j==0 else 1.)
        var twist=.092+.142*drive*sin(beat)+.249*brake+flex*.411
        Wild.Wings.pose(b,j,open,up+flex,fan+1.32*flex,sweep,twist,wind)
    # Keep the toes anchored through the crouch, carry them through
    # the airborne step, and counter-steer with the tail.
    var center=b.pose[0]*b.r.core
    var counter=Basis.from_euler(Vector3(-.111*brake,-.184*scan-.211*roll,.247*scan))
    turn(b,b.pose[0]*b.r.tail[0],counter,[24,25,28])
    var trim=Basis.from_euler(Vector3(-.153*lift(q,.821,.552)+.119*lift(q,1.38,.531),0.,roll))
    b.transform*=Transform3D(trim,center-trim*center)
    b.position.y+=(.881-.156*hunt)*b.air
