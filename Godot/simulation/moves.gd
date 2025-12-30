extends RefCounted
# Each technique comes from living tissue on the current animal. Saved
# designs can suggest one, but never grant the ability or skip the price.
const Parts=preload("res://simulation/parts.gd")
const INDEX={
    "spit":["Spit","drop","Loose a stream of venom at a target within 14 m.\nIt can miss or hit a tree. Poison lasts 4 s.",6.,Color("badd6f")],
    "scoop":["Scoop","fish","Catch an Opalfin in shallow water for food and DNA.\nWait for the school to return or try another pool.",6.,Color("80d2dc")],
    "rise":["Launch","feather","Beat your wings to lift off or climb higher.\nHold Space to glide. Uses 22 stamina.",8.,Color("9fcbf9")],
    "pounce":["Pounce","claw","Leap at an animal within 7 m. A clean hit stops\na smaller animal in its tracks. Uses 18 stamina.",5.,Color("f6a171")],
    "brace":["Brace","shield","Meet a charge head on for 1.6 s. Block one hit\nand prime a double bite. Jump over ground waves.",7.,Color("b7bcd8")],
    "dance":["Entice","flower","Perform a display to draw a wild adult closer.\nEarn an extra chance in your next duet.",9.,Color("f3a99a")]
}
const ORGANS={
    "spit":["part_bladder","sting","borer"],
    "scoop":["beak","sieve","pick","croc","part_beaklet","sip","raker"],
    "rise":["wings","part_membrane"],
    "pounce":["claws","springs","part_pincer","part_talon","part_maw","shears","fangs"],
    "brace":["horn","plates","cap","part_ram","part_armor","part_horns","part_barbs","part_plates","club","tusks"],
    "dance":["antlers","petals","plume","part_branch","part_feather","part_plumes","part_sails","part_lure","part_tendril","lantern"]
}
const LEVEL=2
const RANGE=14.
const PIKE=7.
const GUARD=1.6
const SWOOP=.46
const RITUAL=1.391
const WING=.914
const RELEASE=.176
const SPEED=17.4
const TOXIN=Color("b4df64")
const SAFE_MODES=["young","raider","rogue","giant","migrant"]

static func source(k:String)->String:
    for id in ORGANS:
        if k in ORGANS[id]:return id
    return ""

static func supported(g:Dictionary)->Dictionary:
    var choices={}
    var types=Parts.loadout(g,Wild.book.slots)
    for id in INDEX:
        for k in ORGANS[id]:
            if k in types:
                choices[id]=k
                break
    return choices

static func preferred(g:Dictionary,available:Dictionary)->String:
    if not available:return ""
    var name=g.get("technique","")
    return name if name in available else available.keys()[0]

static func cooldown_for(p:Dictionary,id:String)->float:
    if id not in INDEX:return 1.
    return INDEX[id][3]*(1.-.1*mini(2,int(p.get("practiced",[]).size()/3)))

static func ability_note(k:String)->String:
    var id=source(k)
    return "" if not id else "\nX   ·   "+INDEX[id][0]+"   ·   Level 2"

var active=""
var choices={}
var scoop:Callable
var action=""
var age=.0
var duration=.0
var muzzle=Vector3.ZERO
var muzzle_time=-2.
var muzzle_yaw=.0
var form_end=Vector3.ZERO
var projectile={}
var trace=PackedVector3Array()
var splash=Vector3.ZERO
var burst=.0
var trail_t=.0
var goal={}
var partner={}
var ritual_end=.0
var stop_at=.0
var rush_yaw=.0
var stride=.0
var blocked=.0
var rush_hit=false

func equip(w,rig):
    choices=supported(w.player.model)
    active=preferred(w.player.model,choices) if w.rank>=LEVEL else ""
    form_end=rig.head+Vector3(.0,-.155,rig.head_span*.94)*rig.size
    w.recovery.technique=cooldown_for(w.p,active)
    # Reordering the available moves or changing an ornament does not
    # clear the one recovery clock. Removed tissue can't continue to act.
    if action and not action in choices:reset()
    muzzle_time=-2.

func cycle(w):
    if not active or choices.size()<2:return
    if w.duet or w.down or action or projectile:return
    var keys=choices.keys()
    active=keys[(keys.find(active)+1)%keys.size()]
    w.player.model.technique=active
    w.recovery.technique=cooldown_for(w.p,active)
    w.sound("tap")
    w.toast(INDEX[active][0]+"   ·   "+Wild.book.parts[choices[active]].title,INDEX[active][1],INDEX[active][4])
    w.save()

