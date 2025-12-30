extends "res://tests/pilot.gd"
## Record through the running editor, including live surface pulls,
## jaw movement, the individual call preview and the gait solver.
## godot --headless res://tests/audio_studio.tscn -- --qa --manual [--shears]
var recorder=AudioEffectCapture.new()
var sound_output=PackedVector2Array()
var sample_rate=0
var stop_time=.0
var effect_index=0

func advance_sound(seconds:float):
    # A slow mesh rebuild may consume a full UI gesture's worth of
    # audio. Give each pointer movement at least one real process frame.
    stop_time=maxf(stop_time,sound_output.size()/float(sample_rate)-.041)+seconds
    while sound_output.size()<roundi(stop_time*sample_rate):
        await get_tree().process_frame
        var n=recorder.get_frames_available()
        if n<=0:continue
        sound_output.append_array(recorder.get_buffer(n))
        var dt=n/float(sample_rate)
        while dt>.0:
            tick(minf(dt,1./30.))
            dt-=1./30.

func report(label:String):
    var desk=audio_mix.workshop
    print("At %.3f "%(sound_output.size()/float(sample_rate)),label,
        "  ",audio_mix.main_track,"  ",audio_mix.event_count," cues  ",
        desk.strokes," strokes  ",desk.snaps," bites  ",desk.strikes," contacts")

func save_studio():
    AudioServer.remove_bus_effect(0,effect_index)
    var take=AudioStreamWAV.new()
    take.stereo=true
    take.mix_rate=sample_rate
    take.format=AudioStreamWAV.FORMAT_16_BITS
    var samples=PackedByteArray()
    samples.resize(sound_output.size()*4)
    var peak=.0
    var total=.0
    for i in sound_output.size():
        var v=sound_output[i]
        peak=maxf(peak,maxf(absf(v.x),absf(v.y)))
        total+=v.length_squared()*.5
        samples.encode_s16(i*4,clampi(roundi(v.x*32767),-32767,32767))
        samples.encode_s16(i*4+2,clampi(roundi(v.y*32767),-32767,32767))
    take.data=samples
    var rms=linear_to_db(sqrt(total/sound_output.size()))
    var result=take.save_to_wav(Wild.captures+"score/studio.wav")
    var lost=recorder.get_discarded_frames()
    check("studio export",peak<.972 and peak>.034 and lost==0 and result==OK)
    print("Mix ",sound_output.size()," stereo frames at ",sample_rate,", peak ",snappedf(linear_to_db(peak),.01),
        " dBFS, RMS ",snappedf(rms,.01)," dBFS, dropped ",lost,", errors ",errors)

func flight():
    await entered_world
    manual_mode=true
    tick(.04)
    w.player.dna=133
    var shape="shears" if "--shears" in OS.get_cmdline_user_args() else "beak"
    key(KEY_V)
    await get_tree().process_frame
    check("editor opens",is_instance_valid(edit))
    if not edit:await shutdown_test();return
    var s=edit.s
    s.stopped=true
    edit.act("group:Reshape")
    s.stopped=true
    for i in 4:
        await get_tree().process_frame
        tick(.065)
    # Take the second of the builder arrangements without waiting for
    # the first song to play out before the demonstration.
    audio_mix.passages.studio_index=1
    audio_mix.choose("atelier",.148,true)
    for i in 6:tick(.051)
    sample_rate=roundi(AudioServer.get_mix_rate())
    recorder.buffer_length=3.86
    effect_index=AudioServer.get_bus_effect_count(0)
    AudioServer.add_bus_effect(0,recorder)
    await advance_sound(1.812)
    var r=s.actor.r
    var at=s.rig_point(r.point_on("head",.249,-1.93),r.binding("head",.249))
    var spot=s.direct.locate(s,at)
    for uv in [Vector2(.114,-2.1),Vector2(.266,-1.991),Vector2(.24,-1.47),Vector2(.168,-1.8),Vector2(.151,-1.6)]:
        if spot and spot.zone=="head" and spot.u<.48 and spot.fitting in ["","brows","cheeks"]:break
        at=s.rig_point(r.point_on("head",uv.x,uv.y),r.binding("head",uv.x))
        spot=s.direct.locate(s,at)
    report("grip")
    s.begin(at,MOUSE_BUTTON_LEFT,false,false)
    check("grip",s.dragging=="pull")
    for i in range(1,10):
        s.move(at+Vector2(71.,-41.)*smoothstep(.0,1.,i/9.))
        await advance_sound(.113)
    s.finish()
    await advance_sound(1.27)
    s.direct.flush(s)
    check("new anatomy",edit.w.prior.size()==1)
    report("jaws")
    edit.act("group:Jaws")
    await advance_sound(.971)
    edit.act("mouths")
    await advance_sound(.953)
    report(shape)
    edit.act("part:"+shape)
    check("changed mouth",edit.w.draft.form.mouth==shape)
    await advance_sound(1.613)
    for i in 22:
        if audio_mix.workshop.snaps:break
        await advance_sound(.133)
    await advance_sound(.566)
    report("call")
    edit.act("calls")
    await advance_sound(3.17 if shape=="shears" else 2.81)
    print("Singer ",audio_mix.last_call)
    var voices=["click","rattle"] if shape=="shears" else ["reed","hawk"]
    check("individual voice",edit.modal=="voice" and audio_mix.last_call.get("type","") in voices)
    edit.act("voice:cancel")
    await advance_sound(.91)
    report("walk")
    edit.act("locomotion")
    await advance_sound(2.7)
    var contact=audio_mix.workshop.strikes
    report("run")
    edit.act("gaitlab:run")
    await advance_sound(2.93)
    edit.act("gaitlab:cancel")
    await advance_sound(3.619)
    report("finish")
    check("workshop",audio_mix.main_track=="atelier" and audio_mix.workshop.strokes>=1)
    check("bite",audio_mix.workshop.snaps==1)
    check("both gaits",contact>=4 and audio_mix.workshop.strikes>=contact+5)
    save_studio()
    await shutdown_test()
