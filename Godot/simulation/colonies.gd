extends RefCounted
# Each player lineage has its own six territories. Only the nesting
# coordinates and the anatomy are authored. Everything else is derived
# locally, including the members' sizes, family mix and combat values.
const Design=preload("res://simulation/designs.gd")
const Family=preload("res://simulation/lineage.gd")
const Streams=preload("res://simulation/streams.gd")
const SLOTS=["herd0","herd1","herd2","herd3","herd4","herd5"]
const NAMES=["Bracken","Orris","Skerry","Whin","Briar","Vesper"]
const HABITS={
    "gentle":["Grazer","Browses with the young and flees a fight. Hunters may stalk the herd."],
    "wary":["Defender","Forages in family groups. The adults hold their ground when attacked."],
    "hunter":["Hunter","Hunts nearby grazers. Learn its call or offer fruit for a duet."]}
const METERS=[.68,1.,1.35]
const COUNTS=[3,5,8]
const NESTS=["bower","ring","brood","reef","eyrie","lair"]
const MIN_RANGE=28.
const DEFAULTS={"temper":"gentle","scale":1,"count":1,"nest":"bower"}
var places={}

static func den_id(id:String)->String:
    return "settlement"+id.trim_prefix("herd")

func empty_slot()->String:
    for id in SLOTS:
        if id not in places:return id
    return ""

static func habits(value)->Dictionary:
    var got=DEFAULTS.duplicate()
    if value is Dictionary:
        if value.get("temper") in HABITS:got.temper=value.temper
        if value.get("nest") in NESTS:got.nest=value.nest
        for key in ["scale","count"]:
            got[key]=int(Design.number(value.get(key),0,2,1))
    return got

static func features(model:Dictionary,style:Dictionary)->Dictionary:
    var n=Wild.stats(model,1)
    var level=style.scale
    var hunter=style.temper=="hunter"
    var brace=style.temper=="wary"
    var force=(6 if hunter else 3 if brace else 0)
    var bulk=roundi(clampf((model.form.bulk-.94)*8.,-3.,6.))
    return {"power":clampi(6+level*3+roundi((n.power-15)*.48)+force,6,26),
        "speed":clampf(2.28+.193*(n.agility-5)+(.86 if hunter else .0)+.11*(1-level),1.81,4.51),
        "health":clampi(36+23*level+bulk+roundi((n.life-100)*.33+n.guard*.54)+(13 if brace else 0),32,154),
        "size":METERS[level],"notes":clampi(3+int(hunter)+roundi((n.voice-2)*.32),3,6)}

static func members(style:Dictionary)->int:
    return COUNTS[style.count]+1+int(style.count>0)

static func seeds(id:String)->Array:
    # Stable spacing gives even the smallest family a typical parent,
    # a broad relative and a slight one, unless the player changes shares.
    var result=[]
    var index=SLOTS.find(id)
    for i in 10:
        var point=[.11,.635,.865,.368,.72,.215,.824,.055,.55,.431][i]
        var step=posmod(33*index+43*i+5,276)
        result.append((step+1.+point-.27356+.083*sin(index+i*.729)*.38)/291.48643)
    return result

static func draws(id:String,style:Dictionary)->Array:
    return seeds(id).slice(0,members(style)).map(Family.sample)

func draft(w,id:String,p:Vector2)->Dictionary:
    if id not in SLOTS:return {}
    var label=NAMES[SLOTS.find(id)]
    var doc
    var style
    if places.has(id):
        doc=w.stock.document(w,id)
        style=places[id].style.duplicate()
        if not p.is_finite():p=places[id].pos
    else:
        style=DEFAULTS.duplicate()
        if Wild.habitat(p)=="coast":style.nest="reef"
        if Wild.habitat(p)=="ridge":style.nest="ring"
        doc={"name":label,"model":Design.clean(w.player.model),"wild":id,"owned":Wild.book.parts.keys(),"dna":0,"family":{}}
    doc.samples=draws(id,style)
    doc.habits=style
    doc.introducing=id not in places
    doc.position=p
    return doc

