extends "res://simulation/wilderness.gd"
const Guardian=preload("res://simulation/guardian.gd")
var guardian:Guardian

func interact(a:Dictionary,intent:String=""):
    if dive.active or tailwind.active or not live(a) or down or not duet.is_empty() or trial.get("countdown",0)>0:return
    if not near_ground():return
    if nacre.active and a.get("id")!=nacre.active.id:nacre.cancel()
    started=true
    if a.has("meeting"):
        if ranges.job.get("type")=="hush":ranges.Games.answer(self,ranges.job)
        else:toast(ranges.job.info.task,"paw")
        return
    if epic.active and a.tag not in ["food","spring"]:
        if intent=="bite":epic.bite(self)
        else:epic.echo(self,intent=="offer")
        return
    if not trial.is_empty() and a.tag=="animal" and a.id!=trial.target.get("id"):return
    if player.pos.distance_to(a.pos)>use_range(a,intent):
        if a.tag=="animal" and intent in ["offer","sing"] and (is_same(selected,a) or command=="track"):
            # Check before walking into a hunter's reach. Payment still
            # happens on arrival and cancellation never spends a fruit.
            if a.tame<=0. and not a.boss and a.role not in ["young","raider"] and not a.has("crossing"):
                if refuses(a):return
                if (intent=="offer" or needs_gift(a,prowl.match_call(self,a))) and not has_gift(a):return
        approach(a.pos,a,intent)
        return
    cancel_route()
    selected={}
    player.yaw=Wild.aim(a.pos-player.pos)
    match a.tag:
        "shell":nacre.attempt(self,a)
        "trace":epic.investigate(self)
        "animal":
            focus=a
            encounter_time=6.6
            if a.has("crossing") or a.has("ambush") and ranges.job.get("phase")=="guard" and intent not in ["bite","offer"]:
                ranges.passage.call_family(self)
                return
            if a.role=="young":
                if ranges.job.get("chick")==a.id:
                    ranges.Games.call_young(self,ranges.job)
                    return
                a.sing=.644
                a.yaw=Wild.aim(player.pos-a.pos)
                pop(a.pos,"hearts",4,.886)
                Calls.utter(self,a,.593)
                if ranges.job.is_empty():toast("Yearling of "+ranges.dens[a.den].title,"nest")
                return
            if intent=="bite":attack(a);return
            if a.role=="raider":ranges.distract(self,a);return
            if a.ally:
                pop(a.pos,"hearts",5,1.491*a.size)
                a.hp=minf(fauna[a.kind].health,a.hp+12)
                a.sing=.749
                Calls.utter(self,a,.712)
                return
            if a.kind in p.friendships and intent.is_empty() and a.aggro<=0:
                orders.invite(self,a)
            elif intent=="offer":offer(a)
            else:sing_to(a)
        "food":consume(a)
        "den":ranges.visit(self,a)
        "event":ranges.touch(self,a)
        "spring":
            if b.vy>8. or b.jump>.422:return
            reached_object(a)
            b.vy=13.18
            b.jump=maxf(.061,b.jump)
            b.jumps=1
            ring(player.pos,ICE,2.4)
            sound("whoosh")
        "nest":
            if not ranges.job.is_empty():toast("Finish the nest encounter first","nest",GOLD)
            elif not trial.is_empty():toast("Leave the trial before you rest","flag",GOLD)
            elif p.stage==5:complete()
            else:rest()
        "site":
            if not ranges.job.is_empty():toast("Finish the nest encounter first","nest",GOLD);return
            if not trial.is_empty():return
            reached_object(a)
            if a.id=="star" and tailwind.at_launch(self):emit("tailwind")
            elif site_available(a.id):
                emit("trial",{"site":a.id})
            elif a.id in p.blooms:
                heal(24,true)
                toast("The bloom remembers your call","bloom")
                pop(a.pos,"stars",14,1.26)
                sound("trill")
            else:
                toast("Wake all three blooms first" if a.id=="star" else "Complete Beyond the Vale first","lock",GOLD)
    context()

# A button pressed just before a foot touches down or the stamina ring
# closes should count. Only direct player input is eligible. Remember one
# press, preserve its intent and never turn holding Space to glide into
# another jump. Combat scripts and click-to-travel do not enqueue actions.
const INPUT_GRACE=.137
var waiting_for=""
var waiting_until=.0
var waiting_aim=Vector2.ZERO

func clear_input():
    waiting_for=""
    waiting_until=.0
    waiting_aim=Vector2.ZERO

func wants_landing()->bool:
    return b.glide or b.jumps>=1+int(form.feet=="springs")+int(instinct("bound"))

func press_movement(action:String,direction=Vector2.ZERO):
    if dive.active:
        dive.act(self,action,direction)
        return
    if tailwind.active:
        if action=="jump":tailwind.flap(self)
        return
    if action not in ["jump","dash"]:return
    clear_input()
    if down or duet or special.running("pounce") or b.rest>.36:return
    var gate=maxf(b.stun,trial.get("countdown",.0))
    if action=="dash":gate=maxf(gate,cooldown.dash)
    var landing=action=="jump" and wants_landing()
    if gate>INPUT_GRACE or (landing and b.vy>0.):return
    started=true
    var aim=direction.normalized() if direction.length_squared()>.0121 else Wild.dir(player.yaw)
    if gate>.0 or landing:
        waiting_for=action
        waiting_until=clock+INPUT_GRACE
        waiting_aim=aim
    else:
        apply_movement(action,aim)

func apply_movement(action:String,aim:Vector2):
    var motion=auto_walk
    auto_walk=aim
    cancel_route()
    act(action)
    auto_walk=motion

func check_input():
    if not waiting_for:return
    if down or duet or clock>waiting_until or b.rest>.36 or special.running("pounce"):
        clear_input()
        return
    if b.stun>.0 or trial.get("countdown",.0)>.0:return
    if waiting_for=="jump" and wants_landing():return
    if waiting_for=="dash" and cooldown.dash>.0:return
    var action=waiting_for
    var dir=waiting_aim
    clear_input()
    apply_movement(action,dir)

func near_ground()->bool:
    if not aloft:return true
    toast("Land first   ·   Release glide to descend","feather",ICE)
    return false

# Time spent in a duet freezes field cooldowns. An immediate retry
# should only ever reopen the same conversation, without a fresh gift.
var last_singer=""
func retry_song(action:String):
    if action not in ["offer","sing"] or not last_singer:return
    if ranges.job or trial or epic.active or prowl.active or command or route:return
    var a=selected if selected else focus
    if a.get("id")!=last_singer or not is_same(actors.get(last_singer),a):return
    if not live(a) or a.tame<=0. or a.ally or player.pos.distance_to(a.pos)>use_range(a,"sing"):return
    interact(a,"sing")

