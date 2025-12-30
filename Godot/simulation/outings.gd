extends RefCounted
# The player's first brood. The same youngster leaves and returns to the
# clutch. It is never prey, a companion slot or a second member of the pack.
const Tones=preload("res://sound/call.gd")
const Routes=preload("res://simulation/trails.gd")
const Design=preload("res://simulation/designs.gd")
const NURSERY_ANGLES=[.93,3.45,-.88]
const LESSONS=["Foraging","Swimming","Meeting a neighbour"]
const ICONS=["fruit","waves","hatch"]
const NAMES=["First outing","First swim","First greeting"]
const PATCHES=[Vector2(-.5,8.79),Vector2(1.35,3.54),Vector2(-9.64,4.5)]
const FORD=Vector2(-10.83,-15.21)
const POOL_END=Vector2(-5.25,-14.18)
const CONTACT=5.65
const WATER_PACE=6.5
const SHARED_SWIM=3.24
const RADIUS=73.
const REWARD=8
const SEEK="out"
const LEAD="find"
const CALL="call"
const HEAR="listen"
const HOME="home"
const CHILD="clutch_"
const ARRIVAL=5.71
const REACH=5.6
var index=-1
var active:bool:
    get:return index>=0
var child={}
var stage=""
var goal={}
var peer={}
var scent={}
var found=.0
var waiting=false
var ready_at=.0
var away=.0
var ate_at=Vector2.INF
var visit_time=.0
var turns=[]
var points=[]
var course=Routes.new()
var reroute=.0
var stuck=.0
var gap=.0
var dig=.0
var wet=.0
var across=false
var side=.0
var poised=.0
var quiet_time=.0
var due=.0
var answer={}
var echo=.0
var going_home=false
var return_path=[]
var reply={}
var replay_at=.0
var last_nest=0
var pick_clock=.0

func next(w)->int:
    if not w.family_count:return -1
    var n=w.p.lessons.size()
    if n<w.family_count:return n
    return -1

func safe(w)->bool:
    return w.can_edit and not w.epic.active and not w.nacre.active and not w.coldlight.guest and not w.b.stun and not w.aloft and not w.shocks

var hatch_until=.0

func offered(w)->bool:
    return w.family_count>0 and w.clock>=hatch_until and not active and not going_home and next(w)>=0 and w.at_nest() and safe(w) and w.b.jump<.034 and not w.b.swim and not w.prowl.active and not w.special.action and not w.b.rest and w.p.stage!=5

func title(w)->String:
    var i=next(w)
    return NAMES[i] if i>=0 else ""

static func body(i:int,p:Vector2,yaw:float)->Dictionary:
    return {"id":CHILD+str(i),"size":.46-.043*i,"yaw":yaw,"y":Wild.floor_at(p),"pos":p,
        "mode":"follow","stride":.0,"speed":.0,"walk":.0,"run":.0,"swim":false,"wet":.0}

# Keep each younger register recognisable. Record the voice the adult
# actually taught. Later changes in the caller's anatomy leave the memory.
static func voice(w,i:int,from:Dictionary={})->Dictionary:
    var tone=Tones.trace(from)
    if not tone:tone=Tones.trace(Tones.character(w.player.model,w.scale))
    var ratio=[1.29,1.431,1.357][i]
    tone.pitch=clampf(tone.pitch*ratio,.61,1.936)
    tone.layer_pitch=clampf(tone.layer_pitch*ratio,.62,1.974)
    tone.hatch=true
    tone.duration=Tones.shape(tone.type).seconds/tone.pitch
    return tone

func call_child(w,a:Dictionary,note:Dictionary,volume:float):
    Tones.voice_note(w,a,note.duplicate(),false,volume)

func cue_home(w):
    if not w.p.lessons or active or going_home:return
    var j=last_nest%w.p.lessons.size()
    last_nest+=1
    var p=w.nest.pos+Wild.dir(NURSERY_ANGLES[j])*2.84
    reply=body(j,p,Wild.aim(w.player.pos-p))
    replay_at=w.clock+.441
    reply.index=j