func reset():
    action=""
    goal={}
    partner={}
    projectile={}
    trace.clear()
    burst=.0
    trail_t=.0
    age=.0
    blocked=.0
    ritual_end=.0
    stop_at=.0
    duration=.0
    stride=.0

func running(id:String)->bool:
    return action==id and age<duration

func start(w,id:String,length:float):
    action=id
    age=.0
    duration=length
    w.recovery.technique=cooldown_for(w.p,id)
    w.cooldown.technique=w.recovery.technique
    w.save()

# Only a successful action in a live lineage counts. Replays, switching
# parts and failed attacks never pay out or reset a running cooldown.
func prove(w,id:String):
    if w.rank<LEVEL or id!=active or id not in choices or id in w.p.practiced:return
    w.p.practiced.append(id)
    var count=w.p.practiced.size()
    var label=INDEX[id][0]
    var icon=INDEX[id][1]
    w.record("Learned "+label,icon)
    if count in [3,6]:
        w.recovery.technique=cooldown_for(w.p,id)
        var discount=10 if count==3 else 20
        w.toast("Body moves   ·   %d%% shorter recovery"%discount,icon)
        w.sound("chime",1.163,.72)
    else:
        w.toast(label+"   ·   %d of 6 moves"%count,icon)
    w.checkpoint()
    w.save()

func should_ignore(w,a:Dictionary,friendly:bool)->bool:
    if not w.legal(a) or a.has("crossing") or a.has("flight"):return true
    if friendly:
        return a.boss or a.role in SAFE_MODES or a.aggro>0 or a.venom>0 or a.prey!="" or a.mode in ["bolt","guard","cover","play","pursue"] or a.asleep or a.stagger>0.
    # Nest raiders are individuals. An alliance with their species does
    # not protect an aggressor, and bystanders must never absorb the shot.
    var job=w.ranges.job
    if job.get("type")=="passage":return job.phase not in ["guard","lead"] or a.id!=job.hunter.id
    if job.get("type")=="defend":return a.role!="raider"
    if a.kind in w.p.friendships or a.tame>0.:return true
    return false

func target(w,limit:float,display=false)->Dictionary:
    var facing=-Wild.dir(w.camera_yaw)
    var at=w.player.pos
    var best=INF
    var next={}
    for a in w.animals:
        if a.pos.distance_squared_to(at)>limit*limit or should_ignore(w,a,display):continue
        if a.id==w.focus.get("id"):return a
        var delta=a.pos-at
        var d=delta.length()
        var front=delta.normalized().dot(facing)
        if d>3.7 and front<.05 and not a.boss and a.aggro<=0.:continue
        var weight=d*(1.12-.5*front)+1.8*(1.-front)
        if a.aggro>0. or a.role=="raider":weight-=6.
        if display and a.kind in w.p.friendships:weight+=4.
        if weight<best:best=weight;next=a
    return next

func aim(w,a:Dictionary):
    if w.route or w.destination:w.cancel_route()
    w.selected={}
    w.focus=a
    w.encounter_time=6.5
    w.b.look=.0
    w.player.yaw=Wild.aim(a.pos-w.player.pos)

func barred(w,id:String)->bool:
    if not id:return true
    if w.trial and (w.trial.peace or w.trial.site in ["grove","tide"] or id in ["dance","scoop"]):return true
    var job=w.ranges.job
    if job:
        if id in ["dance","scoop"]:return true
        if job.type=="passage":return job.phase not in ["guard","lead"]
        return job.type!="defend"
    return false

