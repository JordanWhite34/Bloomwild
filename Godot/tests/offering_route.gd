extends Node
# Follow real plants from both guardian clearings. Progress comes through
# normal movement, meals and songs. The trail never buys an offering.
const World=preload("res://simulation/simulation.gd")
const Archive=preload("res://simulation/archive.gd")
const PIN=Vector2(113.,96.)
var w:World
var checks=0
var failures=0

class BrokenPath:
    extends "res://simulation/trails.gd"
    var danger=Vector2.ZERO
    var calls=0
    func route(at:Vector2,to:Vector2)->Array:
        calls+=1
        if to==danger:return [at.lerp(to,.55)]
        return super.route(at,to)

func check(ok:bool,label:String):
    checks+=1
    if not ok:
        failures+=1
        push_error("Offering · "+label)

func prepare(id:String,count:int):
    w=World.new()
    w.started=true
    w.p.stage=4 if id=="star" else 3
    w.p.level=w.p.stage+1
    w.p.blooms=["grove","tide","ember"] if id=="star" else ["grove","tide"]
    w.refresh_stats()
    w.refresh_goals()
    w.settle(w.sites[id].pos+Vector2(.64,1.06))
    w.mark_location(PIN)
    w.player.fruits=count

func reload_game():
    w=Archive.unpack(JSON.parse_string(JSON.stringify(Archive.pack(w))))
    w.started=true
    check(not w.route and w.waypoint.get("pos")==PIN,"resume without walking or replacing the personal marker")

func advance():
    w.update(.05,Vector2.ZERO,true)
    w.events.clear()

func walk(mark:Dictionary):
    w.chart_point(mark,true)
    for i in 1250:
        if not w.route or w.down:break
        advance()
    check(not w.route and w.player.pos.distance_to(mark.pos)<1.8,"Walk here to "+mark.id)

func round_trip(id:String):
    prepare(id,2)
    var price=int(Wild.book.trials[id].fruit)
    var dna=w.player.dna
    check(not w.begin_trial(id,true) and w.offering.begin(w,id),"opt in while short")
    check(w.player.dna==dna and w.player.fruits==2 and not w.route,"no free gift or automatic walk")
    for i in range(2,price):
        var mark=w.marker()
        check(mark.get("icon")=="fruit" and mark.title=="Find %d sunfruit"%(price-i),"remaining count")
        walk(mark)
        var meal=w.find_meal()
        check(meal.get("id")==mark.id and w.player.fruits==i,"wait for F")
        if not meal:return
        w.interact(meal)
        reload_game()
        check(w.player.fruits==i+1 and w.marker().id!=mark.id,"next target after harvest and reload")
    check(w.marker().id==id,"back to the correct bloom")
    walk(w.marker())
    check(w.begin_trial(id,true) and w.player.fruits==price,"no cost before a successful duet")
    w.leave_song()
    check(w.player.fruits==price and w.site_available(id),"free retry")
    check(w.begin_trial(id,true),"resume at bloom")
    for i in 1220:
        if not w.duet:break
        if w.duet.phase=="echo":w.answer(w.duet.notes[w.duet.reply])
        advance()
    reload_game()
    check(w.player.fruits==0 and id in w.p.blooms and not w.offering.site,"charge once after singing")
    check(not w.begin_trial(id,true) and w.waypoint.get("pos")==PIN,"no repeat charge")

func unavailable():
    prepare("star",2)
    var paths=BrokenPath.new()
    w.navigation=paths
    var nearest=w.closest_food(Wild.SPAN,"sunfruit")
    paths.danger=nearest.pos
    check(w.offering.begin(w,"star") and w.marker().id!=nearest.id,"ignore partial routes")
    var searches=paths.calls
    for i in 48:w.marker()
    check(paths.calls==searches,"no search per frame")
    var mark=w.marker()
    w.chart_point(mark,true)
    w.offering.plant.timer=17.
    advance()
    check(not w.route and w.marker().id!=mark.id,"stop if another animal takes the fruit")
    var removed=w.offering.plant
    w.orchard.by_id.erase(removed.id)
    check(w.marker().id!=removed.id,"no vanished plant")
    w.orchard.by_id[removed.id]=removed
    w.offering.clear()
    for f in w.orchard.species.sunfruit:f.timer=48.
    check(not w.offering.begin(w,"star") and w.marker().pos==PIN,"no route or lost pin when depleted")
    check(not w.offering.begin(w,"ember") and w.begin_trial("star"),"combat still available")

func optional():
    prepare("ember",2)
    var data=Archive.pack(w)
    check(not data.has("offering"),"no change to ordinary saves")
    for bad in ["star","tide",{},false]:
        check(not w.offering.allowed(w,bad),"invalid saved goal")
    check(w.offering.begin(w,"ember"),"first trail")
    w.chart_point(w.marker(),true)
    w.update(.05,Vector2.RIGHT)
    check(not w.route and w.offering.site=="ember","steer away")
    w.mark_location(PIN+Vector2.ONE)
    check(not w.offering.site and w.marker().pos==PIN+Vector2.ONE,"new pin takes over")
    check(w.offering.begin(w,"ember") and w.track_goal(2) and not w.offering.site,"new objective takes over")

func _ready():
    round_trip("ember")
    round_trip("star")
    unavailable()
    optional()
    print("Offering routes ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)
