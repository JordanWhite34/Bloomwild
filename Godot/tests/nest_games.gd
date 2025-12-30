extends Node
const Sim=preload("res://simulation/simulation.gd")
const Archive=preload("res://simulation/archive.gd")
const Games=preload("res://simulation/nest_games.gd")
const DT=1./40.
var checked=0
var faults=0

func check(ok:bool,what:String):
    checked+=1
    if not ok:
        faults+=1
        push_error("Nest encounter failure  "+what)

func world()->Sim:
    var w=Sim.new()
    w.p.stage=3
    w.p.level=4
    w.p.elapsed=34.
    w.p.seen=Wild.book.species.duplicate()
    w.p.zones=Wild.regions.duplicate()
    w.refresh_goals()
    w.refresh_stats()
    w.player.health=w.health_max
    return w

func arrive(w:Sim,id:String):
    var den=w.ranges.dens[id]
    w.settle(den.pos+Wild.dir(den.angle)*1.24)
    w.b.safe=4.
    w.battle=.0
    w.player.food=80.
    w.events.clear()
    w.ranges.visit(w,den)

func rotation():
    var w=world()
    var r=w.ranges
    check(r.available_jobs.den0=="stray" and r.available_jobs.den2=="defend","intro requests preserved")
    var covered={}
    for day in 12:
        var jobs={}
        for id in r.dens:
            var type=r.scheduled(id,day)
            jobs[type]=true
            if type in Games.ROUTES:covered[id]=true
            check(type in r.INCIDENTS and (type!="pace" or id in Games.CIRCUITS) and (type!="hush" or id in Games.CLEARINGS),id+" advertised route")
        check(jobs.size()==6,"six daily requests  "+str(day))
    check(covered.size()==Games.CIRCUITS.size()+Games.CLEARINGS.size(),"every route in rotation")

func interruptions(id:String,type:String):
    var w=world()
    var r=w.ranges
    var den=r.dens[id]
    arrive(w,id)
    check(r.available_jobs[id]==type,"daily request at "+id)
    # An actor who has recently been attacked cannot be recruited to
    # begin a game. A failed invitation never consumes the daily request.
    for key in den.adults:w.actors[key].aggro=1.
    check(not r.begin(w,id) and not r.job and id in r.available_jobs,"no leader  "+id)
    for key in den.adults:w.actors[key].aggro=.0
    if not r.begin(w,id):check(false,"accept request  "+id);return
    var actor=r.job.target
    var dna=w.player.dna
    check(not w.legal(actor) and not w.tracked_animal(actor.id),"leader protected")
    check(not r.begin(w,id,"bloom") and r.job.type==type,"no replacement")
    w.update(.55)
    w.act("hail")
    w.interact(actor,"bite")
    check(not w.duet and r.job.count==0 and not w.b.bite,"no accidental attacks or early calls")
    var restored=Archive.unpack(JSON.parse_string(JSON.stringify(Archive.pack(w))))
    check(not restored.ranges.job and restored.ranges.available_jobs.get(id)==type and not restored.actors[actor.id].has("meeting"),"clean recovery from mid-encounter save")
    check(restored.player.dna==dna and not restored.p.stories,"no payment on reload")
    r.finish(w,false)
    check(not actor.has("meeting") and w.legal(actor) and not w.route and not w.selected,"restored actor")
    check(r.begin(w,id),"try again")
    if r.job:
        r.job.time=.01
        w.update(.049)
        check(not r.job and not w.p.events and w.player.dna==dna and id in r.available_jobs,"timeout leaves request available")
    if not r.begin(w,id):check(false,"retry after timeout");return
    w.settle(den.pos+Vector2(44.,.0))
    w.update(.05)
    check(not r.job and not w.p.events and not actor.has("meeting"),"walking away")
    arrive(w,id)
    if not r.begin(w,id):check(false,"retry after walking away");return
    var involved=r.job.target
    w.damage(2.*w.health_max,"hunger")
    check(w.down and not r.job and not involved.has("meeting"),"collapse releases participant")
    check(w.player.dna==dna and id in r.available_jobs and not w.p.stories,"collapse awards nothing")

