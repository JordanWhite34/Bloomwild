extends Node3D

# Measure actual tread across an interval, not just vertical contact at
# the end of a stride. World space error is normalised by the distance
# travelled by the animal so small and large forms can be compared.
const Beast=preload("res://actors/beast.gd")
const Sculpt=preload("res://actors/sculpt.gd")
const Family=preload("res://simulation/founders.gd")
const Design=preload("res://simulation/designs.gd")
const Gait=preload("res://actors/stride.gd")
var checks=0
var faults=0
var tracked=0
var worst=.0
var results={}

func test(ok:bool,msg:String):
    checks+=1
    if ok:return
    faults+=1
    push_error("Paw contact / "+msg)

func rig(form:Dictionary):
    var b=Beast.new(false)
    b.r=Sculpt.new().rig_only(form,0)
    b.g=b.r.g
    b.browser.fit(b.r)
    for i in b.r.joint_count:b.pose.append(Transform3D.IDENTITY)
    b.ground_enabled=true
    return b

func observe(b:Beast,joint:int,foot:Vector3,lift:float,book:Dictionary,d:float,out:Dictionary):
    var pt=b.transform*(b.pose[joint]*foot)
    if lift>.008:
        book.erase(joint)
        return
    if joint in book:
        var err=pt-book[joint]
        out.slip+=Wild.pos(err).length()
        out.travel+=d
        out.samples+=1
        out.peak=maxf(out.peak,Wild.pos(err).length())
    book[joint]=pt

func pass_through(b:Beast,rate:int,step:float,bend:float,on:bool,run:float):
    b.relax()
    b.travelling=on
    b.walking=step
    b.run=run
    b.phase=.628
    var p=Vector2(-2.,1.6)
    var dt=1./rate
    var angle=.0
    var poses={}
    var out={"travel":.0,"slip":.0,"peak":.0,"samples":0}
    var d=dt*lerpf(2.22*step,5.018,run)
    var total=(Gait.distance(step,run) if on else lerpf(1.887,3.219,run))*b.r.length_factor
    for i in ceili(4.17*maxf(1.,run*1.631)*b.r.length_factor/d):
        angle+=bend*d
        p+=Wild.dir(angle)*d
        b.rotation.y=angle
        b.position=Wild.point(p)
        b.surface_y=b.position.y
        b.phase=fposmod(b.phase+d*TAU/total,TAU)
        b.animate(dt*i)
        for j in b.r.legs.size():
            var leg=b.r.legs[j]
            if leg.hand or leg.off:continue
            var c=Gait.cycle(b.r,j,b.phase,step,run)
            observe(b,Beast.TOE+j,leg.foot,c.y,poses,d,out)
        for slot in b.r.living:
            if not slot.has("chain") or not slot.chain.planted:continue
            var c=Gait.cycle(b.r,slot.ordinal,b.phase+slot.part.get("phase",.0),step,run)
            observe(b,slot.index+3,slot.toe,c.y,poses,d,out)
    if on:
        tracked+=out.samples
        b.air=.841
        b.animate(2.2*total/d*dt+.1)
        test(b.contact_patch.contacts.is_empty(),"takeoff release")
        b.air=.0
        b.walking=.0
        b.animate(.012)
        test(not b.contact_patch.live,"seek release")
    return out

func sample(id:String,form:Dictionary,rate:int):
    var b=rig(form)
    for trial in [["creep",.371,.0,.0],["turn",.84,.229,.0],["walk",1.,.0,.0],["sprint",1.,.044,1.]]:
        var mode=trial[0]
        var before=pass_through(b,rate,trial[1],trial[2],false,trial[3])
        var after=pass_through(b,rate,trial[1],trial[2],true,trial[3])
        var label="%s %s %d Hz "%[id,mode,rate]
        test(after.travel>.08,label+"support")
        var slip=after.slip/maxf(.001,after.travel)
        var old=before.slip/maxf(.001,before.travel)
        if not results.has(mode):results[mode]=[.0,.0,.0,0]
        results[mode][0]+=old
        results[mode][1]+=slip
        results[mode][2]=maxf(results[mode][2],slip)
        results[mode][3]+=1
        worst=maxf(worst,slip)
        if "--stats" in OS.get_cmdline_user_args():
            print(label," %.3f -> %.3f  peak %.3f"%[old,slip,after.peak])
        test(slip<=old+.046,label+"worse "+str(slip)+" vs "+str(old))
        test(slip<.14,label+"drift "+str(slip))
    b.free()

func _ready():
    for id in ["stalker","flint","piper","dust","veil"]:
        var a=Family.design(id)
        for rate in [24,60]:sample(id,a,rate)
    var attached=Family.design("littoral")
    var part=Design.ornament("strider",true,0)
    part.plant=true
    attached.decorations.append(part)
    sample("fitted",Design.clean(attached),30)
    var plated=Family.design("stalker")
    plated.form.feet="six"
    plated.gait="lumber"
    sample("hexapod",Design.clean(plated),30)
    for k in results:
        var row=results[k]
        print(k," %.4f -> %.4f  worst %.4f"%[row[0]/row[3],row[1]/row[3],row[2]])
    print("Samples ",tracked)
    print("Stance ",checks," checks, ",faults," failures")
    get_tree().quit(1 if faults else 0)

