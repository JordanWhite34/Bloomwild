extends RefCounted

# A single lineage's fastest full run. The clock starts after the countdown.
# Fixed time samples let a replay run at a different frame rate, including
# when the last fraction of a second is shorter than STEP.
const STEP=.08
const RADIUS=2.141
const MAX_SECONDS=57.04
const EPS=.000001
var enabled=true
var path=PackedVector3Array()
var splits=PackedFloat32Array()
var _samples=PackedVector3Array()
var _last=Vector3.ZERO

func available()->bool:
    return path.size()>1 and not splits.is_empty()

func toggle(w)->bool:
    enabled=not enabled
    w.save()
    return enabled

static func position(w)->Vector3:
    var at=w.player.pos
    return Vector3(at.x,maxf(.0,w.b.ground)+w.b.jump,at.y)

func begin(w):
    var r=w.trial
    _last=position(w)
    _samples=PackedVector3Array([_last])
    r.splits=[]
    r.delta=.0
    r.has_delta=false
    r.ghost=path if enabled and available() else PackedVector3Array()
    r.ghost_index=0
    r.ghost_pos=r.ghost[0] if r.ghost else _last

static func interpolate(points:PackedVector3Array,i:int,t:float,finish:float)->Vector3:
    if i>=points.size()-1:return points[-1]
    var end=finish if i==points.size()-2 else (i+1)*STEP
    var weight=clampf((t-i*STEP)/maxf(EPS,end-i*STEP),.0,1.)
    return points[i].lerp(points[i+1],weight)

# Intersect the stride segment with the circular checkpoint. Taking the
# entry time rather than the frame end keeps close finishes and grazing
# dashes fair across frame rates.
static func crossing(start:Vector3,finish:Vector3,gate:Vector2)->float:
    var offset=Vector2(start.x,start.z)-gate
    var c=offset.length_squared()-RADIUS*RADIUS
    if c<=0.:return .0
    var delta=Vector2(finish.x-start.x,finish.z-start.z)
    var b=offset.dot(delta)
    if b>=0.:return -1.
    var a=delta.length_squared()
    if a<=EPS*EPS:return -1.
    var disc=b*b-a*c
    if disc<.0:return -1.
    var t=(-b-sqrt(disc))/a
    return clampf(t,.0,1.) if t<=1.+EPS else -1.

func step(w,dt:float)->bool:
    var r=w.trial
    var now=position(w)
    var start=r.time-dt
    var fraction=crossing(_last,now,w.course[r.gate])
    if fraction>=.0:
        var split=start+fraction*dt
        r.splits.append(split)
        if r.gate<splits.size():
            r.delta=split-splits[r.gate]
            r.has_delta=true
        if r.gate+1==w.course.size():
            now=_last.lerp(now,fraction)
            r.time=split
    var next=_samples.size()*STEP
    # The simulation integrates in steps of at most 28 ms.
    if next<=r.time+EPS and next<MAX_SECONDS:
        var weight=clampf((next-start)/maxf(EPS,r.time-start),.0,1.)
        _samples.append(_last.lerp(now,weight))
    _last=now
    if r.ghost:
        var end=w.p.bestTime
        r.ghost_index=path.size()-1 if r.time>=end else mini(floori(r.time/STEP),path.size()-2)
        r.ghost_pos=interpolate(path,r.ghost_index,r.time,end)
    return fraction>=.0

func abandon():
    _samples.clear()

func finish(w)->bool:
    var r=w.trial
    if w.p.bestTime>0. and w.p.bestTime<=r.time:return false
    w.p.bestTime=r.time
    path=PackedVector3Array()
    splits=PackedFloat32Array()
    if r.splits.size()!=w.course.size() or _samples.is_empty():return true
    if (_samples.size()-1)*STEP<r.time-EPS:_samples.append(_last)
    path=_samples
    splits=PackedFloat32Array(r.splits)
    _samples=PackedVector3Array()
    return true

func pack()->Dictionary:
    var data={"enabled":enabled}
    if available():
        # Store centimetres in a flat array. A full 57-second run takes
        # under 16 KB and contains no engine objects or stringified vectors.
        var xyz=[]
        for point in path:
            xyz.append(roundi(point.x*100.))
            xyz.append(roundi(point.y*100.))
            xyz.append(roundi(point.z*100.))
        data.points=xyz
        data.splits=Array(splits)
    return data

static func finite_number(v)->bool:
    return (v is int or v is float) and is_finite(v)

func restore(w,data):
    # The historical best and any earned mastery survive an absent, obsolete
    # or damaged replay. A ghost is only drawn for a complete verifiable run.
    if not data is Dictionary:return
    enabled=data.get("enabled",true)!=false
    var time=w.p.bestTime
    if time<=0. or time>MAX_SECONDS or "tide" not in w.p.blooms:return
    var gates=data.get("splits")
    var samples=data.get("points")
    if not gates is Array or gates.size()!=w.course.size():return
    if not samples is Array or samples.size()!=3*(ceili((time-EPS)/STEP)+1):return
    var last=.0
    for t in gates:
        if not finite_number(t) or t<=last or t>time+.001:return
        last=t
    if absf(time-last)>.001 or samples.size()<6:return
    var origin=w.sites.tide.pos
    var points=PackedVector3Array()
    for i in range(0,samples.size(),3):
        for j in 3:
            var n=samples[i+j]
            if not finite_number(n) or absf(n)>200000. or n!=round(n):return
        var v=Vector3(samples[i],samples[i+1],samples[i+2])*.01
        var pos=Vector2(v.x,v.z)
        if origin.distance_squared_to(pos)>(.01 if i==0 else 210.*210.):return
        if i>0 and points[-1].distance_squared_to(v)>64.:return
        if v.y<-.01 or v.y>60. or v.y<Wild.floor_at(pos)-.81:return
        points.append(v)
    for i in gates.size():
        var t=gates[i]
        var index=mini(floori(t/STEP),points.size()-2)
        var at=interpolate(points,index,t,time)
        # Interpolation across a tight turn can cut a corner between samples.
        if w.course[i].distance_to(Vector2(at.x,at.z))>4.23:return
    path=points
    splits=PackedFloat32Array(gates)
