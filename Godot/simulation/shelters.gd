extends RefCounted
# Trust is earned locally. A shelter belongs to a permanent nest, never
# a herd slot whose family can be replaced in the editor.
const HOME="nest"
const Trails=preload("res://simulation/passage.gd")
const COST=35
const RADIUS=4.5
const DAY_LENGTH=780.
const PACE=5.4

static func permanent(w,id:String)->bool:
    return id.begins_with("den") and id in w.ranges.dens and not w.ranges.dens[id].get("planted",false)

static func trusted(p:Dictionary,id:String)->bool:
    if id not in p.visits:return false
    if id in p.kin:return true
    # A resettled family vouches for you at both ends of its journey.
    for origin in Trails.TRAILS:
        if Trails.TRAILS[origin][0]==id and origin+"_passage" in p.stories:return true
    return p.stories.any(func(s):return s.get_slice("_",0)==id)

static func point(w,id:String)->Dictionary:
    return w.nest if id==HOME else w.ranges.dens[id]

# Rescue can only be entrusted to a family with a built shelter. Offer
# the nearest such family when it shortens the walk back to the discovery.
static func refuge(w,origin:Vector2)->String:
    var closest=""
    var best=w.nest.pos.distance_squared_to(origin)
    for id in w.p.shelters:
        if not permanent(w,id):continue
        var d=w.ranges.dens[id].pos.distance_squared_to(origin)
        if d<best:
            best=d
            closest=id
    return closest

static func nearby(w)->String:
    if w.player.pos.distance_squared_to(w.nest.pos)<=RADIUS*RADIUS:return HOME
    for id in w.p.shelters:
        if permanent(w,id) and w.player.pos.distance_squared_to(w.ranges.dens[id].pos)<=RADIUS*RADIUS:return id
    return ""

static func wait_reason(w)->String:
    if not w.can_edit or w.shocks or w.b.stun>0.:return "Reach safety first"
    if w.b.jump>.02 or w.b.glide or w.b.swim:return "Stand on dry ground"
    if w.orders.runner:return "Wait for your forager"
    if w.command=="track" or w.destination.get("tag")=="animal":return "Stop following the animal"
    if w.special.action or w.special.projectile or w.special.partner:return "Finish your move"
    if w.b.bite>0. or w.b.dash>0.:return "Come to a stop"
    for a in w.animals:
        if a.ally or a.mode=="dead" or a.pos.distance_squared_to(w.player.pos)>25.*25.:continue
        if a.aggro>0. or a.prey=="player":return "Lose your pursuer"
    return ""

static func offer(w,id:String)->Dictionary:
    if not permanent(w,id):return {}
    var den=w.ranges.dens[id]
    var linked=id in w.p.shelters
    var reason=""
    if linked:reason="Shelter ready"
    elif w.rank<2:reason="Reach level 2"
    elif id not in w.p.visits:reason="Visit this nest"
    elif not trusted(w.p,id):reason="Feed the brood or help the nest"
    elif w.player.pos.distance_squared_to(den.pos)>RADIUS*RADIUS:reason="Return to this nest"
    elif w.player.dna<COST:reason="Need %d more DNA"%(COST-w.player.dna)
    else:reason=wait_reason(w)
    return {"id":id,"title":den.title,"price":COST,"linked":linked,"ready":reason.is_empty(),"reason":reason}

static func unlock(w,id:String)->bool:
    var choice=offer(w,id)
    if not choice or not choice.ready:return false
    w.player.dna-=COST
    w.p.shelters.append(id)
    w.ring(w.ranges.dens[id].pos,w.GOLD,3.71,.84)
    w.sound("welcome",1.09)
    w.record("Made a shelter at "+choice.title,"nest")
    w.toast(choice.title+"   ·   Travel from the map   [M]","nest")
    w.refresh_goals()
    w.save()
    return true

