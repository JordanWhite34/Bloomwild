extends Node
# Reproduce the active file and its backup through the same Archive API
# as the Lineages menu. All writes stay in a private temporary directory.
const World=preload("res://simulation/simulation.gd")
const Archive=preload("res://simulation/archive.gd")
const Design=preload("res://simulation/designs.gd")
const Founder=preload("res://simulation/founders.gd")
const DT=1./30.
var checks=0
var failures=0

func check(ok:bool,what:String):
    checks+=1
    if ok:return
    failures+=1
    push_error("Continuity "+what)

func snapshot(w:World)->Dictionary:
    return JSON.parse_string(JSON.stringify(Archive.pack(w),"",false))

func resume(w:World)->World:
    return Archive.unpack(snapshot(w))

func field()->World:
    var w=World.new()
    w.p.stage=6
    w.p.level=6
    w.p.finished=true
    w.p.nursery=2
    w.p.seen=Wild.book.species.duplicate()
    w.p.zones=Wild.regions.duplicate()
    w.p.blooms=w.sites.keys()
    w.p.instincts[4]="alpha"
    w.refresh_stats()
    w.refresh_goals()
    w.started=true
    return w

func befriend(w:World,a:Dictionary):
    w.p.friendships.append(a.kind)
    w.join(a,true)
    check(a.ally and w.has(a.kind),"join "+a.id)

func same_pack(w:World,a:World):
    check(a.party.size()==w.party.size(),"pack size")
    for index in mini(w.party.size(),a.party.size()):
        var before=w.party[index]
        var after=a.party[index]
        check(before.kind==after.kind and before.id==after.id,"same individual "+before.id)
        check(after.ally and not after.boss and after.mode!="dead" and after.id in a.actors,"same active member "+before.id)
        check(before.seed==after.seed and before.build==after.build,"same family variant "+before.id)
        check(is_equal_approx(before.size,after.size) and is_equal_approx(before.hp,after.hp),"height and health "+before.id)
        check(w.stock.animal(before).form==a.stock.animal(after).form,"same body "+before.id)
        check(before.get("garden")==after.get("garden") and before.den==after.den,"same origin "+before.id)
        check((before.kind in w.orders.recovering)==(after.kind in a.orders.recovering),"same recovery "+before.id)

func companions():
    var w=field()
    var place=w.colony.propose(w,Vector2(-72.,-3.),"herd0",103.)
    var family={"2":Founder.design("veil")}
    if not w.colony.commit(w,"herd0",Founder.design("piper"),"Seer",place,{},family):
        check(false,"settle three siblings")
        return
    var custom=w.actors[w.ranges.dens.settlement0.adults[2]]
    check(custom.build==2 and w.stock.animal(custom).cranium==family["2"].cranium,"choose light relative")
    var remote=w.actors[w.ranges.dens.den26.adults.back()]
    var garden=w.actors[w.nacre.fans.fox.group.back()]
    w.settle(w.nest.pos)
    for a in [garden,custom,remote]:befriend(w,a)
    garden.hp=6.
    w.orders.recovering[garden.kind]=true
    remote.hp-=3.
    var data=snapshot(w)
    check(data.pack_state.members.size()==3,"one saved ID per species")
    var next=Archive.unpack(data)
    same_pack(w,next)
    same_pack(next,resume(next))
    next.call_ally(garden.kind)
    var resting=next.actors[garden.id]
    check(not resting.ally and resting.home.distance_to(next.nacre.fans.fox.pos)<9.,"dismissal retains home garden")
    # Legacy files know only a species. Reject foreign IDs without losing
    # the pack slot, inventing a fourth companion or claiming a yearling.
    var original=data.pack_state.members.duplicate()
    data.pack_state.erase("members")
    var prior=Archive.unpack(data)
    check(prior.party.size()==3 and prior.has(remote.kind) and prior.has(custom.kind) and prior.has(garden.kind),"species-only legacy save")
    data.pack_state.members={garden.kind:remote.id,custom.kind:w.ranges.dens.settlement0.young[0],remote.kind:"raider0"}
    var wrong=Archive.unpack(data)
    check(wrong.party.size()==3 and wrong.party.all(func(a):return a.role not in ["raider","young"] and a.kind in data.pack and not a.boss),"no wrong species, raider or child")
    data.pack_state.members=original
    data.deaths=[[custom.id,13.],[remote.id,20.]]
    var dead=Archive.unpack(data)
    check(dead.party.size()==3 and dead.party[1].id!=custom.id and dead.party[2].id!=remote.id,"living alternatives chosen")
    check(dead.actors[remote.id].mode=="dead" and dead.actors[custom.id].mode=="dead","missing companions stay dead")
    check(dead.party[2].hp==dead.fauna[remote.kind].health,"new companion never inherits another's wounds")
    data.pack_state.members={custom.kind:[],garden.kind:42,remote.kind:"?".repeat(255)}
    data.pack.append("solstice")
    data.progress.friendships.erase(custom.kind)
    var corrupt=Archive.unpack(data)
    check(corrupt.party.size()==2 and not corrupt.has(custom.kind) and not corrupt.has("solstice"),"no friendship or extra slot from malformed IDs")

