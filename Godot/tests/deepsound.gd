extends Node
## godot --headless --audio-driver Dummy --path Godot res://tests/deepsound.tscn -- --qa
## Exercise live simulation events, the camera and the real Godot audio graph.
## The optional --capture pass measures stereo returns through the master bus.
const World=preload("res://simulation/simulation.gd")
const Mix=preload("res://sound/mixer.gd")
const Climate=preload("res://world/climate.gd")
const DT=.041
var w:World
var m=Mix.new()
var sea=m.deep
var sky=Climate.new()
var eye=Camera3D.new()
var checks=0
var faults=0
var heard={}

func expect(ok:bool,note:String):
    checks+=1
    if ok:return
    faults+=1
    if faults<16:push_error("Reef audio · "+note)

func voice(key:String):
    for v in sea.near+sea.far:
        if (v.playing or v.stream_paused) and v.get_meta("clip","").begins_with(key):return v
    return null

func listen(dt=DT,paused=false,edit=false):
    var field=m.field
    var rng=field.rng.state
    for e in field.events:
        m.event(e)
    field.events.clear()
    m.tick(dt,sky,edit,paused)
    expect(field.rng.state==rng,"mixing never advances wildlife")
    for v in sea.near+sea.far:
        if not v.playing or v.get_meta("seen",-1)==v.get_meta("sequence"):continue
        v.set_meta("seen",v.get_meta("sequence"))
        var key=v.get_meta("clip")
        heard[key]=heard.get(key,0)+1

func swim(n:int,input=Vector2.ZERO,fast=false):
    for i in n:
        w.update(DT,input,fast)
        var p=w.player.pos
        eye.position=Vector3(p.x,-w.dive.depth+.17 if w.dive.active else 1.47,p.y+4.14)
        listen()

func prepare(site:String):
    w=World.new()
    w.settle(w.dive.SITES[site][1] if site else Vector2(883.,638.))
    w.started=true
    w.b.safe=150.
    w.player.food=99.
    m.attach(w)
    swim(1)
    expect(w.dive.can_enter(w),"reachable "+site)

func descend():
    w.act("dive")
    swim(1)
    expect(w.dive.active and sea.entered and voice("plunge")!=null,"entry")
    expect(sea.lowpass!=null and m.layers.rain.bus==sea.OVERHEAD,"filtered weather")
    expect(sea.layers.soundings.bus=="Chorus" and voice("plunge").bus=="Effects","settings buses")
    expect(m.ears.global_position.distance_to(w.dive.body)<.001,"bearing starts at body")
    expect(sea.bank.loaded_bytes>0 and sea.bank.loaded_bytes<5*1024*1024,"seekable recording bank")

func bank():
    expect(sea.bank.header.size()>=37,"voices and beds")
    for k in sea.bank.header:
        var s=sea.bank.sample(k)
        expect(s and s.stereo and s.mix_rate==24000 and s.format==AudioStreamWAV.FORMAT_16_BITS,"stereo "+k)
        if not s:continue
        var pcm=s.data
        if k in sea.LOOPS:
            expect(s.loop_end>170000 and s.loop_mode==AudioStreamWAV.LOOP_FORWARD,"loop "+k)
            expect(pcm.slice(0,4)==pcm.slice(-4) and s.loop_end*4==pcm.size()-4,"seam "+k)
        else:expect(pcm.decode_s32(0)==0 and pcm.decode_s32(pcm.size()-4)==0,"fade "+k)
        var peak=0
        var mono=.0
        var stereo=.0
        for j in range(0,pcm.size(),228):
            var l=pcm.decode_s16(j)
            var r=pcm.decode_s16(j+2)
            peak=maxi(peak,maxi(absi(l),absi(r)))
            mono+=.25*(l+r)*(l+r)
            stereo+=.5*(l*l+r*r)
        expect(peak>1300 and peak<27900 and mono>.38*stereo,"headroom and mono "+k)
    expect(sea.bank.loaded_bytes<10*1024*1024,"decoded budget")