func invoke(w):
    var id=active
    if not id:
        w.toast("Body moves unlock at level 2" if w.rank<LEVEL else "Fit a part with a move in the builder","claw",w.GOLD)
        return
    if w.cooldown.technique>0. or action or projectile or w.b.dash>.0:return
    if barred(w,id):
        w.toast("Try "+INDEX[id][0]+" after this encounter",INDEX[id][1],w.GOLD)
        return
    var b=w.b
    var price=22 if id=="rise" else 18 if id=="pounce" else 0
    if w.player.stamina<price:
        w.toast("Catch your breath   ·   %d stamina"%price,"bolt",w.GOLD)
        return
    var a={}
    match id:
        "spit","pounce":
            var leap=id=="pounce"
            var radius=PIKE if leap else RANGE
            a=target(w,radius)
            if not a:
                w.toast("Face a target within %d m"%roundi(radius),"target",w.GOLD)
                return
            if leap and (b.jump>.12 or b.swim):
                w.toast("Pounce from dry ground","paw",w.GOLD)
                return
            aim(w,a)
            goal=a
            w.battle=maxf(w.battle,1.47)
            w.b.bite_queue=.0
            if leap:
                rush_hit=false
                rush_yaw=w.player.yaw
                var gap=w.player.pos.distance_to(a.pos)-.56*a.size
                stride=maxf(.0,gap-1.1)/SWOOP
                b.vy=4.13
                b.jumps=maxi(1,b.jumps)
                b.jump=maxf(.013,b.jump)
                b.sprint=false
                b.glide=false
                w.sound("hop",.741,.86)
                w.pop(w.player.pos,"dust",11,.124)
                start(w,id,SWOOP)
            else:
                b.bite=.418
                w.sound("breath",1.41,.54)
                start(w,id,.492)
            w.cooldown.bite=maxf(w.cooldown.bite,.475)
        "brace":
            if b.jump>.06:
                w.toast("Land before bracing","shield",w.GOLD)
                return
            var threat=w.closest_beast(12.,"enemy")
            if threat:aim(w,threat)
            w.cancel_route()
            w.sound("rock2",.69,.64)
            w.pop(w.player.pos,"dust",12,.142)
            w.ring(w.player.pos,INDEX[id][4],1.32,.42)
            start(w,id,GUARD)
        "rise":
            b.vy=maxf(10.46,b.vy+5.04)
            b.jumps=maxi(1,b.jumps)
            b.jump=maxf(.025,b.jump)
            b.glide=false
            w.sound("flap",.771,1.)
            w.pop(w.player.pos,"splash" if b.swim else "dust",20,.152+b.jump)
            start(w,id,WING)
            prove(w,id)
        "dance":
            a=target(w,RANGE,true)
            if not a:
                w.toast("Face a calm adult within 14 m","flower",w.GOLD)
                return
            if not w.navigation:w.navigation=w.Paths.new()
            if not w.navigation.clear(w.player.pos,a.pos):
                w.toast("Move into the open to display","eye",w.GOLD)
                return
            aim(w,a)
            partner=a
            a.admired=false
            ritual_end=w.p.elapsed+14.
            stop_at=w.p.elapsed+8.
            a.turn=.0
            a.mode="curious"
            a.timer=.74
            w.sound("trill",1.16,.79)
            b.sing=.771
            start(w,id,RITUAL)
            w.float_text(a.pos,"Curious",INDEX[id][4],a.size*1.72)
            w.ring(w.player.pos,INDEX[id][4],4.87,.9)
        "scoop":
            if not scoop.is_valid() or not scoop.call():return
            start(w,id,.661)
            prove(w,id)
    w.player.stamina=maxf(.0,w.player.stamina-price)


func interrupt():
    if action in ["spit","pounce","dance","brace","rise"]:action=""
    goal={}
    projectile={}
    trace.clear()
    trail_t=.0
    burst=.0

func duet_bonus(w,a:Dictionary)->int:
    var bonus=not a.is_empty() and a.get("id","")!="" and partner.get("id")==a.get("id") and ritual_end>w.p.elapsed
    partner={}
    interrupt()
    return int(bonus)

func court(w,a:Dictionary,dt:float)->bool:
    if not partner or a.id!=partner.get("id"):return false
    var delta=w.player.pos-a.pos
    if should_ignore(w,a,true) or w.p.elapsed>=ritual_end or delta.length()>16. or a.pos.distance_to(a.home)>14. or w.trial or w.ranges.job:
        partner={}
        return false
    if w.p.elapsed>stop_at:return false
    var angle=Wild.aim(delta)
    var current=delta.length()
    if current>minf(w.voice_range*.76,3.13)+.12*a.size:
        a.mode="curious"
        w.walk(a,angle,clampf((current-1.9)*1.48,.61,3.87),dt)
    else:
        a.mode="idle"
        a.yaw=lerp_angle(a.yaw,angle,1.-exp(-7.5*dt))
        a.timer=1.14
        w.idle(a,dt)
        if not a.get("admired",false):
            a.admired=true
            a.sing=.623
            w.sound("friendly",.93,.81,a.pos)
            w.pop(a.pos,"hearts",3,a.size*1.52)
            w.float_text(a.pos,"Sing   [2]",INDEX.dance[4],a.size*1.87)
            w.p.met=maxi(w.p.met,1)
            w.announce(a.kind)
            prove(w,"dance")
            w.checkpoint()
    return true

