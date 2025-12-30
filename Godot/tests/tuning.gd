extends Node
const World=preload("res://simulation/simulation.gd")
const Mix=preload("res://sound/mixer.gd")
const Climate=preload("res://world/climate.gd")
var w:World
var sky:Climate
var m=Mix.new()
var capture=AudioEffectCapture.new()
var samples=PackedVector2Array()
var long_form=false
func frames(n,editor=false,held=false):
    for i in n:
        m.tick(.05,sky,editor,held)
        if long_form:
            await get_tree().create_timer(.046,true,false,true).timeout
            samples.append_array(capture.get_buffer(capture.get_frames_available()))
func _ready():
    long_form="--capture" in OS.get_cmdline_user_args()
    w=World.new()
    sky=Climate.new()
    add_child(sky)
    sky.setup()
    add_child(m)
    m.attach(w)
    if long_form:
        capture.buffer_length=.63
        AudioServer.add_bus_effect(0,capture)
        await frames(86)
        for j in 10:
            m.event({"event":"sound","id":"step" if j<7 else "splash","pitch":.837+.051*j,"gain":.49,"at":Vector2.INF})
            await frames(5)
        m.effect("call")
        await frames(37)
        w.duet={"phase":"listen"}
        await frames(6)
        for answer in [false,true]:
            for i in [0,1,2,1]:
                m.event({"event":"note","key":i,"reply":answer})
                await frames(11)
            await frames(6)
        w.duet={}
        m.effect("duet")
        await frames(65)
        w.battle=6.
        await frames(41)
        m.effect("growl")
        await frames(22)
        m.effect("bite");m.effect("chomp")
        await frames(21)
        w.battle=0.
        await frames(86,true)
        var wav=AudioStreamWAV.new()
        wav.stereo=true
        wav.mix_rate=AudioServer.get_mix_rate()
        wav.format=AudioStreamWAV.FORMAT_16_BITS
        var encoded=PackedByteArray()
        encoded.resize(samples.size()*4)
        var peak=0.
        for j in samples.size():
            var a=samples[j]
            peak=maxf(peak,maxf(absf(a.x),absf(a.y)))
            encoded.encode_s16(4*j,clampi(roundi(a.x*32767.),-32767,32767))
            encoded.encode_s16(4*j+2,clampi(roundi(a.y*32767.),-32767,32767))
        wav.data=encoded
        wav.save_to_wav(Wild.captures+"score/gameaudio.wav")
        print("Render ",samples.size()," samples, peak ",peak," missed ",capture.get_discarded_frames())
        AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
        assert(peak>.03 and peak<=1.001)
    assert(m.tracks.size()==9 and m.tracks.size()==Mix.TRACKS.size())
    for key in Mix.TRACKS:
        assert(m.tracks.has(key) and m.tracks[key].stream.get_length()>21.)
    w.battle=.0
    w.day=.48
    await frames(120)
    assert(m.main_track=="vale")
    w.battle=2.
    await frames(24)
    assert(m.main_track=="chase")
    w.epic.stage="rumble"
    await frames(18)
    assert(m.main_track=="longwater" and m.volumes.longwater>.97)
    w.epic.stage="calm"
    w.epic.elapsed=2.92
    await frames(2)
    assert(m.main_track=="longwater")
    w.epic.elapsed=3.04
    await frames(26)
    assert(m.main_track=="chase" and m.volumes.longwater<.02)
    w.epic.stage="sleep"
    w.battle=.0
    w.day=.83
    await frames(131)
    assert(m.main_track=="moon")
    await frames(33,true)
    assert(m.main_track=="forge")
    w.day=.47
    w.region="basalt"
    await frames(162)
    assert(m.main_track=="sound")
    m.event({"event":"finish"})
    await frames(41)
    assert(m.main_track=="awakening")
    print("done ",m.played,"  ",m.event_count," cues")
    m.shutdown()
    for j in 17:await get_tree().process_frame
    get_tree().quit()
