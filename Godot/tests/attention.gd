extends Node
# Exercise the actual field pose, including slowed walking, a speaker
# switch, and the first syllable of a call. No rendered scene is required.
const Beast=preload("res://actors/beast.gd")
const Sculpt=preload("res://actors/sculpt.gd")
const Family=preload("res://simulation/founders.gd")
const Design=Family.Design
const Population=preload("res://world/population.gd")
const Sim=preload("res://simulation/simulation.gd")
const Stalk=preload("res://simulation/prowl.gd")
var checks=0
var failed=0
var joints=0
var stance=0
var slip=.0
var max_turn=.0
var max_error=.0
var socket=.0

func check(ok:bool,why:String):
    checks+=1
    if not ok:
        failed+=1
        if failed<15:push_error(why)

func build(g:Dictionary,lod:int):
    var b=Beast.new(false)
    b.g=g
    b.r=Sculpt.new().rig_only(g,lod)
    b.browser.fit(b.r)
    b.pose.resize(Wild.BONE_NAMES.size()+b.r.joint_count)
    b.pose.fill(Transform3D.IDENTITY)
    b.listening=Beast.Attention.new()
    return b

func wearing(g:Dictionary,fitted:bool)->Dictionary:
    if fitted:
        g.earType="none"
        g.form.crown="bare"
        g.decorations=[Design.ornament("earfin",true,0)]
    else:
        g.earType="point"
        g.form.crown="ears"
    return Design.clean(g)

func speaker():
    var p=Stalk.new()
    p.active=true
    p.subject={"id":"visitor","pos":Vector2(2.23,5.39),"y":.0,"size":1.,"vocal_at":0.}
    return {"prowl":p,"clock":.0,"player":{"pos":Vector2.ZERO}}

func angle(d:Vector3)->Vector2:
    d=d.normalized()
    return Vector2(atan2(d.x,d.z),-asin(d.y))

func check_links(b,label:String):
    for ear in 2:
        var base=b.r.ears[ear]
        var gap=(b.pose[1]*base).distance_to(b.pose[4+ear]*base)
        socket=maxf(socket,gap)
        check(gap<.00004,label+" inherited ear")
    for row in b.r.living:
        if row.part.type!="earfin":continue
        var base=row.base.origin
        var gap=b.bound(base,row.binding).distance_to(b.pose[row.index]*base)
        socket=maxf(socket,gap)
        check(gap<.00004,label+" ear socket")
    for eye in b.r.orbits:
        var point=b.pose[eye.bone]*eye.pupil
        var gap=point.distance_to(b.pose[eye.bone+1]*eye.pupil)
        socket=maxf(socket,gap)
        check(gap<.00004,label+" pupil socket")
    for part in b.pose:
        joints+=1
        check(part.is_finite(),label+" finite transform")

func engage(fitted:bool,hz:int):
    var b=build(wearing(Family.design("stalker"),fitted),0)
    var w=speaker()
    var p=w.prowl
    var label=str(fitted)+"/"+str(hz)
    var near_id=b.r.living[0].index if fitted else 5
    var far_id=b.r.living[1].index if fitted else 4
    var start=-1.
    var end=-1.
    var shoulder=-1.
    var iris=-1.
    var head_last=.0
    var before=[]
    var old_eye=.0
    b.glance=-.348
    b.aim_offset=Vector2(-.074,.0)
    for i in 3*hz+1:
        var time=i/float(hz)
        w.clock=1.12+time
        b.prowl=1.-exp(-time*8.4)
        if i==hz:
            p.phrase={"duration":1.}
            p.remaining=1.
            p.subject.vocal_at=w.clock
        if i==2*hz:
            p.subject.pos.x*=-1.
            p.remaining=.0
        b.listening.seek(b,w)
        b.animate(w.clock)
        var head=angle(b.pose[1].basis.z)
        var gaze=head+b.iris_shift
        if i>0:max_turn=maxf(max_turn,absf(head.x-head_last)*hz)
        head_last=head.x
        if i==hz:
            before=ears(b,near_id,far_id)
            old_eye=b.aperture
            var lock=b.pose.duplicate()
            b.listening.seek(b,w)
            b.animate(w.clock)
            check(lock==b.pose,label+" repeated sample")
        if i>=hz and time<1.44:
            var now=ears(b,near_id,far_id)
            if start<0. and before[0].angle_to(now[0])>.026:start=time-1.
            if end<0. and before[1].angle_to(now[1])>.026:end=time-1.
        if absf(time-1.15)<.6/hz:
            check(b.listening.dilation==.0 and b.listening.inhale<.51,label+" ear leads")
        if absf(time-1.25)<.6/hz:
            check(b.listening.inhale>.88 and b.listening.dilation<.31,label+" breath follows")
        if absf(time-1.55)<.6/hz:
            check(b.aperture>old_eye+.021 and b.listening.dilation>.88,label+" reacts to sound")
        if i>2*hz and gaze.x<0. and iris<.0:iris=time-2.
        if i>2*hz and head.x<0. and shoulder<.0:shoulder=time-2.
        if (time>.77 and time<2.) or time>2.72:
            var err=gaze.distance_to(b.listening.gaze)
            max_error=maxf(max_error,err)
            check(err<.065,label+" holds gaze")
        if i%5==0:check_links(b,label)
    check(start>=.041 and start<.134,label+" near latency "+str(start))
    check(end>start+.026 and end<.223,label+" far latency "+str(end))
    check(iris>.0 and shoulder>iris+.031,label+" eyes lead the turn")
    check(head_last<-.317,label+" turns to second singer")
    print(label," nearest ",start," farther ",end," eyes ",iris," head ",shoulder)
    b.free()

