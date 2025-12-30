extends Node
const World=preload("res://simulation/simulation.gd")
const Archive=preload("res://simulation/archive.gd")
const Reactions=preload("res://simulation/approach.gd")
const STEP=.05
const TRACK=Vector2(12.,-6.)
var checks=0
var failures=0

func check(ok:bool,label:String):
    checks+=1
    if not ok:
        failures+=1
        push_error("Approach "+label)

func prepare(w):
    w.p.stage=3
    w.p.elapsed=90.
    w.p.level=4
    w.started=true
    w.day=.5
    w.refresh_stats()
    w.refresh_goals()

# A clear strip of meadow. Hold the path constant across runs while
# varying the gait, species, direction, previous contact or an obstacle.
func lane(w,id="a3",offset=2.86):
    w.settle(TRACK-Vector2(21.,.0))
    w.player.yaw=PI*.5
    w.p.friendships=[]
    w.p.rivals=[]
    w.p.kin=[]
    w.reactions=Reactions.new()
    w.observation=.0
    w.wildlife_time=.0
    w.events.clear()
    w.animals.clear()
    var a=resident(w,id,TRACK+Vector2(.0,offset))
    w.flock_revision+=1
    return a

func resident(w,id:String,at:Vector2)->Dictionary:
    var a=w.actors[id]
    a.pos=at
    a.home=at
    a.goal=at
    a.ground=Wild.floor_at(at)
    a.y=a.ground
    a.yaw=PI*.5
    a.mode="graze"
    a.timer=15.
    for key in ["tame","turn","stuck","pace","pain","stagger","venom","aggro"]:a[key]=.0
    a.swim=false
    a.asleep=false
    a.prey=""
    w.animals.append(a)
    return a

func step(w,speed=7.,run=true):
    w.clock+=STEP
    w.b.speed=speed
    w.b.sprint=run
    w.player.pos+=Wild.dir(w.player.yaw)*speed*STEP
    w.b.ground=Wild.floor_at(w.player.pos)
    w.b.y=w.b.ground+w.b.jump
    w.live_world(STEP)

func pass_by(w,a:Dictionary,n=73,speed=7.,run=true)->Dictionary:
    var result={"saw":-1.,"moved":-1.,"start":a.pos,"peak":.0,"delta":Vector2.ZERO,"activity":""}
    for i in n:
        step(w,speed,run)
        var r=w.reactions.group.get(a.id,{})
        if r and result.saw<.0:
            result.saw=w.player.pos.distance_to(a.pos)
            result.activity=r.action
        if r.has("to") and result.moved<.0:result.moved=w.player.pos.distance_to(a.pos)
        var drift=a.pos-result.start
        if r and drift.length()>result.peak:
            result.peak=drift.length()
            result.delta=drift
    return result

func reactions():
    var w=World.new()
    prepare(w)
    var a=lane(w)
    var normal=pass_by(w,a)
    check(normal.activity=="gentle" and normal.saw>normal.moved and normal.delta.y>1.71,"gentle grazer looks, then bounds clear of a fast runner")
    check(not a.aggro and not a.prey and not w.battle and not w.p.defeated,"no combat or prey assignment")
    check(w.events.filter(func(e):return e.event=="cry").size()==1,"a single near-field call")
    a=lane(w,"a38")
    var shy=pass_by(w,a)
    check(a.kind=="pipkin" and shy.moved>normal.moved+1.4,"Duskcap leaves earlier on the same line")
    a=lane(w,"reach_87_1")
    var low=pass_by(w,a)
    check(a.kind=="scoria" and low.peak>1. and low.peak<normal.peak*.79,"Glassback makes a shorter dash")
    a=lane(w,"a4")
    var wary=pass_by(w,a,45)
    check(wary.activity=="wary" and wary.moved<.0 and a.mode=="watch" and Wild.dir(a.yaw).dot((w.player.pos-a.pos).normalized())>.86,"a wary adult turns to face the runner")
    a=lane(w)
    w.p.rivals=[a.kind]
    var hunted=pass_by(w,a)
    check(hunted.activity=="shy" and hunted.moved>normal.moved+2.,"a hunted species yields sooner")
    a=lane(w)
    w.p.rivals=[a.kind]
    w.p.friendships=[a.kind]
    var bond=pass_by(w,a)
    check(bond.activity=="join" and bond.delta.x>3.62 and bond.delta.y<1.31,"overtaking a former rival from behind earns a few strides together")
    a=lane(w)
    w.player.pos=TRACK+Vector2(3.,.0)
    check(pass_by(w,a,35).saw<.0,"a runner moving away is ignored")
    a=lane(w)
    check(pass_by(w,a,95,3.05,false).saw<.0,"an ordinary walking approach is quiet")
    a=lane(w)
    w.b.glide=true
    w.b.jump=2.15
    check(pass_by(w,a).saw<.0,"gliding over a herd")
    a=lane(w)
    w.prowl.active=true
    check(pass_by(w,a).saw<.0,"prowl retains control")
    a=lane(w)
    w.p.elapsed=59.
    check(pass_by(w,a).saw<.0,"first minute")
    w.p.elapsed=91.
    a=lane(w)
    w.waypoint={"actor_id":a.id}
    check(pass_by(w,a).saw<.0,"tracking pin protects the chosen subject")
    w.waypoint={}
    a=lane(w)
    w.p.instincts[0]="slip"
    var quiet=pass_by(w,a)
    check(quiet.saw>0. and quiet.saw<normal.saw-2.,"soft feet lower detection range")

