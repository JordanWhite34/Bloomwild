extends RefCounted
# Each layer has a permanent lattice in local metres. Only the material
# follows the lens. The same world cell, seed and plant are recovered on a
# return visit, including after walking backwards or taking a photograph.
const Form=preload("res://world/flora_mesh.gd")
const ATLAS=preload("res://assets/materials/tussocks.png")
const NAMES=["meadow","bent","rush","hay","oat","spike","moss","litter","sorrel","fringe","upland"]
# Ground spacing and stand radius for Performance, Balanced and High modes.
const PLANTING=[
    [Vector2(.437,14.6),Vector2(.298,18.7),Vector2(.254,24.5)],
    [Vector2(.82,3.43),Vector2(.549,5.13),Vector2(.47,6.31)],
    [Vector2(.803,3.27),Vector2(.599,4.89),Vector2(.513,6.31)],
    [Vector2(.831,3.24),Vector2(.687,4.83),Vector2(.591,6.25)],
    [Vector2(1.78,5.11),Vector2(1.329,8.97),Vector2(1.314,11.2)],
    [Vector2(1.57,5.11),Vector2(1.457,8.81),Vector2(1.297,11.3)],
    [Vector2(.596,3.17),Vector2(.429,4.49),Vector2(.381,5.86)],
    [Vector2(1.079,3.16),Vector2(.887,4.76),Vector2(.76,6.14)],
    [Vector2(.913,3.09),Vector2(.741,4.32),Vector2(.624,5.28)],
    [Vector2(1.41,36.1),Vector2(.954,51.4),Vector2(.798,63.2)],
    [Vector2(2.37,62.4),Vector2(1.762,94.8),Vector2(1.558,119.3)]]
var nodes:Array[MultiMeshInstance3D]=[]
var meshes={}
var level=-1
var rows:Array[PackedInt32Array]=[]
var field_material:ShaderMaterial
var axis=Vector2.DOWN

func prepare(owner:Node3D,grass:MultiMeshInstance3D,material:ShaderMaterial):
    field_material=material
    material.set_shader_parameter("tussocks",ATLAS)
    nodes.append(grass)
    for i in range(1,NAMES.size()):
        var row=MultiMeshInstance3D.new()
        row.name="Tussock "+NAMES[i]
        row.material_override=material
        row.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        owner.add_child(row)
        nodes.append(row)

func planting(key:String)->ArrayMesh:
    if key not in meshes:meshes[key]=Form.build("tussock_"+key)
    return meshes[key]

func quality(next:int):
    if next==level:return
    level=next
    rows.clear()
    var span=Wild.SPAN+4.
    var bounds=AABB(Vector3(-Wild.HALF-2.,-72.,-Wild.Z0-2.),Vector3(span,960.,span))
    for i in nodes.size():
        var layout=PLANTING[i][level]
        var kind="lite" if not i and not level else NAMES[i]
        var mesh=planting(kind)
        var field=MultiMesh.new()
        field.transform_format=MultiMesh.TRANSFORM_3D
        field.use_custom_data=true
        field.mesh=mesh
        var spacing=layout.x
        var extent=layout.y
        var n=ceili(extent/spacing)+1
        # Keep every cell that can ever draw a blade. The camera snaps by
        # half a cell and the shader moves roots by at most .5895 per axis.
        # Test their entire travel square against both fades. At .854 of the
        # outer smoothstep the remaining mask is < .058, below the shader's
        # .065 cutoff. Litter has 1.14x gain so use a later cutoff there.
        var begin=extent/spacing*(.709 if not i or i>=9 else .642)
        var outer=lerpf(begin,extent/spacing-.681,.868 if i==7 else .854)
        var high=outer*outer
        var low=.0
        if i>=9:
            var prior=PLANTING[0 if i==9 else 9][level].y
            low=pow(.598*prior/spacing,2.)
        var nearest=PackedFloat32Array()
        var farthest=PackedFloat32Array()
        for a in n+1:
            nearest.append(pow(maxf(.0,a-1.1),2.))
            farthest.append((a+1.1)*(a+1.1))
        var roots=PackedVector2Array()
        var prefix=PackedInt32Array([0])
        for z in range(-n,n+1):
            var az=absi(z)
            var room=n*n-z*z
            for x in range(-n,n+1):
                if x*x>room:continue
                var ax=absi(x)
                if nearest[ax]+nearest[az]>=high:continue
                if farthest[ax]+farthest[az]<low and (x or z):continue
                roots.append(Vector2(x,z))
            prefix.append(roots.size())
        rows.append(prefix)
        field.instance_count=roots.size()
        var entries=PackedFloat32Array()
        entries.resize(roots.size()*16)
        for j in roots.size():
            var row=j*16
            entries[row]=1.
            entries[row+3]=roots[j].x
            entries[row+5]=1.
            entries[row+10]=1.
            entries[row+11]=roots[j].y
            entries[row+12]=spacing
            entries[row+13]=extent
            entries[row+14]=float(i)
            entries[row+15]=PLANTING[0 if i==9 else 9][level].y if i>=9 else .0
        field.buffer=entries
        field.custom_aabb=bounds
        nodes[i].multimesh=field

# The square lattice is invariant under quarter-turns. Arrange the near
# rows at the *end* of the instance buffer, then hide whole rows beyond
# the camera. A corner looking backwards or a nonstandard lens keeps the
# full disk. Changing direction never moves an individual plant.
func frame(observer:Vector2,camera:Camera3D):
    var full=camera==null or camera.projection!=Camera3D.PROJECTION_PERSPECTIVE
    var behind=INF
    if not full:
        var rect=camera.get_viewport().get_visible_rect()
        var pose=camera.get_camera_transform()
        var back=Vector2(pose.basis.z.x,pose.basis.z.z)
        var turn=Vector2(signf(back.x),.0) if absf(back.x)>absf(back.y) else Vector2(.0,signf(back.y))
        var away=Vector3(turn.x,.0,turn.y)
        var corners=[rect.position,rect.end,Vector2(rect.end.x,rect.position.y),Vector2(rect.position.x,rect.end.y)]
        for point in corners:
            if camera.project_ray_normal(point).dot(away)>-.001:
                full=true
                break
        if not full:
            behind=(Vector2(pose.origin.x,pose.origin.z)-observer).dot(turn)
            if axis!=turn:
                axis=turn
                field_material.set_shader_parameter("meadow_axis",axis)
    for i in nodes.size():
        var mm=nodes[i].multimesh
        var visible=-1
        if not full:
            var spacing=PLANTING[i][level].x
            var prefix=rows[i]
            # A snapped centre and the jitter within a cell can add up to
            # 1.09 times the spacing. Cover the full lean, gust and width.
            var margin=3.14+spacing*(2.89 if i>=9 else 1.091)
            var cut=ceili((behind+margin)/spacing)+(prefix.size()>>1)
            if cut<prefix.size()-1:visible=prefix[maxi(0,cut)]
        if mm.visible_instance_count!=visible:mm.visible_instance_count=visible
