extends RefCounted

# Salt pools along the island's old fault line. The shoals feed in the
# pools as well as the sea. Bearings below follow a continuous channel of
# water at least 3.7 m deep from the shelter, sampled on the relief atlas.
const SITES={
    "amber":["Amber Shoal",Vector2(-87,-87),[Vector2(135,12)]],
    "pipes":["The Organ Pipes",Vector2(-180,-178),[Vector2(63,21)]],
    "fans":["Red Fans",Vector2(132,193),[Vector2(-20,15),Vector2(88,12)]],
    "fold":["The Fold",Vector2(249,226),[Vector2(-85,22),Vector2(-44,18)]],
    "lantern":["Lantern Arch",Vector2(483,476),[Vector2(21,26),Vector2(143,18)]],
    "wall":["The Long Wall",Vector2(937,527),[Vector2(-22,37),Vector2(31,27)]],
    "cloisters":["The Cloisters",Vector2(-711,-944),[Vector2(11,23),Vector2(-77,17),Vector2(-144,25)]],
    "needle":["Needle Crown",Vector2(502,-1013),[Vector2(90,34),Vector2(4,17),Vector2(-33,23)]],
    "gate":["The Broken Gate",Vector2(-289,1082),[Vector2(-121,27),Vector2(14,26),Vector2(138,24)]]
}
const TINT=Color("afebdc")
const RADIUS=59.
const HOLD=.509
const MIN_WATER=2.92
const HOME=4.63
const CALL=6.65
const LIMIT=38.
const ECHO=46.
const SOUNDING=16.
const SEEK="seek"
const ANSWER="answer"
const RETURN="return"
const CLEAR="clear"
const FLOCK=preload("res://simulation/fingerlings.gd")
var practice=false
var active=false
var rising=false
var elapsed=.0
var held=.0
var let_go=false
var breath=1.
var supply=LIMIT
var last_air=1.
var bubbles=.0
var body=Vector3.ZERO
var depth=.0
var velocity=Vector2.ZERO
var rise=.0
var pitch=.0
var bank=.0
var ceiling=.0
var slip=.0
var surge=.0
var aim=Vector2.ZERO
var drift=Vector2.ZERO
var boost=1.
var pace=.0
var contact:Callable
var family:RefCounted
var at=""
var groups=[]
var shelter=Vector3.ZERO
var ready=true
var sonar=50.
var source=Vector3.ZERO
var ringing=.0
var returned=.0
var arrived=.0
var age=.0
var mouth=.0
var chorus=.0
var nearest=-1
var action=""
var saved=0
var all=0
var bound=0
var target=Vector3.ZERO
var range_to=INF
var call_radius=CALL
var strength=.0
var goal=""
var reward=""
var notice=""
var halted=.0

static func closest(w,distance:float=INF,undone=false)->String:
    var best=distance*distance
    var name=""
    for k in SITES:
        if undone and k in w.p.reefs:continue
        var d=w.player.pos.distance_squared_to(SITES[k][1])
        if d<best:best=d;name=k
    return name

static func pin(k:String)->Dictionary:
    if not k in SITES:return {}
    return {"pos":SITES[k][1],"title":SITES[k][0],"icon":"fish","color":TINT,"reef":k}

static func progress_at(w,k:String)->int:
    if not k in SITES:return 0
    if k in w.p.reefs:return SITES[k][2].size()
    var mask=int(w.p.reef_young.get(k,0))
    return (mask&1)+((mask>>1)&1)+((mask>>2)&1)

static func can_enter(w)->bool:
    if not w.b.swim or not w.can_edit or w.b.stun>.0 or w.b.dash>.0 or w.b.jump>.0 or w.b.rest>.0 or w.b.bite>.0 or w.b.eat>.0 or w.b.hurt>.0 or w.b.sing>.0:return false
    if w.outing.child or w.epic.present or w.special.action or w.nacre.active or w.nacre.collecting>.0 or w.shocks or w.coldlight.guest or w.jump_held:return false
    return Wild.soil(w.player.pos)<=-MIN_WATER

func reset():
    active=false
    family=null
    rising=false
    breath=1.
    last_air=1.
    let_go=false
    held=.0
    depth=.0
    groups.clear()
    at=""

func input(w,dt:float,pressed:bool):
    if breath<1.:breath=minf(1.,breath+dt*.247)
    if not pressed:
        held=.0
        let_go=false
    elif not let_go and w.b.swim and can_enter(w):
        held+=dt
        if held>=HOLD:
            if breath>=.63:enter(w)
            else:
                let_go=true
                w.toast("Catch your breath","waves",TINT)
    else:
        held=.0
        # A held prowl shouldn't take the player underwater on arriving
        # at a lake. A deliberate new press always works in deep water.
        if not w.b.swim:let_go=true

