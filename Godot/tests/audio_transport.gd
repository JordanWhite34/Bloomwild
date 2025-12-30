extends Node
## Exercise actual Godot MP3 players when the listener jumps between
## album tracks, loads a new save or switches modes mid-crossfade.
const World=preload("res://simulation/simulation.gd")
const Saves=preload("res://simulation/archive.gd")
const Mix=preload("res://sound/mixer.gd")
const Climate=preload("res://world/climate.gd")
var m=Mix.new()
var sky=Climate.new()
var failures=0
var checks=0
var rendered=0
var peak=.0
var archive=[]
var capture=AudioEffectCapture.new()
var sink=-1
var initial_buses=0
var players=0
var rounds=48

func check(result:bool,title:String):
    checks+=1
    if result:return
    failures+=1
    if failures<=15:push_error("Music transport "+title)

func verify(name:String,settled=false):
    var audible=[]
    var active=0
    if m.solo.playing and not m.solo.stream_paused and m.solo.volume_db>-61.:
        audible.append(m.solo.stream)
    for key in m.score_voices:
        var p=m.score_voices[key]
        if not m.player_mode:check(not p.stream_paused,name+" frozen song "+key)
        if not p.playing or p.stream_paused:continue
        active+=1
        if p.volume_db>-61.:
            check(p.stream not in audible,name+" overlapping copies "+key)
            audible.append(p.stream)
    check(active<=2,name+" excess fading themes "+str(active))
    if settled and not m.player_mode:
        check(active==1,name+" a single live theme "+str(active))
        check(not m.solo.playing and not m.solo.stream_paused and not m.hold,name+" released transport")
        var live=m.score_voices[m.main_track]
        check(live.playing and not live.stream_paused and live.volume_db>-24.,name+" live music resumed")
    check(m.get_child_count()==players,name+" no added players")
    check(AudioServer.bus_count==initial_buses,name+" no added buses")

func step(secs:float,editor=false,paused=false):
    var frames=ceili(secs/.05)
    for j in frames:m.tick(secs/frames,sky,editor,paused)

func meter():
    var n=capture.get_frames_available()
    if not n:return
    var audio=capture.get_buffer(n)
    for s in audio:peak=maxf(peak,maxf(absf(s.x),absf(s.y)))
    rendered+=n

func record_slots():
    var source=World.new()
    # Each slot differs in time of day or the active campaign theme.
    source.started=true
    for i in 3:
        source.p.stage=i*2
        source.p.level=source.p.stage+1
        source.day=[.431,.931,.57][i]
        source.settle(Wild.Continent.ENTRY if i!=2 else Vector2(-282.,-181.))
        source.refresh_stats()
        source.refresh_goals()
        var data=Saves.pack(source).duplicate(true)
        var save=Saves.unpack(data)
        check(save!=null and save.night==source.night,"read save "+str(i))
        archive.append(save)

func restore_flight():
    var source=archive[2]
    source.p.stage=5
    source.p.level=6
    source.p.blooms=["tide","grove","ember","star"]
    source.settle(source.sites.star.pos)
    source.player.owned.append("wings")
    source.player.model.form.back="wings"
    source.refresh_stats()
    source.refresh_goals()
    check(source.tailwind.begin(source),"launch")
    for i in 81:source.update(.05)
    var snapshot=Saves.pack(source).duplicate(true)
    var soaring=Saves.unpack(snapshot)
    check(soaring.tailwind.active,"loaded in flight")
    m.attach(soaring)
    step(.14)
    check(m.main_track=="homeward" and absf(m.opening-4.05)<.015,"mid-flight music position")
    step(.16,false,true)
    check(m.held_scene and m.score_voices.homeward.stream_paused,"menu holds the crescendo")
    m.enter_album()
    m.toggle_album()
    m.leave_album()
    step(.16,false,true)
    check(m.score_voices.homeward.stream_paused,"album leaves flight in pause")
    step(.16)
    check(not m.score_voices.homeward.stream_paused and m.score_voices.homeward.playing,"back to gliding")
    step(.08,false,true)
    m.enter_album()
    m.toggle_album()
    m.attach(archive[1])
    step(2.)
    verify("exit from flight",true)
    check(m.main_track=="moon" and not m.player_mode and not m.solo.stream_paused,"return to night")

