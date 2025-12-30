extends Node3D
# Deep-water rendering is prepared on the first long swim. The normal
# lake remains in the world, with its own schools and its familiar banks.
const SOIL=preload("res://shaders/lagoon.gdshader")
const LIGHT=preload("res://shaders/below.gdshader")
const MOTES=preload("res://shaders/silt.gdshader")
const SurfaceMaps=preload("res://world/surfaces.gd")
const RAYS="res://art/focusing.dat"
const GROWTH="res://world/reef.gd"
const RES=384
const SPAN=72
const VOLUME=RES*RES*SPAN
var reef=null
const SUNCUP=preload("res://world/suncup.gd")
var suncup:SUNCUP
var bed:MeshInstance3D
var screen:MeshInstance3D
var light:ShaderMaterial
var sand:ShaderMaterial
var silt:ShaderMaterial
var particles:MultiMeshInstance3D
var groups=[]
var hot=false
var loaded=false
var mask=[]
var caustic_map:Texture2DArray
var habitat
var scope
var banks=[]
var progress=0
var frames_thread:Thread
var foam:QuadMesh
var prepared_at=Vector3.INF
var garden_primed=false

# Decode light maps on a worker, then hand their ownership back to
# the render thread. The scene may close before it enters the water.
static func read_light()->Array[Image]:
    var frames:Array[Image]=[]
    var pixels=FileAccess.get_file_as_bytes(RAYS).decompress(VOLUME,FileAccess.COMPRESSION_ZSTD)
    if pixels.size()!=VOLUME:return frames
    for j in SPAN:
        var frame=Image.create_from_data(RES,RES,false,Image.FORMAT_R8,pixels.slice(j*RES*RES,(j+1)*RES*RES))
        frame.generate_mipmaps()
        frames.append(frame)
    return frames

func _exit_tree():
    if frames_thread and frames_thread.is_started():frames_thread.wait_to_finish()
    if scope and scope.w and reef and is_instance_valid(reef) and scope.w.dive.contact==reef.clear:
        scope.w.dive.contact=Callable()
    scope=null
    banks.clear()

func setup(view,practice=null):
    habitat=view
    if practice:
        scope={"w":practice.sim,"cam":practice.lens,"actors":practice.actors,"climate":view.climate,"shoals":practice.shoals}
        banks=[view.ground,view.garden,practice.skyflocks,practice.signs,practice.relatives]
    else:
        scope={"w":view.w,"cam":view.cam,"actors":view.actors,"climate":view.climate,"shoals":view.shoals}
        banks=[view.ground,view.garden,view.skyflocks,view.valves,view.scar,view.signs,view.crossing]
    name="Ocean floor"
    hide()
    frames_thread=Thread.new()
    if frames_thread.start(read_light,Thread.PRIORITY_LOW)!=OK:frames_thread=null
    if ResourceLoader.exists(GROWTH):
        reef=load(GROWTH).new()
        add_child(reef)
        reef.setup()
        scope.w.dive.contact=reef.clear

# Separate GPU allocations across the approach to a deep pool.
# A direct dive can always finish synchronously on its first frame.
func prepare(immediate=false):
    if loaded:return
    match progress:
        0:build_floor()
        1:build_shoals()
        2:
            suncup=SUNCUP.new()
            add_child(suncup)
            suncup.build(habitat)
        3:build_silt()
        4:
            if not immediate and frames_thread and frames_thread.is_alive():return
            build_light()
            loaded=true
    progress+=1

func build_floor():
    bed=MeshInstance3D.new()
    bed.name="Scoured sand"
    var patch=PlaneMesh.new()
    patch.size=Vector2(132.,132.)
    patch.subdivide_width=263
    patch.subdivide_depth=263
    bed.mesh=patch
    bed.custom_aabb=AABB(Vector3(-66.,-32.,-66.),Vector3(132.,67.,132.))
    sand=ShaderMaterial.new()
    sand.shader=SOIL
    SurfaceMaps.apply(sand,["dune","shingle","lichen"])
    Wild.bind_heights(sand)
    sand.set_shader_parameter("grain",Wild.noise_map())
    bed.material_override=sand
    bed.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(bed)

