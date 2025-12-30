extends Node
## Godot's headless server runs the same banks, buses and event arbitration.
## No external player, native audio hardware or field save is needed.
const Mix=preload("res://sound/mixer.gd")
const World=preload("res://simulation/simulation.gd")
const Climate=preload("res://world/climate.gd")
const Tone=preload("res://sound/call.gd")
const Forms=preload("res://simulation/templates.gd")
const Fingers=preload("res://simulation/appendages.gd")
const PerformanceAudio=preload("res://sound/performance.gd")
var m=Mix.new()
var w:World
var sky=Climate.new()
var checks=0
var faults=0

func expect(ok:bool,note:String):
    checks+=1
    if ok:return
    faults+=1
    if faults<13:push_error("Audio check failed "+note)

func stop_oneshots():
    for v in m.wild_pool+m.local_pool:v.stop()

func playing(key:String,pool:Array):
    for v in pool:
        if v.playing and v.get_meta("clip","")==key:return v
    return null

func frames(n:int,editor=false,paused=false):
    for i in n:m.tick(.05,sky,editor,paused)

func source_bank():
    expect(m.bank.header.size()>=368,"all new effects")
    var n=0
    for id in m.bank.header:
        var s=m.bank.sample(id)
        expect(s!=null,"sample "+id)
        if not s:continue
        expect(s.mix_rate==24000 and s.format==AudioStreamWAV.FORMAT_16_BITS,"format "+id)
        var data=s.data
        n+=data.size()
        var stereo=s.stereo
        var frames_in_clip=data.size()/(4 if stereo else 2)
        var duration=frames_in_clip/24000.
        var looped=s.loop_mode==AudioStreamWAV.LOOP_FORWARD
        expect(absf(s.get_length()-duration)<.000163,"length "+id)
        expect(duration>.061 and duration<14.,"length bounds "+id)
        expect((id in ["slipstream","boughs","surf","vent","wake","submerged"])==looped,"loop "+id)
        if looped:
            var stride=4 if stereo else 2
            expect(s.loop_begin==0 and s.loop_end==frames_in_clip-1 and s.loop_end*stride==int(m.bank.header[id][1]),"loop points "+id)
            for c in (2 if stereo else 1):
                expect(data.decode_s16(c*2)==data.decode_s16(s.loop_end*stride+c*2),"frame zero at wrap "+id)
                var diff=data.decode_s16(c*2)-data.decode_s16((s.loop_end-1)*stride+c*2)
                expect(abs(diff)<17311,"loop boundary "+id)
        else:expect(data.decode_s16(0)==0 and data.decode_s16(data.size()-2)==0,"no edge "+id)
        var magnitude=0.
        for i in range(0,data.size(),82):
            var value=absf(data.decode_s16(i)/32768.)
            magnitude=maxf(magnitude,value)
        expect(magnitude>.021 and magnitude<.861,"audible without clipping "+id)
        expect(is_same(m.bank.sample(id),s),"reuse "+id)
    expect(n==m.bank.loaded_bytes,"one asset per sound")
    expect(n<18*1024*1024,"entire decoded bank under 18 MiB")
    for kind in ["grass","silt","leaf","sand","stone","frost","wade","swim"]:
        var prior=""
        for round in 7:
            var seen={}
            for i in 6:
                for nearby in i+1:m.bank.variant(kind,6)
                var key=m.bank.variant(kind,6,"@hero")
                expect(key!=prior,"shuffle edge "+kind)
                expect(key not in seen and key in m.bank.header,"round "+kind)
                prior=key
                seen[key]=true
    print("Bank ",m.bank.header.size()," clips. PCM ",n," bytes")

func mixer():
    stop_oneshots()
    var setting=Wild.settings.duplicate(true)
    for id in ["Effects","Habitat","Chorus","Orchestra"]:
        var i=AudioServer.get_bus_index(id)
        expect(i>=0,"bus "+id)
        Wild.settings.sound=false
        m.apply_settings()
        expect(AudioServer.is_bus_mute(i),"all mute "+id)
        Wild.settings.sound=true
        var key="music" if id=="Orchestra" else "ambience" if id=="Chorus" else "effects"
        var prior=Wild.settings[key]
        Wild.settings[key]=.337
        m.apply_settings()
        var db=AudioServer.get_bus_volume_db(i)
        expect(not AudioServer.is_bus_mute(i) and absf(db-linear_to_db(.337))<.002,"bus gain "+id)
        Wild.settings[key]=.0
        m.apply_settings()
        expect(AudioServer.is_bus_mute(i),"level mute "+id)
        Wild.settings[key]=prior
    for id in ["LeftFoot","RightFoot","VoiceLeft","VoiceRight"]:
        var idx=AudioServer.get_bus_index(id)
        expect(AudioServer.get_bus_send(idx)=="Effects","panner send "+id)
        expect(AudioServer.get_bus_effect(idx,0) is AudioEffectPanner,"panner "+id)
    Wild.settings=setting.duplicate(true)
    m.apply_settings()
    for id in PerformanceAudio.PREVIEWS:
        var spec=PerformanceAudio.PREVIEWS[id]
        var key=id.trim_prefix("sample_")
        stop_oneshots()
        m.timer+=1.13
        m.effect("focus")
        m.effect(id)
        var node=playing(id,m.local_pool)
        expect(node and node.bus==spec[0],"preview through own channel "+id)
        expect(not family("focus",m.local_pool),"avoid redundant focus "+id)
        var played=m.event_count
        for i in 4:
            m.timer+=.071
            m.effect(id)
        expect(m.event_count==played,"repeat suppression "+id)
        Wild.settings[key]=.0
        m.apply_settings()
        m.timer+=.21
        m.effect(id)
        expect(not playing(id,m.local_pool) and m.event_count==played,"silent minimum "+id)
        Wild.settings[key]=setting[key]
        m.apply_settings()
        m.timer+=.21
        m.effect(id)
        expect(m.event_count==played+1,"unmute "+id)
        m.timer+=.27
    stop_oneshots()
    for id in PerformanceAudio.CLICKS:
        m.timer+=.2
        var total=m.event_count
        m.effect(id)
        expect(m.event_count==total+1,"interface "+id)
        m.effect(id)
        expect(m.event_count==total+1,"ignore repeat "+id)
    stop_oneshots()
    m.timer+=.36
    m.effect("tap")
    m.effect("saved")
    expect(playing("seal",m.local_pool)!=null and family("tap",m.local_pool)==null,"a single save result supersedes its tap")
    m.timer+=.49
    m.effect("focus")
    var initial=family("focus",m.local_pool)
    var level=initial.volume_db if initial else .0
    for j in 6:
        m.timer+=.157
        stop_oneshots()
        m.effect("focus")
    var final=family("focus",m.local_pool)
    expect(initial and final and final.volume_db<level-2.,"soften scrolling")
    stop_oneshots()
    m.timer+=.49
    w.waypoint={"pos":w.player.pos+Vector2(14.,-8.)}
    m.effect("tap")
    sound("tap")
    expect(playing("map_ping",m.local_pool)!=null and not family("tap",m.local_pool),"pin replaces a map tap")
    w.waypoint={}
    stop_oneshots()
    for i in m.local_pool.size():
        expect(m.play_clip("focus0",1.,.099,Vector2.INF,"Effects",1)!=null,"pool entry")
    expect(not m.play_clip("focus0",1.,.11,Vector2.INF,"Effects",0),"capacity")
    var note=Tone.character(w.player.model)
    m.vocal(note)
    expect(m.local_calls.size()==2,"protect primary and secondary")
    expect(playing("v_"+note.type,m.local_pool)!=null,"audible contact")
    stop_oneshots()
    m.play_clip("echo",1.,.422,w.player.pos+Vector2(4,6),"Habitat",7,32.)
    var source=playing("echo",m.wild_pool)
    expect(source!=null and absf(source.global_position.y-32.)<.001,"elevated cue")
    expect(not m.play_clip("grass1",1.,.171,w.player.pos+Vector2(61.,.0),"Habitat",1),"prune distant steps")

