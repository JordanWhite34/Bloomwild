extends Node
## Live actions, trial logic and nest residents produce the events here.
## No real audio device is required. For timed bus recordings use audio_reel.
const World=preload("res://simulation/simulation.gd")
const Games=preload("res://simulation/nest_games.gd")
const Climate=preload("res://world/climate.gd")
const Mix=preload("res://sound/mixer.gd")
const Calls=preload("res://sound/call.gd")
const DT=.033
var m=Mix.new()
var w:World
var sky=Climate.new()
var faults=0
var checks=0
var totals={}
var phase_log=[]
var calls={}
var wins=[]

func check(ok:bool,title:String):
    checks+=1
    if ok:return
    if faults<16:push_error("Field audio "+title)
    faults+=1

func hear(dt=DT):
    var random_state=w.rng.state
    var before=m.motifs.rewards
    for e in w.events:
        if e.event=="cry":
            var key="wild" if e.at.is_finite() else "player"
            calls[key]=calls.get(key,0)+1
        m.event(e)
    w.events.clear()
    m.tick(dt,sky,false,false)
    check(w.rng.state==random_state,"audio must not advance wildlife")
    if m.motifs.rewards!=before:wins.append(m.motifs.recent)
    var phase=m.motion.voices.guard_cue
    if phase and phase_log.back()!=phase:phase_log.append(phase)
    for voice in m.local_pool+m.wild_pool:
        # The next event can reuse an emitter at the very same mixer time
        # as an idle footstep. A playback sequence identifies a unique cue.
        if not voice.playing or voice.get_meta("test_seen",-1)==voice.get_meta("sequence"):continue
        var clip=voice.get_meta("clip")
        totals[clip]=totals.get(clip,0)+1
        voice.set_meta("test_seen",voice.get_meta("sequence"))
    # This clock advances faster than the audio device. Only test event
    # identity and location here, leaving throughput to audio_reel.
    for voice in m.local_pool+m.wild_pool:voice.stop()

func prepare(site:Vector2):
    w=World.new()
    w.p.level=4
    w.p.stage=3
    w.p.elapsed=34.
    w.p.zones=Wild.regions.duplicate()
    w.p.seen=Wild.book.species.duplicate()
    w.settle(site)
    w.refresh_goals()
    w.refresh_stats()
    w.player.health=w.health_max
    w.player.food=80.
    w.started=true
    w.battle=.0
    w.events.clear()
    m.attach(w)
    clear_log()

func clear_log():
    calls.clear()
    totals.clear()
    wins.clear()
    phase_log=[""]

func nest(id:String,kind:String):
    var den=w.ranges.dens[id]
    w.settle(den.pos+Wild.dir(den.angle)*1.24)
    w.b.safe=4.
    w.battle=.0
    w.player.food=80.
    w.events.clear()
    m.attach(w)
    clear_log()
    w.ranges.visit(w,den)
    hear()
    if not w.ranges.begin(w,id,kind):
        check(false,"could not start "+id)
        return
    var j=w.ranges.job
    var a=j.target
    var voice=Calls.animal(w,a).type
    var still=0
    var quiet=.0
    var walk=0
    var dt=1./40.
    var delay=.0
    var last=""
    var old=Vector2.ZERO
    for i in ceili(j.total/dt)+1:
        var delta=a.pos-w.player.pos
        var input=Vector2.ZERO
        if j.phase!=last:
            delay=.26
            last=j.phase
        if kind=="pace" and delta.length()>2.8:input=delta.normalized()
        if j.phase=="graze" and delta.length()>Games.APPROACH[j.count]-1.1:input=delta.normalized()
        if j.phase=="call":w.act("hail")
        if delay>.0:input=old;delay-=dt
        old=input
        var crossing=a.stride>=PI
        w.update(dt,input)
        if (a.stride>=PI)!=crossing:walk+=1
        hear(dt)
        if j.phase=="watch":
            still+=1
            quiet=maxf(quiet,m.hushing)
        if not w.ranges.job or w.down:break
    var n=m.motion.voices.partner_steps
    print(kind," ",voice," resident ",n," / ",walk," contacts, voices ",calls," results ",wins)
    check(not w.ranges.job and j.count==j.needed,"finished "+kind)
    check(totals.get("v_"+voice,0)>=2,"own voice "+kind)
    check(wins.has("clear"),"one result "+kind)
    if kind=="pace":
        check(n>8 and n>=walk*.63,"directional pace steps")
    else:
        check(still>21 and calls.get("player",0)==1 and calls.get("wild",0)>=4,"hear, freeze, answer")
        check(n==0 and quiet>.51,"give a watchful resident space")
    if w.ranges.job:w.ranges.finish(w,false,false)

