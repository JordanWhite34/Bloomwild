extends RefCounted
# Quadratic distance to the centerlines exported from the terrain study.
# The same knots drive the surface markings, sound field and wet feet.
# Shared and immutable. Loading a lineage never rebuilds the channel index.
const FIELD="res://art/streams/catchments.json"
const CASCADES="res://art/spindrift/course.json"
const CELL=4.
const OFFSETS=preload("res://simulation/continent.gd").RIVERS
static var runs:Array=[]
static var falls:Array=[]
static var waterways:Array=[]
static var buckets:Dictionary={}
static var atlas:PackedByteArray

# Model and relief blocks stay in their original metre coordinates. Only
# horizontal translation is allowed so the lips still drain to sea level.
static func offset(id:String)->Vector2:
    return Vector2(OFFSETS.get(id,Vector2.ZERO))

static func setup():
    if runs:return
    var raw=JSON.parse_string(FileAccess.get_file_as_string(FIELD))
    if not raw is Array:
        push_error("Missing headwaters")
        return
    runs=raw
    var relief=JSON.parse_string(FileAccess.get_file_as_string(CASCADES))
    if relief is Array:
        falls=relief
        for reach in falls:
            reach.lookout=Vector2(reach.lookout[0],reach.lookout[1])
    else:push_error("Missing the two mountain routes")
    # The high falls are already in world metres. Their channels wet the
    # ground and paws like all the other runs. They have separate 3D sound,
    # distant LODs and local map marks so leave the original run IDs intact.
    waterways=runs+falls
    for run in waterways:
        run.shift=offset(run.id)
        run.path=PackedVector2Array()
        run.radii=PackedFloat32Array()
        run.steepness=PackedFloat32Array()
        var bounds=Rect2()
        for q in run.course:
            q[0]+=run.shift.x
            q[1]+=run.shift.y
            var p=Vector2(q[0],q[1])
            if run.path.is_empty():bounds=Rect2(p,Vector2.ZERO)
            else:bounds=bounds.expand(p)
            run.path.append(p)
            run.radii.append(q[2])
            run.steepness.append(q[3])
            var gap=Vector2.ONE*(q[2]+2.18)
            var a=Vector2i(((p-gap)/CELL).floor())
            var b=Vector2i(((p+gap)/CELL).floor())
            var item=Vector4(p.x,p.y,q[2],q[4])
            for x in range(a.x,b.x+1):
                for z in range(a.y,b.y+1):
                    var key=Vector2i(x,z)
                    if key not in buckets:buckets[key]=PackedVector4Array()
                    buckets[key].append(item)
        run.bounds=bounds.grow(6.61 if run.zone in ["valley","cataract"] else 4.41)

static func margin(p:Vector2)->float:
    # Approximate signed distance within two metres, large values outside.
    # Each sample covers an arc of at most 32 cm. Blend the narrowest
    # channel by six centimetres to bridge the sub-sample scallops.
    if not runs:setup()
    var cell=Vector2i((p/CELL).floor())
    if cell not in buckets:return INF
    var best=INF
    for q in buckets[cell]:
        var h=p.distance_to(Vector2(q.x,q.y))-q.z
        if h<best:best=h
    return best-.031

static func wet(p:Vector2)->bool:
    return margin(p)<.0

static func waterline(p:Vector2)->float:
    if not runs:setup()
    var cell=Vector2i((p/CELL).floor())
    if cell not in buckets:return -INF
    var best=INF
    var height=-INF
    for q in buckets[cell]:
        var d=p.distance_squared_to(Vector2(q.x,q.y))
        if d<best and d<q.z*q.z:
            best=d
            height=q.w
    return height

static func splash_height(p:Vector2,base:float)->float:
    # Emit at the actual free surface, even when the paw is 60 cm down.
    # Waterfalls do not fling particles from the curved sheet overhead.
    return maxf(base,minf(.684,waterline(p)-Wild.floor_at(p)+.071))

static func ambience(p:Vector2)->float:
    if not runs:setup()
    var volume=.0
    for run in runs:
        if not run.bounds.grow(15.).has_point(p):continue
        for k in range(0,run.path.size(),4):
            var d=p.distance_to(run.path[k])
            var bank=run.radii[k]
            var vigor=smoothstep(.14,1.51,run.steepness[k])
            var level=(1.-smoothstep(bank,5.34+10.47*vigor+bank,d))*(.57+.43*vigor)
            volume=maxf(volume,level)
    return volume

static func banks()->PackedByteArray:
    if not atlas:
        atlas=banks_for(Wild.colors,Vector2(-Wild.HALF,-Wild.Z0),Vector2i(Wild.N,Wild.N),Wild.SPAN/(Wild.N-1.))
    return atlas

