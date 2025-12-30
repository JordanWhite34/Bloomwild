extends RefCounted
# A row is a temporary layout tool. Its output is a list of ordinary
# parts, with no special state to save, mirror, export or animate.
const Store=preload("res://simulation/crafted.gd")
const D=Store.D
const Parts=Store.Parts
const Shape=preload("res://actors/physique.gd")
const STYLES=["Crest","Fan","Ring"]
# The four sections share consecutive rings on the same neutral loft.
# U increases from the distal tail to the end of the snout. The four
# numbers describe ring order only, never distance along the mesh.
const AXIS=["tail","body","neck","head"]
const STEPS=96
const LO=.017
const HI=.983
var before:Dictionary
var draft:Dictionary
var index=-1
var bundle=[]
var rig
var root={}
var zone=""
var end_zone=""
var base=Vector2.ZERO
var tip=Vector2.ZERO
var amount=5
var capacity=0
var taper=.58
var lean=.0
var timing=.0
var style=""
var fixed=true
var mirrored=false
var mounts={}
var surface_data={}
var total=.0
var closest=.0
var centered=0
var chain=[]
var samples=PackedVector3Array()
var cumulative=PackedFloat32Array()

func reset():
    rig=null
    before={}
    draft={}
    bundle=[]
    chain=[]
    root={}
    mounts={}
    surface_data={}
    index=-1

func setup(model:Dictionary,selected:int)->bool:
    reset()
    if selected<0 or selected>=model.decorations.size():return false
    index=selected
    before=model.duplicate(true)
    bundle=Store.pack(before.decorations,index)
    root=before.decorations[index]
    capacity=1+floori(float(D.MAX_DETAILS-before.decorations.size())/bundle.size())
    if capacity<2:return false
    rig=Shape.new(before)
    zone=root.zone
    base=Vector2(root.u,root.angle)
    mirrored=root.mirrored
    fixed=true
    preset(STYLES[0])
    return true

func paired()->bool:
    return zone.begins_with("foot") or zone.begins_with("leg")

# The trunk and tail may carry sculpted shields. Retain the actual
# triangle under the ornament instead of burying it under that shell.
# Build the two acceleration structures once from the full resolution
# neutral mesh. Rest poses and triangle numbering are shared across LODs.
func surfaces(source:Dictionary):
    if not source or not source.has("data"):return
    surface_data=source.data
    var ids=surface_data.indices
    for span in source.surfaces:
        var part=span.get("organ",{})
        if not part or not part.key in ["shield_carapace","shield_caudal"]:continue
        var section="tail" if part.surface=="tailshield" else "body"
        var points=PackedVector3Array()
        points.resize(span.triangles)
        for j in span.triangles:points[j]=surface_data.verts[ids[span.first+j]]
        var collider=TriangleMesh.new()
        collider.create_from_faces(points)
        mounts[section]=[collider,span.first,part,points]
    if mounts.has(zone) or (zone!=end_zone and mounts):grow()

func shield(item:Dictionary):
    if not mounts.has(item.zone) or absf(item.angle)>1.323:return
    var station=rig.mount(item.zone,item.u,item.angle)
    var cast=mounts[item.zone]
    var n=station.basis.y
    var impact=cast[0].intersect_ray(station.origin+n*1.19,-n)
    if not impact or (impact.position-station.origin).dot(n)<-.009:return
    var i=impact.face_index*3
    var faces=cast[3]
    var mix=Geometry3D.get_triangle_barycentric_coords(impact.position,faces[i],faces[i+1],faces[i+2])
    if not mix.is_finite() or mix.length_squared()>1.011:return
    var at=Store.Graft.native_hit(cast[2],-1,cast[1]+i,surface_data,mix,rig)
    if at.get("site"):item.site=at.site

