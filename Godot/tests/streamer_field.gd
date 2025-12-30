extends "res://tests/living.gd"
const Samples=preload("res://tests/streamers.gd")
const Design=Samples.Design

# Compare workshop builds under direct, overcast and low evening light.
# All cameras, actors and shaders come from the running field scene.
func _ready():
    if not Wild.test_run:
        get_tree().quit(2)
        return
    vis=DisplayServer.get_name()!="headless"
    var args=OS.get_cmdline_user_args()
    var source=Samples.new()
    var list=["forager","warden","courtship","lantern","hunter"]
    var selected=list.filter(func(key):return key in args or "all" in args)
    if not selected:selected=["forager","warden","courtship"]
    w=Sim.new()
    w.started=true
    get_viewport().screen_space_aa=Viewport.SCREEN_SPACE_AA_SMAA
    if "fast" in args:
        Wild.settings.quality="Balanced"
        get_viewport().msaa_3d=Viewport.MSAA_DISABLED
    for key in selected:
        var pose=source.genome("tail_club")
        var site=Vector2(-13.12,1.61)
        var yaw=2.914
        var turn=-.968
        var pitch=-.165
        var zoom=.749
        var sky="Overcast"
        w.day=.382
        match key:
            "forager":
                pose=source.genome("tail_leaf")
                pose.form.back="fins"
                pose.form.crown="frills"
                pose.form.mouth="sieve"
                pose.quills=.312
                pose.backSize=1.214
                pose.coatType="slick"
                Wild.style(pose,["#544d41","#9f8763","#517e89"])
                site=Vector2(27.97,12.931)
                yaw=-2.742
                turn=-.984
                pitch=-.217
                zoom=.793
            "warden":
                pose.form.back="plates"
                pose.form.crown="horn"
                pose.quills=.911
                pose.earType="round"
                pose.fanSize=1.594
                pose.caudal="taper"
                pose.tailArc=.081
                pose.tipTurn=.061
                pose.form.tailSize=.921
                pose.tailCurl=.286
                pose.coatType="hide"
                yaw=2.913
                turn=-.824
                pitch=-.213
            "courtship":
                pose=source.genome("tail_plume")
                pose.form.back="petals"
                pose.form.crown="frills"
                pose.coatType="plumage"
                pose.fanSize=1.49
                pose.tipTurn=.391
                pose.tailCurl=-.067
                pose.tailArc=.064
                Wild.style(pose,["#4c4943","#9d8b69","#ad5731"])
                site=Vector2(26.53,15.971)
                yaw=-2.763
                turn=-1.057
                pitch=-.241
                zoom=.774
                sky="Auto"
            "lantern":
                pose=source.genome("tail_lantern")
                pose.form.back="fins"
                pose.tipTurn=-.543
                pose.tailCurl=.031
                pose.tailArc=.124
                pose.fanSize=1.379
                pose.caudal="taper"
                Wild.style(pose,["#382e2b","#5f6264","#8b875d"])
                w.day=.674
                site=Vector2(23.67,13.67)
                yaw=-.71
                turn=1.64
                pitch=-.159
                zoom=.849
                sky="Auto"
            "hunter":
                pose=source.genome("tail_sting")
                pose.caudal="curl"
                pose.tailArc=.311
                pose.form.tailSize=1.072
                pose.form.mouth="croc"
                pose.coatType="scales"
                pose.fanSize=1.36
                site=Vector2(26.03,9.07)
                yaw=-.842
                turn=1.472
                zoom=.817
                sky="Rain"
        w.player.model=Design.clean(pose)
        w.refresh_stats()
        if view:view.actors.grow(w)
        else:
            view=Habitat.new()
            add_child(view)
            view.setup(w)
            view.cam.manual=600.
        view.climate.preset=sky
        w.settle(Wild.resolve(site,.485,Wild.floor_at(site)))
        w.player.yaw=turn
        w.camera_yaw=yaw
        w.camera_pitch=pitch
        w.camera_zoom=zoom
        w.context()
        await shot("streamers-"+key,3)
    source.free()
    print("Tail and dorsal field views ",selected.size())
    get_tree().quit(0)
