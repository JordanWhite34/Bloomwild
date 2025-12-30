extends RefCounted
# One rig description for the Blender library and the GLB saved by
# individual players. Pivots and joints are in rest-space metres.
const Sculpt=preload("res://actors/sculpt.gd")

func vec(a:Vector3)->Array:
    return [a.x,a.y,a.z]

func skeleton(r)->Dictionary:
    var g=r.g
    var frame={"g":g,"Z":r.half,"slope":r.slope,"legs":[],"joints":[]}
    var throat=r.hyoid
    add_joint(frame.joints,throat.HYOID,"Hyoid",throat.pivot,throat.pivot+Vector3.UP*.121,31)
    for j in 2:
        var base=throat.alae[j]
        add_joint(frame.joints,throat.ALAR+j,"Naris L" if j==0 else "Naris R",base,base+Vector3.UP*.037,1)
    for wing in r.patagia:wing_joints(frame.joints,wing,30)
    for field in ["head","eyes","neck","jaw","core"]:frame[field]=vec(r.get(field))
    for field in ["wings","rostral_bones","ears","tail"]:
        frame[field]=[]
        for point in r.get(field):frame[field].append(vec(point))
    frame.orbits=[]
    for eye in r.orbits:
        frame.orbits.append({"bone":eye.bone,"center":vec(eye.center),"pupil":vec(eye.pupil),"axis":vec(eye.axis.z)})
    for limb in r.legs:
        var ankle=18+frame.legs.size()
        if limb.has("fingers"):
            fingers(frame.joints,limb.fingers,ankle,limb.palm,limb.knuckle)
        if limb.has("shoe"):
            for k in limb.shoe.rays.size():
                var ray=limb.shoe.rays[k]
                var b=limb.shoe.first+2*k
                add_joint(frame.joints,b,"Toe",ray[0],ray[1],ankle)
                add_joint(frame.joints,b+1,"Claw",ray[1],ray[3],b)
        frame.legs.append({"side":limb.side,"rear":limb.rear,"hand":limb.hand,"off":limb.off,"hip":vec(limb.hip),
            "knee":vec(limb.knee),"heel":vec(limb.heel),"foot":vec(limb.foot)})
    for item in r.living:attachment(frame.joints,item)
    return frame

static func gallery_pose(performer,i:int):
    var g=performer.g
    var t=i/24.
    performer.phase=(5.*smoothstep(.74,3.54,t)-.11)*TAU
    performer.walking=smoothstep(.73,1.25,t)*(1.-smoothstep(3.09,3.62,t))
    performer.run=smoothstep(2.38,2.92,t)
    performer.call_amt=pow(maxf(.0,sin((t-.096)*3.8)),2.) if t<.96 else .0
    performer.bite=pow(maxf(.0,sin((t-3.54)*7.)),2.) if t>3.54 else .0
    performer.glance=.317*sin(t*PI)
    performer.glide=i>=55 and i<=82 and g.form.back=="wings"
    performer.animate(t)

# Four full strokes form a seamless cycle at 24 fps. The stride clock
# advances independently of the smaller respiration and attention cycle.
# Frame 96 duplicates frame zero for viewers that interpolate at the seam.
static func swim_pose(performer,i:int):
    var a=TAU*(i%96)/96.
    performer.swimming=true
    performer.travelling=true
    performer.wetness=1.
    performer.phase=4.*a-.45*sin(a-.021)
    performer.walking=.831+.16*sin(a-.61)
    performer.run=.133+.115*sin(a+.12)
    performer.glance=.126*sin(a+.541)
    performer.nod=.047*cos(2.*a-.21)
    performer.animate(2.491+.514*sin(a-.41)+.047*sin(3.*a))

# Each variable-length chain carries its Godot joint index, neutral pivot
# and parent. These are the same frames that animate the in-world mesh.
func add_joint(rows:Array,id:int,title:String,a:Vector3,b:Vector3,parent:int):
    rows.append([id,title+"."+str(id),vec(a),vec(b),parent])

