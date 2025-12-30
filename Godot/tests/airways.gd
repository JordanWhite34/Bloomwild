extends "res://tests/contour_fit.gd"
const Grafts=preload("res://simulation/grafts.gd")
const Muzzle=preload("res://actors/muzzle.gd")
const Colossus=preload("res://actors/colossus.gd")

func profile(g:Dictionary,lod:int=0):
    var s=Sculpt.new()
    s.g=g
    s.f=g.form
    s.r=Sculpt.Physique.new(g)
    s.coat=Wild.color3(g.form.coat)
    s.belly=Wild.color3(g.form.belly)
    s.accent=Wild.color3(g.form.accent)
    s.lod=lod
    return s

func structure(loop:int,g:Dictionary):
    var v=profile(g)
    var nose="airways_nose_"+g.nose
    var own=v.r.nasal_fit
    for j in 3:
        var key:String=nose+["","_game","_light"][j]
        var raw=Wild.mesh_data("fauna",key)
        check(raw.count>120,key+" missing detail")
        check(raw.indices.size()/3>raw.count,key+" incomplete")
        for i in range(loop%19,raw.count,29):
            var p=raw.xyz[i]
            var fitted=Muzzle.chamber(v.r,p)
            check(fitted.is_finite() and fitted.length()<2.75,key+" unstable fitting")
            check(raw.norm[i].is_normalized(),key+" normal")
            check(raw.joints[i].x==1.,key+" joint")
        var next=g.duplicate(true)
        next.organScale=.54
        var smaller=profile(next)
        var p=Vector3(.1,.029,.319)
        check(own.basis.determinant()>smaller.r.nasal_fit.basis.determinant(),key+" scale")
        check(Muzzle.chamber(v.r,p).distance_to(Muzzle.chamber(smaller.r,p))>.004,key+" nose adjustment")

func fitting(g:Dictionary,level:int):
    var a=profile(g,level)
    var b=profile(pushed(g,51),level)
    for part in ["cheeks","nosebridge"]:
        var offset=a.verts.size()
        Muzzle.drape(a,part)
        Muzzle.drape(b,part)
        var mesh=Wild.mesh_data("fauna","airways_"+part+["","_game","_light"][level])
        var w=Muzzle.DETAIL[part][level]
        check(mesh.count==w[0]*w[1]*(2 if part=="cheeks" else 1),"section "+part)
        for i in range(0,mesh.count,11):
            var j=i+offset
            var uv=mesh.joints[i]
            var u=(uv.x-.088)/.912
            var d=b.r.point_on("head",u,uv.y)-a.r.point_on("head",u,uv.y)
            check(d.distance_to(b.verts[j]-a.verts[j])<.00001,part+" surface brush")
            check(a.normals[j].is_normalized() and b.normals[j].is_normalized(),part+" normal")
            check(a.verts[j].distance_to(a.r.point_on("head",u,uv.y))<.14*a.r.size,part+" attachment")
            check(a.bones[4*j]==1 and a.bones[4*j+1]==3,part+" hinge")
            check(a.weights[4*j+1]<.55 and a.weights[4*j]>=.45,part+" weights")

func legacy(g:Dictionary):
    var a=profile(g)
    a.head()
    for label in ["nose","cheeks","nosebridge"]:
        if not a.organs.has(label):continue
        var target=a.organs[label]
        var names=["nose_"+g.nose] if label=="nose" else [label]
        if label=="nose" and g.nose=="nares":names.append("visage_nose_nares")
        for key in names:
            var original=Wild.mesh_data("fauna",key)
            for k in [3,24,51]:
                var d=Design.ornament("barbs",true,0)
                d.zone="head"
                var i=original.indices
                d.site={"parent":-1,"surface":label,"key":key,"ids":[i[k],i[k+1],i[k+2]],"mix":[.25,.136,.614],"flip":false}
                var mount=a.facial_mount(d)
                check(mount.site.key==target.key,key+" retarget")
                check(d.site.key==key,key+" immutable")
                for side in [0,1]:
                    var mat=Grafts.native_frame(a,mount,side)
                    check(not mat.is_empty() and mat[0].is_finite(),key+" legacy attachment")

func _ready():
    if not Wild.test_run:
        get_tree().quit(2)
        return
    var index=0
    for nose in Wild.Faces.NOSTRILS:
        if nose=="none":continue
        var g=Design.clean(Wild.book.base)
        g.nose=nose
        g.cranium=Wild.Faces.FORMS.keys()[index]
        structure(index,g)
        legacy(g)
        for key in Sculpt.FEEDING:
            g.form.mouth=key
            var r=profile(g).r
            for p in [Vector3(.189,.013,.49),Vector3(-.119,-.012,.537)]:
                check(Muzzle.chamber(r,p).is_finite(),key+" socket "+nose)
        index+=1
    for level in 3:
        fitting(Design.clean(Wild.book.base),level)
        fitting(Design.clean(Wild.book.bestiary.pipkin.look),level)
    var epic=Colossus.genome()
    epic.nose="nares"
    legacy(epic)
    print("Airways ",checks," checks, ",failures," failures")
    get_tree().quit(0 if not failures else 1)
