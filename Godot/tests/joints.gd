extends "res://tests/editor.gd"
const Design=preload("res://simulation/designs.gd")
const Parts=preload("res://simulation/parts.gd")
var cursor=Vector2.ZERO

func drag(p:Vector2,to:Vector2):
    var z=e.s.global_position
    for j in 7:
        var q=z+p.lerp(to,clampf(float(j-1)*.25,0.,1.))
        var ev:InputEvent
        if j in [1,6]:
            ev=InputEventMouseButton.new()
            ev.button_index=MOUSE_BUTTON_LEFT
            ev.pressed=j==1
        else:
            ev=InputEventMouseMotion.new()
            ev.relative=q-cursor
        ev.position=q
        ev.global_position=q
        ev.button_mask=MOUSE_BUTTON_MASK_LEFT if j>0 and j<6 else 0
        cursor=q
        get_viewport().push_input(ev,true)
        await get_tree().process_frame

func _ready():
    graphics=DisplayServer.get_name()!="headless"
    e=Editor.new()
    add_child(e)
    e.setup({"model":Wild.book.base,"name":"Koru","owned":Wild.book.defaultParts,"dna":233},6)
    e.act("group:Limbs")
    e.s.stopped=true
    await capture("limbs")
    var original_bend=e.w.value("j_bend")
    var rig=e.s.actor.r
    var p=e.s.mapped(e.s.actor.pose[6]*rig.legs[0].knee)
    if not graphics:
        e.s.pins=[{"index":1,"type":"joint","leg":0,"posed":e.s.actor.pose[6]*rig.legs[0].knee,"point":p,"on":true}]
    await drag(p,p+Vector2(47,-22))
    await capture("bent")
    print("After drag ",e.w.joint," ",e.w.pair," ",e.w.value("j_bend"))
    assert(e.w.pair==0 and e.w.joint==1 and e.w.value("j_bend")>.124)
    var amount=e.w.value("j_bend")
    e.act("undo")
    assert(is_equal_approx(e.w.value("j_bend"),original_bend))
    e.act("redo")
    assert(is_equal_approx(e.w.value("j_bend"),amount))
    e.act("pair:1")
    e.act("mode:hand")
    e.act("joint:3")
    e.change_held("j_palm",.191)
    e.end_edit()
    await capture("arms")
    assert(e.s.actor.r.legs[2].hand and e.s.actor.r.legs[3].hand)
    e.act("pair:0")
    e.act("mode:off")
    e.act("pair:1")
    e.act("mode:off")
    e.act("cranium:saurian" if "saurian" in Wild.Faces.FORMS else "cranium:flat")
    e.w.equip("mouth","croc")
    e.w.adjust("tailSize",1.69)
    e.w.adjust("length",1.361)
    e.changed()
    e.s.show_angle("Whole")
    e.act("action:Walk")
    e.s.stopped=true
    e.s.clock=.397
    await capture("serpent")
    assert(e.s.actor.r.creeping and e.s.actor.sculpt.surfaces.filter(func(surface):return surface.part!=13).size()==1)
    assert(Parts.anatomy_zones(e.w.draft).size()==4)
    e.act("mode:walk")
    e.act("pair:0")
    e.act("mode:walk")
    e.w.equip("feet","six")
    e.act("pair:1")
    e.change_held("j_bend",-.391)
    e.change_held("j_muscle",.738)
    e.change_held("j_base",.316)
    e.end_edit()
    e.act("action:Idle")
    e.s.stopped=true
    e.s.show_angle("Side")
    await capture("insect")
    var g=Design.clean(JSON.parse_string(JSON.stringify(e.w.draft)))
    print("Joints ",g.joints.map(func(j):return j.bend))
    assert(g.joints.size()==3 and absf(g.joints[2].bend+.391)<.001)
    assert(e.s.actor.r.legs.size()==6)
    assert(absf(g.joints[0].bend-amount)<.001)
    assert(g.joints[1].mode=="walk")
    e.w.add("spikes",true,{"zone":"foot2","u":.7,"angle":.791})
    e.act("mode:off")
    assert(e.w.selected.zone=="body")
    e.act("undo")
    assert(e.w.selected.zone=="foot2")
    for i in [1,2,0]:
        e.act("pair:"+str(i))
        e.act("reset_pair")
    e.act("page:Parts")
    await capture("six")
    print("Joint tests done")
    get_tree().quit()
