extends "res://tests/stance.gd"
const Plans=preload("res://simulation/templates.gd")
const PATHS=[
    [Vector2(-13.12,1.61),-.476], [Vector2(-13.12,1.61),.1746],
    [Vector2(-19.22,18.04),-.964], [Vector2(34.61,31.48),1.867],
    [Vector2(65.57,68.12),-2.12], [Vector2(36.23,-21.1),2.17],
    [Vector2(-23.67,80.77),-1.02], [Vector2(-81.02,65.83),.36]
]
var samples=0
var bad=0
var deep=0
var root_worst=.0
var worst_site=""
var worst_part=.0
var tail_total=.0
var curve_shift=.0

func report(animal:Beast,id:String):
    var line=[]
    if animal.r.caudal.stub:return
    var count=0
    var under=0
    var buried=0
    var amount=.0
    var peak=.0
    var cut=.0
    var top=.0
    var at=.0
    var dot_at=Vector2.ZERO
    for j in range(1,28):
        var t=j/28.
        var bind=animal.r.binding("tail",1.-t/.931)
        for spin in [PI-.66,PI,PI+.66]:
            line.append([animal.r.caudal.surface(t,spin),bind,t])
    if "--detail" in OS.get_cmdline_user_args():
        print(id," rest ",animal.r.tail," creeping ",animal.r.creeping," curve ",animal.r.caudal.kind)
        var summary="floor:"
        for j in range(11):summary+=" %.3f"%animal.r.point_on("body",.1*j,PI).y
        for j in range(11):summary+=" %.3f"%animal.r.caudal.surface(.1*j,PI).y
        print(summary)
    var hit=false
    var near=0
    var local_peak=.0
    var worst_limb=.0
    var floor_peak=.0
    animal.ground_enabled=false
    for k in 32:
        animal.walking=1.
        animal.phase=TAU*k/32.
        animal.run=k/32.
        animal.animate(k*.027)
        for sample in line:floor_peak=maxf(floor_peak,-animal.bound(sample[0],sample[1]).y)
    test(floor_peak<.045,id+" studio clearance "+str(floor_peak))
    animal.ground_enabled=true
    animal.travelling=true
    for transect in PATHS:
        var p=transect[0]
        var yaw=transect[1]
        var prev=Vector3.ZERO
        for k in 36:
            var f=float(k)/36.
            var turn=yaw+f*.14
            animal.rotation.y=turn
            animal.position=Wild.point(p)
            animal.surface_y=animal.position.y
            animal.walking=minf(k/4.,1.)
            animal.run=smoothstep(.4,.87,f)
            animal.phase=f*TAU*2.
            animal.animate(f*.98)
            var end=animal.pose[animal.TIP]*animal.r.tail[3]
            if k>0:curve_shift=maxf(curve_shift,end.distance_to(prev)/animal.r.caudal.length)
            prev=end
            for sample in line:
                var pt=animal.bound(sample[0],sample[1])
                var gap=animal.ground_at(pt)-pt.y
                if not is_finite(gap):faults+=1;continue
                if sample[2]<.219:
                    root_worst=maxf(root_worst,gap)
                    top=maxf(top,gap)
                count+=1
                if gap>.04:
                    amount+=gap
                    under+=1
                    if gap>.157:buried+=1
                    if gap>peak:peak=gap;at=sample[2];dot_at=p
                if sample[2]>.255 and gap>cut:
                    cut=gap
                    worst_limb=sample[2]
                if transect==PATHS[0] or transect==PATHS[1]:local_peak=maxf(local_peak,gap)
                if gap>-.043:near+=1
            for j in 3:
                var joint=[animal.TAIL,animal.MID,animal.TIP][j]
                var x=animal.r.tail[j]
                var y=animal.r.tail[j+1]
                var bridge=animal.pose[joint].basis*(y-x)
                var ratio=bridge.length()/x.distance_to(y)
                if absf(ratio-1.)>.079:hit=true
            p+=Wild.dir(turn)*.096
    test(not hit,id+" inextensible tail")
    if peak>worst:
        worst=peak
        worst_site=id+" at "+str(dot_at)+" station "+str(at)
    tail_total+=amount
    bad+=under
    samples+=count
    deep+=buried
    worst_part=maxf(worst_part,cut)
    print("%s penetration %d deep %d gap %.3f root %.3f end %.3f at %.2f river %.3f near %d studio %.3f" % [id,under,buried,peak,top,cut,worst_limb,local_peak,near,floor_peak])

func _ready():
    var args=OS.get_cmdline_user_args()
    for id in Wild.book.species+Plans.profiles()+["ridgeback"]:
        if "--some" in args and id not in args:continue
        var specimen=rig(Plans.sculpt(id))
        report(specimen,id)
        specimen.free()
    test(deep==0,"deep intersections")
    test(bad<=samples*.0002,"contact tolerance")
    test(curve_shift<.37,"tip displacement")
    print("Worst site ",worst_site," peak ",worst," tail ",worst_part," root ",root_worst," shift ",curve_shift)
    print("Tail contact %d samples, %d penetration, %d deep, %.3f summed penetration, %d failures" % [samples,bad,deep,tail_total,faults])
    get_tree().quit(1 if faults else 0)

