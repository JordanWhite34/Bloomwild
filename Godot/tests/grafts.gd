extends "res://tests/editor.gd"
const Design=preload("res://simulation/designs.gd")
const Beast=preload("res://actors/beast.gd")
const Shop=preload("res://simulation/atelier.gd")
const Store=preload("res://simulation/parts.gd")

func part_hit(index:int,from_top=true):
    var actor=e.s.actor
    var a=actor.sculpt
    var data=a.data
    var best=Vector2.ZERO
    var distance=-10.
    var site={}
    var result
    var count=0
    # Sample visible faces near the end of a moving arm.
    for h in a.handles:
        if h.index!=index:continue
        for i in range(h.begin,h.end,36):
            var center=Vector3.ZERO
            for k in 3:
                var q=data.indices[i+k]
                var p=data.verts[q]
                var offset=4*q
                center+=actor.bound(p,Vector3(data.bones[offset],data.bones[offset+1],data.weights[offset+1]))*.33333333
            var uv=e.s.mapped(center)
            var loc=e.s.hit(uv,"stack")
            if not loc.get("site") or loc.site.parent!=index:continue
            count+=1
            var off=loc.site.at[1] if from_top else -loc.site.at[1]
            if off<=distance:continue
            distance=off
            best=uv
            site=loc
    print("Visible faces ",count,"   end ",distance,"   ",best,"  ",site)
    return [best,site]

func _ready():
    graphics=DisplayServer.get_name()!="headless"
    e=Editor.new()
    add_child(e)
    e.setup({"model":Wild.book.base,"name":"Arcwing","owned":Wild.book.defaultParts,"dna":88},6,"Details")
    e.s.stopped=true
    e.s.show_angle("Whole")
    e.place_detail("pincer",{"zone":"body","u":.68,"angle":-.873,"tilt":.51,"roll":-.181,"size":1.05})
    await capture("carrier")
    var placement=part_hit(0)
    if not placement[1]:push_error("Cannot reach the arm");get_tree().quit(1);return
    e.s.drag_preview("talon",placement[0],true)
    await capture("graft-preview")
    assert(e.s.fitting and e.s.fitting.visible)
    assert(e.s.fitting.r.mounts.size()==2)
    var at=e.s.drop_data
    e.s.end_preview()
    e.place_detail("talon",at)
    await capture("graft")
    var actor=e.s.actor
    var trial=actor.r.mounts[1][0].origin
    e.w.picked=0
    e.change_held("d_twist",.42)
    e.change_held("d_size",1.34)
    e.end_edit()
    await capture("graft-grow")
    assert(actor.r.mounts[1][0].origin.distance_to(trial)>.147)
    for j in 2:
        var site=actor.g.decorations[1].site
        var slot=actor.r.carriers[0][(int(site.flip)+j)%2]
        var mount=actor.r.mounts[1][j]
        var local=Design.Grafts.vec(site.at)
        assert((slot.transform*local).distance_to(mount.origin)<.001)
        assert(actor.r.anchors[1][j].x>=slot.start)
    var next=part_hit(1)
    if not next[1]:push_error("Cannot reach the claw");get_tree().quit(1);return
    e.place_detail("eyes",next[1])
    e.act("action:Run")
    e.s.clock=.366
    e.s.stopped=true
    await capture("graft-run")
    e.w.picked=0
    var dna=e.w.price
    var g=Design.clean(JSON.parse_string(JSON.stringify(e.w.draft)))
    assert(g.decorations.size()==3)
    assert(g.decorations[2].site.parent==1)
    var m=Beast.new()
    add_child(m)
    for level in 3:
        m.rebuild(g,level)
        m.walking=1.
        m.run=.893
        for j in 48:
            m.phase=j*TAU/48.
            m.animate(j*.064)
            for bone in m.pose:assert(bone.is_finite())
            for k in 2:
                var r=m.r
                var part=r.anchors[1][k]
                var end=r.mounts[1][k].origin
                var slot=r.carriers[0][(int(g.decorations[1].site.flip)+k)%2]
                var local=Design.Grafts.vec(g.decorations[1].site.at)
                assert(m.bound(end,part).distance_to(m.bound(slot.transform*local,part))<.0001)
    e.act("remove")
    assert(e.w.ornaments.size()==2 and not e.w.ornaments[0].get("site") and e.w.ornaments[1].site.parent==0)
    e.act("undo")
    assert(e.w.ornaments.size()==3 and e.w.ornaments[1].site.parent==0 and e.w.ornaments[2].site.parent==1)
    assert(e.w.price==dna)
    assert(not Design.Grafts.clean({"parent":2},2))
    assert(not Design.Grafts.clean({"parent":1,"normal":[]},2))
    var bad=g.decorations[2].site.duplicate(true)
    bad.at=[77.,0.,0.]
    assert(not Design.Grafts.clean(bad,2))
    print("Graft tests done 144 poses / 3 mesh levels")
    get_tree().quit()
