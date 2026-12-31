extends RefCounted

const Moves=preload("res://simulation/moves.gd")
var special=Moves.new()
const Instincts=preload("res://simulation/instincts.gd")
const Skills=preload("res://simulation/skills.gd")
const Nemesis=preload("res://simulation/nemesis.gd")
const Feats=preload("res://simulation/feats.gd")
const Parts=preload("res://simulation/parts.gd")
const Design=preload("res://simulation/designs.gd")
const Shelters=preload("res://simulation/shelters.gd")
const Journal=preload("res://simulation/journey.gd")
const Legacies=preload("res://simulation/legacies.gd")
const Paths=preload("res://simulation/trails.gd")
const Frame=preload("res://actors/physique.gd")
const SAGE=Color("94ddc1")
const GOLD=Color("f1c782")
const ICE=Color("8cd9e4")
const RED=Color("fa9079")
const PINK=Color("f1a794")
const FOODS={"sunfruit":"Sunfruit","fossil":"Fossil","berry":"Starberry","meat":"Fresh meat"}
const CENTER=preload("res://simulation/continent.gd").CENTER
const ALL_FOOD={"sunfruit":"fruit","fossil":"shell","berry":"bloom","meat":"meat"}
var rng=RandomNumberGenerator.new()
var player:Dictionary
# Native records are immutable. Each lineage owns its introduced species
# and their responses to weather, combat, companions and the builder.
var fauna=Wild.book.bestiary.duplicate()
var colony=preload("res://simulation/colonies.gd").new()
var stock=preload("res://simulation/stock.gd").new()
var epic=preload("res://simulation/epic.gd").new()
var memories=preload("res://simulation/keepsakes.gd").new()
var p:Dictionary
var b:Dictionary
var form:Dictionary:
    get:return player.model.form
var rank:int:
    get:return int(p.level)
const Ranges=preload("res://simulation/ranges.gd")
var ranges=Ranges.new()
var animals:Array=[]
var flock_revision=0
var foods:Array=[]
var orchard=preload("res://simulation/orchard.gd").new()
var actors:Dictionary={}
var sites:Dictionary={}
var thermals:Array=[]
const Updrafts=preload("res://simulation/updrafts.gd")
var wind=Updrafts.new()
var sky=preload("res://simulation/skyriders.gd").new()
var aloft:bool:
    get:return b.jump>Updrafts.HIGH and not tailwind.active and not trial and not ranges.job and not epic.music
var outing=preload("res://simulation/outings.gd").new()
var offering=preload("res://simulation/offering_route.gd").new()
var gallop=preload("res://simulation/gallop.gd").new()
var prowl=preload("res://simulation/prowl.gd").new()
var dive=preload("res://simulation/downcurrent.gd").new()
var tidebells=preload("res://simulation/tidebells.gd").new()
var coldlight=preload("res://simulation/coldlight.gd").new()
var nacre=preload("res://simulation/nacre.gd").new()
var tailwind=preload("res://simulation/tailwind.gd").new()
var nest:Dictionary
var navigation:Paths
var stats:Dictionary
var party:Array=[]
var orders=preload("res://simulation/pack.gd").new()
var journal:Array=[]
# Only for detecting new awards between updates. Never serialized.
var announced_paths={}
var modules:Array=[]
var glide_sink=1.
const Calls=preload("res://sound/call.gd")
var contact_call=Calls.new()
var greeting=preload("res://simulation/greeting.gd").new()

func fitted(kind:String)->bool:
    return kind in modules

func feeding(kind:String)->bool:
    return form.mouth==kind or fitted(kind)

# A route preview and a walk to the pin share the same anatomical costs.
# A current changes speed locally, so only count permanent adaptations here.
func swim_rate(current:bool=false)->float:
    var rate=1.341 if form.back=="fins" else 1. if form.feet=="webbed" else .586
    rate*=(1.214 if "tide" in p.blooms else 1.)*(1.45 if has("nautil") else 1.)
    rate*=(1.18 if fitted("gills") else 1.)*(1.28 if fitted("web") else 1.)*(1.14 if fitted("flippers") else 1.)
    # Fins and a rudder both use the same wave travelling down the tail.
    # Limit their combined contribution on an animal already using fins.
    rate*=1.+tail_drive*(.437 if form.back=="fins" else 1.)
    if current:rate*=1.34
    return minf(2.44,rate)*(1.4 if instinct("tide") else 1.)

func route_to(at:Vector2)->Array:
    if not navigation:navigation=Paths.new()
    # A long trip can include both walking and galloping. Take account
    # of the higher cruising speed on land after level four.
    var ratio=(1.137 if rank>=gallop.LEVEL else 1.)/swim_rate()
    return navigation.for_body(player.pos,at,ratio)

func location_name()->String:
    if not b.swim and not dive.active:return Wild.book.regions[region].name
    if tidebells.present and tidebells.id:return tidebells.SONGS[tidebells.id][0]
    var nursery=dive.closest(self,69.)
    if nursery:return dive.SITES[nursery][0]
    return "Open water"

func has_wings()->bool:
    return form.back=="wings" or fitted("membrane")

var course=PackedVector2Array()
var replay_tide=preload("res://simulation/tide_replay.gd").new()
var fossil_count=0
var instinct_call:String:
    get:return p.instincts[2]
var pack_limit:int:
    get:return (2 if "grove" in p.blooms else 1)+int(instinct("alpha"))
