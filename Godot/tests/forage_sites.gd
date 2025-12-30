extends Node
const Sim=preload("res://simulation/simulation.gd")
const Sites=preload("res://simulation/forage_sites.gd")
const Archive=preload("res://simulation/archive.gd")
var checks=0
var failures=0
func check(ok:bool,caption:String):
    checks+=1
    if not ok:
        failures+=1
        if failures<10:push_error(caption)

func _ready():
    var w=Sim.new()
    var original=JSON.parse_string(FileAccess.get_file_as_string("res://assets/catalog/island.json"))
    check(w.foods.size()>=1700 and w.foods.size()<=1716,"1700 permanent finds, plus one patch at most per outer den")
    check(w.fossil_count==99,"Same fossils as original island")
    for i in original.food.size():
        check(w.foods[i].id==original.food[i].id and w.foods[i].type==original.food[i].type,"Existing food ID stable")
    var type_counts={}
    var fields={}
    var size=w.foods.size()
    var added=w.foods.slice(original.food.size(),size)
    var example={}
    for entry in added:
        var location=entry.pos
        check(Sites.open_ground(Wild,location),"Food clearance")
        check(Wild.Continent.ENTRY.distance_to(location)>74.,"Preserve first encounters")
        check(entry.type=="sunfruit" or entry.type=="berry","No new fossil debt")
        check(w.orchard.named(w.foods,entry.id)==entry,"Orchard lookup")
        var area=Wild.habitat(location)
        fields[area]=fields.get(area,0)+1
        type_counts[entry.type]=type_counts.get(entry.type,0)+1
        if entry.type=="sunfruit" and not example:example=entry
    print("Forage ",fields," types ",type_counts)
    for region in Wild.regions:
        check(fields.get(region,0)>=24,region+" has food")
    var reference={}
    for n in fields:reference[n]=[]
    var stream=RandomNumberGenerator.new()
    stream.seed=3105431
    for i in 10599:
        var p=Wild.Continent.CENTER+Vector2.from_angle(stream.randf()*TAU)*sqrt(stream.randf())*1516.
        if not Sites.open_ground(Wild,p):continue
        var best=300.
        var local=w.food_near(p,140.)
        for food in local:
            if food.type!="fossil":best=minf(best,p.distance_to(food.pos))
        reference[Wild.habitat(p)].append(best)
    for name in reference:
        var walks=reference[name]
        walks.sort()
        var middle=walks[int(walks.size()*.5)]
        var long_walk=walks[int(walks.size()*.95)]
        print("Distance ",name," n=",walks.size()," median=%.1f p95=%.1f"%[middle,long_walk])
        check(middle<53. and long_walk<111.,"Typical route "+name)
    w.started=true
    w.settle(example.pos)
    w.context()
    check(w.closest_food(2.).id==example.id,"Pickup in reach")
    w.consume(example)
    check(w.player.fruits==1 and example.timer>.0,"Pickup earned")
    var saved=Archive.unpack(JSON.parse_string(JSON.stringify(Archive.pack(w))))
    var copy=saved.orchard.named(saved.foods,example.id)
    check(absf(copy.timer-example.timer)<.01 and saved.player.fruits==1,"Saved cooldown")
    saved.orchard.step(saved.foods,copy.timer+1.)
    check(copy.timer<=.0,"Plant regrowth")
    print("Foraging ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)