func block(w,origin:Vector2)->bool:
    if not running("brace") or w.b.jump>.18 or w.b.immunity>0. or not origin.is_finite():return false
    var d=origin-w.player.pos
    if d.length_squared()>.1024 and d.normalized().dot(Wild.dir(w.player.yaw))<.09:return false
    action=""
    blocked=.5
    w.b.immunity=maxf(.52,w.b.immunity)
    w.b.riposte=4.
    w.sound("rock3",.641,.983)
    w.sound("chomp",.818,.57)
    w.float_text(w.player.pos,"Blocked   ·   Counterbite",w.GOLD,2.541)
    w.ring(w.player.pos,w.GOLD,2.87,.356)
    w.pop(w.player.pos,"spark",16,1.31)
    w.emit("shake",{"force":.061})
    prove(w,"brace")
    return true

func launch(w):
    if should_ignore(w,goal,false):return
    var delta=goal.pos-w.player.pos
    var distance=delta.length()
    var origin=emitter(w,distance)
    var to=Vector3(goal.pos.x,goal.y+1.01*goal.size,goal.pos.y)
    var drift=Wild.dir(goal.yaw)*goal.pace
    var duration_s=clampf(origin.distance_to(to)/SPEED,.098,.967)
    if goal.mode in ["run","walk","flee","lunge","bolt","stalk","curious"]:
        var predicted=drift.limit_length(5.4)*duration_s*.716
        to+=Vector3(predicted.x,.0,predicted.y)
    var path=to-origin
    duration_s=clampf(path.length()/SPEED,.1,1.)
    var acceleration=Vector3(0.,-8.69,0.)
    projectile={"v":path/duration_s-.5*duration_s*acceleration,"origin":origin,"gravity":acceleration,
        "age":.0,"until":duration_s+.16,"pos":origin,"target":goal}
    trace.clear()
    trace.append(origin)
    trail_t=.171
    w.sound("splash1",1.447,.541)
    w.sound("whoosh",1.78,.48)
    w.pop(Wild.pos(origin),"toxin",4,origin.y-Wild.floor_at(Wild.pos(origin)))

func emitter(w,distance:float)->Vector3:
    var radius=clampf(form_end.z*w.scale,.4,maxf(.35,distance-.45))
    var start=w.player.pos+Wild.dir(w.player.yaw)*radius
    var y=w.b.y+form_end.y*w.scale
    if w.b.swim:y=clampf(y,.05,1.)
    var approx=Vector3(start.x,maxf(y,Wild.soil(start)+.19),start.y)
    if w.p.elapsed-muzzle_time<.168 and absf(angle_difference(muzzle_yaw,w.player.yaw))<.16 and muzzle!=Vector3.ZERO and muzzle.distance_squared_to(approx)<1.78 and muzzle.y>Wild.soil(Wild.pos(muzzle))+.04 and Wild.pos(muzzle).distance_to(w.player.pos)<distance-.06:
        return muzzle
    return approx

func absorb(w,p:Vector3,enemy:Dictionary={}):
    projectile={}
    burst=.467
    splash=p
    var at=Wild.pos(p)
    var h=maxf(.06,p.y-Wild.floor_at(at))
    w.pop(at,"toxin",16,h)
    w.sound("splash2",1.38,.56,at)
    if not enemy:
        w.float_text(at,"Miss",w.GOLD,h+.37)
        return
    var armored=w.guardian and enemy.boss and not w.guardian.exposed
    var hp=enemy.hp
    var crowd=enemy.role=="migrant"
    w.strike(enemy,maxf(9.,w.power*.71),"spit")
    if enemy.hp>=hp or armored:return
    prove(w,"spit")
    w.p.met=maxi(1,w.p.met)
    w.announce(enemy.kind)
    if not w.live(enemy):return
    if crowd and w.ranges.flocks[enemy.band].flee_time<=0.:w.ranges.scatter(w,w.ranges.flocks[enemy.band])
    enemy.venom=maxf(enemy.venom,4.1)
    enemy.venom_tick=minf(1.,enemy.venom_tick) if enemy.venom_tick>0. else 1.
    if not enemy.boss and enemy.mode not in ["rest","windup","lunge","roar","alert","run"]:
        enemy.mode="flee" if w.fauna[enemy.kind].temper=="gentle" else "alert"
        enemy.timer=.417
    w.float_text(enemy.pos,"Poisoned",TOXIN,enemy.size*2.32+.23)
    w.sound("snarl",1.25,.58,at)

