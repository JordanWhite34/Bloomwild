extends Node
## Record the running mixer with actual Godot buses, attenuation, stereo
## positions, damped reflections and limiter. Audio frames provide the
## transport so replay is stable under an offline render on the same CPU.
## godot --headless res://tests/audio_reel.tscn -- --qa [--signal | --duet | --grove | --coast]
## --walk=ridge, --walk=storm and --walk=night perform short field walks.
## --walk=ridgeback follows the first shockwave and answers the call.
## --walk=garden visits a Shell Garden through the real interaction.
## --walk=homeward flies the full return course, steering towards each rise.
## A duet can use a particular playable lineage with --founder=piper and
## an island species with --partner=mippit. No recording is loaded as music.
const World=preload("res://simulation/simulation.gd")
const Mix=preload("res://sound/mixer.gd")
const Climate=preload("res://world/climate.gd")
const Founders=preload("res://simulation/founders.gd")
const Calls=preload("res://sound/call.gd")
var m=Mix.new()
var w:World
var sky=Climate.new()
var listener=Camera3D.new()
var capture=AudioEffectCapture.new()
var output=PackedVector2Array()
var sr=0
var pos=.0
var performing=false
var singer=""
var partner="mippit"
var founder="stalker"
var aligned=0
var phrases=0
var lead=0
var replies=0
var actor={}
var editing=false
var ep=false
var ear=INF
var roaming=false
var coastal_worlds={}
var errors=0
var jitter=.0
var file="field"
var bus_index=0
var walk=""
var events={}
var latest=-1
var peak_height=.0
var cam_yaw=.0
var brightness=.0
var calls_fired=0
var epic_stage=""
var jumped=false

func open():
    sr=roundi(AudioServer.get_mix_rate())
    # Leave enough capture space for a briefly stalled UI thread when
    # an offline render and a recording share the same machine.
    capture.buffer_length=12.4
    bus_index=AudioServer.get_bus_effect_count(0)
    AudioServer.add_bus_effect(0,capture)

func send():
    for row in w.events:
        if walk=="garden" and row.event in ["sound","cry"]:
            if row.event=="cry" and row.get("shell"):
                if row.at.is_finite():lead+=1
                else:replies+=1
            print("At %.3f %s"%[output.size()/float(sr),row.get("song",row.get("id",""))])
        if walk in ["ridge","night"] and row.event=="cry":
            var distance=w.player.pos.distance_to(w.contact_call.side) if row.at.is_finite() else .0
            print("At %.3f  %s at %.1f m"%[output.size()/float(sr),row.type,distance])
        if walk and row.event=="sound":
            events[row.id]=events.get(row.id,0)+1
            if walk=="homeward":print("At %.3f %s @%.1f, x %.2f m"%[output.size()/float(sr),row.id,w.tailwind.age,w.player.pos.x])
        m.event(row)
        if not performing:continue
        var t=output.size()/float(sr)
        if row.event=="note":
            if row.reply:
                replies+=1
                if row.get("in_time",false):aligned+=1
            else:lead+=1
            print("At %.3f  "%t,m.motion.last_song,"  ","answer" if row.reply else "lead","  + harmony" if row.get("in_time",false) else "")
        elif row.event=="sound":print("At %.3f  "%t,row.id)
    w.events.clear()

func move(sec:float):
    var dt=clampf(sec,.0001,.186)
    if walk:walk_frame(dt)
    elif roaming:w.update(dt)
    elif performing and w.duet:
        w.update(dt)
        if w.duet and w.duet.phase=="echo":
            var d=w.duet
            if d.reply==0 and d.timer<=-.284:
                w.answer(d.notes[0])
                phrases+=1
            elif d.reply>0 and w.clock-d.last_note>=d.interval-.014:
                w.answer(d.notes[d.reply])
    else:w.clock+=dt
    if not walk:
        listener.global_position=Wild.point(w.player.pos+Vector2(.0,3.2),2.134)
        if is_finite(ear):listener.global_position.y=ear
        listener.look_at(Wild.point(w.player.pos,.978))
    if ep:w.epic.update(w,dt)
    send()
    m.tick(dt,sky,editing,false)

