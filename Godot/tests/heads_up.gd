extends "res://tests/living.gd"
const HUD=preload("res://ui/hud.gd")
const K=preload("res://ui/kit.gd")
var ui=HUD.new()
func _ready():
    vis=DisplayServer.get_name()!="headless"
    w=Sim.new()
    if "--lite" in OS.get_cmdline_user_args():Wild.settings.quality="Performance"
    view=Habitat.new()
    add_child(view)
    view.setup(w)
    var v=ColorRect.new()
    add_child(v)
    K.fill(v)
    var fx=ShaderMaterial.new()
    fx.shader=load("res://shaders/edge.gdshader")
    v.material=fx
    add_child(ui)
    K.fill(ui)
    ui.setup(w,view,fx)
    await shot("hud",2)
    if "--first" in OS.get_cmdline_user_args():get_tree().quit();return
    w.started=true
    w.act("sense")
    w.approach(w.closest_food(40.,"sunfruit").pos)
    for i in 24:w.update(.033)
    for e in w.events:view.event(e);ui.event(e)
    ui.tick(.32)
    await shot("scan-ui",2)
    var a=w.closest_beast(18,"wild")
    w.settle(a.pos+Vector2.ONE*2.67)
    w.start_song(a,"Stonehorn",4,2)
    w.camera_yaw=Wild.aim(w.player.pos-a.pos)
    for i in 123:w.update(.033)
    w.answer(w.duet.notes[0])
    ui.tick(.057)
    await shot("song-ui",2)
    print("done")
    get_tree().quit()