func interrupted():
    var w=World.new()
    prepare(w)
    var a=lane(w)
    pass_by(w,a,21)
    check(a.id in w.reactions.group,"resident raised its head")
    for i in 36:step(w,.0,false)
    check(not w.reactions.group and a.pos.distance_to(a.home)<.1,"braking averts the bound")
    a=lane(w)
    pass_by(w,a,21)
    w.battle=1.
    step(w)
    check(not w.reactions.group,"combat has priority")
    w.battle=.0
    a=lane(w)
    pass_by(w,a,21)
    w.ranges.job={"type":"hush"}
    step(w)
    check(not w.reactions.group,"accepted den activity has priority")
    w.ranges.job={}
    a=lane(w)
    pass_by(w,a,21)
    w.settle(Vector2(210.,35.))
    for i in 8:step(w,.0,false)
    check(not w.reactions.group,"a distant shelter jump leaves no orphaned reaction")
    a=lane(w)
    pass_by(w,a,21)
    w.trial={"site":"tide"}
    step(w)
    check(not w.reactions.group,"a race takes priority")
    w.trial={}
    a=lane(w)
    a.tame=9.
    w.p.rivals=[a.kind]
    check(pass_by(w,a).activity=="join","an offered fruit overrides a past hunt")
    a=lane(w)
    a.aggro=9.
    check(not w.reactions.free_adult(w,a),"leave agitated residents alone")
    a=lane(w)
    a.mode="sleep"
    check(not w.reactions.free_adult(w,a),"leave sleeping residents alone")
    check(not w.reactions.free_adult(w,w.actors[w.ranges.dens.den0.young[0]]),"leave yearlings with parents")
    var hunter=w.animals.back()
    for candidate in w.actors.values():
        if candidate.role=="wild" and w.fauna[candidate.kind].temper=="hunter":
            hunter=candidate
            break
    check(not w.reactions.free_adult(w,hunter),"leave hunting species alone")
    var parent=w.actors[w.ranges.dens.den0.adults[0]]
    parent.mode="watch"
    w.p.kin=["den0"]
    check(w.reactions.trusted(w,parent),"cared-for families recognize the player")
    w.broods.patrol={"den":"den0"}
    check(not w.reactions.free_adult(w,parent),"leave a family guarding its nest")
    w.broods.patrol={}
    w.broods.groups["den0"]={"trip":{"animal":parent}}
    check(not w.reactions.free_adult(w,parent),"leave a parent on a gathering trip")

func lookout():
    var w=World.new()
    prepare(w)
    var den=w.ranges.dens.den0
    w.settle(den.pos-Vector2(12.,.0))
    w.live_world(STEP)
    var g=w.broods.groups.get("den0",{})
    check(g and g.parents.size()>1 and g.young,"live family has a lookout and yearlings")
    if not g or g.parents.size()<2:return
    var parent=g.parents.front()
    var other=g.parents.back()
    w.p.friendships=[parent.kind]
    w.reactions.mark(w,parent,.0)
    w.reactions.mark(w,other,.24)
    check(w.reactions.group[parent.id].action=="listen" and w.reactions.group[other.id].action=="join","a trusted lookout stays with the young")
    var start=parent.pos
    w.b.sprint=true
    w.b.speed=6.4
    w.player.yaw=PI*.5
    for i in 17:
        w.player.pos.x+=.32
        w.wildlife_time+=STEP
        w.reactions.stride(w,parent,STEP)
    check(parent.mode=="watch" and parent.pos.distance_to(start)<.01 and Wild.dir(parent.yaw).dot((w.player.pos-parent.pos).normalized())>.92,"lookout faces the passer without abandoning its post")