func sweep(w,dt:float):
    var s=projectile
    var a=s.target
    s.age+=dt
    var from=s.pos
    var destination=s.origin+s.v*s.age+s.gravity*(.5*s.age*s.age)
    var n=maxi(1,ceili(from.distance_to(destination)/.104))
    var valid=not should_ignore(w,a,false)
    var radius=.26+.49*a.size
    var center=Vector3(a.pos.x,a.y+1.01*a.size,a.pos.y)
    for i in range(1,n+1):
        var p=from.lerp(destination,float(i)/n)
        var at=Wild.pos(p)
        # A miss and a strike share the exact arc the player sees. No
        # ray that crosses ground, stone or a trunk can hit prey behind.
        if p.y<=maxf(-.044,Wild.soil(at)+.04) or Wild.resolve(at,.041,p.y).distance_squared_to(at)>.00001:
            absorb(w,p)
            return
        if valid and p.distance_squared_to(center)<=radius*radius:
            absorb(w,p,a)
            return
    s.pos=destination
    trace.append(destination)
    if trace.size()>9:trace.remove_at(0)
    trail_t=.157
    if s.age>=s.until:absorb(w,destination)

func landing(w):
    rush_hit=true
    var a=goal
    if not a or should_ignore(w,a,false) or a.pos.distance_to(w.player.pos)>w.use_range(a,"bite")+.182:return
    if w.b.jump>1.573 or absf(w.b.ground-a.ground)>1.74:return
    var steps=maxi(2,ceili(w.player.pos.distance_to(a.pos)/.15))
    for i in range(1,steps):
        var pt=w.player.pos.lerp(a.pos,float(i)/steps)
        if Wild.resolve(pt,.04,Wild.soil(pt)+.64).distance_squared_to(pt)>.002:return
    var before=a.hp
    w.strike(a,w.power*1.41,"dash")
    if a.hp<before:prove(w,"pounce")
    if a.hp<before and w.live(a) and not a.boss and a.role not in ["giant","rogue"] and a.size<1.79:
        a.stagger=maxf(a.stagger,.97)
        a.telegraph=""
    w.pop(a.pos,"dust",11,.1)

func step(w,dt:float):
    if burst>0.:burst=maxf(.0,burst-dt)
    if blocked>0.:blocked=maxf(.0,blocked-dt)
    if not projectile and trail_t>0.:
        trail_t=maxf(.0,trail_t-dt)
        if trail_t<=0.:trace.clear()
    if projectile:sweep(w,dt)
    if not action:return
    var prior=age
    age+=dt
    if action=="spit" and age>=RELEASE and prior<RELEASE:launch(w)
    if action=="dance" and prior<.77 and age>=.77:w.sound("coo",1.193,.681)
    if action=="rise" and prior<.411 and age>=.411:w.sound("flap",.903,.786)
    if action=="pounce":
        if prior<.22 and age>=.22:w.b.bite=.384
        if not rush_hit and age>=.28 and goal and goal.pos.distance_to(w.player.pos)<=w.use_range(goal,"bite")*.884:landing(w)
        if age>=duration:
            if not rush_hit:landing(w)
            w.pop(w.player.pos,"dust",12,.14)
    if age>=duration:
        action=""
        goal={}


func pose(a):
    a.animation_phase=age*TAU*2.32
    a.display_amt=.0
    a.wing_beat=.0
    a.guard_amt=smoothstep(.0,.33,blocked)
    if not action:return
    var t=clampf(age/maxf(.1,duration),.0,1.)
    var peak=sin(PI*t)
    match action:
        "dance":
            a.display_amt=peak
            a.animation_phase=TAU*(2.*t-.123*sin(TAU*t))
            a.call_amt=maxf(a.call_amt,.38*peak)
            a.joy=maxf(a.joy,.84*peak)
            if a.g.form.back=="wings":
                a.glide=true
                a.wing_beat=peak*.369
        "brace":
            a.guard_amt=smoothstep(.0,.17,t)*(1.-smoothstep(.811,1.,t))
            a.nod+=.24*a.guard_amt
            a.glance*=1.-a.guard_amt
        "rise":
            a.glide=true
            a.wing_beat=pow(maxf(.0,peak),.671)
            a.nod-=.152*peak
            a.air=maxf(.223,a.air)
        "spit":
            a.bite=.023+.776*peak
            a.nod-=.381*peak
            a.glance*=1.-peak