func trip():
    var d=w.dive
    swim(40)
    expect(sea.weight>.81 and sea.lowpass.cutoff_hz<931.,"settled underwater")
    expect(heard.has("fry0") and voice("fry")!=null,"outgoing signal and live return")
    var reply=voice("fry")
    if reply:
        expect(reply is AudioStreamPlayer3D and reply.bus=="Effects","directional school")
        expect(reply.global_position.distance_to(d.groups[0].center)<.001,"reply travels with school")
        m.hold_field()
        await get_tree().physics_frame
        await get_tree().physics_frame
        listen(DT,true)
        expect(reply.stream_paused,"photo holds a queued 3D reply")
        var t=sea.next_call
        for j in 14:listen(DT,true)
        expect(reply.stream_paused and sea.next_call==t and sea.levels.soundings<.412,"photo ambience")
        listen()
        expect(not reply.stream_paused,"leaving photo resumes the reply")
    w.press_movement("dash",w.player.pos.direction_to(Wild.pos(d.target)))
    listen()
    expect(voice("wash")!=null,"kick")
    for i in 171:
        if d.action==d.ANSWER:break
        swim(1,w.player.pos.direction_to(Wild.pos(d.target)))
    expect(d.action==d.ANSWER,"call distance")
    w.act("hail")
    listen()
    expect(voice("shoal")!=null,"call the juveniles")
    w.act("sense")
    swim(16)
    expect(heard.has("reef_chime"),"shelter returns a different note")
    for i in 196:
        if d.action==d.CLEAR:break
        swim(1,w.player.pos.direction_to(Wild.pos(d.target)))
    expect(d.saved==1 and heard.get("surge_chord",0)==1 and voice("harbor")!=null,"rescue")
    expect(heard.keys().any(func(k):return k.begins_with("left")) and heard.keys().any(func(k):return k.begins_with("right")),"alternating pulls")
    for v in sea.near+sea.far:v.stop()
    swim(296)
    expect(heard.keys().any(func(k):return k.begins_with("distance")),"instrumental breath")
    expect(heard.keys().any(func(k):return k.begins_with("pelagic")),"distant animal")
    expect(heard.keys().any(func(k):return k.begins_with("fins")),"nearby school")
    w.act("jump")
    for i in 95:
        if not d.active:break
        swim(1)
    expect(not d.active and heard.get("surface",0)==1,"single breach")
    m.hold_field()
    for i in 44:listen(DT,true)
    listen()
    expect(not sea.held and not sea.lowpass and sea.weight==.0,"surface transition across a pause")
    expect(m.layers.rain.bus=="Chorus" and not sea.layers.coral.playing,"field restored")

func settings():
    var original=Wild.settings.duplicate(true)
    var lanes={"ambience":"Chorus","effects":"Effects","music":"Orchestra"}
    for key in lanes:
        Wild.settings[key]=.0
        m.apply_settings()
        expect(AudioServer.is_bus_mute(AudioServer.get_bus_index(lanes[key])),"mute "+key)
        Wild.settings[key]=original[key]
    Wild.settings.sound=false
    m.apply_settings()
    for bus in lanes.values():expect(AudioServer.is_bus_mute(AudioServer.get_bus_index(bus)),"global mute "+bus)
    Wild.settings=original
    m.apply_settings()
    m.enter_album()
    listen(DT,true)
    expect(m.player_mode and m.solo.playing and not sea.lowpass and not sea.entered,"isolated album")
    for v in sea.near+sea.far+sea.layers.values():expect(not v.playing and not v.stream_paused,"no leaked tail "+v.name)
    m.leave_album()
    listen()
    expect(sea.entered and sea.lowpass!=null,"resume in water")
    var buses=AudioServer.bus_count
    var sources=sea.get_child_count()
    var trial=World.new()
    trial.dive.practice=true
    m.listen_to(trial)
    for i in 3:
        trial.settle(trial.dive.SITES.amber[1])
        trial.started=true
        trial.act("dive")
        trial.update(DT)
        listen(DT,false,true)
        expect(voice("plunge")!=null and sea.entered,"practice dive "+str(i))
    m.listen_to(null)
    expect(not sea.entered and m.ears.global_position.distance_to(w.dive.body)<.001,"return to campaign")
    listen()
    expect(AudioServer.bus_count==buses and sea.get_child_count()==sources,"bounded players and buses")
    prepare("fans")
    expect(not sea.entered and not sea.lowpass and not sea.held,"lineage reset")
    for v in sea.near+sea.far:expect(not v.stream and not v.has_meta("fish"),"release previous lineage")

