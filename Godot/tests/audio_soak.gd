extends Node
## Stress test for headless and uncapped builds. Alternate calls between
## the two ears, replace them with a new phrase and cut between menu and
## district sounds while the driver is still rendering previous buffers.
## Use --capture to measure peak and duration through the final bus.
const Mix=preload("res://sound/mixer.gd")
const World=preload("res://simulation/simulation.gd")
const Climate=preload("res://world/climate.gd")
const Founders=preload("res://simulation/founders.gd")
const Calls=preload("res://sound/call.gd")
var m=Mix.new()
var camera=Camera3D.new()
var sky=Climate.new()
var w:World
var partner={}
var rendered=0
var elapsed=.0
var phase=0
var target=300
var capture=AudioEffectCapture.new()
var sink=-1
var samples=0
var peak=.0
var failures=0
var paused=false
var fast=false
var edit=false

func open():
    capture.buffer_length=1.361
    sink=AudioServer.get_bus_effect_count(0)
    AudioServer.add_bus_effect(0,capture)

func measure():
    if sink==-1:return
    var n=capture.get_frames_available()
    if n<1:return
    var buf=capture.get_buffer(n)
    samples+=buf.size()
    for frame in buf:peak=maxf(peak,maxf(absf(frame.x),absf(frame.y)))

func phrase(index:int):
    var key=index%3
    var r=index>=3
    var note=Calls.phrase(w,w.duet,key,r,.53)
    m.event({"event":"note","key":key,"reply":r,"seconds":.53,"voice":note,"in_time":r and key!=0})

func cycle():
    var beat=phase%15
    if beat==0:
        partner.pos=w.player.pos+Vector2(1.67 if phase%30<15 else -1.67,.173)
        partner.mode="bond"
        w.start_song(partner,"Suncrest",3,1)
        w.duet.heard=w.duet.notes.size()
        edit=false
        m.effect("reveal")
    elif beat in [1,2,3]:phrase(beat-1)
    elif beat==4:m.effect("turn")
    elif beat in [5,6,7]:phrase(beat-2)
    elif beat==8:
        w.leave_song()
        partner.mode="idle"
        w.sound("duet")
        w.sound("friendly",1.,.681,partner.pos)
        for e in w.events:
            if e.event=="sound":m.event(e)
        w.events.clear()
    elif beat==9:m.vocal(Calls.animal(w,partner),.39,partner.pos,partner.y+1.1)
    elif beat==10:paused=true;m.effect("focus")
    elif beat==11:paused=false;m.effect("tap")
    elif beat==12:edit=true;m.effect("attach")
    elif beat==13:m.vocal(Calls.character(w.player.model))
    else:m.effect("back")
    phase+=1
    if phase%60==0:print("Transition ",phase," voices ",m.event_count," time %.2f fps %.2f"%[elapsed,rendered/maxf(.001,elapsed)])

func _ready():
    add_child(sky)
    sky.setup()
    add_child(camera)
    camera.current=true
    w=World.new()
    w.started=true
    w.player.model=Founders.design("stalker")
    w.refresh_stats()
    for a in w.animals:
        if a.kind=="mippit" and a.role not in ["young","raider","giant"]:
            partner=a
            break
    w.settle(partner.pos+Vector2(2.,1.))
    camera.global_position=Wild.point(w.player.pos+Vector2(.0,3.2),2.134)
    camera.look_at(Wild.point(w.player.pos,.978))
    add_child(m)
    m.attach(w)
    var args=OS.get_cmdline_user_args()
    fast="--fast" in args
    if "--capture" in args:open()
    for a in args:
        if a.begins_with("--steps="):target=int(a.trim_prefix("--steps="))
    var interval=.067 if fast else .27
    var last=Time.get_ticks_usec()
    print("Running ",target," transitions at ",interval," with capture ",sink>=0)
    while phase<target:
        await get_tree().process_frame
        var now=Time.get_ticks_usec()
        var dt=(now-last)*.000001
        last=now
        elapsed+=dt
        if elapsed>phase*interval:cycle()
        w.clock+=dt
        m.tick(clampf(dt,.0001,.033),sky,edit,paused)
        measure()
        rendered+=1
    if sink>=0:
        AudioServer.remove_bus_effect(0,sink)
        if capture.get_discarded_frames()>0 or peak>.954 or peak<.03:failures+=1
        print("Stereo ",samples," frames peak ",peak," drops ",capture.get_discarded_frames())
    print("Playback ",m.event_count," voices ",rendered," visual frames ",phase," transitions ",failures," failures")
    m.shutdown()
    for i in 5:await get_tree().process_frame
    get_tree().quit(1 if failures else 0)

