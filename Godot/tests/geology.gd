extends Node
# Verify the delivered BIO and RUN meshes through the production loaders.
const Garden=preload("res://world/foliage.gd")
const Cascades=preload("res://world/cascades.gd")
var garden=Garden.new()
var water=Cascades.new()
var checks=0
var failed=0

func check(ok:bool,label:String):
    checks+=1
    if not ok:
        push_error("Geology check failed for "+label)
        failed+=1

func inspect(key:String)->int:
    var data=Wild.mesh_data("botany",key)
    var valid=not data.is_empty()
    check(valid,key+" load")
    if not valid:return 0
    var n=data.count
    var points:PackedVector3Array=data.xyz
    var normals:PackedVector3Array=data.norm
    var ix:PackedInt32Array=data.indices
    var uv:PackedVector4Array=data.joints
    var mineral=0
    var lower=INF
    var upper=-INF
    var top=-INF
    var foot=INF
    for i in n:
        var t=uv[i]
        var p=points[i]
        valid=valid and p.is_finite() and normals[i].is_normalized() and t.is_finite()
        top=maxf(top,p.y)
        foot=minf(foot,p.y)
        if t.z<-.93:
            mineral+=1
            valid=valid and t.y>=-.001 and t.y<=1.001 and t.z>-2. and is_zero_approx(t.x)
            lower=minf(lower,t.z)
            upper=maxf(upper,t.z)
    check(valid,key+" normals, coordinates and growth masks")
    check(mineral>4 and upper-lower>.018,key+" weathered surface")
    check(top>.001 and foot<-.001,key+" grounded")
    valid=ix.size()%3==0
    for i in ix:
        if i<0 or i>=n:valid=false
    check(valid,key+" topology")
    return ix.size()/3

func reach(node:MeshInstance3D):
    var name_id=str(node.get_parent().name)+" / "+str(node.name)
    var data=node.mesh.surface_get_arrays(0)
    var tint:PackedColorArray=data[Mesh.ARRAY_COLOR]
    var uv:PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
    var wet=.0
    var green=.0
    var shade=1.
    var valid=true
    for i in tint.size():
        var c=tint[i]
        wet=maxf(wet,c.r)
        green=maxf(green,c.b)
        shade=minf(shade,uv[i].x)
        if not (uv[i].is_finite() and c.r>=.0 and c.r<=1. and c.b>=.0 and c.b<=1.):valid=false
    check(valid and wet>.63 and green>.227 and shade<.48,name_id+" damp, lichen and ambient occlusion")
    check(node.material_override==water.stone,name_id+" shared film material")

func _ready():
    add_child(garden)
    add_child(water)
    water.setup()
    var mat=garden.kind_material("stone")
    check(mat.get_shader_parameter("rock")==true and mat.get_shader_parameter("relief_maps")==true,"mapped surface")
    for scan in ["strata","lichen"]:
        for suffix in ["diff","normal","arm"]:
            var key=scan+"_"+suffix
            check(mat.get_shader_parameter(key)!=null and mat.get_shader_parameter(key)==water.stone.get_shader_parameter(key),"shared scan "+key)
    var total=Vector4.ZERO
    for key in ["crags","slate","shale","tufa","sandstone","flint","basalt","spire","needle","hoodoos","vents"]:
        var near=inspect(key)
        var medium=inspect(key+"_far")
        var far=inspect(key+"_vista")
        var shade=inspect(key+"_shade")
        check(near>medium and medium>far and near*.38>shade,key+" decreases in cost")
        var a=garden.template(key).get_aabb()
        var b=garden.template(key+"_far").get_aabb()
        check(absf(a.end.y-b.end.y)<.211 and a.size.x>1.6 and a.size.z>1.6,key+" consistent upper ledge and footprint")
        total+=Vector4(near,medium,far,shade)
    check(total.x<68000 and total.y<7800 and total.z<4300 and total.w<20000,"aggregate triangle budget")
    for key in ["flora_rock","flora_scatter"]:
        var amount=inspect(key)
        check(amount<=340 and inspect(key+"_field")<amount*.54,key+" shingle budget")
    for group in water.batches:
        reach(group[0])
        reach(group[2])
    print("Geology ",checks," checks, ",failed," failures")
    get_tree().quit(1 if failed else 0)
