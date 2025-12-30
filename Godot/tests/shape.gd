extends "res://tests/joints.gd"
const Shape=Design.Shape
const Sculpt=preload("res://actors/sculpt.gd")
const Archive=preload("res://simulation/archive.gd")
const World=preload("res://simulation/simulation.gd")
var checks=0

func verify(value:bool,message:String):
    checks+=1
    if value:return
    push_error("Sculpt test failed: "+message)
    get_tree().quit(1)

func _ready():
    graphics=DisplayServer.get_name()!="headless"
    if not graphics:deform()
    e=Editor.new()
    add_child(e)
    e.setup({"model":Wild.book.base,"name":"Rill","owned":Wild.book.defaultParts,"dna":49},6,"Details")
    e.s.stopped=true
    e.s.show_angle("Whole")
    e.w.equip("crown","bare")
    e.place_detail("horns",{"zone":"head","angle":-.612,"u":.32,"size":1.04,"tilt":-.28})
    await capture("curve-fitted")
    e.act("shape_page:Shape")
    await capture("curve-open")
    verify(e.s.sculpting and e.s.focus=="Attachment" and not e.s.tweak,"show handles")
    var previous=e.w.prior.size()
    var old=e.w.selected.duplicate()
    var price=e.w.price
    await pull(2,"bend",Vector2(-81,-43))
    await capture("curve-tip")
    var bent=e.w.selected.duplicate()
    verify(absf(bent.endSide)+absf(bent.endFore)>.05 and absf(bent.stretch-1.)>.02,"tip displacement")
    verify(e.w.prior.size()==previous+1,"single undo")
    e.act("undo")
    verify(e.w.selected==old,"revert tip")
    e.act("redo")
    verify(e.w.selected==bent,"repeat tip")
    await capture("curve-repeat")
    await pull(1,"bend",Vector2(87,21))
    verify(e.s.shape_point==1 and absf(e.w.selected.curveSide)+absf(e.w.selected.curveFore)>.02,"bend shaft")
    await capture("curve-axis")
    await pull(1,"girth",Vector2(33,2))
    verify(absf(e.w.selected.barrel-1.)>.058,"widen")
    await capture("curve-base")
    verify(e.w.price==price and e.w.selected.mirrored,"one price both sides")
    var moved=e.w.selected.duplicate()
    e.act("reset_contour")
    verify(not Shape.changed(e.w.selected) and e.w.selected.stretch==1.,"reset")
    e.act("undo")
    verify(e.w.selected==moved,"undo reset")
    e.act("copy")
    verify(e.w.selected.barrel==moved.barrel and e.w.price==price,"copy")
    e.act("undo")
    for preset in Shape.PRESETS:
        e.act("contour:"+preset)
        verify(Shape.changed(e.w.selected),"preset "+preset)
        if graphics and preset=="Sweep":await capture("curve-sweep")
    e.act("shape_page:Transform")
    e.act("home")
    await capture("curve-done")
    verify(not e.s.sculpting and e.s.tweak,"normal controls restored")
    var w=World.new()
    w.player.dna=49
    var model=e.w.draft.duplicate(true)
    verify(w.evolve(model,"Rill"),"buy")
    var saved=Archive.unpack(JSON.parse_string(JSON.stringify(Archive.pack(w))))
    var stored=saved.player.model.decorations[0]
    verify(is_equal_approx(stored.coil,model.decorations[0].coil) and is_equal_approx(stored.flare,model.decorations[0].flare) and saved.player.dna==49-price,"lineage")
    e.act("remove")
    e.place_detail("fins",{"zone":"body","angle":-.77,"u":.63,"size":1.251,"tilt":-.392})
    e.act("shape_page:Shape")
    e.act("contour:Fan")
    await capture("curve-fin")
    verify(e.w.selected.flare>1.,"fin")
    print("Part shapes ",checks," checks")
    get_tree().quit()