var family_count:int:
    get:return 3 if p.finished else p.nursery
var gift_ready:bool:
    get:return p.nursery==2 and p.gatherDay<days
var health_max:int:
    get:return int(stats.life)+(15 if "ember" in p.blooms else 0)+(15 if skill("hide") else 0)
var armor:int:
    get:return mini(78,int(stats.guard)+(10 if has("brist") else 0)+(6 if skill("scutes") else 0)+(party.size()*4 if instinct("alpha") else 0))
var movement:float:
    get:return (4.43+(stats.agility-5)*.389+.036*(rank-1))*(1.05 if skill("trails") else 1.)
var power:int:
    get:return int(stats.power)+(4 if has("vesper") else 0)+(3 if skill("jaws") else 0)
var reach:float:
    get:return (2.312 if form.feet=="claws" else 1.957)+.21*(form.length-1)+(.35 if fitted("pincer") else 0.)+(.65 if feeding("pick") else 0.)
var voice_range:float:
    get:return 3.6+.711*stats.voice+(.5 if fitted("tendril") else 0.)+(.84 if fitted("earfin") else 0.)+(3. if feeding("raker") else 0.)+(1.5 if skill("voice") else 0.)
var sense_range:float:
    get:return (39 if form.crown=="ears" else 26)+(8 if has("glint") else 0)+(7 if fitted("eyes") else 0)+(14 if instinct("trail") else 0)+(6 if skill("scent") else 0)
var sense_duration:float:
    get:return (Journal.SHELL_LENGTH if Journal.path_gift(p,"fossil") else Journal.SENSE_LENGTH)+(2. if skill("linger") else 0.)
var scan_age:float:
    get:return maxf(.0,sense_duration-scanned) if scanned>0. else .0
var can_edit:bool:
    get:return not down and not dive.active and not tailwind.active and not epic.music and battle<=0 and duet.is_empty() and trial.is_empty() and ranges.job.is_empty()
var chapter:Dictionary:
    get:return Wild.book.chapters[int(p.stage)]
var guide:Dictionary:
    get:
        if p.tracked_goal>=0 and p.tracked_goal<journal.size():return journal[p.tracked_goal]
        if p.stage==3 and p.suggested_trial:
            for row in journal:
                if row.site==p.suggested_trial:return row
        return Journal.current(journal)
var night:bool:
    get:return day>.758 or day<.244
# Set only on a detached field-test simulation. A lineage always grows by rank.
var preview_scale=.0
var scale:float:
    get:return preview_scale if preview_scale>0. else 1.+.029*(rank-1)
var region="meadow"
var clock=0.
var day=.372
var days=1
var started=false
var pending_promotion=false
var down=false
var scanned=0.
var battle=0.
var encounter_time=0.
var trial:Dictionary={}
var duet:Dictionary={}
var near:Dictionary={}
var focus:Dictionary={}
var selected:Dictionary={}
var nearby:Dictionary={}
var waypoint:Dictionary={}
var targeted=""
var guiding=true
var route:Array=[]
var destination:Dictionary={}
var command=""
var approach_heading=Vector2.ZERO
var approach_until=.0
var investigate_clock=.0
var cooldown={"bite":0.,"dash":0.,"sing":0.,"sense":0.,"heal":0.,"offer":0.,"call":0.,"technique":0.}
var recovery={"bite":.712,"dash":2.91,"sing":1.181,"sense":6.2,"offer":.43,"call":1.,"technique":1.}
var shocks:Array=[]
var events:Array=[]
var hints={}
var save_pending=false
var save_clock=.0
var auto_walk=Vector2.ZERO
var jump_held=false
var sprinting=false
var camera_yaw=.0
var camera_pitch=.0
var camera_zoom=1.
var steps_taken=0
var last_focus=""
var stride_scale=1.
var tail_drive=.0
var total_bodies=0
var open_sky=0.
var last_save_name=""

func _init():
    rng.seed=49672426
    player={"pos":Vector2.ZERO,"yaw":1.124,"health":100.,"food":78.,"stamina":100.,"dna":Parts.STARTER_DNA,"fruits":0,"name":"Veyr",
        "model":Wild.book.base.duplicate(true),"owned":Wild.book.defaultParts.duplicate()}
    p=Journal.fresh()
    b={"stride":0.,"moving":0.,"run":0.,"jump":0.,"vy":0.,"air":0.,"jumps":0,"swim":false,"sprint":false,
        "glide":false,"speed":0.,"lean":0.,"y":Wild.floor_at(player.pos),"ground":Wild.floor_at(player.pos),
        "dash":0.,"dash_yaw":0.,"bite":0.,"sing":0.,"eat":0.,"stun":0.,"hurt":0.,"immunity":0.,
        "safe":4.,"rest":0.,"combo":0,"happy":0.,"stuck":0.,"exhausted":0.,"peace":0.,"poise":0.,
        "gust":0.,"riposte":0.,"wet":0.,"bite_queue":0.,"look":0.,"idling":0.,"breathe":0.,"glide_start":0.,"healing":0.}
    for base in Wild.island.actors:make_animal(base)
    for f in Wild.island.food:
        var a=f.duplicate()
        a.pos=Wild.at(f)
        a.tag="food"
        a.timer=0.
        a.temporary=false
        foods.append(a)
        if f.type=="fossil":fossil_count+=1
    orchard.plant(foods)
    for id in Wild.book.sites:
        var info=Wild.book.sites[id]
        sites[id]={"tag":"site","pos":Wild.at(info),"id":id,"title":info.name,"tint":Color(info.hue)}
    nest={"pos":Wild.at(Wild.book.nest),"tag":"nest","id":"nest"}
    for item in Wild.book.springs:
        thermals.append({"tag":"spring","id":"spring"+str(thermals.size()),"pos":Wild.at(item)})
    wind.index(thermals)
    for item in Wild.book.course:course.append(Wild.at(item))
    ranges.setup(self)
    nacre.populate(self)
    refresh_stats()
    refresh_goals()
    context()

