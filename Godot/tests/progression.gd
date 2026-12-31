extends Node
const Sim=preload("res://simulation/simulation.gd")
const Archive=preload("res://simulation/archive.gd")
const Journal=preload("res://simulation/journey.gd")
const Bench=preload("res://simulation/atelier.gd")
const Moves=preload("res://simulation/moves.gd")
const Inlets=preload("res://simulation/inlets.gd")
var checked=0
var faults=0

func check(ok:bool,what:String):
    checked+=1
    if not ok:
        faults+=1
        push_error("Progression   "+what)

func snapshot(w:Sim)->Dictionary:
    return JSON.parse_string(JSON.stringify(Archive.pack(w)))

func resume(w:Sim)->Sim:
    var state=snapshot(w)
    var again=Archive.unpack(state)
    check(again and w.p.stage==again.p.stage and w.rank==again.rank,"chapter retained")
    check(again.player.owned==w.player.owned and again.player.dna==w.player.dna,"economy retained")
    check(again.p.milestones.recursive_equal(w.p.milestones,16),"chapter records retained")
    check(again.p.tracked_goal==w.p.tracked_goal and again.p.first_route==w.p.first_route,"route retained")
    return again

func row(w:Sim,kind:String,stage=-1)->Dictionary:
    var page=w.p.duplicate()
    if stage>=0:page.stage=stage
    for item in Journal.goals(page,w.player.owned,w.fossil_count):
        if item.kind==kind:return item
    return {}

func melodies():
    var seen={}
    for token in range(-1,Wild.book.species.size()+6):
        var stamp=""
        var start=[]
        for i in 3:
            var notes=Journal.melody(token,3+i,i)
            check(notes.size()==3+i and notes==Journal.melody(token,3+i,i),"rehearsal "+str(token))
            if not start:start=notes.slice(0,2)
            check(start==notes.slice(0,2),"opening motif")
            for j in notes.size():
                var beat=Journal.beat(token,j,notes.size(),i)
                check(beat>=.36 and beat<.8 and notes[j] in [0,1,2],"singable phrase")
                if j>1:check(notes[j]!=notes[j-1] or notes[j]!=notes[j-2],"avoid three identical notes")
                stamp+=str(notes[j])+str(beat)
        check(stamp not in seen,"recognisable species "+str(token))
        seen[stamp]=true
    check(seen.size()==Wild.book.species.size()+7,"different calls for grove, native and created animals")
    var w=Sim.new()
    var animal=w.closest_beast(500.,"wild","puffle")
    w.started=true
    w.sing_to(animal)
    var phrase=w.duet
    var expected=phrase.notes.duplicate()
    w.update(4.)
    if phrase.phase!="echo":check(false,"first player reply");return
    check(w.events.any(func(e):return e.event=="note" and not e.reply and e.seconds>=.36),"listen events")
    w.answer((int(phrase.notes[0])+1)%3)
    w.update(.8)
    w.replay()
    w.update(4.)
    check(phrase.notes==expected and phrase.reply==0 and phrase.mistakes==1,"replay keeps phrase and limits")
    w.answer(int(phrase.notes[0]))
    check(w.events.any(func(e):return e.event=="note" and e.reply and e.seconds>=.36),"reply events")
    w.leave_song()
    check(not w.duet and not w.p.friends and not w.p.friendships,"interrupted song")

func chapter_two()->Sim:
    var w=Sim.new()
    check(w.rank==1 and w.guide.kind=="food" and w.p.tracked_goal==-1,"initial direction")
    check(not w.track_goal(222) and not w.track_goal(-2),"unknown selections rejected")
    check(w.track_goal(1) and w.guide.kind=="meet" and w.marker().has("actor_id"),"choose a prior goal")
    w.p.eaten=2
    w.p.met=1
    w.checkpoint()
    check(w.rank==2 and w.p.tracked_goal==-1 and w.guide.kind=="friend","level two")
    check(w.track_goal(1) and w.guide.kind=="adapt" and not w.marker(),"builder goal without a pin")
    var bench=Bench.new(w.player,w.rank)
    bench.equip("back","wings")
    check(bench.restriction and not w.evolve(bench.draft,"Too early"),"locked before purchase")
    bench=Bench.new(w.player,w.rank)
    bench.equip("mouth","beak")
    var price=bench.price
    var cash=w.player.dna
    w.player.dna=price-1
    check(not w.evolve(bench.draft,"Unaffordable") and w.player.dna==price-1,"no accidental charge")
    w.player.dna=cash
    check(w.evolve(bench.draft,"Harrier") and w.player.dna==cash-price and w.p.mutations==1,"first purchase")
    check(w.guide.kind=="friend" and w.p.tracked_goal<0 and not w.track_goal(1),"complete selected goal")
    check(w.evolve(bench.draft,"Harrier") and w.player.dna==cash-price and w.p.mutations==1,"refit is free")
    check(w.track_goal(3) and w.guide.kind=="study","choose an optional goal")
    return w

