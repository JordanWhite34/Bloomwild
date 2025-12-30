extends Node
# One persistent audio graph, including when a different lineage is loaded.
# Long pieces retain their position across short fights and visits to the lab.
const Sim=preload("res://simulation/simulation.gd")
const WEATHER=preload("res://world/climate.gd")
const TRACKS=["vale","crossing","expanse","moon","chase","forge","sound","longwater","awakening"]
const Album=preload("res://sound/album.gd")
const Interludes=preload("res://sound/interludes.gd")
const BEDS=["wild","river","night","rain","ridge"]
const MELODIES=["vale","crossing","expanse"]
# In-game entry points. The album plays the complete pieces from zero.
# The first Longwater downbeat at 46.00s should meet the bellow after
# 2.10s + 4.11s of approach. The closing fanfare at 16.01s lands when
# the 7.42s generation film reveals the player's result.
const INTRO={"longwater":39.79,"awakening":8.59}
const FINAL_LENGTH=20.76
const PRIORITY=["animal0","animal1","animal2","reply0","reply1","reply2","roar","win","death","grow"]
const Calls=preload("res://sound/call.gd")
const Bed=preload("res://sound/habitat_audio.gd")
const Foley=preload("res://sound/performance.gd")
const Bank=preload("res://sound/foley_bank.gd")
# Measured integrated programme levels are within 3.6 LU. These adjustments
# leave the quieter moonlit and studio arrangements some room to breathe.
const TUNE={"chase":.892,"crossing":1.013,"expanse":.971,"forge":1.042,
    "moon":1.033,"sound":1.032,"awakening":.981,"longwater":1.037,"vale":1.,
    "atelier":1.07,"crag":1.05,"hollow":1.132,"lanterns":1.045,"veil":1.081,"homeward":1.041}
var passages=Interludes.new()
var motifs=preload("res://sound/motifs.gd").new()
var motion=Foley.new()
var workshop=preload("res://sound/workshop_audio.gd").new()
var bank=Bank.new()
var habitat=Bed.new()
var deep=preload("res://sound/deepsound.gd").new()
var duck_target=.0
var duck_hold=.0
var duck_now=.0
var last_pin=Vector2.INF
var local_calls=[]
var preview_voice={}
var preview_channels=[]
var last_call={}
var tracks={} # The nine complete album performances.
var score_voices={} # Also includes the five field pieces and Atelier.
var volumes={}
var layers={}
var cues={}
var next_time=.0
var main_track=""
var ambience_clock=.0
var local_pool=[]
var wild_pool=[]
var timer=.0
var last={}
var position_saved={}
var grace=.0
var tension=.0
var was_encounter=false
var end_timer=.0
var opening=.0
var transition=3.
var night=.0
var stream=.0
var cataract=preload("res://sound/waterfalls.gd").new()

func _init():
    add_child(cataract)
    add_child(deep)
var foliage_timer=3.61
var rng=RandomNumberGenerator.new()
var last_region=""
var index=0
var played=[]
var player_mode=false
var held_scene=false
var album_track=0
var solo:AudioStreamPlayer
var listen=0.
var hold=false
var event_count=0
var region_stay=.0
var hushing=0.
var mix=0.
var deliberate_silence=.0
var storm=0.
var thunder_delay=-1.
var thunder_at=.0
var call_history={}
var set_up=false
var limiter
var ears:AudioListener3D
var w:Sim
var audition:Sim
var field:Sim:
    get:return audition if audition else w

# A live field test previews the draft animal and its actual environment.
# Music remains on the editor cue and the campaign's listener is restored
# when this temporary copy goes away.
func listen_to(scene:Sim):
    audition=scene
    follow_view()
    ambience_clock=.0
    cataract.reset_source()
    foliage_timer=2.64
    for node in wild_pool:node.stop()
    stop_local_calls()
    reset_motion()

func craft(editor,dt:float):
    if set_up and not audition and not player_mode and editor and editor.s and editor.w:
        if preview_voice:sync_preview(editor.s.sounding,editor.s.stopped)
        workshop.tick(self,editor,dt)

func reset_motion():
    stop_preview()
    workshop.stop()
    motion.reset()
    habitat.reset()
    deep.reset()
    duck_now=.0
    duck_target=.0
    duck_hold=.0
    last_pin=Vector2.INF
    ambience_clock=.0
    last.clear()

func bus(name:String):
    var idx=AudioServer.get_bus_index(name)
    if idx!=-1:return idx
    idx=AudioServer.bus_count
    AudioServer.add_bus()
    AudioServer.set_bus_name(idx,name)
    AudioServer.set_bus_send(idx,"Master")
    return idx

# An orbit camera can pull back past the range of a close warning. Carry
# stereo orientation with the view, but let only the first few metres of
# camera travel move the listener. This also smooths zoom into a charge.
const NEAR_EAR=3.77
const FAR_EAR=5.61

