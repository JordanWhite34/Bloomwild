extends "res://tests/gamepad.gd"
# Walk the home valley with both input schemes. These controls go
# through the actual live event queue, action guards, HUD and mixer.
const INTERVAL=.05

func step_out(direction=Vector2.ZERO):
    w.update(INTERVAL,direction)
    handle_events()
    hud.tick(INTERVAL)

func closer(point:Vector2,reach:float):
    var offset=point-w.player.pos
    step_out(offset.limit_length(1.) if offset.length()>=reach else Vector2.ZERO)

func approach(point:Vector2,reach:float):
    for n in 330:
        if w.player.pos.distance_to(point)<reach:break
        closer(point,reach)

func watch_child(name:String,side=.84):
    if w.outing.child:
        w.camera_yaw=Wild.aim(w.player.pos-w.outing.child.pos)+side
    else:w.camera_yaw=Wild.aim(w.player.pos-w.nest.pos)+side
    w.camera_pitch=.137
    var talking=w.outing.converse()
    if talking:
        view.cam.manual=.0
        if name=="answer":w.camera_yaw=view.cam.heading
    else:view.cam.manual=30.
    view.move(.07,true)
    if talking and name!="answer":
        for j in 39:view.cam.move(w,view.actors.hero,.041)
    for j in 2:tick(.047)
    await photo("yearling-"+name)

func teach_song(i:int):
    var o=w.outing
    for k in 156:
        if o.ready(w):break
        step_out()
    check("wait for young "+str(i),o.ready(w))
    if not o.ready(w):return
    await watch_child("call"+str(i),.73 if i==0 else -.54)
    check("action in HUD "+str(i),hud.hits.any(func(b):return b[0]=="hail"))
    var parent=view.actors.hero
    var young=view.actors.family[i]
    var a=view.cam.unproject_position(parent.global_transform*parent.r.core)
    var b=view.cam.unproject_position(young.global_transform*young.r.core)
    var size=get_viewport().get_visible_rect().size
    check("see both singers "+str(i),absf(a.x-b.x)>size.x*.17 and a.y<size.y*.78 and b.y<size.y*.78 and b.x>size.x*.086 and b.x<size.x*.914)
    check("parent and child keep space",o.gap>2.54 and o.gap<=o.REACH)
    check("child turns toward parent",absf(angle_difference(o.child.yaw,Wild.aim(w.player.pos-o.child.pos)))<.781)
    if i==1:
        btn_axis(JOY_AXIS_TRIGGER_LEFT,.85)
        await press_btn(JOY_BUTTON_DPAD_UP)
        btn_axis(JOY_AXIS_TRIGGER_LEFT,.0)
        check("answer while sprinting",not page)
    else:key(KEY_Y)
    check("parent sings "+str(i),o.stage==o.HEAR)
    for k in 167:
        if o.stage!=o.HEAR or o.child.has("vocal"):break
        step_out()
    check("answer "+str(i),o.child.has("vocal"))
    if i==0:await watch_child("answer",-1.13)
    for k in 160:
        if o.stage==o.HOME:break
        step_out()
    check("head home "+str(i),o.stage==o.HOME)
    approach(w.nest.pos,.97)
    for k in 93:
        if not o.active and not o.going_home:break
        step_out()
    check("remembered "+str(i),w.p.lessons.size()==i+1 and not o.active and not o.going_home)
    await watch_child("home"+str(i),-.17)

func flight():
    await entered_world
    manual_mode=true
    Wild.settings.hud="Field"
    w.p.stage=6
    w.p.finished=true
    w.p.nursery=2
    w.p.visits=["den0"]
    w.p.blooms=["grove","ember","tide","star"]
    w.p.level=6
    w.refresh_stats()
    w.refresh_goals()
    w.settle(w.nest.pos+Vector2(-.84,1.74))
    w.day=.378
    w.started=true
    view.move(.06,true)
    tick(.062)
    for j in 22:tick(.053)
    var o=w.outing
    check("discover first outing",o.offered(w))
    await watch_child("nest",-.52)
    check("action to go out",hud.hits.any(func(b):return b[0]=="outing"))
    w.mark_location(Vector2(162.,44.),"Scenic pin")
    key(KEY_O)
    check("keyboard begin",o.active and o.index==0)
    if not o.active:await shutdown_test();return
    await watch_child("meal",-1.31)
    var f=w.find_meal()
    check("forage while together",f and f.type=="sunfruit")
    check("outing compass replaces pin",hud.pin==o.goal and w.waypoint.title=="Scenic pin")
    btn_axis(JOY_AXIS_TRIGGER_LEFT,.9)
    await press_btn(JOY_BUTTON_DPAD_LEFT)
    btn_axis(JOY_AXIS_TRIGGER_LEFT,.0)
    check("forage while sprinting",not page)
    for j in 90:
        if o.stage==o.LEAD:break
        step_out()
    check("takes the lead",o.stage==o.LEAD and o.scent and f.timer>0.)
    var moved=false
    for j in 274:
        if o.stage!=o.LEAD:break
        closer(o.child.pos,2.86)
        if o.dig<=.0 and o.child.stride>4. and not moved and o.gap>2.31:
            moved=true
            await watch_child("leading",1.21)
    await teach_song(0)
    if w.p.lessons.size()!=1:await shutdown_test();return
    btn_axis(JOY_AXIS_TRIGGER_LEFT,.83)
    await press_btn(JOY_BUTTON_RIGHT_STICK)
    btn_axis(JOY_AXIS_TRIGGER_LEFT,.0)
    check("controller begin",o.active and o.index==1)
    if not o.active:await shutdown_test();return
    await watch_child("depart",.92)
    var gliding=false
    for point in [o.FORD,o.FORD+Vector2.RIGHT*4.27,o.FORD+Vector2.LEFT*4.71]:
        if o.stage!=o.SEEK:break
        for j in 260:
            if point.distance_to(w.player.pos)<.67 or o.stage!=o.SEEK:break
            closer(point,.67)
            if o.wet>.72 and not gliding:
                gliding=true
                await watch_child("pool",-1.26)
    check("swam together",gliding and o.stage==o.CALL)
    await teach_song(1)
    if w.p.lessons.size()!=2:await shutdown_test();return
    key(KEY_O)
    check("a neighbour",o.active and o.index==2 and o.peer)
    if not o.active:await shutdown_test();return
    var hello=false
    for j in 460:
        if o.stage!=o.SEEK:break
        closer(o.goal.pos,2.74)
        if o.visit_time>.35 and not hello:
            hello=true
            await watch_child("neighbour",.79)
    check("play together",hello and o.stage==o.CALL)
    await teach_song(2)
    check("no double reward",not o.offered(w))
    check("walk ends with original pin",w.marker().title=="Scenic pin")
    await shutdown_test()

