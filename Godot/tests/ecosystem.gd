extends Node
const Sim=preload("res://simulation/simulation.gd")
const Archive=preload("res://simulation/archive.gd")
const Sculpt=preload("res://actors/sculpt.gd")
var w:Sim
var checks=0
var failures=0
var ticks=0

func verify(condition:bool,note:String):
    checks+=1
    if not condition:
        push_error("Failed "+note+" at "+str(w.player.pos)+" tick "+str(ticks))
        failures+=1

func tick(n=1):
    for i in n:
        w.update(1./30.)
        ticks+=1
        if w.events.size()>50:w.events.clear()
        if w.down:return

func walk(dest:Vector2,tolerance=.81):
    w.approach(dest)
    var n=0
    while w.player.pos.distance_to(dest)>tolerance and n<693 and not w.route.is_empty():
        tick()
        n+=1
    w.cancel_route()
    tick(8)

func mission(i:int,kind:String):
    var id="den"+str(i)
    var spot=w.ranges.dens[id]
    w.settle(spot.pos+Vector2.RIGHT*1.893)
    w.b.safe=46.1
    w.player.fruits=9
    w.battle=0.
    w.interact(spot)
    verify(id in w.p.visits,"visit "+kind)
    var before=w.p.events
    verify(w.ranges.nourish(w,id),"fed "+kind)
    verify(not w.ranges.nourish(w,id),"one gift")
    verify(w.ranges.begin(w,id,kind),"started "+kind)
    var job=w.ranges.job
    if job.is_empty():return
    match kind:
        "stray":
            var chick=w.actors[job.chick]
            walk(chick.pos,1.69)
            verify(job.started,"found lost youngster")
            walk(spot.pos,.453)
            tick(141)
        "bloom","fall":
            var sites=job.sites.duplicate()
            for q in sites:
                walk(q.pos,1.)
                if kind=="fall":w.interact(q)
                tick(8)
                verify(q.found,"found fragment or pollen")
            if kind=="bloom":walk(spot.pos,1.)
        "defend":
            for rid in job.actors:
                var a=w.actors[rid]
                w.interact(a,"offer")
                var n=0
                while a.retreat<=.0 and n<570 and not w.ranges.job.is_empty():
                    tick()
                    n+=1
                verify(a.retreat>0,"distracted raider")
            tick(5)
    verify(w.ranges.job.is_empty() and w.p.events>before,"completed "+kind)
    print(kind," ",w.p.events," ",w.player.dna," DNA, time left ",job.time)
    if not w.ranges.job.is_empty():w.ranges.finish(w,false)

func _ready():
    w=Sim.new()
    w.started=true
    var start=Time.get_ticks_usec()
    print(w.animals.size()," animals including ",w.ranges.young_count," young, ",w.ranges.dens.size()," nests")
    verify(w.actors.size()==w.animals.size() and w.animals.size()>180,"unique animals")
    for den in w.ranges.dens.values():
        verify(den.adults.size()>=2 and den.young.size()>=1,"present family")
        verify(Wild.soil(den.pos)>.17 and Wild.resolve(den.pos,1.616,0.).distance_to(den.pos)<.1,"open den")
    mission(0,"stray")
    mission(1,"bloom")
    mission(2,"defend")
    mission(3,"fall")
    # Giants wait for an animal of their own standing.
    var level=w.p.level
    w.p.level=1
    w.refresh_stats()
    verify(w.refuses(w.ranges.rares.sentinel),"giant ignores a hatchling")
    w.p.level=maxi(6,level)
    w.refresh_stats()
    for k in w.ranges.rares:
        var a=w.ranges.rares[k]
        var model=Sculpt.new().run(Wild.book.bestiary[k].look,1)
        verify(model.polys>8100,"model")
        w.settle(a.pos+Vector2.LEFT*2.84)
        w.battle=0.
        w.player.fruits=9
        w.interact(a)
        verify(w.player.fruits==(7 if a.role=="giant" else 8),"offering "+k)
        var t=0
        while not w.duet.is_empty() and t<1724:
            if w.duet.phase=="echo":w.answer(w.duet.notes[w.duet.reply])
            tick()
            t+=1
        verify(k in w.p.trophies and k in w.p.friendships and not w.down,"friend "+k)
        if not w.has(k):w.call_ally(k)
        verify(w.has(k),"joined "+k)
        print(k," ",model.polys," triangles ",w.player.dna," DNA")
    var g=Archive.unpack(Archive.pack(w))
    verify(g.p.visits==w.p.visits and g.p.kin==w.p.kin and g.p.trophies==w.p.trophies and g.p.stories==w.p.stories and g.p.events==4,"round trip history")
    verify(g.ranges.status_days.size()==4 and g.ranges.available_jobs.size()==g.ranges.dens.size()-4,"event refresh")
    g.days=2
    g.started=true
    g.update(.4)
    verify(g.ranges.available_jobs.size()==g.ranges.dens.size(),"daily tasks")
    w=g
    w.ranges.begin(w,"den0")
    w.ranges.finish(w,false)
    for i in w.ranges.flocks.size():
        var f=w.ranges.flocks[i]
        w.settle(f.mid)
        w.b.safe=14.
        w.act("dash")
        tick(6)
        verify(f.flee_time>0,"scatter")
        tick(300)
        for a in w.animals:
            if not a.pos.is_finite() or not is_finite(a.y):verify(false,"finite "+a.id)
    print("Ecology ",checks," checks, ",failures," errors over ",ticks," ticks. ",(Time.get_ticks_usec()-start)/1000," ms")
    get_tree().quit(1 if failures else 0)

