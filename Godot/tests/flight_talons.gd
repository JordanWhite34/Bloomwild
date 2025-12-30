extends "res://tests/pastern.gd"
# Check native and hand-mounted wings with two, three and four toes.
# The same rest pose must survive every mesh level and portable export.
const Patrol=preload("res://simulation/soaring.gd")
const Anim=preload("res://actors/animation_data.gd")
var checked_mesh=0
var checked_joints=0
var low=1.
var worst=""
var folds=0

func sole(g:Dictionary,lod:int):
    var s=Sculpt.new()
    s.r=s.rig_only(g,lod)
    s.pads_for(0)
    s.pads_for(1)
    return s

func assess(id:String,digits:int,extreme:int):
    var g=Family.design("piper")
    var limb=g.joints[0]
    limb.sole="bird"
    limb.mode="walk"
    limb.digits=digits
    limb.nails=["natural","hook","short","bare"][extreme]
    if extreme>0:
        var pick=1 if extreme==1 else 2
        for k in ["pawSize","toeSpread","clawSize"]:
            g[k]=Wild.book.limits[k][pick]
        limb.turn=-.701 if extreme==1 else .829
        limb.paw=.451 if extreme==1 else 1.7
        limb.heelSpan=-.266 if extreme==1 else .658
        limb.base=-.208 if extreme==1 else .811
        limb.bow=.851 if extreme==1 else -.182
    g=Design.clean(g)
    var walker=Sculpt.new().rig_only(g,0)
    verify(walker.legs[0].shoe.first==-1 and walker.legs[1].shoe.first==-1,id+" terrestrial")
    var a=Beast.new(false)
    if extreme==3:
        g.decorations.append(Design.ornament("membrane",true,0))
        g=Design.clean(g)
    else:g.form.back="wings"
    a.g=g
    a.r=Sculpt.new().rig_only(g,0)
    a.browser.fit(a.r)
    a.pose.resize(Wild.BONE_NAMES.size()+a.r.joint_count)
    a.pose.fill(Transform3D.IDENTITY)
    var bones=Anim.new().skeleton(a.r)
    var joints={}
    for row in bones.joints:
        verify(not joints.has(row[0]),id+" exported once")
        joints[row[0]]=row
    for i in 2:
        var shoe=a.r.legs[i].shoe
        var start=shoe.first
        verify(start>=Wild.BONE_NAMES.size() and shoe.rays.size()==digits,id+" allocated")
        for j in digits:
            var k=start+2*j
            verify(joints.has(k) and joints.has(k+1) and joints[k][4]==18+i and joints[k+1][4]==k,id+" hierarchy")
    var leveled=[]
    for lod in 3:
        var s=sole(g,lod)
        leveled.append(s)
        verify(s.r.joint_count==a.r.joint_count,id+" rig across LOD")
        # Each digit keeps its original ankle weight. Nails must stay
        # rigidly attached to the last joint, even on the opposed toe.
        var ok=true
        var tag=["","_game","_light"][lod]
        var bio=Wild.mesh_data("fauna","sole_bird"+str(digits)+tag)
        var label=id+" "+tag
        for i in 2:
            var first=s.r.legs[i].shoe.first
            var index=i*(s.verts.size()/2)
            for j in bio.count:
                var v=4*(index+j)
                var bone1=s.bones[v]
                var bone2=s.bones[v+1]
                var old_ankle=1.-bio.joints[j].z
                var now_ankle=s.weights[v] if bone1==32+i else .0
                if absf(now_ankle-old_ankle)>.000005:ok=false
                var key=int(-1.-bio.joints[j].x)
                if key>=0 and bone2>=first and bone2 not in [first+2*key,first+2*key+1]:ok=false
                if not is_equal_approx(s.weights[v]+s.weights[v+1],1.):ok=false
            if limb.nails!="bare":
                var claw=Wild.mesh_data("fauna","ungual_bird"+str(digits)+tag)
                for j in claw.count:
                    var v=4*(index+bio.count+j)
                    var nail=first+2*int(j*digits/claw.count)+1
                    if s.bones[v]!=nail or s.bones[v+1]!=nail:ok=false
        verify(ok,label+" nail seats and weight")
    for p in 18:
        var phase=TAU*p/17.
        var t=3.1+.061*p
        a.phase=phase
        a.animation_phase=1.52+phase
        a.walking=1.
        a.run=1.
        a.lean=.14
        a.air=minf(smoothstep(1.,5.,p),1.-smoothstep(13.,17.,p))
        a.glide=p>=2 and p<=14
        a.wing_beat=.823
        a.braking=smoothstep(7.,12.,p)
        a.animate(t)
        var tuck=a.spread*a.air*(1.-a.braking)
        check_toes(a,id,tuck)
        if p in [2,4,5,7,10,11,12,15]:
            for m in leveled:check_mesh(a,m,id+"/"+str(m.lod)+"@"+str(p))
    # Patrol animation controls its own bank and flare. Check it on
    # this same edited rig, including the optional membrane sockets.
    a.relax()
    var patrol=Patrol.new()
    patrol.period=11.5
    patrol.routine="stoop"
    patrol.dip=.32
    patrol.beat_rate=4.89
    for time in [.7,5.77,10.23,11.26]:
        a.transform=Transform3D.IDENTITY
        a.lean=.0
        a.nod=.0
        patrol.age=time
        patrol.bank=.27 if time<10. else .0
        patrol.pitch=.11 if time<10. else -.22
        patrol.animate(a,time,.0)
        check_toes(a,id,1. if time<10.5 else .0)
    a.free()

