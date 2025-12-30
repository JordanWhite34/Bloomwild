extends RefCounted
# A Deepbell can porpoise along any stretch of its existing patrol.
# At the surface its centre of mass follows a free arc. Below the
# surface, thrust and then drag take over from gravity. All ages are
# simulation seconds, so a photograph holds the animal and its wake.
const LIFT=1.54
const ASCENT=.81
const OUT=LIFT+ASCENT
const VY=10.32
const FLIGHT=2.*VY/9.81
const ENTRY=OUT+FLIGHT
const SUBMERGE=.793
const BELOW=ENTRY+SUBMERGE
const LAND=ENTRY-.448
const TOP=OUT+FLIGHT*.5
const LENGTH=BELOW+2.76
const WAIT=22.
const OFF=-100.
const HORIZON=49.
const SURGE=4.065
const APPROACH=.31
const FAST=OUT-.127
var facing=Vector2.DOWN
var course=Vector2.DOWN
var summit=Vector2.ZERO
var age=OFF
var ask=.0
var cooldown=.0
var obstructed=.0
var give_room:bool:
    get:return ask>.0 and obstructed>=1.1
var first_y=.0
var first_tilt=.0
var sign_roll=1.
var bank=.0
var impact=Vector3.ZERO
var spray=Vector3.ZERO
var impact_yaw=.0
var spray_yaw=.0
var active:bool:
    get:return age>=0.
var spray_age:float:
    get:return age-(OUT-.319)
var ring_age:float:
    get:return age-LAND

func reset():
    age=OFF
    bank=.0
    ask=.0
    cooldown=.0
    obstructed=.0

func promise():
    # Waiting underwater for a photograph or the last echo is fine.
    obstructed=.0
    ask=WAIT

func can_call(w,family)->bool:
    if not family.present or not family.id in w.p.bells or active or ask>0. or cooldown>0.:return false
    if not w.b.swim or family.range_to>HORIZON or w.dive.active or w.coldlight.guest:return false
    return not w.down and w.can_edit and not w.outing.active and w.clock>=w.contact_call.ready

func hail(w,family)->bool:
    if not can_call(w,family):return false
    w.cancel_route()
    w.contact_call.clear()
    var note=w.Calls.utter(w,w.player,.802)
    w.events.back().contact=true
    w.contact_call.ready=w.clock+note.duration+3.18
    w.contact_call.quiet_until=w.clock+note.duration+5.6
    obstructed=.0
    ask=WAIT
    return true

func tide(t:float)->float:
    # Set and release flukes a little before emerging and submerging.
    return smoothstep(APPROACH,FAST,t)*(1.-smoothstep(ENTRY,BELOW+.661,t))

func plan(family):
    # Project the middle of the leap along this particular channel.
    # A short midpoint integration handles both the tight ends and the
    # almost straight stretches of a route. Done only when calling.
    var path=family.SONGS[family.id]
    var u:Vector2=family.ahead*path[3]
    var v:Vector2=family.ahead.orthogonal()*path[4]
    var phase:float=family.arc
    var span=TOP/12.
    for i in 12:
        var seconds=span*(i+.5)
        var pace=2.534*family.tune*lerpf(family.glide,1.,1.-exp(-seconds*1.32))
        var ds=span*lerpf(pace,SURGE,tide(seconds))
        var m=phase+.5*ds/maxf(.1,(cos(phase)*u-sin(phase)*v).length())
        phase+=ds/maxf(.1,(cos(m)*u-sin(m)*v).length())
    var tangent=cos(phase)*u-sin(phase)*v
    course=tangent.normalized()
    var curvature=absf(u.cross(v))/pow(tangent.length(),3.)
    # Offset half the sagitta so the straight passage cuts the bend
    # without leaving the channel on either side.
    var inset=.25*curvature*pow(SURGE*FLIGHT*.5,2.)
    summit=path[1]+u*sin(phase)+v*cos(phase)-course.orthogonal()*inset

