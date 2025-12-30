extends Node
# Guard hairs share the skinned coat's paint atlas. Exercise masks at
# every LOD, including limb, tail and head silhouettes and body-only rigs.
const Sculpt=preload("res://actors/sculpt.gd")
const Design=preload("res://simulation/designs.gd")
var checks=0
var errors=0

func require(ok:bool,label:String):
    checks+=1
    if ok:return
    if errors<18:push_error(label)
    errors+=1

func test_genome(g:Dictionary,label:String,detail:int):
    var s=Sculpt.new()
    var model=s.run(g,detail)
    var attr=model.mesh.surface_get_arrays(0)
    var uv:PackedVector2Array=attr[Mesh.ARRAY_TEX_UV]
    require(uv.size()==s.verts.size(),label+" UV layout")
    var root_count=0
    var end_count=0
    var first=-1
    var stems=0
    var fine=0
    var bad=0
    var invalid=0
    var farthest=.0
    var p=Vector3()
    var slot=-1
    for i in s.verts.size():
        var layer=s.rest[4*i+3]
        if layer<.5 or layer>7.5 or s.atlas[4*i+3]<.263:continue
        var xyz:Vector3=s.verts[i]
        if first<0:first=i
        if uv[i].x<=0. or not uv[i].is_finite() or not s.normals[i].is_normalized() or not xyz.is_finite():invalid+=1
        var radial=Vector2(s.atlas[4*i+1],s.atlas[4*i+2]).length()
        if radial<.999 or radial>2.001:invalid+=1
        var t=radial-1.
        if t<.001 and s.atlas[4*i+3]<.36:
            root_count+=1
            p=xyz
            slot=i
        if slot<0 or s.bones[4*i]!=s.bones[4*slot] or absf(s.weights[4*i]-s.weights[4*slot])>.00001:bad+=1
        if layer>1.5:stems+=1
        if t>.999:
            end_count+=1
            if i-slot<6:fine+=1
            farthest=maxf(farthest,xyz.distance_to(p))
            if absf(s.atlas[4*i+3]-.4)>.0001:bad+=1
    require(root_count==end_count and root_count>4,label+" root and tip mismatch")
    require((stems>0)==(s.r.ground_pairs>0),label+" leg hair")
    require(first>=s.body_end and s.fur_end>first and s.fur_end<s.verts.size(),label+" coat range")
    require(detail>0 or (fine>2 and fine<root_count),label+" fine hairs")
    require(invalid==0 and bad==0,label+" invalid vertices or split weights")
    require(farthest>.024 and farthest<2.31,label+" improbable length")
    print(label," L",detail," locks ",root_count," span ",farthest)
    return farthest

func _ready():
    if not Wild.test_run:
        get_tree().quit(2)
        return
    var sample=Design.clean(Wild.book.base)
    sample.coatType="fur"
    sample.furLength=1.452
    var long_span=test_genome(sample,"winter",0)
    sample.furLength=.36
    var short_span=test_genome(sample,"summer",0)
    require(short_span<long_span*.41,"summer length")
    for id in ["puffle","pipkin","drifter"]:
        var g=Design.clean(Wild.book.bestiary[id].look)
        g.coatType="fur"
        for lod in 3:test_genome(g,id,lod)
    sample.furLength=.962
    sample.form.feet="six"
    for lod in 3:test_genome(Design.clean(sample),"hexapod",lod)
    for j in sample.joints:j.mode="off"
    for lod in 3:test_genome(Design.clean(sample),"slink",lod)
    print(checks," guard hair checks, ",errors," errors")
    get_tree().quit(0 if not errors else 1)