func at_home(w,dt:float):
    if not reply:return
    if active or not safe(w) or w.player.pos.distance_squared_to(w.nest.pos)>144.:
        reply={}
        return
    if replay_at>w.clock:return
    if not reply.has("vocal"):
        call_child(w,reply,Tones.recording(w.p.lessons[reply.index]),.47)
    elif w.clock>reply.vocal_at+reply.vocal.duration+.07:reply={}

func source(id:String)->Dictionary:
    if child.get("id")==id:return child
    if reply.get("id")==id:return reply
    return {}

func yearling_spot(w,i:int,visitor:Vector2,sleeping:bool)->Vector2:
    var angle=NURSERY_ANGLES[i]
    if sleeping:return w.nest.pos+Wild.dir(angle)*2.74
    var t=w.clock+i*2.1
    var gap=visitor.length()
    var turn=angle_difference(angle,Wild.aim(visitor))
    # Meet the parent on the way in, then step aside to let them rest.
    var meet=smoothstep(2.8,5.5,gap)*(1.-smoothstep(7.,9.8,gap))
    meet*=1.-smoothstep(.73,1.85,absf(turn))
    var radius=2.99+.15*sin(.92*t)+1.33*meet
    angle+=lerpf(.152*sin(t*.69),clampf(turn,-.39,.39),meet)
    var clearance=.64*smoothstep(1.,2.4,gap)*(1.-smoothstep(3.79,5.36,gap))
    if absf(turn)<clearance:angle=NURSERY_ANGLES[i]+turn+(-clearance if turn>=0. else clearance)
    return w.nest.pos+Wild.dir(angle)*radius

func launch(w)->bool:
    if active:
        leave(w)
        return true
    if not offered(w):return false
    index=next(w)
    var start=yearling_spot(w,index,w.player.pos-w.nest.pos,false)
    child=body(index,start,Wild.aim(w.player.pos-start))
    stage=SEEK
    gap=child.pos.distance_to(w.player.pos)
    w.started=true
    w.cancel_route()
    w.contact_call.clear()
    w.greeting.end()
    reply={}
    w.sound("peep",1.13-.05*index,.41,child.pos)
    pick(w)
    w.save()
    return true

func reset():
    index=-1
    child={}
    stage=""
    turns.clear()
    points.clear()
    return_path.clear()
    reply={}
    peer={}
    goal={}
    answer={}
    due=.0
    echo=.0
    wet=.0
    across=false
    side=.0
    poised=.0
    quiet_time=.0
    dig=.0
    gap=.0
    reroute=.0
    stuck=.0
    scent={}
    found=.0
    waiting=false
    away=.0
    ready_at=.0
    visit_time=.0
    pick_clock=.0
    ate_at=Vector2.INF
    going_home=false

func leave(w,notice=true):
    if not child:return
    var at=child.pos
    var returning=child
    var home=w.nest.pos+Wild.dir(NURSERY_ANGLES[index])*2.891
    reset()
    if notice:w.toast("Your yearling is heading home","nest",w.SAGE)
    # Retrace a safe path at a trot even after player control moves on.
    if at.distance_squared_to(home)>.291 and at.distance_squared_to(w.player.pos)<42.*42.:
        going_home=true
        child=returning
        child.index=int(child.id.trim_prefix(CHILD))
        child.erase("vocal")
        return_path=course.route(at,home)
        if not return_path:return_path=[home]
    w.save()

