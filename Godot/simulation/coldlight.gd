extends RefCounted

# Veilrays hear through their lateral line. The caller must be in the
# same pool. A visit uses a member of the resident school, never a proxy.
# First school in Blender/highlands.py, in the river north of home.
const NURSERY=Vector2(-8.,-13.)
const REACH=6.6
const PRIZE=16
const STILL=1.36
const TINT=Color("92dad3")
var find_school:Callable
var guest=null
var distance=INF
var anchor=Vector2.INF
var prompt=false
var check_time=.0
var elapsed=.0
var first=.0
var near=.0
var shine=.0
var answered=false
var next_note=.0
var voice=0

static func dark(day:float)->bool:
    return day>=18.5/24. or day<5.5/24.

func clear():
    guest=null
    distance=INF
    anchor=Vector2.INF
    elapsed=.0
    near=.0
    shine=.0
    answered=false
    prompt=false
    check_time=.0

func safe(w)->bool:
    return w.b.swim and w.can_edit and not w.nacre.active and not w.b.stun and not w.b.dash and not w.b.bite and not w.special.action and not w.aloft and not w.shocks

func available(w)->bool:
    return dark(w.day) and w.clock>=w.contact_call.ready and find_school.is_valid() and safe(w)

func hail(w)->bool:
    if guest:return true
    if not available(w):return false
    var group=find_school.call(REACH)
    if not group:return false
    clear()
    guest=group
    anchor=w.player.pos
    w.cancel_route()
    w.contact_call.clear()
    var note=w.Calls.utter(w,w.player,.785)
    w.events.back().contact=true
    first=clampf(note.duration*.917,.917,2.313)
    w.contact_call.quiet_until=w.clock+first+6.
    w.contact_call.ready=w.clock+first+2.9
    next_note=first
    voice=0
    guest.next_leap=maxf(15.,guest.next_leap)
    return true

func learn(w):
    answered=true
    shine=1.
    elapsed=.0
    w.sound("brine",.836,.714,guest.members[0].pos)
    w.contact_call.ready=w.clock+6.4
    if w.p.coldlight:return
    w.p.coldlight=true
    if w.p.finished:w.refresh_goals()
    w.gain(PRIZE,w.player.pos,false)
    w.sound("nacre",.97,.699)
    w.record("A Veilray answered   ·   Coldlight","fish")
    w.banner("Coldlight","Paint   ·   Markings     +%d DNA"%PRIZE,"fish")
    w.save()

func step(w,dt:float):
    if not guest:
        check_time-=dt
        if not w.b.swim or not dark(w.day):
            prompt=false
        elif check_time<=.0:
            check_time=.29
            prompt=available(w) and find_school.call(REACH)!=null
        return
    elapsed+=dt
    if not safe(w) or w.player.pos.distance_squared_to(anchor)>1.42 or guest.resting:
        if not answered and w.can_edit and w.b.swim and guest.resting==false:
            w.toast("The Veilray turned away   ·   Call again when still","fish",TINT)
        clear()
        return
    if answered:
        shine=1.-smoothstep(2.4,5.6,elapsed)
        if elapsed>=5.6:clear()
        return
    var ray=guest.members[0]
    distance=ray.pos.distance_to(w.player.pos)
    if elapsed<first:return
    if elapsed>=next_note and voice<3:
        w.sound("brine",1.+voice*.122,.781,ray.pos)
        next_note=elapsed+[.696,1.416,.941][voice]
        voice+=1
    if distance<=4.32 and w.b.moving<.21:near+=dt
    else:near=maxf(.0,near-.61*dt)
    shine=smoothstep(.0,STILL,near)
    if near>=STILL:learn(w)
    elif elapsed>14.:
        w.toast("Try calling from deeper water","fish",TINT)
        clear()