func act(action:String):
    if dive.active:
        dive.act(self,action)
        return
    if action=="dive":
        dive.enter(self)
        return
    if tailwind.active:
        if action in ["jump","technique"]:tailwind.flap(self)
        elif action=="use":tailwind.end(self)
        return
    if aloft and action in ["bite","offer","sing","use","technique","call"] and not near_ground():return
    if down or action=="pack" and not orders.option(self):return
    started=true
    if not duet.is_empty() or trial.get("countdown",0.)>0. or b.stun>0 or b.rest>.36:return
    if special.running("pounce") and action in ["dash","jump","bite","sing","offer","use"]:return
    if special.running("brace") and action in ["dash","jump","bite"]:special.action=""
    if nacre.active and action in ["use","sing","hail"]:
        nacre.tap(self)
        return
    if action!="bite" and cooldown.get(action,0.)>0:
        retry_song(action)
        return
    if prowl.active and action in ["jump","dash","technique","call","pack","hail"]:prowl.stop()
    # context() drops a subject that just left the field. Keep its identity
    # for this press so a different animal never receives the intended gift.
    var chosen=selected
    context()
    if epic.active:
        if action=="bite":attack();return
        if action in ["sing","offer","use"]:
            if action=="use" and near.get("tag")=="food":interact(near);return
            epic.echo(self,action=="offer")
            return
    if action in ["hail","sing"]:
        match ranges.job.get("type"):
            "hush":
                ranges.Games.answer(self,ranges.job)
                return
            "stray":
                ranges.Games.call_young(self,ranges.job)
                return
            "passage":
                ranges.passage.call_family(self)
                return
    match action:
        "use":
            if prowl.active:
                # A second animal may have left range since the prompt.
                # Never convert a quiet selection into a walk or a song.
                prowl.switch(self)
                return
            if not near.is_empty():interact(near);return
            if not selected.is_empty():interact(selected);return
            var food=closest_food(5.4)
            if not food.is_empty():interact(food);return
            if live(nearby):interact(nearby);return
            toast("Move closer or use Sense to look for tracks","sense",ICE)
        "hail":
            if outing.active and outing.hail(self):return
            if tidebells.present and tidebells.breach.hail(self,tidebells):return
            if not sky.hail(self) and not Legacies.truce(self) and not coldlight.hail(self):contact_call.hail(self)
        "call":invoke_call()
        "pack":orders.action(self)
        "technique":special.invoke(self)
        "cycle":special.cycle(self)
        "jump":
            var extra=form.feet=="springs"
            if wants_landing():return
            b.vy=(5.34 if b.swim else 8.15 if extra else 6.64)*(1.108 if has("grazer") else 1.)
            if b.swim and b.jumps==0 and has("skerry"):player.stamina=minf(100.,player.stamina+8.)
            b.jumps+=1
            b.jump=maxf(.015,b.jump)
            sound("hop",1.197 if b.jumps==2 else 1.)
            pop(player.pos,"splash" if b.swim else "dust",6,.12)
        "dash":
            var racing=trial.get("site")=="tide"
            if not racing:
                if player.stamina<17:
                    toast("Catch your breath","bolt",GOLD)
                    return
                player.stamina-=17
            b.dash_yaw=Wild.aim(auto_walk) if auto_walk.length()>.11 else player.yaw
            b.dash=.291
            if not racing:Legacies.lift(self)
            if not aloft and instinct("retort"):
                for enemy in animals:
                    if enemy.ally or not enemy.mode in ["lunge","windup"]:continue
                    var delta=player.pos-enemy.pos
                    if delta.length()>4.1+enemy.size or absf(angle_difference(enemy.yaw,Wild.aim(delta)))>1.083:continue
                    if enemy.mode=="windup" and enemy.timer>.392:continue
                    b.riposte=4.
                    float_text(player.pos,"Counterbite",GOLD)
                    sound("whoosh",1.4)
                    break
            for group in ranges.flocks:
                if group.flee_time<=0. and player.pos.distance_squared_to(group.mid)<48.:ranges.scatter(self,group)
            b.immunity=maxf(b.immunity,.391)
            cooldown.dash=recovery.dash*(.49 if b.swim and form.back=="fins" else 1)
            ring(player.pos,ICE,1.82,.294)
            pop(player.pos,"splash" if b.swim else "dust",12,.25)
            sound("dash")
        "sense":
            cooldown.sense=recovery.sense
            scanned=sense_duration
            ring(player.pos,ICE,sense_range,1.416)
            pop(player.pos,"spark",11,1.3)
            sound("sense")
            if not epic.found:epic.reveal(self)
            elif epic.visible_clue and epic.eligible(self) and player.pos.distance_to(epic.BANK)<sense_range:epic.reveal(self)
        "bite":attack()
        "sing","offer":
            var target:Dictionary
            if action=="offer" and ranges.job.get("type") in ["defend","passage"]:
                target=closest_beast(400.,"raider")
                if target.is_empty():return
            elif prowl.active and prowl.subject and prowl.learned and live(prowl.subject):
                target=prowl.subject
            elif command=="track" and destination.get("tag")=="animal":
                # Follow the trail to its normal observation distance. A
                # remote gift must never charge into a hunter or feed a bystander.
                if not is_same(tracked_animal(waypoint.get("actor_id")),destination):
                    toast("The trail has gone cold","paw",GOLD)
                    return
                if player.pos.distance_to(destination.pos)>11.:
                    toast("Follow the trail a little closer","paw",GOLD)
                    return
                target=destination
            elif chosen.get("tag")=="animal":
                if not is_same(chosen,selected) or not is_same(actors.get(chosen.id),chosen) or chosen.ally:
                    toast("Choose another wild creature","paw",GOLD)
                    return
                target=chosen
            else:
                target=focus if live(focus) and not focus.ally and player.pos.distance_to(focus.pos)<11 else closest_beast(9.64,"wild")
            if not target.is_empty():interact(target,action)
            elif action=="offer":toast("Find a wild creature to share fruit with","fruit",GOLD)
            else:
                free_song()
                toast("Sing near an animal to learn its call","sing",PINK)

# A stored sunfruit can go to a hungry player or be kept for a friend.
# It already paid its discovery, healing and DNA rewards when harvested.
func snack_size()->int:
    return 27+(10 if has("puffle") else 0)+(9 if fitted("proboscis") else 0)+(8 if wanderer_gift("leviathan") else 0)

func can_snack()->bool:
    return not dive.active and not tailwind.active and player.fruits>0 and player.food<99. and not down and not trial and not duet and battle<=0. and not epic.music and b.stun<=.0 and b.eat<=.0

func snack()->bool:
    if not can_snack():return false
    started=true
    player.fruits-=1
    var amount=minf(100.-player.food,float(snack_size()))
    player.food+=amount
    b.eat=.612
    b.happy=.4
    pop(player.pos,"crumb",13,.61)
    sound("eat",rng.randf_range(.923,1.064))
    float_text(player.pos,"+%d food"%roundi(amount),GOLD,2.19)
    save()
    return true

