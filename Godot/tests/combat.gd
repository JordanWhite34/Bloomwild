extends Node
const Sim=preload("res://simulation/simulation.gd")
const Arch=preload("res://simulation/archive.gd")
const Genome=preload("res://simulation/designs.gd")
var w:Sim
var checks=0
var ticks=0
var failures=0

func test(value:bool,label:String):
    if not value:push_error("Check failed "+label);failures+=1
    checks+=1

func play(n:int=1,dir:Vector2=Vector2.ZERO):
    for i in n:
        w.update(.033,dir,false,false)
        if w.events.size()>180:w.events.clear()
        ticks+=1

func guard(id:String):
    var at=w.sites[id].pos
    w.settle(at+Vector2(.35,1.52))
    w.player.health=w.health_max
    test(w.begin_trial(id),"start "+id)
    if w.trial.is_empty():return
    var active=0
    var attacks=0
    var shock_count=0
    var was_wave=false
    var minimum_hp=w.player.health
    var saw_opening=false
    var saw_pair=false
    while active<1784 and not w.trial.is_empty() and not w.down:
        var enemy=w.trial.target
        if w.guardian:
            saw_opening=saw_opening or w.guardian.exposed
            saw_pair=saw_pair or w.guardian.phase==2 and w.guardian.part==2
        var dist=w.player.pos.distance_to(enemy.pos)
        var dir=(enemy.pos-w.player.pos).normalized() if dist>2.9 else Vector2.ZERO
        if enemy.mode=="windup" and enemy.timer<.24 and w.cooldown.dash<=0:
            var flank=Wild.dir(enemy.yaw).orthogonal()
            dir=flank
            w.auto_walk=dir
            w.act("dash")
        if enemy.mode=="windup" and enemy.timer<.2 and w.b.jump<=0.:w.act("jump")
        if not w.shocks.is_empty():
            if not was_wave:shock_count+=1
            was_wave=true
            for s in w.shocks:
                var g=w.player.pos.distance_to(s.pos)-s.radius
                if g<2.04 and g>=0.13 and w.b.jump<=.01:w.act("jump")
        else:was_wave=false
        if w.cooldown.bite<=0. and enemy.mode!="windup" and dist<w.use_range(enemy,"bite"):
            w.act("bite")
            attacks+=1
        play(1,dir)
        minimum_hp=minf(minimum_hp,w.player.health)
        active+=1
    print(id," ",active," ticks, ",attacks," bites, waves ",shock_count,", lowest HP ",minimum_hp)
    test(saw_opening and saw_pair,"counter window and second phase "+id)
    test(not w.down and id in w.p.blooms,"guardian defeated "+id)

# At 30 Hz, wait nine frames after the first actionable prompt.
# Isolate the attacker so a nearby pack cannot cancel its attack.
func respond(kind:String,attack:String):
    var a=w.ranges.rares[kind]
    var giant=a.role=="giant"
    var wave=attack=="wave"
    var stepping=attack=="walk"
    var dt=1./30.
    w.settle(Vector2(.0,-712.))
    w.player.health=w.health_max
    w.b.immunity=.0
    w.b.safe=.0
    w.b.stun=.0
    w.cooldown.dash=10. if stepping else .0
    w.player.stamina=100.
    w.shocks=[]
    w.awake=[a]
    a.pos=w.player.pos+Vector2.UP*(3.1 if giant else 1.8)
    a.home=a.pos
    a.ground=Wild.floor_at(a.pos)
    a.y=a.ground
    a.pace=.0
    a.yaw=.0
    a.action=1 if wave else 0
    a.mode="alert"
    a.prey="player"
    a.aggro=10.
    a.timer=.0
    w.predator(a,dt)
    var first=w.Guardian.field_cue(w,.0,false)
    if wave:test(first=="Watch for the ring","wait for "+kind)
    var due=-1
    var side=Vector2.ZERO
    var strike=false
    for i in 95:
        var cue=w.Guardian.field_cue(w,.0,false)
        if due<0 and cue and not cue.begins_with("Watch"):
            test(cue.begins_with("Jump now" if wave else "Sidestep" if stepping else "Dash "),attack+" response "+kind)
            due=i+9
        if i==due:
            if wave:w.press_movement("jump")
            else:
                side=Vector2.RIGHT
                if not stepping:w.press_movement("dash",side)
        if i==due+19:side=Vector2.ZERO
        w.auto_walk=side
        for j in 2:
            w.b.immunity=maxf(.0,w.b.immunity-dt*.5)
            w.move(dt*.5)
        if a.mode!="rest":
            a.timer-=dt
            w.predator(a,dt)
        if w.shocks:w.waves(dt)
        if w.shocks and w.shocks[0].hit or not wave and a.mode=="rest":
            strike=true
            break
    test(strike and due>0 and w.player.health==w.health_max,"clear "+attack+" from "+kind)

func _ready():
    w=Sim.new()
    w.started=true
    var aim=w.foods[0]
    w.approach(aim.pos,aim)
    play(36)
    var animal=w.actors.a0
    var guard_time=0
    while animal.mode!="dead" and guard_time<1700:
        if w.cooldown.bite<=0. and guard_time%5==0:w.interact(animal,"bite")
        play(1)
        guard_time+=1
    print("Hunt ",guard_time," HP ",animal.hp," p ",w.player.pos)
    test(w.p.defeated==1,"hunt")
    var meat=w.closest_food(64,"meat")
    test(not meat.is_empty(),"meat drop")
    if not meat.is_empty():w.interact(meat)
    play(150)
    test(w.p.earned>15,"meat and DNA")
    w.settle(Vector2(49.,-34.))
    w.b.immunity=0
    w.b.safe=0
    w.damage(9999,"cinder")
    test(w.down and w.p.rescued==1,"knocked out")
    w.recall(true)
    test(not w.down and w.player.health==w.health_max and w.player.pos==w.nest.pos,"recovery")
    w.p.stage=3
    w.p.level=4
    w.p.blooms=["grove","tide"]
    w.refresh_stats()
    w.gain(190)
    var next=w.player.model.duplicate(true)
    next.form.mouth="fangs"
    next.form.crown="horn"
    next.form.feet="claws"
    next.form.back="plates"
    next.form.tail="sting"
    next.decorations.append(Genome.ornament("maw",false,0))
    next.decorations.append(Genome.ornament("ram",true,1))
    test(w.evolve(next,"Feral"),"build")
    guard("ember")
    test(w.p.stage==4,"fourth stage")
    guard("star")
    test(w.p.stage==5,"fifth stage")
    if w.down:w.recall(true)
    w.recall()
    w.act("use")
    test(w.p.finished,"finish combat")
    w=Sim.new()
    for kind in ["sentinel","leviathan","drifter","redwind"]:
        if w.ranges.rares[kind].role=="giant":respond(kind,"wave")
        respond(kind,"walk")
        respond(kind,"dash")
    print("Combat ",checks," checks, ",failures," errors in ",ticks," ticks")
    get_tree().quit(1 if failures else 0)