func spatial():
    stop_oneshots()
    var at=Wild.Continent.ENTRY
    w.settle(at)
    w.started=true
    var before=w.rng.state
    var materials={}
    var regions={}
    for site in w.foods:
        var p=site.pos
        var region=Wild.habitat(p)
        if region in regions and materials.size()>=7:continue
        var kind=PerformanceAudio.terrain(p,region,.0,.14)
        materials[kind]=true
        regions[region]=true
    expect(materials.size()>=4 and regions.size()>=6,"actual island material diversity")
    var sole_types={}
    for key in Fingers.DIGITS:
        w.player.model=w.player.model.duplicate(true)
        for joint in w.player.model.joints:joint.sole=key
        m.timer+=.243
        m.effect("step",.911,.44)
        var k=m.motion.last_sole
        sole_types[k]=true
        expect(k in ["pad","hoof","quill","nail"],"foot material "+key)
    expect(sole_types.size()>=4,"anatomy influences footfalls")
    stop_oneshots()
    for g in ["plume","web","spoon","beak","raker","sip","snout","fangs","croc","shears"]:
        var org=PerformanceAudio.mouth(g)
        expect(m.bank.sample(org+"1")!=null,"bite mapping "+g)
    for id in ["eat","chomp","bite","flap","hop","hurt","dig","dash"]:
        m.timer+=.37
        stop_oneshots()
        m.effect(id,.932)
        expect(m.local_pool.any(func(v):return v.playing and v.bus=="Effects"),"action "+id)
    var field=World.new()
    field.settle(at+Vector2(11.,-8.))
    field.started=true
    field.b.swim=true
    m.listen_to(field)
    m.timer+=1.
    m.effect("splash",.981,.427)
    expect(m.field==field and m.motion.last_step=="swim" and not w.b.swim,"listen to test copy")
    frames(5,true)
    expect(m.main_track=="forge" and m.stream>.96,"real test environment and editor music")
    m.listen_to(null)
    expect(m.field==w,"restore campaign sound")
    expect(w.rng.state==before,"independent audio randomness")
    print("Island terrain ",materials.keys(),"  regions ",regions.keys(),"  anatomies ",sole_types.keys())

# Match the animation to the shipped audio, including user register edits,
# body weight, and every key's natural speed changes.
func expression(voice:Dictionary,sender):
    var k=voice.song
    if not sender:
        expect(false,"missing syllable "+k)
        return
    var env=Tone.contour(k)
    var s=sender.stream
    expect(env and absf(env.seconds-s.get_length())<.0003,"mouth and PCM duration "+k)
    expect(is_equal_approx(sender.pitch_scale,voice.pitch),"song rate "+k)
    var pcm=s.data
    var step=s.mix_rate/60
    var xy=.0
    var xx=.0
    var yy=.0
    var x=.0
    var y=.0
    var n=env.level.size()
    for i in n:
        var jaw=Tone.jaw(voice,i/(60.*voice.pitch))
        var energy=.0
        var a=maxi(i*step-step/2,0)
        var b=mini(i*step+step/2,pcm.size()/2)
        for j in range(a,b,5):
            var sample=pcm.decode_s16(j*2)/32768.
            energy+=sample*sample
        var pcm_level=sqrt(energy/maxi(1,b-a))
        xy+=jaw*pcm_level
        xx+=jaw*jaw
        yy+=pcm_level*pcm_level
        x+=jaw
        y+=pcm_level
    var corr=(n*xy-x*y)/sqrt(maxf(.000001,(n*xx-x*x)*(n*yy-y*y)))
    expect(corr>.854 and Tone.jaw(voice,.54/voice.pitch)==.0,"jaw follows recording "+k)

