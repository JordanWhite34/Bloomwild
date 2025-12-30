extends Node
const Beast=preload("res://actors/beast.gd")
const Sculpt=preload("res://actors/sculpt.gd")
const Design=preload("res://simulation/designs.gd")
const Colossus=preload("res://actors/colossus.gd")
var passed=0
var failures=0
var args=OS.get_cmdline_user_args()

# Check deformed faces against the normals the shader will receive.
# Count a reversal only in the tested pose, never from a screenshot.
var poses=0
var tested=0
var exercised=0
var largest=0
var severe=0

func verify(ok:bool,why:String):
    passed+=1
    if ok:return
    failures+=1
    if failures<17:push_error("Leg flexion "+why)

func inspect(g:Dictionary,label:String,level:int=0):
    if "only" in args and not label in args:return
    var a=Beast.new(false)
    add_child(a)
    var builder=Sculpt.new()
    var model=Design.clean(g)
    a.g=model
    a.r=Sculpt.Physique.new(model)
    a.browser.fit(a.r)
    a.pose.resize(Wild.BONE_NAMES.size()+a.r.joint_count)
    a.pose.fill(Transform3D.IDENTITY)
    builder.g=model
    builder.r=a.r
    builder.f=a.r.form
    builder.lod=level
    builder.trunk()
    for limb in range(0,a.r.legs.size(),2 if "one-side" in args else 1):
        if a.r.legs[limb].off:continue
        check_leg(a,builder,label+"_"+str(limb),limb)
    a.free()

