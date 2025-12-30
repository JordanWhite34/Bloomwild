extends "res://tests/editor.gd"
const Tool=preload("res://simulation/remodel.gd")
const Designs=preload("res://simulation/designs.gd")
const Frame=preload("res://actors/physique.gd")
const Gait=preload("res://actors/stride.gd")
const Sculpt=preload("res://actors/sculpt.gd")
const Colossus=preload("res://actors/colossus.gd")
const Job=preload("res://ui/body_job.gd")
var checks=0
var failures=0
func check(good:bool,what:String):
    checks+=1
    if not good:
        failures+=1
        push_error("Reshape "+what)

func same_value(a,b)->bool:
    if a is Dictionary:
        if not b is Dictionary or b.size()!=a.size():return false
        for k in a:
            if not b.has(k) or not same_value(a[k],b[k]):return false
        return true
    if a is Array:
        if not b is Array or a.size()!=b.size():return false
        for i in a.size():
            if not same_value(a[i],b[i]):return false
        return true
    if a is float or a is int:
        return (b is int or b is float) and absf(float(a)-float(b))<.0000001
    return a==b

func apply(g:Dictionary,zone:String,u:float,mode:String,fit=""):
    var rig=Frame.new(g)
    var at=rig.point_on(zone,u,-1.04) if zone!="eyes" else rig.eyes
    var t=Tool.new()
    var changed=g.duplicate(true)
    t.grab(changed,{"zone":zone,"angle":-1.04,"u":u,"pose":at,"rest":at,"fitting":fit},rig,mode,.26)
    var delta=Vector3(-.112,.121,.166)
    t.move(changed,delta,.184)
    check(t.changes.size()>0,"active control "+t.kind+" "+mode)
    var clean=Designs.clean(changed)
    var shape=Frame.new(clean)
    check(shape.head.is_finite() and (not shape.legs or shape.legs[0].foot.is_finite()),"joint finite")
    check(not t.translation.is_zero_approx() or not t.stretch.is_zero_approx() or not clean.recursive_equal(g,32) or mode=="grow" or zone=="eyes","touch produces change "+t.kind+" "+mode)
    var before=changed.duplicate(true)
    for i in 3:
        var alpha=(i+1.)/3.
        t.move(changed,delta*alpha,.184*alpha)
    check(before.recursive_equal(changed,32),"input rate "+t.kind+" "+mode)
    var saved=Designs.clean(JSON.parse_string(JSON.stringify(clean)))
    check(same_value(saved,clean),"stable blueprint "+t.kind)
    check(Designs.Parts.loadout(clean,Wild.book.slots)==Designs.Parts.loadout(g,Wild.book.slots),"unchanged cost")
    t.move(changed,Vector3.ZERO,.0)
    check(changed.recursive_equal(g,32),"return to start "+t.kind+" "+mode)

func verify_shapes():
    for g in [Wild.book.base,Colossus.genome(),Wild.book.bestiary.warden.look,Wild.book.bestiary.zephyr.look]:
        var spec=Designs.clean(g)
        for mode in ["move","grow"]:
            for u in [.02,.285,.517,.791,.973]:apply(spec,"body",u,mode)
            for target in ["head","neck","tail","eyes","foot1"]:apply(spec,target,.32,mode)
            for fit in Tool.FITTINGS:apply(spec,"head",.64,mode,fit)
            for limb in range(6 if g.form.feet=="six" else 4):
                for u in [.15,.345,.678,.935]:apply(spec,"leg"+str(limb),u,mode)
    var hammer=Designs.clean(Wild.book.base)
    hammer.reachHead=.92
    hammer.liftHead=.884
    var one=Frame.new(Designs.clean(hammer))
    var two=Frame.new(Wild.book.base)
    check(one.head.z>two.head.z+.45 and one.head.y>two.head.y+.624,"physical head travel")
    var job=Job.new()
    for j in 4:
        var g=Designs.clean(Wild.book.bestiary.brist.look)
        g.liftHead=.17*j
        job.latest(g,1 if j==3 else 2)
        g.liftHead=-.31
    var result=job.take(true)
    check(result and is_equal_approx(result.rig.g.liftHead,.51),"worker reserved a private copy")
    check(job.late==1 and job.published==4 and not job.busy(),"newest pointer sample takes precedence")
    check(result and not result.has("arrays") and result.mesh.get_surface_count()==1,"ready for display")
    print("Analytical shapes ",checks," checks, ",failures," failures")

