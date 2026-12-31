extends "res://tests/pollinators.gd"
# Fit real organs on the player. Compare each lamp with the glowing skin
# around it, then let an existing moth find the animal in the garden.
const Design=preload("res://simulation/designs.gd")
const Finder=preload("res://world/viewfinder.gd")
const Studies=preload("res://simulation/studies.gd")
var lamps
var stop=Vector2.ZERO

func verify(ok:bool,label:String):
    checks+=1
    if not ok:
        failures+=1
        push_error("Photophore check failed: "+label)

func dress(tail:String,lures:int,bent=false):
    var g=w.player.model
    g.form.tail=tail
    g.fanSize=.864 if tail=="lantern" else .0
    g.decorations=[]
    for i in lures:
        var item=Design.ornament("lure",true,i)
        item.angle+=.31*i
        if bent:
            Design.Shape.preset(item,"Sweep")
            item.twist=.47
            item.tilt=.31
            item.curveSide=.38
            item.endFore=.72
            item.flip=i%2==1
        g.decorations.append(item)
    w.player.model=Design.clean(g)
    view.actors.grow(w)
    view.move(.0,true)

# Average the emissive skin in the current pose, one joint at a time.
func glowing(hero)->Dictionary:
    var clusters={}
    var mesh=hero.body.mesh
    for s in mesh.get_surface_count():
        var a=mesh.surface_get_arrays(s)
        var chart=a[Mesh.ARRAY_CUSTOM1]
        var joints=a[Mesh.ARRAY_BONES]
        var weights=a[Mesh.ARRAY_WEIGHTS]
        if not chart or not joints:continue
        var points=a[Mesh.ARRAY_VERTEX]
        var stride=joints.size()/points.size()
        for i in points.size():
            if chart[i*4+3]>-.35:continue
            var p=Vector3.ZERO
            var main=0
            for n in stride:
                p+=weights[i*stride+n]*(hero.pose[joints[i*stride+n]]*points[i])
                if weights[i*stride+n]>weights[i*stride+main]:main=n
            var bone=int(joints[i*stride+main])
            if not clusters.has(bone):clusters[bone]=[]
            clusters[bone].append(hero.transform*p)
    return clusters

func tips():
    for setup in [["lantern",0,false],["taper",1,false],["taper",1,true],["lantern",1,true]]:
        dress(setup[0],setup[1],setup[2])
        weather(.89,false)
        var hero=view.actors.hero
        var expected=(1 if setup[0]=="lantern" else 0)+setup[1]*2
        verify(lamps.taps.size()==expected,"one lamp per organ %s  %s"%[setup,[lamps.taps,view.actors.hero.g.form.tail,view.actors.hero.g.decorations.size()]])
        for clock in [.4,1.7,3.1]:
            w.b.moving=.8*float(clock>1.)
            for i in 7:
                w.clock+=DT
                view.actors.player(w,DT,true)
            lamps.step(w,hero,view.climate,false,DT)
            var clusters=glowing(hero)
            for i in lamps.taps.size():
                var tap=lamps.taps[i]
                var cloud=clusters.get(tap.bone,[])
                verify(cloud.size()>5,"glowing skin on joint %d"%tap.bone)
                if not cloud:continue
                var mean=Vector3.ZERO
                for p in cloud:mean+=p/cloud.size()
                var spread=.0
                for p in cloud:spread=maxf(spread,p.distance_to(mean))
                var gap=mean.distance_to(lamps.bulbs[i].position)
                verify(gap<maxf(.06,spread),"lamp %d inside its bulb %s  %.3f / %.3f"%[i,setup,gap,spread])
        w.b.moving=.0
        for i in range(lamps.taps.size(),lamps.bulbs.size()):verify(not lamps.bulbs[i].visible,"unused lamps are dark")

func run(seconds:float,until:Callable=Callable())->bool:
    for i in int(seconds/DT):
        w.clock+=DT
        view.climate.clock=w.clock
        lamps.step(w,view.actors.hero,view.climate,view.cam.photo,DT)
        swarm.step(DT,view.actors.hero)
        if until and until.call():return true
    return false

func quiet():
    w.b.moving=.0
    w.b.run=.0
    w.battle=.0

func arrive()->bool:
    if swarm.guest and swarm.guest.age>swarm.curiosity+.2:return true
    return run(38.,func():return swarm.guest and swarm.guest.age>swarm.curiosity+.2)

