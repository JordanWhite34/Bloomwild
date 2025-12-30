extends Node
# Rebuild native snouts under conflicting edits to cranial slope and jaw.
# The rear wall must keep its orientation as the lower arcade opens and
# at each detail level, using only the two existing live bones.
const Sculpt=preload("res://actors/sculpt.gd")
const Founder=preload("res://simulation/founders.gd")
const Beast=preload("res://actors/beast.gd")
var failed:=0
var faces:=0
var trials:=0
var angles:=0
var n_bad:=0

func examine(g:Dictionary,name:String,level:int):
    var s=Sculpt.new()
    var r=s.rig_only(g,level)
    if r.visor or r.custom_jaw:return
    var b=Beast.new(false)
    add_child(b)
    b.g=g
    b.r=r
    b.pose.resize(Wild.BONE_NAMES.size()+r.joint_count)
    b.pose.fill(Transform3D.IDENTITY)
    b.browser.fit(r)
    s.fauces()
    var worst:=1.
    var folded:=0
    var topology:bool=s.verts.size()>=24 and not s.indices.is_empty()
    for j in s.verts.size():
        topology=topology and s.bones[j*4]==1 and s.bones[j*4+1]==3
        topology=topology and s.colors[j].r>s.colors[j].g
        if not topology:break
    trials+=1
    for e in 12:
        b.relax()
        b.juvenile=Beast.Growth.immaturity(.552) if e>8 else .0
        if e<=2:b.call_amt=.5*e
        elif e<=5:b.bite=.5*(e-3)
        elif e<=7:
            b.bite=.466*(e-5)
            b.call_amt=.69
        elif e==8:b.forage=1.
        else:b.call_amt=.5*(e-9)
        b.animate(.371*e)
        var points:=PackedVector3Array()
        var norms:=PackedVector3Array()
        angles+=1
        for j in s.verts.size():
            var x:Vector3=s.verts[j]
            var n:Vector3=s.normals[j]
            var w:float=s.weights[j*4+1]
            var a:Transform3D=b.pose[s.bones[j*4]]
            var c:Transform3D=b.pose[s.bones[j*4+1]]
            points.append((a*x).lerp(c*x,w))
            norms.append((a.basis*n).lerp(c.basis*n,w).normalized())
        for h in range(0,s.indices.size(),3):
            var x:int=s.indices[h]
            var y:int=s.indices[h+1]
            var z:int=s.indices[h+2]
            var plane:Vector3=(points[z]-points[x]).cross(points[y]-points[x])
            var normal:Vector3=norms[x]+norms[y]+norms[z]
            var dot:=plane.normalized().dot(normal.normalized())
            faces+=1
            if not is_finite(dot) or dot<=0.:
                folded+=1
                if not is_finite(dot):n_bad+=1
            worst=minf(worst,dot)
    b.free()
    if not topology or folded:
        failed+=1
        if failed<9:push_error("Invalid throat on ",name," level ",level," folded ",folded," lowest ",worst)

func _ready():
    if not Wild.test_run:
        get_tree().quit(2)
        return
    var source=Founder.design("stalker")
    for l in 3:
        examine(source,"starter",l)
        for name in Wild.book.bestiary:
            examine(Founder.Design.clean(Wild.book.bestiary[name].look),name,l)
        for name in Wild.Faces.FORMS:
            for k in 4:
                var g=source.duplicate(true)
                g.cranium=name
                g.lipSize=[.537,1.731,1.731,.537][k]
                g.mouthDepth=[.537,.537,1.721,1.721][k]
                g.ceres=[.554,1.718,.554,1.718][k]
                g.jaw=[1.39,.651,.671,1.338][k]
                g.jawOpen=1.541
                g.profile=[-.321,.338,.338,-.321][k]
                g.nasalArc=[.212,-.127,.212,-.127][k]
                g.snout=[.57,.647,1.542,1.55][k]
                examine(Founder.Design.clean(g),name+str(k),l)
    if trials<150 or faces<50000:
        push_error("Insufficient coverage")
        failed+=1
    print("Fauces ",trials," shapes, ",angles," poses, ",faces," posed triangles, ",n_bad," malformed, ",failed," failures.")
    get_tree().quit(1 if failed else 0)
