extends Node3D
# Use ordinary studio genomes, skin bindings and swim poses at all three
# levels of detail. Share geometry, while each voice has its own rig.
const Form=preload("res://simulation/templates.gd")
const Beast=preload("res://actors/beast.gd")
const Cache=preload("res://world/field_cache.gd")
const Sculpt=preload("res://actors/sculpt.gd")
const Plume=preload("res://shaders/blowhole.gdshader")
const HEIGHT=preload("res://simulation/tidebells.gd").HEIGHT
var genome={}
var ready_mesh={}
var actors=[]
var spray:MultiMeshInstance3D
var steam:ShaderMaterial
var requested={}
var entered=false
var wet=false
var lods=[-1,-1,-1]
var swells=Vector4.ZERO
var plumes=[]
var scoured=false

func crest(node:MultiMeshInstance3D,clock:float,point:Vector3,yaw:float,stage):
    node.visible=clock>=.0 and clock<2.524
    if not node.visible:return
    node.position=point
    node.rotation.y=yaw
    var surface=node.material_override
    node.multimesh.visible_instance_count=2108 if stage.advanced else 892
    surface.set_shader_parameter("age",clock)
    surface.set_shader_parameter("daylight",1.-stage.night*.942)
    surface.set_shader_parameter("wind",stage.breeze)
    surface.set_shader_parameter("calm",Wild.settings.reduce_motion)

func whitewater(school,stage,sea,underwater:bool):
    var air=school.breach
    if air.active and not plumes:
        var rng=RandomNumberGenerator.new()
        rng.seed=271568
        var drops=MultiMesh.new()
        drops.transform_format=MultiMesh.TRANSFORM_3D
        drops.use_custom_data=true
        drops.instance_count=2108
        drops.mesh=QuadMesh.new()
        for i in drops.instance_count:
            drops.set_instance_transform(i,Transform3D.IDENTITY)
            drops.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
        drops.custom_aabb=AABB(Vector3(-24,-3,-24),Vector3(48,16,48))
        for j in 2:
            var wake=MultiMeshInstance3D.new()
            wake.multimesh=drops
            wake.material_override=ShaderMaterial.new()
            wake.material_override.shader=preload("res://shaders/breaker.gdshader")
            wake.material_override.set_shader_parameter("entry",j==1)
            wake.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            add_child(wake)
            plumes.append(wake)
    if plumes:
        crest(plumes[0],-1. if underwater else air.spray_age,air.spray,air.spray_yaw,stage)
        crest(plumes[1],-1. if underwater else air.ring_age,air.impact,air.impact_yaw,stage)
    if air.active or scoured:
        var foam=Vector4(air.impact.x,air.impact.z,air.impact_yaw,air.ring_age)
        sea.set_shader_parameter("breaker",foam if air.active else Vector4.ZERO)
    scoured=air.active

func _ready():
    name="Deepbell family"
    hide()
    var rng=RandomNumberGenerator.new()
    rng.seed=815716
    var cloud=MultiMesh.new()
    cloud.transform_format=MultiMesh.TRANSFORM_3D
    cloud.use_custom_data=true
    cloud.instance_count=488
    cloud.mesh=QuadMesh.new()
    for i in cloud.instance_count:
        cloud.set_instance_transform(i,Transform3D.IDENTITY)
        cloud.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),float(i)/float(cloud.instance_count)))
    cloud.custom_aabb=AABB(Vector3(-7,-.52,-9),Vector3(14,12,16))
    cloud.visible_instance_count=0
    spray=MultiMeshInstance3D.new()
    spray.multimesh=cloud
    spray.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    steam=ShaderMaterial.new()
    steam.shader=Plume
    spray.material_override=steam
    add_child(spray)

func prepare(level:int,required=false)->bool:
    if level in ready_mesh:return true
    var path="res://art/population/deepbell_%d.res"%level
    var resource=null
    if not requested.has(level):
        if ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path,"ArrayMesh")==OK:
            requested[level]=true
        else:requested[level]=false
    if requested[level]:
        var status=ResourceLoader.load_threaded_get_status(path)
        if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS and not required:return false
        resource=ResourceLoader.load_threaded_get(path)
    if not genome:genome=Form.sculpt("deepbell")
    var actor=Cache.bake(genome,level,resource)
    if not actor:actor=Sculpt.new().run(genome,level)
    ready_mesh[level]=actor
    return true

