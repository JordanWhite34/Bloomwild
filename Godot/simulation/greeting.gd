extends RefCounted

# A contact call can bring the actual animal who answered to the player.
# Visitors remain part of their home group. No copy, free bond or pack slot.
const RADIUS=54.
const Paths=preload("res://simulation/trails.gd")
var active:bool:
    get:return not actor.is_empty()
var actor={}
var after=.0
var anchor=Vector2.ZERO
var start=Vector2.ZERO
var phase=""
var age=.0
var timeout=.0
var steps=[]
var bow=false
var navigator:Paths

func interested(w,a:Dictionary,d:float)->bool:
    if active or not w.p.finished or w.p.seen.size()<Wild.book.species.size():return false
    if d>RADIUS or w.ranges.job or w.special.partner or w.b.swim:return false
    if a.role!="wild" or a.has("inlet") or a.has("wading") or a.has("flight") or a.has("meeting"):return false
    if a.mode not in ["idle","walk","watch","graze"] or a.swim or a.venom>0. or not w.broods.available(a):return false
    if w.fauna[a.kind].temper=="hunter" and a.kind not in w.p.friendships:return false
    if a.den and (w.broods.gathering(a) or w.broods.patrol.get("den")==a.den):return false
    return w.known(a.kind) and w.contact_call.available(a)

func end():
    if active and actor.mode=="curious":
        actor.mode="walk"
        actor.goal=start
        actor.timer=minf(14.,actor.pos.distance_to(start)*.42+.3)
    actor={}
    steps.clear()
    phase=""
    age=.0

func listen(w):
    var call=w.contact_call
    if active:
        if not call.field(w) or w.ranges.job or w.special.partner or actor.ally or actor.aggro>0. or actor.pain>0. or actor.prey or actor.asleep or actor.has("flight") or not is_same(w.actors.get(actor.id),actor) or not w.live(actor):end()
        return
    if not call.speaker or call.after<=after:return
    after=call.after
    var a=w.actors.get(call.speaker,{})
    if not a or not interested(w,a,w.player.pos.distance_to(a.pos)):return
    if w.player.pos.distance_squared_to(call.origin)>64.:return
    anchor=w.player.pos
    start=a.pos
    if not navigator:navigator=Paths.new()
    var route=navigator.route(start,anchor)
    if not route or route[-1].distance_squared_to(anchor)>.64:return
    var from=start
    var length=.0
    for point in route:
        if not w.broods.clear_path(from,point,.4*a.size):return
        length+=from.distance_to(point)
        from=point
    if length>RADIUS*1.3:return
    actor=a
    steps=route
    age=.0
    timeout=5.+length/2.7
    phase="approach"
    w.toast(w.fauna[a.kind].name+" is coming to greet you","paw",w.SAGE)

func stride(w,a:Dictionary,dt:float)->bool:
    if not is_same(actor,a):return false
    age+=dt
    var distance=a.pos.distance_to(w.player.pos)
    var near=2.05+.55*a.size
    var speed=clampf(w.fauna[a.kind].speed*1.57,3.4,5.47)
    if phase=="approach":
        if age>timeout or w.player.pos.distance_to(anchor)>7.:
            end()
            return false
        if distance>near:
            if steps.size()>1 and a.pos.distance_squared_to(steps.front())<1.:steps.pop_front()
            var to=steps.front() if steps.size()>1 else w.player.pos
            w.broods.go(w,a,to,"curious",minf(speed,1.28+(distance-near)*1.67),dt,.33)
            return true
        phase="greeting"
        age=.0
        bow=w.fauna[a.kind].temper=="gentle"
        a.sing=.72
        w.Calls.utter(w,a,.73)
        w.ring(a.pos,w.SAGE,1.86,.61)
    if phase=="greeting":
        if age<8.4 and distance<8.:
            # A wary animal watches from one side. Grazers lower their head
            # between glances. Both stay within reach for a photo or duet.
            var dip=age>1.9 and age<3.78
            a.mode="graze" if bow and dip else "watch"
            var turn=sin(age*.86)*(.21 if bow else .66)*(-1. if a.seed<.5 else 1.)
            a.yaw=lerp_angle(a.yaw,Wild.aim(w.player.pos-a.pos)+turn,1.-exp(-5.31*dt))
            w.idle(a,dt)
            return true
        phase="return"
        age=.0
        steps=navigator.route(a.pos,start)
    if not steps or age>timeout or distance>113.:
        end()
        return false
    if w.broods.go(w,a,steps.front(),"curious",speed*.82,dt,.88):
        steps.pop_front()
        if not steps:end()
    return true
