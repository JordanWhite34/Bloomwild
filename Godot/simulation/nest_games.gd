extends RefCounted

# Bearings in 32nds of a turn from each nest's entrance. These short
# circuits and sight lines avoid deep water, steep ground and tree trunks.
# Routes are native to particular families. Everywhere else keeps its
# regular requests, including player-founded colonies and migration trails.
const CIRCUITS={
    "den4":[20,13.,8.],"den6":[3,12.,6.],"den7":[1,12.,6.],"den12":[11,12.,6.],
    "den13":[0,13.,8.],"den16":[30,13.,8.],"den21":[24,13.,8.],"den24":[25,13.,8.],
    "den27":[8,13.,8.],"den28":[4,12.,6.],"den31":[19,13.,8.],"den32":[25,13.,8.],
    "den34":[13,12.,6.],"den36":[0,13.,8.],"den41":[1,13.,8.],"den42":[8,13.,8.]
}
const CLEARINGS={
    "den0":0,"den2":0,"den10":0,"den11":0,"den14":14,"den19":24,"den22":1,
    "den23":13,"den25":1,"den26":0,"den29":6,"den30":11,"den33":4,"den35":1,
    "den38":10,"den39":8,"den40":8
}
const APPROACH=[13,9,5]
const NEAR=8.
const ROUTES=["hush","pace"]

# Give the returning yearling room to turn. A free point alone can still
# strand it on the other side of a cliff or a thicket from its family.
static func lost_spot(w,den:Dictionary)->Vector2:
    if not w.navigation:w.navigation=w.Paths.new()
    var angle=w.player.yaw
    var best=Vector2.INF
    var effort=INF
    for i in 24:
        var heading=angle+((i+1)>>1)*(PI/12. if i%2 else -PI/12.)
        var q=den.pos+Wild.dir(heading)*15.741
        if Wild.soil(q)<.11:continue
        if not w.navigation.clear(den.pos,q) or not w.navigation.clear(w.player.pos,q):continue
        if w.broods.clear_path(den.pos,q,1.06):return q
        # Clifftop nests can be steeper than a brood's usual walking
        # ground in every direction. Walk along the contour if possible.
        var last=Wild.soil(den.pos)
        var cost=.0
        for k in 16:
            var p=den.pos.lerp(q,(k+1.)/16.)
            var height=Wild.soil(p)
            if height<-.21:cost+=4.
            cost+=(height-last)*(height-last)
            last=height
        if cost<effort:
            best=q
            effort=cost
    if best.is_finite():return best
    return w.ranges.find_space(w,den.pos,w.player.yaw,15.741)

const HEARING=22.
const FOLLOW=11.2

static func call_young(w,j:Dictionary):
    if w.cooldown.sing>0.:return
    var a=w.actors[j.chick]
    var d=a.pos.distance_to(w.player.pos)
    w.contact_call.clear()
    w.free_song()
    j.reply_at=w.clock+clampf(w.b.vocal.duration+.12,.76,1.13)
    j.answer=true
    if not j.started:return
    if d>HEARING:
        w.toast("Move within 22 m of the yearling","paw")
        return
    j.called=w.clock+4.5

static func waiting(w,j:Dictionary,d:float)->bool:
    return d>FOLLOW and w.clock>j.called

static func lead_young(w,j:Dictionary,a:Dictionary,d:float,dt:float):
    if not j.started:
        if d<3.56 or d<minf(9.5,w.voice_range) and w.b.sing>.14:
            j.started=true
            j.count=1
            w.ring(a.pos,w.SAGE,2.68,.629)
            w.toast("Lead the yearling home","nest")
            w.sound("friendly",1.284)
        else:a.yaw=lerp_angle(a.yaw,Wild.aim(w.player.pos-a.pos),1.-exp(-dt*3.42))
    if not j.started or waiting(w,j,d):
        a.mode="lost"
        w.idle(a,dt)
        return
    a.mode="follow"
    var back=w.player.pos.distance_to(j.home.pos)<3.45
    var goal=j.home.pos if back else w.player.pos
    var gap=a.pos.distance_to(goal)
    if gap<1.416:
        w.idle(a,dt)
        return
    if w.clock>j.next_turn:
        j.next_turn=w.clock+.35
        j.trail=[] if w.navigation.clear(a.pos,goal) else w.navigation.route(a.pos,goal)
    while j.trail and a.pos.distance_to(j.trail[0])<1.2:j.trail.pop_front()
    var aim=j.trail[0] if j.trail else goal
    w.walk(a,Wild.aim(aim-a.pos),clampf(gap*1.76,1.9,w.movement*1.36),dt)