func make_animal(src:Dictionary)->Dictionary:
    var info=fauna[src.kind]
    var pos=Wild.at(src)
    var build=stock.build_for(src.kind,src.seed)
    var a={
        "build":build,
        "role":"wild","den":"","order":0,"offset":Vector2.ZERO,"band":0,"route_index":0,"patrol":0.,"retreat":.0,
        "tag":"animal","id":src.id,"kind":src.kind,"pos":pos,"home":pos,"yaw":float(src.yaw),"size":float(src.size),
        "seed":float(src.seed),"timer":float(src.timer),"mode":"idle","hp":float(info.health),"goal":pos,
        "aggro":0.,"prey":"","bite":0.,"pain":0.,"tame":0.,"venom":0.,"venom_tick":0.,"impact":0.,
        "fatigue":0.,"sprint":0.,"stride":0.,"speed":0.,"weight":0.,"run":0.,"sing":0.,"delay":0.,
        "respawn":0.,"dead_time":0.,"strike":0.,"call":0.,"dodge":0.,"knock":Vector2.ZERO,"alert":0.,
        "heading":src.yaw,"stagger":0.,"boss":info.temper=="guardian","ally":false,"telegraph":"","tell_left":0.,
        "tell_total":0.,"charge_dir":Vector2.ZERO,"charging":0.,"action":0,"rallied":false,"turn":0.,"thirst":0.,
        "grazing":0.,"view":0.,"up":0.,"hit_cd":0.,
        "wet":0.,"swim":false,"ground":Wild.floor_at(pos),"y":Wild.floor_at(pos),"asleep":false,
        "stuck":0.,"scout":0.,"pace":0.,"last":pos,"lost":0.,"seen_by_pack":false
    }
    stock.refit(a)
    if src.get("graze",.0)>.01:
        a.grazing=src.graze
        a.mode="graze"
    animals.append(a)
    flock_revision+=1
    actors[src.id]=a
    return a

func wanderer_gift(kind:String)->bool:
    return has(kind) or p.finished and p.trophies.size()==Ranges.TITANS.size() and kind==p.trophies.front()

func has(kind:String)->bool:
    for a in party:
        if a.kind==kind and a.mode!="dead":return true
    return false

func emit(type:String,data:Dictionary={}):
    data.event=type
    events.append(data)

func sound(label:String,pitch:float=1.,gain:float=1.,at:Vector2=Vector2.INF):
    emit("sound",{"id":label,"pitch":pitch,"gain":gain,"at":at})

func pop(at:Vector2,kind:String,count:int=11,h:float=.78):
    emit("burst",{"kind":kind,"at":at,"count":count,"h":h})

func float_text(at:Vector2,label:String,tint:Color=SAGE,h:float=1.951):
    emit("text",{"at":at,"label":label,"color":tint,"h":h})

func ring(at:Vector2,tint:Color=SAGE,radius:float=2.44,duration:float=.69):
    emit("ring",{"at":at,"color":tint,"radius":radius,"duration":duration})

func toast(label:String,icon:String="sparkles",tint:Color=SAGE):
    emit("toast",{"label":label,"icon":icon,"color":tint})

func banner(label:String,detail:String,icon:String="level",wanderer:String=""):
    emit("banner",{"label":label,"detail":detail,"icon":icon,"wanderer":wanderer})

func record(label:String,icon:String):
    p.records.push_front({"label":label,"icon":icon,"day":days,"habitat":region})
    if p.records.size()>24:p.records.pop_back()

func save():
    save_pending=true

func gain(amount:int,at:Vector2=Vector2.INF,show=true):
    var points=Skills.earned(p)
    p.earned+=amount
    player.dna+=amount
    if Skills.earned(p)>points:toast("Skill point earned","level",GOLD)
    if show:float_text(player.pos if at==Vector2.INF else at,"+%d DNA"%amount,SAGE,2.163)

func heal(amount:float,show=false):
    var change=minf(amount,health_max-player.health)
    player.health=clampf(player.health+amount,0,health_max)
    if show and change>=1:
        pop(player.pos,"heal",9)
        float_text(player.pos,"+%d"%roundi(change),SAGE,1.534)

func refresh_sense():
    recovery.sense=4.96 if fitted("stalk") else 6.2
    if Journal.path_gift(p,"fossil"):recovery.sense*=Journal.SHELL_RECOVERY