func frames(time:float):
    pos+=time
    var stop=roundi(pos*sr)
    while output.size()<stop:
        await get_tree().process_frame
        var n=capture.get_frames_available()
        if n<=0:continue
        var frames=capture.get_buffer(n)
        output.append_array(frames)
        var dt=n/float(sr)
        if performing and w.duet:jitter=maxf(jitter,dt)
        while dt>.0:
            move(minf(dt,1./28.))
            dt-=1./28.

func save():
    AudioServer.remove_bus_effect(0,bus_index)
    var audio=AudioStreamWAV.new()
    audio.stereo=true
    audio.mix_rate=sr
    audio.format=AudioStreamWAV.FORMAT_16_BITS
    var samples=PackedByteArray()
    samples.resize(output.size()*4)
    var peak=.0
    var energy=.0
    for i in output.size():
        var v=output[i]
        peak=maxf(peak,maxf(absf(v.x),absf(v.y)))
        energy+=v.length_squared()*.5
        samples.encode_s16(i*4,clampi(roundi(v.x*32767),-32767,32767))
        samples.encode_s16(i*4+2,clampi(roundi(v.y*32767),-32767,32767))
    audio.data=samples
    var rms=linear_to_db(sqrt(energy/output.size()))
    var result=audio.save_to_wav(Wild.captures+"score/"+file+".wav")
    var lost=capture.get_discarded_frames()
    if peak>.972 or peak<.034 or lost!=0 or result!=OK:errors+=1
    print("Mix ",output.size()," stereo frames at ",sr,", peak ",snappedf(linear_to_db(peak),.01),
        " dBFS, RMS ",snappedf(rms,.01)," dBFS, dropped ",lost,", errors ",errors)

func mark(label:String):
    print("At %.3f  "%pos,label,"  events ",m.event_count,"  ",m.main_track)

func arrange(grove:bool):
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--partner="):partner=arg.trim_prefix("--partner=")
        if arg.begins_with("--founder="):founder=arg.trim_prefix("--founder=")
    if not founder in Founders.KIN:founder="stalker"
    w.started=true
    w.player.model=Founders.design(founder)
    w.refresh_stats()
    w.b.safe=90.
    if grove:
        w.p.level=4
        w.p.stage=3
        w.refresh_goals()
        w.refresh_stats()
        w.settle(w.sites.grove.pos+Vector2(.0,1.341))
        singer="grove"
    else:
        var best=INF
        for a in w.animals:
            if a.kind!=partner or a.role in ["young","giant","raider"] or a.boss:continue
            var dist=a.pos.distance_squared_to(w.player.pos)
            if dist<best:
                actor=a
                best=dist
        if not actor:
            errors+=1
            push_error("No wild singer "+partner)
            return
        w.settle(actor.pos+Vector2(1.32,1.48))
        singer=actor.kind
    w.events.clear()
    file="duet_"+singer+"_"+founder
    performing=true

func live_duet():
    print("Performers  ",w.sites.grove.title if not actor else w.fauna[singer].name," / ",Founders.KIN[founder][0])
    await frames(1.21)
    if not actor:w.begin_trial("grove")
    else:w.sing_to(actor)
    send()
    if not w.duet:
        errors+=1
        push_error("Unable to begin duet")
        return
    while w.duet and pos<42.:await frames(.087)
    await frames(3.21)
    print("Rounds ",phrases,", lead ",lead,", answers ",replies,", accented ",aligned,", result ",m.motifs.recent)
    print("Longest mixer callback ",snappedf(jitter,.001)," s")
    var learned=singer in w.p.cadences
    var success=singer in (w.p.friendships if actor else w.p.blooms)
    if not learned or not success or w.duet or lead==0 or lead!=replies or aligned!=replies-phrases:errors+=1