func follow_view():
    if not field or not is_inside_tree():return
    var view=get_viewport()
    var camera=view.get_camera_3d()
    if not camera:return
    var head=Vector3(field.player.pos.x,field.b.y+1.429*field.scale,field.player.pos.y)
    var pose=camera.get_camera_transform()
    var boom=pose.origin-head
    var reach=boom.length()
    if reach>NEAR_EAR:
        var shoulder=FAR_EAR-NEAR_EAR
        var gap=FAR_EAR-shoulder*exp((NEAR_EAR-reach)/shoulder)
        pose.origin=head+boom*(gap/reach)
    # Underwater left and right are relative to the animal, even
    # when the camera has pulled back beyond a nearby shoal.
    if field.dive.active:pose.origin=field.dive.body
    ears.global_transform=pose

func _ready():
    ears=AudioListener3D.new()
    ears.name="Field listener"
    add_child(ears)
    ears.make_current()
    rng.seed=120831
    if not AudioServer.get_bus_effect_count(0):
        limiter=AudioEffectHardLimiter.new()
        limiter.ceiling_db=-.87
        limiter.release=.183
        AudioServer.add_bus_effect(0,limiter)
    if not bank.open():push_error("Bloomwild's Foley bank could not be read.")
    habitat.setup(self)
    # Alternate body weight by a small amount. A narrow image survives a
    # mono fold-down and leaves the stereo field free for real 3D actors.
    var echoes=bus("Habitat")
    bus("Orchestra");bus("Chorus");bus("Effects")
    for side in ["LeftFoot","RightFoot","VoiceLeft","VoiceRight"]:
        var idx=bus(side)
        AudioServer.set_bus_send(idx,"Effects")
        if not AudioServer.get_bus_effect_count(idx):
            var singing=side.begins_with("Voice")
            var pan=AudioEffectPanner.new()
            pan.pan=(-1. if side in ["LeftFoot","VoiceLeft"] else 1.)*(.219 if singing else .137)
            AudioServer.add_bus_effect(idx,pan)
    if not AudioServer.get_bus_effect_count(echoes):
        var space=AudioEffectReverb.new()
        space.wet=.159
        space.dry=.958
        space.room_size=.597
        space.hipass=.187
        space.damping=.689
        AudioServer.add_bus_effect(echoes,space)
    for k in TRACKS+Interludes.ADDITIONAL:
        var src=("res://sound/score/" if k in TRACKS else "res://sound/interludes/")+k+".mp3"
        if not ResourceLoader.exists(src):continue
        var channel=AudioStreamPlayer.new()
        channel.name="Music_"+k
        channel.stream=load(src)
        channel.bus="Orchestra"
        channel.volume_db=-79.
        add_child(channel)
        if k in TRACKS:tracks[k]=channel
        score_voices[k]=channel
        volumes[k]=0.
        position_saved[k]=0.
    solo=AudioStreamPlayer.new()
    solo.bus="Orchestra"
    solo.name="Soundtrack"
    solo.volume_db=-80.
    add_child(solo)
    solo.finished.connect(next_track)
    for k in BEDS:
        var channel=AudioStreamPlayer.new()
        channel.name="World_"+k
        channel.stream=load("res://sound/landscape/"+k+".ogg")
        channel.stream.loop=true
        channel.bus="Chorus"
        add_child(channel)
        channel.volume_db=-79.
        channel.play(rng.randf_range(0.,channel.stream.get_length()*.83))
        layers[k]=channel
        levels[k]=0.
    # Start with enough seats on each bus for both feet, layered songs
    # and shots in flight. Any spare player can still serve another bus.
    var count={"Effects":8,"LeftFoot":3,"RightFoot":3,"VoiceLeft":3,
        "VoiceRight":3,"Chorus":1,"Orchestra":1}
    for channel in count:
        for n in count[channel]:
            var local=AudioStreamPlayer.new()
            local.bus=channel
            local.name="Sound_"+str(local_pool.size())
            add_child(local)
            local_pool.append(local)
    for i in 16:
        var sender=AudioStreamPlayer3D.new()
        sender.name="Wildlife_"+str(i)
        sender.bus="Habitat"
        sender.unit_size=7.86
        sender.max_distance=46.
        sender.max_db=-2.81
        sender.panning_strength=1.173
        sender.attenuation_filter_cutoff_hz=7078.
        sender.attenuation_filter_db=-13.
        add_child(sender)
        wild_pool.append(sender)
    apply_settings()
    set_up=true