func optional_and_paths():
    var w=chapter_two()
    w=resume(w)
    w.p.defeated=1
    w.checkpoint()
    check(w.rank==3 and w.guide.kind=="discover" and w.p.tracked_goal<0,"hunting path skips optional goals")
    w.p.nursery=1
    w.refresh_goals()
    check(row(w,"nursery",1).have==0,"later achievements stay out of past chapters")
    w=resume(w)
    check(w.track_goal(2) and w.guide.kind=="events" and w.marker().has("id"),"choose a wild nest")
    var id=w.marker().id
    var r=w.ranges
    var den=r.dens[id]
    w.settle(den.pos)
    r.visit(w,den)
    if not r.begin(w,id,"fall"):check(false,"start local encounter");return
    check(w.marker().title=="Star fragment","encounter takes precedence")
    r.finish(w,false)
    check(w.guide.kind=="events" and w.p.first_route=="" and w.p.events==0,"failed request has no credit")
    w=resume(w)
    check(w.track_goal(3) and w.guide.kind=="practice","switch after an interruption")
    w.p.seen=Wild.book.species.slice(0,4)
    w.p.practiced=["scoop","dance"]
    w.checkpoint()
    check(w.p.first_route=="practice" and w.p.stage==2 and w.guide.kind=="discover","shared gate required")
    check(w.track_goal(2) and w.guide.kind=="events","choosing another route is possible")
    w=resume(w)
    r=w.ranges
    if not r.begin(w,id,"fall"):check(false,"retry after reload");return
    for site in r.job.sites.duplicate():
        w.settle(site.pos)
        w.interact(site)
    check(w.p.first_route=="practice" and id+"_fall" in w.p.stories and w.p.tracked_goal==-1,"first path kept")
    w.announce(Wild.book.species[4])
    check(w.p.stage==3 and w.p.milestones.keys().size()==3,"either path can advance")
    w=resume(w)
    var choices=0
    for kind in ["practice","events","fossil"]:
        var first=row(w,kind,2)
        check(first.choice and first.chosen==(kind=="practice"),"selected path "+kind)
        if first.chosen:choices+=1
    check(choices==1 and Journal.completed(row(w,"events",2)) and not Journal.completed(row(w,"fossil",2)),"accurate shared credit")
    check(w.track_goal(1) and w.guide.site=="tide" and w.marker().id=="tide","site order")
    w.mark_location(w.nest.pos,"Home")
    check(w.marker().title=="Home" and w.guide.site=="tide","manual destination wins")
    w=resume(w)
    w.waypoint={}
    check(w.marker().id=="tide","return to selected site")
    w.settle(w.sites.tide.pos)
    if w.begin_trial("tide"):
        check(w.marker().title=="Gate 1","race marker")
        w.stop_trial(false)
        check(w.marker().id=="tide","retry same site")
    else:check(false,"enter race")
    check(w.track_goal(2) and w.marker().id=="ember","change site after leaving")
    w.settle(w.sites.ember.pos)
    w.player.fruits=3
    if not w.begin_trial("ember",true):check(false,"start peace offering");return
    w.leave_song()
    check(not w.trial and not w.duet and w.marker().id=="ember" and w.player.fruits==3,"interrupted pledge refunded")
    w=resume(w)
    w.p.blooms=["ember"]
    w.checkpoint()
    check(w.guide.site=="grove" and w.p.tracked_goal==-1,"fallback after tracked site")
    check(w.track_goal(3) and w.guide.kind=="shelters","stay focused on optional")
    w.p.blooms.append_array(["grove","tide"])
    w.checkpoint()
    check(w.p.stage==4 and w.guide.site=="star" and w.p.tracked_goal<0,"an optional task never blocks the next chapter")
    w.p.blooms.append("star")
    w.checkpoint()
    check(w.p.stage==5 and w.guide.kind=="return","last chapter")
    check(w.track_goal(1),"choose last optional goal")
    w.settle(w.nest.pos)
    w.complete()
    w=resume(w)
    var balance=w.player.dna
    w.complete()
    check(w.p.stage==6 and w.p.finished and w.player.dna==balance and w.p.tracked_goal==-1,"finish once")
    check(row(w,"return",5).have==1 and row(w,"glide",5).have==0,"final historic record")
    w.p.longestGlide=42.
    w.refresh_goals()
    check(row(w,"glide",5).have==0,"later glide does not rewrite finale")
    for i in w.journal.size():
        var goal=w.journal[i]
        if Journal.completed(goal):continue
        check(w.track_goal(i) and w.guide==goal,"free-roam selection "+goal.kind)
        var mark=w.marker()
        check(not mark or mark.pos.is_finite() and mark.title is String,"safe marker "+goal.kind)
    check(w.track_goal(-1) and not w.marker(),"restore free-roam default")
    var raw=snapshot(w)
    raw.progress.milestones={"0":{"food":19,"meet":1},"2":[],"3":"yes","6":{"special":4}}
    raw.progress.first_route="fossil"
    raw.progress.tracked_goal=3202
    raw.progress.practiced=["scoop","scoop","missing",0]
    var clean=Archive.unpack(raw)
    check(not clean.p.milestones and clean.p.tracked_goal==-1 and clean.p.first_route=="" and clean.p.practiced==["scoop"],"malformed archive cleaned")
    for key in ["milestones","first_route","tracked_goal","practiced","shelters","travelTime"]:raw.progress.erase(key)
    var legacy=Archive.unpack(raw)
    check(legacy and legacy.p.finished and legacy.p.tracked_goal==-1 and legacy.player.owned==w.player.owned,"old completed game")
    check(row(legacy,"events",2).have==1,"legacy checks use current achievements")