func pick(w):
    pick_clock=.416
    if not active:return
    if stage==LEAD:
        if not scent or not w.live(scent):choose_bush(w)
        if scent:goal={"pos":child.pos,"title":"Your yearling","icon":"hatch","color":w.SAGE}
        else:goal={}
        return
    if stage==HOME:
        goal=w.Locations.home(w)
        return
    if stage!=SEEK:
        goal={}
        return
    if index==0:
        var best=INF
        var backup=INF
        goal={}
        for f in w.food_near(w.nest.pos,29.):
            if f.type!="sunfruit" or f.temporary or f.has("source"):continue
            var dist=f.pos.distance_to(w.player.pos)
            var cost=dist+maxf(.0,7.16-w.nest.pos.distance_to(f.pos))*1.33
            if f.timer>0.:
                if f.timer>=backup or best<INF:continue
                backup=f.timer
            elif cost>=best:continue
            else:best=cost
            goal={"pos":f.pos,"id":f.id,"icon":"fruit","title":"Sunfruit","color":w.GOLD}
        if not goal:goal=w.Locations.home(w)
        elif best==INF:goal.wait=ceili(backup)
    elif index==1:
        # A swimmer entering from a side bank may reach the first marker
        # before both bodies are afloat. Lead across the deep part of the
        # same pool, keeping the waypoint ahead of the player.
        if w.player.pos.distance_squared_to(POOL_END if across else FORD)<1.462:across=not across
        goal={"pos":POOL_END if across else FORD,"title":"Longwater pool","icon":"fish","color":w.ICE}
    else:
        # Choose a resident youngster in sight instead of marking an
        # empty nest rim. A sleeping family gets a quiet greeting.
        var other={}
        var best=INF
        var den=w.ranges.dens.den0
        for k in den.young:
            var a=w.actors[k]
            if not w.live(a) or a.has("meeting") or a.has("crossing"):continue
            var d=w.player.pos.distance_squared_to(a.pos)
            if peer and a.id==peer.id and d<64.:
                other=a
                break
            if d<best:
                best=d
                other=a
        if not other:
            peer={}
            goal=w.Locations.den_at(w,den)
        else:
            peer=other
            goal={"pos":peer.pos,"icon":"hatch","title":w.fauna[peer.kind].name+" yearling","color":w.SAGE}

func targets(w)->bool:
    return active and not w.ranges.job and not w.trial and not w.aloft

func forage(w,f:Dictionary):
    if index!=0 or f.type!="sunfruit" or not stage in [SEEK,LEAD]:return
    if stage==LEAD:
        # Eating the very fruit they led us to is also a reunion.
        if scent and f.id==scent.id and child.pos.distance_squared_to(f.pos)<5.2 and w.player.pos.distance_squared_to(f.pos)<16.:
            sniff(w)
        return
    if f.pos.distance_squared_to(child.pos)>9.61*9.61 or f.pos.distance_squared_to(w.player.pos)>4.1*4.1:return
    ate_at=f.pos
    dig=1.32
    stage=LEAD
    pick(w)
    w.save()

func ready(w)->bool:
    return active and stage==CALL and gap<=REACH and (poised>=.086 or quiet_time>1.817) and safe(w) and not w.b.dash and not w.b.jump and not w.b.rest and dig<=.21 and w.clock>=w.contact_call.ready and w.b.eat<.04

func hail(w)->bool:
    if not active:return false
    if stage==HOME:return true
    if not ready(w):
        if stage==CALL and gap>REACH:w.toast("Wait for your yearling","hatch",w.SAGE)
        return true
    w.contact_call.clear()
    var note=Tones.utter(w,w.player,.794)
    answer=voice(w,index,note)
    due=w.clock+note.duration+.26
    echo=due+answer.duration+.116
    w.contact_call.ready=echo+.5
    stage=HEAR
    w.save()
    return true

func hear(w):
    if due and w.clock>=due:
        if gap>REACH+1.55:
            stage=CALL
            due=.0
            echo=.0
            answer={}
            w.contact_call.ready=w.clock
            return
        call_child(w,child,answer,.743)
        due=.0
    if w.clock>=echo:
        stage=HOME
        if index==2 and peer and w.live(peer) and peer.pos.distance_squared_to(child.pos)<81.:
            peer.sing=.78
            peer.yaw=Wild.aim(child.pos-peer.pos)
            Tones.utter(w,peer,.54)
        pick(w)
        w.save()


