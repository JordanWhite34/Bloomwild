extends Node3D
# A small population follows the same patch of flowers as the garden.
# Positions and feeding surfaces come from the placed Blender meshes.
const Sim=preload("res://simulation/simulation.gd")
const Climate=preload("res://world/climate.gd")
const Garden=preload("res://world/foliage.gd")
const Lens=preload("res://world/lens.gd")
const MATERIAL=preload("res://shaders/pollinator.gdshader")
const SPECIMENS=["copper","copper_field","comet","comet_field"]
const TIP=Vector3(.0,-.10639908,.1514348)
const CAPS=22
# The seed discs in botany.py and the anthers in guilds.py have a distinct
# surface value in the final channel. Do not treat leaves as feeding spots.
const CENTERS={"aster":.23,"buttercup":.23,"iris":.23,"daisy":.23,"sunwheel":.23,
    "anemone":.23,"lotus":.311,"cradle":-.211,"coalblossom":-.093}
# The densest part of a neighbouring frond or rosette obstructs a landing.
const COVER={"fern":.382,"broadleaf":.503,"pepper":.404,"curls":.496,"cascade":.439,
    "moonbell":.432,"rock":.469,"sedge":.361,"sapling":.327}

enum {HOVER,DRINK,PERCH,TRAVEL,FLUSH,VISIT}

class Blossom:
    var key:Vector2i
    var type:String
    var plant:Transform3D
    var local:Vector3
    var axis:Vector3
    var pos:Vector3
    var flex:float
    var radius:float
    var merit:float
    var order:float

class Moth:
    var comet:bool
    var seed:float
    var size:float
    var flower:Blossom
    var state:int
    var age:float
    var duration:float
    var pos:Vector3
    var basis:Basis
    var phase:float
    var drive:float
    var reach:float
    var yaw:float
    var start:Vector3
    var start_basis:Basis
    var start_drive:float
    var start_reach:float
    var lift:Vector3
    var alert=.0
    var distance:float

var w:Sim
var sky:Climate
var eye:Lens
var garden:Garden
var rng=RandomNumberGenerator.new()
var anchors={}
var patches={}
var canopy={}
var flowers:Array[Blossom]=[]
var moths:Array[Moth]=[]
var framed:Array[Moth]=[]
var closest:Array[Moth]=[]
var occupied={}
var batches:Array[MultiMeshInstance3D]=[]
var faces=PackedInt32Array()
var counts=PackedInt32Array([0,0,0,0])
var bounds:Array[AABB]=[AABB(),AABB(),AABB(),AABB()]
var rendered=0
var triangles=0
var scope=.0
var capacity=0
var close=.0
var close_cap=0
var observed=Vector2.INF
var age=.0
var near_body:Vector3
var wake:Vector3
var span=.0

func setup(world:Sim,weather:Climate,camera:Lens,plants:Garden):
    name="Orchard hawkmoths"
    w=world
    sky=weather
    eye=camera
    garden=plants
    rng.seed=681417
    for kind in CENTERS:
        var data=Wild.vertex_data("botany","flora_"+kind)
        var pollen=[]
        var root=Vector3.ZERO
        for i in data.count:
            var channel:Vector4=plants.surface_channel(data,i)
            if absf(channel.w-CENTERS[kind])>.0001:continue
            if absf(channel.z-12.)<.0001:root=data.xyz[i]
            if absf(channel.z-12.999)>.0001:continue
            var tip:Vector3=data.xyz[i]
            pollen.append([tip,(tip-root).normalized(),channel.x])
        if pollen:anchors[kind]=pollen
    for i in SPECIMENS.size():
        var data=Wild.mesh_data("pollinators",SPECIMENS[i])
        var a=[]
        a.resize(Mesh.ARRAY_MAX)
        a[Mesh.ARRAY_VERTEX]=data.xyz
        a[Mesh.ARRAY_NORMAL]=data.norm
        a[Mesh.ARRAY_INDEX]=data.indices
        var dye=PackedColorArray()
        var uv=PackedVector2Array()
        var tissue=PackedVector2Array()
        for j in data.count:
            var c:Vector3=data.fixed[j]
            var tags:Vector4=data.joints[j]
            dye.append(Color(c.x,c.y,c.z))
            uv.append(Vector2(tags.x,tags.y))
            tissue.append(Vector2(tags.z,tags.w))
        a[Mesh.ARRAY_COLOR]=dye
        a[Mesh.ARRAY_TEX_UV]=uv
        a[Mesh.ARRAY_TEX_UV2]=tissue
        var mesh=ArrayMesh.new()
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
        faces.append(data.indices.size()/3)
        var m=MultiMesh.new()
        m.transform_format=MultiMesh.TRANSFORM_3D
        m.use_custom_data=true
        m.mesh=mesh
        m.instance_count=CAPS
        m.visible_instance_count=0
        var mat=ShaderMaterial.new()
        mat.shader=MATERIAL
        mat.set_shader_parameter("comet",i>=2)
        mat.set_shader_parameter("detailed",i%2==0)
        mat.set_shader_parameter("grain",Wild.noise_map())
        var batch=MultiMeshInstance3D.new()
        batch.multimesh=m
        batch.name=SPECIMENS[i].capitalize()
        batch.material_override=mat
        batch.visible=false
        add_child(batch)
        batches.append(batch)
    quality()

