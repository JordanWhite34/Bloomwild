extends "res://tests/waterline.gd"
var best=1.
var low=.0
var edge=.0
var fastest=.0
var spin=.0
var rendered=false
var frames=0

func leap(kind:String,k:String,view_side:float,offset:float):
    var pod=w.tidebells
    var cam=view.cam
    var hero=view.actors.hero
    var arc=pod.breach
    var vp=get_viewport().get_visible_rect().size
    var label=kind+" "+k+" "+str(view_side)+" "
    var stills=vis and kind=="stalker" and k=="sound" and view_side>0.
    pod.start(w,k)
    pod.arc=1.314
    pod.clock=-14.47
    pod.position(w,.0,true)
    var eye=Wild.pos(pod.adult)+Wild.dir(pod.rot[0]+view_side)*offset
    w.settle(eye)
    w.day=.413
    w.p.bells=[k]
    var yaw=Wild.aim(eye-Wild.pos(pod.adult))
    w.camera_yaw=yaw
    w.camera_pitch=.129
    w.camera_zoom=1.
    w.player.yaw=PI+yaw
    cam.manual=.0
    var dt=1./32.
    w.clock+=1.
    w.b.safe=86.
    w.update(dt)
    w.b.moving=.0
    w.started=true
    pod.breach.promise()
    view.actors.player(w,dt,true)
    cam.move(w,hero,dt,true)
    var last=cam.position
    var forward=-cam.basis.z
    var acted=false
    var selected=0
    var times=[arc.OUT-.18,arc.TOP-.339,arc.LAND+.156,arc.LAND+.64]
    var names=["lift","leap","impact","wake"]
    var still_count=0
    for _i in range(12*32):
        w.clock+=dt
        pod.step(w,dt)
        w.events.clear()
        cam.move(w,hero,dt)
        fastest=maxf(fastest,last.distance_to(cam.position)/dt)
        spin=maxf(spin,forward.angle_to(-cam.basis.z)/dt)
        last=cam.position
        forward=-cam.basis.z
        if not arc.active:
            if acted:break
            continue
        acted=true
        if arc.age>arc.OUT-.447 and arc.age<arc.ENTRY+.14:
            frames+=1
            var axis=pod.along()*cos(pod.tilt[0])-Vector3.UP*sin(pod.tilt[0])
            for point in [pod.adult+Vector3.UP*1.868,pod.adult+axis*6.684+Vector3.UP*.811,pod.adult-axis*5.976+Vector3.UP*.631]:
                var gate=cam.unproject_position(point)/vp
                if point.y>0.:
                    best=minf(best,gate.y)
                    edge=maxf(edge,absf(gate.x-.5))
                    check(Rect2(.013,.041,.974,.84).has_point(gate),label+"airborne "+str(gate))
            var home=cam.unproject_position(hero.position+Vector3.UP*hero.r.core.y*w.scale)/vp
            low=maxf(low,home.y)
            check(home.y<.88 and home.y>.437,label+"swimmer "+str(home))
            check(cam.position.y>=.47,label+"dry eye")
            check(absf(angle_difference(cam.heading,yaw))<1.34,label+"follow angle")
        if stills and selected<times.size() and arc.age>=times[selected]:
            view.move(.017,true)
            await shot("surface-"+names[selected],2)
            selected+=1
            still_count+=1
            last=cam.position
            forward=-cam.basis.z
    if stills:rendered=still_count==4
    # While aiming, use the same fixed manual bearing. This is also
    # used by players with camera follow or motion effects disabled.
    for mode in 3:
        w.camera_yaw=yaw
        Wild.settings.follow=mode!=1
        Wild.settings.reduce_motion=mode==2
        cam.manual=26. if mode==0 else .0
        arc.age=arc.TOP
        pod.adult.x=eye.x-13.16
        pod.adult.z=eye.y-15.33
        cam.move(w,hero,dt,true)
        for j in 16:cam.move(w,hero,dt)
        check(absf(angle_difference(cam.heading,yaw))<.0002,label+"manual orbit %d"%mode)
        arc.age=arc.OFF
    Wild.settings.follow=true
    Wild.settings.reduce_motion=false
    check(acted,label+"breach")

func _ready():
    vis=DisplayServer.get_name()!="headless"
    Wild.settings.quality="High" if vis else "Balanced"
    w=Sim.new()
    w.started=true
    view=Habitat.new()
    add_child(view)
    view.setup(w)
    for kind in Ancestors.KIN:
        w.player.model=Ancestors.design(kind)
        w.refresh_stats()
        view.actors.hero.rebuild(w.player.model)
        await leap(kind,"sound",1.187,18.734)
        await leap(kind,"reach",-1.663,19.46)
        await leap(kind,"strait",2.691,18.25)
    print("Spouting ",frames," frames, head ",best," hero ",low," edge ",edge," max speed ",fastest," spin ",spin)
    check(fastest<5. and spin<1.13,"settled perspective")
    check(frames>1360,"clear of water")
    check(not vis or rendered,"action shots")
    print("Porpoise ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)

