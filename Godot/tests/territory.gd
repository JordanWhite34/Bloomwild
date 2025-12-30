extends Node
const World=preload("res://simulation/simulation.gd")

# Compare the population cache to running the same code on the whole
# island every tick. Preserve order as well as position, timer and mode.
class FullIsland extends World:
    func residents(_dt:float):
        territory.assign(animals)

var checks=0
var faults=0
var ticks=0
var units=0
var skipped=0
var airborne=false
var awakened=false
var target=""
var reference
var field

func check(ok:bool,label:String):
    checks+=1
    if not ok:
        faults+=1
        if faults<8:push_error("Tick %d  %s"%[ticks,label])

func tick(dir=Vector2.ZERO,dt=1./30.):
    for w in [field,reference]:
        w.b.immunity=21.
        w.update(dt,dir,true)
    ticks+=1
    units+=field.animals.size()
    skipped+=field.animals.size()-field.territory.size()
    check(field.player.pos==reference.player.pos and field.rng.state==reference.rng.state,"divergent trajectory")
    check(field.awake.size()==reference.awake.size(),"awake count")
    check(field.cells==reference.cells,"local groups")
    check(field.epic.stage==reference.epic.stage,"epic")
    for j in mini(field.awake.size(),reference.awake.size()):
        var a:Dictionary=field.awake[j]
        var b:Dictionary=reference.awake[j]
        check(a.id==b.id and a.pos==b.pos and a.mode==b.mode and a.yaw==b.yaw,"active "+a.id)
    if ticks%11==1:compare_all()

func compare_all():
    for i in field.animals.size():
        var a:Dictionary=field.animals[i]
        var b:Dictionary=reference.animals[i]
        check(a.id==b.id and a.pos==b.pos and a.yaw==b.yaw and a.goal==b.goal and a.mode==b.mode and a.tame==b.tame and a.pace==b.pace and a.hp==b.hp and a.aggro==b.aggro and a.prey==b.prey and a.timer==b.timer and a.weight==b.weight,"remote "+a.id)
        if a.has("flight"):airborne=true

func hop(p:Vector2):
    field.settle(p)
    reference.settle(p)
    tick()

func _ready():
    reference=FullIsland.new()
    field=World.new()
    for w in [field,reference]:
        w.started=true
        w.p.level=2
        w.p.stage=1
    for i in 84:tick(Vector2.RIGHT)
    check(skipped>units*.35,"distant area is sleeping")
    # Turn, switch to a short tick and cross a guard boundary without
    # skipping the shell between old and new disks.
    for i in 16:
        var drift=Vector2.from_angle(.87*i)*17.94
        hop(field.territory_center+drift)
        tick(Vector2.LEFT,.021)
    for den in field.ranges.dens.values():
        if den.pos.distance_to(field.player.pos)>260. and not den.adults.is_empty():
            target=den.adults.front()
            break
    check(not target.is_empty(),"remote den")
    for w in [field,reference]:
        var a=w.actors[target]
        w.p.friendships.append(a.kind)
        w.join(a,true)
    tick()
    check(field.actors[target].ally and field.actors[target] in field.awake,"joined from a remote den")
    for w in [field,reference]:w.join(w.actors[target],true)
    hop(Vector2(450.,-75.))
    for w in [field,reference]:
        var a=w.actors[target]
        w.defeat(a)
        a.timer=.25
    for i in 13:tick()
    check(field.actors[target].mode!="dead","distant revival")
    for den in field.ranges.dens.values():
        hop(den.pos)
        for i in 3:tick(Vector2.UP)
        if faults:break
    # Start a flight with the siblings visible, then leave the airspace
    # while the animal still needs to return to its own perch.
    for w in [field,reference]:
        w.battle=.0
        w.day=.438
    hop(field.ranges.dens.den24.pos+Vector2(4.,17.))
    for i in 156:
        tick()
        if airborne:break
    check(airborne,"soaring animal")
    # Find the trail and let the Colossus enter the ford.
    hop(field.epic.BANK)
    for w in [field,reference]:
        w.battle=.0
        w.epic.reveal(w,true)
        check(w.epic.investigate(w),"Longwater trigger")
    for i in 169:
        tick()
        if field.epic.active:awakened=true
    check(awakened,"Colossus")
    compare_all()
    print("Compared %d ticks, %d animals, %d%% of visits saved"%[ticks,field.animals.size(),roundi(100.*skipped/units)])
    print("Territory %d checks, %d failures"%[checks,faults])
    get_tree().quit(int(faults>0))

