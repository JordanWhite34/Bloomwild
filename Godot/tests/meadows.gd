extends Node3D
# Fidelity and density tests for the native renderer, using the materials and
# instance buffers that populate the field at each quality setting.
const Turf=preload("res://world/tussocks.gd")
const GrassShader=preload("res://shaders/grasses.gdshader")
var passed=0
var failed=0
var garden=Turf.new()
var material=ShaderMaterial.new()
var main=MultiMeshInstance3D.new()

func check(ok:bool,label:String):
    if ok:passed+=1
    else:
        failed+=1
        push_error("Meadow: "+label)

func inspect(key:String):
    var data=Wild.mesh_data("botany","tussock_"+key)
    check(not data.is_empty(),key+" loaded")
    if data.is_empty():return
    var xyz:PackedVector3Array=data.xyz
    var norm:PackedVector3Array=data.norm
    var uv:PackedVector4Array=data.joints
    var idx:PackedInt32Array=data.indices
    var ok=idx.size()%3==0
    var types={}
    var charts=PackedInt32Array()
    charts.resize(xyz.size())
    var root=INF
    var tip=-INF
    var span=.0
    for i in xyz.size():
        var v=uv[i]
        var p=xyz[i]
        if not (p.is_finite() and v.is_finite() and norm[i].is_normalized()):ok=false
        if v.x<-.0001 or v.x>1.001 or v.y<-.001 or v.y>1.001:ok=false
        root=minf(root,p.y)
        tip=maxf(tip,p.y)
        span=maxf(span,Vector2(p.x,p.z).length())
        var type_id=floori(v.z*.5)-1
        types[type_id]=true
        charts[i]=type_id
        if type_id< -1 or type_id>31:ok=false
    check(ok,key+" finite surface and wind parameters")
    check(root<.047 and tip<1.471 and span<1.14,key+" scale from a rooted base")
    var faces=true
    var charts_hold=true
    for i in range(0,idx.size()-2,3):
        var a=idx[i]
        var b=idx[i+1]
        var c=idx[i+2]
        if mini(a,mini(b,c))<0 or maxi(a,maxi(b,c))>=xyz.size():
            faces=false
            break
        if charts[a]!=charts[b] or charts[b]!=charts[c]:charts_hold=false
        if (xyz[b]-xyz[a]).cross(xyz[c]-xyz[a]).length_squared()<1.0e-19:faces=false
    check(faces,key+" faces have area")
    check(charts_hold,key+" no crossed atlas cells")
    if key in ["bent","hay","rush"]:
        check(types.size()==1 and -1 in types and xyz.size()>=94 and tip>.49,key+" full geometry")
    if key in ["oat","spike"]:
        check(-1 in types and types.size()>=3 and tip>.73,key+" stems and panicles")
        var joined=0
        for i in range(0,xyz.size()-1):
            if charts[i]<16 or charts[i+1]!=charts[i] or uv[i].y>.001 or uv[i+1].y<.999:continue
            if not is_equal_approx(uv[i].z,2.*(1.+charts[i])):continue
            var hinge=xyz[i].lerp(xyz[i+1],.5)
            for j in range(i):
                if charts[j]!= -1 or charts[j+1]!= -1 or uv[j].y>.001 or uv[j+1].y<.999:continue
                if uv[j].w!=uv[i].w or uv[j].x!=uv[i].x:continue
                if hinge.distance_squared_to(xyz[j].lerp(xyz[j+1],.5))<1.0e-9:
                    joined+=1
                    break
        check(joined==(4 if key=="oat" else 6),key+" sprays and stalk share hinge, colour and bend")
    if key in ["moss","litter","sorrel"]:
        check(types.size()>=2 and tip<.32,key+" ground layer")
    if key in ["fringe","upland"]:
        check(types.size()==2 and tip>.747 and span>.61 and idx.size()<=12,key+" broad interlocked sprays")
    if key in ["meadow","lite"]:
        check(types.size()>=2 and tip>.57,key+" compound blades")

func profiles():
    var atlas=Turf.ATLAS.get_image()
    check(atlas.get_size()==Vector2i(2048,2048) and atlas.has_mipmaps(),"continuous distance filtering")
    if atlas.is_compressed():atlas.decompress()
    var exposed={}
    for cell in 32:
        var open=0
        var solid=0
        var relief=0.
        var origin=Vector2i((cell%8)*256,(cell>>3)*512)
        for y in range(8,503,8):
            for x in range(8,247,5):
                var p=atlas.get_pixelv(origin+Vector2i(x,y))
                if p.a<.081:open+=1
                if p.a>.59:
                    solid+=1
                    relief=maxf(relief,p.r)
        check(open>320 and solid>71 and relief>.529,"coverage and relief in chart "+str(cell))
        exposed[solid]=true
    check(exposed.size()>22,"distinct silhouettes")

