extends Node
const Sim=preload("res://simulation/simulation.gd")
const Archive=preload("res://simulation/archive.gd")
var passed=0
var errors=0

func check(ok:bool,phrase:String):
    if ok:passed+=1
    else:
        errors+=1
        push_error("Rhythm   "+phrase)

func session(w:Sim,n:int,rounds=1)->Dictionary:
    w.started=true
    w.events.clear()
    w.start_song({},"Echo Grove",n,rounds)
    return w.duet

func listen(w:Sim,d:Dictionary,dt:float):
    for j in int(10./dt):
        if d.phase!="listen":break
        w.update(dt)
    check(d.phase=="echo","other voice completes")

func verify_turn(w:Sim,d:Dictionary):
    var replies=w.events.filter(func(e):return e.event=="note" and e.reply)
    var partner=w.events.filter(func(e):return e.event=="note" and not e.reply)
    check(replies.size()==d.accents.size(),"reply sounds")
    check(partner.size()==d.notes.size(),"every lead note")
    for i in mini(d.accents.size(),replies.size()):
        check(replies[i].in_time==d.accents[i],"sound timing")
        check(is_equal_approx(replies[i].seconds,partner[i].seconds),"same duration")
        check(replies[i].key==d.notes[i],"note identity")

func anticipate(w:Sim):
    for hz in [15,24,30,48,60,90,120,144]:
        var dt=1./hz
        for selected in ["Story","Normal","Wild"]:
            Wild.settings.difficulty=selected
            var d=session(w,4)
            for i in 12*hz:
                w.update(dt)
                if d.heard==d.notes.size() and d.timer<=.134:break
                w.answer(d.notes[0])
                check(d.reply==0 and d.pending<0 and not d.mistakes,"no automatic reply")
            w.answer(-1)
            w.answer(3)
            w.answer((d.notes[0]+1)%3)
            check(d.reply==0 and d.pending<0 and not d.mistakes,"early mistake ignored")
            w.answer(d.notes[0])
            w.answer(d.notes[0])
            check(d.reply==0 and d.pending==d.notes[0],"queued once")
            listen(w,d,dt)
            check(d.reply==1 and d.pending==-1 and not d.mistakes,"consumed once")
            check(d.last_note>=0. and not d.in_sync,"never time the first note")
            for i in range(1,d.notes.size()):
                for frame in roundi(d.interval/dt):w.update(dt)
                w.answer(d.notes[i])
                check(d.in_sync and d.phase!="oops","real-time match")
            check(d.phase=="cheer" and d.earned,"unlocked")
            verify_turn(w,d)
            w.leave_song()
            check(not w.p.cadences and not w.p.songs,"abort is safe")

func free_timing(w:Sim):
    Wild.settings.difficulty="Normal"
    for offset in [-.40,-.12,-.046,.0,.084,.115,.471,3.24]:
        var d=session(w,3)
        listen(w,d,.021)
        w.update(7.3)
        w.answer(d.notes[0])
        var all_match=true
        for i in [1,2]:
            var ok=absf(offset)<=Sim.rhythm_window(d.interval)
            if not ok:all_match=false
            w.update(d.interval+offset)
            w.answer(d.notes[i])
            check(d.in_sync==ok,"onset interval window")
        check(d.earned==all_match and d.phase=="cheer","untimed success")
        verify_turn(w,d)
        w.leave_song()
    var d=session(w,3,2)
    w.update(1.)
    w.replay()
    check(d.pending==-1 and d.reply==0 and d.heard==0 and d.timer>0.,"restart")
    listen(w,d,.025)
    w.answer(d.notes[0])
    w.update(d.interval)
    w.answer((d.notes[1]+1)%3)
    check(d.phase=="oops" and not d.in_sync and d.last_note<0.,"no free timing after mistake")
    w.update(1.)
    w.replay()
    check(not d.accents and d.last_note<0. and not d.in_sync and d.mistakes==1,"fresh rhythm on retry")
    listen(w,d,.025)
    for i in d.notes.size():
        if i:w.update(d.interval)
        w.answer(d.notes[i])
    check(d.earned,"clean second try")
    w.update(1.)
    check(d.round==2 and d.earned and not d.accents and d.last_note<0.,"new phrase")
    listen(w,d,.025)
    for n in d.notes:w.answer(n)
    check(d.phase=="cheer" and d.earned,"tempo optional in next phrase")
    w.leave_song()

func reward(w:Sim):
    var bank=w.player.dna
    for visit in 4:
        var d=session(w,4)
        listen(w,d,.033)
        for i in 4:
            if i and visit>0:w.update(d.interval)
            w.answer(d.notes[i])
        w.update(.94)
        check(w.duet.is_empty() and w.p.songs==visit+1,"full duet")
        check(w.p.cadences.size()==mini(visit,1),"one record")
        check(w.player.dna==bank+mini(visit,1)*Sim.CADENCE_REWARD,"no farming")
    var state=JSON.parse_string(JSON.stringify(Archive.pack(w)))
    state.progress.cadences=["grove","grove","unknown","_","herd77",null,true,33]
    var copy=Archive.unpack(state)
    check(copy!=null and copy.p.cadences==["grove"],"saved and sanitised")
    state.progress.erase("cadences")
    var old=Archive.unpack(state)
    check(old!=null and not old.p.cadences and old.p.songs==4,"older lineage")

func _ready():
    var w=Sim.new()
    anticipate(w)
    free_timing(w)
    reward(w)
    print("Rhythm ",passed+errors," checks, ",errors," failures")
    get_tree().quit(1 if errors else 0)