func specific(s,zone:String,u:float,angle:float)->Vector2:
    var r=s.actor.r
    return s.rig_point(r.point_on(zone,u,angle),r.binding(zone,u))

func _ready():
    graphics=DisplayServer.get_name()!="headless"
    if not graphics:verify_shapes()
    e=Editor.new()
    add_child(e)
    var starter=Wild.book.base.duplicate(true)
    e.setup({"name":"Sorrel","model":starter,"dna":65,"owned":Wild.book.defaultParts},5)
    var s=e.s
    s.stopped=true
    e.act("group:Reshape")
    s.stopped=true
    await capture("pull")
    check(s.pulling and not s.handles and not s.modeling,"mode")
    var r=s.actor.r
    var start=r.head
    var at=specific(s,"head",.249,-1.93)
    var spot=s.direct.locate(s,at)
    print("Target at ",at," hit ",spot.get("zone","n/a")," u ",spot.get("u",-1.)," surface ",spot.get("fitting","n/a"))
    for uv in [Vector2(.114,-2.1),Vector2(.266,-1.991),Vector2(.24,-1.47),Vector2(.168,-1.8),Vector2(.151,-1.6)]:
        if spot and spot.zone=="head" and spot.u<.48 and spot.fitting in ["","brows","cheeks"]:break
        at=specific(s,"head",uv.x,uv.y)
        spot=s.direct.locate(s,at)
    s.begin(at,MOUSE_BUTTON_LEFT,false,false)
    print("Dragging ",s.dragging," kind ",s.direct.driver.kind," at ",at)
    check(s.dragging=="pull" and s.direct.driver.kind in ["skull","neck"],"head grab")
    s.move(at+Vector2(28,-14))
    s.move(at+Vector2(56,-38))
    if graphics:await capture("pull-grip")
    s.finish()
    check(s.direct.waiting and not s.pending,"non-blocking final sculpt")
    s.direct.flush(s)
    check(e.w.draft.liftHead>.032 and e.w.draft.reachHead>.063,"head raised and moved")
    check(s.actor.r.head.y>start.y+.04 and s.actor.r.head.z>start.z+.082 and s.actor.sculpt.lod==0,"full detail result")
    check(e.w.prior.size()==1 and not s.direct.waiting,"one undo command")
    await capture("pull-neck")
    var outcome=s.actor.body.mesh.surface_get_arrays(0)
    var compared=Sculpt.new().run(Designs.clean(e.w.draft)).mesh.surface_get_arrays(0)
    check(outcome[0]==compared[0],"production vertices match")
    check(outcome[1]==compared[1],"production normals match")
    var saved=e.w.draft.duplicate(true)
    e.act("undo")
    check(e.w.draft.recursive_equal(e.w.original.model,32),"undo")
    e.act("redo")
    check(e.w.draft.recursive_equal(saved,32),"redo")
    s.generate()
    s._process(.016)
    e.act("pull:grow")
    var body=specific(s,"body",.492,-1.49)
    s.begin(body,MOUSE_BUTTON_LEFT,false,false)
    print("Ribs ",s.direct.driver.title)
    s.move(body+Vector2(2,-67))
    if graphics:await capture("pull-torso")
    s.finish()
    s.direct.flush(s)
    check(e.w.draft.spine[2].width>saved.spine[2].width and e.w.draft.spine[2].ribHeight>saved.spine[2].ribHeight,"paired depth and breadth")
    check(e.w.draft.spine[1].width>saved.spine[1].width,"continuous falloff")
    e.act("pull:move")
    s._process(.02)
    var eye=s.actor.r.orbits[0]
    at=s.mapped(s.actor.pose[eye.bone]*eye.pupil)
    s.begin(at,MOUSE_BUTTON_LEFT,false,false)
    check(s.direct.driver.kind=="eye","pupil picking")
    s.move(at+Vector2(-8,-14))
    s.finish()
    check(e.w.draft.browSpace>saved.browSpace,"eye placement")
    e.act("undo")
    check(not s.direct.waiting and not s.direct.job.busy(),"undo during final details")
    e.act("group:Frame")
    check(not s.pulling and not s.modeling,"leave")
    print("Direct modelling ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)

