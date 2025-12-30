extends "res://tests/living.gd"
func _ready():
    vis=DisplayServer.get_name()!="headless"
    w=Sim.new()
    if "--lite" in OS.get_cmdline_user_args():Wild.settings.quality="Performance"
    view=Habitat.new()
    add_child(view)
    view.setup(w)
    await shot("morning",2)
    if "--first" in OS.get_cmdline_user_args():get_tree().quit();return
    w.started=true
    w.p.stage=3
    w.p.level=4
    w.settle(w.sites.tide.pos)
    w.begin_trial("tide")
    for e in w.events:view.event(e)
    w.events=[]
    w.camera_yaw=Wild.aim(w.player.pos-w.course[0])
    for i in 52:w.update(.036)
    await shot("startline",2)
    w.stop_trial(false)
    w.settle(w.ranges.dens.den1.pos+Vector2.DOWN*2.)
    w.ranges.begin(w,"den1","bloom")
    w.camera_yaw=Wild.aim(w.player.pos-w.ranges.job.target.pos)
    for i in 76:w.update(.041)
    w.act("sense")
    for e in w.events:view.event(e)
    w.events=[]
    view.move(.36,true)
    await shot("swarm",2)
    w.ranges.finish(w,false)
    w.settle(w.sites.ember.pos+Vector2.RIGHT*2.06)
    w.begin_trial("ember")
    for i in 26:w.update(.041)
    w.camera_yaw=Wild.aim(w.player.pos-w.trial.target.pos)
    await shot("challenge",2)
    w.stop_trial(false)
    w.settle(w.ranges.dens.den9.pos+Vector2.DOWN*3.7)
    w.day=.853
    w.camera_yaw=.0
    view.climate.preset="Rain"
    await shot("downpour",2)
    print("done")
    get_tree().quit()
