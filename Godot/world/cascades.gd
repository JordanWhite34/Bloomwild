extends Node3D
# Waterfalls, tributaries and stream channels are all sampled against the
# same relief. Each run is divided into a few materials instead of hundreds
# of independent rocks and spray emitters. The plants use the garden batches.
const Streams=preload("res://simulation/streams.gd")
const Surface=preload("res://world/surfaces.gd")
const Bed=preload("res://shaders/bedrock.gdshader")
const Flow=preload("res://shaders/whitewater.gdshader")
const Foam=preload("res://shaders/spray.gdshader")
const LAYERS=["Ledges","Falling water","Gravel","Strands","Outflow","Spray"]
const FIELDS="res://art/streams/"
var cataracts=preload("res://world/spindrift.gd").new()
var batches=[]
var benches=[]
var stone=ShaderMaterial.new()
var flow=ShaderMaterial.new()
var river=ShaderMaterial.new()
var jets=ShaderMaterial.new()
var wake=ShaderMaterial.new()
var spray=ShaderMaterial.new()
var pieces=[stone,flow,stone,jets,wake,spray]
var loaded=0
var triangles=0
var last_legs:PackedVector3Array
var prints=PackedVector4Array()
var last_t=-1.
var track_end=-1.
var posed_contacts=false

func setup():
    name="Headwaters"
    Streams.setup()
    prints.resize(6)
    prints.fill(Vector4(.0,.0,-12.,.0))
    stone.shader=Bed
    Surface.apply(stone,["strata","lichen"])
    spray.shader=Foam
    spray.render_priority=6
    for m in [flow,jets,wake,river]:
        m.shader=Flow
        var kind=1 if m==jets else 2 if m==wake else 3 if m==river else 0
        m.set_shader_parameter("phase_id",kind)
        m.render_priority=3 if kind==1 else 1 if kind==2 else 2
    for m in [stone,flow,jets,spray,wake,river]:
        m.set_shader_parameter("grain",Wild.noise_map())
    for run in Streams.runs:
        var root=Node3D.new()
        root.name=run.title
        root.position=Vector3(run.shift.x,.0,run.shift.y)
        add_child(root)
        var group=read_model(FIELDS+run.id+".dat",root,LAYERS,pieces)
        if group.size()==LAYERS.size():
            if run.zone=="valley" and group[1]:
                group[1].material_override=river
                benches=read_model(FIELDS+"ford.dat",root,["Flood ledges","Shingle bars"],[stone,stone])
            batches.append(group)
            loaded+=1
    cataracts.setup(self,stone,read_model)

func read_model(path:String,root:Node3D,layers:Array,materials:Array)->Array:
    var file=FileAccess.open(path,FileAccess.READ)
    if not file or file.get_buffer(4).get_string_from_ascii()!="RUN2" or file.get_32()!=layers.size():
        push_error("Missing stream model "+path)
        return []
    var group=[]
    for i in layers.size():
        var count=file.get_32()
        var n=file.get_32()
        if not count:
            group.append(null)
            continue
        var data=[]
        data.resize(Mesh.ARRAY_MAX)
        data[Mesh.ARRAY_VERTEX]=file.get_buffer(count*12).to_vector3_array()
        data[Mesh.ARRAY_NORMAL]=file.get_buffer(count*12).to_vector3_array()
        data[Mesh.ARRAY_TEX_UV]=file.get_buffer(count*8).to_vector2_array()
        data[Mesh.ARRAY_TEX_UV2]=file.get_buffer(count*8).to_vector2_array()
        data[Mesh.ARRAY_COLOR]=file.get_buffer(count*16).to_color_array()
        data[Mesh.ARRAY_INDEX]=file.get_buffer(n*4).to_int32_array()
        if data[Mesh.ARRAY_INDEX].size()!=n:
            push_error("Truncated stream model "+path)
            break
        if layers==LAYERS:triangles+=n/3
        var component=MeshInstance3D.new()
        var mesh=ArrayMesh.new()
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
        component.mesh=mesh
        component.material_override=materials[i]
        component.name=layers[i]
        if i!=0:component.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        component.extra_cull_margin=3.4 if i==5 else .253
        root.add_child(component)
        group.append(component)
    file.close()
    return group