func fingers(rows:Array,index:int,parent:int,at:Transform3D,middle:Vector3):
    add_joint(rows,index,"Knuckle",at*Sculpt.Fit.FINGER_BASE,middle,parent)
    add_joint(rows,index+1,"Thumb",at*Sculpt.Fit.THUMB_BASE,at*Vector3(.212,.037,.149),parent)
    add_joint(rows,index+2,"Fingertips",middle,at*Vector3(.0,.071,.36),index)

func wing_joints(rows:Array,wing,parent:int):
    var start=wing.start
    var t=wing.mount
    add_joint(rows,start,"Wing",t.origin,t*wing.elbow,parent)
    add_joint(rows,start+1,"Carpus",t*wing.elbow,t*wing.wrist,start)
    for k in 5:add_joint(rows,start+2+k,"Ray",t*wing.wrist,t*wing.rays[k],start+1)
    add_joint(rows,start+7,"Patagium",t*wing.root,t*wing.wrist,parent)

func attachment(rows:Array,item):
    var start=item.index
    var base=item.base
    var attach=int(item.binding.x)
    var kind=item.part.type
    var scaled=base.scaled_local(item.size)
    if item.has("paddle"):
        var organ=item.paddle
        var names=organ.NAMES[kind]
        add_joint(rows,start,names[0],organ.start,organ.start.lerp(organ.hinge,.157),attach)
        add_joint(rows,start+1,names[1],organ.start,organ.hinge,start)
        add_joint(rows,start+2,names[2],organ.hinge,organ.end,start+1)
        return
    if item.has("patagium"):
        wing_joints(rows,item.patagium,attach)
        return
    if item.has("chain"):
        var chain=item.chain
        var part=chain.points
        for i in 3:add_joint(rows,start+i,["Upper","Lower","Wrist"][i],part[i],part[i+1],start+i-1 if i else attach)
        add_joint(rows,start+3,"Palm",part[3],part[3]+.626*(part[3]-part[2]),start+2)
        if chain.grasping:fingers(rows,start+4,start+3,chain.palm,chain.knuckle)
        if chain.chela:
            for i in 2:add_joint(rows,start+4+i,"Pincer",chain.chelae[i],chain.chelae[i]+chain.chela_space.y*.153,start+3)
        return
    if item.has("eye"):
        var eye=item.eye
        var center=eye.globe.origin
        var axis=eye.axis.z
        if eye.stalk:
            var a=eye.mount*Vector3(.039,.181,.04)
            var b=eye.mount*Vector3(.016,.394,.084)
            add_joint(rows,start,"Stalk",base.origin,a,attach)
            add_joint(rows,start+5,"Peduncle",a,b,start)
            add_joint(rows,start+6,"Bulb",b,center,start+5)
        else:add_joint(rows,start,"Socket",base.origin,center,attach)
        add_joint(rows,start+1,"Iris",center,center+axis*.064,eye.support)
        add_joint(rows,start+2,"Pupil",center+axis*.064,center+axis*.106,start+1)
        for i in 2:
            var lid=center+eye.axis.y*(.046 if i==0 else -.046)
            add_joint(rows,start+3+i,"Lid",lid,lid+axis*.052,eye.support)
        return
    add_joint(rows,start,kind.capitalize(),base.origin,scaled*Vector3(0,.34,0),attach)
    if item.has("mount"):
        var joints=[Vector3(0,-.14,.061),Vector3(-.236,-.036,.298),Vector3(.236,-.036,.298),
            Vector3(0,.065,.451),Vector3(0,-.039,.714),Vector3(0,-.336,.884),Vector3(0,-.163,.142)]
        for i in 7:
            var tag=["Jaw","Left maxilla","Right maxilla","Root","Bridge","Tip","Tongue"][i]
            var axis=item.mount*joints[i]
            add_joint(rows,start+1+i,tag,axis,axis+item.mount.basis.z*.164,start+[0,0,0,0,4,5,1][i])
    elif kind in ["maw","beaklet","membrane"]:
        var origin=scaled*Vector3(.0,.017,-.026)
        add_joint(rows,start+1,"Fan" if kind=="membrane" else "Chin",origin,scaled*Vector3(.0,.472,.082),start)

