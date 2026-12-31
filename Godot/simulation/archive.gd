extends RefCounted
const Design=preload("res://simulation/designs.gd")
const Studies=preload("res://simulation/studies.gd")
const Store=preload("res://simulation/parts.gd")
const Field=preload("res://simulation/field_memory.gd")
const World=preload("res://simulation/simulation.gd")
const PATH="lineage-"
const FORMAT="bloomwild"
const GAME_VERSION=2
const SLOTS=3
# At most three full, painted forms for each established and newly
# settled species, six retired herds, the founder and six chapter prints.
# Apply the same bound when creating, loading and importing a lineage.
const MAX_BYTES=96*1024*1024

static func number(n,minimum,maximum,default_value):
    return Design.number(n,minimum,maximum,default_value)

static func pack(g:World)->Dictionary:
    var u=g.player.duplicate(true)
    u.x=g.player.pos.x
    u.z=g.player.pos.y
    u.erase("pos")
    # Worked out again from the animals this lineage knows.
    u.erase("taught")
    var data={"format":FORMAT,"survey":int(Wild.SPAN),"version":GAME_VERSION,"date":int(Time.get_unix_time_from_system()*1000),
        "day":g.day,"dayIndex":g.days,"time":g.clock,"player":u,"progress":g.p,"pack":[],"recharge":g.cooldown.call,
        "cooldown":[],"deaths":[],"hunts":[],"history":g.p.records,"waypoint":null,"style":"native",
        "visits_today":g.ranges.status_days,"wanderers":[],"guiding":g.guiding,"yaw":g.camera_yaw,"pitch":g.camera_pitch,"zoom":g.camera_zoom}
    if g.p.finished and g.p.tracked_goal>=0 and g.p.tracked_goal<g.journal.size():
        var task=g.journal[g.p.tracked_goal]
        data.island_task="mastery" if task.kind=="time" and g.p.tracked_goal==g.Journal.OBJECTIVES[6].size() else task.kind
    var memories=g.memories.pack()
    if memories:data.memories=memories
    if g.epic.found:data.epic=g.epic.pack()
    if g.tailwind.active:data.homeward=g.tailwind.save_state(g)
    if g.replay_tide.available() or not g.replay_tide.enabled:data.replay=g.replay_tide.pack()
    if g.stock.drawings or g.stock.families:data.stock=g.stock.pack()
    if g.colony.places:data.colonies=g.colony.pack()
    if g.colony.reserves:data.reserve=g.colony.reserves
    if g.colony.rewards:data.tending=g.colony.rewards
    data.recovery=g.cooldown.technique
    data.finds=g.ranges.tracks.save(g.p.elapsed)
    data.pack_state=g.orders.snapshot(g)
    if g.outing.active:data.outing=g.outing.pack()
    if g.offering.site:data.offering=g.offering.site
    var field=Field.pack(g)
    if field:data.field=field
    if g.ranges.passage.settlers:data.settlers=g.ranges.passage.settlers.duplicate()
    var herds=g.ranges.migration.snapshot(g.ranges)
    if herds:data.herds=herds
    var invitations=g.ranges.passage.invitations(g)
    if invitations:data.crossings=invitations
    var overnight=g.ranges.overnight
    if overnight and overnight in g.ranges.available_jobs:
        data.overnight={"id":overnight,"type":g.ranges.available_jobs[overnight]}
    if g.ranges.history or g.ranges.offer:
        data.invitations={"recent":g.ranges.history.duplicate(),"wait":g.ranges.next}
        if g.ranges.offer:
            data.invitations.id=g.ranges.offer.id
            data.invitations.time=g.ranges.offer.time
            data.invitations.kind=g.ranges.available_jobs.get(g.ranges.offer.id,"")
    for a in g.party:data.pack.append(a.kind)
    for key in g.colony.regrowing:
        var wait=g.colony.berry_wait(g,key)
        if wait>0.:data.cooldown.append([key,wait])
    for f in g.foods:
        if f.has("source"):continue
        if f.timer>0. and f.timer<200.:data.cooldown.append([f.id,f.timer])
        if f.temporary and f.timer<=0. and data.hunts.size()<18:data.hunts.append([f.pos.x,f.pos.y,f.size,f.life])
    for a in g.animals:
        if a.mode=="dead" and not a.ally and not a.boss and not a.role=="raider":data.deaths.append([a.id,a.timer])
        if a.role in ["giant","rogue"] and not a.ally:
            data.wanderers.append([a.id,a.pos.x,a.pos.y,a.route_index,a.hp,a.yaw])
    if g.waypoint:
        data.waypoint={"x":g.waypoint.pos.x,"z":g.waypoint.pos.y}
        var target=g.tracked_animal(g.waypoint.get("actor_id"))
        if target:
            data.waypoint.actor_id=target.id
            data.waypoint.kind=target.kind
            data.waypoint.icon=g.waypoint.icon
    return data

