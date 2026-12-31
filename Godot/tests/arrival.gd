extends "res://tests/presentation.gd"
# Check actual arrival from each first-generation silhouette, before and after
# movement releases the camera. Sample posed vertices, including limbs and tail.
func inspect_arrival(id:String,tag:String):
    var animal=view.actors.hero
    var eye=view.cam
    var dims=eye.get_viewport().get_visible_rect().size
    var frame=bounds(animal,true)
    var head=eye.unproject_position(animal.transform*animal.r.head)/dims
    var sight=-Wild.dir(w.camera_yaw)*220.
    var horizon=eye.unproject_position(eye.position+Vector3(sight.x,.0,sight.y))/dims
    print("Arrival ",id," ",tag," head ",head," horizon ",horizon)
    check("head in view "+id+" "+tag,Rect2(.07,.09,.86,.78).has_point(head))
    check("room above "+id+" "+tag,frame.position.y>.078)
    if tag in ["hatch","idle"]:
        check("visible tail "+id+" "+tag,frame.position.x>.011 and frame.end.x<.94)
        check("feet in shot "+id+" "+tag,frame.end.y<.977)
    check("body in view "+id+" "+tag,Rect2(.0,.0,1.,1.).intersection(frame).get_area()>.72*frame.get_area())

func flight():
    await entered_world
    manual_mode=true
    var args=OS.get_cmdline_user_args()
    if "High" in args:
        Wild.settings.quality="High"
        resize()
    for id in Hatching.Kin:
        if "--some" in args and id not in args:continue
        if not choosing:offer_founders(1)
        choosing.choose(id)
        tick(.23)
        key(KEY_ENTER)
        check("introduction "+id,page=="intro")
        panels.activate("tutorial_skip")
        tick(.04)
        check("field simulation "+id,not choosing and w.player.model.foundation==id and not modal)
        check("begins at Longwater "+id,w.player.pos.distance_to(Wild.Continent.ENTRY)<.02)
        var bearing=-Wild.dir(w.camera_yaw)
        inspect_arrival(id,"hatch")
        if visual:
            await snap("arrival-"+id)
        for n in 28:tick(1./25.)
        inspect_arrival(id,"idle")
        if visual and id=="stalker":await snap("arrival-idle")
        for n in 34:
            tick(1./25.,Vector2.UP)
            if n==10:inspect_arrival(id,"step")
        inspect_arrival(id,"walk")
        if visual and (id=="stalker" or "--advancing" in args):await snap("arrival-walk-"+id)
        check("follows gaze "+id,(w.player.pos-Wild.Continent.ENTRY).dot(bearing)>1.)
        await get_tree().process_frame
    await get_tree().process_frame
    await shutdown_test()