func attach(world:Sim):
    w=world
    audition=null
    follow_view()
    motifs.attach(w)
    passages.reset()
    index=MELODIES.find(motifs.pattern)
    held_scene=false
    if player_mode:leave_album()
    if solo.playing or solo.stream_paused or listen>0.:stop_album_voice()
    # A night slot is already dark on its first frame. Never spend two
    # seconds fading toward the previous save's daytime arrangement.
    night=1. if w.night else .0
    var first="moon" if w.night else motifs.pattern
    if w.tailwind.active and "homeward" in score_voices:
        first="homeward"
        passages.active_climb=true
    for key in score_voices:
        var p=score_voices[key]
        if p.stream_paused:p.stream_paused=false
        # The new story has its own launch time, fanfare and encounter
        # state. Only the current non-scripted theme may carry through.
        if p.playing and (key!=main_track or key in ["homeward","longwater","awakening"]):retire(key)
        position_saved[key]=.0
    main_track=""
    cataract.reset_source()
    end_timer=0.
    thunder_delay=-1.
    thunder_at=.0
    call_history.clear()
    storm=0.
    tension=0.
    was_encounter=false
    hushing=.0
    region_stay=.0
    last_region=w.region
    next_time=0.
    reset_motion()
    foliage_timer=3.61
    local_calls.clear()
    last_call={}
    for a in wild_pool:a.stop()
    for a in local_pool:a.stop()
    choose(first,1.033)

func apply_settings():
    for name in ["Orchestra","Chorus","Effects","Habitat"]:
        var idx=bus(name)
        var v=Wild.settings.music if name=="Orchestra" else Wild.settings.ambience if name=="Chorus" else Wild.settings.effects
        AudioServer.set_bus_mute(idx,not Wild.settings.sound or v<=0.)
        AudioServer.set_bus_volume_db(idx,linear_to_db(clampf(v,.0001,1.)))
    var preview=motion.preview
    if preview and AudioServer.is_bus_mute(AudioServer.get_bus_index(Foley.PREVIEWS[preview.id][0])):
        motion.stop_feedback(preview)
        preview.clear()

func retire(key:String):
    var p=score_voices[key]
    if p.playing and key not in ["awakening","longwater","homeward"]:position_saved[key]=p.get_playback_position()
    p.stop()
    p.volume_db=-80.
    volumes[key]=.0

func choose(key:String,duration:float,restart=false):
    if not score_voices.has(key):key="expanse"
    var player=score_voices[key]
    if not player_mode and solo.playing and solo.stream==player.stream:stop_album_voice()
    if key==main_track and not restart and player.playing:return
    # A second transition can arrive mid-fade. Keep just the strongest
    # outgoing voice so a third arrangement never obscures the gameplay.
    var outgoing=""
    for id in score_voices:
        if id==key or not score_voices[id].playing:continue
        if not outgoing:
            outgoing=id
        elif volumes[id]>volumes[outgoing]:
            retire(outgoing)
            outgoing=id
        else:retire(id)
    main_track=key
    passages.started(key)
    if restart and player.playing:retire(key)
    if not player.playing:
        var offset=position_saved.get(key,.0)
        if player.stream.get_length()-offset<7. or restart:offset=.0
        if key in INTRO:offset=INTRO[key]
        if key=="homeward" and w.tailwind.active:offset=clampf(w.tailwind.age,.0,72.)
        opening=offset
        volumes[key]=0.
        player.volume_db=-80.
        player.play(offset)
    # A bookmark is consumed once. The next interruption writes a new
    # one only as the source fades out, leaving a completed cue at zero.
    position_saved[key]=.0
    transition=duration
    grace=1.38
    deliberate_silence=.371 if key=="chase" else 1.72
    if key in MELODIES:deliberate_silence=rng.randf_range(6.4,12.7)
    elif key=="moon":deliberate_silence=rng.randf_range(9.71,15.8)
    elif key=="sound":deliberate_silence=8.41
    elif key in Interludes.PIECES:deliberate_silence=rng.randf_range(7.9,13.9)
    next_time=.0
    if passages.studio and key in Interludes.STUDIO:deliberate_silence=rng.randf_range(10.13,16.82)
    elif key in MELODIES:index=MELODIES.find(key)
    if Wild.test_run:played.append(key)

# A new volume on a playing stream makes Godot update its entire
# routing. Leave settled sources untouched until the next audible change.
static func fade(sender,amplitude:float):
    var level=linear_to_db(maxf(.0001,amplitude))
    if absf(level-sender.volume_db)>.021:sender.volume_db=level