func passive(w:Sim,id:String,task:String):
    arrive(w,id)
    if not w.ranges.begin(w,id,task):check(false,"passive attempt");return
    for i in 85:w.update(.1)
    var j=w.ranges.job
    check(j and j.count==0,"standing still cannot win  "+task)
    if not j:return
    if task=="hush":
        for i in 192:
            if j.phase=="watch":break
            w.update(DT)
        for i in 32:w.update(DT,(j.target.pos-w.player.pos).normalized())
        check(j.count==0 and j.phase in ["skitter","graze"],"moving while watched spooks resident")
    else:
        check(j.phase=="start","leader waits for a straggler")
        var before=j.length
        w.act("dash")
        w.update(.2)
        check(is_equal_approx(j.length,before),"dash is not a running stride")
    w.ranges.finish(w,false,false)

func play(w:Sim,id:String,task:String,dt:float):
    var r=w.ranges
    var den=r.dens[id]
    arrive(w,id)
    var count=w.animals.size()
    var before=w.p.events
    var purse=w.player.dna
    var fruit=w.player.fruits
    if not r.begin(w,id,task):check(false,id+" could not start");return
    var j=r.job
    var actor=j.target
    check(actor.id in den.adults and actor.has("meeting"),id+" original family member")
    var marker=w.marker()
    check(marker.get("id")==actor.id and marker.pos==actor.pos and marker.title==w.fauna[actor.kind].name,id+" marked")
    var old=Vector2.ZERO
    var last=""
    var delay=.0
    var largest=.0
    var dry=true
    var prompt=0
    var phases={}
    for i in ceili(j.total/dt)+1:
        var delta=actor.pos-w.player.pos
        var d=delta.length()
        var input=Vector2.ZERO
        if last!=j.phase:
            last=j.phase
            delay=.26
            phases[last]=true
        if task=="pace" and d>2.8:input=delta.normalized()
        if j.phase=="graze" and d>Games.APPROACH[j.count]-1.1:input=delta.normalized()
        if j.phase=="call":w.act("hail")
        # Allow normal human reaction time instead of responding on the frame.
        if delay>.0:
            input=old
            delay-=dt
        old=input
        var prior=actor.pos
        prompt=maxi(prompt,j.info.task.length())
        w.update(dt,input)
        largest=maxf(largest,prior.distance_to(actor.pos))
        dry=dry and not actor.swim and not w.b.swim
        if not r.job or w.down:break
        if i%50==0:w.events.clear()
    check(dry and largest<.72,id+" continuous movement on dry ground")
    check(prompt<=39,id+" compact live prompts")
    check(phases.has("reply") if task=="hush" else phases.has("run"),id+" performed")
    check(not r.job and not w.down and w.p.events==before+1 and j.count==j.needed,id+" complete")
    check(not actor.has("meeting") and w.animals.size()==count and w.live(actor),id+" returned to the wild")
    check(id not in r.available_jobs and id+"_"+task in w.p.stories,id+" one daily credit")
    var reward=r.INCIDENTS[task].reward*(2 if w.instinct("tracker") else 1)
    check(w.player.dna==purse+reward and w.player.fruits==mini(9,fruit+1),id+" correct rewards")
    check(j.time>j.total*.38,id+" time to recover from a missed turn")
    if r.job:r.finish(w,false,false)

