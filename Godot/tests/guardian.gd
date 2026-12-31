extends Node
const World=preload("res://simulation/simulation.gd")
const Archive=preload("res://simulation/archive.gd")
const Design=preload("res://simulation/designs.gd")
const Journal=preload("res://simulation/journey.gd")
const Lens=preload("res://world/lens.gd")
const DT=.033
var checks=0
var failures=0

func check(value:bool,label:String):
    checks+=1
    if not value:
        failures+=1
        push_error("Guardian check failed: "+label)

func world(site:String)->World:
    var w=World.new()
    w.p.stage=4 if site=="star" else 3
    w.p.level=w.p.stage+1
    if site=="star":w.p.blooms=["grove","tide","ember"]
    # Isolate trial rewards from nearby species and habitat discoveries.
    w.p.zones=Wild.regions.duplicate()
    w.p.seen=Wild.book.species.duplicate()
    w.settle(w.sites[site].pos+Vector2(.35,1.52))
    w.refresh_stats()
    w.player.health=w.health_max
    return w

func feral(w:World):
    var model=w.player.model.duplicate(true)
    model.form.merge({"mouth":"fangs","crown":"horn","feet":"claws","back":"plates","tail":"sting"},true)
    model.decorations.append(Design.ornament("maw",false,0))
    model.decorations.append(Design.ornament("ram",true,1))
    w.player.dna=600
    w.p.level=maxi(w.p.level,5)
    check(w.evolve(model,"Feral"),"fit defensive build")

func stationary(site:String):
    var w=world(site)
    var story=Wild.settings.difficulty=="Story"
    if not story:feral(w)
    check(w.begin_trial(site),"start "+site)
    check((w.guardian==null)==story,"Story keeps original behavior")
    var duration=0.
    for i in 1100:
        if w.trial.is_empty():break
        if w.cooldown.bite<=0.:w.act("bite")
        w.update(DT)
        duration+=DT
    if story:check(site in w.p.blooms and not w.down,"Story is forgiving "+site)
    else:check(w.down and site not in w.p.blooms,"stationary biting loses on "+Wild.settings.difficulty+" "+site)
    check(w.guardian==null and w.shocks.is_empty(),"fight cleanup")
    print(Wild.settings.difficulty," stationary ",site," won=",site in w.p.blooms," time=",duration)

func evade(site:String):
    # Complete a Wild trial with a stock body and no ally, Dash or learned call.
    var w=world(site)
    check(w.begin_trial(site),"start evasive fight "+site)
    var first_hp=w.player.health
    var low_hp=first_hp
    var side=Vector2.ZERO
    var pair=[]
    var mixed=false
    var duration=.0
    for i in 1150:
        if w.trial.is_empty():break
        var a=w.trial.target
        var g=w.guardian
        if g.phase==2 and g.part==2 and g.index==1 and a.telegraph=="wave":mixed=true
        var gap=w.player.pos.distance_to(a.pos)
        var dir=(a.pos-w.player.pos).normalized() if gap>w.use_range(a,"bite")*.86 else Vector2.ZERO
        if g.phase==2 and g.count==2 and a.telegraph and pair.size()<g.part:pair.append(a.telegraph)
        if a.mode=="windup" and a.timer>.42:side=Vector2.ZERO
        if a.mode=="windup" and a.timer<=.42:
            if side==Vector2.ZERO:
                side=Wild.dir(a.yaw).orthogonal()
                if side.dot(w.player.pos-w.sites[site].pos)>0.:side=-side
            dir=side
        if a.mode=="lunge":dir=side
        if g.jump_now(w,a) and not w.b.jumps:w.act("jump")
        if g.exposed and w.cooldown.bite<=0.:w.act("bite")
        w.update(DT,dir)
        duration+=DT
        low_hp=minf(low_hp,w.player.health)
    var tell="charge" if site=="ember" else "wave"
    check(pair==[tell,tell],"both warnings in "+site)
    if site=="star":check(mixed,"finale switches from a charge to a wave")
    check(low_hp==first_hp,"clean evasions "+site)
    check(site in w.p.blooms and not w.down,"timed bites win "+site)
    check(w.guardian==null and w.shocks.is_empty(),"victory cleanup")
    print("Wild evasions ",site," lowest HP=",low_hp,"/",first_hp," time=",duration)

