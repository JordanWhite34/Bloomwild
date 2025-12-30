extends "res://tests/grafts.gd"

func _ready():
    graphics=DisplayServer.get_name()!="headless"
    e=Editor.new()
    add_child(e)
    e.setup({"model":Wild.book.base,"name":"Lynxwing","owned":Wild.book.defaultParts,"dna":180},6,"Details")
    e.s.stopped=true
    e.s.show_angle("Whole")
    e.place_detail("talon",{"zone":"body","u":.329,"angle":-.45,"tilt":.0,"size":.86})
    await capture("source")
    var site=part_hit(0)
    if not site[1]:push_error("Cannot find talon");get_tree().quit(1);return
    e.place_detail("eyes",site[1])
    e.place_detail("pincer",{"zone":"body","u":.68,"angle":-.873,"tilt":.51,"roll":-.181,"size":1.05})
    e.act("picked:0")
    await capture("source-branch")
    var at_arm=part_hit(2)
    if not at_arm[1]:push_error("Cannot reach arm");get_tree().quit(1);return
    var sculpt=e.s.actor
    var mount=sculpt.r.mounts[0][0]
    var start=e.s.rig_point(mount.origin+mount.basis.y*.021,sculpt.r.anchors[0][0])
    if not graphics:e.s.pins=[{"type":"detail","on":true,"index":0,"flip":false,"point":start}]
    var price=e.w.price
    e.s.begin(start,MOUSE_BUTTON_LEFT,false,false)
    assert(e.s.dragging=="detail" and e.w.picked==0)
    var view=e.s.hit_cache.stack.ranges.filter(func(a):return a.handle)
    assert(view.size()==2)
    for a in view:assert(a.handle.index==2)
    e.s.move(at_arm[0])
    assert(e.w.picked==1)
    await get_tree().process_frame
    # A second sample from the same pressed pointer still resolves
    # against the frozen arm mesh after the list changed order.
    e.s.move(at_arm[0])
    e.s.finish()
    await capture("transplant")
    var d=e.w.ornaments
    assert(d[0].type=="pincer" and d[1].type=="talon" and d[2].type=="eyes")
    assert(d[1].site.parent==0 and d[2].site.parent==1)
    assert(e.w.price==price and e.w.picked==1)
    var cleaned=Design.clean(JSON.parse_string(JSON.stringify(e.w.draft)))
    assert(cleaned.decorations[2].site.parent==1 and cleaned.decorations[1].site.parent==0)
    e.act("focus_part")
    await capture("detail-view")
    assert(e.s.focus=="Attachment")
    var current=e.s.actor.r
    var target=e.s.rig_point(current.mounts[1][e.s.focus_side].origin,current.anchors[1][e.s.focus_side])
    assert(target.distance_to(e.s.size*.5)<e.s.size.y*.32)
    e.act("focus_part")
    e.act("undo")
    assert(e.w.picked==0 and e.w.selected.type=="talon")
    assert(e.w.ornaments[1].site.parent==0 and not e.w.selected.get("site"))
    e.act("redo")
    assert(e.w.picked==1 and e.w.selected.site.parent==0)
    e.act("handles")
    await capture("transplant-clear")
    assert(e.s.pins.is_empty() and e.s.gizmos.is_empty())
    print("Reparent and move an older branch onto a newer part OK")
    get_tree().quit()
