extends Control
const Editor=preload("res://ui/editor.gd")
const World=preload("res://simulation/simulation.gd")
const Store=preload("res://simulation/parts.gd")
const Design=preload("res://simulation/designs.gd")
var e:Editor
var game:World
var graphics=false

func capture(tag:String):
    for j in 4:await get_tree().process_frame
    if graphics:
        await RenderingServer.frame_post_draw
        get_viewport().get_texture().get_image().save_png(Wild.captures+"shop-"+tag+".png")
    print("Shop ",tag,"   ",e.s.actor.r.living.size(),"   ",e.w.price," / ",e.w.dna)

func _ready():
    graphics=DisplayServer.get_name()!="headless"
    game=World.new()
    e=Editor.new()
    add_child(e)
    e.setup(game.player,1,"Details")
    e.s.stopped=true
    e.s.t=1.273
    e.s.show_angle("Side")
    await capture("catalog")
    var rig=e.s.actor.r
    var hip=e.s.mapped(rig.core+Vector3(0,-.113,.025))
    var at=e.s.hit(hip)
    print(at)
    assert(at.zone=="body")
    e.place_detail("strider",at)
    assert(e.w.price==14)
    await capture("legs")
    e.act("action:Walk")
    e.s.stopped=true
    e.s.clock=.65
    await capture("walk")
    e.act("action:Idle")
    e.s.stopped=true
    var knee=e.s.actor.r.legs[0].knee
    var aim=e.s.mapped(e.s.actor.pose[6]*knee)
    var attach=e.s.hit(aim)
    print("knee hit ",attach)
    assert(attach.zone=="leg0")
    e.place_detail("spikes",attach)
    await capture("knee")
    assert(e.w.price==21)
    e.act("copy")
    assert(e.w.price==21)
    e.act("undo")
    e.act("detail:horns")
    assert(e.w.price==27)
    await capture("animal")
    e.act("cost")
    await capture("summary")
    e.act("cancel_modal")
    var model=Design.clean(e.w.draft)
    assert(model.decorations.size()==3 and game.evolve(model,"Aurel"))
    assert(game.p.mutations==3 and game.player.dna==3)
    assert(game.evolve(model,"Sorna") and game.player.dna==3)
    e.act("detail:maw")
    e.act("action:Bite")
    e.s.clock=.3
    e.s.stopped=true
    e.s.show_angle("Head")
    await capture("jaws")
    assert(not game.evolve(e.w.draft,"Taro"))
    if not graphics:
        for type in Store.OPTIONS:
            var g=Wild.book.base.duplicate(true)
            var d=Design.ornament(type,true,0)
            for zone in ["head","neck","leg1","body","tail","foot2"]:
                d.zone=zone
                g.decorations.append(d.duplicate())
            e.s.actor.rebuild(g,1)
            for i in 9:
                e.s.actor.walking=1.
                e.s.actor.phase=TAU*i/9.
                e.s.actor.run=.5
                e.s.actor.bite=.5
                e.s.actor.animate(.5)
                for m in e.s.actor.pose:assert(m.is_finite())
        print(Store.OPTIONS.size()," part tests OK")
    print("Body shop OK")
    get_tree().quit()