func notes():
    stop_oneshots()
    var g=w.player.model.duplicate(true)
    w.player.model=g
    w.duet={"animal":{}}
    m.timer+=.3
    var heard={}
    m.effect("turn")
    var breath=playing("turn",m.local_pool)
    expect(breath!=null and breath.bus=="VoiceRight","breath cues your turn on the answering side")
    m.effect("chime")
    expect(playing("phrase",m.local_pool)!=null and playing("chime",m.local_pool)==null,"short transition between rounds")
    stop_oneshots()
    for kind in Tone.CATALOG:
        Tone.store(g,{"register":kind,"pitch":-2.38,"body":.714})
        for i in 3:
            var key="song_"+kind+str(i)
            m.event({"event":"note","key":i,"reply":true,"seconds":.481+.138*i})
            var v=playing(key,m.local_pool)
            expect(v!=null and v.pitch_scale>.85 and v.pitch_scale<1.14,"species answer "+key)
            expect(m.motion.last_song==key and m.duck_target>.6,"note focus "+key)
            if v:heard[v.stream]=true
            expression(Tone.phrase(w,w.duet,i,true,.481+.138*i),v)
            var harmonic="overtone"+str(i)
            expect(playing(harmonic,m.local_pool)==null,"a free-tempo reply stays dry "+key)
            m.event({"event":"note","key":i,"reply":true,"seconds":.481+.138*i,"in_time":true})
            var accent=playing(harmonic,m.local_pool)
            var matched=playing(key,m.local_pool)
            expect(accent!=null and matched!=null and matched.bus==accent.bus and is_equal_approx(accent.pitch_scale,matched.pitch_scale),"harmonic match "+key)
            stop_oneshots()
    expect(heard.size()==39,"all distinct songs")
    m.event({"event":"note","key":0,"reply":false})
    expect(m.motion.last_song=="song_grove0","bloom song")
    var seen={}
    for a in w.animals:
        if a.kind in seen:continue
        seen[a.kind]=true
        w.duet.animal=a
        var call=Tone.animal(w,a)
        m.event({"event":"note","key":1,"reply":false,"seconds":.628})
        expect(m.motion.last_song=="song_"+call.type+"1","wild song "+a.kind)
        stop_oneshots()
    w.duet={}
    frames(52)
    expect(m.duck_now<.009,"release")
    print("Songs ",heard.size()," notes plus the grove. ",seen.size()," resident kinds")

func articulation():
    stop_oneshots()
    var a=w.animals[0]
    var original=a.duplicate(true)
    w.settle(Wild.Continent.ENTRY)
    m.foliage_timer=45.
    var eye=Camera3D.new()
    add_child(eye)
    eye.current=true
    eye.global_position=Wild.point(w.player.pos+Vector2(.0,4.),1.7)
    a.pos=w.player.pos+Vector2(-1.13,.13)
    a.mode="bond"
    a.hp=40.
    w.events.clear()
    w.start_song(a,"Audio",3,1)
    w.update(.693)
    for e in w.events:m.event(e)
    w.events.clear()
    var singer=a.get("vocal",{})
    if not singer.get("song",""):
        expect(false,"lead starts jaw")
        w.leave_song()
        eye.queue_free()
        return
    var key=singer.song
    var lead=playing(key,m.local_pool)
    expect(lead and lead.bus=="VoiceLeft","lead on camera left")
    expect(PerformanceAudio.position(m,true)=="VoiceRight","answer on camera right")
    a.pos=w.player.pos+Vector2(1.14,-.09)
    expect(PerformanceAudio.position(m,false)=="VoiceRight","lead on camera right")
    expect(PerformanceAudio.position(m,true)=="VoiceLeft","answer on camera left")
    var value=Tone.motion(a,w.clock)
    expect(value>.022 and is_equal_approx(value,Tone.jaw(singer,w.clock-a.vocal_at)),"resident sings to its PCM")
    frames(5,false,true)
    expect(lead and lead.stream_paused and is_equal_approx(value,Tone.motion(a,w.clock)),"pause freezes mouth and song")
    m.effect("tap")
    frames(1)
    expect(lead and not lead.stream_paused and lead.playing and lead.get_meta("clip")==key,"resume original note after menu click")
    w.replay()
    frames(1)
    expect(not a.has("vocal") and not playing(key,m.local_pool),"replay closes the previous note")
    w.duet.phase="echo"
    w.answer(w.duet.notes[0])
    for e in w.events:m.event(e)
    w.events.clear()
    var answer=w.b.vocal
    var answer_voice=playing(answer.song,m.local_pool)
    expect(answer_voice and answer_voice.bus=="VoiceLeft","own recording answers")
    frames(2,false,true)
    w.leave_song()
    frames(1)
    expect(not w.b.has("vocal") and not playing(answer.song,m.local_pool),"leave a paused response")
    expect(m.motion.live_calls.is_empty(),"no paused voices left")
    a.mode="idle"
    Tone.utter(w,a)
    m.event(w.events.back())
    var cry="v_"+a.vocal.type
    expect(playing(cry,m.wild_pool)!=null,"real contact starts")
    var count=m.motion.live_calls.size()
    Tone.utter(w,a)
    m.event(w.events.back())
    expect(m.motion.live_calls.size()==count,"one physical voice per actor")
    w.contact_call.speaker=a.id
    w.contact_call.origin=w.player.pos
    w.contact_call.until=w.clock+3.
    w.contact_call.tick(w)
    expect(w.contact_call.speaker==a.id,"responsive direction after a hail")
    a.mode="dead"
    a.hp=.0
    w.contact_call.tick(w)
    expect(w.contact_call.speaker=="","no speaker marker after death")
    frames(1)
    expect(not playing(cry,m.wild_pool) and Tone.motion(a,w.clock+.206,.8)==.0,"fall interrupts a voice")
    a.mode="idle"
    a.hp=40.
    Tone.utter(w,a)
    m.event(w.events.back())
    var node=playing("v_"+a.vocal.type,m.wild_pool)
    node.stop()
    var replacement=m.play_clip("echo",1.,.33,a.pos,"Habitat",6)
    expect(replacement==node,"reuse a stopped source")
    a.mode="dead"
    frames(1)
    expect(replacement and replacement.playing,"old death cannot cut a new voice")
    a.hp=34.
    a.mode="idle"
    m.motion.voices.react(m,"alert",a.pos,.62,a)
    var warning=playing("alert_"+Tone.animal(w,a).type,m.wild_pool)
    # A 3D player starts on the physics clock. Pause only after it gets
    # its first position and is available to the driver.
    await get_tree().physics_frame
    await get_tree().physics_frame
    frames(1,false,true)
    expect(warning and warning.stream_paused,"a reaction pauses in the field guide")
    a.mode="dead"
    frames(1)
    expect(warning and not warning.stream_paused and not warning.playing,"a dead actor's reaction stays silent on resume")
    Tone.utter(w,w.player)
    m.event(w.events.back())
    var hero="v_"+w.b.vocal.type
    expect(playing(hero,m.local_pool)!=null,"the protagonist starts calling")
    a.mode="idle"
    w.start_song(a,"Audio",3,1)
    frames(1)
    expect(not playing(hero,m.local_pool),"a lead note can follow a hail")
    w.leave_song()
    a.clear()
    a.merge(original)
    w.events.clear()
    eye.current=false
    eye.queue_free()
    stop_oneshots()
    print("Song contours, camera position, pause, replay and death verified")