func rescue():
    for input in ["hail","sing","use"]:
        var w=world()
        var r=w.ranges
        var den=r.dens.den0
        arrive(w,den.id)
        if not r.begin(w,den.id):check(false,"rescue available");return
        var j=r.job
        var a=w.actors[j.chick]
        var home=w.player.pos
        var spawn=a.pos
        var old=j.info.task
        check(j.type=="stray" and spawn.distance_to(home)>11.2,"lost beyond usual follow range")
        w.act("hail")
        for i in 52:w.update(DT)
        check(not j.started and not w.duet and not w.contact_call.speaker,"call from home locates but cannot skip rescue")
        var voice=false
        for event in w.events:
            if event.event=="cry" and event.get("owner_id")==a.id:voice=true
        check(voice,"the yearling answers from its real location")
        w.settle(a.pos+Vector2.UP)
        w.update(.13)
        check(j.started and j.count==1 and j.needed==2 and j.target.id==den.id,"find yearling")
        w.settle(home)
        for i in 24:w.update(DT)
        check(j.target.id==a.id and a.mode=="lost" and j.info.task.contains("paused"),"waits for a call if left behind")
        check(w.near.get("id")==den.id and w.describe(w.near).verb=="Call","return prompt beats unrelated encounters")
        w.events.clear()
        w.act(input)
        check(not w.duet and w.cooldown.sing>0. and j.called>w.clock and not w.contact_call.speaker,"summon lost young with "+input)
        w.update(.12)
        check(j.target.id==den.id and a.mode=="follow","yearling follows the call")
        if input=="use":
            var next=Archive.unpack(JSON.parse_string(JSON.stringify(Archive.pack(w))))
            check(not next.ranges.job and not next.p.events and den.id in next.ranges.available_jobs,"reload restores a retry without stale calls")
        for i in 300:
            if not r.job:break
            w.update(DT)
        check(not r.job and w.p.events==1 and r.INCIDENTS.stray.task==old,"return and restore instructions")
        check(w.p.stories==["den0_stray"] and a.pos.distance_to(den.pos)<3.6,"only a real reunion earns trust")
    # The cliff colonies used to point directly up the escarpment.
    var w=world()
    for id in w.ranges.ids:
        var origin=w.ranges.dens[id].pos
        var outer=[]
        var floor_y=Wild.soil(origin)
        for i in 16:outer.append(Wild.soil(origin+Wild.dir(TAU*i/16.)*16.6))
        outer.sort()
        check(absf(outer[8]-floor_y)<12.,"terrace follows the surrounding ground at "+id)
        check(floor_y>.2,"dry clutch at "+id)
    for id in ["den8","den20"]:
        arrive(w,id)
        var den=w.ranges.dens[id]
        w.player.yaw=den.angle
        if not w.ranges.begin(w,id,"stray"):check(false,"cliff rescue setup");return
        var j=w.ranges.job
        w.approach(j.target.pos)
        var returning=false
        for i in 560:
            if not w.ranges.job:break
            if j.started and not returning:
                returning=true
                w.approach(den.pos)
            w.update(1./30.)
        check(not w.ranges.job and returning and id+"_stray" in w.p.stories,"walk back with a yearling at "+id)
        if w.ranges.job:w.ranges.finish(w,false,false)

func overnight():
    # A family still offers the same retry even if the timer and the day
    # change together. No collected item or reward leaks into the new job.
    var w=world()
    var r=w.ranges
    var id="den1"
    var den=r.dens[id]
    arrive(w,id)
    var task=r.available_jobs[id]
    check(task=="bloom","first pollen request")
    if not r.begin(w,id):check(false,"start before midnight");return
    var old=r.job.sites.front()
    var dna=w.player.dna
    w.day=.999991
    r.history=[id]
    r.last_seen=id
    r.pulse=.24
    r.job.time=.014
    w.update(.027)
    check(not r.job and w.days==2 and r.season==1 and r.available_jobs.get(id)==task and r.overnight==id,"retry preserved on last tick")
    check(not r.history and not r.last_seen and not w.p.events and w.player.dna==dna,"fresh invitations and no missed reward")
    r.passage.next_offer=.0
    r.passage.invite(w)
    check(r.available_jobs.get(id)==task,"do not replace retry with family crossing")
    if not r.begin(w,id):check(false,"retry tomorrow");return
    var first=r.job.sites.front()
    check(w.live(first) and not w.live(first.duplicate()) and not w.live(old),"only active objects are interactive")
    w.interact(old)
    r.touch(w,old)
    check(not r.job.count and not old.found and not w.route,"expired gather commands ignored")
    w.settle(first.pos)
    w.interact(first)
    check(r.job.count==1 and not w.live(first),"active pollen gathered once")
    var save=JSON.parse_string(JSON.stringify(Archive.pack(w)))
    var again=Archive.unpack(save)
    check(not again.ranges.job and again.ranges.overnight==id and again.ranges.available_jobs[id]==task,"recovery from in-progress overnight save")
    var invalid=save.duplicate(true)
    invalid.overnight={"id":[],"type":4}
    check(not Archive.unpack(invalid).ranges.overnight,"reject malformed retry")
    invalid.overnight={"id":"den42","type":"passage"}
    check(not Archive.unpack(invalid).ranges.overnight,"no new crossing routes in archive")
    again.days+=1
    again.ranges.new_day(again)
    check(not again.ranges.overnight and again.ranges.available_jobs[id]==r.scheduled(id,2),"retry expires after a full day")
    for q in r.job.sites.duplicate():
        w.settle(q.pos)
        w.interact(q)
    w.settle(den.pos)
    w.update(.11)
    check(not r.job and not r.overnight and id not in r.available_jobs and w.p.stories==[id+"_bloom"],"honor the original request once")
    var resolved=Archive.unpack(JSON.parse_string(JSON.stringify(Archive.pack(w))))
    check(not resolved.ranges.overnight and id not in resolved.ranges.available_jobs and resolved.p.events==1,"no second reward after reload")