func refresh_stats():
    stats=Wild.stats(player.model,rank)
    modules=Parts.types(player.model)
    tail_drive=Design.Caudal.thrust(player.model)
    glide_sink=stock.Lift.evaluate(player.model).get("sink",1.)
    refresh_sense()
    recovery.dash=(2.036 if form.tail=="plume" else 2.91)*(.75 if has("zephyr") else 1.)*(.85 if wanderer_gift("drifter") else 1.)
    if instinct("fleet"):recovery.dash*=.8
    recovery.call=Instincts.COOLDOWN.get(instinct_call,1.)
    recovery.bite=(.887 if form.mouth=="tusks" else .712)*(.85 if skill("snap") else 1.)
    var frame=Frame.new(player.model)
    special.equip(self,frame)
    stride_scale=frame.length_factor*scale
    player.health=clampf(player.health,0.,health_max)

func refresh_goals(awarding=false):
    var previous=journal
    p.suggested_trial=Locations.suggest_trial(self)
    journal=Journal.goals(p,player.owned,fossil_count)
    var learned=[]
    for key in Journal.PATH_GIFTS:
        if not key in announced_paths and Journal.path_gift(p,key):
            announced_paths[key]=true
            learned.append(key)
    if "fossil" in learned:
        refresh_sense()
        if awarding:
            cooldown.sense*=Journal.SHELL_RECOVERY
            if scanned>0.:scanned+=Journal.SHELL_LENGTH-Journal.SENSE_LENGTH
    if awarding:Journal.announce_paths(self,learned)
    if p.finished:Legacies.learned(self,previous)
    var index=p.tracked_goal
    if index>=0 and (index>=journal.size() or Journal.completed(journal[index])):
        p.tracked_goal=-1
        targeted=""

# Explicit tracking changes the directions only. Finishing another path
# can still advance the chapter. Temporary pins and encounters take priority.
func track_goal(index:int)->bool:
    if index < -1 or index>=journal.size():return false
    if index>=0 and Journal.completed(journal[index]):return false
    offering.clear()
    p.tracked_goal=index
    targeted=journal[index].site if index>=0 else ""
    if index>=0:guiding=true
    save()
    return true

func evolve(snapshot:Dictionary,animal_name:String)->bool:
    if not can_edit:return false
    var model=Design.clean(snapshot)
    if model.is_empty():return false
    var needed=[]
    var price=0
    for item in Parts.loadout(model,Wild.book.slots):
        if item in player.owned:continue
        if int(Wild.book.parts[item].level)>rank:return false
        price+=Parts.price(item,player.get("taught",[]))
        needed.append(item)
    if price>player.dna:return false
    # A held button can outlive the builder. Hearing range and the
    # listener's pose belong to the animal that is actually in the field.
    if prowl.active or prowl.held>0.:prowl.stop(true)
    # Keep the same health fraction even when a smaller body would clamp HP.
    var health_fraction=player.health/float(health_max)
    player.dna-=price
    player.owned.append_array(needed)
    p.mutations+=needed.size()
    var former=special.active
    special.reset()
    player.model=model
    player.name=Design.label(animal_name)
    refresh_stats()
    player.health=health_fraction*health_max
    ring(player.pos,SAGE,4.31)
    pop(player.pos,"stars",27)
    b.happy=1.5
    sound("grow")
    toast("New adaptation   ·   −"+str(price)+" DNA" if price else "Creature updated","dna")
    if special.active and former!=special.active:show_move()
    for part in needed:record("Adapted "+Wild.book.parts[part].title,"adaptation")
    emit("morph")
    checkpoint()
    save()
    return true

func show_move():
    var ability=Moves.INDEX[special.active]
    toast("X   ·   "+ability[0]+("     Z   ·   Switch moves" if special.choices.size()>1 else ""),ability[1],ability[4])

func checkpoint():
    pending_promotion=false
    Journal.note_route(p)
    refresh_goals(true)
    if p.stage>=5 or not Journal.current(journal).is_empty():return
    var passed=chapter
    memories.mark(self,int(p.stage))
    Journal.freeze(p,journal)
    p.tracked_goal=-1
    p.stage+=1
    p.history.append(passed.title)
    var old=health_max
    p.level=mini(6,int(p.stage)+1)
    refresh_stats()
    heal(health_max-old+22.)
    gain(int(passed.reward))
    b.happy=1.12
    sound("grow")
    pop(player.pos,"stars",21,1.31)
    ring(player.pos,GOLD,4.611,.93)
    banner(chapter.title,"Level %d   ·   +%d DNA   ·   Choose an instinct  [K]"%[rank,int(passed.reward)],"level")
    record("Reached level %d   ·   "%rank+Wild.book.levelNames[rank-1],"level")
    targeted=""
    if rank==Moves.LEVEL:
        if special.active:show_move()
        else:toast("Open Body moves in the builder   [V]","claw")
    save()
    checkpoint()

func complete():
    if p.stage!=5 or not at_nest():return
    reached_object(nest)
    memories.mark(self,5)
    p.history.append(chapter.title)
    gain(int(chapter.reward))
    p.finished=true
    Journal.freeze(p,journal)
    p.tracked_goal=-1
    targeted=""
    p.stage=6
    p.nursery=2
    outing.hatch_until=clock+1.21
    refresh_goals()
    pop(player.pos,"stars",47)
    record("A new generation of "+player.name,"nest")
    save()
    emit("finish")

func site_available(id:String)->bool:
    if id=="star":return p.stage==4 and not id in p.blooms
    return p.stage>=3 and (id=="tide" or not id in p.blooms)

func at_nest()->bool:
    return player.pos.distance_to(nest.pos)<3.23