func make_actors():
    if actors:return
    for i in 3:
        var b=Beast.new()
        b.name="Mother" if i==0 else "Calf %d"%i
        add_child(b)
        actors.append(b)

func step(view,force:bool):
    var school=view.w.tidebells
    var sea=view.ground.waves
    if not school.present:
        if entered:
            entered=false
            sea.set_shader_parameter("whale",Vector4.ZERO)
            sea.set_shader_parameter("breaker",Vector4.ZERO)
            hide()
        return
    entered=true
    var stage=view.climate
    var eye=view.cam.position
    var range_to=eye.distance_to(school.adult)
    var underwater=view.w.dive.active and eye.y<-.018
    if school.breach.active or scoured:whitewater(school,stage,sea,underwater)
    var fresh=school.depth<=3.98 or school.wake>.0
    if wet or fresh:
        swells=Vector4(school.adult.x,school.adult.z,school.rot[0],1.-smoothstep(1.273,3.97,school.depth))
        swells.w*=smoothstep(-2.34,-.18,school.depth)
        sea.set_shader_parameter("whale",swells)
    wet=fresh
    if range_to<187.:prepare(2)
    if range_to<104.:prepare(1)
    var high=stage.high_quality or view.cam.photo
    var close=26. if high else 14.7
    if range_to<close+32. and stage.advanced:prepare(0)
    if range_to>159. or underwater and range_to>82. or not underwater and school.depth>=4.67 and range_to>=41.:
        hide()
        return
    make_actors()
    show()
    for i in 3:
        var body:Beast=actors[i]
        var p=school.point(i)
        var dist=eye.distance_to(p)
        var spot=dist*(1. if not i else 1.662)
        body.visible=not i or underwater or -p.y<2.87 and dist<52.
        if not body.visible:continue
        var threshold=close+(2.74 if lods[i]==0 else .0)
        var level=0 if spot<threshold and stage.advanced else 1 if spot<68.+(6. if lods[i]==1 else .0) else 2
        if not prepare(level,force or lods[i]==-1):
            if lods[i]!=-1:level=lods[i]
            else:continue
        if lods[i]!=level:
            body.install(ready_mesh[level])
            body.juvenile=.673 if i else .0
            lods[i]=level
        var along=school.stroke[i]
        var bright=school.glow[i]
        var energy=sin(PI*clampf(bright/(1.26 if i else 3.42),.0,1.))
        var s=HEIGHT[i]
        body.transform=Transform3D(Basis.from_euler(Vector3(school.tilt[i]+.049,school.rot[i],(school.breach.bank if not i else .0)-.118*cos(along-.641)*(.462+school.glide*.538))).scaled(Vector3.ONE*s),p)
        body.position-=body.basis*body.r.core
        body.surface_y=-20.
        body.walking=.413+.553*school.glide
        body.phase=along
        body.darkness=stage.night
        body.swimming=true
        body.lean=-.071
        body.wetness=1.
        body.glance=.157*cos(along*.43)
        body.call_amt=.71*energy
        body.nod=-.173*energy
        body.sense_amount=(.238 if i else .108)*energy
        body.body.set_instance_shader_parameter("moonwash",stage.night*.917+stage.dusk*.197)
        body.animate(school.clock*(.77 if i else .438)+i*1.71)
    var plume=not underwater and school.wake>.0
    spray.visible=plume
    if not plume:return
    var blow=school.snout()
    var trail=2.43-school.wake
    # Rising vapour stays at the exhale point while the body swims on.
    spray.position=Vector3(blow.x,.22,blow.z)-school.along()*school.speed*trail
    spray.multimesh.visible_instance_count=488 if stage.advanced else 243
    steam.set_shader_parameter("age",trail)
    steam.set_shader_parameter("sky",1.-stage.night*.779)
    steam.set_shader_parameter("calm",Wild.settings.reduce_motion)