func crossing_call():
    var w=world()
    var r=w.ranges
    var id="den1"
    arrive(w,id)
    r.passage.next_offer=.0
    r.passage.invite(w)
    if not r.begin(w,id) or r.job.type!="passage":check(false,"crossing available");return
    var j=r.job
    w.act("hail")
    check(j.phase=="walk" and not w.duet and j.count==1,"Y calls the family")
    for i in 40:w.update(1./30.)
    w.act("hail")
    check(w.route and j.phase=="walk" and not w.duet,"call again to follow")
    w.day=.99999
    w.update(.04)
    check(r.overnight==id and r.available_jobs.get(id)=="passage","carry a crossing past midnight")
    var restored=Archive.unpack(JSON.parse_string(JSON.stringify(Archive.pack(w))))
    check(restored.ranges.overnight==id and restored.ranges.available_jobs.get(id)=="passage" and not restored.ranges.job,"crossing saved without active hunter")
    check(not restored.p.stories and not restored.ranges.passage.settlers,"unfinished crossing grants no patch")

func invitations():
    var w=world()
    var r=w.ranges
    w.p.stage=0
    r.next=.01
    var den=r.dens.den10
    w.settle(den.pos+Vector2(48.,.0))
    w.player.yaw=Wild.aim(Vector2.LEFT)
    w.update(.27,Vector2.LEFT)
    check(not r.offer,"no early interruptions")
    w.p.stage=2
    w.mark_location(Vector2.ZERO,"Original waypoint")
    w.update(.42,Vector2.LEFT)
    check(r.offer.get("id")==den.id and r.offer.title==r.INCIDENTS.hush.title,"nearby invitation")
    check(w.marker().get("title")=="Original waypoint" and not r.job,"invitations do not hijack travel")
    var state=JSON.parse_string(JSON.stringify(Archive.pack(w)))
    var again=Archive.unpack(state)
    check(again.ranges.offer.get("id")==den.id and again.ranges.offer.title==r.offer.title and is_equal_approx(again.ranges.offer.time,r.offer.time),"active invitation restored")
    check(again.ranges.history==r.history and is_equal_approx(again.ranges.next,r.next),"invitation cooldown restored")
    state.invitations.kind="defend"
    check(not Archive.unpack(state).ranges.offer,"stale invitation dropped")
    state.invitations={"recent":[den.id,4,den.id,"fake"],"wait":999,"id":{}}
    var restored=Archive.unpack(state)
    check(restored.ranges.history==[den.id] and not restored.ranges.offer and restored.ranges.next<=40.,"sanitize bad offers")
    w.settle(den.pos+Vector2(103.,.0))
    w.update(.42)
    check(not r.offer,"leaving invitation")
    w.settle(den.pos+Vector2(38.,.0))
    r.next=.0
    w.update(.34,Vector2.LEFT)
    check(not r.offer,"no repeat spam")
    w.p.stage=4
    w.refresh_goals()
    w.track_goal(1)
    r.passage.next_offer=w.p.elapsed+110.
    w.settle(r.dens.den1.pos)
    w.update(.38)
    check(r.available_jobs.den1=="passage","explicitly sought crossing")
    w.battle=1.
    w.update(.37)
    check(not r.offer,"no invitations during fights")

func _ready():
    var prior=Wild.settings.difficulty
    Wild.settings.difficulty="Normal"
    rotation()
    interruptions("den4","pace")
    interruptions("den10","hush")
    invitations()
    overnight()
    crossing_call()
    rescue()
    passive(world(),"den4","pace")
    passive(world(),"den10","hush")
    var w=world()
    w.p.stage=5
    w.p.level=6
    w.p.instincts[4]="tracker"
    var all=Games.CIRCUITS.keys()+Games.CLEARINGS.keys()
    for i in all.size():
        var id=all[i]
        Wild.settings.difficulty=["Story","Normal","Wild"][i%3]
        var step=[1./30.,DT,1./48.][i%3]
        play(w,id,"pace" if id in Games.CIRCUITS else "hush",step)
    var restored=Archive.unpack(JSON.parse_string(JSON.stringify(Archive.pack(w))))
    check(restored.p.stories==w.p.stories and restored.p.events==all.size(),"all requests saved")
    check(restored.player.dna==w.player.dna and restored.player.fruits==w.player.fruits,"preserved rewards")
    Wild.settings.difficulty=prior
    print("Nest games ",checked," checks, ",faults," failures")
    get_tree().quit(1 if faults else 0)