func shelter_offer(id:String)->Dictionary:
    return Shelters.offer(self,id)

func shelter(id:String)->bool:
    return Shelters.unlock(self,id)

func visit_offer(id:String)->Dictionary:
    return Shelters.itinerary(self,id)

func go_to_shelter(id:String)->bool:
    return Shelters.journey(self,id)

func next_upgrade()->Dictionary:
    if p.nursery>=2 or p.stage==5 or p.finished:return {}
    var first=p.nursery==0
    var level=2 if first else 3
    var price=1 if first else 2
    var needs_visit=not first and not colony.visited(p)
    var reason=""
    if rank<level:
        reason="Reach level %d"%level+(" and visit a wild nest." if needs_visit else ".")
    elif needs_visit:reason="Visit a wild nest first."
    elif player.fruits<price:reason="Gather %d more sunfruit."%(price-player.fruits)
    elif not can_edit:reason="Reach safety first."
    elif not at_nest():reason="Return to your home nest."
    return {"tier":p.nursery+1,"price":price,"level":level,"needs_visit":needs_visit,
        "title":"Hatch the first egg" if first else "Raise a second yearling",
        "description":"Your yearling will inherit your traits. Rest at home to fill your food bar." if first else
            "Your yearlings will bring you one sunfruit when you rest at home each day.",
        "ready":reason.is_empty(),"reason":reason}

func upgrade_home(tier:int)->bool:
    # Recheck the displayed tier before spending fruit, including on repeat clicks.
    var choice=next_upgrade()
    if choice.is_empty() or tier!=choice.tier or not choice.ready:return false
    player.fruits-=choice.price
    p.nursery=tier
    outing.hatch_until=clock+1.04
    player.food=100.
    b.happy=1.74
    pop(nest.pos,"hearts",17,1.35)
    ring(nest.pos,GOLD,3.67,.86)
    sound("friendly",1.28,.86,nest.pos)
    var news="Your first yearling hatched" if tier==1 else "A second yearling joined your brood"
    record(news,"egg")
    toast(news,"egg",GOLD)
    refresh_goals()
    save()
    return true

func known(k:String)->bool:
    return k in p.seen or k in stock.introduced

func announce(k:String):
    if known(k):return
    p.seen.append(k)
    var title=fauna[k].name
    var reward=(12 if instinct("tracker") else 4)+(3 if skill("scholar") else 0)
    toast("Discovered %s   ·   +%d DNA"%[title,reward],"book",GOLD)
    record("Discovered "+title,"book")
    sound("reveal",1,.636)
    gain(reward,Vector2.INF,false)
    save()
    checkpoint()

func use_range(a:Dictionary,intent:String="")->float:
    match a.tag:
        "shell":return nacre.REACH
        "trace":return 3.35
        "animal":
            if intent=="bite":return reach+.62*a.size
            if intent=="sing" and prowl.match_call(self,a):return maxf(prowl.range_m,maxf(voice_range,a.size*1.83))
            if intent in ["offer","sing"]:return maxf(voice_range,a.size*1.83)
            return maxf(3.122,a.size*1.692) if not a.ally else 2.413
        "food":return 3.765 if feeding("sip") and a.type not in ["fossil","quill"] else 1.965
        "den":return 3.47
        "event":return 2.291
        "nest":return 3.22
        "site":return 3.69
        "spring":return 1.977
        _:return 1.965

func live(a:Dictionary)->bool:
    if a.is_empty():return false
    if a.get("tag")=="shell":return nacre.live(self,a)
    if a.get("tag")=="trace":return epic.visible_clue and epic.eligible(self)
    if a.get("tag")=="event":return ranges.active_site(a)
    if a.tag=="animal":return a.mode!="dead" and not a.has("flight") and a.retreat<=0.
    return a.timer<=0 if a.tag=="food" else true

func closest_beast(radius:float=12.,filter:String="",species:String="")->Dictionary:
    var out={}
    var best=INF
    # Most of the island is outside earshot. Preserve list order and
    # exact tie-breaking, including newly settled and just moved animals.
    var at:Vector2=player.pos
    var reach_squared:=radius*radius
    for a:Dictionary in animals:
        var d:=at.distance_squared_to(a.pos)
        if d>reach_squared:continue
        if a.mode=="dead" or a.has(&"flight") or a.role=="young" or a.retreat>0.:continue
        if filter=="raider" and a.role!="raider":continue
        if filter=="recruit" and (a.role=="raider" or a.has("crossing") or a.has("meeting")):continue
        if filter in ["wild","unknown","new_friend","enemy"] and a.ally:continue
        if filter=="unknown" and known(a.kind):continue
        if filter=="new_friend" and a.kind in p.friendships:continue
        if filter=="enemy" and (a.tame>0 or a.aggro<=0):continue
        if species and species!=a.kind:continue
        var priority=sqrt(d)+(2. if a.ally else 0.)-(.63 if not focus.is_empty() and focus.id==a.id and encounter_time>0 else 0.)
        if priority<best:
            best=priority
            out=a
    return out

func food_near(point:Vector2,radius:float)->Array:
    return orchard.nearby(foods,point,radius)

