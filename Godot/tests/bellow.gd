extends "res://tests/editor.gd"
const Voice=preload("res://actors/larynx.gd")
const Usual=preload("res://sound/call.gd")
const Template=preload("res://simulation/templates.gd")
const Capture=preload("res://actors/portable_rig.gd")
const Design=preload("res://simulation/designs.gd")
var faults=0
var checks=0
var heard={}
func check(result:bool,label:String):
    checks+=1
    if not result:
        if faults<14:push_error("Bellow "+label)
        faults+=1

func audition(profile:String):
    e.act("dewlap:"+profile)
    var row=Voice.PROFILES[profile]
    var d=e.w.draft
    for j in 3:check(is_equal_approx(d[Voice.KEYS[j]],row[j]),profile+" shape")
    check(e.s.focus=="Throat" and e.s.action=="Call",profile+" frame")
    var spec=Usual.character(d)
    check(is_equal_approx(heard.get("pitch",.0),spec.pitch),profile+" pitch")
    e.s.stopped=true
    e.s.clock=.42
    e.s.dirty=true
    await capture("gular-"+profile.to_lower())
    if e.s.editing:e.s.resolve_surface()
    check(e.s.actor.g.airSac==d.airSac,profile+" updated skin")
    var a=e.s.actor
    var rig=a.r
    var gltf=Capture.new()
    check(gltf.trace({"rig":rig}),profile+" generate")
    for k in [70,71,72]:
        check(gltf.keys.has(k),profile+" exported joint "+str(k))
        check(gltf.table[k].parent==(31 if k==70 else 1),profile+" parent")
    check(gltf.peak<.0035,profile+" transform error "+str(gltf.peak))

func slider(key:String,end:float):
    var row=e.arrows[key]
    var control:HSlider=row[0]
    control.drag_started.emit()
    check(e.s.inspect_voice,key+" call preview active")
    control.value=end
    check(absf(e.w.draft[key]-end)<.009,key+" write")
    control.drag_ended.emit(true)
    check(not e.s.inspect_voice,key+" release")
    await get_tree().process_frame

func _ready():
    if not Wild.test_run:get_tree().quit(1);return
    graphics=DisplayServer.get_name()!="headless"
    e=Editor.new()
    add_child(e)
    e.setup({"model":Wild.book.base,"name":"Veyr","owned":Wild.book.defaultParts,"dna":31},1)
    e.hear.connect(func(sound):heard=sound)
    await get_tree().process_frame
    var old=e.w.draft.duplicate(true)
    e.act("group:Jaws")
    await get_tree().process_frame
    check(e.arrows.has("airSac") and e.arrows.has("dewlap") and e.arrows.has("gularColor"),"throat controls")
    e.bar.scroll_vertical=1100
    await get_tree().process_frame
    for name in ["Tight","Ruff","Bellow","Fan"]:
        await audition(name)
    e.act("undo")
    check(e.w.draft.airSac==Voice.PROFILES.Bellow[1],"undo preset")
    e.act("redo")
    check(e.w.draft.airSac==Voice.PROFILES.Fan[1],"redo preset")
    await slider("airSac",.62)
    await slider("dewlap",.26)
    await slider("gularColor",.84)
    e.act("throat_view")
    check(e.s.action=="Call" and e.s.focus=="Throat","call preview")
    e.act("group:Face")
    await get_tree().process_frame
    check(e.arrows.has("nostrilFlare"),"nostril control")
    e.bar.scroll_vertical=380
    await slider("nostrilFlare",1.)
    e.s.show_angle("Head")
    e.s.stopped=true
    e.s.dirty=true
    await capture("nares")
    e.act("nose:none")
    check(not e.arrows.has("nostrilFlare"),"non-breathing profile")
    e.act("undo")
    check(e.arrows.has("nostrilFlare"),"restore flare")
    var draft=Design.clean(e.w.draft)
    check(draft.nostrilFlare==1. and is_equal_approx(draft.airSac,.62),"persist")
    for k in Voice.KEYS:check(old[k]!=draft[k],k+" adjustable")
    print("Bellow ",checks," checks, ",faults," failures")
    get_tree().quit(1 if faults else 0)