static func rescue(w,j:Dictionary):
    var a=w.actors[j.chick]
    var d=a.pos.distance_to(w.player.pos)
    var paused=waiting(w,j,d)
    if w.clock>=j.reply_at:
        if not j.started or paused or j.answer:
            w.Calls.utter(w,a,.74)
            a.sing=.67
            w.ring(a.pos,w.SAGE,1.27,.62)
        j.reply_at=w.clock+5.85
        j.answer=false
    if not j.started:return
    j.target=a if paused else j.home
    if paused:
        j.info.task="Your yearling paused. Call with Y." if d<=HEARING else "Move within 22 m of the yearling."
    elif w.player.pos.distance_to(j.home.pos)<3.45:j.info.task="Wait at the nest for the yearling."
    else:j.info.task="Lead it home. Press Y if it waits."
    if a.pos.distance_to(j.home.pos)<3.282:w.ranges.finish(w,true)

static func scheduled(id:String,day:int,other:String)->String:
    # Rotate on a different period than the four other dailies. Keep
    # the advertised raids for players looking for the defence study.
    var type="pace" if id in CIRCUITS else "hush" if id in CLEARINGS else ""
    if not type or other=="defend":return other
    var offset=0 if id in ["den4","den10","den13","den39"] else (int(id.trim_prefix("den"))+2)%3
    if (day+offset)%3!=0:return other
    return type

static func resident(w,den:Dictionary,type:String)->Dictionary:
    if (type=="pace" and den.id not in CIRCUITS) or (type=="hush" and den.id not in CLEARINGS):return {}
    # Start with a living animal from the actual family. A hired pack
    # member, injured resident or parent on a crossing is never borrowed.
    var closest={}
    var gap=15.*15.
    for id in den.adults:
        var a=w.actors[id]
        if not w.live(a) or a.ally or a.has("flight") or a.has("crossing"):continue
        if a.aggro>0. or a.venom>0. or a.stagger>0. or a.pain>0.:continue
        var d=a.pos.distance_squared_to(den.pos)
        if d<gap:
            closest=a
            gap=d
    return closest

static func start(w,j:Dictionary,a:Dictionary):
    j.target=a
    j.actors=[a.id]
    j.info=j.info.duplicate()
    j.phase="leave"
    j.label=w.fauna[a.kind].name
    j.wait=.0
    j.alert=.0
    j.last=w.player.pos
    j.last_beast=a.pos
    w.focus={}
    w.contact_call.clear()
    w.calm(a)
    a.meeting=true
    a.asleep=false
    a.turn=.0
    a.sing=.7
    w.Calls.utter(w,a,.65)
    if j.type=="pace":
        var shape=CIRCUITS[j.id]
        j.axis=Wild.dir(j.home.angle+TAU*shape[0]/32.)
        j.t=.0
        j.step=Vector2.ZERO
        j.length=.0
        j.needed=40
        j.next=point(j)
    else:
        j.axis=Wild.dir(j.home.angle+TAU*CLEARINGS[j.id]/32.)
        j.needed=APPROACH.size()+1
        j.next=j.home.pos+j.axis*16.

static func finish(w,j:Dictionary,won:bool):
    var a=j.target
    a.erase("meeting")
    if not w.live(a):return
    a.mode="idle"
    a.timer=.51
    a.turn=.0
    a.alert=.0
    a.prey=""
    a.goal=a.home
    if won:a.tame=maxf(a.tame,31.)

static func point(j:Dictionary)->Vector2:
    var shape=CIRCUITS[j.id]
    return j.home.pos+j.axis*(shape[1]*(1.-cos(j.t))+2.8)+j.axis.orthogonal()*shape[2]*sin(j.t)

static func stride(w,j:Dictionary,a:Dictionary,dt:float):
    # Walk through the regular movement system so collision, footfalls,
    # slope, stride length, turning and animation all match wild animals.
    if j.phase in ["leave","skitter"]:
        if w.broods.go(w,a,j.next,"walk",4.45 if j.phase=="skitter" else 3.84,dt,.96) or j.wait>6.:
            j.wait=.0
            j.phase="start" if j.type=="pace" else "graze"
        return
    if j.phase=="run":
        if j.next.distance_to(a.pos)<1.03:
            j.t=wrapf(j.t+TAU/36.,.0,TAU)
            j.next=point(j)
        # Quarter-turns are slower. The leader bursts across the open
        # section and then waits if its partner has fallen too far back.
        var speed=3.07+1.55*absf(sin(j.t))
        w.broods.go(w,a,j.next,"walk",speed,dt,.12)
        return
    w.idle(a,dt)
    a.mode="graze" if j.phase=="graze" else "idle"
    if a.mode!="graze":w.broods.face(a,w.player.pos,dt)

