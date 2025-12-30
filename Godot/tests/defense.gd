extends "res://tests/living.gd"

func _ready():
    vis=DisplayServer.get_name()!="headless"
    get_viewport().screen_space_aa=Viewport.SCREEN_SPACE_AA_SMAA
    for group in [["den15",Vector2(7.5,1.9),1.01,[97,103,132]],["den0",Vector2(4.6,-4.4),2.33,[49,97]]]:
        w=Sim.new()
        w.settle(w.ranges.dens[group[0]].pos+group[1])
        w.p.seen=Wild.book.species.duplicate()
        w.p.zones=Wild.regions.duplicate()
        w.b.safe=0.
        w.started=true
        w.camera_yaw=group[2]
        w.camera_pitch=.048
        w.camera_zoom=.82
        view=Habitat.new()
        add_child(view)
        view.setup(w)
        for i in range(1,134):
            w.update(1./30.)
            if i in group[3]:
                print("tick ",i," ",w.broods.patrol.keys())
                view.cam.manual=10.
                await shot("denplay-"+group[0]+"-"+str(i),2)
            w.events.clear()
        view.queue_free()
        await get_tree().process_frame
    print("done")
    get_tree().quit()