func alternative_routes():
    for branch in ["events","fossil"]:
        var w=chapter_two()
        w.p.friends=1
        w.p.friendships=["puffle"]
        w.p.seen=Wild.book.species.slice(0,5)
        w.checkpoint()
        check(w.p.stage==2 and w.guide.kind=="fossil","first available choice")
        var income=w.player.dna
        var expected=0
        check(w.track_goal(3),"select unfulfilled path")
        if branch=="events":
            var r=w.ranges
            var den=r.dens.den1
            w.settle(den.pos)
            if not r.begin(w,den.id,"fall"):check(false,"start event route");continue
            expected=r.job.info.reward
            for site in r.job.sites.duplicate():
                w.settle(site.pos)
                w.interact(site)
        else:
            for n in 3:
                var f=w.closest_food(Wild.SPAN,"fossil")
                w.settle(f.pos)
                w.interact(f)
            # Three spirals at six DNA each.
            expected=18
        check(w.p.first_route==branch and w.p.stage==3 and w.p.tracked_goal==-1,"win by "+branch)
        w=resume(w)
        w.checkpoint()
        check(w.player.dna==income+expected+int(Wild.book.chapters[2].reward),"no duplicate rank payout")
        check(row(w,branch,2).chosen and not row(w,"practice",2).chosen,"correct history for "+branch)
        var raw=snapshot(w)
        raw.progress.stage=2
        raw.progress.fossils=[]
        raw.progress.stories=[]
        raw.progress.events=0
        raw.progress.tracked_goal=0
        var clean=Archive.unpack(raw)
        clean.checkpoint()
        check(clean.p.stage==2 and clean.p.tracked_goal==-1 and clean.guide.kind=="fossil","future state ignored")
        check(not clean.p.first_route,"unearned route dropped")

