extends Node
const Sim=preload("res://simulation/simulation.gd")
const Calls=preload("res://sound/call.gd")
const Archive=preload("res://simulation/archive.gd")
const Stalk=preload("res://simulation/prowl.gd")
var checks=0
var failures=0
var w:Sim
var hunter={}
var calm={}
var dt=1./30.
var spoke=0
var center=Vector2.ZERO
var breeze=Vector2.ZERO
var ear=Vector2.ZERO

func check(ok:bool,label:String):
    checks+=1
    if not ok:
        failures+=1
        push_error("Listening • "+label)

func designate():
    w=Sim.new()
    w.started=true
    # Find clear, level ground on this island for the facing tests.
    for ix in range(11,137,7):
        if center:break
        for iz in range(-112,112,7):
            var point=Vector2(ix,iz)
            var good=Wild.soil(point)>.7
            for i in 24:
                if not good:break
                var other=point+Wild.dir(i*TAU/24.)*7.
                if absf(Wild.soil(other)-Wild.soil(point))>1.3 or Wild.soil(other)<.3 or Stalk.sheltered(point,Wild.soil(point)+1.,other,Wild.soil(other)+1.):
                    good=false
            if good:
                center=point
                break
    check(center!=Vector2.ZERO,"found clearing")
    for a in w.animals:
        if a.role!="wild" or a.boss or a.aero or a.den:continue
        var spirit=w.fauna[a.kind].temper
        if spirit=="hunter" and not hunter:hunter=a
        if spirit=="gentle" and not calm:calm=a
    check(hunter and calm,"residents")
    if not hunter or not calm:return
    print("Study ",center," ",hunter.kind," / ",calm.kind)
    w.animals.assign([hunter,calm])
    w.flock_revision+=1
    w.day=.392
    w.days=1
    breeze=Stalk.drift(w.day,w.days,center)
    ear=breeze.rotated(PI*.5)

func wait_for(seconds:float,quiet=true,direction=Vector2.ZERO,sprint=false):
    for j in roundi(seconds/dt):
        w.update(dt,direction,sprint,false,quiet)
        if w.prowl.phrase:spoke+=1

func pose(a,other,distance:float=3.95,axis=breeze):
    w.prowl.stop(true)
    w.duet={}
    w.battle=.0
    w.down=false
    w.events.clear()
    w.started=true
    w.player.health=w.health_max
    w.cooldown.bite=.0
    w.cooldown.sense=.0
    w.p.friendships.clear()
    for key in ["immunity","bite","rest","safe","dash","sing","eat","stun","hurt","gust","peace"]:w.b[key]=.0
    w.settle(center+axis*distance)
    w.player.yaw=Wild.aim(-axis)
    a.pos=center
    a.home=center
    a.ground=Wild.floor_at(center)
    a.y=a.ground
    a.yaw=Wild.aim(-axis)
    a.mode="idle"
    a.timer=26.
    a.role="wild"
    a.hp=w.fauna[a.kind].health
    a.ally=false
    a.tame=.0
    a.pain=.0
    a.stagger=.0
    a.prey=""
    a.aggro=.0
    a.retreat=.0
    a.scout=19.
    a.erase("vocal")
    a.goal=center
    a.view=.0
    a.telegraph=""
    a.knock=Vector2.ZERO
    other.pos=center+Vector2(-65.,0.)
    other.home=other.pos
    other.mode="idle"
    other.timer=22.
    other.aggro=.0
    other.prey=""
    w.territory_time=.0
    w.awake.assign([a])
    w.cancel_route()
    w.selected={}
    w.focus={}
    w.context()
    w.events.clear()
    spoke=0

