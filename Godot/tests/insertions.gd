extends Node

# Exercise the same procedural body, carriers and live skin transforms
# used by both an edited animal and a baked population body.
const Beast=preload("res://actors/beast.gd")
const Origin=preload("res://simulation/founders.gd")
const Sculpt=Beast.Sculpt
const Design=Origin.Design
var failures:=0
var checks:=0
var triangles:=0

func verify(ok:bool,description:String):
    checks+=1
    if ok:return
    failures+=1
    push_error(description)

func example(mouth:String)->Dictionary:
    var g=Origin.design("stalker")
    g.form.mouth=mouth
    var horn=Design.ornament("horns",true,0)
    horn.merge({"zone":"head","u":.517,"angle":-.411,"size":.82},true)
    var ear=Design.ornament("earfin",true,0)
    ear.merge({"zone":"head","u":.154,"angle":-.879,"size":.82},true)
    var arm=Design.ornament("pincer",true,0)
    arm.merge({"zone":"body","u":.682,"angle":-1.694,"tilt":.531,"roll":-.31,"size":.843,"twist":.343},true)
    g.decorations=[horn,ear,arm]
    return Design.clean(g)

func sleeves(s:Sculpt,b:Beast,label:String):
    # Surface guides remain relative to each original part, excluding
    # the transition rings. No additional bind channels are allocated.
    verify(s.marks.size()==6 and s.blades.size()==2,label+" mirrored carriers")
    var begin:int=s.marks[-1].end
    var columns:int=2*(s.Insertions.RAILS.horns[s.lod].y+s.Insertions.RAILS.blade[s.lod].y)
    verify(s.indices.size()-begin==30*columns,label+" socket faces")
    if begin>=s.indices.size():return
    var start:int=s.indices[begin]
    verify(s.verts.size()-start==6*columns,label+" socket rows")
    var invalid:=0
    for i in range(start,s.verts.size()):
        var k:=4*i
        if not s.normals[i].is_normalized() or not s.verts[i].is_finite():invalid+=1
        if absf(s.atlas[k+1]*s.atlas[k+1]+s.atlas[k+2]*s.atlas[k+2]-1.)>.0001:invalid+=1
        if s.weights[k+1]<.0 or s.weights[k+1]>1.:invalid+=1
        if absf(1.-s.weights[k]-s.weights[k+1])>.00001:invalid+=1
    verify(invalid==0,label+" rest attributes")
    for mode in ["still","walk","bite","call"]:
        b.relax()
        b.walking=1. if mode=="walk" else .0
        b.bite=1. if mode=="bite" else .0
        b.call_amt=.91 if mode=="call" else .0
        b.phase=4.178
        b.animate(1.637)
        var v:=PackedVector3Array()
        var n:=PackedVector3Array()
        for i in range(start,s.verts.size()):
            var a:Transform3D=b.pose[s.bones[4*i]]
            var c:Transform3D=b.pose[s.bones[4*i+1]]
            var w:float=s.weights[4*i+1]
            v.append((a*s.verts[i]).lerp(c*s.verts[i],w))
            n.append((a.basis*s.normals[i]).lerp(c.basis*s.normals[i],w).normalized())
        var faults:=0
        for t in range(begin,s.indices.size(),3):
            var a:int=s.indices[t]-start
            var c:int=s.indices[t+1]-start
            var d:int=s.indices[t+2]-start
            var face:=(v[d]-v[a]).cross(v[c]-v[a])
            if not face.is_finite() or face.length()<.00000002 or face.dot(n[a]+n[c]+n[d])<=.0:
                faults+=1
            triangles+=1
        verify(faults==0,label+" "+mode+" folded or collapsed faces "+str(faults))

func strike(b:Beast,label:String):
    # A forward pincer at the mobile scapula used to cross the rib cage
    # while biting and could slide away from its weighted attachment.
    var wrists:={}
    for mode in ["strike","stride"]:
        for j in 17:
            var u:=j/16.
            b.relax()
            b.bite=u if mode=="strike" else .867
            b.walking=.0 if mode=="strike" else 1.
            b.phase=TAU*u
            b.animate(1.61+.34*u)
            for slot in b.r.living:
                if slot.part.type!="pincer":continue
                var arm=slot.chain
                var k:Vector3=slot.binding
                var host:Transform3D=b.pose[int(k.x)].interpolate_with(b.pose[int(k.y)],k.z)
                var origin:=b.bound(slot.base.origin,k)
                var elbow:Vector3=arm.point(1,b.pose)
                var local:=host.basis.inverse()
                var angle:float=slot.part.angle*(-1. if slot.ordinal else 1.)
                var radial:=Vector3(sin(angle),cos(angle),.0)
                verify(origin.distance_to(arm.point(0,b.pose))<.00002,label+" shoulder drift")
                verify(elbow.distance_to(b.pose[arm.root]*arm.points[1])<.00002,label+" elbow break")
                verify((local*(elbow-origin)).dot(radial)>.071,label+" tucked into flank")
                var wrist:Vector3=local*(arm.point(3,b.pose)-origin)
                if mode=="strike" and j==0:wrists[slot.ordinal]=wrist.z
                if mode=="strike" and j==16:
                    verify(wrist.z>wrists[slot.ordinal]+.09,label+" lost forward reach")
    verify(wrists.size()==2,label+" both shoulders")

func _ready():
    if not Wild.test_run:
        get_tree().quit(2)
        return
    if Wild.preparation<1:Wild.prepare_more()
    var b=Beast.new()
    add_child(b)
    for mouth in ["shears","raker"]:
        for level in 3:
            var s=Sculpt.new()
            var body=s.run(example(mouth),level,false,true)
            body.mesh=null
            b.install(body)
            var label=mouth+" L"+str(level)
            sleeves(s,b,label)
            strike(b,label)
    b.free()
    print("Insertions ",triangles," posed faces, ",checks," checks, ",failures," failures")
    get_tree().quit(int(failures>0))