func quality():
    capacity=CAPS if sky.high_quality else 16 if sky.advanced else 10
    close=4.21 if sky.high_quality else 3.42 if sky.advanced else 2.51
    close_cap=3 if sky.high_quality else 2 if sky.advanced else 1
    scope=garden.range_small*.706
    observed=Vector2.INF
    for i in batches.size():
        batches[i].cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if sky.high_quality and i%2==0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# Mirror breeze.gdshaderinc and botany.gdshader at each anther.
# The roots keep their individual tilt and yaw in the shared gust.
func pollen(f:Blossom)->Vector3:
    var p=f.pos
    var t=sky.air_phase
    var flow=sky.air
    var a=sin(.484*p.x+.1255*p.z-50.*t)
    var b=sin(.041*p.x+.631*p.z-64.*t+1.27)
    var ripple=cos(.713*p.x+.862*p.z-133.*t+.731*p.y)
    var wave=.781+.652*lerpf(a,b,flow.w)+.233*ripple
    var lean=f.plant.basis.transposed()*Vector3(flow.x,-.093*wave,flow.y)
    var q=f.local
    var pressed=(1.-smoothstep(.14,1.471,Wild.pos(p).distance_to(w.player.pos)))*(1.-smoothstep(.73,1.71,absf(p.y-w.b.y)))
    var d=Wild.pos(f.plant.origin).distance_to(garden.observation)
    q*=1.-smoothstep(f.radius*.74,f.radius,d)
    q.y*=1.-.671*pressed
    return f.plant*(q+lean*(wave*f.flex*flow.z/maxf(f.plant.basis.x.length(),.0001)))

# Cache nearby cells only. Regional planting is fixed once the island
# loads, so a moving observer need not scan thousands of stems every step.
func shade(cell:Vector2i)->PackedVector4Array:
    if cell in canopy:return canopy[cell]
    var result=PackedVector4Array()
    for entry in garden.cell_map.get(cell,[]):
        var kind=entry[0]
        if not COVER.has(kind):continue
        var plant:Transform3D=entry[1]
        var row=garden.shrubs[kind]
        var at=plant*row.center
        var r=row.radius*plant.basis.y.length()*COVER[kind]
        result.append(Vector4(at.x,at.y,at.z,r*r))
    canopy[cell]=result
    return result