const FIRST_MEALS=3
const APPETITE=70.

func consume(f:Dictionary):
    if f.timer>0:return
    reached_object(f)
    if f.type=="quill":ranges.tracks.feather(self,f);return
    b.eat=.612
    pop(f.pos,"crumb",16,.68)
    if f.type=="fossil":
        f.timer=INF
        if f.id in p.fossils:return
        p.fossils.append(f.id)
        gain(((9 if form.tail=="lantern" else 6)+(3 if feeding("nut") else 0))*(2 if instinct("tracker") else 1)+(2 if has("scoria") else 0)+(3 if skill("scholar") else 0),f.pos)
        toast("Fossil unearthed   ·   %d of %d"%[p.fossils.size(),fossil_count],"shell")
        sound("dig")
        pop(f.pos,"stars",18,.83)
        ring(f.pos,SAGE,2.36)
    else:
        var meat=f.type=="meat"
        if meat and feeding("borer"):player.stamina=100.
        var berry=f.type=="berry"
        var fruit=f.type=="sunfruit"
        var beak=fruit and form.mouth=="beak"
        f.timer=INF if meat else 48. if fruit else 65.
        orchard.regrow(f)
        # A meal teaches the body something only while it needs feeding. The
        # island regrows fruit all day, so a full stomach must not pay.
        var nourishing=p.eaten<FIRST_MEALS or player.food<APPETITE
        player.food=minf(100.,player.food+(8 if wanderer_gift("leviathan") else 0)+(47 if meat else (24 if has("tallow") else 19) if berry else 27)+(10 if fruit and has("puffle") else 0)+(9 if not meat and fitted("proboscis") else 0)+(6 if not meat and skill("forage") else 0))
        heal((25 if meat else 42 if berry else 24 if beak else 12)+(10 if not meat and instinct("fruit") else 0),true)
        if fruit:
            if outing.active:outing.forage(self,f)
            p.eaten+=1
            player.fruits=mini(9,player.fruits+(2 if instinct("fruit") else 1))
            if p.eaten==1:toast("Saved a sunfruit to offer as a gift","fruit",GOLD)
        if nourishing:gain((4 if meat else 3 if berry or beak else 2)+(3 if meat and fitted("maw") else 1 if fruit and fitted("beaklet") else 0),f.pos)
        sound("eat",rng.randf_range(.904,1.123))
        if berry:
            b.immunity=2.241
            player.stamina=100.
            ring(player.pos,Color("db9cf5"),2.58,.816)
    checkpoint()
    save()

func rest():
    if battle>0:
        toast("Escape danger before resting","alert",RED)
        return
    if not can_edit or not at_nest():return
    reached_object(nest)
    b.rest=1.24
    b.safe=9.
    p.cairn_cover=has("cairn")
    player.health=float(health_max)
    player.food=100. if p.nursery else maxf(84.,player.food)
    player.stamina=100.
    orders.recovering.clear()
    for a in party:a.hp=fauna[a.kind].health
    pop(player.pos,"heal",21,1.086)
    sound("rest")
    ring(nest.pos,SAGE,4.13)
    if family_count:
        if p.lessons:outing.cue_home(self)
        else:sound("friendly",1.24,.52,nest.pos)
    if gift_ready and player.fruits<9:
        p.gatherDay=days
        player.fruits+=1
        pop(nest.pos,"hearts",7,1.28)
        toast("Your yearlings brought you a sunfruit","fruit",GOLD)
    elif gift_ready:toast("Pouch full   ·   A sunfruit is waiting here","fruit",GOLD)
    else:toast("Fully rested and fed" if p.nursery else "Health and stamina restored","heart")
    save()
    if rank>=2 and not next_upgrade().is_empty():emit("home")

func free_song():
    b.sing=.773
    cooldown.sing=recovery.sing
    ring(player.pos,PINK,voice_range,.95)
    pop(player.pos,"music",6,1.5)
    Calls.utter(self,player,.821)
    if form.back=="petals" and cooldown.heal<=0:
        heal(29,true)
        for a in party:
            if a.pos.distance_to(player.pos)<voice_range:a.hp=minf(a.hp+29,fauna[a.kind].health)
        cooldown.heal=12.

func needs_gift(a:Dictionary,answering:bool)->bool:
    if a.kind in p.friendships:return false
    return a.role=="giant" or fauna[a.kind].temper=="hunter" and form.crown!="antlers" and not answering

# Only show the extra shortcut when it makes the gift described by
# the context line. A separate selection or recent focus can own R.
func offer_hint(a:Dictionary)->bool:
    if Skills.charm_gap(self,a):return false
    if a.ally or a.has("crossing") or a.has("meeting"):return false
    if ranges.job.get("type") in ["defend","passage"]:
        return a.has("ambush") and is_same(a,closest_beast(400.,"raider"))
    if a.role in ["young","raider"] or a.kind in p.friendships or a.tame>0.:return false
    if prowl.active and prowl.subject and prowl.learned and live(prowl.subject):return is_same(a,prowl.subject)
    if command=="track":return false
    if selected.get("tag")=="animal":return is_same(a,selected)
    if live(focus) and not focus.ally and player.pos.distance_to(focus.pos)<11.:return is_same(a,focus)
    return is_same(a,nearby) and player.pos.distance_to(a.pos)<9.64

func gift_cost(a:Dictionary)->int:
    return 2 if a.role=="giant" else 1

func has_gift(a:Dictionary)->bool:
    if player.fruits>=gift_cost(a):return true
    toast("A giant needs two sunfruit" if a.role=="giant" else "Eat a sunfruit to save a gift","fruit",GOLD)
    return false

func offer(a:Dictionary):
    if a.role=="raider":ranges.distract(self,a);return
    if a.boss:
        toast("Leave this challenge to try a peace offering","heart",GOLD)
        return
    if a.tame>0:sing_to(a);return
    if refuses(a) or not has_gift(a):return
    player.fruits-=gift_cost(a)
    a.tame=29.
    calm(a)
    a.timer=4.5
    cooldown.offer=.719
    pop(a.pos,"hearts",7,1.25)
    sound("eat")
    float_text(a.pos,"Calmed",PINK)
    save()
    sing_to(a)

# Say what is missing before any fruit is spent.
func refuses(a:Dictionary)->bool:
    var gap=Skills.charm_gap(self,a)
    if not gap:return false
    var info=fauna[a.kind]
    toast("%s is level %d   ·   Your Charm is %d"%[info.name,Skills.level(info),Skills.charm(self)],"lock",GOLD)
    if a.id!=refused:
        refused=a.id
        toast("Level up, fit voice parts or learn Kinship skills","sing",PINK)
    return true

