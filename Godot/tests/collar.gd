extends Node
const Beast=preload("res://actors/beast.gd")
const Plans=preload("res://simulation/templates.gd")
const Sculpt=preload("res://actors/sculpt.gd")
var checks=0
var faults=0
var turn_peak=.0
var adverse=.0
var curvature=.0
var motion_samples=0

func check(ok:bool,label:String):
    checks+=1
    if not ok:
        if faults<8:push_error("Nape "+label)
        faults+=1

func pose_check(r,id:String,normal:bool):
    var b=Beast.new(false)
    b.r=r
    b.g=r.g
    b.browser.fit(r)
    for k in r.joint_count:b.pose.append(Transform3D.IDENTITY)
    b.ground_enabled=false
    # Sample the mesh spacing, after posing. Checking the derivatives of
    # the rest surface alone misses a sharp crease behind a moving jaw.
    var at_rest=[]
    for j in range(-11,4):
        var u=j/68. if j>0 else 1.+j/38.
        var zone="neck" if j<=0 else "head"
        var samples=[]
        for k in 32:
            var a=TAU*k/32.
            samples.append([r.point_on(zone,u,a),r.binding(zone,u,a)])
        at_rest.append(samples)
    var joint=.0
    var bend=.0
    for mode in ["idle","look","chew","call"]:
        b.glance=.73 if mode=="look" else .0
        b.bite=.99 if mode=="chew" else .0
        b.call_amt=.83 if mode=="call" else .0
        b.animate(.691)
        for k in 32:
            var prev=Vector3.ZERO
            var delta=Vector3.ZERO
            for j in at_rest.size():
                var pair=at_rest[j][k]
                var p=b.bound(pair[0],pair[1])
                var ahead=p-prev
                if j>=2:
                    var deg=rad_to_deg(ahead.angle_to(delta))
                    if j==12:joint=maxf(joint,deg)
                    if j>=3:bend=maxf(bend,deg)
                    motion_samples+=1
                prev=p
                delta=ahead
    check(joint<(9. if normal else 20.),id+" head seam in motion "+str(joint))
    check(bend<(54. if normal else 87.),id+" throat fold in motion "+str(bend))
    if normal:turn_peak=maxf(turn_peak,joint)
    else:adverse=maxf(adverse,joint)
    curvature=maxf(curvature,bend)
    b.free()

func measure(g:Dictionary,id:String,report:bool):
    var r=Sculpt.new().rig_only(g,0)
    var peak=.0
    var sum=.0
    var count=0
    var angle_sum=.0
    var min_span=INF
    for k in 36:
        var a=TAU*k/36.
        var q=r.point_on("neck",1.,a)
        var p=r.point_on("head",.0,a)
        check(p.is_finite() and p.distance_to(q)<.0002,id+" collar seal "+str(p.distance_to(q)))
        var step_head=r.point_on("head",.001,a)-p
        var step_neck=q-r.point_on("neck",.999,a)
        var error=step_head.angle_to(step_neck)
        var x=p-r.point_on("neck",1.-1./38.,a)
        var y=r.point_on("head",1./68.,a)-p
        angle_sum+=rad_to_deg(x.angle_to(y))
        peak=maxf(error,peak)
        count+=1
        sum+=error
        check(is_finite(error) and step_head.z>.0 and step_neck.z>.0,id+" forward")
        for j in 12:
            var t=.088+.01*j
            var head=r.skull(t)
            check(head.z>.001 and head.w>.001 and head.is_finite(),id+" head profile")
        var distance=INF
        for j in 33:
            var u=j/32.
            var b=r.point_on("neck",u,a)
            var ring=r.throat_section(u)
            check(ring.x>.001 and ring.w>.001 and ring.is_finite(),id+" positive cross section")
            distance=minf(distance,b.distance_to(q) if j<32 else INF)
            check(b.is_finite(),id+" neck")
        min_span=minf(min_span,distance)
    pose_check(r,id,report)
    if report:print("%-13s tilt %5.1f° / %5.1f° | mesh %4.1f° | %4.1f mm"%[id,rad_to_deg(peak),rad_to_deg(sum/count),angle_sum/count,min_span*1000.])
    return Vector3(rad_to_deg(peak),rad_to_deg(sum/count),angle_sum/count)

func _ready():
    var peak=Vector3.ZERO
    var total=Vector3.ZERO
    var tests=Plans.profiles()+Wild.book.species+["ridgeback"]
    for id in tests:
        var g=Plans.sculpt(id)
        var score=measure(g,id,true)
        peak=peak.max(score)
        total+=score
    print("Nape fold peak ",peak," average ",total/tests.size())
    check(peak.x<1.5 and peak.y<1. and peak.z<6.,"collar angle")
    var extreme=Vector3.ZERO
    var species=["stalker","runner","piper","redwind","scoria","skerry","ridgeback"]
    for id in species:
        var source=Plans.sculpt(id)
        for trial in 8:
            var g=source.duplicate(true)
            for k in ["neck","throat","reachHead","liftHead","head","skullWidth","jaw","dome","bulk","shoulder"]:
                var target=g.form if k in g.form else g
                var limits=Wild.book.limits.get(k)
                if limits:
                    var v=trial%2 if k in ["head","skullWidth","dome","jaw"] else ((trial>>1)%2) if k in ["neck","reachHead"] else trial>>2
                    target[k]=limits[1+v]
            var dims=measure(Plans.Design.clean(g),id+str(trial),false)
            extreme=extreme.max(dims)
    print("Extreme profiles ",extreme)
    check(extreme.x<7.,"short neck continuity")
    print("Posed collar samples ",motion_samples," peak native ",turn_peak," extreme ",adverse," throat ",curvature)
    print("Collar ",checks," checks, ",faults," failures")
    get_tree().quit(1 if faults else 0)