# Test the *omitted* cells against the shader's fades, including any
# diagonal camera shift, rather than reproducing the CPU cutoffs.
func coverage(i:int,tier:int,raw:PackedFloat32Array)->bool:
    var layout=Turf.PLANTING[i][tier]
    var radius=ceili(layout.y/layout.x)+3
    var span=2*radius+1
    var planted=PackedByteArray()
    planted.resize(span*span)
    var last=-1
    for j in range(0,raw.size(),16):
        var at=(int(raw[j+11])+radius)*span+int(raw[j+3])+radius
        if at<=last:return false
        last=at
        planted[at]=1
    var half_cell=(.5+.5*1.179)*layout.x
    var previous=Turf.PLANTING[0 if i==9 else 9][tier].y if i>=9 else .0
    var fade_start=(.709 if i==0 or i>=9 else .642)*layout.y
    var fade_end=layout.y-.681*layout.x
    var limit=1.14 if i==7 else 1.
    for z in range(radius+1):
        for x in range(radius+1):
            var row=(z+radius)*span+radius
            var other=(radius-z)*span+radius
            var count=planted[row+x]+planted[row-x]+planted[other+x]+planted[other-x]
            if count==4:continue
            if count:return false
            var point=Vector2(x,z)*layout.x
            var near=(point-Vector2.ONE*half_cell).max(Vector2.ZERO).length()
            var far=(point+Vector2.ONE*half_cell).length()
            var mask=limit*(1.-smoothstep(fade_start,fade_end,near))
            if previous>0.:mask*=smoothstep(.598,.846,far/previous)
            if mask>.06499:return false
    return true

func lattice():
    material.shader=GrassShader
    main.material_override=material
    add_child(main)
    garden.prepare(self,main,material)
    check(material.get_shader_parameter("tussocks")==Turf.ATLAS,"grass shader uses imported atlas")
    var child_count=garden.nodes.size()
    check(child_count==Turf.NAMES.size(),"shared grass layers")
    var previous=0
    for tier in 3:
        garden.quality(tier)
        var cost=0
        for i in garden.nodes.size():
            var node=garden.nodes[i]
            var mm=node.multimesh
            var layout=Turf.PLANTING[i][tier]
            var amount=mm.instance_count
            cost+=amount*mm.mesh.surface_get_array_index_len(0)/3
            check(mm.use_custom_data and node.material_override==material and amount>36,"binding "+str(i))
            var nth=amount>>1
            var raw=mm.buffer
            check(coverage(i,tier,raw),"conservative planting "+str(i)+" at "+str(tier))
            check(raw[nth*16+3]==0. and raw[nth*16+11]==0. and raw[0]==1. and raw[5]==1. and raw[10]==1. and raw[11]<0. and raw[(amount-1)*16+11]>0.,"observer anchor "+str(i))
            check(is_equal_approx(layout.x,raw[12]) and is_equal_approx(layout.y,raw[13]) and is_equal_approx(float(i),raw[14]),"spacing "+str(i))
            if i>=9:
                var prior=Turf.PLANTING[0 if i==9 else 9][tier].y
                check(is_equal_approx(raw[15],prior) and layout.y>prior*1.57,"overlapping bands "+str(i))
                var inner=INF
                for k in amount:
                    var d=Vector2(raw[k*16+3],raw[k*16+11]).length()
                    if d>.0001:inner=minf(inner,d*layout.x)
                check(inner>prior*.171 and inner<prior*.602,"hollow centre and continuous cover "+str(i))
                if i==10:check(layout.y>[60.,90.,110.][tier],"hillside reach")
            check(mm.custom_aabb.has_point(Vector3(Wild.HALF,14.,-Wild.Z0)) and mm.custom_aabb.has_point(Vector3(-Wild.HALF,14.,Wild.SPAN-Wild.Z0)),"world coverage "+str(i))
        check(cost>previous and cost<[89000,350000,730000][tier],"quality budget "+str(cost))
        previous=cost
        var original=main.multimesh
        garden.quality(tier)
        check(main.multimesh==original,"steady quality is cheap")
    var cam=Camera3D.new()
    add_child(cam)
    cam.fov=41.
    for quarter in 4:
        cam.rotation=Vector3(-.146,quarter*PI*.5,.0)
        var back=cam.basis.z
        cam.position=Vector3(.0,3.2,.0)+back*8.7
        garden.frame(Vector2.ZERO,cam)
        var facing=Vector2(back.x,back.z).normalized()
        check(garden.axis.is_equal_approx(facing),"lattice turns toward the lens")
        var bounds=true
        var reduced=0
        for i in garden.nodes.size():
            var mm=garden.nodes[i].multimesh
            if mm.visible_instance_count<0 or mm.visible_instance_count>=mm.instance_count:continue
            var raw=mm.buffer
            var first=raw[mm.visible_instance_count*16+11]
            if first*raw[12]<11.8:bounds=false
            reduced+=(mm.instance_count-mm.visible_instance_count)*(mm.mesh.surface_get_array_index_len(0)/3)
        check(bounds and reduced>72000,"rear rows culled beyond wind and jitter")
    cam.rotation=Vector3(-PI*.5,.0,.0)
    garden.frame(Vector2.ZERO,cam)
    check(main.multimesh.visible_instance_count==-1,"overhead photograph uses full lattice")
    cam.queue_free()
    garden.quality(0)
    check(garden.nodes.size()==child_count and main.multimesh.mesh==garden.planting("lite"),"reuse after toggling quality")

func _ready():
    profiles()
    for name_id in Turf.NAMES:inspect(name_id)
    inspect("lite")
    lattice()
    print("Meadows ",passed+failed," checks, ",failed," failures")
    get_tree().quit(1 if failed else 0)