func pull(j:int,mode:String,delta:Vector2):
    if not graphics:
        e.s.pins=[]
        e.s.Shaping.pins(e.s,e.s.actor.r,false)
    var options=e.s.pins.filter(func(p):return p.type=="shape" and p.mode==mode and p.joint==j)
    verify(options.size()==1,"can find "+mode)
    if options:
        var p=options[0]
        if mode=="girth":delta=p.axis*delta.length()
        print("Grabbing ",mode," ",p.point," delta ",delta)
        await drag(p.point,p.point+delta)
        verify(e.s.dragging=="","released")

func deform():
    var model=Design.clean(Wild.book.base)
    var loaded=0
    for key in Shape.SPANS:
        var item=Design.ornament(key,true,0)
        var group=Shape.new(item)
        verify(not group.active,"unmodified "+key)
        var y=group.height
        for limit in [1,2]:
            for k in Shape.LIMITS:item[k]=Shape.LIMITS[k][limit]
            group=Shape.new(item)
            verify(group.map(Vector3.ZERO)==Transform3D.IDENTITY,"fixed root")
            verify(group.map(group.middle).origin.distance_to(group.station(1))<.00003,"mid")
            verify(group.map(group.tip).origin.distance_to(group.station(2))<.00003,"tip")
            for i in 41:
                var q=Vector3(.144,y*(.009+float(i)/41.),-.016)
                var a=group.map(q)
                verify(a.basis.determinant()>.002 and a.is_finite(),"orientation "+key)
                var step=Vector3(0.,.000125*y,.0)
                var tangent=(group.map(q+step).origin-group.map(q-step).origin)/(step.y*2.)
                verify(a.basis.y.distance_to(tangent)<.045,"normal matrix "+key)
            model.decorations=[item]
            for lod in 3:
                var s=Sculpt.new()
                var mesh=s.run(model,lod,true)
                verify(mesh.handles.size()==2,"pair "+key)
                for i in range(0,s.verts.size(),23):
                    verify(s.verts[i].is_finite() and s.normals[i].is_finite() and absf(1.-s.normals[i].length())<.015,"mesh "+key)
                if lod==0 and limit==1:stack(model,s)
        loaded+=1
    verify(loaded==27,"sculpts")
    var bad=Design.ornament("fang",true,0)
    bad.hinge=999
    bad.flare=-144.
    bad.coil="bad"
    bad.curveFore=NAN
    model.decorations=[bad]
    var item=Design.clean(model).decorations[0]
    verify(item.hinge==.755 and item.flare==.18 and item.coil==.0 and item.curveFore==.0,"sanitize")
    print("Checked ",loaded," sculpts")

func stack(model:Dictionary,s):
    var h=s.marks[0]
    var info={"indices":s.indices,"verts":s.verts,"normals":s.normals,"bones":s.bones,"weights":s.weights}
    var top=0
    var weight=Vector3(.23,.33,.44)
    var data=s.r.carriers[0][0]
    var best=-INF
    for i in range(h.begin,h.end,3):
        var v=data.transform.affine_inverse()*s.verts[s.indices[i]]
        if v.y>best:
            best=v.y
            top=i
    var at=Design.Grafts.hit(data,h,top,info,weight,model.decorations[0])
    var new_item=Design.ornament("gems",true,1)
    new_item.merge(at,true)
    var copy=model.duplicate(true)
    copy.decorations.append(new_item)
    copy=Design.clean(copy)
    verify(copy.decorations[1].site.has("guide"),"children are anchored")
    for preset in ["", "Sweep","Fan"]:
        Shape.preset(copy.decorations[0],preset)
        var field=Sculpt.new()
        # Exercise both paths separately. The preview only needs to build
        # the parent skin. The saved model resolves its mounts from the rig.
        var parent=copy.duplicate(true)
        parent.decorations.pop_back()
        field.run(parent,0,true)
        var rig=Sculpt.new().rig_only(copy,0)
        for j in 2:
            var slot=field.r.carriers[0][j]
            var vertex=Vector3.ZERO
            for i in 3:
                var id=at.site.guide.ids[i]+slot.first
                vertex+=field.verts[id]*weight[i]
            verify(rig.mounts[1][j].origin.distance_to(vertex)<.0001,"attached to "+copy.decorations[0].type+" throughout shaping")

