extends "res://tests/editor.gd"
const Trace=preload("res://simulation/ancestry.gd")
const Plans=Trace.Plans
const Design=Trace.Design
const Growth=preload("res://actors/growth.gd")
const Beast=preload("res://actors/beast.gd")
const Frame=preload("res://actors/physique.gd")
const World=preload("res://simulation/simulation.gd")
var checks=0
var fails=0
var young_models=0

func check(flag,tag):
    checks+=1
    if not flag:
        fails+=1
        if fails<16:push_error(str(tag))

func samples():
    # All animals contain working editable measurements at every step.
    var known=Wild.book.bestiary.keys()
    known.append("ridgeback")
    var animal=Beast.new(false)
    add_child(animal)
    for id in known+Plans.profiles():
        var g=Plans.sculpt(id)
        var before=g.duplicate(true)
        var stages=Trace.stages(id,g,known)
        check(stages.size()>=3,id+" layers")
        check(stages[-1].model==g,id+" finish")
        if id in Trace.Regional.PROFILES:
            check(stages.size()>4,id+" regional")
            var p=Trace.Regional.PROFILES[id]
            check(stages[p.inherit.size()].model==Trace.Regional.inherited(id),id+" weave")
            check(stages[-1].name==p.name,id+" title")
            var hidden=Trace.stages(id,g,[id])
            var private_stock=p.stock not in Plans.profiles()
            check(hidden.size()==stages.size()-int(private_stock) and hidden[-1].model==g,id+" undiscovered parent withheld")
            if private_stock:
                check(hidden[0].model==stages[1].model and hidden[0].model!=stages[0].model,id+" first cross")
        for record in stages:
            var sample=record.model
            check(sample==Design.clean(sample),id+" stable "+record.name)
            check(not is_same(sample,g),id+" no template alias")
            var f=Frame.new(sample)
            check(f.core.is_finite() and f.head.is_finite() and f.tail[3].is_finite(),id+" valid frame")
        check(g==before,id+" unmodified")
        var rig=Beast.Sculpt.new().rig_only(g,1)
        animal.r=rig
        animal.g=g
        animal.browser.fit(rig)
        for i in range(animal.pose.size(),Wild.BONE_NAMES.size()+rig.joint_count):animal.pose.append(Transform3D.IDENTITY)
        var adult_reference=[]
        for size_ in [1.,.327,.391,.559,.789,1.]:
            animal.juvenile=Growth.immaturity(size_)
            animal.relax()
            animal.walking=.724
            animal.phase=1.413
            animal.animate(2.171)
            var joints=true
            var anchors=true
            for i in Wild.BONE_NAMES.size()+rig.joint_count:
                if not animal.pose[i].is_finite():joints=false
            check(joints,id+" skeleton")
            var eye=rig.orbits
            for iris in eye:
                var at=animal.pose[iris.bone]*iris.center
                var margin=at.distance_to(animal.pose[Beast.HEAD]*iris.center)
                if margin>.027:anchors=false
            check(anchors,id+" sockets")
            if not rig.caudal.stub:
                for j in 2:
                    var a=[Beast.TAIL,Beast.MID,Beast.TIP]
                    var hinge=rig.tail[j+1]
                    check((animal.pose[a[j]]*hinge).distance_to(animal.pose[a[j+1]]*hinge)<.000011,id+" caudal hinge")
            if size_==1.:
                if adult_reference:
                    for i in Wild.BONE_NAMES.size():check(adult_reference[i].is_equal_approx(animal.pose[i]),id+" return to adult bone "+str(i))
                else:adult_reference=animal.pose.duplicate()
            if size_<.5:
                var cranium=Growth.cranium(rig,animal.juvenile)
                check(cranium.x>1. and cranium.y>cranium.z and cranium.x<1.32,id+" calf proportions")
                young_models+=1
        check(g==before,id+" non-destructive")
    animal.queue_free()