func emergency():
    w.act("dive")
    swim(23)
    var d=w.dive
    var fish=d.groups[0]
    fish.came=true
    fish.leeway=2.89
    swim(1)
    expect(heard.has("lost_fin") and voice("lost_fin")!=null,"a real straggler")
    if voice("lost_fin"):expect(voice("lost_fin").global_position.distance_to(fish.center)<.001,"straggler bearing")
    # Fill every local lane with low-priority contacts before a warning.
    for i in 12:m.effect("exhale")
    for amount in [.223,.094]:
        d.last_air=amount
        d.breath=amount
        swim(2)
    expect(heard.get("pressure",0)==2,"two protected air warnings")
    m.hold_field()
    m.attach(w)
    expect(sea.near.all(func(v):return not v.playing and not v.stream_paused),"no frozen warning after reload")

func family():
    w=World.new()
    var group=w.tidebells
    group.start(w,"sound")
    var place=Wild.pos(group.adult)+Vector2(6.,1.)
    w.settle(place)
    w.started=true
    w.b.safe=140.
    w.player.food=95.
    m.attach(w)
    swim(60)
    expect(group.present and not sea.entered and voice("deepbell")!=null,"wildlife audible from above")
    if voice("deepbell"):
        var v=voice("deepbell")
        expect(v.global_position.distance_to(group.snout())<.001,"tracks the snout")
        expect(absf(v.pitch_scale-group.tune)<.001,"family tuning")
    w.act("dive")
    swim(25)
    expect(group.playing and w.dive.active,"join the family")
    for j in 215:
        if group.conversation==group.ANSWER:break
        swim(1)
    expect(group.conversation==group.ANSWER and heard.has("bellrise") and heard.has("belldive"),"listen to each child")
    w.act("sense")
    swim(1)
    expect(group.wrong>.0,"repeat a missed note")
    for note in group.refrain:
        swim(18)
        w.act("sense" if not note else "hail")
        listen()
    swim(12)
    expect(heard.has("bellclear") and group.conversation==group.DANCE,"adult and calf cadence")
    for i in 8:
        m.effect("exhale")
        m.effect("fry",1.,.76,w.player.pos+Vector2(21.,2.))
    m.effect("pressure")
    expect(voice("pressure")!=null,"oxygen warning over the family")
    prepare("amber")
    expect(not sea.bells and not voice("bellclear"),"clean song handover")
    var id=w.player.pos
    m.effect("deepbell",.92,.813,id+Vector2(45.,.0))
    var direct=voice("deepbell")
    expect(direct!=null,"direct call")
    var level=direct.volume_db if direct else .0
    if direct:direct.stop()
    m.effect("deepbell",.92,.813,id+Vector2(165.,.0))
    var far=voice("deepbell")
    expect(far!=null and far.volume_db<level-6. and far.volume_db>level-12.,"far falloff")
    var index=m.event_count
    m.effect("bellrise",1.,.7,id+Vector2(60.,.0))
    m.effect("deepbell",1.,.7,id+Vector2(201.,.0))
    expect(index==m.event_count,"range guards")
    m.effect("bellwake",1.,.7,id+Vector2(13.,.0))
    expect(voice("bellwake")!=null,"breathy wake")
    var wake=w.player.pos+Vector2(9.76,14.831)
    m.effect("breaker",.919,.914,wake)
    var splash=voice("breaker")
    expect(splash and Wild.pos(splash.global_position).distance_to(wake)<.01,"real impact source")
    if splash:
        var point=splash.global_position
        var group0=w.tidebells
        group0.adult+=Vector3(2.1,-1.,-1.)
        sea.track_call(m,splash,"breaker",group0)
        expect(splash.global_position==point,"stationary wake")

