extends Node3D
const Habitat=preload("res://world/habitat.gd")
const Sim=preload("res://simulation/simulation.gd")
var w:Sim
var view:Habitat
var vis=false
func shot(title:String,n=3):
    for i in n:
        view.move(.033,true)
        await get_tree().process_frame
    if vis:
        await RenderingServer.frame_post_draw
        get_viewport().get_texture().get_image().save_png(Wild.captures+title+".png")
        print(title," ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)," tris, ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," draws, ",view.cam.position, " ",view.actors.num_visible," individuals")

func _ready():
    vis=DisplayServer.get_name()!="headless"
    if "--potato" in OS.get_cmdline_user_args():
        Wild.settings.quality="Performance"
        get_viewport().msaa_3d=Viewport.MSAA_DISABLED
    w=Sim.new()
    view=Habitat.new()
    add_child(view)
    view.setup(w)
    await shot("living",3)
    if "--first" in OS.get_cmdline_user_args():get_tree().quit();return
    w.started=true
    for i in 110:w.update(.03,Vector2(-.22,-1.))
    w.camera_yaw=Wild.aim(w.player.pos-w.ranges.rares.sentinel.pos)
    await shot("onward")
    for id in ["den0","den9","den17"]:
        var a=w.ranges.dens[id]
        w.settle(a.pos+Vector2(.0,4.17))
        w.camera_yaw=.0
        w.camera_pitch=.117
        w.player.yaw=PI
        w.day=.713 if id=="den0" else .823 if id=="den9" else .438
        for i in 12:w.update(.041)
        await shot(id)
    print("done")
    get_tree().quit()

