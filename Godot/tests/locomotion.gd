extends "res://tests/editor.gd"
const World=preload("res://simulation/simulation.gd")
const Study=preload("res://simulation/footfall.gd")
const Gait=Study.Gait
const Plans=preload("res://simulation/templates.gd")
const Design=preload("res://simulation/designs.gd")
const Cross=preload("res://simulation/inheritance.gd")
const Archive=preload("res://simulation/archive.gd")
const Sculpt=preload("res://actors/sculpt.gd")
var checks=0
var faults=0
func check(ok:bool,message:String):
    checks+=1
    if not ok:
        if faults<12:push_error("Locomotion: "+message)
        faults+=1

func measurements():
    var fixture=Plans.sculpt("stalker")
    var custom=fixture.duplicate(true)
    var data={"step":.81,"rise":1.37,"plant":-.104,"lead":-.157,"drop":.134,"sway":1.16}
    Gait.store(custom,data)
    var cleaned=Design.clean(JSON.parse_string(JSON.stringify(custom)))
    check(cleaned.motion==data and not fixture.has("motion"),"saved stride")
    var odd=Design.clean(custom)
    odd.motion={"step":-.14,"rise":INF,"float":"test","drop":true,"plant":null,"sway":1.,"lead":12.}
    check(Design.clean(odd).motion=={"step":.58,"lead":.236},"sanitize")
    Gait.store(odd,[1,2])
    check(not odd.has("motion"),"legacy")
    Gait.store(odd,{"step":1.,"rise":1.,"lead":.0,"plant":.0,"drop":.0,"sway":1.})
    check(not odd.has("motion"),"natural")
    var joint=Cross.weave(fixture,custom,{"limbs":1.})
    check(joint.get("motion")==data,"transferred motion")
    var reverted=Cross.weave(joint,fixture,{"limbs":1.})
    check(not reverted.has("motion"),"donor uses natural movement")
    var blended=Cross.weave(fixture,custom,{"limbs":.5})
    check(is_equal_approx(blended.get("motion",{}).get("step",-1.),.905),"intermediate timing")
    var modified=World.new()
    modified.player.model=custom
    modified.refresh_stats()
    check(is_equal_approx(modified.stride_scale,Study.Beast.Frame.stride_for(fixture)*modified.scale*.81),"world stride")
    var loaded=Archive.unpack(Archive.pack(modified))
    check(loaded and loaded.player.model.motion==data,"saved game")
    var test_ids=Plans.profiles()+Wild.book.species+["ridgeback"]
    var pairs=0
    var fitted=0
    for id in test_ids:
        var model=Plans.sculpt(id)
        var loadout=Design.clean(model)
        var rig=Sculpt.new().rig_only(loadout,0)
        var scout=Study.new()
        scout.setup(rig)
        var actor=scout.observer(rig)
        var length=rig.length_factor
        var gait=rig.gait
        for value in [0.,.433,1.]:
            scout.measure(actor,value)
            check(scout.peak<.21,id+" native stretch "+str(scout.peak))
            check(scout.total==scout.rows.size(),id+" roster")
            for row in scout.rows:
                check(row.touch.size()==Study.SAMPLES and row.touch.has(1) and row.touch.has(0),id+" stance "+row.label)
                check(row.curve.size()==Study.SAMPLES and row.top>row.floor,id+" lift "+row.label)
                for q in row.curve:check(q.is_finite(),id+" finite")
                if row.pair>2:fitted+=1
        var sample=model.duplicate()
        sample.gait="wade"
        Gait.store(sample,data)
        rig.set_timing(sample)
        scout.measure(actor,1.)
        check(is_equal_approx(scout.longest,Gait.distance(1.,1.)*rig.length_factor),id+" stride length")
        check(rig.gait=="wade" and rig.sway==1.16 and rig.drop==.134,id+" rig timing")
        check(rig.g==model,id+" stored rig input")
        if scout.total>0:pairs+=1
        rig.set_timing(model)
        check(is_equal_approx(length,rig.length_factor) and gait==rig.gait,id+" restore")
        actor.free()
    check(pairs>=30,"terrestrial coverage")
    print("Gait reference set ",test_ids.size()," forms, ",pairs," ground walkers, ",fitted," extra limb samples")