# The draft preview, practice dive and live simulation share the same
# rule. The editor receives only the current bonuses, never a live world.
static func bonuses(w)->Dictionary:
    return {"tide":w.instinct("tide"),"bloom":"tide" in w.p.blooms,
        "reed":w.has("reed"),"nautil":w.has("nautil"),
        "water":w.p.reefs.size()>=SITES.size(),"story":Wild.settings.difficulty=="Story"}

static func performance(g:Dictionary,rank:int,bonus:Dictionary={})->Dictionary:
    var modules=Wild.Parts.types(g)
    var scale=1.+(.42 if g.form.back=="fins" else .0)+(.21 if g.form.feet=="webbed" else .0)
    var blade=preload("res://simulation/caudal.gd").thrust(g)
    scale+=blade*(.217 if g.form.back=="fins" else .504)
    if "web" in modules:scale+=.19
    if "flippers" in modules:scale+=.22
    if "gills" in modules:scale+=.13
    if bonus.get("nautil",false):scale+=.16
    if bonus.get("tide",false) or bonus.get("bloom",false):scale+=.17
    scale=minf(1.98,scale)
    var distance=CALL+(2.6 if "lure" in modules else .0)
    var seconds=LIMIT+(29. if "gills" in modules else .0)+(11. if bonus.get("tide",false) else .0)+(8. if bonus.get("reed",false) else .0)
    if bonus.get("story",false):seconds*=1.48
    if bonus.get("water",false):seconds=INF
    var speed=minf(5.93,(3.483+.111*(Wild.stats(g,rank).agility-5))*scale)
    return {"air":seconds,"radius":distance,"scale":scale,"pace":speed}

func enter(w)->bool:
    if active or not can_enter(w) or breath<.63:return false
    active=true
    family=w.tidebells if not practice else null
    w.started=true
    w.prowl.stop(true)
    w.cancel_route()
    w.clear_input()
    w.contact_call.clear()
    w.greeting.end()
    w.coldlight.clear()
    w.b.erase("vocal")
    w.focus={}
    w.selected={}
    w.scanned=.0
    w.encounter_time=.0
    w.context()
    w.b.bite_queue=.0
    w.b.gust=.0
    w.b.air=.0
    w.b.vy=.0
    w.wind.plant(w.b)
    w.b.wet=1.
    w.b.dash=.0
    w.b.exhausted=.0
    w.ranges.inlets.pull=.0
    w.cooldown.sense=.0
    elapsed=.0
    body=Vector3(w.player.pos.x,.0,w.player.pos.y)
    velocity=Wild.dir(w.player.yaw)*minf(5.,w.b.speed)
    depth=.0
    rising=false
    held=.0
    let_go=true
    pitch=.0
    bank=.0
    rise=.0
    surge=.0
    slip=.0
    drift=Vector2.ZERO
    sonar=30.
    ringing=.0
    returned=.0
    mouth=.0
    chorus=.0
    bubbles=.0
    last_air=breath
    halted=.0
    var rating=performance(w.player.model,w.rank,bonuses(w))
    boost=rating.scale
    pace=rating.pace
    call_radius=rating.radius
    supply=rating.air
    set_reef(w,closest(w,RADIUS))
    notice=""
    reward=""
    w.sound("plunge",1.,.83)
    w.emit("dive")
    return true

func set_reef(w,id:String):
    at=id
    groups.clear()
    saved=0
    nearest=-1
    all=0
    bound=0
    action=""
    age=.0
    arrived=.0
    if not at:return
    var colony=SITES[at]
    var p:Vector2=colony[1]
    shelter=Vector3(p.x,Wild.soil(p)+1.87,p.y)
    var index=SITES.keys().find(at)
    for ray in colony[2]:
        var shoal=FLOCK.new()
        var v=Wild.dir(deg_to_rad(ray.x))
        var center=p+v*ray.y
        var level=clampf(Wild.soil(center)*(.68 if (all+index)%2==0 else .425),Wild.soil(center)+1.52,-1.65)
        var a=Vector3(center.x,level,center.y)
        var already=int(w.p.reef_young.get(at,0))&(1<<all)
        shoal.make(index,all,shelter,a,not practice and (at in w.p.reefs or already!=0))
        groups.append(shoal)
        if shoal.safe:saved+=1
        all+=1
    if w.player.pos.distance_to(p)<3.:w.reached_object(pin(at))
    track(w)