func long_reply():
    stop_oneshots()
    var a=w.actors[w.ranges.dens.den24.adults[2]]
    var prior=a.duplicate(true)
    w.settle(Wild.Continent.ENTRY)
    w.battle=.0
    w.events.clear()
    a.asleep=false
    a.mode="idle"
    a.aggro=.0
    a.pain=.0
    a.retreat=.0
    a.pos=w.player.pos+Vector2(103.,-43.)
    a.y=w.b.y+41.
    var reply=w.contact_call
    reply.origin=w.player.pos
    reply.target=a.id
    reply.after=w.clock
    reply.tick(w)
    expect(reply.speaker==a.id and w.events and w.events.back().get("contact",false),"distant reply")
    if not w.events:return
    m.event(w.events.back())
    var voice=playing("v_"+a.vocal.type,m.wild_pool)
    expect(voice!=null,"distant call reaches mixer")
    if not voice:return
    for offset in [Vector2(103.,-43.),Vector2(-93.,-11.),Vector2(18.,.0),Vector2(-6.,3.)]:
        a.pos=w.player.pos+offset
        if offset.length()<11.:a.y=w.b.y
        reply.tick(w)
        frames(1)
        var point=voice.global_position
        var projected=Vector2(point.x,point.z)-w.player.pos
        expect(projected.length()<=20. and projected.normalized().dot(offset.normalized())>.9999,"follow a moving reply within hearing")
        expect(reply.side==a.pos and absf(point.y-w.b.y)<5.,"marker and 3D direction agree")
        if offset.length()<11.:expect(projected.distance_to(offset)<.01,"nearby reply is local")
    w.nacre.active=w.nacre.fans.iris
    reply.tick(w)
    frames(1)
    expect(not voice.playing and not reply.speaker,"first shell note releases wild reply")
    w.nacre.cancel()
    reply.target=a.id
    reply.after=w.clock+1.
    w.tailwind.active=true
    reply.tick(w)
    expect(not reply.target and not reply.speaker,"flight cancels pending replies")
    w.tailwind.active=false
    w.events.clear()
    a.clear()
    a.merge(prior)
    stop_oneshots()

func sense():
    stop_oneshots()
    var f=w.orchard.species.fossil[0]
    w.settle(f.pos+Vector2(.47,.42))
    w.scanned=6.
    m.timer+=1.
    m.effect("sense",1.)
    expect(m.motion.point==f.pos and m.motion.scan_wait>.2,"find nearest echo")
    frames(5)
    expect(m.motion.echo_count==0,"sound travels")
    frames(11)
    expect(m.motion.echo_count==1 and playing("echo",m.wild_pool)!=null,"arrival")
    m.effect("sense")
    f.timer=INF
    frames(30)
    expect(m.motion.echo_count==1,"cancel collected target")
    f.timer=.0
    w.scanned=.0
    m.effect("sense")
    expect(not m.motion.scan_source,"no invisible passive discovery")

func habitats():
    w.clock=1568.
    w.settle(Wild.Continent.ENTRY)
    # Refresh emitter anchors after moving from the fossil test.
    m.habitat.inspect(w.player.pos)
    w.started=true
    for region in Wild.regions:
        w.region=region
        for dark in 2:
            sky.night=float(dark)
            m.habitat.spot(m,sky,w.player.pos)
            expect(m.habitat.last in m.habitat.LIGHT_VOLUME,"regional spot "+region)
            stop_oneshots()
    sky.night=.0
    var vent={}
    for t in Wild.island.trees:
        if m.habitat.is_vent(t):vent=t;break
    expect(not vent.is_empty(),"volcanic source")
    if vent:
        w.settle(Wild.at(vent))
        frames(8)
        expect(m.habitat.vents.playing and m.habitat.vent_gain>.03,"steam placement")
        expect(Wild.pos(m.habitat.vent_position).distance_to(w.player.pos)<.01,"exact vent")
    if Wild.tree_giants:
        w.settle(Wild.at(Wild.tree_giants.front()))
        frames(9)
        expect(m.habitat.canopy>.41 and m.habitat.layers.boughs.playing,"canopy and leaves")
    w.region="coast"
    w.b.ground=.227
    frames(36)
    expect(m.habitat.layers.surf.playing,"shore on")
    w.b.glide=true
    w.b.speed=8.12
    frames(7)
    expect(m.habitat.layers.slipstream.playing and m.habitat.air>.3,"wind motion")
    w.b.glide=false
    w.b.speed=.0
    frames(38,false,true)
    expect(m.habitat.air<.01,"pause game wind")
    w.settle(Wild.Continent.ENTRY)
    w.player.health=w.health_max*.112
    w.player.stamina=5.
    w.b.moving=1.
    stop_oneshots()
    frames(15)
    expect(m.motion.stamina>.56 and m.motion.pulse>.0,"exhaustion")
    w.player.health=w.health_max
    w.player.stamina=100.
    frames(76)
    expect(m.motion.stamina==.0 and m.motion.pulse==.0,"no fatigue at rest")

func water():
    stop_oneshots()
    w.settle(Vector2(-117.,-81.))
    expect(w.b.swim,"real inlet")
    var eye=Camera3D.new()
    add_child(eye)
    eye.current=true
    eye.global_position=Vector3(w.player.pos.x,1.67,w.player.pos.y)
    w.ranges.inlets.pull=.211
    w.b.moving=1.
    w.b.speed=5.34
    var bank=m.habitat
    frames(24)
    expect(bank.current>.88 and bank.pace>.61 and bank.layers.wake.playing,"shared wake")
    expect(bank.water>.27 and bank.water<.61 and bank.submerged<.011,"above the waterline")
    stop_oneshots()
    var mark=m.motion.last_foot
    m.timer+=1.
    m.event({"event":"sound","id":"splash","pitch":1.1,"gain":.241,"at":w.player.pos+Vector2(.31,-.117),"hero_step":false})
    var wild=family("swim",m.wild_pool)
    expect(wild and m.motion.last_foot==mark,"a nearby swimmer stays in 3D")
    m.event({"event":"sound","id":"splash","pitch":1.,"gain":.345,"at":w.player.pos+Vector2(2.13,.0),"hero_step":true})
    var step=family("swim",m.local_pool)
    expect(step and m.motion.last_foot==m.timer and wild.playing,"independent same-frame water contacts")
    eye.global_position.y=-.416
    frames(12)
    expect(bank.submerged>.961 and bank.layers.submerged.playing,"below the waterline")
    stop_oneshots()
    m.effect("splash",1.,.35)
    var thrum=family("eddy",m.local_pool)
    var deep=family("swim",m.local_pool)
    expect(deep and thrum and deep.bus==thrum.bus and thrum.volume_db>deep.volume_db+9.,"the body of a submerged stroke")
    var mute=m.play_clip("wade2",1.,.311,w.player.pos,"Habitat",1)
    var alert=m.play_clip("scrape",1.,.611,w.player.pos,"Habitat",6)
    expect(mute and mute.attenuation_filter_cutoff_hz<1200.,"bubble perspective")
    expect(alert and alert.attenuation_filter_cutoff_hz>6100.,"retain urgent warning")
    eye.global_position.y=.674
    frames(8)
    expect(bank.submerged<.082 and playing("surface",m.local_pool),"break through surface")
    w.ranges.inlets.pull=.0
    w.b.speed=.0
    w.b.moving=.0
    w.settle(Wild.Continent.ENTRY)
    frames(82)
    expect(not bank.layers.wake.playing and not bank.layers.submerged.playing and bank.current<.001,"leave water cleanly")
    eye.current=false
    eye.queue_free()
    stop_oneshots()
    print("Above, below and moving with an inlet current verified")