func check_toes(a,id:String,tuck:float):
    for i in 2:
        var shoe=a.r.legs[i].shoe
        var parent=a.pose[18+i]
        for j in shoe.rays.size():
            var proximal=a.pose[shoe.first+2*j]
            var distal=a.pose[shoe.first+2*j+1]
            var base=shoe.rays[j][0]
            var middle=shoe.rays[j][1]
            var tip=shoe.rays[j][3]
            var gap=(parent*base).distance_to(proximal*base)
            var gap2=(proximal*middle).distance_to(distal*middle)
            verify(gap<.00004 and gap2<.00004,id+" anchored")
            verify(absf(proximal.basis.determinant()-1.)<.00007 and absf(distal.basis.determinant()-1.)<.00007,id+" shaft length")
            if tuck<=.0001:verify(parent==proximal and parent==distal,id+" unmodified walking toes")
            if tuck>=.94:verify((parent*tip).distance_to(distal*tip)>.0021,id+" articulates")
            checked_joints+=2

func check_mesh(a,s,label:String):
    var ps=PackedVector3Array()
    var ns=PackedVector3Array()
    for i in s.verts.size():
        var p:Vector3=s.verts[i]
        var n:Vector3=s.normals[i]
        var a1:Transform3D=a.pose[s.bones[4*i]]
        var b1:Transform3D=a.pose[s.bones[4*i+1]]
        var w:float=s.weights[4*i+1]
        ps.append((a1*p).lerp(b1*p,w))
        ns.append((a1.basis*n).lerp(b1.basis*n,w).normalized())
    var invalid=0
    var min_dot=1.
    for i in range(0,s.indices.size(),3):
        var j=s.indices[i]
        var k=s.indices[i+1]
        var m=s.indices[i+2]
        var n=(ps[m]-ps[j]).cross(ps[k]-ps[j]).normalized()
        var score=n.dot((ns[j]+ns[k]+ns[m]).normalized())
        if score<.0 or not is_finite(score):invalid+=1
        min_dot=minf(min_dot,score)
    if min_dot<low:low=min_dot;worst=label
    folds+=invalid
    checked_mesh+=1
    tested+=s.indices.size()/3
    verify(invalid==0,label+" bad faces "+str(invalid)+", min "+str(min_dot))

func _ready():
    for n in [2,3,4]:
        for i in 4:
            if "small" in args and i>0:continue
            var id=str(n)+"x"+str(i)
            if "only" in args and not id in args:continue
            assess(id,n,i)
    print("Toe flexion ",passed," checks, ",tested," skin triangles, ",folds," reversed. Worst ",low," @ ",worst)
    print("Articulation ",checked_joints," joint poses, ",checked_mesh," skins, ",failures," failures")
    get_tree().quit(1 if failures else 0)