func score(dt:float,edit:bool,paused:bool,rain=.0):
    # The downbeat belongs to the Colossus's entrance and the returning
    # flight has a timed crescendo. Hold those performances in a menu.
    # Ordinary field music can continue during an unhurried map visit.
    var locked=paused and not edit and ((main_track=="homeward" and w.tailwind.active) or (main_track=="longwater" and w.epic.music))
    if held_scene!=locked:
        held_scene=locked
        for p in score_voices.values():
            if p.playing or p.stream_paused:p.stream_paused=held_scene
    if locked:return
    var singing=not field.duet.is_empty()
    var trial=w.trial.get("site","")
    var task=w.ranges.job.get("type","")
    var chased=w.battle>0 or trial=="tide" or task=="defend"
    var encounter=w.epic.active or trial in ["tide","star","ember"] or task in ["defend","passage"]
    # A chase lingers after a hunter disappears into cover. A resolved
    # encounter should breathe straight back into the landscape. In
    # particular, never slip a bar of pursuit after the Colossus coda.
    if chased:tension=4.27
    elif singing or was_encounter and not encounter or w.epic.stage in ["calm","fall","retreat"]:tension=.0
    else:tension=maxf(0.,tension-dt)
    was_encounter=encounter
    night=move_toward(night,1. if w.night else .0,dt*.38)
    if w.region==last_region:region_stay+=dt
    else:region_stay=.0;last_region=w.region
    end_timer=maxf(0.,end_timer-dt)
    if end_timer>0 and (edit or chased or w.epic.music or w.trial):end_timer=.0
    grace=maxf(.0,grace-dt)
    motifs.journey(self,dt,not edit and not paused and not w.epic.music)
    var next=MELODIES[index]
    if edit:next="forge"
    elif end_timer>.0:next="awakening"
    elif w.epic.music:next="longwater"
    elif tension>0 and not singing:next="chase"
    elif task=="passage":next="crossing"
    elif night>.716:next="moon"
    elif w.region in ["basalt","ridge","summit"] and (region_stay>5.6 or main_track=="sound"):next="sound"
    elif main_track=="sound" and region_stay<8.61:next="sound"
    var base=next
    var player=score_voices[main_track]
    passages.observe(self,dt,rain,edit)
    next=passages.intent(self,base,paused)
    if next!=main_track:
        choose(next,.823 if next=="longwater" else .984 if next=="chase" else 1.771 if next in ["homeward","forge","awakening"] or main_track in ["chase","forge"] else 4.6)
    elif not player.playing and grace<=0:
        next_time+=dt
        if next_time>deliberate_silence:
            next=passages.next_piece(self,base)
            choose(next,1.47,true)
    var job=field.ranges.job
    var waiting=job.get("type")=="hush" and job.get("phase") in ["watch","call","reply"]
    var focus=1. if singing else .574 if waiting else .481 if field.nacre.active else .0
    hushing=move_toward(hushing,focus,dt*(4.64 if focus>hushing else 1.335))
    mix=move_toward(mix,.663 if paused else 1.,dt)
    for k in score_voices:
        var sound=score_voices[k]
        var desired=1. if k==main_track else .0
        volumes[k]=move_toward(volumes[k],desired,dt/maxf(.133,transition))
        var gain=sin(volumes[k]*PI*.5)*(.821-.654*hushing)*mix
        gain*=TUNE[k]*(1.-duck_now)
        if edit and k not in ["forge","atelier"]:gain*=.733
        if k=="homeward" and sound.playing:
            gain*=lerpf(1.414,1.017,smoothstep(17.51,27.74,sound.get_playback_position()))
        elif k=="longwater" and sound.playing:
            gain*=lerpf(1.37,.94,smoothstep(44.7,45.99,sound.get_playback_position()))
        elif k=="awakening" and sound.playing:
            gain*=lerpf(1.53,1.,smoothstep(13.8,15.96,sound.get_playback_position()))
        fade(sound,gain*(1.-.391*habitat.submerged)*(1.-.912*deep.weight))
        if volumes[k]<.0002 and k!=main_track and sound.playing:retire(k)

var levels={}

