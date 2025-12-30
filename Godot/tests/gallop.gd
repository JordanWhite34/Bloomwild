extends Node

const Sim=preload("res://simulation/simulation.gd")
const Motor=preload("res://ui/feedback.gd")
const Hud=preload("res://ui/field_hud.gd")
const Streams=preload("res://simulation/streams.gd")
const Plain=Vector2(213.5582,100.946)
const Ford=Vector2(11.82063,-11.15871)
const Reed=Vector2(.594118,.804378)
const Stone=Vector2(51.89109,170.8094)
var checks=0
var bad=0
var w

func check(ok:bool,label:String):
    checks+=1
    if not ok:
        bad+=1
        if bad<16:push_error("Gallop "+label)

func fresh(at:Vector2,dir:Vector2,level:int=4):
    w.p.stage=level-1
    w.p.level=level
    w.refresh_stats()
    w.settle(at)
    w.started=true
    w.b.stun=.0
    w.b.rest=.0
    w.b.bite=.0
    w.b.speed=.0
    w.b.run=.0
    w.b.gust=.0
    w.b.exhausted=.0
    w.battle=.0
    w.player.stamina=100.
    w.player.yaw=Wild.aim(dir)
    w.auto_walk=dir
    w.sprinting=true
    w.cancel_route()
    w.events.clear()

func frame(dt:float):
    var n=ceili(dt/.028)
    for i in n:
        w.clock+=dt/n
        w.move(dt/n)

func crossing(start:Vector2,dir:Vector2,hz:int,want:bool,when=24.72)->float:
    fresh(start,dir)
    var name=str(start)+" / "+str(hz)+"Hz"
    var pressed=false
    var received=0
    var dt=1./hz
    var peak=.0
    var lowest=100.
    var airborne=false
    var speed=.0
    var prior_score=w.p.get("distance",0.)
    var landing=-1.
    for i in 12*hz:
        var travelled=dir.dot(w.player.pos-start)
        if not pressed and travelled>=when:
            pressed=true
            w.press_movement("jump",dir)
        var prior=w.player.stamina
        frame(dt)
        if w.b.jump>.1:airborne=true
        if w.player.stamina>prior+9.:received+=1
        if w.gallop.rush>0. and landing<0.:landing=dir.dot(w.gallop.last_landing-start)
        peak=maxf(peak,w.gallop.rush)
        speed=maxf(speed,w.b.speed)
        lowest=minf(lowest,w.player.stamina)
        if landing>0. and w.gallop.rush<=.0:break
    var e=w.events.filter(func(v):return v.event=="clear_jump")
    check(pressed and airborne,"jump launched "+name)
    check((landing>0.)==want,"clean landing "+name)
    check(received==int(want) and e.size()==int(want),"one recovery and cue "+name)
    check(peak>3.33 if want else peak<=.0,"burst "+name)
    check(lowest>=25.98 and w.player.stamina<=100.,"stamina bounded "+name)
    check(w.gallop.rush<=.0 and w.gallop.surge<.16,"burst expires "+name)
    check(w.p.distance-prior_score>29.,"distance "+name)
    if want:
        check(landing>27. and landing<34.,"jump range "+name)
        check(speed>w.movement*1.87,"speed "+name)
        if e:check(Motor.signal_for(e[0],start).w==2.,"haptic landing")
    return landing

func hold(hz:int,dt:float,seconds:float):
    for i in roundi(seconds*hz):frame(dt)

func steady(hz:int)->float:
    var dt=1./hz
    var dir=Vector2.from_angle(PI/3.)
    fresh(Plain,dir,3)
    hold(hz,dt,10.)
    var normal=Plain.distance_to(w.player.pos)
    check(w.gallop.weight<.01,"locked until level four")
    fresh(Plain,dir)
    hold(hz,dt,1.)
    check(w.gallop.weight<.01 and w.gallop.distance>4.,"no shortcut from standstill")
    hold(hz,dt,9.)
    var late=Plain.distance_to(w.player.pos)
    check(w.gallop.weight>.995 and w.b.run>.987,"full stride")
    check(late>normal*1.177 and late<normal*1.438,"cross country gain "+str(late/normal))
    check(w.player.stamina>=25.97 and w.player.stamina<26.8,"holds a dash")
    var keep=w.b.speed
    w.auto_walk=-dir
    w.move(dt)
    check(w.gallop.weight==.0 and w.b.speed<keep,"turn brakes")
    w.sprinting=false
    w.move(dt)
    check(w.player.stamina>26.1 and not w.gallop.course,"release")
    print("Pace ",hz," Hz in ten seconds ",snappedf(normal,.01)," → ",snappedf(late,.01)," m")
    return late