func locations(cell:Vector2i)->Array:
    if cell in patches:return patches[cell]
    var cover=PackedVector4Array()
    var base=Vector2(cell)*10.
    for x in range(cell.x-1,cell.x+2):
        for z in range(cell.y-1,cell.y+2):
            for p in shade(Vector2i(x,z)):
                if p.x<base.x-2. or p.x>base.x+12. or p.z<base.y-2. or p.z>base.y+12.:continue
                cover.append(p)
    var best={}
    # One prominent head per two metres. Use the actual placed plants,
    # so a fen conversion to sedge cannot leave an orphaned visitor.
    for entry in garden.cell_map[cell]:
        var kind=entry[0]
        if not anchors.has(kind):continue
        var plant:Transform3D=entry[1]
        var height=plant.basis.y.length()
        if height<(.338 if kind in ["sunwheel","cradle"] else .482):continue
        var flat=Wild.pos(plant.origin)
        var id=Vector2i((flat*1000.).round())
        var patch=Vector2i((flat*.5).floor())
        var profile=anchors[kind]
        var point=profile[posmod(hash(id),profile.size())]
        var normal=(plant.basis*point[1]).normalized()
        var bloom=plant*point[0]
        var merit=(bloom.y-plant.origin.y)*.84+height*.42+.119*normal.y
        if patch in best and best[patch].merit>=merit:continue
        var ground=Wild.pos(bloom)
        if bloom.y<Wild.soil(ground)+.163 and kind!="lotus":continue
        var buried=false
        for p in cover:
            if bloom.distance_squared_to(Vector3(p.x,p.y,p.z))<p.w:
                buried=true
                break
        if buried:continue
        # Allow the wings and feeding approach to clear flared roots too.
        if Wild.resolve(ground,.49,bloom.y).distance_squared_to(ground)>.0004:continue
        var f=Blossom.new()
        f.key=id
        f.type=kind
        f.plant=plant
        f.local=point[0]
        f.pos=bloom
        f.axis=normal
        f.flex=point[2]
        f.merit=merit
        best[patch]=f
    patches[cell]=best.values()
    return patches[cell]

func gather(center:Vector2):
    observed=center
    var cell=Vector2i((center*.1).floor())
    for cache in [patches,canopy]:
        for key in cache.keys():
            if (key-cell).length_squared()>25:cache.erase(key)
    var low=Vector2i(((center-Vector2.ONE*scope)*.1).floor())
    var high=Vector2i(((center+Vector2.ONE*scope)*.1).floor())
    flowers.clear()
    var live={}
    for x in range(low.x,high.x+1):
        for z in range(low.y,high.y+1):
            var key=Vector2i(x,z)
            if not garden.cell_map.has(key):continue
            var base=Vector2(key)*10.
            if center.distance_squared_to(center.clamp(base,base+Vector2(10.,10.)))>scope*scope:continue
            for f:Blossom in locations(key):
                var d=Wild.pos(f.plant.origin).distance_squared_to(center)
                if d>scope*scope:continue
                f.order=d+.003*posmod(hash(f.key),4093)-f.merit*6.
                f.radius=garden.range_small if garden.shrubs[f.type].small else garden.range_plants
                live[f.key]=true
                flowers.append(f)
    flowers.sort_custom(func(a,b):return a.order<b.order)
    for i in range(moths.size()-1,-1,-1):
        var m=moths[i]
        # A photographer can carry the garden's centre far from the light.
        # The visitor in the frame stays until the simulation resumes.
        if eye.photo and m==guest:continue
        if moths.size()>capacity or not live.has(m.flower.key):
            occupied.erase(m.flower.key)
            moths.remove_at(i)
    # Keep one in every three feeding sites free. Otherwise a scattered
    # bank can become completely occupied and no insect can travel.
    var residents=mini(capacity,maxi(2,ceili(flowers.size()*.643)))
    for f in flowers:
        if moths.size()>=residents:break
        if occupied.has(f.key) or Wild.pos(f.pos).distance_squared_to(w.player.pos)<2.74:continue
        var crowded=false
        for m in moths:
            if m.flower.pos.distance_squared_to(f.pos)<.813:
                crowded=true
                break
        if not crowded:spawn(f)

func active(m:Moth)->bool:
    var blue=sky.night+.901*sky.dusk
    if sky.rain>.316+m.seed*.284:return false
    return blue>.169+.314*m.seed if m.comet else blue<.614+.224*m.seed

func spawn(f:Blossom):
    var m=Moth.new()
    m.flower=f
    occupied[f.key]=true
    m.seed=rng.randf()
    m.comet=bool(hash(f.key)&1)
    if moths.size()>=2 and moths[-1].comet==m.comet and moths[-2].comet==m.comet:
        m.comet=not m.comet
    m.size=rng.randf_range(1.113,1.397)
    m.yaw=rng.randf_range(-PI,PI)
    m.phase=rng.randf_range(.0,TAU)
    m.basis=Basis(Vector3.UP,m.yaw)
    m.pos=f.pos+Vector3.UP*.374
    var awake=active(m)
    change(m,DRINK if awake else PERCH,1.42+m.seed)
    m.age=.621
    pose(m)
    if awake and m.seed<.47:
        change(m,HOVER,1.+1.68*m.seed)
        m.age=.457+.443*m.phase/TAU
        pose(m)
    moths.append(m)

