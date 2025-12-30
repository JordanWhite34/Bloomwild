extends Node
const Sim=preload("res://simulation/simulation.gd")
const Archive=preload("res://simulation/archive.gd")
const Flight=preload("res://simulation/tailwind.gd")
const Founders=preload("res://simulation/founders.gd")
var checks=0
var errors=0
var collisions={}
var low=0.
var high=0.
var earliest=600.
var latest=0.
var worst_clearance=1000.
var crosses=0
var live_ledger={}
var trials=0
var real_runs=0
var durations=[]

func check(good,message):
    checks+=1
    if good:return
    if errors<14:push_error(str(message))
    errors+=1

func simulate(w,id:String,hz:int,kind:String,use_world:bool):
    var dt=1./hz
    var toward=0.
    var h=w.tailwind
    var before=w.p.windBest
    var dna=w.player.dna
    var last=-1
    var peak=.0
    var old_z=-900.
    var elapsed=.0
    w.settle(w.sites.star.pos+Vector2(.35,1.52))
    w.p.windBest=0
    w.player.food=95.
    var record=h.begin(w)
    check(record,"launch "+id)
    if not record:return
    trials+=1
    if use_world:real_runs+=1
    var impact=false
    var overshot=false
    var breaks=false
    var descent=0.
    var previous_h=w.b.y
    var valid=true
    var rotation=.0
    for i in 174*hz:
        if not h.active:break
        var mark=h.marker(w).pos
        var axis=clampf((mark.x-w.player.pos.x)*.218,-1.,1.)
        var move=Vector2(axis,.0)
        match kind:
            "assist":move=Vector2(roundf(axis),.0)
            "tap":
                if elapsed>=toward:
                    toward+=.37
                    rotation=signf(axis) if absf(axis)>.625 else .0
                move=Vector2(rotation,.0)
            "rush":move=Vector2(axis,.72).limit_length()
            "brake":move=Vector2(axis,-.8).limit_length()
            "left":move=Vector2(-1.,.0)
            "right":move=Vector2(1.,.0)
            "strait":move=Vector2(0.,-1.)
            "burst":move=Vector2(.0,1.)
            "wander":move=Vector2(sin(elapsed*.68),cos(elapsed*1.39)).limit_length()
            "idle":move=Vector2.ZERO
        if kind=="rush" and i%(hz*3)==0:
            h.flap(w)
        if use_world:
            w.update(dt,move)
            if w.battle>0. or w.down or w.duet or w.ranges.job:breaks=true
        else:
            w.auto_walk=move
            h.advance(w,dt)
        if h.index>last:
            last=h.index
            var expect=0
            for m in h.index:
                if h.hits&(1<<m):expect+=1
            check(expect==h.caught,"crossing count")
            crosses+=1
        if not w.player.pos.is_finite() or not is_finite(w.b.jump) or not is_finite(h.bank):valid=false
        if w.player.pos.y<old_z-.01:overshot=true
        old_z=w.player.pos.y
        peak=maxf(peak,w.b.jump)
        low=minf(low,w.b.jump)
        high=maxf(high,peak)
        var pos=w.player.pos
        if pos.y>=-699. and pos.y<-15.:
            worst_clearance=minf(worst_clearance,w.b.jump)
        if pos.distance_to(Wild.resolve(pos,.71,w.b.y))>.04:
            var label="%s@%d %s"%[kind,hz,id]
            if not impact:
                collisions[label]=[pos,w.b.y]
                print("overlap ",label," ",pos," ",w.b.y," height ",w.b.jump)
            impact=true
        descent=maxf(descent,(previous_h-w.b.y)/dt)
        previous_h=w.b.y
        elapsed+=dt
        if i%hz==0:w.events.clear()
    earliest=minf(earliest,elapsed)
    latest=maxf(latest,elapsed)
    durations.append(elapsed)
    check(not h.active and w.at_nest() and w.b.jump<.03,"touchdown "+str([hz,kind,id,w.player.pos,w.b.jump,elapsed]))
    check(valid and peak>25. and not overshot and not breaks,"flight stable "+kind)
    check(h.index==9 and h.caught>=0 and h.caught<=9,"score bound")
    check(h.caught==w.p.windBest,"lifts match")
    check(w.player.dna==dna+(36 if h.caught>=6 else 0),"one reward")
    if kind in ["steady","assist","tap","brake"]:check(h.caught>=8,"steering "+str([hz,kind,id,h.caught]))
    if kind in ["left","right","idle","burst"]:check(h.caught<6,"need to steer "+str([kind,h.caught]))
    var ident=id+" - "+kind
    if ident in live_ledger and kind=="steady":
        check(absi(live_ledger[ident][0]-h.caught)<=1 and absf(live_ledger[ident][1]-elapsed)<.18,"frequency "+str([id,hz,elapsed]))
    else:live_ledger[ident]=[h.caught,elapsed]
    if trials<12:print("path ",id," ",hz," ",kind," ",h.caught,"  ",snappedf(elapsed,.01)," s, max descent ",snappedf(descent,.01))
    w.p.windBest=before
    w.events.clear()