func visitor():
    dress("lantern",0)
    # Stand among the flowers. The nearest patch with comets is enough.
    for offset in [Vector2.ZERO,Vector2(3.,-2.),Vector2(-4.,3.),Vector2(6.,5.),Vector2(-7.,-5.)]:
        w.settle(offset)
        quiet()
        weather(.89,false)
        stop=offset
        if arrive():break
    verify(swarm.guest!=null,"a jewel comet visits a still animal")
    if not swarm.guest:return
    var guest=swarm.guest
    var before=swarm.moths.size()
    verify(guest.comet and guest in swarm.moths and swarm.occupied.has(guest.flower.key),"an existing resident keeps its flower")
    var near=true
    var close=.0
    var path=.0
    var last=guest.pos
    for i in 40:
        run(DT)
        if swarm.guest!=guest:break
        close=maxf(close,guest.pos.distance_to(lamps.focus))
        path+=guest.pos.distance_to(last)
        near=near and guest.pos.distance_to(last)<.25
        last=guest.pos
    verify(close<lamps.radius+Finder.MOTH_REACH and path>.2 and near,"circles close to the light  %.2f %.2f"%[close,path])
    verify(swarm.moths.size()==before and swarm.moths.filter(func(m):return m==guest).size()==1,"never duplicate a moth")
    budget()

func frozen():
    if not arrive():
        verify(false,"visitor for the photograph")
        return
    var guest=swarm.guest
    var pos=guest.pos
    var age=guest.age
    var light=lamps.focus
    view.cam.photo_start()
    # Leave the garden, relight the scene, then change the weather.
    for spot in [Vector3.ZERO,Vector3(21.,3.,9.),Vector3(-34.,6.,-18.),Vector3(.0,1.,.0)]:
        for daylight in [-1.,.5,.02]:
            for preset in ["Clear","Rain"]:
                view.climate.photo_time=daylight
                view.climate.preset=preset
                view.cam.frame_point=pos+spot
                view.cam.photo_dist=3.
                view.move(.0,true)
                verify(swarm.guest==guest and guest in swarm.moths and guest.pos==pos and guest.age==age,"guest holds still %s %s %s"%[spot,daylight,preset])
                verify(lamps.focus.distance_to(light)<.0001 and lamps.invitation,"light holds still %s %s"%[spot,daylight])
    budget()
    view.climate.photo_time=-1.
    view.climate.preset="Clear"
    var finder=Finder.new()
    var seen=false
    for pitch in [.05,.3,.6]:
        for turn in 12:
            view.cam.frame_point=pos.lerp(light,.42)
            view.cam.photo_yaw=turn*TAU/12.
            view.cam.photo_pitch=pitch
            view.cam.photo_dist=2.3
            view.move(.0,true)
            seen=finder.scan(view,w).any(func(q):return q.id=="moth")
            if seen:break
        if seen:break
    verify(seen,"visitor is recognized in the frame")
    view.climate.photo_time=.5
    view.move(.0,true)
    verify(finder.scan(view,w).any(func(q):return q.id=="moth")==seen,"camera lighting never changes the subject")
    view.climate.photo_time=-1.
    view.cam.photo_dist=30.
    view.move(.0,true)
    verify(not finder.scan(view,w).any(func(q):return q.id=="moth"),"too far away")
    view.cam.photo_dist=2.3
    view.cam.frame_point=pos+Vector3.UP*9.
    view.move(.0,true)
    verify(not finder.scan(view,w).any(func(q):return q.id=="moth"),"out of frame")
    view.cam.photo_end()
    view.move(.0,true)
    run(DT*2.)
    verify(swarm.guest==guest and guest.age>age,"visit resumes after the photograph")

func withdraw():
    for reason in ["movement","rain","daylight","travel","no light"]:
        w.settle(stop)
        dress("lantern",0)
        quiet()
        weather(.89,false)
        run(5.)
        if not arrive():
            verify(false,"visitor before "+reason)
            continue
        var guest=swarm.guest
        match reason:
            "movement":w.b.moving=.9
            "rain":weather(.89,true)
            "daylight":weather(.45,false)
            "travel":
                w.settle(stop+Vector2(60.,-40.))
                view.move(.0,true)
            "no light":dress("taper",0)
        run(.2)
        verify(swarm.guest!=guest,"withdraws after "+reason)
        verify(reason=="travel" or not lamps.invitation,"closed invitation after "+reason)
        if reason=="movement":verify(guest in swarm.moths and guest.state in [Bugs.TRAVEL,Bugs.FLUSH],"flies back to the flowers")
        quiet()
        verify(swarm.moths.size()==swarm.occupied.size(),"one flower each after "+reason)

func _ready():
    Wild.settings.quality="Balanced"
    w=Sim.new()
    w.started=true
    w.day=.89
    add_child(view)
    view.setup(w)
    swarm=view.signs.pollinators
    lamps=view.signs.lamps
    tips()
    visitor()
    if swarm.guest:
        frozen()
        withdraw()
    print("Photophores ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)
