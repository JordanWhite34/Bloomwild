extends "res://tests/contour_fit.gd"

const Colossus=preload("res://actors/colossus.gd")
const Atelier=preload("res://simulation/atelier.gd")
const Beast=preload("res://actors/beast.gd")
const Joints=preload("res://simulation/appendages.gd")

func body(key:String,flags:int,traits:Array)->bool:
    return bool(flags&(1<<traits.find(key)))

func switches():
    var traits=Atelier.EPIC_TRAITS.keys()
    var book={"model":Wild.book.base,"name":"Weathering","owned":Wild.book.defaultParts,"dna":1900}
    var b=Beast.new()
    add_child(b)
    # Keep the same back panel under all combinations so the shape
    # comparison isolates only the armoured shoulder and wrist plates.
    for flags in 8:
        var w=Atelier.new(book,9)
        w.equip("back","plates")
        for key in traits:w.style_epic(key,body(key,flags,traits))
        var saved=Design.clean(JSON.parse_string(JSON.stringify(w.draft)))
        b.rebuild(saved,2)
        var r=b.r
        for key in traits:check(saved.get(key,false)==body(key,flags,traits),"roundtrip "+key)
        check(r.visor==body("ridgeBill",flags,traits),"bill selection")
        check(r.colossus==body("colossus",flags,traits),"stance selection")
        check(r.legs.size()==(6 if r.colossus else 4),"number of limbs")
        if body("bracers",flags,traits):
            var stripped=saved.duplicate(true)
            stripped.erase("bracers")
            var plain=Sculpt.new().run(stripped,2)
            check(b.sculpt.polys>plain.polys+900,"guards deployed")
        for frame in 3:
            b.walking=.7*frame*.5
            b.phase=PI*.671*frame
            b.call_amt=.417*frame
            b.animate(.507*frame)
            for m in b.pose:check(m.is_finite(),"matrix")
        for key in traits:
            if not body(key,flags,traits):continue
            var slot=Atelier.EPIC_TRAITS[key][0]
            var previous=w.draft.duplicate(true)
            w.equip(slot,{"feet":"paws","mouth":"fangs","back":"smooth"}[slot])
            check(not w.draft.has(key),"release "+key)
            for other in traits:
                if other==key:continue
                check(w.draft.get(other)==previous.get(other),"independence "+other)
            w.undo()
            check(previous.recursive_equal(w.draft,32),"undo "+key)
    b.free()

func measurement(g:Dictionary,pair:int,key:String,value:float,hand:bool)->Vector3:
    var group=Joints.index(pair,true)
    var j=g.joints[group]
    if hand:
        j.mode="hand"
        j.sole="grip"
    j[key]=value
    var r=Sculpt.Physique.new(Design.clean(g))
    var index=pair*2
    var l=r.legs[index]
    var rows=r.leg_rings[index]
    match key:
        "mount","seat","rootSpan":return l.hip
        "muscle":return Vector3(l.thickness,.0,.0)
        "jointScale","tendon":
            var band=rows[8 if key=="jointScale" else 11][1]
            return Vector3(band.x,band.y,.0)
        "bend","lift","bow":return l.knee
        "ankle","heelSpan","heel":return l.heel
        "paw","turn":return r.paw_transform(index).basis.z
        "curl":return l.knuckle
    return l.foot

func adjust():
    for pair in 3:
        for hand in [false,true]:
            var g=Colossus.genome()
            for key in Joints.RANGES:
                if key in ["palm","curl"] and not hand:continue
                var q=Joints.RANGES[key]
                var a=measurement(g.duplicate(true),pair,key,q[1],hand)
                var b=measurement(g.duplicate(true),pair,key,q[2],hand)
                check(a.is_finite() and b.is_finite(),"finite adjustment "+key)
                check(a.distance_to(b)>.002,"no response for %s pair %d hand %s"%[key,pair,hand])

func face(g:Dictionary):
    var s=Sculpt.new()
    s.g=g
    s.f=g.form
    s.lod=0
    s.r=Sculpt.Physique.new(g)
    s.head()
    return s

func fit():
    var g=Colossus.genome()
    var a=face(g)
    var b=face(pushed(g,54))
    var delta=b.r.mouth_shift-a.r.mouth_shift
    check(delta.length()>.002,"mandibular brush")
    for key in ["jaw","organ"]:
        var o=a.organs[key]
        check(o.key==("ridgeback_bill" if key=="organ" else "ridgeback_jaw"),"bill key "+key)
        for j in range(o.base,o.base+o.count,11):
            check(delta.distance_to(vertex_delta(a,b,j))<.00001,"hinge "+key)
    check(b.r.orbits[0].center.distance_to(a.r.orbits[0].center)>.002,"visor socket follows cheek")
    var shorter=g.duplicate(true)
    shorter.fangLength=.437
    var c=face(shorter)
    var moved=0
    var stationary=0
    var guard=a.organs.jaw
    for k in range(guard.base+guard.count,a.verts.size(),3):
        var diff=a.verts[k].distance_to(c.verts[k])
        if diff>.011:moved+=1
        elif diff<.00001:stationary+=1
    check(moved>420 and stationary>1100,"tooth crown adjustment")
    var spots=["jaw","lipSize","muzzleWidth","profile","snout","mouthDepth","ceres","nasalArc","dome","skullWidth"]
    for key in spots:
        var q=g.duplicate(true)
        q[key]=q[key]+.072
        var r=Sculpt.Physique.new(q)
        var p=Vector3(.216,-.23,.475)
        check(a.r.visor_point(p).distance_to(r.visor_point(p))>.0001,"bill control "+key)
    for key in ["cheek","brow"]:
        var q=g.duplicate(true)
        q[key]+=.2
        var r=Sculpt.Physique.new(q)
        var p=Vector3(.314,.212,.127)
        check(a.r.visor_point(p).distance_to(r.visor_point(p))>.0005,"visor control "+key)
    for count in ["cyclops","paired","four","six","blind"]:
        var q=g.duplicate(true)
        q.vision=count
        var f=face(q)
        check(f.r.orbits.size()=={"cyclops":1,"paired":2,"four":4,"six":6,"blind":0}[count],"visor eyes "+count)

func sockets():
    var g=Colossus.genome()
    var a=face(g)
    g.decorations=[]
    for key in ["organ","jaw"]:
        var o=a.organs[key]
        var d=Design.ornament("horns",true,g.decorations.size())
        d.site={"key":o.key,"surface":key,"parent":-1,"ids":[11,12,13],
                "mix":[.211,.262,.527],"flip":false}
        g.decorations.append(d)
    var saved=Design.clean(JSON.parse_string(JSON.stringify(g)))
    var standard=saved.duplicate(true)
    standard.erase("ridgeBill")
    var b=face(standard)
    var s=Sculpt.new()
    s.rig_only(standard,1)
    check(saved.decorations.size()==2,"visor ornaments")
    for d in saved.decorations:
        var key=d.site.key
        var target=b.facial_mount(d)
        check(target.site.key=="feeding_nut","nut carrier "+key)
        check(d.site.key==key,"preserved site "+key)
        var back=a.facial_mount(target)
        check(back.site.key==key,"original jaw restored "+key)
        check(back.site.surface==d.site.surface,"surface restored "+key)

func _ready():
    switches()
    adjust()
    fit()
    sockets()
    print("Ridge traits ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)