func race():
    clear_log()
    w.settle(w.sites.tide.pos)
    w.battle=.0
    w.p.stage=3
    w.p.level=4
    m.attach(w)
    w.events.clear()
    if not w.begin_trial("tide"):
        check(false,"tide start")
        return
    hear()
    for i in 400:
        w.update(DT)
        hear()
        if not w.trial or w.trial.countdown<=0.:break
    print("Race countdown ",wins)
    check(wins==["count0","count1","count2","go"],"simulated race countdown")
    for i in w.course.size():
        for j in 31:
            w.update(DT)
            hear()
        w.player.pos=w.course[i]
        w.update(DT)
        hear()
        if not w.trial:break
    print("Race finish ",wins)
    check(not w.trial and w.p.bestTime>.0,"race completed")
    for i in w.course.size()-1:check(wins.has("gate"+str(i)),"gate "+str(i))
    check(wins.back()=="win" or wins.back().begins_with("rank"),"one finish")

func chorus():
    clear_log()
    w.settle(w.sites.grove.pos)
    w.battle=.0
    m.attach(w)
    w.events.clear()
    if not w.begin_trial("grove"):
        check(false,"grove start")
        return
    hear()
    for i in 1200:
        if not w.duet:break
        var d=w.duet
        if d.phase=="listen" and d.round==1 and d.heard==d.notes.size() and d.timer<=.107 and d.pending<0:
            w.answer(d.notes[0])
        if d.phase=="echo" and (d.reply==0 or w.clock-d.last_note>=d.interval):
            w.answer(d.notes[d.reply])
        w.update(DT)
        hear()
    var accents=0
    var leads=0
    for i in 3:
        accents+=totals.get("overtone"+str(i),0)
        leads+=totals.get("song_grove"+str(i),0)
    var turns=totals.get("turn",0)
    var phrases=totals.get("phrase",0)
    print("Grove ",leads," lead notes, ",turns," handoffs, ",phrases," transitions, ",accents," overtones ",wins)
    check(not w.duet and not w.trial and w.p.cadences.has("grove"),"grove cadence")
    check(leads==3+4+5,"three complete rounds")
    check(turns==2 and phrases==2,"early reply cancels one handoff")
    check(accents==2+3+4,"matched intervals only")

func guardian(site:String):
    var place=w.sites[site].pos
    prepare(place+Vector2(.35,1.52))
    if site=="star":
        w.p.stage=4
        w.p.level=5
        w.p.blooms=["grove","tide","ember"]
        w.refresh_stats()
        w.player.health=w.health_max
        m.attach(w)
    w.events.clear()
    if not w.begin_trial(site):
        check(false,"trial start "+site)
        return
    var side=Vector2.ZERO
    for i in 1150:
        if not w.trial:break
        var a=w.trial.target
        var g=w.guardian
        if not g:
            check(false,"guardian missing")
            break
        var gap=w.player.pos.distance_to(a.pos)
        var dir=(a.pos-w.player.pos).normalized() if gap>w.use_range(a,"bite")*.86 else Vector2.ZERO
        if a.mode=="windup" and a.timer>.42:side=Vector2.ZERO
        if a.mode=="windup" and a.timer<=.42:
            if side==Vector2.ZERO:
                side=Wild.dir(a.yaw).orthogonal()
                if side.dot(w.player.pos-place)>0.:side=-side
            dir=side
        if a.mode=="lunge":dir=side
        if g.jump_now(w,a) and not w.b.jumps:w.act("jump")
        if g.exposed and w.cooldown.bite<=0.:w.act("bite")
        w.update(DT,dir)
        hear()
    print("Guardian ",site," evades ",totals.get("evade",0)," jumps ",totals.get("ready",0)," counters ",totals.get("counter",0)," waves ",totals.get("wave",0)," charges ",totals.get("scrape",0)," transitions ",phase_log)
    check(not w.down and site in w.p.blooms,"won via openings")
    check("evade" in phase_log and "wing" in phase_log,"timed jump and sidestep")
    check(totals.get("counter",0)>=2,"distinct openings")
    check(totals.get("wave",0)>0 and totals.get("scrape",0)>0,"both warning families")

func ending():
    prepare(w.nest.pos)
    w.p.level=6
    w.p.stage=5
    w.refresh_goals()
    w.refresh_stats()
    w.settle(w.nest.pos)
    m.attach(w)
    w.events.clear()
    w.complete()
    hear()
    check(wins.has("dawn") and m.main_track=="awakening","brood reveal")
    check(absf(m.opening+7.42-16.01)<.002,"fanfare cue")
    for i in 219:hear()
    check(m.main_track=="awakening","theme reaches film end")
    for i in 470:hear()
    check(m.main_track!="awakening","resume gameplay without looping fanfare")

const RARE={
    "sentinel":[Vector2(1.,15.),"browse","windfall"],
    "leviathan":[Vector2(12.,7.),"sift","scallop"],
    "drifter":[Vector2(4.,11.),"unearth","cache"],
    "redwind":[Vector2(12.,3.),"mantle","quill1"]}

func recorded(stem:String)->int:
    var result=0
    for key in totals:
        if key.begins_with(stem):result+=totals[key]
    return result