func basics():
    var phase=w.prowl
    pose(calm,hunter,5.)
    var previous=w.p.earned
    w.act("sense")
    wait_for(.188)
    check(w.scanned>.0 and w.cooldown.sense>0. and not phase.active,"a tap still senses")
    wait_for(.118,false)
    check(phase.weight==.0 and not phase.held,"a tap ends")
    wait_for(.86)
    check(phase.active and phase.weight>.97 and phase.held>.8,"hold while sense cools")
    check(phase.concealed(calm) and phase.subject==calm,"undetected at back")
    check(not phase.learned and spoke==0,"does not reward instantly")
    var first=phase.progress()
    wait_for(.531,true,ear)
    check(phase.progress()<first and w.b.speed<2.1 and w.b.speed>1.2,"soft gait and break listening")
    wait_for(.28,true,ear,true)
    check(not phase.active and phase.weight<.1 and w.b.sprint and w.b.speed>4.,"running cancels")
    check(w.p.earned==previous,"no discovery by sprint")
    pose(calm,hunter)
    wait_for(.75)
    w.act("jump")
    wait_for(.1)
    check(not phase.active and w.b.jump>.02,"no quiet jumping")
    pose(calm,hunter)
    wait_for(.91)
    w.settle(calm.pos)
    check(not phase.active and not phase.subject and not phase.readings and phase.weight==.0,"travel clears tracking")
    for state in ["swim","stun","battle","epic","trial","passage","down","gliding"]:
        pose(calm,hunter)
        match state:
            "swim":w.b.swim=true
            "stun":w.b.stun=1.
            "battle":w.battle=1.
            "epic":w.epic.present=true
            "trial":w.trial={"site":"star"}
            "passage":w.ranges.job={"type":"passage"}
            "down":w.down=true
            "gliding":w.b.jump=18.
        phase.input(w,.63,true)
        check(not phase.active,"unavailable during "+state)
        w.trial={}
        w.ranges.job={}
        w.epic.present=false

func senses():
    var phase=w.prowl
    pose(hunter,calm,4.47)
    # Begin outside the hunter's normal hearing range.
    w.player.pos=center+9.4*breeze
    wait_for(.67)
    w.player.pos=center+4.47*breeze
    wait_for(.46)
    var r=phase.readings.get(hunter.id,{})
    check(r and r.danger<.65 and r.front<-.95 and phase.concealed(hunter),"wind in face")
    check(hunter.aggro==.0 and hunter.prey=="" and absf(hunter.view)<.02,"hunter does not track")
    wait_for(.21,false)
    check(hunter.aggro>.0 and hunter.prey=="player","release restores hearing")
    pose(hunter,calm,9.36)
    wait_for(.71)
    w.player.pos=center+breeze*4.2
    hunter.yaw=Wild.aim(breeze)
    wait_for(.19)
    check(phase.readings.get(hunter.id,{}).get("cause")=="In sight","glimpse before detection")
    wait_for(.63)
    check(hunter.aggro>.0,"front is unsafe")
    pose(hunter,calm,9.6,-breeze)
    wait_for(.71)
    w.player.pos=center-breeze*4.2
    wait_for(.18)
    var alert_reading=phase.readings.get(hunter.id,{})
    check(alert_reading and alert_reading.cause=="Scent carried" and alert_reading.scent>.93,"wind from behind")
    wait_for(.62)
    check(hunter.aggro>.0,"can smell you")
    pose(hunter,calm,4.3,-breeze)
    phase.wind=breeze
    phase.rain=.0
    var clear=phase.perceive(w,hunter,{},.0)
    phase.rain=1.
    var shower=phase.perceive(w,hunter,{},.0)
    check(shower.danger<clear.danger*.72 and clear.danger>1. and shower.danger<1.,"rain reduces scent")
    var covered=0
    for obj in Wild.island.obstacles:
        if obj.r<.72 or covered>=24:continue
        var at=Vector2(obj.x,obj.z)
        var gap=breeze*(obj.r+1.56)
        if obj.top<maxf(Wild.soil(at-gap),Wild.soil(at+gap))+1.74:continue
        check(Stalk.sheltered(at-gap,Wild.floor_at(at-gap)+1.,at+gap,Wild.floor_at(at+gap)+1.),"solid blocks view")
        covered+=1
    check(covered==24,"trunks and rocks tested")
    var weather=[]
    for i in 480:
        var t=i/480.
        var wind=Stalk.drift(t,2,center)
        check(is_equal_approx(wind.length(),1.) and wind.dot(breeze)>.18,"seasonal airflow")
        for season in 5:weather.append(smoothstep(.536,.978,Stalk.sky(t,season+1)))
    check(weather.min()==.0 and weather.max()>.9,"clearings and storms")

