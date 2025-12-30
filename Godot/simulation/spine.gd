extends RefCounted

# Normalized anatomical coordinates run from the base of the tail (0) to
# the base of the neck (1). A graft or a paint stroke keeps the same site
# even when the animal grows new vertebrae.
const MIN_COUNT=3
const MAX_COUNT=11
const GAP=.0625
const LIMITS={
    "lift":["Elevation",-.31,.44],
    "width":["Width",.57,1.53],
    "ribHeight":["Depth",.56,1.61]
}

static func finite(value,fall:float)->float:
    return float(value) if (value is int or value is float) and is_finite(value) else fall

static func make(u:float,v:Vector3=Vector3(0,1,1))->Dictionary:
    # Store the clamped single-precision value the rig will sample.
    # This keeps the JSON blueprint stable through a load / save cycle.
    v=v.clamp(Vector3(-.31,.57,.56),Vector3(.44,1.53,1.61))
    return {"station":u,"lift":clampf(v.x,-.31,.44),"width":clampf(v.y,.57,1.53),"ribHeight":clampf(v.z,.56,1.61)}

static func clean(raw)->Array:
    var rows=raw if raw is Array else []
    var n=clampi(rows.size(),MIN_COUNT,MAX_COUNT) if rows.size()>=MIN_COUNT else 5
    var result=[]
    var last=-GAP
    for i in n:
        var r=rows[i] if rows.size()>i and rows[i] is Dictionary else {}
        var u=float(i)/float(n-1)
        if i>0 and i<n-1:u=clampf(finite(r.get("station"),u),last+GAP,1.-GAP*(n-i-1))
        var width=clampf(finite(r.get("width"),1.),.57,1.53)
        # Legacy designs applied the same factor along both axes.
        result.append(make(u,Vector3(finite(r.get("lift"),0.),width,finite(r.get("ribHeight"),width))))
        last=u
    return result

static func span(rows:Array,index:int)->Array:
    if index<=0 or index>=rows.size()-1:
        var u=rows[index].station
        return ["Along spine",u,u]
    return ["Along spine",rows[index-1].station+GAP,rows[index+1].station-GAP]

static func candidate(rows:Array,index:int)->int:
    if rows.size()>=MAX_COUNT:return -1
    var best=-1
    var nearest=INF
    for i in rows.size()-1:
        var gap=rows[i+1].station-rows[i].station
        if gap<2.*GAP:continue
        var metric=absf(float(index-i)-.5)-gap
        if metric<=nearest:
            nearest=metric
            best=i
    return best

var stations:PackedFloat64Array
var ribs:PackedVector3Array
var slopes:PackedVector3Array

func _init(rows:Array):
    if rows.is_empty() or not rows[0].has("station"):rows=clean(rows)
    for node in rows:
        stations.append(node.station)
        ribs.append(Vector3(node.lift,node.width,node.ribHeight))
    var end=ribs.size()-1
    for i in ribs.size():
        var a=maxi(0,i-1)
        var b=mini(i+1,end)
        var slope=(ribs[b]-ribs[a])/(stations[b]-stations[a])
        if i==0 or i==end:slope*=.5
        slopes.append(slope)

func at(u:float)->Vector3:
    if u<=0:return ribs[0]
    if u>=1:return ribs[-1]
    var i=1
    while u>stations[i]:i+=1
    var dt=stations[i]-stations[i-1]
    var k=(u-stations[i-1])/dt
    # Cubic Hermite. This reduces to the old Catmull-Rom curve when
    # the spacing is uniform, and is C1 after a joint moves along Z.
    var v=ribs[i-1].lerp(ribs[i],k*k*(3.-2.*k))
    v+=(slopes[i-1]*(1.-k)-slopes[i]*k)*(k*(1.-k)*dt)
    return v.clamp(Vector3(-.41,.46,.45),Vector3(.55,1.67,1.75))