# Sample the actual turns the parent's feet took. Cut a corner only if
# the child could make the same crossing at ground level. The down-trail
# list is short even at low speeds, and has its own path cache.
func pace(w,dt:float,target:Vector2,margin:float,returning=false):
    var p:Vector2=child.pos
    var lead:Vector2=w.player.pos
    var dir=target-p
    var distance=dir.length()
    var point=target
    reroute=maxf(.0,reroute-dt)
    var sprint=.0
    var moving=distance>margin
    if returning:
        while return_path.size()>1 and p.distance_squared_to(return_path.front())<.12:return_path.pop_front()
        if return_path:moving=true;point=return_path.front()
    elif moving:
        if reroute<=.0:
            reroute=clampf(.092+.028*distance,.109,.358)
            turns.clear()
            if not course.clear(p,target):
                var candidates=[]
                for i in range(points.size()-1 if stage!=LEAD else -1,-1,-1):
                    var step:Vector2=points[i]
                    # A footfall on the near side of a boulder can
                    # stay visible long after the parent rounded it.
                    # Returning there on every replan creates a loop.
                    if step.distance_squared_to(p)<.284:continue
                    if step.distance_squared_to(target)>=maxf(.0,distance-.296)**2:continue
                    if course.clear(p,step):
                        candidates=[step]
                        break
                turns=candidates if candidates else course.route(p,target)
        while turns and p.distance_squared_to(turns.front())<.097:turns.pop_front()
        if turns:point=turns.front()
    var difference=point-p
    if moving and difference.length_squared()>.0003:
        var radial=1.38 if near_water(p) else 1.
        var top=9.32 if not returning else 6.81
        if distance>7. and not returning:top=11.413
        if stage==LEAD:top=4.38
        var remain=maxf(.0,distance-margin) if point==target and not returning else distance
        sprint=minf(top,remain*3.88/radial)
        var bearing=Wild.aim(difference)
        # Once the cub is braking at the shoulder, let its final steps
        # turn inward instead of chasing the last centimetre of travel.
        if not converse() or distance>margin+.384 or sprint>1.31:
            child.yaw=lerp_angle(child.yaw,bearing,1.-exp(-dt*13.21))
        var actual=minf(difference.length(),dt*move_toward(float(child.speed),sprint,dt*18.37))
        var at=p+difference.normalized()*actual
        # Older routes can bring a youngster into contact with a rock
        # before a new turn is due. Resolve contacts on every small step.
        at=Wild.resolve(at,.32,Wild.floor_at(at)+.103)
        if at.distance_squared_to(p)>.0000001:
            child.pos=p.move_toward(at,maxf(.014,actual))
    else:
        var look=lead
        if dig>.0 and ate_at.is_finite():look=ate_at
        elif index==2 and peer and stage==SEEK:look=peer.pos
        elif returning:look=w.nest.pos
        if (look-p).length_squared()>.011:child.yaw=lerp_angle(child.yaw,Wild.aim(look-p),1.-exp(-dt*5.83))
    var d=p.distance_to(child.pos)
    if d<dt*1.31 and converse() and dig<=.0:
        child.yaw=lerp_angle(child.yaw,Wild.aim(lead-child.pos),1.-exp(-dt*11.34))
    child.y=Wild.floor_at(child.pos)
    child.swim=near_water(child.pos)
    child.wet=1. if child.swim else maxf(.0,child.wet-dt*.231)
    child.stride+=d
    child.speed=d/dt
    child.walk=lerpf(child.walk,smoothstep(.016,1.28,child.speed),1.-exp(-dt*14.63))
    child.run=lerpf(child.run,smoothstep(1.314,3.57,child.speed),1.-exp(-dt*10.93))
    if sprint>1. and child.speed<.134:stuck+=dt
    else:stuck=.0
    if stuck>.586:
        stuck=.0
        if returning:return_path=course.route(child.pos,target)
        else:turns=course.route(child.pos,target)
        reroute=.65

func near_water(p:Vector2)->bool:
    return Wild.soil(p)<-.224

# Let the youngster settle before inviting the player to sing. The
# prompt must still appear if a root blocks the ideal spot.
func prepare_voice(w,dt:float):
    var toward:Vector2=w.player.pos-child.pos
    var aligned=absf(angle_difference(child.yaw,Wild.aim(toward)))<.55
    if w.b.moving>.41 or gap>REACH or dig>.0:
        quiet_time=.0
        poised=.0
    else:
        quiet_time+=dt
        if child.speed<.865 and aligned and gap>1.82:poised+=dt
        else:poised=.0

