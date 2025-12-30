extends Node
const Beast=preload("res://actors/beast.gd")
const Plans=preload("res://simulation/templates.gd")
const Shape=preload("res://actors/physique.gd")
const Tissue=preload("res://actors/larynx.gd")
const Mixer=preload("res://simulation/inheritance.gd")
const Design=preload("res://simulation/designs.gd")
const Profiles=preload("res://sound/call.gd")
var tests=0
var fails=0
var peak=.0
var defects=0
var evaluated=0
var maximum=.0
var modes=["rest","call","bend","bite","child","glance"]
var sums={}
var labels={}
const SPAN=32
const LENGTH=38
const START=7
const STOP=33

func check(pass_:bool,name:String):
    tests+=1
    if pass_:return
    fails+=1
    if fails<=16:push_error("Voicebox "+name)

func motion(g:Dictionary,name:String,high:bool,full:bool):
    var a=Beast.new(false)
    a.g=g
    var r=Shape.new(g)
    a.r=r
    a.browser.fit(r)
    for k in r.joint_count:a.pose.append(Transform3D.IDENTITY)
    a.ground_enabled=false
    var sites=PackedVector3Array()
    var weights=PackedVector3Array()
    var expected=PackedVector3Array()
    var deformed=PackedVector3Array()
    for j in range(START,STOP+1):
        var t=float(j)/LENGTH
        for i in SPAN+1:
            var angle=(float(i)/SPAN-.5)*PI+PI
            var p=r.point_on("neck",t,angle)
            var bone=r.binding("neck",t,angle)
            sites.append(p)
            weights.append(bone)
            check(p.is_finite() and bone.is_finite() and bone.z>=-.0001 and bone.z<=1.0001,name+" site")
            var here=sites.size()-1
            if j>START and i>0:
                var prev=here-SPAN-1
                var tri=(p-sites[prev]).cross(p-sites[here-1]).normalized()
                expected.append(tri)
    deformed.resize(sites.size())
    var rest_val=.0
    for mode in (modes if full else ["rest","call","child"]):
        var voiced=mode in ["call","bend","child"]
        a.call_amt=1. if voiced else .0
        a.bite=.961 if mode=="bite" else .0
        a.glance=.641 if mode=="bend" or mode=="glance" else .0
        a.juvenile=.886 if mode=="child" else .0
        a.animate(.417)
        for id in [70,71,72]:
            check(a.pose[id].is_finite() and a.pose[id].basis.determinant()>.046,name+" transform "+str(id))
        var probe=sites[(20-START)*(SPAN+1)+SPAN/2]
        var move=(a.pose[31].affine_inverse()*(a.pose[70]*probe)).y
        if mode=="rest":rest_val=move
        elif mode=="call":
            check(move<=rest_val+.0004,name+" sac direction")
            if g.airSac>.17 and not r.creeping:
                check(rest_val-move>r.hyoid.capacity*.16,name+" expansion")
            maximum=maxf(maximum,rest_val-move)
        var count=0
        var order=0
        var angle=.0
        var worst_j=0
        var worst_i=0
        var severe=0
        var sum=0.
        for i in sites.size():deformed[i]=a.bound(sites[i],weights[i])
        var orientation=a.pose[31].basis
        for j in range(START+1,STOP+1):
            var base=(j-START)*(SPAN+1)
            for i in range(1,SPAN+1):
                var ix=i+base
                var back=ix-SPAN-1
                var edge=deformed[ix]-deformed[back]
                var normal=edge.cross(deformed[ix]-deformed[ix-1]).normalized()
                var alignment=normal.dot((orientation*expected[order]).normalized())
                if alignment<=.0:count+=1
                if alignment<=-.25:severe+=1
                order+=1
                if j<START+2:continue
                var degrees=rad_to_deg(edge.angle_to(deformed[back]-deformed[back-SPAN-1]))
                if degrees>angle:
                    angle=degrees
                    worst_j=j;worst_i=i
                if i==SPAN/2:sum+=degrees
        if count and "--report" in OS.get_cmdline_user_args():
            print("Issue ",name," ",mode," faces ",count," severe ",severe," angle ",snappedf(angle,.1)," at ",worst_j," ",worst_i)
        var prefix="custom" if high else "native"
        if mode in ["call","child","bend"]:prefix+=" voice"
        elif mode=="rest":prefix+=" idle"
        else:prefix+=" jaw"
        if not prefix in sums:sums[prefix]=[0,.0,0,0.,0,0]
        var row=sums[prefix]
        if angle>row[1]:
            labels[prefix]=[name,mode,worst_j,worst_i]
            row[1]=angle
        row[0]+=count
        row[2]+=order
        row[3]+=sum
        row[4]+=1
        row[5]+=severe
        evaluated+=order
        check(count==0,"%s %s flipped %d throat faces"%[name,mode,count])
        check(angle<(78. if high else 62.),name+" "+mode+" collar shape")
        defects+=count
        peak=maxf(peak,angle)
    a.free()