func quality(weather):
    cataracts.quality(weather)
    var high=weather.high_quality
    var rich=weather.advanced
    var distance=[94.,93.,37.,38.,53.,49.] if high else [74.,73.,27.,28.,44.,41.] if rich else [54.,53.,16.,16.,25.,23.]
    for batch in batches:
        for i in batch.size():
            if not batch[i]:continue
            var node=batch[i]
            var far=batch[1] and batch[1].material_override==river
            node.visibility_range_end=distance[i]+(16. if far else 0.)
            node.visibility_range_end_margin=1.2
            if i==0:node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if rich else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    if benches.size()==2:
        benches[0].visibility_range_end=distance[0]+6.
        benches[1].visibility_range_end=distance[2]+14.
        benches[0].cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if rich else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    stone.set_shader_parameter("detail",rich)
    flow.set_shader_parameter("reflection",high)
    river.set_shader_parameter("reflection",rich)
    # Use the cloud deck that is lighting the ground. No new environment maps.
    for key in ["bank","clearing"]:
        for m in [flow,river]:m.set_shader_parameter(key,weather.sky_mat.get_shader_parameter(key))
    for m in [flow,jets,wake,spray,river]:
        m.set_shader_parameter("detail",rich)
        m.set_shader_parameter("reach",distance[1] if m==river else distance[pieces.find(m)])

func contacts(t:float,center:Vector3,legs:PackedVector3Array):
    # Only a paw entering the stream emits a wake. Writing a dated stamp
    # per limb means no emitters are created when the creature is rebuilt.
    if t==last_t:return
    var dt=t-last_t
    var count=mini(6,legs.size())
    var moving=last_t>=.0 and dt>0. and dt<.261 and last_legs.size()==legs.size()
    if moving and count and Streams.margin(Wild.pos(center))<2.11:
        for i in count:
            var foot=legs[i]
            if absf(foot.y-center.y)>2.36:continue
            var moving_by=foot-last_legs[i]
            if moving_by.length()>1.611:continue
            var flat=Wild.pos(foot)
            var speed=moving_by.length()/maxf(.001,dt)
            if speed<.39 or t-prints[i].z<.236:continue
            var y=Streams.waterline(flat)
            if not is_finite(y) or foot.y-y>.046:continue
            var distance=Vector2(prints[i].x,prints[i].y).distance_to(flat)
            if moving_by.y>=.0 and distance<.267:continue
            var force=smoothstep(.267,2.421,speed)*(1.-smoothstep(.39,1.,y-foot.y))
            prints[i]=Vector4(flat.x,flat.y,t,force)
            track_end=t+1.095
    elif dt<.0 or dt>.261:
        prints.fill(Vector4(.0,.0,-12.,.0))
        track_end=-1.
    last_legs=legs.duplicate()
    last_t=t
    for mat in [flow,river]:
        mat.set_shader_parameter("tracks",t<track_end)
        if t<track_end:mat.set_shader_parameter("steps",prints)

func advance(weather,center:Vector3,swim:float,legs=PackedVector3Array()):
    # This is the simulation time, so a frozen photograph captures individual
    # falling droplets consistently even when changing the lighting or lens.
    var t=weather.clock*(.654 if Wild.settings.reduce_motion else 1.)
    cataracts.advance(weather,t)
    if not posed_contacts:contacts(t,center,legs)
    stone.set_shader_parameter("rain",weather.rain)
    for m in [flow,river]:
        m.set_shader_parameter("breeze",weather.breeze)
        m.set_shader_parameter("lightning",weather.lightning)
    for m in [flow,jets,wake,spray,river]:
        m.set_shader_parameter("clock",t)
        m.set_shader_parameter("rain",weather.rain)
        m.set_shader_parameter("night",weather.night)
        m.set_shader_parameter("overcast",weather.cover)
        m.set_shader_parameter("sun",weather.direction)
    for m in [flow,jets,wake,river]:
        m.set_shader_parameter("dusk",weather.dusk)
        m.set_shader_parameter("creature",center)
        m.set_shader_parameter("pace",swim)
    spray.set_shader_parameter("breeze",weather.breeze)