# The eat shortcut should never dig a fossil or start a feather hunt.
# While learning to forage, prefer the marked fruit over closer, unrelated food.
func find_meal()->Dictionary:
    if offering.picking(self):return offering.plant
    var meal={}
    var fruit={}
    var best=8.1*8.1
    var near_fruit=best
    for f in food_near(player.pos,8.1):
        if f.type in ["fossil","quill"] or not live(f):continue
        var d=f.pos.distance_squared_to(player.pos)
        if d<best:
            meal=f
            best=d
        if f.type=="sunfruit" and d<near_fruit:
            fruit=f
            near_fruit=d
    if fruit and (p.stage==0 and p.eaten<2 or outing.index==0 and outing.stage==outing.SEEK):return fruit
    return meal

func closest_food(radius:float=6,kind:String="")->Dictionary:
    var out={}
    var best=radius*radius
    var options=orchard.with_drops(foods,orchard.bearing(player.pos,kind)) if radius>96. and kind else food_near(player.pos,radius)
    for a in options:
        if a.timer>0 or (not kind.is_empty() and a.type!=kind):continue
        var d=player.pos.distance_squared_to(a.pos)
        if d<best:
            best=d
            out=a
    return out

func select(a:Dictionary):
    selected=a
    if a.get("tag")=="animal":
        focus=a
        encounter_time=7.

func approach(at:Vector2,a:Dictionary={},intent:String=""):
    if not duet.is_empty() or down or tailwind.active or dive.active:return
    if nacre.active:nacre.cancel()
    started=true
    route=route_to(at)
    destination=a
    investigate_clock=.0
    if intent=="track":
        selected={}
        focus={}
    else:select(a)
    command=intent
    # Pressing Feed on the way to a plant often precedes releasing the
    # stick by a few frames. Preserve that request without steering the
    # body out from under the player. Map routes always cancel instantly.
    approach_heading=Vector2.ZERO
    if a.get("tag")=="food" and auto_walk.length_squared()>.01 and auto_walk.normalized().dot(player.pos.direction_to(at))>.315:
        approach_heading=auto_walk.normalized()
        approach_until=clock+.173
    b.stuck=0.
    ring(at,GOLD if a.get("tag")=="animal" else Color("ffe5b0"),.761,.384)

func cancel_route():
    approach_heading=Vector2.ZERO
    approach_until=.0
    route.clear()
    destination={}
    command=""
    b.stuck=0.

func context():
    if tailwind.active or dive.active or aloft:
        near={}
        nearby={}
        return
    if not live(focus) or encounter_time<=0 or player.pos.distance_squared_to(focus.pos)>361:focus={}
    if not live(selected) or player.pos.distance_squared_to(selected.pos)>1024:selected={}
    nearby=closest_beast(voice_range)
    if ranges.job.get("type")=="stray" and ranges.job.started:
        var home=ranges.job.home
        if player.pos.distance_to(home.pos)<use_range(home):
            near=home
            return
    if live(selected) and player.pos.distance_to(selected.pos)<use_range(selected):
        near=selected
        return
    var best=INF
    near={}
    var options=[]
    if epic.visible_clue and epic.eligible(self) and battle<=0.:options.append([epic.scar(),-2.107])
    var food=closest_food(2.1)
    if food.is_empty() and feeding("sip"):
        var closest=3.765
        for item in food_near(player.pos,closest):
            if item.timer>0 or item.type in ["fossil","quill"]:continue
            var gap=item.pos.distance_to(player.pos)
            if gap<=closest:
                closest=gap
                food=item
    if not food.is_empty():options.append([food,-1.53])
    if not nearby.is_empty() and not nearby.ally and (nearby.aggro<=0 or fauna[nearby.kind].temper=="hunter"):
        options.append([nearby,.0])
    if at_nest():options.append([nest,-1.24])
    if nacre.eligible(self):
        for f in nacre.fans.values():
            if f.id not in p.shells and f.pos.distance_squared_to(player.pos)<16.:options.append([f,-3.86])
    for site in sites.values():options.append([site,-4.751 if site.id=="star" and tailwind.available(self) else -1.214])
    for up in thermals:
        if player.pos.distance_squared_to(up.pos)<9.:options.append([up,.443])
    var at:Vector2=player.pos
    for den:Dictionary in ranges.dens.values():
        if at.distance_squared_to(den.pos)<16.:options.append([den,-.159 if den.id in p.visits else -.934])
    if not ranges.job.is_empty():
        for q in ranges.job.sites:options.append([q,-1.81])
    for pair in options:
        var a=pair[0]
        var d=player.pos.distance_to(a.pos)
        if d<use_range(a) and d+pair[1]<best:
            best=d+pair[1]
            near=a

