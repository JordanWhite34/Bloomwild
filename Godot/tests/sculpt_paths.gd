extends Node
const Sculpt=preload("res://actors/sculpt.gd")
const Colossus=preload("res://actors/colossus.gd")
const Beast=preload("res://actors/beast.gd")
const Grafts=preload("res://simulation/grafts.gd")
const Design=preload("res://simulation/designs.gd")
var total=0
var errors=0

func check(ok:bool,what:String):
    total+=1
    if ok:return
    if errors<25:push_error(what)
    errors+=1

func valid_mesh(s,label:String):
    var killed=0
    var hidden=0
    var split=0
    var regular=0
    var reversed=0
    var touching=INF
    for i in s.verts.size():
        var n:Vector3=s.normals[i]
        var p:Vector3=s.verts[i]
        if not p.is_finite() or not n.is_normalized():killed+=1
        var a:float=s.weights[4*i]
        var b:float=s.weights[4*i+1]
        if abs(a+b-1.)>.0001 or minf(a,b)<-.001:split+=1
        var layer:float=s.rest[4*i+3]
        if layer>7.5:touching=minf(touching,p.y)
        if layer<-.5 and layer>-3.5:hidden+=1
    check(killed==0,label+" invalid vertices "+str(killed))
    check(split==0,label+" invalid bindings "+str(split))
    check(hidden>0,label+" no face")
    check(s.indices.size()%3==0,label+" incomplete triangle")
    for i in range(0,s.indices.size(),3):
        var a:int=s.indices[i]
        var b:int=s.indices[i+1]
        var c:int=s.indices[i+2]
        if mini(mini(a,b),c)<0 or maxi(maxi(a,b),c)>=s.verts.size():
            check(false,label+" invalid index")
            break
        if s.rest[4*a+3]!=-7. or s.atlas[4*a+2]!=3.:continue
        var normal:Vector3=(s.verts[c]-s.verts[a]).cross(s.verts[b]-s.verts[a])
        if normal.length_squared()<.000000000001:continue
        regular+=1
        reversed+=int(normal.dot(s.normals[a]+s.normals[b]+s.normals[c])<0.)
    if regular>50:print("  ",label,": ",regular," plate triangles, ",reversed," folded at margins")
    # Fixed reference builds must all have a complete outward skin.
    # Include the curved lip on a short sacrum and all three Ridgeback LODs.
    check(regular>1000,label+" missing keratin geometry")
    check(reversed==0,label+" folded shell")

func attachments():
    var g=Design.clean(Wild.book.base)
    g.decorations=[]
    g.form.back="smooth"
    g.form.crown="frills"
    g.coatType="hide"
    g.quills=.811
    g.maneDensity=.866
    g.caudal="taper"
    var source=Sculpt.new()
    var original=source.run(g)
    valid_mesh(source,"assembled")
    var targets=["crown","nape","dorsal","tailshield"]
    var posts=[]
    for key in targets:
        check(source.organs.has(key),"missing "+key)
        for section in source.surfaces:
            if not section.has("organ") or section.organ.surface!=key:continue
            var tri=section.first+3*int(section.triangles/7)
            var factors=Vector3(.27,.41,.32)
            var mark=Grafts.native_hit(section.organ,-1,tri,original.data,factors,source.r)
            var d=Design.ornament("horns",true,g.decorations.size())
            d.merge(mark,true)
            g.decorations.append(d)
            var pos=Vector3.ZERO
            for k in 3:pos+=source.verts[source.indices[tri+k]]*factors[k]
            posts.append(pos)
    var clean=Design.clean(JSON.parse_string(JSON.stringify(g)))
    check(clean.decorations.size()==targets.size(),"carrier count")
    for i in clean.decorations.size():
        check(clean.decorations[i].get("site",{}).get("surface")==targets[i],"preserve site "+targets[i])
    for level in 3:
        var made=Sculpt.new().run(clean,level)
        for i in clean.decorations.size():
            var pos:Vector3=made.rig.mounts[i][0].origin
            check(pos.distance_to(posts[i])<.0014,"carrier drift "+targets[i]+" LOD "+str(level))
            check(made.rig.mounts[i][1].is_finite(),"mirror "+targets[i])
    clean.quills=.0
    clean.form.crown="bare"
    var bare=Sculpt.new()
    bare.run(clean)
    for key in targets:check(not bare.organs.has(key),"bare retains "+key)
    for pair in bare.r.mounts:
        for m in pair:check(m.is_finite(),"fallback attachment")
    clean.form.back="plates"
    clean.caudal="none"
    var stub=Sculpt.new()
    stub.run(clean)
    check(stub.organs.has("dorsal") and not stub.organs.has("tailshield"),"stub sockets")
    valid_mesh(stub,"short tail")

func ridgeback():
    var g=Colossus.genome()
    check(g.form.feet=="six" and g.colossus,"body plan")
    var previous=INF
    for level in 3:
        var s=Sculpt.new()
        var specimen=s.run(g,level)
        var rig=specimen.rig
        check(rig.legs.size()==6,"all six feet")
        check(specimen.polys<previous,"detail progression")
        previous=specimen.polys
        valid_mesh(s,"epic "+str(level))
        var b=Beast.new()
        add_child(b)
        b.install(specimen)
        var lifts=0
        for j in 32:
            b.phase=j*TAU/16.
            b.walking=.0 if j<3 else 1.
            b.run=.834 if j>=17 else .0
            b.call_amt=1. if j==2 else .0
            b.bite=1. if j==1 else .0
            b.animate(j*.088)
            for node in b.pose:check(node.is_finite(),"bad pose")
            var grounded=0
            for i in 6:
                var leg=rig.legs[i]
                var toe=b.pose[18+i]*leg.foot
                var altitude=toe.y-leg.foot.y
                if altitude<.001:grounded+=1
                else:lifts+=1
                check(altitude>-.001,"toe below ground")
            if j<3:check(grounded==6,"neutral base")
            if j>=3 and j<16:check(grounded>=2,"gait")
        check(lifts>=39,"stepping")
        b.free()

func _ready():
    attachments()
    ridgeback()
    print("Anatomical checks: ",total,"  failures ",errors)
    get_tree().quit(int(errors!=0))