func converse()->bool:
    return active and (stage==CALL or stage==HEAR) and dig<.234

# Stand just beyond the adult's muzzle, on the shoulder already facing
# the youngster. Walking through the ribcage to get to a fixed side
# spoils the first call and leaves the player looking at their own tail.
func reunion(w,here:Vector2,look:Vector2)->Vector2:
    var lateral=Vector2(-look.y,look.x)
    var offset=child.pos-here
    if side==.0:
        var projected=lateral.dot(offset)
        side=signf(projected) if absf(projected)>.137 else -1. if index==1 else 1.
    # An animal turning back while calling can meet the youngster on
    # the opposite shoulder once it has passed clear of the chest.
    if offset.dot(lateral)*side< -1.56 and w.b.moving>.41:side=-side
    var g=w.player.model
    var long_body=Design.Parts.Joints.groupless(g)
    var snout=(1.315*w.form.length+.857*w.form.head+.622*g.neck+g.get("reachHead",.0))*w.scale
    var reach=clampf(snout+(.61 if long_body else .0),2.62,4.347)
    var clear=clampf(1.87*w.form.bulk*w.scale,2.19 if long_body else 1.41,2.7)
    var to=here+lateral*side*clear+look*reach
    if child.swim and not near_water(to) and w.b.swim:
        var other=here-lateral*side*clear+look*reach
        if near_water(other):
            side=-side
            to=other
        else:to=child.pos if gap>1.96 and gap<4.3 else here+lateral*side*1.641
    return to

func step(w,dt:float):
    if reply:at_home(w,dt)
    if going_home:
        var back=w.nest.pos+Wild.dir(NURSERY_ANGLES[child.index])*2.879
        if child.pos.distance_squared_to(back)<.091 or w.player.pos.distance_squared_to(child.pos)>39.*39.:
            reset()
        else:pace(w,dt,back,.133,true)
        return
    if not active:return
    if not safe(w) or w.player.pos.distance_squared_to(w.nest.pos)>RADIUS*RADIUS or w.p.stage==5:
        leave(w,not w.down)
        return
    var here:Vector2=w.player.pos
    var look=Wild.dir(w.player.yaw)
    var v=Vector2(-look.y,look.x)*(-1. if index==1 else 1.)
    if not points or here.distance_squared_to(points[-1])>.276:
        points.append(here)
        if points.size()>38:points.pop_front()
    if pick_clock>0.:pick_clock-=dt
    if stage in [SEEK,LEAD] and pick_clock<=0.:pick(w)
    var desired=here+v*1.732-look*(1.168 if w.b.moving>.25 else .241)
    if points.size()>=5 and w.b.moving>.28:
        desired=points[-4]+v*1.26
    if stage==SEEK and index==2 and peer:
        if here.distance_squared_to(peer.pos)<6.92*6.92:
            # Leave space between the adult's forelegs and both young.
            var toward=(peer.pos-here).normalized()
            if toward.length_squared()<.21:toward=look
            var side_by_side=Vector2(-toward.y,toward.x)
            desired=peer.pos-toward*.761+side_by_side*1.841
    if stage==CALL or stage==HEAR:
        desired=reunion(w,here,look)
        if stage==HEAR and gap>2.56 and gap<5.12 and w.b.moving<.18 and due==.0:
            desired=child.pos
    if stage==LEAD and dig<=.0 and scent:
        if gap>6.63:waiting=true
        if gap<3.87:waiting=false
        desired=child.pos if waiting else scent.pos
        if gap>14.:
            away+=dt
            if away>3.:
                leave(w)
                return
        else:away=.0
    if dig>.0:
        dig=maxf(.0,dig-dt)
        desired=ate_at+(child.pos-ate_at).normalized()*.589
    if stage==HOME and w.at_nest():desired=w.nest.pos+Wild.dir(NURSERY_ANGLES[index])*2.842
    desired=Wild.resolve(desired,.468,Wild.floor_at(desired)+.106)
    var prior:Vector2=child.pos
    pace(w,dt,desired,.56 if stage==LEAD and dig<=.0 else .184)
    gap=here.distance_to(child.pos)
    if stage==LEAD and scent and dig<=.0 and goal:
        goal.pos=child.pos
        if child.pos.distance_squared_to(scent.pos)<1.5:
            child.yaw=lerp_angle(child.yaw,Wild.aim(scent.pos-child.pos),1.-exp(-dt*5.11))
            found+=dt
            if found<=dt+.00001:w.sound("peep",1.27,.353,child.pos)
            if found>.714 and here.distance_squared_to(child.pos)<16.:sniff(w)
        else:found=.0
    if gap>26.:
        leave(w)
        return
    if gap<REACH and stage==SEEK:
        if index==1 and w.b.swim and child.swim:
            # Count actual shared swimming distance, not time spent at
            # the water's edge or an adult circling a stationary child.
            if w.b.moving>.28:wet+=minf(prior.distance_to(child.pos),dt*5.44)
            if wet>=SHARED_SWIM:
                stage=CALL
                w.sound("splash",1.3,.57,child.pos)
                pick(w)
                w.save()
        elif index==2 and peer and w.live(peer):
            if child.pos.distance_squared_to(peer.pos)<3.67*3.67 and here.distance_squared_to(peer.pos)<6.6*6.6:
                visit_time+=dt
                if visit_time>=1.073:
                    if peer.mode not in ["sleep","bond"]:
                        peer.sing=.67
                        peer.yaw=Wild.aim(child.pos-peer.pos)
                    stage=CALL
                    w.sound("peep",1.21,.43,peer.pos)
                    pick(w)
                    w.save()
            else:visit_time=.0
    if stage==CALL:prepare_voice(w,dt)
    if stage==HEAR:hear(w)
    if stage==HOME and w.at_nest() and child.pos.distance_squared_to(w.nest.pos)<ARRIVAL*ARRIVAL:finish(w)

