extends "res://tests/living.gd"
const Founder=preload("res://simulation/founders.gd")
const Kind="herd0"
var failed=0
var checks=0

func check(condition:bool,label:String):
    if not condition:
        printerr("FAILED ",label)
        failed+=1
    checks+=1

func _ready():
    vis=DisplayServer.get_name()!="headless"
    w=Sim.new()
    w.started=true
    var place=w.colony.propose(w,Vector2(-12.,75.),Kind)
    if not place.is_finite():place=Vector2(-72.,-3.)
    var chosen=Founder.design("stalker")
    var family={"1":Founder.design("piper"),"2":Founder.design("veil")}
    check(w.colony.commit(w,Kind,chosen,"Wayfarer",place,{"scale":1,"count":2,"temper":"wary"},family),"settle")
    var offset=Vector2(-.727,-.68663)
    w.settle(place+offset*170.)
    w.day=.377
    view=Habitat.new()
    add_child(view)
    view.actors.streaming=true
    view.setup(w)
    var actors=view.actors
    var queue=actors.scheduler
    queue.disabled=false
    var kin=w.animals.filter(func(a):return a.kind==Kind)
    var entered=Time.get_ticks_msec()
    var worst=0
    var near=[]
    for distance in [146.,56.,10.]:
        w.settle(place+offset*distance)
        w.player.yaw=Wild.aim(place-w.player.pos)
        w.camera_yaw=w.player.yaw+PI
        w.camera_pitch=-.197
        w.camera_zoom=.82
        view.cam.recenter(w,true)
        # Predict each tier in isolation before checking the real culling pass.
        queue.survey(w.stock,kin,Wild.point(w.player.pos),actors.distance,actors.close)
        var frame=0
        while queue.thread or queue.pending or queue.native:
            var start=Time.get_ticks_usec()
            queue.pump(w.stock)
            worst=maxi(worst,Time.get_ticks_usec()-start)
            frame+=1
            if frame%54==0:await get_tree().process_frame
            if Time.get_ticks_msec()-entered>255000:
                check(false,"stream timeout")
                break
            OS.delay_msec(8)
        print("Ready ",distance,"m   cached ",queue.cache.size(),"  worker ",queue.queued,"  vertices ",queue.vertices,"  longest publish ",queue.max_publish)
        var low=2 if distance>100 else 1 if distance>32 else 0
        for i in 3:
            var key=actors.mesh_key(Kind,low,i)
            check(key in queue.cache,"warm body "+key)
        var start=Time.get_ticks_usec()
        view.move(.033)
        near.append(Time.get_ticks_usec()-start)
        if distance<14.:
            var count=0
            for a in actors.visible_animals:
                if a.kind!=Kind:continue
                count+=1
                var animal=actors.models[a.id].beast
                check(animal.g.form.mouth==w.stock.animal(a).form.mouth,"observed matching anatomy")
            check(count>=3,"family in frame")
            if vis:await shot("stream-arrival",2)
    print("Culling and updates ",near," us. Longest streaming update ",worst," us. Main thread new sculpts ",queue.total)
    var alive=actors.models.size()
    w.settle(Vector2(450.,450.))
    view.move(.113,true)
    check(not actors.visible_animals.any(func(a):return a.kind==Kind),"culled")
    check(not actors.models.values().any(func(a):return a.kind==Kind),"retire empty beds")
    check(alive>0 and queue.queued>=7,"coarse through detailed")
    # A second world teardown has to drain work without a displayed frame.
    queue.request(w.stock,"brist",1,1,-500.)
    queue.pump(w.stock)
    queue.stop()
    print("Field stream ",checks," checks, ",failed," failures")
    get_tree().quit(int(failed>0))