func _ready():
    graphics=DisplayServer.get_name()!="headless"
    if not graphics:samples()
    var w=World.new()
    e=Editor.new()
    add_child(e)
    e.lineups.stock=w.stock
    e.lineups.discovered=Wild.book.bestiary.keys()
    e.testable=true
    e.setup(w.player,1)
    await get_tree().process_frame
    var original=e.w.draft.duplicate(true)
    var initial=e.w.state.duplicate(true)
    var old_angle=e.s.yaw
    var old_tech=e.w.dna
    e.act("origins")
    var lab=e.lineage_view
    check(e.modal=="lineage" and not e.fixed.visible,"open")
    check(lab.chosen().model==original,"real draft")
    e.act("lineage:young_1")
    e.act("lineage:cam_Side")
    e.act("lineage:bones")
    e.act("lineage:pose_Walk")
    await capture("lineage-growth")
    check(e.s.actor.juvenile>.57 and e.s.actor.scale==Vector3.ONE,"follow size")
    e.act("lineage:size")
    check(is_equal_approx(e.s.actor.scale.x,Growth.YEARLING),"locked camera")
    e.act("lineage:grow")
    for i in 79:lab.step(e,.095)
    check(e.s.actor.juvenile==.0 and not lab.running and e.s.actor.scale==Vector3.ONE,"grows to adult")
    e.act("lineage:young_0")
    e.act("lineage:bones")
    e.act("lineage:size")
    e.act("lineage:cam_Whole")
    e.act("lineage:pose_Call")
    await capture("lineage-young")
    e.act("lineage:step_1")
    e.layout()
    await get_tree().process_frame
    check(e.s.actor.juvenile>.95 and e.modal=="lineage","resize")
    e.act("lineage:leave")
    check(e.w.state==initial and not e.w.is_dirty and e.w.prior.is_empty(),"cancel leaves no step")
    check(e.s.yaw==old_angle and e.s.actor.juvenile==.0 and e.s.actor.scale==Vector3.ONE,"angle restored")
    e.act("browse_forms")
    e.act("forms:wild")
    for i in 4:
        if "tallow" in e.lineups.keys().slice(e.lineups.page*e.lineups.capacity,(e.lineups.page+1)*e.lineups.capacity):break
        e.act("forms:right")
    e.act("forms:tallow")
    e.act("forms:origins")
    check(lab.steps.size()>=5 and lab.token=="tallow","regional plan")
    e.act("lineage:pose_Walk")
    await capture("lineage-tallow")
    e.act("lineage:step_2")
    e.act("lineage:bones")
    e.act("lineage:pause")
    e.act("lineage:cam_Side")
    e.s.clock=.65
    e.s.dirty=true
    await capture("lineage-bones")
    e.act("lineage:leave")
    check(e.modal=="frames" and e.lineups.selected=="tallow","return to gallery")
    e.act("forms:origins")
    e.act("lineage:step_3")
    var adopted=lab.chosen().model.duplicate(true)
    var expected=Plans.cost(adopted,e.w)
    e.act("lineage:keep")
    check(not e.modal and e.w.prior.size()==1 and e.w.draft==adopted,"branch one step")
    check(e.w.dna==old_tech and e.w.price==expected[0],"regular budget")
    e.act("undo")
    check(e.w.state==initial,"single undo")
    e.act("redo")
    for i in 9:
        e.w.start()
        e.w.adjust("sensorCurl",-.57+i*.118)
        e.w.commit()
    e.changed()
    var quantity=e.w.prior.size()
    var version=e.w.draft.duplicate(true)
    e.act("origins")
    e.act("lineage:history")
    check(lab.history.size()>=9,"history length")
    e.act("lineage:prior")
    e.act("lineage:prior")
    var older=lab.chosen().model.duplicate(true)
    e.act("lineage:keep")
    check(e.w.draft==older and older!=version and e.w.prior.size()==quantity+1,"fork history")
    e.act("undo")
    check(e.w.draft==version,"preserve newest")
    e.s.resolve_surface()
    print("Lineage ",checks," checks, ",young_models," immature poses, ",fails," failures")
    get_tree().quit(1 if fails else 0)
