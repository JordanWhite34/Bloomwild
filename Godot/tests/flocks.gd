extends Node3D
const Life=preload("res://simulation/simulation.gd")
const Aerial=preload("res://simulation/soaring.gd")
const Lift=preload("res://simulation/flight.gd")
const Territory=preload("res://simulation/colonies.gd")
const Design=preload("res://simulation/designs.gd")
const Archive=preload("res://simulation/archive.gd")
const Population=preload("res://world/population.gd")
const Founders=preload("res://simulation/founders.gd")
const DT=1./30.
var checks=0
var failures=0

func check(ok:bool,label:String):
    checks+=1
    if not ok:
        failures+=1
        push_error("Flock "+label)

static func drake()->Dictionary:
    var g=Founders.design("piper")
    g.form.back="wings"
    g.form.feet="six"
    g.posture="runner"
    for joint in g.joints:joint.mode="walk"
    g.form.bulk=.82
    g.mass=.81
    g.backSize=1.26
    g.wingChord=1.07
    g.flightSurface="drake"
    return Design.clean(g)

func loading():
    var g=drake()
    var original=Lift.evaluate(g)
    check(original.soar,"six-legged drake")
    var w=Life.new()
    w.player.model=g
    w.refresh_stats()
    var air=w.glide_sink
    g.backSize=.663
    g.wingChord=.66
    g.form.bulk=1.43
    g.mass=1.364
    w.refresh_stats()
    var reduced=Lift.evaluate(g)
    check(reduced and not reduced.soar and w.glide_sink>air,"short wings change descent rate")
    check(w.has_wings(),"heavy animals keep glide")
    w.settle(w.nest.pos)
    w.b.jump=14.
    w.b.vy=-1.94
    w.jump_held=true
    w.move(.044)
    check(w.b.glide and is_equal_approx(w.b.vy,-1.041*w.glide_sink),"measured change to live glide")
    g.form.back="smooth"
    g.decorations=[]
    check(not Lift.evaluate(g),"no lift from a smooth shoulder")
    for id in Lift.WEB.GRAFTS:
        var wing=Design.ornament("membrane",false,0)
        wing.membraneType=id
        wing.size=1.33
        g.form.bulk=.87
        g.mass=.91
        g.decorations=[wing]
        check(not Lift.wild_fit(g),id+" one side")
        wing.mirrored=true
        check(not Lift.wild_fit(g).is_empty(),id+" mirrored lift")
        wing.mirrored=false
        var second=wing.duplicate()
        second.angle=-wing.angle
        g.decorations=[wing,second]
        check(not Lift.wild_fit(g).is_empty(),id+" opposite singles")
        second.angle=wing.angle
        check(not Lift.wild_fit(g),id+" shared side")
        wing.size=.127
        wing.mirrored=true
        g.decorations=[wing]
        check(not Lift.wild_fit(g),id+" vestigial")
    print("Full and clipped glide sink ",air," / ",w.glide_sink)

func launch(w,den:Dictionary)->Dictionary:
    w.started=true
    w.day=.47
    w.b.safe=80.
    w.settle(den.pos+Vector2(5.,17.))
    w.selected={}
    w.near={}
    w.focus={}
    for id in den.adults:
        var a=w.actors[id]
        a.tame=.0
        a.next_flight=.0
        if a.mode!="dead":a.mode="idle"
    for j in 18:
        w.update(DT)
        for id in den.adults:
            if w.actors[id].has("flight"):return w.actors[id]
    return {}

