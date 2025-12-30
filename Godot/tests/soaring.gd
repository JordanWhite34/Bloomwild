extends Node3D

# This suite runs in the ordinary world and uses the population renderer.
# Optional --frames writes photos only to the QA capture directory.
const World=preload("res://simulation/simulation.gd")
const Soaring=preload("res://simulation/soaring.gd")
const Population=preload("res://world/population.gd")
const Habitat=preload("res://world/habitat.gd")
const DT=1./30.
var checks=0
var failures=0

func check(ok:bool,label:String):
    checks+=1
    if not ok:
        failures+=1
        push_error("Soaring check failed: "+label)

func summit():
    var w=World.new()
    w.started=true
    # The Divide's current brood has a clear takeoff corridor. Use
    # their real roost and reserve the first parent for its young.
    w.settle(w.ranges.dens.den24.pos+Vector2(4.,17.))
    w.day=.438
    w.b.safe=60.
    return w

func exclusions():
    var w=summit()
    var a=w.actors[w.ranges.dens.den24.adults[1]]
    check(Soaring.eligible(w,a),"ordinary adult")
    for role in ["young","migrant","rogue","raider"]:
        a.role=role
        check(not Soaring.eligible(w,a),role)
    a.role="wild"
    for mode in ["dead","guard","watch","cover","forage","carry","sleep","bond","follow","bolt","stalk","windup","lunge"]:
        a.mode=mode
        check(not Soaring.eligible(w,a),mode)
    a.mode="idle"
    for key in ["tame","aggro","venom","sing","pain","stagger"]:
        a[key]=1.
        check(not Soaring.eligible(w,a),key)
        a[key]=.0
    a.ally=true
    check(not Soaring.eligible(w,a),"companion")
    a.ally=false
    w.route=[a.pos]
    check(not Soaring.eligible(w,a),"travel")
    w.route=[]
    w.select(a)
    check(not Soaring.eligible(w,a),"selected")
    w.focus={}
    w.selected={}
    w.duet={"animal":a}
    check(not Soaring.eligible(w,a),"duet")
    w.duet={}
    w.trial={"site":"star"}
    check(not Soaring.eligible(w,a),"trial")
    w.trial={}
    w.day=.86
    check(not Soaring.eligible(w,a),"night")
    w.day=.42
    w.settle(a.pos+Vector2(3.,.0))
    check(not Soaring.eligible(w,a),"approaching player")
    var den=w.ranges.dens.den24
    check(not Soaring.has_company(w,w.actors[den.adults.front()]),"first parent stays")
    var second=w.actors[den.adults[1]]
    w.settle(den.pos+Vector2(4.,17.))
    w.broods.groups[den.id]={"trip":{"animal":second}}
    check(not Soaring.eligible(w,second),"food delivery")

func natural_behavior():
    var w=summit()
    var wild_only=true
    var reserved=true
    var launched=false
    for i in 120:
        w.update(DT)
        var groups={}
        for a in w.animals:
            if a.mode!="soar":continue
            launched=true
            wild_only=wild_only and a.kind=="zephyr" and a.role=="wild" and not a.ally
            if not a.den:continue
            reserved=reserved and a.den not in groups and a.id!=w.ranges.dens[a.den].adults.front()
            groups[a.den]=true
    check(launched,"natural departure without forced timers")
    check(wild_only,"no juveniles, migrants, hunters or allies in flight")
    check(reserved,"at most one soaring adult per den")

func eyries():
    # This is the Windward eyrie the field guide recommends. Allow
    # ordinary AI timers to choose the bird and departure angle.
    var w=summit()
    var den=w.ranges.dens.den17
    w.settle(den.pos+Vector2(4.,17.))
    var pilot={}
    for i in 180:
        w.update(DT)
        for id in den.adults:
            if w.actors[id].mode=="soar":pilot=w.actors[id]
        if pilot:break
    check(not pilot.is_empty(),"live departure at the field guide eyrie")
    if pilot:
        check(pilot.id!=den.adults[0] and pilot.flight.path_clear(pilot.size,pilot.flight.canopy()),"tight launch keeps clear of branches")
    var companion=w.actors.a117
    check(Soaring.has_company(w,companion),"a pair outside a den can patrol")
    var other=w.actors.a119
    other.mode="soar"
    check(not Soaring.has_company(w,companion),"an unguarded pair keeps one bird on the ground")

func rhythms():
    var w=summit()
    var a=w.actors[w.ranges.dens.den24.adults[1]]
    var peaks=[]
    var mids=[]
    for entry in [[.289,"play"],[.438,"patrol"],[.711,"stoop"]]:
        var f=Soaring.new()
        check(f.prepare(a,entry[0]) and f.routine==entry[1],entry[1]+" flight window")
        var y=.0
        var height=0.
        var safe=true
        for i in 91:
            var t=f.period*i/90.
            var p=f.point(f.angle(i/90.))
            var air=f.height_at(t)
            if i==45:y=air-f.height
            height=maxf(height,air-f.height)
            if air<Wild.floor_at(p)-.07:safe=false
        check(safe and height>4.2 and f.period>6.8,entry[1]+" checks the entire approach")
        check(f.point(f.angle(1.)).distance_squared_to(a.pos)<.01 and absf(f.height_at(f.period)-f.height)<.01,entry[1]+" returns to the perch")
        peaks.append(height)
        mids.append(y)
    check(mids[1]>mids[0]+.21 and mids[0]>mids[2]+.31,"foraging stoop beneath a playing bird and the high patrol")
    check(peaks[2]>mids[2]+1.6,"a hunter changes altitude")

