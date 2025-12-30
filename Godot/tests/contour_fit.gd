extends Node
const Sculpt=preload("res://actors/sculpt.gd")
const Field=preload("res://simulation/sculpt_field.gd")
const Design=preload("res://simulation/designs.gd")
var checks=0
var failures=0

func check(ok:bool,label:String):
    checks+=1
    if ok:return
    failures+=1
    if failures<14:push_error(label)

func pushed(g:Dictionary,v:int)->Dictionary:
    var copy=g.duplicate(true)
    var field=Field.new()
    field.load_model(copy)
    for i in 7:
        var bytes=Field.neutral()
        bytes.fill(128+v)
        field.sheets[i]=bytes
    field.save(copy)
    return copy

func moving_wearables():
    var g=Design.clean(Wild.book.base)
    g.form.crown="frills"
    g.form.back="smooth"
    g.coatType="hide"
    g.nose="nares"
    g.earType="point"
    g.form.mouth="sip"
    g.quills=.811
    g.maneDensity=.831
    var modified=pushed(g,47)
    var a=Sculpt.new()
    var b=Sculpt.new()
    a.run(g)
    b.run(modified)
    check(b.r.contours!=null,"contours loaded")
    # The native founder already has sculpted relief. Measure the change
    # in the hinge relative to that starting shape, even on old saves.
    var hinge=b.r.mouth_shift-a.r.mouth_shift
    check(a.verts.size()==b.verts.size(),"unchanged vertex count")
    check(a.indices==b.indices,"unchanged topology")
    for key in ["dorsal","tailshield","nape","crown","nose","organ","ears"]:
        var segment=a.organs[key]
        var delta=vertex_delta(a,b,segment.base)
        var count=0
        var rigid=0
        for j in range(segment.base,segment.base+segment.count,3):
            var move=vertex_delta(a,b,j)
            if move.length_squared()>.000002:count+=1
            if move.distance_to(delta)<.00001:rigid+=1
        check(count>segment.count*.262,"moving "+key+" count "+str(count))
        if key in ["organ","nose"]:
            check(rigid*3>=segment.count,"mouth rigidity "+key)
            check(delta.distance_to(hinge)<.00001,key+" follows hinge")
    check(hinge.distance_to(b.r.jaw-a.r.jaw)<.00001,"jaw pivot")
    for i in 2:
        check(b.r.ears[i].distance_to(a.r.ears[i])>.008,"shifted ear "+str(i))
    var mask=Field.new()
    mask.load_model(g)
    mask.mirror=false
    mask.dab(0,Vector2(.856,.712),Vector2(7.,2.),1.)
    mask.save(g)
    var c=Sculpt.Physique.new(g)
    var left=c.orbits[0].center-a.r.orbits[0].center
    var right=c.orbits[1].center-a.r.orbits[1].center
    check(left.length()<.0001 and right.length()>.001,"asymmetric socket follows relief")

func vertex_delta(a,b,index:int)->Vector3:
    return b.verts[index]-a.verts[index]

func compare(g:Dictionary,level:int):
    var s=Sculpt.new()
    s.run(g,level)
    var r=s.r
    var largest=.0
    var split=0
    for j in range(0,s.ring_config.size(),2):
        var ring=s.ring_config[j]
        var zone=ring[2]
        var u=ring[3]
        if zone=="tail":u=1.-u/.931
        elif zone=="head":u=(u-.088)/.912
        for i in range(0,s.ring_size,2):
            var id=s.ring_size*j+i
            var body=r.point_on(zone,u,TAU*i/s.ring_size)
            var d=body.distance_to(s.verts[id])
            largest=maxf(largest,d)
            check(d<.0003,"skin discrepancy "+zone+" "+str(d))
    for part in s.surfaces:
        if part.part<1 or part.part>6:continue
        var i=part.part-1
        for id in range(part.begin,part.end,3):
            var u=s.atlas[id*4]
            var a=atan2(s.atlas[id*4+1],s.atlas[id*4+2])
            var sample=r.leg_point(i,u,a)
            var d=sample[0].distance_to(s.verts[id])
            check(d<.0003,"limb discrepancy "+str(i)+" "+str(d))
            largest=maxf(largest,d)
            var bind=sample[1]
            if s.bones[id*4]!=int(bind.x) or s.bones[id*4+1]!=int(bind.y) or absf(s.weights[id*4+1]-bind.z)>.0002:split+=1
    check(split==0,"joint disagreement "+str(split))
    print("Fitted skin L",level," max error ",largest," m")

func _ready():
    if not Wild.test_run:
        get_tree().quit(2)
        return
    moving_wearables()
    var g=Design.clean(Wild.book.base)
    g.form.feet="six"
    g.form.crown="bare"
    g.quills=0.
    g.joints[-1].mode="hand"
    g=Design.clean(g)
    for level in 3:compare(pushed(g,-39 if level else 57),level)
    print(checks," contour fitting checks, ",failures," failures")
    get_tree().quit(0 if failures==0 else 1)