func hills():
    var found=false
    for tree in Wild.tree_giants:
        w.settle(Wild.at(tree))
        for i in 32:
            var point=w.player.pos+Wild.dir(TAU*i/32.)*31.
            var at=Wild.point(point,.493)
            if m.obstruction(at)<.8:continue
            found=true
            var quiet=m.play_clip("brush1",1.,.77,point,"Habitat",1,at.y)
            expect(quiet and quiet.get_meta("obstruction")>.71 and quiet.volume_db<-6.,"muffled over a real ridge")
            quiet.stop()
            var loud=m.play_clip("intake",1.,.77,point,"Habitat",6,at.y)
            expect(loud and loud.get_meta("obstruction")==.0 and loud.volume_db>-4.,"obstruction removed before urgent cue")
            break
        if found:break
    expect(found,"located a real obstruction")
    stop_oneshots()

func wind_and_storm():
    w.settle(Wild.Continent.ENTRY)
    m.reset_motion()
    sky.rain=.884
    sky.lightning=.936
    sky.flash_angle=.374
    m.storm=.0
    m.thunder_delay=-1.
    m.foliage_timer=91.
    frames(1)
    var azimuth=Vector2.from_angle(sky.flash_angle)
    var lag=m.thunder_delay
    expect(lag>1.21 and not family("distant",m.wild_pool),"light before thunder")
    sky.lightning=.0
    sky.flash_angle=1.628
    frames(4,false,true)
    expect(is_equal_approx(m.thunder_delay,lag),"hold thunder while paused")
    frames(ceili(lag/.05)+1)
    var voice=family("distant",m.wild_pool)
    expect(voice!=null and m.thunder_delay<0.,"thunder arrives")
    if voice:
        var offset=Wild.pos(voice.global_position)-w.player.pos
        expect(offset.distance_to(azimuth*16.3)<.01,"thunder matches the earlier flash")
    var exposure=m.habitat.exposure
    stop_oneshots()
    exposure.reset()
    exposure.wind(m,sky,.42)
    var p=exposure.gust
    expect(p and p.sender.bus=="Chorus" and p.sender.playing,"localized gust")
    if p:
        var before=p.sender.global_position
        expect(exposure.advance(p,.14) and before.distance_to(p.sender.global_position)>1.3,"gust moves")
        var mover=p.sender
        mover.stop()
        var cue=m.play_clip("brush1",1.,.37,w.player.pos,"Chorus",2)
        var at=cue.global_position
        expect(cue==mover and not exposure.advance(p,.1) and at==cue.global_position,"a reused voice does not drift")
        cue.stop()
    w.clock=maxf(w.clock,w.contact_call.quiet_until+.1)
    var start=w.player.pos+Vector2(5.5,4.32)
    voice=m.play_clip("gull0",1.,.33,start,"Chorus",1,w.b.y+3.3)
    exposure.flyby(m,voice)
    exposure.flutter=.03
    exposure.step(m,.05,sky,.54,true)
    var beat=family("wing",m.wild_pool)
    expect(beat and beat.bus=="Chorus" and Wild.pos(beat.global_position).distance_to(start)<.81,"overhead wing follows the call")
    exposure.wet=.73
    sky.rain=.0
    exposure.step(m,.1,sky,.55,true)
    expect(exposure.wet>.72,"rain lingers in branches")
    exposure.reset()
    m.thunder_delay=-1.
    m.foliage_timer=3.61
    m.storm=.0
    stop_oneshots()
    print("Remembered storm position, moving wind, overhead wings and rain verified")

func flight():
    w.settle(w.nest.pos)
    var f=w.tailwind
    f.active=true
    f.age=3.14
    f.phase=PI
    f.lift=.68
    f.incoming=false
    for i in 9:
        f.index=i+1
        f.crosswind=(-1. if i%2==1 else 1.)
        m.timer+=.733
        stop_oneshots()
        m.effect("thermal",1.,.83)
        var stir=family("mantle" if i%3==2 else "lift",m.local_pool)
        expect(stir and stir.bus==("LeftFoot" if i%2==1 else "RightFoot"),"air current side "+str(i))
        expect(playing("gate"+str(i),m.local_pool)!=null,"rise "+str(i))
        if i==8:
            var before=m.event_count
            m.effect("homewind")
            expect(playing("travel",m.local_pool) and m.event_count==before+1,"arrival overlaps last rise only once")
    f.incoming=true
    m.motion.voices.tick(m)
    expect(not family("wing",m.local_pool),"lift protects the first downstroke")
    stop_oneshots()
    f.phase=.1
    m.motion.voices.tick(m)
    f.phase=PI
    m.timer+=.683
    m.motion.voices.tick(m)
    expect(family("wing",m.local_pool)!=null,"flight downstroke")
    f.active=false
    f.incoming=false
    w.b.jump=.0
    m.timer+=.7
    m.motion.voices.tick(m)
    expect(m.motion.last_land==m.timer and family("quill",m.local_pool),"touchdown and folding wings")
    var after=m.event_count
    m.timer+=.82
    m.motion.voices.tick(m)
    expect(m.event_count==after,"one touchdown")
    f.index=0
    f.age=.0
    f.crosswind=.0
    f.phase=.0
    f.lift=.0
    stop_oneshots()

