extends RefCounted

# Sample the very same animator and joint coordinates as the displayed
# model. No meshes, textures or actors are loaded into the world.
const Beast=preload("res://actors/beast.gd")
const Gait=Beast.Gait
const Joints=preload("res://simulation/appendages.gd")
const SAMPLES=36
var rows=[]
var support=0.
var total=0
var minimum=0
var longest=.0
var peak=.0
var average=.0
var pair_count=0
var peak_at=.0
var worst=""
var limb_length=1.
var flight=0.

func setup(rig):
    rows.clear()
    pair_count=0
    var total_span=.0
    for i in rig.legs.size():
        var leg=rig.legs[i]
        if leg.off or leg.hand:continue
        if leg.side<0:pair_count+=1
        var pair=Joints.index(i/2,rig.legs.size()==6)
        var label=Joints.BANDS[pair]+(" L" if leg.side<0 else " R")
        var joints=[leg.hip,leg.knee,leg.heel,leg.foot]
        var roots=[Beast.UPPER+i,Beast.LOWER+i,Beast.ANKLE+i,Beast.TOE+i]
        register(label,joints,roots,i,.0,pair)
        total_span+=leg.span
    var fit=0
    for slot in rig.living:
        if not slot.has("chain") or not slot.chain.planted:continue
        var root=slot.chain.root
        var pts=slot.chain.points
        fit+=1
        var label="Extra %d"%fit
        register(label,pts,[root,root+1,root+2,root+3],slot.ordinal,slot.part.get("phase",.0),3+fit)
        for j in 3:total_span+=pts[j].distance_to(pts[j+1])
    limb_length=total_span/maxi(rows.size(),1)
    total=rows.size()

func register(label:String,p,roots:Array,index:int,offset:float,pair:int):
    var rest=Vector3.ZERO
    for j in 3:rest[j]=maxf(.001,p[j].distance_to(p[j+1]))
    rows.append({"label":label,"rest":rest,"p":p,"bones":roots,"index":index,"offset":offset,
        "pair":pair,"touch":PackedByteArray(),"curve":PackedVector3Array(),"worst":.0,"floor":.0,"top":.0})

func measure(actor,run:float,n:int=SAMPLES):
    var rig=actor.r
    peak=.0
    peak_at=.0
    average=.0
    support=.0
    minimum=rows.size()
    worst=""
    flight=.0
    longest=Gait.distance(1.,run)*rig.length_factor
    for entry in rows:
        entry.touch.clear()
        entry.curve.clear()
        entry.worst=.0
        entry.floor=10.
        entry.top=-10.
    actor.relax()
    actor.run=run
    actor.walking=1.
    for j in n:
        var t=j/float(n)
        actor.phase=TAU*t
        actor.animate(t/(1.+run))
        var count=0
        for entry in rows:
            var lift=Gait.cycle(rig,entry.index,actor.phase+entry.offset,1.,run).y
            var landed=lift<.005
            entry.touch.append(int(landed))
            if landed:count+=1
            var v:Vector3=actor.pose[entry.bones[0]]*entry.p[0]
            var extension=.0
            for k in 3:
                var q:Vector3=actor.pose[entry.bones[k+1]]*entry.p[k+1]
                extension=maxf(extension,absf(q.distance_to(v)/entry.rest[k]-1.))
                v=q
            entry.curve.append(v)
            entry.floor=minf(entry.floor,v.y)
            entry.top=maxf(entry.top,v.y)
            entry.worst=maxf(entry.worst,extension)
            average+=extension
            if extension>peak:
                peak=extension
                worst=entry.label
                peak_at=t
        if count==0:flight+=1./n
        minimum=mini(minimum,count)
        support+=count/float(n)
    average/=maxi(1,rows.size()*n)

func observer(rig)->Beast:
    var actor=Beast.new(false)
    actor.r=rig
    actor.g=rig.g
    actor.browser.fit(rig)
    for i in rig.joint_count:actor.pose.append(Transform3D.IDENTITY)
    return actor

# Preserve the creature's style, order and timing. Change the reach
# and crouch only when sampled poses show an actual extension issue.
func fit(source:Dictionary,rig)->Dictionary:
    if rows.is_empty():return {}
    var actor=observer(rig)
    var best={}
    var result={}
    for trial in [Vector2.ZERO,Vector2(-.09,.0),Vector2(.0,.046),Vector2(-.13,.052),
                  Vector2(-.18,.076),Vector2(-.246,.08),Vector2(-.303,.12)]:
        var draft=source.duplicate()
        var data=source.get("motion",{}).duplicate()
        data.step=data.get("step",1.)+trial.x
        data.drop=data.get("drop",.0)+trial.y
        Gait.store(draft,data)
        rig.set_timing(draft)
        var ceiling=.0
        var mean=.0
        for pace in [.0,.53,1.]:
            measure(actor,pace,24)
            ceiling=maxf(ceiling,peak)
            mean+=average/3.
        var cost=mean*3.+ceiling+.101*trial.length()
        if not best or cost<best.cost:
            best={"cost":cost,"peak":ceiling}
            result=draft
        if trial==Vector2.ZERO and ceiling<=.045:break
        if ceiling<=.016:break
    rig.set_timing(source)
    actor.free()
    return result