# Origin is the first height sample's world XZ position. Both relief and
# density increase towards +Z across successive rows. A grid without
# streams is returned as-is. Never clamp off-grid rivers onto a tile edge.
static func banks_for(source:PackedByteArray,origin:Vector2,size:Vector2i,spacing=.5)->PackedByteArray:
    if not runs:setup()
    var painted=PackedByteArray()
    var area=Rect2(origin,Vector2(size-Vector2i.ONE)*spacing)
    var marked={}
    for run in waterways:
        if not area.intersects(run.bounds,true):continue
        var corner=(run.bounds.position-origin)/spacing
        var end=(run.bounds.end-origin)/spacing
        for z in range(maxi(0,floori(corner.y)),mini(size.y,ceili(end.y)+1)):
            for x in range(maxi(0,floori(corner.x)),mini(size.x,ceili(end.x)+1)):
                var id=(z*size.x+x)*4
                if id in marked:continue
                var d=margin(origin+Vector2(x,z)*spacing)
                if d>1.64:continue
                if not painted:painted=source.duplicate()
                marked[id]=true
                var mask=1.-smoothstep(-.14,1.64,d)
                var growth=smoothstep(.47,1.41,d) if run.zone=="cataract" else smoothstep(.12,.81,d)
                for j in 3:
                    painted[id+j]=roundi(lerpf(source[id+j],61.+3.*j,.756*mask))
                painted[id+3]=roundi(source[id+3]*growth)
    return painted if painted else source

static func site(p:Vector2,padding=.0)->Dictionary:
    if not runs:setup()
    if margin(p)>padding:return {}
    for run in waterways:
        if not run.bounds.has_point(p):continue
        for i in run.path.size():
            if p.distance_to(run.path[i])<=run.radii[i]+padding+.03:
                var kind="River" if run.zone=="valley" else "Brook" if run.zone=="vale" else "Falls"
                return {"pos":p,"title":run.title,"icon":"pin","type":kind,"color":Color("8dcfc8")}
    return {}

static func bankside(garden):
    if not runs:setup()
    var rng=RandomNumberGenerator.new()
    rng.seed=94605
    for run in waterways:
        # Remove only plants that would rise through fast water. Neither
        # the interactive fruit nor the collision trees are touched.
        var a=Vector2i((run.bounds.position*.1).floor())
        var b=Vector2i((run.bounds.end*.1).floor())
        for x in range(a.x,b.x+1):
            for z in range(a.y,b.y+1):
                var cell=Vector2i(x,z)
                if cell not in garden.cell_map:continue
                var kept=[]
                for instance in garden.cell_map[cell]:
                    if margin(Wild.pos(instance[1].origin))>.24:kept.append(instance)
                garden.cell_map[cell]=kept
        if run.zone=="cataract":continue
        for i in range(2,run.path.size()-1,3):
            var p=run.path[i]
            var normal=(run.path[i+1]-run.path[i-1]).normalized().orthogonal()
            var fen=run.zone in ["fen","vale"]
            var glen=run.zone=="valley"
            var shade=run.zone=="gorge"
            var exposed=run.zone=="basalt"
            var heath=run.zone=="highland"
            if rng.randf()>(.26 if exposed else .49 if heath else .76):continue
            var direction=normal*(-1. if rng.randf()<.5 else 1.)
            var side=direction.orthogonal()
            var bank=p+direction*(run.radii[i]+rng.randf_range(.482,1.323))
            var key="sedge" if fen else "fern" if shade else "stonecrop" if exposed or heath else "prairie"
            if rng.randf()<.31:key="saltwort" if fen else "stonecrop" if shade else "sedge"
            if glen:key="stonecrop" if rng.randf()<.4 else "sedge" if rng.randf()<.31 else "prairie"
            for j in rng.randi_range(2,5):
                var at=bank+side*rng.randf_range(-.59,.44)+direction*rng.randf_range(-.26,.567)
                var stem=key
                if j>1 and rng.randf()<.543:stem="stonecrop" if not shade else "broadleaf"
                if glen and &"oats" in garden.shrubs:
                    stem="sorrel" if j>2 else "heath" if rng.randf()<.33 else "oats"
                if stem not in garden.shrubs or margin(at)<.227:continue
                var h=Wild.soil(at)
                if h<-.042 or not at.is_equal_approx(Wild.resolve(at,.131,h)):continue
                var k=rng.randf_range(.281,.78)*(.761 if exposed or heath else 1.)
                if stem in ["stonecrop","prairie"]:k*=1.283
                garden.herb_position(stem,Vector3(at.x,h-.013,at.y),k,rng.randf()*TAU)

