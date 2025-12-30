extends "res://tests/deepwater.gd"
const Plans=preload("res://simulation/templates.gd")

func find_song(id:String):
    var b=w.tidebells
    var start=b.SONGS[id][1]
    w.settle(start)
    w.started=true
    w.b.safe=150.
    w.player.food=100.
    tick()
    verify(b.present and b.id==id and not b.playing and w.b.swim,"present "+id)
    var t=.0
    while b.range_to>47. and t<31.:
        tick(w.player.pos.direction_to(Wild.pos(b.adult)),true)
        t+=dt
    start()
    for i in 900:
        if b.playing or not w.dive.active:break
        tick(w.player.pos.direction_to(Wild.pos(w.dive.target)))
    verify(b.playing,"reached school "+id)
    if not b.playing:return
    for i in 310:
        if b.conversation==b.ANSWER:break
        tick()
    verify(b.conversation==b.ANSWER and b.cursor==0,"listen to all the notes "+id)

func perform_song(k:String,repeat=false):
    find_song(k)
    var b=w.tidebells
    if not b.playing:return
    var owned=w.player.owned.size()
    var dna=w.player.dna
    var seen=w.p.bells.size()
    var n=b.refrain.size()
    for i in n:
        var p=b.refrain[i]
        var act="use" if p else "sense"
        w.act("sense" if p else "use")
        verify(b.cursor==i and b.wrong>1.,"patient prompt")
        for j in 32:tick()
        w.act(act)
        verify(b.cursor==i+1,"answer %d"%i)
        if i<n-1:
            w.act(act)
            verify(b.cursor==i+1,"ignore bounce")
            for j in 9:tick()
    for j in 9:tick()
    verify(b.conversation==b.DANCE and b.completed<.2,"family responds")
    verify(w.dive.breath>.985,"free air")
    verify(w.p.bells.size()==seen+(0 if repeat else 1) and k in w.p.bells,"heard song")
    verify(w.player.dna==dna+(0 if repeat else 18+6*w.p.bells.size()),"single payment")
    if seen==2 and not repeat:
        var cost=Plans.cost(Plans.sculpt("deepbell"),w.player)
        verify(cost[0]==0 and w.player.owned.size()>owned,"inherit traits")
    for j in 13:tick()
    end()
    verify(not b.playing,"no song above water")
    load_game()
    verify(k in w.p.bells and not w.tidebells.playing,"long memory")

func passage():
    var b=w.tidebells
    for k in b.SONGS:
        w.settle(b.SONGS[k][1])
        w.started=true
        var blow=false
        # Cover the entire loop and more than a full respiratory cycle.
        var previous=Vector3.INF
        var maxspeed=.0
        var least=INF
        for i in 5310:
            w.p.elapsed+=.052
            b.step(w,.052)
            verify(b.id==k and b.present,"family in range")
            if b.wake>0.:blow=true
            var along=b.along()
            for j in 3:
                var p=b.point(j)
                var at=Wild.pos(p)
                least=minf(least,p.y-Wild.soil(at))
                verify(p.is_finite() and p.y<.0 and p.y>Wild.soil(at)+2. and at.distance_to(w.CENTER)<Wild.LIMIT-4.,"animal afloat")
            if previous.is_finite():
                var speed=b.adult.distance_to(previous)/.052
                maxspeed=maxf(maxspeed,speed)
                verify(speed<3.38,"continuous movement")
            previous=b.adult
            for offset in [-9.,-4.,4.,8.]:
                var p=b.adult+along*offset
                verify(p.y-Wild.soil(Wild.pos(p))>3.6,"body clearance")
        print(k,"  clearance ",least,"  speed ",maxspeed)
        verify(blow,"surface exhale")

func _ready():
    w=Sim.new()
    passage()
    w=Sim.new()
    perform_song("reach")
    perform_song("strait")
    perform_song("sound")
    perform_song("sound",true)
    print("Songs ",w.p.bells,"  sound count ",sounds)
    verify(sounds.get("bellclear",0)==4 and sounds.get("bellrise",0)>4 and sounds.get("belldive",0)>4,"notes")
    var data=JSON.parse_string(JSON.stringify(Archive.pack(w)))
    data.progress.bells=["sound","reach","reach","unknown",14,[]]
    w=Archive.unpack(data)
    verify(w.p.bells==["sound","reach"],"invalid song keys")
    data.progress.erase("bells")
    w=Archive.unpack(data)
    verify(w.p.bells.is_empty(),"older journeys")
    print("Deepbells ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)