# Prefer safe ground close to the chosen map pin. Never drop an adult
# or the nest into a tree trunk, a watercourse or a monumental site.
static func clear_site(w,at:Vector2,skip="")->bool:
    if not at.is_finite() or at.distance_squared_to(w.CENTER)>1486.*1486.:return false
    if at.distance_squared_to(w.nest.pos)<37.*37.:return false
    if at.distance_squared_to(Wild.Continent.BAY)<27.*27.:return false
    for obj in w.sites.values():
        if at.distance_squared_to(obj.pos)<31.*31.:return false
    for key in w.ranges.dens:
        if key!=skip and at.distance_squared_to(w.ranges.dens[key].pos)<MIN_RANGE*MIN_RANGE:return false
    var h=Wild.soil(at)
    if h<.26 or Streams.wet(at) or Wild.resolve(at,2.16,h+.17).distance_squared_to(at)>.00001:return false
    for i in 8:
        var v=Wild.dir(i*TAU/8.)
        var near=at+v*1.72
        var ht=Wild.soil(near)
        if ht<.11 or absf(ht-h)>.516 or Streams.wet(near):return false
        var rim=at+v*6.9
        if Wild.soil(rim)<-.27 or absf(Wild.soil(rim)-h)>2.87:return false
    return true

static func propose(w,requested:Vector2,id:String,range_limit=26.)->Vector2:
    var skip=den_id(id)
    if id not in SLOTS or not requested.is_finite() or requested.distance_squared_to(w.CENTER)>1540.*1540.:return Vector2.INF
    var pos=requested.snapped(Vector2.ONE*.25)
    for i in range(0,257):
        var r=range_limit*sqrt(i/256.)
        var point=(pos+Vector2.from_angle(i*2.399963)*r).snapped(Vector2.ONE*.25)
        if clear_site(w,point,skip):return point
    return Vector2.INF

static func near_player(w,id:String)->Vector2:
    for i in 9:
        var point=propose(w,w.player.pos+Wild.dir(w.player.yaw+2.4*i)*(53.+i*7.56),id)
        if point.is_finite():return point
    return propose(w,Vector2(-87.,-2.),id,83.)

func update_profile(w,id:String,label:String,model:Dictionary,pos:Vector2,style:Dictionary):
    var params=features(model,style)
    var info=params.duplicate()
    var zone=Wild.habitat(pos)
    info.name=Design.label(label)
    info.look=model
    info.temper=style.temper
    info.habitat=zone
    info.color=Color(model.form.accent).lerp(Color("d6c3a5"),.35).to_html(false).insert(0,"#")
    info.gift="Joins your pack, fights alongside you and retrieves fruit."
    info.description=HABITS[info.temper][1]
    w.fauna[id]=info
    w.stock.introduced[id]=info
    places[id]={"pos":pos,"style":style.duplicate(),"name":info.name}


# Before retiring members, release references in AI, selection and camera.
# Native parents and their progression remain untouched.
func release(w,id:String,removed:Dictionary):
    var den=den_id(id)
    for a in w.animals:
        if a.prey in removed:
            a.prey=""
            a.aggro=.0
    for key in ["near","focus","selected","nearby"]:
        var src=w.get(key)
        if src.get("id","") in removed or src.get("id","")==den:w.set(key,{})
    if w.waypoint.get("actor_id","") in removed:
        w.cancel_route()
        w.waypoint={}
    for key in removed:
        var a=w.actors[key]
        if a.ally:w.join(a,true)
        w.animals.erase(a)
        w.flock_revision+=1
        w.actors.erase(key)
        w.awake.erase(a)
    w.cells.clear()
    w.observation=.0
    w.broods.groups.erase(den)
    w.broods.quiet_until.erase(den)
    var patrol=w.broods.patrol
    if patrol and (patrol.get("den")==den or patrol.get("hunter",{}).get("id") in removed):w.broods.patrol={}
    if w.ranges.nearest_den.get("id")==den:w.ranges.nearest_den={}

# Cooldowns belong to the soil, including while a territory is empty.
# Expiry uses island time so crossing to a shelter also ripens the plant.
var regrowing={}