static func step(w,j:Dictionary,dt:float):
    var a=j.target
    if not w.live(a) or a.ally:
        w.ranges.finish(w,false)
        return
    j.wait+=dt
    j.alert=maxf(.0,j.alert-dt)
    var d=w.player.pos.distance_to(a.pos)
    if j.type=="pace":pace(w,j,d)
    elif not j.phase in ["leave","skitter"]:hush(w,j,d,dt)
    j.last=w.player.pos
    j.last_beast=a.pos

static func pace(w,j:Dictionary,d:float):
    if j.phase=="leave":return
    var a=j.target
    if j.phase=="start":
        if d>NEAR:
            j.info.task="Catch up   ·   Stay within 8 m"
            return
        j.phase="run"
        j.t+=TAU/36.
        j.next=point(j)
        a.sing=.72
        w.Calls.utter(w,a)
        w.ring(a.pos,w.SAGE,1.62)
    if d>14.:
        j.phase="start"
        j.info.task="Catch up   ·   Stay within 8 m"
        return
    # Only actual travelling in the leader's direction earns metres.
    # The two actors update at different rates, so accumulate player
    # movement until a corresponding animal stride is available.
    j.step+=w.player.pos-j.last
    var delta=a.pos-j.last_beast
    if delta.length_squared()>.00001:
        if d<NEAR and w.b.dash<=0. and w.b.jump<.18:
            var along=j.step.dot(delta.normalized())
            j.length+=clampf(along,.0,delta.length())
        j.step=Vector2.ZERO
    if j.length>=j.needed:
        j.count=j.needed
        w.Calls.utter(w,a)
        w.ranges.finish(w,true)
        return
    j.count=floori(j.length)
    if d>NEAR:j.info.task="Close the gap   ·   %d m away"%ceili(d)
    elif w.b.dash>0.:j.info.task="Run together without dashing"
    else:j.info.task="Run with the lead animal   ·   40 m"

static func hush(w,j:Dictionary,d:float,dt:float):
    var a=j.target
    if j.phase=="reply":
        if j.wait>1.13:
            j.count=j.needed
            a.sing=.9
            w.Calls.utter(w,a)
            w.ring(a.pos,w.SAGE,2.72)
            w.ranges.finish(w,true)
        return
    if j.phase=="call":
        j.info.task="Y    Answer the call" if d<7. else "Come within 7 m to answer"
        if j.wait>4.31:
            j.wait=.0
            w.Calls.utter(w,a,.56)
        return
    var distance=APPROACH[j.count]
    if j.phase=="graze":
        var space=distance-5 if j.count<2 else 0
        if d<space:
            j.info.task="Give it space   ·   Back up to %d m"%space
            j.wait=.0
            return
        j.info.task="Approach to %d m as it grazes"%distance
        if j.wait<1.7+.32*a.seed:return
        j.phase="watch"
        j.wait=.0
        a.alert=1.69
        a.sing=.48
        w.Calls.utter(w,a,.48)
        w.ring(a.pos,w.GOLD,1.81,.51)
    j.info.task="Stop moving   ·   Looking up"
    if j.wait<.61:return
    if (w.player.pos-j.last).length_squared()>dt*dt*.16 or w.b.jump>.17:
        j.phase="skitter"
        j.wait=.0
        j.next=j.home.pos+j.axis*18.
        j.info.task="Startled   ·   Wait for it to graze"
        w.sound("warn",1.18,.5,a.pos)
        return
    if j.wait<1.47:return
    j.wait=.0
    j.phase="graze"
    if d>distance or (j.count<2 and d<distance-5):return
    j.count+=1
    w.ring(a.pos,w.SAGE,1.6,.71)
    if j.count==APPROACH.size():
        j.phase="call"
        a.sing=1.1
        j.info.task="Y    Answer the call"
        w.Calls.utter(w,a,.85)
    else:w.sound("chime",.84+j.count*.119,.42,a.pos)

static func answer(w,j:Dictionary):
    if j.phase!="call" or w.player.pos.distance_to(j.target.pos)>7.:
        if j.phase!="reply" and j.alert<=0.:
            w.toast(j.info.task,j.info.icon)
            j.alert=2.
        return
    j.phase="reply"
    j.wait=.0
    j.info.task="Listen for a reply"
    w.b.sing=.71
    w.Calls.utter(w,w.player,.83)
    w.ring(w.player.pos,w.SAGE,2.03,.75)