func build_shoals():
    var view=scope
    for i in 3:
        var group=MultiMeshInstance3D.new()
        group.name="Nursery "+str(i+1)
        var array=MultiMesh.new()
        array.transform_format=MultiMesh.TRANSFORM_3D
        array.use_custom_data=true
        array.mesh=view.shoals.batches[0].multimesh.mesh
        array.instance_count=8
        array.visible_instance_count=0
        group.multimesh=array
        group.material_override=view.shoals.skins[0].duplicate()
        group.material_override.set_shader_parameter("juvenile",1.)
        group.material_override.set_shader_parameter("sight",36.)
        add_child(group)
        groups.append(group)
    foam=QuadMesh.new()
    foam.size=Vector2(2.,2.)

func build_light():
    var view=habitat
    screen=MeshInstance3D.new()
    screen.name="Light in water"
    screen.mesh=foam
    screen.extra_cull_margin=143.
    screen.ignore_occlusion_culling=true
    screen.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    light=ShaderMaterial.new()
    light.shader=LIGHT
    light.render_priority=104
    light.set_shader_parameter("grain",Wild.noise_map())
    light.set_shader_parameter("rain_bank",view.climate.sky_mat.get_shader_parameter("bank"))
    light.set_shader_parameter("high_air",view.climate.sky_mat.get_shader_parameter("clearing"))
    caustic_map=Texture2DArray.new()
    var frames:Array[Image]=frames_thread.wait_to_finish() if frames_thread else read_light()
    frames_thread=null
    if not frames or caustic_map.create_from_images(frames)!=OK:push_error("Missing sea light")
    light.set_shader_parameter("caustics",caustic_map)
    screen.material_override=light
    add_child(screen)

func build_silt():
    particles=MultiMeshInstance3D.new()
    particles.name="Suspended life"
    var motes=MultiMesh.new()
    motes.transform_format=MultiMesh.TRANSFORM_3D
    motes.use_custom_data=true
    motes.mesh=foam
    motes.instance_count=2688
    motes.custom_aabb=AABB(Vector3(-70.,-36.,-70.),Vector3(140.,72.,140.))
    var random=RandomNumberGenerator.new()
    random.seed=241118
    for i in motes.instance_count:
        motes.set_instance_transform(i,Transform3D.IDENTITY)
        motes.set_instance_custom_data(i,Color(random.randf(),random.randf(),random.randf(),random.randf()*.811 if i>=124 else .816+random.randf()*.182))
    silt=ShaderMaterial.new()
    silt.shader=MOTES
    silt.render_priority=119
    particles.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    particles.multimesh=motes
    particles.material_override=silt
    add_child(particles)

func shoal(group,young,stage,clock:float,eye:Vector3):
    var m:MultiMesh=group.multimesh
    var gap=eye.distance_squared_to(young.center)
    if gap>1498.:
        group.hide()
        return
    group.show()
    var i=0 if gap<274. else 1
    var spec=scope.shoals.batches[i].multimesh.mesh
    if m.mesh!=spec:m.mesh=spec
    var coat=group.material_override
    coat.set_shader_parameter("clock",clock)
    coat.set_shader_parameter("night",stage.night)
    coat.set_shader_parameter("school",young.flare)
    for j in young.sight.size():
        var v=young.vectors[j].normalized()
        if absf(v.y)>.979 or v.length_squared()<.002:v=young.direction
        if absf(v.y)>.979 or v.length_squared()<.002:v=Vector3.BACK
        var orientation=Basis.looking_at(v,Vector3.UP,true)
        var motion=young.motion[j]
        var frame=Transform3D(orientation.scaled(Vector3.ONE*young.scale[j]),young.sight[j])
        m.set_instance_transform(j,frame)
        m.set_instance_custom_data(j,Color(motion.x,motion.y,motion.z,motion.w))
    m.visible_instance_count=young.sight.size()

# The sea surface resolves its own copy of the colour buffer. Hide it
# only after the lens crosses it, preserving the scene while emerging.
func layers(enabled:bool):
    if hot==enabled:return
    hot=enabled
    visible=hot
    if hot:
        for node in banks:
            if node.visible:
                node.hide()
                mask.append(node)
    else:
        for node in mask:node.show()
        mask.clear()