func landscape(dt:float,climate:WEATHER,edit:bool,paused:bool):
    ambience_clock-=dt
    if ambience_clock<=0.:
        var pos=field.player.pos
        var near=.0
        for j in 16:
            var d=Wild.dir(j*.873)*(float(j%4)*3.1+1.67)
            if Wild.soil(pos+d)<.015:near=maxf(near,1.-d.length()*.072)
        stream=1. if field.b.swim else maxf(near,Sim.Streams.ambience(pos)*(1.+climate.rain*.186))
        ambience_clock=.314
    var high=clampf((field.b.y-5.)*.071,0.,1.)
    var flight=smoothstep(1.8,24.,field.b.jump)
    var rain=climate.rain
    var amounts={"river":stream*.742*(1.-habitat.shore*.62),"night":climate.night*.612,"rain":rain*.646,
        "wild":(1.-climate.night)*(.694-.481*high)*(1.-.72*rain)*(1.-.563*habitat.shore),
        "ridge":(.052+high*.617+rain*.179)*climate.breeze}
    var bed=(.0 if player_mode else .036 if edit else .312 if paused else .561)*(1.-hushing*.731)
    bed*=(1.-duck_now*.319)*(1.-field.prowl.weight*.237)
    if field.epic.music:
        amounts.wild*=.18
        amounts.night*=.31
    var active=not (edit or paused or field.dive.active)
    motion.rain=rain
    habitat.step(self,dt,climate,bed*(1.-.727*deep.weight),active)
    motion.tick(self,dt,active)
    var exposed=habitat.exposure.exposed
    amounts.rain*=.41+.59*exposed
    amounts.ridge*=(.24+.76*exposed)*(1.-flight*.417)
    amounts.night*=1.-flight*.849
    amounts.wild*=1.-flight*.826
    amounts.river*=1.-flight*.798
    bed*=1.-.837*habitat.submerged
    amounts.wild*=1.-.784*habitat.water
    amounts.river*=1.-.479*habitat.pace
    cataract.follow(field.player.pos,dt,bed*(1.-flight*.821),rain)
    for k in BEDS:
        var gain=amounts[k]*bed
        levels[k]=lerpf(levels[k],gain,1.-exp(-dt*1.876))
        fade(layers[k],levels[k])
    if not active or field.down or field.duet:return
    if climate.lightning>.333 and storm<=0:
        thunder_at=climate.flash_angle
        thunder_delay=1.037+.913*absf(sin(thunder_at))
        storm=8.
    if thunder_delay>=0:
        thunder_delay-=dt
        if thunder_delay<0:
            # Match moons.gdshader. A storm's azimuth is measured from +X,
            # independent of the player's +Z yaw and the current camera.
            var offset=Vector2.from_angle(thunder_at)*16.3
            var near=field.player.pos+offset
            var power=(.613+.293*exposed)*(1.-hushing*.783)
            if field.epic.music or field.battle:power*=.381
            play_clip(bank.variant("distant",3),rng.randf_range(.761,1.061),power,near,
                "Chorus",2,field.b.y+7.63)
    storm-=dt
    foliage_timer-=dt
    if field.ranges.job.get("type") in ["hush","pace"] or field.trial or field.nacre.active or flight>.781:return
    if foliage_timer<0. and not field.battle and not field.epic.music and field.started and field.clock>field.contact_call.quiet_until:
        foliage_timer=rng.randf_range(6.12,12.93)
        resident()

func resident():
    var center=field.player.pos
    var high=field.region in Interludes.HIGHLANDS
    var radius=36. if high else 25.6
    var candidate={}
    var best=-1.
    for key in field.neighbors(center,radius):
        if key<0 or key>=field.awake.size():continue
        var a=field.awake[key]
        if not a or a.mode in ["dead","rest","bite","windup","lunge","roar","bond"] or a.asleep or a.ally:continue
        if a.role in ["giant","rogue","raider"] or a.boss or a.get("prey",""):continue
        if a.sing>.0 or field.clock-a.get("vocal_at",-51.)<9.4:continue
        var d=a.pos.distance_squared_to(center)
        if d>radius*radius or d<3.84:continue
        var weight=rng.randf()+(.31 if a.has("flight") else .0)
        if a.id in call_history:
            if timer-call_history[a.id]<20.6:continue
            weight*=.66
        if weight>best:
            candidate=a
            best=weight
    if candidate:
        var note=Calls.animal(field,candidate)
        # A contact sound does not change an AI timer or discovery state.
        # Shape the jaw with the same clip. Its emitter follows the actor.
        candidate.vocal_at=field.clock
        candidate.vocal=note
        note.owner_id=candidate.id
        var d=candidate.pos.distance_squared_to(center)
        var level=rng.randf_range(.264,.412)+.152*smoothstep(73.,467.,d)
        vocal(note,level,candidate.pos,candidate.y+1.271*candidate.size)
        call_history[candidate.id]=timer
    for key in call_history.keys():
        if timer-call_history[key]>54.:call_history.erase(key)

func tick(dt:float,climate:WEATHER,edit:bool,paused:bool):
    if not w:return
    timer+=dt
    follow_view()
    if preview_voice and (player_mode or audition or not (paused or edit)):stop_preview()
    # The editor freezes the campaign just like the journal. A live field
    # test has its own moving animals and listener, including their calls.
    motion.articulate(self,paused or player_mode or edit and not audition)
    duck_hold=maxf(.0,duck_hold-dt)
    if duck_hold<=.0:duck_target=.0
    var duck=maxf(duck_target,.419) if preview_voice and not preview_channels.is_empty() and not preview_channels[0].sender.stream_paused else duck_target
    duck_now=lerpf(duck_now,duck,1.-exp(-dt*(24.1 if duck>duck_now else 2.94)))
    deep.tick(self,dt,paused or edit and not audition)
    motifs.tick(self)
    if workshop.active and not edit:workshop.stop()
    if not field.waypoint:last_pin=Vector2.INF
    if player_mode:
        listen=move_toward(listen,1.,dt*3.4)
        fade(solo,sin(listen*PI*.5)*.846*TUNE[Album.CUES[album_track][2]])
        for k in score_voices:
            var voice=score_voices[k]
            if voice.playing:
                volumes[k]=move_toward(volumes[k],0.,dt*3.9)
                fade(voice,.533*sin(volumes[k]*PI*.5))
                if volumes[k]<=0.:voice.stream_paused=true
        landscape(dt,climate,true,true)
        return
    if listen>0.:
        listen=move_toward(listen,0.,dt*2.47)
        fade(solo,sin(listen*PI*.5)*.846*TUNE[Album.CUES[album_track][2]])
        if listen==0.:stop_album_voice()
    score(dt,edit,paused,climate.rain)
    landscape(dt,climate,edit and not audition,paused)