func ears(b,first:int,second:int):
    var head=b.pose[1].basis.inverse()
    return [(head*b.pose[first].basis).y.normalized(),(head*b.pose[second].basis).y.normalized()]

# A quiet turn changes the neck and eyes, never the paw targets.
func walk(id:String,lod:int):
    var g=wearing(Family.design(id),true)
    if id=="veil":
        g.vision="blind"
        g.decorations.append(Design.ornament("eyes",true,1))
    if id=="dust":
        g.decorations[0].zone="neck"
        g.decorations[0].tilt=-.192
    g=Design.clean(g)
    var observer=build(g,lod)
    var control=build(g,lod)
    control.listening=null
    var w=speaker()
    var direction=.0
    var point=Vector2(-2.,1.6)
    for i in 54:
        var t=i/30.
        w.clock=.134+t
        w.prowl.subject.pos=point+Wild.dir(direction+.614*cos(t*3.174))*5.025
        w.player.pos=point
        var stride=.469
        var distance=2.22*stride/30.
        direction+=.332*distance
        point+=Wild.dir(direction)*distance
        for b in [observer,control]:
            b.travelling=true
            b.ground_enabled=true
            b.rotation.y=direction
            b.position=Wild.point(point)
            b.surface_y=b.position.y
            b.walking=stride
            b.phase+=TAU*distance/(Beast.Gait.distance(stride,.0)*b.r.length_factor)
            b.prowl=1.-exp(-t*8.4)
            if b.listening:b.listening.seek(b,w)
            b.animate(w.clock)
        for j in observer.r.legs.size():
            var leg=observer.r.legs[j]
            if leg.hand or leg.off:continue
            var toe=Beast.TOE+j
            var gap=(observer.pose[toe]*leg.foot).distance_to(control.pose[toe]*leg.foot)
            check(gap<.00005,id+" undisturbed contact")
            if observer.contact_patch.contacts.has(toe):
                slip=maxf(slip,gap)
                stance+=1
        if i%8==0:check_links(observer,id)
    observer.relax()
    check(observer.listening==null and observer.prowl==.0,id+" clears focus")
    observer.free()
    control.free()

func through_cover():
    var b=build(wearing(Family.design("stalker"),true),1)
    var w=speaker()
    var p=w.prowl
    p.readings.visitor={"blocked":true}
    b.prowl=1.
    for i in 31:
        w.clock=1.+i/30.
        b.listening.seek(b,w)
    check(b.listening.focus==.0 and b.listening.pricked>.35,"alert without seeing through cover")
    p.subject.vocal_at=w.clock
    p.phrase={"duration":.9}
    p.remaining=.9
    for i in 16:
        w.clock=2.+i/60.
        b.listening.seek(b,w)
    b.animate(w.clock)
    check(b.listening.focus>.89,"hears a call behind cover")
    var alar=b.r.hyoid.ALAR
    var throat=b.r.hyoid.HYOID
    var open=b.pose[alar].basis.determinant()
    var sac=b.pose[throat].basis.determinant()
    b.r.hyoid.pulse(b,w.clock,sin(w.clock*2.241))
    check(open>b.pose[alar].basis.determinant()+.031,"takes a scent")
    check(sac>b.pose[throat].basis.determinant()+.001,"throat expands")
    Wild.settings.reduce_motion=true
    b.listening.seek(b,w)
    check(b.listening.inhale==.0 and b.listening.dilation==.0,"quiet reaction")
    Wild.settings.reduce_motion=false
    p.stop()
    for property in ["bite","call_amt","air","forage","swimming","asleep"]:
        var original=b.get(property)
        b.set(property,true if original is bool else 1.)
        b.listening.seek(b,w)
        check(b.listening.focus==.0 and b.listening.pricked==.0,"release on "+property)
        b.set(property,original)
    b.free()

func field():
    var w=Sim.new()
    w.player.model=wearing(Family.design("stalker"),true)
    w.refresh_stats()
    var group=Population.new()
    add_child(group)
    group.setup(w)
    var b=group.hero
    w.player.yaw=.784
    w.b.look=-.329
    var p=w.prowl
    p.active=true
    p.weight=1.
    var source=w.player.pos+Wild.dir(w.player.yaw+.384)*5.7
    p.subject={"pos":source,"y":w.b.y,"size":1.,"id":"caller"}
    for i in 37:
        w.clock+=1./30.
        group.player(w,1./30.)
    check(b.listening and b.listening.focus>.99,"follows the chosen subject")
    check(b.pose[1].basis.z.x>.164,"chosen animal wins over idle gaze")
    w.prowl.stop(true)
    group.player(w,1./30.)
    check(b.listening==null,"ordinary gait restored")
    group.free()

func _ready():
    var light=Wild.settings.reduce_motion
    Wild.settings.reduce_motion=false
    for hz in [30,60,120]:
        for mode in [false,true]:engage(mode,hz)
    for i in 3:
        for id in ["stalker","veil","dust","flint"]:walk(id,i)
    check(stance>500,"walking contacts exercised")
    check(max_turn<4.4,"controlled neck speed")
    through_cover()
    field()
    Wild.settings.reduce_motion=light
    print("Listening ",joints," joints, ",stance," paw contacts, slip ",slip,", socket ",socket)
    print("Maximum turn ",max_turn," rad/s, error ",max_error," rad")
    print("Attention ",checks," checks, ",failed," failures")
    get_tree().quit(int(failed>0))
