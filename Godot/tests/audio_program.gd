extends Node
## Force long, unbroken visits to the workshop and a single environment.
## Time the cadence, hold score positions across menus, and verify that
## the island passages never displace a warning, fanfare or social job.
const Sim=preload("res://simulation/simulation.gd")
const Mix=preload("res://sound/mixer.gd")
const Clock=preload("res://tests/audio_journey.gd").ClockTrack
var w
var m=Mix.new()
var real={}
var errors=0
var checks=0
var age=.0

func check(ok:bool,case_name:String):
    checks+=1
    if ok:return
    errors+=1
    if errors<=10:push_error("Score direction "+case_name)

func run(seconds:float,edit=false,paused=false,rain=.0):
    var blocks=ceili(seconds/.1)
    for j in blocks:
        var dt=seconds/blocks
        for k in m.score_voices:m.score_voices[k].update(dt)
        m.timer+=dt
        age+=dt
        m.score(dt,edit,paused,rain)

func visit(place:String,dark:bool):
    w.ranges.job.clear()
    w.epic.stage="sleep"
    w.epic.active=false
    w.battle=.0
    w.region=place
    w.day=.93 if dark else .44
    m.night=1. if dark else .0
    m.played.clear()
    for key in m.score_voices:
        m.score_voices[key].stop()
        m.position_saved[key]=.0
        m.volumes[key]=.0
    m.attach(w)
    run(7.)

func sculpt():
    for place in ["meadow","coast","ridge"]:
        visit(place,false)
        var field=m.main_track
        var index=m.index
        run(5.,true)
        check(m.main_track=="forge","start with the workshop theme")
        var expected=m.position_saved[field]
        var history=m.played.size()
        var begun=age
        var heard={"forge":begun}
        var least=INF
        for turn in 900:
            run(2.,true)
            check(m.main_track in m.Interludes.STUDIO,"calm arrangements")
            check(m.index==index,"preserve the open-country cue")
            if m.played.size()!=history:
                var cue=m.main_track
                if cue in heard:least=minf(least,age-heard[cue])
                heard[cue]=age
                history=m.played.size()
        print("30 min in ",place," studio ",m.played," shortest repeat %.1fs"%least)
        check(heard.size()>=4,"a varied workshop")
        check(m.played[2 if place!="ridge" else 3]=="atelier","acoustic second theme")
        check(least>280.,"no immediate theme repeats")
        run(4.)
        check(not m.passages.studio and m.main_track==field,"return to the field")
        check(absf(m.score_voices[field].t-expected-4.)<.29,"resume position")
        # Also leave during a calm field arrangement, when both sides of
        # the crossfade may be drawn from the same set of daytime themes.
        run(7.,true)
        for i in 255:
            if m.main_track in m.MELODIES:break
            run(2.,true)
        check(m.main_track in m.MELODIES and m.main_track!=field,"calm intermission")
        expected=m.position_saved[field]
        run(.55)
        check(m.main_track==field and not m.passages.studio,"direct return")
        check(absf(m.score_voices[field].t-expected-.55)<.29,"resume during calm arrangement")

func evening():
    for place in ["ridge","coast","glade","meadow"]:
        visit(place,true)
        run(363.)
        check(m.played.count("moon")==1,"one moon theme")
        check(m.played.size()>=4,"more than a single night arrangement")
        check("hollow" in m.played,"reed nocturne")
        if place=="ridge":check("crag" in m.played,"alpine nocturne")
        else:check("lanterns" in m.played,"night migration")
        print("Night in ",place," ",m.played)

func interruption():
    visit("meadow",false)
    run(11.,false,false,1.)
    check(m.main_track=="veil","storm arrives")
    run(4.)
    w.battle=.2
    run(2.)
    check(m.main_track=="chase","a hunter interrupts")
    w.battle=.0
    run(7.)
    check(m.main_track=="veil","return to storm")
    w.tailwind.active=true
    w.tailwind.age=39.71
    run(2.4)
    check(m.main_track=="homeward" and absf(m.opening-39.71)<.02,"resume in mid-flight")
    hold_performance("homeward")
    w.tailwind.active=false
    w.epic.active=true
    w.epic.stage="rumble"
    run(.65)
    check(m.main_track=="longwater","bellow approaches")
    hold_performance("longwater")
    w.epic.active=false
    w.epic.stage="sleep"
    m.event({"event":"finish"})
    run(8.)
    check(m.main_track=="awakening" and m.opening==8.59,"uninterrupted fanfare")
    run(17.)
    check(m.main_track not in ["homeward","awakening"],"finale resolves")
    visit("glade",true)
    w.ranges.job={"type":"passage","phase":"offer"}
    run(3.)
    check(m.main_track=="crossing","escort at night")

func resume_once():
    visit("coast",false)
    run(17.)
    var first=m.main_track
    run(9.,true)
    var mark=m.position_saved[first]
    check(mark>21.,"stored position at interruption")
    run(.33)
    check(m.main_track==first and absf(m.opening-mark)<.02,"read the stored position")
    var count=m.played.size()
    for j in 86:
        if m.played.size()>count:break
        run(2.)
    check(m.main_track!=first and m.position_saved[first]==.0,"clear the completed song")
    m.choose(first,.417)
    check(m.opening==.0,"no stale resume point")
    run(.35)
    m.choose("chase",.48)
    run(.027)
    m.choose(first,.73)
    check(m.score_voices[first].t<1. and m.score_voices[first].t>.27,"reverse a fade without a seek")

func hold_performance(track:String):
    run(.13,false,true)
    var t=m.score_voices[track].t
    run(153.,false,true)
    check(m.held_scene and m.main_track==track and is_equal_approx(m.score_voices[track].t,t),"held the scene "+track)
    run(.94)
    check(not m.held_scene and absf(m.score_voices[track].t-t-.94)<.115,"restart at the same beat "+track)

func _ready():
    if not Wild.test_run:get_tree().quit(1);return
    w=Sim.new()
    w.started=true
    w.p.level=6
    w.refresh_goals()
    w.refresh_stats()
    add_child(m)
    for k in m.score_voices:
        real[k]=m.score_voices[k]
        m.score_voices[k]=Clock.new(real[k])
    check(m.tracks.size()==9,"complete album")
    check(m.score_voices.size()==15,"complete game score")
    for k in m.Interludes.ADDITIONAL:
        var p=m.score_voices.get(k)
        check(p!=null and p.stream is AudioStreamMP3 and not p.stream.loop,"whole performance "+k)
        check(p!=null and p.stream.get_length()>84.,"full duration "+k)
    sculpt()
    evening()
    interruption()
    resume_once()
    for key in real:m.score_voices[key]=real[key]
    m.shutdown()
    for i in 4:await get_tree().process_frame
    print("Music ",checks," checks, ",errors," failures")
    get_tree().quit(1 if errors else 0)