func combat():
    w.settle(Wild.Continent.ENTRY)
    var a=w.animals[0]
    a.pos=w.player.pos+Vector2(3.,-1.)
    a.asleep=false
    a.ally=false
    a.mode="windup"
    a.timer=.765
    a.prey="player"
    a.weight=1.
    a.pace=3.42
    a.stride=.0
    a.swim=false
    a.ground=.5
    w.awake=[a]
    w.cells={Vector2i((a.pos/w.CELL_WIDTH).floor()):[0]}
    m.motion.reset()
    stop_oneshots()
    m.tick(.021,sky,false,false)
    expect(playing("scrape",m.wild_pool)!=null,"charge is distinct")
    m.timer+=.21
    a.mode="roar"
    a.stride=3.29
    m.tick(.021,sky,false,false)
    expect(playing("intake",m.wild_pool)!=null,"wave is distinct")
    expect(m.motion.enemy_steps>0,"body contact")
    a.mode="lunge"
    m.tick(.02,sky,false,false)
    expect(playing("rush",m.wild_pool)!=null,"lunge")
    stop_oneshots()
    w.epic.stage="inhale"
    m.tick(.041,sky,false,false)
    expect(playing("intake",m.local_pool)!=null,"inhale")
    frames(3,false,true)
    stop_oneshots()
    frames(2)
    expect(not playing("intake",m.local_pool),"no duplicate commitment after resume")
    w.epic.stage="slam"
    m.event({"event":"epic_impact","origin":w.epic.FORD})
    expect(playing("crush",m.local_pool)!=null,"ground impact")
    w.epic.stage="rest"
    m.tick(.04,sky,false,false)
    expect(playing("answer",m.local_pool)!=null,"counter window")
    for phase in ["calm","fall","retreat"]:
        w.epic.stage="bellow"
        w.epic.active=true
        w.battle=1.2
        frames(2)
        expect(m.main_track=="longwater" and m.tension>3.,"active epic cue "+phase)
        w.epic.active=false
        w.battle=.0
        w.epic.stage=phase
        w.epic.elapsed=.2
        frames(2)
        expect(m.main_track=="longwater" and m.tension==.0,"coda "+phase)
        w.epic.elapsed=3.14
        frames(2)
        expect(m.main_track not in ["longwater","chase"],"release "+phase)
    w.epic.stage="sleep"
    w.battle=2.
    frames(2)
    w.battle=.0
    frames(5)
    expect(m.main_track=="chase" and m.tension>2.,"unresolved wild encounter")
    frames(88)
    expect(m.main_track!="chase","quiet after escape")

func family(prefix:String,pool:Array):
    for sender in pool:
        if sender.playing and sender.get_meta("clip","").begins_with(prefix):return sender
    return null

func technique(action:String,id:String,expected:Array,at=Vector2.INF):
    w.special.reset()
    w.special.action=action
    if action=="block":w.special.blocked=.4
    if action=="hit":w.special.burst=.33
    stop_oneshots()
    m.timer+=.91
    m.effect(id,1.,.76,at)
    var pool=m.wild_pool if at.is_finite() else m.local_pool
    for tag in expected:expect(family(tag,pool)!=null,"technique "+action+" / "+id+" / "+tag)

func reactions():
    var a=w.awake[0]
    var register=Tone.animal(w,a).type
    var hero=Tone.character(w.player.model,w.scale).type
    technique("","hurt",["strike","wince_"+hero])
    technique("","growl",["alert_"+register],a.pos)
    technique("","friendly",["agree_"+register],a.pos)
    technique("scoop","eat",[PerformanceAudio.mouth(w.form.mouth),"slurp"])
    technique("spit","splash1",["venom"])
    technique("hit","splash2",["venom","strike"],a.pos)
    technique("brace","rock2",["scute"])
    technique("block","rock3",["brace","counter"])
    technique("pounce","hop",["rush"])
    technique("pounce","chomp",["clamp","strike"])
    technique("rise","flap",["quill","rush"])
    technique("rise","thermal",["quill","lift","gate"])
    technique("rise","homewind",["travel","quill","lift"])
    w.trial={"site":"ember","target":a}
    w.guardian=w.Guardian.new(false)
    w.events.clear()
    for phase in [1,2]:
        w.clock+=.61
        m.timer+=.61
        w.guardian.phase=phase
        stop_oneshots()
        w.guardian.impact(w,a)
        w.guardian.impact(w,a)
        var blows=0
        for item in w.events:
            if item.event=="sound" and item.id=="rock3":blows+=1
            m.event(item)
        expect(blows==1,"deflection rate")
        expect(family("scute",m.wild_pool)!=null,"armor contact")
        expect((family("brace",m.wild_pool)!=null)==(phase==2),"hard deflection")
        expect((family("strike",m.wild_pool)!=null)==(phase==1),"soft deflection")
        expect(family("counter",m.local_pool)==null,"no false opening")
        w.events.clear()
    for spatial_first in [true,false]:
        m.timer+=3.24
        w.guardian.active_ring={"pos":a.pos,"radius":.76}
        stop_oneshots()
        if spatial_first:m.effect("roar",.77,.92,a.pos)
        m.effect("roar",1.,.95)
        if not spatial_first:m.effect("roar",.77,.92,a.pos)
        expect(playing("wave",m.local_pool) and playing("roar",m.wild_pool),"ring and phase roar on the same frame")
    w.guardian.active_ring={}
    w.guardian=null
    w.trial.clear()
    technique("dance","trill",["agree_"+hero])
    w.special.reset()
    stop_oneshots()
    print("Resident replies and body techniques verified")

func sound(id:String,pitch=1.):
    m.event({"event":"sound","id":id,"pitch":pitch,"gain":1.,"at":Vector2.INF})

