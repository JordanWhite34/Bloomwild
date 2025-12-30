extends RefCounted
# Two exposed cataracts cross a high ridge on the expanded world. These
# coordinates are metres on the new survey, independent of river relocation.
const Sheet=preload("res://shaders/cataract.gdshader")
const Drift=preload("res://shaders/spindrift.gdshader")
const PARTS=["Sills","Curtain","Shingle","Lace","Vista","Vapour"]
const Streams=preload("res://simulation/streams.gd")
var groups=[]
var surface=ShaderMaterial.new()
var lace=ShaderMaterial.new()
var vista=ShaderMaterial.new()
var drift=ShaderMaterial.new()

static func nearest(p:Vector2)->Vector2:
    var nearest_point=Vector2.INF
    var distance=INF
    if not Streams.runs:Streams.setup()
    for site in Streams.falls:
        if not site.bounds.grow(89.).has_point(p):continue
        var course:PackedVector2Array=site.path
        var end=course.size()-1
        for i in range(0,end,9):
            var foot=Geometry2D.get_closest_point_to_segment(p,course[i],course[mini(end,i+9)])
            var sq=p.distance_squared_to(foot)
            if sq<distance:
                nearest_point=foot
                distance=sq
    return nearest_point

func setup(parent:Node3D,stone:ShaderMaterial,read_model:Callable):
    for mat in [surface,lace,vista,drift]:
        mat.shader=Drift if mat==drift else Sheet
        mat.set_shader_parameter("grain",Wild.noise_map())
        mat.render_priority=6 if mat==drift else 4 if mat==lace else 3
        if mat!=drift:
            mat.set_shader_parameter("water_layer",2 if mat==vista else 1 if mat==lace else 0)
    for site in Streams.falls:
        var root=Node3D.new()
        root.name=site.title
        parent.add_child(root)
        var path="res://art/spindrift/"+site.id+".dat"
        var row=read_model.call(path,root,PARTS,[stone,surface,stone,lace,vista,drift])
        if row.size()!=PARTS.size():continue
        var center=row[1].get_aabb().get_center()
        for i in [1,3,4]:row[i].set_instance_shader_parameter(&"bed_center",center)
        row[5].extra_cull_margin=22.
        row[4].extra_cull_margin=2.2
        groups.append(row)

func quality(weather):
    var reach=164. if weather.high_quality else 133. if weather.advanced else 109.
    for row in groups:
        # Both levels are visible during the short optical crossfade. Only
        # two objects per visible waterfall are submitted from the valley.
        for i in row.size():
            var part=row[i]
            part.visibility_range_end=[reach+4.,reach+5.,reach*.661,reach*.737,784.,645.][i]
            part.visibility_range_begin=reach-55. if i==4 else .0
            part.visibility_range_end_margin=1.61
            part.visibility_range_begin_margin=1.61
            if i==0:part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if weather.advanced else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    for mat in [surface,lace,vista,drift]:
        mat.set_shader_parameter("detail",weather.advanced)
        mat.set_shader_parameter("reach",reach)

func advance(weather,t:float):
    for mat in [surface,lace,vista,drift]:
        mat.set_shader_parameter("clock",t)
        mat.set_shader_parameter("breeze",weather.breeze)
        mat.set_shader_parameter("sun",weather.direction)
        mat.set_shader_parameter("lightning",weather.lightning)