func upgrade():
    var w=Sim.new()
    w.p.stage=2
    w.p.level=3
    w.p.seen=Wild.book.species.slice(0,5)
    w.p.stories=["den0_stray"]
    w.p.events=1
    w.p.eaten=2
    w.p.met=1
    w.p.friends=1
    w.p.mutations=1
    w.p.visits=["den0"]
    w.settle(w.sites.ember.pos)
    var state=snapshot(w)
    for key in ["practiced","milestones","first_route","tracked_goal","suggested_trial"]:
        state.progress.erase(key)
    var old=Archive.unpack(state)
    old.update(.04)
    var initial=w.player.dna
    check(old.pending_promotion and old.rank==3 and old.player.dna==initial,"no award while inspecting older save")
    old.update(.025,Vector2.UP)
    var expected=initial+int(Wild.book.chapters[2].reward)
    check(old.rank==4 and old.player.dna==expected and not old.pending_promotion and old.guide.site=="ember","advance on actual play")
    check(old.p.first_route=="events" and row(old,"events",2).chosen and old.p.milestones["2"].fossil==0,"preserve historical request")
    check(old.save_pending and old.events.any(func(e):return e.event=="banner"),"announce and save resumed promotion")
    old=resume(old)
    old.update(.025,Vector2.UP)
    check(old.rank==4 and old.player.dna==expected and not old.pending_promotion,"one promotion across reloads")
    state.progress.stories=[]
    state.progress.events=0
    var incomplete=Archive.unpack(state)
    incomplete.update(.04,Vector2.UP)
    check(incomplete.rank==3 and not incomplete.pending_promotion and incomplete.guide.kind=="fossil","keep unpaid goals")

func meeting():
    var w=Sim.new()
    w.p.eaten=2
    w.p.seen=Wild.book.species.duplicate()
    w.checkpoint()
    var target=w.marker()
    check(w.p.stage==0 and target.has("actor_id"),"meet a familiar species after a nest visit")
    var dna=w.player.dna
    w.settle(target.pos)
    w.discover()
    check(w.p.stage==1 and w.player.dna==dna+int(Wild.book.chapters[0].reward),"one meeting, no second discovery")

func inlets():
    var w=Sim.new()
    w.p.stage=3
    w.p.level=4
    w.refresh_stats()
    w.refresh_goals()
    var resumes=0
    for i in Inlets.CHANNELS.size():
        var path=Inlets.CHANNELS[i]
        var high=-INF
        for point in 100:
            high=maxf(high,Wild.soil(Inlets.shoal(path,TAU*point/100.)))
        check(high<-.25,"resident circuit below water")
        var dir=path[1].normalized()*(1. if i==0 else -1.)
        w.settle(path[0]-dir*(path[2]+17.))
        check(w.ranges.inlets.pull==.0,"no boost on arrival")
        var swimming=0
        var helped=0
        var grounded=0
        var speed=.0
        for j in 540:
            w.update(.04,dir,true)
            if w.b.swim:
                swimming+=1
                if w.ranges.inlets.pull>0.:
                    helped+=1
                    speed=maxf(speed,w.b.speed)
            for n in 2:
                var a=w.actors["current_%d_%d"%[i,n]]
                if not a.swim:grounded+=1
            if (w.player.pos-path[0]).dot(dir)>path[2]+17.:break
        check(swimming>200 and helped>swimming*.43 and speed>4.9,"shared current across channel "+str(i))
        check(not grounded and w.p.wake,"swimmers stayed in the lake")
        w=resume(w)
        check(w.p.wake and w.ranges.inlets.pull==.0,"remember the encounter without carrying speed")
        resumes+=1
    check(resumes==2 and w.p.records.filter(func(event):return event.label.begins_with("Swam in the wake")).size()==1,"one travel record")
    for i in [0,2]:
        w.settle(Inlets.WADERS[i][0]+Vector2(7.,3.))
        var splashes=0
        var seen=[false,false]
        w.started=true
        for j in 280:
            w.update(.04)
            for n in 2:
                var a=w.actors["fisher_"+str(i+n)]
                if a.fishing and a.bite>0.:seen[n]=true
            for e in w.events:
                if e.event=="sound" and e.id=="splash":splashes+=1
            w.events.clear()
        check(seen==[true,true] and splashes>=2,"alternating waders on shore "+str(i))