func revised_flock():
    var w=summit()
    var a=w.actors[w.ranges.dens.den24.adults[1]]
    var g=w.stock.appearance(a.kind).duplicate(true)
    if a.kind not in w.p.seen:w.p.seen.append(a.kind)
    g.form.back="smooth"
    g.decorations=[]
    check(w.stock.assign(w,a.kind,g) and not Soaring.eligible(w,a),"a wingless custom flock stays grounded")
    var item=w.stock.Design.ornament("membrane",true,0)
    item.membraneType="drake"
    g.decorations=[item]
    check(w.stock.assign(w,a.kind,g) and Soaring.eligible(w,a),"a placed glider restores wild flight")
    var pop=Population.new()
    add_child(pop)
    var row=pop.animal(a,a.id)
    a.next_flight=.0
    w.update(DT)
    var in_flight=a.has("flight")
    check(in_flight,"a custom flock can take off")
    if in_flight:
        var b=row.beast
        pop.set_pose(w,row,a,1,12.,DT,true)
        var wing=b.r.carriers[0][0]
        var fan=b.pose[wing.start+2]
        check(wing.has("patagium") and b.spread<.01,"custom palm is folded at rest")
        for i in 83:w.update(DT)
        pop.set_pose(w,row,a,1,12.,DT,true)
        check(b.spread>.91 and not b.pose[wing.start+2].is_equal_approx(fan),"placed palm flexes on takeoff")
    pop.free()

func grounded_wings():
    var w=summit()
    var pop=Population.new()
    add_child(pop)
    var youngster=w.actors[w.ranges.dens.den24.young[0]]
    var row=pop.animal(youngster,youngster.id)
    youngster.mode="play"
    w.clock=TAU/5.63*ceilf(row.seed*5.63/TAU)-row.seed
    pop.set_pose(w,row,youngster,1,6.,DT,true)
    check(row.beast.spread>.87 and row.beast.air==0. and not youngster.has("flight"),"juvenile practice without leaving the ground")
    youngster.mode="sleep"
    youngster.asleep=true
    w.clock+=.5
    pop.set_pose(w,row,youngster,1,6.,DT,true)
    check(row.beast.spread==.0 and row.beast.wing_beat==.0,"resting juvenile folds")
    var hunter=w.ranges.rares.redwind
    row=pop.animal(hunter,hunter.id)
    hunter.mode="windup"
    hunter.tell_total=.74
    hunter.tell_left=.18
    pop.set_pose(w,row,hunter,1,11.,DT,true)
    var arm=row.beast.pose[27]
    check(row.beast.spread>.8,"hunter signals a charge")
    hunter.mode="lunge"
    hunter.timer=.155
    w.clock+=.36
    pop.set_pose(w,row,hunter,1,11.,DT,true)
    check(not arm.is_equal_approx(row.beast.pose[27]) and row.beast.pose[39].is_finite(),"hunter drives both wings into its lunge")
    pop.free()

