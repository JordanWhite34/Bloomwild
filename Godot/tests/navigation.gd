extends Node
# Cross-country and local routes use the real clearance data for the
# playable survey. Include giant roots, moving targets and the edge of the sea.
const Route=preload("res://simulation/trails.gd")
const Sim=preload("res://simulation/simulation.gd")
var w:Sim
var nav=Route.new()
var checks=0
var errors=0
var trips=0
var savings=0
var km=.0
var costs=[]

func check(ok:bool,label:String):
    checks+=1
    if ok:return
    errors+=1
    push_error("Navigation "+label)

func trace(a:Vector2,b:Vector2,title:String,margin=.32):
    var start=Time.get_ticks_usec()
    var route=nav.route(a,b)
    costs.append(Time.get_ticks_usec()-start)
    var previous=a
    var distance=.0
    var cost=.0
    var free=true
    var inside=true
    for p:Vector2 in route:
        if not p.is_finite() or p.distance_to(Route.OFFSET)>Wild.LIMIT+.0001:inside=false
        var length=previous.distance_to(p)
        distance+=length
        cost+=Route.effort(previous,p)
        # Sample the player collision hull against the physical survey,
        # independently of the grid that found this route.
        var n=ceili(length/.472)
        for i in n:
            var at=previous.lerp(p,float(i+1)/n)
            var actual=Wild.resolve(at,.478,Wild.floor_at(at)+.114)
            if actual.distance_squared_to(at)>.0001:free=false
        previous=p
    check(inside and free,title+" swept body")
    check(not route.is_empty() and previous.distance_to(b)<=margin,title+" arrival")
    check(distance<a.distance_to(b)*1.68+4.,title+" distance")
    if cost<Route.effort(a,b)*.974:savings+=1
    km+=distance*.001
    trips+=1

func landmarks():
    var start=w.player.pos
    for id in w.sites:trace(start,w.sites[id].pos,"trial "+id)
    for id in w.ranges.ids:trace(start,w.ranges.dens[id].pos,id)
    for id in w.ranges.rares:trace(start,w.ranges.rares[id].pos,id,1.57)
    for gate in w.course:
        trace(start,gate,"Tide Run")
        start=gate
    check(savings>=1,"lower effort over rough slopes")

func boundaries():
    var center=Route.OFFSET
    for dir in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
        var at=center+dir*(Wild.LIMIT-112.)
        var end=center+dir*Wild.LIMIT*3.
        var path=nav.route(at,end)
        check(path and path[-1].distance_to(center)<=Wild.LIMIT and path[-1].distance_to(center)>Wild.LIMIT-2.,"ocean clamp")
    var rng=RandomNumberGenerator.new()
    rng.seed=8517
    var count=350 if "--stress" in OS.get_cmdline_user_args() else 48
    for i in count:
        var a=Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(0.,Wild.LIMIT-1.)+center
        var b=Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(0.,Wild.LIMIT-1.)+center
        trace(nav.project(a),nav.project(b),"crossing "+str(i))

func giants():
    check(not Wild.tree_giants.is_empty(),"landmark trunks")
    for row in Wild.tree_giants:
        var origin=Wild.at(row)
        var reach=Vector2.RIGHT*(row.radius+6.)
        var a=nav.project(origin-reach)
        var b=nav.project(origin+reach)
        check(not nav.clear(a,b),"direct line blocked "+row.name)
        trace(a,b,row.name)
        var stop=nav.route(a,origin)
        check(stop and stop[-1].distance_to(origin)>=row.radius+.47,"stop clear "+row.name)

func replanning():
    var a=w.player.pos
    var b=w.sites.tide.pos
    var sample=nav.route(a,b)
    var tracked=sample.duplicate()
    sample.clear()
    check(nav.route(a,b)==tracked,"a consumed path is independent")
    for i in 9:
        a=nav.project(a+Vector2(-3.67,1.33))
        b=nav.project(b+Vector2(-2.22,2.37))
        trace(a,b,"moving track "+str(i))

func _ready():
    w=Sim.new()
    landmarks()
    boundaries()
    giants()
    replanning()
    costs.sort()
    print("%d trips over %.1f km. Median %.2f ms, p95 %.2f ms."%[trips,km,costs[trips>>1]*.001,costs[floori(trips*.95)]*.001])
    print("Navigation %d checks, %d failures"%[checks,errors])
    get_tree().quit(1 if errors else 0)
