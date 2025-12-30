extends RefCounted

# Local family routines run only around the camera's part of the island.
# Patrols borrow one resident hunter. They never create prey, apply damage
# or own an animal that is interacting with the player.
const LOCAL=27.
const WATCH=9.4
const APPROACH=22.
var groups={}
var patrol={}
var defense={}
var quiet_until={}
var scan_after=0.
var plants={}

func available(a:Dictionary)->bool:
    return not a.ally and a.mode not in ["dead","bolt","bond","soar"] and a.aggro<=0. and a.stagger<=0. and not a.prey

# Only real berry and sunfruit patches attract foragers. Eating leaves does
# not take a pickup from the player. Keep references so harvests are visible.
func index_plants(w):
    for f in w.foods:
        if f.type not in ["berry","sunfruit"]:continue
        var cell=Vector2i((f.pos/10.).floor())
        if not plants.has(cell):plants[cell]=[]
        plants[cell].append(f)

func family(w,den:Dictionary)->Dictionary:
    if plants.is_empty():index_plants(w)
    var food=[]
    var cell=Vector2i((den.pos/10.).floor())
    for x in range(cell.x-1,cell.x+2):
        for y in range(cell.y-1,cell.y+2):
            for f in plants.get(Vector2i(x,y),[]):
                var d=den.pos.distance_squared_to(f.pos)
                if d>6.25 and d<90.25:food.append(f)
    return {"home":den,"start":w.wildlife_time,"parents":[],"young":[],"spots":{},"plants":food,
        "trip":{},"fetch":w.wildlife_time+1.+den.angle*.34,"reply":-1,"rest":0.}

# A short excursion must have a clear path at paw height, including the
# ground between both ends. Reject deep water, steep shelves and tree trunks.
func clear_path(at:Vector2,to:Vector2,width:float)->bool:
    var steps=maxi(1,ceili(at.distance_to(to)/.64))
    var previous=Wild.soil(at)
    for i in steps:
        var p=at.lerp(to,(i+1.)/steps)
        var y=Wild.soil(p)
        if y<-.21 or absf(y-previous)>.46:return false
        if p.distance_squared_to(Wild.resolve(p,width,y+.16))>.026:return false
        previous=y
    return true

func members(w,g:Dictionary):
    var den=g.home
    g.parents.clear()
    g.young.clear()
    for id in den.adults:
        var a=w.actors[id]
        if available(a) and a.role=="wild" and not prowling(a) and a.pos.distance_squared_to(den.pos)<196.:g.parents.append(a)
    for id in den.young:
        var young=w.actors[id]
        if available(young):g.young.append(young)

# Two hunters can approach opposite sides. Keep the young on one safe
# flank for the whole raid, even after the player turns a hunter back.
func raid(w,j:Dictionary,scan:bool):
    var g=defense
    var home=j.home.pos
    if not g:
        groups.clear()
        patrol={}
        g={"home":j.home,"parents":[],"young":[],"lanes":{},"warned":[],"posts":{},"roster":[]}
        defense=g
        for id in j.actors:g.lanes[id]=(w.actors[id].pos-home).normalized()
        var first=g.lanes[j.actors[0]]
        var away=-first-g.lanes[j.actors[1]]
        g.flank=away.normalized() if away.length()>.34 else first.orthogonal()
        if not clear_path(home+g.flank*1.46,home+g.flank*3.83,.53) and clear_path(home-g.flank*1.46,home-g.flank*3.83,.53):
            g.flank=-g.flank
    elif not scan:return
    members(w,g)
    var active=[]
    for id in j.actors:
        if w.live(w.actors[id]):active.append(id)
    var roster=active.duplicate()
    for a in g.parents+g.young:roster.append(a.id)
    if g.roster==roster:return
    var first_alarm=not g.roster
    g.roster=roster
    g.posts.clear()
    if not active:return
    var back=g.flank
    var across=back.orthogonal()
    var free=g.parents.duplicate()
    # Leave one adult close to the clutch. Stand just off the raiders'
    # approach so only the player can save the eggs.
    for id in active:
        if not free or free.size()==1 and g.parents.size()>1:break
        var to=home+g.lanes[id]*3.46+back*1.75
        var guard=free.front()
        for a in free:
            if a.pos.distance_squared_to(to)<guard.pos.distance_squared_to(to):guard=a
        free.erase(guard)
        g.posts[guard.id]={"mode":"guard","pos":to,"hunter":id}
        if first_alarm:
            first_alarm=false
            guard.sing=.87
            w.sound("call" if guard.size>.91 else "trill",1.14,.81,guard.pos)
    for i in free.size():
        var slot=i-.5*(free.size()-1)
        var to=home+back*1.91+across*(slot*1.83)
        g.posts[free[i].id]={"mode":"cover","pos":to,"hunter":active[i%active.size()]}
    for i in g.young.size():
        var slot=i-.5*(g.young.size()-1)
        var to=home+back*3.68+across*(slot*1.17)
        g.posts[g.young[i].id]={"mode":"shelter","pos":to,"hunter":active[0]}