static func pick(value,allowed:Array)->Array:
    var result=[]
    if not value is Array:return result
    for it in value.slice(0,512):
        if it is String and it in allowed and it not in result:result.append(it)
    return result

static func valid(raw)->bool:
    return raw is Dictionary and raw.get("format")==FORMAT and raw.get("version") in [1,1.,2,2.] and raw.get("progress") is Dictionary and raw.get("player") is Dictionary and raw.player.get("model") is Dictionary and raw.player.model.get("form") is Dictionary

static func unpack(raw)->World:
    if not valid(raw):return null
    var game=World.new()
    var data=raw.player
    var progress=raw.progress
    var u=game.player
    var p=game.p
    u.model=Design.clean(data.model)
    if u.model.is_empty():return null
    u.name=Design.label(data.get("name"))
    for key in pick(data.get("owned"),Wild.book.parts.keys())+Store.loadout(u.model,Wild.book.slots):
        if not key in u.owned:u.owned.append(key)
    var small=raw.get("survey",400.)==400.
    var where=Vector2(number(data.get("x"),-1520.,1520.,0.),number(data.get("z"),-1712.,1328.,0.))
    if small:where=Wild.Continent.previous(where)
    if where.distance_to(World.CENTER)>Wild.LIMIT+.1:where=Vector2.ZERO
    game.settle(Wild.resolve(where,.478,Wild.floor_at(where)+.14))
    u.yaw=number(data.get("yaw"),-TAU,TAU,1.124)
    u.stamina=number(data.get("stamina"),0,100,100)
    u.food=number(data.get("food"),0,100,78)
    u.dna=int(number(data.get("dna"),0,10000000,0))
    u.fruits=int(number(data.get("fruits"),0,9,0))
    p.stage=int(number(progress.get("stage"),0,6,0))
    p.level=mini(6,p.stage+1)
    game.memories.read(raw.get("memories"),p.stage)
    p.coldlight=progress.get("coldlight") is bool and progress.coldlight
    p.bells=pick(progress.get("bells"),game.tidebells.SONGS.keys())
    p.canopies=pick(progress.get("canopies"),game.wind.canopy.sites.keys())
    p.reefs=pick(progress.get("reefs"),game.dive.SITES.keys())
    if progress.get("reef_young") is Dictionary:
        for id in game.dive.SITES:
            if id in p.reefs:continue
            var old=progress.reef_young.get(id)
            var count=game.dive.SITES[id][2].size()
            if not (old is int or old is float) or not is_finite(old) or old<1. or old>=(1<<count)-1 or int(old)!=old:continue
            p.reef_young[id]=int(old)
    p.shells=pick(progress.get("shells"),game.nacre.SITES.keys())
    p.finished=p.stage==6
    p.instincts=game.Instincts.sanitize(progress.get("instincts"),p.level)
    p.saved_day=int(number(progress.get("saved_day"),0,999999,0))
    game.cooldown.technique=number(raw.get("recovery"),0.,12.,0.)
    game.cooldown.call=number(raw.get("recharge"),0.,32.,0.)
    game.colony.restore(game,raw.get("colonies"),raw.get("stock"))
    # Only a species and the acoustics of its first observed call survive.
    # There are no actor IDs, filenames, decoded audio or active actions here.
    p.voice_prizes=pick(progress.get("voice_prizes"),game.colony.SLOTS)
    var heard=progress.get("voices")
    if heard is Dictionary:
        for kind in game.fauna:
            if not heard.has(kind):continue
            var cleaned=game.Calls.trace(heard[kind])
            if cleaned:
                p.voices[kind]=cleaned
                # Earlier saves have no separate list of credited territories.
                if not progress.has("voice_prizes") and kind in game.colony.SLOTS:p.voice_prizes.append(kind)
    game.colony.recall(raw.get("reserve"))
    game.colony.rewards=pick(raw.get("tending"),game.colony.SLOTS+game.colony.SLOTS.map(func(h):return "kin_"+h))
    p.cairn_cover=progress.get("cairn_cover") is bool and progress.cairn_cover
    p.seen=pick(progress.get("seen"),Wild.book.species)
    p.wake=progress.get("wake") is bool and progress.wake
    for k in ["friendships","rivals"]:p[k]=pick(progress.get(k),game.fauna.keys())
    p.cadences=pick(progress.get("cadences"),game.fauna.keys()+["grove"])
    game.epic.restore(raw.get("epic"))
    p.colossus=2 if game.epic.settled else int(game.epic.known)
    if p.level>=game.Moves.LEVEL:
        p.practiced=pick(progress.get("practiced"),game.Moves.INDEX.keys())
    p.blooms=pick(progress.get("blooms"),Wild.book.sites.keys())
    game.orders.restore_guardians(game)
    game.stock.restore(game,raw.get("stock"))
    p.zones=pick(progress.get("zones"),Wild.regions)
    p.visits=pick(progress.get("visits"),game.ranges.ids)
    p.kin=pick(progress.get("kin"),game.ranges.ids)
    # Older completed lineages already have all three yearlings.
    var available=2 if p.level>=3 and game.colony.visited(p) else 1 if p.level>=2 else 0
    p.nursery=2 if p.finished else int(number(progress.get("nursery"),0,available,0))
    var stories=[]
    for id in game.ranges.ids:
        for type in game.Ranges.INCIDENTS:
            if type!="passage" or id in game.ranges.passage.TRAILS:stories.append(id+"_"+type)
    p.stories=pick(progress.get("stories"),stories)
    # Older files can prove active friendships and stories only. Duets
    # and repeat requests are not evidence of additional unique families.
    p.past_bonds=pick(progress.get("past_bonds"),game.colony.SLOTS)
    p.past_requests=pick(progress.get("past_requests"),game.colony.SLOTS.map(func(id):return game.colony.den_id(id)))
    p.travelTime=number(progress.get("travelTime"),0,1000000000,0)
    if p.level>=2:
        for id in pick(progress.get("shelters"),game.ranges.ids):
            if game.Shelters.permanent(game,id) and game.Shelters.trusted(p,id):p.shelters.append(id)
    game.ranges.passage.restore(game,raw.get("settlers"))
    p.studies=Studies.sanitize(progress.get("studies"),game.stock.introduced)
    p.moments=Studies.sanitize(progress.get("moments"),{},true)
    p.trophies=pick(progress.get("trophies"),game.Ranges.TITANS.keys())
    for key in ["eaten","met","defeated","friends","earned","mutations","rescued","catches","songBest","songs","nightHunts","events"]:
        p[key]=int(number(progress.get(key),0,10000000,0))
    p.feuds=int(number(progress.get("feuds"),0,1000000,0))
    p.nemesis=game.Nemesis.restore(progress.get("nemesis"),game)
    p.skills=game.Skills.sanitize(progress.get("skills"),p)
    # A lineage from before the walkthrough gets it only near the beginning.
    p.lesson=int(number(progress.get("lesson",0 if p.stage<2 else -1),-1,32,-1))
    for key in ["distance","bestTime","elapsed","glided","longestGlide"]:p[key]=number(progress.get(key),0,1000000000,0)
    var fishing=progress.get("shoal_rest")
    if fishing is Dictionary:
        for i in Wild.Continent.SCHOOL_COUNT:
            var expiry=number(fishing.get(str(i)),0.,p.elapsed+42.,0.)
            if expiry>p.elapsed and (not small or i<2):p.shoal_rest[str(i)]=expiry
    game.replay_tide.restore(game,raw.get("replay"))
    if p.stage>=5 and "star" in p.blooms:p.windBest=int(number(progress.get("windBest"),.0,9.,.0))
    var mastered=progress.get("tideMastered")
    p.tideMastered=mastered is bool and mastered and p.finished and game.Journal.mastery_time(p.bestTime)
    game.outing.load_lessons(game,progress.get("lessons"))
    var food_by_id={}
    var fossils=[]
    for f in game.foods:
        food_by_id[f.id]=f
        if f.type=="fossil":fossils.append(f.id)
    p.fossils=pick(progress.get("fossils"),fossils)
    for id in p.fossils:food_by_id[id].timer=INF
    if raw.get("cooldown") is Array:
        for row in raw.cooldown.slice(0,512):
            if not row is Array or row.size()<2 or not row[0] is String:continue
            if row[0] in food_by_id:
                var food=food_by_id[row[0]]
                if food.type!="fossil":
                    food.timer=number(row[1],0.,90.,0.)
                    game.orchard.regrow(food)
            else:game.colony.remember_berry(game,row[0],number(row[1],.0,65.,.0))
    if raw.get("deaths") is Array:
        for row in raw.deaths.slice(0,128):
            if row is Array and row.size()>1 and row[0] is String and row[0] in game.actors:
                var a=game.actors[row[0]]
                a.mode="dead"
                a.timer=number(row[1],.1,90.,.1)
                a.dead_time=4.
    if raw.get("hunts") is Array:
        for row in raw.hunts.slice(0,18):
            if not row is Array or row.size()<4:continue
            var pt=Vector2(number(row[0],-1520.,1520.,0),number(row[1],-1712.,1328.,0))
            if small:pt=Wild.Continent.previous(pt)
            game.meat_at({"pos":pt,"size":number(row[2],.6,1.54,1.),"yaw":.09})
            game.foods.back().life=number(row[3],1,74,14)
    game.day=number(raw.get("day"),0.,1.,.372)
    game.days=int(number(raw.get("dayIndex"),1,999999,1))
    if p.nursery==2:p.gatherDay=int(number(progress.get("gatherDay"),0,game.days,0))
    game.clock=number(raw.get("time"),0.,1e9,0.)
    var today=raw.get("visits_today",{})
    if today is Dictionary:
        # A retired territory can still have paid today's nest request.
        for id in game.ranges.ids+game.colony.SLOTS.map(func(slot):return game.colony.den_id(slot)):
            if today.get(id)==game.days:game.ranges.status_days[id]=game.days
    game.ranges.tracks.restore(game,raw.get("finds"))
    game.ranges.season=game.days-1
    game.ranges.init_offers(game)
    game.ranges.passage.resume(game,raw.get("crossings"))
    var retry=raw.get("overnight")
    if retry is Dictionary:game.ranges.resume_request(game,retry.get("id"),retry.get("type"))
    var calls=raw.get("invitations")
    if calls is Dictionary and p.stage>=1:
        var r=game.ranges
        r.history=pick(calls.get("recent"),r.ids).slice(0,4)
        if r.history:r.last_seen=r.history.back()
        r.next=number(calls.get("wait"),0.,40.,r.next)
        var den_id=calls.get("id")
        if den_id is String and den_id in r.available_jobs and calls.get("kind")==r.available_jobs[den_id]:
            var life=number(calls.get("time"),.0,26.,.0)
            if life>0.:r.resume_offer(game,den_id,life)
    game.ranges.migrate_time=p.elapsed+p.travelTime
    if not small:game.ranges.migration.restore(game,raw.get("herds"))
    game.ranges.position_flocks(game,.0,true)
    if raw.get("wanderers") is Array:
        for entry in raw.wanderers.slice(0,4):
            if not entry is Array or entry.size()<6 or not entry[0] is String:continue
            var a=game.actors.get(entry[0],{})
            if a.get("role") not in ["giant","rogue"]:continue
            var q=Vector2(number(entry[1],-1520.,1520.,a.home.x),number(entry[2],-1712.,1328.,a.home.y))
            if small:q=Wild.Continent.previous(q)
            var info=game.fauna[a.kind]
            a.pos=Wild.resolve(q,.47*a.size,Wild.floor_at(q))
            a.y=Wild.floor_at(a.pos)
            a.ground=a.y
            a.home=a.pos
            a.route_index=int(number(entry[3],0,info.route.size()-1,1))
            a.goal=game.ranges.point(info.route[a.route_index])
            a.hp=number(entry[4],1,info.health,info.health)
            a.yaw=number(entry[5],-TAU,TAU,a.yaw)
    var field=raw.get("field") if not small and not raw.has("homeward") else null
    Field.restore_neighbors(game,field)
    game.camera_yaw=wrapf(number(raw.get("yaw"),-TAU*64.,TAU*64.,.0),-PI,PI)
    game.camera_pitch=number(raw.get("pitch"),-.314,1.26,.0)
    game.camera_zoom=number(raw.get("zoom"),.38,3.5,1.)
    game.guiding=raw.get("guiding",true)!=false
    var trail=progress.get("records",[])
    if trail is Array:
        for r in trail.slice(0,24):
            if not r is Dictionary:continue
            if not r.get("label") is String or not r.get("icon") is String:continue
            if r.icon.length()>24 or not r.icon.is_valid_identifier():continue
            p.records.append({"label":r.label.left(64),"day":int(number(r.get("day"),1,99999,1)),"icon":r.icon,"habitat":r.habitat if r.get("habitat") in Wild.regions else "meadow"})
    for j in p.stage:p.history.append(Wild.book.chapters[j].title)
    for ally in pick(raw.get("pack"),p.friendships).slice(0,game.pack_limit):game.orders.recruit(game,ally,raw.get("pack_state"))
    game.orders.restore(game,raw.get("pack_state"))
    if raw.get("waypoint") is Dictionary:
        var place=raw.waypoint
        var a=game.tracked_animal(place.get("actor_id"))
        if a and place.get("kind") is String and place.kind==a.kind:
            # Derive labels and icons from the loaded animal, never from
            # arbitrary save text. Restore the pin without starting a walk.
            var icon=place.icon if place.get("icon") is String else "paw"
            var camera=icon=="camera"
            var claw=icon=="claw" and (a.role=="rogue" or game.Nemesis.same(game,a))
            var title="Unseen "+a.role if a.role in ["giant","rogue"] else "Wild creature"
            if camera or a.kind in p.seen:title=game.fauna[a.kind].name
            if claw and game.Nemesis.same(game,a):title=game.Nemesis.title(p)
            if icon=="voice":
                if game.Locations.voice_needed(game,a.kind):
                    game.mark_location(a.pos,title,"voice",World.GOLD)
                    game.waypoint.actor_id=a.id
            else:
                game.mark_location(a.pos,title,"camera" if camera else "claw" if claw else "paw",
                    Color("a5dec3") if camera else World.RED if claw else World.SAGE)
                game.waypoint.actor_id=a.id
        else:
            var marker=Vector2(number(place.get("x"),-1520.,1520.,0.),number(place.get("z"),-1712.,1328.,0.))
            game.mark_location(Wild.Continent.previous(marker) if small else marker)
    game.refresh_stats()
    u.health=number(data.get("health"),1.,game.health_max,game.health_max)
    Field.restore_body(game,field,where)
    game.Journal.restore(p,progress,u.owned,game.fossil_count)
    var direct=progress.get("suggested_trial")
    if direct is String and p.stage==3 and direct in ["grove","tide","ember"]:p.suggested_trial=direct
    var tracked=progress.get("tracked_goal")
    if (tracked is int or tracked is float) and is_finite(tracked) and tracked>=0 and tracked<=32. and tracked==floorf(tracked):
        p.tracked_goal=int(tracked)
        # Tide mastery used to follow the fourteen island tasks and
        # Tide Run. Shells came next, then field calls and night swimming.
        # A stable key keeps the older numeric indices unambiguous.
        if p.stage==6:
            var prior_mastery=16 if progress.has("shells") else 15
            var key=raw.get("island_task","")
            var tasks=game.Journal.OBJECTIVES[6]
            if not progress.has("voices"):
                if p.tracked_goal==prior_mastery:p.tracked_goal=tasks.size()
                elif p.tracked_goal>prior_mastery:p.tracked_goal=-1
            elif key is String and key:
                p.tracked_goal=tasks.size() if key=="mastery" else -1
                for i in tasks.size():
                    if tasks[i][0]==key:p.tracked_goal=i;break
    u.taught=game.Parts.lessons(p)
    p.feats=pick(progress.get("feats"),game.Feats.INDEX.keys())
    if not progress.has("feats"):game.Feats.step(game,true)
    game.refresh_goals()
    # A legacy rank-three save can already satisfy the new family route.
    # Pay the rank and show its banner only when play resumes, never while
    # inspecting the slot, loading the title preview or importing a file.
    game.pending_promotion=p.stage==2 and not game.Journal.current(game.journal)
    if p.tracked_goal>=0:game.targeted=game.guide.site
    game.context()
    game.events.clear()
    game.save_pending=false
    game.started=false
    if raw.has("homeward"):game.tailwind.resume(game,raw.homeward)
    if raw.has("outing"):game.outing.resume(game,raw.outing)
    if game.offering.allowed(game,raw.get("offering")):game.offering.site=raw.offering
    return game