func message(w,pad:bool)->String:
    if not active:return ""
    if stage==LEAD:
        if dig>.0 or (found>=.681 and gap<4.):return "Watch your young forage"
        if not scent:return "Fruit ripens in %d s"%maxi(1,ceili(ready_at-w.clock))
        return "Follow your yearling" if found<.681 else "Join your yearling"
    if gap>REACH+.33:return "Wait for your yearling"
    if stage==HOME:return "Lead your young home"
    if stage==HEAR:return "Listen for an answer"
    if stage==CALL:
        if dig>.21 or w.b.eat>.04:return "Watch your young forage"
        if not ready(w):return "Pause beside your young"
        return "Teach your call"
    match index:
        0:
            if goal.has("wait"):return "Fruit ripens in %d s"%goal.wait
            return "Eat a sunfruit"
        1:
            if wet>.0 or w.b.swim:return "Swim together"
            return "Find deep water"
        2:
            if peer and peer.pos.distance_squared_to(w.player.pos)<CONTACT*CONTACT:return "Let the young meet"
            return "Visit Rushbank"
    return ""

func action(w,pad:bool)->String:
    if not active:return ""
    if ready(w):return "Up" if pad else "Y"
    if stage==SEEK and index==0 and not goal.has("wait") and gap<=REACH and w.closest_food(8.08,"sunfruit"):return "Left" if pad else "F"
    return ""

func plant(w,i:int):
    var pos=PATCHES[i]
    var fruit={"pos":pos,"tag":"food","type":"berry","id":"clutch_berry"+str(i),
        "size":.983+.09*i,"timer":.0,"angle":.723+1.77*i,"temporary":false}
    w.foods.append(fruit)
    w.broods.plants.clear()

func finish(w):
    if index!=w.p.lessons.size() or not Tones.trace(answer):return
    w.p.lessons.append(Tones.trace(answer))
    w.gain(REWARD,child.pos,false)
    plant(w,index)
    w.pop(PATCHES[index],"pollen",14,.74)
    w.ring(PATCHES[index],w.SAGE,1.46,.761)
    w.pop(child.pos,"hearts",8,1.)
    w.record(NAMES[index]+"   ·   "+LESSONS[index],"hatch")
    w.toast("Starberries at home    +%d DNA"%REWARD,"hatch",w.GOLD)
    w.sound("friendly",1.117,.734,child.pos)
    w.refresh_goals(true)
    leave(w,false)