func hold_post(w,a:Dictionary,g:Dictionary,info:Dictionary,dt:float)->bool:
    if not a.id in g.posts:return false
    var post=g.posts[a.id]
    var threat=w.actors[post.hunter]
    if go(w,a,post.pos,post.mode,info.speed*1.47,dt,.42):face(a,threat.pos,dt)
    if post.mode=="guard" and not threat.id in g.warned and w.live(threat) and a.pos.distance_squared_to(threat.pos)<10.24:
        g.warned.append(threat.id)
        a.sing=.76
        a.bite=.34
        w.sound("growl",1.08,.72,a.pos)
        w.pop(a.pos,"dust",6,.19)
    return true

func end_raid(w,j:Dictionary):
    for id in j.home.adults+j.home.young:
        var a=w.actors[id]
        if a.mode not in ["guard","cover","shelter"]:continue
        a.mode="idle"
        a.timer=1.27
    defense={}

func update(w,scan:bool):
    if w.ranges.job.get("type")=="defend" and not w.down:
        raid(w,w.ranges.job,scan)
        return
    if w.down or w.trial or w.ranges.job or w.duet:
        groups.clear()
        patrol={}
        return
    if scan:
        for den in w.ranges.dens.values():
            var gap=w.player.pos.distance_squared_to(den.pos)
            if gap>LOCAL*LOCAL:
                groups.erase(den.id)
                continue
            if not den.id in groups:groups[den.id]=family(w,den)
            var g=groups[den.id]
            members(w,g)
            if g.trip and (not available(g.trip.animal) or w.night or den.born>0. or g.parents.size()<2):g.trip={}
            if not g.trip and g.fetch<=w.wildlife_time and not w.night and den.born<=0.:forage(w,g)
        if not patrol and w.wildlife_time>=scan_after and w.battle<=0.:
            scan_after=w.wildlife_time+1.41
            scout(w)
    if patrol:watch(w)

func forage(w,g:Dictionary):
    g.fetch=w.wildlife_time+12.+g.home.angle
    if g.parents.size()<2 or w.fauna[g.home.kind].temper=="hunter":return
    if patrol.get("den")==g.home.id:return
    var best=100.
    # One adult gathers at a time. Leave the first parent on watch.
    for f in g.plants:
        if f.timer>0.:continue
        var outward=(f.pos-g.home.pos).normalized()
        var back=g.home.pos+outward*2.24
        if not clear_path(f.pos,back,.44):continue
        for i in range(1,g.parents.size()):
            var a=g.parents[i]
            var d=a.pos.distance_squared_to(f.pos)
            if d>=best:continue
            var to=f.pos-outward*.813*a.size
            if not clear_path(a.pos,to,.43*a.size):continue
            best=d
            g.trip={"animal":a,"plant":f,"to":to,"back":back,"phase":"forage","until":w.wildlife_time+8.}

func prowling(a:Dictionary)->bool:
    return not patrol.is_empty() and patrol.hunter.id==a.id

# Once rebuffed a hunter breaks off, even when the visitor who fed the
# brood is nearby. Explicit attacks still override this retreat.
func withdrawing(a:Dictionary)->bool:
    return prowling(a) and patrol.phase=="withdraw"

func gathering(a:Dictionary)->bool:
    var g=groups.get(a.den)
    return g and g.trip and g.trip.animal.id==a.id