func guardians():
    var w=World.new()
    w.p.stage=3
    w.p.level=4
    w.p.blooms=["grove","tide"]
    w.player.fruits=9
    w.refresh_stats()
    w.refresh_goals()
    for site in ["ember","star"]:
        var kind=w.orders.GUARDIANS[site]
        var id="guardian-"+site
        w.settle(w.sites[site].pos+Vector2(0.,1.6))
        if not w.begin_trial(site,true):check(false,"approach "+site);return
        var pledge=w.player.fruits
        var closed=resume(w)
        check(not closed.trial and not closed.duet and closed.player.fruits==pledge,"interrupted pledge "+site)
        check(not closed.has(kind) and id not in closed.actors and closed.site_available(site),"no trial left on restore "+site)
        for i in 1600:
            if not w.duet:break
            var d=w.duet
            if d.phase=="echo":w.answer(d.notes[d.reply])
            w.update(DT)
        check(site in w.p.blooms and w.has(kind) and w.party.back().id==id,"complete guardian song "+site)
    var full=resume(w)
    same_pack(w,full)
    check(not full.guardian and not full.trial and not full.battle,"no fighting state")
    full.call_ally("warden")
    check(is_equal_approx(full.actors["guardian-ember"].size,full.fauna.warden.size),"the guardian grows back to its own stature")
    var rested=resume(full)
    check(not rested.has("warden") and "guardian-ember" in rested.actors and not rested.actors["guardian-ember"].boss,"friendly guardian remains")
    rested.call_ally("warden")
    check(not rested.party.is_empty() and rested.party.back().id=="guardian-ember" and rested.party.back().seed==w.orders.GUARDIAN_SEED,"same guardian after dismissal and recall")
    var before=snapshot(w)
    before.progress.blooms.erase("star")
    before.progress.friendships.erase("warden")
    var damaged=Archive.unpack(before)
    check(not damaged.party and "guardian-star" not in damaged.actors and "guardian-ember" not in damaged.actors,"both bloom and friendship required")

func resizing():
    var w=field()
    var place=w.colony.propose(w,Vector2(-72.,-3.),"herd0",103.)
    var design=Founder.design("piper")
    var opts={"scale":1,"count":2}
    if not w.colony.commit(w,"herd0",design,"High",place,opts):
        check(false,"settle a large family")
        return
    var last=w.actors[w.ranges.dens.settlement0.adults.back()]
    var h=last.size
    befriend(w,last)
    opts.scale=2
    check(w.colony.commit(w,"herd0",design,"High",place,opts),"grow a family while travelling")
    check(last.ally and is_equal_approx(last.size,1.431),"bounded spacing after a change to a full-sized relative")
    var next=resume(w)
    same_pack(w,next)
    for journey in [w,next]:
        journey.call_ally(last.kind)
        var free=journey.actors[last.id]
        check(not free.ally and is_equal_approx(free.size,h*1.35),"same individual height after dismissal")
        journey.join(free,true)
        opts.scale=0
        check(journey.colony.commit(journey,"herd0",design,"Low",place,opts),"shrink an active pack member")
        journey.call_ally(last.kind)
        check(not free.ally and is_equal_approx(free.size,h*.68),"the former size does not linger")