func leave(w):
    active=false
    family=null
    groups.clear()
    at=""
    action=""
    let_go=true
    held=.0
    rising=false
    w.b.safe=maxf(w.b.safe,1.16)
    w.b.ground=Wild.floor_at(w.player.pos)
    w.b.y=w.b.ground
    w.b.swim=w.b.ground<-.249
    w.b.lean=.0
    w.b.look=.0
    w.b.run=.0
    w.b.speed=minf(3.1,w.b.speed)
    w.b.moving=minf(.71,w.b.moving)
    depth=.0
    w.sound("surface",1.,.72)
    w.pop(w.player.pos,"splash",16,.25)
    w.emit("surface")
    w.context()
    w.save()

func hear(w):
    if rising or sonar<.751:return
    sonar=.0
    source=body
    ready=true
    w.sound("ping",1.,.746)
    mouth=.45
    w.emit("dive_ping")

func act(w,key:String,direction:Vector2=Vector2.ZERO):
    if not active or rising:return
    if key in ["jump","cancel","surface"]:
        rising=true
        return
    if w.tidebells.input(w,key):return
    if key in ["hail","use","sing","call"]:
        if action==ANSWER and nearest>=0:
            var pair=groups[nearest]
            pair.follow(w,self)
            chorus=1.4
            w.sound("shoal",.874+.113*nearest,.92)
            mouth=.69
            track(w)
        elif sonar>=.751:hear(w)
    elif key=="sense":hear(w)
    elif key in ["dash","technique"] and w.cooldown.dash<=.0:
        aim=direction.normalized() if direction.length()>.1 else Wild.dir(w.player.yaw)
        surge=.59 if w.p.bells.size()>=2 else .42
        w.cooldown.dash=1.22 if w.form.back=="fins" else 2.92
        w.sound("wash",.78,.641)

func point()->Vector2:
    return Vector2(body.x,body.z)

func clear_water(pos:Vector3,radius:float)->Vector3:
    var open=contact.call(pos,radius) if contact.is_valid() else pos
    if family and family.present:
        var room=family.clear(open,radius)
        if contact.is_valid() and room!=open:room=contact.call(room,radius)
        return room
    return open

# A call brings a nearby nursery into the player's wake. The echo from
# the shelter becomes more prominent as the missing young fall in.
func track(w):
    nearest=-1
    bound=0
    strength=.0
    range_to=INF
    action=""
    goal=""
    target=body
    if not at:
        var k=closest(w,INF,true)
        if not k:k=closest(w)
        goal=SITES[k][0]
        var p:Vector2=SITES[k][1]
        target=Vector3(p.x,-2.,p.y)
        range_to=target.distance_to(body)
        return
    goal=SITES[at][0]
    var safe_gap=shelter.distance_to(body)
    for j in groups.size():
        var fish=groups[j]
        if fish.safe:continue
        if fish.came:
            bound+=1
            strength=maxf(strength,maxf(smoothstep(6.7,9.,fish.gap),fish.leeway/2.91))
            continue
        if fish.gap<range_to:
            nearest=j
            range_to=fish.gap
            target=fish.center
    if nearest>=0 and range_to<=call_radius:
        action=ANSWER
        return
    if saved>=all:
        target=shelter
        action=CLEAR
    elif bound>0 and (nearest<0 or safe_gap+.75<range_to):
        target=shelter
        action=RETURN
    elif nearest>=0:
        action=SEEK
    range_to=body.distance_to(target)

# The first rescue grows gills. A part already bought pays its value as
# DNA, so arriving with the right anatomy never forfeits a reward.
func rescue(w):
    if practice:
        notice="Shoal reunited"
        reward="Field test complete"
        returned=5.47
        breath=1.
        chorus=3.71
        w.sound("surge_chord",.951+all*.028,.872)
        w.emit("return_fish")
        return
    if at in w.p.reefs:return
    w.p.reefs.append(at)
    w.p.reef_young.erase(at)
    var n=w.p.reefs.size()
    var part={1:"part_gills",2:"part_web",3:"part_lure",4:"part_flippers",5:"fins"}.get(n,"")
    var prize=12+4*(all-1)
    reward=""
    var bonus=""
    if part and part in Wild.book.parts:
        if part in w.player.owned:prize+=int(Wild.book.parts[part].price)
        else:
            w.player.owned.append(part)
            bonus=Wild.book.parts[part].title
    if n==SITES.size():
        bonus="Water breathing"
        supply=INF
        prize+=54
    reward=("%s   ·   "%bonus if bonus else "")+"+%d DNA"%prize
    notice=SITES[at][0]
    returned=5.47
    chorus=3.71
    w.gain(prize,w.player.pos,false)
    w.record(notice+"   ·   Shoal reunited","fish")
    w.sound("surge_chord",.951+all*.028,.872)
    w.emit("return_fish")
    w.b.happy=1.714
    breath=1.
    w.reached_object(pin(at))
    w.refresh_goals()
    w.save()