func scout(w):
    var best=INF
    for g in groups.values():
        var home=g.home
        if not g.parents or not g.young or home.id in w.p.kin or home.kind in w.p.friendships:continue
        if w.fauna[home.kind].temper=="hunter" or quiet_until.get(home.id,0.)>w.wildlife_time:continue
        var viewer=home.pos.distance_squared_to(w.player.pos)
        if viewer>17.*17.:continue
        for index in w.neighbors(home.pos,APPROACH):
            var a=w.awake[index]
            if a.role!="wild" or not available(a) or a.tame>0. or a.delay>0.:continue
            if w.fauna[a.kind].temper!="hunter" or a.kind in w.p.friendships or a.den in w.p.kin:continue
            var delta=a.pos-home.pos
            var d=delta.length()
            if d>=best or d>APPROACH or d<=WATCH and viewer>12.*12.:continue
            var out=delta.normalized() if d>.1 else Wild.dir(home.angle)
            var approach=home.pos+out*minf(d,6.8)
            if a.home.distance_to(approach)>14.6:continue
            var nearest=Geometry2D.get_closest_point_to_segment(w.player.pos,a.pos,home.pos+out*minf(d,4.8))
            if w.player.pos.distance_to(nearest)<(9.7 if w.night else 8.5):continue
            if not clear_path(a.pos,home.pos+out*2.72,.46*a.size):continue
            best=d
            patrol={"den":home.id,"hunter":a,"side":out,"phase":"stalk","since":w.wildlife_time}
    if patrol:
        var g=groups[patrol.den]
        g.trip={}
        g.fetch=w.wildlife_time+8.
        quiet_until[patrol.den]=w.wildlife_time+39.
        patrol.hunter.delay=49.

func back_off(w,g:Dictionary):
    patrol.phase="withdraw"
    patrol.since=w.wildlife_time
    g.rest=w.wildlife_time+2.74
    var home=g.home.pos
    var hunter=patrol.hunter
    patrol.exit=hunter.home if hunter.home.distance_to(home)>10. else home+patrol.side*10.8
    if not clear_path(hunter.pos,patrol.exit,.43*hunter.size):
        patrol.exit=home+patrol.side*7.1

func watch(w):
    var hunter=patrol.hunter
    var g=groups.get(patrol.den)
    if not g or not available(hunter) or hunter.tame>0. or hunter.kind in w.p.friendships:
        patrol={}
        return
    var age=w.wildlife_time-patrol.since
    if patrol.phase=="withdraw":
        if age>4.8 or hunter.pos.distance_to(patrol.exit)<1.2:patrol={}
        return
    if w.battle>0.:
        patrol={}
        return
    if not g.parents or not g.young or g.home.id in w.p.kin or g.home.kind in w.p.friendships:
        back_off(w,g)
        return
    var dist=hunter.pos.distance_to(g.home.pos)
    if patrol.phase=="stalk":
        if dist<=WATCH:
            patrol.phase="alarm"
            patrol.since=w.wildlife_time
            var front=g.home.pos+patrol.side*clampf(dist-2.54,2.28,3.98)
            var guard=g.parents.front()
            for a in g.parents:
                if a.pos.distance_squared_to(front)<guard.pos.distance_squared_to(front):guard=a
            patrol.guard=guard
            # Leave space between the two muzzles when they square off.
            patrol.space=1.42*(hunter.size+guard.size)
            patrol.line=clampf(dist-patrol.space,2.28,3.98)
            guard.sing=.81
            w.sound("call" if guard.size>.91 else "trill",1.16,.76,guard.pos)
            w.pop(guard.pos,"dust",6,.23)
        elif age>7.2:back_off(w,g)
    else:
        var guard=patrol.guard
        if not available(guard) or age>4.64:
            back_off(w,g)
        elif age>2.08 and guard.pos.distance_to(hunter.pos)<patrol.space+.67:
            guard.bite=.39
            guard.sing=.76
            w.sound("growl",1.16,.68,hunter.pos)
            w.pop(guard.pos+patrol.side*.6,"dust",11,.19)
            back_off(w,g)