func restrictions():
    var dir=Vector2.from_angle(PI/3.)
    for mode in ["tide","battle","job","prowl","gust","glide","stun","dive","tailwind","bite","scout","duet","swim","rest","snap"]:
        fresh(Plain,dir)
        hold(30,1./30.,5.4)
        check(w.gallop.weight>.96,"prepared "+mode)
        match mode:
            "tide":w.trial={"site":"tide"}
            "battle":w.battle=1.
            "job":w.ranges.job={"type":"passage"}
            "prowl":w.prowl.weight=.55
            "gust":w.b.gust=1.
            "glide":w.b.glide=true
            "stun":w.b.stun=.2
            "dive":w.dive.active=true
            "tailwind":w.tailwind.active=true
            "bite":w.b.bite=.3
            "scout":w.orders.scouting=true
            "duet":w.duet={"active":true}
            "swim":w.b.swim=true
            "rest":w.b.rest=.48
            "snap":w.settle(Stone)
        if mode!="snap":
            check(w.gallop.prepare(w,.02,dir,true,1.)==.0,"restricted "+mode)
        check(not w.gallop.course and not w.gallop.cleared,"ended "+mode)
        w.trial={}
        w.ranges.job={}
        w.duet={}
        w.prowl.weight=.0
        w.dive.active=false
        w.tailwind.active=false
        w.orders.scouting=false
        w.b.swim=false
        w.b.glide=false

func group():
    w=Sim.new()
    w.p.instincts=["trail","pack","spring","slip","alpha"]
    w.p.friendships=["brist","mippit","puffle"]
    w.p.seen=Wild.book.species.duplicate()
    w.p.zones=Wild.regions.duplicate()
    w.p.nursery=2
    w.p.blooms=["grove","tide","ember","star"]
    w.p.finished=true
    var dir=Vector2.from_angle(PI/3.)
    fresh(Plain,dir,6)
    for k in w.p.friendships:w.call_ally(k)
    check(w.party.size()==3,"pack of three")
    var furthest=.0
    var gaps=.0
    var jumps=0
    for i in 308:
        var prev=w.party.map(func(a):return a.pos)
        w.update(1./30.,dir,true)
        for a in w.party:
            if i<45:continue
            var gap=w.player.pos.distance_to(a.pos)
            if a.pos.distance_to(prev[w.party.find(a)])>1.86:jumps+=1
            gaps+=gap
            furthest=maxf(furthest,gap)
    print("Pack mean ",gaps/(263.*3.)," max ",furthest," snaps ",jumps)
    check(w.gallop.weight>.97,"runs with full squad")
    check(gaps/(263.*3.)<8.3 and furthest<19.,"companions keep up")
    check(not jumps,"no pack teleportation")

func _ready():
    w=Sim.new()
    var d0=.0
    var ford=.0
    var rock=.0
    for hz in [30,60,90,120,144]:
        var d=steady(hz)
        var f=crossing(Ford,Reed,hz,true)
        var r=crossing(Stone,Vector2.UP,hz,true)
        crossing(Plain,Vector2.from_angle(PI/3.),hz,false)
        print("Land ",hz," Hz ford %.3f stone %.3f"%[f,r])
        if hz>30:
            check(absf(d-d0)<.37,"rate independent running")
            check(absf(f-ford)<.51 and absf(r-rock)<.51,"rate independent jumping")
        else:
            d0=d
            ford=f
            rock=r
    restrictions()
    group()
    check(Hud.instructions("gallop",true)[0][0]=="LT" and Hud.instructions("gallop",false)[1][0]=="Space","controller and keyboard")
    print("Gallop ",checks," checks, ",bad," failures")
    get_tree().quit(1 if bad else 0)