func map_arrival():
    # Travel from the map, using the normal movement and wildlife clocks.
    for row in [[calm,hunter,"voice",5.65,6.25],[calm,hunter,"paw",3.9,4.4],[hunter,calm,"voice",10.3,10.85]]:
        var a=row[0]
        pose(a,row[1],12.34)
        var pin=w.Locations.animal_at(w,a)
        pin.icon=row[2]
        w.chart_point(pin,true)
        for i in 90:
            if not w.command:break
            w.update(.05,Vector2.ZERO,true)
        var gap=w.player.pos.distance_to(a.pos)
        check(gap>row[3] and gap<row[4] and not w.route and w.focus==a and not w.duet and not a.aggro,"map stop for "+a.kind+" "+pin.icon)

func memories():
    var phase=w.prowl
    var signature={}
    var times=[]
    for frequency in [17,30,60,90]:
        dt=1./frequency
        pose(calm,hunter,3.45)
        if frequency in [17,30]:
            var mark=w.Locations.animal_at(w,calm)
            if frequency==17:mark.icon="voice"
            w.chart_point(mark,false)
        var previous=w.player.dna
        var elapsed=.0
        for i in int(9.*frequency):
            w.update(dt,Vector2.ZERO,false,false,true)
            elapsed+=dt
            if phase.learned:break
        var value=phase.readings.get(calm.id,{})
        print("Listen ",frequency," Hz ",elapsed," s / ",value.get("danger",-1.)," in ",calm.mode)
        check(phase.learned==calm.id and phase.progress()==1.,"whole call "+str(frequency))
        check(w.p.voices.has(calm.kind),"save a call")
        if frequency==17:check(not w.waypoint,"complete the voice pin")
        if frequency==30:check(w.waypoint.get("icon")=="paw","keep a wildlife pin")
        if not phase.learned:continue
        times.append(elapsed)
        if not signature:signature=Calls.trace(Calls.animal(w,calm))
        check(w.p.voices[calm.kind]==signature,"recorded voice")
        check(w.player.dna==previous+(Stalk.REWARD if frequency==17 else 0),"single species reward")
        check(w.events.filter(func(e):return e.event=="listen").size()==1,"one cry")
        wait_for(1.2)
        check(w.events.filter(func(e):return e.event=="listen").size()==1,"silence after success")
    dt=1./30.
    check(times.size()==4 and times.max()-times.min()<.246,"same at all timing rates")
    if not signature:return
    var data=JSON.parse_string(JSON.stringify(Archive.pack(w),"",true,true))
    data.progress.voices["ridgeback"]={"pitch":1.}
    data.progress.voices["invalid"]=signature.duplicate()
    data.progress.voices[hunter.kind]={"type":"not_sampled","second":"air","pitch":1.,"color":.6,"layer_pitch":1.}
    var seen=Archive.unpack(data)
    check(seen.p.voices.size()==1 and seen.p.voices[calm.kind]==signature,"record kept without actor or malformed data")
    check(not seen.prowl.active and not seen.prowl.subject,"quiet state is transient")
    data.progress.erase("voices")
    check(not Archive.unpack(data).p.voices,"earlier lineages still work")
    check(not Calls.trace({"type":"snarl","second":"snarl"}) and not Calls.trace([]),"reject invalid")
    var age=w.player.model
    for at in [1.,2.,.75]:
        var settings=Calls.imitate_voice(age,signature,at)
        var natural=Calls.character(age,at)
        var copy=age.duplicate(true)
        Calls.store(copy,settings)
        var after=Calls.character(copy,at)
        check(after.type==signature.type and after.second==signature.second and absf(settings.get("pitch",.0))<=6.,"anatomy-limited voice")
        check(absf(after.pitch-signature.pitch)<=absf(natural.pitch-signature.pitch)+.013,"matches pitch where possible")

