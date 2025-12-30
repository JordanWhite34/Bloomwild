extends RefCounted

# Residents pay attention to footsteps on a closing course. This reaction
# borrows no actor, target or attack slot. It yields to a song, family
# business or danger on the next wildlife tick.
const PERIMETER=24.
const Prowl=preload("res://simulation/prowl.gd")
var group={}
var last=Vector2.INF
var previous=.0
var quiet_until=.0
var heard=.0
var next_voice=.0

func available(w)->bool:
    if w.p.stage<2 or w.p.elapsed<60.:return false
    if w.b.swim or w.b.glide or w.b.jump>.18 or w.b.dash>0. or w.b.bite>0. or w.b.sing>0. or w.prowl.held>0. or w.prowl.active:return false
    if not w.wind.unoccupied(w) or w.dive.active or w.outing.active or w.nacre.active or w.epic.active:return false
    return not w.greeting.active and not w.special.partner and not w.special.action and not w.orders.scouting and not w.orders.runner

func free_adult(w,a:Dictionary)->bool:
    if a.role!="wild" or a.boss or a.swim or a.venom>0. or a.has("garden") or a.has("homebound") or a.has("inlet") or a.has("wading") or a.asleep:return false
    if a.mode not in ["idle","walk","graze","watch"] or not Prowl.eligible(a) or not w.broods.available(a):return false
    if w.fauna[a.kind].temper not in ["gentle","wary"] or w.broods.gathering(a) or w.broods.patrol.get("den")==a.den:return false
    return not is_same(w.selected,a) and not is_same(w.destination,a) and w.waypoint.get("actor_id")!=a.id

func trusted(w,a:Dictionary)->bool:
    return a.tame>0. or a.den in w.p.kin or a.kind in w.p.friendships

# Watch the actual displacement, so pushing against a wall or teleporting
# to a shelter never startles an animal. Scan the existing grid only.
func observe(w):
    var pos=w.player.pos
    var dt=w.wildlife_time-previous
    var path=pos-last
    last=pos
    previous=w.wildlife_time
    if not available(w):
        group.clear()
        return
    # Attacks, takeoff and a return to camp can bypass stride entirely.
    # Replacing a custom herd can reuse the original resident IDs.
    for id in group.keys():
        var a=w.actors.get(id,{})
        if previous>=group[id].until or not is_same(a,group[id].actor) or not free_adult(w,a) or pos.distance_squared_to(a.pos)>784.:
            group.erase(id)
    var call=w.contact_call
    if call.speaker and call.after>heard:
        heard=call.after
        var singer=call.caller
        var stopped=w.b.speed<.82 and pos.distance_squared_to(call.origin)<6.25
        if stopped and singer and pos.distance_squared_to(singer.pos)<PERIMETER*PERIMETER and free_adult(w,singer):
            group.clear()
            group[singer.id]={"actor":singer,"when":previous,"until":previous+2.72,"action":"listen"}
    if group or previous<quiet_until or not w.b.sprint or w.b.speed<3.8 or not path.is_finite() or dt<=.0:return
    var speed=path.length()/dt
    if speed<3.57 or speed>13.8:return
    var course=path.normalized()
    var first={}
    var best=INF
    for i in w.neighbors(pos,PERIMETER):
        var a=w.awake[i]
        var offset=a.pos-pos
        var d=offset.length()
        if d>PERIMETER or d<2.6 or not free_adult(w,a):continue
        var lateral=absf(course.cross(offset))
        if course.dot(offset)<d*.52 or lateral>10.6:continue
        var welcome=trusted(w,a)
        var wary=a.kind in w.p.rivals and not welcome
        var reach=clampf(speed*1.44+8.+2.24*a.size,15.,21.)+(3. if wary else .0)
        if w.instinct("slip") and not welcome:reach*=.78
        if d>reach or d+lateral*.45>=best:continue
        if Prowl.sheltered(pos,w.b.y+w.scale,a.pos,a.y+1.17*a.size):continue
        best=d+lateral*.45
        first=a
    if not first:return
    # Nearby group members turn a fraction later than the first listener.
    mark(w,first,.0)
    for i in w.neighbors(first.pos,9.):
        var peer=w.awake[i]
        if peer.id==first.id or peer.kind!=first.kind or peer.den!=first.den or not free_adult(w,peer):continue
        var span=peer.pos.distance_to(first.pos)
        if span<9. and course.dot(peer.pos-pos)>.0:mark(w,peer,.1+.041*span+.094*peer.seed)
    quiet_until=previous+5.41
    var quiet=w.clock>maxf(next_voice,call.quiet_until) and w.clock-first.get("vocal_at",-51.)>9.4
    if quiet and w.ranges.migration.welcome<=0. and not w.ranges.offer:
        w.Calls.utter(w,first,.49)
        next_voice=w.clock+11.6

