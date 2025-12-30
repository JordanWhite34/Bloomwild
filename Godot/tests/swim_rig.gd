extends "res://tests/stance.gd"
# The same stroke must suit an eel, a bird, a walker and an imported
# limb. Wrist extension is compared to each animal's real link lengths.
var joints=0
var max_tension=.0
var longest=.0
var peak=.0
var shots=0

func swim(id:String,g:Dictionary):
    var b=rig(g)
    var f=b.r
    var peak_twist=.0
    var live=0
    var motion=.0
    var last=PackedVector3Array()
    var maximum=.0
    var minimum=INF
    var should=0
    var average=.0
    var x_min=INF
    var x_max=-INF
    b.swimming=true
    b.wetness=1.
    b.travelling=true
    for i in 121:
        var t=i/48.
        b.walking=smoothstep(.18,.625,t)
        b.run=smoothstep(1.23,1.73,t)
        b.phase=t*8.171
        b.animate(t)
        var profile=PackedVector3Array()
        test(not b.contact_patch.live and b.weight_on_legs<.001,id+" weight release")
        var wave=b.pose[Beast.TIP]*f.tail[3]
        if not f.caudal.stub:
            test(wave.is_finite(),id+" rudder")
            x_min=minf(x_min,wave.x)
            x_max=maxf(x_max,wave.x)
            profile.append(wave)
        for joint in [b.BODY,b.HEAD,b.PELVIS,b.CHEST,b.NECK,b.EAR,b.EAR+1]:
            var basis=b.pose[joint].basis
            test(basis.is_finite() and basis.determinant()>.69,id+" body deformation")
        var skull=(b.pose[b.HEAD]*f.head)
        profile.append(skull)
        for j in f.legs.size():
            var l=f.legs[j]
            if l.off or l.hand:continue
            var st=b.pose[b.UPPER+j]*l.hip
            var bend=b.pose[b.LOWER+j]*l.knee
            var wrist=b.pose[b.ANKLE+j]*l.heel
            var pad=b.pose[b.TOE+j]*l.foot
            var stretch=maxf(st.distance_to(bend)/l.hip.distance_to(l.knee),maxf(bend.distance_to(wrist)/l.knee.distance_to(l.heel),wrist.distance_to(pad)/l.heel.distance_to(l.foot)))
            test(st.is_finite() and bend.is_finite() and wrist.is_finite() and pad.is_finite(),id+" paddle joint")
            peak_twist=maxf(peak_twist,stretch)
            minimum=minf(minimum,pad.y)
            maximum=maxf(maximum,pad.y)
            average+=pad.y
            should+=1
            profile.append(pad)
            joints+=1
        for s in f.living:
            if not s.has("chain") or not s.chain.planted:continue
            var pt=b.pose[s.index+3]*s.toe
            test(pt.is_finite(),id+" graft")
            profile.append(pt)
            live+=1
        if last:
            for j in profile.size():
                var step=last[j].distance_to(profile[j])
                motion=maxf(motion,step)
                test(step<.51,id+" continuity")
        last=profile
        shots+=1
    if not f.caudal.stub:test(x_max-x_min>.046,id+" tail sweep")
    if should>0:
        test(maximum-minimum>.07,id+" foot motion")
        test(peak_twist<1.28,id+" anatomical reach")
    if id=="attached":test(live>0,"attached limb")
    peak=maxf(peak,motion)
    max_tension=maxf(max_tension,peak_twist)
    print(id,"   sweep ",snappedf(x_max-x_min,.001) if not f.caudal.stub else .0,"   stroke ",snappedf(maximum-minimum,.001) if should else .0,"   extension ",snappedf(peak_twist,.001),"  step ",snappedf(motion,.001))
    b.relax()
    b.animate(3.11)
    test(not b.swimming and b.weight_on_legs>.71,id+" stand again")
    b.free()

func _ready():
    for id in Family.KIN:swim(id,Family.design(id))
    var g=Family.design("stalker")
    var part=Design.ornament("strider",true,0)
    part.plant=true
    g.decorations.append(part)
    swim("attached",Design.clean(g))
    g.decorations.clear()
    g.form.feet="six"
    g.form.back="fins"
    swim("six fins",Design.clean(g))
    g.form.feet="webbed"
    g.form.back="wings"
    swim("webbed",Design.clean(g))
    print(shots," poses and ",joints," strokes · extension ",max_tension," peak step ",peak)
    print("Swimming ",checks," checks, ",faults," failures")
    get_tree().quit(1 if faults else 0)