func remember_berry(w,key:String,duration:float):
    if duration<=.0 or not is_finite(duration):return
    for slot in SLOTS:
        var stem=den_id(slot)+"berry"
        if key==stem+"0" or key==stem+"1":
            regrowing[key]=w.p.elapsed+w.p.travelTime+minf(duration,65.)
            return

func berry_wait(w,key:String)->float:
    return maxf(.0,regrowing.get(key,.0)-(w.p.elapsed+w.p.travelTime))

func patch(w,den:Dictionary):
    # Food on new turf works like the permanent berries a migrating
    # family establishes. Timers are stored by plant ID.
    var id=den.id
    for k in 2:
        var key=id+"berry"+str(k)
        var fruit=w.orchard.named(w.foods,key)
        if fruit and fruit.pos.distance_to(den.pos)<10.:continue
        var from={"id":id,"pos":den.pos+Wild.dir(den.angle+PI*k)*2.}
        var p=w.ranges.passage.berry(w,den,from)
        p.id=key
        if fruit:
            fruit.pos=p.pos
            fruit.angle=p.angle
        else:
            p.timer=berry_wait(w,key)
            regrowing.erase(key)
            w.foods.append(p)
    w.broods.plants.clear()

func inhabit(w,id:String,pos:Vector2,style:Dictionary,restoring=false):
    w.flock_revision+=1
    var den=den_id(id)
    var key=SLOTS.find(id)
    var angle=.441+key*.869
    var pop=COUNTS[style.count]
    var children=members(style)-pop
    var house={"id":den,"pos":pos,"kind":id,"tag":"den","variant":style.nest,
        "title":NAMES[key]+" Hollow","angle":angle,"adults":[],"young":[],"born":.0,"planted":true,
        "carnivore":style.temper=="hunter"}
    var former=w.ranges.dens.get(den,{})
    var moved=former and former.pos!=pos
    if former:
        w.ranges.young_count-=former.young.size()
        house.born=former.born
    else:w.ranges.ids.append(den)
    w.ranges.dens[den]=house
    w.ranges.young_count+=children
    var nearby=[]
    var seeds_=seeds(id)
    var info=w.fauna[id]
    var dropping={}
    if former:
        for key_ in former.adults+former.young:dropping[key_]=true
    for j in pop+children:
        var small=j>=pop
        var n=j-pop if small else j
        var body_id=den+("y" if small else "a")+str(n)
        var r=2.26+.67*n if small else 3.97+.54*n
        var spot=pos+Wild.dir(angle+2.39996*n+(.939 if small else .0))*r
        var mass=(.417+.079*n if small else .99+.131*sin(2.9*(n+key)+.41))*info.size
        var home=Wild.Continent.settle(Wild,spot,.41*mass,.08,key+j,3.2)
        var t=angle+n*.956
        var a
        if body_id in w.actors:
            a=w.actors[body_id]
            dropping.erase(body_id)
            a.seed=seeds_[j]
            a.hp=minf(a.hp,info.health)
            if a.ally:w.orders.fit_companion(a,mass)
            else:a.size=mass
            a.home=home
            if moved and not a.ally:
                a.pos=home
                a.y=Wild.floor_at(home)
                a.ground=a.y
                a.goal=home
                a.mode="dead" if a.mode=="dead" else "idle"
                a.timer=maxf(.48,a.timer)
                a.prey=""
                a.aggro=.0
        else:
            a=w.make_animal({"id":body_id,"kind":id,"x":home.x,"z":home.y,"seed":seeds_[j],
                "size":mass,"timer":1.8+.7*j,"yaw":t})
            # A new herd gets a short welcome. On reload, Field restores
            # only the time left on any actual welcome or fruit offering.
            if not restoring:a.tame=9.
        a.den=den
        a.role="young" if small else "wild"
        a.order=n
        if small:house.young.append(body_id)
        else:house.adults.append(body_id)
        nearby.append(a)
    # Keep a recruited adult even if it was in the last position of
    # the earlier group. A surviving adult takes its place in the pack.
    var replace=false
    var life=1.
    for key_ in dropping:
        var old=w.actors[key_]
        if old.ally:
            replace=true
            life=old.hp
    if dropping or moved:release(w,id,dropping)
    else:w.broods.groups.erase(den)
    if replace:
        for a in nearby:
            if a.role!="young" and a.mode!="dead":
                w.join(a,true)
                a.hp=minf(a.hp,life)
                break
    patch(w,house)
    if w.ranges.status_days.get(den,-1)!=w.days:
        w.ranges.available_jobs[den]=w.ranges.scheduled(den,w.ranges.season)
    if moved and w.ranges.offer.get("id")==den:w.ranges.offer={}