func residents():
    var w=Life.new()
    var id=Territory.SLOTS[0]
    var stock=drake()
    var earth=Founders.design("dust")
    var den_key=Territory.den_id(id)
    var style={"nest":"eyrie","temper":"gentle","count":2,"scale":0}
    var branch={"1":earth}
    var banks=[Vector2(-72.,-3.),Vector2(184.,171.),Vector2(-208.,43.),Vector2(189.,-393.)]
    var near=Vector2.ZERO
    var pilot={}
    var den={}
    for q in banks:
        near=Territory.propose(w,q,id,104.)
        if not near.is_finite():continue
        check(w.colony.commit(w,id,stock,"Reed drakes",near,style,branch),"settled")
        den=w.ranges.dens[den_key]
        pilot=launch(w,den)
        if pilot:break
    check(not pilot.is_empty(),"an introduced bird circles an open nest")
    if not pilot:return
    var start=pilot.pos
    var rooted=0
    var airborne=0
    for tag in den.adults+den.young:
        var a=w.actors[tag]
        if a.build==1:rooted+=1
        if a.has("flight"):airborne+=1
        check(a.aero.is_empty()==(a.build==1),"relatives inherit their own loading")
        if tag in den.young:check(not Aerial.eligible(w,a),"nestlings remain grounded")
    check(rooted>0 and airborne==1 and pilot.id!=den.adults.front(),"one flier and one guarding adult")
    var p=Population.new()
    add_child(p)
    var row=p.animal(pilot,pilot.id)
    var animal=row.beast
    var most=.0
    var least=INF
    var widest=.0
    var sample=0
    for j in 108:
        w.update(DT)
        if not pilot.has("flight"):break
        if j%3:continue
        p.set_pose(w,row,pilot,1,11.,DT,true)
        check(animal.transform.is_finite() and animal.pose.all(func(t):return t.is_finite()),"finite flight pose")
        if pilot.y>pilot.ground+1.:
            for k in animal.r.legs.size():
                var leg=animal.r.legs[k]
                var root=29 if leg.rear else 30
                var base=animal.pose[root]*leg.hip
                check((animal.pose[6+k]*leg.hip).distance_to(base)<.0002,"girdle connection")
                check((animal.pose[12+k]*leg.knee).distance_to(animal.pose[6+k]*leg.knee)<.0002,"knee connection")
                check((animal.pose[32+k]*leg.heel).distance_to(animal.pose[12+k]*leg.heel)<.0002,"hock connection")
                var foot=animal.pose[18+k]*leg.foot
                check(foot.distance_to(animal.pose[32+k]*leg.foot)<.0002,"toe connection")
                least=minf(least,foot.y-leg.foot.y)
            sample+=1
        most=maxf(most,pilot.y-pilot.ground)
        widest=maxf(widest,animal.spread)
    print("Custom flock ",near," lift ",most," clearance ",least," poses ",sample)
    check(most>3.4 and widest>.97 and least>.0 and sample>11,"all three leg pairs tuck")
    var memory=Archive.pack(w)
    var clone=Archive.unpack(JSON.parse_string(JSON.stringify(memory,"",true,true)))
    check(clone!=null and clone.actors[pilot.id].aero and not clone.actors[pilot.id].has("flight"),"safe save while airborne")
    check(w.stock.assign(w,id,earth),"remove wings")
    check(pilot.pos.distance_to(start)<.01 and not pilot.has("flight") and not pilot.aero and pilot.mode!="soar","no orphaned flight")
    check(absf(pilot.y-Wild.floor_at(start))<.001,"at original takeoff point")
    check(w.stock.assign(w,id,stock,"",false,branch),"restore wings")
    pilot=launch(w,den)
    if pilot:
        for j in 69:w.update(DT)
        var moved=Territory.propose(w,near+Vector2(110.,71.),id,92.)
        check(moved.is_finite() and w.colony.commit(w,id,stock,"Reed drakes",moved,style,branch),"move flock")
        check(not pilot.has("flight") and pilot.pos.distance_to(moved)<10. and pilot.pos==pilot.home,"no return to previous home")
    else:check(false,"second patrol")
    p.free()

func follow():
    var w=Life.new()
    w.started=true
    w.day=.441
    w.b.safe=60.
    var den=w.ranges.dens.den24
    var a=w.actors[den.adults[1]]
    w.settle(w.thermals[0].pos)
    w.p.friendships.append(a.kind)
    w.join(a,true)
    w.player.model=drake()
    w.refresh_stats()
    w.b.jump=.16
    w.b.vy=11.5
    var p=Population.new()
    add_child(p)
    var row=p.animal(a,a.id)
    var highest=.0
    var opened=.0
    var aloft=0
    var followed=.0
    var ground=true
    for j in 270:
        w.update(DT,Vector2(.06,1.) if j<80 else Vector2.ZERO,true,j<83)
        if a.has("flight"):
            if j%2==0:
                p.set_pose(w,row,a,1,7.,DT,true)
                opened=maxf(opened,row.beast.spread)
                check(row.beast.transform.is_finite() and row.beast.pose.all(func(t):return t.is_finite()),"pack anatomy")
            highest=maxf(highest,a.y-a.ground)
            followed=maxf(followed,a.pos.distance_to(w.player.pos))
            ground=ground and a not in w.awake and not w.live(a)
            aloft+=1
    print("Flight formation ",highest," m, separation ",followed," m, ",aloft," ticks")
    check(aloft>32 and highest>1.62 and opened>.9,"follows player in the air")
    check(followed<16. and ground,"stays with flock and avoids ground-only targets")
    check(not a.has("flight") and w.live(a) and a.mode=="follow" and absf(a.y-a.ground)<.066,"lands with player")
    w.b.jump=5.
    w.b.vy=6.
    w.b.y=w.b.ground+5.
    w.update(DT)
    check(a.has("flight"),"can relaunch")
    w.recall(true)
    check(not a.has("flight") and a.pos.distance_to(w.player.pos)<9.,"recall grounds airborne ally")
    p.free()

func _ready():
    loading()
    residents()
    follow()
    print("Flocks ",checks," checks, ",failures," failures")
    get_tree().quit(int(failures!=0))