func household(a:Dictionary):
    if defense and defense.home.id==a.den:return defense
    return groups.get(a.den)

func protecting(a:Dictionary)->bool:
    var g=household(a)
    return g and g.parents and g.young and a.pos.distance_squared_to(g.home.pos)<100.

# Stay on the outside of the woven nest when crossing from one side to the other.
func go(w,a:Dictionary,to:Vector2,mode:String,speed:float,dt:float,stop=.44)->bool:
    a.mode=mode
    a.goal=to
    var delta=to-a.pos
    if delta.length_squared()<=stop*stop:
        w.idle(a,dt)
        return true
    var heading=Wild.aim(delta)
    var family_here=household(a)
    if family_here:
        var center=family_here.home.pos
        var from_home=a.pos-center
        if from_home.length_squared()>1. and center.distance_squared_to(Geometry2D.get_closest_point_to_segment(center,a.pos,to))<1.96:
            var side=1. if from_home.cross(delta)>=0. else -1.
            var point=center+from_home.normalized().rotated(.81*side)*2.21
            heading=Wild.aim(point-a.pos)
    w.walk(a,heading,speed,dt,10.)
    return false

func face(a:Dictionary,point:Vector2,dt:float):
    a.yaw=lerp_angle(a.yaw,Wild.aim(point-a.pos),1.-exp(-8.*dt))

func approach(w,a:Dictionary,info:Dictionary,dt:float):
    var home=groups[patrol.den].home
    if patrol.phase=="withdraw":
        go(w,a,patrol.exit,"withdraw",info.speed*1.24,dt)
    elif patrol.phase=="alarm":
        var line=home.pos+patrol.side*(patrol.line+patrol.space)
        if go(w,a,line,"stalk",info.speed*.56,dt,.26):
            face(a,patrol.guard.pos,dt)
    else:go(w,a,home.pos+patrol.side*6.8,"stalk",info.speed*.81,dt)

func protect(w,a:Dictionary,g:Dictionary,info:Dictionary,dt:float):
    var home=g.home.pos
    var axis=patrol.side
    var flank=axis.orthogonal()
    var hunter=patrol.hunter
    if a.role=="young":
        var slot=float(a.order)-.5*(g.home.young.size()-1) if g.home.young.size()>2 else (1. if a.order else -1.)
        var to=home-axis*1.88+flank*(.76*slot)
        if go(w,a,to,"shelter",info.speed*1.53,dt):face(a,hunter.pos,dt)
    elif a.id==patrol.guard.id:
        if go(w,a,home+axis*patrol.line,"guard",info.speed*1.52,dt,.32):face(a,hunter.pos,dt)
    else:
        var index=g.home.adults.find(a.id)
        if index>g.home.adults.find(patrol.guard.id):index-=1
        var angle=lerpf(1.08,TAU-1.08,float(index)/maxi(1,g.home.adults.size()-2))
        var to=home+axis.rotated(angle)*3.54
        if go(w,a,to,"cover",info.speed*1.22,dt,.64):face(a,hunter.pos,dt)

func gather(w,a:Dictionary,g:Dictionary,info:Dictionary,dt:float):
    var trip=g.trip
    var now=w.wildlife_time
    if trip.phase!="carry" and trip.plant.timer>0.:
        g.trip={}
        return
    if trip.phase=="graze" and now>trip.until:
        trip.phase="carry"
        trip.until=now+8.
        trip.to=trip.back
    if now>trip.until:
        g.trip={}
        w.idle(a,dt)
        return
    if trip.phase=="graze":
        a.mode="graze"
        w.idle(a,dt)
        face(a,trip.plant.pos,dt)
    elif go(w,a,trip.to,trip.phase,info.speed*.91,dt,.52):
        if trip.phase=="forage":
            trip.phase="graze"
            trip.until=now+1.44
            a.bite=.37
            w.pop(a.pos,"crumb",4,.34)
        else:
            a.sing=.78
            w.pop(a.pos,"pollen",5,.43)
            g.trip={}

