extends Node
const Sim=preload("res://simulation/simulation.gd")
const Arch=preload("res://simulation/archive.gd")
const Genome=preload("res://simulation/designs.gd")
const Store=preload("res://simulation/parts.gd")
var w:Sim
var checks=0
var frames=0
var error=false
var dt=.025

func check(b:bool,where:String):
    checks+=1
    if not b:
        print("CHECK FAILED  ",where," at ",w.player.pos," ",w.p.stage," ",w.trial.get("site")," ",w.guide)
        push_error("Test failed "+where)
        error=true
        get_tree().quit(1)

func tick(n:int=1,dir=Vector2.ZERO,run=false,jump=false):
    for i in n:
        w.update(dt,dir,run,jump)
        if w.events.size()>100:w.events.clear()
        frames+=1
        if not w.player.pos.is_finite():
            check(false,"nonfinite")
            break

func to_mark():
    var mark=w.marker()
    print("goal ",mark.get("title")," ",mark.get("pos"),"   ",w.guide)
    var target={}
    if mark.has("id"):
        if mark.id in w.actors:target=w.actors[mark.id]
        else:
            for f in w.foods:
                if f.id==mark.id:target=f;break
    w.approach(mark.pos,target)
    var left=1600+ceili(w.player.pos.distance_to(mark.pos)*26.)
    while left>0 and not w.route.is_empty() and w.duet.is_empty():
        tick(1,Vector2.ZERO,true)
        if w.guide.get("kind")=="adapt":break
        left-=1
        if w.down:break
    check(left>0,"walked to marker "+str(mark))
    if not w.duet.is_empty():answer()
    tick(16)

func answer():
    var d=w.duet
    var t=2400
    while not w.duet.is_empty() and t>0:
        t-=1
        if d.phase=="echo":w.answer(int(d.notes[d.reply]))
        tick()
    check(t>0 and w.duet.is_empty(),"song answered")

func go(pt:Vector2):
    w.approach(pt)
    var count=0
    var limit=2257+ceili(w.player.pos.distance_to(pt)*25.3)
    while w.route.size()>0 and count<limit and not w.down:
        tick(1,Vector2.ZERO,true)
        count+=1
    tick(14)
    print("Travel ",count," frames, error ",w.player.pos.distance_to(pt)," m")
    check(w.player.pos.distance_to(pt)<2.01 and not w.down,"travel "+str(pt))

func trials():
    go(w.sites.grove.pos)
    check(w.begin_trial("grove"),"grove")
    var d=w.duet
    while d.phase!="echo":tick()
    w.answer((int(d.notes[0])+1)%3)
    check(d.phase=="oops","miss")
    tick(35)
    w.replay()
    answer()
    check(w.pack_limit==2 and "antlers" in w.player.owned,"grove prize")
    print("Grove OK")
    go(w.sites.tide.pos)
    check(w.begin_trial("tide"),"tide")
    var elapsed=0
    while not w.trial.is_empty() and elapsed<2100:
        var gate=w.course[w.trial.gate]
        tick(1,(gate-w.player.pos).normalized(),true)
        elapsed+=1
    check(w.p.bestTime>0 and w.p.bestTime<=44. and "fins" in w.player.owned,"tide run")
    print("Tide ",w.p.bestTime)
    if error:return
    w.recall()
    tick(12)
    while w.player.fruits<7:
        var t=w.closest_food(150,"sunfruit")
        var initial=w.player.fruits
        w.approach(t.pos,t)
        check(not t.is_empty(),"fruit nearby")
        if error:return
        var n=2410+ceili(w.player.pos.distance_to(t.pos)*26.)
        while n>0 and initial==w.player.fruits:
            tick()
            n-=1
        check(n>0,"fruit supply")
        if error:return
    print("Stocked gifts")
    go(w.sites.ember.pos)
    check(w.begin_trial("ember",true),"peace guardian")
    answer()
    check(w.p.stage==4 and w.player.fruits>=4 and "plates" in w.player.owned,"guardian prize")
    go(w.sites.star.pos)
    check(w.begin_trial("star",true),"peak")
    answer()
    check(w.p.stage==5 and "wings" in w.player.owned,"return stage")
    w.recall()
    tick(11)
    w.act("use")
    check(w.p.stage==6 and w.p.finished,"family")
    print("END ",w.p.seen.size()," species, ",w.player.dna," DNA, ",w.p.distance,"m")

func round_trip():
    var snapshot=Arch.pack(w)
    var original=w
    var slot=2
    check(Arch.save(w,slot),"saved")
    var readback=Arch.resume(slot)
    check(readback!=null,"resume")
    check(readback.player.dna==w.player.dna and readback.player.owned==w.player.owned and readback.p.level==w.p.level,"economy")
    check(readback.p.blooms==w.p.blooms and readback.p.fossils==w.p.fossils and readback.p.zones==w.p.zones,"progress")
    check(readback.player.pos.distance_to(w.player.pos)<.21,"position")
    check(readback.party.size()==w.party.size(),"pack")
    check(Arch.unpack({"player":"anon"})==null,"bad save")
    check(Arch.unpack({"format":"bloomwild","version":1,"player":{"model":[]},"progress":{}})==null,"empty model")
    w=readback
    w.events.clear()

func first_steps():
    for i in 2:
        to_mark()
        check(w.p.eaten==i+1,"eat")
    print("Ate ",w.p.eaten," met ",w.p.met," dna ",w.player.dna)
    if not w.p.met:to_mark()
    check(w.p.stage==1,"first steps")
    if not w.p.friends:to_mark()
    check(w.p.friends>=1,"friend")
    if error:return
    var body=w.player.model.duplicate(true)
    # What a careful player can really afford at level two.
    body.decorations.append(Genome.ornament("horns",true,0))
    body.decorations.append(Genome.ornament("fang",true,1))
    check(w.evolve(body,"Kael"),"buy")
    check(w.p.stage==2 and w.player.name=="Kael","stage two")
    round_trip()
    print("Evolved")
    for i in 26:
        if w.p.stage>=3:break
        var prev=w.guide.kind
        to_mark()
        if error:return
        print("Seen ",w.p.seen.size()," fossils ",w.p.fossils.size())
    check(w.p.stage==3,"all objectives")

func _ready():
    w=Sim.new()
    print("Begin campaign")
    first_steps()
    if not error:trials()
    if not error:round_trip()
    print("Campaign ",checks," checks   ",frames," ticks")
    get_tree().quit(1 if error else 0)