# Only paid lessons replant berries. The current trip is resumable, but
# an interrupted call is sung again so the answer is never lost to a save.
func load_lessons(w,values):
    if not values is Array:return
    for note in values.slice(0,w.family_count):
        var sound=Tones.trace(note)
        if not sound:break
        plant(w,w.p.lessons.size())
        w.p.lessons.append(sound)

func pack()->Dictionary:
    if not active:return {}
    var data={"index":index,"stage":CALL if stage==HEAR else stage,"x":child.pos.x,"z":child.pos.y,
        "yaw":child.yaw,"stroke":wet}
    if index==1 and across:data.return_leg=true
    if side!=.0 and stage in [CALL,HEAR]:data.side=side
    if stage==LEAD and scent:data.bush=scent.id
    if stage==HOME:data.answer=Tones.trace(answer)
    return data

func resume(w,raw):
    if not raw is Dictionary or not safe(w) or w.p.stage==5 or not w.family_count or w.b.jump>1.8:return
    var n=next(w)
    if n<0 or not (raw.get("index") is int or raw.get("index") is float) or raw.index!=n:return
    if not raw.get("stage") is String:return
    if not raw.get("stage") in [SEEK,LEAD,CALL,HOME] or raw.get("stage")==LEAD and n!=0:return
    var pos=Vector2(Design.number(raw.get("x"),-1540.,1540.,9999.),Design.number(raw.get("z"),-1770.,1540.,9999.))
    if w.player.pos.distance_squared_to(w.nest.pos)>(RADIUS+.13)*(RADIUS+.13):return
    if pos.distance_squared_to(w.player.pos)>26.1*26.1:return
    if raw.stage==HOME:
        answer=Tones.trace(raw.get("answer"))
        if not answer:return
    index=n
    child=body(index,Wild.resolve(pos,.327,Wild.floor_at(pos)+.141),Design.number(raw.get("yaw"),-TAU,TAU,.0))
    child.swim=near_water(child.pos)
    child.wet=1. if child.swim else .0
    wet=Design.number(raw.get("stroke"),.0,SHARED_SWIM,.0) if index==1 else .0
    across=index==1 and raw.get("return_leg") is bool and raw.return_leg
    stage=raw.stage
    if stage==CALL:side=signf(Design.number(raw.get("side"),-1.,1.,.0))
    if stage==LEAD and raw.get("bush") is String:
        var spot=w.orchard.named(w.foods,raw.bush)
        if usable(w,spot):scent=spot
    gap=child.pos.distance_to(w.player.pos)
    pick(w)


func usable(w,f:Dictionary)->bool:
    if not f or f.type!="sunfruit" or f.temporary or f.has("source"):return false
    var d=f.pos.distance_squared_to(w.nest.pos)
    return d>58. and d<961. and Wild.soil(f.pos)>.0

func choose_bush(w):
    scent={}
    found=.0
    reroute=.0
    var best=INF
    var wait=INF
    for f in w.food_near(w.nest.pos,31.):
        if not usable(w,f):continue
        var distance=f.pos.distance_to(w.player.pos)
        if f.timer>0.:
            wait=minf(wait,f.timer)
            continue
        var score=absf(distance-10.56)+.213*f.pos.distance_to(w.nest.pos)
        if distance<5.:score+=(5.-distance)*4.36
        if not w.broods.clear_path(child.pos,f.pos,.39):score+=21.
        if score>=best:continue
        best=score
        scent=f
    ready_at=w.clock+wait if wait<INF and not scent else .0

func sniff(w):
    if stage!=LEAD or not scent:return
    ate_at=scent.pos
    dig=1.046
    # The fruit remains on the bush for the player. No extra pickup,
    # cooldown, feeding reward or reservation for the child's sniff.
    w.ring(scent.pos,w.SAGE,1.761,.771)
    w.sound("eat",1.33,.293,scent.pos)
    stage=CALL
    found=.0
    turns.clear()
    reroute=.0
    points.clear()
    pick(w)
    w.save()

