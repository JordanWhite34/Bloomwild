extends "res://tests/editor.gd"
const Tone=preload("res://sound/call.gd")
const Life=preload("res://simulation/simulation.gd")
const Archive=preload("res://simulation/archive.gd")
const Design=preload("res://simulation/designs.gd")
const Mix=preload("res://sound/mixer.gd")
const Templates=preload("res://simulation/templates.gd")
const Family=preload("res://simulation/inheritance.gd")
const Territory=preload("res://simulation/colonies.gd")
const Biome=preload("res://world/climate.gd")
var checked=0
var problems=0
var mixer=Mix.new()
func check(ok:bool,tag:String):
    checked+=1
    if not ok:
        problems+=1
        if problems<8:push_error("Voice "+tag)

func sound_check():
    var profiles={}
    var clips={}
    for key in Tone.CATALOG:
        var data=Tone.shape(key)
        var sample:AudioStream=load("res://sound/effects/v_"+key+".wav")
        check(absf(sample.get_length()-data.seconds)<.0001 and data.level.size()>=data.seconds*30.-.001,"timing "+key)
        check(data.level[0]==.0 and data.level[-1]==.0 and data.level.max()>=242.,"bounds")
    var w=Life.new()
    mixer.attach(w)
    var c=Biome.new()
    add_child(c)
    c.setup()
    w.started=true
    for id in Wild.book.species+Templates.profiles()+["ridgeback"]:
        var g=Templates.sculpt(id)
        check(not g.has("call"),"natural posture "+id)
        var adult=Tone.character(g)
        var child=Tone.character(g,.66,.29,1.)
        check(child.type==adult.type and child.pitch>adult.pitch,"smaller throat "+id)
        check(Tone.jaw(adult,-.2)==.0 and Tone.jaw(adult,100.)==.0,"no post roll")
        profiles[adult.type]=true
        for g_type in Tone.CATALOG:
            var sample=g.duplicate(true)
            Tone.store(sample,{"register":g_type,"pitch":3.25,"body":.514})
            var clean=Design.clean(JSON.parse_string(JSON.stringify(sample,"",true,true)))
            check(Design.clean(clean)==clean and clean["call"]==sample["call"],"round trip "+id)
            var custom=Tone.character(clean)
            check(custom.type==g_type and custom.color==.514 and custom.second!=g_type,"independent tracks")
            check(custom.second in Tone.CATALOG,"organ")
            var envelope=0.
            for i in 73:envelope=maxf(envelope,Tone.jaw(custom,i*custom.duration/72.))
            check(envelope>.456 and envelope<=1.,"visible motion")
            clips[g_type]=true
    check(profiles.size()>=10 and clips.size()==13,"call variety")
    var wanted={"register":"snarl","pitch":-2.75,"body":.72}
    var sample=w.player.model.duplicate(true)
    Tone.store(sample,wanted)
    check(Tone.clean({"register":"../../hack","pitch":INF,"body":"09"})=={},"unrecognized inputs")
    check(Tone.clean({"pitch":-39,"body":214})=={"pitch":-6.,"body":1.},"clamp")
    check(Family.weave(w.player.model,sample,{"mouth":1.}).get("call")==wanted,"inherit from throat")
    check(Family.weave(w.player.model,sample,{"frame":1.}).get("call")==null,"no unrelated import")
    var original=w.player.model.duplicate(true)
    w.player.model=sample
    var location=Territory.near_player(w,"herd0")
    check(w.colony.commit(w,"herd0",sample,"Rill",location,{"scale":1,"count":0}, {"2":original}),"voice on introduced herd")
    var clone=Archive.unpack(JSON.parse_string(JSON.stringify(Archive.pack(w),"",true,true)))
    check(clone and clone.player.model["call"]==wanted and clone.stock.appearance("herd0")["call"]==wanted,"retained across save")
    var seen={}
    for resident in w.animals:
        var voice=Tone.animal(w,resident)
        check(voice.type in clips and voice.duration<13.,"playable "+resident.kind)
        if seen.has(resident.kind):continue
        if resident.kind=="herd0":check(voice.type=="snarl","resident uses my voice")
        seen[resident.kind]=true
        w.events=[]
        var count=mixer.event_count
        var reply=Tone.utter(w,resident)
        check(w.events.back().event=="cry" and w.events.back().type==voice.type,"contact call")
        for player in mixer.wild_pool:player.stop()
        mixer.event(w.events.back())
        check(mixer.last_call.type==voice.type and mixer.event_count>count,"ready 3D bus "+resident.kind)
        check(Tone.motion(resident,w.clock+reply.duration*.5)==Tone.jaw(reply,reply.duration*.5),"sync")
    print("Individual calls ",seen.size()," families, ",profiles.size()," natural timbres and ",mixer.event_count," layers")
    check(seen.size()>=23,"all regional families")
    w.settle(location)
    mixer.foliage_timer=.0
    w.clock=14.5
    for player in mixer.wild_pool:player.stop()
    mixer.landscape(.043,c,false,false)
    check(mixer.last_call.type in Tone.CATALOG,"ambient on custom site")
    c.queue_free()