func mark(w,a:Dictionary,delay:float):
    var action=w.fauna[a.kind].temper
    var family=w.broods.household(a)
    # The lookout turns to watch the runner without leaving the young.
    if family and family.young and family.parents and is_same(a,family.parents.front()):
        action="listen"
    elif trusted(w,a):action="join"
    elif a.kind in w.p.rivals:action="shy"
    group[a.id]={"actor":a,"when":previous+delay,"until":previous+4.21,"action":action}

# Reserve a clear angle on the outside of the runner's line. Leave space
# for the whole body and neighboring residents, including younger animals.
func landing(w,a:Dictionary,to:Vector2)->bool:
    if to.distance_squared_to(a.home)>12.4*12.4:return false
    if not w.broods.clear_path(a.pos,to,.53*a.size+.2):return false
    if a.den:
        var center=w.ranges.dens[a.den].pos
        if Geometry2D.get_closest_point_to_segment(center,a.pos,to).distance_squared_to(center)<2.56:return false
    for i in w.neighbors(a.pos,10.):
        var other=w.awake[i]
        if other.id==a.id or other.mode=="dead":continue
        var margin=.66*(a.size+other.size)
        var end=group.get(other.id,{}).get("to",other.pos)
        if end!=other.pos and Geometry2D.segment_intersects_segment(a.pos,to,other.pos,end)!=null:return false
        for body in [other.pos,end]:
            var closest=Geometry2D.get_closest_point_to_segment(body,a.pos,to)
            if closest.distance_to(body)<minf(a.pos.distance_to(body)-.01,margin) or to.distance_to(body)<margin:return false
    return true

func choose(w,a:Dictionary,r:Dictionary,course:Vector2,offset:Vector2):
    var side=course.cross(offset)
    var across=Vector2(-course.y,course.x)*(-1. if side<.0 or side==.0 and a.seed<.5 else 1.)
    var together=r.action=="join"
    var length=clampf(1.85+1.54*a.size+1.46*a.seed,2.9,5.1)
    if together:length=6.35
    elif r.action=="wary":length*=.61
    elif r.action=="shy":length+=1.22
    # A low, six-footed Glassback makes a short dash on loose basalt.
    if a.kind=="scoria" and not together:length*=.64
    var line=(across+course*(.28+.42*a.seed)).normalized()
    if together:line=(course+across*clampf(1.29-absf(side)*.39,.0,1.29)).normalized()
    elif a.winged:line=(across+course*.86).normalized()
    var lanes=[line,across,(across-course*.26).normalized()]
    if together and absf(side)>1.61:lanes.insert(1,course)
    for direction in lanes:
        for fraction in [1.,.6]:
            var to=a.pos+direction*(length*fraction)
            if landing(w,a,to):
                r.to=to
                return
    r.action="listen"

func stride(w,a:Dictionary,dt:float)->bool:
    var r=group[a.id]
    var offset=a.pos-w.player.pos
    var time=w.wildlife_time
    if time>=r.until or offset.length_squared()>28.*28. or not is_same(a,r.actor) or not free_adult(w,a):
        group.erase(a.id)
        return false
    if time<r.when:return false
    var course=Wild.dir(w.player.yaw)
    var together=r.action=="join"
    var moving=w.b.sprint and w.b.speed>3.55
    var passing=course.dot(offset)
    var urgent=r.action=="shy"
    if r.action!="listen":
        if not moving or passing<(-5. if together else -1.86) or not together and a.tame>0.:
            r.action="listen"
            r.erase("to")
            r.until=minf(r.until,time+1.19)
        elif not r.has("to"):
            var width=7.1
            # Wary adults stand and face the runner unless in its path.
            # A winged animal needs more room to spread its wings.
            if r.action=="wary":width=5.48 if a.winged else 1.52+.78*a.size
            elif together:width=9.5
            elif urgent:width=8.1
            var distance=9.9+a.size+(1.92 if a.winged else .0)
            if urgent:distance=14.7
            elif together:distance=11.8
            elif a.kind=="pipkin":distance=13.2 # Shy Duskcaps leave early.
            if absf(course.cross(offset))<width and passing<distance:
                choose(w,a,r,course,offset)
    if r.has("to"):
        var goal=r.to-a.pos
        if goal.length_squared()>.24 and a.stuck<.26 and a.turn<=.0:
            # Pivot before pushing off. A cramped or blocked lane becomes
            # a glance, never a forced slide around a trunk or a youngster.
            if Wild.dir(a.yaw).dot(goal.normalized())<.961:
                a.mode="watch"
                w.broods.face(a,r.to,dt*(1.57 if a.size<1. else 1.19))
                w.idle(a,dt)
            else:
                var speed=clampf(w.fauna[a.kind].speed*(2.13 if together else 1.72),3.55,6.57)
                w.broods.go(w,a,r.to,"walk",speed,dt)
                # Keep this transient destination out of ordinary wandering.
                a.goal=a.pos
            return true
        r.action="listen"
        r.erase("to")
    a.mode="watch"
    w.broods.face(a,w.player.pos,dt)
    w.idle(a,dt)
    return true