func suggestions():
    var w=Sim.new()
    w.p.stage=3
    w.p.level=4
    w.refresh_stats()
    w.refresh_goals()
    check(w.guide.site=="grove" and w.p.tracked_goal==-1,"gentler opening near home")
    # Complete a chapter near the coast, then wander. The choice should
    # survive saves and manual overrides without chasing the closest site.
    w.p.stage=2
    w.p.level=3
    w.p.seen=Wild.book.species.slice(0,5)
    w.p.practiced=["dance","spit"]
    w.settle(w.sites.tide.pos)
    w.guiding=false
    w.checkpoint()
    check(w.p.stage==3 and w.guide.site=="tide" and not w.marker(),"coastal route chosen quietly")
    w.settle(w.sites.ember.pos)
    w=resume(w)
    check(not w.guiding and w.guide.site=="tide" and not w.marker(),"no drifting or forced directions")
    check(w.track_goal(2) and w.guide.site=="ember" and w.marker().id=="ember","manual override")
    w=resume(w)
    check(w.guide.site=="ember" and w.marker().id=="ember","manual retained")
    check(w.track_goal(-1) and w.marker().id=="tide","previous suggestion restored")
    w.mark_location(w.nest.pos,"Home")
    check(w.guide.site=="tide" and w.marker().title=="Home","manual pin has priority")
    w.settle(w.sites.tide.pos)
    if not w.begin_trial("tide"):check(false,"start nearby trial");return
    w.trial.time=29.
    w.trial_success()
    check(w.p.suggested_trial=="grove" and w.marker().id=="grove","nearest unvisited trial")
    w.settle(w.sites.ember.pos)
    w=resume(w)
    check(w.guide.site=="grove" and w.marker().id=="grove","remember next trial")
    var old=snapshot(w)
    old.progress.erase("suggested_trial")
    var migrated=Archive.unpack(old)
    check(migrated.guide.site=="ember","older save resumes near a trial")
    old.progress.suggested_trial="tide"
    migrated=Archive.unpack(old)
    check(migrated.guide.site=="ember","completed suggestion ignored")
    check(w.track_goal(2),"choose another trial")
    w.settle(w.sites.grove.pos)
    if not w.begin_trial("grove"):check(false,"play a different trial");return
    w.trial_success()
    check(w.p.tracked_goal==2 and w.guide.site=="ember" and w.p.suggested_trial=="ember","alternate order respected")
    w=resume(w)
    check(w.marker().id=="ember","last destination retained")

func mastery():
    var w=Sim.new()
    w.p.stage=3
    w.p.level=4
    w.player.dna=900
    w.refresh_stats()
    w.refresh_goals()
    var faces={"scoop":"beak","spit":"sting","brace":"horn","pounce":"claws","rise":"wings","dance":"plume"}
    w.special.prove(w,"pounce")
    check(not w.p.practiced,"no missing part")
    for id in faces:
        var part=faces[id]
        var bench=Bench.new(w.player,w.rank)
        bench.equip(Wild.book.parts[part].slot,part)
        bench.draft.technique=id
        check(w.evolve(bench.draft,"Air swimmer") and w.special.active==id,"fit "+id)
        var before=w.p.practiced.size()
        w.cooldown.technique=1.797
        w.special.prove(w,id)
        w.special.prove(w,id)
        check(w.p.practiced.size()==before+1 and w.p.practiced.back()==id,"credited once "+id)
        var factor=1. if before<2 else .9 if before<5 else .8
        check(is_equal_approx(w.recovery.technique,Moves.INDEX[id][3]*factor) and is_equal_approx(w.cooldown.technique,1.797),"recovery "+id)
        w=resume(w)
    check(w.p.practiced.size()==6 and w.p.first_route=="","no retroactive route credited")
    for id in w.special.choices:
        w.act("cycle")
        check(is_equal_approx(w.recovery.technique,Moves.INDEX[w.special.active][3]*.8),"shared recovery reduction")

func free_world()->Sim:
    var w=Sim.new()
    w.p.finished=true
    w.p.stage=6
    w.p.level=6
    w.p.blooms=["grove","tide","ember","star"]
    w.p.nursery=2
    w.p.zones=Wild.regions.duplicate()
    w.refresh_stats()
    w.refresh_goals()
    return w