func cues():
    var w=Life.new()
    w.started=true
    w.day=.391
    var waiting=w.actors[w.ranges.dens.den24.adults[2]]
    var origin=waiting.pos+Vector2(0.,55.)
    w.settle(origin)
    for a in w.animals:
        if a!=waiting:a.asleep=true
    var was_seen=w.p.seen.duplicate()
    var stock=w.stock.appearance(waiting.kind).duplicate(true)
    var note=Tone.character(w.player.model)
    var before=w.player.dna
    w.clock=9.
    w.act("hail")
    var echo=w.contact_call
    check(echo.target==waiting.id and not echo.speaker and w.events.back().type==note.type,"unfamiliar call")
    var jobs=w.events.size()
    w.act("hail")
    check(w.events.size()==jobs,"breath rest")
    w.clock=echo.after+.003
    echo.tick(w)
    check(echo.speaker==waiting.id and not echo.target and echo.animal_name=="Unknown call","occluded respondent")
    check(echo.side==waiting.pos and w.events[-1].at.distance_to(origin)<20. and echo.until>w.clock,"audible distance")
    check(w.p.seen==was_seen and w.player.dna==before and w.duet.is_empty() and waiting.sing==.0,"no unearned discovery")
    w.clock=echo.ready+.3
    w.p.seen.append(waiting.kind)
    Tone.store(stock,{"register":"trumpet"})
    check(w.stock.assign(w,waiting.kind,stock),"change the flock")
    w.act("hail")
    w.clock=echo.after+.01
    echo.tick(w)
    check(echo.familiar and w.events[-1].type=="trumpet","heard custom animal")
    w.clock=echo.ready+.41
    w.act("hail")
    w.battle=.51
    echo.tick(w)
    check(echo.target=="" and echo.speaker=="","no combat interference")
    w.battle=.0
    w.clock+=11.
    w.act("hail")
    w.start_song(waiting,"Roost",3,1)
    check(not echo.speaker and not echo.target and not w.b.has("vocal") and not waiting.has("vocal"),"duet clear")