func event(e:Dictionary):
    match e.event:
        "finish":
            end_timer=FINAL_LENGTH
            choose("awakening",2.14,true)
            motifs.propose("dawn",12,.768)
        "listen":foreground(.594,clampf(e.get("length",.91),.314,2.62))
        "epic_impact":motion.impact(self,e.origin)
        "note":motion.sing(self,e)
        "talus":
            if set_up:
                var k=bank.variant("eddy" if e.wet else "scree",4)
                play_clip(k,.916 if e.wet else 1.131,.383 if e.wet else .445,e.at,"Habitat",3,e.y)
        "sky_wing":
            if set_up:play_clip(bank.variant("wing"),e.pitch,e.gain,e.at,"Habitat",2,e.y)
        "cry":vocal(e,e.gain,e.at,e.altitude)
        "sound":
            if e.id=="splash" and e.has("hero_step"):
                motion.foot(self,e.pitch,e.gain,e.at,true,e.hero_step)
                return
            if e.at.is_finite() and field and motion.voices.foraging(self,e):return
            if e.id=="tap" and not e.at.is_finite() and field and field.waypoint and not field.duet:
                var pin=field.waypoint.get("pos",Vector2.INF)
                if pin.is_finite() and pin!=last_pin:
                    last_pin=pin
                    motion.click(self,"map_ping",1.,1.)
                    return
            if not motifs.signal_for(self,e):effect(e.id,e.pitch,e.gain,e.at)

func foreground(strength:float,time:float):
    # Give the next gesture a space in the score. A new quiet click
    # never extends a battle duck or the end of a contact call.
    if strength>=duck_target or duck_hold<.04:
        duck_target=strength
        duck_hold=time

func effect(id:String,pitch=1.,gain=1.,at=Vector2.INF):
    if not set_up:return
    var spatial=at.is_finite()
    if id in deep.CUES or id in deep.RANGE:
        deep.cue(self,id,pitch,gain,at)
        return
    var delay=.051 if id not in PRIORITY else .013
    if id in ["giant","bellow","herd","roar","rumble"]:delay=2.783
    if id in ["friendly","trill","growl","warn"]:delay=.514
    if id=="brine" and spatial:
        play_clip(bank.variant("brine",4),pitch,gain,at,"Habitat",5)
        return
    if id=="pearl" and spatial:
        # A short aperture click is an immediate, distinct cue to tap.
        # A full-length trill would cover the player's sung answer.
        play_clip(bank.variant("pearl",3),.839+.187*pitch,gain*1.039,at,"Habitat",7)
        return
    if id=="chime":delay=.237
    # Hero contacts, nearby animals, and menu sounds have separate lanes.
    var lane="@"+id if spatial else id
    if id=="roar" and not spatial and field and field.guardian and field.guardian.active_ring:
        # A guardian can follow a warning by two fast waves. Each is a
        # separate attack, not a repeated version of its warning call.
        lane="@ring"
        delay=.117
    if timer-last.get(lane,-123.)<delay:return
    last[lane]=timer
    if motion.action(self,id,pitch,gain,at):return
    var rank=6 if id in PRIORITY else 4 if not spatial or id in ["warn","growl","stomp2","bite"] else 2
    if id in ["giant","bellow","roar","rumble","herd"]:rank=6
    if id in ["bite","growl","dig","friendly","trill","warn","snarl","hurt","chomp","flap","peep","breath","roar","sigh","whistle","splash0","splash1","splash2","stomp2"]:
        pitch*=rng.randf_range(.953,1.056)
    if id in ["eat","hop","dig","hurt","chomp","growl","warn","herd","sigh","snarl"]:gain*=.789
    if id in ["ring","win","grow","lost","duet","welcome","chime","reveal","saved"]:gain*=.824
    if id in ["giant","bellow","roar","rumble"]:gain*=.623 if field and field.epic.music else .716
    play_clip(id,pitch,gain*(.778 if spatial else .852),at,"Habitat" if spatial else "Effects",rank)

func clip(id:String):
    if id in bank.header:return bank.sample(id)
    if id in habitat.wood.clips.header:return habitat.wood.clips.sample(id)
    if cues.has(id):return cues[id]
    var path="res://sound/effects/"+id+".wav"
    if not ResourceLoader.exists(path):
        if Wild.test_run:push_warning("Missing sound "+id)
        return null
    cues[id]=load(path)
    return cues[id]