func choose_specimen():
    var w=field()
    var place=w.colony.propose(w,Vector2(-72.,-3.),"herd0",103.)
    var family={"2":Founder.design("veil")}
    if not w.colony.commit(w,"herd0",Founder.design("piper"),"Seer",place,{"temper":"hunter"},family):
        check(false,"settle the hunting family")
        return
    var adults=w.ranges.dens.settlement0.adults
    w.Shelters.passage_of_time(w,3.4)
    w=resume(w)
    check(is_equal_approx(w.actors[adults[0]].tame,5.6),"keep the rest of the actual welcome")
    w.Shelters.passage_of_time(w,7.)
    w=resume(w)
    var first=w.actors[adults[0]]
    var chosen=w.actors[adults[2]]
    check(first.tame==.0 and chosen.tame==.0,"loading never renews a hunter's truce")
    var garden=w.actors[w.nacre.fans.fox.group[0]]
    var remote=w.actors[w.ranges.dens.den26.adults[0]]
    w.settle(chosen.pos+Vector2(.8,.6))
    for a in [garden,first,remote]:befriend(w,a)
    var low=w.fauna[first.kind].health*.4
    first.hp=low
    chosen.hp-=3.
    var hp=chosen.hp
    w.orders.recovering[first.kind]=true
    check(w.describe(chosen).verb=="Swap in","say which individual will join")
    w.battle=1.5
    w.selected=chosen
    w.act("use")
    check(first.ally and not chosen.ally and not w.duet,"no swap under threat")
    w.battle=.0
    w.selected=chosen
    w.act("use")
    check(w.party==[garden,chosen,remote] and not first.ally and chosen.ally,"use swaps the exact companion in place")
    check(first.get("healing",false) and first.hp==low and chosen.hp==hp and not w.orders.recovering,"separate health and healing")
    check(w.describe(chosen).verb=="Pet" and not w.duet,"friendly action label follows the swap")
    check(w.stock.animal(chosen).cranium==family["2"].cranium,"switch to the chosen variant")
    w.started=true
    var back=resume(w)
    same_pack(w,back)
    var prior=back.actors[first.id]
    back.settle(prior.pos+Vector2(.5,.5))
    back.selected=prior
    back.act("use")
    check(prior.ally and prior.hp==low and back.orders.recovering.has(first.kind),"the former companion rejoins at the same health")
    w.encounter_time=3.
    w.settle(first.pos+Vector2(.5,.5))
    w.focus=first
    w.act("sing")
    check(w.duet and w.duet.animal.id==first.id and chosen.ally,"sing still rehearses a friend's song")

func reunions():
    var w=field()
    var home=w.ranges.dens.den26
    var parent=w.actors[home.adults.back()]
    var at=parent.home
    w.settle(w.nest.pos)
    befriend(w,parent)
    var here=parent.pos
    check(here.distance_to(at)>400.,"far side of the island")
    w.call_ally(parent.kind)
    check(parent.pos==here and parent.home==at and parent.has("homebound"),"no visible jump or lost origin on dismissal")
    w=resume(w)
    parent=w.actors[parent.id]
    check(parent.pos.distance_to(here)<.25 and parent.home==at and parent.has("homebound"),"same parent walking home on restore")
    w.started=true
    for i in 153:w.update(DT)
    check(parent.pos.distance_to(here)>1. and parent.pos.distance_to(here)<24.,"a visible relative walks")
    w.join(parent,true)
    check(parent.ally and not parent.has("homebound"),"a fresh invitation cancels the walk")
    w.join(parent,true)
    var back=resume(w)
    w.player.pos=Vector2(300.,-350.)
    w.update(DT)
    check(parent.home==at and parent.pos==at and not parent.has("homebound"),"rejoin when the whole walk is unseen")
    var relative=back.actors[parent.id]
    back.settle(back.nest.pos)
    back.p.shelters.append(home.id)
    check(back.Shelters.journey(back,home.id),"take a shelter trip to the family")
    check(relative.pos.distance_to(home.pos)<12. and relative.home==at and not relative.has("homebound"),"parent is there on arrival")
    check(back.ranges.passage.adults(back,home).id==relative.id,"rejoins its original brood")

