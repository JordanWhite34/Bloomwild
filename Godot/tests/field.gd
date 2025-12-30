extends "res://tests/living.gd"

# Matched camera studies of the live world. No art or fixtures unique to this scene.
func _ready():
    vis=DisplayServer.get_name()!="headless"
    var args=OS.get_cmdline_user_args()
    var selected=[]
    var tag="field"
    var frames=2
    for option in args:
        if option.begins_with("+"):selected.append(option.trim_prefix("+"))
        if option.begins_with("tag="):tag=option.trim_prefix("tag=")
        if option.begins_with("frames="):frames=int(option.trim_prefix("frames="))
        if option.begins_with("preset="):Wild.settings.quality=option.trim_prefix("preset=")
    if selected.is_empty():selected=["ford","bend","rise","meadow"]
    get_viewport().screen_space_aa=Viewport.SCREEN_SPACE_AA_SMAA
    w=Sim.new()
    w.started=true
    view=Habitat.new()
    add_child(view)
    view.setup(w)
    view.cam.manual=600.
    for setting in selected:
        w.day=.372
        view.climate.preset="Auto"
        var location=Vector2(22.91,14.34)
        var yaw=-.671
        var animal=1.914
        var pitch=-.194
        var zoom=.744
        match setting:
            "long","longrain","longgrey","longdawn":
                location=Vector2(-13.12,1.61);yaw=-2.967;animal=-.476;zoom=.896;pitch=-.152
                if setting=="longrain":view.climate.preset="Rain"
                if setting=="longgrey":view.climate.preset="Overcast"
                if setting=="longdawn":w.day=.294
            "wade","riverside":
                location=Vector2(-19.42,11.721);yaw=w.camera_yaw;animal=.0;w.clock=2.1
            "bend":location=Vector2(26.03,9.07);yaw=-.842;animal=1.732
            "glen":location=Vector2(27.97,12.931);yaw=-2.742;animal=-.984
            "beck":location=Vector2(26.53,15.971);yaw=-2.751;animal=-.984
            "mouth":location=Vector2(29.041,11.659);yaw=-2.559;animal=-1.22
            "burn":location=Vector2(-7.802,-6.87);yaw=2.91;animal=-.411
            "spring":location=Vector2(-7.741,-5.719);yaw=2.918;animal=-.411
            "shore":location=Vector2(-8.159,-5.931);yaw=3.035;animal=-.466
            "dale":location=Vector2(-40.31,-73.49);yaw=-2.749;animal=-.984
            "pass":location=Vector2(-75.175,-79.439);yaw=-2.654;animal=-1.017
            "tarn":location=Vector2(23.67,13.67);yaw=-.71;animal=1.67
            "reed":location=Vector2(22.5,16.86);yaw=-.521;animal=1.976
            "rise":location=Vector2(31.8,5.3);yaw=-.783
            "meadow":location=Vector2(0,0);yaw=0.;animal=2.311;zoom=.943;pitch=-.139
            "moor":location=Vector2(-45.,-72.);yaw=.16;animal=2.341
            "clear":view.climate.preset="Clear"
            "rain":view.climate.preset="Rain"
            "dawn":w.day=.279
            "night":w.day=.861
            "peak":location=Vector2(34.2,3.14);yaw=-.699;pitch=-.281;zoom=1.12
            "home":location=w.nest.pos;yaw=-1.12;animal=1.884
            "dry":location=Vector2(66.3,-31.27);yaw=-1.272;animal=1.066
            "fen":location=Vector2(-38.,24.34);yaw=.413;animal=-2.673
        w.settle(Wild.resolve(location,.485,Wild.floor_at(location)))
        w.player.yaw=animal
        w.b.look=w.entry_gaze() if location==Wild.Continent.ENTRY else .0
        w.camera_yaw=yaw
        w.camera_pitch=pitch
        w.camera_zoom=zoom
        w.context()
        print("Place ",setting," ",w.player.pos," elev ",w.b.y," habitat ",w.region)
        if setting in ["wade","riverside"]:
            for i in frames:
                view.move(.033,true)
                view.cam.fov=41.
                var center=Vector3(-19.42,.763434,11.721)
                if setting=="riverside":center.y+=1.732
                view.cam.look_at_from_position(Vector3(-15.07,2.623434,14.002),center)
                await get_tree().process_frame
            await shot(tag+"-"+setting,0)
        else:await shot(tag+"-"+setting,frames)
    print("done")
    get_tree().quit()

