extends "res://tests/editor.gd"
const Plans=preload("res://simulation/templates.gd")
const Founder=preload("res://simulation/founders.gd")
const Balance=preload("res://simulation/balance.gd")
const Sculpt=preload("res://actors/sculpt.gd")
const Study=preload("res://simulation/footfall.gd")
const World=preload("res://simulation/simulation.gd")
const Joints=preload("res://simulation/appendages.gd")
var checks=0
var faults=0
var tested=0
var improved=0
var best_margin=INF

func check(ok:bool,detail:String):
    checks+=1
    if not ok:
        if faults<12:push_error("Stance "+detail)
        faults+=1

func measure(g:Dictionary,n=16)->Balance:
    var rig=Sculpt.new().rig_only(g,0)
    var metric=Balance.new()
    metric.estimate(rig,n)
    return metric

func examine(g:Dictionary,id:String):
    check(not g.is_empty(),id+" recipe")
    if not g:return
    var rig=Sculpt.new().rig_only(g,0)
    var metric=Balance.new()
    metric.estimate(rig)
    var fine=Balance.new()
    fine.estimate(rig,48)
    check(metric.center.is_finite() and metric.weight>.0 and is_finite(metric.weight),id+" mass estimate")
    check(metric.center.distance_to(fine.center)<.041,id+" sampling "+str(metric.center.distance_to(fine.center)))
    check(metric.feet>=rig.ground_pairs*2,id+" contacts")
    if metric.feet<=2 or metric.margin<.1:
        print("%16s %d feet | %.2f to %.2f | mass %.3f | offset %+.3f | margin %.3f"%[id,metric.feet,metric.back,metric.front,metric.center.z,metric.bias,metric.margin])
    if metric.feet==0:
        check(metric.fit(g)==g,id+" crawler")
        return
    best_margin=minf(metric.margin,best_margin)
    check(metric.margin>.0,id+" inside footprint")
    var ranges=[.54,-.43] if rig.ground_pairs==1 else [.18]
    for reach in ranges:
        var old=g.duplicate(true)
        for pair in rig.legs.size()/2:
            if Joints.kind(old,pair)=="walk":Joints.limb(old,pair).reach=reach
        var a=measure(old)
        var before=old.duplicate(true)
        var result=metric.fit(old)
        var b=measure(result)
        tested+=1
        check(old==before,id+" immutable")
        check(absf(b.bias)<=absf(a.bias)+.0001,id+" improves or preserves")
        if absf(b.bias)<absf(a.bias)*.7:improved+=1
        var original=result.duplicate(true)
        for pair in rig.legs.size()/2:
            if Joints.kind(old,pair)=="walk":Joints.limb(original,pair).reach=Joints.limb(old,pair).reach
        check(original==before,id+" no other changes")
        check(Plans.Design.clean(result)==result,id+" stable reload")

func _ready():
    graphics=DisplayServer.get_name()!="headless"
    if not graphics:
        for id in Plans.profiles()+Wild.book.species+["ridgeback"]:examine(Plans.sculpt(id),id)
        for id in Founder.KIN:examine(Founder.design(id),"hatch-"+id)
        check(improved>tested*.71,"useful fits "+str(improved)+"/"+str(tested))
        print("%d of %d stances improved at least 30%%. Minimum clearance %.1f cm."%[improved,tested,100.*best_margin])
    var p=Founder.design("piper")
    var standard=measure(p)
    check(standard.feet==2 and absf(standard.bias)<.037,"neutral piper")
    check(standard.center.distance_to(measure(Plans.sculpt("piper")).center)<.005,"same body")
    var world=World.new()
    world.player.model=p.duplicate(true)
    world.player.model.joints[0].reach=.46
    world.player.name="Cala"
    e=Editor.new()
    add_child(e)
    e.setup(world.player,1)
    e.s.stopped=true
    await get_tree().process_frame
    e.act("balance")
    e.act("joint:3")
    await capture("stance-before")
    var guide=e.stance_guide
    var cash=e.w.price
    var count=e.w.prior.size()
    var before=e.w.draft.duplicate(true)
    check(guide.shown and guide.active and guide.load_line.margin<.0 and not guide.button.disabled,"off balance")
    e.act("fit_stance")
    await capture("stance-after")
    check(guide.load_line.margin>.23 and absf(guide.load_line.bias)<.031,"fit")
    check(e.w.price==cash and e.w.prior.size()==count+1,"one free edit")
    var aligned=e.w.draft.duplicate(true)
    e.act("undo")
    check(e.w.draft==before,"undo")
    e.act("redo")
    check(e.w.draft==aligned,"redo")
    e.act("page:Paint")
    check(not guide.active and not guide.visible,"exit")
    e.act("balance")
    check(guide.active and guide.visible,"reenter")
    e.act("balance")
    check(not guide.active and not guide.visible,"hide")
    print("Posture ",checks," checks, ",faults," failures")
    get_tree().quit(1 if faults else 0)