func cargo():
    var w=field()
    var garden=w.actors[w.nacre.fans.fox.group[1]]
    befriend(w,garden)
    w.act("pack")
    for i in 300:
        if w.orders.picked:break
        w.update(DT)
    if not w.orders.picked:check(false,"forager found fruit");return
    var bush=w.orders.plant.id
    var before=w.player.dna
    var missing=snapshot(w)
    missing.deaths=[[garden.id,13.]]
    var substitute=Archive.unpack(missing)
    check(substitute.party.size()==1 and substitute.party[0].id!=garden.id and not substitute.orders.runner,"no borrowed trip from a fallen carrier")
    check(substitute.orchard.named(substitute.foods,bush).timer<=0. and substitute.player.dna==before,"interrupted delivery leaves the original patch available")
    var legacy=snapshot(w)
    legacy.pack_state.erase("members")
    var earlier=Archive.unpack(legacy)
    check(earlier.orders.picked and earlier.orders.runner.kind==garden.kind and earlier.orders.plant.id==bush,"legacy cargo continues by species")
    var next=resume(w)
    same_pack(w,next)
    check(next.orders.picked and next.orders.runner.id==garden.id and next.orders.plant.id==bush,"same carrier and bush")
    check(next.orders.runner.pos.distance_to(garden.pos)<.15 and is_inf(next.orders.plant.timer),"carrier position and reserved fruit")
    var sibling=next.actors[next.nacre.fans.fox.group[0]]
    var carrier=next.orders.runner
    next.orders.invite(next,sibling)
    check(not sibling.ally and carrier.ally and next.orders.picked and next.orders.runner==carrier and is_inf(next.orders.plant.timer),"swapping never drops a delivery")
    next.started=true
    for i in 270:
        if not next.orders.runner:break
        next.update(DT)
    check(next.p.eaten==1 and next.player.fruits==1 and next.player.dna>before,"one fruit delivered")
    var after=resume(next)
    check(not after.orders.runner and after.orders.option(after)=="resting" and after.orchard.named(after.foods,bush).timer>46.,"no duplicate cargo")
    var canceled=resume(w)
    canceled.call_ally(garden.kind)
    check(not canceled.orders.runner and canceled.orchard.named(canceled.foods,bush).timer<=0. and canceled.player.dna==before,"dismissal releases fruit")

func care():
    var w=field()
    var a=w.ranges.rares.leviathan
    w.settle(a.pos+Vector2.LEFT*2.)
    w.player.fruits=2
    w.offer(a)
    check(w.player.fruits==0 and w.duet,"pay a giant's offer")
    w.leave_song()
    check(a.tame>0. and not w.duet,"keep a short truce")
    var next=resume(w)
    a=next.ranges.rares.leviathan
    check(a.tame>9. and a.pos.distance_to(next.player.pos)<2.2,"giant is still here and calm")
    next.interact(a,"offer")
    check(next.duet and next.player.fruits==0,"resume a paid invitation without extra fruit")
    next.leave_song()
    befriend(next,a)
    a.hp=next.fauna[a.kind].health*.4
    var low=a.hp
    next.orders.recovering[a.kind]=true
    next.call_ally(a.kind)
    check(not next.party and not next.orders.recovering,"release clears pack state")
    var rest=resume(next)
    rest.call_ally(a.kind)
    check(rest.party.size()==1 and is_equal_approx(rest.party[0].hp,low) and rest.orders.recovering.has(a.kind),"recruiting does not refill health")
    rest.settle(rest.nest.pos)
    rest.rest()
    check(rest.party[0].hp==rest.fauna[a.kind].health and not rest.orders.recovering,"home heals immediately")
    rest.call_ally(a.kind)
    var wild=rest.actors[a.id]
    rest.defeat(wild)
    rest.battle=.0
    rest.call_ally(a.kind)
    check(not rest.party and wild.mode=="dead","guide cannot revive a fallen individual")
    rest.join(wild,true)
    check(not rest.party and wild.mode=="dead","direct recruit cannot bypass")
    var empty=resume(rest)
    empty.call_ally(a.kind)
    check(not empty.has(a.kind) and empty.actors[a.id].mode=="dead","death timer survives reload")
    empty.actors[a.id].timer=.02
    empty.started=true
    empty.update(.12)
    empty.call_ally(a.kind)
    check(empty.has(a.kind) and empty.party[0].id==a.id,"return after recovery")