var refused=""

func calm(a:Dictionary):
    a.aggro=0.
    a.venom=0.
    a.prey=""
    a.mode="idle"
    a.telegraph=""
    a.charging=0.
    a.fatigue=0.
    a.tell_left=0.
    a.hit_cd=0.

func sing_to(a:Dictionary):
    if not duet.is_empty() or not trial.is_empty() and trial.target.get("id")!=a.id:return
    var info=fauna[a.kind]
    if a.boss and a.tame<=0:
        toast("Dodge the charge and jump the shockwave","alert",GOLD)
        return
    if a.role=="raider":ranges.distract(self,a);return
    if a.role=="young" or refuses(a):return
    var answering=prowl.match_call(self,a)
    if not a.boss and a.tame<=0:
        if needs_gift(a,answering):
            offer(a)
            return
        if a.aggro>0 and form.crown!="antlers":
            toast("Offer fruit to calm an angry animal","fruit",GOLD)
            return
    calm(a)
    a.mode="bond"
    a.yaw=Wild.aim(player.pos-a.pos)
    a.pace=0.
    a.weight=0.
    player.yaw=Wild.aim(a.pos-player.pos)
    free_song()
    p.met=maxi(p.met,1)
    announce(a.kind)
    checkpoint()
    var length=maxi(2,int(info.notes)-(1 if form.crown=="antlers" else 0))
    var rounds=3 if a.boss else 2 if info.notes>=5 else 1
    start_song(a,info.name,maxi(length-rounds+1,2),rounds)
    if answering:
        duet.chances+=1
        duet.listening=true
        prowl.stop(true)

func start_song(a:Dictionary,title:String,length:int,rounds:int):
    last_singer=""
    if outing.active:outing.leave(self,false)
    if nacre.active:nacre.cancel()
    greeting.end()
    contact_call.clear()
    coldlight.clear()
    b.erase("vocal")
    if a:a.erase("vocal")
    var token=-1 if a.is_empty() else (Wild.book.species.size()+int(a.kind.trim_prefix("herd")) if a.kind in stock.introduced else Wild.book.species.find(a.kind))
    cancel_route()
    selected={}
    duet={"animal":a,"title":title,"notes":Journal.melody(token,length,0),"heard":0,"reply":0,"mistakes":0,
        "chances":2+special.duet_bonus(self,a)+(2 if instinct("mimic") else 0)+(1 if skill("ear") else 0)+(1 if form.tail=="plume" else 0)+(1 if has("pipkin") else 0)+(1 if Wild.settings.difficulty=="Story" else 0),
        "round":1,"rounds":rounds,"timer":.648,"phase":"listen","key":-1,"flash":0.,"token":token,
        "speed":Journal.beat(token,0,length,0),"wrong":-1,"pending":-1,
        "last_note":-1.,"interval":.0,"accents":[],"in_sync":false,
        "voice":a.kind if a else "grove","earned":false}
    b.moving=0.
    b.speed=0.
    b.dash=0.
    b.sprint=false
    b.stun=0.
    b.hurt=0.
    b.glide=false
    b.peace=2.5
    if not a.is_empty():emit("face",{"at":a.pos,"duration":.631,"duo":true})

func replay():
    var d=duet
    if d.is_empty() or d.phase in ["cheer","oops"]:return
    d.phase="listen"
    d.heard=0
    d.key=-1
    d.reply=0
    d.timer=.29
    reset_phrase(d)
    sound("tap")

# Echoes work at any speed. Hitting the rhythm adds a second harmony and
# a one-time field discovery. Time starts with the player's own first note.
const EARLY_NOTE=.135
const CADENCE_REWARD=5

func reset_phrase(d:Dictionary):
    Calls.end_phrase(self,d)
    d.pending=-1
    d.last_note=-1.
    d.interval=.0
    d.accents=[]
    d.in_sync=false

static func rhythm_window(beat:float)->float:
    return maxf(.105,beat*.22)+.000001

func answer(key:int):
    var d=duet
    if not d or key<0 or key>2:return
    if d.phase=="listen" and d.heard==d.notes.size() and d.timer<=EARLY_NOTE and d.pending==-1:
        # A small anticipation on the first answer is common. Do not
        # penalise a stray click while the other animal is still singing.
        if key==d.notes[0]:d.pending=key
        return
    if d.phase!="echo":return
    d.key=key
    d.flash=.26
    if key==int(d.notes[d.reply]):
        var time_ok=d.last_note>=0. and absf(clock-d.last_note-d.interval)<=rhythm_window(d.interval)
        d.in_sync=time_ok
        d.accents.append(time_ok)
        d.last_note=clock
        d.interval=Journal.beat(d.token,d.reply,d.notes.size(),d.round-1)
        Calls.sing(self,d,key,true,d.interval,time_ok)
        ring(player.pos,Journal.TONES[key],1.841,.529)
        pop(player.pos,"music",2,1.61)
        b.sing=.431
        d.reply+=1
        if d.reply>=d.notes.size():
            d.phase="cheer"
            d.timer=.911
            if d.notes.size()>=2 and d.accents.count(true)==d.notes.size()-1:
                d.earned=true
            b.happy=.9
            if not d.animal.is_empty():pop(d.animal.pos,"hearts",7,d.animal.size*1.61)
    else:
        sound("lost",1.17)
        d.mistakes+=1
        d.last_note=-1.
        d.in_sync=false
        d.phase="oops"
        d.timer=.711

func leave_song(failed=false):
    if duet.is_empty():return
    if not duet.animal.is_empty():
        last_singer=duet.animal.id
        duet.animal.mode="idle"
        duet.animal.timer=3.173
        duet.animal.tame=10.
    Calls.end_phrase(self,duet)
    duet={}
    b.peace=3.1
    b.immunity=1.
    if trial:
        # This singer disappears with its trial. Bring back the actual
        # choice after a miss. A voluntary exit always stays in the field.
        var site=trial.site
        stop_trial(false)
        if failed:emit("trial",{"site":site})
    elif failed:toast("The call slipped away. Sing to try again.","sing",GOLD)

