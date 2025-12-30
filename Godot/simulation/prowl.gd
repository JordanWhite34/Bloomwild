extends RefCounted
# Holding Sense keeps the original tap and adds a slow, low gait. All
# perception runs on the simulation clock, including headless play.
const Calls=preload("res://sound/call.gd")
const HEADING=Vector2(.638,.77)
const HOLD=.285
const SIGHT=14.5
const REWARD=4
const INTERVAL=.074
var held=.0
var active=false
var weight=.0
var next_sample=.0
var wind=HEADING.normalized()
var rain=.0
var readings={}
var subject={}
var threat=.0
var clue=""
var listened=.0
var phrase={}
var remaining=.0
var learned=""
var chosen_id=""
var hush=.0
var hearing=1.
var range_m=6.25
var still=false

# A passing front changes both the sound floor and how far a scent carries.
# The prevailing direction matches the wind-water atlas. A local wind shift
# follows the same day and position after a save. Photo filters have no effect.
static func sky(day:float,cycle:int,actual:float=-1.)->float:
    var front=sin((day+cycle)*17.083+4.18)*.553+sin((day+cycle)*29.44-1.78)*.293+cos((day+cycle)*13.814)*.153
    var clouds=smoothstep(.184,.914,front)
    if actual<0.:actual=day
    if cycle==1 and actual<.442:clouds*=smoothstep(.383,.442,actual)
    return clouds

static func drift(day:float,cycle:int,at:Vector2)->Vector2:
    var t=(day+cycle)*TAU
    return HEADING.normalized().rotated(.437*sin(t*4.+at.x*.0031)+.19*cos(t*7.-at.y*.008))

func forget():
    hush=.0
    listened=.0
    phrase={}
    remaining=.0
    learned=""

func stop(snap=false):
    active=false
    held=.0
    next_sample=.0
    chosen_id=""
    if not readings.is_empty():readings.clear()
    subject={}
    threat=.0
    clue=""
    still=false
    forget()
    if snap:
        weight=.0

# Click or use Interact to choose a singer without approaching it.
# Keep the selection during manual movement.
func choose(a:Dictionary):
    if not active or a.get("tag")!="animal" or not eligible(a):return false
    chosen_id=a.id
    if not is_same(subject,a):
        forget()
        subject={}
        next_sample=.0
    return true

func switch(w)->bool:
    if not active or readings.size()<2:return false
    var list=[]
    for id in readings:
        if id not in w.actors or not eligible(w.actors[id]):continue
        list.append([id,readings[id].distance])
    if list.size()<2:return false
    list.sort_custom(func(a,b):return a[1]<b[1] if a[1]!=b[1] else str(a[0])<str(b[0]))
    var current=subject.get("id","")
    for i in list.size():
        if list[i][0]!=current:continue
        var a=w.actors[list[(i+1)%list.size()][0]]
        if choose(a):
            w.select(a)
            w.cancel_route()
            sample(w)
            return true
    return false

func paused_for_call(a:Dictionary)->bool:
    if not active or not is_same(a,subject) or not concealed(a):return false
    if a.mode not in ["walk","graze","idle","watch","migrating"]:return false
    if learned and hush<=.0:return false
    var delay=.0 if a.role=="migrant" else .253
    return listened>delay or phrase and remaining>.0 or hush>.0

func grounded(w)->bool:
    return not w.down and not w.b.swim and w.b.jump<=.006 and w.b.dash<=.0 and w.b.gust<=.0 and w.b.stun<=.0 and w.b.rest<=.0 and w.b.bite<=.0 and w.b.sing<=.0 and w.b.eat<=.0 and w.b.hurt<=.0 and w.battle<=.0 and not w.special.action and not w.trial and not w.nacre.active and not w.duet and not w.epic.present and not w.ranges.job and not w.tailwind.active

func input(w,dt:float,pressed:bool):
    if pressed and not w.sprinting and grounded(w):
        held+=dt
        if held>=HOLD and not active:
            active=true
            if w.focus and w.live(w.focus):choose(w.focus)
            hearing=1.+(.27 if w.fitted("earfin") else .0)+(.18 if w.form.crown=="ears" else .0)
            range_m=6.25*hearing
    elif held>0. or active:stop()
    if active or weight>0.:
        weight=lerpf(weight,1. if active else .0,1.-exp(-dt*(8.4 if active else 13.6)))
        if not active and weight<.002:weight=.0

