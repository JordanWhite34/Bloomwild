extends "res://tests/living.gd"
# Capture the actual river, shoulder camera, field overlay, warning phases
# and contact effects by walking the live 30 Hz simulation.
const Kit=preload("res://ui/kit.gd")
var hud=preload("res://ui/hud.gd").new()
var targets={"bellow":.937,"rear":1.677,"slam":.244,"rest":1.32,"inhale":.73,"sweep":.23}
var tag="ridge"
var frames=2

func _ready():
    if DisplayServer.get_name()=="headless":get_tree().root.min_size=Vector2i(1440,900)
    vis=DisplayServer.get_name()!="headless"
    var selected=[]
    for opt in OS.get_cmdline_user_args():
        if opt.begins_with("+"):selected.append(opt.trim_prefix("+"))
        if opt.begins_with("tag="):tag=opt.trim_prefix("tag=")
        if opt.begins_with("frames="):frames=int(opt.trim_prefix("frames="))
    if selected.is_empty():selected=["bellow","slam"]
    get_viewport().screen_space_aa=Viewport.SCREEN_SPACE_AA_SMAA
    w=Sim.new()
    w.started=true
    w.p.level=2
    w.p.stage=1
    w.day=.376
    w.settle(w.epic.BANK)
    w.camera_pitch=.0
    w.camera_zoom=1.
    view=Habitat.new()
    add_child(view)
    view.setup(w)
    view.climate.preset="Overcast"
    add_child(hud)
    Kit.fill(hud)
    hud.setup(w,view)
    w.events.clear()
    if "bank" in selected:
        w.settle(Vector2(-10.987,5.274))
        w.camera_yaw=Wild.aim(w.player.pos-w.epic.BANK)+.23
        w.camera_pitch=.43
        w.player.yaw=Wild.aim(w.epic.BANK-w.player.pos)-.614
        w.act("sense")
        hud.tick(.032)
        await shot(tag+"-bank",frames)
        selected.erase("bank")
        w.settle(w.epic.BANK)
        w.camera_pitch=.0
        w.scanned=.0
        w.events.clear()
        w.battle=.0
    w.act("use")
    for i in 1500:
        if not selected:break
        w.update(1./30.)
        for event in w.events:
            hud.event(event)
            view.event(event)
        w.events.clear()
        hud.tick(1./30.)
        var e=w.epic
        var key=e.stage
        if key in selected and e.elapsed>=targets[key]:
            selected.erase(key)
            print("Stage ",key," at ",e.elapsed," heading ",e.yaw," position ",e.body," player ",w.player.pos)
            await shot(tag+"-"+key,frames)
            print("eye ",view.cam.position," aim ",view.cam.target," fov ",view.cam.fov," yaw ",w.camera_yaw," scale ",w.scale," target height ",view.cam.target.y-view.actors.hero.position.y," lens ",view.cam.distance)
            for hit in view.crossing.surge.trail:
                if hit.age<.68:print("spray ",hit.transform.origin," wet ",hit.wet," age ",hit.age," force ",hit.force)
        elif key=="bellow" or key in ["rear","emerge"] and e.remaining<.31:
            view.crossing.step(1./30.)
        view.cam.move(w,view.actors.hero,1./30.)
    print("Ridgeback done, missed ",selected)
    get_tree().quit(1 if selected else 0)