# The same screen-space A/D, 3, Space and 1 inputs a player can see.
# There is no aiming at enemy coordinates or manual camera rotation here.
func keyboard(site:String):
    var w=world(site)
    if not w.begin_trial(site):check(false,"keyboard trial "+site);return
    var a=w.trial.target
    var cam=Lens.new()
    var dt=1./30.
    var low_hp=w.player.health
    var start_hp=low_hp
    var follow=Wild.settings.follow
    var reduced=Wild.settings.reduce_motion
    cam.face(w,a.pos,.468)
    w.camera_yaw=cam.focus_yaw+1.
    var before=w.camera_yaw
    for mode in ["manual","motion","off"]:
        Wild.settings.reduce_motion=mode=="motion"
        Wild.settings.follow=mode!="off"
        cam.manual=1. if mode=="manual" else .0
        cam.follow_guardian(w,dt)
        check(w.camera_yaw==before,"guard camera respects "+mode)
    # Begin at the end of the introduction, facing the guardian.
    Wild.settings.follow=true
    Wild.settings.reduce_motion=false
    w.camera_yaw=cam.focus_yaw
    cam.advance_heading(w,dt,true)
    var turn=Vector2.LEFT
    var direction=Vector2.ZERO
    var signal_name=""
    var due=-1
    var release=-1
    var next_bite=-1
    var jumps=0
    var dodges=0
    var steps=0
    var switched=false
    var drifting=false
    var duration=.0
    for i in 1800:
        if not w.trial or w.down:break
        var text=w.guardian.cue(w,a,cam.heading) if w.guardian else w.Guardian.story_cue(w,a,cam.heading)
        var ask="dash" if "Dash " in text else "step" if "Sidestep" in text else "jump" if "Jump now" in text else "bite" if "Bite now" in text else ""
        if ask!=signal_name:
            if [signal_name,ask] in [["dash","step"],["step","dash"]]:switched=true
            signal_name=ask
            due=i+7 # 233 ms to react
        if i==due:
            if ask=="jump":
                jumps+=1
                w.press_movement("jump")
            elif ask=="bite":
                next_bite=i
            elif ask in ["dash","step"]:
                turn=-turn
                direction=turn
                var key=["D","S+D","S","S+A","A","W+A","W","W+D"].find(text.get_slice("   ·   ",text.get_slice_count("   ·   ")-1))
                if key>=0:direction=Vector2.RIGHT.rotated(key*PI*.25)
                elif "W+A" in text:direction=Vector2(1.,1.).normalized()*turn.x
                elif "W+D" in text:direction=Vector2(1.,-1.).normalized()*turn.x
                elif "W or S" in text:direction=Vector2.DOWN*turn.x
                release=i+(14 if ask=="dash" else 20)
                if ask=="dash":
                    dodges+=1
                    w.press_movement("dash",direction.rotated(-cam.heading))
                else:steps+=1
        if i==next_bite and ask=="bite":
            next_bite=i+23
            w.act("bite")
        if i==release:direction=Vector2.ZERO
        w.update(dt,direction.rotated(-cam.heading))
        var yaw=w.camera_yaw
        cam.follow_guardian(w,dt)
        cam.advance_heading(w,dt)
        if w.trial and (w.b.dash>0. or a.mode=="lunge" or a.mode=="windup" and a.timer<=w.Guardian.LOCK_TIME):
            if yaw!=w.camera_yaw:drifting=true
        low_hp=minf(low_hp,w.player.health)
        duration+=dt
    check(not drifting and not switched,"stable sidestep axis and a single cue")
    check(jumps>0 and dodges>0 and (site!="ember" or steps>0),"keyboard responses "+site)
    check(low_hp==start_hp and site in w.p.blooms,"keyboard victory "+site)
    print("Keyboard ",Wild.settings.difficulty," ",site," ",duration," s, lowest HP ",low_hp,", jumps ",jumps,", dashes ",dodges,", sidesteps ",steps)
    cam.free()
    Wild.settings.follow=follow
    Wild.settings.reduce_motion=reduced