func acquire(pool:Array,rank:int,channel:String=""):
    var best=null
    var free=null
    var lowest=rank
    var oldest=INF
    for sender in pool:
        if sender.stream_paused:continue
        if not sender.playing:
            if not channel or sender.bus==channel:return sender
            if not free:free=sender
            continue
        if free:continue
        var priority=sender.get_meta("strength",0)
        var when=sender.get_meta("since",0.)
        if priority<lowest or (best and priority==lowest and when<oldest):
            lowest=priority
            oldest=when
            best=sender
    if free:return free
    if best:return best
    if rank<6:return null
    # Urgent combat cues can preempt an old cue of the same priority.
    # Never steal a freshly played primary vocal for its quieter undertone.
    for sender in pool:
        if sender.stream_paused:continue
        var when=sender.get_meta("since",0.)
        if sender.get_meta("strength",0)<=rank and when<oldest:
            oldest=when
            best=sender
    return best

# Sample terrain at onset, never in the audio callback. Obstructed
# low-priority movement is softer and loses its high frequencies.
# Threats and the player's orientation cues stay clear.
func obstruction(at:Vector3)->float:
    if not field:return .0
    var listener=field.player.pos
    var y=field.b.y+1.176*field.scale
    if is_inside_tree() and get_viewport().get_camera_3d():
        var ear=ears.global_position
        # Fast travel can move the player before the next camera update.
        if listener.distance_squared_to(Wild.pos(ear))<=FAR_EAR*FAR_EAR+.01:
            y=ear.y
            listener=Wild.pos(ear)
    var source=Wild.pos(at)
    var d=source.distance_squared_to(listener)
    if d<4.6*4.6:return .0
    var count=clampi(ceili(sqrt(d)*.412),4,10)
    var screen=.0
    for i in range(1,count):
        var t=i/float(count)
        var overlap=Wild.soil(source.lerp(listener,t))-lerpf(at.y,y,t)
        screen=maxf(screen,overlap)
        if screen>1.6:return 1.
    return smoothstep(.073,1.6,screen)

# Keep one pool for all of an animal's sounds. Late movement and minor
# foliage sounds cannot evict a duet, a warning or a faraway reply.
func play_clip(id:String,pitch:float,gain:float,at:Vector2=Vector2.INF,
        channel:String="Effects",rank:int=2,altitude:float=INF):
    if not set_up or gain<.0002:return null
    var spatial=at.is_finite()
    if spatial and field and rank<6 and at.distance_squared_to(field.player.pos)>54.*54.:return null
    var list=wild_pool if spatial else local_pool
    var voice=acquire(list,rank,channel)
    if not voice:return null
    var s=clip(id)
    if not s:return null
    if voice.playing:voice.stop()
    voice.set_meta("sequence",event_count)
    if voice.bus!=channel:voice.bus=channel
    voice.set_meta("clip",id)
    voice.set_meta("strength",rank)
    voice.set_meta("since",timer)
    if spatial:
        voice.global_position=Vector3(at.x,altitude if is_finite(altitude) else Wild.floor_at(at)+1.03,at.y)
        voice.unit_size=7.86
        voice.max_distance=46.
        voice.max_db=-2.81
        voice.panning_strength=.947 if channel=="Chorus" else 1.114
        var underwater=maxf(habitat.submerged if rank<6 else .0,deep.weight)
        var covered=obstruction(voice.global_position) if rank<5 else .0
        voice.set_meta("obstruction",covered)
        voice.attenuation_filter_cutoff_hz=lerpf(6924.-4971.*covered,591.,underwater)
        voice.attenuation_filter_db=-15.-underwater*11.-9.*covered
        gain*=(1.-.413*underwater)*(1.-.577*covered)
        if rank>=5:voice.unit_size=9.36
    voice.stream=s
    voice.volume_db=linear_to_db(clampf(gain,.0001,1.36))
    voice.pitch_scale=clampf(pitch,.441,2.)
    voice.play()
    event_count+=1
    return voice

# A cold rig or journal can take longer than a whole phrase to build.
# Freeze campaign voices before that work, while the sound thread runs.
func hold_field():
    stop_preview()
    deep.hold(true)
    if set_up:motion.articulate(self,true)

# The guide and workshop own a separate preview. A Look or Pause action
# can replace the preview while a real player call is frozen underneath.
# Never release or unpause a recycled channel on behalf of an old click.
func preview_call(note:Dictionary,gain=.861):
    if not set_up or not note:return
    hold_field()
    preview_voice=note
    vocal(note,gain,Vector2.INF,INF,true)

func stop_preview():
    for row in preview_channels:
        var voice=row.sender
        if voice.get_meta("sequence",-1)!=row.sequence:continue
        voice.stop()
        if voice.stream_paused:voice.stream_paused=false
    preview_voice={}
    preview_channels.clear()

func sync_preview(source:Dictionary,held=false):
    if not preview_voice:return
    if not is_same(preview_voice,source):
        stop_preview()
        return
    for i in range(preview_channels.size()-1,-1,-1):
        var row=preview_channels[i]
        var voice=row.sender
        if voice.get_meta("sequence",-1)!=row.sequence or not (voice.playing or voice.stream_paused):
            preview_channels.remove_at(i)
        elif voice.stream_paused!=held:voice.stream_paused=held
    if not preview_channels:preview_voice={}