func at_depth(ground:float)->float:
    var shallow=clampf(-ground-1.13,1.43,5.32)
    var level=minf(shallow,maxf(2.15,-ground*.568))
    # The approach levels out with the school. Held Sense descends
    # farther, allowing the player to swim under rock and over sand.
    if at and range_to<10. and action not in ["",CLEAR]:
        var adjustment=1.-smoothstep(3.,10.,range_to)
        level=lerpf(level,clampf(-target.y,1.41,shallow),adjustment)
    return level

func step(w,dt:float):
    elapsed+=dt
    var b=w.b
    var u=w.player
    var old=u.pos
    var prev=depth
    var dir:Vector2=w.auto_walk
    if dir.length_squared()<.0169:dir=Vector2.ZERO
    if not w.sense_held:let_go=false
    elif w.tidebells.playing and w.tidebells.conversation!=w.tidebells.DANCE:let_go=true
    if let_go:held=.0
    elif w.sense_held:held=minf(.67,held+dt)
    else:held=maxf(.0,held-dt*2.48)
    if not rising and breath>0.:
        if is_finite(supply):
            breath=maxf(.0,breath-dt*(1.+.46*b.run)/supply)
            if breath<=0.:rising=true
    var rush=w.sprinting and dir!=Vector2.ZERO and not rising
    var desire=dir*pace*(1.581 if rush else 1.)
    var weight=1.-exp(-dt*(5.65 if dir else 7.94))
    if surge>.0 and not rising:
        var t=1.-surge/(.59 if w.p.bells.size()>=2 else .42)
        desire=desire.lerp(aim*10.7,1.-smoothstep(.34,1.,t))
        weight=1.-exp(-dt*19.)
    surge=maxf(.0,surge-dt)
    if rising:desire*=.564
    slip=maxf(.0,slip-dt)
    velocity=velocity.lerp(desire,weight)
    var prev_yaw=u.yaw
    if velocity.length()>.15:u.yaw=wrapf(lerp_angle(u.yaw,Wild.aim(velocity),1.-exp(-dt*8.3)),-PI,PI)
    if velocity.length_squared()<.0004:velocity=Vector2.ZERO
    var pos=w.CENTER+(old+velocity*dt-w.CENTER).limit_length(Wild.LIMIT)
    var ground=Wild.soil(pos)
    var clearance=1.019+.176*(w.scale-1.)+.192*absf(pitch)
    if ground> -1.946 and elapsed>.31:rising=true
    var close=at_depth(ground)
    var deep=maxf(close,-ground-clearance-.115)
    var level=.0 if rising else lerpf(close,deep,smoothstep(.142,.52,held))
    var wished=clampf((level-depth)*3.75,-5.72,4.14)
    rise=lerpf(rise,wished,1.-exp(-dt*(7.86 if rising else 5.648)))
    depth=clampf(depth+rise*dt,.0,maxf(.0,-ground-clearance))
    if depth>=-ground-clearance:rise=minf(.0,rise)
    var start=Vector3(pos.x,-depth,pos.y)
    var radius=.535*w.scale
    var cleared=clear_water(start,radius)
    if not cleared.is_equal_approx(start):
        var n=(cleared-start).normalized()
        if n.dot(Vector3(velocity.x,-rise,velocity.y))<0.:
            velocity=Wild.pos(Vector3(velocity.x,-rise,velocity.y).slide(n))
        # Settle against a wall while idle. When the player pushes into
        # a headland, slide along its face rather than stick to a corner.
        if not rising and dir.length_squared()>.143 and n.y<.719 and n.y>-.719:
            var off=Wild.pos(n).normalized()
            var along=off.orthogonal()
            if slip<=.0 or drift.dot(dir)<-.574:
                var preference=along.dot(dir)
                if absf(preference)<.437 and at and action in [RETURN,SEEK]:
                    var passage=Wild.pos(shelter)
                    if action==SEEK and nearest>=0:
                        passage=Geometry2D.get_closest_point_to_segment(pos,passage,Wild.pos(groups[nearest].source))
                    if pos.distance_to(passage)>.29:preference=along.dot(passage-pos)
                drift=along if preference>=.0 else -along
            if along.dot(drift)<.0:along=-along
            var opposing=clampf(-off.dot(dir),.0,1.)
            if opposing>.34:
                slip=.264
                var slide=lerpf(1.539,2.746,opposing)
                var assist=maxf(.0,slide-velocity.dot(along))
                var next=cleared+Vector3(along.x,.0,along.y)*assist*dt
                var room=clear_water(next,radius)
                if Wild.pos(room-cleared).dot(along)>.0:
                    velocity+=along*assist
                    cleared=room
        pos=w.CENTER+(Wild.pos(cleared)-w.CENTER).limit_length(Wild.LIMIT)
        ground=Wild.soil(pos)
        # On the way up, give the ridge of an overhang a lateral
        # escape route. No ceiling can trap an out-of-air swimmer.
        if not rising:
            depth=clampf(-cleared.y,minf(.87,depth),maxf(.87,-ground-clearance))
        else:
            pos=pos.lerp(Wild.pos(start),.486)
    u.pos=pos
    body=Vector3(pos.x,-depth,pos.y)
    var moved=pos.distance_to(old)
    var actual=moved/dt
    paces(w,dt,moved)
    var delta=clampf((depth-prev)/dt,-5.,5.)
    var dip=clampf(atan2(delta,2.+actual),-.834,.891)
    pitch=lerpf(pitch,dip,1.-exp(-dt*5.74))
    var turn=clampf(angle_difference(prev_yaw,u.yaw)/dt,-4.,4.)
    bank=lerpf(bank,turn*.076,1.-exp(-dt*5.46))
    if rising and depth<=.089:
        leave(w)
        return
    age+=dt
    if not at or shelter.distance_squared_to(body)>(RADIUS+9.)*(RADIUS+9.):
        var nearest_id=closest(w,RADIUS)
        if nearest_id!=at:set_reef(w,nearest_id)
    for fish in groups:fish.step(w,self,dt)
    track(w)
    chorus=maxf(.0,chorus-dt)
    mouth=maxf(.0,mouth-dt)
    halted=maxf(.0,halted-dt)
    returned=maxf(.0,returned-dt)
    arrived=maxf(.0,arrived-dt)
    ringing=maxf(.0,ringing-dt)
    if not rising:signal_update(w,dt)