func guidance():
    var w=world("ember")
    if not w.begin_trial("ember"):check(false,"open Story fight");return
    var a=w.trial.target
    var guard=w.Guardian
    check(guard.story_cue(w,a)=="Watch for the ring","wait during long roar")
    var hits=0
    for i in 160:
        if "Jump now" in guard.story_cue(w,a):
            hits+=1
            break
        w.update(DT)
    check(hits==1 and not w.guardian,"first Story wave cue")
    a.mode="windup"
    a.timer=guard.LOCK_TIME-.01
    a.yaw=.0
    w.shocks=[]
    w.player.pos=a.pos+Vector2.DOWN*3.
    w.cooldown.dash=.05
    guard.aim_lane(w,a,DT)
    check("Sidestep" in guard.story_cue(w,a),"step while dash recharges")
    w.cooldown.dash=.0
    check("Sidestep" in guard.story_cue(w,a),"newly ready dash preserves cue")
    a.open_side=1
    check(guard.axis_hint(a,.0,false)=="D" and guard.axis_hint(a,PI*.25,true)=="Down-right","open right flank")
    a.open_side=-1
    check(guard.axis_hint(a,.0,false)=="A" and guard.axis_hint(a,-PI*.5,true)=="Down","open left flank")
    a.open_side=0
    check("W or S" in guard.story_cue(w,a,PI*.5),"side-on keyboard")
    check("Up or down" in guard.story_cue(w,a,-PI*.5,true),"side-on controller")
    check("W+A" in guard.story_cue(w,a,PI*.25) and "W+D" in guard.story_cue(w,a,-PI*.25),"diagonal angles")
    w.player.pos+=Vector2.RIGHT*(guard.half_width(a)+.05)
    check(guard.story_cue(w,a)=="Stay clear","free of committed lane")
    a.mode="lunge"
    a.timer=.48
    var before=w.player.health
    for i in 25:
        if a.mode!="lunge":break
        a.timer-=DT
        w.predator(a,DT)
    check(w.player.health==before,"outside Story lane safe")
    w.player.pos=a.pos+Vector2.DOWN*3.
    a.mode="rest"
    a.timer=.7
    w.shocks=[{"kind":a.kind,"pos":a.pos,"radius":4.,"max":14.5,"hit":true},{"kind":a.kind,"pos":a.pos,"radius":1.,"max":14.5,"hit":false}]
    check("Jump now" in guard.story_cue(w,a),"trailing ring overrides counter")
    w.shocks[1].hit=true
    check("Bite now" in guard.story_cue(w,a),"counter after both waves")

func counter():
    var w=world("ember")
    feral(w)
    check(w.learn("retort") and w.learn("roar"),"learn counter and Thunder")
    check(w.begin_trial("ember"),"start timing test")
    var a=w.trial.target
    w.settle(a.pos+Vector2.RIGHT*2.4)
    w.player.health=64.
    var hp=a.hp
    w.act("bite")
    check(w.player.health==64. and a.hp==hp and w.b.combo==0 and a.venom==0.,"no free lifesteal or venom through guard")
    for i in 180:
        if a.mode=="windup" and a.timer<=.23:break
        w.update(DT)
    var before=w.player.health
    w.auto_walk=Wild.dir(a.yaw).orthogonal()
    check("Dash sideways" in w.guardian.cue(w,a),"charge cue")
    w.act("dash")
    check("Stay clear" in w.guardian.cue(w,a),"a dash is only one response")
    for i in 40:
        if w.guardian.exposed:break
        w.update(DT)
    check(w.guardian.exposed and w.player.health==before and w.b.riposte>0.,"timed Dash unlocks counter")
    var before_counter=a.hp
    w.act("bite")
    for i in 65:
        if w.b.riposte<=0.:break
        w.update(DT)
    check(w.b.riposte==0. and before_counter-a.hp>=2.*w.power,"counter inflicts double damage")
    for i in 80:
        if w.guardian.phase==2:break
        if w.guardian.exposed and w.cooldown.bite<=0.:w.act("bite")
        w.update(DT)
    check(w.guardian.phase==2,"counter and follow-up advance phase")
    check(w.guardian.exposed and a.hp<w.fauna[a.kind].health*.5,"carry full damage through half health")
    for i in 100:
        if a.mode=="windup":break
        w.update(DT)
    check(a.telegraph=="charge" and w.guardian.count==2 and w.guardian.part==1,"first charge after counter")
    w.act("call")
    check(w.guardian.exposed and a.stagger==1.5 and not a.telegraph,"Thunder interrupts a charge")
    w.stop_trial(false)
    check(w.guardian==null and not w.trial and not w.shocks,"abandon clears attack")
    w.settle(w.sites.ember.pos)
    check(w.begin_trial("ember") and w.guardian.phase==1,"retry begins in phase one")