static func filename(slot:int)->String:
    return Wild.save_dir+PATH+str(clampi(slot,1,SLOTS))+".json"

static func active()->int:
    return clampi(int(number(Design.read_json(Wild.save_dir+"last.json"),1.,float(SLOTS),1.)),1,SLOTS)

static func select(slot:int):
    Design.write_json(Wild.save_dir+"last.json",clampi(slot,1,SLOTS))

static func save(g:World,slot:int)->bool:
    if g.down:return false
    var ok=commit(filename(slot),pack(g))
    if ok:g.save_pending=false;g.save_clock=.0
    return ok

# Only detached dictionaries and an immutable path may reach this worker.
# A malformed or truncated primary must never replace a healthy backup.
static func commit(path:String,record:Dictionary,limit=MAX_BYTES)->bool:
    if not valid(record):return false
    var payload=JSON.stringify(record,"",false).to_utf8_buffer()
    if payload.size()>limit:return false
    var prior=FileAccess.open(path,FileAccess.READ) if FileAccess.file_exists(path) else null
    if prior:
        if prior.get_length()<=MAX_BYTES:
            var original=prior.get_buffer(prior.get_length())
            var parsed=JSON.new()
            if original.size()==prior.get_length() and parsed.parse(original.get_string_from_utf8())==OK and valid(parsed.data):
                if not Design.write_bytes(path+".backup",original):return false
        prior.close()
    elif FileAccess.file_exists(path):return false
    return Design.write_bytes(path,payload)

static func resume(slot:int,previous=false)->World:
    var path=filename(slot)
    if previous:return unpack(Design.read_json(path+".backup",MAX_BYTES))
    var next=unpack(Design.read_json(path,MAX_BYTES))
    if not next:
        next=unpack(Design.read_json(path+".backup",MAX_BYTES))
        if next:next.toast("Recovered the last working save","save")
    return next

static func overview(slot:int)->Dictionary:
    var raw=Design.read_json(filename(slot),MAX_BYTES)
    if not valid(raw):raw=Design.read_json(filename(slot)+".backup",MAX_BYTES)
    if not valid(raw):return {}
    return {"name":Design.label(raw.player.get("name")),"stage":int(number(raw.progress.get("stage"),0,6,0)),
        "model":Design.clean(raw.player.model),"day":int(number(raw.get("dayIndex"),1,99999,1)),
        "dna":int(number(raw.player.get("dna"),0,10000000,0)),"minutes":int(number(raw.progress.get("elapsed"),0,1e9,0)/60.)}