func _ready():
    graphics=DisplayServer.get_name()!="headless"
    add_child(mixer)
    if not graphics:
        sound_check()
        cues()
    var w=Life.new()
    mixer.attach(w)
    e=Editor.new()
    add_child(e)
    e.lineups.stock=w.stock
    e.setup(w.player,1)
    e.testable=true
    e.hear.connect(mixer.vocal)
    var original=e.w.state.duplicate(true)
    await get_tree().process_frame
    e.act("calls")
    var desk=e.calls_panel
    check(e.modal=="voice" and e.s.sounding.type=="stone","open calls")
    check(mixer.last_call.pitch==e.s.sounding.pitch and e.s.action=="Call","live audition")
    e.s.stopped=true
    e.s.clock=.73
    e.s.dirty=true
    desk.meter(e)
    await capture("voice-natural")
    e.act("voice:key_reed")
    e.act("voice:age2")
    e.act("voice:cam_Head")
    desk.sliders.pitch[0].value=-4.75
    desk.sliders.body[0].value=.72
    desk.step(e,1.)
    check(mixer.last_call.type=="reed" and e.s.actor.juvenile>.71 and mixer.last_call.color==.72,"young voice")
    e.s.stopped=true
    e.s.clock=.67
    e.s.dirty=true
    desk.meter(e)
    await capture("voice-small")
    check(e.w.state==original,"no mutation")
    e.act("voice:cancel")
    check(e.w.state==original and not e.w.is_dirty and e.s.actor.juvenile==.0,"cancel")
    e.act("calls")
    e.act("voice:key_tide")
    e.act("voice:play")
    desk.sliders.pitch[0].value=2.25
    e.act("voice:apply")
    check(not e.modal and e.w.prior.size()==1 and e.w.draft.get("call",{}).get("pitch")==2.25,"voice edit")
    check(e.w.price==0 and e.w.dna==w.player.dna,"free timbre")
    e.act("action:Call")
    check(mixer.last_call.type=="tide","usual play")
    e.act("undo")
    check(e.w.state==original,"one undo")
    e.act("redo")
    e.act("calls")
    e.act("voice:reset")
    e.act("voice:apply")
    check(not e.w.draft.has("call"),"neutral recipe restored")
    await field(w)
    e.act("group:Jaws")
    await capture("voice-jaws")
    mixer.shutdown()
    print("Calls ",checked," checks, ",problems," failures")
    get_tree().quit(int(problems!=0))

func field(w):
    var before=e.w.state.duplicate(true)
    e.act("calls")
    var desk=e.calls_panel
    e.act("voice:wild")
    check(not desk.voices and desk.wild,"empty listening guide")
    await capture("voice-discover")
    e.act("voice:cancel")
    for a in w.animals:
        if a.kind in e.wild_calls or a.boss or a.role=="young":continue
        var rec=Tone.trace(Tone.animal(w,a))
        rec.name=w.fauna[a.kind].name
        e.wild_calls[a.kind]=rec
    var total=e.wild_calls.size()
    e.act("calls")
    e.act("voice:toggle")
    check(desk.wild and desk.source and desk.voices.size()==total and total>=20,"wild call browser")
    await capture("voice-recordings")
    var ids={}
    for i in total:
        var id=desk.voices[desk.wild_index]
        ids[id]=true
        var note=e.wild_calls[id]
        check(mixer.last_call.type==note.type and is_equal_approx(mixer.last_call.pitch,note.pitch),"hear field sample "+id)
        check(mixer.last_call.second==note.second and e.s.action=="Idle" and is_same(desk.last_heard,e.s.sounding),"original is separate")
        e.act("voice:match")
        check(e.s.sounding.type==note.type and e.s.sounding.second==note.second and not desk.source,"adaptation "+id)
        check(e.w.state==before,"no premature edit")
        e.act("voice:next")
    check(ids.size()==total and desk.wild_index==0,"cycle all recordings")
    e.act("voice:backward")
    check(desk.wild_index>0 and desk.wild_index>=total-desk.rows_visible,"last page")
    e.act("voice:forward")
    check(desk.wild_index==0,"wrap pages")
    e.act("voice:sample_2")
    var target=desk.voices[2]
    var ref=e.wild_calls[target]
    e.act("voice:match")
    var payload=desk.settings.duplicate(true)
    await capture("voice-adapted")
    e.act("voice:repeat")
    check(mixer.last_call.type==ref.type and desk.source and desk.settings==payload,"repeat the reference")
    e.act("voice:age2")
    check(not desk.source and e.s.sounding.hatch and desk.settings==payload,"same voice at hatching")
    e.act("voice:tones")
    check(not desk.wild and desk.settings==payload,"sliders after matching")
    e.act("voice:key_stone")
    check(not desk.settings.has("second"),"fresh original timbre restores organ sound")
    e.act("voice:cancel")
    check(e.w.state==before,"cancel transcription")
    e.act("calls")
    e.act("voice:wild")
    e.act("voice:sample_2")
    e.act("voice:match")
    e.act("voice:apply")
    check(e.w.draft.get("call")==payload and e.w.price==0,"apply reference")
    var model=Design.clean(JSON.parse_string(JSON.stringify(e.w.draft,"",true,true)))
    check(model.get("call")==payload and Tone.character(model).second==ref.second,"second voice travels")
    e.act("undo")
    check(e.w.state==before,"one undo for adapted voice")