func transition(i:int):
    var w=archive[i%3]
    m.attach(w)
    var base="moon" if w.night else m.motifs.route(w)
    step(.122)
    check(m.main_track==base,"new slot "+str(i)+" at "+base+" heard "+m.main_track)
    check(not m.solo.playing and not m.player_mode,"loaded slot left album")
    verify("load")
    step(1.31)
    verify("load complete",true)
    if i%6==0:
        m.choose("longwater",.817,true)
        step(.21)
        m.choose("chase",.841)
        verify("rapid changes")
        step(5.)
    if i%5==0:
        step(2.,true)
        m.choose("atelier",.41,true)
        m.passages.studio_index=1
        step(.64,true)
        check(m.main_track=="atelier","workshop intermission")
    var history=m.score_voices[m.main_track].get_playback_position()
    m.enter_album()
    var song=m.album_track
    step(.43,false,true)
    check(m.solo.playing and not m.hold,"player starts")
    verify("album")
    m.toggle_album()
    check(m.hold and m.solo.stream_paused,"paused")
    m.solo.seek(minf(3.+.817*i,m.solo.stream.get_length()-.21))
    m.toggle_album()
    check(not m.hold and not m.solo.stream_paused,"seek resumed")
    m.select_track(song+2)
    step(.19,false,true)
    m.select_track(song+3)
    if i%4==0:m.toggle_album()
    if i%4==1:step(.179,false,true)
    if i%4==3:return # load a save directly from the player
    m.leave_album()
    if i%4==1:
        # The score chooses the just-selected album track while the
        # outgoing solo player is still fading.
        m.choose(m.Album.CUES[m.album_track][2],.36)
        step(.103)
        verify("same-frame album exit")
    elif i%5!=0:
        check(absf(m.score_voices[m.main_track].get_playback_position()-history)<2.,"unrelated seek preserved game bookmark")
    step(5.)
    verify("transport closed",true)

func settings():
    var voice=m.score_voices[m.main_track]
    var bg=AudioServer.get_bus_index("Orchestra")
    var gain=Wild.settings.music
    for i in 32:
        Wild.settings.sound=i%3!=0
        Wild.settings.music=.0 if i%4==2 else .737
        m.apply_settings()
        var mute=not Wild.settings.sound or Wild.settings.music<=.0
        check(AudioServer.is_bus_mute(bg)==mute,"settings followed")
        check(voice.playing and not voice.stream_paused,"game music stays alive")
        if mute:check(m.motion.preview.is_empty(),"no stale preview on mute")
        if not mute:m.effect("sample_music")
        step(.063,false,true)
    Wild.settings.music=gain
    Wild.settings.sound=true
    m.apply_settings()

func advance_album():
    m.enter_album()
    for index in [0,4,6,8]:
        m.select_track(index)
        m.solo.seek(m.solo.stream.get_length()-.073)
        var clock=Time.get_ticks_msec()
        while m.album_track==index and Time.get_ticks_msec()-clock<2400:
            await get_tree().process_frame
            step(.016,false,true)
            meter()
        check(m.solo.playing and m.album_track==(index+1)%m.Album.CUES.size(),"auto-advance "+str(index))
        verify("advanced")
    m.leave_album()
    step(3.)
    verify("after sequential playback",true)

func _ready():
    if not Wild.test_run:get_tree().quit(1);return
    var saved=Wild.settings.duplicate(true)
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--rounds="):rounds=clampi(int(arg.trim_prefix("--rounds=")),3,300)
    add_child(sky)
    sky.setup()
    add_child(m)
    record_slots()
    initial_buses=AudioServer.bus_count
    players=m.get_child_count()
    capture.buffer_length=3.
    sink=AudioServer.get_bus_effect_count(0)
    AudioServer.add_bus_effect(0,capture)
    for i in rounds:
        transition(i)
        await get_tree().process_frame
        meter()
    restore_flight()
    m.attach(archive[0])
    step(3.)
    settings()
    await advance_album()
    meter()
    AudioServer.remove_bus_effect(0,sink)
    check(capture.get_discarded_frames()==0,"no dropped frames")
    check(peak<.98 and peak>.013,"clean transitions")
    print("Transport ",rounds," save changes, ",rendered," frames, peak ",peak)
    Wild.settings=saved
    m.apply_settings()
    m.shutdown()
    for i in 4:await get_tree().process_frame
    print("Music playback ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)