func young(w,a:Dictionary,g:Dictionary,info:Dictionary,dt:float):
    var t=w.wildlife_time-g.start
    var home=g.home
    var slot=home.angle+TAU*a.order/maxi(2,home.young.size())
    var target=home.pos+Wild.dir(slot)*1.89
    var speed=info.speed
    var mode="follow"
    var phase=fposmod(t,15.8)
    if home.born>0.:
        mode="feed"
        target=home.pos+Wild.dir(slot)*1.77
    elif w.night or g.rest>w.wildlife_time:
        mode="shelter"
    elif g.young.size()>1 and phase>=1.62 and phase<7.6:
        mode="play"
        var lead=0 if phase<4.61 else 1
        var sibling=g.young[lead]
        speed*=1.21 if lead==a.order else 1.37
        if lead==a.order:
            target=home.pos+Wild.dir(home.angle+(phase-1.62)*(1. if lead==0 else -.89))*3.14
        else:target=sibling.pos
        var beat=floori(t/15.8)*2+lead
        if a.order==lead and g.reply!=beat:
            g.reply=beat
            a.sing=.74
            if a.pos.distance_squared_to(w.player.pos)<144.:
                w.sound("peep",1.12+.16*lead,.36,a.pos)
                w.pop(a.pos,"dust",4,.13)
    elif g.parents:
        var parent=g.parents[(a.order+1)%g.parents.size()]
        if parent.pos.distance_squared_to(home.pos)<43.:
            target=parent.pos+Wild.dir(parent.yaw+PI+(.69 if a.order else -.69))*(1.12+.61*parent.size)
    if info.habitat!="coast" and Wild.soil(target)<-.08:target=home.pos+Wild.dir(slot)*1.89
    if go(w,a,target,mode,speed,dt,.79):
        if mode=="feed":
            a.mode="graze"
            face(a,home.pos,dt)
        elif w.night:a.mode="sleep"
        elif mode!="play":a.mode="graze"

func adult(w,a:Dictionary,g:Dictionary,info:Dictionary,dt:float):
    var watch_parent=g.parents and g.parents[0].id==a.id
    var sleep=w.night and not watch_parent and info.temper!="hunter"
    var round_id=floori(w.wildlife_time/8.6+a.seed)
    var slot=g.spots.get(a.id,{})
    if not slot or slot.round!=round_id or slot.watch!=watch_parent or slot.sleep!=sleep:
        var order=g.home.adults.find(a.id)
        var yaw=g.home.angle+TAU*order/g.home.adults.size()+.37*sin(round_id*2.41+a.seed)
        var r=2.55 if watch_parent or sleep else 4.25+2.23*a.seed
        var to=g.home.pos+Wild.dir(yaw)*r
        if info.habitat!="coast" and Wild.soil(to)<-.11:to=g.home.pos+Wild.dir(yaw)*2.15
        to=Wild.resolve(to,.54*a.size,Wild.floor_at(to)+.17)
        slot={"round":round_id,"watch":watch_parent,"sleep":sleep,"pos":to}
        g.spots[a.id]=slot
    if go(w,a,slot.pos,"walk",info.speed*.72,dt,.62):
        a.mode="sleep" if sleep else "watch" if watch_parent else "graze"
        if watch_parent:face(a,a.pos+(slot.pos-g.home.pos).rotated(.62*sin(w.wildlife_time*.87)),dt)

func steer(w,a:Dictionary,info:Dictionary,dt:float)->bool:
    if prowling(a):
        approach(w,a,info,dt)
        return true
    var g=household(a)
    if not g or a.role not in ["wild","young"]:return false
    if g.has("posts"):return hold_post(w,a,g,info,dt)
    # Hold formation through the first turn of the departing hunter.
    var holding=patrol.get("phase")=="withdraw" and patrol.has("guard") and w.wildlife_time-patrol.since<.76
    if patrol.get("den")==a.den and (patrol.phase=="alarm" or holding) and not g.home.born:protect(w,a,g,info,dt)
    elif a.role=="young":young(w,a,g,info,dt)
    # A nearby gift recipient should turn to face the player for another song.
    elif a.tame>0. and a.pos.distance_squared_to(w.player.pos)<5.58*5.58:
        if gathering(a):g.trip={}
        return false
    elif gathering(a):gather(w,a,g,info,dt)
    else:adult(w,a,g,info,dt)
    return true
