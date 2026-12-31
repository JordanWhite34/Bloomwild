extends Node
const World=preload("res://simulation/simulation.gd")
const Archive=preload("res://simulation/archive.gd")
const Library=preload("res://simulation/frontier.gd")
const Settlements=preload("res://simulation/far_shores.gd")
const Design=Library.Design
const Frame=preload("res://actors/physique.gd")
var checks=0
var failures=0
var w

func verify(valid,caption):
    checks+=1
    if not valid:
        failures+=1
        if failures<=24:push_error(caption)

func verify_dens():
    verify(w.ranges.dens.size()==43,"43 natural nests")
    for i in Settlements.DENS.size():
        var id="den"+str(i+w.ranges.FIRST_RANGES.size())
        var group=w.ranges.dens[id]
        var kind=group.kind
        var label=group.title
        var p=group.pos
        verify(kind in Library.PROFILES,label+" in collection")
        verify(Wild.habitat(p)==Library.PROFILES[kind].habitat,label+" habitat")
        verify(Wild.soil(p)>.17,label+" dry")
        verify(Wild.resolve(p,1.616,0.).distance_to(p)<.1,label+" path")
        verify(group.adults.size()>=3 and group.young.size()>=1,label+" household")
        var query=w.food_near(p,9.5).any(func(item):return item.type in ["sunfruit","berry"] and item.pos.distance_to(p)<9.5 and item.pos.distance_to(p)>2.5)
        verify(query,label+" foraging")
        for a in group.adults+group.young:
            var live=w.actors[a]
            verify(live.kind==kind and live.den==group.id,label+" home "+a)
            verify(Wild.soil(live.pos)>.03,label+" family on land "+a)
        w.settle(p)
        w.ranges.visit(w,group)
        verify(id in w.p.visits,label+" visit")
    var original=JSON.parse_string(FileAccess.get_file_as_string("res://assets/catalog/island.json"))
    verify(w.foods.size()>=1700 and w.foods.size()<=1716,"forage table")
    verify(w.fossil_count==99,"fossils")
    for i in original.actors.size():
        var source=original.actors[i]
        var a=w.actors[source.id]
        verify(a.kind==source.kind and is_equal_approx(a.seed,source.seed),"original "+a.id)
    print("Wildlife ",w.animals.size()," animals / ",w.ranges.young_count," young, ",w.ranges.flocks.size()," routes, ",w.ranges.dens.size()," nests, ",w.foods.size()," permanent finds")

func verify_routes():
    var count=0
    var highest=.0
    var closest=INF
    var minimum=INF
    var gap=INF
    var distant={}
    for a in w.animals:
        if a.id.begins_with("reach_"):
            verify(Wild.soil(a.pos)>.16,"land "+a.id)
            verify(Wild.resolve(a.pos,a.size*.492,Wild.floor_at(a.pos)+.08).distance_to(a.pos)<.031,"collision "+a.id)
            var code=a.id.get_slice("_",1)
            if not code in distant:distant[code]=[]
            for other in distant[code]:
                var free=a.pos.distance_to(other.pos)/(.5*(a.size+other.size))
                gap=minf(gap,free)
                verify(free>1.023,"space between "+a.id+" and "+other.id)
            distant[code].append(a)
    verify(distant.size()==Settlements.GROUPS.size(),"regional families")
    for record in Settlements.CIRCUITS:
        var id=record[0]
        var path=record[2]
        for i in path.size():
            var start=w.ranges.point(path[i-1])
            var end=w.ranges.point(path[i])
            var n=ceili(start.distance_to(end)*2.)
            verify(n>0,id+" length")
            for j in n:
                var a=start.lerp(end,float(j)/n)
                var y=Wild.soil(a)
                var next=start.lerp(end,float(j+1)/n)
                var grade=absf(Wild.soil(next)-y)/next.distance_to(a)
                highest=maxf(highest,grade)
                var free=Wild.resolve(a,.981,y+.12).distance_to(a)
                minimum=minf(minimum,y)
                closest=minf(closest,.981-free)
                count+=1
                verify(y>.07,id+" dry route "+str(a))
                verify(grade<.84,id+" climb "+str(grade)+" at "+str(a))
                verify(free<.018,id+" blocked "+str(a))
    print("Measured ",count," half-metre steps, max slope %.3f, minimum elevation %.3f m, radius %.2f m, nearest family %.2f body widths"%[highest,minimum,closest,gap])

