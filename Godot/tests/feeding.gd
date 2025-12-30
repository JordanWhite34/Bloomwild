extends Node
const Sculpt=preload("res://actors/sculpt.gd")
const Grafts=preload("res://simulation/grafts.gd")
const Designs=preload("res://simulation/designs.gd")
const Beast=preload("res://actors/beast.gd")
var checks=0
var failures=0
var animal

func check(ok:bool,label:String):
    checks+=1
    if ok:return
    failures+=1
    if failures<11:push_error(label)

func mouths(kind:String):
    var g=Designs.clean(Wild.book.base)
    g.form.crown="bare"
    g.form.mouth=kind
    g.nose="nares"
    g.quills=.0
    g.decorations=[]
    var model=Sculpt.new()
    var skin=model.run(g)
    animal.install(skin)
    check(model.organs.has("organ"),kind+" carrier")
    var source=model.organs.organ
    check(source.key=="feeding_"+kind,kind+" new model")
    var rows:Dictionary={}
    var bad:=0
    for i in range(source.base,source.base+source.count):
        if not model.verts[i].is_finite() or not model.normals[i].is_normalized():bad+=1
        var j:=4*i
        rows[model.bones[j]]=true
        if model.weights[j+1]>.001:rows[model.bones[j+1]]=true
        if model.weights[j]<0 or model.weights[j+1]<0 or absf(model.weights[j]+model.weights[j+1]-1.)>.00001:bad+=1
    check(bad==0,kind+" invalid mesh")
    for j in [1,3,45] if kind!="borer" else [1,3,40,41]:
        check(j in rows,kind+" missing hinge "+str(j))
    if kind=="sip":
        for j in [42,43,44]:check(j in rows,kind+" missing trunk "+str(j))
    if kind in ["shears","raker"]:
        for j in [40,41]:check(j in rows,kind+" missing mandible "+str(j))
    for j in range(18):
        var t=j/17.
        animal.bite=sin(PI*t)
        animal.call_amt=.843*maxf(.0,cos(PI*t))
        animal.animate(1.103+1.01*t)
        for i in rows:check(animal.pose[i].is_finite(),kind+" invalid pose")
    var d=Designs.ornament("barbs",true,0)
    d.zone="head"
    var old=Wild.mesh_data("fauna","rostrum_"+kind)
    d.site={"surface":"organ","key":"rostrum_"+kind,"ids":[old.indices[0],old.indices[1],old.indices[2]],
        "mix":[.11,.63,.26],"parent":-1,"flip":false}
    var mapped=model.facial_mount(d)
    check(mapped.site.key==source.key,kind+" remapped model")
    check(d.site.key!=mapped.site.key,kind+" immutable design")
    check(not Grafts.native_frame(model,mapped,0).is_empty(),kind+" legacy mount")
    g.decorations=[d]
    if kind in Wild.Faces.DIETS:
        var extra=Designs.ornament(kind,true,1)
        extra.zone="body"
        g.decorations.append(extra)
    var clean=Designs.clean(JSON.parse_string(JSON.stringify(g)))
    for level in [1,2]:
        var m=Sculpt.new()
        var data=m.run(clean,level)
        animal.install(data)
        animal.bite=.72
        animal.animate(.71)
        for pair in m.r.mounts:
            for mount in pair:check(mount.is_finite(),kind+" placed mouth")
        for pose in animal.pose:check(pose.is_finite(),kind+" invalid additional pose")

func _ready():
    if not Wild.test_run:
        get_tree().quit(2)
        return
    animal=Beast.new()
    add_child(animal)
    for kind in Sculpt.FEEDING:mouths(kind)
    animal.queue_free()
    print(checks," feeding organ checks, ",failures," failures")
    get_tree().quit(0 if failures==0 else 1)
