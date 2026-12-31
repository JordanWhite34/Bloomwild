extends Node
const Sim=preload("res://simulation/simulation.gd")
const Archive=preload("res://simulation/archive.gd")
const Design=preload("res://simulation/designs.gd")
var checks=0
var failures=0

func check(ok:bool,label:String):
    checks+=1
    if not ok:
        push_error("Failed "+label)
        failures+=1

func defense()->Sim:
    var w=Sim.new()
    w.settle(w.ranges.dens.den2.pos)
    w.player.fruits=5
    check(w.ranges.begin(w,"den2","defend"),"start a raid")
    return w

func gifts():
    var w=defense()
    var a=w.actors.raider0
    var b=w.actors.raider1
    w.settle(a.pos+Vector2.RIGHT)
    w.player.fruits=0
    w.act("offer")
    check(a.retreat==0 and w.player.fruits==0,"empty pouch cannot distract a raider")
    w.player.fruits=5
    w.act("offer")
    check(a.retreat>0 and w.player.fruits==4,"one gift calms the first hunter")
    check(a.kind in w.p.seen and w.p.met>0,"the hunter is recorded before it leaves")
    check(not w.live(a) and not w.legal(a) and w.focus.is_empty(),"departing hunter loses focus")
    w.interact(a,"offer")
    w.offer(a)
    w.ranges.distract(w,a)
    check(w.player.fruits==4,"a fleeing hunter cannot collect another gift")
    w.select(a)
    w.act("offer")
    check(w.destination.get("id")==b.id and w.player.fruits==4,"offer seeks the other hunter")
    for i in 540:
        if w.ranges.job.is_empty():break
        w.update(1./30.)
    check(b.retreat>0 and w.ranges.job.is_empty(),"second hunter leaves and the raid ends")
    check(w.p.events==1 and w.player.fruits==4,"two gifts spent and one earned")
    check(not w.actors.has(a.id) and not w.actors.has(b.id),"temporary actors leave the world")

func pack():
    var w=defense()
    var raider=w.actors.raider0
    w.settle(raider.pos)
    w.p.friendships.append(raider.kind)
    w.join(raider)
    check(w.party.is_empty(),"temporary actor cannot join the pack directly")
    w.call_ally(raider.kind)
    check(w.has(raider.kind) and not raider.ally,"field guide recruits a permanent adult")
    w.ranges.finish(w,false)
    check(w.party.size()==1 and w.live(w.party[0]) and w.party[0].id in w.actors,"abandoning a raid keeps a live ally")
    var resumed=Archive.unpack(JSON.parse_string(JSON.stringify(Archive.pack(w))))
    check(resumed.has(raider.kind) and resumed.party.size()==1,"the pack persists across a save")

func health():
    var w=Sim.new()
    var model=w.player.model.duplicate(true)
    model.decorations.append(Design.ornament("sails",true,0))
    w.p.level=2
    w.refresh_stats()
    var base=w.health_max
    var grown=(base+5.)/base
    w.player.health=14.
    check(w.evolve(model,"Reed") and w.health_max==base+5.,"acquire a health part")
    check(is_equal_approx(w.player.health,14.*grown),"fractional health survives a larger body")
    var dna=w.player.dna
    for i in 8:
        w.evolve(Wild.book.base,"Reed")
        w.evolve(model,"Reed")
    check(is_equal_approx(w.player.health,14.*grown) and w.player.dna==dna,"free refits never heal")
    w.player.health=102.5
    w.evolve(Wild.book.base,"Reed")
    check(is_equal_approx(w.player.health,102.5/grown),"smaller body preserves the unclamped fraction")
    w.evolve(model,"Reed")
    check(is_equal_approx(w.player.health,102.5),"returning to the larger body restores that fraction")
    w.heal(w.health_max)
    w.evolve(Wild.book.base,"Reed")
    check(w.player.health==w.health_max,"full health stays full")

func _ready():
    gifts()
    pack()
    health()
    print("Retreat and refit ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)
