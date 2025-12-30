extends "res://tests/joints.gd"
const Archive=preload("res://simulation/archive.gd")
const Sculpt=preload("res://actors/sculpt.gd")
var checks=0

func shape(kind:String,b:Dictionary):
    for z in 3:
        var geo=Sculpt.new()
        var out=geo.run(b,z)
        var rig=out.rig
        assert(rig.caudal.stub==(kind=="none"))
        assert(out.polys>200 and out.verts>400)
        if z==0:assert(geo.organs.has("tailtip")==(kind!="none"))
        for i in range(geo.first_row):
            var t=1.-float(i)/geo.first_row
            var u=1.-t/.931
            for j in range(geo.ring_size):
                var vertex=geo.verts[i*geo.ring_size+j]
                var exact=rig.caudal.surface(t,j*TAU/geo.ring_size)
                assert(vertex.distance_to(exact)<.00003)
                if u>0.:
                    assert(vertex.distance_to(rig.point_on("tail",u,j*TAU/geo.ring_size))<.00003)
                assert(geo.normals[i*geo.ring_size+j].is_finite())
                checks+=1
        assert(rig.mounts[0].size()==2)
        for pose in rig.mounts[0]:
            assert(pose.is_finite() and absf(pose.basis.determinant())>.88)

# A broad brush at the upper and lower extremes of its depth range
# must not fold a cross section over the one behind it on the inside
# of a bend. Use the same sweep and radial directions as the editor.
func check_wide_brush():
    var g=Design.clean(Wild.book.base)
    g.caudal="brush"
    g.form.tailSize=.96
    g.tailArc=.702
    g.tailCurl=1.069
    g.caudalWidth=1.956
    for depth in [.41,2.366]:
        g.caudalDepth=depth
        var shape=Sculpt.Physique.new(g).caudal
        for i in range(7,53):
            var u:=float(i)/64.
            for j in 24:
                var angle:=TAU*j/24.
                var arc:Vector3=shape.surface(u+.007,angle)-shape.surface(u-.007,angle)
                var across:Vector3=shape.surface(u,angle+.021)-shape.surface(u,angle-.021)
                var radial:Vector3=shape.surface(u,angle)-shape.point(u)
                var projection:=across.cross(arc).dot(radial)
                assert(projection>.0,"Brush rings crossed")
                checks+=1

func _ready():
    check_wide_brush()
    graphics=DisplayServer.get_name()!="headless"
    e=Editor.new()
    add_child(e)
    var game=Archive.World.new()
    game.player.dna=220
    e.setup(game.player,6)
    e.s.stopped=true
    var w=e.w
    var old=Wild.book.base.duplicate(true)
    old.erase("caudal")
    for key in Design.Caudal.SETTINGS:old.erase(key)
    assert(Design.clean(old).caudal=="taper")
    w.add("spikes",true,{"zone":"tail","u":.429,"angle":.453,"size":.414})
    w.draft.marks=[{"points":[.08,.424,.194,.516],"ink":"#434136","brush":"solid","size":.06,"surface":0,"strength":1.,"mirrored":true}]
    w.equip("tail","sting")
    e.changed()
    e.act("group:Tail")
    for kind in Design.Caudal.TYPES:
        e.act("caudal:"+kind)
        if kind=="none":
            assert(w.draft.form.tail=="leaf" and "sting" not in w.pending)
            e.act("undo")
            assert(w.draft.form.tail=="sting")
            e.act("redo")
        assert(w.draft.caudal==kind)
        if graphics:await capture("tail-"+kind)
        game.player.model=w.draft.duplicate(true)
        var loaded=Archive.unpack(JSON.parse_string(JSON.stringify(Archive.pack(game))))
        assert(loaded and loaded.player.model.caudal==kind)
        var look=loaded.player.model
        assert(look.marks.size()==1 and look.marks[0].points.size()==4)
        assert(look.decorations.size()==1 and look.decorations[0].zone=="tail")
        shape(kind,look)
        for edge in [1,2]:
            for key in Design.Caudal.SETTINGS:look[key]=Wild.book.limits[key][edge]
            look.tailCurl=Wild.book.limits.tailCurl[edge]
            look.form.tailSize=Wild.book.limits.tailSize[edge]
            var rig=Sculpt.Physique.new(look)
            for j in 72:
                # A raised curl used to begin on the secant through
                # the pelvis, leaving the picker off the first ring.
                var phi:=float(j)*TAU/72.
                var rump:=rig.point_on("body",.0,phi)
                assert(rump.distance_to(rig.caudal.surface(.0,phi))<.00003)
                assert(rump.distance_to(rig.point_on("tail",1.,phi))<.00003)
                checks+=2
            for i in 181:
                var t=float(i)/180.
                var m=rig.mount("tail",t,.717)
                assert(m.is_finite() and m.basis.determinant()>.84)
                checks+=1
    w.equip("tail","lantern")
    assert(w.draft.caudal=="taper")
    assert(w.draft.form.tail=="lantern")
    print("Caudal ",checks," checks, 0 failures")
    get_tree().quit()