func field_test():
    w.started=true
    w.p.level=2
    w.player.model=Founders.design("stalker")
    w.refresh_stats()
    w.settle(Wild.Continent.ENTRY)
    w.b.safe=90.
    actor=w.animals[0]
    for a in w.animals:
        if a.kind=="reed" and a.role!="young":actor=a;break
    for stage in ["grass","stone","wade","swim","hunt","duet","voice","sky","epic","end"]:
        mark(stage)
        match stage:
            "grass","stone","wade","swim":
                var target={"grass":Wild.Continent.ENTRY,"stone":Vector2(36.,-6.),"wade":Vector2(-18.,29.),"swim":Vector2(4.,43.)}[stage]
                w.settle(target)
                if stage=="stone":w.region="basalt"
                if stage=="wade":w.b.swim=false
                if stage=="swim":w.b.swim=true
                m.foliage_timer=37.
                w.b.moving=1.
                w.b.speed=4.9
                if stage=="grass":await frames(1.32)
                for i in 10:
                    m.effect("step" if stage in ["grass","stone"] else "splash",
                        .882+.196*fposmod(i*.379,1.),.39 if i%2==0 else .328)
                    await frames(.251)
            "hunt":
                w.b.moving=.0
                w.b.speed=.0
                w.settle(Wild.Continent.ENTRY)
                w.player.stamina=27.
                m.effect("eat")
                await frames(1.1)
                m.effect("sense")
                await frames(1.35)
                m.effect("dash")
                await frames(.618)
                m.effect("bite")
                m.effect("chomp")
                await frames(.831)
            "duet":
                w.start_song(actor,w.fauna[actor.kind].name,3,1)
                var phrase=w.duet.notes.duplicate()
                w.duet.heard=phrase.size()
                await frames(.62)
                for reply in [false,true]:
                    for i in phrase.size():
                        var span=World.Journal.beat(w.duet.token,i,phrase.size(),0)
                        m.event({"event":"note","key":phrase[i],"reply":reply,"seconds":span,"in_time":reply and i>0})
                        await frames(span)
                    if not reply:m.effect("turn")
                    await frames(.34)
                w.duet={}
                w.sound("duet")
                await frames(1.11)
            "voice":
                editing=true
                m.effect("focus")
                await frames(.22)
                m.effect("tap")
                await frames(.31)
                m.effect("toggle_on")
                await frames(.39)
                m.effect("attach")
                await frames(.447)
                var voice=Calls.character(w.player.model)
                m.vocal(voice)
                await frames(voice.duration+.141)
                m.effect("success")
                await frames(1.)
            "sky":
                editing=false
                w.b.glide=true
                w.b.speed=8.73
                w.region="ridge"
                w.b.y=48.
                m.effect("flap")
                await frames(1.431)
                sky.rain=.618
                sky.lightning=.8
                await frames(.213)
                sky.lightning=.0
                await frames(2.74)
                w.b.glide=false
                w.b.speed=.0
                sky.rain=.19
            "epic":
                w.settle(w.epic.BANK)
                w.b.safe=99.
                w.player.health=w.health_max
                w.b.immunity=40.
                w.epic.reveal(w,true)
                await frames(.94)
                if not w.epic.investigate(w):errors+=1
                ep=true
                for k in 19:
                    await frames(.991)
                    print("  ",w.epic.stage,"  ",m.event_count)
                ep=false
            "end":
                w.epic.stage="sleep"
                w.epic.active=false
                w.epic.present=false
                w.battle=.0
                w.emit("finish")
                await frames(12.)