func update_song(dt:float):
    var d=duet
    d.timer-=dt
    d.flash=maxf(0.,d.flash-dt)
    if not d.animal.is_empty():d.animal.sing=maxf(0.,d.animal.sing-dt)
    if d.timer>0.:return
    match d.phase:
        "listen":
            if d.heard>=d.notes.size():
                d.phase="echo"
                d.key=-1
                d.reply=0
                if d.pending!=-1:
                    var queued=d.pending
                    d.pending=-1
                    answer(queued)
                else:sound("turn")
                return
            d.key=d.notes[d.heard]
            d.speed=Journal.beat(d.token,d.heard,d.notes.size(),d.round-1)
            d.heard+=1
            d.flash=.394
            d.timer=d.speed
            var sender=sites.grove if d.animal.is_empty() else d.animal
            Calls.sing(self,d,d.key,false,d.speed)
            if not d.animal.is_empty():d.animal.sing=.45
            ring(sender.pos,Journal.TONES[d.key],1.861,.571)
            pop(sender.pos,"music",3,d.animal.size*1.61 if not d.animal.is_empty() else 2.54)
        "oops":
            if d.mistakes>=d.chances:leave_song(true);return
            d.phase="echo"
            d.key=-1
        "cheer":
            p.songBest=maxi(p.songBest,d.notes.size())
            if d.round<d.rounds:
                d.round+=1
                d.phase="listen"
                d.reply=0
                d.heard=0
                d.timer=.521
                d.key=-1
                reset_phrase(d)
                d.notes=Journal.melody(d.token,d.notes.size()+1,d.round-1)
                sound("chime")
                return
            duet={}
            p.songs+=1
            if d.earned and not d.voice in p.cadences:
                p.cadences.append(d.voice)
                gain(CADENCE_REWARD,Vector2.INF,false)
                record("Matched the rhythm of "+d.title,"music")
                toast("Matched the rhythm   ·   +%d DNA"%CADENCE_REWARD,"music",GOLD)
                save()
            if not d.animal.is_empty():bond(d.animal)
            if not trial.is_empty():trial_success()
            if skill("chorus"):
                heal(health_max,true)
                for ally in party:ally.hp=float(fauna[ally.kind].health)
            b.happy=1.743
            b.peace=4.5
            battle=0.

func bond(a:Dictionary):
    var info=fauna[a.kind]
    var fresh=not a.kind in p.friendships
    if fresh:
        p.friendships.append(a.kind)
        learn_from(a.kind)
        gain(4+3*Skills.level(info)+(4 if instinct("mimic") else 0)+(3 if skill("welcome") else 0),a.pos)
        record("Befriended "+info.name,"heart")
    ranges.reveal(self,a,"Befriended")
    p.friends+=1
    Nemesis.settle(self,a,"bond")
    a.mode="idle"
    a.timer=3.67
    a.sing=.742
    a.tame=0.
    a.boss=false
    sound("duet")
    pop(a.pos,"hearts",17,.87*a.size)
    ring(a.pos,PINK,3.174,.942)
    if not has(a.kind) and party.size()<pack_limit:join(a)
    else:toast("New friend   ·   "+info.name if fresh else "You answered the call","heart",PINK)
    for other in animals:
        if other.kind==a.kind and not other.ally and other.mode!="dead":
            calm(other)
            other.tame=49.
    checkpoint()
    save()


func shielding_nest(a:Dictionary)->bool:
    return a.has("meeting") or ranges.job.get("type")=="defend" and a.role=="wild" and a.den==ranges.job.id

func legal(a:Dictionary)->bool:
    return live(a) and a.get("tag")=="animal" and not shielding_nest(a) and not a.has("crossing") and a.role!="young" and not a.ally and (trial.is_empty() or a.id==trial.target.get("id"))

func attack(target:Dictionary={}):
    if aloft:return
    if epic.active:epic.bite(self);return
    if not duet.is_empty() or trial.get("site")=="tide":return
    if cooldown.bite>0:
        if cooldown.bite<.241:b.bite_queue=.282
        return
    b.bite_queue=0.
    var hit=target
    if not hit and prowl.active and legal(prowl.subject) and prowl.ambush(self,prowl.subject):hit=prowl.subject
    if ranges.job.get("type")=="defend" and not legal(hit):hit=closest_beast(400.,"raider")
    if not hit and ranges.job.get("phase") in ["guard","lead"] and ranges.job.type=="passage":
        hit=ranges.job.hunter
    if not legal(hit):
        if legal(focus) and player.pos.distance_to(focus.pos)<=use_range(focus,"bite"):hit=focus
        else:
            var d=9.2
            for a in animals:
                if not legal(a):continue
                var dist=player.pos.distance_to(a.pos)
                if dist<d:hit=a;d=dist
    if legal(hit) and player.pos.distance_to(hit.pos)>use_range(hit,"bite"):
        approach(hit.pos,hit,"bite")
        return
    b.bite=.418
    cooldown.bite=.49 if b.swim and feeding("croc") else recovery.bite
    sound("bite")
    if not legal(hit):
        pop(player.pos+Wild.dir(player.yaw)*1.1,"dust",4,.86)
        toast("Get closer to bite","target",GOLD)
        return
    cancel_route()
    focus=hit
    encounter_time=4.834
    selected={}
    player.yaw=Wild.aim(hit.pos-player.pos)
    if guardian and hit.boss and not guardian.exposed:
        # A bite against shell can chip it, but does not draw blood or
        # consume the counter saved for an opening.
        strike(hit,power)
        return
    b.combo+=1
    var shear=feeding("shears") and b.combo%3==0
    if shear:pop(hit.pos,"sparks",7,.7)
    var force=power*(1.75 if shear else 1.)
    if b.riposte>0.:
        b.riposte=.0
        force*=2.
        ring(hit.pos,GOLD,1.97,.4)
    if prowl.ambush(self,hit):
        force*=(1.66 if night and instinct("slip") else 1.37)*(1.25 if skill("stalk") else 1.)
        float_text(hit.pos,"Ambush",GOLD,hit.size*1.89)
    elif night and instinct("slip") and hit.hp>=fauna[hit.kind].health and hit.aggro<=0.:
        force*=1.5
    if prowl.active:prowl.stop()
    if b.combo%3==0 and has("sable"):force+=6.
    strike(hit,force)
    if wanderer_gift("redwind"):player.stamina=minf(100.,player.stamina+6.)
    if form.mouth=="fangs" or has("cinder"):heal((5 if form.mouth=="fangs" else 0)+(3 if has("cinder") else 0),true)
    if form.tail=="club" and b.combo%3==0:
        ring(player.pos,GOLD,3.387,.467)
        for other in animals:
            if other.id!=hit.id and legal(other) and other.pos.distance_to(player.pos)<3.4:strike(other,power*.81)