func circuit():
    var w=summit()
    var a=w.actors[w.ranges.dens.den24.adults[1]]
    var start=a.pos
    a.next_flight=0.
    var reference=Soaring.new()
    check(reference.prepare(a),"clear flight path")
    w.update(DT)
    check(a.mode=="soar" and a.has("flight"),"launched in live_world")
    if not a.has("flight"):return
    var f=a.flight
    check(f.heading==reference.heading and f.turn==reference.turn,"repeatable launch direction")
    check(not w.live(a) and not w.legal(a) and not w.awake.has(a),"excluded from ground AI and combat")
    w.interact(a,"sing")
    check(w.duet.is_empty(),"airborne bird cannot start a song")
    var pop=Population.new()
    add_child(pop)
    var row=pop.animal(a,a.id)
    var bird=row.beast
    var highest=.0
    var speed=.0
    var last=Vector3(a.pos.x,a.y,a.pos.y)
    var max_roll=.0
    var lean=.0
    var downstroke=INF
    var upstroke=-INF
    var open_width=.0
    var folded_width=.0
    var tuck=.0
    var low=INF
    var safe=true
    var grounded=true
    var frames=0
    var shadow=false
    var tested_target=false
    var stepped=0
    var kept_flying=true
    var aimed=true
    while stepped<450 and a.mode=="soar":
        stepped+=1
        var far=f.age>f.period*.48 and f.age<f.period*.73
        pop.set_pose(w,row,a,2 if far else 1,28. if far else 8.,DT,true)
        for mat in bird.pose:
            safe=safe and mat.is_finite()
        safe=safe and bird.transform.is_finite() and a.y>=a.ground-.0001
        if far:shadow=bird.body.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON
        var root=bird.r.wings[1]
        var wing=bird.pose[27]*(root+Vector3(3.1,.21,-1.33))
        var shoulder=bird.pose[27]*root
        var foot=bird.transform*bird.pose[18]*bird.r.legs[0].foot
        if f.age<-.56 or f.age>f.period+.58:
            folded_width=maxf(folded_width,absf(wing.x))
        if f.age<0. or f.age>f.period:
            grounded=grounded and absf(foot.y-Wild.floor_at(Wild.pos(foot))-.11*a.size)<.12
        if f.age>.1 and f.age<1.65:
            downstroke=minf(downstroke,wing.y-shoulder.y)
            upstroke=maxf(upstroke,wing.y-shoulder.y)
        if f.age>1.5 and f.age<f.period-1.8:
            frames+=1
            low=minf(low,a.y-a.ground)
            tuck=maxf(tuck,(bird.pose[18]*bird.r.legs[0].foot).y)
            open_width=maxf(open_width,absf(wing.x))
            lean=maxf(lean,absf((bird.basis*bird.pose[1].basis).x.normalized().y))
        var actor=Vector3(a.pos.x,a.y,a.pos.y)
        if f.age>.2 and f.age<f.period-.2:
            var dir=Wild.pos(actor-last)
            aimed=aimed and dir.normalized().dot(Wild.dir(a.yaw))>.994
        speed=maxf(speed,actor.distance_to(last)/DT)
        last=actor
        highest=maxf(highest,a.y-a.ground)
        max_roll=maxf(max_roll,-f.bank*f.turn)
        if f.age>1.1 and not tested_target:
            var prior=w.player.pos
            w.player.pos=a.pos
            check(w.closest_beast(.01,"","zephyr").is_empty(),"no air target from directly below")
            w.player.pos=prior
            tested_target=true
        if f.age>2.91 and f.trust_until==0.:
            w.calm(a)
            a.tame=49.
            a.sing=.813
            check(not w.live(a),"greeting cannot expose a target for one frame")
        if f.age>3.2 and f.age<f.period:kept_flying=kept_flying and a.mode=="soar" and a.tame==.0
        if f.age>f.period*.77:w.settle(Vector2.ZERO)
        w.update(DT)
    check(safe,"finite poses and ground clearance")
    check(frames>90 and low>1. and highest>4.,"sustained flight")
    check(speed>7. and speed<13.,"smooth ground speed")
    check(aimed,"faces the tangent")
    check(kept_flying and a.tame>35.,"accepts a flock greeting after touchdown")
    check(w.events.any(func(e):return e.event=="sound" and e.id=="flap"),"departure sound")
    check(max_roll>.27 and max_roll<.72,"banks into turn")
    check(lean<.251,"head stable through bank")
    check(upstroke-downstroke>2.5,"power stroke")
    check(open_width>folded_width+.91,"open and fold")
    check(tuck>.49 and grounded,"feet tuck and plant")
    check(shadow,"casts shadow while airborne at distance")
    check(not a.has("flight") and a.mode!="soar","lands after player leaves")
    check(a.pos.distance_to(start)<.015 and absf(a.y-a.ground)<.01,"touchdown at perch")
    check(w.live(a) and a.next_flight>w.clock+8.,"available and resting after landing")
    print("Circuit peak ",snappedf(highest,.01)," m, speed ",snappedf(speed,.01)," m/s, bank ",snappedf(rad_to_deg(max_roll),.1)," degrees")
    pop.queue_free()

func photos():
    var w=summit()
    var a=w.actors[w.ranges.dens.den24.adults[1]]
    a.next_flight=.0
    w.update(DT)
    if not a.has("flight"):return
    var f=a.flight
    get_viewport().msaa_3d=Viewport.MSAA_2X
    var view=Habitat.new()
    add_child(view)
    view.setup(w)
    view.climate.preset="Clear"
    var cam=view.cam
    cam.photo=true
    cam.attributes=null
    cam.photo_dist=9.88
    cam.photo_fov=37.2
    for frame in [["lift",1.14,-1.19],["glide",3.855,-1.26],["bank",f.period*.5,.13],["flare",f.period-.59,1.08],["fold",f.period+.613,2.451]]:
        for i in 450:
            if f.age>=frame[1] or not a.has("flight"):break
            w.update(DT)
        if f.age<frame[1]:
            check(false,"flight stalled before "+frame[0])
            break
        cam.frame_point=Vector3(a.pos.x,a.y+a.size*1.521,a.pos.y)
        cam.shot_center=cam.frame_point
        cam.photo_yaw=a.yaw+frame[2]
        cam.photo_pitch=.893 if frame[0]=="fold" else .315
        view.move(DT,true)
        await get_tree().process_frame
        await RenderingServer.frame_post_draw
        var picture=get_viewport().get_texture().get_image()
        check(picture.save_png(Wild.captures+"soaring-"+frame[0]+".png")==OK,"save "+frame[0])
    view.queue_free()

func _ready():
    exclusions()
    natural_behavior()
    eyries()
    rhythms()
    revised_flock()
    grounded_wings()
    circuit()
    if Wild.test_run and "--frames" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
        await photos()
    print("Soaring ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)