func visits():
    var w=free_world()
    var listener=w.actors.a2
    var from=listener.pos
    var distance=listener.pos.distance_to(w.player.pos)
    check(not w.greeting.interested(w,listener,distance),"visitors locked before a complete guide")
    w.p.seen=Wild.book.species.duplicate()
    w.refresh_goals()
    check(w.greeting.interested(w,listener,distance) and row(w,"discover").unlocked,"visitors from completed guide")
    w.camera_yaw=.0
    w.act("hail")
    check(w.contact_call.target==listener.id,"find a nearby responder")
    var heard=false
    var began=false
    var greeted=false
    var leaving=false
    var money=w.player.dna
    for i in 540:
        w.update(.04)
        if w.greeting.active:
            if w.greeting.phase=="approach":began=true
            if w.greeting.phase=="greeting" and not greeted:
                check(w.greeting.actor==listener and w.player.pos.distance_to(listener.pos)<w.voice_range,"the replying animal is in duet range")
                var restored=resume(w)
                check(not restored.greeting.active and not restored.p.friendships,"no phantom visit or alliance on load")
                greeted=true
            if w.greeting.phase=="return":leaving=true
        elif began:break
        if w.events.any(func(e):return e.event=="cry" and e.at.is_finite() and e.at.distance_to(w.player.pos)<5.):heard=true
        w.events.clear()
    check(began and heard and greeted and leaving and not w.greeting.active,"answered with a visit and a close call")
    check(listener.home.distance_to(from)<.1 and listener.pos.distance_to(from)<1.25,"walked back to its group")
    check(w.player.dna==money and not w.p.friendships and not w.party,"no extra reward or ally")
    w.camera_yaw=1.
    w.act("hail")
    for i in 180:
        w.update(.04)
        if w.greeting.active:break
    check(w.greeting.active,"a second response")
    if w.greeting.active:
        var a=w.greeting.actor
        w.battle=2.
        w.update(.12)
        check(not w.greeting.active and a.mode!="curious","interrupted by danger")
    # A repeated request at the same nest never counts twice.
    var den=w.ranges.dens.den10
    w.settle(den.pos+Vector2(84.,.0))
    w.player.yaw=Wild.aim(Vector2.LEFT)
    w.b.moving=1.
    w.contact_call.quiet_until=.0
    w.battle=.0
    var r=w.ranges
    r.available_jobs={den.id:"fall"}
    r.history=[]
    r.last_seen=""
    r.offer={}
    w.p.stories=["den0_stray","den1_bloom","den2_defend","den3_fall","den3_pace"]
    r.invite(w)
    check(not r.offer and not r.far_calls(w),"calls out of reach")
    w.p.stories.append("den4_pace")
    w.refresh_goals()
    r.invite(w)
    check(row(w,"events").unlocked and r.far_calls(w) and r.offer.get("id")==den.id,"distant call from new nest")
    w=resume(w)
    check(w.ranges.far_calls(w) and row(w,"events").unlocked,"range unlock restored")