static func itinerary(w,id:String)->Dictionary:
    if id!=HOME and (id not in w.p.shelters or not permanent(w,id)):return {}
    var destination=point(w,id)
    var title=destination.get("title","Home nest")
    var start=nearby(w)
    var from=point(w,start) if start else {}
    var origin=from.get("title","Home nest") if start else ""
    var distance=roundi((from.pos if from else w.player.pos).distance_to(destination.pos))
    var minutes=ceili(distance/PACE*1440./DAY_LENGTH)
    var eta=floori(w.day*1440.)+minutes
    var arrival="Day %d  ·  %02d:%02d"%[w.days+int(eta/1440),int(eta/60)%24,eta%60]
    var duration="%dh %02dm"%[int(minutes/60),minutes%60] if minutes>=60 else "%d min"%minutes
    var reason=""
    if not start:reason="Leave from home or a shelter"
    elif id==start:reason="Already here"
    else:reason=wait_reason(w)
    return {"id":id,"title":title,"origin":origin,"start":start,"ready":reason.is_empty(),"reason":reason,
        "distance":distance,"seconds":minutes*DAY_LENGTH/1440.,"duration":duration,"arrival":arrival}

static func entrance(w,den:Dictionary)->Vector2:
    if den.id==HOME:return den.pos
    var best=den.pos
    var score=-INF
    # Keep the clutch and the family's sleeping places clear. Try the
    # opening before the sides, then fall back to a guaranteed dry centre.
    for k in 14:
        var yaw=den.angle+PI*float((k+1)>>1)/7.*(-1. if k%2 else 1.)
        var aim=den.pos+Wild.dir(yaw)*2.59
        var at=Wild.resolve(aim,.72,Wild.floor_at(aim)+.12)
        var gap=absf(den.pos.distance_to(at)-2.59)
        if gap>.44 or Wild.soil(at)<=.07:continue
        var slope=absf(Wild.floor_at(at)-Wild.floor_at(den.pos))
        var clearance=2.
        for uid in den.adults+den.young:
            var a=w.actors[uid]
            if not a.ally and w.live(a):clearance=minf(clearance,at.distance_to(a.pos)-a.size*.43)
        var rating=clearance-.28*slope-.03*k-gap
        if rating>score:
            score=rating
            best=at
    return best

static func passage_of_time(w,seconds:float):
    # Travel and rest advance the island clock but never inflates hours played,
    # distance walked, an active glide record, DNA or health.
    w.p.travelTime+=seconds
    w.clock+=seconds
    w.day+=seconds/DAY_LENGTH
    if w.day>=1.:
        w.day-=1.
        w.days+=1
        w.ranges.new_day(w)
    w.epic.cooling=maxf(.0,w.epic.cooling-seconds)
    w.orders.ready=maxf(.0,w.orders.ready-seconds)
    for k in w.cooldown:w.cooldown[k]=maxf(.0,w.cooldown[k]-seconds)
    for k in w.p.shoal_rest.keys():
        w.p.shoal_rest[k]-=seconds
        if w.p.shoal_rest[k]<=w.p.elapsed:w.p.shoal_rest.erase(k)
    var tracks=w.ranges.tracks
    for k in tracks.ready:tracks.ready[k]-=seconds
    for f in tracks.finds.values():f.expires-=seconds
    for den in w.ranges.dens.values():den.born=maxf(.0,den.born-seconds)
    for a in w.animals:
        if a.mode=="dead":a.timer=maxf(.02,a.timer-seconds)
        elif not a.ally and a.tame>0.:a.tame=maxf(.0,a.tame-seconds)
    w.orchard.step(w.foods,seconds)
    for f in w.ranges.flocks:f.flee_time=.0
    w.ranges.stampede=.0
    w.ranges.surge={}
    w.ranges.comet={}
    w.ranges.position_flocks(w,seconds,true)
    tracks.update(w)

# The home clearing includes the hatch point, a little beyond the
# departure circle. Linked shelters keep the usual travel radius.
const HOME_CLEARING=6.5
const WAKE={"dawn":6*60+10,"night":19*60}

static func rest_site(w)->String:
    if w.player.pos.distance_squared_to(w.nest.pos)<=HOME_CLEARING*HOME_CLEARING:return HOME
    return nearby(w)