func stop_local_calls():
    stop_preview()
    motion.release_cry("")
    for row in local_calls:
        var s=row.sender
        if is_instance_valid(s) and s.playing and s.get_meta("sequence")==row.sequence:s.stop()
    local_calls.clear()

func vocal(note:Dictionary,gain=.861,at=Vector2.INF,height=INF,preview=false):
    if not set_up:return
    var spatial=at.is_finite()
    if not spatial and not preview:stop_local_calls()
    elif note.get("owner_id",""):motion.release_cry(note.owner_id)
    last_call=note.duplicate()
    if not preview and gain>=.511:foliage_timer=maxf(foliage_timer,note.duration+1.413)
    if field and field.duet and not spatial and note.get("player_call",false):
        # A long foreground hail must not drown out the first notes of
        # the partner's song. The sung courtship starts with a breath.
        play_clip(bank.variant("inhale"),minf(1.43,note.pitch*1.36),.167,Vector2.INF,"Effects",3)
        return
    if note.get("shell",false):
        # Use the actual singer's location even when the shell itself is
        # straight ahead. The much shorter answer leaves the next bell clear.
        var channel="Habitat" if spatial else "Effects"
        var sender=play_clip(note.song,note.pitch,gain,at,channel,7,height)
        if not sender:return
        motion.track(sender,note.get("owner_id",""),false,false,true)
        if not spatial:local_calls.append({"sender":sender,"sequence":sender.get_meta("sequence")})
        foreground(.39,.293)
        return
    var color=note.color
    var front=maxf(.748,1.-.166*color)
    var clear=not spatial or gain>=.6
    for i in 2:
        if i==1 and color<.003:break
        var key="v_"+(note.type if i==0 else note.second)
        var level=gain*(.763 if spatial else .872)*(front if i==0 else .48*color)
        var pitch=note.pitch if i==0 else note.layer_pitch
        var priority=(7 if clear else 3)-i
        var sender=play_clip(key,pitch,level,at,"Habitat" if spatial else "Effects",priority,height)
        if not sender:break
        if spatial and note.get("owner_id",""):
            motion.track(sender,note.owner_id,false,false,true,note.get("contact",false))
        elif not spatial and note.get("player_call",false):
            motion.track(sender,"",false,false,true,note.get("contact",false))
        if clear and i==0 and not preview:
            foreground(.527 if spatial else .419,clampf(note.duration*.81,.371,3.56))
        if preview:
            preview_channels.append({"sender":sender,"sequence":sender.get_meta("sequence")})
        elif not spatial:
            local_calls.append({"sender":sender,"sequence":sender.get_meta("sequence")})


func shutdown():
    if ears and ears.is_inside_tree() and ears.is_current():ears.clear_current()
    stop_preview()
    player_mode=false
    stop_album_voice()
    set_up=false
    motion.reset()
    workshop.stop()
    motifs.attach(null)
    deep.close()
    habitat.close()
    bank.close()
    last_call={}
    local_calls.clear()
    w=null
    audition=null
    for node in local_pool+wild_pool+score_voices.values()+layers.values()+[solo,cataract]:
        node.stop()
        node.stream=null
    cues.clear()
    tracks.clear()
    score_voices.clear()
    layers.clear()
    local_pool.clear()
    wild_pool.clear()


func enter_album():
    if player_mode or not set_up:return
    deep.reset()
    player_mode=true
    select_track(Album.index_of(main_track),true)

func select_track(i:int,from_game=false):
    if not player_mode:return
    album_track=posmod(i,Album.CUES.size())
    var key=Album.CUES[album_track][2]
    var live=tracks[key]
    var start=live.get_playback_position() if from_game and live.playing else .0
    if live.stream.get_length()-start<.8:start=.0
    # Hand a live theme to the player once, so the two copies never phase.
    if live.playing:
        live.stream_paused=true
        listen=clampf(volumes[key]*.586,0.,.67) if from_game else .0
        volumes[key]=0.
        live.volume_db=-80.
    else:listen=0.
    solo.stop()
    hold=false
    solo.stream=live.stream
    solo.stream_paused=false
    solo.volume_db=linear_to_db(maxf(.0001,sin(listen*PI*.5)*.846*TUNE[key]))
    solo.play(start)

func next_track():
    if player_mode and not hold and not solo.playing:select_track(album_track+1)

func toggle_album():
    if not player_mode:return
    hold=not hold
    solo.stream_paused=hold

func stop_album_voice():
    solo.stop()
    solo.stream_paused=false
    hold=false
    listen=.0

func leave_album():
    if not player_mode:return
    player_mode=false
    if hold or listen<=0. or tracks[Album.CUES[album_track][2]].playing:stop_album_voice()
    hold=false
    for player in score_voices.values():
        if not held_scene and player.stream_paused:player.stream_paused=false
    transition=.54
    grace=.86