func progression():
    w.battle=.0
    w.started=true
    w.ranges.job.clear()
    w.p.level=1
    w.region="meadow"
    w.awake.clear()
    w.cells.clear()
    m.attach(w)
    var hinges={}
    for i in 3:
        m.timer+=1.4
        sound("grow")
        sound("nacre")
        sound("reveal")
        sound("win")
        frames(1)
        var shell=m.motifs.recent
        expect(shell.begins_with("nacre") and not hinges.has(shell),"one shell opening per cache")
        hinges[shell]=true
        expect(playing(shell,m.local_pool)!=null,"shell and rainstick")
        stop_oneshots()
    m.attach(w)
    # Rewards and level-up may arrive in any order in the same frame.
    for level in range(2,7):
        w.p.level=level
        m.timer+=1.
        sound("win")
        sound("grow")
        sound("duet")
        sound("reveal")
        frames(1)
        expect(m.motifs.rewards==level-1 and m.motifs.recent=="rank"+str(level),"one clear rank "+str(level))
        sound("reveal")
        frames(1)
        expect(m.motifs.rewards==level-1,"rank decay")
    w.trial={"site":"tide","countdown":2.835,"gate":0,"time":.0}
    for i in 3:
        m.timer+=1.
        w.trial.countdown=2.835-i
        sound("chime")
        frames(1)
        expect(m.motifs.recent=="count"+str(i),"countdown")
    m.timer+=1.
    w.trial.countdown=0.
    sound("win")
    frames(1)
    expect(m.motifs.recent=="go" and m.main_track=="chase","race start")
    for i in 9:
        m.timer+=.9
        sound("ring",.824+.071*i)
        frames(1)
        expect(m.motifs.recent=="gate"+str(i),"climbing gates")
    w.trial.clear()
    frames(1)
    expect(m.main_track!="chase","tide crossing resolves")
    w.ranges.job={"type":"passage","phase":"walk"}
    frames(115)
    expect(m.main_track=="crossing","passage")
    w.ranges.job.phase="guard"
    frames(2)
    expect(m.main_track=="chase","protect")
    w.ranges.job.phase="walk"
    frames(68)
    expect(m.main_track=="crossing","return to safety")
    w.ranges.job.clear()
    w.p.events+=1
    sound("win")
    frames(1)
    expect(m.motifs.recent=="clear","journey reward")
    m.timer+=1.
    w.p.shelters.append("den0")
    sound("welcome")
    frames(1)
    expect(m.motifs.recent=="nest","first night")
    m.timer+=1.
    w.p.travelTime+=53.
    sound("welcome")
    frames(1)
    expect(m.motifs.recent=="travel","travel")
    print("Progression ranks, shelter, travel, race and passage verified")

func craft():
    var g=preload("res://simulation/founders.gd").design("stalker")
    var rig=preload("res://actors/sculpt.gd").new().rig_only(g,0)
    var desk={"actor":{"r":rig},"cursor":Vector2(410.,210.),"dragging":"","drag_type":"","action":"Idle","clock":0.,"stopped":true}
    var lab={"pace":.0,"phase":.22}
    var e={"s":desk,"gait_studio":lab,"w":{"draft":g},"modal":"gait","lineage_view":{"age":.32,"show_scale":true},"changing":false}
    var draft=g.duplicate(true)
    var fx=m.workshop
    fx.stop()
    stop_oneshots()
    var n=fx.strikes
    for i in 117:
        lab.phase=fposmod(.22+i*.019,1.)
        m.craft(e,1./30.)
        m.timer+=1./30.
    expect(fx.strikes-n==9,"four-bearing gait contacts")
    n=fx.strikes
    for i in 75:
        m.craft(e,1./30.)
        m.timer+=1./30.
    expect(fx.strikes==n,"still gait pose")
    for limb in rig.legs:
        if not limb.rear:limb.hand=true
    n=fx.strikes
    fx.stop()
    for i in 117:
        lab.phase=fposmod(.22+i*.019,1.)
        m.craft(e,1./30.)
        m.timer+=1./30.
    expect(fx.strikes-n==4,"hands remain quiet")
    e.modal="lineage"
    n=fx.strokes
    for i in 140:
        e.lineage_view.age=lerpf(.327,1.,smoothstep(.051,.927,i/139.))
        m.craft(e,1./30.)
        m.timer+=1./30.
    expect(fx.strokes-n in range(5,9),"follow growth")
    e.modal=""
    for kind in ["joint","shape","ink","pull","fit_joint"]:
        n=fx.strokes
        desk.dragging=kind
        for i in 75:
            desk.cursor=Vector2(534.,168.)-Vector2(124.,23.)*smoothstep(.1,.872,i/74.)
            m.craft(e,1./60.)
            m.timer+=1./60.
        expect(fx.strokes-n in range(2,9),"continuous "+kind)
        n=fx.strokes
        for i in 95:
            m.craft(e,1./60.)
            m.timer+=1./60.
        expect(fx.strokes==n,"no motion "+kind)
        stop_oneshots()
        desk.dragging=""
        m.craft(e,1./60.)
        expect(playing("part_latch",m.local_pool)!=null,"release "+kind)
        m.timer+=.26
    n=fx.strokes
    for kind in ["pan","orbit",""]:
        desk.dragging=kind
        for x in 10:
            desk.cursor=Vector2(63.*x,200.)
            m.craft(e,.05)
            m.timer+=.05
    expect(fx.strokes==n,"no idle or camera noise")
    n=fx.snaps
    desk.action="Bite"
    desk.stopped=false
    for i in 80:
        desk.clock=i/30.
        m.craft(e,1./30.)
        m.timer+=1./30.
        expect(fx.snaps==n+(1 if i>=13 else 0),"one preview close")
    expect(g==draft,"no draft changes")
    frames(1)
    expect(not fx.active,"stop studio")
    print("Workshop gait, growth, sculpt, paint and preview verified")

func field_listener():
    # Use the actual camera and spatial bus in the headless runtime.
    # A hard cut to the test field can otherwise move all audible action
    # behind the player or beyond the 46 m sound-source cutoff.
    stop_oneshots()
    var eye=Camera3D.new()
    add_child(eye)
    eye.current=true
    w=World.new()
    w.settle(Wild.Continent.ENTRY)
    m.attach(w)
    var head=Vector3(w.player.pos.x,w.b.y+1.429*w.scale,w.player.pos.y)
    var prev=.0
    var limit=Vector3.ZERO
    for distance in [1.1,3.77,4.,5.,8.11,15.,25.,32.,53.]:
        eye.look_at_from_position(head+Vector3(.0,sin(.246),cos(.246))*distance,head)
        frames(1)
        var at=m.ears.global_position
        var radius=head.distance_to(at)
        expect(m.ears.is_current() and m.ears.global_basis.is_equal_approx(eye.global_basis),"camera bearing")
        expect(radius+.0001>=prev and radius<=m.FAR_EAR+.001,"continuous zoom")
        if distance<=m.NEAR_EAR:expect(at.is_equal_approx(eye.global_position),"close camera")
        if distance==8.11:limit=at
        if distance>=15.:expect(at.distance_to(limit)<.25,"stable zoom level")
        prev=radius
    var test=World.new()
    test.settle(test.thermals[4].pos)
    m.listen_to(test)
    expect(Wild.pos(m.ears.global_position).distance_to(test.player.pos)<5.62,"listen in live test")
    m.listen_to(null)
    expect(head.distance_to(m.ears.global_position)<5.62,"leave test field")
    eye.look_at_from_position(head+Vector3(8.,1.,.0),head)
    frames(1)
    expect(m.ears.global_basis.is_equal_approx(eye.global_basis),"audio orbits with camera")
    eye.current=false
    eye.queue_free()