func corridor(here:Vector2,tangent:Vector2,pace:float)->Vector2:
    # Horizontal velocity is constant while clear of the water. Match
    # both position and velocity to the patrol at either end of the dive.
    var begin=.0
    var end=ENTRY+2.14
    if age<=begin or age>=end:
        facing=tangent
        return here
    var line=summit+course*(age-TOP)*SURGE
    if age>=FAST and age<=ENTRY:
        facing=course
        return line
    var starting=age<FAST
    var duration=FAST-begin if starting else end-ENTRY
    var part=((age-begin) if starting else (end-age))/duration
    var weight=part*part*part*(10.+part*(6.*part-15.))
    var slope=(30. if starting else -30.)*part*part*(1.-part)*(1.-part)/duration
    facing=((tangent*pace).lerp(course*SURGE,weight)+(line-here)*slope).normalized()
    return here.lerp(line,weight)

func prepare(w,family,dt:float):
    cooldown=maxf(.0,cooldown-dt)
    if active:
        age+=dt
        if age>LENGTH:
            age=OFF
            bank=.0
        return
    if ask<=.0 or not family.present:return
    if w.dive.active:return
    ask=maxf(.0,ask-dt)
    if family.range_to>HORIZON or not w.b.swim:
        ask=.0
        return
    if cooldown>0. or w.dive.held>.0 or w.b.dash>.0 or w.b.stun>.0 or w.clock<w.contact_call.ready-3.18:return
    if ask>WAIT-.621:return
    # A clear travelling lane. Don't rise through a swimmer directly
    # overhead, even if the request is a fresh call from that animal.
    plan(family)
    var local=w.player.pos-summit
    var nearest=local-course*clampf(local.dot(course),-11.4,13.8)
    if nearest.length_squared()<9.8*9.8:
        obstructed+=dt
        return
    obstructed=.0
    enter(w,family)
    age=dt

func enter(w,family):
    age=.0
    ask=.0
    cooldown=16.5
    first_y=-family.depth
    first_tilt=family.tilt[0]
    sign_roll=1. if Wild.pos(family.along()).orthogonal().dot(w.player.pos-Wild.pos(family.adult))>.0 else -1.
    family.wake=.0
    family.call_in=14.
    family.last_call=.0
    w.sound("deepbell",family.tune*1.11,.711,Wild.pos(family.snout()))

func y(level:float)->float:
    # Matching first derivatives at water entry and at takeoff keep the
    # motion continuous, even if the photo mode orbit is very tight.
    var takeoff=-1.14
    var trough=takeoff-.5*VY*ASCENT
    if age<LIFT:return lerpf(first_y,trough,smoothstep(.0,LIFT,age))
    if age<OUT:return trough+.5*VY/ASCENT*pow(age-LIFT,2.)
    if age<ENTRY:
        var t=age-OUT
        return takeoff+t*(VY-.5*9.81*t)
    var dive=takeoff-.5*VY*SUBMERGE
    if age<BELOW:return dive+.5*VY/SUBMERGE*pow(BELOW-age,2.)
    return lerpf(dive,-level,smoothstep(BELOW,LENGTH,age))

func tilt()->float:
    var ascent=smoothstep(LIFT-.628,OUT+.063,age)
    var fall=smoothstep(OUT+.119,ENTRY+.114,age)
    var bend=sin(PI*smoothstep(.0,LIFT-.352,age))*.173
    var pitch=lerpf(first_tilt,.0,smoothstep(.0,.976,age))+bend-.923*ascent+1.465*fall
    return pitch*(1.-smoothstep(ENTRY-.032,BELOW+.69,age))

func track(w,family,dt:float):
    var roll=smoothstep(OUT-.165,LAND+.066,age)*(1.-smoothstep(ENTRY-.024,BELOW+.42,age))
    bank=sign_roll*1.163*roll
    if spray_age>=.0 and spray_age<dt:
        spray=family.adult+family.along()*1.461
        spray.y=.0
        spray_yaw=family.rot[0]
        w.sound("bellwake",family.tune*.782,.951,Wild.pos(spray))
    if ring_age>=.0 and ring_age<dt:
        impact=family.adult+family.along()*3.217
        impact.y=.0
        impact_yaw=family.rot[0]
        var at=Wild.pos(impact)
        w.sound("breaker",family.tune*.919,.929,at)
        if w.player.pos.distance_squared_to(at)<54.*54.:
            w.emit("breach",{"at":at})

