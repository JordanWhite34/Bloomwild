extends Node
const Sculpt=preload("res://actors/sculpt.gd")
const Design=preload("res://simulation/designs.gd")
const Grafts=preload("res://simulation/grafts.gd")
const Shape=preload("res://simulation/part_shape.gd")
var checks=0
var failures=0

func check(ok:bool,label:String):
    checks+=1
    if ok:return
    failures+=1
    if failures<15:push_error(label)

func inspect_mesh(key:String):
    var n=999999
    for suffix in ["","_game","_light"]:
        var mesh=Wild.mesh_data("fauna","regalia_"+key+suffix)
        check(mesh.count<n and mesh.count>32,"detail progression "+key+suffix)
        n=mesh.count
        check(mesh.indices.size()%3==0,"whole faces "+key+suffix)
        var faults=0
        for j in range(0,mesh.count,5):
            var x:Vector3=mesh.xyz[j]
            var normal:Vector3=mesh.norm[j]
            var info:Vector4=mesh.joints[j]
            if not x.is_finite() or x.length()>2.21:faults+=1
            if not normal.is_finite() or absf(normal.length()-1.)>.004:faults+=1
            if not info.is_finite() or info.z<.0 or info.z>1.:faults+=1
        check(faults==0,"invalid vertices "+key+suffix+" "+str(faults))
        if key not in ["crest_antlers","armor","barbs","plates","scales","tail_club","tail_sting","wing_fins"]:continue
        # Test the closed return as well as the upper keratin, and include
        # soft tissue on the webbed fins and the underside of the sting.
        var total=0
        var reversed=0
        for i in range(0,mesh.indices.size(),3):
            var a:int=mesh.indices[i]
            var b:int=mesh.indices[i+1]
            var c:int=mesh.indices[i+2]
            var layer:float=mesh.joints[a].w
            if layer>3.5 and layer<6.5:total+=1
            var face:Vector3=(mesh.xyz[c]-mesh.xyz[a]).cross(mesh.xyz[b]-mesh.xyz[a])
            reversed+=int(face.dot(mesh.norm[a]+mesh.norm[b]+mesh.norm[c])<.0)
        check(total>100,key+suffix+" missing keratin geometry")
        check(reversed==0,key+suffix+" inward folds "+str(reversed))

func old_sites(s:Sculpt):
    for name in ["crown","ears","nape"]:
        if not s.organs.has(name):continue
        var segment=s.organs[name]
        var key=segment.key.trim_prefix("regalia_")
        var old=Wild.mesh_data("fauna",key)
        var members=old.indices.size()/3
        for q in [.11,.47,.82]:
            var idx=3*int(members*q)
            var ids=[old.indices[idx],old.indices[idx+1],old.indices[idx+2]]
            var d=Design.ornament("spikes",true,0)
            d.site={"key":key,"ids":ids,"mix":[.32,.21,.47],"surface":name,"flip":false,"parent":-1}
            var migrated=s.facial_mount(d)
            check(migrated.site.key==segment.key,"migrate "+key)
            check(d.site.key==key,"source changed "+key)
            for side in 2:
                var chosen=Grafts.native_frame(s,migrated,side)
                check(chosen and chosen[0].is_finite(),"invalid site "+key)
                if chosen:check(chosen[0].basis.is_conformal(),"normal frame "+key)

func variants():
    var names=["crown","ears","nape"]
    for crown in ["horn","antlers","cap","frills","ears"]:
        var g=Design.clean(Wild.book.base)
        g.form.crown=crown
        g.form.back="petals"
        g.earType="round" if crown=="ears" else "swept" if crown=="horn" else "point"
        g.crownSize=1.24
        g.ear=1.227
        g.earTilt=-.117
        g.quills=.617
        g.maneDensity=.713
        g.coatType="plumage"
        # Explicitly select this frill for the legacy crest geometry test.
        g.sensors="fans"
        g.decorations=[]
        g=Design.clean(g)
        var s=Sculpt.new()
        var model=s.run(g)
        old_sites(s)
        for name in names:
            if name=="crown" and crown=="ears":continue
            check(s.organs.has(name),"no "+name+" for "+crown)
            if not s.organs.has(name):continue
            var section=s.organs[name]
            check(section.key.begins_with("regalia_"),"old mesh "+section.key)
            var moved=0
            var weird=0
            for i in range(section.base,section.base+section.count,3):
                var j=4*i
                if not s.verts[i].is_finite() or not s.normals[i].is_normalized():weird+=1
                if s.weights[j]<0 or s.weights[j+1]<0 or absf(s.weights[j]+s.weights[j+1]-1.)>.00001:weird+=1
                if s.bones[j] not in [1,4,5] or s.bones[j+1] not in [1,4,5]:weird+=1
                if s.bones[j+1] in [4,5] and s.weights[j+1]>.527:moved+=1
            check(weird==0,"invalid bind "+section.key+" "+str(weird))
            if name=="ears":check(moved>=section.count*.07,"no auricle motion")
        for k in range(0,s.verts.size(),43):
            check(s.normals[k].is_normalized(),"nonunit normal "+crown)

func guides():
    for key in Shape.REGALIA:
        var piece=Design.ornament(key,true,0)
        Shape.preset(piece,"Fork")
        var shape=Shape.new(piece)
        for prior in [false,true]:
            var code=("detail_" if prior else "regalia_")+key
            var mesh=Wild.mesh_data("fauna",code)
            var tri=3*int(mesh.indices.size()/6)
            var ids=[mesh.indices[tri],mesh.indices[tri+1],mesh.indices[tri+2]]
            var sample=Vector3.ZERO
            var mix=[.33,.25,.42]
            for j in 3:sample+=mix[j]*shape.map(mesh.xyz[ids[j]]).origin
            var guide={"key":key,"ids":ids,"mix":mix}
            if not prior:guide.regalia=true
            var loc=shape.triangle(guide)
            check(loc and loc[0].distance_to(sample)<.0001,"triangle "+code)
            var value={"parent":0,"at":[.021,.035,.0],"normal":[.0,1.,.0],"axis":[.0,.0,1.],
                "weights":[.0,.0,.0],"guide":guide}
            var loaded=Grafts.clean(JSON.parse_string(JSON.stringify(value)),1)
            check(loaded and loaded.has("guide"),"guide rejected "+code)
            if loaded and loaded.has("guide"):
                check(loaded.guide.get("regalia",false) != prior,"wrong lookup after save "+code)
                check(shape.triangle(loaded.guide)[0].distance_to(sample)<.0001,"lost contact "+code)

func _ready():
    if not Wild.test_run:
        get_tree().quit(2)
        return
    for key in Shape.REGALIA:inspect_mesh(key)
    for key in ["crest_cap","crest_antlers","crest_horn","crest_frills","nape"]:inspect_mesh(key)
    for ears in ["short","tall"]:
        for shape in ["round","point","swept"]:inspect_mesh("ears_"+ears+"_"+shape)
    variants()
    guides()
    print(checks," crest and skin display checks, ",failures," failures")
    get_tree().quit(0 if failures==0 else 1)