func call_previews():
    stop_oneshots()
    w.events.clear()
    Tone.utter(w,w.player)
    m.event(w.events.back())
    var lead=m.local_calls[0]
    var note=Tone.character(w.stock.appearance("zephyr"))
    m.preview_call(note)
    frames(1,false,true)
    var old=m.preview_channels[0].sender
    expect(lead.sender.stream_paused and old.playing and not old.stream_paused,"guide preview over frozen world")
    m.sync_preview({})
    expect(not old.playing and lead.sender.stream_paused,"cancel guide voice on a selection change")
    m.preview_call(note)
    frames(1,true)
    var sample=m.preview_channels[0].sender
    m.sync_preview(note,true)
    expect(sample.stream_paused,"freeze workshop preview with the rig")
    m.sync_preview(note,false)
    expect(sample.playing and not sample.stream_paused,"resume workshop preview")
    frames(1)
    expect(not sample.playing and not m.preview_channels,"leave workshop without a stale voice")
    expect(lead.sender.playing and not lead.sender.stream_paused and lead.sender.get_meta("sequence")==lead.sequence,"same field call resumes")
    m.stop_local_calls()
    w.events.clear()

func flock_answer():
    stop_oneshots()
    w=World.new()
    w.started=true
    w.form.back="wings"
    w.refresh_stats()
    var lift=w.wind.sites[4]
    w.settle(lift.point)
    w.b.y=lift.top
    w.b.jump=w.b.y-w.b.ground
    w.b.glide=true
    m.attach(w)
    w.act("hail")
    expect(w.sky.company.size()==2,"sky company joins")
    if not w.sky.company:return
    var a=w.sky.company[0]
    for i in 165:
        w.clock+=.02
        w.sky.step(w,.02)
        if a.has("vocal"):break
    for e in w.events:m.event(e)
    expect(a.has("vocal"),"flock answers")
    if not a.has("vocal"):return
    var answer=playing("v_"+a.vocal.type,m.wild_pool)
    expect(answer!=null,"flock voice ready")
    if not answer:return
    await get_tree().physics_frame
    await get_tree().physics_frame
    a.pos+=Vector2(1.,-2.)
    frames(1)
    expect(answer.playing and Wild.pos(answer.global_position).is_equal_approx(a.pos),"moving reply")
    expect(absf(answer.global_position.y-a.y-1.271*a.size)<.01,"reply altitude")
    frames(1,false,true)
    expect(answer.stream_paused,"freeze flock on pause")
    w.sky.clear()
    frames(1)
    expect(not answer.playing and not answer.stream_paused,"release departed guests")
    w.contact_call.quiet_until=.0
    var bank=m.habitat
    w.b.glide=true
    w.b.windborne=true
    w.b.vy=12.8
    frames(16)
    var rising=bank.air
    var low=bank.layers.slipstream.pitch_scale
    w.b.vy=-1.13
    frames(21)
    var top=bank.air
    expect(top<rising*.6,"wind slackens near the top of a column")
    w.b.speed=8.
    frames(16)
    var cruise=bank.layers.slipstream.pitch_scale
    expect(bank.air>top and cruise>low,"coasting out of a column")
    w.b.glide=false
    w.b.vy=-18.
    frames(16)
    expect(bank.air>.8 and bank.layers.slipstream.pitch_scale>cruise+.133,"folded dive cuts through the air")
    w.b.glide=true
    w.b.vy=-1.11
    frames(21)
    expect(bank.layers.slipstream.pitch_scale<cruise+.013,"flare restores glide pitch")
    w.settle(w.nest.pos)
    frames(40)
    expect(bank.air<.01 and bank.layers.slipstream.pitch_scale<.798,"wind fades after landing")
    print("Listener zoom, suspended calls, previews and flying flock verified")

func warning_order():
    stop_oneshots()
    w=World.new()
    w.settle(Wild.Continent.ENTRY)
    w.started=true
    m.attach(w)
    var near=w.animals[0]
    var far=w.animals[1]
    var bystander=w.animals[2]
    var audible=[bystander,far,near]
    for a in audible:
        a.mode="windup"
        a.prey="player"
        a.boss=false
        a.ally=false
        a.asleep=false
        a.role="wild"
        a.timer=.77
        a.pos=w.player.pos+Vector2(2.,.0)
    far.pos+=Vector2(8.,.0)
    bystander.prey=""
    bystander.timer=.3
    # Force all three into the same short-lived window in reverse order.
    var sound=m.motion
    sound.circle=[bystander.id,far.id,near.id]
    sound.last_center=w.player.pos
    sound.window=1.
    m.tick(.01,sky,false,false)
    expect(sound.last_actor==near.id,"closest direct threat first")
    var first=sound.last_alert
    m.tick(.04,sky,false,false)
    expect(sound.last_alert==first,"no stack on the same attack")
    bystander.mode="rest"
    m.tick(.08,sky,false,false)
    expect(sound.last_actor==far.id and sound.last_alert>first,"second warning has its own beat")
    var second=sound.last_alert
    m.tick(.18,sky,false,false)
    expect(sound.last_alert==second,"cancelled attack never announces")
    near.mode="roar"
    m.tick(.02,sky,false,false)
    expect(sound.last_actor==near.id and sound.last_motion=="roar","second action re-arms its cue")

func _ready():
    add_child(sky)
    sky.setup()
    add_child(m)
    w=World.new()
    m.attach(w)
    source_bank()
    mixer()
    spatial()
    notes()
    await articulation()
    long_reply()
    sense()
    habitats()
    water()
    hills()
    wind_and_storm()
    flight()
    combat()
    reactions()
    progression()
    craft()
    warning_order()
    field_listener()
    call_previews()
    await flock_answer()
    m.shutdown()
    expect(not m.bank.source and m.bank.samples.is_empty(),"close seek table")
    for i in 4:await get_tree().process_frame
    print("Audio ",checks," checks, ",faults," failures")
    get_tree().quit(1 if faults else 0)