func turning_point():
    # A late pack bite or venom tick must never cancel an incoming wave.
    var w=world("star")
    check(w.begin_trial("star"),"start threshold test")
    var g=w.guardian
    var a=w.trial.target
    for i in 100:
        if a.mode=="pulse":break
        w.update(DT)
    a.hp=w.fauna[a.kind].health*.5+1.
    var first=g.active_ring
    w.events.clear()
    w.strike(a,15,"ally")
    check(g.phase==2 and g.changing and a.mode=="pulse" and first in w.shocks,"keep promised wave")
    check(w.events.filter(func(e):return e.event=="sound" and e.id=="roar" and e.at==a.pos).size()==1,"one phase roar at the guardian")
    for i in 60:
        if g.exposed:break
        if g.jump_now(w,a) and not w.b.jumps:w.press_movement("jump")
        w.update(DT)
    check(g.exposed and w.player.health==w.health_max,"promised opening after the wave")
    for i in 120:
        if not g.changing:break
        w.update(DT)
    check(a.telegraph=="wave" and g.part==1 and g.count==2,"new sequence starts at first wave")
    w.stop_trial(false)

    # A charged bite that crosses the mark delivers the advertised damage
    # and the player keeps every moment left on the visible countdown.
    check(w.begin_trial("star"),"start counter threshold test")
    a=w.trial.target
    g=w.guardian
    w.settle(a.pos+Vector2.RIGHT*2.)
    g.opening(w,a,true)
    a.hp=w.fauna[a.kind].health*.5+1.
    w.b.riposte=2.
    var before=a.hp
    var remaining=a.timer
    var expected=roundi(w.power*2.*g.damage_scale("bite"))
    w.act("bite")
    check(before-a.hp==expected and g.phase==2 and not w.b.riposte,"full counter at half health")
    check(g.exposed and a.mode=="rest" and a.timer==remaining,"remaining counter window preserved")
    w.stop_trial(false)

func pack_hit(trained:bool)->float:
    var w=world("ember")
    w.p.friendships=["brist"]
    w.call_ally("brist")
    if trained:check(w.learn("pack"),"learn Pack tactics")
    check(w.begin_trial("ember"),"start pack test")
    var target=w.trial.target
    var ally=w.party.front()
    ally.pos=target.pos+Vector2.LEFT
    var hp=target.hp
    w.companion(ally,DT)
    return hp-target.hp

func offered(w:World,site:String)->bool:
    return w.events.filter(func(e):return e.event=="trial" and e.site==site).size()==1