func change(m:Moth,state:int,duration:float):
    m.state=state
    m.age=.0
    m.duration=duration
    m.start=m.pos
    m.start_basis=m.basis
    m.start_drive=m.drive
    m.start_reach=m.reach

func depart(m:Moth,away:Vector3):
    var fleeing=away.length_squared()>.001
    var best=-INF
    var next=m.flower
    for f in flowers:
        if occupied.has(f.key):continue
        var d=f.pos-m.pos
        var span2=d.length_squared()
        if span2<1.06 or span2>(29. if fleeing else 18.):continue
        if Wild.pos(f.pos).distance_squared_to(w.player.pos)<4.84:continue
        var score=f.merit+rng.randf()*1.632-absf(span2-7.)*.094+away.dot(d)*.817
        if score<best:continue
        var mid=m.pos.lerp(f.pos,.5)+Vector3.UP*.938
        if Wild.soil(Wild.pos(mid))>mid.y-.1:continue
        if Wild.resolve(Wild.pos(mid),.396,mid.y).distance_squared_to(Wild.pos(mid))>.0004:continue
        best=score
        next=f
    occupied.erase(m.flower.key)
    m.flower=next
    occupied[next.key]=true
    var delta=next.pos-m.pos
    m.yaw=atan2(delta.x,delta.z)+rng.randf_range(-.792,.792)
    var side=delta.cross(Vector3.UP).normalized()*rng.randf_range(-.714,.714)
    m.lift=Vector3.UP*rng.randf_range(.931,1.694)+side+away*.774
    if Wild.settings.reduce_motion:m.lift*=.692
    var duration=.36+delta.length()/(4.2 if fleeing else 1.89)
    change(m,FLUSH if fleeing else TRAVEL,duration)
    if fleeing:m.alert=1.716

# Jewel comets keep their own flower while investigating a moving tip.
# No duplicate moths are spawned, even for a chain of mirrored lures.
var beacon
var guest:Moth
var curiosity=.0
var wait_out=.0
var next_visit=.0
var trail=Vector3.INF
var outbound=Vector3.ZERO

func look_for_light(dt:float):
    wait_out=maxf(.0,wait_out-dt)
    next_visit-=dt
    if guest and not guest in moths:guest=null
    if guest:
        var withdraw=not beacon or not beacon.invitation or not active(guest) or guest.age>guest.duration
        if not withdraw:
            var here=beacon.focus
            withdraw=here.distance_to(trail)>.497
            if not withdraw:trail=here
        if withdraw:
            var flee=guest.pos-near_body
            depart(guest,Vector3(flee.x,.047,flee.z).normalized())
            guest=null
            wait_out=4.336
        return
    if not beacon or not beacon.invitation or wait_out>.0 or next_visit>.0:return
    next_visit=.327
    var best=INF
    var aim=beacon.focus+beacon.axis*(beacon.radius+.313)+Vector3.UP*.189
    for m in moths:
        if not m.comet or not active(m) or m.alert>.0:continue
        var gap=m.pos.distance_squared_to(aim)
        if gap>=best or gap>156.25 or gap<.009:continue
        var mid=m.pos.lerp(aim,.5)
        mid.y=maxf(m.pos.y,aim.y)+.817
        mid+=beacon.axis*.52
        if not beacon.clear_path(m.pos,mid) or not beacon.clear_path(mid,aim):continue
        best=gap
        guest=m
    if guest:
        trail=beacon.focus
        var distance=sqrt(best)
        curiosity=.796+distance/3.66
        outbound=beacon.axis
        change(guest,VISIT,curiosity+4.677+1.462*guest.seed)