func coast_test():
    file="seascape"
    w.started=true
    w.p.zones=Wild.regions.duplicate()
    w.p.seen=Wild.book.species.duplicate()
    w.player.model=Founders.design("littoral")
    w.refresh_stats()
    w.settle(Vector2(-117.,-81.))
    m.attach(w)
    mark("inlet")
    await frames(2.131)
    w.sound("splash",1.,.75)
    w.b.speed=4.87
    w.b.moving=.964
    w.ranges.inlets.pull=.18
    mark("wake")
    Calls.utter(w,w.actors.current_0_1,.6)
    for i in 24:
        var stamp={"event":"sound","id":"splash","pitch":.883+.074*cos(i*4.),"gain":.31,
            "at":w.player.pos+Vector2(.76 if i%2==0 else -.76,.4),"hero_step":true}
        m.event(stamp)
        await frames(.262)
    mark("below")
    if m.habitat.pace<.67 or m.habitat.current<.79:errors+=1
    ear=-.437
    for i in 9:
        m.effect("splash",.87,.219)
        await frames(.334)
    print("Pressure ",m.habitat.submerged," wake ",m.habitat.pace," current ",m.habitat.current)
    if m.habitat.submerged<.919:errors+=1
    ear=.834
    w.ranges.inlets.pull=.0
    w.b.moving=.0
    w.b.speed=.0
    mark("break surface")
    await frames(2.316)
    if m.habitat.submerged>.054 or m.habitat.pace>.151 or m.habitat.current>.11:errors+=1
    ear=INF
    for k in ["leviathan","drifter"]:
        w=coastal_worlds[k]
        var a=w.ranges.rares[k]
        w.settle(a.pos+(Vector2(12.,7.) if k=="leviathan" else Vector2(4.,11.)))
        w.b.safe=.0
        w.events.clear()
        m.attach(w)
        var n=m.motion.voices.rare_count
        mark(k)
        roaming=true
        await frames(6.913)
        roaming=false
        print(k," encounters ",m.motion.voices.rare_count-n," finds ",w.ranges.tracks.finds.keys()," stage ",a.mode)
        if not k in w.ranges.tracks.finds:errors+=1
    editing=true
    mark("studio")
    await frames(2.13)
    for k in ["tap","focus","focus","back","toggle_on","toggle_off","attach","blocked","success","shutter","saved"]:
        m.effect(k)
        await frames(.32 if k in ["tap","focus","back"] else .587)
    await frames(1.813)
    mark("sliders")
    for id in ["sample_music","sample_ambience","sample_effects"]:
        var before=m.event_count
        for j in 3:
            m.effect(id)
            await frames(.073)
        if m.event_count!=before+1:errors+=1
        await frames(1.17)

func arrange_walk():
    Wild.settings.difficulty="Normal"
    Wild.settings.drain=false
    file=walk
    w.started=true
    w.p.stage=5
    w.p.level=6
    w.p.blooms=["tide","grove","ember","star"]
    w.p.seen=Wild.book.species.duplicate()
    w.p.zones=Wild.regions.duplicate()
    w.p.instincts=["trail","pack","spring","",""]
    w.player.model=Founders.design("piper" if walk=="homeward" else "stalker")
    if walk=="homeward":
        w.player.owned.append("wings")
        w.player.model.form.back="wings"
    w.refresh_stats()
    w.refresh_goals()
    w.player.food=93.
    w.player.health=w.health_max
    w.b.immunity=137.
    match walk:
        "ridgeback":
            w.p.stage=1
            w.p.level=2
            w.p.blooms=[]
            w.refresh_stats()
            w.refresh_goals()
            w.settle(w.epic.BANK)
            w.player.yaw=Wild.aim(w.epic.FORD-w.player.pos)+.149
            w.day=.623
            w.b.immunity=.0
            w.b.safe=3.
            w.player.health=w.health_max
        "garden":
            w.day=.413
            actor=w.nacre.fans.iris
            w.settle(actor.pos+Vector2(.618,1.671))
            w.player.yaw=Wild.aim(actor.pos-w.player.pos)
        "homeward":
            w.settle(w.sites.star.pos)
            w.day=.623
        "ridge":
            w.settle(w.sites.ember.pos+Vector2(-17.3,-24.9))
            w.day=.574
            w.approach(w.sites.star.pos)
        "storm":
            w.settle(Wild.at(Wild.tree_giants.front())+Vector2(3.16,.92))
            w.approach(w.sites.ember.pos)
            sky.preset="Rain"
            w.day=.478
            w.clock=24.8
        "night":
            w.settle(Wild.Continent.ENTRY)
            w.approach(w.ranges.dens.den6.pos)
            w.day=.903
        _:
            errors+=1
            return
    cam_yaw=w.player.yaw
    w.events.clear()
    sky.apply(w.day,w.days,w.clock,w.region)