func rematch(site:String):
    # This pair could previously finish an entire challenge on its own.
    # Let the attacks land in the simulation to test the real cause of defeat.
    var w=world(site)
    if site=="ember":w.p.blooms=["grove","tide"]
    w.p.friendships=["grazer","leviathan"]
    for kind in w.p.friendships:w.call_ally(kind)
    check(w.party.size()==2 and w.learn("pack"),"trained pack at "+site)
    var cost=int(Wild.book.trials[site].fruit)
    w.player.fruits=cost
    for attempt in 2:
        if attempt:w.player.health=1.
        if not w.begin_trial(site):check(false,"start rematch "+site);return
        var fight=w.trial.target
        var dna=w.player.dna
        var jump=attempt and site=="ember"
        check(w.guardian.phase==1 and not w.b.safe and not w.b.immunity,"rematch starts fresh")
        for i in 1320:
            if not w.trial:break
            if jump and w.guardian.jump_now(w,fight) and not w.b.jumps:w.press_movement("jump")
            w.update(DT)
        check(w.down and site not in w.p.blooms and w.p.rescued==attempt+1,"no automatic pack victory")
        if not w.can_retry_guardian():check(false,"can retry "+site);return
        check(w.rescue_note.site==site and w.rescue_note.kind==fight.kind,"remember the correct site")
        if attempt:check(w.rescue_note.tell==("charge" if jump else "wave"),"remember the lethal attack")
        check(not w.trial and not w.guardian and not w.shocks and not fight.id in w.actors,"clean trial after defeat")
        w.events.clear()
        check(w.retry_guardian() and not w.retry_guardian() and offered(w,site),"reopen choice once")
        check(w.player.fruits==cost and w.player.dna==dna and w.player.health==w.health_max and w.player.stamina==100.,"free retry")
        check(w.can_edit and w.b.immunity>0 and w.b.safe>0 and not w.rescue_note and not w.special.action and not w.waiting_for,"safe to change approach")
        check(w.party.size()==2 and not w.orders.recovering and w.party.all(func(a):return a.hp==w.fauna[a.kind].health),"regroup healthy companions")
    w=Archive.unpack(JSON.parse_string(JSON.stringify(Archive.pack(w))))
    check(not w.down and not w.can_retry_guardian() and w.p.rescued==2,"reload without stale retry")
    check(w.begin_trial(site,true) and w.trial.pledge==cost,"switch to song after reload")

func diplomacy(site:String):
    var w=world(site)
    var cost=int(Wild.book.trials[site].get("fruit",0))
    w.player.fruits=cost
    check(w.begin_trial(site,true) and w.guardian==null,"peaceful approach "+site)
    w.leave_song()
    check(w.player.fruits==cost and not w.trial and not offered(w,site),"quietly return pledge on cancel")
    check(w.begin_trial(site,true),"retry before wrong notes")
    for i in 800:
        if not w.duet:break
        var d=w.duet
        if d.phase=="echo":w.answer((int(d.notes[d.reply])+1)%3)
        w.update(DT)
    check(not w.trial and not w.duet and offered(w,site),"reopen real choice after missed notes")
    check(site not in w.p.blooms and w.player.fruits==cost and not w.p.friends,"keep fruit after missed notes")
    w.events.clear()
    check(w.begin_trial(site,true),"retry duet")
    var slip=false
    for i in 1300:
        if not w.duet:break
        var d=w.duet
        if d.phase=="echo":
            var note=d.notes[d.reply]
            if d.round==2 and not slip:
                w.answer((int(note)+1)%3)
                slip=true
            else:
                w.update(1.5)
                w.answer(note)
        w.update(DT)
    check(slip and w.player.fruits==0 and site in w.p.blooms and w.p.friends==int(cost>0),"untimed song earns reward at agreed price "+site)
    check(not w.trial and not offered(w,site) and not w.site_available(site),"no repeat offer on success")

func refund(site:String):
    var w=world(site)
    var key=Wild.book.trials[site].part
    var draft=w.player.model.duplicate(true)
    for slot in Wild.book.slots:
        if key in Wild.book.partNames[slot]:draft.form[slot]=key
    w.player.dna=100
    w.p.level=maxi(w.p.level,int(Wild.book.parts[key].level))
    check(w.evolve(draft,"Early") and key in w.player.owned,"buy "+key)
    var entry=Wild.book.trials[site]
    var expected=25+int(Wild.book.parts[key].price)
    var label=w.bloom_label(entry)
    check(w.bloom_bonus(entry)==expected and ("+%d DNA"%expected) in label,"refund preview "+site)
    check(w.begin_trial(site),"start refund test "+site)
    w.trial.time=10.2
    w.trial_success()
    var chapter_reward=int(Wild.book.chapters[4].reward) if site=="star" else 0
    check(w.player.dna==125+chapter_reward and w.player.owned.count(key)==1,"full price refunded "+key)
    if site=="tide":check(w.race_result.earned==expected,"Tide total")
    else:check(w.events.any(func(e):return e.event=="banner" and e.detail==label),"reward matches preview "+site)
    check(not w.p.tideMastered,"no early mastery")

