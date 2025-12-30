extends Node3D
# Recorded rigid motion for the single Ridgeback throw. The simulation
# remains the sole authority for the hit, damage, telegraph and dodge.
# Resample to presentation time, then drape the trajectory over the bank.
const Stone=preload("res://shaders/chert.gdshader")
const PATH="res://art/chert.dat"
const RETIRE=8.14
const START=.457
const MATERIALS=preload("res://world/surfaces.gd")
var mineral=ShaderMaterial.new()
var data=[]
var cobble:ArrayMesh
var fps:float
var count:int
var ticks:int
var start_height:float
var active=[]
var next_dry=0
var bearing=.0
var made=0
var cues=0
var selected=-1
var pressure={}
var reeds:ShaderMaterial

func mesh(file:FileAccess)->ArrayMesh:
    var n=file.get_32()
    assert(n>2 and n<65000 and n%3==0)
    var arrays=[]
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX]=file.get_buffer(n*12).to_vector3_array()
    arrays[Mesh.ARRAY_NORMAL]=file.get_buffer(n*12).to_vector3_array()
    arrays[Mesh.ARRAY_TEX_UV]=file.get_buffer(n*8).to_vector2_array()
    arrays[Mesh.ARRAY_TEX_UV2]=file.get_buffer(n*8).to_vector2_array()
    var out=ArrayMesh.new()
    out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
    out.surface_set_material(0,mineral)
    return out

func setup():
    if cobble:return
    name="Loose chert"
    mineral.shader=Stone
    mineral.set_shader_parameter("grain",Wild.noise_map())
    MATERIALS.apply(mineral,["strata","lichen"])
    var file=FileAccess.open(PATH,FileAccess.READ)
    assert(file and file.get_buffer(4).get_string_from_ascii()=="BWC2")
    var sets=file.get_32()
    count=file.get_32()
    fps=float(file.get_32())
    ticks=file.get_32()
    start_height=file.get_float()
    assert(sets==3 and count==16 and ticks==97)
    cobble=mesh(file)
    for id in sets:
        var take={"echo":file.get_32(),"source":file.get_32(),"pieces":[]}
        for j in count:
            var fragment=mesh(file)
            var body=file.get_buffer(ticks*32).to_float32_array()
            var curve=PackedVector3Array()
            var roll=PackedVector4Array()
            var support=PackedFloat32Array()
            for t in ticks:
                var x=t*8
                curve.push_back(Vector3(body[x],body[x+1],body[x+2]))
                roll.push_back(Vector4(body[x+3],body[x+4],body[x+5],body[x+6]))
                support.append(body[x+7])
            take.pieces.append({"mesh":fragment,"center":curve,"rotation":roll,"lowest":support})
        data.append(take)
    assert(file.get_position()==file.get_length())
    file.close()

func add_fall()->Dictionary:
    var group=Node3D.new()
    add_child(group)
    group.name="Fall%d"%active.size()
    var pieces=[]
    for i in count:
        var item=MeshInstance3D.new()
        group.add_child(item)
        item.name="Chert%02d"%i
        pieces.append(item)
    var row={"group":group,"pieces":pieces,"age":RETIRE,"cue":false,"wet":false,"id":0,"origin":Vector3.ZERO}
    active.append(row)
    return row

static func rotation(q:Vector4)->Quaternion:
    return Quaternion(q.x,q.y,q.z,q.w).normalized()

func scatter(w,target:Vector3,wet:bool,late:float=.0):
    if not cobble or Wild.settings.reduce_motion:return
    var row={}
    for previous in active:
        if not previous.group.visible:row=previous;break
    if not row:
        if active.size()<2:row=add_fall()
        else:row=active[0] if active[0].age>=active[1].age else active[1]
    row.id=2 if wet else next_dry
    if not wet:next_dry=1-next_dry
    row.origin=target
    row.age=maxf(.0,late)
    row.wet=wet
    row.cue=false
    row.group.visible=true
    row.group.transform=Transform3D(Basis(Vector3.UP,bearing),target)
    var take=data[row.id]
    for i in count:
        var piece=row.pieces[i]
        piece.mesh=take.pieces[i].mesh
        piece.set_instance_shader_parameter("wetness",1. if wet else .23)
    made+=1
    selected=row.id
    show_take(w,row)
    pressure=row
    grass()

func grass():
    if not pressure or not reeds:return
    if not pressure.group.visible:
        reeds.set_shader_parameter("talus",Vector4.ZERO)
        pressure={}
        return
    var p=pressure.origin
    var t=pressure.age
    var radius=lerpf(.64,1.973 if pressure.wet else 2.48,smoothstep(.0,.184,t))
    var weight=(1.-smoothstep(1.437,RETIRE,t))*(1.-.288*smoothstep(.246,.823,t))
    reeds.set_shader_parameter("talus",Vector4(p.x,p.z,1./(radius*radius),weight))

func show_take(w,row):
    var time=row.age
    var batch=row.group
    # Impact falls between samples 0 and 1. Retain all original motion,
    # including rest offsets and turns around the fragments' own centres.
    var s=minf(ticks-1.,.51+time*fps)
    var u=mini(ticks-2,floori(s))
    var f=s-u
    var take=data[row.id]
    var submerged=1. if row.wet else .0
    var settle=smoothstep(.94,1.87,time)
    var sink=smoothstep(RETIRE-1.42,RETIRE,time)
    for i in count:
        var key=take.pieces[i]
        var b=row.pieces[i]
        var point=key.center[u].lerp(key.center[u+1],f)
        var turn=rotation(key.rotation[u]).slerp(rotation(key.rotation[u+1]),f)
        var xy=Wild.pos(batch.transform*point)
        var bed=Wild.soil(xy)
        # Split water and land. A stone settles on the stream bed even if
        # the top of the splash was over a metre above it.
        var target=bed-row.origin.y
        var adapt=smoothstep(.0,.293,time)
        if row.wet and target<.0:
            target=maxf(target,-time*1.45)
            adapt=smoothstep(.0,.51,time)
        var depth=lerpf(key.lowest[u],key.lowest[u+1],f)
        point.y+=target*adapt+maxf(.0,-depth)*adapt-.012*settle
        point.y-=sink*(1.37+.31*submerged)
        b.transform=Transform3D(Basis(turn),point)
    if not row.cue and s>=take.echo:
        row.cue=true
        var center=batch.transform*row.pieces[take.source].position
        if time<.94 and w.epic.active:
            w.emit("talus",{"at":Wild.pos(center),"y":center.y,"wet":row.wet})
            cues+=1

func step(w,dt:float,rain:float):
    if not cobble:return
    mineral.set_shader_parameter("rain",rain)
    for row in active:
        if not row.group.visible:continue
        row.age+=dt
        if row.age>=RETIRE or Wild.settings.reduce_motion:
            row.group.visible=false
        elif dt>.0 and (row.age<(ticks/fps)+dt or row.age>RETIRE-1.42):
            show_take(w,row)
    grass()