func check_leg(a,builder,label:String,limb:int):
    var level=builder.lod
    var marker=builder.surfaces.size()
    builder.leg(limb)
    var check=builder.surfaces[marker]
    var player=label.begins_with("starter")
    exercised+=1
    var n=check.columns
    var rows=(check.end-check.begin)/n
    var v=builder.verts
    var bones=builder.bones
    var weights=builder.weights
    var normals=builder.normals
    var tex=builder.atlas
    var leg=a.r.legs[limb]
    if "debug" in args:
        print(label,"  Hip ",leg.hip," knee ",leg.knee," heel ",leg.heel," side ",leg.side,"  foot ",leg.foot)
        print("rows ",rows," n ",n," metres ",leg.upper,"  ",leg.lower)
    var lowest=1.
    var worst=1.
    var deep=0
    var bad=0
    var peak=-1
    var at_worst=0
    var chunks=n/2 if leg.side<0 else 0
    var standard=0
    var n_terrain=0
    var reversed=0
    # Double the sample rate and move the whole sequence between the
    # usual poses. Short instants of compression are easy to miss.
    var alternate:bool="alternate" in args
    var cycle:=48 if alternate else 24
    var bank:=6 if player and level==0 and not alternate else 0
    for k in range(-1,cycle+bank):
        poses+=1
        a.ground_enabled=k>=cycle
        if a.ground_enabled:
            var distance=float(k-24)
            a.position=Vector3(-12.32+distance*1.34,0.,1.81+distance*.46)
            a.surface_y=Wild.height(a.position.x,a.position.z)
            a.rotation.y=.4*distance
            n_terrain+=1
        a.walking=1. if k>=0 else .0
        var sample:float=(k+.5)*.5 if alternate else float(k)
        a.phase=TAU*sample/12.
        a.run=1. if sample>=12. else .0
        a.animate(1.82+sample*.08)
        var posed=PackedVector3Array()
        var rotated=PackedVector3Array()
        for i in range(check.begin,check.end):
            var b:int=bones[i*4]
            var c:int=bones[i*4+1]
            var w:float=weights[i*4+1]
            var t:Transform3D=a.pose[b]
            var u:Transform3D=a.pose[c]
            posed.append((t*v[i]).lerp(u*v[i],w))
            rotated.append((t.basis*normals[i]).lerp(u.basis*normals[i],w).normalized())
        var bad_band=PackedInt32Array()
        bad_band.resize(6)
        var problem=0
        var harsh=0
        var valid=true
        var deep_before=deep
        for j in range(1,rows-2):
            var min_t=1.
            var min_cos=1.
            var az=0
            var pitch=.0
            for h in n:
                var i=j*n+h
                var p=posed[i]
                var u=(p-posed[i-n]).normalized()
                var w=(posed[i+n]-p).normalized()
                var bend=u.dot(w)
                min_t=minf(min_t,bend)
                var normal=(posed[j*n+(h+1)%n]-p).cross(w).normalized()
                var agreement=normal.dot(rotated[i])
                if not is_finite(agreement) or not is_finite(bend):valid=false
                if agreement<min_cos:min_cos=agreement;az=h;pitch=bend
                if agreement<.0:
                    problem+=1
                    var skin_t=tex[(check.begin+j*n)*4]
                    bad_band[0 if skin_t<.202 else 1 if skin_t<.327 else 2 if skin_t<.47 else 3 if skin_t<.565 else 4 if skin_t<.777 else 5]+=1
                if agreement<-.2:deep+=1
                if bend<.2:harsh+=1
            if min_t<lowest:lowest=min_t
            if min_cos<worst:worst=min_cos;at_worst=j
            var b=check.begin+j*n+chunks
            if "detail" in args and k==int(args[-1]):
                var side=posed[j*n+chunks]
                var back=posed[j*n+3*n/4]
                print("%2d %.4f  %2d → %2d  %.2f  (%.3f, %.3f, %.3f)   (%.3f, %.3f)   arc %.3f  norm %.3f in %2d (%.3f)"%[j,tex[b*4],bones[b*4],bones[b*4+1],weights[b*4+1],side.x,side.y,side.z,back.y,back.z,min_t,min_cos,az,pitch])
        var sample_size=(rows-3)*n
        var label_pose=label+" L"+str(level)+" pose "+str(k)
        tested+=sample_size
        var limit=ceili((.012 if player and k<cycle else .031)*sample_size)
        verify(valid,label_pose+" is finite")
        verify(problem<=limit,label_pose+" reversed "+str(problem)+"/"+str(sample_size))
        if k==-1:verify(deep<=2,label_pose+" standing skin "+str(deep))
        if k<cycle:
            standard+=deep-deep_before
        else:
            reversed+=deep-deep_before
        bad+=problem
        peak=maxi(peak,problem)
        if "debug" in args:
            var s0=a.pose[6+limb]*leg.hip
            var s1=a.pose[6+limb]*leg.knee
            var s2=a.pose[12+limb]*leg.heel
            var s3=a.pose[32+limb]*leg.foot
            var flex=rad_to_deg((s1-s0).angle_to(s2-s1))
            var stiff=rad_to_deg((s2-s1).angle_to(s3-s2))
            print("k ",k," inverted ",problem," corner ",harsh," bands ",bad_band,"   %3.0f %3.0f"%[flex,stiff])
    if player:
        verify(standard==0,label+" severe in the gait cycle "+str(standard))
        if bank:verify(n_terrain==6 and reversed<68,label+" riverbank "+str(reversed))
    else:
        verify(standard<=ceil(25*(rows-3)*n*.002),label+" repeated reversals "+str(standard))
    severe+=deep
    largest=maxi(peak,largest)
    if "debug" in args:print("Leg ",label," lod ",level," inverted ",bad," deep ",deep," peak ",peak," lowest %.2f worst %.2f at "%[lowest,worst],at_worst)

func _ready():
    if "coarse" in args:
        for level in [1,2]:
            inspect(Wild.book.base,"starter",level)
            for id in Wild.book.bestiary:
                inspect(Wild.book.bestiary[id].look,id,level)
            inspect(Colossus.genome(),"epic",level)
        if not "only" in args:verify(exercised>68 and tested>300000,"coarse coverage")
        finish()
        return
    inspect(Wild.book.base,"starter")
    if not "short" in args:
        if not "alternate" in args:
            inspect(Wild.book.base,"starter",1)
            inspect(Wild.book.base,"starter",2)
        for id in Wild.book.bestiary:
            inspect(Wild.book.bestiary[id].look,id)
        inspect(Colossus.genome(),"epic")
    if not "only" in args and not "short" in args:verify(exercised>34 and tested>1200000,"coverage")
    finish()

func finish():
    if "exact" in args:verify(largest==0,"face reversals in strict mode")
    print("Surfaces ",exercised,", posed legs ",poses,", face-normal pairs ",tested,", largest reversal count per pose ",largest,", severe total ",severe)
    print("Leg flexion ",passed," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)
