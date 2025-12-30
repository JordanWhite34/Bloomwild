extends RefCounted

# The time for the legs to settle is independent of camera movement, frame
# rate and turn radius. Only the distance covered on foot builds the gait.
const LEVEL=4
const SETTLE=9.
const STRIDE=32.
const Streams=preload("res://simulation/streams.gd")
var distance=.0
var weight=.0
var rush=.0
var surge=.0
var course=Vector2.ZERO
var takeoff=Vector2.INF
var launch=Vector2.ZERO
var cleared=false
var last_landing=Vector2.INF

func reset():
    distance=.0
    weight=.0
    rush=.0
    surge=.0
    course=Vector2.ZERO
    takeoff=Vector2.INF
    last_landing=Vector2.INF
    cleared=false

func available(w)->bool:
    if w.rank<LEVEL or not w.wind.unoccupied(w) or w.dive.active:return false
    if w.outing.active or w.epic.active or w.nacre.active or w.prowl.weight>.05:return false
    if w.special.action or w.special.partner or w.orders.scouting or w.orders.runner:return false
    if w.greeting.active or w.b.swim or w.b.glide or w.b.has("windborne"):return false
    if w.b.gust>.0 or w.b.stun>.0 or w.b.rest>.0 or w.b.bite>.0:return false
    return true

# Weight transfers gradually to the outside legs on a turn. Compare against
# the recent heading, so steering through a wide curve costs very little.
func prepare(w,dt:float,heading:Vector2,sprint:bool,amount:float)->float:
    if not sprint or amount<.63 or not available(w):
        if distance>0. or course or rush>0.:reset()
        return .0
    if not course:course=heading
    var line=clampf(course.dot(heading),-1.,1.)
    if line<.21:
        reset()
        course=heading
        return .0
    if line<.846:
        distance=maxf(.0,distance-dt*73.*(1.-line))
        rush=maxf(.0,rush-dt*3.*(1.-line))
    course=course.lerp(heading,1.-exp(-4.6*dt)).normalized()
    rush=maxf(.0,rush-dt)
    surge=move_toward(surge,smoothstep(.0,1.11,rush),dt*2.67)
    var ready=smoothstep(SETTLE,STRIDE,distance)
    weight=move_toward(weight,ready,dt*(1.28 if ready<weight else .91))
    if w.b.dash>.0:
        takeoff=Vector2.INF
        cleared=false
    # Use the same pace as the animals we just joined at a feeding site.
    if w.ranges.migration.joined>=0:
        weight=move_toward(weight,.0,dt*3.2)
        rush=.0
    return weight*smoothstep(.63,.929,amount)*smoothstep(.0,19.,w.player.stamina)

func pace(speed:float,normal:float,weight_now:float)->float:
    if weight_now<=.0:return speed
    # Keep fast breeds quick. The cap limits extreme stacks of leg parts
    # without slowing an animal that is already faster on its own.
    var extended=minf(9.72,normal*1.884)
    var bound=minf(11.42,normal*2.214)
    return lerpf(speed,maxf(speed,lerpf(extended,bound,surge)),weight_now)

func record(w,dt:float,prior:Vector2,ground:float,airborne:bool,asked:float,stream:bool):
    if not course:return
    var b=w.b
    var p=w.player.pos
    var actual=p.distance_to(prior)
    if b.swim or b.glide or b.jumps>1 or b.has("windborne"):
        reset()
        return
    if asked>.001 and ((p-prior).dot(course)<asked*.48 or actual>asked*1.64):
        distance=maxf(.0,distance-102.*dt)
        rush=.0
        surge=.0
        takeoff=Vector2.INF
        cleared=false
        return
    if b.dash>.0:return
    if airborne:
        if not takeoff.is_finite() and b.vy>0. and b.jumps==1 and distance>SETTLE and not Streams.wet(prior):
            takeoff=prior
            launch=course
            cleared=false
        if takeoff.is_finite():
            if b.jump>.134 and not cleared:
                # Could a running animal have passed underneath this jump?
                # Test against the actual river ribbon and ground collider.
                var foot=Wild.resolve(p,.437,b.ground+.114)
                cleared=foot.distance_squared_to(p)>.0016 or Streams.wet(p) or b.ground<-.249
            if b.jump<=.001:
                var straight=(p-takeoff).dot(launch)>2.51 and launch.dot(course)>.774
                if cleared and straight and not stream and b.ground>-.05 and p.distance_squared_to(last_landing)>144.:
                    last_landing=p
                    distance=STRIDE
                    rush=3.36
                    w.emit("clear_jump")
                    w.player.stamina=minf(100.,w.player.stamina+11.)
                takeoff=Vector2.INF
                cleared=false
        return
    takeoff=Vector2.INF
    if stream:
        distance=maxf(.0,distance-dt*6.47)
    elif actual>dt*2.05:
        var rise=absf(b.ground-ground)/maxf(actual,.001)
        distance=clampf(distance+actual*(1.-2.4*smoothstep(.8,1.62,rise)),.0,STRIDE)
    else:
        distance=maxf(.0,distance-dt*8.)