func rewards():
    var w=free_world()
    for entry in w.journal:
        check(entry.gift.length()<19 and entry.perk.length()<=64,"reward text "+entry.label)
    for key in w.Ranges.TITANS:
        var player=free_world()
        var initial=player.recovery.dash
        player.p.trophies=[key]
        check(not player.wanderer_gift(key),"single encounter")
        for id in player.Ranges.TITANS:
            if id!=key:player.ranges.reveal(player,player.ranges.rares[id],"Defeated")
        player=resume(player)
        var q=row(player,"special")
        check(q.unlocked and q.gift.begins_with(player.Ranges.TITANS[key].name),"first wanderer remembered")
        check(player.wanderer_gift(key) and not player.has(key) and not player.party,"gift without an ally "+key)
        check(is_equal_approx(player.recovery.dash,initial*(.85 if key=="drifter" else 1.)),"no double credit")
    # Call for a truce against a wild hunter. A rogue nearby keeps pursuing.
    var wild=w.closest_beast(Wild.SPAN,"wild","cinder")
    var rogue=w.ranges.rares.redwind
    wild.pos=w.player.pos+Vector2(-2.,0.)
    rogue.pos=w.player.pos+Vector2(2.,0.)
    for a in [wild,rogue]:
        a.aggro=3.
        a.prey="player"
    w.battle=3.
    w.act("hail")
    check(wild.aggro>0. and not wild.tame,"no truce before ten friends")
    w.p.friendships=Wild.book.species.slice(0,10)
    w.refresh_goals()
    w.act("hail")
    check(wild.aggro==0. and wild.tame>=15. and wild.prey=="" and rogue.aggro>0.,"truce limited to wild hunters")
    wild.aggro=3.
    w.act("hail")
    check(wild.aggro>0.,"no repeated instant truce")
    w=free_world()
    w.b.glide=true
    w.b.jump=2.
    w.b.vy=-1.
    w.act("dash")
    check(w.b.vy<=0.,"no early air boost")
    w.cooldown.dash=.0
    w.p.longestGlide=81.
    w.refresh_goals()
    w.act("dash")
    check(w.b.vy>7. and w.b.has("lifted"),"rising dash")
    w.cooldown.dash=.0
    w.b.vy=-1.
    w.act("dash")
    check(w.b.vy<=0.,"one rising dash per flight")
    w.settle(w.nest.pos)
    check(not w.b.has("lifted"),"air boost reset")
    w.p.instincts[0]="fleet"
    w.p.shelters=w.ranges.ids.slice(0,5)
    w.p.visits=w.p.shelters.duplicate()
    w.p.kin=w.p.shelters.duplicate()
    w=resume(w)
    w.player.food=10.
    w.player.health=12.
    check(w.go_to_shelter("den0") and w.player.food==100. and w.player.health==w.health_max,"a full meal on arrival")
    check(not w.learn("trail"),"home required before all visits")
    w.p.visits=w.ranges.ids.duplicate()
    w.refresh_goals()
    check(row(w,"visits").unlocked and w.learn("trail"),"change instincts at shelters")
    for id in w.ranges.passage.TRAILS:w.p.stories.append(id+"_passage")
    w=resume(w)
    check(w.Legacies.near_settlers(w),"family sprint near the destination")
    w.player.stamina=61.
    w.update(.47,Vector2.LEFT,true)
    check(w.player.stamina>=61. and w.b.sprint,"family sprint costs no stamina")
    w.settle(w.sites.star.pos)
    check(not w.Legacies.near_settlers(w),"family sprint is local")

func allied_practice():
    var difficulty=Wild.settings.difficulty
    Wild.settings.difficulty="Story"
    var parts={"brace":"horn","spit":"sting","pounce":"claws"}
    for id in parts:
        var w=free_world()
        w.p.friendships=Wild.book.species.duplicate()
        w.p.seen=Wild.book.species.duplicate()
        w.p.kin=w.ranges.ids.duplicate()
        w.player.dna=540
        var bench=Bench.new(w.player,w.rank)
        var key=parts[id]
        bench.equip(Wild.book.parts[key].slot,key)
        bench.draft.technique=id
        if not w.evolve(bench.draft,"Keeper"):check(false,"fit move "+id);continue
        check(w.track_goal(2) and w.guide.kind=="practice","track move with all alliances")
        var mark=w.marker()
        if not mark.get("id") in w.ranges.available_jobs:check(false,"marked raid "+id);continue
        check(w.ranges.available_jobs[mark.id]=="defend","attackers are always eligible")
        var nest=w.ranges.dens[mark.id]
        w.settle(nest.pos)
        w.b.immunity=.0
        if not w.ranges.begin(w,nest.id):check(false,"start defense practice");continue
        var job=w.ranges.job
        var range_needed={"brace":2.4,"spit":5.9,"pounce":5.2}[id]
        var fired=false
        for i in 1450:
            if id in w.p.practiced or not w.ranges.job:break
            var a=job.target
            if not a:break
            var gap=a.pos-w.player.pos
            if gap.length()<range_needed and not fired:
                w.player.yaw=Wild.aim(gap)
                w.camera_yaw=Wild.aim(-gap)
                w.select(a)
                w.act("technique")
                fired=true
            w.update(.035)
            w.events.clear()

        check(fired and id in w.p.practiced,id+" against raiders")
        if id=="brace":
            check(job.shells==4 and w.b.riposte>0. and job.actors.any(func(uid):return w.actors[uid].retreat>0.),"protected egg without attacking")
        if w.ranges.job:w.ranges.finish(w,false,false)
        w=resume(w)
        check(id in w.p.practiced and not w.p.events,"practice retained on retry")
    Wild.settings.difficulty=difficulty

func _ready():
    melodies()
    optional_and_paths()
    alternative_routes()
    upgrade()
    meeting()
    inlets()
    suggestions()
    mastery()
    rewards()
    visits()
    allied_practice()
    print("Progression ",checked," checks, ",faults," failures")
    get_tree().quit(1 if faults else 0)