func mastery():
    check(Journal.mastery_time(11.) and not Journal.mastery_time(11.001),"mastery includes the exact deadline")
    var w=world("tide")
    w.p.stage=6
    w.p.level=6
    w.p.finished=true
    w.p.blooms=["grove","tide","ember","star"]
    w.p.bestTime=17.
    w.player.owned.append("fins")
    w.form.back="fins"
    var legacy=Archive.pack(w)
    legacy.progress.erase("tideMastered")
    w=Archive.unpack(JSON.parse_string(JSON.stringify(legacy)))
    check(w.journal.any(func(row):return row.kind=="time" and row.have==1) and not w.p.tideMastered,"legacy 22 s record survives")
    var dna=w.player.dna
    check(w.begin_trial("tide"),"attempt time bonus")
    w.trial.time=11.01
    w.trial_success()
    check(w.player.dna==dna+5 and not w.p.tideMastered,"over target pays repeat reward only")
    w.settle(w.sites.tide.pos)
    check(w.begin_trial("tide"),"race every gate")
    for i in 900:
        if not w.trial:break
        w.update(DT,(w.course[w.trial.gate]-w.player.pos).normalized(),true)
    check(w.p.bestTime<11. and w.p.tideMastered and w.journal.back().have==1,"fins can earn mastery")
    check(w.player.dna==dna+10+Journal.MASTERY_DNA,"one mastery bonus")
    print("Tide Run mastery ",w.p.bestTime," s")
    var saved=JSON.parse_string(JSON.stringify(Archive.pack(w)))
    w=Archive.unpack(saved)
    check(w.p.tideMastered and w.journal.back().have==1,"mastery persists")
    saved.progress.tideMastered="true"
    var repaired=Archive.unpack(saved)
    check(repaired!=null and not repaired.p.tideMastered and repaired.p.bestTime==w.p.bestTime,"ignore malformed mastery flag")
    w.settle(w.sites.tide.pos)
    check(w.begin_trial("tide"),"mastery replay")
    w.trial.time=9.
    w.trial_success()
    check(w.player.dna==dna+15+Journal.MASTERY_DNA,"replaying cannot duplicate refund or bonus")

func race(w:World,step:float,sprint:bool):
    w.settle(w.sites.tide.pos)
    check(w.begin_trial("tide"),"start race")
    var r=w.trial
    var replay=w.replay_tide
    var first=not replay.available()
    var show=not first and replay.enabled
    var progress=0
    var valid=true
    var last=-1
    var end=w.p.bestTime
    check(not r.has_delta and r.ghost.size()==(replay.path.size() if show else 0),"ghost at start")
    for i in ceili(55./step):
        var gate=r.gate
        if not w.trial:break
        w.update(step,(w.course[gate]-w.player.pos).normalized(),sprint)
        if show:
            valid=valid and r.ghost_index>=last and r.ghost_index<r.ghost.size()
            if r.time>=end:valid=valid and r.ghost_index==r.ghost.size()-1 and r.ghost_pos==r.ghost[-1]
            else:valid=valid and r.ghost_pos.distance_to(r.ghost[r.ghost_index])<5.
            last=r.ghost_index
        if r.gate!=gate:
            progress+=1
            if first:valid=valid and not r.has_delta
            else:valid=valid and r.has_delta and signf(r.delta)==(1. if not sprint else -1.)
        w.events.clear()
    check(valid,"interpolated replay and signed gate comparison")
    check(progress==w.course.size() and r.splits.size()==w.course.size() and r.splits[-1]==r.time,"ordered gates")
    return r.time