func approach_light(m:Moth):
    var u=clampf(m.age/curiosity,.0,1.)
    var blend=u*u*(3.-2.*u)
    var t=age*(.704 if Wild.settings.reduce_motion else 1.)
    var code=t+3.11*m.seed
    var lift=.176+.051*sin(3.713*code)+.058*cos(code*2.61)
    var orbit=.241*sin(code*3.75)+.571*sin(code*1.172)
    var toward=outbound.rotated(Vector3.UP,orbit)
    var goal=trail+toward*(beacon.radius+.361+.079*cos(code*3.148))+Vector3.UP*lift
    var arc=sin(u*PI)
    var cruise=maxf(m.start.y,goal.y)+.817-.5*(m.start.y+goal.y)
    m.pos=m.start.lerp(goal,blend)+arc*(outbound*.517+Vector3.UP*cruise)
    var flat=Wild.pos(m.pos)
    m.pos.y=maxf(m.pos.y,Wild.floor_at(flat)+.156)
    var nose=goal-m.start
    var yaw=lerp_angle(atan2(nose.x,nose.z),atan2(-toward.x,-toward.z),smoothstep(.47,.954,u))
    var tilt=.179+.077*sin(code*4.21)-.274*cos(u*PI*.5)
    var bank=.246*cos(code*3.63)+arc*.169
    m.basis=m.start_basis.slerp(Basis.from_euler(Vector3(tilt,yaw,bank)),smoothstep(.0,.339,m.age))
    m.drive=lerpf(m.start_drive,.953+.042*sin(code*7.2),smoothstep(.0,.138,m.age))
    m.reach=lerpf(m.start_reach,.0,smoothstep(.0,.176,m.age))
    if m.age>curiosity:
        m.reach=.51*smoothstep(.21,.82,sin(code*3.211))*smoothstep(.0,.48,m.age-curiosity)
    if m.pos.distance_to(near_body)<.16:
        m.pos+=outbound*.226

func advance(m:Moth,dt:float):
    m.age+=dt
    m.alert=maxf(.0,m.alert-dt)
    if m==guest:
        approach_light(m)
        var freq=(9.87+m.seed*2.31)*(.61 if Wild.settings.reduce_motion else 1.)
        m.phase=fposmod(m.phase+TAU*minf(.416,dt*freq),TAU)
        return
    if m.alert<=.0 and not w.down:
        var along=clampf((m.pos-near_body).dot(wake)/span,.0,1.)
        var offset=m.pos-(near_body+along*wake)
        var radius=(.788+1.008*w.b.moving+.241*w.b.run)*w.scale
        if offset.length_squared()<radius*radius:
            var away=Vector3(offset.x,.041,offset.z).normalized()
            depart(m,away)
    if m.age>=m.duration:
        if m.state in [TRAVEL,FLUSH]:change(m,HOVER,.438+m.seed*.412)
        elif not active(m):
            if m.state!=PERCH:change(m,PERCH,.921)
        elif m.state==PERCH:change(m,HOVER,.701)
        elif m.state==HOVER:change(m,DRINK,rng.randf_range(1.29,2.73))
        elif rng.randf()<.233:change(m,PERCH,rng.randf_range(1.73,4.16))
        else:depart(m,Vector3.ZERO)
    pose(m)
    var speed=(9.6 if m.comet else 12.3)+2.146*m.seed
    # Avoid temporal aliasing at low frame rates and soften reduced motion.
    if Wild.settings.reduce_motion:speed*=.61
    m.phase=fposmod(m.phase+TAU*minf(.416,dt*speed)*(.672+.328*m.drive),TAU)

