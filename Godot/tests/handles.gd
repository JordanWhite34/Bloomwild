extends "res://tests/joints.gd"

func _ready():
    graphics=DisplayServer.get_name()!="headless"
    e=Editor.new()
    add_child(e)
    e.setup({"model":Wild.book.base,"name":"Breakfin","owned":Wild.book.defaultParts,"dna":194},6,"Details")
    e.s.stopped=true
    e.place_detail("pincer",{"zone":"body","u":.548,"angle":-.558,"size":.54,"roll":-.15})
    await capture("adjust")
    if not graphics:
        get_tree().quit()
        return
    var history=e.w.prior.size()
    for key in ["size","twist","tilt","roll"]:
        var pin=e.s.gizmos.filter(func(a):return a.key==key)[0]
        var from=e.w.selected[key]
        var end=pin.base+(pin.point-pin.base).rotated(.67) if key=="twist" else pin.point+pin.vector*31.
        var expected=.67*pin.sign if key=="twist" else from*(exp(.341)-1.) if key=="size" else .558*pin.sign
        await drag(pin.point,end)
        await capture("after-"+key)
        var to=e.w.selected[key]
        print(key,"  ",from," -> ",to,"    expected ",from+expected)
        assert(absf(to-from-expected)<.035)
        history+=1
        assert(e.w.prior.size()==history)
        e.act("undo")
        assert(absf(e.w.selected[key]-from)<.001)
        e.act("redo")
        assert(absf(e.w.selected[key]-to)<.001)
        await get_tree().process_frame
        await get_tree().process_frame
    assert(e.w.selected.mirrored)
    e.act("mirror")
    await capture("asymmetry")
    assert(not e.w.selected.mirrored and e.s.actor.r.mounts[0].size()==1)
    var center=e.s.gizmos[0].base
    var previous=e.w.selected.u
    await drag(center,center+Vector2(90,29))
    await capture("move")
    print("From ",previous," to ",e.w.selected.u)
    assert(absf(previous-e.w.selected.u)>.032)
    e.act("undo")
    assert(absf(previous-e.w.selected.u)<.001)
    e.act("undo")
    assert(e.w.selected.mirrored)
    e.act("handles")
    await capture("clear")
    assert(e.s.gizmos.is_empty())
    print("Controls done")
    get_tree().quit()