func replay():
    var w=world("tide")
    var model=w.replay_tide
    var radius=model.RADIUS
    for hz in [30,60,120,144,240]:
        var dt=1./hz
        var finish=10.9915
        var time=floorf(finish*hz)/hz
        var a=Vector3((time-finish)*22.-radius,.0,.0)
        var b=a+Vector3.RIGHT*22.*dt
        var t=model.crossing(a,b,Vector2.ZERO)
        check(t>=.0 and absf((time+dt*t)-finish)<.00001,"accurate finish at "+str(hz)+" Hz")
    var graze=Vector3(-.27,.0,radius-.002)
    check(model.crossing(graze,graze+Vector3.RIGHT*.54,Vector2.ZERO)>0.,"grazing dash")
    check(model.crossing(graze,graze-Vector3.RIGHT*.54,Vector2.ZERO)<0.,"moving away")
    check(model.crossing(graze,graze,Vector2.ZERO)<0.,"still outside")
    var old=race(w,.05,false)
    var replay=w.replay_tide
    check(replay.available() and old==w.p.bestTime and replay.splits.size()==9,"first replay")
    var end=Vector2(replay.path[-1].x,replay.path[-1].z)
    check(replay.path.size()==ceili((old-.000001)/replay.STEP)+1,"sample count")
    check(absf(end.distance_to(w.course[-1])-replay.RADIUS)<.002,"final position at gate entry")
    var profile=JSON.parse_string(JSON.stringify(Archive.pack(w)))
    w=Archive.unpack(profile)
    check(w.replay_tide.available() and w.replay_tide.path.size()==replay.path.size() and w.replay_tide.splits==replay.splits,"replay retained")
    if not w.replay_tide.available():return
    var newer=race(w,1./60.,true)
    check(newer<old and w.p.bestTime==newer,"faster run replaces replay")
    check(not w.replay_tide.toggle(w),"hide replay")
    w=Archive.unpack(JSON.parse_string(JSON.stringify(Archive.pack(w))))
    check(not w.replay_tide.enabled and w.replay_tide.available(),"toggle retained")
    var saved=w.replay_tide.pack()
    old=race(w,1./30.,false)
    check(old>newer and is_equal_approx(w.p.bestTime,newer),"slower result preserves best time")
    check(saved==w.replay_tide.pack(),"slower result preserves replay")
    check(w.replay_tide.toggle(w),"show replay")
    w.settle(w.sites.tide.pos)
    check(w.begin_trial("tide"),"start retry")
    for i in 240:w.update(.024,Vector2.LEFT,true)
    w.stop_trial(false)
    check(w.replay_tide.pack().points==saved.points,"abort preserves best")
    var trial=w.trial
    check(not trial and w.replay_tide._samples.is_empty(),"stop clears capture")
    var missing=profile.duplicate(true)
    missing.erase("replay")
    var older=Archive.unpack(missing)
    check(not older.replay_tide.available() and older.p.bestTime==profile.progress.bestTime,"pre-replay saves keep best time")
    var edits=[
        ["splits",0,24.],["splits",5,"bad"],["points",0,100],["points",64,-1],["points",38,150000],
        ["points",59,null],["points",27,[0]],["points",23,INF]
    ]
    for edit in edits:
        var data=profile.replay.duplicate(true)
        data[edit[0]][edit[1]]=edit[2]
        var restored=preload("res://simulation/tide_replay.gd").new()
        restored.restore(older,data)
        check(not restored.available(),"invalid replay rejected "+str(edit))
    profile.replay.points.pop_back()
    var damaged=Archive.unpack(profile)
    check(not damaged.replay_tide.available() and damaged.p.bestTime==older.p.bestTime and "fins" in damaged.player.owned,"partial replay dropped without losing rewards")

func _ready():
    Wild.settings.difficulty="Story"
    guidance()
    for site in ["ember","star"]:keyboard(site)
    for mode in ["Story","Normal","Wild"]:
        Wild.settings.difficulty=mode
        for site in ["ember","star"]:
            stationary(site)
            if mode=="Normal":rematch(site)
            diplomacy(site)
    diplomacy("grove")
    for site in ["ember","star"]:evade(site)
    keyboard("star")
    Wild.settings.difficulty="Normal"
    keyboard("ember")
    Wild.settings.difficulty="Wild"
    counter()
    turning_point()
    var untrained=pack_hit(false)
    check(untrained>0 and pack_hit(true)>untrained,"trained companions break more guard")
    for site in ["grove","tide","ember","star"]:refund(site)
    mastery()
    replay()
    print("Guardian ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)