# Walk the sightline in metres. Terrain, trunks and rocks screen vision,
# but each side can still smell or hear the other through that cover.
static func sheltered(at:Vector2,y:float,end:Vector2,h:float)->bool:
    var steps=clampi(ceili(at.distance_to(end)/.956),3,18)
    var cell=Vector2i(9000,9000)
    var axis=end-at
    var denom=maxf(.0001,axis.length_squared())
    for i in range(1,steps):
        var u=i/float(steps)
        var p=at+axis*u
        if Wild.soil(p)>lerpf(y,h,u)-.037:return true
        var key=Vector2i((p/6.).floor())
        if cell==key:continue
        cell=key
        for a in range(key.x-1,key.x+2):
            for b in range(key.y-1,key.y+2):
                var objects=Wild.objects.get(Vector2i(a,b))
                if not objects:continue
                for o in objects:
                    var middle=Vector2(o.x,o.z)
                    var fraction=axis.dot(middle-at)/denom
                    if fraction<.023 or fraction>.977 or o.top<lerpf(y,h,fraction):continue
                    if middle.distance_squared_to(at+axis*fraction)<o.r*o.r*.84:return true
    return false

static func eligible(a:Dictionary)->bool:
    return not a.ally and not a.boss and a.aggro<=0. and not a.has("flight") and not a.has("crossing") and not a.has("meeting") and a.role not in ["raider","young"] and a.mode not in ["bond","dead","flee","bolt","stalk","guard","rest","lunge","windup","roar"] and a.retreat<=.0 and a.pain<=.0

# One metric for each cue. A value of one means it has reached the animal.
# Step noise can subside again, but waiting in plain sight does not help.
func perceive(w,a:Dictionary,old:Dictionary,dt:float)->Dictionary:
    var p=w.player.pos
    var delta=p-a.pos
    var distance=maxf(.15,delta.length())
    var toward=delta/distance
    var across=Wild.dir(a.yaw).dot(toward)
    var scent=-toward.dot(wind)
    var asleep=a.mode=="sleep"
    var front=.0 if asleep else smoothstep(-.46,.714,across)
    var exposed=front>.01 and not sheltered(p,w.b.y+.936*w.scale,a.pos,a.y+1.187*a.size)
    var level=1.16 if w.night else 1.
    var hunter=w.fauna[a.kind].temper=="hunter"
    var soft=w.instinct("slip")
    var normal=8.112*level*(.5 if soft else 1.)
    var base=normal if hunter else 6.37*(.82 if soft else 1.)
    var dash=smoothstep(.21,2.81,w.b.speed)
    var see=base*front*(.812+.183*dash)*(.813 if w.night else 1.)*(1.-.131*rain) if exposed else .0
    var hear=(1.01+dash*2.26)*level*(.752 if soft else 1.)*(1.-.469*rain)
    var smell=base*(.17+.644*smoothstep(.134,.951,scent))*(1.-.39*rain)
    # At touching distance even a sleeping animal notices a warm body.
    var reach=maxf(.812+.39*a.size,maxf(hear,maxf(see,smell)))
    if asleep:reach=maxf(.812+.39*a.size,reach*.71)
    if hunter:reach=minf(normal,reach)
    var ratio=reach/distance
    var previous=float(old.get("alert",.0))
    var alert=clampf(previous+dt*(2.88 if ratio>1. else .0 if ratio>.917 else -1.83),.0,1.)
    var noticed=alert>=.999 or old.get("noticed",false) and alert>.14
    var cause="Too close"
    if see>=reach-.001:cause="In sight"
    elif smell>=reach-.001:cause="Scent carried"
    elif hear>=reach-.001:cause="Footsteps"
    return {"danger":ratio,"alert":alert,"noticed":noticed,"distance":distance,"cause":cause,
        "front":across,"scent":scent,"time":w.clock,"blocked":front>.01 and not exposed}

func concealed(a:Dictionary)->bool:
    if not active:return false
    var r=readings.get(a.id)
    return r!=null and not r.noticed and a.aggro<=0.

func ambush(w,a:Dictionary)->bool:
    if not concealed(a) or a.kind in w.p.friendships or a.tame>.0 or not eligible(a):return false
    var r=readings[a.id]
    return held>HOLD+.413 and r.front<-.286 and r.danger<1. and w.clock-r.time<.14 and a.hp>=w.fauna[a.kind].health