func strike(a:Dictionary,amount:float,source:String="bite"):
    if a.mode=="dead" or a.ally or a.role=="young" or a.has("crossing") or shielding_nest(a):return
    var info=fauna[a.kind]
    var guarded=guardian and a.boss
    var factor=1.361 if a.mode=="rest" or a.asleep else 1.
    if guarded:
        if not guardian.exposed and source in ["dash","bite","spit"]:
            guardian.impact(self,a)
        factor=guardian.damage_scale(source)
    # A companion fights at its own strength. Your jaws only get through
    # a hide that you have grown strong enough to break.
    var gap=Skills.might_gap(self,a) if source!="ally" else 0
    if gap:
        factor*=Skills.bite_scale(gap)
        toast("%s is level %d   ·   Your Might is %d"%[info.name,Skills.level(info),Skills.might(self)],"shield",GOLD)
    elif source=="bite" and not guarded and skill("finish") and a.hp<info.health/3.:factor*=1.4
    var grudge=Nemesis.same(self,a)
    if grudge:factor*=Nemesis.hide(p)
    var loss=roundi(amount*factor)
    if (gap or grudge) and amount>0.:loss=maxi(1,loss)
    if a.has("ambush"):loss=mini(loss,int(a.hp)-1)
    if loss<=0:return
    a.hp-=loss
    a.pain=.324
    a.aggro=9.14
    a.prey="player"
    a.tame=0.
    a.asleep=false
    battle=maxf(battle,3.84)
    float_text(a.pos,"−"+str(loss),Color("d1a2ff") if source=="venom" else GOLD,a.size*1.831)
    pop(a.pos,"hit",3 if source=="venom" else 9,.741*a.size)
    if source in ["bite","dash"] and (not guarded or guardian.exposed):
        p.met=maxi(1,p.met)
        announce(a.kind)
        if form.tail=="sting" or fitted("bladder"):
            a.venom=4.11 if form.tail=="sting" else 2.11
            a.venom_tick=minf(1.,a.venom_tick) if a.venom_tick>0. else 1.
        if a.role=="migrant" and ranges.flocks[a.band].flee_time<=0:ranges.scatter(self,ranges.flocks[a.band])
        if not a.boss:
            var force=5.6 if source=="dash" or form.mouth=="tusks" else 1.32
            a.knock=(a.pos-player.pos).normalized()*force/maxf(1.,a.size)
            if a.mode not in ["windup","lunge","rest"]:
                a.mode="flee" if info.temper=="gentle" else "alert"
                a.timer=2.211 if a.mode=="flee" else .213
        sound("chomp",rng.randf_range(.91,1.084))
        emit("shake",{"force":.076})
        emit("impact",{"time":.105 if a.hp<=0 else .045})
    if a.hp<=0:defeat(a)
    elif guarded and guardian.phase==1 and a.hp<=info.health*Guardian.HALF_HEALTH:
        guardian.second_phase(self,a)

# Parts come from the island. Meeting an animal on its own terms, or on
# yours, shows you how its body works.
func learn_from(kind:String):
    var before=player.get("taught",[])
    player.taught=Parts.lessons(p)
    var fresh=player.taught.filter(func(id):return id not in before and id not in player.owned)
    if fresh:toast("%s taught you %d part%s   ·   Half price in the builder"%[fauna[kind].name,fresh.size(),"" if fresh.size()==1 else "s"],"dna",GOLD)

func meat_at(a:Dictionary):
    total_bodies+=1
    foods.append({"pos":a.pos,"tag":"food","type":"meat","id":"m"+str(total_bodies),"angle":a.yaw,
        "timer":0.,"temporary":true,"size":clampf(a.size,.79,1.191),"life":72.})

func credit_hunt(a:Dictionary,after_dark:bool)->int:
    var known_prey=a.kind in p.rivals
    p.defeated+=1
    ranges.reveal(self,a,"Defeated")
    if after_dark:p.nightHunts+=1
    if not a.kind in p.rivals:
        p.rivals.append(a.kind)
        learn_from(a.kind)
    var info=fauna[a.kind]
    # The first hunt teaches the most. After that a carcass is mostly food.
    var reward=3+3*Skills.level(info)
    if known_prey:reward=ceili(reward*.25)
    gain(reward,a.pos)
    record("Hunted "+info.name,"claw")
    meat_at(a)
    return reward

func defeat(a:Dictionary):
    flock_revision+=1
    a.hp=0.
    a.mode="dead"
    a.timer=68.
    a.dead_time=0.
    a.pace=0.
    a.venom=0.
    a.aggro=0.
    a.prey=""
    a.telegraph=""
    toast(fauna[a.kind].name+" defeated","claw",GOLD)
    sound("win",1.18,.689)
    battle=.978
    focus={}
    # A raid is a single encounter. Only grant meat and hunt rewards at
    # the end, so abandoning the clutch cannot keep paying the first kill.
    if a.role=="raider":
        a.after_dark=night
        return
    credit_hunt(a,night)
    Nemesis.settle(self,a,"beaten")
    if a.boss and trial.get("target",{}).get("id")==a.id:trial_success()
    checkpoint()
    save()

# Ephemeral descriptions for the two recovery panels. Neither is part of a save.
var rescue_note={}
var race_result={}

func damage(amount:float,kind:String,origin:Vector2=Vector2.INF):
    if b.immunity>0 or down or not duet.is_empty():return
    var hungry=kind=="hunger"
    if not hungry and (b.safe>0 or b.peace>0 or trial.is_empty() and at_nest()):return
    var scalar={"Story":.547,"Normal":1.,"Wild":1.311}[Wild.settings.difficulty]
    if not hungry and kind in fauna and not trial and not ranges.job and not epic.active:
        scalar*=Skills.wound_scale(maxi(0,Skills.level(fauna[kind])-Skills.might(self)))
    if not hungry and p.nemesis and p.nemesis.kind==kind and Nemesis.same(self,Nemesis.attacker(self,kind,origin)):scalar*=Nemesis.fury(p)
    if skill("stand") and player.health<health_max/3.:scalar*=.75
    var loss=maxi(1,roundi(amount*(1.-armor/100.)*scalar))
    if not hungry and p.cairn_cover and has("cairn"):
        p.cairn_cover=false
        loss=ceili(loss*.5)
        ring(player.pos,SAGE,1.58)
        float_text(player.pos,"Cairnback",SAGE)
    player.health=maxf(0.,player.health-loss)
    b.immunity=.66
    b.hurt=.435
    if not hungry:
        battle=4.
        b.stun=.112
        sound("hurt",rng.randf_range(.948,1.056))
        emit("shake",{"force":.184,"injury":true})
        emit("impact",{"time":.07})
        if origin!=Vector2.INF:
            player.pos=Wild.resolve(player.pos+(player.pos-origin).normalized()*.42,.48,b.y)
    float_text(player.pos,"−"+str(loss),RED,1.73)
    pop(player.pos,"hit",11,.838)
    if player.health<=0:
        if instinct("revive") and days!=p.saved_day:
            p.saved_day=days
            player.health=ceilf(health_max*.5)
            b.immunity=3.
            b.stun=.0
            ring(player.pos,GOLD,5.)
            pop(player.pos,"stars",24)
            sound("grow")
            toast("Second wind   ·   Restored half your health","heart")
            record("Survived with Second wind","heart")
            save()
            return
        rescue_note={"pos":player.pos,"kind":kind,"from":region,"shelter":Shelters.refuge(self,player.pos)}
        # Keep the failed attack while its guardian is still in the world.
        # Only a defeat inside a live combat trial can unlock a rematch.
        if trial.get("site") in ["ember","star"] and not trial.get("peace",false) and trial.get("target",{}).get("kind")==kind:
            rescue_note.site=trial.site
            rescue_note.tell="charge" if trial.target.mode=="lunge" else "wave"
        var toll=Nemesis.claim(self,kind,origin)
        if toll:rescue_note.toll=toll
        down=true
        special.reset()
        ranges.finish(self,false,false)
        stop_trial(false)
        cancel_route()
        near={}
        focus={}
        selected={}
        b.stun=0.
        b.moving=0.
        p.rescued+=1
        sound("death")
        emit("faint")