func tick(dt:float,force:bool):
    var h=scope
    var d=h.w.dive
    if not d.active:
        if hot:layers(false)
        if reef and reef.active:reef.move(h.cam.position,h.climate.direction,h.w.clock,h.climate.night,Wild.settings.reduce_motion,false)
        if not loaded:prepare()
        elif h.w.b.swim and reef:
            var estimate=Vector3(h.w.player.pos.x,-2.,h.w.player.pos.y)
            if not garden_primed or estimate.distance_squared_to(prepared_at)>10.5:
                garden_primed=reef.warm(estimate)
                prepared_at=estimate
        return
    var stage=h.climate
    var cam=h.cam
    var lens_pos=cam.position
    var clock=h.w.clock
    var reduced=Wild.settings.reduce_motion
    while not loaded:prepare(true)
    garden_primed=false
    if reef:reef.move(lens_pos,stage.direction,clock,stage.night,reduced,true)
    layers(lens_pos.y<-.018)
    if not hot:return
    var t=fposmod(clock,4096.)
    var depth=-lens_pos.y
    var minute=clock*(.417 if reduced else 1.)
    # Per-vertex coordinates stay on their own grid over a camera jump.
    var patch=Vector3(roundf(lens_pos.x/6.)*6.,.0,roundf(lens_pos.z/6.)*6.)
    if bed.position!=patch:bed.position=patch
    suncup.tick(d,dt,lens_pos,t,stage.night,reduced)
    sand.set_shader_parameter("home",suncup.position if suncup.visible else Vector3(16384.,.0,16384.))
    sand.set_shader_parameter("animal",d.body)
    sand.set_shader_parameter("moon",stage.night)
    var motes=particles.multimesh
    var amount=2688 if stage.high_quality else 1824 if stage.advanced else 884
    motes.visible_instance_count=amount
    screen.position=lens_pos
    particles.position=lens_pos
    for i in groups.size():
        if i<d.groups.size():shoal(groups[i],d.groups[i],stage,t,lens_pos)
        else:groups[i].hide()
    var flash=smoothstep(.0,.36,d.ringing)
    var found=d.action in [d.ANSWER,d.SEEK]
    var lit=clampf(d.chorus*.375,.0,1.)
    var base=.0
    if d.at:
        base=.71+lit*.22 if d.action==d.RETURN else .42 if d.action!=d.CLEAR else .27+lit*.616
    var pose=h.actors.hero
    var jaw=pose.transform*(pose.pose[pose.HEAD]*pose.r.head)
    var par=Vector2(d.velocity.x,d.velocity.y)
    silt.set_shader_parameter("jaw",jaw+pose.basis.z*.26)
    silt.set_shader_parameter("clock",t)
    silt.set_shader_parameter("night",stage.night)
    silt.set_shader_parameter("volume",lens_pos)
    silt.set_shader_parameter("hot",base)
    silt.set_shader_parameter("home",d.shelter)
    silt.set_shader_parameter("body",d.body)
    silt.set_shader_parameter("pace",h.w.b.run)
    silt.set_shader_parameter("wake",par)
    silt.set_shader_parameter("reduced",reduced)
    light.set_shader_parameter("focus",d.body)
    light.set_shader_parameter("motion",not reduced)
    light.set_shader_parameter("activity",.39 if reduced else 1.)
    light.set_shader_parameter("clock",t)
    light.set_shader_parameter("frame",fposmod(minute*9.,float(SPAN)))
    light.set_shader_parameter("sun",stage.direction)
    light.set_shader_parameter("night",stage.night)
    light.set_shader_parameter("cover",stage.cover)
    light.set_shader_parameter("warm",stage.dusk)
    light.set_shader_parameter("dim",stage.rain*.731+smoothstep(3.,7.5,depth))
    light.set_shader_parameter("beacon",d.target)
    light.set_shader_parameter("reply",flash if found else .0)
    light.set_shader_parameter("shelter",d.shelter)
    light.set_shader_parameter("nursery",base)
    light.set_shader_parameter("caller",d.source)
    light.set_shader_parameter("front",d.sonar*d.SOUNDING)
    light.set_shader_parameter("transition",1.-smoothstep(.04,.743,depth))
    light.set_shader_parameter("high_detail",stage.advanced)