func walk_frame(dt:float):
    var control=Vector2.ZERO
    var f=w.tailwind
    if f.active:
        var target=f.marker(w).pos
        control.x=clampf((target.x-w.player.pos.x)*.218,-1.,1.)
        if latest!=f.index:
            latest=f.index
            print("Rise ",latest," at %.3f   "%f.age,m.main_track,"   ",w.player.pos,"   altitude %.1f"%w.b.y)
    w.update(dt,control)
    peak_height=maxf(peak_height,w.b.jump)
    sky.apply(w.day,w.days,w.clock,w.region)
    if brightness<.4 and sky.lightning>.4:print("Flash at %.2f"%[output.size()/float(sr)])
    brightness=sky.lightning
    cam_yaw=lerp_angle(cam_yaw,w.player.yaw,1.-exp(-dt*3.611))
    var loc=w.player.pos-Wild.dir(cam_yaw)*(4.33 if f.active else 3.47)
    listener.global_position=Vector3(loc.x,w.b.y+2.07,loc.y)
    listener.look_at(Vector3(w.player.pos.x,w.b.y+.92,w.player.pos.y))
    if walk=="ridgeback":
        var e=w.epic
        if epic_stage!=e.stage:
            epic_stage=e.stage
            print("At %.3f  "%[output.size()/float(sr)],epic_stage,"   ",m.main_track)
        if e.stage in ["rear","slam"] and e.urgent and not jumped:
            w.act("jump")
            jumped=true
        elif e.stage=="rest" and e.elapsed>.43 and not calls_fired:
            w.act("sing")
            calls_fired+=1
    if walk=="garden" and w.nacre.active and w.nacre.at>=.501 and w.nacre.open:
        w.act("use")
    if walk in ["ridge","night"]:
        var here=output.size()/float(sr)
        if calls_fired==0 and here>8.02:
            calls_fired+=1
            w.act("hail")
        if calls_fired==1 and here>17.49:
            calls_fired+=1
            w.act("sense")

func walk_test():
    if walk=="ridgeback":
        await frames(.739)
        w.act("sense")
        await frames(1.787)
        w.act("use")
        await frames(21.361)
        print("Crossing ",w.epic.notes," calls, ",w.player.health," hp, jumped ",jumped," evaded ",w.epic.evaded)
        if w.epic.notes!=1 or not jumped or w.player.health!=w.health_max:errors+=1
        if not w.epic.active or m.main_track!="longwater":errors+=1
    elif walk=="garden":
        await frames(1.24)
        w.nacre.attempt(w,actor)
        await frames(10.14)
        print("Garden ",lead," calls, ",replies," replies, ",w.nacre.mistakes," missed, ",w.p.shells," song ",m.motifs.recent)
        if lead!=4 or replies!=4 or w.nacre.mistakes or not actor.id in w.p.shells:errors+=1
        if events.get("nacre",0)!=1 or events.get("pearl",0)!=4:errors+=1
    elif walk=="homeward":
        if not w.tailwind.begin(w):
            print("Flight unavailable")
            errors+=1
            await frames(.61)
            return
        while w.tailwind.active and pos<92.:
            await frames(.64)
        mark("arrival")
        if w.tailwind.active or not w.at_nest() or events.get("thermal",0)!=9 or events.get("homewind",0)!=1:errors+=1
        if peak_height<28. or m.main_track!="homeward":errors+=1
        print("Airspace %.2f s, height %.1f, lifts "%[w.tailwind.age,peak_height],w.tailwind.caught)
        await frames(4.1)
    else:
        if walk=="ridge":m.choose("crag",1.8,true)
        if walk=="night":m.choose("lanterns",1.8,true)
        mark(walk)
        await frames(12.6)
        mark("trail")
        await frames(11.5)
        mark("view")
        await frames(9.17)
        if walk=="storm" and m.main_track!="veil":errors+=1
        if w.p.distance<70.:errors+=1
    print(walk,"  events ",events,"  ",m.played,"  distance ",w.p.distance)
    mark("end")