func transfer():
    var source=Plans.sculpt("stalker")
    var voice=source.duplicate(true)
    for j in Tissue.KEYS.size():voice[Tissue.KEYS[j]]=1.
    var hybrid=Mixer.weave(source,voice,{"mouth":1.})
    for key in Tissue.KEYS.slice(0,3):check(hybrid[key]==1.,"inherit "+key)
    check(hybrid.nostrilFlare==source.nostrilFlare,"nose unaffected")
    hybrid=Mixer.weave(source,voice,{"senses":1.})
    check(hybrid.nostrilFlare==1.,"muscular nostrils")
    check(hybrid.airSac==source.airSac,"unchanged throat")
    var roundtrip=Design.clean(JSON.parse_string(JSON.stringify(voice)))
    for key in Tissue.KEYS:check(roundtrip[key]==1.,"retain "+key)
    voice.airSac=-10.
    voice.nostrilFlare=INF
    voice.dewlap=9.
    voice.gularColor={"turn":62.}
    var ok=Design.clean(voice)
    check(ok.airSac==.0 and ok.dewlap==1.,"clamp")
    check(is_finite(ok.nostrilFlare) and is_finite(ok.gularColor),"finite")
    var a=source.duplicate(true)
    var b=source.duplicate(true)
    a.airSac=.0;b.airSac=1.
    var hi=Profiles.character(a)
    var lo=Profiles.character(b)
    check(hi.pitch>lo.pitch*1.09 and hi.layer_pitch>lo.layer_pitch*1.11,"resonance")

func _ready():
    if not Wild.test_run:get_tree().quit(1);return
    transfer()
    var args=OS.get_cmdline_user_args()
    var short="--short" in args
    var chosen=["stalker","piper","runner","glint","warden","scoria","redwind","ridgeback"] if short else Plans.profiles()+Wild.book.species+["ridgeback"]
    for id in chosen:
        var skin=Plans.sculpt(id)
        motion(skin,id,false,true)
        var g=skin.duplicate(true)
        g.dewlap=1.;g.airSac=1.;g.nostrilFlare=1.
        motion(g,id+"/full",true,false)
    for id in ["stalker","piper","runner","glint","warden","ridgeback"]:
        var start=Plans.sculpt(id)
        for trial in (3 if short else 12):
            var g=start.duplicate(true)
            for key in ["neck","throat","reachHead","liftHead","head","skullWidth","bulk"]:
                var v=trial%2 if key in ["head","skullWidth","bulk"] else (trial>>1)%2 if key in ["neck","reachHead"] else (trial>>2)%2
                var dest=g.form if key in g.form else g
                if key in Wild.book.limits:dest[key]=Wild.book.limits[key][v+1]
            g.dewlap=1. if trial<8 else .0
            g.airSac=1.
            motion(g,id+" /"+str(trial),true,false)
    for label in sums:
        var d=sums[label]
        print(label," reversed ",d[0],"/",d[2]," severe ",d[5]," | max ° ",snappedf(d[1],.01)," at ",labels[label]," | meridian ",snappedf(d[3]/d[4],.1))
    print("Throat total ",defects," / ",evaluated," max excursion ",snappedf(maximum,.001)," m")
    print("Voicebox ",tests," checks, ",fails," failures")
    get_tree().quit(1 if fails else 0)

