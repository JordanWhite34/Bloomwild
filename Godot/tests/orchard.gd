extends Node
# Compare the index to the original exhaustive search, then exercise
# changing availability, cache turnover, companion meals and save reload.
const Sim=preload("res://simulation/simulation.gd")
const Archive=preload("res://simulation/archive.gd")
var checks=0
var failures=0

func check(ok:bool,label:String):
    checks+=1
    if ok:return
    if failures<12:push_error("Orchard check failed "+label)
    failures+=1

func reference(items:Array,p:Vector2,radius:float,kind:String)->Dictionary:
    var best=radius*radius
    var found={}
    for a in items:
        if a.timer>0. or (kind and a.type!=kind):continue
        var d=p.distance_squared_to(a.pos)
        if d<best:
            found=a
            best=d
    return found

func near_ids(items:Array,p:Vector2,radius:float)->Array:
    var result=[]
    for a in items:
        if a.timer<=.0 and p.distance_squared_to(a.pos)<=radius*radius:
            result.append(a.id)
    return result

func plant(id:String,p:Vector2,kind:String="sunfruit")->Dictionary:
    return {"id":id,"type":kind,"timer":.0,"pos":p,"temporary":false,"tag":"food"}

func survey(w:Sim):
    check(w.foods.size()==w.orchard.permanent and w.orchard.by_id.size()==w.foods.size(),"unique permanent entries")
    var right=true
    for food in w.foods:
        if not is_same(food,w.orchard.named(w.foods,food.id)):right=false
    check(right,"the HUD reads live food references")
    var probes=[Vector2.ZERO,Vector2(.001,-.001),Vector2(-32.,-64.),Vector2(32.,32.),Vector2(-.001,-32.001),
        Vector2(31.999,32.001),Wild.Continent.ENTRY,Vector2(-512.,278.),Vector2(-1153.5,-1596.)]
    for j in 14:probes.append(w.foods[(j*139+3)%w.foods.size()].pos)
    for p in probes:
        w.player.pos=p
        for radius in [2.1,15.,33.,68.,96.,190.]:
            var direct=near_ids(w.foods,p,radius)
            var local=near_ids(w.food_near(p,radius),p,radius)
            check(local==direct,"all candidates in original order at "+str(p))
            check(w.orchard.patches.size()<=w.orchard.MAX_CACHED,"bounded patch cache")
        for kind in ["","sunfruit","fossil","berry","meat"]:
            for radius in [6.,Wild.SPAN]:
                var head=w.closest_food(radius,kind)
                var expected=reference(w.foods,p,radius,kind)
                check(head==expected and (not head or is_same(head,expected)),"nearest "+kind+" at "+str(p))
    w.player.pos=Vector2.ZERO

func changes(w:Sim):
    var index=w.orchard
    var left=plant("left",Vector2(-1.,.0))
    var right=plant("right",Vector2(1.,.0))
    var centre=plant("inside",Vector2(16.,16.))
    w.foods=[left,right,centre,plant("remote",Vector2(159.,120.))]
    index.plant(w.foods)
    w.player.pos=Vector2.ZERO
    check(is_same(w.closest_food(),left),"tie resolved by original array order")
    check(is_same(w.closest_food(300.,"sunfruit"),left),"quest tie")
    centre.timer=INF
    left.timer=.12
    index.regrow(left)
    check(is_same(w.closest_food(300.,"sunfruit"),right),"new quest after centre harvest")
    var refuge=plant("refuge",Vector2(.3,.0),"berry")
    var meat=plant("meat",Vector2(.1,.0),"meat")
    meat.temporary=true
    meat.life=.061
    var find=plant("relic",Vector2(.02,.0),"sunfruit")
    find.source="sentinel"
    w.foods.append_array([refuge,meat,find])
    check(is_same(w.closest_food(),find) and is_same(w.closest_food(300.,"sunfruit"),find),"new rare find reaches both searches")
    check(is_same(index.named(w.foods,"refuge"),refuge),"shelter berry lookup")
    w.foods.erase(find)
    check(not index.named(w.foods,"relic") and is_same(w.closest_food(),meat),"stale find not returned")
    index.step(w.foods,.071)
    check(meat not in w.foods and is_same(w.closest_food(),refuge),"expired drop without cache rebuild")
    refuge.timer=.16
    index.regrow(refuge)
    index.step(w.foods,.071)
    check(is_equal_approx(refuge.timer,.089) and left.timer==.0,"garden and shelter tick once each")
    check(index.waiting.is_empty() and centre.timer==INF,"no permanent timer for sterile plants")
    check(is_same(w.closest_food(300.,"sunfruit"),left),"restored quest candidate")
    # A companion hands a copy of a fruit to the player but only its
    # rooted source regrows. The quest pointer returns as soon as it ripens.
    left.timer=INF
    var parcel=left.duplicate()
    parcel.timer=.0
    w.consume(parcel)
    left.timer=parcel.timer
    index.step(w.foods,2.25)
    check(is_equal_approx(left.timer,45.75) and parcel.timer==48.,"the rooted plant owns the cooldown")
    index.step(w.foods,47.)
    check(left.timer==.0 and is_same(w.closest_food(300.,"sunfruit"),left),"companion source regrows")

func replay():
    var w=Sim.new()
    var food=w.closest_food(Wild.SPAN,"sunfruit")
    var fossil=w.closest_food(Wild.SPAN,"fossil")
    w.consume(food)
    w.consume(fossil)
    var fresh=Archive.unpack(JSON.parse_string(JSON.stringify(Archive.pack(w))))
    var slot=fresh.orchard.named(fresh.foods,food.id)
    var spent=fresh.orchard.named(fresh.foods,fossil.id)
    check(slot.timer==48. and spent.timer==INF,"save retains consumed plant and fossil")
    fresh.orchard.step(fresh.foods,1.75)
    check(is_equal_approx(slot.timer,46.25) and spent.timer==INF,"restored timer advances exactly once")
    fresh.orchard.step(fresh.foods,62.)
    check(fresh.live(slot) and not fresh.live(spent),"only the plant recovers")

func _ready():
    var w=Sim.new()
    survey(w)
    changes(w)
    replay()
    print("Orchard ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)