func settle(at:Vector2):
    gallop.reset()
    dive.reset()
    offering.clear()
    outing.reset()
    prowl.stop(true)
    orders.reunite_after_travel(self,at)
    tailwind.active=false
    clear_input()
    ranges.inlets.pull=.0
    greeting.end()
    contact_call.clear()
    coldlight.clear()
    b.erase("vocal")
    special.reset()
    player.pos=at
    b.y=Wild.floor_at(at)
    b.ground=b.y
    for key in ["jump","air","vy","dash","speed","run","moving","wet"]:b[key]=0.
    b.jumps=0
    b.glide=false
    b.erase("lifted")
    wind.reset(b)
    sky.clear()
    b.swim=Wild.soil(at)<-.249
    region=Wild.habitat(at)

func shelter_rescue()->Dictionary:
    var id=rescue_note.get("shelter","")
    if not down or not id or not id in p.shelters or not Shelters.permanent(self,id):return {}
    return ranges.dens[id]

func recall(rescue=false,use_refuge=false):
    if not rescue and not can_edit:return
    var den=shelter_rescue() if rescue and use_refuge else {}
    _recover(rescue,den)

func can_retry_guardian()->bool:
    var site=rescue_note.get("site","")
    return down and site in ["ember","star"] and site_available(site) and not trial and not duet

func retry_guardian()->bool:
    if not can_retry_guardian():return false
    var site=rescue_note.site
    _recover(true,{},site)
    # Reopen the choice. No attack starts until the player opts in, and
    # a failed challenge never costs the fruit needed for a peaceful duet.
    emit("trial",{"site":site})
    return true

func _recover(rescue:bool,den:Dictionary,site:String=""):
    if epic.present or epic.music:epic.withdraw(self)
    cancel_route()
    ranges.offer={}
    ranges.nearest_den=den
    ranges.pulse=.0
    near={}
    encounter_time=.0
    scanned=.0
    if site:
        var at=sites[site].pos
        settle(at+Vector2(.35,1.52))
        player.yaw=Wild.aim(at-player.pos)
    else:
        settle(Shelters.entrance(self,den) if den else nest.pos)
        player.yaw=Wild.aim(den.pos-player.pos) if den else 2.641
    rescue_note={}
    b.immunity=4.
    b.safe=6.
    b.hurt=0.
    b.bite_queue=0.
    battle=0.
    down=false
    shocks.clear()
    waypoint={}
    selected={}
    focus={}
    player.stamina=100.
    if rescue:
        b.combo=0
        b.sprint=false
        auto_walk=Vector2.ZERO
        sprinting=false
        jump_held=false
        for key in ["bite","stun","riposte","peace","exhausted","rest","gust","eat","sing","poise","breathe","look","lean"]:
            b[key]=.0
        player.health=float(health_max)
        player.food=maxf(player.food,64.)
        if site:
            # Offer the same toolkit on every attempt. The grace period
            # ends when the trial starts, before its first tell.
            for action in cooldown:cooldown[action]=.0
        else:
            player.fruits=maxi(0,player.fruits-1)
            var refuge=den.title if den else "your nest"
            toast("Recovered at "+refuge,"nest",GOLD)
            record("Recovered at "+refuge,"nest")
    orders.reset()
    orders.recovering.clear()
    for i in party.size():
        var a=party[i]
        orders.regroup(self,a,i)
        a.hp=fauna[a.kind].health
        a.knock=Vector2.ZERO
        for key in ["pain","stagger","bite","sing","delay"]:a[key]=.0
    for a in animals:
        if a.mode=="dead":continue
        calm(a)
        a.timer=1.53
    sound("welcome")
    ring(player.pos,SAGE,3.461,.87)
    emit("recenter")
    context()
    save()


func begin_trial(id:String,peace=false)->bool:
    if epic.music:return false
    if not ranges.job.is_empty():return false
    if not id in sites or not site_available(id) or not trial.is_empty() or player.pos.distance_to(sites[id].pos)>4.88:return false
    if not duet.is_empty() or down:return false
    var entry=Wild.book.trials[id]
    var site=sites[id]
    if peace and entry.has("fruit") and player.fruits<entry.fruit:
        toast("Find %d more sunfruit"%(int(entry.fruit)-player.fruits),"fruit",GOLD)
        return false
    cancel_route()
    selected={}
    near={}
    if entry.has("fruit"):reached_object(site)
    else:waypoint={}
    offering.clear()
    special.reset()
    b.safe=0.
    b.peace=0.
    b.stun=0.
    started=true
    orders.reset()
    trial={"site":id,"target":{},"time":0.,"gate":0,"countdown":2.841 if id=="tide" else 0.,"peace":peace,"pledge":0}
    battle=0.
    shocks.clear()
    if id=="grove":
        player.yaw=Wild.aim(site.pos-player.pos)
        start_song({},site.title,3,3)
    elif id=="tide":
        race_result={}
        settle(site.pos)
        replay_tide.begin(self)
        player.yaw=Wild.aim(course[0]-site.pos)
        player.stamina=100.
        cooldown.dash=0.
        emit("face",{"at":course[0],"duration":.743,"duo":false})
        sound("chime")
    else:
        # Recovery immunity applies only while choosing a route. Do not
        # turn the first wave of a rematch into a free counter.
        b.immunity=.0
        var kind=orders.GUARDIANS[id]
        var fwd=site.pos-player.pos
        if fwd.length()<.36:fwd=Wild.dir(player.yaw)
        var at=Wild.resolve(site.pos+fwd.normalized()*(2.15 if peace else 4.49),.923,0)
        var info=fauna[kind]
        var a=make_animal({"kind":kind,"id":"guardian-"+id,"x":at.x,"z":at.y,"seed":orders.GUARDIAN_SEED,"size":info.size,"yaw":Wild.aim(player.pos-at),"timer":1.837})
        trial.target=a
        focus=a
        encounter_time=99.
        announce(kind)
        if peace:
            a.tame=120.
            trial.pledge=int(entry.fruit)
            sing_to(a)
            pop(a.pos,"hearts",12,1.84)
        else:
            a.aggro=120.
            a.prey="player"
            a.mode="roar"
            a.tell_total=a.timer
            a.sing=1.38
            battle=5.52
            sound("roar",.784)
            if Wild.settings.difficulty!="Story":
                guardian=Guardian.new(Wild.settings.difficulty=="Wild")
                guardian.prepare(self,a,true)
            emit("face",{"at":a.pos,"duration":.468,"duo":false})
    return true

