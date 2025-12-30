extends RefCounted

# Preserve the same surface and wind attributes on a find in the grass
# and when a companion brings it home in its jaws.
static func build(key:String)->ArrayMesh:
    var info=Wild.vertex_data("botany",key)
    var a=[]
    a.resize(Mesh.ARRAY_MAX)
    if info.has("rgba"):
        a[Mesh.ARRAY_COLOR]=info.rgba
        a[Mesh.ARRAY_TEX_UV]=info.uv
        a[Mesh.ARRAY_TEX_UV2]=info.uv2
    else:authoring_charts(a,info)
    a[Mesh.ARRAY_VERTEX]=info.xyz
    a[Mesh.ARRAY_NORMAL]=info.norm
    a[Mesh.ARRAY_INDEX]=info.indices
    var mesh=ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
    return mesh

# Fresh exports from the Blender text blocks work before the packing step.
static func authoring_charts(a:Array,info:Dictionary):
    var colors=PackedColorArray()
    var coords=PackedVector2Array()
    var botany=PackedVector2Array()
    botany.resize(info.count)
    colors.resize(info.count)
    coords.resize(info.count)
    var fixed:PackedVector3Array=info.fixed
    var joints:PackedVector4Array=info.joints
    for i in info.count:
        var c=fixed[i]
        var j=joints[i]
        colors[i]=Color(c.x,c.y,c.z)
        coords[i]=Vector2(j.x,j.w)
        botany[i]=Vector2(j.y,j.z)
    a[Mesh.ARRAY_COLOR]=colors
    a[Mesh.ARRAY_TEX_UV]=coords
    a[Mesh.ARRAY_TEX_UV2]=botany