func rare(k:String):
    prepare(Wild.Continent.ENTRY)
    var a=w.ranges.rares[k]
    w.settle(a.pos+RARE[k][0])
    w.b.safe=.0
    w.events.clear()
    m.attach(w)
    var voice=Calls.animal(w,a)
    for i in 210:
        w.update(1./30.)
        hear(1./30.)
    var contact=recorded(RARE[k][1])
    var landing=recorded(RARE[k][2])
    var mouth=recorded("v_"+voice.type)
    print("Rare ",k," (",voice.type,") ",mouth," calls, ",contact," contacts, ",landing," landings. ",totals.keys())
    check(contact>=1 and contact<=2,"physical behaviour "+k)
    check(landing==1 and k in w.ranges.tracks.finds,"one dropped object "+k)
    check(k=="drifter" or mouth>0,"own register on encounter "+k)

func currents():
    const Inlets=preload("res://simulation/inlets.gd")
    for i in 2:
        var path=Inlets.CHANNELS[i]
        var dir=path[1].normalized()*(1. if i==0 else -1.)
        prepare(path[0]-dir*(path[2]+17.))
        var swim=0
        var crest=.0
        var peak=.0
        var drive=.0
        var pull=0
        for j in 540:
            w.update(.04,dir,true)
            hear(.04)
            if w.b.swim:
                swim+=1
                if w.ranges.inlets.pull>.0:pull+=1
                crest=maxf(crest,m.habitat.levels.wake)
                peak=maxf(peak,m.habitat.levels.submerged)
                drive=maxf(drive,m.habitat.current)
            if (w.player.pos-path[0]).dot(dir)>path[2]+17.:break
        var strokes=recorded("swim")
        var foam=recorded("eddy")
        print("Current ",i," swimmer ",swim," assisted ",pull,", strokes ",strokes," eddies ",foam,", water ",peak," wake ",crest," current ",drive," voices ",calls)
        check(swim>170 and pull>100 and crest>.124 and peak>.087 and drive>.61,"channel response "+str(i))
        check(foam>=2 and foam<=16 and strokes>4,"audible strokes "+str(i))
        check(calls.get("wild",0)>0 and calls.get("wild",0)<6,"wake companion "+str(i))

func shells():
    prepare(Wild.Continent.ENTRY)
    var n=w.nacre
    var i=0
    for k in n.fans:
        var site=n.fans[k]
        Wild.settings.difficulty=["Story","Normal","Wild"][i%3]
        w.settle(site.pos+Vector2(1.82,1.39))
        w.player.yaw=Wild.aim(site.pos-w.player.pos)
        w.b.safe=17.
        w.battle=.0
        w.events.clear()
        clear_log()
        n.attempt(w,site)
        var total=n.total
        var melody=[]
        var responses=[]
        for frame in 441:
            w.update(DT)
            if n.open and n.at>=.481:w.act("use")
            for e in w.events:
                if e.event!="cry" or not e.get("shell"):continue
                var resident=e.at.is_finite()
                var owner=w.actors[e.owner_id] if resident else w.b
                var notes=melody if resident else responses
                var ratio=[1.3348399,1.,.6674199][int(e.song.right(1))]
                var heard=e.pitch*ratio
                if notes.size()<total:check(absf(heard-n.PITCH[notes.size()])<.021,"matched shell pitch "+k)
                notes.append(e.song)
                check(owner.vocal.song==e.song and owner.vocal_at<=w.clock,"shell mouth and voice "+k)
                check(e.duration<.71 and e.duration>.32,"quick response "+k)
            hear()
            if not n.active:break
        print("Garden ",k,"  ",melody,"  ",responses,"  prize ",wins," chimes ",recorded("chime")," clicks ",recorded("pearl")," from ",total)
        check(k in w.p.shells and n.mistakes==0,"resolved garden "+k)
        check(melody.size()==total and responses.size()==total,"matching singer count "+k)
        check(recorded("pearl")==total and recorded("chime")==total,"distinct cues "+k)
        check(recorded("nacre")==1 and recorded("song_")==total*2,"one prize "+k)
        i+=1

func _ready():
    var prior=Wild.settings.difficulty
    Wild.settings.difficulty="Normal"
    add_child(sky)
    sky.setup()
    add_child(m)
    if "--gardens" in OS.get_cmdline_user_args():shells()
    elif "--island" in OS.get_cmdline_user_args():
        for k in RARE:rare(k)
        currents()
    else:
        prepare(Wild.Continent.ENTRY)
        nest("den4","pace")
        nest("den10","hush")
        race()
        chorus()
        Wild.settings.difficulty="Wild"
        guardian("ember")
        guardian("star")
        ending()
    m.shutdown()
    Wild.settings.difficulty=prior
    for i in 3:await get_tree().process_frame
    print("Campaign audio ",checks," checks, ",faults," failures")
    get_tree().quit(1 if faults else 0)