func preset(key:String):
    if key=="Spine" and not zone in AXIS:return
    style=key
    end_zone=zone
    var way=1. if base.x<.5 else -1.
    var side=1. if base.y>=.0 else -1.
    var more=.0
    var span=.0
    var bend=.0
    var phase=.0
    var n=5
    match key:
        "Spine":
            # Start at the selected socket and work towards the far
            # end. Stay off the nose and away from the very tip.
            var forward=zone=="tail" or (zone=="body" and base.x<.246)
            end_zone="neck" if forward else "tail"
            span=(.79 if forward else .184)-base.x
            n=9
            taper=.34
            bend=.3 if forward else -.3
            if root.type in Parts.LIVE or root.type in ["flippers","web"]:phase=PI
        "Fan":
            n=4
            span=.273*way
            more=side*.89
            if absf(base.y)>.67*PI:more*=-1.
            bend=.64*way
            taper=.702
        "Ring":
            n=7 if not mirrored or paired() else 4
            span=.0
            more=TAU*(1.-1./n)*side
            if mirrored and not paired():
                more=side*((PI-.183-absf(base.y)) if absf(base.y)<PI*.5 else (.183-absf(base.y)))
            taper=1.
        _:
            n=3 if root.type in Parts.MOVING_LIMBS else 5
            span=.699*way
            taper=.86 if root.type in Parts.MOVING_LIMBS else .564
            if root.type in Parts.LIVE or root.type in ["flippers","web"]:phase=PI
    amount=mini(n,capacity)
    tip=Vector2(clampf(base.x+span,LO,HI),more)
    timing=phase
    lean=bend
    if key=="Ring" and (not mirrored or paired()):tip.y=TAU*(1.-1./amount)*side
    if key=="Ring":
        # Some heads end in a beak socket the width of a pin. Fan the
        # path toward a broader ring on the skull if needed for room.
        measure()
        if total<.074:tip.x=lerpf(base.x,.414,.619)
    grow()

func set_parameter(k:String,v:float):
    match k:
        "count":
            amount=clampi(roundi(v),2,capacity)
            if style=="Ring" and (not mirrored or paired()):tip.y=TAU*(1.-1./amount)*signf(tip.y)
        "length":tip.x=clampf(v,LO,HI);style=""
        "sweep":tip.y=clampf(deg_to_rad(v),-TAU+.02,TAU-.02);style=""
        "size":taper=clampf(v,.16,1.93)
        "lean":lean=clampf(deg_to_rad(v),-1.396,1.396)
        "timing":timing=clampf(deg_to_rad(v),-TAU,TAU)
        _:return
    grow()

func value(key:String)->float:
    match key:
        "count":return amount
        "length":return tip.x
        "sweep":return rad_to_deg(tip.y)
        "size":return taper
        "lean":return rad_to_deg(lean)
        "timing":return rad_to_deg(timing)
    return .0

func move_end(where:Dictionary,start:bool)->bool:
    if not where or not where.get("zone","") in Parts.anatomy_zones(before):return false
    var new_piece=where.zone!=zone
    var connected=where.zone in AXIS and zone in AXIS
    if new_piece and not start and not connected:return false
    if start:
        var end_angle=base.y+tip.y
        var dist=tip.x-base.x
        zone=where.zone
        base=Vector2(clampf(where.u,LO,HI),where.angle)
        if new_piece and not connected:
            end_zone=zone
            tip.x=clampf(base.x+(1. if base.x<.5 else -1.)*absf(dist),LO,HI)
        else:
            var sweep=wrapf(end_angle-base.y,-PI,PI)
            if absf(sweep-tip.y)>PI:sweep+=TAU*(1. if tip.y>0. else -1.)
            tip.y=clampf(sweep,-TAU+.02,TAU-.02)
        fixed=false
    else:
        end_zone=where.zone
        tip.x=clampf(where.u,LO,HI)
        tip.y=angle_difference(base.y,where.angle)
    style=""
    grow()
    return true

func axis_u(t:float)->float:
    return lerpf(AXIS.find(zone)+base.x,AXIS.find(end_zone)+tip.x,t)