func commit(w,id:String,design:Dictionary,title:String,where:Vector2,options,family={},proof={},restoring=false)->bool:
    if id not in SLOTS or not where.is_finite():return false
    if not restoring and not w.can_edit:return false
    var at=where.snapped(Vector2.ONE*.25)
    if not clear_site(w,at,den_id(id)):return false
    var g=Design.clean(design)
    if not g:return false
    var style=habits(options)
    var previous=places.has(id)
    g.foundation=id
    update_profile(w,id,title,g,at,style)
    inhabit(w,id,at,style,restoring)
    if not w.stock.assign(w,id,g,proof,restoring,family):return false
    if not restoring:
        w.record(("Changed " if previous else "Established ")+w.fauna[id].name+" at "+w.ranges.dens[den_id(id)].title,"nest")
        w.save()
        w.context()
    return true

func pack()->Dictionary:
    var result={}
    for id in SLOTS:
        if id not in places:continue
        var value=places[id]
        result[id]={"x":value.pos.x,"z":value.pos.y,"habits":value.style,"name":value.name}
    return result

func restore(w,properties,records):
    if not properties is Dictionary or not records is Dictionary:return
    for id in SLOTS:
        var record_=records.get(id)
        var value=properties.get(id)
        if not value is Dictionary or not record_ is Dictionary:continue
        if not record_.get("model") is Dictionary:continue
        var x=Design.number(value.get("x"),-1600.,1600.,INF)
        var z=Design.number(value.get("z"),-1792.,1408.,INF)
        if not is_finite(x) or not is_finite(z):continue
        var p=Vector2(x,z)
        if not clear_site(w,p):continue
        commit(w,id,record_.model,Design.label(value.get("name")),p,value.get("habits"),record_.get("family"),record_,true)


# Archives hold blueprints, never actors, live AI objects or shared resources.
# Resettling requires a fresh site and the normal right to edit. The source
# stays in this lineage until the builder actually commits to the move.
const RESERVE=6
var reserves=[]
var rewards=[]

func visited(p:Dictionary)->bool:
    # Each settled territory retains its first visit after its inhabitants
    # retire. Raising a yearling at home is a permanent purchase.
    return not p.visits.is_empty() or SLOTS.any(func(id):return id in rewards)

func honor(id:String,brood=false)->bool:
    if id not in SLOTS:return true
    var key=("kin_" if brood else "")+id
    if key in rewards:return false
    rewards.append(key)
    return true
var plates={}

func safe_archive(value)->Dictionary:
    if not value is Dictionary:return {}
    var design=Design.clean(value.get("model"))
    if not design:return {}
    var id=design.get("foundation","")
    if id not in SLOTS:id=SLOTS.front()
    var preview=value.get("preview","")
    if not preview is String or preview.length()>=145000 or not preview.begins_with("RIFF_"):preview=""
    var item={"name":Design.label(value.get("name")),"model":design,"preview":preview,
        "habits":habits(value.get("habits")),"family":Family.clean(id,value.get("family"))}
    var trace=preload("res://sound/call.gd").trace(value.get("recording"))
    if trace:item.recording=trace
    return item

func portrait(index:int)->Texture2D:
    if index in plates:return plates[index]
    var preview=reserves[index].preview
    if preview:
        var raw=Marshalls.base64_to_raw(preview.substr(5))
        var image=Image.new()
        if raw.size()>16 and raw.slice(8,12).get_string_from_ascii()=="WEBP" and image.load_webp_from_buffer(raw)==OK and image.get_width()<=768 and image.get_height()<=768:
            plates[index]=ImageTexture.create_from_image(image)
            return plates[index]
    return Wild.plate("plan0")

