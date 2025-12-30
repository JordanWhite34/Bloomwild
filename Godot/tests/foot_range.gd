extends "res://tests/stance.gd"
const Templates=preload("res://simulation/templates.gd")
const Joint=preload("res://simulation/appendages.gd")
var stream
var maximum=.0
var sum=.0
var events=0
var over=0

func measure(name_id:String,g:Dictionary):
    var animal=rig(g)
    animal.ground_enabled=false
    var r=animal.r
    if r.creeping:
        animal.free()
        return
    var extreme=name_id.begins_with("stress")
    var worst_step=.0
    var previous={}
    var peaks=[]
    var average=[]
    for i in r.legs.size():peaks.append(0.);average.append(0.)
    for m in [0.,.27,.8,1.]:
        previous.clear()
        for phase in 48:
            animal.walking=1.
            animal.run=m
            animal.phase=TAU*phase/48.
            animal.animate(.02*phase)
            for i in r.legs.size():
                var leg=r.legs[i]
                if leg.off or leg.hand:continue
                var stretch=Vector3(animal.pose[Beast.UPPER+i].basis.determinant(),animal.pose[Beast.LOWER+i].basis.determinant(),animal.pose[Beast.ANKLE+i].basis.determinant())
                var error=(stretch-Vector3.ONE).abs()
                var delta=error[error.max_axis_index()]
                var hip=animal.pose[Beast.UPPER+i]*leg.hip
                var knee=animal.pose[Beast.LOWER+i]*leg.knee
                var heel=animal.pose[Beast.ANKLE+i]*leg.heel
                var toe=animal.pose[Beast.TOE+i]*leg.foot
                var rest=leg.upper+leg.lower+leg.heel.distance_to(leg.foot)
                var relative=hip.distance_to(toe)/rest
                if i in previous:
                    var shift=previous[i].distance_to(knee)/rest
                    worst_step=maxf(worst_step,shift)
                previous[i]=knee
                if not stretch.is_finite() or not delta<(.12 if extreme else .051):
                    test(false,"Length change %s %s %s"%[name_id,i,delta])
                else:checks+=1
                peaks[i]=maxf(peaks[i],delta)
                average[i]+=delta/192.
                maximum=maxf(maximum,delta)
                sum+=delta
                events+=1
                if delta>.16:over+=1
                var knee_angle=rad_to_deg((hip-knee).angle_to(heel-knee))
                var ankle_angle=rad_to_deg((knee-heel).angle_to(toe-heel))
                if stream:
                    stream.store_csv_line(PackedStringArray([name_id,g.gait,i,m,phase,stretch.x,stretch.y,stretch.z,relative,rest,knee_angle,ankle_angle,hip.z-toe.z,(heel.y-toe.y),leg.hip.y,leg.foot.y,r.length_factor,hip.x,hip.y,hip.z,knee.x,knee.y,knee.z,heel.x,heel.y,heel.z,toe.x,toe.y,toe.z]))
    test(worst_step<(.31 if extreme else .16),name_id+" knee continuity "+str(worst_step))
    if stream:print(name_id,"   ",g.gait,"   max ",Vector3(peaks[0],peaks[2],peaks[4] if peaks.size()>4 else .0), "   mean ",Vector3(average[0],average[2],average[4] if peaks.size()>4 else .0))
    animal.free()

func _ready():
    for opt in OS.get_cmdline_user_args():
        if opt.begins_with("path="):
            stream=FileAccess.open(opt.substr(5),FileAccess.WRITE)
            stream.store_line("id,gait,leg,run,phase,hip,knee,hock,reach,span,knee_angle,ankle_angle,front,height,seat,foot,stride,h1,h2,h3,k1,k2,k3,a1,a2,a3,t1,t2,t3")
    for id in Wild.book.species+Templates.profiles()+["ridgeback"]:
        measure(id,Templates.sculpt(id))
    var rng=RandomNumberGenerator.new()
    rng.seed=96711
    var all=Templates.profiles()
    for i in (0 if "--stock" in OS.get_cmdline_user_args() else 100):
        var g=Templates.sculpt(all[i%all.size()])
        for k in ["frontLength","backLength","stance","legAngle","hock"]:
            g[k]*=rng.randf_range(.53,1.66)
        for j in g.joints:
            for k in ["mount","seat","heel","lift","bend","ankle","reach","bow","base"]:
                var range_j=Joint.RANGES[k]
                j[k]=rng.randf_range(range_j[1],range_j[2])
        measure("stress"+str(i),Design.clean(g))
    print("Foot range ",events," motions, ",maximum," peak, ",sum/events," mean, ",over," above 1.16")
    if stream:stream.close()
    test(events>=25000,"all species")
    test(sum/events<.001,"stable length")
    print("Foot dynamics ",checks," checks, ",faults," failures")
    get_tree().quit(1 if faults else 0)