func valley_test():
    # The animal is well outside the normal spatial cutoff. Measure a
    # complete, moving reply through the real game buses in both ears.
    var a=w.actors[w.ranges.dens.den24.adults[2]]
    var reply=w.contact_call
    a.asleep=false
    a.mode="idle"
    a.aggro=.0
    a.retreat=.0
    a.pain=.0
    for toward in [-1.,1.]:
        var right=toward>0.
        var offset=Vector2((132. if right else 77.)*toward,-17.)
        a.pos=w.player.pos+offset
        a.y=w.b.y+(24. if right else -12.)
        reply.origin=w.player.pos
        reply.target=a.id
        reply.after=w.clock
        reply.tick(w)
        if reply.speaker!=a.id:
            errors+=1
            return
        var from=output.size()
        mark("valley right" if right else "valley left")
        send()
        for i in 7:
            a.pos.y+=.63
            reply.tick(w)
            await frames(a.vocal.duration/7.)
        var power=Vector2.ZERO
        for j in range(from,output.size()):power+=output[j]*output[j]
        var db=linear_to_db(sqrt(maxf(1.e-10,power.x+power.y)/((output.size()-from)*2.)))
        var ratio=linear_to_db(sqrt(maxf(1.e-8,power.x)/maxf(1.e-8,power.y)))
        print("Call ",a.vocal.type," at %.1f m, %.1f dBFS RMS, L/R %.2f dB"%[offset.length(),db,ratio])
        if db< -54. or (ratio>-.71 if right else ratio<.71):errors+=1
        reply.clear()
        await frames(.553)

func signal_test():
    file="panning"
    w.started=false
    w.settle(Wild.Continent.ENTRY)
    m.foliage_timer=100.
    var original=Wild.settings.duplicate()
    Wild.settings.music=.0
    Wild.settings.ambience=.0
    m.apply_settings()
    await frames(.4)
    for toward in [-1.,1.]:
        var right=toward>0.
        mark("right" if right else "left")
        var from=output.size()
        var p=w.player.pos+Vector2(9.*toward,-2.)
        m.play_clip("echo",1.,.81,p,"Habitat",6,w.b.y+1.71)
        await frames(1.12)
        var col=Vector2.ZERO
        for j in range(from,output.size()):col+=output[j]*output[j]
        print("Channel power ",col)
        if col.x+col.y<.007:errors+=1
        var ratio=linear_to_db(sqrt(maxf(1.e-6,col.x)/maxf(1.e-6,col.y)))
        print("L/R %.3f dB"%ratio)
        if (right and ratio>-.5) or (not right and ratio<.5):errors+=1
    await valley_test()
    mark("passive")
    Wild.settings.sound=false
    m.apply_settings()
    await frames(.32)
    var start=output.size()
    m.effect("grow")
    m.play_clip("crush",.873,1.11)
    m.vocal(Calls.character(w.player.model))
    await frames(.915)
    var peak=.0
    for j in range(start,output.size()):peak=maxf(peak,output[j].abs().length())
    print("Muted peak ",peak)
    if peak>.00004:errors+=1
    Wild.settings=original
    m.apply_settings()
    mark("limiter")
    await frames(.36)
    for j in 12:m.play_clip("crush",.796,1.16,Vector2.INF,"Effects",5)
    await frames(2.33)

func _ready():
    add_child(sky)
    sky.setup()
    add_child(listener)
    listener.current=true
    print("Viewport 3D audio ",get_viewport().audio_listener_enable_3d," camera ",get_viewport().get_camera_3d()==listener)
    add_child(m)
    w=World.new()
    var args=OS.get_cmdline_user_args()
    for arg in args:
        if arg.begins_with("--walk="):walk=arg.trim_prefix("--walk=")
    if walk:arrange_walk()
    if "--duet" in args or "--grove" in args:arrange("--grove" in args)
    # Prepare both regions before starting the audio clock. Each rare
    # patrol has to start on its feeding grounds, independent of the other.
    if "--coast" in args:
        for k in ["leviathan","drifter"]:
            var region=World.new()
            region.p.level=4
            region.p.stage=3
            region.p.elapsed=34.
            region.p.zones=Wild.regions.duplicate()
            region.p.seen=Wild.book.species.duplicate()
            region.settle(Wild.Continent.ENTRY)
            region.refresh_goals()
            region.refresh_stats()
            region.player.health=region.health_max
            region.player.food=80.
            region.started=true
            region.battle=.0
            coastal_worlds[k]=region
    if errors:
        m.shutdown()
        get_tree().quit(1)
        return
    m.attach(w)
    open()
    if walk:await walk_test()
    elif performing:await live_duet()
    elif "--signal" in args:await signal_test()
    elif "--coast" in args:await coast_test()
    else:await field_test()
    save()
    m.shutdown()
    for i in 5:await get_tree().process_frame
    get_tree().quit(1 if errors else 0)