func resume_trials(w):
    var h=w.tailwind
    w.settle(w.sites.star.pos+Vector2(.2,1.8))
    w.p.windBest=7
    var dna=w.player.dna
    check(h.begin(w),"resume attempt")
    var copy={}
    var times=[.65,8.,31.,58.,65.,68.]
    var saved=0
    while h.active and h.age<123.:
        var target=h.marker(w).pos
        w.auto_walk=Vector2(clampf((target.x-w.player.pos.x)*.21,-1.,1.),.0)
        h.advance(w,.02)
        if saved>=times.size() or h.age<times[saved]:continue
        saved+=1
        var packet=JSON.parse_string(JSON.stringify(Archive.pack(w)))
        if not copy:copy=packet.duplicate(true)
        var other=Archive.unpack(packet)
        check(other.tailwind.active and other.started and other.p.windBest==7,"resume "+str(h.age))
        if not other.tailwind.active:continue
        check((other.player.pos.distance_to(w.player.pos)<.01 and absf(other.b.y-w.b.y)<.001
            and other.tailwind.hits==h.hits and other.tailwind.index==h.index),"spatial continuity")
        other.auto_walk=w.auto_walk
        other.tailwind.advance(other,.02)
        check(other.player.pos.distance_to(w.player.pos)<.5,"resume motion")
        w=other
        h=w.tailwind
    check(w.at_nest() and w.p.windBest==9 and w.player.dna==dna,"return flights improve streak only")
    for pair in [["clock",INF],["caught",-1],["hits",9.9],["index",99],["at",null],["v",[.0,"",1.]],["at",[.0,-712.,-99.]],["distance",9001.]]:
        var cargo=copy.duplicate(true)
        cargo.homeward[pair[0]]=pair[1]
        var safe=Archive.unpack(cargo)
        check(not safe.tailwind.active and safe.b.jump==0.,"reject "+str(pair))
    var june=copy.duplicate(true)
    june.erase("homeward")
    june.progress.erase("windBest")
    check(Archive.unpack(june).p.windBest==0,"legacy save")
    var landing=Archive.unpack(copy)
    landing.tailwind.end(landing)
    check(not landing.tailwind.active and landing.b.vy<.0 and landing.p.windBest==7,"leave early")
    landing.events.clear()
    for i in 360:
        landing.update(1./30.)
        if landing.b.jump<.01:break
    check(landing.b.jump==.0 and not landing.down,"emergency touchdown")

func _ready():
    var w=Sim.new()
    w.p.stage=5
    w.p.level=6
    w.p.blooms=["ember","star","tide","grove"]
    w.p.seen=Wild.book.species.duplicate()
    w.p.zones=Wild.regions.duplicate()
    w.player.owned.append("wings")
    w.p.instincts=["trail","pack","spring","",""]
    w.player.dna=450
    w.settle(w.sites.star.pos)
    check(not w.tailwind.begin(w),"no free wings")
    for id in Founders.KIN:
        w.player.model=Founders.design(id)
        w.player.model.form.back="wings"
        w.refresh_stats()
        w.refresh_goals()
        for hz in [24,30,60,120,165]:
            simulate(w,id,hz,"steady",false)
        for mode in ["tap","assist","rush","brake","wander"]:
            simulate(w,id,30,mode,false)
        for mode in ["left","right","idle","strait","burst"]:
            simulate(w,id,45,mode,false)
    simulate(w,"wild",25,"rush",true)
    simulate(w,"wild",30,"steady",true)
    resume_trials(w)
    print("Air traffic ",trials," descents / ",crosses," crossings  ",real_runs," in full simulation  ",earliest," - ",latest," s  clearance ",worst_clearance,"  low / high ",low," ",high," m  contacts ",collisions.size())
    check(collisions.is_empty(),"safe canopy route")
    print("Currents ",checks," checks, ",errors," failures")
    get_tree().quit(int(errors>0))