func region(t:float)->String:
    if zone==end_zone:return zone
    return AXIS[clampi(floori(axis_u(t)),0,AXIS.size()-1)]

func point(t:float)->Vector2:
    var u=lerpf(base.x,tip.x,t)
    if end_zone!=zone:
        var along=axis_u(t)
        # Keep each socket inside its editable region at a shared seam.
        u=clampf(along-floorf(along),.001,.999)
    return Vector2(u,wrapf(base.y+t*tip.y,-PI,PI))

func skin(t:float)->Vector3:
    var here=point(t)
    return rig.point_on(region(t),here.x,here.y)

func measure():
    # Sample the animal's actual neutral surface. A fixed step in spinal
    # coordinates would crowd the straight parts and leave gaps on hills.
    samples.resize(STEPS+1)
    cumulative.resize(STEPS+1)
    total=.0
    for i in STEPS+1:
        samples[i]=skin(float(i)/STEPS)
        if i>0:total+=samples[i].distance_to(samples[i-1])
        cumulative[i]=total

func parameter(distance_ratio:float)->float:
    if distance_ratio<=.0:return .0
    if distance_ratio>=1.:return 1.
    var target=total*distance_ratio
    var i=clampi(cumulative.bsearch(target),1,STEPS)
    return (i-1+clampf((target-cumulative[i-1])/maxf(.000001,cumulative[i]-cumulative[i-1]),.0,1.))/STEPS

func symmetry(item:Dictionary,mark:Vector3):
    item.mirrored=mirrored
    if not mirrored or paired():return
    if item.get("site",{}).get("parent",-1)>=0:return
    # The dorsal and ventral seams coincide with their own reflection.
    # Only use one real socket there. A leg always has a separate mate.
    if absf(sin(item.angle))<.014 and absf(mark.x)<.006:
        centered+=1
        item.mirrored=false

func grow():
    measure()
    centered=0
    draft=before.duplicate(true)
    var decor=draft.decorations
    var seed=decor[index]
    if not fixed:
        seed.erase("site")
        seed.zone=zone
        seed.u=base.x
        seed.angle=base.y
        shield(seed)
    symmetry(seed,samples[0])
    chain=[index]
    closest=INF
    if total<.00001:
        closest=.0
        return
    # Scale intervals by the mean size of the two neighbours. Shrinking
    # the tips draws them closer together like the last scales on a tail.
    var visited=PackedVector3Array([samples[0]])
    var reflect=mirrored and not paired()
    for i in range(1,amount):
        var portion=float(i)/(amount-1)
        var spacing=(2.*portion+(taper-1.)*portion*portion)/(1.+taper)
        var t=parameter(spacing)
        var next_point=skin(t)
        var mirror=Vector3(-next_point.x,next_point.y,next_point.z)
        for prior in visited:
            closest=minf(closest,prior.distance_to(next_point))
            if reflect:closest=minf(closest,prior.distance_to(mirror))
        visited.append(next_point)
        var station=point(t)
        var group=Store.placement(draft,bundle,{"zone":region(t),"u":station.x,"angle":station.y})
        if group.is_empty():
            draft={}
            return
        var scale=lerpf(1.,taper,portion)
        shield(group[0])
        symmetry(group[0],next_point)
        group[0].tilt=clampf(root.tilt+portion*lean,-1.414,1.414)
        for part in group:
            part.size=clampf(part.size*scale,D.CONTROLS.size[1],D.CONTROLS.size[2])
            if timing!=.0:part.phase=wrapf(part.phase+timing*portion,-PI,PI)
        chain.append(decor.size())
        decor.append_array(group)
    Parts.Joints.repair(draft)

func ready()->bool:
    return not draft.is_empty() and chain.size()==amount and closest>.0005 and draft.decorations.size()<=D.MAX_DETAILS

func keep(w)->bool:
    if not ready() or not before.recursive_equal(w.draft,32):return false
    w.start()
    w.draft.decorations=draft.decorations.duplicate(true)
    w.picked=index
    w.commit()
    return true