func blocked():
    var w=World.new()
    prepare(w)
    var a=lane(w,"a3",2.)
    var b=resident(w,"a2",a.pos+Vector2(-3.25,1.))
    var cell=Vector2i(2,0)
    var old=Wild.objects.get(cell)
    # A temporary trunk across the first animal's escape lane. The
    # second must pick its own route and leave clearance from its peer.
    var trunk=a.pos+Vector2(1.2,2.23)
    var radius=1.14
    Wild.objects[cell]=[] if old==null else old.duplicate()
    Wild.objects[cell].append({"x":trunk.x,"z":trunk.y,"top":10.,"r":radius})
    var closest=INF
    var gap=INF
    var stagger=false
    var shifted=.0
    var stalled=.0
    for i in 75:
        step(w)
        var g=w.reactions.group
        if a.id in g and b.id in g:
            stagger=stagger or absf(g[a.id].when-g[b.id].when)>.1
        for creature in [a,b]:
            closest=minf(closest,trunk.distance_to(creature.pos)-radius-.431*creature.size)
            shifted=maxf(shifted,creature.pos.distance_to(creature.home))
            stalled=maxf(stalled,creature.stuck)
        gap=minf(gap,a.pos.distance_to(b.pos))
    # A wary adult with no den may have no open lane. Even if the
    # runner brushes past, its planted flank must stay clear of the tree.
    a=w.actors.reach_86_0
    a.pos=trunk-Vector2.RIGHT*(radius+.431*a.size+.025)
    a.ground=Wild.floor_at(a.pos)
    w.reactions.mark(w,a,.0)
    var contact=a.pos-Vector2.RIGHT*.61
    for i in 7:w.separate(a,contact,.634+.523*a.size,STEP)
    check(not a.den and a.pos.distance_to(trunk)+.0002>=radius+.431*a.size,"a passing runner cannot shove the watching adult into a trunk")
    if old==null:Wild.objects.erase(cell)
    else:Wild.objects[cell]=old
    check(stagger and shifted>1.25,"herdmates react in sequence instead of moving as one")
    check(closest>-.002 and gap>.64*(a.size+b.size) and stalled<.21,"clearance from trunk and other resident")

func answered():
    var w=World.new()
    prepare(w)
    var a=lane(w)
    w.settle(TRACK-Vector2(13.,.0))
    w.camera_yaw=Wild.aim(a.pos-w.player.pos)+PI
    w.act("hail")
    check(w.contact_call.target==a.id,"actual stationary hail selected a resident")
    var pos=a.pos
    var dna=w.player.dna
    for i in 92:
        w.update(STEP)
        if a.id in w.reactions.group:break
    var marked=w.reactions.group.get(a.id,{})
    check(marked.get("action")=="listen" and w.contact_call.speaker==a.id,"visible answer comes from the same individual")
    for i in 15:w.update(STEP)
    check(not w.greeting.active and a.mode=="watch" and a.pos.distance_to(pos)<.14 and Wild.dir(a.yaw).dot((w.player.pos-a.pos).normalized())>.93,"answer at a stop holds position without starting an unlockable visit")
    check(w.player.dna==dna and not w.p.friendships and not w.known(a.kind),"no free discovery, bond or DNA")
    w.p.rivals=[a.kind]
    var data=Archive.pack(w)
    var loaded=Archive.unpack(JSON.parse_string(JSON.stringify(data)))
    check(loaded!=null and not loaded.reactions.group and not loaded.contact_call.speaker and a.kind in loaded.p.rivals,"load preserves species memory only")
    check(loaded!=null and loaded.actors[a.id].pos.distance_to(pos)<.13,"load keeps the responding resident in place")
    w.p.stage=6
    w.p.level=6
    w.p.finished=true
    w.p.seen=Wild.book.species.duplicate()
    w.contact_call.ready=.0
    w.act("hail")
    for i in 92:
        w.update(STEP)
        if w.greeting.active:break
    check(w.greeting.active and not w.reactions.group,"complete field guide still earns a full visit")

func _ready():
    reactions()
    interrupted()
    lookout()
    blocked()
    answered()
    print("Approach ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)
