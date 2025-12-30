extends "res://tests/joints.gd"
const Spine=preload("res://simulation/spine.gd")
const Physique=preload("res://actors/physique.gd")

func inspect_shape(rows:Array):
    assert(rows.size()>=Spine.MIN_COUNT and rows.size()<=Spine.MAX_COUNT)
    assert(rows[0].station==0 and rows[-1].station==1)
    var column=Spine.new(rows)
    for i in rows.size():
        var n=rows[i]
        var v=column.at(n.station)
        assert(v.distance_to(Vector3(n.lift,n.width,n.ribHeight))<.00001)
        if i>0:assert(n.station-rows[i-1].station>Spine.GAP-.000001)
    for i in 201:
        var v=column.at(i*.005)
        assert(v.is_finite() and v.y>.44 and v.z>.44)

func compatibility():
    var old=Wild.book.plans.duplicate(true)
    for x in Wild.book.bestiary.values():old.append({"model":x.look.duplicate(true)})
    for a in old:
        var ribs=[]
        var m=a.model
        for n in m.spine:
            ribs.append(Vector2(n.lift,n.width))
            n.erase("ribHeight")
            n.erase("station")
        var restored=Design.clean(m)
        var rig=Physique.new(restored)
        for j in 101:
            # Imported creatures now include variable-length spines. A legacy
            # column with n vertebrae has n - 1 equal Catmull-Rom intervals.
            var last=ribs.size()-1
            var k=float(last)*j/100.
            var i=int(k)
            var q=ribs[i].cubic_interpolate(ribs[mini(i+1,last)],ribs[maxi(0,i-1)],ribs[mini(i+2,last)],k-i)
            var v=rig.curve(j*.01)
            assert(v.distance_to(Vector3(q.x,q.y,q.y))<.00001)
    var faulty=[{"width":NAN,"station":INF},false,{"station":-.94,"lift":-942},{"ribHeight":INF,"station":359}]
    for i in 14:
        inspect_shape(Spine.clean(faulty))
        faulty.append({"width":3,"station":.261})
    print("Checked ",old.size()," legacy models and 14 malformed profiles")

func _ready():
    compatibility()
    graphics=DisplayServer.get_name()!="headless"
    e=Editor.new()
    add_child(e)
    e.setup({"model":Wild.book.base,"name":"Tarmak","owned":Wild.book.defaultParts,"dna":217},6)
    var w=e.w
    e.act("group:Spine")
    e.s.stopped=true
    await capture("column")
    e.act("insert_node")
    assert(w.node==3 and w.draft.spine.size()==6)
    await capture("segmented")
    if graphics:
        var p=e.s.pins[w.node].point
        await drag(p,p+Vector2(-19,-57))
    else:
        w.start()
        w.adjust("lift",.264)
        w.adjust("station",.583)
        e.changed()
    await capture("archback")
    assert(w.value("station")<.62 and w.value("lift")>.164)
    var original=w.draft.spine.duplicate(true)
    for key in ["ribHeight","width"]:
        if key=="width":e.s.show_angle("Top")
        await capture("ring-"+key)
        if graphics:
            var options=e.s.pins.filter(func(p):return p.get("key")==key)
            assert(not options.is_empty())
            var pin=options.front()
            await drag(pin.point,pin.point+pin.axis*pin.extent*.293)
        else:
            w.start()
            w.adjust(key,1.293)
            e.changed()
        await capture("pulled-"+key)
        assert(absf(w.value(key)-1.293)<.024)
        if key=="ribHeight":assert(w.value("width")==1)
        e.act("undo")
        assert(w.value(key)==1)
        e.act("redo")
        assert(absf(w.value(key)-1.293)<.024)
    var roundtrip=Design.clean(JSON.parse_string(JSON.stringify(w.draft)))
    var n=roundtrip.spine[w.node]
    assert(absf(n.width-w.value("width"))<.001 and absf(n.lift-w.value("lift"))<.001)
    e.s.show_angle("Side")
    for i in 5:
        e.act("insert_node")
        inspect_shape(w.draft.spine)
    assert(not w.insert_rib())
    e.act("node:9")
    e.act("reset_node")
    await capture("many-ribs")
    e.act("plan:1")
    assert(w.node==2 and w.draft.spine.size()==5)
    e.act("undo")
    assert(w.node==9 and w.draft.spine.size()==11)
    for i in 8:
        e.act("remove_node")
        inspect_shape(w.draft.spine)
    assert(not w.remove_rib())
    e.act("undo")
    assert(w.draft.spine.size()==4)
    e.act("randomize")
    assert(w.node==2 and w.draft.spine.size()==5)
    print("Spine editing OK")
    get_tree().quit()