func raid():
    var w=field()
    w.settle(w.ranges.dens.den2.pos)
    var cash=w.player.dna
    for attempt in 3:
        if not w.ranges.begin(w,"den2"):check(false,"start raid "+str(attempt));return
        var first=w.actors.raider0
        var second=w.actors.raider1
        var price=w.ranges.job.info.reward
        var hunt=3+3*w.Skills.level(w.fauna[first.kind])
        w.day=.94
        w.strike(first,500.)
        w.ranges.step_job(w,.06)
        check(first.mode=="dead" and w.ranges.job.count==1,"one threat left")
        check(w.p.defeated==0 and w.player.dna==cash and not w.p.nightHunts and not w.total_bodies,"no farming a failed defense")
        if attempt<2:
            if attempt==1:w.ranges.finish(w,false,false)
            w=resume(w)
            check(not w.ranges.job and not w.total_bodies and w.player.dna==cash and not w.p.events,"no abandoned raid rewards after restore")
        else:
            w.day=.5
            w.strike(second,500.)
            w.ranges.step_job(w,.06)
            check(w.p.defeated==2 and w.p.nightHunts==1 and w.player.dna==cash+price+hunt+ceili(hunt*.25),"completed defense pays both hunts and uses time of each")
            check(w.p.events==1 and not w.ranges.job and w.total_bodies==2,"both carcasses available")
            var end=resume(w)
            check(end.p.defeated==2 and end.p.events==1 and end.total_bodies==2 and "den2" not in end.ranges.available_jobs,"save actual haul and close raid")
            var body=end.closest_food(50.,"meat")
            if not body:check(false,"fallen raid meat");return
            end.consume(body)
            var again=resume(end)
            check(again.total_bodies==1 and again.player.dna==end.player.dna,"meat only consumed once")

func patch():
    var w=field()
    var point=w.colony.propose(w,Vector2(-72.,-3.),"herd0",103.)
    var id="settlement0berry0"
    if not w.colony.commit(w,"herd0",w.player.model,"Weavers",point,{}):
        check(false,"plant a territory");return
    var f=w.orchard.named(w.foods,id)
    w.settle(f.pos)
    w.interact(f)
    var cash=w.player.dna
    check(f.timer==65.,"harvest a newly planted berry")
    check(w.colony.retire(w,"herd0"),"retire foragers")
    w=resume(w)
    check(is_equal_approx(w.colony.berry_wait(w,id),65.),"remember the plot before replanting")
    w.Shelters.passage_of_time(w,16.78)
    if not w.colony.commit(w,"herd0",w.player.model,"Foragers",point,{}):
        check(false,"restore a territory");return
    w=resume(w)
    f=w.orchard.named(w.foods,id)
    check(is_equal_approx(f.timer,48.22) and not w.live(f),"partial growth and no instant harvest")
    var other=w.orchard.named(w.foods,"settlement0berry1")
    check(other and w.live(other),"the untouched plant is still available to the brood")
    w.consume(f)
    check(w.player.dna==cash,"no repeat berry payout")
    w.Shelters.passage_of_time(w,48.29)
    check(w.live(f),"after travel ripe again")
    w.consume(f)
    check(w.player.dna==cash+3,"fresh berry payout")

