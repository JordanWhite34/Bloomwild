extends "res://tests/joint_hide.gd"
# A plume's root and tip form one brush address and bone pair. Verify
# this after real edits, at every distance, including unilateral dabs.
const Design=Origin.Design

func plumage(s:Sculpt,level:int)->float:
    var roots:=0
    var tips:=0
    var fields:=0
    var invalid:=0
    var split:=0
    var slot:=-1
    var longest:=.0
    for id in range(s.body_end,s.verts.size()):
        var i:int=id*4
        var layer:=roundi(s.rest[i+3])
        if layer<1 or layer>7 or s.atlas[i+3]<.548:continue
        var radius:=Vector2(s.atlas[i+1],s.atlas[i+2]).length()
        if radius<.999 or radius>1.401 or not s.verts[id].is_finite() or not s.normals[id].is_normalized():
            invalid+=1
        if radius<1.001 and s.atlas[i+3]<.60:
            roots+=1
            slot=i
        if slot<0:
            invalid+=1
            continue
        if layer>1:fields+=1
        if s.rest[i+3]!=s.rest[slot+3] or s.atlas[i]!=s.atlas[slot]:split+=1
        for j in 2:
            if s.bones[i+j]!=s.bones[slot+j] or s.weights[i+j]!=s.weights[slot+j]:split+=1
        if radius>1.399:
            tips+=1
            longest=maxf(longest,s.verts[id].distance_to(s.verts[slot/4+1]))
            if absf(s.atlas[i+3]-.731)>.0001:invalid+=1
    verify(roots>4 and tips==roots,"missing contour roots or tips")
    verify(s.r.ground_pairs==0 or fields>0,"missing thigh plumage")
    verify(split==0 and invalid==0,"split or invalid vane")
    verify(longest>.024 and longest<2.31,"improbable reach")
    print("Contour L",level," tufts ",roots," longest ",longest)
    return longest

func _ready():
    if not Wild.test_run:
        get_tree().quit(2)
        return
    var piper:=Origin.design("piper")
    var brush=Field.new()
    brush.load_model(piper)
    brush.mirror=false
    brush.dab(1,Vector2(.73,.36),Vector2(2.14,1.31),.82)
    brush.save(piper)
    var animal:=Beast.new()
    add_child(animal)
    for level in 3:
        var s:=Sculpt.new()
        animal.install(s.run(piper,level))
        verify(animal.material.get_shader_parameter("exposed_skin")==1,"piper pair")
        verify_socket(s)
        plumage(s,level)
    var longest:=.0
    for cut in [1.762,.23]:
        var clipped:=piper.duplicate(true)
        clipped.furLength=cut
        var s:=Sculpt.new()
        s.run(clipped,1,false,true)
        var reach:=plumage(s,1)
        if longest>0.:verify(reach<longest*.63,"clipping did not shorten plumes")
        longest=reach
    var mixed:=Origin.design("stalker")
    mixed.joints[1].sole="bird"
    mixed.caudal="rudder"
    animal.rebuild(Design.clean(mixed),1)
    verify(animal.material.get_shader_parameter("exposed_skin")==10,"mixed tail and limbs")
    animal.rebuild(Origin.design("littoral"),1)
    verify(animal.material.get_shader_parameter("exposed_skin")==8,"bare rudder")
    animal.rebuild(Origin.design("stalker"),1)
    verify(animal.material.get_shader_parameter("exposed_skin")==0,"stale skin after model swap")
    animal.free()
    print("Plumage ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)
