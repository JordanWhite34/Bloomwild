extends "res://tests/joints.gd"

const HANDLES={"Head":["snout","dome"],"Face":["earTilt","gaze"],"Jaws":["mouthDepth","jawOpen"],
    "Crest":["crownSize"],"Paws":["pawSize","clawSize"],"Tail":["tailSize"],"Frame":["length"]}

func inspect_pins():
    var s=e.s
    if not graphics:
        s.pins.clear()
        # The headless driver can't render the leader lines.
        s.morph.landmarks(s,s.section)
    assert(s.pins.size()>=3)
    for pin in s.pins:
        assert(pin.key in Wild.book.structuralGroups[s.section])
        assert(pin.point.is_finite() and pin.posed.is_finite())
        assert(absf(pin.axis.length()-1.)<.0001)
        assert(s.nearest_pin(pin.point).key==pin.key)
        if pin.other:assert(pin.other in Wild.book.structuralGroups[s.section])

func _ready():
    graphics=DisplayServer.get_name()!="headless"
    e=Editor.new()
    add_child(e)
    var profile=Wild.book.base.duplicate(true)
    profile.earType="point"
    profile.fanSize=1.02
    e.setup({"model":profile,"name":"Kestrel","owned":Wild.book.defaultParts,"dna":201},6)
    e.s.stopped=true
    var w=e.w
    for group in HANDLES:
        e.act("group:"+group)
        if group=="Jaws":
            w.equip("mouth","shears")
            e.changed()
        await capture("shape-"+group)
        for key in HANDLES[group]:
            inspect_pins()
            var pin=e.s.pins.filter(func(p):return p.key==key)[0]
            var p=pin.point
            var target=p+pin.axis*50.
            var v=w.value(key)
            var other=pin.other
            var original=.0
            if other:
                original=w.value(other)
                target.y-=24.
            var history=w.prior.size()
            await drag(p,target)
            for j in 2:await get_tree().process_frame
            var now=w.value(key)
            print(group," ",key," ",snappedf(v,.001)," → ",snappedf(now,.001))
            assert(now>v+.007)
            assert(w.prior.size()==history+1)
            assert(not e.s.inspect_bite)
            if other:assert(w.value(other)>original+.007)
            e.act("undo")
            assert(w.value(key)==v)
            if other:assert(w.value(other)==original)
            e.act("redo")
            assert(w.value(key)==now)
            for j in 2:await get_tree().process_frame
    if graphics:
        e.act("group:Face")
        e.act("vision:cyclops")
        e.act("cranium:shield")
        w.equip("mouth","sip")
        e.changed()
        await capture("shape-tapir")
        inspect_pins()
        e.act("group:Jaws")
        await capture("shape-trunk")
        inspect_pins()
    print("Direct anatomy handles OK")
    get_tree().quit()