func paces(w,dt:float,moved:float):
    var b=w.b
    b.speed=moved/dt
    b.moving=lerpf(b.moving,clampf(b.speed/2.634,.0,1.),1.-exp(-12.*dt))
    b.run=lerpf(b.run,1. if w.sprinting and b.moving>.1 or surge>.0 else .0,1.-exp(-6.51*dt))
    b.sprint=b.run>.535
    b.swim=true
    b.wet=1.
    b.lean=.0
    b.air=.0
    b.ground=-.39
    b.y=-.39-depth
    b.stride=fposmod(b.stride+dt*(1.731+minf(9.38,b.speed*1.628)),TAU)
    b.idling=.0 if moved>.003 else b.idling+dt
    b.look=lerpf(b.look,.0,1.-exp(-5.*dt))
    w.player.stamina=minf(100.,w.player.stamina+dt*7.9)
    w.p.distance+=moved

func signal_update(w,dt:float):
    # Let the mother open a song without an automatic sonar call over her.
    if elapsed>.753 and elapsed-dt<=.753 and not w.tidebells.playing:hear(w)
    sonar+=dt
    if ready and sonar<=3.68 and range_to<=ECHO and source.distance_to(target)<sonar*SOUNDING:
        ready=false
        ringing=3.92
        var response="ping" if w.tidebells.guides(w) else "reef_chime" if action in [RETURN,CLEAR] else "fry"
        w.sound(response,.87+.273*(1.-range_to/ECHO),.71,Wild.pos(target))
        if nearest>=0 and action in [SEEK,ANSWER]:groups[nearest].glow=2.15
    if last_air>.222 and breath<=.222:
        w.sound("pressure",1.,.69)
        w.emit("low_air")
    if last_air>.093 and breath<=.093:w.sound("pressure",1.19,.78)
    last_air=breath
    bubbles-=dt
    if bubbles<=.0:
        bubbles=2.314+sin(elapsed*1.961)*.861-1.036*w.b.run
        w.sound("exhale",1.+.175*sin(elapsed*1.717),.342+.238*w.b.run)