func choice():
    var phase=w.prowl
    # Strong enough to hunt this one, still a step short of its trust.
    w.p.level=w.Skills.level(w.fauna[hunter.kind])
    w.refresh_stats()
    pose(hunter,calm,9.4)
    w.player.fruits=0
    wait_for(.79)
    w.player.pos=center+breeze*3.71
    wait_for(5.)
    check(phase.learned==hunter.id and phase.match_call(w,hunter),"listen to a hunter")
    w.act("sing")
    check(w.duet and w.duet.get("listening",false) and w.duet.get("chances",0)>=3 and not w.player.fruits,"answer without a gift and gain patience")
    pose(hunter,calm,9.6)
    wait_for(.72)
    w.player.pos=center+breeze*1.95
    wait_for(.52)
    var before=hunter.hp
    check(phase.ambush(w,hunter),"rear opening")
    w.attack(hunter)
    check(before-hunter.hp>w.power*1.28 and not phase.active and hunter.aggro>.0,"first bite")
    check(not phase.ambush(w,hunter),"no repeated surprise")
    pose(hunter,calm,9.6)
    wait_for(.7)
    w.player.pos=center+breeze*4.24
    wait_for(5.)
    hunter.role="giant"
    check(not phase.match_call(w,hunter),"giants still need two gifts")
    hunter.role="young"
    check(not phase.ambush(w,hunter) and not Stalk.eligible(hunter),"young protected")

func subject_changes():
    var phase=w.prowl
    pose(calm,hunter,4.8)
    wait_for(.8)
    var before=phase.progress()
    w.near=calm
    w.act("use")
    check(phase.active and not w.duet and not w.selected and not w.route and before==phase.progress(),"interact alone stays quiet")
    hunter.pos=center+ear*6.
    hunter.yaw=calm.yaw
    hunter.role="wild"
    hunter.mode="idle"
    hunter.hp=w.fauna[hunter.kind].health
    hunter.aggro=.0
    hunter.pain=.0
    hunter.retreat=.0
    w.awake.assign([calm,hunter])
    phase.sample(w)
    check(phase.readings.size()==2 and phase.subject==calm,"both animals available")
    phase.hush=2.
    w.act("use")
    check(phase.subject==hunter and phase.chosen_id==hunter.id and w.selected==hunter,"next animal without waking it")
    check(not phase.learned and not phase.hush and not phase.phrase and not phase.listened,"hush belongs to one singer")
    w.act("use")
    check(phase.subject==calm and phase.chosen_id==calm.id and not w.duet,"cycle back to nearest")
    phase.choose(hunter)
    phase.sample(w)
    check(phase.subject==hunter and phase.chosen_id==hunter.id,"click chooses same wild singer")
    hunter.pos=center+ear*19.
    phase.sample(w)
    check(not phase.chosen_id and phase.subject==calm,"far animal releases lock")

func held_while_building():
    var game=Sim.new()
    var draft=game.player.model.duplicate(true)
    var original=draft.duplicate(true)
    var cost=Wild.book.parts[game.Parts.shop_name("earfin")].price
    draft.decorations.append(game.Design.ornament("earfin",true,draft.decorations.size()))
    game.player.dna=cost
    check(game.evolve(draft,"Veyr"),"buy the listening ear")
    game.prowl.input(game,.49,true)
    check(game.prowl.active and is_equal_approx(game.prowl.range_m,7.9375),"hearing from fitted ears")
    check(not game.evolve({},"Veyr") and game.prowl.active,"rejected design has no effect")
    check(game.evolve(original,"Veyr") and not game.prowl.active,"changing anatomy ends the current listen")
    game.prowl.input(game,.49,true)
    check(game.prowl.active and is_equal_approx(game.prowl.range_m,6.25),"owned ears do not extend hearing until fitted")