static func rest_reason(w)->String:
    if not rest_site(w):return "Return home or visit a shelter"
    if w.ranges.job:return "Finish the nest encounter first"
    if w.trial:return "Finish the trial first"
    if w.tailwind.active:return "Land before resting"
    if w.duet:return "Finish your duet first"
    if w.nacre.active or w.nacre.collecting>0.:return "Finish at the shell garden"
    if w.coldlight.guest:return "Finish the Veilray encounter"
    if w.preview_scale>0. or w.down or w.player.health<=.0:return "Reach safety first"
    if w.epic.present or w.battle>0. or w.b.hurt>0.:return "Escape danger before resting"
    if w.b.jump>.001 or w.b.vy!=.0:return "Stand on dry ground"
    if w.b.bite_queue>0.:return "Finish your move"
    return wait_reason(w)

static func wake_time(w,when:String)->Dictionary:
    if when not in WAKE:return {}
    var target=WAKE[when]
    var current=floori(w.day*1440.+1e-7)
    var tomorrow=target<current
    var minutes=target-current+(1440 if tomorrow else 0)
    return {"time":target,"day":w.days+int(tomorrow),"minutes":minutes}

static func rest_until(w,when:String)->bool:
    # Read the clock and threat state again at confirmation. Waking in
    # the current minute is a no-op, never an accidental 24-hour wait.
    var wake=wake_time(w,when)
    if not wake or wake.minutes==0 or rest_reason(w):return false
    # A tiny offset into the minute avoids rounding 06:10 down to
    # 06:09 in both the live clock and the restored JSON.
    var target=wake.time/1440.+1e-9
    var seconds=(target+(wake.day-w.days)-w.day)*DAY_LENGTH
    if seconds<=.0 or seconds>=DAY_LENGTH:return false
    var claimed=w.p.gatherDay==w.days
    w.outing.reset()
    w.cancel_route()
    w.clear_input()
    w.contact_call.clear()
    w.greeting.end()
    w.selected={}
    w.focus={}
    w.encounter_time=.0
    w.scanned=.0
    w.ranges.offer={}
    w.ranges.pulse=.0
    passage_of_time(w,seconds)
    w.day=target
    # An unclaimed gift remains available. The next fruit still needs
    # a normal day change, even after resting across several midnights.
    if claimed:w.p.gatherDay=w.days
    for key in w.DECAY:w.b[key]=maxf(.0,w.b[key]-seconds)
    w.b.erase("vocal")
    w.b.wet=maxf(.0,w.b.wet-seconds*.143)
    w.player.stamina=100.
    w.b.exhausted=.0
    w.b.rest=.9
    w.b.moving=.0
    w.b.run=.0
    w.b.speed=.0
    w.b.sprint=false
    w.started=true
    w.context()
    w.sound("rest")
    var arrival="Day %d   ·   %02d:%02d"%[w.days,int(wake.time/60),wake.time%60]
    w.toast(("Sunrise   ·   " if when=="dawn" else "Nightfall   ·   ")+arrival,"sun" if when=="dawn" else "moon")
    w.save()
    return true

static func journey(w,id:String)->bool:
    var trip=itinerary(w,id)
    if not trip or not trip.ready:return false
    var den=point(w,id)
    var at=entrance(w,den)
    if w.epic.present:w.epic.withdraw(w)
    w.cancel_route()
    w.targeted=""
    w.waypoint={}
    w.focus={}
    w.selected={}
    w.encounter_time=.0
    w.scanned=.0
    w.near={}
    w.ranges.offer={}
    w.ranges.pulse=.0
    w.ranges.nearest_den=den if id!=HOME else {}
    w.settle(at)
    w.player.yaw=Wild.aim(den.pos-at) if at!=den.pos else 2.641
    w.orders.reset()
    w.b.safe=6.
    w.b.immunity=3.
    for key in ["bite_queue","hurt","rest","bite","sing","eat","gust","riposte","exhausted","poise","breathe"]:w.b[key]=.0
    w.player.stamina=100.
    if w.p.finished and w.p.shelters.size()>=5:
        w.heal(w.health_max)
        w.player.food=100.
    w.started=true
    passage_of_time(w,trip.seconds)
    for i in w.party.size():w.orders.regroup(w,w.party[i],i)
    w.sound("welcome")
    w.emit("recenter")
    w.toast(trip.title+"   ·   "+trip.arrival,"nest")
    w.record("Reached "+trip.title,"nest")
    w.context()
    w.refresh_goals()
    w.save()
    return true