func air():
    var w=field()
    w.p.instincts[2]="gust"
    w.p.instincts[3]="bound"
    w.player.model.form.back="wings"
    w.refresh_stats()
    w.player.yaw=-.4
    w.camera_yaw=TAU*2.+1.735
    w.camera_pitch=.848
    w.camera_zoom=1.71
    w.act("call")
    w.act("sense")
    w.act("jump")
    for i in 20:w.update(DT,Vector2.RIGHT,true,true)
    if not w.b.glide:check(false,"natural glide");return
    var raw=snapshot(w)
    var again=Archive.unpack(raw)
    check(not again.started and again.b.glide and again.b.jumps==1,"resume in flight when the player moves")
    for name in ["jump","air","vy","speed","y","gust","glide_start"]:
        check(is_equal_approx(w.b[name],again.b[name]),"preserve "+name)
    check(is_equal_approx(w.cooldown.call,again.cooldown.call) and is_equal_approx(w.scanned,again.scanned),"call and Sense timers")
    check(absf(angle_difference(w.camera_yaw,again.camera_yaw))<.0001 and w.camera_pitch==again.camera_pitch and w.camera_zoom==again.camera_zoom,"camera orientation and framing")
    var start=w.b.jump
    again.update(.2)
    check(is_equal_approx(again.b.jump,start),"no loss of height before input")
    for i in 15:
        w.update(DT,Vector2.RIGHT,true,true)
        again.update(DT,Vector2.RIGHT,true,true)
    check(again.player.pos.distance_to(w.player.pos)<.01 and absf(again.b.y-w.b.y)<.01,"same trajectory")
    check(absf(again.p.longestGlide-w.p.longestGlide)<.01 and absf(again.p.glided-w.p.glided)<.01,"glide record survives the break")
    var release=Archive.unpack(raw)
    release.update(.04,Vector2.RIGHT)
    check(not release.b.glide and release.b.vy<again.b.vy,"release jump to descend")
    for entry in [{"height":900.},{"rise":"flying"},{"jumps":-2},{"speed":INF},{"air":[]},{"rise":NAN}]:
        var broken=raw.duplicate(true)
        broken.field.air.merge(entry,true)
        var clean=Archive.unpack(broken)
        check(not clean.b.glide and clean.b.jump==0. and clean.b.y==Wild.floor_at(clean.player.pos),"reject invalid air "+str(entry))
    var old=raw.duplicate(true)
    old.erase("field")
    var grounded=Archive.unpack(old)
    check(not grounded.b.glide and not grounded.b.jump and grounded.player.pos.distance_to(w.player.pos)<8.,"legacy grounded restore")
    raw.field.air.glide=125.
    check(not Archive.unpack(raw).b.glide,"no free record")
    w.p.longestGlide=84.
    w.b.glide=true
    w.b.vy=-.8
    w.b.jump=2.
    w.act("dash")
    var lift=resume(w)
    check(lift.b.has("lifted") and lift.b.vy>8. and lift.cooldown.dash>0.,"a saved air boost is spent")
    lift.b.glide=true
    lift.b.vy=-1.
    lift.cooldown.dash=.0
    lift.act("dash")
    check(lift.b.vy<=.0,"no repeated boost on reload")