func describe(a:Dictionary)->Dictionary:
    match a.get("tag"):
        "shell":return {"title":"shell garden","verb":"Listen to","icon":"shell","color":nacre.TINT}
        "epic":return {"title":epic.title,"verb":"Answer","icon":"sing","color":GOLD}
        "trace":return {"title":epic.title if epic.known else "Splintered scutes","verb":"Call" if epic.known else "Inspect","icon":"claw","color":GOLD}
        "animal":
            var info=fauna[a.kind]
            if a.has("meeting"):return {"title":info.name,"verb":"Answer" if ranges.job.get("phase")=="call" else "Follow","icon":"paw","color":SAGE}
            if a.has("crossing"):return {"title":info.name+" family","verb":"Call","icon":"sing","color":SAGE}
            if a.has("ambush"):
                if ranges.job.get("phase")=="guard":return {"title":info.name,"verb":"Lure","icon":"sing","color":RED}
                return {"title":info.name,"verb":"Offer fruit","icon":"fruit","color":RED}
            if a.role=="young":return {"title":info.name+" yearling","verb":"Call" if ranges.job.get("chick")==a.id else "Greet","icon":"paw","color":SAGE}
            if a.role=="raider":return {"title":"Nest raider","verb":"Offer fruit","icon":"fruit","color":RED}
            if a.role=="giant" and not a.ally and not Skills.charm_gap(self,a) and a.tame<=0 and not a.kind in p.friendships:return {"title":info.name,"verb":"Give 2 fruit","icon":"fruit","color":GOLD}
            if prowl.match_call(self,a) and a.kind not in p.friendships:return {"title":info.name,"verb":"Answer","icon":"sing","color":SAGE}
            if Skills.charm_gap(self,a):return {"title":info.name,"verb":"Too wary:","icon":"lock","color":GOLD}
            var hostile=info.temper=="hunter" and a.tame<=0 and form.crown!="antlers" and not a.kind in p.friendships
            var friend=a.kind in p.friendships
            var verb="Pet" if a.ally else "Recruit" if friend and a.aggro<=0 else "Offer fruit" if hostile else "Sing to"
            if verb=="Recruit" and orders.replacement(self,a.kind)>=0:verb="Swap in"
            return {"title":info.name,"verb":verb,"icon":"heart" if friend else "fruit" if hostile else "sing","color":SAGE if friend else GOLD if hostile else PINK}
        "food":
            if a.has("source"):return ranges.tracks.describe(a)
            var fossil=a.type=="fossil"
            return {"title":FOODS[a.type],"verb":"Unearth" if fossil else "Eat","icon":ALL_FOOD[a.type],"color":SAGE if fossil else GOLD}
        "den":
            if ranges.job.get("type")=="stray" and ranges.job.started and a.id==ranges.job.id:
                return {"title":"the yearling","verb":"Call","icon":"sing","color":SAGE}
            if ranges.job.get("type")=="passage" and a.id in [ranges.job.id,ranges.job.dest.id]:
                return {"title":"the family","verb":"Call","icon":"sing","color":SAGE}
            return {"title":a.title+" nest","verb":"Visit","icon":"nest","color":SAGE}
        "event":
            return {"title":"Star fragment" if a.type=="fall" else "Pollen cloud","verb":"Gather","icon":"star" if a.type=="fall" else "feather","color":GOLD}
        "nest":
            var action="Gather kin" if p.stage==5 else "Rest"
            if p.stage!=5 and rank>=2 and not next_upgrade().is_empty():action="Rest & raise young"
            elif gift_ready and p.stage!=5 and player.fruits<9:action="Rest & collect fruit"
            return {"title":"Home nest","verb":action,"icon":"nest","color":GOLD}
        "site":
            if a.id=="star" and tailwind.available(self):return {"title":"the homeward flight","verb":"Start","icon":"feather","color":GOLD}
            return {"title":a.title,"verb":"Begin" if site_available(a.id) else "Inspect","icon":"bloom","color":a.tint}
        "spring":return {"title":"Updraft","verb":"Ride","icon":"wind","color":ICE}
    return {}

func marker()->Dictionary:
    if dive.active:return tidebells.pin(tidebells.id) if tidebells.guides(self) else dive.pin(dive.at)
    if tailwind.active:return tailwind.marker(self)
    if trial.get("site")=="tide" and trial.gate<course.size():
        return {"pos":course[trial.gate],"title":"Gate "+str(trial.gate+1),"icon":"flag","color":GOLD}
    if not trial.get("target",{}).is_empty():
        return {"pos":trial.target.pos,"title":fauna[trial.target.kind].name,"icon":"target","color":RED}
    if not ranges.job.is_empty():return ranges.marker(self)
    if outing.targets(self):return outing.goal
    if offering.site:return offering.marker(self)
    if not waypoint.is_empty():return waypoint
    var step=guide
    if not guiding or step.is_empty() or p.stage>=6 and p.tracked_goal<0:return {}
    if step.kind=="bloom" and targeted and site_available(targeted) and targeted not in p.blooms:
        return Locations.bloom(self,targeted)
    return goal_marker(step)

const Locations=preload("res://simulation/objective_map.gd")

func goal_marker(row:Dictionary)->Dictionary:
    return Locations.lookup(self,row)

# A long bill can reach the fruit before the standard arrival radius.
# Clear only its own destination. An animal walking past is a different pin.
func reached_object(item:Dictionary):
    if not waypoint or waypoint.has("actor_id") or not item.has("pos"):return
    if waypoint.pos.distance_squared_to(item.pos)>.0225:return
    waypoint={}
    save()

func mark_location(pos:Vector2,title:String="Waypoint",icon:String="flag",tint:Color=GOLD):
    if route or destination:
        cancel_route()
        selected={}
    offering.clear()
    waypoint={"pos":CENTER+(pos-CENTER).limit_length(Wild.LIMIT-.5),"title":title,"icon":icon,"color":tint}
    sound("tap")
    save()

# Map pins follow living wildlife only. Jobs and allies have separate
# guidance, and a save must never turn an old pin into an interaction.
func tracked_animal(id)->Dictionary:
    if not id is String:return {}
    var a=actors.get(id,{})
    if not live(a) or a.ally or a.boss or a.role in ["raider","young"] or a.has("crossing") or a.has("meeting"):return {}
    return a