func _ready():
    graphics=DisplayServer.get_name()!="headless"
    if not graphics and not "--studio" in OS.get_cmdline_user_args():measurements()
    var w=World.new()
    e=Editor.new()
    add_child(e)
    e.lineups.stock=w.stock
    e.lineups.discovered=Wild.book.bestiary.keys()
    e.testable=true
    e.setup(w.player,1)
    await get_tree().process_frame
    e.act("group:Limbs")
    await capture("gait-access")
    var before=e.w.draft.duplicate(true)
    var native=e.s.actor.r
    var count=e.w.prior.size()
    var cash=e.w.price
    e.act("locomotion")
    var lab=e.gait_studio
    check(e.modal=="gait","open")
    check(lab.study.total==4,"four measurements")
    check(e.s.actor.r!=native,"independent skeleton")
    lab.scrub(.41,e)
    await capture("gait-natural")
    check(e.s.stopped and not lab.running and is_equal_approx(e.s.actor.phase,.41*TAU),"pose scrub")
    e.act("gaitlab:bones")
    e.act("gaitlab:run")
    e.act("gaitlab:choose_wade")
    lab.settings_ui.plant[0].value=.09
    lab.settings_ui.rise[0].value=1.414
    lab.settings_ui.step[0].value=1.241
    lab.settings_ui.lead[0].value=.13
    lab.settings_ui.sway[0].value=1.12
    lab.settings_ui.drop[0].value=.07
    e.act("gaitlab:back")
    check(is_equal_approx(lab.phase,.41-1./48.),"back step")
    e.act("gaitlab:forward")
    check(is_equal_approx(lab.phase,.41),"forward step")
    await capture("gait-bones")
    check(e.w.draft==before and native.gait==before.gait,"motion only in preview")
    check(lab.draft.motion.size()==6 and lab.draft.gait=="wade","all controls")
    lab.select(2,e)
    check(lab.layer.marked==2 and lab.graph.active==2,"single contact")
    e.act("gaitlab:fit")
    await capture("gait-fitted")
    check(not lab.activity.is_empty(),"fit report")
    e.act("gaitlab:reset")
    check(lab.settings.is_empty() and not lab.draft.has("motion"),"default timing")
    e.act("gaitlab:cancel")
    check(e.w.draft==before and e.w.prior.size()==count,"cancel")
    check(e.s.gait_phase<.0 and e.s.actor.r==native and e.modal=="","restore ordinary animation")
    e.act("locomotion")
    e.act("gaitlab:choose_slink")
    lab.settings_ui.step[0].value=.76
    lab.settings_ui.drop[0].value=.09
    var chosen=lab.draft.duplicate(true)
    e.act("gaitlab:apply")
    check(e.w.draft==chosen and e.w.price==cash and e.w.prior.size()==count+1,"one free gait edit")
    await capture("gait-done")
    e.act("undo")
    check(e.w.draft==before,"undo")
    e.act("redo")
    check(e.w.draft==chosen,"redo")
    var new_leg=Design.ornament("strider",true,0)
    new_leg.plant=true
    e.w.start()
    e.w.draft.form.feet="six"
    e.w.draft.decorations.append(new_leg)
    e.changed()
    e.s.resolve_surface()
    e.act("locomotion")
    check(lab.study.total==8,"all placed legs")
    e.act("gaitlab:next")
    check(lab.graph.first==6,"extra leg page")
    e.act("gaitlab:bones")
    lab.scrub(.22,e)
    await capture("gait-eight")
    e.act("gaitlab:cancel")
    e.w.start()
    e.w.state.model=Plans.sculpt("skerry")
    e.changed()
    e.s.resolve_surface()
    e.act("locomotion")
    check(lab.study.total==0,"serpent")
    e.act("gaitlab:choose_pace")
    await capture("gait-snake")
    e.act("gaitlab:cancel")
    print("Locomotion ",checks," checks, ",faults," failures")
    get_tree().quit(1 if faults else 0)
