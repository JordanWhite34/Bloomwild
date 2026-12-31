extends Node3D

# Carry the forest past the last tree mesh. Every living tree has one
# card here, planted at its own root. shaders/woodline.gdshader hides
# those within reach of the mesh tiers, so the two never overlap.
const FORMS=["windthorn","rainfir","sough","reedfan","cragpine","rimepine"]
const CELL=Vector2i(128,256)
const SPAN=192.
var material:ShaderMaterial
var stands:Array[MultiMeshInstance3D]=[]
var total=0

# The strip of the mesh photographed on one card, padded so that a
# filtered edge stays inside its own cell.
static func frame(mesh:Mesh)->Rect2:
    var box=mesh.get_aabb()
    var reach=maxf(maxf(-box.position.x,box.end.x),maxf(-box.position.z,box.end.z))*1.05
    var tall=box.size.y*1.03
    return Rect2(-reach,box.position.y,reach*2.,tall)

# One entry per square, with the bounds and then every card's transform
# and form. The shader turns each card, so it stays upright here and
# keeps its width and height in the scale.
static func plan(garden)->Array:
    var frames=[]
    for form in FORMS:frames.append(frame(garden.template(form+"_sky")))
    var squares:Dictionary[Vector2i,Array]={}
    for prop in Wild.island.trees:
        var i=FORMS.find(prop.get("form"))
        if i<0 or prop.get("giant",false):continue
        var strip:Rect2=frames[i]
        var pose:Transform3D=prop.pose
        var size=pose.basis.x.length()
        var root=pose.origin+Vector3.UP*strip.position.y*size
        var wide=strip.size.x*size
        var tall=strip.size.y*size
        var box=AABB(root-Vector3(wide*.5,.0,wide*.5),Vector3(wide,tall,wide))
        var card=[Transform3D(Basis.from_scale(Vector3(wide,tall,wide)),root),i,fposmod(pose.basis.get_euler().y/PI,1.)]
        var square=Vector2i((Vector2(prop.x,prop.z)/SPAN).floor())
        if squares.has(square):
            squares[square][0]=squares[square][0].merge(box)
            squares[square][1].append(card)
        else:squares[square]=[box,[card]]
    return squares.values()

func setup(garden):
    material=ShaderMaterial.new()
    material.shader=preload("res://shaders/woodline.gdshader")
    material.set_shader_parameter("sheet",load("res://assets/materials/woodline.png"))
    material.set_shader_parameter("grain",Wild.noise_map())
    material.set_shader_parameter("forms",float(FORMS.size()))
    var quad=QuadMesh.new()
    quad.center_offset=Vector3(.0,.5,.0)
    for square in plan(garden):
        var batch=MultiMesh.new()
        batch.transform_format=MultiMesh.TRANSFORM_3D
        batch.use_custom_data=true
        batch.mesh=quad
        batch.instance_count=square[1].size()
        for i in batch.instance_count:
            var card=square[1][i]
            batch.set_instance_transform(i,card[0])
            batch.set_instance_custom_data(i,Color(card[1],card[2],.0,.0))
        batch.custom_aabb=square[0]
        var node=MultiMeshInstance3D.new()
        node.multimesh=batch
        node.material_override=material
        node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(node)
        stands.append(node)
        total+=batch.instance_count

# Use the same center and distance as the mesh cutoff in foliage.trees.
func follow(center:Vector2,extent:float,night:float):
    material.set_shader_parameter("center",center)
    material.set_shader_parameter("extent",extent)
    material.set_shader_parameter("night",night)
    for stand in stands:
        var box=stand.multimesh.custom_aabb
        var corner=(center-Wild.pos(box.position)).abs().max((center-Wild.pos(box.end)).abs())
        stand.visible=corner.length_squared()>extent*extent
