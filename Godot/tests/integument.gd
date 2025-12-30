extends "res://tests/editor.gd"
const Surface=preload("res://simulation/integument.gd")
const Design=preload("res://simulation/designs.gd")
const Sculpt=preload("res://actors/sculpt.gd")
const Founder=preload("res://simulation/founders.gd")
const Archive=preload("res://simulation/archive.gd")
const World=preload("res://simulation/simulation.gd")
const Epic=preload("res://actors/colossus.gd")
var comparisons=0
var failed=0

func verify(result:bool,label:String):
    comparisons+=1
    if not result:
        printerr("FAILED ",label)
        failed+=1

func parts(g:Dictionary)->Dictionary:
    var mesh=Sculpt.new()
    var data=mesh.run(g,0,false,true)
    var result={}
    for part in mesh.organs:
        var organ=mesh.organs[part]
        var vertices=mesh.verts.slice(organ.base,organ.base+organ.count)
        result[part]=vertices
        if part not in ["crown","dorsal","tailshield"]:continue
        var damaged=0
        for k in range(organ.base,organ.base+organ.count,7):
            if not mesh.verts[k].is_finite() or not mesh.normals[k].is_normalized():damaged+=1
        verify(damaged==0,"finite normal "+part)
    verify(data.rig.g.form==g.form,"passed to builder")
    return result

func _ready():
    graphics=DisplayServer.get_name()!="headless"
    var starter=Founder.design("stalker")
    var before=parts(starter)
    verify(starter.dorsum=="mantle" and starter.sensors=="feelers","ancestral covering")
    var prior=starter.duplicate(true)
    prior.erase("sensors")
    prior.erase("dorsum")
    for k in Surface.CONTROLS:prior.erase(k)
    var old=Design.clean(prior)
    verify(old.dorsum=="mantle" and old.sensors=="feelers","pre-update save")
    prior.coatType="plumage"
    old=Design.clean(prior)
    verify(old.dorsum=="plumes" and old.sensors=="fans","pre-update feather crest")
    old.dorsum=1
    old.sensors=["bad"]
    old.sensorCurl="a"
    old.scuteEdge=INF
    old=Design.clean(old)
    verify(old.dorsum=="plumes" and old.sensors=="fans" and is_finite(old.scuteEdge),"malformed values")
    for key in Surface.SCALES:
        var value=starter.duplicate(true)
        value.dorsum=key
        var built=parts(value)
        verify(built.crown==before.crown,"crest independent "+key)
        verify(("dorsal" in built)==(key in ["mantle","shingle"]),"plates only when selected "+key)
    for key in ["bare","ears","cap","horn","antlers"]:
        var value=starter.duplicate(true)
        value.form.crown=key
        var built=parts(value)
        verify(built.dorsal==before.dorsal and built.tailshield==before.tailshield,"back independent "+key)
    for column in [1,2]:
        for g in [starter.duplicate(true),Epic.genome()]:
            for k in Surface.CONTROLS:g[k]=Surface.CONTROLS[k][column]
            g=Design.clean(g)
            var item=parts(g)
            verify(item.dorsal!=before.dorsal,"scutes change")
            if g.form.crown=="frills":verify(item.crown!=before.crown,"crown changes")
            for key in Surface.CONTROLS:
                verify(g[key]==Surface.CONTROLS[key][column],"limit "+key)
    e=Editor.new()
    add_child(e)
    e.setup({"model":starter,"name":"Veyr","owned":Wild.book.defaultParts,"dna":30},1)
    e.s.stopped=true
    e.act("group:Crest")
    e.act("dorsum:bare")
    await capture("denuded")
    verify(e.w.price==0 and e.w.draft.dorsum=="bare" and e.w.draft.sensors=="feelers","costs")
    e.act("undo")
    verify(e.w.draft.dorsum=="mantle","undo")
    e.act("redo")
    verify(e.w.draft.dorsum=="bare","redo")
    e.act("dorsum:mantle")
    e.w.start()
    for key in Surface.BACK:e.w.adjust(key,lerpf(Surface.CONTROLS[key][2],e.w.value(key),.31))
    e.changed()
    await scroll_to("scuteLength")
    await capture("mantle")
    e.act("group:Face")
    e.act("sensors:fans")
    verify(e.w.draft.sensors=="fans" and e.w.draft.dorsum=="mantle","switch fan")
    e.act("sensors:feelers")
    e.w.start()
    for key in Surface.FACE:e.w.adjust(key,lerpf(Surface.CONTROLS[key][2],e.w.value(key),.41))
    e.changed()
    await scroll_to("sensorCurl")
    await capture("sensory")
    for key in Surface.CONTROLS:verify(e.w.value(key)!=starter[key],"editor adjusts "+key)
    verify(e.w.price==0 and e.w.draft.form.crown=="frills","no extra DNA")
    var w=World.new()
    verify(w.evolve(e.w.draft,"Estuary"),"commit")
    w.p.seen.append("grazer")
    verify(w.stock.assign(w,"grazer",e.w.draft),"populate wild")
    var next=Archive.unpack(Archive.pack(w))
    var g=next.stock.member("grazer",0)
    for key in Surface.CONTROLS:
        verify(absf(e.w.value(key)-next.player.model[key])<.001,"player saved "+key)
        verify(absf(e.w.value(key)-g[key])<.001,"native saved "+key)
    verify(parts(g).dorsal==parts(next.player.model).dorsal,"identical animal in both roles")
    verify(g.dorsum==next.player.model.dorsum and g.sensors==next.player.model.sensors,"morphs saved")
    print("Surface anatomy ",comparisons," checks, ",failed," failures")
    get_tree().quit(int(failed>0))

func scroll_to(key:String):
    await get_tree().process_frame
    await get_tree().process_frame
    for child in e.body.get_children():
        if child is Slider and child.get_meta("action_id","")=="slider:"+key:
            e.bar.scroll_vertical=maxf(0.,child.position.y-184.)
            return
    e.bar.scroll_vertical=1000