func recall(values):
    reserves.clear()
    plates.clear()
    if values is Array:
        for value in values.slice(0,RESERVE):
            var doc=safe_archive(value)
            if doc:reserves.append(doc)

func release_archive(index:int)->bool:
    if index<0 or index>=reserves.size():return false
    reserves.remove_at(index)
    plates.clear()
    return true

# A field sample belongs to this herd, not whoever next moves into the
# empty slot. Restore it only after the replacement herd has been placed.
func resettle(w,id:String,index:int):
    if not id in places or index<0 or index>=reserves.size():return false
    if reserves[index].has("recording"):
        w.p.voices[id]=reserves[index].recording.duplicate()
    return release_archive(index)

func transplant(w,id:String,p:Vector2,index:int)->Dictionary:
    if id in places or id not in SLOTS or index<0 or index>=reserves.size():return {}
    var doc=draft(w,id,p)
    var saved=reserves[index]
    doc.model=saved.model.duplicate(true)
    doc.model.foundation=id
    doc.name=saved.name
    doc.habits=saved.habits.duplicate()
    doc.samples=draws(id,doc.habits)
    doc.family=Family.clean(id,saved.family)
    return doc

func retire(w,id:String)->bool:
    if id not in places or not w.can_edit or reserves.size()>=RESERVE:return false
    var den=den_id(id)
    var home=w.ranges.dens[den]
    var stock=w.stock
    var copy=safe_archive({"name":w.fauna[id].name,"model":stock.appearance(id),
        "preview":stock.snapshots.get(id,""),"family":stock.families.get(id,{}),"habits":places[id].style})
    if not copy:return false
    if id in w.p.voices:
        copy.recording=w.p.voices[id].duplicate()
        w.p.voices.erase(id)
    if w.prowl.active:w.prowl.stop(true)
    reserves.push_front(copy)
    plates.clear()
    # The old body and name must survive slot reuse in the album.
    for study in w.p.studies.values():
        if study.subject==id:
            study.subject="former"
            if not study.has("caption"):study.caption=copy.name
    var removed={}
    for resident in w.animals:
        if resident.kind==id:removed[resident.id]=true
    var plants=[den+"berry0",den+"berry1"]
    if w.orders.plant.get("id") in plants:w.orders.cancel()
    w.orders.recovering.erase(id)
    for key in ["near","focus","selected","nearby"]:
        if w.get(key).get("id","") in plants:w.set(key,{})
    if w.destination.get("id") in removed or w.destination.get("id") in plants+[den]:w.cancel_route()
    if w.waypoint.get("pos")==home.pos:
        w.waypoint={}
        w.cancel_route()
    release(w,id,removed)
    for k in plants:
        var fruit=w.orchard.named(w.foods,k)
        if fruit:
            remember_berry(w,k,fruit.timer)
            w.foods.erase(fruit)
    w.broods.plants.clear()
    var r=w.ranges
    r.ids.erase(den)
    r.young_count-=home.young.size()
    # The request was paid against a territory for this day. Keep the
    # payment record even if the territory gets a new family before dusk.
    for dict in [r.dens,r.available_jobs,r.revealed]:dict.erase(den)
    if r.offer.get("id")==den:r.offer={}
    r.history.erase(den)
    if r.last_seen==den:r.last_seen=""
    if r.overnight==den:r.overnight=""
    if id in w.p.friendships and id not in w.p.past_bonds:w.p.past_bonds.append(id)
    if den not in w.p.past_requests and den in w.Journal.helped(w.p):w.p.past_requests.append(den)
    for key in ["friendships","rivals","cadences"]:w.p[key].erase(id)
    for key in ["visits","kin"]:w.p[key].erase(den)
    w.p.stories=w.p.stories.filter(func(k):return not k.begins_with(den+"_"))
    for key in ["introduced","drawings","thumbs","census","snapshots","face_images","faces","relatives","families"]:
        stock.get(key).erase(id)
    stock.versions[id]=stock.turn(id)+1
    w.fauna.erase(id)
    places.erase(id)
    w.record("Archived the "+copy.name+" herd","nest")
    w.refresh_stats()
    w.refresh_goals()
    w.save()
    w.context()
    return true