func slot_roundtrip(directory:String):
    var w=field()
    var id="fox"
    var f=w.nacre.fans[id]
    w.player.name="Mist"
    w.player.dna=124
    w.settle(f.pos+Vector2(2.,.6))
    var a=w.actors[f.group.front()]
    befriend(w,a)
    var wild=w.actors[w.ranges.dens.den2.adults.front()]
    var row={"id":"portrait","subject":wild.kind,"at":Wild.point(wild.pos)}
    var paid=Archive.Studies.file(w,row,null)
    check(paid==Archive.Studies.GUIDE.portrait.pay,"a field photo pays once")
    var initial=w.player.dna
    w.interact(f)
    for i in 92:
        if w.nacre.open:break
        w.update(DT)
    w.act("use")
    check(w.nacre.active and w.nacre.index==1 and not w.p.shells,"first shell note")
    if not Archive.save(w,1):check(false,"save in a shell garden");return
    var next=Archive.resume(1)
    if not next:check(false,"load in a shell garden");return
    same_pack(w,next)
    check(not next.nacre.active and not next.p.shells and next.player.dna==initial,"no unearned shell prize")
    check(next.player.pos.distance_to(w.player.pos)<.01 and next.player.name=="Mist","physical continuity")
    check(Archive.Studies.file(next,row,null)==0 and next.player.dna==initial,"no repeat study payout")
    next.interact(next.nacre.fans[id])
    for i in 350:
        if not next.nacre.active:break
        if next.nacre.open and next.nacre.remaining<=0.:next.act("use")
        next.update(DT)
    check(id in next.p.shells and next.player.dna==initial+next.nacre.PRIZE,"return and win shell prize")
    var finished=next.player.dna
    next.player.name="Thorn"
    if not Archive.save(next,1):check(false,"save complete activity");return
    var second=field()
    second.player.name="Stone"
    second.gain(80)
    check(Archive.save(second,2),"independent slot")
    var old=Archive.resume(1,true)
    if not old:check(false,"restore previous file");return
    same_pack(w,old)
    check(old.player.name=="Mist" and old.player.dna==initial and not old.p.shells,"recover previous name, prize and progress")
    check(Archive.save(old,1),"swap to the previous save")
    var newest=Archive.resume(1,true)
    check(newest.player.name=="Thorn" and newest.player.dna==finished and id in newest.p.shells,"undo a restoration")
    newest.interact(newest.nacre.fans[id])
    check(not newest.nacre.active and newest.player.dna==finished,"no repeated shell prize")
    check(Archive.overview(2).name=="Stone" and Archive.overview(1).name=="Mist" and Archive.overview(3).is_empty(),"recovery is isolated to one slot")
    check(not FileAccess.file_exists(directory+"lineage-1.json.writing"),"completed save leaves no staging file")
    var path=Archive.filename(1)
    var partial=FileAccess.open(path,FileAccess.WRITE)
    if not partial:check(false,"create incomplete file for recovery");return
    partial.store_string("{")
    partial.close()
    var fallback=Archive.resume(1)
    if not fallback:check(false,"recover after incomplete file");return
    check(fallback.player.name=="Thorn" and fallback.player.dna==finished and fallback.p.shells==[id],"restore from the last readable file")
    check(fallback.events.any(func(e):return e.event=="toast" and "Recovered" in e.label),"tell the player about recovery")
    check(Archive.overview(1).name=="Thorn" and Archive.overview(2).name=="Stone","correct previews")
    fallback.down=true
    check(not Archive.save(fallback,1) and Archive.resume(1,true).player.name=="Thorn","a loss cannot replace the backup")
    fallback.down=false
    fallback.player.name="Dawn"
    check(Archive.save(fallback,1) and Archive.resume(1).player.name=="Dawn" and Archive.resume(1,true).player.name=="Thorn","bad file never rotates over a good save")

func photo_targets():
    for role in ["giant","rogue"]:
        var w=field()
        var study=Archive.Studies.target(w,role)
        var animal=w.tracked_animal(study.actor_id)
        check(animal and animal.role==role and animal.pos==study.pos,"follow a wild "+role)
        befriend(w,animal)
        study=Archive.Studies.target(w,role)
        check(not study.has("actor_id") and study.type=="In your pack" and study.pos==animal.pos,"photograph companion without tracking it as wild")
        w.chart_point(study,false)
        check(w.waypoint.get("pos")==animal.pos,"guide opens on companion")
        w.call_ally(animal.kind)
        for a in w.ranges.rares.values():
            if a.role!=role:continue
            a.mode="dead"
            a.timer=7.1 if a.id==animal.id else 28.
        study=Archive.Studies.target(w,role)
        check(not study.has("actor_id") and study.pos==animal.home and "8 seconds" in study.description,"find a returning "+role)

func slots():
    var prior=Wild.save_dir
    var tmp=DirAccess.create_temp("bloomwild-test-")
    if not tmp:check(false,"isolated test directory");return
    Wild.save_dir=tmp.get_current_dir().trim_suffix("/")+"/"
    slot_roundtrip(Wild.save_dir)
    Wild.save_dir=prior

func _ready():
    companions()
    choose_specimen()
    resizing()
    reunions()
    guardians()
    cargo()
    care()
    raid()
    patch()
    air()
    slots()
    photo_targets()
    print("Continuity ",checks," checks, ",failures," failures")
    get_tree().quit(int(failures>0))
