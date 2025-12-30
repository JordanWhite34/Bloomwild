extends "res://tests/feeding.gd"
# Verify the slider against each Blender-authored tooth and the corresponding
# hinge at each level of detail. Also cover the four toothless bills.
var sockets=0
var frames=0
func piece(g:Dictionary,level:int):
    var s=Sculpt.new()
    var r=s.rig_only(g,level)
    s.part("feeding_"+g.form.mouth,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*r.size),r.head),{"face":"organ"})
    return s

func verify(kind:String,level:int):
    var g=Designs.clean(Wild.book.base)
    g.form.mouth=kind
    g.decorations=[]
    g.nose="none"
    if kind=="shears":g.cranium="insect"
    elif kind=="raker":g.cranium="flat"
    elif kind=="borer":g.cranium="adze"
    var label="%s L%d "%[kind,level]
    var raw=Wild.mesh_data("fauna","feeding_"+kind+["","_game","_light"][level])
    g.fangLength=.42
    var small=piece(g,level)
    g.fangLength=1.
    var regular=piece(g,level)
    g.fangLength=1.78
    var large=piece(g,level)
    check(small.verts.size()==raw.xyz.size() and regular.verts.size()==small.verts.size() and large.verts.size()==small.verts.size(),label+"vertex order")
    check(small.indices==large.indices and small.indices==regular.indices,label+"topology")
    check(small.bones==large.bones and small.weights==large.weights,label+"weights")
    var roots={}
    var plates=0
    var altered=0
    var tongue_short=-INF
    var tongue_long=-INF
    var errors=0
    for j in raw.xyz.size():
        var corner:float=raw.joints[j].w
        if not small.verts[j].is_finite() or not small.normals[j].is_normalized() or not large.verts[j].is_finite() or not large.normals[j].is_normalized():errors+=1
        if corner>=1. and corner<2.:
            var root_cap=roundi((corner-1.)*32768.)
            roots[root_cap]=true
            if small.atlas[4*j+3]>.125:errors+=1
        elif corner>2047.99:
            plates+=1
            if small.rest[j*4+3]!=-7. or small.atlas[j*4+2]!=4. or small.atlas[j*4+3]<3.71:errors+=1
            if small.verts[j]!=large.verts[j]:errors+=1
        elif corner>3.99:
            if small.verts[j].distance_to(large.verts[j])>.00035:altered+=1
        elif kind=="pick" and int(raw.joints[j].x)==45:
            tongue_short=maxf(tongue_short,small.verts[j].z)
            tongue_long=maxf(tongue_long,large.verts[j].z)
        elif small.verts[j]!=large.verts[j]:
            errors+=1
    check(errors==0,label+"unexpected deformations "+str(errors))
    if kind in ["beak","nut","sieve","pick"]:
        if kind=="pick":
            var short_tip=small.r.head.z+small.r.head_span*small.r.size
            var long_tip=large.r.head.z+large.r.head_span*large.r.size
            check(tongue_short<tongue_long and tongue_short<short_tip and tongue_long<long_tip,label+"tongue exposure")
        check(roots.is_empty() and altered>32,label+"bill responds to "+Wild.Faces.dental_label(g))
        return
    check(roots.size()>1,label+"no teeth")
    if kind in ["shears","raker"]:check(plates>120,label+"mandible")
    sockets+=roots.size()
    var actor=Beast.new(false)
    add_child(actor)
    actor.g=g
    actor.r=large.r
    actor.pose.resize(Wild.BONE_NAMES.size()+large.r.joint_count)
    actor.pose.fill(Transform3D.IDENTITY)
    actor.browser.fit(actor.r)
    for k in roots:
        var a:Vector3=small.verts[k]
        var b:Vector3=regular.verts[k]
        var c:Vector3=large.verts[k]
        check(a==b and b==c,label+"root shifts")
        var shorter=a.distance_to(small.verts[k+1])
        var neutral=b.distance_to(regular.verts[k+1])
        var longer=c.distance_to(large.verts[k+1])
        check(shorter<neutral*.951 and longer>neutral*1.056,label+"growth at "+str(k))
        check(large.bones[4*k]==large.bones[4*k+4],label+"hinge")
    for i in 12:
        actor.relax()
        actor.bite=sin(.2856*i)
        actor.call_amt=.23*maxf(.0,cos(.5712*i))
        actor.animate(i*.143+.406)
        # Remove the parent head's inherited breath/age scaling before
        # testing the local hinge. The jaw itself only rotates.
        var head_inv=actor.pose[1].affine_inverse()
        for k in roots:
            var p=head_inv*actor.pose[large.bones[4*k]]
            var a:Vector3=large.verts[k]
            var b:Vector3=large.verts[k+1]
            check(absf((p*a).distance_to(p*b)-a.distance_to(b))<.000012,label+"bite")
            frames+=1
    actor.queue_free()

func _ready():
    if not Wild.test_run:
        get_tree().quit(2)
        return
    for kind in Sculpt.FEEDING:
        for level in 3:verify(kind,level)
    print(sockets," roots, ",frames," hinge samples")
    print("Dentition ",checks," checks, ",failures," failures")
    get_tree().quit(0 if failures==0 else 1)