func pose(m:Moth):
    var f=m.flower
    var center=pollen(f)
    var t=age+m.seed*34.571
    var yaw=m.yaw+(.022 if m.state==PERCH else .247)*sin(t*2.07)
    if f.axis.y<.9:
        yaw=lerp_angle(yaw,atan2(-f.axis.x,-f.axis.z),1.-smoothstep(.56,.9,f.axis.y))
    var tilt=.134+.127*sin(t*3.53)
    var roll=.099*cos(t*4.29)
    var axes=Basis.from_euler(Vector3(tilt,yaw,roll))
    var tip=center-axes*(TIP*m.size)
    var blend=smoothstep(.0,.34,m.age)
    var seek=.0
    var effort=1.
    var beat=smoothstep(.0,.156,m.age)
    var goal=tip
    match m.state:
        PERCH:
            var normal=f.axis
            var forward=axes.z.slide(normal).normalized()
            if normal.y<.677:forward=Vector3.UP.slide(normal).normalized()
            axes=Basis(normal.cross(forward).normalized(),normal,forward)
            goal=center+axes*Vector3(.0,.034,-.012)*m.size
            blend=smoothstep(.0,.572,m.age)
            beat=smoothstep(.273,.618,m.age)
            effort=.0
        DRINK:
            var u=m.age/m.duration
            seek=smoothstep(.027,.213,u)*(1.-smoothstep(.771,1.,u))
            goal+=Vector3.UP*.076*(1.-seek)
        HOVER:
            var rise=sin(PI*m.age/m.duration)
            var height=.381+.164*cos(t*4.)+rise*(.241+.443*m.seed)
            goal+=Vector3(.277*sin(t*3.19),height,.247*cos(t*3.))
            blend=smoothstep(.07,.436,m.age)
        TRAVEL,FLUSH:
            var u=clampf(m.age/m.duration,.0,1.)
            var path=u*u*(3.-2.*u)
            var arc=sin(PI*u)
            var route=tip-m.start
            var yaw_path=atan2(route.x,route.z)
            var banking=.382*sin(TAU*u+m.seed*5.28)
            axes=Basis.from_euler(Vector3(tilt-.244*cos(PI*u),lerp_angle(yaw_path,yaw,smoothstep(.54,1.,u)),banking))
            m.pos=m.start.lerp(tip+Vector3.UP*.263,path)+m.lift*arc
            m.pos.y=maxf(m.pos.y,Wild.soil(Wild.pos(m.pos))+.083)
            m.basis=m.start_basis.slerp(axes,smoothstep(.0,.177,m.age))
            m.drive=lerpf(m.start_drive,1.,smoothstep(.0,.093,m.age))
            m.reach=lerpf(m.start_reach,.0,smoothstep(.0,.092,m.age))
            return
    m.pos=m.start.lerp(goal,blend)
    m.basis=m.start_basis.slerp(axes,blend)
    m.reach=lerpf(m.start_reach,seek,blend)
    m.drive=lerpf(m.start_drive,effort,beat)

func step(dt:float,hero=null):
    var focus=garden.observation
    if not focus.is_finite():return
    var move_by=scope*.686 if eye.photo else 1.819
    if observed.distance_squared_to(focus)>move_by*move_by:gather(focus)
    near_body=Vector3(w.player.pos.x,w.b.y+.51,w.player.pos.y)
    wake=Vector3(.0,.247,1.21).rotated(Vector3.UP,w.player.yaw)
    if hero and hero.r:
        var head=hero.transform*(hero.pose[1]*hero.r.head)
        wake=head-near_body
    span=maxf(.001,wake.length_squared())
    if eye.photo:dt=.0
    dt=minf(.128,dt)
    age+=dt
    if dt>.0:look_for_light(dt)
    var planes=eye.get_frustum()
    counts.fill(0)
    framed.clear()
    closest.clear()
    triangles=0
    rendered=0
    for m in moths:
        if dt>.0:advance(m,dt)
        var visible_here=true
        for plane:Plane in planes:
            if plane.distance_to(m.pos)>.318:
                visible_here=false
                break
        if not visible_here:continue
        framed.append(m)
        m.distance=eye.global_position.distance_squared_to(m.pos)
        if m.distance>=close*close:continue
        var i=0
        while i<closest.size() and closest[i].distance<m.distance:i+=1
        if i>=close_cap:continue
        closest.insert(i,m)
        if closest.size()>close_cap:closest.pop_back()
    for m in framed:
        var key=(2 if m.comet else 0)+int(m not in closest)
        var field=batches[key].multimesh
        var row=counts[key]
        bounds[key]=bounds[key].expand(m.pos) if row else AABB(m.pos,Vector3.ZERO)
        field.set_instance_transform(row,Transform3D(m.basis.scaled(Vector3.ONE*m.size),m.pos))
        field.set_instance_custom_data(row,Color(m.phase,m.drive,m.reach,m.seed))
        counts[key]+=1
        rendered+=1
        triangles+=faces[key]
    for i in batches.size():
        var batch=batches[i]
        batch.visible=counts[i]>0
        batch.multimesh.visible_instance_count=counts[i]
        if not batch.visible:continue
        # Include a full wingbeat around every visible feeding site.
        batch.multimesh.custom_aabb=bounds[i].grow(.38)
        var mat=batch.material_override
        mat.set_shader_parameter("clock",age)
        mat.set_shader_parameter("night",maxf(sky.night,sky.dusk*.716))
        mat.set_shader_parameter("rain",sky.rain)