func update_trial(dt:float):
    if trial.is_empty():return
    if trial.countdown>0:
        var n=ceil(trial.countdown)
        trial.countdown=maxf(0,trial.countdown-dt)
        if ceil(trial.countdown)!=n:sound("win" if trial.countdown<=0 else "chime")
        return
    trial.time+=dt
    if trial.site=="tide":
        var gate=course[trial.gate]
        if replay_tide.step(self,dt):
            pop(gate,"stars",16,1.661)
            ring(gate,SAGE,2.82,.824)
            sound("ring",.824+trial.gate*.071)
            trial.gate+=1
            cooldown.dash=0.
            if trial.gate>=course.size():
                trial_success()
                return
            emit("face",{"at":course[trial.gate],"duration":.587,"duo":false})
        if trial.time>=(57. if Wild.settings.difficulty=="Story" else 44.):
            race_result={"time":trial.time,"success":false,"gates":trial.gate,"record":false,"delta":.0,"earned":.0,"fresh":false}
            stop_trial(false)
            emit("race_end")
    elif player.pos.distance_to(sites[trial.site].pos)>24.7:
        stop_trial(false)
        toast("You left the clearing. Come back to try again.","flag",GOLD)

func stop_trial(show=true):
    if trial.is_empty():return
    if trial.site=="tide":replay_tide.abandon()
    special.reset()
    Calls.end_phrase(self,duet)
    duet={}
    var a=trial.target
    if not a.is_empty() and a.boss:
        actors.erase(a.id)
        animals.erase(a)
        flock_revision+=1
        a.mode="dead"
    battle=0.
    shocks.clear()
    guardian=null
    trial={}
    focus={}
    cancel_route()
    selected={}
    if show:toast("Trial ended","flag",GOLD)

# The part is permanent. Buying it before the trial recovers its full
# price. Preview and award the same amount on both paths.
func bloom_bonus(entry:Dictionary)->int:
    return 25+(int(Wild.book.parts[entry.part].price) if entry.part in player.owned else 0)

func bloom_label(entry:Dictionary)->String:
    return entry.reward+"   ·   +%d DNA"%bloom_bonus(entry)

func trial_success():
    if trial.is_empty():return
    var id=trial.site
    var entry=Wild.book.trials[id]
    var site=sites[id]
    var old_time=p.bestTime
    var record_time=id=="tide" and replay_tide.finish(self)
    var fresh=id not in p.blooms
    if fresh:p.suggested_trial=""
    var reward=bloom_bonus(entry) if fresh else 5
    var note=bloom_label(entry) if fresh else ""
    var new_part=fresh and not entry.part in player.owned
    if fresh:
        p.blooms.append(id)
        if new_part:
            player.owned.append(entry.part)
            # Starfall already offers a wing fitting before the flight home.
            if id!="star":emit("bloom_part",{"site":id})
        else:
            var part=Wild.book.parts[entry.part]
            toast("%s already owned   ·   %d DNA refunded"%[part.title,int(part.price)],"dna")
        if trial.pledge:player.fruits=maxi(0,player.fruits-trial.pledge)
    else:
        note="New best   ·   %.2f s"%p.bestTime if record_time else "%.2f s   ·   Best %.2f s"%[trial.time,p.bestTime]
    var event_name="Awakened "+site.title if fresh else "Tide run   ·   %.2f s"%trial.time
    if id=="tide" and p.stage==6 and not p.tideMastered and Journal.mastery_time(trial.time):
        p.tideMastered=true
        reward+=Journal.MASTERY_DNA
        note="Mastery   ·   %.2f s   ·   +%d DNA bonus"%[trial.time,Journal.MASTERY_DNA]
        event_name="Mastered Tide Run   ·   %.2f s"%trial.time
    gain(reward)
    record(event_name,entry.icon)
    targeted=""
    sound("win")
    pop(player.pos,"stars",36,1.41)
    pop(site.pos,"stars",41,2.4)
    ring(site.pos,site.tint,14,1.654)
    heal(health_max)
    player.food=100.
    if id=="tide":
        race_result={"time":trial.time,"success":true,"gates":trial.gate,"record":record_time,
            "delta":trial.time-old_time if old_time>0. else 0.,"earned":reward,"fresh":fresh,"new_part":new_part,"note":note}
    else:banner(site.title+" complete",note,entry.icon)
    stop_trial(false)
    checkpoint()
    save()
    if id=="tide":emit("race_end")
    elif id=="star":toast("Press E at Starfall to fly home","feather",GOLD)


func restart_race()->bool:
    var active=trial.get("site")=="tide"
    if down or duet or epic.music or ranges.job or not site_available("tide"):return false
    if not active and (not race_result or trial):return false
    if active:stop_trial(false)
    settle(sites.tide.pos)
    for i in party.size():orders.regroup(self,party[i],i)
    return begin_trial("tide")

func invoke_call():
    var kind=instinct_call
    if not kind or cooldown.call>0:return
    var tint=Instincts.COLORS[kind]
    var info=Instincts.INDEX[kind]
    match kind:
        "roar":
            var number=0
            for a in animals:
                if a.ally or a.mode=="dead" or a.role=="young" or a.pos.distance_squared_to(player.pos)>81.:continue
                if a.aggro<=0. and not a.boss and a.role!="raider":continue
                a.mode="rest"
                a.telegraph=""
                a.tell_left=.0
                a.timer=1.5 if a.boss or a.role=="giant" else 3.
                a.stagger=a.timer
                a.weight=0.
                a.pace=.0
                if guardian and a.boss:guardian.interrupt(self,a)
                float_text(a.pos,"Staggered",tint)
                number+=1
            if not number:
                toast("Use Thunder near an attacker","voice",tint)
                return
            pop(player.pos,"dust",27)
            ring(player.pos,tint,9.,.603)
        "spring":
            heal(36,true)
            for a in party:
                a.hp=minf(a.hp+36.,fauna[a.kind].health)
                pop(a.pos,"heal",11)
            b.immunity=maxf(2.,b.immunity)
            ring(player.pos,tint,4.7,1.011)
            pop(player.pos,"heal",16)
        "gust":
            b.gust=8.
            b.exhausted=.0
            player.stamina=maxf(26.,player.stamina)
            pop(player.pos,"spark",21)
            ring(player.pos,tint,3.1,.463)
    b.sing=.777
    sound(Instincts.SOUND[kind],1.16,.831)
    float_text(player.pos,info[0],tint,2.46)
    cooldown.call=recovery.call