func chart_point(mark:Dictionary,walk_there:bool):
    if mark.has("offering"):
        if walk_there:offering.walk(self,mark)
        return
    var a=tracked_animal(mark.get("actor_id"))
    if mark.has("actor_id") and not a:
        if walk_there:cancel_route()
        if waypoint.get("actor_id")==mark.actor_id:waypoint={}
        var target=actors.get(mark.actor_id) if mark.actor_id is String else null
        if target and target.ally:toast(fauna[target.kind].name+" is in your pack","paw",SAGE)
        else:toast("The trail has gone cold","paw",GOLD)
        return
    mark_location(a.pos if a else mark.pos,mark.title,mark.icon,mark.color)
    if a:waypoint.actor_id=a.id
    if mark.get("bells") in tidebells.SONGS:waypoint.bells=mark.bells
    if walk_there:approach(waypoint.pos,a,"track" if a else "")

func track_species(kind:String)->bool:
    var a=closest_beast(Wild.SPAN,"wild",kind)
    if not a or not tracked_animal(a.id):return false
    mark_location(a.pos,fauna[kind].name,"paw",SAGE)
    waypoint.actor_id=a.id
    return true

func join(a:Dictionary,quiet=false):
    if not a.kind in p.friendships:return
    if a.has("crossing") or a.has("meeting") or not a.ally and a.role in ["young","raider"]:return
    if not a.ally and (a.mode=="dead" or a.hp<=0. or a.retreat>0. or has(a.kind)):return
    if a.has("flight"):a.flight.finish(self,a,false)
    flock_revision+=1
    var name=fauna[a.kind].name
    if a.ally:
        orders.release(a)
        a.ally=false
        a.mode="idle"
        a.timer=2.4
        party.erase(a)
        if not party:orders.reset()
        if not quiet:toast(name+" is resting","paw")
    else:
        if party.size()>=pack_limit:join(party.front(),true)
        a.ally=true
        a.erase("homebound")
        a.mode="follow"
        # A guide swap cannot heal a wounded companion. Only actual rest,
        # care and recovery can clear its retreat.
        var life=fauna[a.kind].health
        if a.hp<=life*.33 or a.get("healing",false) and a.hp<life*.64:orders.recovering[a.kind]=true
        a.erase("healing")
        a.prey=""
        a.aggro=0.
        a.venom=0.
        a.tame=0.
        a.stagger=0.
        a.timer=0.
        a.boss=false
        orders.fit_companion(a,a.size)
        a.telegraph=""
        a.charging=0.
        if player.pos.distance_to(a.pos)>8.7:orders.regroup(self,a,party.size())
        party.append(a)
        if not quiet:toast(name+" joined your pack","heart")
    stock.refit(a)
    if not quiet:sound("friendly")
    refresh_stats()
    save()

func call_ally(kind:String):
    if battle>0 or not trial.is_empty() or not duet.is_empty() or not kind in p.friendships:return
    for a in party:
        if a.kind==kind:join(a);return
    var friend=closest_beast(Wild.SPAN,"recruit",kind)
    # A bird can leave a flight to join the pack. Never revive a dead
    # resident or create a duplicate of a temporarily occupied animal.
    if friend.is_empty():
        for a in animals:
            if a.kind==kind and a.has("flight") and a.mode!="dead" and a.role not in ["young","raider"] and not a.has("crossing") and not a.has("meeting"):friend=a;break
    if friend.is_empty():
        toast("No companion available yet. Try again soon.","paw")
        return
    join(friend)


func skill(key:String)->bool:
    return key in p.skills

func learn_skill(key:String)->bool:
    if Skills.error(self,key):return false
    p.skills.append(key)
    refresh_stats()
    if key=="hide":heal(15)
    var row=Skills.INDEX[key]
    record("Learned "+row[0],row[1])
    sound("grow",1.12,.6)
    pop(player.pos,"stars",16)
    ring(player.pos,GOLD,2.1)
    save()
    return true

# Changing your mind is free, but only where the lineage began.
func forget_skills()->bool:
    if not p.skills or not can_edit or not at_nest():return false
    p.skills.clear()
    refresh_stats()
    sound("grow",.86,.5)
    save()
    return true

func instinct(key:String)->bool:
    return key in p.instincts

func instinct_error(key:String)->String:
    var i=Instincts.tier(key)
    if i<0:return "Unknown instinct"
    if rank<i+2:return "Reach level %d to learn this instinct."%(i+2)
    if instinct(key):return "Already learned"
    if not can_edit:return "Finish the encounter and reach safety first."
    if p.instincts[i] and not at_nest():
        if not p.finished or p.visits.filter(func(id):return id.begins_with("den")).size()<Ranges.HOMES.size():return "Return to your nest to change an instinct."
        if not Shelters.nearby(self):return "Return home or to a shelter to change an instinct."
    return ""

func learn(key:String)->bool:
    if instinct_error(key):return false
    var i=Instincts.tier(key)
    p.instincts[i]=key
    if i==2:b.gust=0.
    if i==1:b.riposte=0.
    while party.size()>pack_limit:join(party.back(),true)
    refresh_stats()
    var choice=Instincts.INDEX[key]
    record("Learned "+choice[0],choice[1])
    sound("grow",1.18,.651)
    pop(player.pos,"stars",19)
    ring(player.pos,GOLD,2.46)
    save()
    return true