func verify_edits():
    var representative={}
    for a in w.animals:
        if a.role=="wild":representative[a.kind]=a
    var player=Archive.pack(w).player.duplicate(true)
    var old_coat={}
    for id in Library.PROFILES:
        var a=representative[id]
        w.settle(a.pos)
        w.announce(id)
        verify(w.known(id) and w.stock.recorded(w,id),id+" recorded")
        var profile=Library.PROFILES[id]
        var original=w.stock.appearance(id)
        old_coat[id]=original.form.coat
        verify(original==Library.adapt(id),id+" same design")
        var cross=Library.Inherit.weave(original,Library.source("stalker"),{"coat":.44,"frame":.52})
        cross.form.coat="#875247"
        verify(w.stock.assign(w,id,cross),id+" assigned")
        for member in w.animals:
            if member.kind!=id:continue
            var rig=Frame.new(w.stock.animal(member))
            verify(is_equal_approx(member.gait,rig.length_factor),id+" travel gait")
            verify(member.build in [0,1,2] and Wild.book.bestiary[id].look.form.coat==old_coat[id],id+" save only")
        w.battle=.0
        w.p.friendships.append(id)
        w.call_ally(id)
        verify(w.has(id),id+" recruited")
        w.call_ally(id)
        verify(not w.has(id),id+" released")
    var save=JSON.parse_string(JSON.stringify(Archive.pack(w)))
    var restored=Archive.unpack(save)
    verify(restored!=null,"save")
    if restored==null:return
    for id in Library.PROFILES:
        verify(restored.known(id) and id in restored.p.friendships,id+" discovered")
        verify(restored.stock.appearance(id).form.coat=="#875247",id+" inherited coat")
        verify(restored.stock.assign(restored,id,{}) and restored.stock.appearance(id).form.coat==old_coat[id],id+" clear")
    verify(restored.p.visits==w.p.visits,"nests retained")
    verify(player.model==w.player.model and player.owned==w.player.owned,"native edits never affect my build")
    verify(w.player.dna>=player.dna,"did not charge player")

func have(id:String):
    if not id in w.p.friendships:w.p.friendships.append(id)
    if not w.has(id):w.call_ally(id)
    verify(w.has(id),"in party "+id)

func sprint(id:String,at:Vector2)->float:
    if id:have(id)
    elif w.party:w.join(w.party.front())
    w.settle(at)
    w.player.stamina=100.
    w.auto_walk=Vector2.RIGHT
    w.sprinting=true
    w.move(.029)
    return 100.-w.player.stamina

func verify_gifts():
    w=World.new()
    w.started=true
    have("tallow")
    var berry=w.foods.filter(func(item):return item.type=="berry")[0]
    w.player.food=22.
    w.consume(berry)
    verify(w.player.food==46.,"Tallow bull berry")
    have("scoria")
    var before=w.player.dna
    w.consume(w.foods.filter(func(item):return item.type=="fossil")[0])
    verify(w.player.dna-before==8,"Glassback dig")
    var land=Vector2(14.,9.)
    var sea=Vector2(-881.,-932.)
    if Wild.soil(sea)>-.29:sea=Vector2(-908.,-957.)
    verify(Wild.soil(land)>.0 and Wild.soil(sea)<-.29,"land and sea")
    var base_ground=sprint("",land)
    var with_tor=sprint("tor",land)
    verify(base_ground>.02 and is_equal_approx(with_tor/base_ground,.88),"Snowmane land")
    var base_stroke=sprint("",sea)
    var with_reed=sprint("reed",sea)
    verify(base_stroke>.02 and is_equal_approx(with_reed/base_stroke,.6),"Heronbill sea")
    have("skerry")
    w.settle(sea)
    w.player.stamina=51.
    w.act("jump")
    verify(w.b.vy>4. and w.player.stamina==59.,"Reef snake leap")
    have("kite")
    w.player.model.form.back="wings"
    w.settle(land)
    w.b.jump=14.
    w.b.vy=-1.921
    w.jump_held=true
    w.move(.015)
    verify(w.b.glide and is_equal_approx(w.b.vy,-1.041*.82),"Snow kite glide")
    w.settle(w.nest.pos)
    have("cairn")
    w.rest()
    verify(w.p.cairn_cover,"Cairnback activated")
    var saved=Archive.unpack(Archive.pack(w))
    verify(saved.p.cairn_cover and saved.has("cairn"),"Cairnback cover remains")
    w.settle(land)
    w.b.safe=.0
    w.b.immunity=.0
    w.b.rest=.0
    w.damage(4.,"hunger")
    verify(w.p.cairn_cover,"Hunger keeps cover")
    w.b.immunity=.0
    var health=w.player.health
    w.damage(16.,"external")
    verify(health-w.player.health==8 and not w.p.cairn_cover,"Cairnback block")
    w.b.immunity=.0
    health=w.player.health
    w.damage(16.,"external")
    verify(health-w.player.health==16,"No second block")
    w.battle=.0
    # A practiced hunter, so Highhorn is a fair match.
    w.p.level=6
    have("sable")
    var near=w.make_animal({"id":"practice","kind":"grazer","x":land.x+1.,"z":land.y,"yaw":0.,"size":1.,"timer":1.,"seed":0.})
    w.b.combo=2
    var hp=near.hp
    w.attack(near)
    verify(w.b.combo==3 and roundi(hp-near.hp)==roundi(w.power)+6,"Blackthorn bite "+str(hp-near.hp))

func _ready():
    var begin=Time.get_ticks_usec()
    w=World.new()
    print("New world %.1f ms"%[(Time.get_ticks_usec()-begin)/1000.])
    w.started=true
    verify_dens()
    verify_routes()
    verify_edits()
    verify_gifts()
    print("Frontier ",checks," checks, ",failures," failures")
    get_tree().quit(0 if failures==0 else 1)
