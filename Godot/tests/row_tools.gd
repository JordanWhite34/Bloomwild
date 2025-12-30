extends "res://tests/joints.gd"
const Species=preload("res://simulation/founders.gd")
var checks=0
var failures=0

func mark(pass_:bool,where:String):
    checks+=1
    if not pass_:
        failures+=1
        if failures<10:push_error("Row controls · "+where)

func key(code):
    var press=InputEventKey.new()
    press.keycode=code
    press.pressed=true
    get_viewport().push_input(press,true)
    press.pressed=false
    get_viewport().push_input(press,true)

func body(station:float,angle:float)->Vector2:
    var s=e.s
    var r=s.actor.r
    return s.rig_point(r.point_on("body",station,angle),r.binding("body",station,angle))

func ready_frame(tag:String):
    e.s.resolve_surface()
    await capture("row-"+tag)

func _ready():
    graphics=DisplayServer.get_name()!="headless"
    e=Editor.new()
    add_child(e)
    var starter=Species.design("stalker")
    starter.decorations=[]
    e.setup({"name":"Kestrel","model":starter,"dna":52,"owned":Wild.book.defaultParts},4,"Details")
    var s=e.s
    s.stopped=true
    s.show_angle("Whole")
    e.mirror=true
    e.place_detail("horns",{"zone":"body","u":.834,"angle":-1.164,"tilt":-.484,"roll":-.19,"size":.885})
    await ready_frame("select")
    var tool=e.rows
    var row=tool.plan
    var original=e.w.draft.duplicate(true)
    var initial=e.w.price
    var histories=e.w.prior.size()
    var camera=Vector3(s.yaw,s.pitch,s.zoom)
    e.act("repeat_part")
    mark(e.modal=="row" and not e.fixed.visible and s.visible,"open")
    if e.modal!="row":
        get_tree().quit(1)
        return
    await ready_frame("crest")
    mark(row.ready() and row.amount==5 and row.chain.size()==5,"first row")
    mark(e.w.draft==original and s.actor.g==row.draft,"preview only")
    var first=row.draft.duplicate(true)
    e.act("row:Spine")
    await ready_frame("spine")
    mark(row.ready() and row.end_zone=="tail" and row.amount==9,"spine extends across the back")
    mark("Tail" in tool.origin.text and row.draft.decorations.back().zone=="tail","target named")
    mark(row.draft==s.actor.g and e.w.draft==original,"spine preview only")
    e.act("row:Fan")
    tool.sliders.count.value=6.
    tool.sliders.size.value=.52
    tool.sliders.lean.value=42.
    await ready_frame("fan")
    mark(row.style=="Fan" and row.ready() and row.amount==6,"sliders")
    mark(e.w.price==initial and row.draft!=first and row.draft==s.actor.g,"cost")
    mark(tool.start_handle.is_finite() and tool.end_handle.is_finite(),"anchors "+str(tool.end_handle))
    if tool.end_handle.is_finite():
        var old=row.tip
        await drag(tool.end_handle,body(.264,-.979))
        await ready_frame("drag")
        mark(row.tip.distance_to(old)>.029 and absf(row.tip.x-.264)<.055 and row.style=="","drag end "+str(row.tip))
        if tool.start_handle.is_finite():
            var from=row.base
            await drag(tool.start_handle,body(.715,-.766))
            await ready_frame("adjusted")
            mark(row.base.distance_to(from)>.017 and not row.fixed,"drag start")
    e.act("row:mirror")
    e.act("row:Ring")
    e.act("row:pose_Run")
    await ready_frame("ring")
    mark(not row.mirrored and row.amount==7 and s.action=="Run" and not s.stopped,"band")
    key(KEY_SPACE)
    mark(s.stopped,"pause")
    key(KEY_H)
    mark(not tool.guide,"remove guide")
    key(KEY_TAB)
    await ready_frame("before")
    mark(s.actor.g==original and tool.accept.disabled,"compare before")
    key(KEY_ENTER)
    mark(e.modal=="row" and e.w.draft==original,"before is protected")
    key(KEY_TAB)
    await ready_frame("after")
    mark(s.actor.g==row.draft and not tool.accept.disabled,"compare after")
    e.act("row:light")
    key(KEY_ESCAPE)
    await ready_frame("cancel")
    mark(e.modal=="" and e.fixed.visible and e.w.draft==original and e.w.prior.size()==histories and s.actor.g==original,"cancel")
    mark(camera.distance_to(Vector3(s.yaw,s.pitch,s.zoom))<.002 and s.stopped,"camera restored")
    e.act("repeat_part")
    e.act("row:Fan")
    e.act("row:reset")
    await ready_frame("again")
    mark(row.draft==first,"reset")
    tool.sliders.count.value=7.
    tool.sliders.size.value=.374
    tool.sliders.length.value=.168
    tool.sliders.sweep.value=19.
    var planned=row.draft.duplicate(true)
    key(KEY_ENTER)
    await ready_frame("applied")
    mark(e.modal=="" and s.actor.g==planned and e.w.draft==planned,"keep while refining")
    mark(e.w.price==initial and e.w.prior.size()==histories+1,"one purchase")
    mark(e.w.picked==0 and e.w.ornaments.size()==7 and e.handles and not s.row_tool,"editable parts")
    e.act("undo")
    mark(e.w.draft==original,"undo")
    e.act("redo")
    mark(e.w.draft==planned,"redo")
    e.act("picked:5")
    e.act("remove")
    mark(e.w.ornaments.size()==6 and e.w.price==initial,"remove single part")
    e.act("undo")
    e.act("picked:2")
    e.act("repeat_part")
    var prior=e.w.draft.duplicate(true)
    tool.sliders.count.value=11.
    e.act("row:pose_Swim")
    e.act("cancel_modal")
    await ready_frame("discard")
    mark(s.actor.g==prior and e.w.draft==planned and e.w.draft==prior,"cancel before mesh arrives")
    e.act("remove")
    e.act("remove")
    mark(e.w.ornaments.size()==5,"studio active")
    print("Row controls ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)