func island_journal():
    var island=Sim.new()
    island.p.stage=6
    island.p.level=6
    island.p.finished=true
    island.refresh_goals()
    var calls=-1
    var pool=-1
    for i in island.journal.size():
        match island.journal[i].kind:
            "voices":calls=i
            "coldlight":pool=i
    check(calls==16 and pool==17,"additional island goals")
    if calls<0 or pool<0:return
    check(island.track_goal(calls) and island.guide.kind=="voices","track new call")
    var pin=island.marker()
    check(pin.get("icon")=="voice" and pin.has("actor_id") and is_instance_valid(island),"nearest singer")
    if not pin.has("actor_id"):return
    var a=island.actors[pin.actor_id]
    island.chart_point(pin,false)
    var saved=Archive.pack(island).duplicate(true)
    var restored=Archive.unpack(saved)
    check(restored.waypoint.get("icon")=="voice" and restored.waypoint.get("actor_id")==a.id,"voice pin survives a save")
    island.waypoint={}
    var sample=Calls.trace(Calls.animal(island,a))
    saved.progress.voices[a.kind]=sample
    check(not Archive.unpack(saved).waypoint,"old completed voice pin clears")
    island.p.voices[a.kind]=sample
    var next=island.marker()
    check(next and island.actors[next.actor_id].kind!=a.kind,"new call avoids learned species")
    var prior=Archive.pack(island).duplicate(true)
    var back=Archive.unpack(prior)
    check(back.p.tracked_goal==calls and back.guide.kind=="voices" and back.guide.have==1,"resume listening goal")
    prior.progress.tracked_goal=2
    check(Archive.unpack(prior).p.tracked_goal==calls,"restore by task ID when order changes")
    prior.erase("island_task")
    prior.progress.erase("voices")
    prior.progress.tracked_goal=16
    var old=Archive.unpack(prior)
    check(old.p.tracked_goal==island.Journal.OBJECTIVES[6].size() and old.guide.label=="Master Tide Run","legacy mastery after shell gardens")
    prior.progress.erase("shells")
    prior.progress.tracked_goal=15
    old=Archive.unpack(prior)
    check(old.p.tracked_goal==island.Journal.OBJECTIVES[6].size() and old.guide.label=="Master Tide Run","legacy mastery before shell gardens")
    for j in 16:
        var species=Wild.book.species[j]
        island.p.voices[species]=sample
        if island.p.voices.size()==6:break
    island.refresh_goals()
    check(island.p.tracked_goal==-1 and island.journal[calls].unlocked and island.journal[calls].have==6,"six different field calls")
    var retired=island.colony.SLOTS[0]
    island.p.voice_prizes=[retired]
    island.p.voices[retired]=sample
    check(island.Journal.calls_heard(island.p)==7,"introduced species counts once")
    island.p.voices.erase(retired)
    check(island.Journal.calls_heard(island.p)==7,"retiring a herd preserves the milestone")
    check(not island.Locations.voice_needed(island,retired),"skip credited territory after reuse")
    var another=island.colony.SLOTS[1]
    island.p.voices[another]=sample
    check(island.Journal.calls_heard(island.p)==7,"resettling the recording in another territory gives no extra credit")
    check(island.track_goal(pool) and island.marker().pos==island.coldlight.NURSERY,"track Veilray pool")
    island.day=.4
    check("dark" in island.marker().title,"return after dark")
    island.day=.8
    check("dark" not in island.marker().title,"night invitation")
    var wet=Archive.unpack(Archive.pack(island).duplicate(true))
    check(wet.p.tracked_goal==pool and wet.guide.kind=="coldlight","resume pool heading")
    wet.p.coldlight=true
    wet.refresh_goals()
    check(wet.p.tracked_goal<0 and wet.journal[pool].have==1,"Coldlight clears objective")
    w=Sim.new()
    var singer=w.animals.filter(func(an):return w.contact_call.available(an) and an.role=="wild")[0]
    w.animals.assign([singer])
    w.p.finished=true
    singer.pos=w.player.pos+Vector2.RIGHT*(clampf(81.+w.voice_range*2.62,96.,182.)+35.)
    w.contact_call.hail(w)
    check(not w.contact_call.target,"far singer beyond reach")
    w.p.voices=island.p.voices.duplicate()
    w.contact_call.ready=.0
    w.contact_call.hail(w)
    check(w.contact_call.target==singer.id,"Keen hearing extends the call")

func _ready():
    Wild.settings.difficulty="Normal"
    designate()
    if calm and hunter:
        basics()
        senses()
        map_arrival()
        memories()
        choice()
        subject_changes()
        held_while_building()
        island_journal()
    print("Prowl %d checks, %d failures"%[checks,failures])
    get_tree().quit(int(failures!=0))