func _ready():
    var saved=Wild.settings.duplicate(true)
    Wild.settings.difficulty="Normal"
    add_child(sky)
    sky.setup()
    add_child(eye)
    eye.current=true
    add_child(m)
    prepare("amber")
    expect(not sea.bank.source and not sea.get_child_count() and not sea.lowpass,"land has no reef resources")
    descend()
    await trip()
    prepare("")
    w.act("dive")
    swim(61)
    expect(not w.dive.at and sea.layers.soundings.playing and not sea.layers.coral.playing,"open water")
    settings()
    emergency()
    family()
    bank()
    if "--capture" in OS.get_cmdline_user_args():await stereo()
    m.shutdown()
    expect(not sea.bank.source and not sea.lowpass and not sea.bank.loaded_bytes,"close bank")
    Wild.settings=saved
    for i in 4:await get_tree().process_frame
    print("Reef audio ",checks," checks, ",faults," failures")
    get_tree().quit(1 if faults else 0)

var capture=AudioEffectCapture.new()
var peak=.0

func window(seconds:float):
    var frames=0
    var energy=Vector2.ZERO
    var target=roundi(seconds*AudioServer.get_mix_rate())
    while frames<target:
        await get_tree().process_frame
        var n=capture.get_frames_available()
        if n==0:continue
        for sample in capture.get_buffer(n):
            energy+=sample*sample
            peak=maxf(peak,maxf(absf(sample.x),absf(sample.y)))
        frames+=n
    return energy/frames

func stereo():
    # Play a pair in each direction through the real physics listener.
    # Audio time advances independently of the simulation on Dummy.
    var before=Wild.settings.duplicate(true)
    Wild.settings.sound=true
    Wild.settings.effects=.8
    Wild.settings.music=.0
    Wild.settings.ambience=.0
    m.apply_settings()
    prepare("amber")
    w.act("dive")
    swim(34)
    for v in sea.near+sea.far+m.local_pool+m.wild_pool:v.stop()
    eye.rotation=Vector3.ZERO
    m.follow_view()
    var idx=AudioServer.get_bus_effect_count(0)
    capture.buffer_length=8.
    AudioServer.add_bus_effect(0,capture)
    await window(.221)
    for key in ["fry","reef_chime","bellrise"]:
        for sign0 in [-1.,1.]:
            m.effect(key,1.,.713,w.player.pos+Vector2(44.*sign0,.0))
            var energy=await window(1.76)
            var level=linear_to_db(sqrt(energy.y/maxf(energy.x,1.e-12)))
            print("  ",key,"   right minus left ",snappedf(level,.1)," dB")
            expect(level*sign0>3. and maxf(energy.x,energy.y)>.00001,"stereo "+key)
    Wild.settings.sound=false
    m.apply_settings()
    await window(.291)
    m.effect("ping")
    var silence=await window(.814)
    expect(silence.length_squared()<1.e-14,"master mute")
    expect(peak>.031 and peak<.964 and not capture.get_discarded_frames(),"uncut capture")
    AudioServer.remove_bus_effect(0,idx)
    Wild.settings=before
    m.apply_settings()
    print("  peak ",snappedf(linear_to_db(peak),.1)," dBFS  dropped ",capture.get_discarded_frames())