func match_call(w,a:Dictionary)->bool:
    if not learned or learned!=a.id or not concealed(a) or a.role=="giant" or not eligible(a):return false
    return w.player.pos.distance_to(a.pos)<=maxf(w.voice_range,range_m)

func advance(w,dt:float):
    if not active:return
    if not grounded(w):stop();return
    hush=maxf(.0,hush-dt)
    next_sample-=dt
    if next_sample<=.0:
        sample(w)
        next_sample=INTERVAL
    if subject.is_empty():return
    if not eligible(subject):
        forget()
        subject={}
        return
    still=w.b.speed<.223 and w.auto_walk.length_squared()<.001
    var r=readings.get(subject.id)
    var threshold=range_m+(.724 if phrase else .0)
    if not r or r.noticed or r.danger>1. or r.distance>threshold or subject.mode=="sleep" or not still:
        if learned!=subject.id:
            listened=maxf(.0,listened-dt*1.48)
            remaining=.0
            phrase={}
        return
    if learned==subject.id:return
    if not phrase:
        listened=minf(1.,listened+dt*hearing/1.38)
        if listened>=1.:
            # Leave room for another local call or a lingering bite.
            if subject.has("vocal") and w.clock-subject.vocal_at<subject.vocal.duration+.17:return
            phrase=Calls.utter(w,subject,.91)
            remaining=phrase.duration
            w.contact_call.ready=maxf(w.contact_call.ready,w.clock+4.)
            w.emit("listen",{"animal":subject.id,"length":phrase.duration})
    else:
        remaining-=dt
        if remaining<=.0:learn(w)

func progress()->float:
    if learned:return 1.
    if phrase:return .62+.38*clampf(1.-remaining/maxf(.01,phrase.duration),.0,1.)
    return .62*listened

func learn(w):
    var a=subject
    learned=a.id
    remaining=.0
    hush=2.491
    if not a.kind in w.p.voices:
        w.p.voices[a.kind]=Calls.trace(phrase)
        # A voice pin asks for the species. Hearing a neighbour counts too.
        if w.waypoint.get("icon")=="voice" and w.actors.get(w.waypoint.get("actor_id"),{}).get("kind")==a.kind:
            if w.command=="track":w.cancel_route()
            w.waypoint={}
        # Custom territory slots can be reused. Pay once per slot.
        var prize=REWARD if a.kind not in w.colony.SLOTS or a.kind not in w.p.voice_prizes else 0
        if a.kind in w.colony.SLOTS and prize:w.p.voice_prizes.append(a.kind)
        if prize:w.gain(prize,a.pos,false)
        w.record(w.fauna[a.kind].name+"   ·   Wild call","voice")
        var reward="   +%d DNA"%prize if prize else ""
        w.toast("Field calls   ·   "+w.fauna[a.kind].name+reward,"voice",w.SAGE)
        w.sound("trill",1.046,.238)
        if w.p.finished:w.refresh_goals()
        w.save()
    else:w.float_text(a.pos,"Call learned",w.SAGE,1.71*a.size)

func sample(w):
    var p=w.player.pos
    wind=drift(w.day,w.days,p)
    rain=smoothstep(.536,.978,sky(w.day,w.days))
    var now={}
    var best=INF
    var chosen={}
    var worst=.0
    var warning=""
    for a in w.awake:
        if a.pos.distance_squared_to(p)>SIGHT*SIGHT or not eligible(a):continue
        var old=readings.get(a.id,{})
        var data=perceive(w,a,old,clampf(w.clock-old.get("time",w.clock),.0,.143))
        now[a.id]=data
        var score=data.distance
        if a.id==chosen_id:score-=32.
        elif a.id==subject.get("id","") and (phrase or listened>.077 or learned) and data.distance<range_m+1.2:score-=19.
        elif a.id==w.selected.get("id"):score-=9.
        elif a.id==w.focus.get("id"):score-=3.
        elif a.id==subject.get("id",""):score-=1.33
        elif a.mode=="sleep":score+=4.
        if score<best:
            best=score
            chosen=a
        if data.danger>worst and w.fauna[a.kind].temper=="hunter" and a.kind not in w.p.friendships and a.tame<=.0:
            worst=data.danger
            warning=data.cause
    if chosen_id and not now.has(chosen_id):chosen_id=""
    if not is_same(chosen,subject):
        forget()
    subject=chosen
    readings=now
    clue=warning
    threat=worst
    if not subject.is_empty() and now[subject.id].danger>=threat:
        threat=now[subject.id].danger
        clue=now[subject.id].cause
